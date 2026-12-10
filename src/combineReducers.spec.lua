return function()
	local combineReducers = require(script.Parent.combineReducers)
	local createReducer = require(script.Parent.createReducer)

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

	it("should preserve state reference when no sub-reducer changes state", function()
		local reducer = combineReducers({
			a = createReducer(1, {
				incA = function(state)
					return state + 1
				end,
			}),
			b = function(state, action)
				state = state or 2
				if action.type == "incB" then
					return state + 1
				end
				return state
			end,
		})

		local state1 = reducer(nil, { type = "@@INIT" })
		local state2 = reducer(state1, { type = "UNHANDLED" })

		expect(state2).to.equal(state1)
		expect(state2.a).to.equal(1)
		expect(state2.b).to.equal(2)

		local state3 = reducer(state2, { type = "incA" })
		expect(state3).never.to.equal(state2)
		expect(state3.a).to.equal(2)
		expect(state3.b).to.equal(2)
	end)

	it("should route actions across nested combineReducers and createReducer subtrees", function()
		local nestedCalls = 0
		local reducer = combineReducers({
			nested = combineReducers({
				x = createReducer(10, {
					incX = function(state)
						nestedCalls = nestedCalls + 1
						return state + 1
					end,
				}),
				y = createReducer(20, {
					incY = function(state)
						return state + 1
					end,
				}),
			}),
			dynamic = function(state, action)
				state = state or 0
				if action.type == "incDyn" then
					return state + 1
				end
				return state
			end,
		})

		local state = reducer(nil, { type = "@@INIT" })
		expect(state.nested.x).to.equal(10)
		expect(state.nested.y).to.equal(20)
		expect(state.dynamic).to.equal(0)

		local unchanged = reducer(state, { type = "OTHER" })
		expect(unchanged).to.equal(state)
		expect(unchanged.nested).to.equal(state.nested)

		local afterX = reducer(unchanged, { type = "incX" })
		expect(nestedCalls).to.equal(1)
		expect(afterX.nested.x).to.equal(11)
		expect(afterX.nested.y).to.equal(20)
		expect(afterX.dynamic).to.equal(0)

		local afterDyn = reducer(afterX, { type = "incDyn" })
		expect(afterDyn.nested).to.equal(afterX.nested)
		expect(afterDyn.dynamic).to.equal(1)
	end)

	it("should re-initialize nil slices when given a reset or partial state table", function()
		local reducer = combineReducers({
			kept = createReducer("keep", {
				setKept = function(_state, action)
					return action.value
				end,
			}),
			resettable = createReducer("default", {
				setResettable = function(_state, action)
					return action.value
				end,
			}),
		})

		local state = reducer(nil, { type = "@@INIT" })
		state = reducer(state, { type = "setKept", value = "customKeep" })
		state = reducer(state, { type = "setResettable", value = "dirty" })

		-- Simulate a wrapper reducer clearing user-specific keys
		local partialState = { kept = state.kept }
		local afterReset = reducer(partialState, { type = "CLEAR_USER_DATA" })

		expect(afterReset.kept).to.equal("customKeep")
		expect(afterReset.resettable).to.equal("default")
	end)

	it("should reset a createReducer slice to initialState after a handler returns nil", function()
		local reducer = combineReducers({
			nested = combineReducers({
				val = createReducer(42, {
					clear = function()
						return nil
					end,
				}),
			}),
		})

		local state = reducer(nil, { type = "@@INIT" })
		expect(state.nested.val).to.equal(42)

		state = reducer(state, { type = "clear" })
		expect(state.nested.val).to.equal(nil)

		-- On the next unhandled action, createReducer must re-apply initialState
		state = reducer(state, { type = "UNHANDLED" })
		expect(state.nested.val).to.equal(42)
	end)

	it("should invoke createReducer whose handlers table has a metatable", function()
		local fallbackCount = 0
		local handlers = setmetatable({}, {
			__index = function()
				return function(state)
					fallbackCount = fallbackCount + 1
					return state + 1
				end
			end,
		})

		local reducer = combineReducers({
			a = createReducer(0, handlers),
		})

		local state = reducer(nil, { type = "@@INIT" })
		state = reducer(state, { type = "ANY_ACTION" })

		expect(fallbackCount).to.equal(2)
		expect(state.a).to.equal(2)
	end)
end
