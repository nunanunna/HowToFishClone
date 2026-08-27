--!strict
-- 낚시 클라이언트: 입력을 서버 요청으로 변환만 한다. 판정·파워·텐션 계산은 전부 서버.
-- 누른 시점에 무엇을 요청했는지 기억해 두고 뗄 때 그에 맞는 요청을 보낸다.
-- 서버 상태 통지가 늦게 도착해도 차지/릴링이 끊기지 않게 하기 위함이다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)

local InputController = require(script.Parent.InputController)
local InteractionController = require(script.Parent.InteractionController)
local LoadoutController = require(script.Parent.LoadoutController)

local TAG = "FishingController"

local FishingController = {}

-- 다른 컨트롤러(HUD 등)가 읽어갈 수 있게 최신 값을 보관하고, 변화는 시그널로 알린다.
-- 시그널은 모듈 스코프에서 만들어 두므로 컨트롤러 기동 순서와 무관하게 연결할 수 있다.
FishingController.State = "Idle"
FishingController.Tension = 0
FishingController.StateChanged = Signal.new()
FishingController.TensionChanged = Signal.new()

local function tensionBand(value: number): string
	if value >= 80 then
		return "Danger"
	elseif value >= 50 then
		return "Warning"
	end
	return "Safe"
end

function FishingController:Start()
	local folder = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Fishing")
	local chargeStart = folder:WaitForChild("ChargeStart") :: RemoteEvent
	local castRelease = folder:WaitForChild("CastRelease") :: RemoteEvent
	local stateChanged = folder:WaitForChild("StateChanged") :: RemoteEvent
	local hookAttempt = folder:WaitForChild("HookAttempt") :: RemoteEvent
	local reelStart = folder:WaitForChild("ReelStart") :: RemoteEvent
	local reelStop = folder:WaitForChild("ReelStop") :: RemoteEvent
	local tensionChanged = folder:WaitForChild("TensionChanged") :: RemoteEvent

	local held = false
	local pendingRelease: string? = nil -- "Cast" | "Reel"
	local lastBand = "Safe"

	local primary = InputController.GetAction("PrimaryAction")

	primary.Began:Connect(function()
		-- 물고기를 들고 있으면 좌클릭은 던지기다. InteractionController가 가져간다.
		if InteractionController.IsCarrying() then
			return
		end
		-- 낚싯대를 들고 있지 않으면 좌클릭은 공격이다. CombatController가 가져간다.
		if not LoadoutController.IsKind("Rod") then
			return
		end
		held = true
		local state = FishingController.State
		if state == "Hooked" then
			pendingRelease = "Reel"
			reelStart:FireServer()
		elseif state == "Biting" or state == "BobberFloating" then
			pendingRelease = nil
			hookAttempt:FireServer()
		else
			-- Idle 등: 캐스트 시도. 유효성은 서버가 판정한다.
			pendingRelease = "Cast"
			chargeStart:FireServer()
		end
	end)

	primary.Ended:Connect(function()
		-- 누를 때 낚시가 가져가지 않았다면 뗄 때도 관여하지 않는다
		if not held then
			return
		end
		held = false
		if pendingRelease == "Cast" then
			local camera = workspace.CurrentCamera
			if camera then
				castRelease:FireServer(camera.CFrame.LookVector)
			end
		elseif pendingRelease == "Reel" then
			reelStop:FireServer()
		end
		pendingRelease = nil
	end)

	stateChanged.OnClientEvent:Connect(function(state: string)
		FishingController.State = state
		FishingController.StateChanged:Fire(state)
		Log.debug(TAG, "낚시 상태: " .. tostring(state))
		-- 입질을 성공시킨 그 손가락으로 바로 릴링에 들어간다
		if state == "Hooked" and held and pendingRelease ~= "Reel" then
			pendingRelease = "Reel"
			reelStart:FireServer()
		end
	end)

	tensionChanged.OnClientEvent:Connect(function(tension: number)
		FishingController.Tension = tension
		FishingController.TensionChanged:Fire(tension)
		local band = tensionBand(tension)
		if band ~= lastBand then
			lastBand = band
			Log.debug(TAG, ("텐션 %s (%.0f)"):format(band, tension))
		end
	end)
end

return FishingController
