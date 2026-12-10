--!strict
local actions = require(script.Parent.Parent.types.actions)
local reducers = require(script.Parent.Parent.types.reducers)
local reducerMetadata = require(script.Parent.reducerMetadata)
local metadataMap = reducerMetadata.map
local NIL_INITIAL_MT = reducerMetadata.NIL_INITIAL_MT

type AnyAction = actions.AnyAction

export type Reducer<State = any, Action = AnyAction> = reducers.Reducer<State, Action>

return function<State>(initialState, handlers): Reducer<State>
	-- FIXME LUAU: Prefer any cast to avoid assert runtime overhead until typechecker can narrow type of _state_ to be non-nil
	local reducer: Reducer<State>
	if initialState == nil then
		reducer = function(state: any, action)
			local handler = handlers[action.type]

			if handler then
				return handler(state, action)
			end

			return state
		end
	else
		reducer = function(state: any, action)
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
	local handlersAny: any = handlers
	if type(handlersAny) == "table" and getmetatable(handlersAny) == nil then
		if initialState == nil then
			metadataMap[reducer] = setmetatable({ handlersAny }, NIL_INITIAL_MT)
		else
			-- Store handlers directly to avoid allocating a wrapper table per reducer.
			metadataMap[reducer] = handlersAny
		end
	end

	return reducer
end
