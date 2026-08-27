--!strict
-- 퀘스트 엔진. 스펙 §33이 요구하는 대로 퀘스트마다 스크립트를 만들지 않는다.
--
-- 구조: 다른 서비스가 QuestService를 호출하는 게 아니라, QuestService가 그들의 이벤트를 구독한다.
-- 그래서 퀘스트가 늘어도 FishService나 EconomyService는 손대지 않는다.
-- 새 퀘스트는 QuestDefinitions에 한 줄, 새 조건 종류는 여기 subscribe 한 줄이면 된다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)
local QuestDefinitions = require(Shared.Definitions.QuestDefinitions)

local EconomyService = require(script.Parent.EconomyService)
local FishService = require(script.Parent.FishService)
local LoadoutService = require(script.Parent.LoadoutService)
local PlayerDataService = require(script.Parent.PlayerDataService)

local TAG = "QuestService"

type QuestState = { progress: number, completed: boolean }
type PlayerQuests = { [string]: QuestState }

local QuestService = {}

-- 보스 해금 등 "퀘스트를 다 끝냈는가"를 물어보는 쪽이 구독한다 (Phase 12).
QuestService.AllCompleted = Signal.new() -- (player)

local states: { [Player]: PlayerQuests } = {}
local remotes: { QuestChanged: RemoteEvent, QuestCompleted: RemoteEvent }

local function getQuests(player: Player): PlayerQuests
	local quests = states[player]
	if not quests then
		quests = {}
		for _, def in ipairs(QuestDefinitions.Quests) do
			quests[def.Id] = { progress = 0, completed = false }
		end
		states[player] = quests
	end
	return quests
end

-- 클라이언트에는 표시에 필요한 것만 보낸다.
local function publish(player: Player)
	PlayerDataService.MarkDirty(player)
	local quests = getQuests(player)
	local view = {}
	for _, def in ipairs(QuestDefinitions.Quests) do
		local state = quests[def.Id]
		table.insert(view, {
			Id = def.Id,
			Order = def.Order,
			DisplayName = def.DisplayName,
			Objective = def.Objective,
			Progress = state.progress,
			Amount = def.Amount,
			Completed = state.completed,
		})
	end
	remotes.QuestChanged:FireClient(player, view)
end

local function allCompleted(quests: PlayerQuests): boolean
	for _, def in ipairs(QuestDefinitions.Quests) do
		if not quests[def.Id].completed then
			return false
		end
	end
	return true
end

local function grantReward(player: Player, def)
	if def.Reward.Cash then
		EconomyService.AddCash(player, def.Reward.Cash, "퀘스트 " .. def.Id)
	end
	if def.Reward.Tool then
		LoadoutService.Grant(player, def.Reward.Tool)
	end
end

-- 한 종류의 이벤트가 들어왔을 때 해당하는 퀘스트들의 진행도를 올린다.
local function advance(player: Player, questType: string, speciesId: string?)
	if not player or not player.Parent then
		return
	end
	local quests = getQuests(player)
	local changed = false

	for _, def in ipairs(QuestDefinitions.Quests) do
		local state = quests[def.Id]
		if not state.completed and def.Type == questType then
			-- Target이 nil이면 종을 가리지 않는다
			if def.Target == nil or def.Target == speciesId then
				state.progress += 1
				changed = true
				if state.progress >= def.Amount then
					-- 완료 플래그를 보상보다 먼저 세운다. 중복 지급을 구조적으로 막는다.
					state.completed = true
					grantReward(player, def)
					remotes.QuestCompleted:FireClient(player, def.Id, def.DisplayName)
					Log.info(TAG, ("%s 퀘스트 완료: %s"):format(player.Name, def.DisplayName))
				end
			end
		end
	end

	if changed then
		publish(player)
		if allCompleted(quests) then
			QuestService.AllCompleted:Fire(player)
			Log.info(TAG, player.Name .. " 모든 퀘스트 완료")
		end
	end
end

function QuestService.IsAllCompleted(player: Player): boolean
	return allCompleted(getQuests(player))
end

function QuestService.GetState(player: Player): PlayerQuests
	return getQuests(player)
end

function QuestService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Quest")
	remotes = {
		QuestChanged = folder:WaitForChild("QuestChanged") :: RemoteEvent,
		QuestCompleted = folder:WaitForChild("QuestCompleted") :: RemoteEvent,
	}
end

function QuestService:Start()
	PlayerDataService.RegisterSection("Quests", {
		Default = function()
			return {}
		end,
		Serialize = function(player: Player)
			local out = {}
			for id, state in pairs(getQuests(player)) do
				out[id] = { Progress = state.progress, Completed = state.completed }
			end
			return out
		end,
		Apply = function(player: Player, value: any)
			local quests = getQuests(player)
			-- 완료 플래그를 먼저 복원한다. 그러지 않으면 로드 직후 진행 이벤트가
			-- 이미 끝난 퀘스트를 다시 완료시켜 보상을 두 번 준다.
			for _, def in ipairs(QuestDefinitions.Quests) do
				local saved = typeof(value) == "table" and value[def.Id] or nil
				local state = quests[def.Id]
				if typeof(saved) == "table" then
					state.completed = saved.Completed == true
					state.progress = typeof(saved.Progress) == "number"
						and math.clamp(math.floor(saved.Progress), 0, def.Amount)
						or 0
					if state.completed then
						state.progress = def.Amount
					end
				else
					state.completed = false
					state.progress = 0
				end
			end
			publish(player)
			if allCompleted(quests) then
				-- 이미 다 끝낸 플레이어는 보스가 바로 해금되어야 한다
				QuestService.AllCompleted:Fire(player)
			end
		end,
	})

	-- 조건 종류가 늘면 여기에 구독을 한 줄 더한다. 이벤트를 내는 쪽은 퀘스트를 모른다.
	FishService.FishCaught:Connect(function(player: Player, speciesId: string)
		advance(player, "Catch", speciesId)
	end)
	FishService.FishDefeated:Connect(function(player: Player, speciesId: string)
		advance(player, "Defeat", speciesId)
	end)
	EconomyService.FishSold:Connect(function(player: Player, speciesId: string)
		advance(player, "Sell", speciesId)
	end)

	Players.PlayerAdded:Connect(publish)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		publish(player)
	end
end

return QuestService
