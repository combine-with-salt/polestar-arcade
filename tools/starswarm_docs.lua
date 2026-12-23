-- Writes the review pages of Starswarm's classes and dungeons from their data, into docs/starswarm/:
--   lua5.1 tools/starswarm_docs.lua           (from the repository's root)
--   lua5.1 tools/starswarm_docs.lua --check   says which pages are out of date, and writes nothing
local game = dofile("tools/starswarm_load.lua")
local E, Spells, Mobs, Bosses = game.Starswarm, game.StarswarmSpells, game.StarswarmMobs, game.StarswarmBosses
local TOP = E.MaxRank("fireball")

local pages, order = {}, {}
local out
local function page(path)
	out = {}
	pages[path], order[#order + 1] = out, path
end
local function say(text, ...) out[#out + 1] = select("#", ...) > 0 and text:format(...) or text end
local function row(cells) say("| " .. table.concat(cells, " | ") .. " |") end
local function heads(cells)
	row(cells)
	local line = {}
	for i = 1, #cells do line[i] = "---" end
	say("|" .. table.concat(line, "|") .. "|")
end
-- At most two decimals, and none that say nothing.
local function num(n) return (("%.2f"):format(n):gsub("%.?0+$", "")) end
local function short(n) return n >= 20 and ("%.0f"):format(n) or num(tonumber(("%.1f"):format(n))) end
local function percent(share) return ("%.0f%%"):format(share * 100) end
local function sorted(list)
	local ids = {}
	for id in pairs(list) do ids[#ids + 1] = id end
	table.sort(ids)
	return ids
end
-- The file an entry is in, by the way it is written there.
local function fileOf(pattern)
	for _, file in ipairs(select(2, dofile("tools/starswarm_load.lua"))) do
		local handle = io.open(file)
		local text = handle:read("*a")
		handle:close()
		if text:find(pattern) then return file end
	end
	error("no file has " .. pattern)
end
local function made(file)
	say("Made from [`%s`](../../../%s). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.\n", file, file)
end

local STATS = {
	damage = "Damage a hit", tick = "Damage a tick (2 a second)", every = "Seconds between casts", shots = "Shots", blades = "Blades",
	targets = "Enemies at once", burst = "Burst radius", reach = "Reach", radius = "Radius", width = "Its own radius", finish = "Kills below this % of health",
	slowed = "Slows by (%)", lasts = "Lasts (s)", for_frozen = "Freezes for (s)", for_slowed = "Slows for (s)", for_bleeding = "Bleeds for (s)", for_burning = "Burns for (s)",
	beat = "Seconds between its shots", fuse = "Goes off after (s)", for_wet = "Wet for (s)", stream = "Heals a second, near it", wolf = "With none close (+%)",
	pull = "Gem reach", speed = "Speed (+%)", rage = "More in a crowd, up to (+%)", blink = "Safe after a hit (+s)", health = "Full health", leech = "Health a kill",
	shield = "Shield", back = "Back after (s)",
}
local AIM = { nearest = "the nearest enemy", toughest = "the toughest enemy", weakest = "the weakest enemy", crowd = "the thickest crowd", move = "the way the player moves" }
local DOES = { reseek = "a kill sends out another shot", echo = "goes off twice", round = "every third is a full circle", again = "strikes again at once after a kill", rupture = "who dies of it bursts" }
local REACTS = { explode = "explodes and hurts all around", double = "takes double damage", heal = "heals the player", freeze = "can't move for a moment", spread = "spreads it to all around" }
local STATE = E.STATES

local function stat(classId, id, rank, key)
	for _, s in ipairs(E.Stats(classId, id, rank)) do if s[1] == key then return s[2] end end
end

-- Damage a second to one enemy that takes all of it, without reactions and rank 5's extras.
local function dps(classId, id, rank)
	local spell = Spells[id]
	local hit, every = stat(classId, id, rank, "damage") or stat(classId, id, rank, "tick"), stat(classId, id, rank, "every")
	local times = 1
	if spell.shape == "shot" then
		-- Shots that go straight spread out: one hits.
		times = spell.extra == "follow" and stat(classId, id, rank, "shots") or 1
	elseif spell.shape == "totem" then
		times = spell.beat and stat(classId, id, rank, "lasts") / spell.beat or 1
	elseif spell.shape == "zone" or spell.shape == "mark" then
		times = math.min(stat(classId, id, rank, "lasts"), every) * 2
	elseif spell.shape == "orbit" then
		times = stat(classId, id, rank, "lasts") * E.CutsASecond(stat(classId, id, rank, "blades"))
	end
	return hit * times / every
end

local function rankTable(classId, id, more)
	local most, cells = E.MaxRank(id), { "Rank" }
	for rank = 1, most do cells[#cells + 1] = rank end
	heads(cells)
	for i, s in ipairs(E.Stats(classId, id, 1)) do
		cells = { STATS[s[1]] or error("no word for " .. s[1]) }
		for rank = 1, most do cells[#cells + 1] = num(E.Stats(classId, id, rank)[i][2]) end
		row(cells)
	end
	if more then more(most) end
	say("")
end

local function dungeonLink(id, from) return ("[%s](%s%s.md)"):format(E.DUNGEONS[id].name, from, id) end

local function spellSection(class, id)
	local spell = Spells[id]
	say("### %s\n", spell.name)
	local copy = game.StarswarmFrom[spell]
	say("`%s`%s. %s. %s %s\n", id, copy and (", a copy of `%s`"):format(copy) or "", spell.note, spell.aim == "self" and "Hits all around the player." or "Aims at " .. AIM[spell.aim] .. ".",
		spell.unlock and "Taught by the boss of " .. dungeonLink(spell.unlock, "../dungeons/") .. "." or "There from the start.")
	rankTable(class.id, id, function(most)
		local cells = { "Damage a second to one enemy" }
		for rank = 1, most do cells[#cells + 1] = short(dps(class.id, id, rank)) end
		row(cells)
	end)
	local m, parts = spell.mastery, {}
	if m.size then parts[#parts + 1] = "size x" .. num(m.size) end
	if m.lasts then parts[#parts + 1] = "lasts x" .. num(m.lasts) end
	if m.count then parts[#parts + 1] = "+" .. m.count .. " at once" end
	if m.does then parts[#parts + 1] = DOES[m.does] end
	if m.brings then
		parts[#parts + 1] = "leaves enemies " .. m.brings .. (m.slow and " by " .. percent(m.slow) or "") .. (m.chance and " (" .. percent(m.chance) .. " of hits)" or "")
	end
	for _, state in ipairs(STATE) do
		if m.with and m.with[state] then parts[#parts + 1] = "a " .. state .. " enemy " .. (m.with[state] == "spread" and "passes it on to all around" or REACTS[m.with[state]]) end
	end
	say("**Rank %d, %s:** %s.\n\nIn the data: %s.\n", TOP, m.name, m.note, table.concat(parts, "; "))
end

local function synergies(class)
	say("## Synergies\n")
	say("A spell or option leaves a state on enemies, and spells at rank %d react to it. Every state has more than one source, so no pick is required.\n", TOP)
	heads({ "State", "Left by", "Rank " .. TOP .. " spells that react" })
	for _, state in ipairs(STATE) do
		local by, react = {}, {}
		for _, id in ipairs(class.spells) do
			local spell = Spells[id]
			if spell.brings == state then by[#by + 1] = spell.name
			elseif spell.mastery.brings == state then by[#by + 1] = spell.name .. " (rank " .. TOP .. ")" end
			local with = spell.mastery.with and spell.mastery.with[state]
			if with then react[#react + 1] = spell.name .. ": " .. REACTS[with] end
			for _, reaction in pairs(spell.mastery.with or {}) do
				if reaction == "freeze" and state == "frozen" and spell.brings ~= state then by[#by + 1] = spell.name .. " (rank " .. TOP .. ")" end
			end
		end
		if state == "wet" and class.armor.kind == "totem" then by[#by + 1] = class.armor.name end
		if state == "slowed" and class.armor.slow then by[#by + 1] = class.armor.name end
		if by[1] or react[1] then
			row({ state:sub(1, 1):upper() .. state:sub(2), table.concat(by, ", "), react[1] and table.concat(react, "<br>") or "" })
		end
	end
end

local coming = {}
for _, class in ipairs(game.StarswarmClasses) do
	if class.soon then
		coming[#coming + 1] = class.name
	else
		page("classes/" .. class.id .. ".md")
		say("# %s\n", class.name)
		made(fileOf('id = "' .. class.id .. '"'))
		say("%s %d health. At most %d spells at once, each to rank %d.\n", class.feel, class.health, E.MAX_SPELLS, TOP)
		say("## At a glance\n")
		heads({ "Spell", "Learned", "Damage a second, rank 1", "Rank " .. TOP, "Rank " .. TOP .. " becomes" })
		for _, id in ipairs(class.spells) do
			local spell = Spells[id]
			row({ ("[%s](#%s)"):format(spell.name, spell.name:lower():gsub(" ", "-")), spell.unlock and E.DUNGEONS[spell.unlock].name or "Start", short(dps(class.id, id, 1)),
				short(dps(class.id, id, TOP)), ("**%s**: %s"):format(spell.mastery.name, spell.mastery.note) })
		end
		say("\nThe damage is to one enemy that takes all of it, before reactions. A spell that hits many is meant to show less.\n")
		say("## Spells\n")
		for _, id in ipairs(class.spells) do spellSection(class, id) end
		say("## Always there\n")
		for _, id in ipairs({ "armor", "swift" }) do
			say("### %s (%s)\n", class[id].name, id == "armor" and "health" or "speed")
			say("%s.\n", class[id].note)
			rankTable(class.id, id)
		end
		synergies(class)
	end
end

---------------------------------------------------------------------------
-- Dungeons
---------------------------------------------------------------------------

local function mobRow(id, extra)
	local mob = Mobs[id]
	local shoot, copy = mob.shoot, game.StarswarmFrom[mob]
	local cells = { mob.name, "`" .. id .. "`" .. (copy and ", from `" .. copy .. "`" or ""), "`" .. mob.look .. "`, " .. mob.size, num(mob.health) }
	if extra then cells[#cells + 1] = extra end
	for _, value in ipairs({ mob.speed, mob.damage, mob.xp }) do cells[#cells + 1] = num(value) end
	cells[#cells + 1] = shoot and ("%d damage every %s s, from %d away, after a %s s warning"):format(shoot.damage, num(shoot.every), shoot.range, num(shoot.aim)) or ""
	row(cells)
end

local function bossSection(id)
	local boss = Bosses[id]
	local copy = game.StarswarmFrom[boss]
	say("`%s`%s, sprite `%s` at %d.\n", id, copy and (", from `%s`"):format(copy) or "", boss.look, boss.size)
	heads({ "Health", "Speed", "Touch damage", "Seconds between moves" })
	row({ boss.health, boss.speed, boss.damage, num(boss.chase) })
	say("\nIts moves, in this order:\n")
	heads({ "Move", "Warning (s)", "What it does" })
	for _, move in ipairs(boss.moves) do
		row({ move.kind, num(move.aim), move.kind == "swoop" and ("Flies in a line to the wall at speed %d"):format(move.speed)
			or move.kind == "slam" and ("%d damage within %d"):format(move.damage, move.size)
			or ("Brings %d x %s"):format(move.count, Mobs[move.mob].name) })
	end
	say("")
end

for _, d in ipairs(game.StarswarmDungeons) do
	page("dungeons/" .. d.id .. ".md")
	say("# %s\n", d.name)
	made(fileOf('id = "' .. d.id .. '"'))
	say("Dungeon level %d. %s\n", d.level, d.endless and "One floor that never ends, and no boss." or ("%d floors, then the %s."):format(#d.floors, Bosses[d.boss].name))
	if d.boss then
		say("## What it teaches\n")
		for _, class in ipairs(game.StarswarmClasses) do
			for _, id in ipairs(class.spells or {}) do
				if Spells[id].unlock == d.id then say("- %s: [%s](../classes/%s.md#%s)", class.name, Spells[id].name, class.id, Spells[id].name:lower():gsub(" ", "-")) end
			end
		end
		say("")
	end
	say("## Floors\n")
	heads({ "Floor", "Seconds", "Mob health", "Seconds between mobs", "Mobs (share once all have come)" })
	local used, first = {}, {}
	for n, floor in ipairs(d.floors) do
		local all, mobs = 0, {}
		for _, m in ipairs(floor.mobs) do all = all + m.weight end
		for i, m in ipairs(floor.mobs) do
			local share = m.weight / all * 100
			mobs[i] = ("%s %s%%%s"):format(Mobs[m.mob].name, share < 10 and num(tonumber(("%.1f"):format(share))) or ("%.0f"):format(share), m.after and (" (from %d s)"):format(m.after) or "")
			if not used[m.mob] then used[m.mob], first[#first + 1] = { floor.tough[1], floor.tough[2] }, m.mob end
			used[m.mob][2] = floor.tough[2]
		end
		row({ n, floor.seconds, ("x%s to x%s"):format(num(floor.tough[1]), num(floor.tough[2])), ("%s to %s"):format(num(floor.every[1]), num(floor.every[2])), table.concat(mobs, ", ") })
	end
	say("\n## Mobs\n")
	heads({ "Mob", "Id", "Sprite, size", "Health", "In this dungeon", "Speed", "Touch damage", "XP", "Shoots" })
	for _, id in ipairs(first) do mobRow(id, ("%.0f to %.0f"):format(Mobs[id].health * used[id][1], Mobs[id].health * used[id][2])) end
	say("\nThe player moves at 150.")
	if d.boss then
		say("\n## Boss: %s\n", Bosses[d.boss].name)
		bossSection(d.boss)
	end
end

page("dungeons/all-mobs.md")
say("# Every mob and boss\n")
say("Any dungeon can use these as they are, or copy one with `from` and change what differs.\n")
heads({ "Mob", "Id", "Sprite, size", "Health", "Speed", "Touch damage", "XP", "Shoots" })
for _, id in ipairs(sorted(Mobs)) do mobRow(id) end
say("")
heads({ "Boss", "Id", "Sprite, size", "Health", "Speed", "Touch damage", "Moves" })
for _, id in ipairs(sorted(Bosses)) do
	local boss, moves = Bosses[id], {}
	for i, move in ipairs(boss.moves) do moves[i] = move.kind end
	row({ boss.name, "`" .. id .. "`", "`" .. boss.look .. "`, " .. boss.size, boss.health, boss.speed, boss.damage, table.concat(moves, ", ") })
end

local check, stale = (...) == "--check", {}
for _, path in ipairs(order) do
	local text, file = table.concat(pages[path], "\n"):gsub("\n+$", "") .. "\n", "docs/starswarm/" .. path
	local handle = io.open(file, "rb")
	local before = handle and handle:read("*a")
	if handle then handle:close() end
	if before ~= text then
		stale[#stale + 1] = file
		if not check then
			handle = assert(io.open(file, "wb"))
			handle:write(text)
			handle:close()
		end
	end
end
if check and stale[1] then
	print("Out of date: " .. table.concat(stale, ", ") .. "\nRun: lua5.1 tools/starswarm_docs.lua")
	os.exit(1)
end
print(stale[1] and "Written: " .. table.concat(stale, ", ") or "All pages are up to date.")
