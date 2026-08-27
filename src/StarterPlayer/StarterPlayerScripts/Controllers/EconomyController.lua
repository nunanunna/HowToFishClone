--!strict
-- 판매 입력과 보유 통화 보관. 가치 계산과 거리 검증은 전부 서버.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)
local ShopDefinitions = require(Shared.Definitions.ShopDefinitions)

local InputController = require(script.Parent.InputController)
local LoadoutController = require(script.Parent.LoadoutController)

local TAG = "EconomyController"

-- 판매대 근처인지 힌트를 띄우기 위한 클라이언트측 판단. 실제 판정은 서버가 한다.
local NEAR_STATION_RANGE = 16

local EconomyController = {}

EconomyController.Cash = 0
EconomyController.CashChanged = Signal.new()
EconomyController.NearSellStation = false
EconomyController.NearShopStation = false
EconomyController.NearStationChanged = Signal.new()

-- 상점에서 살 다음 품목 (아직 없는 것 중 첫 번째). 목록 UI 대신 G 한 번으로 사게 한다.
EconomyController.ShopOffer = nil :: ShopDefinitions.ShopEntry?

function EconomyController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Economy")
	local sellRequest = folder:WaitForChild("SellRequest") :: RemoteEvent
	local sellResult = folder:WaitForChild("SellResult") :: RemoteEvent
	local cashChanged = folder:WaitForChild("CashChanged") :: RemoteEvent

	local purchaseRequest = folder:WaitForChild("PurchaseRequest") :: RemoteEvent
	local purchaseResult = folder:WaitForChild("PurchaseResult") :: RemoteEvent

	InputController.GetAction("Sell").Began:Connect(function()
		sellRequest:FireServer() -- 인자 없음 = 전부 판매
	end)

	InputController.GetAction("Buy").Began:Connect(function()
		local offer = EconomyController.ShopOffer
		if offer then
			purchaseRequest:FireServer(offer.Id)
		end
	end)

	purchaseResult.OnClientEvent:Connect(function(success: boolean, toolId: string, reason: string?)
		Log.debug(TAG, success and ("구매 성공: " .. tostring(toolId)) or ("구매 실패: " .. tostring(reason)))
	end)

	cashChanged.OnClientEvent:Connect(function(amount: number)
		EconomyController.Cash = amount
		EconomyController.CashChanged:Fire(amount)
	end)

	sellResult.OnClientEvent:Connect(function(sold, total: number)
		Log.debug(TAG, ("%d마리 판매 +%d"):format(#sold, total))
	end)

	-- 시설 근접 감지 (힌트용). 실제 거리 판정은 서버가 다시 한다.
	task.spawn(function()
		while true do
			task.wait(0.25)
			local character = Players.LocalPlayer.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local interactables = workspace:FindFirstChild("Interactables")

			local function nearStation(name: string): boolean
				local station = interactables and interactables:FindFirstChild(name) :: BasePart?
				if not hrp or not station then
					return false
				end
				return (hrp.Position - station.Position).Magnitude <= NEAR_STATION_RANGE
			end

			local nearSell = nearStation("SellStation")
			local nearShop = nearStation("ShopStation")

			-- 아직 없는 품목 중 첫 번째를 제안한다
			local offer = nil
			if nearShop then
				for _, entry in ipairs(ShopDefinitions.Entries) do
					if not LoadoutController.Owns(entry.Id) then
						offer = entry
						break
					end
				end
			end

			local changed = nearSell ~= EconomyController.NearSellStation
				or nearShop ~= EconomyController.NearShopStation
				or offer ~= EconomyController.ShopOffer
			EconomyController.NearSellStation = nearSell
			EconomyController.NearShopStation = nearShop
			EconomyController.ShopOffer = offer
			if changed then
				EconomyController.NearStationChanged:Fire()
			end
		end
	end)
end

return EconomyController
