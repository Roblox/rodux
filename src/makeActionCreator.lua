--[[
	A helper function to define a Rodux action creator with an associated name.
]]
local actionCreatorFns = setmetatable({}, { __mode = "k" })

local actionCreatorMetatable = {
	__call = function(self, ...)
		local result = actionCreatorFns[self](...)

		if type(result) ~= "table" then
			error("Invalid action: An action creator must return a table", 2)
		end

		result.type = self.name

		return result
	end,
}

local function makeActionCreator(name, fn)
	assert(type(name) == "string", "Bad argument #1: Expected a string name for the action creator")

	assert(type(fn) == "function", "Bad argument #2: Expected a function that creates action objects")

	local creator = setmetatable({
		name = name,
	}, actionCreatorMetatable)
	actionCreatorFns[creator] = fn

	return creator
end

return makeActionCreator
