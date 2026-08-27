--!strict
-- 숫자키로 장착 전환. 장착 상태의 진실은 서버(LoadoutService)에 있고
-- 여기는 요청과 최신값 보관만 한다. 다른 컨트롤러가 좌클릭의 의미를 정할 때 이 값을 본다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)
local ToolDefinitions = require(Shared.Definitions.ToolDefinitions)

local InputController = require(script.Parent.InputController)

local TAG = "LoadoutController"

local LoadoutController = {}

LoadoutController.Equipped = ToolDefinitions.DefaultEquipped
LoadoutController.EquippedChanged = Signal.new()

local owned: { [string]: boolean } = {}

function LoadoutController.Owns(toolId: string): boolean
	return owned[toolId] == true
end

function LoadoutController.GetDefinition()
	return ToolDefinitions.Tools[LoadoutController.Equipped]
end

function LoadoutController.IsKind(kind: string): boolean
	local def = LoadoutController.GetDefinition()
	return def ~= nil and def.Kind == kind
end

function LoadoutController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Inventory")
	local equip = folder:WaitForChild("Equip") :: RemoteEvent
	local equipChanged = folder:WaitForChild("EquipChanged") :: RemoteEvent

	for slot = 1, ToolDefinitions.MaxSlot do
		local toolId = ToolDefinitions.SlotLookup[slot]
		if toolId then
			InputController.GetAction("Slot" .. slot).Began:Connect(function()
				equip:FireServer(toolId)
			end)
		end
	end

	equipChanged.OnClientEvent:Connect(function(toolId: string, ownedList: { string }?)
		if ownedList then
			owned = {}
			for _, id in ipairs(ownedList) do
				owned[id] = true
			end
		end
		if not ToolDefinitions.Tools[toolId] then
			return
		end
		LoadoutController.Equipped = toolId
		LoadoutController.EquippedChanged:Fire(toolId)
		Log.debug(TAG, "장착: " .. ToolDefinitions.Tools[toolId].DisplayName)
	end)
end

return LoadoutController
