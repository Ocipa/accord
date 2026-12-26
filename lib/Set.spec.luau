local test = require("@std/test")

local Accord = require("./")

local function record<T>(accord: Accord.Accord<T>)
	local calls: { { value: T, oldValue: T } } = {}
	accord:connect(function(value, oldValue)
		table.insert(calls, { value = value, oldValue = oldValue })
	end)

	return calls
end

test.suite("Set", function(suite)
	suite:case("holds the table it is given instead of a copy", function(assert)
		local first, second = {}, {}
		local tags = Accord.set(first)
		assert.that(rawequal(tags:get(), first))

		tags:set(second)

		assert.that(rawequal(tags:get(), second))
	end)

	suite:case("set insert fires when the item is new", function(assert)
		local tags: Accord.Set<string> = Accord.set({} :: { [string]: true })
		local calls = record(tags)

		tags:insert("fast")
		tags:insert("fast")

		assert.eq(tags:get(), { fast = true })
		assert.eq(#calls, 1)
	end)

	suite:case("set remove fires when the item existed", function(assert)
		local tags = Accord.set({ fast = true, small = true } :: { [string]: true })
		local calls = record(tags)

		tags:remove("fast")
		tags:remove("fast")

		assert.eq(tags:get(), { small = true })
		assert.eq(#calls, 1)
	end)

	suite:case("returning nil from update cancels", function(assert)
		local tags = Accord.set({ fast = true } :: { [string]: true })
		local calls = record(tags)

		tags:update(function()
			return nil
		end)

		assert.eq(tags:get(), { fast = true })
		assert.eq(#calls, 0)
	end)

	suite:case("connects and disconnects, also by the aliases", function(assert)
		local tags = Accord.set({} :: { [string]: true })
		assert.eq(tags.Connect, tags.connect)
		assert.eq(tags.DisconnectAll, tags.disconnectAll)

		local calls = record(tags)
		tags:insert("fast")
		tags:disconnectAll()
		tags:insert("small")

		assert.eq(#calls, 1)
	end)
end)
