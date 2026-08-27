--!strict
-- 손에 드는 것들의 정의. 낚싯대의 낚시 스탯은 RodDefinitions가 같은 Id로 들고 있다.
-- Kind가 좌클릭의 의미를 결정한다: Rod=낚시, Melee/Ranged=공격.

export type ToolKind = "Rod" | "Melee" | "Ranged"

export type ToolDefinition = {
	Id: string,
	DisplayName: string,
	Kind: ToolKind,
	Slot: number, -- 숫자키
	Combat: {
		Range: number,
		ConeAngle: number, -- 근접 판정 원뿔 (Ranged는 무시)
		Cooldown: number,
		Damage: number,
		Knockback: number, -- 넉백 delta-v
		KnockUp: number, -- 위로 실리는 비율
	}?,
}

local ToolDefinitions: { [string]: ToolDefinition } = {
	BasicRod = {
		Id = "BasicRod",
		DisplayName = "Basic Rod",
		Kind = "Rod",
		Slot = 1,
	},
	HeavyRod = {
		Id = "HeavyRod",
		DisplayName = "Heavy Rod",
		Kind = "Rod",
		Slot = 5,
	},
	Paddle = {
		Id = "Paddle",
		DisplayName = "Wooden Paddle",
		Kind = "Melee",
		Slot = 2,
		Combat = {
			Range = 9,
			ConeAngle = math.rad(50),
			Cooldown = 0.55,
			Damage = 22,
			Knockback = 45,
			KnockUp = 0.35,
		},
	},
	SpringGlove = {
		Id = "SpringGlove",
		DisplayName = "Spring Glove",
		Kind = "Melee",
		Slot = 3,
		-- 데미지는 낮지만 넉백이 특징. 물고기를 날려 보내는 도구다.
		-- 사거리 7로 시작했으나 퍼덕이며 도망가는 표적에겐 거의 닿지 않아 8.5로 올렸다.
		-- Paddle(9)보다는 여전히 짧다.
		Combat = {
			Range = 8.5,
			ConeAngle = math.rad(55),
			Cooldown = 0.9,
			Damage = 10,
			Knockback = 115,
			KnockUp = 0.7,
		},
	},
	Harpoon = {
		Id = "Harpoon",
		DisplayName = "Harpoon",
		Kind = "Ranged",
		Slot = 4,
		-- 원거리 정밀 무기. 좁은 원뿔이라 조준은 필요하지만 픽셀 단위까지 요구하지는 않는다.
		Combat = {
			Range = 60,
			ConeAngle = math.rad(8),
			Cooldown = 1.4,
			Damage = 45,
			Knockback = 35,
			KnockUp = 0.15,
		},
	},
}

-- 슬롯 번호 → 도구 Id
local slotLookup: { [number]: string } = {}
for id, def in pairs(ToolDefinitions) do
	slotLookup[def.Slot] = id
end

local Module = {
	Tools = ToolDefinitions,
	SlotLookup = slotLookup,
	-- 시작 지급. Heavy Rod처럼 사야 하는 것은 여기 없다.
	StartingTools = { "BasicRod", "Paddle", "SpringGlove", "Harpoon" },
	MaxSlot = 5,
	DefaultEquipped = "BasicRod",
}

return Module
