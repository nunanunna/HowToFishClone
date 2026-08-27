--!strict
-- 영속 데이터. 스펙 §45가 요구하는 대로 **DataStore 직접 호출은 이 서비스에서만** 한다.
--
-- 다른 서비스는 자기 데이터를 어떻게 저장하는지 모른다. 섹션을 등록할 뿐이다:
--   PlayerDataService.RegisterSection("Cash", { Default = ..., Serialize = ..., Apply = ... })
-- 이 방향이어야 새 저장 항목이 생겨도 이 서비스를 수정하지 않는다 (QuestService와 같은 원칙).
--
-- 백엔드: 발행되지 않은 place에서는 DataStore를 쓸 수 없다(PlaceId=0).
-- 그래서 백엔드를 추상화하고, 실패 시 인메모리로 폴백한다.
-- 재시도·마이그레이션·세션 검증·autosave·BindToClose는 백엔드와 무관하게 같은 경로를 탄다.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)
local GameConfig = require(Shared.Config.GameConfig)
local DataSchema = require(Shared.Config.DataSchema)

local TAG = "PlayerDataService"

local STORE_NAME = "ReelHavocPlayerData_v1"
local KEY_PREFIX = "Player_"
local MAX_RETRIES = 3
local RETRY_BASE_DELAY = 0.5
local AUTOSAVE_INTERVAL = 60
-- 다른 서버가 이 시간 안에 잠갔으면 아직 그 세션이 살아 있다고 본다.
local SESSION_LOCK_TIMEOUT = 90

export type Section = {
	Default: () -> any,
	Serialize: (player: Player) -> any,
	Apply: (player: Player, value: any) -> (),
}

local PlayerDataService = {}

-- 로드가 끝나 모든 섹션이 적용된 뒤 발화한다. UI 갱신 등이 구독한다.
PlayerDataService.Loaded = Signal.new() -- (player)

local sections: { [string]: Section } = {}
local sectionOrder: { string } = {}
local loadedData: { [Player]: any } = {}
local dirty: { [Player]: boolean } = {}

-- 백엔드 -----------------------------------------------------------------------
-- 인터페이스: Update(key, transform) -> (ok, result)
-- transform(old) -> new 를 원자적으로 적용한다 (DataStore의 UpdateAsync와 같은 의미).

local memoryStore: { [string]: any } = {}
local backendName = "Memory"
local dataStore = nil

local function initBackend()
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and store then
		-- GetDataStore가 성공해도 실제 접근에서 실패할 수 있으니 한 번 찔러본다
		local probeOk = pcall(function()
			store:GetAsync(KEY_PREFIX .. "probe")
		end)
		if probeOk then
			dataStore = store
			backendName = "DataStore"
			return
		end
	end
	Log.warn(TAG, ("DataStore를 쓸 수 없어 인메모리로 폴백한다 (PlaceId=%d). 저장 로직 자체는 동일 경로를 탄다."):format(game.PlaceId))
end

-- 테스트용 실패 주입. Debug 하네스만 값을 올린다.
-- 재시도 경로는 실제로 실패를 겪어 보지 않으면 검증할 수 없다.
local injectedFailures = 0

-- 원자적 갱신 + 재시도. 백엔드가 무엇이든 호출부는 같다.
local function updateWithRetry(key: string, transform: (any) -> any): (boolean, any)
	local lastError = nil
	for attempt = 1, MAX_RETRIES do
		local ok, result = pcall(function()
			if injectedFailures > 0 then
				injectedFailures -= 1
				error("주입된 저장 실패", 0)
			end
			if dataStore then
				return dataStore:UpdateAsync(key, transform)
			end
			-- 인메모리도 같은 의미로 동작한다 (단일 스레드라 원자성이 보장된다)
			local updated = transform(memoryStore[key])
			if updated ~= nil then
				memoryStore[key] = updated
			end
			return updated
		end)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < MAX_RETRIES then
			task.wait(RETRY_BASE_DELAY * (2 ^ (attempt - 1)))
		end
	end
	Log.warn(TAG, ("%s 갱신 %d회 실패: %s"):format(key, MAX_RETRIES, tostring(lastError)))
	return false, lastError
end

-- 세션 검증 -------------------------------------------------------------------
-- 같은 플레이어가 두 서버에 있을 때 나중 서버가 앞 서버의 저장을 덮어쓰지 않게 한다.

local function lockHeldByOther(data: any): boolean
	local lock = data and data.SessionLock
	if not lock or lock.JobId == game.JobId then
		return false
	end
	local age = os.time() - (tonumber(lock.At) or 0)
	return age < SESSION_LOCK_TIMEOUT
end

local function stampLock(data: any): any
	data.SessionLock = { JobId = game.JobId, At = os.time() }
	return data
end

-- 로드/저장 -------------------------------------------------------------------

local function keyFor(player: Player): string
	return KEY_PREFIX .. tostring(player.UserId)
end

local function applyAll(player: Player, data: any)
	for _, name in ipairs(sectionOrder) do
		local section = sections[name]
		local value = data.Sections[name]
		if value == nil then
			value = section.Default()
			data.Sections[name] = value
		end
		local ok, err = pcall(section.Apply, player, value)
		if not ok then
			Log.warn(TAG, ("섹션 %s 적용 실패: %s"):format(name, tostring(err)))
		end
	end
end

local function load(player: Player)
	local key = keyFor(player)
	local ok, result = updateWithRetry(key, function(old)
		local data = old
		if data == nil then
			data = DataSchema.NewEmpty()
		end
		data.Sections = data.Sections or {}
		if lockHeldByOther(data) then
			-- 다른 세션이 살아 있다. 잠금을 빼앗지 않고 그대로 둔다.
			return nil -- nil을 반환하면 갱신을 취소한다
		end
		local migrated, applied = DataSchema.Migrate(data)
		if applied > 0 then
			Log.info(TAG, ("%s 데이터 마이그레이션 %d단계 → v%d"):format(player.Name, applied, migrated.Version))
		end
		return stampLock(migrated)
	end)

	local data = ok and result or nil
	if not data then
		-- 로드 실패나 잠금 충돌. 기본값으로 진행하되 저장은 하지 않는다(덮어쓰기 방지).
		Log.warn(TAG, ("%s 로드 실패 — 기본값으로 진행하고 저장은 보류한다"):format(player.Name))
		data = DataSchema.NewEmpty()
		data.Sections = {}
		data.ReadOnly = true
	end
	loadedData[player] = data

	applyAll(player, data)
	PlayerDataService.Loaded:Fire(player)
	Log.info(TAG, ("%s 데이터 준비 완료 (백엔드 %s%s)"):format(
		player.Name, backendName, data.ReadOnly and ", 읽기전용" or ""))
end

local function save(player: Player, releaseLock: boolean): boolean
	local data = loadedData[player]
	if not data then
		return false
	end
	if data.ReadOnly then
		return false -- 남의 세션 데이터를 덮어쓰지 않는다
	end

	-- 직렬화는 저장 시점에 한 번만. 실패한 섹션은 이전 값을 유지한다.
	local snapshot = {}
	for _, name in ipairs(sectionOrder) do
		local ok, value = pcall(sections[name].Serialize, player)
		if ok then
			snapshot[name] = value
		else
			Log.warn(TAG, ("섹션 %s 직렬화 실패: %s"):format(name, tostring(value)))
			snapshot[name] = data.Sections[name]
		end
	end

	local ok = updateWithRetry(keyFor(player), function(old)
		local target = old or DataSchema.NewEmpty()
		if lockHeldByOther(target) then
			return nil -- 그사이 다른 세션이 잠갔다
		end
		target.Version = DataSchema.CurrentVersion
		target.Sections = snapshot
		if releaseLock then
			target.SessionLock = nil
		else
			target = stampLock(target)
		end
		return target
	end)
	if ok then
		data.Sections = snapshot
		dirty[player] = false
	end
	return ok
end

-- 공개 API ---------------------------------------------------------------------

-- 저장 항목을 등록한다. 서비스의 Start에서 호출한다.
function PlayerDataService.RegisterSection(name: string, section: Section)
	if sections[name] then
		Log.warn(TAG, "섹션 중복 등록: " .. name)
		return
	end
	sections[name] = section
	table.insert(sectionOrder, name)
end

-- 변경이 생겼음을 알린다. autosave가 이 표시를 보고 저장한다.
function PlayerDataService.MarkDirty(player: Player)
	if loadedData[player] then
		dirty[player] = true
	end
end

function PlayerDataService.IsLoaded(player: Player): boolean
	return loadedData[player] ~= nil
end

function PlayerDataService.GetBackendName(): string
	return backendName
end

-- 즉시 저장. 퇴장·종료 시 호출된다.
function PlayerDataService.SaveNow(player: Player, releaseLock: boolean?): boolean
	return save(player, releaseLock == true)
end

function PlayerDataService:Init()
	initBackend()
end

function PlayerDataService:Start()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(load, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		-- 퇴장 저장이 실제 서버에서 가장 중요한 저장이다. 결과를 남긴다.
		local saved = save(player, true)
		Log.info(TAG, ("%s 퇴장 저장: %s"):format(player.Name, saved and "성공" or "실패"))
		loadedData[player] = nil
		dirty[player] = nil
	end)

	-- 모든 서비스의 Start가 끝난 뒤에 로드해야 섹션이 다 등록되어 있다.
	-- Studio Play는 서비스 기동 전에 플레이어가 들어와 있을 수 있다.
	task.defer(function()
		Log.info(TAG, ("백엔드 %s, 섹션 %d개"):format(backendName, #sectionOrder))
		for _, player in ipairs(Players:GetPlayers()) do
			if not loadedData[player] then
				task.spawn(load, player)
			end
		end
	end)

	-- autosave
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				if dirty[player] then
					save(player, false)
				end
			end
		end
	end)

	-- 서버 종료 시 전원 저장. 스펙 §46이 요구하는 항목.
	game:BindToClose(function()
		local saved, failed = 0, 0
		for _, player in ipairs(Players:GetPlayers()) do
			if save(player, true) then
				saved += 1
			else
				failed += 1
			end
		end
		Log.info(TAG, ("종료 저장: 성공 %d, 실패 %d"):format(saved, failed))
	end)

	-- 테스트 하네스: 이 환경에서는 재접속을 만들 수 없어 저장→복원 경로를 확인할 방법이 없다.
	if GameConfig.Debug.Enabled then
		local bridge = Instance.new("BindableFunction")
		bridge.Name = "DebugDataBridge"
		bridge.OnInvoke = function(command: string, arg: any)
			local player = Players:GetPlayers()[1]
			if not player then
				return "플레이어 없음"
			end
			if command == "Save" then
				return save(player, false) and "저장 성공" or "저장 실패"
			elseif command == "Reload" then
				-- load()를 그대로 부른다. 재접속과 같은 경로를 타지 않으면
				-- 마이그레이션이나 잠금 처리가 검증되지 않는다.
				-- 같은 JobId라 lockHeldByOther는 false다.
				load(player)
				return "복원 완료"
			elseif command == "Dump" then
				local data = loadedData[player]
				if not data then
					return "로드 안 됨"
				end
				return ("백엔드=%s v%d 섹션=[%s]"):format(
					backendName, data.Version, table.concat(sectionOrder, ","))
			elseif command == "DumpJson" then
				-- 섹션 이름만으로는 복원을 검증할 수 없다.
				-- 지속된 값 자체를 그대로 보여 준다.
				local stored = memoryStore[keyFor(player)]
				if not stored then
					return "저장 데이터 없음"
				end
				local okEncode, encoded = pcall(function()
					return HttpService:JSONEncode(stored)
				end)
				return okEncode and encoded or ("JSONEncode 실패: " .. tostring(encoded))
			elseif command == "Inject" then
				-- 복귀 플레이어의 저장 데이터를 직접 만든다. 이 환경에서는 재접속을
				-- 만들 수 없어, 로그인 직후 동작을 검증할 다른 방법이 없다.
				local okDecode, decoded = pcall(function()
					return HttpService:JSONDecode(tostring(arg))
				end)
				if not okDecode then
					return "JSONDecode 실패: " .. tostring(decoded)
				end
				memoryStore[keyFor(player)] = decoded
				return "저장소에 주입 완료"
			elseif command == "Wipe" then
				memoryStore[keyFor(player)] = nil
				return "저장소 비움"
			elseif command == "FailNext" then
				injectedFailures = math.max(0, math.floor(tonumber(arg) or 1))
				return ("다음 %d회 갱신을 실패시킨다"):format(injectedFailures)
			elseif command == "MakeOldVersion" then
				-- 마이그레이션 검증용: 저장된 데이터를 구 버전으로 낮춘다
				local key = keyFor(player)
				local stored = memoryStore[key]
				if not stored then
					return "저장 데이터 없음"
				end
				stored.Version = 0
				-- 섹션 하나를 지운다. 구버전 데이터는 나중에 생긴 기능의 섹션이 없다.
				-- 그 경우 Default로 채워지는지가 실제로 확인해야 할 동작이다.
				local dropped = sectionOrder[#sectionOrder]
				if stored.Sections then
					stored.Sections[dropped] = nil
				end
				return ("버전을 0으로 낮추고 섹션 %s를 지웠다"):format(tostring(dropped))
			end
			return "알 수 없는 명령"
		end
		bridge.Parent = game:GetService("ServerStorage")
	end
end

return PlayerDataService
