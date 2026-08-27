--!strict
-- 통화(Shells)와 판매. 스펙 §32가 요구하는 순서를 그대로 지킨다:
--   검증 → 가치 계산 → 아이템 제거 → 현금 지급 → 거래 기록
-- 현금을 먼저 주고 아이템을 나중에 지우면 중간에 실패했을 때 복제가 된다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)
local FishDefinitions = require(Shared.Definitions.FishDefinitions)

local ShopDefinitions = require(Shared.Definitions.ShopDefinitions)

local FishService = require(script.Parent.FishService)
local InventoryService = require(script.Parent.InventoryService)
local LoadoutService = require(script.Parent.LoadoutService)
local PlayerDataService = require(script.Parent.PlayerDataService)

local TAG = "EconomyService"

local STARTING_CASH = 0
local SELL_RANGE = 16
local SELL_COOLDOWN = 0.25
local SHOP_RANGE = 16
local PURCHASE_COOLDOWN = 0.4

type Transaction = { speciesId: string, value: number }

local EconomyService = {}

-- 게임플레이 이벤트. QuestService가 구독한다.
EconomyService.FishSold = Signal.new() -- (player, speciesId, value)

local cash: { [Player]: number } = {}
local lastSellAt: { [Player]: number } = {}
local lastPurchaseAt: { [Player]: number } = {}
local transactions: { [Player]: { Transaction } } = {}
local remotes: {
	SellRequest: RemoteEvent,
	SellResult: RemoteEvent,
	CashChanged: RemoteEvent,
	PurchaseRequest: RemoteEvent,
	PurchaseResult: RemoteEvent,
}

local function getCash(player: Player): number
	local amount = cash[player]
	if amount == nil then
		amount = STARTING_CASH
		cash[player] = amount
	end
	return amount
end

local function publishCash(player: Player)
	remotes.CashChanged:FireClient(player, getCash(player))
	PlayerDataService.MarkDirty(player)
end

-- 가치 계산. 트릭 배수(스펙 §25~26)와 변종 배수가 붙을 자리를 여기 한 곳으로 모아 둔다.
local function computeValue(record: FishService.FishRecord): number
	local def = FishDefinitions[record.speciesId]
	if not def then
		return 0
	end
	local value = def.BaseValue
	-- TODO(Phase 후반): 변종 배수, 트릭 배수(최대 5배 상한, 스펙 §26)
	return math.max(1, math.floor(value))
end

local function findStation(name: string): BasePart?
	local folder = workspace:FindFirstChild("Interactables")
	if not folder then
		return nil
	end
	local station = folder:FindFirstChild(name)
	return (station and station:IsA("BasePart")) and station or nil
end

local function getAliveCharacter(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return nil
	end
	return hrp
end

-- 슬롯 하나를 판다. 반환: 거래 기록 또는 nil.
-- 여기가 원자 구간이다. 아이템을 먼저 소비하고, 성공했을 때만 현금을 더한다.
local function sellSlot(player: Player, index: number): Transaction?
	local record = InventoryService.TakeSlot(player, index)
	if not record then
		return nil -- 이미 팔렸거나 빈 슬롯
	end
	local value = computeValue(record)
	cash[player] = getCash(player) + value
	local entry: Transaction = { speciesId = record.speciesId, value = value }
	table.insert(transactions[player], entry)
	EconomyService.FishSold:Fire(player, record.speciesId, value)
	return entry
end

local function onSellRequest(player: Player, slotIndex: any)
	local now = os.clock()
	if now - (lastSellAt[player] or -math.huge) < SELL_COOLDOWN then
		return
	end
	lastSellAt[player] = now

	local hrp = getAliveCharacter(player)
	if not hrp then
		return
	end
	local station = findStation("SellStation")
	if not station then
		return
	end
	if (hrp.Position - station.Position).Magnitude > SELL_RANGE then
		return -- 판매대에서 멀다
	end

	transactions[player] = transactions[player] or {}
	local sold: { Transaction } = {}
	local total = 0

	if typeof(slotIndex) == "number" then
		local index = math.floor(slotIndex)
		if index >= 1 and index <= InventoryService.GetSlotCount() then
			local entry = sellSlot(player, index)
			if entry then
				table.insert(sold, entry)
				total += entry.value
			end
		end
	else
		-- 인자가 없거나 숫자가 아니면 전부 판매
		for index = 1, InventoryService.GetSlotCount() do
			local entry = sellSlot(player, index)
			if entry then
				table.insert(sold, entry)
				total += entry.value
			end
		end
	end

	if #sold == 0 then
		return
	end

	publishCash(player)
	remotes.SellResult:FireClient(player, sold, total)
	Log.info(TAG, ("%s 판매 %d마리 +%d Shells (보유 %d)"):format(player.Name, #sold, total, getCash(player)))
end

-- 구매. 판매와 같은 원칙: 차감이 먼저, 지급이 나중.
-- 지급을 먼저 하고 차감이 실패하면 공짜로 얻게 된다.
local function onPurchaseRequest(player: Player, toolId: any)
	local now = os.clock()
	if now - (lastPurchaseAt[player] or -math.huge) < PURCHASE_COOLDOWN then
		return
	end
	lastPurchaseAt[player] = now

	local function fail(reason: string)
		remotes.PurchaseResult:FireClient(player, false, toolId, reason)
	end

	if typeof(toolId) ~= "string" then
		return
	end
	local entry = ShopDefinitions.ById[toolId]
	if not entry then
		return fail("NotForSale")
	end

	local hrp = getAliveCharacter(player)
	if not hrp then
		return
	end
	local station = findStation("ShopStation")
	if not station then
		return fail("NoStation")
	end
	if (hrp.Position - station.Position).Magnitude > SHOP_RANGE then
		return fail("TooFar")
	end

	if LoadoutService.Owns(player, toolId) then
		return fail("AlreadyOwned")
	end
	local balance = getCash(player)
	if balance < entry.Price then
		return fail("NotEnoughCash")
	end

	-- 차감 먼저
	cash[player] = balance - entry.Price
	-- 그다음 지급. Grant가 false면 이미 갖고 있었다는 뜻이므로 차감을 되돌린다.
	if not LoadoutService.Grant(player, toolId) then
		cash[player] = balance
		return fail("AlreadyOwned")
	end

	publishCash(player)
	remotes.PurchaseResult:FireClient(player, true, toolId, nil)
	Log.info(TAG, ("%s 구매: %s -%d Shells (잔액 %d)"):format(player.Name, toolId, entry.Price, getCash(player)))
end

-- 판매 외의 경로로 통화를 지급한다 (퀘스트 보상 등).
-- 지급 자체는 단순하지만, 중복 지급 방지는 호출하는 쪽 책임이다.
function EconomyService.AddCash(player: Player, amount: number, reason: string)
	if amount <= 0 then
		return
	end
	cash[player] = getCash(player) + math.floor(amount)
	publishCash(player)
	Log.info(TAG, ("%s +%d Shells (%s, 보유 %d)"):format(player.Name, math.floor(amount), reason, getCash(player)))
end

function EconomyService.GetCash(player: Player): number
	return getCash(player)
end

function EconomyService.GetTransactions(player: Player): { Transaction }
	return transactions[player] or {}
end

function EconomyService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Economy")
	remotes = {
		SellRequest = folder:WaitForChild("SellRequest") :: RemoteEvent,
		SellResult = folder:WaitForChild("SellResult") :: RemoteEvent,
		CashChanged = folder:WaitForChild("CashChanged") :: RemoteEvent,
		PurchaseRequest = folder:WaitForChild("PurchaseRequest") :: RemoteEvent,
		PurchaseResult = folder:WaitForChild("PurchaseResult") :: RemoteEvent,
	}
end

function EconomyService:Start()
	-- 저장 항목 등록. EconomyService는 DataStore를 전혀 모른다.
	PlayerDataService.RegisterSection("Cash", {
		Default = function()
			return STARTING_CASH
		end,
		Serialize = function(player: Player)
			return getCash(player)
		end,
		Apply = function(player: Player, value: any)
			cash[player] = typeof(value) == "number" and math.max(0, math.floor(value)) or STARTING_CASH
			publishCash(player)
		end,
	})

	remotes.SellRequest.OnServerEvent:Connect(onSellRequest)
	remotes.PurchaseRequest.OnServerEvent:Connect(onPurchaseRequest)
	Players.PlayerAdded:Connect(function(player)
		transactions[player] = {}
		publishCash(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		cash[player] = nil
		lastSellAt[player] = nil
		lastPurchaseAt[player] = nil
		transactions[player] = nil
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		transactions[player] = transactions[player] or {}
		publishCash(player)
	end
end

return EconomyService
