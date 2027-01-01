local _, ns = ...

-- The window: it opens when something is rolled on, goes from item to item, shows what everyone got once all rolls
-- are over, and closes again. A click on a tab takes over from that.
local Window = {}
ns.Window = Window

local Art = ns.Art

local LOOK = 4 -- seconds a result stays before the next item, or the group's loot, is shown
local HIDE = 20 -- seconds the group's loot stays before the window closes
local MIN_PLAYERS = 5
local TOP, EDGE = 66, 10 -- from the panel's edge to the page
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
	tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", -1, -58 - (index - 1) * 50)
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
	for i, drop in ipairs(session.batch) do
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
	for i = #session.batch + 1, #sideTabs do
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
	local standings, value, count = session:Standings()

	-- both pages have the same height, so the tabs below don't jump
	local players = math.max(MIN_PLAYERS, selected and #selected.players or 0)
	local height = math.max(ns.RollsPage.Height(players), ns.LootPage.Height(standings))
	height = math.min(height, Art.MAX_HEIGHT - TOP - EDGE)
	frame:SetPanelHeight(height + TOP + EDGE)

	frame.Title:SetText(page == "rolls" and "Loot Rolls" or "Group Loot")
	for name, this in pairs(pages) do
		this:SetShown(name == page)
		tabs[name]:SetActive(name == page)
	end
	if page == "rolls" then
		ns.RollsPage.Refresh(height, selected)
	else
		ns.LootPage.Refresh(height, standings, value, count)
	end
	frame.Zone:SetText(session.run.zone or "")
	local open = 0
	for _, drop in ipairs(session.batch) do
		open = open + (drop.done and 0 or 1)
	end
	frame.Status:SetText(ns.Test.active and "Test mode" or open > 0 and ("%d of %d still rolling"):format(open,
		#session.batch) or "")
	RefreshSideTabs()
end

--- Redraws with the next frame. Cheap to call for every single change.
function Window:Refresh()
	dirty = true
end

local function Menu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("LootTally")
		root:CreateCheckbox("Test mode", function() return ns.Test.active end, function() ns.Test:Toggle() end)
		root:CreateDivider()
		local function Option(key, label)
			root:CreateCheckbox(label, function() return ns.db[key] end, function() ns.db[key] = not ns.db[key] end)
		end
		Option("autoShow", "Open when something is rolled on")
		Option("autoHide", "Close by itself after the last roll")
		root:CreateDivider()
		root:CreateButton("Reset position", function() Window:ResetPosition() end)
		root:CreateButton("Empty this run's loot", function() ns.Rolls.Reset() end)
	end)
end

local function Create()
	frame = CreateFrame("Frame", "LootTallyFrame", UIParent)
	frame:Hide()
	frame:SetFrameStrata("MEDIUM")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetClampRectInsets(-6, 72, 8, -34) -- with the portrait and the tabs
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetDontSavePosition(true)
	Art.Panel(frame, "Interface\\Icons\\INV_Misc_Dice_02")
	Place()

	local function StartDrag()
		frame:StartMoving()
	end
	local function StopDrag()
		frame:StopMovingOrSizing()
		Window:SavePosition()
	end
	for _, handle in ipairs({ frame, frame.Portrait }) do
		handle:RegisterForDrag("LeftButton")
		handle:SetScript("OnDragStart", StartDrag)
		handle:SetScript("OnDragStop", StopDrag)
	end
	frame:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			Menu(frame)
		end
	end)
	frame.Portrait:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	frame.Portrait:SetScript("OnClick", Menu)
	frame.Portrait:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("LootTally")
		GameTooltip:AddLine("Click for options and the test mode.", 1, 1, 1)
		GameTooltip:AddLine("Drag to move, or use the game's Edit Mode.", 1, 1, 1)
		GameTooltip:Show()
	end)
	frame.Portrait:SetScript("OnLeave", GameTooltip_Hide)
	frame.Close:SetScript("OnClick", function()
		if ns.Test.active then
			ns.Test:Stop()
		else
			Window:Close()
		end
	end)

	frame.Zone = Art.Text(frame, "GameFontHighlight", "CENTER")
	frame.Zone:SetPoint("CENTER", frame, "TOPLEFT", 195, -34)
	frame.Status = Art.Text(frame, "GameFontNormalSmall", "CENTER")
	frame.Status:SetPoint("CENTER", frame, "TOPLEFT", 195, -49)

	pages = { rolls = ns.RollsPage.Create(frame), loot = ns.LootPage.Create(frame) }
	for _, this in pairs(pages) do
		this:SetPoint("TOPLEFT", 14, -TOP)
		this:SetPoint("BOTTOMRIGHT", -15, EDGE)
	end
	tabs = {}
	for i, tab in ipairs({ { "rolls", "Rolls" }, { "loot", "Group Loot" } }) do
		tabs[tab[1]] = Art.BottomTab(frame, tab[2], function()
			CancelPlan()
			pinned = true
			Window:Show(tab[1])
		end)
		if i == 1 then
			tabs.rolls:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 8, 1)
		else
			tabs.loot:SetPoint("LEFT", tabs.rolls, "RIGHT", -14, 0)
		end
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

local function HideLater(delay)
	Plan(delay, function()
		if pinned or ns.Test.active or not ns.db.autoHide then
			return
		elseif frame:IsMouseOver() then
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
		if (ns.db.autoShow or ns.Test.active) and (session.batch[1] == drop or not frame:IsShown()) then
			Window:Show("rolls")
		end
	elseif event == "done" and frame:IsShown() then
		local nextDrop = session:Unfinished()
		if not nextDrop then
			Plan(LOOK, function()
				Window:Show("loot")
				HideLater(HIDE)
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

-- Names, prices and group members that come later
for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "GROUP_ROSTER_UPDATE" }) do
	ns.On(event, function() Window:Refresh() end)
end
