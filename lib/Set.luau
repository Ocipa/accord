local Shared = require("./Shared")
local Signal = require("./Signal")

export type Set<T> = {
	get: (self: any) -> { [T]: true },
	set: (self: any, value: { [T]: true }) -> (),
	update: (self: any, fn: (value: { [T]: true }) -> { [T]: true }?) -> (),
	insert: (self: any, item: T) -> (),
	remove: (self: any, item: T) -> (),
	connect: (self: any, fn: (value: { [T]: true }, oldValue: { [T]: true }) -> ()) -> Signal.Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: { [T]: true }, oldValue: { [T]: true }) -> ()) -> Signal.Connection,
	DisconnectAll: (self: any) -> (),
}

local methods: Set<any> = {
	get = Shared.get,
	set = Shared.set,
	update = Shared.updateCollection,
	insert = Shared.addKey,
	remove = Shared.removeKey,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local metatable = { __index = methods }

return {
	metatable = metatable,

	new = function<T>(value: { [T]: true }): Set<T>
		return setmetatable({ _value = value, _connectionsHead = false }, metatable) :: any
	end,
}
