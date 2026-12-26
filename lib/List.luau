local Signal = require("./Signal")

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

-- Don't rename these fields. Names that collide in Luau's table hash cost ~5 ns per method call.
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
		Signal.fire(self, value, oldValue)
	end
end

local function update(self: Internals, fn: (value: any) -> any)
	local value = fn(self._value)

	if value ~= nil then
		set(self, value)
	end
end

local function insert(self: Internals, item: any)
	local items = self._value

	table.insert(items, item)

	if self._connectionsHead then
		Signal.fire(self, items, items)
	end
end

local function remove(self: Internals, index: number)
	local items = self._value

	if items[index] ~= nil then
		table.remove(items, index)

		if self._connectionsHead then
			local replacedByMetamethod = not rawequal(self._value, items)

			if not replacedByMetamethod then
				Signal.fire(self, items, items)
			end
		end
	end
end

local methods: List<any> = {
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

	new = function<T>(value: { T }): List<T>
		return setmetatable({ _value = value, _connectionsHead = false }, metatable) :: any
	end,
}
