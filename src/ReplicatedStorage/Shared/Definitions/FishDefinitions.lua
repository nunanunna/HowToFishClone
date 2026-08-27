--!strict
-- 물고기 종 데이터. 개별 상수를 게임플레이 코드에 흩뿌리지 않는다.
-- MVP: Pinehook Island 4종 + Golden Tiny Fin 희귀 변종.

export type FishDefinition = {
	Id: string,
	DisplayName: string,
	BaseValue: number,
	SpawnWeight: number,
	Bite: { MinWait: number, MaxWait: number },
	Movement: { Speed: number, TurnRate: number },
	Fishing: { FightStrength: number, ReelResistance: number, MaxTensionPressure: number },
	Combat: { Health: number },
	Physics: { Mass: number, FlopPower: number, FlopIntervalMin: number, FlopIntervalMax: number },
	Appearance: { Size: Vector3, Color: Color3 },
}

local FishDefinitions: { [string]: FishDefinition } = {
	TinyFin = {
		Id = "TinyFin",
		DisplayName = "Tiny Fin",
		BaseValue = 8,
		SpawnWeight = 55,
		Bite = { MinWait = 2, MaxWait = 6 },
		Movement = { Speed = 8, TurnRate = 2 },
		Fishing = { FightStrength = 0.2, ReelResistance = 0.2, MaxTensionPressure = 0.3 },
		Combat = { Health = 20 },
		Physics = { Mass = 1, FlopPower = 12, FlopIntervalMin = 0.5, FlopIntervalMax = 1.4 },
		Appearance = { Size = Vector3.new(0.5, 0.5, 1.4), Color = Color3.fromRGB(120, 165, 220) },
	},
	Rockfish = {
		Id = "Rockfish",
		DisplayName = "Rockfish",
		BaseValue = 15,
		SpawnWeight = 25,
		Bite = { MinWait = 3, MaxWait = 7 },
		Movement = { Speed = 5, TurnRate = 1.5 },
		Fishing = { FightStrength = 0.35, ReelResistance = 0.4, MaxTensionPressure = 0.45 },
		Combat = { Health = 35 },
		Physics = { Mass = 2.5, FlopPower = 9, FlopIntervalMin = 0.7, FlopIntervalMax = 1.8 },
		Appearance = { Size = Vector3.new(0.8, 0.7, 1.8), Color = Color3.fromRGB(140, 120, 100) },
	},
	BlueClaw = {
		Id = "BlueClaw",
		DisplayName = "Blue Claw",
		BaseValue = 30,
		SpawnWeight = 12,
		Bite = { MinWait = 4, MaxWait = 9 },
		Movement = { Speed = 4, TurnRate = 3 },
		Fishing = { FightStrength = 0.5, ReelResistance = 0.55, MaxTensionPressure = 0.55 },
		Combat = { Health = 50 },
		Physics = { Mass = 3, FlopPower = 16, FlopIntervalMin = 0.4, FlopIntervalMax = 1.0 },
		Appearance = { Size = Vector3.new(1.4, 0.6, 1.4), Color = Color3.fromRGB(70, 110, 200) },
	},
	LongEel = {
		Id = "LongEel",
		DisplayName = "Long Eel",
		BaseValue = 45,
		SpawnWeight = 6,
		Bite = { MinWait = 5, MaxWait = 11 },
		Movement = { Speed = 10, TurnRate = 4 },
		Fishing = { FightStrength = 0.6, ReelResistance = 0.5, MaxTensionPressure = 0.6 },
		Combat = { Health = 40 },
		Physics = { Mass = 2, FlopPower = 20, FlopIntervalMin = 0.3, FlopIntervalMax = 0.9 },
		Appearance = { Size = Vector3.new(0.45, 0.45, 3.2), Color = Color3.fromRGB(90, 130, 90) },
	},
	GoldenTinyFin = {
		Id = "GoldenTinyFin",
		DisplayName = "Golden Tiny Fin",
		BaseValue = 40, -- TinyFin x5 (희귀 변종 배수)
		SpawnWeight = 2,
		Bite = { MinWait = 2, MaxWait = 6 },
		Movement = { Speed = 11, TurnRate = 3 },
		Fishing = { FightStrength = 0.3, ReelResistance = 0.3, MaxTensionPressure = 0.35 },
		Combat = { Health = 25 },
		Physics = { Mass = 1, FlopPower = 15, FlopIntervalMin = 0.4, FlopIntervalMax = 1.2 },
		Appearance = { Size = Vector3.new(0.5, 0.5, 1.4), Color = Color3.fromRGB(235, 190, 60) },
	},
}

return FishDefinitions
