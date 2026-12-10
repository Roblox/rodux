--!strict
local FFlagRoduxPerfOptimizations = require(script.FFlagRoduxPerfOptimizations)

local actions = require(script.types.actions)
local reducers = require(script.types.reducers)
local store = require(script.types.store)
local thunks = require(script.types.thunks)

export type Action<Type = any> = actions.Action<Type>
export type AnyAction = actions.AnyAction
export type ActionCreator<Type, Action, Args...> = actions.ActionCreator<Type, Action, Args...>

export type Reducer<State = any, Action = AnyAction> = reducers.Reducer<State, Action>

export type Store<State = any> = store.Store<State>

export type ThunkAction<ReturnType, State = any> = thunks.ThunkAction<ReturnType, State>
export type ThunkfulStore<State = any> = thunks.ThunkfulStore<State>

local Store = if FFlagRoduxPerfOptimizations then require(script.optimized.Store) else require(script.Store)
local createReducer = if FFlagRoduxPerfOptimizations
	then require(script.optimized.createReducer)
	else require(script.createReducer)
local combineReducers = if FFlagRoduxPerfOptimizations
	then require(script.optimized.combineReducers)
	else require(script.combineReducers)
local makeActionCreator = if FFlagRoduxPerfOptimizations
	then require(script.optimized.makeActionCreator)
	else require(script.makeActionCreator)
local loggerMiddleware = if FFlagRoduxPerfOptimizations
	then require(script.optimized.loggerMiddleware)
	else require(script.loggerMiddleware)
local thunkMiddleware = if FFlagRoduxPerfOptimizations
	then require(script.optimized.thunkMiddleware)
	else require(script.thunkMiddleware)
local makeThunkMiddleware = if FFlagRoduxPerfOptimizations
	then require(script.optimized.makeThunkMiddleware)
	else require(script.makeThunkMiddleware)

return {
	Store = Store,
	createReducer = createReducer,
	combineReducers = combineReducers,
	makeActionCreator = makeActionCreator,
	loggerMiddleware = loggerMiddleware.middleware,
	thunkMiddleware = thunkMiddleware,
	makeThunkMiddleware = makeThunkMiddleware,
}
