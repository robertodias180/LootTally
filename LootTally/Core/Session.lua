local _, ns = ...

-- A session holds what the window shows: the items being rolled on now (the batch) and what everyone got in this run.
-- The real one is fed by Rolls.lua, the one of the test mode by TestMode.lua.
local Session = {}
Session.__index = Session
ns.Session = Session

-- A roll is never longer than this. An item still open after it has lost its result (e.g. you left the group).
local STALE = 330
local KEEP = 20 -- seconds an item stays among the rolls once its result is known

-- The order of the players below an item: those still in the race first.
local RANK = { need = 1, greed = 2, waiting = 3, pass = 4 }

--- A run: { zone, instanceID = nil in the open world, startedAt, lastAt = when something was last won,
--- players = { [name] = { class, items = { link, ... } } } = who won something, members = { [name] = class or false }
--- = who was there, recorded = { [key] = true } }
function ns.NewRun(zone)
	return { zone = zone, startedAt = time(), players = {}, members = {}, recorded = {} }
end

-- history: the runs before this one (see History.lua); roster: the group, if it isn't the real one
function ns.NewSession(run, history, roster)
	return setmetatable({ run = run, history = history, roster = roster, batch = {}, byKey = {} }, Session)
end

--- The window listens here: listener(event, drop) with "new", "update", "done" or "hidden".
function Session:Listen(listener)
	self.listener = listener
end

function Session:Tell(event, drop)
	if self.listener then
		self.listener(event, drop)
	end
end

--- The first item still being rolled on; hidden ones only count with hiddenToo.
function Session:Unfinished(hiddenToo)
	for _, drop in ipairs(self.batch) do
		if not drop.done and (hiddenToo or not drop.hidden) then
			return drop
		end
	end
end

--- The items that are shown among the rolls.
function Session:Shown()
	local list = {}
	for _, drop in ipairs(self.batch) do
		if not drop.hidden then
			table.insert(list, drop)
		end
	end
	return list
end

--- Takes an item away from the rolls. It is still followed: whoever wins it gets it in the group's loot.
function Session:Hide(drop)
	if not drop.hidden then
		drop.hidden = true
		self:Tell("hidden", drop)
	end
end

function Session:DropStale()
	for i = #self.batch, 1, -1 do
		local drop = self.batch[i]
		if not drop.done and GetTime() - drop.seenAt > STALE then
			self:Remove(drop)
		end
	end
end

--- Shows an item that is being rolled on, or brings it up to date.
-- info: link, players = { { name, class, kind, roll, isWinner }, ... }, done, TimeLeft = function() -> 0..1 or nil,
-- quiet = no sound for a valuable item
function Session:Put(key, info)
	local drop = self.byKey[key]
	local isNew = not drop
	if isNew then
		self:DropStale()
		if not self:Unfinished(true) then
			self.batch, self.byKey = {}, {}
		end
		drop = { key = key, seenAt = GetTime() }
		self.byKey[key] = drop
		table.insert(self.batch, drop)
	end
	if drop.done then
		return drop
	end
	drop.link, drop.players, drop.TimeLeft = info.link, info.players, info.TimeLeft
	drop.done, drop.winner = info.done, nil
	for i, player in ipairs(drop.players) do
		player.order = i
		if info.done and player.isWinner then
			drop.winner = player
		end
	end
	table.sort(drop.players, function(a, b)
		if a == drop.winner or b == drop.winner then
			return a == drop.winner and b ~= drop.winner
		elseif a.kind ~= b.kind then
			return RANK[a.kind] < RANK[b.kind]
		elseif (a.roll or 0) ~= (b.roll or 0) then
			return (a.roll or 0) > (b.roll or 0)
		end
		return a.order < b.order
	end)
	if drop.done then
		for _, player in ipairs(drop.players) do
			self.run.members[player.name] = player.class or false
		end
		C_Timer.After(KEEP, function() self:Hide(drop) end)
	end
	if drop.winner then
		self:Record(drop.winner, drop.link)
	end
	if isNew then
		self:Tell("new", drop)
		if not info.done and not info.quiet then
			ns.Alert.Check(drop.link)
		end
	end
	self:Tell(drop.done and "done" or "update", drop)
	return drop
end

--- An item known under one key goes on under another (see Rolls.lua).
function Session:Rename(drop, key)
	self.byKey[drop.key] = nil
	drop.key = key
	self.byKey[key] = drop
end

--- Forgets an item whose result will never come.
function Session:Remove(drop)
	self.byKey[drop.key] = nil
	for i, other in ipairs(self.batch) do
		if other == drop then
			table.remove(self.batch, i)
			break
		end
	end
	self:Tell("update", drop)
end

function Session:Record(player, link)
	local entry = self.run.players[player.name]
	if not entry then
		entry = { items = {} }
		self.run.players[player.name] = entry
	end
	entry.class = player.class or entry.class
	table.insert(entry.items, link)
	self.run.lastAt = time()
end

--- How many chose what on an item.
function Session.Counts(drop)
	local counts = { need = 0, greed = 0, pass = 0, waiting = 0 }
	for _, player in ipairs(drop.players) do
		counts[player.kind] = counts[player.kind] + 1
	end
	return counts
end

-- The name as the loot history has it: "First Surname". UnitName gives the two parts, or only the first.
local function FullName(unit)
	local name, surname = UnitName(unit)
	name, surname = ns.Plain(name), ns.Plain(surname)
	if name and surname and surname ~= "" then
		return name .. " " .. surname
	end
	return name
end

-- Also when the parts are joined by a hyphen or a non-breaking space
local function FirstName(name)
	return (name:gsub("\194\160", " ")):match("^[^ %-]+")
end

-- Who in a run a name stands for: the same name, or else the only one with that first name and class.
local function FindIn(run, name, class)
	if run.players[name] or run.members and run.members[name] ~= nil then
		return name
	end
	local first, found = FirstName(name), nil
	local function Look(other, otherClass)
		if other ~= found and FirstName(other) == first and (not class or not otherClass or class == otherClass) then
			found = found == nil and other -- false: more than one
		end
	end
	for other, entry in pairs(run.players) do
		Look(other, entry.class)
	end
	for other, otherClass in pairs(run.members or {}) do
		if not run.players[other] then
			Look(other, otherClass)
		end
	end
	return found or nil
end

--- The player's own name: as the loot history last had it, or as the game has it now. With a run: the name there, or
--- nil if the player isn't in it.
function ns.Me(run)
	local name = ns.charDB.me or FullName("player")
	if run and name then
		local _, class = UnitClass("player")
		return FindIn(run, name, ns.Plain(class))
	end
	return name
end

-- Everyone in the group now: { { name, class }, ... }
local function Group()
	local units = { "player" }
	if IsInRaid() then
		units = {}
		for i = 1, GetNumGroupMembers() do
			units[i] = "raid" .. i
		end
	elseif IsInGroup() then
		for i = 1, GetNumSubgroupMembers() do
			table.insert(units, "party" .. i)
		end
	end
	local group = {}
	for _, unit in ipairs(units) do
		local name = unit == "player" and ns.Me() or FullName(unit)
		if name and name ~= UNKNOWNOBJECT then
			local _, class = UnitClass(unit)
			table.insert(group, { name = name, class = ns.Plain(class) })
		end
	end
	return group
end
ns.Group = Group

--- What everyone got, most valuable first: { { name, class, items, value }, ... }, total value, number of items.
-- Lists the whole roster, and who won something but isn't in it any more.
function ns.Standings(run, roster)
	local list, seen = {}, {}
	local total, count = 0, 0
	local function Add(name, class)
		if seen[name] then
			return
		end
		seen[name] = true
		local entry = run.players[name]
		local row = { name = name, class = class or entry and entry.class, items = entry and entry.items or {}, value = 0 }
		for _, link in ipairs(row.items) do
			row.value = row.value + ns.Items.Value(link)
		end
		total, count = total + row.value, count + #row.items
		table.insert(list, row)
	end
	for _, member in ipairs(roster) do
		local name = member.name
		if not name:find(" ", 1, true) then -- the surname may be missing
			name = FindIn(run, name, member.class) or name
		end
		Add(name, member.class)
	end
	for name in pairs(run.players) do
		Add(name)
	end
	table.sort(list, function(a, b)
		if a.value ~= b.value then
			return a.value > b.value
		elseif #a.items ~= #b.items then
			return #a.items > #b.items
		end
		return a.name < b.name
	end)
	return list, total, count
end

--- The same for the run going on, with the group as it is now.
function Session:Standings()
	return ns.Standings(self.run, self.roster or Group())
end
