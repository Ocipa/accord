local Signal = require("./Signal")
local fire = Signal.fire -- check for handlers first, to save the call on every write without any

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

local function put(self: Internals, item: any, present: true?)
	local items = self._value

	if items[item] == present then
		return
	end

	items[item] = present

	if self._connectionsHead then
		local replacedByMetamethod = not rawequal(self._value, items)

		if not replacedByMetamethod then
			fire(self, items, items)
		end
	end
end

local function insert(self: Internals, item: any)
	put(self, item, true)
end

local function remove(self: Internals, item: any)
	put(self, item, nil)
end

local methods: Set<any> = {
	get = get,
	set = set,
	update = update,
	insert = insert,
	remove = remove,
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
