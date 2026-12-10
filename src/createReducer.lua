local reducerMetadata = require(script.Parent.reducerMetadata)

return function(initialState, handlers)
	local reducer = function(state, action)
		if state == nil then
			state = initialState
		end

		local handler = handlers[action.type]

		if handler then
			return handler(state, action)
		end

		return state
	end

	-- Only register static action metadata when handlers is a plain table
	-- without a metatable (e.g. no __index fallback that matches arbitrary actions).
	if type(handlers) == "table" and getmetatable(handlers) == nil then
		reducerMetadata[reducer] = {
			handlers = handlers,
			initialStateIsNil = initialState == nil,
		}
	end

	return reducer
end
