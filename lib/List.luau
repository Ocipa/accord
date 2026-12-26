local Shared = require("./Shared")
local Signal = require("./Signal")
local fire = Signal.fire -- check for handlers first, to save the call on every write without any

export type List<T> = {
	get: (self: any) -> { T },
	set: (self: any, value: { T }) -> (),
	update: (self: any, fn: (value: { T }) -> { T }?) -> (),
	insert: (self: any, item: T) -> (),
	remove: (self: any, index: number) -> (),
	connect: (self: any, fn: (value: { T }, oldValue: { T }) -> ()) -> Signal.Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: { T }, oldValue: { T }) -> ()) -> Signal.Connection,
	DisconnectAll: (self: any) -> (),
}

local methods: List<any> = {
	get = Shared.get,
	set = Shared.set,
	update = Shared.updateCollection,
	insert = function(self: Shared.Internals, item)
		local items = self._value

		table.insert(items, item)

		if self._connectionsHead then
			fire(self, items, items)
		end
	end,
	remove = function(self: Shared.Internals, index)
		local items = self._value

		if items[index] ~= nil then
			table.remove(items, index)

			if self._connectionsHead then
				local replacedByMetamethod = not rawequal(self._value, items)

				if not replacedByMetamethod then
					fire(self, items, items)
				end
			end
		end
	end,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local metatable = { __index = methods }

return {
	metatable = metatable,

	new = function<T>(value: { T }): List<T>
		return setmetatable({ _value = value, _connectionsHead = false }, metatable) :: any
	end,
}
