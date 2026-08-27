--!strict
-- 공격 판정. 클라이언트는 조준 정보만 보내고 데미지·쿨다운·사거리·대상 유효성은 전부 서버가 정한다 (스펙 §24).
-- 목표는 FPS가 아니라 물리 코미디다. 넉백이 데미지보다 중요한 도구도 있다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local ToolDefinitions = require(Shared.Definitions.ToolDefinitions)

local LoadoutService = require(script.Parent.LoadoutService)

local TAG = "CombatService"

-- 클라이언트가 보낸 origin이 실제 캐릭터에서 이만큼 이상 떨어져 있으면 거부한다.
-- (임의 좌표로 맵 반대편을 때리는 것을 막는다)
local MAX_ORIGIN_DRIFT = 12
local ORIGIN_HEIGHT_TOLERANCE = 6
-- 근접 무기를 휘두를 때 발치의 대상은 조준과 무관하게 맞는다.
-- 눈높이에서 지면의 물고기를 보는 각도가 원뿔을 넘어서, 원뿔만 쓰면 바로 앞 물고기를 못 때린다.
-- (잡기에서 겪은 것과 같은 문제)
local MELEE_NEAR_FRACTION = 0.7

-- 공격 대상 제공자. 물고기든 보스든 "때릴 수 있는 것"을 여기에 등록한다.
-- CombatService는 무엇이 등록되는지 모르고, 등록하는 쪽은 서로를 모른다.
-- 이렇게 해야 새 대상이 생겨도 이 서비스를 수정하지 않는다 (순환 require도 피한다).
export type Damageable = {
	GetFolder: () -> Instance?,
	-- 그 파트가 지금 공격 가능하면 식별자를 반환한다. 아니면 nil.
	Resolve: (part: BasePart) -> string?,
	-- 반환: 명중 여부, 처치 여부
	ApplyDamage: (id: string, damage: number, knockback: Vector3, attacker: Player) -> (boolean, boolean),
}

local CombatService = {}

local damageables: { Damageable } = {}

function CombatService.RegisterDamageable(provider: Damageable)
	table.insert(damageables, provider)
end

local lastAttackAt: { [Player]: number } = {}
local remotes: { RequestAttack: RemoteEvent, AttackResult: RemoteEvent }

local function getAliveCharacter(player: Player): (Model?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return nil, nil
	end
	return character, hrp
end

-- 파트 표면까지의 거리. 중심까지 재면 큰 대상(보스 반지름 6.5)은
-- 표면에 붙어 서도 근접 무기 사거리(9)를 넘어 영원히 맞지 않는다.
local function surfaceDistance(part: BasePart, origin: Vector3): number
	local localPoint = part.CFrame:PointToObjectSpace(origin)
	local half = part.Size / 2
	local clamped = Vector3.new(
		math.clamp(localPoint.X, -half.X, half.X),
		math.clamp(localPoint.Y, -half.Y, half.Y),
		math.clamp(localPoint.Z, -half.Z, half.Z))
	return (part.CFrame:PointToWorldSpace(clamped) - origin).Magnitude
end

-- 등록된 모든 제공자를 순회하며 조건에 맞는 후보를 찾는다.
-- 사거리는 표면 기준, 조준 각도는 중심 방향 기준으로 판단한다.
local function findTarget(origin: Vector3, maxRange: number, accept): (BasePart?, Damageable?, string?)
	local bestPart: BasePart? = nil
	local bestProvider: Damageable? = nil
	local bestId: string? = nil
	local bestDistance = math.huge

	for _, provider in ipairs(damageables) do
		local folder = provider.GetFolder()
		if folder then
			for _, part in ipairs(folder:GetChildren()) do
				if part:IsA("BasePart") then
					local delta = part.Position - origin
					local distance = surfaceDistance(part, origin)
					if delta.Magnitude > 0.01 and distance <= maxRange and distance < bestDistance then
						if accept(delta, distance) then
							local id = provider.Resolve(part)
							if id then
								bestPart, bestProvider, bestId, bestDistance = part, provider, id, distance
							end
						end
					end
				end
			end
		end
	end
	return bestPart, bestProvider, bestId
end

-- 근접: 원뿔 안, 또는 사거리의 일정 비율 안이면 조준 무관
local function findMeleeTarget(origin: Vector3, direction: Vector3, def)
	return findTarget(origin, def.Combat.Range, function(delta: Vector3, distance: number)
		local aimed = math.acos(math.clamp(delta.Unit:Dot(direction), -1, 1)) <= def.Combat.ConeAngle
		return aimed or distance <= def.Combat.Range * MELEE_NEAR_FRACTION
	end)
end

-- 원거리: 좁은 원뿔 안에서 가장 가까운 물고기를 고르고, 벽에 막히지 않았는지 따로 확인한다.
-- 순수 레이캐스트로 하면 퍼덕이는 작은 물고기를 사실상 맞힐 수 없다.
local function findRangedTarget(character: Model, origin: Vector3, direction: Vector3, def)
	local best, provider, id = findTarget(origin, def.Combat.Range, function(delta: Vector3)
		return math.acos(math.clamp(delta.Unit:Dot(direction), -1, 1)) <= def.Combat.ConeAngle
	end)
	if not best then
		return nil, nil, nil
	end

	-- 벽 뒤의 물고기는 맞출 수 없다 (수역은 투과 대상이라 제외)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter: { Instance } = { character, best }
	local zones = workspace:FindFirstChild("FishingZones")
	if zones then
		table.insert(filter, zones)
	end
	params.FilterDescendantsInstances = filter
	local blocker = workspace:Raycast(origin, best.Position - origin, params)
	if blocker and (blocker.Position - best.Position).Magnitude > 2 then
		return nil, nil, nil
	end
	return best, provider, id
end

local function onRequestAttack(player: Player, origin: any, direction: any)
	-- 인자 검증
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if origin.Magnitude ~= origin.Magnitude or direction.Magnitude ~= direction.Magnitude then
		return -- NaN
	end
	if direction.Magnitude < 0.01 then
		return
	end
	local dir = direction.Unit

	-- 장착 도구가 무기인지, 소유하는지 (둘 다 서버 상태에서 읽는다)
	local def = LoadoutService.GetEquippedDefinition(player)
	if not def or not def.Combat or def.Kind == "Rod" then
		return
	end
	if not LoadoutService.Owns(player, def.Id) then
		return
	end

	local character, hrp = getAliveCharacter(player)
	if not character or not hrp then
		return
	end

	-- 쿨다운은 서버 시계로만 판단한다
	local now = os.clock()
	if now - (lastAttackAt[player] or -math.huge) < def.Combat.Cooldown then
		return
	end

	-- origin이 실제 캐릭터 위치와 동떨어져 있으면 조작된 좌표다
	local flatDrift = Vector3.new(origin.X - hrp.Position.X, 0, origin.Z - hrp.Position.Z).Magnitude
	if flatDrift > MAX_ORIGIN_DRIFT or math.abs(origin.Y - hrp.Position.Y) > ORIGIN_HEIGHT_TOLERANCE then
		Log.warn(TAG, ("%s의 공격 origin이 캐릭터에서 %.1f 벗어나 거부"):format(player.Name, flatDrift))
		return
	end

	lastAttackAt[player] = now

	local targetPart, provider, targetId
	if def.Kind == "Ranged" then
		targetPart, provider, targetId = findRangedTarget(character, origin, dir, def)
	else
		targetPart, provider, targetId = findMeleeTarget(origin, dir, def)
	end

	if not targetPart or not provider or not targetId then
		remotes.AttackResult:FireClient(player, false, nil)
		return
	end

	local knockback = (dir + Vector3.yAxis * def.Combat.KnockUp).Unit * def.Combat.Knockback
	local hit, defeated = provider.ApplyDamage(targetId, def.Combat.Damage, knockback, player)
	remotes.AttackResult:FireClient(player, hit, hit and targetPart.Position or nil)
	if defeated then
		Log.debug(TAG, ("%s가 %s로 제압"):format(player.Name, def.DisplayName))
	end
end

function CombatService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Combat")
	remotes = {
		RequestAttack = folder:WaitForChild("RequestAttack") :: RemoteEvent,
		AttackResult = folder:WaitForChild("AttackResult") :: RemoteEvent,
	}
end

function CombatService:Start()
	remotes.RequestAttack.OnServerEvent:Connect(onRequestAttack)
	Players.PlayerRemoving:Connect(function(player)
		lastAttackAt[player] = nil
	end)
end

return CombatService
