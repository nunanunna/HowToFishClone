--!strict
-- 낚싯대 데이터. 개별 상수를 게임플레이 코드에 흩뿌리지 않는다.

export type RodDefinition = {
	Id: string,
	DisplayName: string,
	CastPower: {
		Forward: number, -- 최대 차지 시 전방 초기 속도 (studs/s)
		Vertical: number, -- 최대 차지 시 상방 초기 속도 (studs/s)
		MaxChargeSeconds: number,
	},
	MaxLineDistance: number,
	CastCooldownSeconds: number,
}

local RodDefinitions: { [string]: RodDefinition } = {
	BasicRod = {
		Id = "BasicRod",
		DisplayName = "Basic Rod",
		CastPower = {
			Forward = 80,
			Vertical = 40,
			MaxChargeSeconds = 1.2,
		},
		MaxLineDistance = 150,
		CastCooldownSeconds = 1.0,
	},
}

return RodDefinitions
