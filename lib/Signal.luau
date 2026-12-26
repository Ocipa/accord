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

-- Reports an error from a resumed thread without throwing it at the caller so
-- that the signal still runs the rest of its handlers. Only Roblox's task
-- library can do that, so in plain Luau the error is printed instead.
local function reportError(thread: thread, err: unknown)
	local trace = debug.traceback(thread, tostring(err))

	if task then
		task.spawn(error, trace, 0)
	else
		print(trace)
	end
end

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

-- What a connection holds at runtime. A list ends in `false`, but the types say
-- nil, because the old type solver can't narrow `false`.
export type ConnectionNode = {
	connected: boolean,

	_signal: { _connectionsHead: ConnectionNode? }, -- a signal or an accord
	_fn: (...any) -> (),
	_next: ConnectionNode?,
}

export type Connection = {
	connected: boolean,
	disconnect: (self: any) -> (),

	-- alias
	Disconnect: (self: any) -> (),
	destroy: (self: any) -> (),
	Destroy: (self: any) -> (),
}

local connectionModule = {} :: Connection
local connectionMetatable = { __index = connectionModule }

function connectionModule.disconnect(self: ConnectionNode)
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
		while prev and prev._next ~= (self :: any) do
			prev = prev._next
		end
		if prev then
			prev._next = self._next
		end
	end
end

-- alias
connectionModule.Disconnect = connectionModule.disconnect
connectionModule.destroy = connectionModule.disconnect
connectionModule.Destroy = connectionModule.disconnect

local signalModule = {} :: Signal<...any>
local signalMetatable = { __index = signalModule }

function signalModule:connect(fn)
	local connection = setmetatable({
		connected = true,

		_signal = self,
		_fn = fn,
		_next = self._connectionsHead,
	}, connectionMetatable) :: any

	self._connectionsHead = connection

	return connection
end

function signalModule:once(fn)
	local connection: Connection
	local done = false

	connection = self:connect(function(...)
		if done then
			return
		end

		done = true
		connection:disconnect()
		fn(...)
	end)

	return connection
end

function signalModule:getConnections()
	local items: { any } = {}

	local item: ConnectionNode? = self._connectionsHead

	while item do
		table.insert(items, item)
		item = item._next
	end

	return items
end

function signalModule:disconnectAll()
	local item: ConnectionNode? = self._connectionsHead

	while item do
		item.connected = false
		item = item._next
	end

	self._connectionsHead = false -- not nil, which would slow down accords
end

-- alias
signalModule.destroy = signalModule.disconnectAll
signalModule.Destroy = signalModule.disconnectAll

function signalModule:fire(...)
	local value = self._value
	local item: ConnectionNode? = self._connectionsHead

	-- Accords fire through this too, and only they have a `_value`. An accord stops
	-- once a handler has set a newer value, because every handler already got that
	-- one. NaN after NaN isn't newer, though NaN isn't equal to itself.
	while item and (rawequal(self._value, value) or (self._value ~= self._value and value ~= value)) do
		if item.connected then
			if not freeRunnerThread then
				freeRunnerThread = coroutine.create(runEventHandlerInFreeThread)
			end

			local thread = freeRunnerThread :: thread
			local success, err = coroutine.resume(thread, item._fn, ...)

			if not success then
				reportError(thread, err)
			end
		end

		item = item._next
	end
end

local constructors = {
	new = function<T...>(): Signal<T...>
		return setmetatable({ _connectionsHead = false }, signalMetatable) :: any
	end,

	-- Accords hold their own connections, so they use these directly.
	connect = signalModule.connect,
	disconnectAll = signalModule.disconnectAll,
	fire = signalModule.fire,
}

return constructors
