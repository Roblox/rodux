local FFlagRoduxPerfOptimizations = require(script.FFlagRoduxPerfOptimizations)

local Store
local createReducer
local combineReducers
local makeActionCreator
local loggerMiddleware
local thunkMiddleware
local makeThunkMiddleware

if FFlagRoduxPerfOptimizations then
	Store = require(script.optimized.Store)
	createReducer = require(script.optimized.createReducer)
	combineReducers = require(script.optimized.combineReducers)
	makeActionCreator = require(script.optimized.makeActionCreator)
	loggerMiddleware = require(script.optimized.loggerMiddleware)
	thunkMiddleware = require(script.optimized.thunkMiddleware)
	makeThunkMiddleware = require(script.optimized.makeThunkMiddleware)
else
	Store = require(script.Store)
	createReducer = require(script.createReducer)
	combineReducers = require(script.combineReducers)
	makeActionCreator = require(script.makeActionCreator)
	loggerMiddleware = require(script.loggerMiddleware)
	thunkMiddleware = require(script.thunkMiddleware)
	makeThunkMiddleware = require(script.makeThunkMiddleware)
end

return {
	Store = Store,
	createReducer = createReducer,
	combineReducers = combineReducers,
	makeActionCreator = makeActionCreator,
	loggerMiddleware = loggerMiddleware.middleware,
	thunkMiddleware = thunkMiddleware,
	makeThunkMiddleware = makeThunkMiddleware,
}
