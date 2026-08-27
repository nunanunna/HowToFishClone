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
	ReelPower: number, -- 릴링 속도 배수 (FishService의 기본 속도에 곱해진다)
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
		ReelPower = 1,
	},
	HeavyRod = {
		Id = "HeavyRod",
		DisplayName = "Heavy Rod",
		-- 더 멀리 던지고 더 강하게 감는 대신 캐스트가 느리다. 트레이드오프가 있어야 선택이 의미를 갖는다.
		CastPower = {
			Forward = 125,
			Vertical = 52,
			MaxChargeSeconds = 1.5,
		},
		MaxLineDistance = 220,
		CastCooldownSeconds = 1.35,
		ReelPower = 1.35,
	},
}

return RodDefinitions
