--!strict
-- 가방. 스펙이 명시적으로 금지하는 것은 "같은 물고기가 월드와 인벤토리에 동시에 존재하는 것"이다.
-- 그래서 이 서비스는 물고기를 직접 만들거나 지우지 않고, FishService의
-- ConsumeForInventory / SpawnFromRecord 두 함수만 통해 소유권을 옮긴다.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local FishDefinitions = require(Shared.Definitions.FishDefinitions)

local CarryService = require(script.Parent.CarryService)
local FishService = require(script.Parent.FishService)
local PlayerDataService = require(script.Parent.PlayerDataService)

local TAG = "InventoryService"

local SLOT_COUNT = 4 -- 스펙 §31의 시작 용량. Fish Bag 강화는 Phase 10.
local STORE_RANGE = 12
local STORE_COOLDOWN = 0.3
local DROP_DISTANCE = 4

type Slots = { FishService.FishRecord? }

local InventoryService = {}

local inventories: { [Player]: Slots } = {}
local lastStoreAt: { [Player]: number } = {}
local remotes: {
	StoreRequest: RemoteEvent,
	DropFromInventory: RemoteEvent,
	InventoryChanged: RemoteEvent,
}

local function getSlots(player: Player): Slots
	local slots = inventories[player]
	if not slots then
		slots = table.create(SLOT_COUNT)
		inventories[player] = slots
	end
	return slots
end

-- 클라이언트에 보낼 표시용 요약. 서버 내부 기록을 그대로 보내지 않는다.
local function publish(player: Player)
	PlayerDataService.MarkDirty(player)
	local slots = getSlots(player)
	local view = {}
	for i = 1, SLOT_COUNT do
		local record = slots[i]
		if record then
			local def = FishDefinitions[record.speciesId]
			view[i] = { SpeciesId = record.speciesId, DisplayName = def and def.DisplayName or record.speciesId }
		end
	end
	remotes.InventoryChanged:FireClient(player, view, SLOT_COUNT)
end

local function findFreeSlot(slots: Slots): number?
	for i = 1, SLOT_COUNT do
		if slots[i] == nil then
			return i
		end
	end
	return nil
end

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

-- 들고 있는 물고기가 우선, 없으면 근처의 제압된 물고기
local function pickTargetFishId(player: Player, hrp: BasePart): string?
	local carried = CarryService.GetCarriedFishId(player)
	if carried then
		return carried
	end
	local fishFolder = workspace:FindFirstChild("Fish")
	if not fishFolder then
		return nil
	end
	local bestId: string? = nil
	local bestDistance = math.huge
	for _, part in ipairs(fishFolder:GetChildren()) do
		if part:IsA("BasePart") and part:GetAttribute("State") == "Defeated" then
			local distance = (part.Position - hrp.Position).Magnitude
			if distance <= STORE_RANGE and distance < bestDistance then
				local id = part:GetAttribute("FishId")
				if typeof(id) == "string" then
					bestId, bestDistance = id, distance
				end
			end
		end
	end
	return bestId
end

local function onStoreRequest(player: Player)
	local now = os.clock()
	if now - (lastStoreAt[player] or -math.huge) < STORE_COOLDOWN then
		return
	end
	lastStoreAt[player] = now

	local _character, hrp = getAliveCharacter(player)
	if not hrp then
		return
	end
	local slots = getSlots(player)
	local slotIndex = findFreeSlot(slots)
	if not slotIndex then
		return -- 가방이 꽉 찼다
	end

	local fishId = pickTargetFishId(player, hrp)
	if not fishId then
		return
	end

	-- 들고 있었다면 제약을 먼저 걷는다. 파트가 파괴된 뒤에 정리하면 잔여물이 남는다.
	if CarryService.GetCarriedFishId(player) == fishId then
		CarryService.ForceRelease(player)
	end

	-- 여기서 월드의 물고기가 사라지고 기록만 남는다. 실패하면 아무것도 바뀌지 않는다.
	local record = FishService.ConsumeForInventory(fishId, player)
	if not record then
		return
	end

	slots[slotIndex] = record
	publish(player)
	Log.debug(TAG, ("%s 가방 %d번에 저장: %s"):format(player.Name, slotIndex, record.speciesId))
end

local function onDropFromInventory(player: Player, slotIndex: any)
	if typeof(slotIndex) ~= "number" then
		return
	end
	slotIndex = math.floor(slotIndex)
	if slotIndex < 1 or slotIndex > SLOT_COUNT then
		return
	end
	local slots = getSlots(player)
	local record = slots[slotIndex]
	if not record then
		return
	end
	local _character, hrp = getAliveCharacter(player)
	if not hrp then
		return
	end

	-- 슬롯을 먼저 비운다. 스폰이 실패해도 기록이 남아 중복 생성되는 일이 없도록.
	slots[slotIndex] = nil
	local dropPosition = hrp.Position + hrp.CFrame.LookVector * DROP_DISTANCE + Vector3.new(0, 1, 0)
	local part = FishService.SpawnFromRecord(record, dropPosition)
	if not part then
		-- 스폰이 거부되면 기록을 되돌린다 (물고기를 잃지 않게)
		slots[slotIndex] = record
	end
	publish(player)
end

function InventoryService.GetSlots(player: Player): Slots
	return getSlots(player)
end

-- EconomyService 연동 ---------------------------------------------------------

-- 슬롯을 비우고 기록을 넘긴다. 판매의 "아이템 소비" 단계다.
-- 슬롯을 먼저 비우므로 같은 물고기를 두 번 팔 수 없다 (스펙 §32).
function InventoryService.TakeSlot(player: Player, index: number): FishService.FishRecord?
	local slots = getSlots(player)
	local record = slots[index]
	if not record then
		return nil
	end
	slots[index] = nil
	publish(player)
	return record
end

function InventoryService.GetSlotCount(): number
	return SLOT_COUNT
end

function InventoryService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Inventory")
	remotes = {
		StoreRequest = folder:WaitForChild("StoreRequest") :: RemoteEvent,
		DropFromInventory = folder:WaitForChild("DropFromInventory") :: RemoteEvent,
		InventoryChanged = folder:WaitForChild("InventoryChanged") :: RemoteEvent,
	}
end

function InventoryService:Start()
	PlayerDataService.RegisterSection("Inventory", {
		Default = function()
			return {}
		end,
		Serialize = function(player: Player)
			local slots = getSlots(player)
			local out = {}
			for i = 1, SLOT_COUNT do
				local record = slots[i]
				if record then
					-- FishId도 함께 저장한다. 같은 물고기가 월드에 다시 나타나는 것을
					-- SpawnFromRecord가 Id로 막기 때문에 Id를 잃으면 그 보호가 사라진다.
					out[tostring(i)] = { Id = record.id, SpeciesId = record.speciesId, Defeated = record.defeated }
				end
			end
			return out
		end,
		Apply = function(player: Player, value: any)
			local slots = getSlots(player)
			for i = 1, SLOT_COUNT do
				slots[i] = nil
			end
			if typeof(value) == "table" then
				for i = 1, SLOT_COUNT do
					local saved = value[tostring(i)]
					if typeof(saved) == "table" and typeof(saved.SpeciesId) == "string"
						and FishDefinitions[saved.SpeciesId] then
						slots[i] = {
							id = typeof(saved.Id) == "string" and saved.Id or HttpService:GenerateGUID(false),
							speciesId = saved.SpeciesId,
							defeated = saved.Defeated ~= false,
						}
					end
				end
			end
			publish(player)
		end,
	})

	remotes.StoreRequest.OnServerEvent:Connect(onStoreRequest)
	remotes.DropFromInventory.OnServerEvent:Connect(onDropFromInventory)
	Players.PlayerAdded:Connect(publish)
	Players.PlayerRemoving:Connect(function(player)
		inventories[player] = nil
		lastStoreAt[player] = nil
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		publish(player)
	end
end

return InventoryService
