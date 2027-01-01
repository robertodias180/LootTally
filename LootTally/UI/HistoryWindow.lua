local _, ns = ...

-- The history: a large window in the middle of the screen, with all runs at the left and the loot of one at the right.
-- It is only there to look something up: it always opens in the middle, Escape closes it, and rolls leave it alone.
local HistoryWindow = {}
ns.HistoryWindow = HistoryWindow

local Art, History = ns.Art, ns.History

local WIDTH, HEIGHT = 672, 500
local TOP, EDGE, SIDE = Art.TITLE_HEIGHT + 8, 10, 14 -- from the panel's edge to the pages
local PAGE = 306 -- width of one

local frame, list, loot, line, empty
local picked -- the run whose loot is shown
local dirty = false

local function Draw()
	dirty = false
	local session = ns.Window:Session()
	local runs = History.List(session)
	if not tContains(runs, picked) then
		picked = runs[1]
	end
	empty:SetShown(not picked)
	for _, part in ipairs({ list, loot, line }) do
		part:SetShown(picked ~= nil)
	end
	if picked then
		local height = HEIGHT - TOP - EDGE
		ns.HistoryPage.Refresh(height, runs, picked, session.me or UnitName("player"))
		local title, detail = History.Title(picked)
		loot.title:SetText(title)
		loot.detail:SetText(detail)
		loot:Draw(height, History.Standings(picked))
	end
end

--- Redraws with the next frame.
function HistoryWindow:Refresh()
	dirty = true
end

--- Shows a run's loot.
function HistoryWindow:Pick(run)
	picked = run
	loot.scroll:SetVerticalScroll(0)
	Draw()
end

function HistoryWindow:Toggle()
	if frame:IsShown() then
		frame:Hide()
		return
	end
	frame:ClearAllPoints()
	frame:SetPoint("CENTER")
	frame:Show()
	self:Pick(nil) -- the latest
end

function HistoryWindow:Menu(owner, run)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle((History.Title(run)))
		root:CreateButton("Delete this run", function()
			if run == ns.Rolls.session.run then
				ns.Rolls.Reset()
			else
				History.Remove(ns.Window:Session(), run)
			end
			HistoryWindow:Refresh()
		end)
	end)
end

ns.On("PLAYER_LOGIN", function()
	frame = Art.Window("LootTallyHistoryFrame", WIDTH)
	frame:SetFrameStrata("HIGH")
	frame:SetPanelHeight(HEIGHT)
	frame.Title:SetText("Loot History")
	table.insert(UISpecialFrames, "LootTallyHistoryFrame") -- closes with Escape
	list = ns.HistoryPage.Create(frame)
	list:SetPoint("TOPLEFT", SIDE, -TOP)
	loot = ns.LootPage.Create(frame, "LootTallyPastLootScroll", true)
	loot:SetPoint("TOPRIGHT", -SIDE - 1, -TOP)
	for _, page in ipairs({ list, loot }) do
		page:SetSize(PAGE, HEIGHT - TOP - EDGE)
	end
	line = frame:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.2)
	line:SetPoint("TOP", 0, -TOP)
	line:SetSize(1, HEIGHT - TOP - EDGE)
	empty = Art.Text(frame, "GameFontDisable", "CENTER")
	empty:SetPoint("CENTER")
	empty:SetText("Runs with loot will be listed here")
	frame.Close:SetScript("OnClick", function() frame:Hide() end)
	frame:SetScript("OnHide", function() frame:StopMovingOrSizing() end)
	frame:SetScript("OnUpdate", function()
		if dirty then
			Draw()
		end
	end)
	HistoryWindow.frame, HistoryWindow.loot = frame, loot
end)
