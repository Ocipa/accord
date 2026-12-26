local test = require("@std/test")

local Accord = require("./")

local function record<T>(accord: Accord.Accord<T>)
	local calls: { { value: T, oldValue: T } } = {}
	accord:connect(function(value, oldValue)
		table.insert(calls, { value = value, oldValue = oldValue })
	end)

	return calls
end

test.suite("List", function(suite)
	suite:case("holds the table it is given instead of a copy", function(assert)
		local first, second = {}, {}
		local names = Accord.list(first)
		assert.that(rawequal(names:get(), first))

		names:set(second)

		assert.that(rawequal(names:get(), second))
	end)

	suite:case("set fires for a different table, also with equal items", function(assert)
		local older, newer = { "a" }, { "a" }
		local names = Accord.list(older)
		local calls = record(names)

		names:set(newer)

		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newer))
		assert.that(rawequal(calls[1].oldValue, older))
	end)

	suite:case("set fires for the same table unless it is frozen", function(assert)
		local unfrozen: { string } = {}
		local frozen: any = table.freeze({})
		local names = Accord.list(unfrozen)
		local calls = record(names)

		names:set(unfrozen)
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, unfrozen))
		assert.that(rawequal(calls[1].oldValue, unfrozen))

		names:set(frozen)
		names:set(frozen)
		assert.eq(#calls, 2)
		assert.that(rawequal(calls[2].value, frozen))
		assert.that(rawequal(calls[2].oldValue, unfrozen))
	end)

	suite:case("list insert appends and always fires", function(assert)
		local names: Accord.List<string> = Accord.list({ "a" })
		local calls = record(names)

		names:insert("b")
		names:insert("b")

		assert.eq(names:get(), { "a", "b", "b" })
		assert.eq(#calls, 2)
	end)

	suite:case("list remove fires when the index existed", function(assert)
		local names = Accord.list({ "a", "b", "c" })
		local calls = record(names)

		names:remove(1)
		assert.eq(names:get(), { "b", "c" })
		assert.eq(#calls, 1)

		for _, index in { 0, 3, -1, 1.5 } do
			names:remove(index)
		end
		-- table.find returns nil for a missing item, and table.remove would then
		-- remove the last one.
		names:remove(table.find(names:get(), "a") :: any)
		assert.eq(names:get(), { "b", "c" })
		assert.eq(#calls, 1)
	end)

	suite:case("list insert and remove keep the table and pass it as both values", function(assert)
		local items: { string } = {}
		local names = Accord.list(items)
		local calls = record(names)

		names:insert("a")
		names:remove(1)

		assert.that(rawequal(names:get(), items))
		assert.eq(#calls, 2)
		for _, call in calls do
			assert.that(rawequal(call.value, items))
			assert.that(rawequal(call.oldValue, items))
		end
	end)

	suite:case("list remove does not fire for a table that a metamethod replaced", function(assert)
		local newest = {}
		local names: any
		names = Accord.list(setmetatable({}, {
			__index = function()
				names:set(newest)
				return "a"
			end,
		}))
		local calls = record(names)

		names:remove(1)

		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newest))
	end)

	suite:case("every handler ends on the newest items when one edits the table", function(assert)
		local names = Accord.list({} :: { string })
		local lengths = {}
		for i = 1, 3 do
			names:connect(function(items)
				lengths[i] = #items
				if i == 2 and #items == 1 then
					names:insert("b")
				end
			end)
		end

		names:insert("a")

		assert.eq(lengths, { 2, 2, 2 })
	end)

	suite:case("every handler ends on the newest table when one sets the accord", function(assert)
		local older, newest = {}, {}
		local names = Accord.list({})
		local last = {}
		for i = 1, 3 do
			names:connect(function(value)
				last[i] = value
				if i == 2 and rawequal(value, older) then
					names:set(newest)
				end
			end)
		end

		names:set(older)

		assert.that(rawequal(names:get(), newest))
		for i = 1, 3 do
			assert.that(rawequal(last[i], newest))
		end
	end)

	suite:case("update can replace the table", function(assert)
		local older, newer = {}, {}
		local names = Accord.list(older)
		local calls = record(names)

		names:update(function()
			return newer
		end)

		assert.that(rawequal(names:get(), newer))
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newer))
		assert.that(rawequal(calls[1].oldValue, older))
	end)

	suite:case("returning nil from update cancels, but keeps edits", function(assert)
		local items: { string } = {}
		local names = Accord.list(items)
		local calls = record(names)

		names:update(function(value)
			value[1] = "a"
			return nil
		end)

		assert.eq(#calls, 0)
		assert.that(rawequal(names:get(), items))
		assert.eq(items, { "a" })
	end)

	suite:case("update fires for the same table unless it is frozen", function(assert)
		local items = {}
		local names = Accord.list(items)
		local calls = record(names)
		local function same(value: any): any
			return value
		end

		names:update(same)
		assert.eq(#calls, 1)

		table.freeze(items)
		names:update(same)
		assert.eq(#calls, 1)
	end)

	suite:case("connects and disconnects, also by the aliases", function(assert)
		local names = Accord.list({} :: { string })
		assert.eq(names.Connect, names.connect)
		assert.eq(names.DisconnectAll, names.disconnectAll)

		local calls = record(names)
		names:insert("a")
		names:disconnectAll()
		names:insert("b")

		assert.eq(#calls, 1)
	end)
end)
