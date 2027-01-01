local _, ns = ...

-- The box with all settings, made of the same parts as those of the game's own frames in the Edit Mode. It opens with
-- a click on the window there, or from the right-click menu at any time.
local Settings = {}
ns.Settings = Settings

local Art, Window = ns.Art, ns.Window

local WIDTH, EDGE, ROW, LABEL, CONTROL = 385, 20, 34, 105, 205
local TITLE, FOOT = 46, 60 -- above and below the rows
local ROWS = 5
local NEXT_TO = 10 -- distance to the window
local HEIGHTS = {
	{ "auto", "Auto: as high as it needs" },
	{ "grow", "Grow up to a maximum" },
	{ "fixed", "Fixed height" },
}
local CLOSINGS = {
	{ "timer", "After the last roll" },
	{ "leave", "When leaving the dungeon" },
	{ "never", "Never by itself" },
}

local box, height, closeAfter
local checks = {}
local updating = false

local function Row(index, text)
	local label = Art.Text(box, "GameFontHighlightMedium")
	label:SetPoint("LEFT", box, "TOPLEFT", EDGE, -TITLE - (index - 0.5) * ROW)
	label:SetText(text)
	return label
end

local function CreateDropdown(index, text, key, choices)
	local dropdown = CreateFrame("DropdownButton", nil, box, "WowStyle1DropdownTemplate")
	dropdown:SetPoint("LEFT", Row(index, text), "LEFT", LABEL, 0)
	dropdown:SetWidth(CONTROL)
	dropdown:SetupMenu(function(_, root)
		for _, choice in ipairs(choices) do
			root:CreateRadio(choice[2], function(value) return ns.db[key] == value end, function(value)
				ns.db[key] = value
				Window:Refresh()
				Settings:Update()
			end, choice[1])
		end
	end)
end

local function CreateSlider(index, text, value, low, high, step, unit, set)
	local slider = CreateFrame("Frame", nil, box, "MinimalSliderWithSteppersTemplate")
	slider.label = Row(index, text)
	slider:SetSize(CONTROL, 32)
	slider:SetPoint("LEFT", slider.label, "LEFT", LABEL, 0)
	slider:Init(value, low, high, (high - low) / step, {
		[MinimalSliderWithSteppersMixin.Label.Right] = function(now) return math.floor(now + 0.5) .. unit end,
	})
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, now)
		if not updating then
			set(now)
		end
	end, Settings)
	return slider
end

local function UpdateSlider(slider, value, enabled)
	updating = true
	slider:SetValue(value)
	slider:SetEnabled(enabled)
	updating = false
	local shade = enabled and 1 or 0.5
	slider.label:SetTextColor(shade, shade, shade)
end

local function CreateCheck(index, key, text)
	local check = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
	check:SetPoint("LEFT", box, "TOPLEFT", EDGE - 5, -TITLE - (index - 0.5) * ROW)
	check:SetHitRectInsets(0, 32 - WIDTH + 2 * EDGE, 0, 0) -- the text can be clicked too
	local label = Row(index, text)
	label:SetPoint("LEFT", box, "TOPLEFT", EDGE + 30, -TITLE - (index - 0.5) * ROW)
	check:SetScript("OnClick", function(self)
		ns.db[key] = self:GetChecked() and true or false
	end)
	checks[key] = check
end

local function Create()
	box = CreateFrame("Frame", "LootTallySettings", UIParent)
	box:Hide()
	box:SetSize(WIDTH, TITLE + ROWS * ROW + FOOT)
	box:SetFrameStrata("DIALOG")
	box:SetFrameLevel(200)
	box:SetClampedToScreen(true)
	box:SetMovable(true)
	box:SetDontSavePosition(true)
	box:EnableMouse(true)
	box:RegisterForDrag("LeftButton")
	box:SetScript("OnDragStart", function() box:StartMoving() end)
	box:SetScript("OnDragStop", function() box:StopMovingOrSizing() end)
	box:SetScript("OnHide", function()
		box:StopMovingOrSizing()
		Window:Refresh()
		if Settings.onHide then
			Settings.onHide()
		end
	end)
	CreateFrame("Frame", nil, box, "DialogBorderTranslucentTemplate")
	local title = Art.Text(box, "GameFontHighlightLarge", "CENTER")
	title:SetPoint("TOP", 0, -15)
	title:SetText("LootTally")
	local close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT")
	close:SetScript("OnClick", function() box:Hide() end)
	table.insert(UISpecialFrames, "LootTallySettings") -- closes with Escape

	CreateDropdown(1, "Height", "heightMode", HEIGHTS)
	height = CreateSlider(2, "", ns.db.height, Window.MIN_HEIGHT, Window.MAX_HEIGHT, Window.HEIGHT_STEP, "",
		function(value) Window:SetHeight(value) end)
	CreateDropdown(3, "Close", "close", CLOSINGS)
	closeAfter = CreateSlider(4, "Close After", ns.db.closeAfter, 5, 30, 1, " s",
		function(value) ns.db.closeAfter = math.floor(value + 0.5) end)
	CreateCheck(5, "autoShow", "Open when something is rolled on")

	local reset = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
	reset:SetSize(180, 28)
	reset:SetPoint("BOTTOM", 0, EDGE)
	reset:SetText("Reset Position")
	reset:SetScript("OnClick", function() Window:ResetPosition() end)
end

--- Brings the box up to date with the settings, e.g. while the window's edge is dragged.
function Settings:Update()
	if not self:IsShown() then
		return
	end
	UpdateSlider(height, ns.db.height, ns.db.heightMode ~= "auto")
	height.label:SetText(ns.db.heightMode == "fixed" and "Fixed At" or "Max Height")
	UpdateSlider(closeAfter, ns.db.closeAfter, ns.db.close == "timer")
	for key, check in pairs(checks) do
		check:SetChecked(ns.db[key])
	end
end

function Settings:IsShown()
	return box ~= nil and box:IsShown()
end

--- Opens beside the window, on the side that has room.
function Settings:Show()
	if not box then
		Create()
	end
	local frame = Window.frame
	box:ClearAllPoints()
	if frame:GetLeft() > WIDTH + NEXT_TO then
		box:SetPoint("TOPRIGHT", frame, "TOPLEFT", -NEXT_TO, 0)
	else
		box:SetPoint("TOPLEFT", frame, "TOPRIGHT", Window.SIDE_TABS + NEXT_TO, 0)
	end
	box:Show()
	self:Update()
	Window:Refresh()
end

function Settings:Hide()
	if box then
		box:Hide()
	end
end
