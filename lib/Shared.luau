local Signal = require("./Signal")
local fire = Signal.fire -- check for handlers first, to save the call on every write without any

-- Don't rename these fields. Names that collide in Luau's table hash cost ~5 ns per method call.
export type Internals = {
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

-- Only values use this. It is here because Luau only inlines `set` within its own file: ~6 ns per update.
local function updateValue(self: Internals, fn: (value: any) -> any)
	set(self, fn(self._value))
end

local function updateCollection(self: Internals, fn: (value: any) -> any)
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

-- Only sets use this. It is here because Luau only inlines `put` within its own file: ~24 ns per insert.
local function addKey(self: Internals, key: any)
	put(self, key, true)
end

local function removeKey(self: Internals, key: any)
	put(self, key, nil)
end

return {
	get = get,
	set = set,
	updateValue = updateValue,
	updateCollection = updateCollection,
	put = put,
	addKey = addKey,
	removeKey = removeKey,
}
