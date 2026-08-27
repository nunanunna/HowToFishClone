--!strict
-- 공격 입력. 조준 정보만 보낸다. 데미지·쿨다운·명중 판정은 전부 서버.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)

local InputController = require(script.Parent.InputController)
local InteractionController = require(script.Parent.InteractionController)
local LoadoutController = require(script.Parent.LoadoutController)

local TAG = "CombatController"

local CombatController = {}

function CombatController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Combat")
	local requestAttack = folder:WaitForChild("RequestAttack") :: RemoteEvent
	local attackResult = folder:WaitForChild("AttackResult") :: RemoteEvent

	local primary = InputController.GetAction("PrimaryAction")
	primary.Began:Connect(function()
		-- 물고기를 들고 있으면 좌클릭은 던지기다
		if InteractionController.IsCarrying() then
			return
		end
		-- 낚싯대를 들고 있으면 좌클릭은 낚시다
		if LoadoutController.IsKind("Rod") then
			return
		end
		local camera = workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local head = character and character:FindFirstChild("Head") :: BasePart?
		if not camera or not head then
			return
		end
		-- origin은 서버가 캐릭터 위치와 비교해 검증한다
		requestAttack:FireServer(head.Position, camera.CFrame.LookVector)
	end)

	attackResult.OnClientEvent:Connect(function(hit: boolean, _position: Vector3?)
		-- 타격 FX/카메라 셰이크는 폴리시 단계에서. 지금은 확인용 로그만.
		Log.debug(TAG, hit and "명중" or "허공")
	end)
end

return CombatController
