local test = require("@std/test")

local Accord = require("./")

local equalToAll = {
	__eq = function()
		return true
	end,
}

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

	suite:case("set fires for a different table, also with equal items", function(assert)
		local older, newer = { red = 1 }, { red = 1 }
		local scores = Accord.dict(older)
		local calls = record(scores)

		scores:set(newer)

		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newer))
		assert.that(rawequal(calls[1].oldValue, older))
	end)

	suite:case("set fires for the same table unless it is frozen", function(assert)
		local unfrozen: { [string]: number } = {}
		local frozen: any = table.freeze({})
		local scores = Accord.dict(unfrozen)
		local calls = record(scores)

		scores:set(unfrozen)
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, unfrozen))
		assert.that(rawequal(calls[1].oldValue, unfrozen))

		scores:set(frozen)
		scores:set(frozen)
		assert.eq(#calls, 2)
		assert.that(rawequal(calls[2].value, frozen))
		assert.that(rawequal(calls[2].oldValue, unfrozen))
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

	suite:case("dict put and remove keep the table and pass it as both values", function(assert)
		local items: { [string]: number } = {}
		local scores = Accord.dict(items)
		local calls = record(scores)

		scores:put("red", 1)
		assert.eq(items, { red = 1 })
		scores:remove("red")
		assert.eq(items, {})

		assert.that(rawequal(scores:get(), items))
		assert.eq(#calls, 2)
		for _, call in calls do
			assert.that(rawequal(call.value, items))
			assert.that(rawequal(call.oldValue, items))
		end
	end)

	suite:case("dict put does not fire for the same table, even after an edit", function(assert)
		local sword = { count = 1 }
		local items = Accord.dict({ sword = sword } :: { [string]: { count: number } })
		local calls = record(items)

		sword.count = 2
		items:put("sword", sword)
		assert.eq(#calls, 0)

		items:put("sword", { count = 2 })
		assert.eq(#calls, 1)
	end)

	suite:case("dict put fires for a new table that __eq calls equal", function(assert)
		local older, newer = setmetatable({}, equalToAll), setmetatable({}, equalToAll)
		local items = Accord.dict({ sword = older } :: { [string]: any })
		local calls = record(items)

		items:put("sword", newer)

		assert.that(rawequal(items:get().sword, newer))
		assert.eq(#calls, 1)
	end)

	suite:case("dict put does not fire for equal userdata", function(assert)
		local older, equal = newproxy(true), newproxy(true)
		getmetatable(older).__eq = equalToAll.__eq
		getmetatable(equal).__eq = equalToAll.__eq
		local positions = Accord.dict({ spawn = older } :: { [string]: any })
		local calls = record(positions)

		positions:put("spawn", equal)

		assert.eq(#calls, 0)
	end)

	suite:case("dict put does not fire for a table that a metamethod replaced", function(assert)
		local newest = {}
		local scores: any
		scores = Accord.dict(setmetatable({}, {
			__newindex = function()
				scores:set(newest)
			end,
		}))
		local calls = record(scores)

		scores:put("red", 1)

		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newest))
	end)

	suite:case("every handler ends on the newest table when one sets the accord", function(assert)
		local older, newest = {}, {}
		local scores = Accord.dict({})
		local last = {}
		for i = 1, 3 do
			scores:connect(function(value)
				last[i] = value
				if i == 2 and rawequal(value, older) then
					scores:set(newest)
				end
			end)
		end

		scores:set(older)

		assert.that(rawequal(scores:get(), newest))
		for i = 1, 3 do
			assert.that(rawequal(last[i], newest))
		end
	end)

	suite:case("update can replace the table", function(assert)
		local older, newer = {}, {}
		local scores = Accord.dict(older)
		local calls = record(scores)

		scores:update(function()
			return newer
		end)

		assert.that(rawequal(scores:get(), newer))
		assert.eq(#calls, 1)
		assert.that(rawequal(calls[1].value, newer))
		assert.that(rawequal(calls[1].oldValue, older))
	end)

	suite:case("returning nil from update cancels, but keeps edits", function(assert)
		local items: { [string]: number } = {}
		local scores = Accord.dict(items)
		local calls = record(scores)

		scores:update(function(value)
			value.red = 1
			return nil
		end)

		assert.eq(#calls, 0)
		assert.that(rawequal(scores:get(), items))
		assert.eq(items, { red = 1 })
	end)

	suite:case("update fires for the same table unless it is frozen", function(assert)
		local items = {}
		local scores = Accord.dict(items)
		local calls = record(scores)
		local function same(value: any): any
			return value
		end

		scores:update(same)
		assert.eq(#calls, 1)

		table.freeze(items)
		scores:update(same)
		assert.eq(#calls, 1)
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
