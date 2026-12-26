local Signal = require("./Signal")
local fire = Signal.fire -- check for handlers first, to save the call on every write without any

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

-- Don't rename these fields. `Signal` uses them by name, and names that collide in Luau's table hash cost ~5 ns
-- per method call.
type Internals = {
	_value: any,
	_connectionsHead: Signal.ConnectionNode | false, -- not nil, which falls through to `__index`: ~6 ns per write
}

local function get(self: Internals): any
	return self._value
end

local function set(self: Internals, value: any)
	local oldValue = self._value

	if value == oldValue and (type(value) ~= "table" or table.isfrozen(value)) then
		return
	end

	self._value = value

	if self._connectionsHead then
		fire(self, value, oldValue)
	end
end

local function update(self: Internals, fn: (value: any) -> any)
	local value = fn(self._value)

	if value ~= nil then
		set(self, value)
	end
end

local function put(self: Internals, key: any, item: any)
	local items = self._value
	local oldItem = items[key]

	-- A new table is a change even if `__eq` calls it equal, but an equal CFrame isn't.
	if item == oldItem and (type(item) ~= "table" or rawequal(item, oldItem)) then
		return
	end

	items[key] = item

	if self._connectionsHead then
		local replacedByMetamethod = not rawequal(self._value, items)

		if not replacedByMetamethod then
			fire(self, items, items)
		end
	end
end

local function remove(self: Internals, key: any)
	put(self, key, nil)
end

local methods: Dict<any, any> = {
	get = get,
	set = set,
	update = update,
	put = put,
	remove = remove,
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
