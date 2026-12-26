local Dict = require("./Dict")
local List = require("./List")
local Set = require("./Set")
local Signal = require("./Signal")
local Value = require("./Value")

export type Accord<T> = {
	get: (self: any) -> T,
	connect: (self: any, fn: (value: T, oldValue: T) -> ()) -> Signal.Connection,
}

export type Value<T> = Value.Value<T>
export type Dict<K, V> = Dict.Dict<K, V>
export type List<T> = List.List<T>
export type Set<T> = Set.Set<T>

-- Locals, because reading these from the modules inside `is` costs up to ~20 ns per call.
local valueMeta = Value.metatable
local dictMeta = Dict.metatable
local listMeta = List.metatable
local setMeta = Set.metatable

return {
	value = Value.new,
	dict = Dict.new,
	list = List.new,
	set = Set.new,

	is = function(value: unknown): boolean
		local metatable = getmetatable(value :: any)

		return metatable == valueMeta or metatable == dictMeta or metatable == listMeta or metatable == setMeta
	end,
}
