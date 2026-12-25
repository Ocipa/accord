local Accord = require("@self/Accord")
local Signal = require("@self/Signal")
local Symbol = require("@self/Symbol")

export type Accord<T> = Accord.Accord<T>

export type Signal<T...> = Signal.Signal<T...>
export type Connection<T...> = Signal.Connection<T...>

return {
	new = Accord.new,
	is = Accord.is,

	abort = Symbol.abort,
	any = Symbol.any,
}
