local test = require("@std/test")

local Accord = require("./")
local helpers = require("./helpers.spec")

local record = helpers.record

test.suite("List", function(suite)
	suite:case("list insert appends and always fires", function(assert)
		local names: Accord.List<string> = Accord.list({ "a" })
		local calls = record(names)

		names:insert("b")
		names:insert("b")

		assert.eq(names:get(), { "a", "b", "b" })
		assert.eq(#calls, 2)
	end)

	suite:case("list remove fires when the index existed", function(assert)
		local names = Accord.list({ "a", "b", "c" })
		local calls = record(names)

		names:remove(1)
		assert.eq(names:get(), { "b", "c" })
		assert.eq(#calls, 1)

		for _, index in { 0, 3, -1, 1.5 } do
			names:remove(index)
		end
		-- table.find returns nil for a missing item, and table.remove would then
		-- remove the last one.
		names:remove(table.find(names:get(), "a") :: any)
		assert.eq(names:get(), { "b", "c" })
		assert.eq(#calls, 1)
	end)

	suite:case("every handler ends on the newest items when one edits the table", function(assert)
		local names = Accord.list({} :: { string })
		local lengths = {}
		for i = 1, 3 do
			names:connect(function(items)
				lengths[i] = #items
				if i == 2 and #items == 1 then
					names:insert("b")
				end
			end)
		end

		names:insert("a")

		assert.eq(lengths, { 2, 2, 2 })
	end)
end)
