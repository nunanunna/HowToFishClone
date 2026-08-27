--!strict
-- 무엇을 소유하고 무엇을 들고 있는지. 서버가 단일 진실이다.
-- 낚시(FishingService)와 전투(CombatService)가 행동 전에 여기에 물어본다.
-- Phase 10에서 상점 구매 결과가 소유 목록을 채우게 되고, Phase 14에서 저장 대상이 된다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local ToolDefinitions = require(Shared.Definitions.ToolDefinitions)

local PlayerDataService = require(script.Parent.PlayerDataService)

local TAG = "LoadoutService"

type Loadout = {
	owned: { [string]: boolean },
	equipped: string,
}

local LoadoutService = {}

local loadouts: { [Player]: Loadout } = {}
local remotes: { Equip: RemoteEvent, EquipChanged: RemoteEvent }

local function getLoadout(player: Player): Loadout
	local loadout = loadouts[player]
	if not loadout then
		local owned = {}
		for _, toolId in ipairs(ToolDefinitions.StartingTools) do
			owned[toolId] = true
		end
		loadout = { owned = owned, equipped = ToolDefinitions.DefaultEquipped }
		loadouts[player] = loadout
	end
	return loadout
end

-- 장착과 소유 목록을 함께 보낸다. 클라이언트가 상점에서 "이미 가진 것"을 걸러내는 데 쓴다.
local function publishLoadout(player: Player)
	PlayerDataService.MarkDirty(player)
	local loadout = getLoadout(player)
	local owned = {}
	for toolId in pairs(loadout.owned) do
		table.insert(owned, toolId)
	end
	remotes.EquipChanged:FireClient(player, loadout.equipped, owned)
end

local function onEquip(player: Player, toolId: any)
	if typeof(toolId) ~= "string" then
		return
	end
	local def = ToolDefinitions.Tools[toolId]
	if not def then
		return
	end
	local loadout = getLoadout(player)
	if not loadout.owned[toolId] then
		return -- 소유하지 않은 도구는 장착할 수 없다
	end
	if loadout.equipped == toolId then
		return
	end
	loadout.equipped = toolId
	publishLoadout(player)
	Log.debug(TAG, ("%s 장착: %s"):format(player.Name, def.DisplayName))
end

function LoadoutService.GetEquipped(player: Player): string
	return getLoadout(player).equipped
end

function LoadoutService.GetEquippedDefinition(player: Player)
	return ToolDefinitions.Tools[getLoadout(player).equipped]
end

function LoadoutService.Owns(player: Player, toolId: string): boolean
	return getLoadout(player).owned[toolId] == true
end

-- 소유 목록에 추가한다. 구매(EconomyService)와 보상 지급이 이 API로만 소유권을 늘린다.
-- 이미 갖고 있으면 false를 반환해 호출자가 중복 지급을 알 수 있게 한다.
function LoadoutService.Grant(player: Player, toolId: string): boolean
	local def = ToolDefinitions.Tools[toolId]
	if not def then
		return false
	end
	local loadout = getLoadout(player)
	if loadout.owned[toolId] then
		return false
	end
	loadout.owned[toolId] = true
	publishLoadout(player)
	Log.info(TAG, ("%s 획득: %s"):format(player.Name, def.DisplayName))
	return true
end

function LoadoutService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Inventory")
	remotes = {
		Equip = folder:WaitForChild("Equip") :: RemoteEvent,
		EquipChanged = folder:WaitForChild("EquipChanged") :: RemoteEvent,
	}
end

function LoadoutService:Start()
	PlayerDataService.RegisterSection("Loadout", {
		Default = function()
			local owned = {}
			for _, toolId in ipairs(ToolDefinitions.StartingTools) do
				table.insert(owned, toolId)
			end
			return { Owned = owned, Equipped = ToolDefinitions.DefaultEquipped }
		end,
		Serialize = function(player: Player)
			local loadout = getLoadout(player)
			local owned = {}
			for toolId in pairs(loadout.owned) do
				table.insert(owned, toolId)
			end
			return { Owned = owned, Equipped = loadout.equipped }
		end,
		Apply = function(player: Player, value: any)
			local loadout = getLoadout(player)
			-- 시작 도구는 항상 보장한다. 저장 데이터가 비어 있어도 낚시를 못 하면 안 된다.
			loadout.owned = {}
			for _, toolId in ipairs(ToolDefinitions.StartingTools) do
				loadout.owned[toolId] = true
			end
			if typeof(value) == "table" and typeof(value.Owned) == "table" then
				for _, toolId in ipairs(value.Owned) do
					if ToolDefinitions.Tools[toolId] then
						loadout.owned[toolId] = true
					end
				end
			end
			local equipped = typeof(value) == "table" and value.Equipped or nil
			if typeof(equipped) == "string" and loadout.owned[equipped] then
				loadout.equipped = equipped
			else
				loadout.equipped = ToolDefinitions.DefaultEquipped
			end
			publishLoadout(player)
		end,
	})

	remotes.Equip.OnServerEvent:Connect(onEquip)
	Players.PlayerAdded:Connect(publishLoadout)
	Players.PlayerRemoving:Connect(function(player)
		loadouts[player] = nil
	end)
	-- Studio Play는 서비스 기동 전에 플레이어가 들어와 있을 수 있다
	for _, player in ipairs(Players:GetPlayers()) do
		publishLoadout(player)
	end
end

return LoadoutService
