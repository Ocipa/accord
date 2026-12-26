<p align="center"">
    <img src="./assets/logo.png" width="450" />
</p>
<div align="center">⚠️Library is in development, EVERYTHING is subject to change until v1.0.0⚠️</div>
<br>

## Usage

An accord holds a value and runs its handlers when that value changes. Each kind of data has its own constructor.

`Accord.value` holds a single value, or a table with fixed fields.

```lua
local health = Accord.value(100)

health:connect(function(value, oldValue)
	print(`health changed from {oldValue} to {value}`)
end)

health:set(90)
health:update(function(value)
	return value - 10
end)
```

`Accord.dict` holds items by key.

```lua
local scores = Accord.dict({} :: { [string]: number })

scores:put("red", 3)
scores:remove("red")
```

`Accord.list` holds items in order.

```lua
local queue = Accord.list({} :: { string })

queue:insert("first") -- adds to the end
queue:remove(1)
```

`Accord.set` holds each item once.

```lua
local tags = Accord.set({} :: { [string]: true })

tags:insert("fast")
tags:remove("fast")
```

Every kind also has `get`, `set`, `update`, `connect` and `disconnectAll`. `Accord.is(value)` returns true for all four.

Their types are `Accord.Value<T>`, `Accord.Dict<K, V>`, `Accord.List<T>` and `Accord.Set<T>`. A function that takes any kind can use `Accord.Accord<T>`, which only has `get` and `connect`.

Write the type of a collection on the table that you pass in, as the examples do. Luau can't always infer it, for example from an empty table.

### When handlers run

| Method | Kind | Handlers run |
| --- | --- | --- |
| `set(value)` | all | if the value differs, or if it is the same table and that table isn't frozen |
| `update(fn)` | all | by the same rule, for the value that `fn` returns |
| `put(key, item)` | `.dict` | if the item at that key changed |
| `remove(key)` | `.dict` | if that key existed |
| `insert(item)` | `.list` | always |
| `remove(index)` | `.list` | if that index existed |
| `insert(item)` | `.set` | if the item wasn't in the set yet |
| `remove(item)` | `.set` | if the item was in the set |
| `get()`, `connect(fn)`, `disconnectAll()` | all | never |

- Tables are edited in place and never copied. After an edit, handlers get the same table as `value` and `oldValue`.
- On `.dict`, `.list` and `.set`, `fn` can return `nil` to cancel the `update`. This doesn't undo edits that `fn` already made to the table.
- If you edit an item that is a table, `put` with that same table doesn't run the handlers. Edit the item in an `update` instead.
- If a handler sets the accord again, every handler ends on the newest value. Handlers that haven't run for the older value skip it.

### Skip a change on `.value`

If a `.value` holds a table that isn't frozen, `update` can't skip a change. Returning the same table runs the handlers, and returning `nil` sets the value to `nil`. Read the value with `get` and return early instead.

```lua
local player = Accord.value({ health = 80, coins = 0 })

local function heal(amount: number)
	local value = player:get()

	if value.health == 100 then
		return
	end

	value.health = math.min(value.health + amount, 100)
	player:set(value)
end
```

### React hook

React skips a re-render if the new state is the same table, and an accord holds the same table after an edit. So this hook re-renders with a counter and reads the value from the accord.

```lua
return function<T>(accord: Accord.Accord<T>): T
	local _, setCount = React.useState(0)

	React.useEffect(function()
		local function rerender()
			setCount(function(count: number)
				return count + 1
			end)
		end

		local connection = accord:connect(rerender)
		rerender() -- the accord may have changed since the last render

		return function()
			connection:disconnect()
		end
	end, { accord })

	return accord:get()
end
```

## Development

Tools are managed with [Rokit](https://github.com/rojo-rbx/rokit).

```bash
# setup
rokit install
lute setup           # adds Lute's types for the editor

lute check lib       # checks lints and types
lute test lib        # runs the tests
stylua lib           # formats the code
stylua --check lib   # only checks the formatting
```

## License

Distributed under the MIT License. See [LICENSE](./LICENSE) for more information.
