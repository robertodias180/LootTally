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
-- The panel: four pieces made for a window of 335 x 421. Shorter windows leave out a part of its middle.
---------------------------------------------------------------------------
Art.WIDTH, Art.MAX_HEIGHT = 335, 421
local PANEL = "Interface\\PaperDollInfoFrame\\UI-Character-General-"
local OFFSET_X, OFFSET_Y = -13, 14 -- the pictures have an empty edge
local TOP, BOTTOM, SHADOW = 256, 179, 10 -- height of the upper pieces, of the lower ones, and their shadow

function Art.Panel(frame, portrait)
	frame:SetWidth(Art.WIDTH)
	local pieces = {}
	for _, name in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight" }) do
		pieces[name] = Texture(frame, "BORDER", PANEL .. name)
		pieces[name]:SetWidth(name:find("Left") and 256 or 128)
	end
	pieces.TopLeft:SetPoint("TOPLEFT", OFFSET_X, OFFSET_Y)
	pieces.TopRight:SetPoint("TOPLEFT", pieces.TopLeft, "TOPRIGHT")
	pieces.BottomLeft:SetPoint("BOTTOMLEFT", OFFSET_X, -SHADOW)
	pieces.BottomRight:SetPoint("BOTTOMLEFT", pieces.BottomLeft, "BOTTOMRIGHT")

	function frame:SetPanelHeight(height)
		self:SetHeight(height)
		local top = math.min(TOP, height + OFFSET_Y - 60)
		local bottom = height + OFFSET_Y - top
		for _, side in ipairs({ "Left", "Right" }) do
			pieces["Top" .. side]:SetHeight(top)
			pieces["Top" .. side]:SetTexCoord(0, 1, 0, top / 256)
			pieces["Bottom" .. side]:SetHeight(bottom + SHADOW)
			pieces["Bottom" .. side]:SetTexCoord(0, 1, (BOTTOM - bottom) / 256, (BOTTOM + SHADOW) / 256)
		end
	end

	local button = CreateFrame("Button", nil, frame)
	button:SetSize(60, 60)
	button:SetPoint("TOPLEFT", -6, 8)
	button:SetFrameLevel(frame:GetFrameLevel())
	local picture = frame:CreateTexture(nil, "BACKGROUND")
	picture:SetAllPoints(button)
	picture:SetTexture(portrait)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE",
		"CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(picture)
	picture:AddMaskTexture(mask)
	frame.Portrait = button

	frame.Title = Art.Text(frame, "GameFontNormal", "CENTER")
	frame.Title:SetPoint("CENTER", frame, "TOPLEFT", 187, -10)

	local close = CreateFrame("Button", nil, frame)
	close:SetSize(32, 32)
	close:SetPoint("CENTER", frame, "TOPRIGHT", -8, -11)
	close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
	close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
	frame.Close = close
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
