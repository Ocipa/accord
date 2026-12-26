local test = require("@std/test")

local Accord = require("./")

local function record<T>(accord: Accord.Accord<T>)
	local calls: { { value: T, oldValue: T } } = {}
	accord:connect(function(value, oldValue)
		table.insert(calls, { value = value, oldValue = oldValue })
	end)

	return calls
end

test.suite("Dict", function(suite)
	suite:case("holds the table it is given instead of a copy", function(assert)
		local first, second = {}, {}
		local scores = Accord.dict(first)
		assert.that(rawequal(scores:get(), first))

		scores:set(second)

		assert.that(rawequal(scores:get(), second))
	end)

	suite:case("dict put fires when the item at the key changed", function(assert)
		local scores: Accord.Dict<string, number> = Accord.dict({} :: { [string]: number })
		local calls = record(scores)

		scores:put("red", 1)
		assert.eq(#calls, 1)
		scores:put("red", 1)
		assert.eq(#calls, 1)
		scores:put("red", 2)
		assert.eq(#calls, 2)

		assert.eq(scores:get(), { red = 2 })
	end)

	suite:case("dict remove fires when the key existed", function(assert)
		local flags = Accord.dict({ on = true, off = false } :: { [string]: boolean })
		local calls = record(flags)

		flags:remove("off")
		assert.eq(#calls, 1)
		flags:remove("off")
		assert.eq(#calls, 1)

		assert.eq(flags:get(), { on = true })
	end)

	suite:case("returning nil from update cancels", function(assert)
		local scores = Accord.dict({ red = 1 } :: { [string]: number })
		local calls = record(scores)

		scores:update(function()
			return nil
		end)

		assert.eq(scores:get(), { red = 1 })
		assert.eq(#calls, 0)
	end)

	suite:case("connects and disconnects, also by the aliases", function(assert)
		local scores = Accord.dict({} :: { [string]: number })
		assert.eq(scores.Connect, scores.connect)
		assert.eq(scores.DisconnectAll, scores.disconnectAll)

		local calls = record(scores)
		scores:put("red", 1)
		scores:disconnectAll()
		scores:put("red", 2)

		assert.eq(#calls, 1)
	end)
end)
