--!strict
local _, FFlagRoduxPerfOptimizations: boolean = xpcall(function()
	return game:DefineFastFlag("RoduxPerfOptimizations", false)
end, function()
	return true
end)

return FFlagRoduxPerfOptimizations
