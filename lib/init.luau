local Accord = require("@self/Accord")
local Signal = require("@self/Signal")

export type Accord<T> = Accord.Accord<T>
export type Value<T> = Accord.Value<T>
export type Dict<K, V> = Accord.Dict<K, V>
export type List<T> = Accord.List<T>
export type Set<T> = Accord.Set<T>

export type Signal<T...> = Signal.Signal<T...>
export type Connection = Signal.Connection

return Accord
