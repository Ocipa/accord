local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local stdio = require("@lune/stdio")

local OUTPUT_DIR = ".luau"
local OUTPUT_PATH = `{OUTPUT_DIR}/globalTypes.d.luau`
local DEFINITIONS_URL = "https://luau-lsp.pages.dev/globalTypes.PluginSecurity.d.luau"

if not fs.isDir(OUTPUT_DIR) then
	fs.writeDir(OUTPUT_DIR)
end

local response = net.request({
	url = DEFINITIONS_URL,
	method = "GET",
})
if not response.ok then
	stdio.write(`Failed to download Luau definitions: {response.statusCode} {response.statusMessage}`)
	process.exit(1)
end

fs.writeFile(OUTPUT_PATH, response.body)

stdio.write(`Downloaded Roblox Luau definitions to {OUTPUT_PATH}`)
process.exit(0)
