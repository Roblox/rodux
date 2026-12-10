--!strict
--[[
	A helper function to define a Rodux action creator with an associated name.
]]

local actions = require(script.Parent.Parent.types.actions)

export type Action<Type> = actions.Action<Type>

export type ActionCreator<Type, Action, Args...> = actions.ActionCreator<Type, Action, Args...>

local actionCreatorFns: { [any]: (...any) -> any } = setmetatable({}, { __mode = "k" }) :: any

local actionCreatorMetatable = {
	__call = function(self: any, ...: any): any
		local result: any = actionCreatorFns[self](...)

		if type(result) ~= "table" then
			error("Invalid action: An action creator must return a table", 2)
		end

		result.type = self.name

		return result
	end,
}

local function makeActionCreator<Type, Payload, Args...>(name: Type, fn: (Args...) -> Payload): ActionCreator<Type, Payload, Args...>
	assert(type(name) == "string", "Bad argument #1: Expected a string name for the action creator")

	assert(type(fn) == "function", "Bad argument #2: Expected a function that creates action objects")

	local creator: any = setmetatable({
		name = name,
	}, actionCreatorMetatable)
	actionCreatorFns[creator] = fn :: any

	return creator
end

return makeActionCreator
