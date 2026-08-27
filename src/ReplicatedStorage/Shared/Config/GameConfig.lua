--!strict
-- 시스템 수준 전역 설정만 둔다. 게임플레이 상수는 Shared/Definitions의 데이터 테이블에 둔다.

local GameConfig = {
	Version = "0.1.0",
	DataVersion = 1,

	MaxPlayers = 8,

	Camera = {
		FOV = 80,
		SprintFOV = 86,
		MouseSensitivityRadPerPixel = 0.0045,
	},

	Debug = {
		Enabled = true,
		LogLevel = "Debug", -- "Debug" | "Info" | "Warn" | "Error"
	},
}

return GameConfig
