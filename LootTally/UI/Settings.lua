local _, ns = ...

-- The box with all settings, made of the same parts as those of the game's own frames in the Edit Mode. It opens with
-- a click on the window there, or from the right-click menu at any time.
local Settings = {}
ns.Settings = Settings

local Art, Window = ns.Art, ns.Window

local WIDTH, EDGE, ROW, LABEL, CONTROL = 385, 20, 34, 105, 205
local TITLE, FOOT = 46, 60 -- above and below the rows
local ROWS = 4
local NEXT_TO = 10 -- distance to the window
local MODES = {
	{ "auto", "Auto: as high as it needs" },
	{ "grow", "Grow up to a maximum" },
	{ "fixed", "Fixed height" },
}

local box, mode, slider, sliderLabel
local checks = {}
local updating = false

local function Row(index, text)
	local label = Art.Text(box, "GameFontHighlightMedium")
	label:SetPoint("LEFT", box, "TOPLEFT", EDGE, -TITLE - (index - 0.5) * ROW)
	label:SetText(text)
	return label
end

local function CreateMode()
	mode = CreateFrame("DropdownButton", nil, box, "WowStyle1DropdownTemplate")
	mode:SetPoint("LEFT", Row(1, "Height"), "LEFT", LABEL, 0)
	mode:SetWidth(CONTROL)
	mode:SetupMenu(function(_, root)
		for _, choice in ipairs(MODES) do
			root:CreateRadio(choice[2], function(value) return ns.db.heightMode == value end, function(value)
				ns.db.heightMode = value
				Window:Refresh()
			end, choice[1])
		end
	end)
end

local function CreateSlider()
	sliderLabel = Row(2, "")
	slider = CreateFrame("Frame", nil, box, "MinimalSliderWithSteppersTemplate")
	slider:SetSize(CONTROL, 32)
	slider:SetPoint("LEFT", sliderLabel, "LEFT", LABEL, 0)
	local low, high, step = Window.MIN_HEIGHT, Window.MAX_HEIGHT, Window.HEIGHT_STEP
	slider:Init(ns.db.height, low, high, (high - low) / step, {
		[MinimalSliderWithSteppersMixin.Label.Right] = function(value) return math.floor(value + 0.5) end,
	})
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if not updating then
			Window:SetHeight(value)
		end
	end, Settings)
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

	CreateMode()
	CreateSlider()
	CreateCheck(3, "autoShow", "Open when something is rolled on")
	CreateCheck(4, "autoHide", ("Hide %d seconds after the last roll"):format(Window.HIDE))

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
	updating = true
	slider:SetValue(ns.db.height)
	slider:SetEnabled(ns.db.heightMode ~= "auto")
	updating = false
	sliderLabel:SetText(ns.db.heightMode == "fixed" and "Height" or "Max Height")
	local shade = ns.db.heightMode == "auto" and 0.5 or 1
	sliderLabel:SetTextColor(shade, shade, shade)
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
