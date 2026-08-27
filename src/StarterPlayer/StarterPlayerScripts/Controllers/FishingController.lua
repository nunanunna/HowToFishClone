--!strict
-- 낚시 클라이언트: 입력을 서버 요청으로 변환만 한다. 판정·파워 계산은 전부 서버.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)

local InputController = require(script.Parent.InputController)

local TAG = "FishingController"

local FishingController = {}

function FishingController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Fishing")
	local chargeStart = folder:WaitForChild("ChargeStart") :: RemoteEvent
	local castRelease = folder:WaitForChild("CastRelease") :: RemoteEvent
	local stateChanged = folder:WaitForChild("StateChanged") :: RemoteEvent

	local primary = InputController.GetAction("PrimaryAction")
	primary.Began:Connect(function()
		chargeStart:FireServer()
	end)
	primary.Ended:Connect(function()
		local camera = workspace.CurrentCamera
		if camera then
			castRelease:FireServer(camera.CFrame.LookVector)
		end
	end)

	stateChanged.OnClientEvent:Connect(function(state: string)
		Log.debug(TAG, "낚시 상태: " .. tostring(state))
	end)
end

return FishingController
