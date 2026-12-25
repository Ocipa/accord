local stdio = require("@lune/stdio")
local process = require("@lune/process")
local fs = require("@lune/fs")

local DEFINITIONS_PATH = ".luau/globalTypes.d.luau"

if not fs.isFile(DEFINITIONS_PATH) then
	stdio.write(`Luau definitions do not exist: {DEFINITIONS_PATH}. Download them with lune run luau-defs\n`)
	process.exit(1)
end

-- A stale sourcemap makes requires of new files fail.
local sourcemap = process.exec(
	"rojo",
	{ "sourcemap", "test.project.json", "--output", "sourcemap.json" },
	{ stdio = "forward" }
)
if not sourcemap.ok then
	process.exit(sourcemap.code)
end

local result = process.exec("luau-lsp", {
	"analyze",
	"--flag:LuauSolverV2=true",
	"--platform=roblox",
	"--sourcemap=sourcemap.json",
	`--definitions:@roblox={DEFINITIONS_PATH}`,
	"lib",
}, { stdio = "forward" })

stdio.write(`Lints and types: {if result.ok then "passed" else "failed"}\n`)
process.exit(result.code)
