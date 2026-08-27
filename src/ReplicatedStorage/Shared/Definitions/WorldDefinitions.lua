--!strict
-- 월드 배치물 정의. 인스턴스로 두면 .rbxl에만 남아 저장소에 들어가지 않으므로
-- 코드로 정의하고 WorldService가 기동 시 만들어 낸다. 진짜 아트 지형은 나중 단계.

export type PartSpec = {
	Name: string,
	Size: Vector3,
	Position: Vector3,
	Color: Color3,
	Material: Enum.Material,
	Transparency: number?,
	CanCollide: boolean,
	Attributes: { [string]: any }?,
}

local WorldDefinitions = {
	-- Workspace.FishingZones 아래. 물고기 스폰과 찌 착수 판정에 쓰인다.
	FishingZones = {
		{
			Name = "TestPond",
			Size = Vector3.new(120, 6, 80),
			Position = Vector3.new(0, -1, -55), -- 수면은 y = -1 + 3 = 2
			Color = Color3.fromRGB(60, 130, 200),
			Material = Enum.Material.Glass,
			Transparency = 0.4,
			CanCollide = false,
			Attributes = { FishPopulation = 8 },
		},
	},

	-- Workspace.Interactables 아래.
	Interactables = {
		{
			Name = "SellStation",
			Size = Vector3.new(8, 5, 8),
			Position = Vector3.new(14, 2.5, -6),
			Color = Color3.fromRGB(190, 150, 95),
			Material = Enum.Material.WoodPlanks,
			CanCollide = true,
		},
		{
			Name = "ShopStation",
			Size = Vector3.new(8, 5, 8),
			Position = Vector3.new(-14, 2.5, -6),
			Color = Color3.fromRGB(120, 160, 130),
			Material = Enum.Material.WoodPlanks,
			CanCollide = true,
		},
	},
}

return WorldDefinitions
