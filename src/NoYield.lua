--!nocheck

--[[
	Calls a function and throws an error if it attempts to yield.

	Pass any number of arguments to the function after the callback.

	This function supports multiple return; all results returned from the
	given function will be returned.
]]

local MAX_POOLED_THREADS = 4
local DONE = {}
local unpackFn = table.unpack or unpack

local freeThreads = {}
local freeThreadCount = 0

local nextArity = 0
local nextCallback = nil
local nextA = nil
local nextB = nil

local function invokeFromScratch()
	local arity = nextArity
	local callback = nextCallback
	local a = nextA
	local b = nextB

	-- Clear scratch slots immediately before invoking callback so re-entrant
	-- NoYield calls do not collide and no references are retained for GC.
	nextCallback = nil
	nextA = nil
	nextB = nil

	if arity == 0 then
		return callback()
	elseif arity == 1 then
		return callback(a)
	elseif arity == 2 then
		return callback(a, b)
	else
		return callback(unpackFn(a, 1, b))
	end
end

local function yieldAndPark(co, ...)
	if freeThreadCount < MAX_POOLED_THREADS then
		freeThreadCount = freeThreadCount + 1
		freeThreads[freeThreadCount] = co
	end
	return coroutine.yield(DONE, ...)
end

local function worker()
	local co = coroutine.running()
	coroutine.yield()
	while true do
		yieldAndPark(co, invokeFromScratch())
	end
end

local function resultHandler(co, ok, sentinel, ...)
	if not ok then
		local message = sentinel
		if typeof(message) == "string" then
			error(debug.traceback(co, message), 2)
		else
			error(tostring(message), 2)
		end
	end

	if sentinel ~= DONE then
		error(debug.traceback(co, "Attempted to yield inside changed event!"), 2)
	end

	return ...
end

local function NoYield(callback, ...)
	local co
	if freeThreadCount > 0 then
		co = freeThreads[freeThreadCount]
		freeThreads[freeThreadCount] = nil
		freeThreadCount = freeThreadCount - 1
	else
		co = coroutine.create(worker)
		coroutine.resume(co)
	end

	local nArgs = select("#", ...)
	nextCallback = callback
	if nArgs == 0 then
		nextArity = 0
	elseif nArgs == 1 then
		nextArity = 1
		nextA = ...
	elseif nArgs == 2 then
		nextArity = 2
		nextA, nextB = ...
	else
		nextArity = -1
		nextA = { ... }
		nextB = nArgs
	end

	return resultHandler(co, coroutine.resume(co))
end

return NoYield
