--!strict
-- WASD/패드 이동을 Humanoid:Move로 변환한다.
-- 이 환경에는 기본 PlayerModule(ControlModule)이 주입되지 않으므로 이동도 직접 소유한다.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local InputController = require(script.Parent.InputController)

local MovementController = {}

function MovementController:Start()
	local jumpHeld = false
	local jump = InputController.GetAction("Jump")
	jump.Began:Connect(function()
		jumpHeld = true
	end)
	jump.Ended:Connect(function()
		jumpHeld = false
	end)

	RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end

		local moveVector = InputController.GetMoveVector()
		local camera = workspace.CurrentCamera
		local worldMove = Vector3.zero
		if camera and moveVector.Magnitude > 0 then
			local look = camera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.001 then
				local forward = flat.Unit
				local right = forward:Cross(Vector3.yAxis)
				worldMove = forward * -moveVector.Z + right * moveVector.X
			end
		end
		humanoid:Move(worldMove, false)

		if jumpHeld then
			humanoid.Jump = true
		end
	end)
end

return MovementController
