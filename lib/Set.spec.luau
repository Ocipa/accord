local test = require("@std/test")

local Accord = require("./")
local helpers = require("./helpers.spec")

local record = helpers.record

test.suite("Set", function(suite)
	suite:case("set insert fires when the item is new", function(assert)
		local tags: Accord.Set<string> = Accord.set({} :: { [string]: true })
		local calls = record(tags)

		tags:insert("fast")
		tags:insert("fast")

		assert.eq(tags:get(), { fast = true })
		assert.eq(#calls, 1)
	end)

	suite:case("set remove fires when the item existed", function(assert)
		local tags = Accord.set({ fast = true, small = true } :: { [string]: true })
		local calls = record(tags)

		tags:remove("fast")
		tags:remove("fast")

		assert.eq(tags:get(), { small = true })
		assert.eq(#calls, 1)
	end)
end)
