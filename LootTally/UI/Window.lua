local _, ns = ...

-- The window: it opens when something is rolled on, goes from item to item, shows what everyone got once all rolls
-- are over, and closes again. A click on a tab takes over from that.
local Window = {}
ns.Window = Window

local Art = ns.Art

local LOOK = 4 -- seconds a result stays before the next item, or the group's loot, is shown
local MIN_PLAYERS = 5
local TOP, EDGE = Art.TITLE_HEIGHT + 8, 10 -- from the panel's edge to the page
local TABS = 34 -- height of the tabs below
local LEAST_ROOM = 300 -- near the lower end of the screen the window moves up rather than being lower than this
Window.MIN_HEIGHT, Window.MAX_HEIGHT, Window.HEIGHT_STEP = 150, 700, 5
Window.SIDE_TABS = 72 -- width of the tabs at the side
local TITLES = { rolls = "Loot Rolls", loot = "Group Loot", history = "History" }
local CHOICE = { need = "Need", greed = "Greed", pass = "Pass", waiting = "Still to choose" }

local frame, pages, tabs
local sideTabs = {}
local session, selected
local page = "loot"
local past -- the run picked on the history page
local follow = true -- go to the next item by itself; off once the player picks one
local pinned = false -- the player opened or used the window: it doesn't close by itself
local plan = 0 -- what was planned before the latest change of plans is void
local dirty = false

local function Plan(delay, fn)
	plan = plan + 1
	local mine = plan
	C_Timer.After(delay, function()
		if mine == plan then
			fn()
		end
	end)
end

local function CancelPlan()
	plan = plan + 1
end

---------------------------------------------------------------------------
-- Place on the screen: the upper left corner, so the window grows downwards
---------------------------------------------------------------------------
local function Place()
	local position = ns.db.position
	frame:ClearAllPoints()
	if position then
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", position.x, position.y)
	else
		frame:SetPoint("TOPLEFT", UIParent, "CENTER", 260, 200)
	end
end

function Window:SavePosition()
	ns.db.position = { x = frame:GetLeft(), y = frame:GetTop() }
	Place()
end

function Window:ResetPosition()
	ns.db.position = nil
	Place()
end

--- How high the window can be at its place before it reaches the end of the screen.
function Window:RoomBelow()
	return frame:GetTop() - TABS
end

--- Sets the (maximum) height, see heightMode in Init.lua.
function Window:SetHeight(height)
	height = math.floor(height / self.HEIGHT_STEP + 0.5) * self.HEIGHT_STEP
	ns.db.height = math.max(self.MIN_HEIGHT, math.min(self.MAX_HEIGHT, height))
	self:Refresh()
end

--- In the Edit Mode the window stays open, and is as high as it can get.
function Window:SetEditing(editing)
	self.editing = editing
	self:Refresh()
end

local function IsEditing()
	return Window.editing or ns.Settings:IsShown()
end

---------------------------------------------------------------------------
-- The tabs at the side: one per item
---------------------------------------------------------------------------
local function SideTabTooltip(tab)
	local drop = tab.drop
	GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(drop.link)
	GameTooltip:AddLine(" ")
	for _, kind in ipairs({ "need", "greed", "waiting", "pass" }) do
		local names = {}
		for _, player in ipairs(drop.players) do
			if player.kind == kind then
				local color = player.class and RAID_CLASS_COLORS[player.class]
				table.insert(names, color and color:WrapTextInColorCode(player.name) or player.name)
			end
		end
		if #names > 0 then
			GameTooltip:AddLine(CHOICE[kind] .. ": " .. table.concat(names, ", "), 1, 0.82, 0, true)
		end
	end
	GameTooltip:Show()
end

local function CreateSideTab(index)
	local tab = Art.SideTab(frame)
	tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", -1, -26 - (index - 1) * 50)
	tab:SetScript("OnClick", function(self)
		if IsModifiedClick() then
			HandleModifiedItemClick(self.drop.link)
			return
		end
		CancelPlan()
		follow, pinned = false, true
		Window:Show("rolls", self.drop)
	end)
	tab:SetScript("OnEnter", SideTabTooltip)
	tab:SetScript("OnLeave", GameTooltip_Hide)
	return tab
end

local function RefreshSideTabs()
	local batch = page == "history" and {} or session.batch
	for i, drop in ipairs(batch) do
		local tab = sideTabs[i] or CreateSideTab(i)
		sideTabs[i] = tab
		tab.drop = drop
		local _, quality, icon = ns.Items.Info(drop.link)
		local counts = ns.Session.Counts(drop)
		tab.icon:SetTexture(icon)
		tab.icon:SetDesaturated(drop.done)
		tab.border:SetVertexColor(ns.Items.Color(quality))
		tab.need:SetText(counts.need)
		tab.greed:SetText(counts.greed)
		tab.check:SetShown(page == "rolls" and drop == selected)
		tab:Show()
	end
	for i = #batch + 1, #sideTabs do
		sideTabs[i]:Hide()
	end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function Draw()
	dirty = false
	if not session.byKey[selected and selected.key] then
		selected = session:Unfinished() or session.batch[#session.batch]
	end
	local runs, standings, value, count
	if page == "history" then
		runs = ns.History.List(session)
		if past and not tContains(runs, past) then
			past = nil
		end
	end
	if past then
		standings, value, count = ns.History.Standings(past)
	else
		standings, value, count = session:Standings()
	end
	local showsList = page == "history" and not past

	-- rolls and loot have the same height, so the tabs below don't jump
	local players = math.max(MIN_PLAYERS, selected and #selected.players or 0)
	local mode, full = ns.db.heightMode, ns.db.height
	if mode == "auto" then
		full = math.max(LEAST_ROOM, Window:RoomBelow())
	end
	local height = full - TOP - EDGE
	if mode == "auto" or mode == "grow" and not IsEditing() then
		height = math.min(height, math.max(ns.RollsPage.Height(players),
			showsList and ns.HistoryPage.Height(runs) or ns.LootPage.Height(standings, past)))
	end
	frame:SetPanelHeight(height + TOP + EDGE)
	ns.UpdateEdge()
	ns.Settings:Update()

	frame.Title:SetText(past and ns.History.Title(past) or TITLES[page])
	for name, this in pairs(pages) do
		this:SetShown(name == (past and "loot" or page))
		tabs[name]:SetActive(name == page)
	end
	if page == "rolls" then
		ns.RollsPage.Refresh(height, selected)
	elseif showsList then
		ns.HistoryPage.Refresh(height, runs, session.me or UnitName("player"))
	else
		ns.LootPage.Refresh(height, standings, value, count, past)
	end
	RefreshSideTabs()
end

--- Redraws with the next frame. Cheap to call for every single change.
function Window:Refresh()
	dirty = true
end

function Window:Menu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("LootTally")
		root:CreateCheckbox("Test mode", function() return ns.Test.active end, function() ns.Test:Toggle() end)
		root:CreateButton("Settings", function() ns.Settings:Show() end)
		root:CreateDivider()
		root:CreateButton("Empty this run's loot", function() ns.Rolls.Reset() end)
	end)
end

local function Create()
	frame = CreateFrame("Frame", "LootTallyFrame", UIParent)
	frame:Hide()
	frame:SetFrameStrata("MEDIUM")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetClampRectInsets(0, Window.SIDE_TABS, 0, -TABS) -- with the tabs
	frame:SetMovable(true)
	frame:SetDontSavePosition(true)
	Art.Panel(frame)
	Place()

	local function StartDrag()
		frame:StartMoving()
	end
	local function StopDrag()
		frame:StopMovingOrSizing()
		Window:SavePosition()
	end
	local function RightClick(self, button)
		if button == "RightButton" then
			Window:Menu(self)
		end
	end
	for _, handle in ipairs({ frame, frame.TitleBar }) do
		handle:EnableMouse(true)
		handle:RegisterForDrag("LeftButton")
		handle:SetScript("OnDragStart", StartDrag)
		handle:SetScript("OnDragStop", StopDrag)
		handle:SetScript("OnMouseUp", RightClick)
	end
	frame.TitleBar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Right-click for settings and the test mode")
		GameTooltip:AddLine("It can also be moved and set up in the game's Edit Mode.", 1, 1, 1)
		GameTooltip:Show()
	end)
	frame.TitleBar:SetScript("OnLeave", GameTooltip_Hide)
	frame.Close:SetScript("OnClick", function()
		if ns.Test.active then
			ns.Test:Stop()
		else
			Window:Close()
		end
	end)

	pages = { rolls = ns.RollsPage.Create(frame), loot = ns.LootPage.Create(frame),
		history = ns.HistoryPage.Create(frame) }
	for _, this in pairs(pages) do
		this:SetPoint("TOPLEFT", 14, -TOP)
		this:SetPoint("BOTTOMRIGHT", -15, EDGE)
	end
	tabs = {}
	local before
	for _, tab in ipairs({ { "rolls", "Rolls" }, { "loot", "Group Loot" }, { "history", "History" } }) do
		local this = Art.BottomTab(frame, tab[2], function()
			CancelPlan()
			pinned = true
			Window:Show(tab[1])
		end)
		if before then
			this:SetPoint("LEFT", before, "RIGHT", -14, 0)
		else
			this:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 8, 1)
		end
		tabs[tab[1]], before = this, this
	end

	frame:SetScript("OnUpdate", function()
		if dirty then
			Draw()
		elseif page == "rolls" then
			ns.RollsPage.Tick(selected)
		end
	end)
	frame:SetScript("OnHide", function()
		frame:StopMovingOrSizing()
		pinned = false
		ns.Settings:Hide()
	end)
	Window.frame = frame
end

---------------------------------------------------------------------------
-- Opening, closing, and what happens by itself
---------------------------------------------------------------------------
--- Shows a page ("rolls", "loot" or "history"), and with "rolls" an item.
function Window:Show(newPage, drop)
	page, past = newPage or page, nil
	selected = drop or selected
	frame:Show()
	Draw()
end

--- Shows a run from the history, or with nil all of them.
function Window:ShowRun(run)
	self:Show("history")
	past = run
	Draw()
end

function Window:RunMenu(owner, run)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle((ns.History.Title(run)))
		root:CreateButton("Delete this run", function()
			if run == ns.Rolls.session.run then
				ns.Rolls.Reset()
			else
				ns.History.Remove(session, run)
			end
			Window:Refresh()
		end)
	end)
end

function Window:Close()
	CancelPlan()
	frame:Hide()
end

--- Opened by the player: stays until they close it.
function Window:Toggle()
	if frame:IsShown() then
		self:Close()
	else
		pinned = true
		self:Show(session:Unfinished() and "rolls" or "loot")
	end
end

function Window:ShowHistory()
	CancelPlan()
	pinned = true
	self:Show("history")
end

local function Inside()
	local _, kind = GetInstanceInfo()
	return kind == "party" or kind == "raid"
end

-- With "leave" a roll in the open world has no dungeon to leave: the seconds count there.
local function HideLater(delay)
	Plan(delay, function()
		if pinned or ns.Test.active or ns.db.close == "never" or ns.db.close == "leave" and Inside() then
			return
		elseif frame:IsMouseOver() or IsEditing() then
			HideLater(5)
		else
			Window:Close()
		end
	end)
end

local function OnSession(event, drop)
	Window:Refresh()
	if event == "new" and not drop.done then
		if session.batch[1] == drop then -- the first of new loot
			CancelPlan()
			follow, selected = true, drop
		end
		local open = frame:IsShown()
		if (open or ns.db.autoShow or ns.Test.active) and (session.batch[1] == drop or not open) then
			Window:Show("rolls")
		end
	elseif event == "done" and frame:IsShown() and page ~= "history" then
		local nextDrop = session:Unfinished()
		if not nextDrop then
			Plan(LOOK, function()
				Window:Show("loot")
				HideLater(ns.db.closeAfter)
			end)
		elseif follow and drop == selected then
			Plan(LOOK, function()
				Window:Show(page, session:Unfinished() or drop)
			end)
		end
	end
end

--- Shows another session (the real one or the test's).
function Window:Attach(newSession)
	CancelPlan()
	session, selected, past = newSession, nil, nil
	-- a real roll ends the test
	ns.Rolls.session:Listen(function(event, drop)
		if event == "new" and not drop.done then
			ns.Test:Stop()
			OnSession(event, drop)
		end
	end)
	session:Listen(OnSession)
	self:Refresh()
end

ns.On("PLAYER_LOGIN", function()
	Create()
	Window:Attach(ns.Rolls.session)
end)

-- Leaving the dungeon. A moment later, when the game knows where the player is; running back as a ghost isn't leaving.
local wasInside = false
local function CheckLeft()
	C_Timer.After(1, function()
		local inside = Inside()
		if inside or not wasInside then
			wasInside = inside
		elseif not UnitIsDeadOrGhost("player") then
			wasInside = false
			if ns.db.close == "leave" and not ns.Test.active and not IsEditing() then
				Window:Close()
			end
		end
	end)
end
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_UNGHOST" }) do
	ns.On(event, CheckLeft)
end

-- Names, prices and group members that come later
for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "GROUP_ROSTER_UPDATE" }) do
	ns.On(event, function() Window:Refresh() end)
end
