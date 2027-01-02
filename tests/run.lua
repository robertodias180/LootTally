-- luajit tests/run.lua [snapshot folder]     from the repository's folder
package.path = "./tests/?.lua;" .. package.path
local wow = require("wow")

local NEED, GREED, WAITING, PASS = 0, 3, 4, 5
local passed, failed = 0, 0

local function eq(actual, expected, what)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(what, tostring(expected), tostring(actual)), 2)
	end
end

local function Link(id, color)
	return ("|cff%s|Hitem:%d::::::::60:::::|h[Item %d]|h|r"):format(color or "0070dd", id, id)
end

local DUNGEON, OTHER = { "The Deadmines", "party", 36 }, { "Stratholme", "party", 329 }

local function Reset()
	wow.items = { [1] = { name = "Helm", quality = 4, icon = "helm", vendor = 500 },
		[2] = { name = "Ring", quality = 3, icon = "ring", vendor = 20000 },
		[3] = { name = "Belt", quality = 2, icon = "belt", vendor = 0 } }
	wow.auction = { [1] = 130000, [2] = 10000 }
	wow.InstallAuctionator()
	wow.history, wow.rollLinks, wow.sounds = {}, {}, {}
	wow.group = { { name = "Me", class = "MAGE" }, { name = "Ann", class = "PRIEST" }, { name = "Bob", class = "ROGUE" } }
	wow.instance = DUNGEON
	LootTallyDB, LootTallyCharDB = nil, nil
end

local function test(name, fn)
	Reset()
	local ok, err = xpcall(fn, debug.traceback)
	if ok then
		passed = passed + 1
		print("  ok    " .. name)
	else
		failed = failed + 1
		print("  FAIL  " .. name .. "\n" .. err)
	end
end

-- Sets a drop in the loot history and says so. rolls: { { name, state, roll, isWinner }, ... }
local function Drop(encounter, key, link, rolls, allPassed)
	local drop = { lootListKey = key, itemHyperlink = link, rollInfos = {}, allPassed = allPassed or false,
		startTime = wow.now, duration = 60 }
	for i, roll in ipairs(rolls) do
		drop.rollInfos[i] = { playerName = roll[1], playerClass = "MAGE", state = roll[2], roll = roll[3],
			isWinner = roll[4] or false }
		if roll[4] then
			drop.winner = drop.rollInfos[i]
		end
	end
	local list = wow.history[encounter] or {}
	wow.history[encounter] = list
	for i, other in ipairs(list) do
		if other.lootListKey == key then
			table.remove(list, i)
			break
		end
	end
	table.insert(list, drop)
	wow.Fire("LOOT_HISTORY_UPDATE_DROP", encounter, key)
end

local function Open(encounter, key, link)
	Drop(encounter, key, link, { { "Me", WAITING }, { "Ann", WAITING }, { "Bob", WAITING } })
end

local function Win(encounter, key, link, winner)
	local rolls = {}
	for i, name in ipairs({ "Me", "Ann", "Bob" }) do
		rolls[i] = { name, name == winner and NEED or PASS, name == winner and 77 or nil, name == winner }
	end
	Drop(encounter, key, link, rolls)
end

local function Got(ns, name)
	local entry = ns.Rolls.session.run.players[name]
	return entry and #entry.items or 0
end

print("values")
test("the higher of vendor and auction price counts", function()
	local ns = wow.Login(".")
	local value, source = ns.Items.Value(Link(1))
	eq(value, 130000, "auction is higher")
	eq(source, "auction", "source")
	value, source = ns.Items.Value(Link(2))
	eq(value, 20000, "vendor is higher")
	eq(source, "vendor", "source")
	eq(ns.Items.Value(Link(3)), 0, "worth nothing")
end)
test("works without Auctionator, and when it raises an error", function()
	local ns = wow.Login(".")
	Auctionator = nil
	eq(ns.Items.Value(Link(1)), 500, "vendor only")
	Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = error, GetAuctionPriceByItemID = error } } }
	eq(ns.Items.Value(Link(1)), 500, "error")
end)
test("money", function()
	local ns = wow.Login(".")
	local function Text(copper)
		return (ns.Items.Money(copper):gsub("|T.-UI%-(%a)%a+Icon.-|t", "%1"))
	end
	eq(Text(0), "0C", "nothing")
	eq(Text(93), "93C", "copper")
	eq(Text(10000), "1G", "round gold")
	eq(Text(6920193), "692G 1S", "no copper next to gold")
	eq(Text(1205), "12S 5C", "silver")
end)
test("name, quality and icon of an item the client hasn't loaded", function()
	local ns = wow.Login(".")
	wow.items[1].loading = true
	local name, quality, icon, vendor = ns.Items.Info(Link(1, "a335ee"))
	eq(name, "Item 1", "name")
	eq(quality, 4, "quality by colour")
	eq(icon, "helm", "icon")
	eq(vendor, nil, "vendor")
	eq(select(2, ns.Items.Info("|cnIQ3:|Hitem:1|h[X]|h|r")), 3, "quality by number")
end)

print("rolls")
test("a roll opens the window, shows choices in order, then the winner, then the group's loot", function()
	local ns = wow.Login(".")
	local frame, session = ns.Window.frame, ns.Rolls.session
	eq(frame:IsShown(), false, "closed at first")
	Open(5, 1, Link(1))
	eq(frame:IsShown(), true, "open")
	Drop(5, 1, Link(1), { { "Ann", PASS }, { "Me", WAITING }, { "Bob", GREED, 90 }, { "Cid", NEED, 12 } })
	local order = {}
	for i, player in ipairs(session.batch[1].players) do
		order[i] = player.name
	end
	eq(table.concat(order, " "), "Cid Bob Me Ann", "order")
	local counts = ns.Session.Counts(session.batch[1])
	eq(counts.need .. counts.greed .. counts.waiting .. counts.pass, "1111", "counts")
	Win(5, 1, Link(1), "Ann")
	eq(session.batch[1].winner.name, "Ann", "winner")
	eq(session:Unfinished(), nil, "nothing open")
	eq(frame.Title:GetText(), "Loot Rolls", "the result stays a moment")
	eq(Got(ns, "Ann"), 1, "Ann's items")
	wow.Wait(5)
	eq(frame.Title:GetText(), "Group Loot", "then the group's loot")
	local standings, total, count = session:Standings()
	eq(standings[1].name, "Ann", "richest first")
	eq(standings[1].value, 130000, "value")
	eq(#standings, 3, "the whole group")
	eq(total, 130000, "total")
	eq(count, 1, "count")
	wow.Wait(30)
	eq(frame:IsShown(), false, "closes by itself")
end)
test("several items: a tab each, goes on to the next one, a click stays", function()
	local ns = wow.Login(".")
	local session = ns.Rolls.session
	Open(5, 1, Link(1))
	Open(5, 2, Link(2))
	Open(5, 3, Link(3))
	eq(#session.batch, 3, "three items")
	local shown, sideTabs = nil, {}
	local refresh = ns.RollsPage.Refresh
	ns.RollsPage.Refresh = function(height, drop)
		shown = drop
		refresh(height, drop)
	end
	for _, child in ipairs(ns.Window.frame.children) do
		if child.drop then
			table.insert(sideTabs, child)
		end
	end
	eq(#sideTabs, 3, "three tabs")
	Win(5, 1, Link(1), "Me")
	eq(shown, session.batch[1], "the result stays a moment")
	wow.Wait(5)
	eq(shown, session.batch[2], "goes on")
	sideTabs[3]:Run("OnClick")
	eq(shown, session.batch[3], "clicked")
	Win(5, 3, Link(3), "Bob")
	wow.Wait(5)
	eq(shown, session.batch[3], "stays where the player clicked")
	Win(5, 2, Link(2), "Bob")
	eq(ns.Window.frame.Title:GetText(), "Loot Rolls", "the last result stays a moment too")
	wow.Wait(5)
	eq(ns.Window.frame.Title:GetText(), "Group Loot", "then the group's loot")
	eq(Got(ns, "Bob"), 2, "Bob's items")
	Open(6, 1, Link(1))
	eq(#session.batch, 1, "the next boss starts a new set of tabs")
end)
test("a tab goes 20 seconds after the result, or with a right-click; the group's loot stays", function()
	local ns = wow.Login(".")
	local session, frame = ns.Rolls.session, ns.Window.frame
	local function Tabs()
		local tabs = {}
		for _, child in ipairs(frame.children) do
			if child.drop and child:IsShown() then
				table.insert(tabs, child)
			end
		end
		return tabs
	end
	Open(5, 1, Link(1))
	Open(5, 2, Link(2))
	Open(5, 3, Link(3))
	Win(5, 1, Link(1), "Me")
	wow.Wait(19)
	eq(#Tabs(), 3, "still there")
	wow.Wait(2)
	eq(#Tabs(), 2, "gone after 20 seconds")
	eq(Tabs()[1].drop, session.byKey["5:2"], "the next one moved up")
	eq(Got(ns, "Me"), 1, "the loot stays")

	Tabs()[2]:Run("OnClick", "LeftButton")
	Tabs()[2]:Run("OnClick", "RightButton")
	wow.Wait(1)
	eq(#Tabs(), 1, "removed during the roll")
	eq(frame.Title:GetText(), "Loot Rolls", "goes to the one that is left")
	Drop(5, 3, Link(3), { { "Me", NEED, 5 }, { "Ann", WAITING }, { "Bob", WAITING } })
	eq(#Tabs(), 1, "news of it don't bring it back")
	Tabs()[1]:Run("OnClick", "RightButton")
	wow.Wait(1)
	eq(#Tabs(), 0, "none left")
	eq(frame.Title:GetText(), "Group Loot", "so the group's loot")

	Open(6, 1, Link(1))
	eq(#Tabs(), 1, "new loot has its tab")
	eq(frame.Title:GetText(), "Loot Rolls", "and is shown")
	Win(5, 3, Link(3), "Bob")
	Win(5, 2, Link(2), "Bob")
	eq(Got(ns, "Bob"), 2, "removed ones still count")
	eq(#Tabs(), 1, "without a tab")
	eq(frame.Title:GetText(), "Loot Rolls", "and without disturbing")
	Win(6, 1, Link(1), "Me")
	wow.Wait(60)
	eq(#Tabs(), 0, "all gone")
	eq(frame:IsShown(), true, "a click on a tab keeps the window open")
end)
test("the same result told twice counts once; a key used again is a new item", function()
	local ns = wow.Login(".")
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Me")
	Win(5, 1, Link(1), "Me")
	wow.Fire("LOOT_HISTORY_UPDATE_ENCOUNTER", 5)
	eq(Got(ns, "Me"), 1, "once")
	Open(5, 1, Link(2))
	Win(5, 1, Link(2), "Me")
	eq(Got(ns, "Me"), 2, "new item")
end)
test("everyone passed", function()
	local ns = wow.Login(".")
	Open(5, 1, Link(1))
	Drop(5, 1, Link(1), { { "Me", PASS }, { "Ann", PASS } }, true)
	eq(ns.Rolls.session.batch[1].done, true, "done")
	eq(ns.Rolls.session.batch[1].winner, nil, "no winner")
	eq(select(3, ns.Rolls.session:Standings()), 0, "no items")
end)
test("junk numbers and secret names are left out", function()
	local ns = wow.Login(".")
	Drop(5, 1, Link(1), { { "Me", NEED, 30329345 }, { wow.SECRET, NEED, 5 } })
	eq(#ns.Rolls.session.batch[1].players, 1, "players")
	eq(ns.Rolls.session.batch[1].players[1].roll, nil, "junk")
end)
test("START_LOOT_ROLL shows the item at once, the history takes it over", function()
	local ns = wow.Login(".")
	local session = ns.Rolls.session
	wow.rollLinks = { [7] = Link(1), [8] = Link(1) }
	wow.Fire("START_LOOT_ROLL", 7, 60000)
	eq(#session.batch[1].players, 3, "the group waits")
	wow.Fire("START_LOOT_ROLL", 8, 60000)
	Open(5, 1, Link(1))
	Open(5, 2, Link(1))
	eq(#session.batch, 2, "two of the same item stay two")
	Win(5, 1, Link(1), "Me")
	Win(5, 2, Link(1), "Ann")
	wow.Fire("CANCEL_LOOT_ROLL", 7)
	wow.Wait(11)
	eq(#session.batch, 2, "kept")
	eq(Got(ns, "Me") + Got(ns, "Ann"), 2, "both")
end)
test("the history can be faster than START_LOOT_ROLL", function()
	local ns = wow.Login(".")
	wow.rollLinks = { [7] = Link(1) }
	Open(5, 1, Link(1))
	wow.Fire("START_LOOT_ROLL", 7, 60000)
	eq(#ns.Rolls.session.batch, 1, "one item")
end)
test("a roll the history never reports goes away", function()
	local ns = wow.Login(".")
	wow.rollLinks = { [7] = Link(1) }
	wow.Fire("START_LOOT_ROLL", 7, 60000)
	wow.Fire("CANCEL_LOOT_ROLL", 7)
	wow.Wait(11)
	eq(#ns.Rolls.session.batch, 0, "gone")
end)

print("runs")
test("/reload keeps the run, and catches what was decided meanwhile", function()
	wow.Login(".")
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Me")
	Open(5, 2, Link(2))
	wow.Fire("PLAYER_LOGOUT")
	wow.history[5][2].winner = wow.history[5][2].rollInfos[2]
	wow.history[5][2].rollInfos[2].isWinner = true
	local ns = wow.Login(".")
	eq(Got(ns, "Me"), 1, "kept, not twice")
	eq(Got(ns, "Ann"), 1, "caught up")
end)
test("old results in the history at login don't count", function()
	wow.history = { [5] = {} }
	Win(5, 1, Link(1), "Me")
	local ns = wow.Login(".")
	wow.Fire("LOOT_HISTORY_UPDATE_DROP", 5, 1)
	eq(Got(ns, "Me"), 0, "old")
end)
test("out and back in is the same run; another dungeon, a reset or a long time away is a new one", function()
	local ns = wow.Login(".")
	local function Travel(instance)
		wow.instance = instance
		wow.Fire("PLAYER_ENTERING_WORLD")
	end
	local outside = { "Westfall", "none" }
	local key = 0
	local function Loot()
		key = key + 1
		Open(5, key, Link(1))
		Win(5, key, Link(1), "Me")
	end
	Loot()
	Travel(outside)
	eq(Got(ns, "Me"), 1, "still shown outside")
	wow.Fire("LOOT_HISTORY_UPDATE_DROP", 5, 1)
	eq(Got(ns, "Me"), 1, "an old result outside changes nothing")
	Travel(DUNGEON)
	eq(Got(ns, "Me"), 1, "same run")
	Travel(OTHER)
	eq(Got(ns, "Me"), 0, "another dungeon")
	eq(ns.Rolls.session.run.zone, "Stratholme", "zone")
	Loot()
	Travel(outside)
	wow.Fire("CHAT_MSG_SYSTEM", "Stratholme has been reset.")
	Travel(OTHER)
	eq(Got(ns, "Me"), 0, "reset")
	Loot()
	Travel(outside)
	wow.Wait(31 * 60)
	Travel(OTHER)
	eq(Got(ns, "Me"), 0, "long away")
	Loot()
	Travel(outside)
	Loot()
	eq(Got(ns, "Me"), 1, "a roll in the open world")
	eq(ns.Rolls.session.run.zone, "Westfall", "zone outside")
end)
test("the history keeps every run with loot: who was there, who got what", function()
	local ns = wow.Login(".")
	local function Travel(instance)
		wow.instance = instance
		wow.Fire("PLAYER_ENTERING_WORLD")
	end
	local function List() return ns.History.List(ns.Rolls.session) end
	local outside = { "Westfall", "none" }
	eq(#List(), 0, "nothing yet")
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Ann")
	eq(#List(), 1, "the run going on is in it")
	Travel(OTHER)
	eq(#List(), 1, "nothing won in the new one")
	Travel(outside)
	Travel(DUNGEON)
	eq(#List(), 1, "runs without loot aren't kept")
	Travel(outside)
	Open(5, 2, Link(2))
	Win(5, 2, Link(2), "Me")
	wow.instance = { "Duskwood", "none" }
	Open(5, 3, Link(2))
	Win(5, 3, Link(2), "Me")
	wow.Wait(31 * 60)
	Open(5, 4, Link(3))
	Win(5, 4, Link(3), "Bob")
	table.remove(wow.group)
	ns = wow.Login(".") -- saved
	local list = List()
	eq(#list, 3, "three runs")
	eq(select(2, ns.History.Title(list[1])), "Duskwood", "after half an hour a new one")
	local title, detail = ns.History.Title(list[2])
	eq(title:match("^%d%d %a+ %d%d%d%d, %d%d:%d%d$") ~= nil, true, "outside: the date")
	eq(detail, "Westfall, Duskwood", "and the places")
	title, detail = ns.History.Title(list[3])
	eq(title, "The Deadmines", "dungeon: its name")
	eq(detail:match("^%d%d %a+ %d%d%d%d") ~= nil, true, "and the date")
	local standings, total = ns.History.Standings(list[3])
	eq(#standings, 3, "the group of then")
	eq(standings[1].name, "Ann", "winner")
	eq(total, 130000, "total")
end)
local function MyLoot(ns)
	local refresh, text = ns.HistoryPage.Refresh, nil
	ns.HistoryPage.Refresh = function(height, runs, ...)
		local money = ns.Items.Money
		local values = {}
		ns.Items.Money = function(copper)
			table.insert(values, copper)
			return money(copper)
		end
		refresh(height, runs, ...)
		ns.Items.Money = money
		text = values
	end
	ns.HistoryWindow:Toggle()
	return text[1]
end
test("names with a surname: nobody is listed twice, and the history knows the player", function()
	local function Group(mySurname, annsSurname)
		wow.group = { { name = "Rob", surname = mySurname, class = "MAGE" },
			{ name = "Ann", surname = annsSurname, class = "MAGE" } }
	end
	-- told in two parts; not at all; as something else, like the realm
	for _, surnames in ipairs({ { "Pal", "Lee" }, {}, { "", "" }, { "Home", "Lee" } }) do
		Reset()
		Group(surnames[1], surnames[2])
		local ns = wow.Login(".")
		Drop(5, 1, Link(1), { { "Rob Pal", NEED, 90, true }, { "Ann Lee", PASS } })
		Drop(5, 2, Link(2), { { "Rob Pal", PASS }, { "Ann Lee", NEED, 4, true } })
		eq(MyLoot(ns), 130000, "the run going on")
		if surnames[1] ~= "Home" then
			eq(#ns.Rolls.session:Standings(), 2, "two players")
		end
		ns.Rolls.End()
		ns = wow.Login(".")
		eq(MyLoot(ns), 130000, "an old run")
	end
end)
test("the history takes nobody else for the player", function()
	wow.group = { { name = "Rob", class = "MAGE" }, { name = "Ann", surname = "Lee", class = "MAGE" } }
	local ns = wow.Login(".")
	Drop(5, 1, Link(1), { { "Ann Lee", NEED, 90, true } })
	eq(MyLoot(ns), 0, "not there")
	local run = ns.Rolls.session.run
	run.players["Rob Roy"] = { class = "ROGUE", items = {} }
	eq(ns.Me(run), nil, "the same first name, another class")
	run.players["Rob Roy"].class = "MAGE"
	eq(ns.Me(run), "Rob Roy", "the same class")
	run.players["Rob\194\160Roy"], run.players["Rob Roy"] = run.players["Rob Roy"], nil
	eq(ns.Me(run), "Rob\194\160Roy", "another kind of space")
	run.members["Rob Pal"] = "MAGE"
	eq(ns.Me(run), nil, "two of them: not known")
	-- the loot history says who the player is
	local drop = { lootListKey = 1, itemHyperlink = Link(2), allPassed = false, startTime = 0, duration = 60,
		rollInfos = { { playerName = "Rob Pal", playerClass = "MAGE", state = WAITING, isSelf = true } } }
	wow.history[6] = { drop }
	wow.Fire("LOOT_HISTORY_UPDATE_DROP", 6, 1)
	eq(ns.Me(run), "Rob Pal", "learned")
	SlashCmdList.LOOTTALLY("names")
	local told = "version 1.2.3, the game calls you Rob / nil, the loot history Rob Pal"
	eq(wow.chat:find(told, 1, true) ~= nil, true, "names")
end)
test("the history's button deletes the run that is shown", function()
	local ns = wow.Login(".")
	local history = ns.HistoryWindow
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Me")
	ns.Rolls.End()
	Open(5, 2, Link(2))
	Win(5, 2, Link(2), "Ann")
	history:Toggle()
	history:Pick(ns.charDB.history[1])
	history.delete:Run("OnClick")
	eq(wow.popup.text:find("going on", 1, true), nil, "an old one")
	wow.popup.Yes()
	wow.Wait(1)
	eq(#ns.charDB.history, 0, "deleted")
	eq(Got(ns, "Ann"), 1, "the run going on is left")
	history.delete:Run("OnClick")
	eq(wow.popup.text:find("going on", 1, true) ~= nil, true, "says that Group Loot is emptied")
	wow.popup.Yes()
	wow.Wait(1)
	eq(Got(ns, "Ann"), 0, "the run going on")
	eq(history.delete:IsVisible(), false, "nothing left to delete")

	ns.Test:Start()
	wow.Wait(1)
	eq(history.delete.enabled, false, "the test's own run stays")
	local runs = #ns.Window:Session().history
	history:Pick(ns.Window:Session().history[1])
	eq(history.delete.enabled, true, "a made-up old one")
	history.delete:Run("OnClick")
	wow.popup.Yes()
	eq(#ns.Window:Session().history, runs - 1, "can be deleted")
end)
test("the menu ends a run", function()
	local END = "End this run (goes into the history)"
	local ns = wow.Login(".")
	local session = ns.Rolls.session
	local function Menu()
		ns.Window.frame:Run("OnMouseUp", "RightButton")
		return wow.menu
	end
	eq(Menu()[END].enabled, false, "nothing to end")
	Open(5, 1, Link(1))
	Open(5, 2, Link(2))
	Win(5, 1, Link(1), "Me")
	Menu()[END].click()
	eq(#session.history, 1, "in the history")
	eq(#session.history[1].players.Me.items, 1, "with its loot")
	eq(Got(ns, "Me"), 0, "a clean list")
	eq(#session:Shown(), 1, "only the open roll keeps its tab")
	eq(session.run.zone, "The Deadmines", "same place")
	wow.Fire("ZONE_CHANGED_NEW_AREA")
	Win(5, 2, Link(2), "Ann")
	eq(Got(ns, "Ann"), 1, "the open roll counts for the new run")
	ns.Test:Start()
	eq(Menu()[END].enabled, false, "not for the made-up loot")
end)
test("a run ended in the open world: the next loot says where it is", function()
	wow.instance = { "Ashenvale", "none" }
	local ns = wow.Login(".")
	Open(5, 1, Link(1))
	Open(5, 2, Link(2))
	Win(5, 1, Link(1), "Me")
	ns.Rolls.End()
	wow.instance = { "Winterspring", "none" }
	Win(5, 2, Link(2), "Me")
	eq(ns.Rolls.session.run.zone, "Winterspring", "the new one")
	eq(ns.Rolls.session.history[1].zone, "Ashenvale", "the old one")
end)
test("the history ends after 100 runs", function()
	local ns = wow.Login(".")
	for i = 1, 105 do
		local run = ns.NewRun("Run " .. i)
		run.players.Me = { items = { Link(1) } }
		ns.History.Add(run)
	end
	eq(#ns.charDB.history, 100, "number")
	eq(ns.charDB.history[1].zone, "Run 105", "newest first")
end)
test("who left the group still shows with their items", function()
	local ns = wow.Login(".")
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Bob")
	table.remove(wow.group)
	wow.Fire("GROUP_ROSTER_UPDATE")
	local standings = ns.Rolls.session:Standings()
	eq(#standings, 3, "three")
	eq(standings[1].name, "Bob", "Bob")
end)

print("window")
test("options: no opening by itself, no closing by itself", function()
	local ns = wow.Login(".")
	ns.db.autoShow = false
	Open(5, 1, Link(1))
	eq(ns.Window.frame:IsShown(), false, "stays closed")
	Win(5, 1, Link(1), "Me")
	ns.db.autoShow, ns.db.close = true, "never"
	Open(5, 2, Link(1))
	Win(5, 2, Link(1), "Me")
	wow.Wait(60)
	eq(ns.Window.frame:IsShown(), true, "stays open")
end)
test("an open window goes to the rolls and back, also when it doesn't open by itself", function()
	local ns = wow.Login(".")
	ns.db.autoShow = false
	SlashCmdList.LOOTTALLY("")
	eq(ns.Window.frame.Title:GetText(), "Group Loot", "before")
	Open(5, 1, Link(1))
	eq(ns.Window.frame.Title:GetText(), "Loot Rolls", "a roll")
	Win(5, 1, Link(1), "Me")
	wow.Wait(5)
	eq(ns.Window.frame.Title:GetText(), "Group Loot", "after")
	wow.Wait(60)
	eq(ns.Window.frame:IsShown(), true, "still open")
end)
test("the history has its own window: pick a run, delete one; rolls leave it alone", function()
	local ns = wow.Login(".")
	local frame, main, loot = ns.HistoryWindow.frame, ns.Window.frame, ns.HistoryWindow.loot
	LootTally_OnAddonCompartmentClick("LootTally", "RightButton")
	eq(frame:IsShown(), true, "right click")
	eq(loot:IsShown(), false, "nothing to show yet")
	LootTally_OnAddonCompartmentClick("LootTally", "RightButton")
	eq(frame:IsShown(), false, "right click again")
	for i, zone in ipairs({ "Stratholme", "Scholomance" }) do
		local run = ns.NewRun(zone)
		run.instanceID = i
		run.players.Me = { items = { Link(i) } }
		ns.History.Add(run)
	end
	LootTally_OnAddonCompartmentClick("LootTally", "RightButton")
	eq(main:IsShown(), false, "only the history")
	eq(ns.Test.active or false, false, "no test mode")
	eq(loot.title:GetText(), "Scholomance", "the latest run's loot")
	local rows = {}
	for _, child in ipairs(LootTallyHistoryScroll.content.children) do
		if child.run then
			table.insert(rows, child)
		end
	end
	eq(rows[1].title:GetText(), "Scholomance", "newest first")
	eq(rows[1].picked:IsShown(), true, "marked")
	rows[2]:Run("OnClick", "LeftButton")
	eq(loot.title:GetText(), "Stratholme", "another run")
	eq(rows[1].picked:IsShown(), false, "no longer marked")
	rows[1]:Run("OnClick", "RightButton")
	wow.menu["Delete this run"].click()
	eq(#ns.charDB.history, 2, "asks first")
	eq(wow.popup.text:find("Scholomance", 1, true) ~= nil, true, "says which")
	wow.popup.Yes()
	wow.Wait(1)
	eq(#ns.charDB.history, 1, "deleted")
	eq(rows[1].title:GetText(), "Stratholme", "the other one is left")
	eq(rows[2]:IsShown(), false, "one row")
	Open(5, 1, Link(1))
	eq(main.Title:GetText(), "Loot Rolls", "a roll")
	Win(5, 1, Link(1), "Me")
	wow.Wait(60)
	eq(main:IsShown(), false, "the rolls are over")
	eq(frame:IsShown(), true, "the history stays")
	eq(loot.title:GetText(), "Stratholme", "at its run")
	eq(rows[1].title:GetText(), "The Deadmines", "the new run is listed")
	local left = frame:GetLeft()
	eq(left, (UIParent:GetWidth() - frame:GetWidth()) / 2, "in the middle")
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 50, 700)
	frame:Run("OnDragStop")
	frame.Close:Run("OnClick")
	eq(frame:IsShown(), false, "closed")
	SlashCmdList.LOOTTALLY("history")
	eq(frame:GetLeft(), left, "in the middle again")
	eq(ns.db.position, nil, "the other window's place is left alone")
	LootTally_OnAddonCompartmentClick("LootTally", "LeftButton")
	eq(main.Title:GetText(), "Group Loot", "click")
end)
test("doesn't close under the mouse, or when the player opened it", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Me")
	frame.mouseOver = true
	wow.Wait(60)
	eq(frame:IsShown(), true, "mouse over")
	frame.mouseOver = false
	wow.Wait(6)
	eq(frame:IsShown(), false, "mouse gone")
	SlashCmdList.LOOTTALLY("")
	wow.Wait(60)
	eq(frame:IsShown(), true, "opened by the player")
	SlashCmdList.LOOTTALLY("")
	eq(frame:IsShown(), false, "closed by the player")
end)
test("closed during a roll: updates don't open it again, a new item does", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	Open(5, 1, Link(1))
	frame.Close:Run("OnClick")
	Drop(5, 1, Link(1), { { "Me", NEED, 5 }, { "Ann", WAITING } })
	eq(frame:IsShown(), false, "stays closed")
	Open(5, 2, Link(2))
	eq(frame:IsShown(), true, "new item")
end)
test("the place on the screen is kept", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 111, 555)
	frame:Run("OnDragStop")
	eq(ns.db.position.x, 111, "saved")
	ns = wow.Login(".")
	eq(ns.Window.frame:GetLeft(), 111, "x")
	eq(ns.Window.frame:GetTop(), 555, "y")
	SlashCmdList.LOOTTALLY("reset")
	eq(ns.db.position, nil, "reset")
end)
test("test mode: plays to the end, leaves the real run alone, ends with a real roll", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	SlashCmdList.LOOTTALLY("test")
	eq(frame:IsShown(), true, "open")
	wow.Wait(60)
	eq(ns.Test.active, true, "still on")
	eq(frame:IsShown(), true, "doesn't close by itself")
	eq(next(ns.Rolls.session.run.players), nil, "real run untouched")
	Open(5, 1, Link(1))
	eq(ns.Test.active, false, "a real roll ends it")
	eq(frame:IsShown(), true, "and is shown")
	frame.TitleBar:Run("OnMouseUp", "RightButton")
	wow.menu["Test mode"].click()
	eq(ns.Test.active, true, "on from the menu")
	frame.Close:Run("OnClick")
	eq(ns.Test.active, false, "closing the window ends it")
end)
test("Edit Mode shows the window with test loot and puts all back", function()
	local ns = wow.Login(".")
	wow.EditMode("Enter")
	eq(ns.Test.active, true, "test loot")
	eq(ns.Window.frame:IsShown(), true, "shown")
	wow.EditMode("Exit")
	eq(ns.Test.active, false, "over")
	eq(ns.Window.frame:IsShown(), false, "hidden")
end)
local function Parts(ns)
	local parts = { checks = {} }
	for _, child in ipairs(LootTallySettings.children) do
		if child.template == "WowStyle1DropdownTemplate" then
			parts[parts.close and "sound" or parts.mode and "close" or "mode"] = child
		elseif child.template == "MinimalSliderWithSteppersTemplate" then
			parts[parts.seconds and "gold" or parts.slider and "seconds" or "slider"] = child
		elseif child.template == "UICheckButtonTemplate" then
			table.insert(parts.checks, child)
		elseif child.template == "UIPanelButtonTemplate" then
			parts.reset = child
		end
	end
	for _, child in ipairs(ns.Window.frame.children) do
		if child.template == "EditModeSystemSelectionTemplate" then
			parts.selection, parts.edge = child, child.children[1]
		end
	end
	return parts
end
test("settings: how the height behaves, and it is kept", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	Open(5, 1, Link(1))
	local content = frame:GetHeight()
	eq(content < 380, true, "no higher than it needs")
	frame:Run("OnMouseUp", "RightButton")
	wow.menu.Settings.click()
	wow.Wait(1)
	local parts = Parts(ns)
	eq(parts.mode:GetText(), "Grow up to a maximum", "at first")
	eq(parts.slider.value, 380, "slider")
	eq(frame:GetHeight(), 380, "shows the maximum while it is set")
	parts.slider:SetValue(200)
	wow.Wait(1)
	eq(frame:GetHeight(), 200, "slider moves it")
	parts.slider:SetValue(500)
	LootTallySettings:Hide()
	wow.Wait(1)
	eq(frame:GetHeight(), content, "grows again")
	ns.Settings:Show()
	parts.mode:Pick("fixed")
	LootTallySettings:Hide()
	wow.Wait(1)
	eq(frame:GetHeight(), 500, "fixed")
	ns.Settings:Show()
	parts.mode:Pick("auto")
	wow.Wait(1)
	eq(frame:GetHeight(), content, "auto")
	eq(parts.slider.enabled, false, "nothing to set")
	ns.Window:SetHeight(20)
	eq(ns.db.height, 150, "not too small")
	ns.Window:SetHeight(9000)
	eq(ns.db.height, 700, "not too high")
	ns = wow.Login(".")
	eq(ns.db.height, 700, "height kept")
	eq(ns.db.heightMode, "auto", "mode kept")
end)
test("settings: checkboxes and position", function()
	local ns = wow.Login(".")
	ns.db.position = { x = 800, y = 600 }
	ns.Window:Show("loot")
	ns.Settings:Show()
	local parts = Parts(ns)
	parts.checks[1]:Click()
	eq(ns.db.autoShow, false, "off")
	parts.checks[1]:Click()
	eq(ns.db.autoShow, true, "on")
	parts.reset:Run("OnClick")
	eq(ns.db.position, nil, "position")
	ns.Window:Close()
	eq(ns.Settings:IsShown(), false, "goes with the window")
end)
test("a sound for valuable items", function()
	wow.auction = { [1] = 300000, [2] = 299999, [3] = 9000000 }
	wow.Login(".")
	local OWN = "LootTally/Sounds/CashRegister.ogg"
	Open(5, 1, Link(2))
	eq(#wow.sounds, 0, "not worth enough")
	Open(5, 2, Link(1))
	eq(wow.sounds[1], OWN, "worth just enough")
	Open(5, 3, Link(3))
	eq(#wow.sounds, 1, "one sound for what drops together")
	wow.Wait(10)
	Drop(5, 2, Link(1), { { "Me", NEED, 5 }, { "Ann", WAITING }, { "Bob", WAITING } })
	Win(5, 2, Link(1), "Me")
	eq(#wow.sounds, 1, "choices and results make none")
	local ns = wow.Login(".")
	eq(#wow.sounds, 1, "nor does /reload during a roll")
	ns.db.alertFrom, ns.db.alertSound = 900, 31578
	Open(6, 1, Link(3))
	eq(wow.sounds[2], 31578, "one of the game's sounds")
	wow.Wait(10)
	ns.db.alert = false
	Open(6, 2, Link(3))
	eq(#wow.sounds, 2, "turned off")
end)
test("the sound waits for an item the client is still loading, and the history's copy makes no second one", function()
	wow.auction = {}
	wow.items[1].vendor, wow.items[1].loading = 400000, true
	wow.Login(".")
	wow.rollLinks[7] = Link(1)
	wow.Fire("START_LOOT_ROLL", 7, 60000)
	eq(#wow.sounds, 0, "price not known")
	wow.items[1].loading = nil
	wow.Fire("GET_ITEM_INFO_RECEIVED", 1, true)
	eq(#wow.sounds, 1, "known")
	wow.Wait(10)
	Open(5, 1, Link(1))
	wow.Fire("GET_ITEM_INFO_RECEIVED", 1, true)
	eq(#wow.sounds, 1, "once")
end)
test("the test mode has the sound, the Edit Mode doesn't", function()
	wow.auction = { [12640] = 5000000 }
	local ns = wow.Login(".")
	wow.EditMode("Enter")
	wow.Wait(30)
	eq(#wow.sounds, 0, "Edit Mode")
	wow.EditMode("Exit")
	ns.Test:Start()
	eq(#wow.sounds, 1, "test mode")
end)
test("settings: the sound", function()
	local ns = wow.Login(".")
	ns.Window:Show("loot")
	ns.Settings:Show()
	local parts = Parts(ns)
	eq(ns.db.alert, true, "on at first")
	eq(parts.sound:GetText(), "Cash Register", "sound at first")
	eq(ns.db.alertFrom, 30, "gold at first")
	eq(parts.gold.value, 5, "its step")
	parts.gold:SetValue(1)
	eq(ns.db.alertFrom, 10, "least")
	parts.gold:SetValue(999)
	eq(ns.db.alertFrom, 1000, "most")
	eq(#wow.sounds, 0, "quiet so far")
	local own = 0
	for _, sound in ipairs(ns.Alert.SOUNDS) do
		if type(sound) == "table" then
			parts.sound:Pick(sound[1])
			eq(ns.db.alertSound, sound[1], "picked")
			own = own + (type(sound[1]) == "string" and 1 or 0)
		end
	end
	eq(own, 3, "own sounds")
	eq(#wow.sounds, #ns.Alert.SOUNDS - 2, "each is played when picked")
	parts.checks[2]:Click()
	eq(ns.db.alert, false, "off")
	eq(parts.gold.enabled, false, "no value to set")
	eq(parts.sound.enabled, false, "no sound to pick")
end)
test("closing: after the seconds of the slider", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	ns.Settings:Show()
	local parts = Parts(ns)
	eq(parts.close:GetText(), "After the last roll", "at first")
	eq(parts.seconds.value, 20, "seconds at first")
	parts.seconds:SetValue(1)
	eq(ns.db.closeAfter, 5, "at least")
	parts.seconds:SetValue(99)
	eq(ns.db.closeAfter, 30, "at most")
	parts.seconds:SetValue(8)
	parts.close:Pick("never")
	eq(parts.seconds.enabled, false, "never: nothing to set")
	parts.close:Pick("timer")
	eq(parts.seconds.enabled, true, "can be set again")
	ns.Settings:Hide()
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Me")
	wow.Wait(11)
	eq(frame:IsShown(), true, "4 seconds the result, then 8 the group's loot")
	wow.Wait(2)
	eq(frame:IsShown(), false, "closed")
end)
test("closing: when leaving the dungeon", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	local outside = { "Westfall", "none" }
	local function Travel(instance)
		wow.instance = instance
		wow.Fire("PLAYER_ENTERING_WORLD")
		wow.Wait(2)
	end
	ns.db.close = "leave"
	Open(5, 1, Link(1))
	Win(5, 1, Link(1), "Me")
	wow.Wait(120)
	eq(frame:IsShown(), true, "stays open inside")
	wow.ghost = true
	Travel(outside)
	eq(frame:IsShown(), true, "a ghost hasn't left")
	wow.ghost = false
	Travel(DUNGEON)
	eq(frame:IsShown(), true, "back inside")
	Travel(outside)
	eq(frame:IsShown(), false, "left")
	SlashCmdList.LOOTTALLY("")
	wow.Wait(60)
	eq(frame:IsShown(), true, "opened by the player outside")
	ns.Window:Close()
	Open(5, 2, Link(2))
	Win(5, 2, Link(2), "Me")
	wow.Wait(26)
	eq(frame:IsShown(), false, "the open world has no end: the seconds count")
	Travel(DUNGEON)
	SlashCmdList.LOOTTALLY("")
	wow.ghost = true
	Travel(outside)
	wow.ghost = false
	wow.Fire("PLAYER_UNGHOST")
	wow.Wait(2)
	eq(frame:IsShown(), false, "alive again outside")
end)
test("auto: a raid makes it as high as the screen has room", function()
	for i = 2, 40 do
		wow.group[i] = { name = "Raider" .. i, class = "ROGUE" }
	end
	local ns = wow.Login(".")
	ns.db.heightMode = "auto"
	local rolls = {}
	for i, member in ipairs(wow.group) do
		rolls[i] = { member.name, NEED, i }
	end
	Drop(5, 1, Link(1), rolls)
	local frame = ns.Window.frame
	eq(frame:GetHeight(), frame:GetTop() - 34, "height")
end)
test("the fixed height of 0.2.0 stays fixed", function()
	LootTallyDB = { fixedHeight = true, height = 300 }
	local ns = wow.Login(".")
	eq(ns.db.heightMode, "fixed", "mode")
	eq(ns.db.fixedHeight, nil, "old one gone")
	LootTallyDB = { fixedHeight = false, height = 300 }
	eq(wow.Login(".").db.heightMode, "grow", "mode")
end)
test("not closing by itself in 0.3.0 stays so", function()
	LootTallyDB = { autoHide = false }
	eq(wow.Login(".").db.close, "never", "never")
	LootTallyDB = { autoHide = true }
	eq(wow.Login(".").db.close, "timer", "timer")
end)
test("Edit Mode: a click opens the settings, the lower edge sets the height", function()
	local ns = wow.Login(".")
	local frame = ns.Window.frame
	wow.EditMode("Enter")
	wow.Wait(1)
	eq(ns.Settings:IsShown(), false, "only after a click")
	local selection = Parts(ns).selection
	selection:Run("OnMouseDown")
	wow.Wait(1)
	eq(ns.Settings:IsShown(), true, "a click")
	eq(selection.selected, true, "selected")
	local parts = Parts(ns)
	local top = frame:GetTop()
	wow.cursor = { 0, top - 375 } -- 5 above the edge
	parts.edge:Run("OnMouseDown")
	wow.cursor = { 0, top - 295 }
	wow.Wait(1)
	wow.Wait(1)
	eq(frame:GetHeight(), 300, "follows the mouse")
	eq(parts.slider.value, 300, "so does the slider")
	parts.edge:Run("OnMouseUp")
	wow.cursor = { 0, 0 }
	wow.Wait(1)
	eq(ns.db.height, 300, "let go")
	parts.mode:Pick("auto")
	wow.Wait(1)
	eq(parts.edge:IsShown(), false, "no edge to drag with auto")
	EditModeManagerFrame:SelectSystem()
	eq(ns.Settings:IsShown(), false, "another frame was clicked")
	eq(selection.selected, false, "not selected")
	selection:Run("OnMouseDown")
	wow.EditMode("Exit")
	eq(ns.Settings:IsShown(), false, "gone with the Edit Mode")
	eq(selection:IsShown(), false, "box gone")
end)
test("a raid of 40 fits", function()
	for i = 2, 40 do
		wow.group[i] = { name = "Raider" .. i, class = "ROGUE" }
	end
	local ns = wow.Login(".")
	local rolls = {}
	for i, member in ipairs(wow.group) do
		rolls[i] = { member.name, NEED, i }
	end
	Drop(5, 1, Link(1), rolls)
	eq(ns.Window.frame:GetHeight(), 380, "height")
end)

-- Pictures of the test mode for tools/render.py
if arg[1] then
	Reset()
	wow.InstallAuctionator()
	local function Item(id, name, quality, icon, vendor, auction)
		wow.items[id] = { name = name, quality = quality, icon = "Interface\\Icons\\" .. icon, vendor = vendor }
		wow.auction[id] = auction
	end
	Item(12640, "Lionheart Helm", 4, "INV_Helmet_36", 34000, 4200000)
	Item(13340, "Cape of the Black Baron", 3, "INV_Misc_Cape_20", 31000)
	Item(12590, "Felstriker", 4, "INV_Weapon_ShortBlade_25", 79000)
	Item(8248, "Imperial Red Bracers", 2, "INV_Bracer_09", 4100, 9000)
	Item(18103, "Band of Rumination", 3, "INV_Jewelry_Ring_15", 12000)
	Item(11684, "Ironfoe", 4, "INV_Hammer_05", 81000)
	Item(11726, "Savage Gladiator Chain", 4, "INV_Chest_Chain_07", 42000)
	Item(8245, "Imperial Red Tunic", 2, "INV_Chest_Cloth_17", 8900, 15000)
	math.randomseed(7)
	local ns = wow.Login(".")
	ns.Test:Start()
	wow.Wait(7.5)
	wow.Snapshot(arg[1] .. "/rolling.txt")
	wow.Wait(5)
	wow.Snapshot(arg[1] .. "/won.txt")
	wow.Wait(20)
	wow.Snapshot(arg[1] .. "/loot.txt")
	ns.Window.frame:Hide()
	ns.HistoryWindow:Toggle()
	ns.HistoryWindow:Pick(ns.Window:Session().history[1])
	wow.Snapshot(arg[1] .. "/history.txt")
	ns.HistoryWindow.frame:Hide()
	ns.Test:Stop()
	for i = 2, 25 do
		wow.group[i] = { name = "Raider" .. i, class = i % 2 == 0 and "ROGUE" or "DRUID" }
	end
	local rolls = {}
	for i, member in ipairs(wow.group) do
		rolls[i] = { member.name, i % 3 == 0 and NEED or GREED, i * 4 }
	end
	Drop(5, 1, Link(12640), rolls)
	wow.Snapshot(arg[1] .. "/raid.txt")
	wow.EditMode("Enter")
	Parts(ns).selection:Run("OnMouseDown")
	wow.Wait(1)
	wow.Snapshot(arg[1] .. "/edit.txt")
end

print(("\n%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
