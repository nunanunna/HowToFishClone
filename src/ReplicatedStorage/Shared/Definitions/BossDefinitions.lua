--!strict
-- 보스 데이터. 스펙 §34: 보스는 HP만 높은 물고기가 아니라 하나의 물리 기믹을 갖는다.
-- Shellback의 기믹은 "돌진 → 바위에 충돌 → 기절 → 그때만 공격 가능"이다.
-- 그래서 Health를 올리는 것보다 StunDuration과 사이클 길이가 난이도를 좌우한다.

export type BossDefinition = {
	Id: string,
	DisplayName: string,
	Health: number,
	Size: Vector3,
	Color: Color3,

	-- 아레나
	ArenaCenter: Vector3,
	ArenaRadius: number,
	-- 돌진이 부딪힐 바위. 이게 없으면 기절이 일어나지 않아 게임이 성립하지 않는다.
	Rocks: { Vector3 },

	-- 상태 지속시간
	IdleMin: number,
	IdleMax: number,
	TargetDuration: number, -- 노려보며 멈추는 예고 시간. 이게 있어야 회피할 수 있다.
	ChargeSpeed: number,
	ChargeMaxSeconds: number,
	StunSeconds: number, -- 공격 기회
	RecoverSeconds: number,

	-- 플레이어와 부딪혔을 때. 죽이지 않는다 (스펙 §36의 friendly physics).
	PlayerKnockback: number,

	Reward: { Cash: number },
}

local ARENA_CENTER = Vector3.new(-70, 3, 25)

local BossDefinitions: { [string]: BossDefinition } = {
	Shellback = {
		Id = "Shellback",
		DisplayName = "Shellback",
		Health = 300,
		Size = Vector3.new(11, 6, 13),
		Color = Color3.fromRGB(155, 90, 70),

		ArenaCenter = ARENA_CENTER,
		ArenaRadius = 46,
		Rocks = {
			ARENA_CENTER + Vector3.new(30, 1, 0),
			ARENA_CENTER + Vector3.new(-18, 1, 26),
			ARENA_CENTER + Vector3.new(-15, 1, -27),
		},

		IdleMin = 1.0,
		IdleMax = 1.8,
		TargetDuration = 1.1,
		ChargeSpeed = 58,
		ChargeMaxSeconds = 2.6,
		-- 4.5초로 시작했으나 유도 위치에서 기절한 보스까지 달려가는 데만 2~3초가 걸려
		-- 공격 기회가 사실상 없었다. 바위 유도 구조상 플레이어는 항상 보스 반대편에 있으므로
		-- 이동 시간을 감안한 값이어야 한다.
		StunSeconds = 7,
		RecoverSeconds = 1.4,

		PlayerKnockback = 95,

		Reward = { Cash = 250 },
	},
}

return BossDefinitions
