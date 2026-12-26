local luau = require("@std/luau")
local test = require("@std/test")

local Accord = require("./")
local Signal = require("./Signal")

-- Signals catch errors in their handlers, and a failed assert is an error too.
-- So handlers only record what happened, and the asserts come after firing.

local function newSignal(): Signal.Signal<number>
	return Signal.new()
end

-- Connects a handler that records the values it is called with.
local function record(signal: Signal.Signal<number>)
	local values: { number } = {}
	local connection = signal:connect(function(value)
		table.insert(values, value)
	end)

	return values, connection
end

-- Loads a separate copy of Signal with some of its globals replaced, to see
-- what it prints and to stand in for Roblox's task library.
local function loadWithGlobals(globals: { [string]: any })
	local path = luau.resolveModule("./Signal", debug.info(1, "s"))

	return luau.loadModule(path, setmetatable(globals, { __index = _G }) :: any)
end

test.suite("Signal", function(suite)
	suite:case("passes every argument to the handler", function(assert)
		local signal: Signal.Signal<(number, nil, string)> = Signal.new()
		local args
		signal:connect(function(...)
			args = table.pack(...)
		end)

		signal:fire(1, nil, "a")

		assert.eq(args, table.pack(1, nil, "a"))
	end)

	suite:case("runs every handler on every fire", function(assert)
		local signal = newSignal()
		local first = record(signal)
		local second = record(signal)

		signal:fire(1)
		signal:fire(2)

		assert.eq(first, { 1, 2 })
		assert.eq(second, { 1, 2 })
	end)

	suite:case("does not run the handlers of other signals", function(assert)
		local signal = newSignal()
		local values = record(newSignal())

		signal:fire(1)

		assert.eq(values, {})
	end)

	suite:case("disconnect only stops its own handler", function(assert)
		-- Covers the first, middle and last connection.
		for index = 1, 3 do
			local signal = newSignal()
			local values, connections = {}, {}
			for i = 1, 3 do
				values[i], connections[i] = record(signal)
			end

			connections[index]:disconnect()
			signal:fire(1)

			for i = 1, 3 do
				assert.eq(connections[i].connected, i ~= index)
				assert.eq(values[i], if i == index then {} else { 1 })
			end
		end
	end)

	suite:case("disconnect can be called twice", function(assert)
		local signal = newSignal()
		local values = record(signal)
		local _, connection = record(signal)

		connection:disconnect()
		connection:disconnect()
		signal:fire(1)

		assert.eq(values, { 1 })
	end)

	suite:case("disconnect has aliases", function(assert)
		for _, name in { "Disconnect", "destroy", "Destroy" } do
			local signal = newSignal()
			local values, connection = record(signal)
			local disconnect = (connection :: any)[name]

			disconnect(connection)
			signal:fire(1)

			assert.eq(connection.connected, false, name)
			assert.eq(values, {})
		end
	end)

	suite:case("disconnectAll stops every handler", function(assert)
		local signal = newSignal()
		local first, firstConnection = record(signal)
		local second, secondConnection = record(signal)

		signal:disconnectAll()
		signal:fire(1)

		assert.eq(first, {})
		assert.eq(second, {})
		assert.eq(firstConnection.connected, false)
		assert.eq(secondConnection.connected, false)
	end)

	suite:case("disconnectAll has aliases", function(assert)
		for _, name in { "destroy", "Destroy" } do
			local signal = newSignal()
			local values, connection = record(signal)
			local disconnectAll = (signal :: any)[name]

			disconnectAll(signal)
			signal:fire(1)

			assert.eq(connection.connected, false, name)
			assert.eq(values, {})
		end
	end)

	suite:case("can be connected to again after disconnectAll", function(assert)
		local signal = newSignal()
		record(signal)

		signal:disconnectAll()
		local values = record(signal)
		signal:fire(1)

		assert.eq(values, { 1 })
	end)

	suite:case("once only runs for the first fire", function(assert)
		local signal = newSignal()
		local values = {}
		local connection = signal:once(function(value)
			table.insert(values, value)
		end)

		signal:fire(1)
		signal:fire(2)

		assert.eq(values, { 1 })
		assert.eq(connection.connected, false)
	end)

	suite:case("once does not run again when its handler fires the signal", function(assert)
		local signal = newSignal()
		local values = {}
		signal:once(function(value)
			table.insert(values, value)
			signal:fire(2)
		end)

		signal:fire(1)

		assert.eq(values, { 1 })
	end)

	suite:case("once can be disconnected before it runs", function(assert)
		local signal = newSignal()
		local values = {}
		local connection = signal:once(function(value)
			table.insert(values, value)
		end)

		connection:disconnect()
		signal:fire(1)

		assert.eq(values, {})
	end)

	suite:case("getConnections only lists connected handlers", function(assert)
		local signal = newSignal()
		local _, first = record(signal)
		local _, second = record(signal)

		first:disconnect()
		local connections = signal:getConnections()

		assert.eq(#connections, 1)
		assert.that(rawequal(connections[1], second))

		signal:disconnectAll()

		assert.eq(#signal:getConnections(), 0)
	end)

	suite:case("a handler connected while firing waits for the next fire", function(assert)
		local signal = newSignal()
		local values
		signal:once(function()
			values = record(signal)
		end)

		signal:fire(1)
		signal:fire(2)

		assert.eq(values, { 2 })
	end)

	suite:case("a handler can disconnect itself while firing", function(assert)
		local signal = newSignal()
		local before = record(signal)
		local connection: Signal.Connection
		connection = signal:connect(function()
			connection:disconnect()
		end)
		local after = record(signal)

		signal:fire(1)

		assert.eq(before, { 1 })
		assert.eq(after, { 1 })
	end)

	suite:case("a handler disconnected while firing does not run", function(assert)
		-- The first one to run stops the other, whichever that is.
		local signal = newSignal()
		local runs = 0
		local first: Signal.Connection
		local second: Signal.Connection
		first = signal:connect(function()
			runs += 1
			second:disconnect()
		end)
		second = signal:connect(function()
			runs += 1
			first:disconnect()
		end)

		signal:fire(1)

		assert.eq(runs, 1)
	end)

	suite:case("disconnectAll while firing stops the handlers that are left", function(assert)
		local signal = newSignal()
		local runs = 0
		for _ = 1, 3 do
			signal:connect(function()
				runs += 1
				signal:disconnectAll()
			end)
		end

		signal:fire(1)

		assert.eq(runs, 1)
	end)

	suite:case("firing from a handler reaches every handler", function(assert)
		local signal = newSignal()
		local before = record(signal)
		signal:once(function()
			signal:fire(2)
		end)
		local after = record(signal)

		signal:fire(1)

		table.sort(before)
		table.sort(after)
		assert.eq(before, { 1, 2 })
		assert.eq(after, { 1, 2 })
	end)

	suite:case("a yielding handler does not hold up anything else", function(assert)
		local signal = newSignal()
		local before = record(signal)
		local yielded: thread
		local resumedWith
		signal:once(function()
			yielded = coroutine.running()
			resumedWith = coroutine.yield()
		end)
		local after = record(signal)

		-- In its own thread, because a yield that reaches the test would end the
		-- whole run without a failure.
		coroutine.wrap(function()
			signal:fire(1)
			signal:fire(2)
		end)()

		assert.eq(before, { 1, 2 })
		assert.eq(after, { 1, 2 })

		coroutine.resume(yielded, "resumed")
		signal:fire(3)

		assert.eq(resumedWith, "resumed")
		assert.eq(before, { 1, 2, 3 })
		assert.eq(after, { 1, 2, 3 })
	end)

	suite:case("an error does not stop the other handlers or the caller", function(assert)
		local signal = loadWithGlobals({ print = function() end }).new()
		local before = record(signal)
		signal:connect(function()
			error("oh no")
		end)
		local after = record(signal)

		signal:fire(1)
		signal:fire(2)

		assert.eq(before, { 1, 2 })
		assert.eq(after, { 1, 2 })
	end)

	suite:case("an error is printed with its stack trace", function(assert)
		local printed: { string } = {}
		local signal = loadWithGlobals({
			print = function(message)
				table.insert(printed, message)
			end,
		}).new()
		signal:connect(function()
			error("oh no")
		end)

		signal:fire(1)

		assert.eq(#printed, 1)
		assert.strContains(printed[1], "oh no")
		-- Once in the error message, and once in the stack trace.
		assert.strContains(printed[1], "Signal.spec.luau", 2)
	end)

	suite:case("an error is thrown in its own thread in Roblox", function(assert)
		local printed: { string } = {}
		local thrown: { string } = {}
		local signal = loadWithGlobals({
			print = function(message)
				table.insert(printed, message)
			end,
			task = {
				spawn = function(fn, ...)
					local success, err = pcall(fn, ...)
					if not success then
						table.insert(thrown, err)
					end
				end,
			},
		}).new()
		signal:connect(function()
			error("oh no")
		end)

		signal:fire(1)

		assert.eq(printed, {})
		assert.eq(#thrown, 1)
		assert.strContains(thrown[1], "oh no")
		assert.strContains(thrown[1], "Signal.spec.luau", 2)
	end)
end)

local function recordLastOfThree<T>(accord: Accord.Accord<T>, reactingIndex: number, react: (value: T) -> ())
	local last: { T } = {}
	for i = 1, 3 do
		accord:connect(function(value)
			last[i] = value
			if i == reactingIndex then
				react(value)
			end
		end)
	end

	return last
end

test.suite("Signal on accords", function(suite)
	suite:case("every handler ends on the newest value when one sets the accord", function(assert)
		for index = 1, 3 do
			local count = Accord.value(0)
			local last = recordLastOfThree(count, index, function()
				count:set(10)
			end)

			count:set(1)

			assert.eq(last, { 10, 10, 10 })
		end
	end)

	suite:case("every handler ends on the newest value when one replaces NaN", function(assert)
		local count = Accord.value(0)
		local last = recordLastOfThree(count, 2, function()
			count:set(10)
		end)

		count:set(math.nan)

		assert.eq(last, { 10, 10, 10 })
	end)

	suite:case("every handler ends on NaN when one sets it", function(assert)
		local count = Accord.value(0)
		local last = recordLastOfThree(count, 2, function(value)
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
		local runs = 0
		for _ = 1, 2 do
			count:connect(function()
				runs += 1
			end)
		end

		count:set(math.nan)

		assert.eq(runs, 2)
	end)

	suite:case("every handler ends on the newest table when __eq calls it equal", function(assert)
		local equalToAll = {
			__eq = function()
				return true
			end,
		}
		local older, newest = setmetatable({}, equalToAll), setmetatable({}, equalToAll)
		local accord = Accord.value(older)
		local last = recordLastOfThree(accord, 2, function(value)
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
