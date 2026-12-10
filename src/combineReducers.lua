--!strict
--[[
	Create a composite reducer from a map of keys and sub-reducers.
]]

local actions = require(script.Parent.types.actions)
local reducers = require(script.Parent.types.reducers)
local store = require(script.Parent.types.store)
local reducerMetadata = require(script.Parent.reducerMetadata)

type AnyAction = actions.AnyAction

export type Reducer<State = any, Action = AnyAction> = reducers.Reducer<State, Action>
export type ReducersMapObject<State = any, Action = AnyAction> = reducers.ReducersMapObject<State, Action>

type CombinedState<State> = store.CombinedState<State>

type ActionBucket = {
	keys: { string },
	reducers: { Reducer<any, any> },
	initialStateIsNil: { boolean },
	childInitializedStates: { [number]: { [any]: boolean } },
	count: number,
}

local shallowCopy: ({ [any]: any }) -> { [any]: any }
if (table :: any).clone then
	shallowCopy = (table :: any).clone
else
	shallowCopy = function(t: { [any]: any }): { [any]: any }
		-- selene: allow(manual_table_clone)
		local copy = {}
		for k, v in pairs(t) do
			copy[k] = v
		end
		return copy
	end
end

local WEAK_KEYS_MT = { __mode = "k" }

local function combineReducers<State>(map: ReducersMapObject): Reducer<CombinedState<State>>
	local allKeys: { string } = {}
	local allReducers: { Reducer<any, any> } = {}
	local allStaticNeedsNonNil: { boolean } = {}
	local allChildInitializedStates: { [number]: { [any]: boolean } } = {}
	local allCount = 0

	local dynamicKeys: { string } = {}
	local dynamicReducers: { Reducer<any, any> } = {}
	local dynamicCount = 0

	local byAction: { [any]: ActionBucket } = {}
	local handledActionTypes: { [any]: boolean } = {}

	for key, reducer in pairs(map) do
		allCount = allCount + 1
		allKeys[allCount] = key
		allReducers[allCount] = reducer

		local meta = reducerMetadata[reducer]
		if meta ~= nil then
			local childInitStates = meta.initializedStates
			allStaticNeedsNonNil[allCount] = not meta.initialStateIsNil
			if childInitStates ~= nil then
				allChildInitializedStates[allCount] = childInitStates
			end
			for actionType in pairs(meta.handlers) do
				handledActionTypes[actionType] = true
				local bucket = byAction[actionType]
				if bucket == nil then
					bucket = {
						keys = {},
						reducers = {},
						initialStateIsNil = {},
						childInitializedStates = {},
						count = 0,
					}
					byAction[actionType] = bucket
				end
				local nextIndex = bucket.count + 1
				bucket.count = nextIndex
				bucket.keys[nextIndex] = key
				bucket.reducers[nextIndex] = reducer
				bucket.initialStateIsNil[nextIndex] = meta.initialStateIsNil
				if childInitStates ~= nil then
					bucket.childInitializedStates[nextIndex] = childInitStates
				end
			end
		else
			allStaticNeedsNonNil[allCount] = false
			dynamicCount = dynamicCount + 1
			dynamicKeys[dynamicCount] = key
			dynamicReducers[dynamicCount] = reducer
		end
	end

	-- Tracks state tables returned by this combined reducer whose static
	-- sub-reducers all hold non-nil values (or have nil initialState), so
	-- unhandled static sub-reducers can be safely skipped on subsequent dispatches.
	local initializedStates: { [any]: boolean } = setmetatable({}, WEAK_KEYS_MT) :: any

	-- FIXME LUAU: Remove any cast here once we can constrain the generic type State to a table type
	local combined: any = function(state: any, action: any)
		if state == nil then
			local newState = {}
			local allStaticInitialized = true

			for i = 1, allCount do
				local key = allKeys[i]
				local nextSlice = allReducers[i](nil, action)
				newState[key] = nextSlice
				if nextSlice == nil then
					if allStaticNeedsNonNil[i] then
						allStaticInitialized = false
					end
				else
					local childInit = allChildInitializedStates[i]
					if childInit and not childInit[nextSlice] then
						allStaticInitialized = false
					end
				end
			end

			if allStaticInitialized then
				initializedStates[newState] = true
			end

			return newState
		end

		if initializedStates[state] then
			local newState: any = nil
			local allStaticInitialized = true

			local bucket = byAction[action.type]
			if bucket ~= nil then
				local bKeys = bucket.keys
				local bReducers = bucket.reducers
				local bInitialNil = bucket.initialStateIsNil
				local bChildInit = bucket.childInitializedStates
				for i = 1, bucket.count do
					local key = bKeys[i]
					local prevSlice = state[key]
					local nextSlice = bReducers[i](prevSlice, action)
					if nextSlice ~= prevSlice then
						if newState == nil then
							newState = shallowCopy(state)
						end
						newState[key] = nextSlice
					end
					if nextSlice == nil then
						if not bInitialNil[i] then
							allStaticInitialized = false
						end
					else
						local childInit = bChildInit[i]
						if childInit and not childInit[nextSlice] then
							allStaticInitialized = false
						end
					end
				end
			end

			for i = 1, dynamicCount do
				local key = dynamicKeys[i]
				local prevSlice = state[key]
				local nextSlice = dynamicReducers[i](prevSlice, action)
				if nextSlice ~= prevSlice then
					if newState == nil then
						newState = shallowCopy(state)
					end
					newState[key] = nextSlice
				end
			end

			if newState ~= nil then
				if allStaticInitialized then
					initializedStates[newState] = true
				end
				return newState
			end

			return state
		end

		-- Unrecognized or partially-initialized state table (e.g. reset by a
		-- wrapper reducer or passed directly in tests): run all sub-reducers.
		local newState = {}
		local allStaticInitialized = true

		for i = 1, allCount do
			local key = allKeys[i]
			local nextSlice = allReducers[i](state[key], action)
			newState[key] = nextSlice
			if nextSlice == nil then
				if allStaticNeedsNonNil[i] then
					allStaticInitialized = false
				end
			else
				local childInit = allChildInitializedStates[i]
				if childInit and not childInit[nextSlice] then
					allStaticInitialized = false
				end
			end
		end

		if allStaticInitialized then
			initializedStates[newState] = true
		end

		return newState
	end

	-- Propagate static action metadata up to parent combineReducers when every
	-- child in this subtree is static.
	if dynamicCount == 0 then
		reducerMetadata[combined] = {
			handlers = handledActionTypes,
			initialStateIsNil = false,
			initializedStates = initializedStates,
		}
	end

	return combined
end

return combineReducers
