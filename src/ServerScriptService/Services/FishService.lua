--!strict
-- 물고기 서버 AI. 스폰/스티어링/입질 예약을 소유한다.
-- 성능 예산(<40 물리 물고기)을 위해 Hooked/Landed 전까지는 물리 없이(Anchored) CFrame 갱신만 한다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local FishDefinitions = require(Shared.Definitions.FishDefinitions)

local FishingService = require(script.Parent.FishingService)

local TAG = "FishService"

local BITE_WINDOW_MIN = 0.4
local BITE_WINDOW_MAX = 1.2
local INTEREST_SPEED_MULT = 1.6
local BITE_REACH = 1.5 -- 찌에 이 거리 안이면 입질 시작
local REBITE_COOLDOWN = 5 -- 도주한 물고기가 다시 관심 갖기까지
local SURFACE_CLEARANCE = 1 -- 수면 아래 최소 깊이
local WALL_MARGIN = 2

type Fish = {
	id: string,
	speciesId: string,
	part: BasePart,
	zone: BasePart,
	state: string, -- "Swimming" | "Interested" | "Biting"
	heading: number,
	targetDepthOffset: number, -- 수면 기준 음수 오프셋
	nextWanderAt: number,
	biteBobber: BasePart?,
	bitePlayer: Player?,
	biteUntil: number?,
	rebiteBlockedUntil: number,
}

local FishService = {}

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
	}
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

local function step(dt: number)
	local now = os.clock()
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
		end
	end
end

function FishService:Start()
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
