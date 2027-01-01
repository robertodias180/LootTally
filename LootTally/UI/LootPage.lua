local _, ns = ...

-- Everyone in the group, what they got in a run and what that is worth. Two of them: the run going on in the window,
-- and the one picked in the history.
local LootPage = {}
ns.LootPage = LootPage

local Art, Items = ns.Art, ns.Items

local WIDTH = 306
local FOOTER, LINE = 24, 20 -- the totals below; the line with a player's name
local HEAD = 24 -- the line above a run from the history
local ICON, STEP, PER_LINE = 27, 30, 9

local function CreateRow(scroll)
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

local Page = {}

--- scrollName: the name of its list. hasHead: with a line above it, page.title and page.detail.
function LootPage.Create(parent, scrollName, hasHead)
	local page = CreateFrame("Frame", nil, parent)
	for name, method in pairs(Page) do
		page[name] = method
	end
	page.rows, page.top = {}, hasHead and HEAD or 0
	page.scroll = Art.ScrollList(scrollName, page, WIDTH)
	page.scroll:SetPoint("TOPLEFT", 0, -page.top)
	if hasHead then
		page.title = Art.Text(page, "GameFontHighlight")
		page.title:SetPoint("TOPLEFT", 4, -4)
		page.detail = Art.Text(page, "GameFontDisableSmall", "RIGHT")
		page.detail:SetPoint("TOPRIGHT", -6, -5)
		page.title:SetPoint("RIGHT", page.detail, "LEFT", -8, 0)
	end
	page.number = Art.Text(page, "GameFontNormalSmall")
	page.number:SetPoint("BOTTOMLEFT", 4, 5)
	page.total = Art.Text(page, "GameFontHighlight", "RIGHT")
	page.total:SetPoint("BOTTOMRIGHT", -6, 4)
	return page
end

--- The height this page would like to have.
function Page:WantedHeight(standings)
	local height = FOOTER + self.top
	for _, player in ipairs(standings) do
		height = height + RowHeight(player)
	end
	return height
end

function Page:Draw(height, standings, value, count)
	local y = 0
	for i, player in ipairs(standings) do
		local row = self.rows[i] or CreateRow(self.scroll)
		self.rows[i] = row
		UpdateRow(row, player)
		row:SetHeight(RowHeight(player))
		row:SetPoint("TOPLEFT", 0, -y)
		row:Show()
		y = y + RowHeight(player)
	end
	for i = #standings + 1, #self.rows do
		self.rows[i]:Hide()
	end
	self.scroll:Fit(y, height - FOOTER - self.top)
	self.number:SetText(count == 1 and "1 item" or count .. " items")
	self.total:SetText("Total  " .. Items.Money(value))
end
