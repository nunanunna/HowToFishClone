--!strict
-- 들기/놓기/던지기. 물리 제약과 입력 검증을 소유한다.
-- 물고기의 상태·소유권은 FishService가 단일 진실이고, 여기서는 그 API만 호출한다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)

local FishService = require(script.Parent.FishService)

local TAG = "CarryService"

local GRAB_RANGE = 12
local CARRY_OFFSET = Vector3.new(0, 1, -3) -- 몸통 기준 앞쪽. 카메라 yaw를 HRP가 따라가므로 보는 방향 앞이 된다
local GRAB_COOLDOWN = 0.25
local LOS_TOLERANCE = 2 -- 시야 판정 허용 오차 (지면에 붙은 물체 대응)

-- 손에 붙잡는 힘. 물고기 질량(1~3) 대비 넉넉하되 강체 고정은 아니다.
local ALIGN_MAX_FORCE = 25000
local ALIGN_RESPONSIVENESS = 25
local ORIENT_MAX_TORQUE = 6000
-- 낮을수록 손 안에서 헐겁게 흔들린다. 스펙 §21이 요구하는 "어설프게 움직이는 물체" 느낌.
local ORIENT_RESPONSIVENESS = 10

local THROW_MAX_CHARGE = 1.0
local THROW_MIN_SPEED = 35
local THROW_MAX_SPEED = 95
local THROW_LIFT = 0.22 -- 살짝 위로 실어 포물선이 되게

type Carry = {
	fishId: string,
	part: BasePart,
	handAttachment: Attachment,
	gripAttachment: Attachment,
	alignPosition: AlignPosition,
	alignOrientation: AlignOrientation,
	previousCanCollide: boolean,
	chargeStartedAt: number?,
	lastGrabAt: number,
}

local CarryService = {}

local carries: { [Player]: Carry } = {}
local lastGrabAttempt: { [Player]: number } = {}
local remotes: {
	GrabRequest: RemoteEvent,
	DropRequest: RemoteEvent,
	ThrowCharge: RemoteEvent,
	ThrowRelease: RemoteEvent,
	CarryChanged: RemoteEvent,
}

local function getAliveCharacter(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, hrp, humanoid
end

-- 벽 너머의 물체를 집지 못하게 한다
local function hasLineOfSight(character: Model, target: BasePart): boolean
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return false
	end
	local delta = target.Position - head.Position
	if delta.Magnitude < 0.1 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(head.Position, delta, params)
	if hit == nil or hit.Instance == target then
		return true -- 아무것도 안 맞았거나(가장자리 통과) 대상 자신을 맞췄다
	end
	-- 지면에 붙어 퍼덕이는 물고기는 비스듬히 보면 바닥이 먼저 맞는다.
	-- 맞은 지점이 대상 바로 옆이면 가려진 것이 아니라고 본다. 벽 뒤 물체는 여전히 걸러진다.
	return (hit.Position - target.Position).Magnitude <= LOS_TOLERANCE
end

local function detach(player: Player, carry: Carry)
	carry.alignPosition:Destroy()
	carry.alignOrientation:Destroy()
	carry.gripAttachment:Destroy()
	carry.handAttachment:Destroy()
	if carry.part.Parent then
		carry.part.CanCollide = carry.previousCanCollide
	end
	carries[player] = nil
	remotes.CarryChanged:FireClient(player, nil)
end

local function releaseCarry(player: Player, thrown: boolean)
	local carry = carries[player]
	if not carry then
		return nil
	end
	local part = carry.part
	detach(player, carry)
	FishService.ReleaseCarry(carry.fishId, thrown)
	return part
end

local function onGrabRequest(player: Player, target: any)
	-- 이미 들고 있으면 새로 잡지 않는다 (한 번에 하나)
	if carries[player] then
		return
	end
	local now = os.clock()
	if now - (lastGrabAttempt[player] or -math.huge) < GRAB_COOLDOWN then
		return
	end
	lastGrabAttempt[player] = now

	if typeof(target) ~= "Instance" or not target:IsA("BasePart") then
		return
	end
	local fishFolder = workspace:FindFirstChild("Fish")
	if not fishFolder or not target:IsDescendantOf(fishFolder) then
		return
	end

	local character, hrp = getAliveCharacter(player)
	if not character or not hrp then
		return
	end
	if (target.Position - hrp.Position).Magnitude > GRAB_RANGE then
		return
	end
	if not hasLineOfSight(character, target) then
		return
	end

	local fishId = FishService.TryGrab(player, target)
	if not fishId then
		return
	end

	local handAttachment = Instance.new("Attachment")
	handAttachment.Name = "CarryAnchor"
	handAttachment.Position = CARRY_OFFSET
	handAttachment.Parent = hrp

	local gripAttachment = Instance.new("Attachment")
	gripAttachment.Name = "CarryGrip"
	gripAttachment.Parent = target

	local alignPosition = Instance.new("AlignPosition")
	alignPosition.Attachment0 = gripAttachment
	alignPosition.Attachment1 = handAttachment
	alignPosition.MaxForce = ALIGN_MAX_FORCE
	alignPosition.Responsiveness = ALIGN_RESPONSIVENESS
	alignPosition.RigidityEnabled = false
	alignPosition.ApplyAtCenterOfMass = true
	alignPosition.Parent = target

	local alignOrientation = Instance.new("AlignOrientation")
	alignOrientation.Attachment0 = gripAttachment
	alignOrientation.Attachment1 = handAttachment
	alignOrientation.MaxTorque = ORIENT_MAX_TORQUE
	alignOrientation.Responsiveness = ORIENT_RESPONSIVENESS
	alignOrientation.RigidityEnabled = false
	alignOrientation.Parent = target

	local previousCanCollide = target.CanCollide
	-- 들고 있는 동안 몸통과 충돌하면 플레이어가 밀려 조작이 망가진다. 던질 때 되돌린다.
	target.CanCollide = false

	carries[player] = {
		fishId = fishId,
		part = target,
		handAttachment = handAttachment,
		gripAttachment = gripAttachment,
		alignPosition = alignPosition,
		alignOrientation = alignOrientation,
		previousCanCollide = previousCanCollide,
		lastGrabAt = now,
	}
	remotes.CarryChanged:FireClient(player, FishService.GetDisplayName(fishId))
end

local function onDropRequest(player: Player)
	releaseCarry(player, false)
end

local function onThrowCharge(player: Player)
	local carry = carries[player]
	if carry then
		carry.chargeStartedAt = os.clock()
	end
end

local function onThrowRelease(player: Player, direction: any)
	local carry = carries[player]
	if not carry or not carry.chargeStartedAt then
		return
	end
	-- 방향 검증: Vector3, NaN/영벡터 거부. 크기는 서버가 정규화한다.
	if typeof(direction) ~= "Vector3" then
		return
	end
	if direction.Magnitude ~= direction.Magnitude or direction.Magnitude < 0.01 then
		return
	end
	local dir = direction.Unit

	-- 파워는 서버가 계측한 홀드 시간으로만 결정한다 (클라이언트 값 신뢰 금지)
	local held = os.clock() - carry.chargeStartedAt
	local power01 = math.clamp(held / THROW_MAX_CHARGE, 0, 1)
	local speed = THROW_MIN_SPEED + (THROW_MAX_SPEED - THROW_MIN_SPEED) * power01

	local part = releaseCarry(player, true)
	if not part then
		return
	end
	local launch = (dir + Vector3.yAxis * THROW_LIFT).Unit * speed
	part.AssemblyLinearVelocity = launch
	Log.debug(TAG, ("%s 던짐 파워=%.2f 속도=%.0f"):format(player.Name, power01, speed))
end

-- 들고 있던 대상이 사라지거나, 플레이어가 죽거나, 너무 멀어지면 자동으로 놓는다
local function stepCarries()
	for player, carry in pairs(carries) do
		local character, hrp = getAliveCharacter(player)
		if carry.part.Parent == nil then
			detach(player, carry)
		elseif not character or not hrp then
			releaseCarry(player, false)
		elseif (carry.part.Position - hrp.Position).Magnitude > GRAB_RANGE * 2 then
			-- 제약이 붙어 있으면 보통 벌어지지 않는다. 물리 이상에 대한 안전망.
			Log.warn(TAG, player.Name .. "의 운반 대상이 너무 멀어져 해제")
			releaseCarry(player, false)
		end
	end
end

-- InventoryService 연동 -------------------------------------------------------

function CarryService.GetCarriedFishId(player: Player): string?
	local carry = carries[player]
	return carry and carry.fishId or nil
end

-- 가방에 넣기 직전에 제약을 걷어낸다. 파트를 파괴하기 전에 호출해야 잔여 제약이 남지 않는다.
function CarryService.ForceRelease(player: Player)
	releaseCarry(player, false)
end

function CarryService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Interaction")
	remotes = {
		GrabRequest = folder:WaitForChild("GrabRequest") :: RemoteEvent,
		DropRequest = folder:WaitForChild("DropRequest") :: RemoteEvent,
		ThrowCharge = folder:WaitForChild("ThrowCharge") :: RemoteEvent,
		ThrowRelease = folder:WaitForChild("ThrowRelease") :: RemoteEvent,
		CarryChanged = folder:WaitForChild("CarryChanged") :: RemoteEvent,
	}
end

function CarryService:Start()
	remotes.GrabRequest.OnServerEvent:Connect(onGrabRequest)
	remotes.DropRequest.OnServerEvent:Connect(onDropRequest)
	remotes.ThrowCharge.OnServerEvent:Connect(onThrowCharge)
	remotes.ThrowRelease.OnServerEvent:Connect(onThrowRelease)
	RunService.Heartbeat:Connect(stepCarries)
	Players.PlayerRemoving:Connect(function(player)
		releaseCarry(player, false)
		lastGrabAttempt[player] = nil
	end)
end

return CarryService
