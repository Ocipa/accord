local test = require("@std/test")

local Shared = require("./Shared")
local Signal = require("./Signal")

local equalToAll = {
	__eq = function()
		return true
	end,
}

local function newInternals(value: any): Shared.Internals
	return { _value = value, _connectionsHead = false }
end

local function record(accord: Shared.Internals)
	local calls: { { value: any, oldValue: any } } = {}
	Signal.connect(accord, function(value, oldValue)
		table.insert(calls, { value = value, oldValue = oldValue })
	end)

	return calls
end

local function same(value: any): any
	return value
end

test.suite("Shared", function(suite)
	suite:case("get and set hold the table itself instead of a copy", function(assert)
		local first, second = {}, {}
		local accord = newInternals(first)
		assert.that(rawequal(Shared.get(accord), first))

		Shared.set(accord, second)

		assert.that(rawequal(Shared.get(accord), second))
	end)

	suite:case("set fires when the value differs", function(assert)
		local count = newInternals(0)
		local calls = record(count)

		Shared.set(count, 1)
		Shared.set(count, 1)
		Shared.set(count, 2)

		assert.eq(calls, { { value = 1, oldValue = 0 }, { value = 2, oldValue = 1 } })
	end)

	suite:case("set stores nil and functions like any other value", function(assert)
		local callback = newInternals(nil)
		local calls = record(callback)
		local runs = 0
		local function run()
			runs += 1
		end

		Shared.set(callback, nil)
		assert.eq(#calls, 0)
		Shared.set(callback, run)
		assert.eq(Shared.get(callback), run)
		Shared.set(callback, nil)
		assert.eq(Shared.get(callback), nil)

		assert.eq(#calls, 2)
		assert.eq(runs, 0)
	end)

	suite:case("set fires for the same table unless it is frozen", function(assert)
		local unfrozen, frozen = {}, table.freeze({})
		local accord = newInternals(unfrozen)
		local calls = record(accord)

		Shared.set(accord, unfrozen)
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, unfrozen))
		assert.that(rawequal(calls[1].oldValue, unfrozen))

		Shared.set(accord, frozen)
		Shared.set(accord, frozen)
		assert.eq(#calls, 2)
		assert.that(rawequal(calls[2].value, frozen))
		assert.that(rawequal(calls[2].oldValue, unfrozen))
	end)

	suite:case("updateValue sets what the callback returns, also nil", function(assert)
		local count = newInternals(1)
		local calls = record(count)

		Shared.updateValue(count, function(value)
			return value + 1
		end)
		Shared.updateValue(count, same)
		Shared.updateValue(count, function()
			return nil
		end)

		assert.eq(calls, { { value = 2, oldValue = 1 }, { value = nil, oldValue = 2 } })
	end)

	suite:case("updateCollection can replace the table", function(assert)
		local older, newer = {}, {}
		local accord = newInternals(older)
		local calls = record(accord)

		Shared.updateCollection(accord, function()
			return newer
		end)

		assert.that(rawequal(Shared.get(accord), newer))
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newer))
		assert.that(rawequal(calls[1].oldValue, older))
	end)

	suite:case("returning nil from updateCollection cancels, but keeps edits", function(assert)
		local items = {}
		local accord = newInternals(items)
		local calls = record(accord)

		Shared.updateCollection(accord, function(value)
			value[1] = true
			return nil
		end)

		assert.eq(#calls, 0)
		assert.that(rawequal(Shared.get(accord), items))
		assert.eq(items, { true })
	end)

	suite:case("both updates fire for the same table unless it is frozen", function(assert)
		local updates: { [string]: any } = {
			updateValue = Shared.updateValue,
			updateCollection = Shared.updateCollection,
		}

		for name, update in updates do
			local items = {}
			local accord = newInternals(items)
			local calls = record(accord)

			update(accord, same)
			assert.eq(#calls, 1, name)

			table.freeze(items)
			update(accord, same)
			assert.eq(#calls, 1, name)
		end
	end)

	suite:case("put, addKey and removeKey keep the table and pass it as both values", function(assert)
		local items = {}
		local accord = newInternals(items)
		local calls = record(accord)

		Shared.put(accord, "red", 1)
		assert.eq(items, { red = 1 })
		Shared.addKey(accord, "fast")
		assert.eq(items, { red = 1, fast = true })
		Shared.removeKey(accord, "red")
		assert.eq(items, { fast = true })

		assert.that(rawequal(Shared.get(accord), items))
		assert.eq(#calls, 3)
		for _, call in calls do
			assert.that(rawequal(call.value, items))
			assert.that(rawequal(call.oldValue, items))
		end
	end)

	suite:case("put, addKey and removeKey do not fire when nothing changes", function(assert)
		local accord = newInternals({ red = 1, fast = true })
		local calls = record(accord)

		Shared.put(accord, "red", 1)
		Shared.addKey(accord, "fast")
		Shared.removeKey(accord, "blue")

		assert.eq(#calls, 0)
	end)

	suite:case("put does not fire for the same table, even after an edit", function(assert)
		local sword = { count = 1 }
		local items = newInternals({ sword = sword })
		local calls = record(items)

		sword.count = 2
		Shared.put(items, "sword", sword)
		assert.eq(#calls, 0)

		Shared.put(items, "sword", { count = 2 })
		assert.eq(#calls, 1)
	end)

	suite:case("put fires for a new table that __eq calls equal", function(assert)
		local older, newer = setmetatable({}, equalToAll), setmetatable({}, equalToAll)
		local items = newInternals({ sword = older })
		local calls = record(items)

		Shared.put(items, "sword", newer)

		assert.that(rawequal(Shared.get(items).sword, newer))
		assert.eq(#calls, 1)
	end)

	suite:case("set and put do not fire for equal userdata", function(assert)
		local older, equal = newproxy(true), newproxy(true)
		getmetatable(older).__eq = equalToAll.__eq
		getmetatable(equal).__eq = equalToAll.__eq
		local position = newInternals(older)
		local positions = newInternals({ spawn = older })
		local calls = { record(position), record(positions) }

		Shared.set(position, equal)
		Shared.put(positions, "spawn", equal)

		assert.eq(calls, { {}, {} })
	end)

	suite:case("put does not fire for a table that a metamethod replaced", function(assert)
		local newest = {}
		local accord: Shared.Internals
		accord = newInternals(setmetatable({}, {
			__newindex = function()
				Shared.set(accord, newest)
			end,
		}))
		local calls = record(accord)

		Shared.put(accord, "red", 1)

		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newest))
	end)
end)
