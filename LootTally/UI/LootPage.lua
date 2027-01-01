local _, ns = ...

-- Everyone in the group, what they got in this run and what that is worth.
local LootPage = {}
ns.LootPage = LootPage

local Art, Items = ns.Art, ns.Items

local WIDTH = 306
local FOOTER, LINE = 24, 20 -- the totals below; the line with a player's name
local ICON, STEP, PER_LINE = 27, 30, 9

local page, scroll, total, number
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
	scroll:SetPoint("TOPLEFT")
	number = Art.Text(page, "GameFontNormalSmall")
	number:SetPoint("BOTTOMLEFT", 4, 5)
	total = Art.Text(page, "GameFontHighlight", "RIGHT")
	total:SetPoint("BOTTOMRIGHT", -6, 4)
	return page
end

--- The height this page would like to have.
function LootPage.Height(standings)
	local height = FOOTER
	for _, player in ipairs(standings) do
		height = height + RowHeight(player)
	end
	return height
end

function LootPage.Refresh(height, standings, value, count)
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
	scroll:Fit(y, height - FOOTER)
	number:SetText(count == 1 and "1 item" or count .. " items")
	total:SetText("Total  " .. Items.Money(value))
end
