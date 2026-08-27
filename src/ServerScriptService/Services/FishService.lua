--!strict
-- 물고기 서버 AI. 스폰/스티어링/입질 예약/후킹 후 몸싸움을 소유한다.
-- 성능 예산(<40 물리 물고기)을 위해 Landed 전까지는 물리 없이(Anchored) CFrame 갱신만 한다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)
local FishDefinitions = require(Shared.Definitions.FishDefinitions)

local CombatService = require(script.Parent.CombatService)
local FishingService = require(script.Parent.FishingService)

local TAG = "FishService"

local BITE_WINDOW_MIN = 0.4
local BITE_WINDOW_MAX = 1.2
local INTEREST_SPEED_MULT = 1.6
local BITE_REACH = 1.5 -- 찌에 이 거리 안이면 입질 시작
local REBITE_COOLDOWN = 5 -- 도주한 물고기가 다시 관심 갖기까지
local SURFACE_CLEARANCE = 1 -- 수면 아래 최소 깊이
local WALL_MARGIN = 2

-- 후킹 후 몸싸움
local REEL_SPEED = 14 -- ReelResistance로 감쇠된다
local TENSION_GAIN = 38 -- 릴링 중 초당 텐션 (FightStrength로 가중)
local TENSION_DECAY = 40 -- 릴을 놓았을 때 초당 감소
local SURGE_INTERVAL_MIN = 1.2
local SURGE_INTERVAL_MAX = 3.0
local SURGE_REEL_PENALTY = 0.25
local SURGE_TENSION_MULT = 2.2
local LAND_DISTANCE = 7 -- 플레이어와 이 거리 안이면 육지에 끌어올려진 것으로 본다
-- 릴을 놓고 방치하면 물고기가 결국 라인을 끊고 도망간다.
-- 세션이 Hooked에 영원히 갇히는 것을 막고, 포기 수단도 겸한다.
local HOOK_SLACK_LIMIT = 12

-- 착지 후 플로핑 (스펙 §20: 이 부분이 게임의 핵심 코미디 요소)
-- 클램프는 "폭주 방지" 상한이지 움직임을 억제하는 값이 아니다.
-- 각속도는 임펄스보다 지면 충돌에서 더 크게 발생한다(측정: 스핀 계수를 절반으로 줄여도 최대치는 오히려 상승).
-- 얇고 가벼운 파트의 충돌 회전은 자연스러운 결과라 억누르면 퍼덕임이 기계적으로 보인다.
local FLOP_MAX_LINEAR = 60 -- studs/s. 이 이상이면 맵을 관통하거나 날아가 버린다
local FLOP_MAX_ANGULAR = 60 -- rad/s (약 9.5회전/초). 이 이상은 물리 폭주로 본다
-- FlopPower를 그대로 delta-v로 쓰면 중력(196 studs/s²) 대비 너무 작아 제자리 진동만 한다.
-- 눈에 보이게 튀려면 최소 1스터드는 떠야 해서 배율을 둔다. 종별 차이는 데이터가 그대로 유지한다.
local FLOP_IMPULSE_SCALE = 2.2
-- 물고기 파트는 얇아서 관성모멘트가 작다. 이 값을 올리면 임펄스 한 번에 각속도 한계를 넘어버려
-- 클램프가 매 프레임 개입하고(1프레임 지연) 회전이 기계적으로 보인다. 한계 아래에 머물도록 잡는다.
local FLOP_SPIN_FACTOR = 0.09
local FLOP_FRICTION = 0.3 -- 낮아야 착지 후 미끄러진다
local FLOP_ELASTICITY = 0.45 -- 바운스
-- 들려 있을 때도 계속 퍼덕여야 한다. 제약(AlignPosition)과 싸우면서 손 안에서 버둥거리는 느낌이 나온다 (스펙 §21).
local CARRY_FLOP_SCALE = 0.55
-- 던져진 뒤 속도가 이만큼 떨어지면 착지로 본다
local THROWN_SETTLE_SPEED = 8
local THROWN_MIN_AIRTIME = 0.35
local THROWN_MAX_AIRTIME = 8
-- 피격 시 잠깐 퍼덕임이 멈춘다. 때릴 때마다 잠시 뻗는 리듬이 생겨 제압하는 느낌이 난다.
local STUN_DURATION = 0.8
-- 잡힌 만큼 수역을 다시 채운다. 없으면 물고기가 고갈되어 게임이 멈춘다.
-- 즉시 채우면 너무 쉬우니 간격을 두고 한 마리씩 보충한다.
local RESTOCK_INTERVAL = 8

-- 아직 "물에 있는" 상태들. Landed 이후는 이미 잡힌 것으로 보고 개체수에 세지 않는다.
local IN_WATER_STATES: { [string]: boolean } = {
	Swimming = true,
	Interested = true,
	Biting = true,
	Hooked = true,
}
local KILL_PLANE_Y = -50

type Fish = {
	id: string,
	speciesId: string,
	part: BasePart,
	zone: BasePart,
	state: string, -- "Swimming" | "Interested" | "Biting" | "Hooked" | "Landed"
	heading: number,
	targetDepthOffset: number, -- 수면 기준 음수 오프셋
	nextWanderAt: number,
	biteBobber: BasePart?,
	bitePlayer: Player?,
	biteUntil: number?,
	rebiteBlockedUntil: number,
	hookPlayer: Player?,
	hookBobber: BasePart?,
	nextSurgeAt: number,
	surgeUntil: number,
	slackSeconds: number, -- 릴을 놓고 있는 누적 시간
	nextFlopAt: number,
	carrier: Player?, -- 들고 있는 플레이어 (한 물고기는 동시에 한 명만)
	thrownAt: number?,
	health: number,
	stunUntil: number,
}

local FishService = {}

-- 게임플레이 이벤트. QuestService처럼 "무슨 일이 일어났는지"만 필요한 쪽이 구독한다.
-- 이렇게 해 두면 퀘스트 종류가 늘어도 이 서비스를 수정할 일이 없다 (스펙 §33).
FishService.FishCaught = Signal.new() -- (player, speciesId)
FishService.FishDefeated = Signal.new() -- (player, speciesId)

local fishes: { [string]: Fish } = {}
local bitePlans: { [BasePart]: { player: Player, at: number, fishId: string } } = {}
local rng = Random.new()

local function zoneBounds(zone: BasePart): (Vector3, Vector3)
	local half = zone.Size / 2
	return zone.Position - half, zone.Position + half
end

local function isInZone(zone: BasePart, position: Vector3): boolean
	local minB, maxB = zoneBounds(zone)
	return position.X >= minB.X and position.X <= maxB.X
		and position.Y >= minB.Y and position.Y <= maxB.Y + 0.5
		and position.Z >= minB.Z and position.Z <= maxB.Z
end

local function isInZoneHorizontal(zone: BasePart, position: Vector3): boolean
	local minB, maxB = zoneBounds(zone)
	return position.X >= minB.X and position.X <= maxB.X
		and position.Z >= minB.Z and position.Z <= maxB.Z
end

local function headingDir(heading: number): Vector3
	return Vector3.new(math.cos(heading), 0, math.sin(heading))
end

local function randomDepthOffset(zone: BasePart): number
	return -rng:NextNumber(SURFACE_CLEARANCE, math.max(SURFACE_CLEARANCE + 0.5, zone.Size.Y - 0.5))
end

local function pickSpecies(): string
	local total = 0
	for _, def in pairs(FishDefinitions) do
		total += def.SpawnWeight
	end
	local roll = rng:NextNumber(0, total)
	local lastId = nil
	for id, def in pairs(FishDefinitions) do
		lastId = id
		roll -= def.SpawnWeight
		if roll <= 0 then
			return id
		end
	end
	return lastId :: string
end

local function setFishState(fish: Fish, newState: string)
	fish.state = newState
	fish.part:SetAttribute("State", newState)
end

local function spawnFish(zone: BasePart)
	local speciesId = pickSpecies()
	local def = FishDefinitions[speciesId]
	local minB, maxB = zoneBounds(zone)

	local part = Instance.new("Part")
	part.Name = "Fish_" .. speciesId
	part.Size = def.Appearance.Size
	part.Color = def.Appearance.Color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false

	local id = HttpService:GenerateGUID(false)
	part:SetAttribute("FishId", id)
	part:SetAttribute("SpeciesId", speciesId)
	part:SetAttribute("State", "Swimming")

	local depthOffset = randomDepthOffset(zone)
	local heading = rng:NextNumber(0, math.pi * 2)
	local position = Vector3.new(
		rng:NextNumber(minB.X + WALL_MARGIN, maxB.X - WALL_MARGIN),
		maxB.Y + depthOffset,
		rng:NextNumber(minB.Z + WALL_MARGIN, maxB.Z - WALL_MARGIN))
	part.CFrame = CFrame.lookAt(position, position + headingDir(heading))
	part.Parent = workspace:FindFirstChild("Fish") or workspace

	fishes[id] = {
		id = id,
		speciesId = speciesId,
		part = part,
		zone = zone,
		state = "Swimming",
		heading = heading,
		targetDepthOffset = depthOffset,
		nextWanderAt = 0,
		rebiteBlockedUntil = 0,
		nextSurgeAt = 0,
		surgeUntil = 0,
		slackSeconds = 0,
		nextFlopAt = 0,
		health = def.Combat.Health,
		stunUntil = 0,
	}
end

-- 퍼덕임 임펄스 한 번. Landed/Carried가 같은 리듬을 공유한다.
local function applyFlop(fish: Fish, now: number, scale: number)
	local def = FishDefinitions[fish.speciesId]
	local part = fish.part
	fish.nextFlopAt = now + rng:NextNumber(def.Physics.FlopIntervalMin, def.Physics.FlopIntervalMax)
	local mass = part.AssemblyMass
	-- 위로 튀되 옆으로 삐뚤어지게 — 예측 가능한 점프가 아니라 퍼덕임이 되도록
	local dir = Vector3.new(rng:NextNumber(-0.6, 0.6), 1, rng:NextNumber(-0.6, 0.6)).Unit
	part:ApplyImpulse(dir * def.Physics.FlopPower * FLOP_IMPULSE_SCALE * scale * mass)
	local axis = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
	if axis.Magnitude > 0.001 then
		part:ApplyAngularImpulse(axis.Unit * def.Physics.FlopPower * mass * FLOP_SPIN_FACTOR * scale)
	end
end

local function clampVelocities(part: BasePart)
	local v = part.AssemblyLinearVelocity
	if v.Magnitude > FLOP_MAX_LINEAR then
		part.AssemblyLinearVelocity = v.Unit * FLOP_MAX_LINEAR
	end
	local av = part.AssemblyAngularVelocity
	if av.Magnitude > FLOP_MAX_ANGULAR then
		part.AssemblyAngularVelocity = av.Unit * FLOP_MAX_ANGULAR
	end
end

local function stepSwimming(fish: Fish, dt: number, now: number)
	local def = FishDefinitions[fish.speciesId]
	if now >= fish.nextWanderAt then
		fish.nextWanderAt = now + rng:NextNumber(0.5, 2)
		fish.heading += rng:NextNumber(-def.Movement.TurnRate, def.Movement.TurnRate)
		if rng:NextNumber() < 0.3 then
			fish.targetDepthOffset = randomDepthOffset(fish.zone)
		end
	end

	local minB, maxB = zoneBounds(fish.zone)
	local pos = fish.part.Position
	local dir = headingDir(fish.heading)
	local newPos = pos + dir * def.Movement.Speed * dt

	-- 경계 근처에서는 존 중심 쪽으로 선회
	if newPos.X < minB.X + WALL_MARGIN or newPos.X > maxB.X - WALL_MARGIN
		or newPos.Z < minB.Z + WALL_MARGIN or newPos.Z > maxB.Z - WALL_MARGIN then
		local toCenter = fish.zone.Position - pos
		fish.heading = math.atan2(toCenter.Z, toCenter.X) + rng:NextNumber(-0.5, 0.5)
		dir = headingDir(fish.heading)
		newPos = pos + dir * def.Movement.Speed * dt
	end

	local targetY = maxB.Y + fish.targetDepthOffset
	local newY = pos.Y + math.clamp(targetY - pos.Y, -2 * dt, 2 * dt)

	newPos = Vector3.new(
		math.clamp(newPos.X, minB.X + 0.5, maxB.X - 0.5),
		math.clamp(newY, minB.Y + 0.5, maxB.Y - SURFACE_CLEARANCE),
		math.clamp(newPos.Z, minB.Z + 0.5, maxB.Z - 0.5))
	fish.part.CFrame = CFrame.lookAt(newPos, newPos + dir)
end

local function abandonBite(fish: Fish)
	fish.biteBobber = nil
	fish.bitePlayer = nil
	fish.biteUntil = nil
	setFishState(fish, "Swimming")
end

local function stepInterested(fish: Fish, dt: number, now: number)
	local def = FishDefinitions[fish.speciesId]
	local bobber = fish.biteBobber
	if not bobber or bobber.Parent == nil then
		abandonBite(fish)
		return
	end

	local target = bobber.Position - Vector3.new(0, 0.6, 0)
	local pos = fish.part.Position
	local delta = target - pos
	if delta.Magnitude <= BITE_REACH then
		local player = fish.bitePlayer
		if player and FishingService.NotifyBiteStart(player) then
			setFishState(fish, "Biting")
			fish.biteUntil = now + rng:NextNumber(BITE_WINDOW_MIN, BITE_WINDOW_MAX)
			Log.debug(TAG, def.DisplayName .. " 입질 시작")
		else
			abandonBite(fish)
		end
		return
	end

	local dir = delta.Unit
	local newPos = pos + dir * def.Movement.Speed * INTEREST_SPEED_MULT * dt
	fish.heading = math.atan2(dir.Z, dir.X)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.001 then
		flatDir = headingDir(fish.heading)
	end
	fish.part.CFrame = CFrame.lookAt(newPos, newPos + flatDir.Unit)
end

local function stepBiting(fish: Fish, now: number)
	local bobber = fish.biteBobber
	local bobberGone = not bobber or bobber.Parent == nil
	if bobberGone or (fish.biteUntil and now > fish.biteUntil) then
		local player = fish.bitePlayer
		if player then
			-- 찌가 이미 사라진 경우 세션 상태가 바뀌어 있어 no-op
			FishingService.NotifyBiteEnd(player)
		end
		fish.rebiteBlockedUntil = now + REBITE_COOLDOWN
		abandonBite(fish)
		Log.debug(TAG, FishDefinitions[fish.speciesId].DisplayName .. " 입질 종료(도주)")
	end
end

local function clearHook(fish: Fish)
	fish.hookPlayer = nil
	fish.hookBobber = nil
	fish.biteBobber = nil
	fish.bitePlayer = nil
	fish.biteUntil = nil
end

-- 착지 물고기를 물리 객체로 전환한다. 여기부터가 게임의 코미디 파트.
local function beginFlopping(fish: Fish, now: number)
	local def = FishDefinitions[fish.speciesId]
	local part = fish.part
	local size = part.Size
	local volume = math.max(size.X * size.Y * size.Z, 0.001)
	-- 정의된 질량이 실제 물리 질량이 되도록 밀도를 역산한다 (Roblox 허용 범위로 클램프)
	local density = math.clamp(def.Physics.Mass / volume, 0.01, 100)
	part.CustomPhysicalProperties = PhysicalProperties.new(density, FLOP_FRICTION, FLOP_ELASTICITY, 1, 1)
	part.Anchored = false
	part.CanCollide = true
	part.CanQuery = true
	-- 보상으로 이어지는 물체라 물리 소유권은 서버가 쥔다 (스펙 §44)
	part:SetNetworkOwner(nil)
	fish.nextFlopAt = now + rng:NextNumber(def.Physics.FlopIntervalMin, def.Physics.FlopIntervalMax)
end

local function stepLanded(fish: Fish, now: number)
	local part = fish.part
	if part.Position.Y < KILL_PLANE_Y then
		part:Destroy()
		return
	end
	if now >= fish.nextFlopAt and now >= fish.stunUntil then
		applyFlop(fish, now, 1)
	end
	clampVelocities(part) -- 서버 폭주/맵 관통 방지 (스펙 §20)
end

-- 제압된 물고기. 퍼덕이지 않고 물리에 맡겨 굴러가다 멈춘다.
-- 인벤토리 회수는 Phase 8이 이어받는다.
local function stepDefeated(fish: Fish, now: number)
	local part = fish.part
	if part.Position.Y < KILL_PLANE_Y then
		part:Destroy()
		return
	end
	clampVelocities(part)
end

-- 들려 있는 동안에도 퍼덕인다. 제약과 싸우면서 손 안에서 버둥거리는 것이 이 시스템의 목적이다.
local function stepCarried(fish: Fish, now: number)
	if now >= fish.nextFlopAt and now >= fish.stunUntil then
		applyFlop(fish, now, CARRY_FLOP_SCALE)
	end
	clampVelocities(fish.part)
end

local function stepThrown(fish: Fish, now: number)
	local part = fish.part
	if part.Position.Y < KILL_PLANE_Y then
		part:Destroy()
		return
	end
	clampVelocities(part)

	local airtime = now - (fish.thrownAt or now)
	local settled = part.AssemblyLinearVelocity.Magnitude < THROWN_SETTLE_SPEED
	if (airtime > THROWN_MIN_AIRTIME and settled) or airtime > THROWN_MAX_AIRTIME then
		fish.thrownAt = nil
		fish.nextFlopAt = now
		setFishState(fish, "Landed")
	end
end

local function landFish(fish: Fish, player: Player)
	local def = FishDefinitions[fish.speciesId]
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local basePos = hrp and hrp.Position or fish.part.Position

	-- 플레이어 발밑 지면을 찾아 그 위에 올려놓는다 (물리 플로핑은 Phase 5)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter: { Instance } = { fish.part }
	if character then
		table.insert(filter, character)
	end
	local zones = workspace:FindFirstChild("FishingZones")
	if zones then
		table.insert(filter, zones)
	end
	params.FilterDescendantsInstances = filter

	local origin = basePos + Vector3.new(0, 4, 0)
	local hit = workspace:Raycast(origin, Vector3.new(0, -30, 0), params)
	local landPos = hit and (hit.Position + Vector3.new(0, fish.part.Size.Y, 0))
		or (basePos + Vector3.new(0, 1, 0))

	fish.part.CFrame = CFrame.new(landPos)
	clearHook(fish)
	setFishState(fish, "Landed")
	beginFlopping(fish, os.clock())
	FishingService.NotifyLanded(player, fish.id)
	FishService.FishCaught:Fire(player, fish.speciesId)
	Log.info(TAG, def.DisplayName .. " 착지")
end

local function stepHooked(fish: Fish, dt: number, now: number)
	local player = fish.hookPlayer
	local bobber = fish.hookBobber
	if not player or player.Parent == nil or not bobber or bobber.Parent == nil then
		return -- 세션 정리가 곧 releaseHooked를 호출한다
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local def = FishDefinitions[fish.speciesId]

	-- 서지: 물고기가 주기적으로 강하게 저항한다 (릴 감속 + 텐션 급증)
	if now >= fish.nextSurgeAt then
		fish.nextSurgeAt = now + rng:NextNumber(SURGE_INTERVAL_MIN, SURGE_INTERVAL_MAX)
		fish.surgeUntil = now + rng:NextNumber(0.4, 1.0)
	end
	local surging = now < fish.surgeUntil

	local pos = fish.part.Position
	local flat = Vector3.new(hrp.Position.X - pos.X, 0, hrp.Position.Z - pos.Z)
	local dist = flat.Magnitude
	local dir = dist > 0.01 and flat.Unit or Vector3.new(0, 0, -1)

	local reeling = FishingService.IsReeling(player)
	if reeling then
		fish.slackSeconds = 0
	else
		fish.slackSeconds += dt
		if fish.slackSeconds >= HOOK_SLACK_LIMIT then
			clearHook(fish)
			fish.rebiteBlockedUntil = now + REBITE_COOLDOWN
			setFishState(fish, "Swimming")
			FishingService.NotifyFishEscaped(player, fish.id)
			Log.debug(TAG, FishDefinitions[fish.speciesId].DisplayName .. " 라인 늘어져 도주")
			return
		end
	end

	local newPos
	if reeling then
		local reelSpeed = REEL_SPEED * (1 - def.Fishing.ReelResistance) * FishingService.GetReelPower(player)
		if surging then
			reelSpeed *= SURGE_REEL_PENALTY
		end
		newPos = pos + dir * reelSpeed * dt
	else
		local fightSpeed = def.Movement.Speed * def.Fishing.FightStrength * (surging and 2 or 1)
		newPos = pos - dir * fightSpeed * dt
	end

	-- 물 밖으로 끌려나오기 전까지는 수중 깊이를 유지한다
	local minB, maxB = zoneBounds(fish.zone)
	local y = math.clamp(pos.Y, minB.Y + 0.5, maxB.Y - SURFACE_CLEARANCE)
	newPos = Vector3.new(newPos.X, y, newPos.Z)
	fish.part.CFrame = CFrame.lookAt(newPos, newPos - dir)
	-- 찌는 물고기 바로 위 수면에 붙어 따라간다
	bobber.Position = Vector3.new(newPos.X, maxB.Y, newPos.Z)

	local tensionDelta
	if reeling then
		tensionDelta = TENSION_GAIN * (0.4 + def.Fishing.FightStrength) * (surging and SURGE_TENSION_MULT or 1) * dt
	else
		tensionDelta = -TENSION_DECAY * dt
	end
	if FishingService.AddTension(player, tensionDelta) then
		-- 라인이 끊겼다. 세션이 releaseHooked를 호출해 이미 이 물고기를 풀어준 상태.
		return
	end

	if dist <= LAND_DISTANCE or not isInZoneHorizontal(fish.zone, newPos) then
		landFish(fish, player)
	end
end

-- FishingService가 호출한다 (후킹 요청) -----------------------------------------
local function tryHook(player: Player, bobber: BasePart): string?
	for _, fish in pairs(fishes) do
		if fish.state == "Biting" and fish.bitePlayer == player and fish.biteBobber == bobber then
			fish.hookPlayer = player
			fish.hookBobber = bobber
			fish.biteUntil = nil
			fish.nextSurgeAt = os.clock() + rng:NextNumber(SURGE_INTERVAL_MIN, SURGE_INTERVAL_MAX)
			fish.surgeUntil = 0
			fish.slackSeconds = 0
			setFishState(fish, "Hooked")
			Log.debug(TAG, FishDefinitions[fish.speciesId].DisplayName .. " 후킹됨")
			return fish.id
		end
	end
	return nil
end

-- FishingService가 호출한다 (라인 끊김/재캐스트/사망/퇴장 등) ---------------------
local function releaseHooked(fishId: string, reason: string)
	local fish = fishes[fishId]
	if not fish or fish.state ~= "Hooked" then
		return
	end
	clearHook(fish)
	fish.rebiteBlockedUntil = os.clock() + REBITE_COOLDOWN
	setFishState(fish, "Swimming") -- stepSwimming이 존 안으로 되돌린다
	Log.debug(TAG, ("%s 놓침 (%s)"):format(FishDefinitions[fish.speciesId].DisplayName, reason))
end

-- 부유 중인 찌마다 입질 예약을 만들고, 시간이 되면 물고기를 보낸다
local function planBites(now: number)
	local activeBobbers: { [BasePart]: boolean } = {}
	for _, entry in ipairs(FishingService.GetFloatingBobbers()) do
		activeBobbers[entry.bobber] = true
		if not bitePlans[entry.bobber] then
			local candidates: { { fish: Fish, weight: number } } = {}
			local totalWeight = 0
			for _, fish in pairs(fishes) do
				if fish.state == "Swimming"
					and now >= fish.rebiteBlockedUntil
					and isInZone(fish.zone, entry.bobber.Position) then
					local weight = FishDefinitions[fish.speciesId].SpawnWeight
					table.insert(candidates, { fish = fish, weight = weight })
					totalWeight += weight
				end
			end
			if #candidates > 0 then
				local roll = rng:NextNumber(0, totalWeight)
				local chosen = candidates[#candidates].fish
				for _, candidate in ipairs(candidates) do
					roll -= candidate.weight
					if roll <= 0 then
						chosen = candidate.fish
						break
					end
				end
				local def = FishDefinitions[chosen.speciesId]
				bitePlans[entry.bobber] = {
					player = entry.player,
					at = now + rng:NextNumber(def.Bite.MinWait, def.Bite.MaxWait),
					fishId = chosen.id,
				}
			end
		end
	end

	for bobber, plan in pairs(bitePlans) do
		if not activeBobbers[bobber] or bobber.Parent == nil then
			bitePlans[bobber] = nil
		elseif now >= plan.at then
			bitePlans[bobber] = nil
			local fish = fishes[plan.fishId]
			if fish and fish.state == "Swimming" then
				setFishState(fish, "Interested")
				fish.biteBobber = bobber
				fish.bitePlayer = plan.player
				Log.debug(TAG, FishDefinitions[fish.speciesId].DisplayName .. " 관심")
			end
		end
	end
end

local nextRestockAt = 0

-- 수역별로 물에 있는 물고기 수를 세고 부족하면 한 마리 보충한다.
local function restock(now: number)
	if now < nextRestockAt then
		return
	end
	nextRestockAt = now + RESTOCK_INTERVAL

	local folder = workspace:FindFirstChild("FishingZones")
	if not folder then
		return
	end
	for _, zone in ipairs(folder:GetChildren()) do
		if zone:IsA("BasePart") then
			local target = zone:GetAttribute("FishPopulation")
			if typeof(target) == "number" then
				local alive = 0
				for _, fish in pairs(fishes) do
					if fish.zone == zone and IN_WATER_STATES[fish.state] then
						alive += 1
					end
				end
				if alive < target then
					spawnFish(zone)
					Log.debug(TAG, ("%s 보충 (%d/%d)"):format(zone.Name, alive + 1, target))
				end
			end
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	restock(now)
	planBites(now)
	for id, fish in pairs(fishes) do
		if fish.part.Parent == nil then
			fishes[id] = nil
		elseif fish.state == "Swimming" then
			stepSwimming(fish, dt, now)
		elseif fish.state == "Interested" then
			stepInterested(fish, dt, now)
		elseif fish.state == "Biting" then
			stepBiting(fish, now)
		elseif fish.state == "Hooked" then
			stepHooked(fish, dt, now)
		elseif fish.state == "Landed" then
			stepLanded(fish, now)
		elseif fish.state == "Carried" then
			stepCarried(fish, now)
		elseif fish.state == "Thrown" then
			stepThrown(fish, now)
		elseif fish.state == "Defeated" then
			stepDefeated(fish, now)
		end
	end
end

-- CarryService 연동 API -------------------------------------------------------
-- 물고기 상태와 소유권은 여기가 단일 진실이다. CarryService는 제약/입력만 소유하고
-- 상태 전이는 반드시 이 API를 통한다.

local function findFishByPart(part: BasePart): Fish?
	local id = part:GetAttribute("FishId")
	if typeof(id) ~= "string" then
		return nil
	end
	local fish = fishes[id]
	if fish and fish.part == part then
		return fish
	end
	return nil
end

-- 잡기 가능 여부를 판정하고 성공 시 Carried로 전이한다.
-- 이미 누가 들고 있으면 실패한다 — 한 물고기가 두 명에게 잡히면 보상이 복제될 수 있다.
function FishService.TryGrab(player: Player, part: BasePart): (string?, string?)
	local fish = findFishByPart(part)
	if not fish then
		return nil, "InvalidTarget"
	end
	-- 살아서 퍼덕이든 제압되었든 집을 수 있다 (스펙의 Land → Grab → Defeat → Store 흐름)
	if fish.state ~= "Landed" and fish.state ~= "Thrown" and fish.state ~= "Defeated" then
		return nil, "NotGrabbable"
	end
	if fish.carrier ~= nil then
		return nil, "AlreadyCarried"
	end
	fish.carrier = player
	fish.thrownAt = nil
	fish.nextFlopAt = os.clock()
	setFishState(fish, "Carried")
	Log.debug(TAG, ("%s를 %s가 집어 들었다"):format(FishDefinitions[fish.speciesId].DisplayName, player.Name))
	return fish.id, nil
end

-- 놓기/던지기 공통. thrown이면 Thrown 상태로, 아니면 바로 Landed로 되돌린다.
function FishService.ReleaseCarry(fishId: string, thrown: boolean)
	local fish = fishes[fishId]
	if not fish or fish.state ~= "Carried" then
		return
	end
	fish.carrier = nil
	local now = os.clock()
	if thrown then
		fish.thrownAt = now
		setFishState(fish, "Thrown")
	else
		fish.nextFlopAt = now
		setFishState(fish, "Landed")
	end
end

function FishService.GetCarriedPart(fishId: string): BasePart?
	local fish = fishes[fishId]
	if fish and fish.state == "Carried" then
		return fish.part
	end
	return nil
end

function FishService.GetDisplayName(fishId: string): string?
	local fish = fishes[fishId]
	return fish and FishDefinitions[fish.speciesId].DisplayName or nil
end

-- InventoryService 연동 API ---------------------------------------------------
-- 스펙이 명시적으로 금지하는 것: 같은 보상 물고기가 월드와 인벤토리에 동시에 존재하는 것.
-- 그래서 회수와 재생성은 반드시 이 두 함수만 거치고, 둘 다 fishes 테이블을 먼저 조작한다.

export type FishRecord = {
	id: string,
	speciesId: string,
	defeated: boolean,
}

-- 월드에서 완전히 제거하고 기록을 돌려준다. 이미 회수된 물고기는 nil을 반환한다.
function FishService.ConsumeForInventory(fishId: string, player: Player): FishRecord?
	local fish = fishes[fishId]
	if not fish then
		return nil -- 이미 누군가 회수했다
	end
	-- 제압된 물고기만 가방에 들어간다 (스펙의 Grab → Defeat → Store 순서)
	if fish.state ~= "Defeated" then
		return nil
	end
	if fish.carrier ~= nil and fish.carrier ~= player then
		return nil -- 남이 들고 있다
	end

	-- 테이블에서 먼저 지운다. 같은 프레임의 중복 요청이 같은 물고기를 두 번 가져갈 수 없다.
	fishes[fishId] = nil
	local record: FishRecord = {
		id = fish.id,
		speciesId = fish.speciesId,
		defeated = true,
	}
	fish.part:Destroy()
	Log.debug(TAG, ("%s 회수 → 가방"):format(FishDefinitions[fish.speciesId].DisplayName))
	return record
end

-- 가방에서 꺼내 월드에 되돌린다. 같은 Id가 이미 월드에 있으면 거부한다(복제 방지).
function FishService.SpawnFromRecord(record: FishRecord, position: Vector3): BasePart?
	if fishes[record.id] then
		Log.warn(TAG, "이미 월드에 있는 물고기를 다시 꺼내려 함: " .. record.id)
		return nil
	end
	local def = FishDefinitions[record.speciesId]
	if not def then
		return nil
	end

	local part = Instance.new("Part")
	part.Name = "Fish_" .. record.speciesId
	part.Size = def.Appearance.Size
	local base = def.Appearance.Color
	part.Color = record.defeated and Color3.new(base.R * 0.45, base.G * 0.45, base.B * 0.45) or base
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = true
	part.CanQuery = true
	part.Position = position
	part:SetAttribute("FishId", record.id)
	part:SetAttribute("SpeciesId", record.speciesId)
	part:SetAttribute("State", "Defeated")
	part.Parent = workspace:FindFirstChild("Fish") or workspace

	local zone = workspace:FindFirstChild("FishingZones")
	local anyZone = zone and zone:FindFirstChildWhichIsA("BasePart")
	local fish: Fish = {
		id = record.id,
		speciesId = record.speciesId,
		part = part,
		zone = anyZone or part, -- Defeated는 존을 쓰지 않지만 타입을 채운다
		state = "Defeated",
		heading = 0,
		targetDepthOffset = -1,
		nextWanderAt = 0,
		rebiteBlockedUntil = math.huge,
		nextSurgeAt = 0,
		surgeUntil = 0,
		slackSeconds = 0,
		nextFlopAt = math.huge,
		health = 0,
		stunUntil = 0,
	}
	fishes[record.id] = fish

	local volume = math.max(part.Size.X * part.Size.Y * part.Size.Z, 0.001)
	part.CustomPhysicalProperties =
		PhysicalProperties.new(math.clamp(def.Physics.Mass / volume, 0.01, 100), FLOP_FRICTION, FLOP_ELASTICITY, 1, 1)
	part:SetNetworkOwner(nil)
	return part
end

-- CombatService 연동 API ------------------------------------------------------

-- 때릴 수 있는 대상인지. 물속 물고기와 남이 들고 있는 물고기는 제외한다.
local ATTACKABLE_STATES: { [string]: boolean } = {
	Landed = true,
	Thrown = true,
}

function FishService.FindAttackable(part: BasePart): (string?, Vector3?)
	local fish = findFishByPart(part)
	if not fish or not ATTACKABLE_STATES[fish.state] then
		return nil, nil
	end
	return fish.id, fish.part.Position
end

-- 데미지는 서버가 정의에서 읽은 값만 쓴다. 클라이언트가 보낸 수치는 어디에도 들어오지 않는다.
-- 반환: 명중 여부, 제압 여부
function FishService.ApplyDamage(fishId: string, damage: number, knockback: Vector3, attacker: Player?): (boolean, boolean)
	local fish = fishes[fishId]
	if not fish or not ATTACKABLE_STATES[fish.state] then
		return false, false
	end
	local part = fish.part
	local now = os.clock()

	fish.health -= damage
	fish.stunUntil = now + STUN_DURATION
	if knockback.Magnitude > 0.01 then
		part:ApplyImpulse(knockback * part.AssemblyMass)
	end

	if fish.health <= 0 then
		fish.health = 0
		fish.thrownAt = nil
		-- 제압된 물고기는 색을 어둡게 해 살아있는 개체와 구분한다 (플레이스홀더 시각)
		local base = FishDefinitions[fish.speciesId].Appearance.Color
		part.Color = Color3.new(base.R * 0.45, base.G * 0.45, base.B * 0.45)
		setFishState(fish, "Defeated")
		if attacker then
			FishService.FishDefeated:Fire(attacker, fish.speciesId)
		end
		Log.info(TAG, FishDefinitions[fish.speciesId].DisplayName .. " 제압됨")
		return true, true
	end

	Log.debug(TAG, ("%s 맞음 (남은 HP %.0f)"):format(FishDefinitions[fish.speciesId].DisplayName, fish.health))
	return true, false
end

function FishService:Start()
	FishingService.SetHookHandler(tryHook)
	FishingService.SetFishReleaseHandler(releaseHooked)

	-- 공격 대상으로 자신을 등록한다. CombatService는 물고기를 따로 알지 못한다.
	CombatService.RegisterDamageable({
		GetFolder = function()
			return workspace:FindFirstChild("Fish")
		end,
		Resolve = function(part: BasePart): string?
			local id = FishService.FindAttackable(part)
			return id
		end,
		ApplyDamage = function(id: string, damage: number, knockback: Vector3, attacker: Player)
			return FishService.ApplyDamage(id, damage, knockback, attacker)
		end,
	})

	local folder = workspace:FindFirstChild("FishingZones")
	if folder then
		for _, zone in ipairs(folder:GetChildren()) do
			if zone:IsA("BasePart") then
				local population = zone:GetAttribute("FishPopulation")
				if typeof(population) == "number" then
					for _ = 1, population do
						spawnFish(zone)
					end
				end
			end
		end
	end
	local count = 0
	for _ in pairs(fishes) do
		count += 1
	end
	Log.info(TAG, ("물고기 %d마리 스폰"):format(count))
	RunService.Heartbeat:Connect(step)
end

return FishService
