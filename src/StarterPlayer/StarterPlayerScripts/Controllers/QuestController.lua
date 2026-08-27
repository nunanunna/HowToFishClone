--!strict
-- 퀘스트 상태 보관. 입력은 없다 — 진행은 전부 서버가 이벤트로 판정한다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)

local TAG = "QuestController"

local QuestController = {}

QuestController.Quests = {}
QuestController.Changed = Signal.new()
QuestController.Completed = Signal.new() -- (questId, displayName)

-- HUD에 띄울 다음 목표: 미완료 중 Order가 가장 낮은 것
function QuestController.GetCurrent()
	local best = nil
	for _, quest in ipairs(QuestController.Quests) do
		if not quest.Completed and (best == nil or quest.Order < best.Order) then
			best = quest
		end
	end
	return best
end

function QuestController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Quest")
	local questChanged = folder:WaitForChild("QuestChanged") :: RemoteEvent
	local questCompleted = folder:WaitForChild("QuestCompleted") :: RemoteEvent

	questChanged.OnClientEvent:Connect(function(quests)
		QuestController.Quests = quests or {}
		QuestController.Changed:Fire()
	end)

	questCompleted.OnClientEvent:Connect(function(questId: string, displayName: string)
		QuestController.Completed:Fire(questId, displayName)
		Log.debug(TAG, "퀘스트 완료: " .. tostring(displayName))
	end)
end

return QuestController
