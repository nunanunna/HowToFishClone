--!strict
-- 낚시 세션 서버 권위 로직. 차지 계측, 캐스트 검증, 찌 물리/부유/수명, 후킹 판정, 라인 텐션을 소유한다.
-- 클라이언트는 요청만 보낸다: ChargeStart / CastRelease(방향) / HookAttempt / ReelStart / ReelStop.
--
-- 물고기 자체의 이동·상태는 FishService가 소유한다. 순환 require를 피하려고
-- FishService가 이쪽에 핸들러를 등록하는 방향(SetHookHandler/SetFishReleaseHandler)으로만 연결한다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local RodDefinitions = require(Shared.Definitions.RodDefinitions)

local LoadoutService = require(script.Parent.LoadoutService)

local TAG = "FishingService"

local BOBBER_TIMEOUT_SECONDS = 30 -- 입질 대기 최댓값(LongEel 11초)보다 넉넉해야 한다
local CAST_FLIGHT_TIMEOUT = 6 -- 물에 못 닿은 찌(육지 낙하)가 세션을 붙잡지 않게 한다
local KILL_PLANE_Y = -50
local MIN_POWER = 0.15 -- 탭 캐스트도 최소한은 날아가게
local TENSION_SNAP = 100
local TENSION_SEND_INTERVAL = 0.1

type Session = {
	state: string, -- "Idle" | "Charging" | "BobberFlying" | "BobberFloating" | "Biting" | "Hooked"
	rodId: string,
	chargeStartedAt: number?,
	lastCastAt: number,
	bobber: BasePart?,
	flyingSince: number?,
	floatingSince: number?,
	hookedFishId: string?,
	reeling: boolean,
	tension: number,
	lastTensionSentAt: number,
}

local FishingService = {}

local sessions: { [Player]: Session } = {}
local remotes: {
	ChargeStart: RemoteEvent,
	CastRelease: RemoteEvent,
	StateChanged: RemoteEvent,
	HookAttempt: RemoteEvent,
	ReelStart: RemoteEvent,
	ReelStop: RemoteEvent,
	TensionChanged: RemoteEvent,
}

-- FishService가 등록한다
local hookHandler: ((player: Player, bobber: BasePart) -> string?)? = nil
local fishReleaseHandler: ((fishId: string, reason: string) -> ())? = nil

local function getSession(player: Player): Session
	local session = sessions[player]
	if not session then
		session = {
			state = "Idle",
			rodId = "BasicRod",
			lastCastAt = -math.huge,
			reeling = false,
			tension = 0,
			lastTensionSentAt = 0,
		}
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
	session.flyingSince = nil
	session.floatingSince = nil
end

-- 물고기 소유권을 FishService로 되돌린다. 재진입을 막으려고 참조를 먼저 끊는다.
local function releaseFish(session: Session, reason: string)
	local fishId = session.hookedFishId
	session.hookedFishId = nil
	session.reeling = false
	session.tension = 0
	if fishId and fishReleaseHandler then
		fishReleaseHandler(fishId, reason)
	end
end

local function resetToIdle(player: Player, session: Session, reason: string)
	releaseFish(session, reason)
	destroyBobber(session)
	if session.state ~= "Idle" then
		remotes.TensionChanged:FireClient(player, 0)
		Log.debug(TAG, ("%s 세션 종료 사유=%s"):format(player.Name, reason))
		setState(player, session, "Idle")
	end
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
	-- 낚싯대를 들고 있어야 캐스트할 수 있다. 장착 상태의 진실은 LoadoutService에 있다.
	local equipped = LoadoutService.GetEquippedDefinition(player)
	if not equipped or equipped.Kind ~= "Rod" or not RodDefinitions[equipped.Id] then
		return
	end
	session.rodId = equipped.Id
	local rod = RodDefinitions[session.rodId]
	if not rod then
		return
	end
	-- 쿨다운 중에는 회수 포함 아무것도 하지 않는다 (쿨다운 중 재차지로 찌만 날리는 사고 방지)
	if os.clock() - session.lastCastAt < rod.CastCooldownSeconds then
		return
	end
	-- 진행 중인 낚시가 있으면 포기하고 새로 시작한다
	if session.state ~= "Idle" and session.state ~= "Charging" then
		resetToIdle(player, session, "Recast")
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
	session.flyingSince = os.clock()
	setState(player, session, "BobberFlying")
end

local function onHookAttempt(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	-- 입질 창 밖의 후킹은 아무 일도 일어나지 않는다 (스팸해도 이득 없음)
	if session.state ~= "Biting" then
		return
	end
	local bobber = session.bobber
	if not bobber or not hookHandler then
		return
	end
	local fishId = hookHandler(player, bobber)
	if fishId then
		session.hookedFishId = fishId
		session.tension = 0
		session.reeling = false
		setState(player, session, "Hooked")
	else
		-- 판정 직전에 물고기가 떠난 경우
		setState(player, session, "BobberFloating")
	end
end

local function onReelStart(player: Player)
	local session = sessions[player]
	if session and session.state == "Hooked" then
		session.reeling = true
	end
end

local function onReelStop(player: Player)
	local session = sessions[player]
	if session then
		session.reeling = false
	end
end

local function stepSessions()
	local now = os.clock()
	for player, session in pairs(sessions) do
		if session.state ~= "Idle" then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid == nil or humanoid.Health <= 0 then
				resetToIdle(player, session, "PlayerDown")
				continue
			end
			-- 낚시 도중 낚싯대를 내리면 진행 중인 낚시는 포기된다
			local equipped = LoadoutService.GetEquippedDefinition(player)
			if not equipped or equipped.Kind ~= "Rod" then
				resetToIdle(player, session, "Unequipped")
				continue
			end

			local bobber = session.bobber
			if bobber then
				local rod = RodDefinitions[session.rodId]
				local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local tooFar = hrp ~= nil and (bobber.Position - hrp.Position).Magnitude > rod.MaxLineDistance

				if tooFar then
					resetToIdle(player, session, "LineTooLong")
				elseif bobber.Position.Y < KILL_PLANE_Y then
					resetToIdle(player, session, "OutOfBounds")
				elseif session.state == "BobberFlying" then
					local inWater, surfaceY = isInWater(bobber.Position)
					if inWater and surfaceY then
						bobber.Anchored = true
						bobber.CanCollide = false
						bobber.Position = Vector3.new(bobber.Position.X, surfaceY, bobber.Position.Z)
						session.flyingSince = nil
						session.floatingSince = now
						setState(player, session, "BobberFloating")
					elseif session.flyingSince and now - session.flyingSince > CAST_FLIGHT_TIMEOUT then
						-- 물에 못 닿았다 (육지 낙하 등). 세션을 놓아준다.
						resetToIdle(player, session, "MissedWater")
					end
				elseif session.state == "BobberFloating" then
					if session.floatingSince and now - session.floatingSince > BOBBER_TIMEOUT_SECONDS then
						resetToIdle(player, session, "Timeout")
					end
				end
				-- Biting / Hooked 상태의 이동은 FishService가 소유한다
			end
		end
	end
end

-- FishService 연동 API ---------------------------------------------------------

function FishingService.SetHookHandler(fn: (player: Player, bobber: BasePart) -> string?)
	hookHandler = fn
end

function FishingService.SetFishReleaseHandler(fn: (fishId: string, reason: string) -> ())
	fishReleaseHandler = fn
end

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

-- 입질 종료(후킹 실패/물고기 도주). 찌는 부유 유지하되 대기 시간을 다시 센다.
function FishingService.NotifyBiteEnd(player: Player)
	local session = sessions[player]
	if session and session.state == "Biting" then
		session.floatingSince = os.clock()
		setState(player, session, "BobberFloating")
	end
end

function FishingService.IsReeling(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.state == "Hooked" and session.reeling
end

-- 현재 세션이 쓰는 낚싯대의 릴링 배수. 좋은 낚싯대가 더 빨리 감는다.
function FishingService.GetReelPower(player: Player): number
	local session = sessions[player]
	local rod = session and RodDefinitions[session.rodId]
	return rod and rod.ReelPower or 1
end

-- 텐션 가감. 100 도달 시 라인이 끊기고 세션이 정리되며 true를 반환한다.
function FishingService.AddTension(player: Player, delta: number): boolean
	local session = sessions[player]
	if not session or session.state ~= "Hooked" then
		return false
	end
	session.tension = math.clamp(session.tension + delta, 0, TENSION_SNAP)

	local now = os.clock()
	if now - session.lastTensionSentAt >= TENSION_SEND_INTERVAL then
		session.lastTensionSentAt = now
		remotes.TensionChanged:FireClient(player, session.tension)
	end

	if session.tension >= TENSION_SNAP then
		resetToIdle(player, session, "LineSnap")
		return true
	end
	return false
end

-- 물고기가 스스로 도망쳤다(라인이 늘어진 채 방치 등). FishService가 이미 물고기를 되돌린 상태.
function FishingService.NotifyFishEscaped(player: Player, fishId: string)
	local session = sessions[player]
	if not session or session.hookedFishId ~= fishId then
		return
	end
	session.hookedFishId = nil
	session.reeling = false
	session.tension = 0
	destroyBobber(session)
	remotes.TensionChanged:FireClient(player, 0)
	setState(player, session, "Idle")
end

-- 물고기가 육지에 도달했다. 물고기 소유권은 FishService가 유지하고 세션만 정리한다.
function FishingService.NotifyLanded(player: Player, fishId: string)
	local session = sessions[player]
	if not session or session.hookedFishId ~= fishId then
		return
	end
	session.hookedFishId = nil
	session.reeling = false
	session.tension = 0
	destroyBobber(session)
	remotes.TensionChanged:FireClient(player, 0)
	setState(player, session, "Idle")
end

function FishingService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Fishing")
	remotes = {
		ChargeStart = folder:WaitForChild("ChargeStart") :: RemoteEvent,
		CastRelease = folder:WaitForChild("CastRelease") :: RemoteEvent,
		StateChanged = folder:WaitForChild("StateChanged") :: RemoteEvent,
		HookAttempt = folder:WaitForChild("HookAttempt") :: RemoteEvent,
		ReelStart = folder:WaitForChild("ReelStart") :: RemoteEvent,
		ReelStop = folder:WaitForChild("ReelStop") :: RemoteEvent,
		TensionChanged = folder:WaitForChild("TensionChanged") :: RemoteEvent,
	}
end

function FishingService:Start()
	remotes.ChargeStart.OnServerEvent:Connect(onChargeStart)
	remotes.CastRelease.OnServerEvent:Connect(onCastRelease)
	remotes.HookAttempt.OnServerEvent:Connect(onHookAttempt)
	remotes.ReelStart.OnServerEvent:Connect(onReelStart)
	remotes.ReelStop.OnServerEvent:Connect(onReelStop)
	RunService.Heartbeat:Connect(stepSessions)
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			releaseFish(session, "PlayerLeft")
			destroyBobber(session)
		end
		sessions[player] = nil
	end)
end

return FishingService
