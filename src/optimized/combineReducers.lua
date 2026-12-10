--!strict
--[[
	Create a composite reducer from a map of keys and sub-reducers.
]]

local actions = require(script.Parent.Parent.types.actions)
local reducers = require(script.Parent.Parent.types.reducers)
local store = require(script.Parent.Parent.types.store)
local reducerMetadata = require(script.Parent.reducerMetadata)
local metadataMap = reducerMetadata.map
local NIL_INITIAL_MT = reducerMetadata.NIL_INITIAL_MT
local COMBINED_MT = reducerMetadata.COMBINED_MT

type AnyAction = actions.AnyAction

export type Reducer<State = any, Action = AnyAction> = reducers.Reducer<State, Action>
export type ReducersMapObject<State = any, Action = AnyAction> = reducers.ReducersMapObject<State, Action>

type CombinedState<State> = store.CombinedState<State>

local INIT_LEAF_NIL = 0
local INIT_LEAF_NON_NIL = 1
local INIT_COMBINED = 2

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

local WEAK_VALUES_MT = { __mode = "v" }

local function combineReducers<State>(map: ReducersMapObject): Reducer<CombinedState<State>>
	local allKeys: { string } = {}
	local allReducers: { Reducer<any, any> } = {}
	local allInitKind: { number } = {}
	local allChildLastInit: { [number]: { any } }? = nil
	local allCount = 0

	local dynamicKeys: { string }? = nil
	local dynamicReducers: { Reducer<any, any> }? = nil
	local dynamicCount = 0

	-- Maps actionType -> either a single integer child index (common case:
	-- 0 extra tables allocated) or a flat array of child indices when multiple
	-- sub-reducers handle the same actionType.
	local byAction: { [any]: any } = {}

	for key, reducer in pairs(map) do
		allCount = allCount + 1
		allKeys[allCount] = key
		allReducers[allCount] = reducer

		local meta = metadataMap[reducer]
		if meta ~= nil then
			local mt = getmetatable(meta)
			local handlers: { [any]: any }
			local kind: number
			if mt == COMBINED_MT then
				handlers = meta[1]
				kind = INIT_COMBINED
				if allChildLastInit == nil then
					allChildLastInit = {}
				end
				(allChildLastInit :: { [number]: { any } })[allCount] = meta[2]
			elseif mt == NIL_INITIAL_MT then
				handlers = meta[1]
				kind = INIT_LEAF_NIL
			else
				handlers = meta
				kind = INIT_LEAF_NON_NIL
			end
			allInitKind[allCount] = kind

			for actionType in pairs(handlers) do
				local existing = byAction[actionType]
				if existing == nil then
					byAction[actionType] = allCount
				elseif type(existing) == "number" then
					byAction[actionType] = { existing, allCount }
				else
					existing[#existing + 1] = allCount
				end
			end
		else
			allInitKind[allCount] = INIT_LEAF_NIL
			dynamicCount = dynamicCount + 1
			if dynamicKeys == nil then
				dynamicKeys = {}
				dynamicReducers = {}
			end
			local dKeys = dynamicKeys :: { string }
			local dReducers = dynamicReducers :: { Reducer<any, any> }
			dKeys[dynamicCount] = key
			dReducers[dynamicCount] = reducer
		end
	end

	-- 1-slot weak-value array caching the most recently initialized state table:
	-- O(1) array-index check with zero hash lookup, zero growth across dispatches,
	-- and weak reference so state can always be garbage collected.
	local lastInit: { any } = setmetatable({}, WEAK_VALUES_MT) :: any

	-- FIXME LUAU: Remove any cast here once we can constrain the generic type State to a table type
	local combined: any = function(state: any, action: any)
		if state == nil then
			local newState = {}
			local allStaticInitialized = true

			for i = 1, allCount do
				local key = allKeys[i]
				local nextSlice = allReducers[i](nil, action)
				newState[key] = nextSlice

				local kind = allInitKind[i]
				if kind == INIT_LEAF_NON_NIL then
					if nextSlice == nil then
						allStaticInitialized = false
					end
				elseif kind == INIT_COMBINED then
					if nextSlice == nil or (allChildLastInit :: { [number]: { any } })[i][1] ~= nextSlice then
						allStaticInitialized = false
					end
				end
			end

			if allStaticInitialized then
				lastInit[1] = newState
			end

			return newState
		end

		if lastInit[1] == state then
			local entry = type(action) == "table" and byAction[action.type] or nil

			if entry == nil and dynamicCount == 0 then
				return state
			end

			local newState: any = nil
			local allStaticInitialized = true

			if entry ~= nil then
				if type(entry) == "number" then
					local key = allKeys[entry]
					local prevSlice = state[key]
					local nextSlice = allReducers[entry](prevSlice, action)

					if nextSlice ~= prevSlice then
						newState = shallowCopy(state)
						newState[key] = nextSlice
					end

					local kind = allInitKind[entry]
					if kind == INIT_LEAF_NON_NIL then
						if nextSlice == nil then
							allStaticInitialized = false
						end
					elseif kind == INIT_COMBINED then
						if nextSlice == nil or (allChildLastInit :: { [number]: { any } })[entry][1] ~= nextSlice then
							allStaticInitialized = false
						end
					end
				else
					for i = 1, #entry do
						local idx = entry[i]
						local key = allKeys[idx]
						local prevSlice = state[key]
						local nextSlice = allReducers[idx](prevSlice, action)

						if nextSlice ~= prevSlice then
							if newState == nil then
								newState = shallowCopy(state)
							end
							newState[key] = nextSlice
						end

						local kind = allInitKind[idx]
						if kind == INIT_LEAF_NON_NIL then
							if nextSlice == nil then
								allStaticInitialized = false
							end
						elseif kind == INIT_COMBINED then
							if nextSlice == nil or (allChildLastInit :: { [number]: { any } })[idx][1] ~= nextSlice then
								allStaticInitialized = false
							end
						end
					end
				end
			end

			for i = 1, dynamicCount do
				local key = (dynamicKeys :: { string })[i]
				local prevSlice = state[key]
				local nextSlice = (dynamicReducers :: { Reducer<any, any> })[i](prevSlice, action)
				if nextSlice ~= prevSlice then
					if newState == nil then
						newState = shallowCopy(state)
					end
					newState[key] = nextSlice
				end
			end

			if newState ~= nil then
				if allStaticInitialized then
					lastInit[1] = newState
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

			local kind = allInitKind[i]
			if kind == INIT_LEAF_NON_NIL then
				if nextSlice == nil then
					allStaticInitialized = false
				end
			elseif kind == INIT_COMBINED then
				if nextSlice == nil or (allChildLastInit :: { [number]: { any } })[i][1] ~= nextSlice then
					allStaticInitialized = false
				end
			end
		end

		if allStaticInitialized then
			lastInit[1] = newState
		end

		return newState
	end

	-- Propagate static action metadata up to parent combineReducers when every
	-- child in this subtree is static. byAction's keys are the exact set of
	-- handled action types, avoiding an extra handledActionTypes table.
	if dynamicCount == 0 then
		metadataMap[combined] = setmetatable({
			byAction,
			lastInit,
		}, COMBINED_MT)
	end

	return combined
end

return combineReducers
