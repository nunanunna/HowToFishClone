--!strict
-- 보스 상태 보관. 입력은 없다 — 공격은 CombatController가, 판정은 서버가 한다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)

local TAG = "BossController"

local BossController = {}

BossController.Boss = nil :: any
BossController.Changed = Signal.new()

function BossController.IsActive(): boolean
	return BossController.Boss ~= nil
end

function BossController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Combat")
	local bossChanged = folder:WaitForChild("BossChanged") :: RemoteEvent

	bossChanged.OnClientEvent:Connect(function(payload)
		local wasActive = BossController.Boss ~= nil
		BossController.Boss = payload
		BossController.Changed:Fire()
		if payload and not wasActive then
			Log.debug(TAG, "보스 생성: " .. tostring(payload.Name))
		elseif not payload and wasActive then
			Log.debug(TAG, "보스 종료")
		end
	end)
end

return BossController
