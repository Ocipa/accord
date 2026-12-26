local test = require("@std/test")

local Accord = require("./")
local helpers = require("./helpers.spec")

local equalToAll = helpers.equalToAll
local record = helpers.record
local recordLast = helpers.recordLast
local same = helpers.same

test.suite("Value", function(suite)
	suite:case("set fires when the value differs", function(assert)
		local count: Accord.Value<number> = Accord.value(0)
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

	suite:case("update sets what the callback returns", function(assert)
		local count = Accord.value(1)
		local calls = record(count)

		count:update(function(value)
			return value + 1
		end)
		count:update(same)

		assert.eq(calls, { { value = 2, oldValue = 1 } })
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
end)
