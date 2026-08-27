--!strict
-- 무엇을 소유하고 무엇을 들고 있는지. 서버가 단일 진실이다.
-- 낚시(FishingService)와 전투(CombatService)가 행동 전에 여기에 물어본다.
-- Phase 10에서 상점 구매 결과가 소유 목록을 채우게 되고, Phase 14에서 저장 대상이 된다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local ToolDefinitions = require(Shared.Definitions.ToolDefinitions)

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
	remotes.EquipChanged:FireClient(player, toolId)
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

function LoadoutService:Init()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Inventory")
	remotes = {
		Equip = folder:WaitForChild("Equip") :: RemoteEvent,
		EquipChanged = folder:WaitForChild("EquipChanged") :: RemoteEvent,
	}
end

function LoadoutService:Start()
	remotes.Equip.OnServerEvent:Connect(onEquip)
	Players.PlayerAdded:Connect(function(player)
		local loadout = getLoadout(player)
		remotes.EquipChanged:FireClient(player, loadout.equipped)
	end)
	Players.PlayerRemoving:Connect(function(player)
		loadouts[player] = nil
	end)
	-- Studio Play는 서비스 기동 전에 플레이어가 들어와 있을 수 있다
	for _, player in ipairs(Players:GetPlayers()) do
		local loadout = getLoadout(player)
		remotes.EquipChanged:FireClient(player, loadout.equipped)
	end
end

return LoadoutService
