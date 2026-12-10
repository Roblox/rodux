--!strict
--[[
	A limited, simple implementation of a Signal.

	Handlers are fired in order, and (dis)connections are properly handled when
	executing an event.
]]
local __DEV__ = _G.__DEV__

local _, FFlagRoduxRemoveConnectTraceback = xpcall(function()
	return game:DefineFastFlag("RoduxRemoveConnectTraceback", false)
end, function()
	return true
end)

local COMPACT_THRESHOLD = 32
local createTable: ((number) -> { any })? = (table :: any).create

type Listener = { any }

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
		if listener[1] ~= nil then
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
	if type(callback) ~= "function" then
		error("Expected the listener to be a function.")
	end

	if self._store and self._store._isDispatching then
		error(
			"You may not call store.changed:connect() while the reducer is executing. "
				.. "If you would like to be notified after the store has been updated, subscribe from a "
				.. "component and invoke store:getState() in the callback to access the latest state. "
		)
	end

	-- Compact 1-element array instead of a 4-field hash table (~3x smaller per
	-- listener). listener[1] is cleared immediately on disconnect to release
	-- the callback closure and its upvalues for GC before compaction.
	local listener: Listener = { callback }

	if not FFlagRoduxRemoveConnectTraceback or __DEV__ then
		listener[2] = debug.traceback()
	end

	local list = self._listeners
	list[#list + 1] = listener

	local function disconnect()
		if listener[1] == nil then
			error(
				("Listener connected at: \n%s\n" .. "was already disconnected at: \n%s\n"):format(
					tostring(listener[2]),
					tostring(listener[3])
				)
			)
		end

		if self._store and self._store._isDispatching then
			error("You may not unsubscribe from a store listener while the reducer is executing.")
		end

		if not FFlagRoduxRemoveConnectTraceback or __DEV__ then
			listener[3] = debug.traceback()
		end

		listener[1] = nil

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
	if count == 0 then
		return
	end

	for i = 1, count do
		local callback = list[i][1]
		if callback ~= nil then
			callback(...)
		end
	end

	if self._deadCount > 0 then
		compactListeners(self)
	end
end

return Signal
