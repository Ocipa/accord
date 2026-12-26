local Dict = require("@self/Dict")
local List = require("@self/List")
local Set = require("@self/Set")
local Signal = require("@self/Signal")
local Value = require("@self/Value")

export type Accord<T> = {
	get: (self: any) -> T,
	connect: (self: any, fn: (value: T, oldValue: T) -> ()) -> Signal.Connection,
}

export type Value<T> = Value.Value<T>
export type Dict<K, V> = Dict.Dict<K, V>
export type List<T> = List.List<T>
export type Set<T> = Set.Set<T>

export type Signal<T...> = Signal.Signal<T...>
export type Connection = Signal.Connection

local kindMetatables: { [any]: true } = {
	[Value.metatable] = true,
	[Dict.metatable] = true,
	[List.metatable] = true,
	[Set.metatable] = true,
}

return {
	value = Value.new,
	dict = Dict.new,
	list = List.new,
	set = Set.new,

	is = function(value: unknown): boolean
		return kindMetatables[getmetatable(value :: any)] == true
	end,
}
