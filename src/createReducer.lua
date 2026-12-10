--!strict
local actions = require(script.Parent.types.actions)
local reducers = require(script.Parent.types.reducers)
local reducerMetadata = require(script.Parent.reducerMetadata)

type AnyAction = actions.AnyAction

export type Reducer<State = any, Action = AnyAction> = reducers.Reducer<State, Action>

return function<State>(initialState, handlers): Reducer<State>
	-- FIXME LUAU: Prefer any cast to avoid assert runtime overhead until typechecker can narrow type of _state_ to be non-nil
	local reducer: Reducer<State> = function(state: any, action)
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
	local handlersAny: any = handlers
	if type(handlersAny) == "table" and getmetatable(handlersAny) == nil then
		reducerMetadata[reducer] = {
			handlers = handlersAny,
			initialStateIsNil = initialState == nil,
		}
	end

	return reducer
end
