local _, ns = ...

-- The window's parts, drawn with the art of the original game: the character panel, the spellbook's side tabs, the
-- skill bars. All of it is still in the client, so the addon ships no pictures.
local Art = {}
ns.Art = Art

Art.ICONS = {
	need = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
	greed = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
	pass = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
}

function Art.Text(parent, font, justify)
	local text = parent:CreateFontString(nil, "OVERLAY", font)
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	return text
end

function Art.ClassColor(class)
	local color = class and RAID_CLASS_COLORS[class] or NORMAL_FONT_COLOR
	return color.r, color.g, color.b
end

local function Texture(parent, layer, file, left, right, top, bottom)
	local texture = parent:CreateTexture(nil, layer)
	texture:SetTexture(file)
	if left then
		texture:SetTexCoord(left, right, top, bottom)
	end
	return texture
end

---------------------------------------------------------------------------
-- The panel: the character panel without its round picture and the stone strip below the title. Four pictures make a
-- panel of 384 x 512, and positions below are in that panel; only the parts that are needed are cut out of it.
---------------------------------------------------------------------------
Art.WIDTH = 335
local PANEL = "Interface\\PaperDollInfoFrame\\UI-Character-General-"
local LEFT, TOP, BOTTOM = 13, 14, 435 -- where the visible panel begins and ends
local RIGHT = 352 -- a little after its right edge
local PLAIN = 100 -- right of the round picture
local TITLE, INSET, MIDDLE, FOOT = { 12, 36 }, { 72, 84 }, 84, { 424, 445 } -- its rows, from and to
Art.TITLE_HEIGHT = TITLE[2] - TOP -- below it the dark inside begins
local ABOVE = Art.TITLE_HEIGHT + INSET[2] - INSET[1] -- height of the title and the inside's upper edge
local BELOW = BOTTOM - FOOT[1]

--- Cuts x1..x2, y1..y2 out of the panel (all within one of its pictures). mirrored: flipped left to right.
local function Cut(frame, x1, x2, y1, y2, mirrored)
	local right, lower = x1 >= 256, y1 >= 256
	local u1, u2 = x1 / 256, x2 / 256
	if right then
		u1, u2 = (x1 - 256) / 128, (x2 - 256) / 128
	end
	local v1, v2 = y1 / 256, y2 / 256
	if lower then
		v1, v2 = v1 - 1, v2 - 1
	end
	if mirrored then
		u1, u2 = u2, u1
	end
	local texture = Texture(frame, "BORDER", PANEL .. (lower and "Bottom" or "Top") .. (right and "Right" or "Left"),
		u1, u2, v1, v2)
	texture:SetSize(x2 - x1, y2 - y1)
	texture.u1, texture.u2 = u1, u2
	return texture
end

-- A row across the panel. At the top left is the round picture, so the left end is the right end mirrored (all the
-- way down, for the two differ a little), and the plain middle fills the rest, again and again in a wide window.
-- y: from the top, or nil for the foot; cap: where the right end begins; overlap: how far the middle goes below the
-- left end. Returns its pieces.
local function Row(frame, rows, y, cap, overlap)
	local from, to = rows[1], rows[2]
	local pieces = {}
	local function Add(x, x1, x2, mirrored)
		local piece = Cut(frame, x1, x2, from, to, mirrored)
		piece:SetPoint(y and "TOPLEFT" or "BOTTOMLEFT", x - LEFT, y or BOTTOM - to)
		table.insert(pieces, piece)
		return piece
	end
	local x = 360 - cap - overlap -- the panel is symmetrical around 180
	local last = 256 + frame:GetWidth() - Art.WIDTH
	while x < last do
		local width = math.min(256 - PLAIN, last - x)
		Add(x, PLAIN, PLAIN + width)
		x = x + width
	end
	Add(last, 256, RIGHT)
	Add(360 - RIGHT, cap, RIGHT, true):SetDrawLayer("BORDER", 1)
	return pieces
end

function Art.Panel(frame, width)
	frame:SetWidth(width or Art.WIDTH)
	Row(frame, TITLE, TOP - TITLE[1], 342, 2)
	Row(frame, INSET, -Art.TITLE_HEIGHT, 336, 0)
	Row(frame, FOOT, nil, 336, 0)
	local behind = frame:CreateTexture(nil, "BACKGROUND") -- the title's ends have gaps
	behind:SetColorTexture(0.05, 0.05, 0.04)
	behind:SetPoint("TOPLEFT", 1, -4)
	behind:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -2, -18)

	-- the middle: one row below the other, as many as the height needs, the last one cut off
	local middle = {}
	function frame:SetPanelHeight(height)
		self:SetHeight(height)
		local y, left, i = -ABOVE, height - ABOVE - BELOW, 0
		while left > 0 or middle[i + 1] do
			i = i + 1
			local from, to = 256, FOOT[1]
			if i == 1 then
				from, to = MIDDLE, 256
			end
			middle[i] = middle[i] or Row(self, { from, to }, y, 336, 0)
			local tall = math.min(to - from, left)
			for _, piece in ipairs(middle[i]) do
				piece:SetShown(tall > 0)
				if tall > 0 then
					local top = from % 256 / 256
					piece:SetHeight(tall)
					piece:SetTexCoord(piece.u1, piece.u2, top, top + tall / 256)
				end
			end
			y, left = y - (to - from), left - (to - from)
		end
	end

	frame.TitleBar = CreateFrame("Frame", nil, frame)
	frame.TitleBar:SetPoint("TOPLEFT")
	frame.TitleBar:SetPoint("TOPRIGHT", -24, 0)
	frame.TitleBar:SetHeight(Art.TITLE_HEIGHT)
	frame.Title = Art.Text(frame.TitleBar, "GameFontNormal", "CENTER")
	frame.Title:SetPoint("CENTER", 2, 1)

	local close = CreateFrame("Button", nil, frame)
	close:SetSize(32, 32)
	close:SetPoint("CENTER", frame, "TOPRIGHT", -8, -11)
	close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
	close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
	frame.Close = close
end

--- A window with the panel's look that can be dragged. onMoved: called after that.
function Art.Window(name, width, onMoved)
	local frame = CreateFrame("Frame", name, UIParent)
	frame:Hide()
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetDontSavePosition(true)
	Art.Panel(frame, width)
	for _, handle in ipairs({ frame, frame.TitleBar }) do
		handle:EnableMouse(true)
		handle:RegisterForDrag("LeftButton")
		handle:SetScript("OnDragStart", function() frame:StartMoving() end)
		handle:SetScript("OnDragStop", function()
			frame:StopMovingOrSizing()
			if onMoved then
				onMoved()
			end
		end)
	end
	return frame
end

---------------------------------------------------------------------------
-- A tab below the panel (Character, Reputation, Skills...)
---------------------------------------------------------------------------
local TAB = "Interface\\PaperDollInfoFrame\\UI-Character-%sTab"

function Art.BottomTab(parent, label, onClick)
	local tab = CreateFrame("Button", nil, parent)
	local text = Art.Text(tab, "GameFontNormalSmall", "CENTER")
	text:SetPoint("CENTER", 0, 2)
	text:SetText(label)
	local middle = math.ceil(text:GetStringWidth()) + 10
	tab:SetSize(middle + 40, 32)

	local function Slices(file, height, bottom)
		local slices = {}
		for i, slice in ipairs({ { 20, 0, 0.15625 }, { middle, 0.15625, 0.84375 }, { 20, 0.84375, 1 } }) do
			slices[i] = Texture(tab, "BACKGROUND", TAB:format(file), slice[2], slice[3], 0, bottom)
			slices[i]:SetSize(slice[1], height)
			if i == 1 then
				slices[i]:SetPoint("TOPLEFT")
			else
				slices[i]:SetPoint("LEFT", slices[i - 1], "RIGHT")
			end
		end
		return slices
	end
	local active, inactive = Slices("Active", 35, 0.546875), Slices("InActive", 32, 1)

	function tab:SetActive(isActive)
		for i = 1, 3 do
			active[i]:SetShown(isActive)
			inactive[i]:SetShown(not isActive)
		end
		text:SetFontObject(isActive and "GameFontHighlightSmall" or "GameFontNormalSmall")
	end
	tab:SetScript("OnClick", onClick)
	tab:SetScript("OnEnter", function() text:SetFontObject("GameFontHighlightSmall") end)
	tab:SetScript("OnLeave", function() ns.Window:Refresh() end)
	return tab
end

---------------------------------------------------------------------------
-- A tab at the panel's side, as in the spellbook, made wider to hold an item and how many want it.
---------------------------------------------------------------------------
local SIDE = "Interface\\SpellBook\\SpellBook-SkillLineTab"

function Art.SideTab(parent)
	local tab = CreateFrame("Button", nil, parent)
	tab:SetSize(70, 42)
	local x = 0
	for _, slice in ipairs({ { 22, 0, 22 }, { 30, 22, 26 }, { 24, 24, 48 } }) do -- width, and from where to where
		local texture = Texture(tab, "BACKGROUND", SIDE, slice[2] / 64, slice[3] / 64, 0, 56 / 64)
		texture:SetSize(slice[1], 56)
		texture:SetPoint("TOPLEFT", x, 5)
		x = x + slice[1]
	end
	local inside = tab:CreateTexture(nil, "BORDER")
	inside:SetColorTexture(0.05, 0.045, 0.04)
	inside:SetPoint("TOPLEFT", 4, -6)
	inside:SetSize(58, 32)

	tab.icon = tab:CreateTexture(nil, "ARTWORK")
	tab.icon:SetSize(28, 28)
	tab.icon:SetPoint("TOPLEFT", 6, -8)
	tab.border = Art.QualityBorder(tab, tab.icon)
	tab.check = Texture(tab, "OVERLAY", "Interface\\Buttons\\CheckButtonHilight")
	tab.check:SetBlendMode("ADD")
	tab.check:SetAllPoints(tab.icon)

	for i, kind in ipairs({ "need", "greed" }) do
		local y = -7 - (i - 1) * 15
		local icon = Texture(tab, "ARTWORK", Art.ICONS[kind])
		icon:SetSize(14, 14)
		icon:SetPoint("TOPLEFT", 37, y)
		tab[kind] = Art.Text(tab, "GameFontHighlightSmall", "CENTER")
		tab[kind]:SetPoint("CENTER", tab, "TOPLEFT", 57, y - 7)
	end
	local highlight = tab:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetColorTexture(1, 0.82, 0, 0.12)
	highlight:SetAllPoints(inside)
	return tab
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
function Art.QualityBorder(parent, icon)
	local border = Texture(parent, "OVERLAY", "Interface\\Common\\WhiteIconFrame")
	border:SetAllPoints(icon)
	return border
end

function Art.ShowItemTooltip(owner, link)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(link)
	local value, source = ns.Items.Value(link)
	if source then
		GameTooltip:AddDoubleLine(source == "auction" and "Counted at auction price" or "Counted at vendor price",
			ns.Items.Money(value), 1, 0.82, 0, 1, 1, 1)
	end
	GameTooltip:Show()
end

--- An item to point at and shift-click. SetItem(link) fills it.
function Art.ItemButton(parent, size)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(size, size)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	button.border = Art.QualityBorder(button, button.icon)
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

	function button:SetItem(link)
		local _, quality, icon = ns.Items.Info(link)
		self.link = link
		self.icon:SetTexture(icon)
		self.border:SetVertexColor(ns.Items.Color(quality))
	end
	button:SetScript("OnEnter", function(self) Art.ShowItemTooltip(self, self.link) end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnClick", function(self)
		if IsModifiedClick() then
			HandleModifiedItemClick(self.link)
		end
	end)
	return button
end

---------------------------------------------------------------------------
-- A bar from the Skills page. SetWinner(true) gives it the golden edge.
---------------------------------------------------------------------------
local BAR = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar"

function Art.SkillBar(parent, height)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetHeight(height)
	bar:SetStatusBarTexture(BAR)
	bar:SetMinMaxValues(0, 1)
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.5)
	local border = bar:CreateTexture(nil, "OVERLAY")
	local above = height * (32 / 13 - 1) / 2 -- the picture is 32 high, the bar inside its edge 13
	border:SetPoint("TOPLEFT", -5, above)
	border:SetPoint("BOTTOMRIGHT", 5, -above)

	function bar:SetWinner(isWinner)
		border:SetTexture(BAR .. (isWinner and "BorderHighlight" or "Border"))
	end
	bar:SetWinner(false)
	return bar
end

---------------------------------------------------------------------------
-- A list that scrolls with the wheel and the classic scroll bar. Its rows go into scroll.content.
---------------------------------------------------------------------------
local SCROLL_BAR = 24

function Art.ScrollList(name, parent, width)
	local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
	scroll.scrollBarHideable = true
	local content = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(content)
	scroll.content = content

	--- Makes the list this high. The bar, and the room for it, are only there when the rows need more.
	function scroll:Fit(rowsHeight, height)
		local needsBar = rowsHeight > height
		local visible = width - (needsBar and SCROLL_BAR or 0)
		self:SetSize(visible, height)
		content:SetSize(visible, rowsHeight)
		self.ScrollBar:SetShown(needsBar)
		if not needsBar then
			self:SetVerticalScroll(0)
		end
	end
	return scroll
end
