--!strict
-- 낚시 서버 권위 로직. 차지 시간 계측, 캐스트 검증, 찌 물리/부유/수명을 전부 서버가 소유한다.
-- 클라이언트는 ChargeStart / CastRelease(방향) 요청만 보낸다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local RodDefinitions = require(Shared.Definitions.RodDefinitions)

local TAG = "FishingService"

local BOBBER_TIMEOUT_SECONDS = 15 -- 입질 시스템(Phase 3) 전까지의 임시 회수 시간
local KILL_PLANE_Y = -50
local MIN_POWER = 0.15 -- 탭 캐스트도 최소한은 날아가게

type Session = {
	state: string, -- "Idle" | "Charging" | "BobberFlying" | "BobberFloating"
	rodId: string,
	chargeStartedAt: number?,
	lastCastAt: number,
	bobber: BasePart?,
	floatingSince: number?,
}

local FishingService = {}

local sessions: { [Player]: Session } = {}
local remotes: { ChargeStart: RemoteEvent, CastRelease: RemoteEvent, StateChanged: RemoteEvent }

local function getSession(player: Player): Session
	local session = sessions[player]
	if not session then
		session = { state = "Idle", rodId = "BasicRod", lastCastAt = -math.huge }
		sessions[player] = session
	end
	return session
end

local function setState(player: Player, session: Session, newState: string)
	session.state = newState
	remotes.StateChanged:FireClient(player, newState)
	Log.debug(TAG, player.Name .. " → " .. newState)
end

local function destroyBobber(session: Session)
	if session.bobber then
		session.bobber:Destroy()
		session.bobber = nil
	end
	session.floatingSince = nil
end

-- FishingZones 아래 BasePart의 AABB로 수역 판정. 반환: (물속 여부, 수면 Y)
local function isInWater(position: Vector3): (boolean, number?)
	local folder = workspace:FindFirstChild("FishingZones")
	if not folder then
		return false, nil
	end
	for _, zone in ipairs(folder:GetChildren()) do
		if zone:IsA("BasePart") then
			local half = zone.Size / 2
			local rel = zone.CFrame:PointToObjectSpace(position)
			if math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z then
				return true, zone.Position.Y + half.Y
			end
		end
	end
	return false, nil
end

local function onChargeStart(player: Player)
	local session = getSession(player)
	local rod = RodDefinitions[session.rodId]
	if not rod then
		return
	end
	-- 쿨다운 중에는 회수 포함 아무것도 하지 않는다 (쿨다운 중 재차지로 찌만 날리는 사고 방지)
	if os.clock() - session.lastCastAt < rod.CastCooldownSeconds then
		return
	end
	-- 찌가 나가 있으면 회수 후 새 차지 허용 (릴링은 Phase 4)
	if session.state == "BobberFlying" or session.state == "BobberFloating" or session.state == "Biting" then
		destroyBobber(session)
		setState(player, session, "Idle")
	end
	if session.state ~= "Idle" then
		return
	end
	session.chargeStartedAt = os.clock()
	setState(player, session, "Charging")
end

local function onCastRelease(player: Player, direction: any)
	local session = getSession(player)
	if session.state ~= "Charging" or not session.chargeStartedAt then
		return
	end
	local rod = RodDefinitions[session.rodId]

	-- 방향 검증: Vector3, NaN/0 벡터 거부. 크기는 서버에서 정규화한다.
	if typeof(direction) ~= "Vector3" then
		return
	end
	if direction.Magnitude ~= direction.Magnitude or direction.Magnitude < 0.01 then
		return
	end
	local dir = direction.Unit

	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		session.chargeStartedAt = nil
		setState(player, session, "Idle")
		return
	end

	-- 파워는 서버가 계측한 홀드 시간으로만 계산 (클라이언트 값 신뢰 금지)
	local held = os.clock() - session.chargeStartedAt
	local power01 = math.clamp(held / rod.CastPower.MaxChargeSeconds, MIN_POWER, 1)
	session.chargeStartedAt = nil
	session.lastCastAt = os.clock()

	local bobber = Instance.new("Part")
	bobber.Name = "Bobber_" .. player.UserId
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.8, 0.8, 0.8)
	bobber.Color = Color3.fromRGB(230, 60, 60)
	bobber.Material = Enum.Material.SmoothPlastic
	bobber.Position = head.Position + dir * 2
	bobber:SetAttribute("OwnerUserId", player.UserId)
	bobber.Parent = workspace:FindFirstChild("Runtime") or workspace
	-- 보상으로 이어질 수 있는 물리 객체는 서버 소유 고정
	bobber:SetNetworkOwner(nil)
	bobber.AssemblyLinearVelocity = dir * (rod.CastPower.Forward * power01)
		+ Vector3.yAxis * (rod.CastPower.Vertical * power01)

	session.bobber = bobber
	setState(player, session, "BobberFlying")
end

local function stepBobbers()
	for player, session in pairs(sessions) do
		local bobber = session.bobber
		if bobber then
			local rod = RodDefinitions[session.rodId]
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?

			local tooFar = hrp ~= nil and (bobber.Position - hrp.Position).Magnitude > rod.MaxLineDistance
			if tooFar or bobber.Position.Y < KILL_PLANE_Y then
				destroyBobber(session)
				setState(player, session, "Idle")
			elseif session.state == "BobberFlying" then
				local inWater, surfaceY = isInWater(bobber.Position)
				if inWater and surfaceY then
					bobber.Anchored = true
					bobber.CanCollide = false
					bobber.Position = Vector3.new(bobber.Position.X, surfaceY, bobber.Position.Z)
					session.floatingSince = os.clock()
					setState(player, session, "BobberFloating")
				end
			elseif session.state == "BobberFloating" then
				if session.floatingSince and os.clock() - session.floatingSince > BOBBER_TIMEOUT_SECONDS then
					destroyBobber(session)
					setState(player, session, "Idle")
				end
			end
		end
	end
end

-- FishService 연동 API ---------------------------------------------------------

-- 부유 중(입질 대기)인 찌 목록
function FishingService.GetFloatingBobbers(): { { player: Player, bobber: BasePart } }
	local list = {}
	for player, session in pairs(sessions) do
		if session.state == "BobberFloating" and session.bobber then
			table.insert(list, { player = player, bobber = session.bobber })
		end
	end
	return list
end

-- 물고기 입질 시작. 세션이 입질 가능 상태일 때만 true.
function FishingService.NotifyBiteStart(player: Player): boolean
	local session = sessions[player]
	if not session or session.state ~= "BobberFloating" then
		return false
	end
	setState(player, session, "Biting")
	return true
end

-- 입질 종료(후킹 실패/물고기 도주). 찌는 부유 유지.
function FishingService.NotifyBiteEnd(player: Player)
	local session = sessions[player]
	if session and session.state == "Biting" then
		setState(player, session, "BobberFloating")
	end
end

function FishingService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Fishing")
	remotes = {
		ChargeStart = folder:WaitForChild("ChargeStart") :: RemoteEvent,
		CastRelease = folder:WaitForChild("CastRelease") :: RemoteEvent,
		StateChanged = folder:WaitForChild("StateChanged") :: RemoteEvent,
	}
end

function FishingService:Start()
	remotes.ChargeStart.OnServerEvent:Connect(onChargeStart)
	remotes.CastRelease.OnServerEvent:Connect(onCastRelease)
	RunService.Heartbeat:Connect(stepBobbers)
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			destroyBobber(session)
		end
		sessions[player] = nil
	end)
end

return FishingService
