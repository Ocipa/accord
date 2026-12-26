local Shared = require("./Shared")
local Signal = require("./Signal")
local set = Shared.set

export type Value<T> = {
	get: (self: any) -> T,
	set: (self: any, value: T) -> (),
	update: (self: any, fn: (value: T) -> T) -> (),
	connect: (self: any, fn: (value: T, oldValue: T) -> ()) -> Signal.Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: T, oldValue: T) -> ()) -> Signal.Connection,
	DisconnectAll: (self: any) -> (),
}

local methods: Value<any> = {
	get = Shared.get,
	set = set,
	update = function(self: Shared.Internals, fn)
		set(self, fn(self._value))
	end,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local metatable = { __index = methods }

return {
	metatable = metatable,

	new = function<T>(value: T): Value<T>
		return setmetatable({ _value = value, _connectionsHead = false }, metatable) :: any
	end,
}
