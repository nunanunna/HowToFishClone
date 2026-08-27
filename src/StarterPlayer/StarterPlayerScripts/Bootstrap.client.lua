--!strict
-- Reel Havoc 클라이언트 부트스트랩.
-- Remotes 복제를 기다린 뒤 Controllers 폴더의 ModuleScript를 이름순으로 Init → Start 2단계 기동.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared:WaitForChild("Utils"):WaitForChild("Log"))
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))

local TAG = "Bootstrap.Client"

ReplicatedStorage:WaitForChild("Remotes")

local function loadModules(folder: Folder): { { name: string, module: any } }
	local loaded = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, moduleOrErr = pcall(require, child)
			if ok then
				table.insert(loaded, { name = child.Name, module = moduleOrErr })
			else
				Log.warn(TAG, ("모듈 로드 실패: %s — %s"):format(child.Name, tostring(moduleOrErr)))
			end
		end
	end
	table.sort(loaded, function(a, b)
		return a.name < b.name
	end)
	return loaded
end

local function runPhase(loaded: { { name: string, module: any } }, phaseName: string)
	for _, entry in ipairs(loaded) do
		local fn = entry.module[phaseName]
		if type(fn) == "function" then
			local ok, err = pcall(fn, entry.module)
			if not ok then
				Log.warn(TAG, ("%s.%s 실패 — %s"):format(entry.name, phaseName, tostring(err)))
			end
		end
	end
end

local controllersFolder = script.Parent:WaitForChild("Controllers")
local controllers = loadModules(controllersFolder)
runPhase(controllers, "Init")
runPhase(controllers, "Start")

Log.info(TAG, ("Reel Havoc 클라이언트 준비 완료 v%s — 컨트롤러 %d개"):format(GameConfig.Version, #controllers))
