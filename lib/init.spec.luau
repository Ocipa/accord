local test = require("@std/test")

local Accord = require("./")

test.suite("init", function(suite)
	suite:case("is only returns true for accords", function(assert)
		local kinds: { [string]: Accord.Accord<any> } = {
			value = Accord.value({}),
			dict = Accord.dict({}),
			list = Accord.list({}),
			set = Accord.set({}),
		}

		for name, accord in kinds do
			assert.eq(Accord.is(accord), true, name)
			assert.eq(Accord.is(accord:get()), false, name)
		end

		assert.eq(Accord.is(nil), false)
		assert.eq(Accord.is("accord"), false)
		assert.eq(Accord.is(setmetatable({}, {})), false)
		assert.eq(Accord.is(Accord.value(0):connect(function() end)), false)
	end)
end)
