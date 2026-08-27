--!strict
-- 첫 보스 Shellback. 스펙 §34가 요구하는 구조:
--   관찰 → 회피 → 물리 사고 → 공격 기회
-- HP를 깎는 것이 아니라 "돌진을 유도해 바위에 부딪히게 만드는 것"이 공략이다.
-- 그래서 Stunned 상태에서만 데미지가 들어간다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local GameConfig = require(Shared.Config.GameConfig)
local BossDefinitions = require(Shared.Definitions.BossDefinitions)

local CombatService = require(script.Parent.CombatService)
local EconomyService = require(script.Parent.EconomyService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local QuestService = require(script.Parent.QuestService)

local TAG = "BossService"

local BOSS_ID = "Shellback"
-- 돌진 중 이만큼 앞을 살펴 충돌을 판정한다.
-- 크게 잡으면 보스가 바위에서 멀찍이 떨어진 채 멈춰 부딪힌 것처럼 보이지 않고,
-- 기절한 보스까지 달려가는 거리도 늘어나 공격 기회가 사실상 사라진다.
local ROCK_HIT_LOOKAHEAD = 1.5
local PLAYER_HIT_RADIUS = 8
-- 플레이어 감지는 보스 자신을 기준으로 한다.
-- 아레나 중앙 기준으로 재면, 보스가 경계까지 돌진해 나온 뒤 바로 옆의 플레이어를 무시한다.
-- 아레나 반경은 보스의 이동 범위를 제한하는 용도로만 쓴다.
local DETECT_RANGE = 60
-- Idle 중 아레나 중앙으로 되돌아오는 속도.
-- 이게 없으면 보스가 돌진 끝에 경계에 붙어버리고, 그 뒤로는 모든 돌진이
-- 경계 판정에 걸려 즉시 무효화된다(= 기믹이 작동하지 않는다).
local RETURN_SPEED = 20
local RETURN_TRIGGER = 0.55 -- 반경의 이 비율보다 멀면 복귀한다
local ARENA_FOLDER = "BossArena"
local BOSS_FOLDER = "Bosses"

type BossRuntime = {
	def: BossDefinitions.BossDefinition,
	part: BasePart,
	state: string, -- Idle | Target | Charge | Impact | Stunned | Recover | Defeated
	health: number,
	stateUntil: number,
	chargeDirection: Vector3?,
	defeated: boolean,
}

local BossService = {}

local boss: BossRuntime? = nil
local unlocked: { [Player]: boolean } = {}
local defeatedBy: { [Player]: { [string]: boolean } } = {}
local remotes: { BossChanged: RemoteEvent }

local function ensureFolder(name: string): Folder
	local existing = workspace:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = workspace
	return folder
end

local function broadcast()
	local payload = nil
	if boss and not boss.defeated then
		payload = {
			Name = boss.def.DisplayName,
			Health = boss.health,
			MaxHealth = boss.def.Health,
			State = boss.state,
		}
	end
	for _, player in ipairs(Players:GetPlayers()) do
		remotes.BossChanged:FireClient(player, payload)
	end
end

local function setState(runtime: BossRuntime, newState: string, duration: number?)
	runtime.state = newState
	runtime.stateUntil = duration and (os.clock() + duration) or math.huge
	runtime.part:SetAttribute("State", newState)
	broadcast()
end

-- 아레나와 바위를 만든다. 바위가 없으면 기믹 자체가 성립하지 않는다.
local function buildArena(def: BossDefinitions.BossDefinition)
	local folder = ensureFolder(ARENA_FOLDER)
	if not folder:FindFirstChild("Floor") then
		local floor = Instance.new("Part")
		floor.Name = "Floor"
		floor.Anchored = true
		floor.Size = Vector3.new(def.ArenaRadius * 2, 1, def.ArenaRadius * 2)
		floor.Position = def.ArenaCenter - Vector3.new(0, 3, 0)
		floor.Color = Color3.fromRGB(120, 115, 100)
		floor.Material = Enum.Material.Sand
		floor.Parent = folder
	end
	for index, position in ipairs(def.Rocks) do
		local name = "Rock" .. index
		if not folder:FindFirstChild(name) then
			local rock = Instance.new("Part")
			rock.Name = name
			rock.Anchored = true
			rock.Size = Vector3.new(9, 10, 9)
			rock.Position = position
			rock.Color = Color3.fromRGB(105, 100, 95)
			rock.Material = Enum.Material.Rock
			rock:SetAttribute("BossRock", true)
			rock.Parent = folder
		end
	end
end

local function spawnBoss(def: BossDefinitions.BossDefinition)
	local folder = ensureFolder(BOSS_FOLDER)
	local part = Instance.new("Part")
	part.Name = def.Id
	part.Size = def.Size
	part.Color = def.Color
	part.Material = Enum.Material.Slate
	part.Anchored = true -- 위치는 서버가 CFrame으로 소유한다 (보상 대상, 스펙 §44)
	part.CanCollide = true
	part.CanQuery = true
	part.Position = def.ArenaCenter
	part:SetAttribute("BossId", def.Id)
	part:SetAttribute("State", "Idle")
	part.Parent = folder

	boss = {
		def = def,
		part = part,
		state = "Idle",
		health = def.Health,
		stateUntil = 0,
		defeated = false,
	}
	setState(boss :: BossRuntime, "Idle", 1.5)
	Log.info(TAG, def.DisplayName .. " 생성")
end

local function nearestPlayer(runtime: BossRuntime): (Player?, BasePart?)
	local best, bestPart, bestDistance = nil, nil, math.huge
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if humanoid and hrp and humanoid.Health > 0 then
			local distance = (hrp.Position - runtime.part.Position).Magnitude
			if distance <= DETECT_RANGE and distance < bestDistance then
				best, bestPart, bestDistance = player, hrp, distance
			end
		end
	end
	return best, bestPart
end

-- 돌진 중 바로 앞에 바위가 있는지. Touched 대신 레이캐스트를 쓰는 이유는
-- 보스가 Anchored라 물리 충돌 이벤트가 신뢰할 만하게 나지 않기 때문이다.
local function rockAhead(runtime: BossRuntime, direction: Vector3): boolean
	local arena = workspace:FindFirstChild(ARENA_FOLDER)
	if not arena then
		return false
	end
	local rocks = {}
	for _, child in ipairs(arena:GetChildren()) do
		if child:GetAttribute("BossRock") then
			table.insert(rocks, child)
		end
	end
	if #rocks == 0 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = rocks
	local reach = runtime.def.Size.Z / 2 + ROCK_HIT_LOOKAHEAD
	return workspace:Raycast(runtime.part.Position, direction * reach, params) ~= nil
end

local function knockPlayers(runtime: BossRuntime, direction: Vector3)
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and (hrp.Position - runtime.part.Position).Magnitude <= PLAYER_HIT_RADIUS then
			-- 죽이지 않는다. 밀려나고 넘어지는 것까지가 이 게임의 규칙이다 (스펙 §36).
			hrp.AssemblyLinearVelocity = (direction + Vector3.yAxis * 0.5).Unit * runtime.def.PlayerKnockback
		end
	end
end

local function idleAgain(runtime: BossRuntime)
	local def = runtime.def
	runtime.chargeDirection = nil
	setState(runtime, "Idle", math.random() * (def.IdleMax - def.IdleMin) + def.IdleMin)
end

local function stepBoss(runtime: BossRuntime, dt: number, now: number)
	local def = runtime.def

	if runtime.state == "Idle" then
		-- 중앙에서 멀어졌으면 천천히 돌아온다
		local offset = runtime.part.Position - def.ArenaCenter
		local flat = Vector3.new(offset.X, 0, offset.Z)
		if flat.Magnitude > def.ArenaRadius * RETURN_TRIGGER then
			local back = -flat.Unit
			local newPosition = runtime.part.Position + back * RETURN_SPEED * dt
			runtime.part.CFrame = CFrame.lookAt(newPosition, newPosition + back)
		end
		if now >= runtime.stateUntil then
			local player = nearestPlayer(runtime)
			if player then
				setState(runtime, "Target", def.TargetDuration)
			else
				idleAgain(runtime)
			end
		end
		return
	end

	if runtime.state == "Target" then
		-- 노려보는 동안 방향을 갱신한다. 이 시간이 플레이어의 회피 준비 시간이다.
		local _, hrp = nearestPlayer(runtime)
		if hrp then
			local flat = Vector3.new(
				hrp.Position.X - runtime.part.Position.X, 0, hrp.Position.Z - runtime.part.Position.Z)
			if flat.Magnitude > 0.1 then
				runtime.chargeDirection = flat.Unit
				runtime.part.CFrame = CFrame.lookAt(runtime.part.Position, runtime.part.Position + flat.Unit)
			end
		end
		if now >= runtime.stateUntil then
			if runtime.chargeDirection then
				setState(runtime, "Charge", def.ChargeMaxSeconds)
			else
				idleAgain(runtime)
			end
		end
		return
	end

	if runtime.state == "Charge" then
		-- 돌진 방향은 시작 시점에 고정된다. 그래서 옆으로 피할 수 있다.
		local direction = runtime.chargeDirection or runtime.part.CFrame.LookVector
		if rockAhead(runtime, direction) then
			knockPlayers(runtime, direction)
			setState(runtime, "Impact", 0.35)
			Log.debug(TAG, "바위에 충돌")
			return
		end

		local newPosition = runtime.part.Position + direction * def.ChargeSpeed * dt
		local offset = newPosition - def.ArenaCenter
		local flatOffset = Vector3.new(offset.X, 0, offset.Z)
		-- 아레나 밖으로 나가지 않는다. 경계에 닿으면 헛돌진으로 끝난다.
		-- 경계에 정확히 붙여 놓아야 다음 Idle의 복귀 로직이 안쪽으로 끌고 올 수 있다.
		local limit = def.ArenaRadius - def.Size.Z / 2
		if flatOffset.Magnitude > limit then
			local clamped = def.ArenaCenter + flatOffset.Unit * limit
			local at = Vector3.new(clamped.X, runtime.part.Position.Y, clamped.Z)
			runtime.part.CFrame = CFrame.lookAt(at, at + direction)
			setState(runtime, "Recover", def.RecoverSeconds)
			return
		end
		runtime.part.CFrame = CFrame.lookAt(newPosition, newPosition + direction)
		knockPlayers(runtime, direction)

		if now >= runtime.stateUntil then
			setState(runtime, "Recover", def.RecoverSeconds)
		end
		return
	end

	if runtime.state == "Impact" then
		if now >= runtime.stateUntil then
			-- 여기가 유일한 공격 기회다
			setState(runtime, "Stunned", def.StunSeconds)
			Log.info(TAG, def.DisplayName .. " 기절 — 공격 기회")
		end
		return
	end

	if runtime.state == "Stunned" or runtime.state == "Recover" then
		if now >= runtime.stateUntil then
			idleAgain(runtime)
		end
		return
	end
end

local function step(dt: number)
	local runtime = boss
	if not runtime or runtime.defeated then
		return
	end
	stepBoss(runtime, dt, os.clock())
end

-- CombatService 연동 -----------------------------------------------------------
-- 기절 상태에서만 공격 대상이 된다. 이것이 스펙 §34의 "공격 기회" 구조다.

local function resolveTarget(part: BasePart): string?
	local runtime = boss
	if not runtime or runtime.defeated or runtime.part ~= part then
		return nil
	end
	if runtime.state ~= "Stunned" then
		return nil
	end
	return runtime.def.Id
end

local function applyDamage(id: string, damage: number, _knockback: Vector3, attacker: Player): (boolean, boolean)
	local runtime = boss
	if not runtime or runtime.defeated or runtime.def.Id ~= id or runtime.state ~= "Stunned" then
		return false, false
	end

	runtime.health -= damage
	if runtime.health > 0 then
		broadcast()
		return true, false
	end

	-- 처치 플래그를 보상보다 먼저 세운다. 같은 프레임의 중복 처치를 막는다.
	runtime.health = 0
	runtime.defeated = true
	setState(runtime, "Defeated")
	-- 처치 기록이 저장되므로, 재접속 뒤 다시 처치해도 보상을 또 주면 무한 재화가 된다.
	-- 기록을 세우기 전에 최초 처치인지 판단해야 한다.
	local firstTime = not BossService.HasDefeated(attacker, runtime.def.Id)
	defeatedBy[attacker] = defeatedBy[attacker] or {}
	defeatedBy[attacker][runtime.def.Id] = true
	PlayerDataService.MarkDirty(attacker)
	if firstTime then
		EconomyService.AddCash(attacker, runtime.def.Reward.Cash, "보스 " .. runtime.def.Id)
	else
		Log.info(TAG, attacker.Name .. "는 이미 처치한 보스라 보상을 주지 않는다")
	end
	Log.info(TAG, attacker.Name .. "가 " .. runtime.def.DisplayName .. "를 처치")

	local part = runtime.part
	boss = nil
	broadcast()
	task.delay(2, function()
		if part.Parent then
			part:Destroy()
		end
	end)
	return true, true
end

function BossService.IsUnlocked(player: Player): boolean
	return unlocked[player] == true
end

function BossService.HasDefeated(player: Player, bossId: string): boolean
	local record = defeatedBy[player]
	return record ~= nil and record[bossId] == true
end

function BossService.GetState(): string?
	return boss and boss.state or nil
end

function BossService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Combat")
	remotes = { BossChanged = folder:WaitForChild("BossChanged") :: RemoteEvent }
	-- 아레나는 처음부터 존재한다. 보스만 해금 시 생성한다.
	buildArena(BossDefinitions[BOSS_ID])
end

function BossService:Start()
	PlayerDataService.RegisterSection("Boss", {
		Default = function()
			return { Defeated = {} }
		end,
		Serialize = function(player: Player)
			local list = {}
			for bossId in pairs(defeatedBy[player] or {}) do
				table.insert(list, bossId)
			end
			return { Defeated = list }
		end,
		Apply = function(player: Player, value: any)
			local record = {}
			if typeof(value) == "table" and typeof(value.Defeated) == "table" then
				for _, bossId in ipairs(value.Defeated) do
					if BossDefinitions[bossId] then
						record[bossId] = true
					end
				end
			end
			defeatedBy[player] = record
		end,
	})

	CombatService.RegisterDamageable({
		GetFolder = function()
			return workspace:FindFirstChild(BOSS_FOLDER)
		end,
		Resolve = resolveTarget,
		ApplyDamage = applyDamage,
	})

	-- 해금 조건: 퀘스트를 전부 끝낸 플레이어가 나오면 보스가 생성된다 (스펙 §50의 Boss unlock).
	-- 이미 처치한 플레이어에게는 다시 생성하지 않는다. 데이터 복원 시 이 이벤트가
	-- 다시 발화하므로, 이 조건이 없으면 재접속마다 보스가 부활한다.
	QuestService.AllCompleted:Connect(function(player: Player)
		unlocked[player] = true
		if not boss and not BossService.HasDefeated(player, BOSS_ID) then
			spawnBoss(BossDefinitions[BOSS_ID])
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		unlocked[player] = nil
		defeatedBy[player] = nil
	end)

	-- 테스트 하네스. 보스는 퀘스트 3개를 끝내야 생성되므로 반복 검증이 매우 느리다.
	-- DebugInputBridge와 같은 패턴으로 Debug 모드에서만 노출한다.
	if GameConfig.Debug.Enabled then
		local bridge = Instance.new("BindableEvent")
		bridge.Name = "DebugBossBridge"
		bridge.Event:Connect(function(command: string)
			if command == "Spawn" and not boss then
				spawnBoss(BossDefinitions[BOSS_ID])
			elseif command == "Despawn" and boss then
				local part = boss.part
				boss = nil
				broadcast()
				part:Destroy()
			end
		end)
		bridge.Parent = game:GetService("ServerStorage")
	end

	RunService.Heartbeat:Connect(step)
end

return BossService
