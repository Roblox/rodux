--[[
	A middleware that allows for functions to be dispatched with an extra
	argument for convenience. Functions will receive two arguments:
	the store itself and the extra argument provided initially to makeThunkMiddleware.

	This middleware consumes the function; middleware further down the chain
	will not receive it.
]]
local function tracebackReporter(message)
	return debug.traceback(message)
end

-- Luau (and Lua 5.2+) supports forwarding extra arguments through xpcall,
-- avoiding a closure allocation on every thunk dispatch. Lua 5.1 ignores
-- extra arguments, so feature-detect once at load time.
local _, XPCALL_SUPPORTS_ARGS = xpcall(function(arg)
	return arg == true
end, function()
	return false
end, true)

local function makeThunkMiddleware(extraArgument)
	local function thunkMiddleware(nextDispatch, store)
		if XPCALL_SUPPORTS_ARGS then
			return function(action)
				if typeof(action) == "function" then
					local ok, result = xpcall(action, tracebackReporter, store, extraArgument)

					if not ok then
						-- report the error and move on so it's non-fatal app
						store._errorReporter.reportReducerError(store:getState(), action, {
							message = "Caught error in thunk",
							thrownValue = result,
						})
						return nil
					end

					return result
				end

				return nextDispatch(action)
			end
		end

		return function(action)
			if typeof(action) == "function" then
				local ok, result = xpcall(function()
					return action(store, extraArgument)
				end, tracebackReporter)

				if not ok then
					-- report the error and move on so it's non-fatal app
					store._errorReporter.reportReducerError(store:getState(), action, {
						message = "Caught error in thunk",
						thrownValue = result,
					})
					return nil
				end

				return result
			end

			return nextDispatch(action)
		end
	end

	return thunkMiddleware
end

return makeThunkMiddleware
