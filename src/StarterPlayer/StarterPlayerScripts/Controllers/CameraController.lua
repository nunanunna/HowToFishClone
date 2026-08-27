--!strict
-- 자체 1인칭 카메라. 이 환경(Studio 내부 기본 카메라)은 Player.CameraMode/줌 속성을
-- 강제하지 않으므로 Scriptable 카메라로 직접 구현한다.
-- 낚시 조준, FOV 전환, 카메라 셰이크 등 향후 요구사항도 이 컨트롤러가 소유한다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Utils.Log)

local InputController = require(script.Parent.InputController)

local TAG = "CameraController"

local EYE_HEIGHT = 1.5 -- HumanoidRootPart 기준 눈 높이 (R15 표준)
local PITCH_LIMIT = math.rad(80)

local CameraController = {}

local yaw = 0
local pitch = 0

local function hideCharacterLocally(character: Model)
	-- 카메라가 머리 안에 있으므로 로컬에서만 몸을 숨긴다 (다른 플레이어에게는 보임)
	local function hide(part: Instance)
		if part:IsA("BasePart") or part:IsA("Decal") then
			(part :: any).LocalTransparencyModifier = 1
		end
	end
	for _, d in ipairs(character:GetDescendants()) do
		hide(d)
	end
	character.DescendantAdded:Connect(hide)
end

local function onCharacterAdded(character: Model)
	local hrp = character:WaitForChild("HumanoidRootPart") :: BasePart
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	-- 캐릭터 방향은 카메라 yaw가 소유한다
	humanoid.AutoRotate = false
	local _, y, _ = hrp.CFrame:ToOrientation()
	yaw = y
	pitch = 0
	hideCharacterLocally(character)
end

local function onRenderStep(_dt: number)
	local player = Players.LocalPlayer
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not (hrp and humanoid and camera and humanoid.Health > 0) then
		return
	end

	if UserInputService.MouseEnabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = GameConfig.Camera.FOV

	local eyePosition = hrp.Position + Vector3.new(0, EYE_HEIGHT, 0)
	camera.CFrame = CFrame.new(eyePosition)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(pitch, 0, 0)

	-- 몸통은 yaw만 따라간다 (위치는 물리가 소유, 회전만 덮어씀)
	hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, yaw, 0)
end

local firstFrameLogged = false

function CameraController:Start()
	local player = Players.LocalPlayer
	local sensitivity = GameConfig.Camera.MouseSensitivityRadPerPixel

	InputController.LookDelta:Connect(function(delta: Vector2)
		yaw = yaw - delta.X * sensitivity
		pitch = math.clamp(pitch - delta.Y * sensitivity, -PITCH_LIMIT, PITCH_LIMIT)
	end)

	if player.Character then
		onCharacterAdded(player.Character)
	end
	player.CharacterAdded:Connect(onCharacterAdded)

	-- RenderStepped는 뷰포트가 렌더링될 때만 발화해 헤드리스 테스트 환경에서 죽는다.
	-- Heartbeat는 실기기에서도 프레임당 1회 발화하므로 여기에 건다 (1프레임 지연 허용, 폴리시 단계에서 PreRender 검토).
	RunService.Heartbeat:Connect(function(dt)
		if not firstFrameLogged then
			firstFrameLogged = true
			Log.debug(TAG, "첫 카메라 프레임")
		end
		onRenderStep(dt)
	end)
end

return CameraController
