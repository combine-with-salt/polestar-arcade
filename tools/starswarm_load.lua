-- Loads Starswarm's data and rules outside WoW, the files Polestar_Arcade.toc names in the order it names them.
-- For test_starswarm.lua and starswarm_docs.lua; run those from the repository's root.
Polestar = { L = setmetatable({}, { __index = function(_, key) return key end }) }
local game, files = {}, {}
for line in io.lines("Polestar_Arcade.toc") do
	local file = line:gsub("\r", ""):match("^games\\starswarm\\.+%.lua$")
	if file and not file:find("Window", 1, true) then
		file = file:gsub("\\", "/")
		files[#files + 1] = file
		assert(loadfile(file))("Polestar_Arcade", game)
	end
end
return game, files
