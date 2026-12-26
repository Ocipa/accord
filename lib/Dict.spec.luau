local test = require("@std/test")

local Accord = require("./")
local helpers = require("./helpers.spec")

local equalToAll = helpers.equalToAll
local record = helpers.record

test.suite("Dict", function(suite)
	suite:case("dict put fires when the item at the key changed", function(assert)
		local scores: Accord.Dict<string, number> = Accord.dict({} :: { [string]: number })
		local calls = record(scores)

		scores:put("red", 1)
		assert.eq(#calls, 1)
		scores:put("red", 1)
		assert.eq(#calls, 1)
		scores:put("red", 2)
		assert.eq(#calls, 2)

		assert.eq(scores:get(), { red = 2 })
	end)

	suite:case("dict put does not fire for the same table, even after an edit", function(assert)
		local sword = { count = 1 }
		local items = Accord.dict({ sword = sword } :: { [string]: { count: number } })
		local calls = record(items)

		sword.count = 2
		items:put("sword", sword)
		assert.eq(#calls, 0)

		items:put("sword", { count = 2 })
		assert.eq(#calls, 1)
	end)

	suite:case("dict put fires for a new table that __eq calls equal", function(assert)
		local older, newer = setmetatable({}, equalToAll), setmetatable({}, equalToAll)
		local items = Accord.dict({ sword = older })
		local calls = record(items)

		items:put("sword", newer)

		assert.that(rawequal(items:get().sword, newer))
		assert.eq(#calls, 1)
	end)

	suite:case("dict remove fires when the key existed", function(assert)
		local flags = Accord.dict({ on = true, off = false } :: { [string]: boolean })
		local calls = record(flags)

		flags:remove("off")
		assert.eq(#calls, 1)
		flags:remove("off")
		assert.eq(#calls, 1)

		assert.eq(flags:get(), { on = true })
	end)
end)
