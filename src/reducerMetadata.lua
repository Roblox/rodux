--!strict
--[[
	Internal weak-keyed metadata mapping reducers created by createReducer (or
	fully-static combineReducers trees) to the set of action types they handle.
	Weak keys ensure reducers can be garbage collected normally.
]]

export type ReducerMetadata = {
	handlers: { [any]: any },
	initialStateIsNil: boolean,
	initializedStates: { [any]: boolean }?,
}

local reducerMetadata: { [any]: ReducerMetadata } = setmetatable({}, { __mode = "k" }) :: any

return reducerMetadata
