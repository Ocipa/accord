local process = require("@lune/process")

-- Arguments like --check go straight to stylua.
local result = process.exec(
	"stylua",
	{ "--syntax", "Luau", "lib", ".lune", table.unpack(process.args) },
	{ stdio = "forward" }
)

process.exit(result.code)
