--!strict
-- 최소 HUD. 화면을 최대한 비우고 낚시에 필요한 것만 띄운다 (스펙 §39~40).
-- GUI는 인스턴스가 아니라 코드로 만든다 — .rbxl은 버전 관리 대상이 아니라서
-- 인스턴스로 두면 저장소에 남지 않기 때문이다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local FishingController = require(script.Parent.FishingController)
local InteractionController = require(script.Parent.InteractionController)
local EconomyController = require(script.Parent.EconomyController)
local InventoryController = require(script.Parent.InventoryController)
local LoadoutController = require(script.Parent.LoadoutController)
local QuestController = require(script.Parent.QuestController)
local BossController = require(script.Parent.BossController)

local BAND_COLORS: { [string]: Color3 } = {
	Safe = Color3.fromRGB(90, 200, 120),
	Warning = Color3.fromRGB(235, 195, 70),
	Danger = Color3.fromRGB(235, 80, 70),
}

-- 상태별 한 줄 안내. 화면에 문장을 늘어놓지 않고 지금 할 일만 보여준다.
local HINTS: { [string]: string } = {
	Idle = "마우스 왼쪽 버튼을 눌러 캐스트",
	Charging = "놓으면 캐스트",
	BobberFlying = "",
	BobberFloating = "입질을 기다리는 중",
	Biting = "지금 클릭!",
	Hooked = "누르고 있으면 릴링 · 텐션 주의",
}

-- 물고기를 들고 있는 동안은 낚시 힌트를 덮는다 (그때 좌클릭은 던지기다)
local CARRY_HINT = "E 놓기 · 클릭 유지로 던지기"
-- 낚싯대가 아닌 도구를 들었을 때. 낚시 힌트를 그대로 두면 거짓말이 된다.
local COMBAT_HINT = "클릭으로 공격 · 1번 낚싯대"
-- 판매대 근처에서는 다른 무엇보다 이걸 알려주는 게 유용하다
local SELL_HINT = "R 판매"

local UIController = {}

local displayedTension = 0
local targetTension = 0

local function tensionBand(value: number): string
	if value >= 80 then
		return "Danger"
	elseif value >= 50 then
		return "Warning"
	end
	return "Safe"
end

local function build(parent: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GameUI"
	gui.ResetOnSpawn = false -- 리스폰해도 HUD가 사라지면 안 된다
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- 조준점 (1인칭 에임)
	local reticle = Instance.new("Frame")
	reticle.Name = "Reticle"
	reticle.AnchorPoint = Vector2.new(0.5, 0.5)
	reticle.Position = UDim2.fromScale(0.5, 0.5)
	reticle.Size = UDim2.fromOffset(5, 5)
	reticle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	reticle.BackgroundTransparency = 0.25
	reticle.BorderSizePixel = 0
	reticle.Parent = gui
	local reticleCorner = Instance.new("UICorner")
	reticleCorner.CornerRadius = UDim.new(1, 0)
	reticleCorner.Parent = reticle

	-- 입질 프롬프트
	local bite = Instance.new("TextLabel")
	bite.Name = "BitePrompt"
	bite.AnchorPoint = Vector2.new(0.5, 0.5)
	bite.Position = UDim2.fromScale(0.5, 0.38)
	bite.Size = UDim2.fromOffset(120, 120)
	bite.BackgroundTransparency = 1
	bite.Font = Enum.Font.FredokaOne
	bite.Text = "!"
	bite.TextColor3 = Color3.fromRGB(255, 225, 90)
	bite.TextScaled = true
	bite.Visible = false
	bite.Parent = gui
	local biteStroke = Instance.new("UIStroke")
	biteStroke.Thickness = 3
	biteStroke.Color = Color3.fromRGB(40, 30, 0)
	biteStroke.Parent = bite
	local biteScale = Instance.new("UIScale")
	biteScale.Parent = bite

	-- 안내 한 줄
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -58)
	hint.Size = UDim2.fromOffset(460, 24)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamMedium
	hint.TextSize = 16
	hint.TextColor3 = Color3.fromRGB(240, 240, 240)
	hint.TextTransparency = 0.15
	hint.Text = HINTS.Idle
	hint.Parent = gui
	local hintStroke = Instance.new("UIStroke")
	hintStroke.Thickness = 2
	hintStroke.Transparency = 0.4
	hintStroke.Color = Color3.fromRGB(0, 0, 0)
	hintStroke.Parent = hint

	-- 텐션 바 (Hooked일 때만)
	local tension = Instance.new("Frame")
	tension.Name = "TensionBar"
	tension.AnchorPoint = Vector2.new(0.5, 1)
	tension.Position = UDim2.new(0.5, 0, 1, -28)
	tension.Size = UDim2.new(0.26, 0, 0, 12)
	tension.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
	tension.BackgroundTransparency = 0.25
	tension.BorderSizePixel = 0
	tension.Visible = false
	tension.Parent = gui
	local tensionCorner = Instance.new("UICorner")
	tensionCorner.CornerRadius = UDim.new(0, 6)
	tensionCorner.Parent = tension

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = BAND_COLORS.Safe
	fill.BorderSizePixel = 0
	fill.Parent = tension
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = fill

	-- 보유 아이템 (스펙 §39의 Held Item). 우하단에 조용히.
	local heldItem = Instance.new("TextLabel")
	heldItem.Name = "HeldItem"
	heldItem.AnchorPoint = Vector2.new(1, 1)
	heldItem.Position = UDim2.new(1, -20, 1, -18)
	heldItem.Size = UDim2.fromOffset(240, 22)
	heldItem.BackgroundTransparency = 1
	heldItem.Font = Enum.Font.GothamMedium
	heldItem.TextSize = 15
	heldItem.TextXAlignment = Enum.TextXAlignment.Right
	heldItem.TextColor3 = Color3.fromRGB(235, 235, 235)
	heldItem.TextTransparency = 0.25
	heldItem.Text = ""
	heldItem.Parent = gui
	local heldStroke = Instance.new("UIStroke")
	heldStroke.Thickness = 2
	heldStroke.Transparency = 0.5
	heldStroke.Color = Color3.fromRGB(0, 0, 0)
	heldStroke.Parent = heldItem

	-- 가방 (좌하단). 슬롯 그리드 대신 한 줄로 — 화면을 비우라는 스펙 §39/§40을 따른다.
	local bag = Instance.new("TextLabel")
	bag.Name = "Bag"
	bag.AnchorPoint = Vector2.new(0, 1)
	bag.Position = UDim2.new(0, 20, 1, -18)
	bag.Size = UDim2.fromOffset(420, 22)
	bag.BackgroundTransparency = 1
	bag.Font = Enum.Font.GothamMedium
	bag.TextSize = 15
	bag.TextXAlignment = Enum.TextXAlignment.Left
	bag.TextColor3 = Color3.fromRGB(235, 235, 235)
	bag.TextTransparency = 0.25
	bag.Text = ""
	bag.Parent = gui
	local bagStroke = Instance.new("UIStroke")
	bagStroke.Thickness = 2
	bagStroke.Transparency = 0.5
	bagStroke.Color = Color3.fromRGB(0, 0, 0)
	bagStroke.Parent = bag

	-- 보유 통화 (좌상단). 스펙 §39의 기본 HUD 3요소 중 첫 번째.
	local cash = Instance.new("TextLabel")
	cash.Name = "Cash"
	cash.AnchorPoint = Vector2.new(0, 0)
	cash.Position = UDim2.new(0, 20, 0, 16)
	cash.Size = UDim2.fromOffset(240, 26)
	cash.BackgroundTransparency = 1
	cash.Font = Enum.Font.FredokaOne
	cash.TextSize = 22
	cash.TextXAlignment = Enum.TextXAlignment.Left
	cash.TextColor3 = Color3.fromRGB(250, 225, 130)
	cash.Text = "0 Shells"
	cash.Parent = gui
	local cashStroke = Instance.new("UIStroke")
	cashStroke.Thickness = 2.5
	cashStroke.Color = Color3.fromRGB(30, 25, 5)
	cashStroke.Parent = cash

	-- 현재 목표 (좌상단, 통화 아래). 스펙 §39의 Current Objective.
	local objective = Instance.new("TextLabel")
	objective.Name = "Objective"
	objective.AnchorPoint = Vector2.new(0, 0)
	objective.Position = UDim2.new(0, 20, 0, 46)
	objective.Size = UDim2.fromOffset(420, 20)
	objective.BackgroundTransparency = 1
	objective.Font = Enum.Font.GothamMedium
	objective.TextSize = 15
	objective.TextXAlignment = Enum.TextXAlignment.Left
	objective.TextColor3 = Color3.fromRGB(225, 235, 245)
	objective.TextTransparency = 0.15
	objective.Text = ""
	objective.Parent = gui
	local objectiveStroke = Instance.new("UIStroke")
	objectiveStroke.Thickness = 2
	objectiveStroke.Transparency = 0.45
	objectiveStroke.Color = Color3.fromRGB(0, 0, 0)
	objectiveStroke.Parent = objective

	-- 퀘스트 완료 알림. 잠깐 떴다 사라진다.
	local toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.fromScale(0.5, 0.16)
	toast.Size = UDim2.fromOffset(460, 34)
	toast.BackgroundTransparency = 1
	toast.Font = Enum.Font.FredokaOne
	toast.TextSize = 26
	toast.TextColor3 = Color3.fromRGB(150, 235, 170)
	toast.Text = ""
	toast.Visible = false
	toast.Parent = gui
	local toastStroke = Instance.new("UIStroke")
	toastStroke.Thickness = 3
	toastStroke.Color = Color3.fromRGB(10, 40, 20)
	toastStroke.Parent = toast

	-- 보스 체력바 (상단 중앙). 보스가 있을 때만 보인다.
	local bossFrame = Instance.new("Frame")
	bossFrame.Name = "BossBar"
	bossFrame.AnchorPoint = Vector2.new(0.5, 0)
	bossFrame.Position = UDim2.new(0.5, 0, 0, 24)
	bossFrame.Size = UDim2.new(0.36, 0, 0, 16)
	bossFrame.BackgroundColor3 = Color3.fromRGB(24, 20, 20)
	bossFrame.BackgroundTransparency = 0.2
	bossFrame.BorderSizePixel = 0
	bossFrame.Visible = false
	bossFrame.Parent = gui
	local bossCorner = Instance.new("UICorner")
	bossCorner.CornerRadius = UDim.new(0, 7)
	bossCorner.Parent = bossFrame

	local bossFill = Instance.new("Frame")
	bossFill.Name = "Fill"
	bossFill.Size = UDim2.fromScale(1, 1)
	bossFill.BackgroundColor3 = Color3.fromRGB(215, 75, 60)
	bossFill.BorderSizePixel = 0
	bossFill.Parent = bossFrame
	local bossFillCorner = Instance.new("UICorner")
	bossFillCorner.CornerRadius = UDim.new(0, 7)
	bossFillCorner.Parent = bossFill

	local bossLabel = Instance.new("TextLabel")
	bossLabel.Name = "Label"
	bossLabel.AnchorPoint = Vector2.new(0.5, 1)
	bossLabel.Position = UDim2.new(0.5, 0, 0, -2)
	bossLabel.Size = UDim2.fromOffset(420, 22)
	bossLabel.BackgroundTransparency = 1
	bossLabel.Font = Enum.Font.FredokaOne
	bossLabel.TextSize = 18
	bossLabel.TextColor3 = Color3.fromRGB(245, 225, 220)
	bossLabel.Text = ""
	bossLabel.Parent = bossFrame
	local bossLabelStroke = Instance.new("UIStroke")
	bossLabelStroke.Thickness = 2.5
	bossLabelStroke.Color = Color3.fromRGB(30, 10, 10)
	bossLabelStroke.Parent = bossLabel

	gui.Parent = parent
	return gui, fill, tension, bite, biteScale, hint, heldItem, bag, cash, objective, toast, bossFrame, bossFill, bossLabel
end

function UIController:Start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("GameUI")
	if existing then
		existing:Destroy()
	end

	local _gui, fill, tensionBar, bite, biteScale, hint, heldItem, bag, cash, objective, toast,
		bossBar, bossFill, bossLabel = build(playerGui)

	local function applyState(state: string)
		local offer = EconomyController.ShopOffer
		if EconomyController.NearShopStation and offer then
			hint.Text = ("G %s 구매 · %d Shells"):format(offer.Id, offer.Price)
		elseif EconomyController.NearSellStation and InventoryController.Count() > 0 then
			hint.Text = SELL_HINT
		elseif InteractionController.IsCarrying() then
			hint.Text = CARRY_HINT
		elseif not LoadoutController.IsKind("Rod") then
			hint.Text = COMBAT_HINT
		else
			hint.Text = HINTS[state] or ""
		end
		tensionBar.Visible = (state == "Hooked")
		local biting = (state == "Biting")
		bite.Visible = biting
		if biting then
			biteScale.Scale = 1.35
			TweenService:Create(biteScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1,
			}):Play()
		end
		if state ~= "Hooked" then
			targetTension = 0
			displayedTension = 0
			fill.Size = UDim2.fromScale(0, 1)
		end
	end

	applyState(FishingController.State)
	FishingController.StateChanged:Connect(applyState)
	InteractionController.CarryChanged:Connect(function()
		applyState(FishingController.State)
	end)

	local function applyEquipped()
		local def = LoadoutController.GetDefinition()
		heldItem.Text = def and def.DisplayName or ""
		-- 낚싯대가 아닐 때 낚시 힌트가 남아 있으면 거짓말이 된다
		applyState(FishingController.State)
	end
	applyEquipped()
	LoadoutController.EquippedChanged:Connect(applyEquipped)

	local function applyInventory()
		local names = {}
		for i = 1, InventoryController.Capacity do
			local entry = InventoryController.Slots[i]
			if entry then
				table.insert(names, entry.DisplayName)
			end
		end
		if #names == 0 then
			bag.Text = ("가방 0/%d"):format(InventoryController.Capacity)
		else
			bag.Text = ("가방 %d/%d · %s"):format(#names, InventoryController.Capacity, table.concat(names, ", "))
		end
	end
	applyInventory()
	InventoryController.Changed:Connect(function()
		applyInventory()
		applyState(FishingController.State) -- 가방이 비면 판매 힌트도 사라져야 한다
	end)

	local function applyCash()
		cash.Text = ("%d Shells"):format(EconomyController.Cash)
	end
	applyCash()
	EconomyController.CashChanged:Connect(applyCash)

	local function applyQuest()
		local current = QuestController.GetCurrent()
		if current then
			objective.Text = ("목표: %s (%d/%d)"):format(current.Objective, current.Progress, current.Amount)
		else
			objective.Text = ""
		end
	end
	applyQuest()
	QuestController.Changed:Connect(applyQuest)

	local function applyBoss()
		local info = BossController.Boss
		bossBar.Visible = info ~= nil
		if not info then
			return
		end
		local ratio = info.MaxHealth > 0 and (info.Health / info.MaxHealth) or 0
		bossFill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
		-- 기절 상태를 색으로 알린다. 그때만 공격이 통하기 때문에 이게 가장 중요한 정보다.
		if info.State == "Stunned" then
			bossFill.BackgroundColor3 = Color3.fromRGB(240, 200, 70)
			bossLabel.Text = ("%s — 기절! 지금 공격"):format(info.Name)
		else
			bossFill.BackgroundColor3 = Color3.fromRGB(215, 75, 60)
			bossLabel.Text = ("%s (%d/%d)"):format(info.Name, info.Health, info.MaxHealth)
		end
	end
	applyBoss()
	BossController.Changed:Connect(applyBoss)

	local toastToken = 0
	QuestController.Completed:Connect(function(_questId: string, displayName: string)
		toastToken += 1
		local token = toastToken
		toast.Text = ("퀘스트 완료 — %s"):format(displayName)
		toast.Visible = true
		toast.TextTransparency = 0
		task.delay(2.2, function()
			if token ~= toastToken then
				return -- 그사이 새 알림이 떴다
			end
			TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			task.delay(0.55, function()
				if token == toastToken then
					toast.Visible = false
				end
			end)
		end)
	end)
	EconomyController.NearStationChanged:Connect(function()
		applyState(FishingController.State)
	end)
	FishingController.TensionChanged:Connect(function(value: number)
		targetTension = value
	end)

	-- 서버 텐션은 0.1초 간격으로 오므로 그대로 반영하면 계단처럼 튄다. 프레임마다 보간한다.
	RunService.Heartbeat:Connect(function(dt)
		if not tensionBar.Visible then
			return
		end
		local alpha = math.clamp(dt * 14, 0, 1)
		displayedTension += (targetTension - displayedTension) * alpha
		fill.Size = UDim2.fromScale(math.clamp(displayedTension / 100, 0, 1), 1)
		fill.BackgroundColor3 = BAND_COLORS[tensionBand(displayedTension)]
	end)

	if GameConfig.Debug.Enabled then
		-- 헤드리스 검증용: 렌더링이 없어 눈으로 볼 수 없으므로 값만 노출한다
		_gui:SetAttribute("DebugTension", 0)
		RunService.Heartbeat:Connect(function()
			_gui:SetAttribute("DebugTension", math.floor(displayedTension + 0.5))
		end)
	end
end

return UIController
