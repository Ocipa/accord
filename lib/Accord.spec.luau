local test = require("@std/test")

local Accord = require("./")

local collections: { [string]: any } = {
	dict = Accord.dict,
	list = Accord.list,
	set = Accord.set,
}
local kinds = table.clone(collections)
kinds.value = Accord.value

local equalToAll = {
	__eq = function()
		return true
	end,
}

local function read<T>(accord: Accord.Accord<T>): T
	return accord:get()
end

local function record<T>(accord: Accord.Accord<T>)
	local calls: { { value: T, oldValue: T } } = {}
	accord:connect(function(value, oldValue)
		table.insert(calls, { value = value, oldValue = oldValue })
	end)

	return calls
end

local function recordLast<T>(accord: Accord.Accord<T>, index: number, react: (value: T) -> ())
	local last: { T } = {}
	for i = 1, 3 do
		accord:connect(function(value)
			last[i] = value
			if i == index then
				react(value)
			end
		end)
	end

	return last
end

local function same<T>(value: T): T
	return value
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

	suite:case("set fires when the value differs", function(assert)
		local count: Accord.Value<number> = Accord.value(0)
		local calls = record(count)

		count:set(1)
		count:set(1)
		count:set(2)

		assert.eq(calls, { { value = 1, oldValue = 0 }, { value = 2, oldValue = 1 } })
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

	suite:case("update sets what the callback returns", function(assert)
		local count = Accord.value(1)
		local calls = record(count)

		count:update(function(value)
			return value + 1
		end)
		count:update(same)

		assert.eq(calls, { { value = 2, oldValue = 1 } })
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

	suite:case("returning nil from update sets nil on a value", function(assert)
		local name = Accord.value("a" :: string?)
		local calls = record(name)

		name:update(function()
			return nil
		end)

		assert.eq(name:get(), nil)
		assert.eq(#calls, 1)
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
		local items = Accord.dict({ sword = older })
		local calls = record(items)

		items:put("sword", newer)

		assert.that(rawequal(items:get().sword, newer))
		assert.eq(#calls, 1)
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

	suite:case("dict remove fires when the key existed", function(assert)
		local flags = Accord.dict({ on = true, off = false } :: { [string]: boolean })
		local calls = record(flags)

		flags:remove("off")
		assert.eq(#calls, 1)
		flags:remove("off")
		assert.eq(#calls, 1)

		assert.eq(flags:get(), { on = true })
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

	suite:case("a handler disconnected while firing does not run", function(assert)
		local count = Accord.value(0)
		local runs = 0
		for _ = 1, 3 do
			count:connect(function()
				runs += 1
				count:disconnectAll()
			end)
		end

		count:set(1)

		assert.eq(runs, 1)
	end)

	suite:case("a yielding handler does not hold up anything else", function(assert)
		local count = Accord.value(0)
		local before = record(count)
		count:connect(function()
			coroutine.yield()
		end)
		local after = record(count)

		-- In its own thread, because a yield that reaches the test would end the
		-- whole run without a failure.
		coroutine.wrap(function()
			count:set(1)
			count:set(2)
		end)()

		assert.eq(#before, 2)
		assert.eq(#after, 2)
	end)

	suite:case("every handler ends on the newest value when one sets the accord", function(assert)
		for index = 1, 3 do
			local count = Accord.value(0)
			local last = recordLast(count, index, function()
				count:set(10)
			end)

			count:set(1)

			assert.eq(last, { 10, 10, 10 })
		end
	end)

	suite:case("every handler ends on the newest value when one replaces NaN", function(assert)
		local count = Accord.value(0)
		local last = recordLast(count, 2, function()
			count:set(10)
		end)

		count:set(math.nan)

		assert.eq(last, { 10, 10, 10 })
	end)

	suite:case("every handler ends on NaN when one sets it", function(assert)
		local count = Accord.value(0)
		local last = recordLast(count, 2, function(value)
			if value == 1 then
				count:set(math.nan)
			end
		end)

		count:set(1)

		for i = 1, 3 do
			assert.that(math.isnan(last[i]))
		end
	end)

	suite:case("NaN reaches every handler", function(assert)
		local count = Accord.value(0)
		local first = record(count)
		local second = record(count)

		count:set(math.nan)

		assert.eq(#first, 1)
		assert.eq(#second, 1)
	end)

	suite:case("every handler ends on the newest table when __eq calls it equal", function(assert)
		local older, newest = setmetatable({}, equalToAll), setmetatable({}, equalToAll)
		local accord = Accord.value(older)
		local last = recordLast(accord, 2, function(value)
			if rawequal(value, older) then
				accord:set(newest)
			end
		end)

		accord:set(older)

		for i = 1, 3 do
			assert.that(rawequal(last[i], newest))
		end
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
