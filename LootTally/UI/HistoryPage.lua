local _, ns = ...

-- The list of all runs: where, when, what you got and what the whole group got. A click shows a run's loot beside it.
local HistoryPage = {}
ns.HistoryPage = HistoryPage

local Art, Items, History = ns.Art, ns.Items, ns.History

local WIDTH = 306
local FOOTER, ROW = 24, 38

local page, scroll, number, total
local rows = {}

local function CreateRow(index)
	local row = CreateFrame("Button", nil, scroll.content)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
	row:SetPoint("RIGHT")
	row:SetHeight(ROW)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.mine = Art.Text(row, "GameFontHighlight", "RIGHT")
	row.mine:SetPoint("TOPRIGHT", -6, -5)
	row.all = Art.Text(row, "GameFontDisableSmall", "RIGHT")
	row.all:SetPoint("TOPRIGHT", -6, -21)
	row.title = Art.Text(row, "GameFontNormal")
	row.title:SetPoint("TOPLEFT", 4, -5)
	row.title:SetPoint("RIGHT", row.mine, "LEFT", -8, 0)
	row.detail = Art.Text(row, "GameFontHighlightSmall")
	row.detail:SetPoint("TOPLEFT", 4, -21)
	row.detail:SetPoint("RIGHT", row.all, "LEFT", -8, 0)
	local line = row:CreateTexture(nil, "BACKGROUND")
	line:SetColorTexture(1, 0.82, 0, 0.15)
	line:SetPoint("BOTTOMLEFT", 2, 0)
	line:SetPoint("BOTTOMRIGHT", -4, 0)
	line:SetHeight(1)
	row.picked = row:CreateTexture(nil, "BACKGROUND")
	row.picked:SetAllPoints()
	row.picked:SetColorTexture(1, 0.82, 0, 0.18)
	local highlight = row:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 0.82, 0, 0.1)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			ns.HistoryWindow:Menu(self, self.run)
		else
			ns.HistoryWindow:Pick(self.run)
		end
	end)
	return row
end

function HistoryPage.Create(parent)
	page = CreateFrame("Frame", nil, parent)
	scroll = Art.ScrollList("LootTallyHistoryScroll", page, WIDTH)
	scroll:SetPoint("TOPLEFT")
	number = Art.Text(page, "GameFontNormalSmall")
	number:SetPoint("BOTTOMLEFT", 4, 5)
	total = Art.Text(page, "GameFontHighlight", "RIGHT")
	total:SetPoint("BOTTOMRIGHT", -6, 4)
	return page
end

--- picked: the run whose loot is shown; me: the player's name, if it isn't the real one
function HistoryPage.Refresh(height, runs, picked, me)
	local sum = 0
	for i, run in ipairs(runs) do
		rows[i] = rows[i] or CreateRow(i)
		local row = rows[i]
		local standings, value = History.Standings(run)
		local mine, myName = 0, me or ns.Me(run)
		for _, player in ipairs(standings) do
			if player.name == myName then
				mine = player.value
			end
		end
		sum = sum + mine
		local title, detail = History.Title(run)
		row.run = run
		row.picked:SetShown(run == picked)
		row.title:SetText(title)
		row.detail:SetText(run.inside and detail .. "  |cff1eff00now|r" or detail)
		row.mine:SetText("You  " .. Items.Money(mine))
		row.all:SetText("Group  " .. Items.Money(value))
		row:Show()
	end
	for i = #runs + 1, #rows do
		rows[i]:Hide()
	end
	scroll:Fit(#runs * ROW, height - FOOTER)
	number:SetText(#runs == 1 and "1 run" or #runs .. " runs")
	total:SetText("You in all  " .. Items.Money(sum))
end
