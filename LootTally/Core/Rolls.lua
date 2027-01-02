local _, ns = ...

-- Reads the game's loot history (C_LootHistory: every group roll, who chose what, the numbers, the winner) into the
-- real session, and decides when a new run begins.
local Rolls = {}
ns.Rolls = Rolls

local AWAY = 30 * 60 -- back in the same dungeon after this many seconds, or so long without loot outside: a new run
local LOGIN_WAIT = 3 -- the history is ready only a moment after login or /reload

local session
local done = {} -- [key] = true: results already dealt with
local ready = false

local STATE = Enum.EncounterLootDropRollState
local KIND = {
	[STATE.NeedMainSpec] = "need",
	[STATE.NeedOffSpec] = "need",
	[STATE.Transmog] = "greed",
	[STATE.Greed] = "greed",
	[STATE.NoRoll] = "waiting",
	[STATE.Pass] = "pass",
}

---------------------------------------------------------------------------
-- Runs
---------------------------------------------------------------------------
local function StartRun(zone, instanceID)
	local run = ns.NewRun(zone)
	run.instanceID = instanceID
	ns.charDB.run = run
	session.run = run
	session:Tell("update")
end

-- The run is over: it goes into the history, and the next one begins.
local function NextRun(zone, instanceID)
	ns.History.Add(session.run)
	StartRun(zone, instanceID)
end

--- Empties the list of what everyone got, for good: a fresh run at the same place. Items still being rolled on go on
--- and count for it.
function Rolls.Reset()
	local old = session.run
	StartRun(old.instanceID and old.zone or nil, old.instanceID) -- outside dungeons the next loot says where it is
	session.run.inside = old.inside
	for _, drop in ipairs(session.batch) do
		if drop.done then
			session:Hide(drop)
		end
	end
end

--- Ends the run: it goes into the history, and the list of what everyone got starts from nothing.
function Rolls.End()
	local run = session.run
	Rolls.Reset()
	ns.History.Add(run)
	session:Tell("update")
end

-- A new run begins in another dungeon, after a reset, with another group, or after a long time away.
local function CheckRun()
	local run = session.run
	local zone, kind, _, _, _, _, _, instanceID = GetInstanceInfo()
	if kind ~= "party" and kind ~= "raid" then
		if run.inside then
			run.inside, run.leftAt = false, time()
		end
		return
	end
	local away = not run.inside and run.leftAt and time() - run.leftAt > AWAY
	if run.instanceID ~= instanceID or run.over or away then
		NextRun(zone, instanceID)
	end
	session.run.inside = true
end

-- A roll outside dungeons: the run is then the open world.
local function CheckWorldRun()
	local run = session.run
	local away = run.lastAt and time() - run.lastAt > AWAY
	if not run.inside and (run.instanceID or run.over or away or not run.zone) then
		NextRun(GetRealZoneText())
	end
end

-- Loot from several places outside dungeons: the run has all their names.
local function AddPlace()
	local run, zone = session.run, GetRealZoneText()
	if not run.instanceID and zone and not (run.zone or ""):find(zone, 1, true) then
		run.zone = run.zone and run.zone .. ", " .. zone or zone
	end
end

---------------------------------------------------------------------------
-- The loot history
---------------------------------------------------------------------------
-- The history sometimes holds a huge junk number before the real roll.
local function RealRoll(roll)
	roll = ns.Plain(roll)
	return roll and roll >= 1 and roll <= 100 and roll or nil
end

local function Players(drop)
	local players = {}
	for _, info in ipairs(drop.rollInfos) do
		local name = ns.Plain(info.playerName)
		if name then
			name = Ambiguate(name, "none")
			if info.isSelf then
				ns.charDB.me = name
			end
			local kind = KIND[info.state] or "waiting"
			if kind == "waiting" and (drop.winner or drop.allPassed) then
				kind = "pass" -- never chose
			end
			table.insert(players, {
				name = name,
				class = ns.Plain(info.playerClass),
				kind = kind,
				roll = RealRoll(info.roll),
				isWinner = info.isWinner,
			})
		end
	end
	return players
end

-- START_LOOT_ROLL can come before the history knows the item. It is shown at once under its roll's own key, and goes
-- on under the history's key as soon as that reports the same item.
local function Adopt(key, link)
	for _, drop in ipairs(session.batch) do
		if drop.rollID and ns.Items.ID(drop.link) == ns.Items.ID(link) then
			drop.rollID = nil
			session:Rename(drop, key)
			return
		end
	end
end

local function Put(encounterID, drop, atLogin)
	local key = encounterID .. ":" .. drop.lootListKey
	local link = ns.Plain(drop.itemHyperlink)
	local finished = (drop.winner or drop.allPassed) and true or false
	if not link or not ns.Items.ID(link) then
		return
	end
	if finished and (done[key] or session.run.recorded[key]) then
		done[key] = true
		return
	end
	local pending = ns.charDB.pending
	if finished and atLogin and not pending[key] then
		done[key] = true -- from before this run was followed
		return
	end
	local known = session.byKey[key]
	if not finished then
		pending[key] = true
		if done[key] or known and known.done then -- the game uses the key again for a new item
			done[key], session.run.recorded[key], session.byKey[key] = nil, nil, nil
			known = nil
		end
	end
	if not known then
		CheckWorldRun()
		Adopt(key, link)
	end
	session:Put(key, {
		link = link,
		players = Players(drop),
		done = finished,
		quiet = atLogin, -- heard before the /reload
		TimeLeft = function()
			if not drop.duration or drop.duration <= 0 then
				return nil
			end
			return 1 - (C_LootHistory.GetLootHistoryTime() - drop.startTime) / drop.duration
		end,
	})
	if finished then
		done[key], pending[key] = true, nil
		session.run.recorded[key] = true
		AddPlace()
	end
end

local function ReadEncounter(encounterID, atLogin)
	for _, drop in ipairs(C_LootHistory.GetSortedDropsForEncounter(encounterID) or {}) do
		Put(encounterID, drop, atLogin)
	end
end

local function ReadAll()
	for _, encounter in ipairs(C_LootHistory.GetAllEncounterInfos()) do
		ReadEncounter(encounter.encounterID, true)
	end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.On("PLAYER_LOGIN", function()
	ns.charDB.pending = ns.charDB.pending or {}
	ns.charDB.run = ns.charDB.run or ns.NewRun()
	ns.charDB.history = ns.charDB.history or {}
	local run = ns.charDB.run -- from before 0.5.0
	run.startedAt, run.members = run.startedAt or time(), run.members or {}
	session = ns.NewSession(run, ns.charDB.history)
	Rolls.session = session
	C_Timer.After(LOGIN_WAIT, function()
		ready = true
		ReadAll()
		ns.charDB.pending = {}
		for _, drop in ipairs(session.batch) do
			ns.charDB.pending[drop.key] = not drop.done or nil
		end
	end)
end)

ns.On("PLAYER_ENTERING_WORLD", CheckRun)
ns.On("ZONE_CHANGED_NEW_AREA", CheckRun)

-- Logged out inside: counts as time away.
ns.On("PLAYER_LOGOUT", function()
	local run = session.run
	if run.inside then
		run.inside, run.leftAt = false, time()
	end
end)

ns.On("GROUP_LEFT", function()
	session.run.over = true
end)

-- "The Deadmines has been reset.", in the game's language
local resetText = INSTANCE_RESET_SUCCESS or "%s has been reset."
local resetPattern = "^" .. resetText:gsub("%p", "%%%0"):gsub("%%%%s", ".+") .. "$"
ns.On("CHAT_MSG_SYSTEM", function(text)
	text = ns.Plain(text)
	if text and text:match(resetPattern) then
		session.run.over = true
	end
end)

ns.On("LOOT_HISTORY_UPDATE_DROP", function(encounterID, lootListKey)
	local drop = ready and C_LootHistory.GetSortedInfoForDrop(encounterID, lootListKey)
	if drop then
		Put(encounterID, drop)
	end
end)

ns.On("LOOT_HISTORY_UPDATE_ENCOUNTER", function(encounterID)
	if ready then
		ReadEncounter(encounterID)
	end
end)

-- The game forgot its history: results of open rolls will not come any more.
ns.On("LOOT_HISTORY_CLEAR_HISTORY", function()
	done = {}
	if not session then
		return
	end
	ns.charDB.pending = {}
	for i = #session.batch, 1, -1 do
		if not session.batch[i].done then
			session:Remove(session.batch[i])
		end
	end
end)

ns.On("START_LOOT_ROLL", function(rollID, rollTime)
	local link = ready and ns.Plain(GetLootRollItemLink(rollID))
	if not link then
		return
	end
	-- the history was faster
	for _, drop in ipairs(session.batch) do
		if not drop.done and not drop.rollID and not drop.joined and ns.Items.ID(drop.link) == ns.Items.ID(link) then
			drop.joined = true
			return
		end
	end
	CheckWorldRun()
	local players = ns.Group()
	for _, player in ipairs(players) do
		player.kind = "waiting"
	end
	local startedAt = GetTime()
	local drop = session:Put("roll:" .. rollID, {
		link = link,
		players = players,
		TimeLeft = function()
			return 1 - (GetTime() - startedAt) * 1000 / rollTime
		end,
	})
	drop.rollID, drop.joined = rollID, true
end)

-- Your own roll is over. When the history still doesn't know the item, it never will.
ns.On("CANCEL_LOOT_ROLL", function(rollID)
	C_Timer.After(10, function()
		for _, drop in ipairs(session.batch) do
			if drop.rollID == rollID then
				session:Remove(drop)
				return
			end
		end
	end)
end)
