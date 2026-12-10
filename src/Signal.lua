--!strict
--[[
	A limited, simple implementation of a Signal.

	Handlers are fired in order, and (dis)connections are properly handled when
	executing an event.
]]
local __DEV__ = _G.__DEV__

local COMPACT_THRESHOLD = 32
local createTable: ((number) -> { any })? = (table :: any).create

type Listener = {
	callback: (...any) -> (),
	disconnected: boolean,
	connectTraceback: string?,
	disconnectTraceback: string?,
}

type Store = {
	_isDispatching: boolean,
}

local Signal = {}

Signal.__index = Signal

local function compactListeners(self: any)
	local list = self._listeners
	local total = #list
	local liveCount = total - self._deadCount

	if liveCount <= 0 then
		self._listeners = {}
		self._deadCount = 0
		return
	end

	-- Allocate a new compacted array rather than shifting in-place so any
	-- active Signal:fire() holding a reference to the previous array continues
	-- iterating safely without skipping or double-firing listeners.
	local newList: { Listener } = createTable and createTable(liveCount) or {}
	local writeIndex = 0
	for i = 1, total do
		local listener = list[i]
		if not listener.disconnected then
			writeIndex = writeIndex + 1
			newList[writeIndex] = listener
		end
	end

	self._listeners = newList
	self._deadCount = 0
end

function Signal.new(store: Store?)
	local self = {
		_listeners = {} :: { Listener },
		_deadCount = 0,
		_store = store,
	}

	setmetatable(self, Signal)

	return self
end

function Signal:connect(callback)
	if typeof(callback) ~= "function" then
		error("Expected the listener to be a function.")
	end

	if self._store and self._store._isDispatching then
		error(
			"You may not call store.changed:connect() while the reducer is executing. "
				.. "If you would like to be notified after the store has been updated, subscribe from a "
				.. "component and invoke store:getState() in the callback to access the latest state. "
		)
	end

	local listener: Listener = {
		callback = callback,
		disconnected = false,
		connectTraceback = nil,
		disconnectTraceback = nil,
	}

	if __DEV__ then
		listener.connectTraceback = debug.traceback()
	end

	local list = self._listeners
	list[#list + 1] = listener

	local function disconnect()
		if listener.disconnected then
			error(
				("Listener connected at: \n%s\n" .. "was already disconnected at: \n%s\n"):format(
					tostring(listener.connectTraceback),
					tostring(listener.disconnectTraceback)
				)
			)
		end

		if self._store and self._store._isDispatching then
			error("You may not unsubscribe from a store listener while the reducer is executing.")
		end

		if __DEV__ then
			listener.disconnectTraceback = debug.traceback()
		end

		listener.disconnected = true

		local deadCount = (self._deadCount :: number) + 1
		self._deadCount = deadCount

		local total = #self._listeners
		if deadCount == total then
			self._listeners = {}
			self._deadCount = 0
		elseif deadCount >= COMPACT_THRESHOLD and deadCount * 2 >= total then
			compactListeners(self)
		end
	end

	return {
		disconnect = disconnect,
	}
end

function Signal:fire(...)
	local list = self._listeners
	local count = #list

	for i = 1, count do
		local listener = list[i]
		if not listener.disconnected then
			listener.callback(...)
		end
	end

	if self._deadCount > 0 then
		compactListeners(self)
	end
end

return Signal
