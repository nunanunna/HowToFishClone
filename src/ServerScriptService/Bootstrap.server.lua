--!strict
-- Reel Havoc 서버 부트스트랩.
-- 1) RemoteManifest 기준으로 ReplicatedStorage.Remotes 생성
-- 2) Services 폴더의 ModuleScript를 이름순으로 Init → Start 2단계 기동

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local GameConfig = require(Shared.Config.GameConfig)
local RemoteManifest = require(Shared.Config.RemoteManifest)

local TAG = "Bootstrap.Server"

local function buildRemotes()
	local remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"

	for categoryName, remotes in pairs(RemoteManifest) do
		local category = Instance.new("Folder")
		category.Name = categoryName
		category.Parent = remotesFolder

		for remoteName, remoteClass in pairs(remotes) do
			local remote = Instance.new(remoteClass)
			remote.Name = remoteName
			remote.Parent = category
		end
	end

	-- 하위 구성이 끝난 뒤에 붙여서 클라이언트가 절반만 복제된 트리를 보지 않게 한다
	remotesFolder.Parent = ReplicatedStorage
	Log.debug(TAG, "Remotes 생성 완료")
end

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

buildRemotes()

local servicesFolder = script.Parent:WaitForChild("Services")
local services = loadModules(servicesFolder)
runPhase(services, "Init")
runPhase(services, "Start")

Log.info(TAG, ("Reel Havoc 서버 준비 완료 v%s — 서비스 %d개"):format(GameConfig.Version, #services))
