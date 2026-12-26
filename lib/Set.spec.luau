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

	suite:case("set fires for a different table, also with equal items", function(assert)
		local older: { [string]: true } = { fast = true }
		local newer: { [string]: true } = { fast = true }
		local tags = Accord.set(older)
		local calls = record(tags)

		tags:set(newer)

		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newer))
		assert.that(rawequal(calls[1].oldValue, older))
	end)

	suite:case("set fires for the same table unless it is frozen", function(assert)
		local unfrozen: { [string]: true } = {}
		local frozen: any = table.freeze({})
		local tags = Accord.set(unfrozen)
		local calls = record(tags)

		tags:set(unfrozen)
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, unfrozen))
		assert.that(rawequal(calls[1].oldValue, unfrozen))

		tags:set(frozen)
		tags:set(frozen)
		assert.eq(#calls, 2)
		assert.that(rawequal(calls[2].value, frozen))
		assert.that(rawequal(calls[2].oldValue, unfrozen))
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

	suite:case("set insert and remove keep the table and pass it as both values", function(assert)
		local items: { [string]: true } = {}
		local tags = Accord.set(items)
		local calls = record(tags)

		tags:insert("fast")
		assert.eq(items, { fast = true })
		tags:remove("fast")
		assert.eq(items, {})

		assert.that(rawequal(tags:get(), items))
		assert.eq(#calls, 2)
		for _, call in calls do
			assert.that(rawequal(call.value, items))
			assert.that(rawequal(call.oldValue, items))
		end
	end)

	suite:case("set insert does not fire for a table that a metamethod replaced", function(assert)
		local newest = {}
		local tags: any
		tags = Accord.set(setmetatable({}, {
			__newindex = function()
				tags:set(newest)
			end,
		}))
		local calls = record(tags)

		tags:insert("fast")

		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newest))
	end)

	suite:case("every handler ends on the newest table when one sets the accord", function(assert)
		local older, newest = {}, {}
		local tags = Accord.set({})
		local last = {}
		for i = 1, 3 do
			tags:connect(function(value)
				last[i] = value
				if i == 2 and rawequal(value, older) then
					tags:set(newest)
				end
			end)
		end

		tags:set(older)

		assert.that(rawequal(tags:get(), newest))
		for i = 1, 3 do
			assert.that(rawequal(last[i], newest))
		end
	end)

	suite:case("update can replace the table", function(assert)
		local older, newer = {}, {}
		local tags = Accord.set(older)
		local calls = record(tags)

		tags:update(function()
			return newer
		end)

		assert.that(rawequal(tags:get(), newer))
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newer))
		assert.that(rawequal(calls[1].oldValue, older))
	end)

	suite:case("returning nil from update cancels, but keeps edits", function(assert)
		local items: { [string]: true } = {}
		local tags = Accord.set(items)
		local calls = record(tags)

		tags:update(function(value)
			value.fast = true
			return nil
		end)

		assert.eq(#calls, 0)
		assert.that(rawequal(tags:get(), items))
		assert.eq(items, { fast = true })
	end)

	suite:case("update fires for the same table unless it is frozen", function(assert)
		local items = {}
		local tags = Accord.set(items)
		local calls = record(tags)
		local function same(value: any): any
			return value
		end

		tags:update(same)
		assert.eq(#calls, 1)

		table.freeze(items)
		tags:update(same)
		assert.eq(#calls, 1)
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
