-- Has no tests. The `.spec` in its name keeps it out of the published package.

local Accord = require("./")

local equalToAll = {
	__eq = function()
		return true
	end,
}

local function record<T>(accord: Accord.Accord<T>)
	local calls: { { value: T, oldValue: T } } = {}
	accord:connect(function(value, oldValue)
		table.insert(calls, { value = value, oldValue = oldValue })
	end)

	return calls
end

local function recordLast<T>(accord: Accord.Accord<T>, index: number, react: (value: T) -> ())
	local last: { T } = {}
	for i = 1, 3 do
		accord:connect(function(value)
			last[i] = value
			if i == index then
				react(value)
			end
		end)
	end

	return last
end

local function same<T>(value: T): T
	return value
end

return {
	equalToAll = equalToAll,
	record = record,
	recordLast = recordLast,
	same = same,
}
