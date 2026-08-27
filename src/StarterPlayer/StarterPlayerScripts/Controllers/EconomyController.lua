--!strict
-- 판매 입력과 보유 통화 보관. 가치 계산과 거리 검증은 전부 서버.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)

local InputController = require(script.Parent.InputController)

local TAG = "EconomyController"

-- 판매대 근처인지 힌트를 띄우기 위한 클라이언트측 판단. 실제 판정은 서버가 한다.
local NEAR_STATION_RANGE = 16

local EconomyController = {}

EconomyController.Cash = 0
EconomyController.CashChanged = Signal.new()
EconomyController.NearSellStation = false
EconomyController.NearStationChanged = Signal.new()

function EconomyController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Economy")
	local sellRequest = folder:WaitForChild("SellRequest") :: RemoteEvent
	local sellResult = folder:WaitForChild("SellResult") :: RemoteEvent
	local cashChanged = folder:WaitForChild("CashChanged") :: RemoteEvent

	InputController.GetAction("Sell").Began:Connect(function()
		sellRequest:FireServer() -- 인자 없음 = 전부 판매
	end)

	cashChanged.OnClientEvent:Connect(function(amount: number)
		EconomyController.Cash = amount
		EconomyController.CashChanged:Fire(amount)
	end)

	sellResult.OnClientEvent:Connect(function(sold, total: number)
		Log.debug(TAG, ("%d마리 판매 +%d"):format(#sold, total))
	end)

	-- 판매대 근접 감지 (힌트용)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local character = Players.LocalPlayer.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local interactables = workspace:FindFirstChild("Interactables")
			local station = interactables and interactables:FindFirstChild("SellStation") :: BasePart?
			local near = false
			if hrp and station then
				near = (hrp.Position - station.Position).Magnitude <= NEAR_STATION_RANGE
			end
			if near ~= EconomyController.NearSellStation then
				EconomyController.NearSellStation = near
				EconomyController.NearStationChanged:Fire(near)
			end
		end
	end)
end

return EconomyController
