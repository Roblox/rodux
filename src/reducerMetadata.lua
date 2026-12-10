--[[
	Internal weak-keyed metadata mapping reducers created by createReducer (or
	fully-static combineReducers trees) to the set of action types they handle.
	Weak keys ensure reducers can be garbage collected normally.
]]

local reducerMetadata = setmetatable({}, { __mode = "k" })

return reducerMetadata
