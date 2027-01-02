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
local TITLES = { rolls = "Loot Rolls", loot = "Group Loot" }
local CHOICE = { need = "Need", greed = "Greed", pass = "Pass", waiting = "Still to choose" }

local frame, pages, tabs
local sideTabs = {}
local session, selected
local page = "loot"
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

--- What is shown: the real session, or the test's.
function Window:Session()
	return session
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
	GameTooltip:AddLine("Right-click to remove this tab", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function CreateSideTab(index)
	local tab = Art.SideTab(frame)
	tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", -1, -26 - (index - 1) * 50)
	tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	tab:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			session:Hide(self.drop)
			return
		elseif IsModifiedClick() then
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
	local drops = session:Shown()
	for i, drop in ipairs(drops) do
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
		if GameTooltip:IsOwned(tab) then
			SideTabTooltip(tab) -- another item may have moved up under the mouse
		end
	end
	for i = #drops + 1, #sideTabs do
		sideTabs[i]:Hide()
	end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function Draw()
	dirty = false
	if not selected or selected.hidden or not session.byKey[selected.key] then
		local drops = session:Shown()
		selected = session:Unfinished() or drops[#drops]
	end
	local standings, value, count = session:Standings()

	-- both pages have the same height, so the tabs below don't jump
	local players = math.max(MIN_PLAYERS, selected and #selected.players or 0)
	local mode, full = ns.db.heightMode, ns.db.height
	if mode == "auto" then
		full = math.max(LEAST_ROOM, Window:RoomBelow())
	end
	local height = full - TOP - EDGE
	if mode == "auto" or mode == "grow" and not IsEditing() then
		height = math.min(height, math.max(ns.RollsPage.Height(players), pages.loot:WantedHeight(standings)))
	end
	frame:SetPanelHeight(height + TOP + EDGE)
	ns.UpdateEdge()
	ns.Settings:Update()

	frame.Title:SetText(TITLES[page])
	for name, this in pairs(pages) do
		this:SetShown(name == page)
		tabs[name]:SetActive(name == page)
	end
	if page == "rolls" then
		ns.RollsPage.Refresh(height, selected)
	else
		pages.loot:Draw(height, standings, value, count)
	end
	RefreshSideTabs()
end

--- Redraws with the next frame. Cheap to call for every single change.
function Window:Refresh()
	dirty = true
	ns.HistoryWindow:Refresh()
end

StaticPopupDialogs.LOOTTALLY_EMPTY = {
	text = "Empty this run's loot?\n\nIt is deleted for good and doesn't go into the history.",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, run)
		if run == ns.Rolls.session.run then -- not a new one that began meanwhile
			ns.Rolls.Reset()
		end
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

function Window:Menu(owner)
	local run = ns.Rolls.session.run
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("LootTally")
		root:CreateCheckbox("Test mode", function() return ns.Test.active end, function() ns.Test:Toggle() end)
		root:CreateButton("Settings", function() ns.Settings:Show() end)
		root:CreateDivider()
		local hasLoot = ns.History.HasLoot(run) and not ns.Test.active -- it is the real run's
		root:CreateButton("End this run (goes into the history)", function()
			ns.Rolls.End()
			ns.Print("The run is in the history now. What drops next starts a new one.")
		end):SetEnabled(hasLoot)
		root:CreateButton("Empty this run's loot", function()
			StaticPopup_Show("LOOTTALLY_EMPTY", nil, nil, run)
		end):SetEnabled(hasLoot)
	end)
end

local function Create()
	frame = Art.Window("LootTallyFrame", Art.WIDTH, function() Window:SavePosition() end)
	frame:SetFrameStrata("MEDIUM")
	Place()
	frame:SetClampRectInsets(0, Window.SIDE_TABS, 0, -TABS) -- with the tabs
	for _, handle in ipairs({ frame, frame.TitleBar }) do
		handle:SetScript("OnMouseUp", function(self, button)
			if button == "RightButton" then
				Window:Menu(self)
			end
		end)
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

	pages = { rolls = ns.RollsPage.Create(frame), loot = ns.LootPage.Create(frame, "LootTallyLootScroll") }
	for _, this in pairs(pages) do
		this:SetPoint("TOPLEFT", 14, -TOP)
		this:SetPoint("BOTTOMRIGHT", -15, EDGE)
	end
	tabs = {}
	for _, tab in ipairs({ { "rolls", "Rolls" }, { "loot", "Group Loot" } }) do
		tabs[tab[1]] = Art.BottomTab(frame, tab[2], function()
			CancelPlan()
			pinned = true
			Window:Show(tab[1])
		end)
	end
	tabs.rolls:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 8, 1)
	tabs.loot:SetPoint("LEFT", tabs.rolls, "RIGHT", -14, 0)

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
--- Shows a page ("rolls" or "loot"), and with "rolls" an item.
function Window:Show(newPage, drop)
	page = newPage or page
	selected = drop or selected
	frame:Show()
	Draw()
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
		local isFirst = session:Unfinished() == drop -- of new loot
		if isFirst then
			CancelPlan()
			follow, selected = true, drop
		end
		local open = frame:IsShown()
		if (open or ns.db.autoShow or ns.Test.active) and (isFirst or not open) then
			Window:Show("rolls")
		end
	elseif event == "hidden" then
		if drop == selected then
			follow = true
		end
		if page == "rolls" and #session:Shown() == 0 then
			page = "loot"
		end
	elseif event == "done" and frame:IsShown() then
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
	session, selected = newSession, nil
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
