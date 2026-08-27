--!strict
-- 들기/놓기/던지기 입력. 대상 선택(레이캐스트)만 클라이언트가 하고,
-- 거리·시야·상태·소유권 검증과 던지기 파워는 전부 서버가 판정한다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)

local InputController = require(script.Parent.InputController)

local TAG = "InteractionController"

local GRAB_RANGE = 12 -- 서버 값과 맞춰 둔다. 어차피 서버가 다시 검증한다.
-- 퍼덕이며 돌아다니는 작은 물고기를 픽셀 단위로 조준하게 하면 조작이 괴롭다.
-- 정조준이 빗나가면 이 원뿔 안에서 가장 가까운 물고기를 고른다. 검증은 여전히 서버가 한다.
local GRAB_CONE = math.rad(55)
-- 발치의 물고기는 조준과 무관하게 집힌다. 눈높이 1.5에서 지면의 물고기를 보는 각도는
-- 5스터드 거리에서도 40도를 넘어서, 원뿔만으로는 바로 앞 물고기를 못 집는다.
local GRAB_NEAR_DISTANCE = 7

local InteractionController = {}

-- 들고 있는 대상의 표시명 (없으면 nil)
InteractionController.Carrying = nil :: string?
InteractionController.CarryChanged = Signal.new()

function InteractionController.IsCarrying(): boolean
	return InteractionController.Carrying ~= nil
end

local function findTarget(): BasePart?
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local fishFolder = workspace:FindFirstChild("Fish")
	if not camera or not character or not fishFolder then
		return nil
	end
	-- 1) 정확히 조준한 대상이 있으면 그것
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local origin = camera.CFrame.Position
	local look = camera.CFrame.LookVector
	local hit = workspace:Raycast(origin, look * GRAB_RANGE, params)
	if hit and hit.Instance:IsDescendantOf(fishFolder) then
		return hit.Instance
	end

	-- 2) 조준 원뿔 안에서 가장 가까운 잡을 수 있는 물고기
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, part in ipairs(fishFolder:GetChildren()) do
		if part:IsA("BasePart") then
			local fishState = part:GetAttribute("State")
			if fishState == "Landed" or fishState == "Thrown" then
				local delta = part.Position - origin
				local distance = delta.Magnitude
				if distance > 0.01 and distance <= GRAB_RANGE and distance < bestDistance then
					local aimed = math.acos(math.clamp(delta.Unit:Dot(look), -1, 1)) <= GRAB_CONE
					if aimed or distance <= GRAB_NEAR_DISTANCE then
						best, bestDistance = part, distance
					end
				end
			end
		end
	end
	return best
end

function InteractionController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Interaction")
	local grabRequest = folder:WaitForChild("GrabRequest") :: RemoteEvent
	local dropRequest = folder:WaitForChild("DropRequest") :: RemoteEvent
	local throwCharge = folder:WaitForChild("ThrowCharge") :: RemoteEvent
	local throwRelease = folder:WaitForChild("ThrowRelease") :: RemoteEvent
	local carryChanged = folder:WaitForChild("CarryChanged") :: RemoteEvent

	local charging = false

	local interact = InputController.GetAction("Interact")
	interact.Began:Connect(function()
		if InteractionController.IsCarrying() then
			dropRequest:FireServer()
		else
			local target = findTarget()
			if target then
				grabRequest:FireServer(target)
			end
		end
	end)

	local primary = InputController.GetAction("PrimaryAction")
	primary.Began:Connect(function()
		if not InteractionController.IsCarrying() then
			return
		end
		charging = true
		throwCharge:FireServer()
	end)
	primary.Ended:Connect(function()
		if not charging then
			return
		end
		charging = false
		local camera = workspace.CurrentCamera
		if camera then
			throwRelease:FireServer(camera.CFrame.LookVector)
		end
	end)

	carryChanged.OnClientEvent:Connect(function(displayName: string?)
		InteractionController.Carrying = displayName
		InteractionController.CarryChanged:Fire(displayName)
		if displayName == nil then
			charging = false
		end
		Log.debug(TAG, displayName and ("들었다: " .. displayName) or "놓았다")
	end)
end

return InteractionController
