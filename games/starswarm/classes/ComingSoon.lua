-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The classes of WoW: Forever that can't be played yet: shown on the class screen as coming soon.
-- To build one, take its line out here and give it a file of its own, as Mage.lua.
local _, game = ...
local L = Polestar.L
local ICON = "Interface\\Icons\\ClassIcon_"

game.StarswarmClass({ id = "paladin", soon = true, name = L["Paladin"], icon = ICON .. "Paladin", color = { 0.96, 0.55, 0.73 } })
game.StarswarmClass({ id = "hunter", soon = true, name = L["Hunter"], icon = ICON .. "Hunter", color = { 0.67, 0.83, 0.45 } })
game.StarswarmClass({ id = "rogue", soon = true, name = L["Rogue"], icon = ICON .. "Rogue", color = { 1, 0.96, 0.41 } })
game.StarswarmClass({ id = "priest", soon = true, name = L["Priest"], icon = ICON .. "Priest", color = { 1, 1, 1 } })
game.StarswarmClass({ id = "shaman", soon = true, name = L["Shaman"], icon = ICON .. "Shaman", color = { 0, 0.44, 0.87 } })
game.StarswarmClass({ id = "warlock", soon = true, name = L["Warlock"], icon = ICON .. "Warlock", color = { 0.53, 0.53, 0.93 } })
game.StarswarmClass({ id = "druid", soon = true, name = L["Druid"], icon = ICON .. "Druid", color = { 1, 0.49, 0.04 } })
