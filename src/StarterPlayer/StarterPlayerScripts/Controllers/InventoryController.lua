--!strict
-- 가방 입력과 최신 상태 보관. 판정은 전부 서버.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)

local InputController = require(script.Parent.InputController)

local TAG = "InventoryController"

local InventoryController = {}

InventoryController.Slots = {}
InventoryController.Capacity = 4
InventoryController.Changed = Signal.new()

function InventoryController.Count(): number
	local n = 0
	for _ in pairs(InventoryController.Slots) do
		n += 1
	end
	return n
end

function InventoryController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Inventory")
	local storeRequest = folder:WaitForChild("StoreRequest") :: RemoteEvent
	local inventoryChanged = folder:WaitForChild("InventoryChanged") :: RemoteEvent

	InputController.GetAction("Store").Began:Connect(function()
		storeRequest:FireServer()
	end)

	inventoryChanged.OnClientEvent:Connect(function(slots, capacity: number)
		InventoryController.Slots = slots or {}
		InventoryController.Capacity = capacity or InventoryController.Capacity
		InventoryController.Changed:Fire()
		Log.debug(TAG, ("가방 %d/%d"):format(InventoryController.Count(), InventoryController.Capacity))
	end)
end

return InventoryController
