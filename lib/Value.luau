local Signal = require("./Signal")
local fire = Signal.fire -- check for handlers first, to save the call on every write without any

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
	set(self, fn(self._value))
end

local methods: Value<any> = {
	get = get,
	set = set,
	update = update,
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
