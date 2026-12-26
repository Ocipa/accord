local test = require("@std/test")

local Accord = require("./")
local helpers = require("./helpers.spec")

local equalToAll = helpers.equalToAll
local record = helpers.record
local recordLast = helpers.recordLast
local same = helpers.same

local collections: { [string]: any } = {
	dict = Accord.dict,
	list = Accord.list,
	set = Accord.set,
}
local kinds = table.clone(collections)
kinds.value = Accord.value

local function read<T>(accord: Accord.Accord<T>): T
	return accord:get()
end

test.suite("Accord", function(suite)
	suite:case("is only returns true for accords", function(assert)
		for name, new in kinds do
			assert.eq(Accord.is(new({})), true, name)
		end

		assert.eq(Accord.is(nil), false)
		assert.eq(Accord.is("accord"), false)
		assert.eq(Accord.is({}), false)
		assert.eq(Accord.is(setmetatable({}, {})), false)
		assert.eq(Accord.is(Accord.value(0):connect(function() end)), false)
	end)

	suite:case("a hook can read every kind", function(assert)
		local count: number = read(Accord.value(1))
		local scores: { [string]: number } = read(Accord.dict({ red = 1 } :: { [string]: number }))
		local names: { string } = read(Accord.list({ "a", "b" }))
		local tags: { [string]: true } = read(Accord.set({ fast = true } :: { [string]: true }))

		assert.eq(count, 1)
		assert.eq(scores, { red = 1 })
		assert.eq(names, { "a", "b" })
		assert.eq(tags, { fast = true })
	end)

	suite:case("holds the table it is given instead of a copy", function(assert)
		for name, new in kinds do
			local first, second = {}, {}
			local accord = new(first)
			assert.that(rawequal(accord:get(), first), name)

			accord:set(second)

			assert.that(rawequal(accord:get(), second), name)
		end
	end)

	suite:case("every kind connects and disconnects, also by the aliases", function(assert)
		for name, new in kinds do
			local accord = new({})
			assert.eq(accord.Connect, accord.connect, name)
			assert.eq(accord.DisconnectAll, accord.disconnectAll, name)

			local runs = 0
			local function run()
				runs += 1
			end

			local connection = accord:connect(run)
			accord:connect(run)
			accord:set({})
			assert.eq(runs, 2, name)

			connection:disconnect()
			accord:set({})
			assert.eq(runs, 3, name)

			accord:disconnectAll()
			accord:set({})
			assert.eq(runs, 3, name)
		end
	end)

	suite:case("get, connect and disconnectAll do not fire", function(assert)
		for name, new in kinds do
			local accord = new({})
			local calls = record(accord)

			accord:get()
			accord:connect(function() end)
			accord:disconnectAll()

			assert.eq(#calls, 0, name)
		end
	end)

	suite:case("set fires for the same table unless it is frozen", function(assert)
		for name, new in kinds do
			local unfrozen, frozen = {}, table.freeze({})
			local accord = new(unfrozen)
			local calls = record(accord)

			accord:set(unfrozen)
			assert.eq(#calls, 1, name)
			assert.that(rawequal(calls[1].value, unfrozen), name)
			assert.that(rawequal(calls[1].oldValue, unfrozen), name)

			accord:set(frozen)
			accord:set(frozen)
			assert.eq(#calls, 2, name)
			assert.that(rawequal(calls[2].value, frozen), name)
			assert.that(rawequal(calls[2].oldValue, unfrozen), name)
		end
	end)

	suite:case("update fires for the same table unless it is frozen", function(assert)
		for name, new in kinds do
			local accord = new({})
			local calls = record(accord)

			accord:update(same)
			assert.eq(#calls, 1, name)

			table.freeze(accord:get())
			accord:update(same)
			assert.eq(#calls, 1, name)
		end
	end)

	suite:case("update can replace the table", function(assert)
		for name, new in kinds do
			local older, newer = {}, {}
			local accord = new(older)
			local calls = record(accord)

			accord:update(function()
				return newer
			end)

			assert.that(rawequal(accord:get(), newer), name)
			assert.eq(#calls, 1, name)
			assert.that(rawequal(calls[1].value, newer), name)
			assert.that(rawequal(calls[1].oldValue, older), name)
		end
	end)

	suite:case("returning nil from update cancels on a collection", function(assert)
		for name, new in collections do
			local items = {}
			local accord = new(items)
			local calls = record(accord)

			accord:update(function(value)
				value[1] = true
				return nil
			end)

			assert.eq(#calls, 0, name)
			assert.that(rawequal(accord:get(), items), name)
			assert.eq(items[1], true, name)
		end
	end)

	suite:case("edits keep the table and pass it as both values", function(assert)
		local function check<T>(accord: Accord.Accord<T>, edit: () -> ())
			local items = accord:get()
			local calls = record(accord)

			edit()

			assert.that(rawequal(accord:get(), items))
			assert.eq(#calls, 2)
			for _, call in calls do
				assert.that(rawequal(call.value, items))
				assert.that(rawequal(call.oldValue, items))
			end
		end

		local scores = Accord.dict({} :: { [string]: number })
		check(scores, function()
			scores:put("red", 1)
			scores:remove("red")
		end)

		local names = Accord.list({} :: { string })
		check(names, function()
			names:insert("a")
			names:remove(1)
		end)

		local tags = Accord.set({} :: { [string]: true })
		check(tags, function()
			tags:insert("fast")
			tags:remove("fast")
		end)
	end)

	suite:case("set and dict put do not fire for equal userdata", function(assert)
		-- Two equal CFrames are like this: `==` is true, but rawequal is false.
		local older, equal = newproxy(true), newproxy(true)
		getmetatable(older).__eq = equalToAll.__eq
		getmetatable(equal).__eq = equalToAll.__eq
		local position = Accord.value(older)
		local positions = Accord.dict({ spawn = older })
		local calls = { record(position), record(positions) }

		position:set(equal)
		positions:put("spawn", equal)

		assert.eq(calls, { {}, {} })
	end)

	suite:case("every handler ends on the newest table when an edit sets the accord", function(assert)
		local function check(new: (value: any) -> any, metamethod: string, edit: (accord: any) -> ())
			local accord: any
			local newest = {}
			accord = new(setmetatable({}, {
				[metamethod] = function()
					accord:set(newest)
					return "a"
				end,
			}))
			local last = recordLast(accord, 0, function() end)

			edit(accord)

			for i = 1, 3 do
				assert.that(rawequal(last[i], newest), metamethod)
			end
		end

		check(Accord.dict, "__newindex", function(scores)
			scores:put("red", 1)
		end)
		check(Accord.list, "__index", function(names)
			names:remove(1)
		end)
	end)
end)
