--!strict
-- 공용 로거. 모든 시스템은 print/warn 직접 호출 대신 태그와 레벨을 사용한다.

local GameConfig = require(script.Parent.Parent.Config.GameConfig)

local LEVELS: { [string]: number } = { Debug = 1, Info = 2, Warn = 3, Error = 4 }

local minLevel = LEVELS[GameConfig.Debug.LogLevel] or LEVELS.Info
if not GameConfig.Debug.Enabled then
	minLevel = math.max(minLevel, LEVELS.Warn)
end

local Log = {}

function Log.debug(tag: string, ...: any)
	if LEVELS.Debug >= minLevel then
		print(("[%s]"):format(tag), ...)
	end
end

function Log.info(tag: string, ...: any)
	if LEVELS.Info >= minLevel then
		print(("[%s]"):format(tag), ...)
	end
end

function Log.warn(tag: string, ...: any)
	if LEVELS.Warn >= minLevel then
		warn(("[%s]"):format(tag), ...)
	end
end

function Log.error(tag: string, message: string)
	error(("[%s] %s"):format(tag, message), 2)
end

return Log
