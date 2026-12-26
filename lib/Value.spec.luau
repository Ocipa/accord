local test = require("@std/test")

local Accord = require("./")

local function record<T>(accord: Accord.Accord<T>)
	local calls: { { value: T, oldValue: T } } = {}
	accord:connect(function(value, oldValue)
		table.insert(calls, { value = value, oldValue = oldValue })
	end)

	return calls
end

test.suite("Value", function(suite)
	suite:case("holds the table it is given instead of a copy", function(assert)
		local first, second = {}, {}
		local accord = Accord.value(first)
		assert.that(rawequal(accord:get(), first))

		accord:set(second)

		assert.that(rawequal(accord:get(), second))
	end)

	suite:case("set fires when the value differs", function(assert)
		local count = Accord.value(0)
		local calls = record(count)

		count:set(1)
		count:set(1)
		count:set(2)

		assert.eq(calls, { { value = 1, oldValue = 0 }, { value = 2, oldValue = 1 } })
	end)

	suite:case("set stores nil and functions like any other value", function(assert)
		local callback = Accord.value(nil :: (() -> ())?)
		local calls = record(callback)
		local runs = 0
		local function run()
			runs += 1
		end

		callback:set(nil)
		assert.eq(#calls, 0)
		callback:set(run)
		assert.eq(callback:get(), run)
		callback:set(nil)
		assert.eq(callback:get(), nil)

		assert.eq(#calls, 2)
		assert.eq(runs, 0)
	end)

	suite:case("set fires for the same table unless it is frozen", function(assert)
		local unfrozen, frozen = {}, table.freeze({})
		local accord = Accord.value(unfrozen)
		local calls = record(accord)

		accord:set(unfrozen)
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, unfrozen))
		assert.that(rawequal(calls[1].oldValue, unfrozen))

		accord:set(frozen)
		accord:set(frozen)
		assert.eq(#calls, 2)
		assert.that(rawequal(calls[2].value, frozen))
		assert.that(rawequal(calls[2].oldValue, unfrozen))
	end)

	suite:case("set does not fire for equal userdata", function(assert)
		local function equalToAll()
			return true
		end
		local older, equal = newproxy(true), newproxy(true)
		getmetatable(older).__eq = equalToAll
		getmetatable(equal).__eq = equalToAll
		local position = Accord.value(older)
		local calls = record(position)

		position:set(equal)

		assert.eq(#calls, 0)
	end)

	suite:case("update sets what the callback returns, also nil", function(assert)
		local count = Accord.value(1 :: number?)
		local calls = record(count)

		count:update(function(value)
			return (value :: number) + 1
		end)
		count:update(function(value)
			return value
		end)
		count:update(function()
			return nil
		end)

		assert.eq(count:get(), nil)
		assert.eq(calls, { { value = 2, oldValue = 1 }, { value = nil, oldValue = 2 } })
	end)

	suite:case("update fires for the same table unless it is frozen", function(assert)
		local items = {}
		local accord = Accord.value(items)
		local calls = record(accord)
		local function same(value: any): any
			return value
		end

		accord:update(same)
		assert.eq(#calls, 1)

		table.freeze(items)
		accord:update(same)
		assert.eq(#calls, 1)
	end)

	suite:case("connects and disconnects, also by the aliases", function(assert)
		local count: Accord.Value<number> = Accord.value(0)
		assert.eq(count.Connect, count.connect)
		assert.eq(count.DisconnectAll, count.disconnectAll)

		local calls = record(count)
		count:set(1)
		count:disconnectAll()
		count:set(2)

		assert.eq(#calls, 1)
	end)
end)
