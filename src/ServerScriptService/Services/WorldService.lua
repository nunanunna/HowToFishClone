--!strict
-- 정의된 월드 배치물을 만들어 낸다. 이미 있으면 건드리지 않는다.
--
-- Init에서 만드는 이유: FishService가 Start에서 FishingZones를 읽는데,
-- 서비스는 이름 오름차순으로 기동하므로 W로 시작하는 이 서비스의 Start는 그보다 늦다.
-- Init은 모든 서비스의 Start보다 먼저 끝나므로 여기서 만들어야 순서가 보장된다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local WorldDefinitions = require(Shared.Definitions.WorldDefinitions)

local TAG = "WorldService"

local WorldService = {}

local function ensureFolder(name: string): Folder
	local existing = workspace:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = workspace
	return folder
end

local function buildPart(spec: WorldDefinitions.PartSpec, parent: Folder): boolean
	if parent:FindFirstChild(spec.Name) then
		return false -- 이미 배치되어 있다
	end
	local part = Instance.new("Part")
	part.Name = spec.Name
	part.Size = spec.Size
	part.Position = spec.Position
	part.Color = spec.Color
	part.Material = spec.Material
	part.Transparency = spec.Transparency or 0
	part.CanCollide = spec.CanCollide
	part.Anchored = true
	if spec.Attributes then
		for key, value in pairs(spec.Attributes) do
			part:SetAttribute(key, value)
		end
	end
	part.Parent = parent
	return true
end

function WorldService:Init()
	local created = 0
	for folderName, specs in pairs(WorldDefinitions) do
		local folder = ensureFolder(folderName)
		for _, spec in ipairs(specs) do
			if buildPart(spec, folder) then
				created += 1
			end
		end
	end
	Log.info(TAG, ("월드 배치물 %d개 생성"):format(created))
end

return WorldService
