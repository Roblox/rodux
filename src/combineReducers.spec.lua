return function()
	local combineReducers = require(script.Parent.combineReducers)

	it("should invoke each sub-reducer for every action", function()
		local aCount = 0
		local bCount = 0

		local reducer = combineReducers({
			a = function(state, action)
				aCount = aCount + 1
			end,
			b = function(state, action)
				bCount = bCount + 1
			end,
		})

		-- Mock reducer invocation
		reducer({}, {})
		expect(aCount).to.equal(1)
		expect(bCount).to.equal(1)
	end)

	it("should assign each sub-reducer's value to the new state", function()
		local reducer = combineReducers({
			a = function(state, action)
				return (state or 0) + 1
			end,
			b = function(state, action)
				return (state or 0) + 3
			end,
		})

		local newState = reducer({}, {})
		expect(newState.a).to.equal(1)
		expect(newState.b).to.equal(3)
	end)

	it("should not throw when state is nil", function()
		local reducer = combineReducers({
			a = function(state, action)
				return (state or 0) + 1
			end,
			b = function(state, action)
				return (state or 0) + 3
			end,
		})

		expect(function()
			reducer(nil, {})
		end).to.never.throw()
	end)

	it("should only run matching createReducer handlers and preserve state identity when unchanged", function()
		local createReducer = require(script.Parent.createReducer)

		local aCalls = 0
		local bCalls = 0
		local cCalls = 0

		local reducer = combineReducers({
			a = createReducer(0, {
				IncA = function(state)
					aCalls = aCalls + 1
					return state + 1
				end,
			}),
			b = createReducer(0, {
				IncB = function(state)
					bCalls = bCalls + 1
					return state + 1
				end,
			}),
			c = function(state, action)
				cCalls = cCalls + 1
				return state or "dynamic"
			end,
		})

		local state0 = reducer(nil, { type = "@@INIT" })
		expect(state0.a).to.equal(0)
		expect(state0.b).to.equal(0)
		expect(state0.c).to.equal("dynamic")
		expect(cCalls).to.equal(1)

		-- Unhandled action: returns same state reference and skips static reducers
		local state1 = reducer(state0, { type = "Other" })
		expect(state1).to.equal(state0)
		expect(aCalls).to.equal(0)
		expect(bCalls).to.equal(0)
		expect(cCalls).to.equal(2)

		-- Action handled only by a
		local state2 = reducer(state1, { type = "IncA" })
		expect(state2).never.to.equal(state1)
		expect(state2.a).to.equal(1)
		expect(state2.b).to.equal(0)
		expect(state2.c).to.equal("dynamic")
		expect(aCalls).to.equal(1)
		expect(bCalls).to.equal(0)
	end)

	it("should re-initialize slices when given a partial or reset state table", function()
		local createReducer = require(script.Parent.createReducer)

		local reducer = combineReducers({
			user = createReducer({ name = "guest" }, {
				SetUser = function(_state, action)
					return { name = action.name }
				end,
			}),
			settings = createReducer({ dark = false }, {
				ToggleDark = function(state)
					return { dark = not state.dark }
				end,
			}),
		})

		local state0 = reducer(nil, { type = "@@INIT" })
		local state1 = reducer(state0, { type = "SetUser", name = "alice" })
		expect(state1.user.name).to.equal("alice")

		-- Simulate ClearUserSpecificData passing a partial state table with user = nil
		local resetState = reducer({ settings = state1.settings }, { type = "Clear" })
		expect(resetState.user.name).to.equal("guest")
		expect(resetState.settings).to.equal(state1.settings)
	end)

	it("should propagate static metadata through nested combineReducers", function()
		local createReducer = require(script.Parent.createReducer)

		local leafA = createReducer(1, {
			IncA = function(state)
				return state + 1
			end,
			ClearA = function()
				return nil
			end,
		})
		local leafB = createReducer(2, {
			IncB = function(state)
				return state + 1
			end,
		})

		local root = combineReducers({
			sub = combineReducers({
				a = leafA,
				b = leafB,
			}),
		})

		local state0 = root(nil, { type = "@@INIT" })
		expect(state0.sub.a).to.equal(1)
		expect(state0.sub.b).to.equal(2)

		-- Unhandled action preserves both root and nested references
		local state1 = root(state0, { type = "Unrelated" })
		expect(state1).to.equal(state0)
		expect(state1.sub).to.equal(state0.sub)

		-- If a handler returns nil for a slice with non-nil initialState,
		-- the next action must still re-initialize it to initialState.
		local state2 = root(state1, { type = "ClearA" })
		expect(state2.sub.a).to.equal(nil)

		local state3 = root(state2, { type = "Unrelated" })
		expect(state3.sub.a).to.equal(1)
		expect(state3.sub.b).to.equal(2)
	end)

	it("should support createReducer handlers with __index metatables", function()
		local createReducer = require(script.Parent.createReducer)

		local handlers = setmetatable({}, {
			__index = function()
				return function(state)
					return state + 1
				end
			end,
		})

		local reducer = combineReducers({
			count = createReducer(0, handlers),
		})

		local state0 = reducer(nil, { type = "@@INIT" })
		expect(state0.count).to.equal(1)

		local state1 = reducer(state0, { type = "DynamicAction" })
		expect(state1.count).to.equal(2)
	end)

	it("should support multiple static reducers handling the same action and nil initialState", function()
		local createReducer = require(script.Parent.createReducer)

		local reducer = combineReducers({
			a = createReducer(0, {
				Shared = function(state, action)
					return state + action.delta
				end,
			}),
			b = createReducer(10, {
				Shared = function(state, action)
					return state + action.delta * 2
				end,
			}),
			cursor = createReducer(nil, {
				SetCursor = function(_state, action)
					return action.cursor
				end,
				Shared = function(state)
					return state
				end,
			}),
		})

		local state0 = reducer(nil, { type = "@@INIT" })
		expect(state0.a).to.equal(0)
		expect(state0.b).to.equal(10)
		expect(state0.cursor).to.equal(nil)

		-- Unhandled action preserves state reference even with nil-initial slice
		local state1 = reducer(state0, { type = "Other" })
		expect(state1).to.equal(state0)

		-- Multi-target action updates all matching slices
		local state2 = reducer(state1, { type = "Shared", delta = 3 })
		expect(state2.a).to.equal(3)
		expect(state2.b).to.equal(16)
		expect(state2.cursor).to.equal(nil)

		-- Nil-initial slice transitions to non-nil and back to nil cleanly
		local state3 = reducer(state2, { type = "SetCursor", cursor = "page2" })
		expect(state3.cursor).to.equal("page2")
		expect(state3.a).to.equal(3)

		local state4 = reducer(state3, { type = "SetCursor", cursor = nil })
		expect(state4.cursor).to.equal(nil)

		-- Subsequent unhandled action still takes fast path and preserves state identity
		local state5 = reducer(state4, { type = "Other" })
		expect(state5).to.equal(state4)
	end)

	it("should handle nil or non-table actions passed directly to combined reducer", function()
		local calls = 0
		local reducer = combineReducers({
			dyn = function(state, _action)
				calls = calls + 1
				return state or 1
			end,
		})

		local state0 = reducer(nil, { type = "@@INIT" })
		local state1 = reducer(state0, nil)
		expect(state1).to.equal(state0)
		expect(calls).to.equal(2)
	end)
end
