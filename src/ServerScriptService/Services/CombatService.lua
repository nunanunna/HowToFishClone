--!strict
-- 공격 판정. 클라이언트는 조준 정보만 보내고 데미지·쿨다운·사거리·대상 유효성은 전부 서버가 정한다 (스펙 §24).
-- 목표는 FPS가 아니라 물리 코미디다. 넉백이 데미지보다 중요한 도구도 있다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local ToolDefinitions = require(Shared.Definitions.ToolDefinitions)

local FishService = require(script.Parent.FishService)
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

local CombatService = {}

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

-- 근접: 원뿔 안에서 가장 가까운 공격 가능 물고기
local function findMeleeTarget(origin: Vector3, direction: Vector3, def): (BasePart?)
	local fishFolder = workspace:FindFirstChild("Fish")
	if not fishFolder then
		return nil
	end
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, part in ipairs(fishFolder:GetChildren()) do
		if part:IsA("BasePart") then
			local delta = part.Position - origin
			local distance = delta.Magnitude
			if distance > 0.01 and distance <= def.Combat.Range and distance < bestDistance then
				local aimed = math.acos(math.clamp(delta.Unit:Dot(direction), -1, 1)) <= def.Combat.ConeAngle
				if aimed or distance <= def.Combat.Range * MELEE_NEAR_FRACTION then
					local fishId = FishService.FindAttackable(part)
					if fishId then
						best, bestDistance = part, distance
					end
				end
			end
		end
	end
	return best
end

-- 원거리: 좁은 원뿔 안에서 가장 가까운 물고기를 고르고, 벽에 막히지 않았는지 따로 확인한다.
-- 순수 레이캐스트로 하면 퍼덕이는 작은 물고기를 사실상 맞힐 수 없다.
local function findRangedTarget(character: Model, origin: Vector3, direction: Vector3, def): (BasePart?)
	local fishFolder = workspace:FindFirstChild("Fish")
	if not fishFolder then
		return nil
	end
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, part in ipairs(fishFolder:GetChildren()) do
		if part:IsA("BasePart") then
			local delta = part.Position - origin
			local distance = delta.Magnitude
			if distance > 0.01 and distance <= def.Combat.Range and distance < bestDistance then
				if math.acos(math.clamp(delta.Unit:Dot(direction), -1, 1)) <= def.Combat.ConeAngle then
					if FishService.FindAttackable(part) then
						best, bestDistance = part, distance
					end
				end
			end
		end
	end
	if not best then
		return nil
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
		return nil
	end
	return best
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

	local targetPart
	if def.Kind == "Ranged" then
		targetPart = findRangedTarget(character, origin, dir, def)
	else
		targetPart = findMeleeTarget(origin, dir, def)
	end

	if not targetPart then
		remotes.AttackResult:FireClient(player, false, nil)
		return
	end

	local fishId = FishService.FindAttackable(targetPart)
	if not fishId then
		remotes.AttackResult:FireClient(player, false, nil)
		return
	end

	local knockback = (dir + Vector3.yAxis * def.Combat.KnockUp).Unit * def.Combat.Knockback
	local hit, defeated = FishService.ApplyDamage(fishId, def.Combat.Damage, knockback, player)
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
