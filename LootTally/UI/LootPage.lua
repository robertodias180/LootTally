local _, ns = ...

-- Everyone in the group, what they got in a run and what that is worth: the run going on, or one from the history.
local LootPage = {}
ns.LootPage = LootPage

local Art, Items = ns.Art, ns.Items

local WIDTH = 306
local FOOTER, LINE = 24, 20 -- the totals below; the line with a player's name
local HEAD = 24 -- the line above a run from the history
local ICON, STEP, PER_LINE = 27, 30, 9

local page, scroll, total, number, head
local shown -- the run drawn last
local rows = {}

local function CreateRow()
	local row = CreateFrame("Frame", nil, scroll.content)
	row:SetPoint("RIGHT")
	row.name = Art.Text(row, "GameFontNormal")
	row.name:SetPoint("TOPLEFT", 4, -4)
	row.value = Art.Text(row, "GameFontHighlight", "RIGHT")
	row.value:SetPoint("TOPRIGHT", -6, -4)
	local line = row:CreateTexture(nil, "BACKGROUND")
	line:SetColorTexture(1, 0.82, 0, 0.15)
	line:SetPoint("BOTTOMLEFT", 2, 0)
	line:SetPoint("BOTTOMRIGHT", -4, 0)
	line:SetHeight(1)
	row.items = {}
	return row
end

local function RowHeight(player)
	return LINE + math.ceil(#player.items / PER_LINE) * STEP + 4
end

local function UpdateRow(row, player)
	row.name:SetText(player.name)
	row.name:SetTextColor(Art.ClassColor(player.class))
	if #player.items > 0 then
		row.value:SetText(Items.Money(player.value))
		row.value:SetTextColor(1, 1, 1)
	else
		row.value:SetText("No items")
		row.value:SetTextColor(0.5, 0.5, 0.5)
	end
	for i, link in ipairs(player.items) do
		if not row.items[i] then
			row.items[i] = Art.ItemButton(row, ICON)
			row.items[i]:SetPoint("TOPLEFT", 4 + (i - 1) % PER_LINE * STEP, -LINE - math.floor((i - 1) / PER_LINE) * STEP)
		end
		row.items[i]:SetItem(link)
		row.items[i]:Show()
	end
	for i = #player.items + 1, #row.items do
		row.items[i]:Hide()
	end
end

function LootPage.Create(parent)
	page = CreateFrame("Frame", nil, parent)
	scroll = Art.ScrollList("LootTallyLootScroll", page, WIDTH)
	head = CreateFrame("Frame", nil, page)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD)
	local back = CreateFrame("Button", nil, head, "UIPanelButtonTemplate")
	back:SetSize(70, 20)
	back:SetPoint("TOPLEFT", 2, 0)
	back:SetText("Back")
	back:SetScript("OnClick", function() ns.Window:ShowRun(nil) end)
	head.detail = Art.Text(head, "GameFontHighlightSmall", "RIGHT")
	head.detail:SetPoint("LEFT", back, "RIGHT", 8, 0)
	head.detail:SetPoint("RIGHT", -6, 0)
	page.Back = back
	number = Art.Text(page, "GameFontNormalSmall")
	number:SetPoint("BOTTOMLEFT", 4, 5)
	total = Art.Text(page, "GameFontHighlight", "RIGHT")
	total:SetPoint("BOTTOMRIGHT", -6, 4)
	return page
end

--- The height this page would like to have.
function LootPage.Height(standings, past)
	local height = FOOTER + (past and HEAD or 0)
	for _, player in ipairs(standings) do
		height = height + RowHeight(player)
	end
	return height
end

--- past: the run, if it is one from the history
function LootPage.Refresh(height, standings, value, count, past)
	local top = past and HEAD or 0
	head:SetShown(past ~= nil)
	if past then
		head.detail:SetText((select(2, ns.History.Title(past))))
	end
	scroll:SetPoint("TOPLEFT", 0, -top)
	if past ~= shown then
		shown = past
		scroll:SetVerticalScroll(0)
	end
	local y = 0
	for i, player in ipairs(standings) do
		rows[i] = rows[i] or CreateRow()
		UpdateRow(rows[i], player)
		rows[i]:SetHeight(RowHeight(player))
		rows[i]:SetPoint("TOPLEFT", 0, -y)
		rows[i]:Show()
		y = y + RowHeight(player)
	end
	for i = #standings + 1, #rows do
		rows[i]:Hide()
	end
	scroll:Fit(y, height - FOOTER - top)
	number:SetText(count == 1 and "1 item" or count .. " items")
	total:SetText("Total  " .. Items.Money(value))
end
