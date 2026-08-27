--!strict
-- 중앙 입력 추상화. 모든 게임플레이 입력(액션/이동/시점)은 여기를 통해서만 흐른다.
-- 실제 장치 입력과 디버그 브리지 입력을 같은 dispatch 경로로 처리하므로
-- 헤드리스 테스트 환경에서도 입력 파이프라인 전체를 검증할 수 있다.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Utils.Log)
local Signal = require(Shared.Utils.Signal)

local TAG = "InputController"

local ACTION_BINDINGS: { [string]: { any } } = {
	PrimaryAction = { Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2 },
	SecondaryAction = { Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2 },
	Interact = { Enum.KeyCode.E, Enum.KeyCode.ButtonX },
	Jump = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA },
	Store = { Enum.KeyCode.F, Enum.KeyCode.ButtonY },
	Sell = { Enum.KeyCode.R, Enum.KeyCode.ButtonB },
	Slot1 = { Enum.KeyCode.One },
	Slot2 = { Enum.KeyCode.Two },
	Slot3 = { Enum.KeyCode.Three },
	Slot4 = { Enum.KeyCode.Four },
	Slot5 = { Enum.KeyCode.Five },
	Buy = { Enum.KeyCode.G, Enum.KeyCode.ButtonX },
}

local MOVE_KEYS: { [Enum.KeyCode]: Vector3 } = {
	[Enum.KeyCode.W] = Vector3.new(0, 0, -1),
	[Enum.KeyCode.S] = Vector3.new(0, 0, 1),
	[Enum.KeyCode.A] = Vector3.new(-1, 0, 0),
	[Enum.KeyCode.D] = Vector3.new(1, 0, 0),
}

export type ActionSignals = { Began: any, Ended: any }

local InputController = {}

-- 시점 델타 (Vector2, 픽셀 단위). CameraController가 구독한다.
InputController.LookDelta = Signal.new()

local signals: { [string]: ActionSignals } = {}
local heldMoveKeys: { [Enum.KeyCode]: boolean } = {}
local injectedMove = Vector3.zero

function InputController.GetAction(actionName: string): ActionSignals
	local action = signals[actionName]
	assert(action ~= nil, ("정의되지 않은 액션: %s"):format(actionName))
	return action
end

-- 카메라 기준 로컬 이동 벡터 (x=우측, z=전방이 -1). 크기 최대 1.
function InputController.GetMoveVector(): Vector3
	local v = injectedMove
	for key in pairs(heldMoveKeys) do
		v += MOVE_KEYS[key]
	end
	if v.Magnitude > 1 then
		v = v.Unit
	end
	return v
end

local function dispatchAction(actionName: string, phase: string)
	local action = signals[actionName]
	if not action then
		return
	end
	Log.debug(TAG, actionName .. " " .. phase)
	if phase == "Began" then
		action.Began:Fire()
	elseif phase == "Ended" then
		action.Ended:Fire()
	end
end

-- 헤드리스 테스트 전용. exec VM이 이 BindableEvent로 추상 입력을 주입한다.
-- 실제 장치 입력과 같은 dispatch를 타므로 입력 계층 자체가 테스트된다.
local function setupDebugBridge()
	local bridge = Instance.new("BindableEvent")
	bridge.Name = "DebugInputBridge"
	bridge.Parent = script.Parent.Parent
	bridge.Event:Connect(function(kind: string, a: any, b: any)
		if kind == "Action" then
			dispatchAction(a, b)
		elseif kind == "Move" then
			injectedMove = a
		elseif kind == "Look" then
			InputController.LookDelta:Fire(a)
		end
	end)
end

function InputController:Init()
	for actionName, binds in pairs(ACTION_BINDINGS) do
		signals[actionName] = { Began = Signal.new(), Ended = Signal.new() }

		ContextActionService:BindAction(actionName, function(_, state: Enum.UserInputState)
			if state == Enum.UserInputState.Begin then
				dispatchAction(actionName, "Began")
			elseif state == Enum.UserInputState.End then
				dispatchAction(actionName, "Ended")
			end
			-- Pass여야 다른 시스템의 같은 키 사용이 죽지 않는다
			return Enum.ContextActionResult.Pass
		end, false, table.unpack(binds))
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if MOVE_KEYS[input.KeyCode] then
			heldMoveKeys[input.KeyCode] = true
		end
	end)

	-- 키를 뗄 때는 gameProcessed여도 반드시 해제한다 (이동 고착 방지)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if MOVE_KEYS[input.KeyCode] then
			heldMoveKeys[input.KeyCode] = nil
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			InputController.LookDelta:Fire(Vector2.new(input.Delta.X, input.Delta.Y))
		end
	end)

	if GameConfig.Debug.Enabled then
		setupDebugBridge()
	end
end

return InputController
