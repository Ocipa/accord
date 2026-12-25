local Signal = require("./Signal")

type Connection = Signal.Connection

-- For hooks. No kind is built from it.
export type Accord<T> = {
	get: (self: any) -> T,
	connect: (self: any, fn: (value: T, oldValue: T) -> ()) -> Connection,
}

export type Value<T> = {
	get: (self: any) -> T,
	set: (self: any, value: T) -> (),
	update: (self: any, fn: (value: T) -> T) -> (),
	connect: (self: any, fn: (value: T, oldValue: T) -> ()) -> Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: T, oldValue: T) -> ()) -> Connection,
	DisconnectAll: (self: any) -> (),
}

export type Dict<K, V> = {
	get: (self: any) -> { [K]: V },
	set: (self: any, value: { [K]: V }) -> (),
	update: (self: any, fn: (value: { [K]: V }) -> { [K]: V }?) -> (),
	put: (self: any, key: K, item: V) -> (),
	remove: (self: any, key: K) -> (),
	connect: (self: any, fn: (value: { [K]: V }, oldValue: { [K]: V }) -> ()) -> Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: { [K]: V }, oldValue: { [K]: V }) -> ()) -> Connection,
	DisconnectAll: (self: any) -> (),
}

export type List<T> = {
	get: (self: any) -> { T },
	set: (self: any, value: { T }) -> (),
	update: (self: any, fn: (value: { T }) -> { T }?) -> (),
	insert: (self: any, item: T) -> (),
	remove: (self: any, index: number) -> (),
	connect: (self: any, fn: (value: { T }, oldValue: { T }) -> ()) -> Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: { T }, oldValue: { T }) -> ()) -> Connection,
	DisconnectAll: (self: any) -> (),
}

export type Set<T> = {
	get: (self: any) -> { [T]: true },
	set: (self: any, value: { [T]: true }) -> (),
	update: (self: any, fn: (value: { [T]: true }) -> { [T]: true }?) -> (),
	insert: (self: any, item: T) -> (),
	remove: (self: any, item: T) -> (),
	connect: (self: any, fn: (value: { [T]: true }, oldValue: { [T]: true }) -> ()) -> Connection,
	disconnectAll: (self: any) -> (),

	-- alias
	Connect: (self: any, fn: (value: { [T]: true }, oldValue: { [T]: true }) -> ()) -> Connection,
	DisconnectAll: (self: any) -> (),
}

-- What an accord holds at runtime. The exported types leave this out.
--
-- These two names don't collide in Luau's table hash. A pair that collides costs
-- about 5 ns on every method call, so don't rename either one.
type Internals = {
	_value: any,
	_connectionsHead: Signal.ConnectionNode?, -- `false` when empty, see Connectable in Signal
}

-- Stops once a handler has set a newer value, because every handler already got
-- that one. The rest of the handlers would otherwise end on the older value.
--
-- Callers check for handlers first, which saves a function call on every write
-- that has none.
local function fire(self: Internals, value: any, oldValue: any)
	local connection = self._connectionsHead

	while connection do
		if connection.connected then
			Signal.runHandler(connection._fn, value, oldValue)

			-- NaN is never equal to itself, but NaN after NaN isn't a newer value.
			local newest = self._value
			if not rawequal(newest, value) and (newest == newest or value == value) then
				return
			end
		end

		connection = connection._next
	end
end

local function get(self: Internals): any
	return self._value
end

local function set(self: Internals, value: any)
	local oldValue = self._value

	-- The same unfrozen table counts as a change, because it may have been edited.
	if value == oldValue and (type(value) ~= "table" or table.isfrozen(value)) then
		return
	end

	self._value = value

	if self._connectionsHead then
		fire(self, value, oldValue)
	end
end

-- Returning nil cancels, but it doesn't undo edits that fn made to the table.
local function updateCollection(self: Internals, fn: (value: any) -> any)
	local value = fn(self._value)

	if value ~= nil then
		set(self, value)
	end
end

local function put(self: Internals, key: any, item: any)
	local items = self._value

	if items[key] == item then
		return
	end

	items[key] = item

	if self._connectionsHead then
		fire(self, items, items)
	end
end

local function removeKey(self: Internals, key: any)
	put(self, key, nil)
end

local valueMethods: Value<any> = {
	get = get,
	set = set,
	update = function(self: Internals, fn)
		set(self, fn(self._value))
	end,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,

	-- alias
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local dictMethods: Dict<any, any> = {
	get = get,
	set = set,
	update = updateCollection,
	put = put,
	remove = removeKey,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,

	-- alias
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local listMethods: List<any> = {
	get = get,
	set = set,
	update = updateCollection,
	insert = function(self: Internals, item)
		local items = self._value

		table.insert(items, item)

		if self._connectionsHead then
			fire(self, items, items)
		end
	end,
	remove = function(self: Internals, index)
		local items = self._value

		if items[index] == nil then
			return
		end

		table.remove(items, index)

		if self._connectionsHead then
			fire(self, items, items)
		end
	end,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,

	-- alias
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local setMethods: Set<any> = {
	get = get,
	set = set,
	update = updateCollection,
	insert = function(self: Internals, item)
		put(self, item, true)
	end,
	remove = removeKey,
	connect = Signal.connect,
	disconnectAll = Signal.disconnectAll,

	-- alias
	Connect = Signal.connect,
	DisconnectAll = Signal.disconnectAll,
}

local valueMeta = { __index = valueMethods }
local dictMeta = { __index = dictMethods }
local listMeta = { __index = listMethods }
local setMeta = { __index = setMethods }

return {
	value = function<T>(value: T): Value<T>
		return setmetatable({ _value = value, _connectionsHead = false }, valueMeta) :: any
	end,

	dict = function<K, V>(value: { [K]: V }): Dict<K, V>
		return setmetatable({ _value = value, _connectionsHead = false }, dictMeta) :: any
	end,

	list = function<T>(value: { T }): List<T>
		return setmetatable({ _value = value, _connectionsHead = false }, listMeta) :: any
	end,

	set = function<T>(value: { [T]: true }): Set<T>
		return setmetatable({ _value = value, _connectionsHead = false }, setMeta) :: any
	end,

	is = function(value: unknown): boolean
		local metatable = getmetatable(value :: any)

		return metatable == valueMeta or metatable == dictMeta or metatable == listMeta or metatable == setMeta
	end,
}
