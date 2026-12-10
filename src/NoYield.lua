--!strict
--[[
	Calls a function and throws an error if it attempts to yield.

	Pass any number of arguments to the function after the callback.

	This function supports multiple return; all results returned from the
	given function will be returned.
]]

local MAX_POOLED_THREADS = 4
local DONE = {}
local unpackFn: any = (table :: any).unpack or unpack

local freeThreads: { thread } = {}
local freeThreadCount = 0

local nextArity = 0
local nextCallback: any = nil
local nextA: any = nil
local nextB: any = nil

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

local function yieldAndPark(co: thread, ...)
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

local function resultHandler(co: thread, ok: boolean, sentinel: any, ...)
	if not ok then
		local err = sentinel
		if typeof(err) == "string" then
			error(debug.traceback(co, err), 2)
		else
			-- If the error is not of type string, just assume it has some
			-- meaningful information and rethrow it with a `tostring` so that
			-- top-level error handlers can process it
			error(tostring(err), 2)
		end
	end

	if sentinel ~= DONE then
		error(debug.traceback(co, "Attempted to yield inside changed event!"), 2)
	end

	return ...
end

local function NoYield(callback: any, ...)
	local co: thread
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
