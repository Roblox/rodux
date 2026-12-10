local reducerMetadata = require(script.Parent.reducerMetadata)
local metadataMap = reducerMetadata.map
local NIL_INITIAL_MT = reducerMetadata.NIL_INITIAL_MT

return function(initialState, handlers)
	local reducer
	if initialState == nil then
		reducer = function(state, action)
			local handler = handlers[action.type]

			if handler then
				return handler(state, action)
			end

			return state
		end
	else
		reducer = function(state, action)
			if state == nil then
				state = initialState
			end

			local handler = handlers[action.type]

			if handler then
				return handler(state, action)
			end

			return state
		end
	end

	-- Only register static action metadata when handlers is a plain table
	-- without a metatable (e.g. no __index fallback that matches arbitrary actions).
	if type(handlers) == "table" and getmetatable(handlers) == nil then
		if initialState == nil then
			metadataMap[reducer] = setmetatable({ handlers }, NIL_INITIAL_MT)
		else
			-- Store handlers directly to avoid allocating a wrapper table per reducer.
			metadataMap[reducer] = handlers
		end
	end

	return reducer
end
