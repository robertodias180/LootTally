local _, ns = ...

-- The test mode: a made-up group rolls on a few real items, so the window can be seen, tried and placed without a
-- dungeon. It has a session of its own; the real run's loot is never touched.
local Test = {}
ns.Test = Test

local GROUP = {
	{ name = "Brakk", class = "WARRIOR" },
	{ name = "Seluna", class = "PRIEST" },
	{ name = "Thorgrim", class = "PALADIN" },
	{ name = "Monra", class = "MAGE" },
	{ name = "Rax", class = "ROGUE" },
}

local function Link(id, color, name)
	return ("|cff%s|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(color, id, name)
end

local EPIC, RARE, UNCOMMON = "a335ee", "0070dd", "1eff00"

-- What dropped earlier in this run: winner, item
local EARLIER = {
	{ 4, Link(18103, RARE, "Band of Rumination") },
	{ 1, Link(11684, EPIC, "Ironfoe") },
	{ 1, Link(11726, EPIC, "Savage Gladiator Chain") },
	{ 2, Link(8245, UNCOMMON, "Imperial Red Tunic") },
}

-- What is rolled on now, and what each of the group chooses
local DROPS = {
	{ Link(12640, EPIC, "Lionheart Helm"), { "need", "pass", "need", "pass", "pass" } },
	{ Link(13340, RARE, "Cape of the Black Baron"), { "need", "pass", "greed", "pass", "need" } },
	{ Link(12590, EPIC, "Felstriker"), { "greed", "pass", "greed", "greed", "need" } },
	{ Link(8248, UNCOMMON, "Imperial Red Bracers"), { "greed", "greed", "pass", "greed", "greed" } },
}

-- Runs before this one: place, instance, days ago, and winner, item as above
local BEFORE = {
	{ "Blackrock Depths", 230, 1, { { 1, EARLIER[2][2] }, { 3, EARLIER[1][2] }, { 2, EARLIER[4][2] } } },
	{ "Winterspring", nil, 3, { { 5, EARLIER[4][2] } } },
	{ "Molten Core", 409, 6, { { 4, EARLIER[3][2] }, { 1, EARLIER[1][2] } } },
}

local DURATION = 16 -- seconds until the last choice
local round = 0 -- each start gets a number, so timers of an older one know they are too late

local function Play(session, index, startedAt, quiet)
	local link, choices = DROPS[index][1], DROPS[index][2]
	local players = {}
	for i, member in ipairs(GROUP) do
		players[i] = { name = member.name, class = member.class, kind = "waiting" }
	end

	local function Put(done)
		local copy = {}
		for i, player in ipairs(players) do
			copy[i] = CopyTable(player)
		end
		session:Put("test:" .. index, {
			link = link,
			players = copy,
			done = done,
			quiet = quiet,
			TimeLeft = function()
				return 1 - (GetTime() - startedAt) / (DURATION * 1.5)
			end,
		})
	end

	local function Finish()
		-- as in the game: once someone chose Need, Greed isn't rolled at all
		local kind = "greed"
		for _, choice in ipairs(choices) do
			kind = choice == "need" and "need" or kind
		end
		local best
		for _, player in ipairs(players) do
			if player.kind == kind then
				player.roll = math.random(1, 100)
				if not best or player.roll > best.roll then
					best = player
				end
			end
		end
		best.isWinner = true
		Put(true)
	end

	Put(false)
	local mine = round
	local order = {}
	for i = 1, #GROUP do
		table.insert(order, math.random(1, i), i)
	end
	for step, who in ipairs(order) do
		C_Timer.After((step + math.random()) * DURATION / (#GROUP + 1) * (0.5 + index / 8), function()
			if mine ~= round then
				return
			end
			players[who].kind = choices[who]
			if step == #GROUP then
				Finish()
			else
				Put(false)
			end
		end)
	end
end

local function NewTestSession(zone, instanceID, daysAgo, drops, history)
	local run = ns.NewRun(zone)
	run.instanceID, run.startedAt = instanceID, time() - daysAgo * 24 * 60 * 60
	for _, member in ipairs(GROUP) do
		run.members[member.name] = member.class
	end
	local session = ns.NewSession(run, history, GROUP)
	for _, drop in ipairs(drops) do
		session:Record(GROUP[drop[1]], drop[2])
	end
	session.me = GROUP[1].name
	return session
end

--- quiet: without the sound for valuable items.
function Test:Start(quiet)
	round = round + 1
	local history = {}
	for i, before in ipairs(BEFORE) do
		history[i] = NewTestSession(before[1], before[2], before[3], before[4]).run
	end
	local session = NewTestSession("Test Dungeon", 1, 0, EARLIER, history)
	session.run.inside = true
	self.active = true
	ns.Window:Attach(session)
	for index = 1, #DROPS do
		Play(session, index, GetTime(), quiet)
	end
end

function Test:Stop()
	if not self.active then
		return
	end
	round = round + 1
	self.active = false
	ns.Window:Attach(ns.Rolls.session)
	ns.Window:Close()
end

function Test:Toggle()
	if self.active then
		self:Stop()
	else
		self:Start()
	end
end
