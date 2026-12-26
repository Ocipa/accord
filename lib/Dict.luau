local Shared = require("./Shared")
local Signal = require("./Signal")

export type Dict<K, V> = {
	get: (self: any) -> { [K]: V },
	set: (self: any, value: { [K]: V }) -> (),
	update: (self: any, fn: (value: { [K]: V }) -> { [K]: V }?) -> (),
	put: (self: any, key: K, item: V) -> (),
	remove: (self: any, key: K) -> (),
	connect: (self: any, fn: (value: { [K]: V }, oldValue: { [K]: V }) -> ()) -> Signal.Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: { [K]: V }, oldValue: { [K]: V }) -> ()) -> Signal.Connection,
	DisconnectAll: (self: any) -> (),
}

local methods: Dict<any, any> = {
	get = Shared.get,
	set = Shared.set,
	update = Shared.updateCollection,
	put = Shared.put,
	remove = Shared.removeKey,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local metatable = { __index = methods }

return {
	metatable = metatable,

	new = function<K, V>(value: { [K]: V }): Dict<K, V>
		return setmetatable({ _value = value, _connectionsHead = false }, metatable) :: any
	end,
}
