-- TODO: add documentation
-- -----------------------------------------------------------------------------
--               Batched Yield-Safe Signal Implementation                     --
-- This is a Signal class which has effectively identical behavior to a       --
-- normal RBXScriptSignal, with the only difference being a couple extra      --
-- stack frames at the bottom of the stack trace when an error is thrown.     --
-- This implementation caches runner coroutines, so the ability to yield in   --
-- the signal handlers comes at minimal extra cost over a naive signal        --
-- implementation that either always or never spawns a thread.                --
--                                                                            --
-- License:                                                                   --
--   Licensed under the MIT license.                                          --
--                                                                            --
-- Authors:                                                                   --
--   stravant - July 31st, 2021 - Created the file.                           --
--   sleitnick - August 3rd, 2021 - Modified for Knit.                        --
--           - November 3rd, 2023 - Modified for Accord.                      --
-- -----------------------------------------------------------------------------

-- The currently idle thread to run the next handler on
local freeRunnerThread: thread? = nil

-- Function which acquires the currently idle handler runner thread, runs the
-- function fn on it, and then releases the thread, returning it to being the
-- currently idle one.
-- If there was a currently idle runner thread already, that's okay, that old
-- one will just get thrown and eventually GCed.
local function acquireRunnerThreadAndCallEventHandler(fn, ...)
	local acquiredRunnerThread = freeRunnerThread
	freeRunnerThread = nil
	fn(...)
	-- The handler finished running, this runner thread is free again.
	freeRunnerThread = acquiredRunnerThread
end

-- Coroutine runner that we create coroutines of. The coroutine can be
-- repeatedly resumed with functions to run followed by the argument to run
-- them with.
local function runEventHandlerInFreeThread(...)
	acquireRunnerThreadAndCallEventHandler(...)
	while true do
		acquireRunnerThreadAndCallEventHandler(coroutine.yield())
	end
end

-- Runs a handler, reporting any error without throwing it at the caller so that
-- the rest of the handlers still run. Only Roblox's task library can do that, so
-- in plain Luau the error is printed instead.
local function runHandler(fn: (...any) -> (), ...)
	if not freeRunnerThread then
		freeRunnerThread = coroutine.create(runEventHandlerInFreeThread)
	end

	local thread = freeRunnerThread :: thread
	local success, err = coroutine.resume(thread, fn, ...)

	if not success then
		local trace = debug.traceback(thread, tostring(err))

		if task then
			task.spawn(error, trace, 0)
		else
			print(trace)
		end
	end
end

export type Connection = {
	connected: boolean,
	disconnect: (self: any) -> (),

	-- alias
	Disconnect: (self: any) -> (),
	destroy: (self: any) -> (),
	Destroy: (self: any) -> (),
}

export type Signal<T...> = {
	connect: (self: any, fn: (T...) -> ()) -> Connection,
	once: (self: any, fn: (T...) -> ()) -> Connection,
	getConnections: (self: any) -> { Connection },
	disconnectAll: (self: any) -> (),
	fire: (self: any, T...) -> (),

	-- alias
	destroy: (self: any) -> (),
	Destroy: (self: any) -> (),
}

-- What a connection holds at runtime. `Connection` leaves out the private part.
export type ConnectionNode = {
	connected: boolean,

	_signal: Connectable,
	_fn: (...any) -> (),
	_next: ConnectionNode?,
}

-- Anything that handlers can connect to, which is a signal or an accord.
--
-- An empty list is `false` at runtime, not nil. Reading a nil field also looks
-- through the metatable, which costs about 6 ns on every write to an accord. The
-- type says nil because the old type solver can't narrow `false`.
type Connectable = {
	_connectionsHead: ConnectionNode?,
}

local function disconnect(self: ConnectionNode)
	if not self.connected then
		return
	end
	self.connected = false

	-- Unhook the node, but DON'T clear it. That way any fire calls that are
	-- currently sitting on this node will be able to iterate forwards off of
	-- it, but any subsequent fire calls will not hit it, and it will be GCed
	-- when no more fire calls are sitting on it.
	if self._signal._connectionsHead == self then
		self._signal._connectionsHead = self._next
	else
		local prev = self._signal._connectionsHead
		while prev and prev._next ~= self do
			prev = prev._next
		end
		if prev then
			prev._next = self._next
		end
	end
end

local connectionMetatable = {
	__index = {
		disconnect = disconnect,

		-- alias
		Disconnect = disconnect,
		destroy = disconnect,
		Destroy = disconnect,
	},
}

local function connect(self: Connectable, fn: (...any) -> ()): Connection
	local connection: ConnectionNode = {
		connected = true,

		_signal = self,
		_fn = fn,
		_next = self._connectionsHead,
	}

	self._connectionsHead = connection

	return setmetatable(connection, connectionMetatable) :: any
end

local function once(self: Connectable, fn: (...any) -> ()): Connection
	local connection: Connection
	local done = false

	connection = connect(self, function(...)
		if done then
			return
		end

		done = true
		connection:disconnect()
		fn(...)
	end)

	return connection
end

local function getConnections(self: Connectable): { Connection }
	local items: { any } = {}

	local item = self._connectionsHead

	while item do
		table.insert(items, item)
		item = item._next
	end

	return items
end

local function disconnectAll(self: Connectable)
	local item = self._connectionsHead

	while item do
		item.connected = false
		item = item._next
	end

	self._connectionsHead = false :: any
end

local function fire(self: Connectable, ...)
	local item = self._connectionsHead

	while item do
		if item.connected then
			runHandler(item._fn, ...)
		end

		item = item._next
	end
end

local signalMethods: Signal<...any> = {
	connect = connect,
	once = once,
	getConnections = getConnections,
	disconnectAll = disconnectAll,
	fire = fire,

	-- alias
	destroy = disconnectAll,
	Destroy = disconnectAll,
}

local signalMetatable = { __index = signalMethods }

return {
	new = function<T...>(): Signal<T...>
		return setmetatable({ _connectionsHead = false }, signalMetatable) :: any
	end,

	-- Accords hold their own connections, so they use these directly.
	connect = connect,
	disconnectAll = disconnectAll,
	runHandler = runHandler,
}
