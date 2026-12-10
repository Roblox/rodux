--!strict
--[[
	Internal weak-keyed metadata mapping reducers created by createReducer (or
	fully-static combineReducers trees) to the set of action types they handle.
	Weak keys ensure reducers can be garbage collected normally.

	To avoid allocating a wrapper table for the common case (createReducer with
	non-nil initialState), the handlers table itself is stored directly as the
	metadata value. Only nil-initial-state leaf reducers and static
	combineReducers nodes wrap their metadata with the sentinel metatables below.
]]

local reducerMetadata = {
	map = (setmetatable({}, { __mode = "k" }) :: any) :: { [any]: any },
	NIL_INITIAL_MT = {},
	COMBINED_MT = {},
}

return reducerMetadata
