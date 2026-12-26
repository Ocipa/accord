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

	suite:case("returning nil from update sets nil on a value", function(assert)
		local name = Accord.value("a" :: string?)
		local calls = record(name)

		name:update(function()
			return nil
		end)

		assert.eq(name:get(), nil)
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
