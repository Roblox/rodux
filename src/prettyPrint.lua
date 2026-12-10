local indent = "    "
local indentCache = { [0] = "" }

local function getIndent(level)
	local cached = indentCache[level]
	if cached == nil then
		cached = string.rep(indent, level)
		indentCache[level] = cached
	end
	return cached
end

local function prettyPrintInto(value, indentLevel, output, n)
	local valueType = typeof(value)

	if valueType == "table" then
		local childIndent = getIndent(indentLevel + 1)
		n = n + 1
		output[n] = "{\n"

		for tableKey, tableValue in pairs(value) do
			n = n + 1
			output[n] = childIndent
			n = n + 1
			output[n] = tostring(tableKey)
			n = n + 1
			output[n] = " = "

			n = prettyPrintInto(tableValue, indentLevel + 1, output, n)
			n = n + 1
			output[n] = "\n"
		end

		n = n + 1
		output[n] = getIndent(indentLevel)
		n = n + 1
		output[n] = "}"
	elseif valueType == "string" then
		n = n + 1
		output[n] = string.format("%q", value)
		n = n + 1
		output[n] = " (string)"
	else
		n = n + 1
		output[n] = tostring(value)
		n = n + 1
		output[n] = " ("
		n = n + 1
		output[n] = valueType
		n = n + 1
		output[n] = ")"
	end

	return n
end

local function prettyPrint(value, indentLevel)
	local output = {}
	prettyPrintInto(value, indentLevel or 0, output, 0)
	return table.concat(output, "")
end

return prettyPrint