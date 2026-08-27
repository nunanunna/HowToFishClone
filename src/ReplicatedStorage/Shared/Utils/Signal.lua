--!strict
-- 경량 시그널. BindableEvent와 달리 인자 복사 비용 없이 콜백을 직접 호출한다.

local Signal = {}
Signal.__index = Signal

export type Connection = { Disconnect: (self: Connection) -> () }

function Signal.new()
	return setmetatable({ _handlers = {} :: { [(...any) -> ()]: boolean } }, Signal)
end

function Signal:Connect(fn: (...any) -> ()): Connection
	local handlers = self._handlers
	handlers[fn] = true
	local connection = {}
	function connection.Disconnect()
		handlers[fn] = nil
	end
	return connection :: any
end

function Signal:Fire(...: any)
	for fn in pairs(self._handlers) do
		task.spawn(fn, ...)
	end
end

return Signal
