local _, ns = ...

-- The box with all settings, made of the same parts as those of the game's own frames in the Edit Mode. It opens with
-- a click on the window there, or from the right-click menu at any time.
local Settings = {}
ns.Settings = Settings

local Art, Window = ns.Art, ns.Window

local WIDTH, EDGE, ROW, LABEL, CONTROL = 400, 20, 34, 105, 205
local TITLE, FOOT = 46, 60 -- above and below the rows
local ROWS = 8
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


-- The steps of the slider for the value, in gold: small ones where most items are
local GOLD = {}
for _, part in ipairs({ { 10, 100, 5 }, { 125, 300, 25 }, { 350, 1000, 50 } }) do
	for gold = part[1], part[2], part[3] do
		table.insert(GOLD, gold)
	end
end

local box, height, closeAfter, alertFrom, alertSound
local checks = {}
local updating = false

local function Row(index, text)
	local label = Art.Text(box, "GameFontHighlightMedium")
	label:SetPoint("LEFT", box, "TOPLEFT", EDGE, -TITLE - (index - 0.5) * ROW)
	label:SetText(text)
	return label
end

-- choices: { value, name }, or a title. onPick(value) can return what the menu does then; otherwise it closes.
local function CreateDropdown(index, text, key, choices, onPick)
	local dropdown = CreateFrame("DropdownButton", nil, box, "WowStyle1DropdownTemplate")
	dropdown.label = Row(index, text)
	dropdown:SetPoint("LEFT", dropdown.label, "LEFT", LABEL, 0)
	dropdown:SetWidth(CONTROL)
	dropdown:SetupMenu(function(_, root)
		for _, choice in ipairs(choices) do
			if type(choice) == "string" then
				root:CreateTitle(choice)
			else
				root:CreateRadio(choice[2], function(value) return ns.db[key] == value end, function(value)
					ns.db[key] = value
					Window:Refresh()
					Settings:Update()
					return onPick and onPick(value)
				end, choice[1])
			end
		end
	end)
	return dropdown
end

-- show(value): the text beside it
local function CreateSlider(index, text, value, low, high, step, show, set)
	local slider = CreateFrame("Frame", nil, box, "MinimalSliderWithSteppersTemplate")
	slider.label = Row(index, text)
	slider:SetSize(CONTROL, 32)
	slider:SetPoint("LEFT", slider.label, "LEFT", LABEL, 0)
	slider:Init(value, low, high, (high - low) / step, {
		[MinimalSliderWithSteppersMixin.Label.Right] = function(now) return show(math.floor(now + 0.5)) end,
	})
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, now)
		if not updating then
			set(now)
		end
	end, Settings)
	return slider
end

local function Enable(control, enabled)
	control:SetEnabled(enabled)
	local shade = enabled and 1 or 0.5
	control.label:SetTextColor(shade, shade, shade)
end

local function UpdateSlider(slider, value, enabled)
	updating = true
	slider:SetValue(value)
	Enable(slider, enabled)
	updating = false
end

local function CreateCheck(index, key, text)
	local check = CreateFrame("CheckButton", nil, box, "UICheckButtonTemplate")
	check:SetPoint("LEFT", box, "TOPLEFT", EDGE - 5, -TITLE - (index - 0.5) * ROW)
	check:SetHitRectInsets(0, 32 - WIDTH + 2 * EDGE, 0, 0) -- the text can be clicked too
	local label = Row(index, text)
	label:SetPoint("LEFT", box, "TOPLEFT", EDGE + 30, -TITLE - (index - 0.5) * ROW)
	check:SetScript("OnClick", function(self)
		ns.db[key] = self:GetChecked() and true or false
		Settings:Update()
	end)
	checks[key] = check
end

-- The step of the slider for so much gold
local function GoldStep(gold)
	for step, value in ipairs(GOLD) do
		if value >= gold then
			return step
		end
	end
	return #GOLD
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
	height = CreateSlider(2, "", ns.db.height, Window.MIN_HEIGHT, Window.MAX_HEIGHT, Window.HEIGHT_STEP, tostring,
		function(value) Window:SetHeight(value) end)
	CreateDropdown(3, "Close", "close", CLOSINGS)
	closeAfter = CreateSlider(4, "Close After", ns.db.closeAfter, 5, 30, 1, function(value) return value .. " s" end,
		function(value) ns.db.closeAfter = math.floor(value + 0.5) end)
	CreateCheck(5, "autoShow", "Open when something is rolled on")
	CreateCheck(6, "alert", "Play a sound when a valuable item drops")
	alertFrom = CreateSlider(7, "Min Value", GoldStep(ns.db.alertFrom), 1, #GOLD, 1,
		function(step) return ns.Items.Money(GOLD[step] * 10000) end,
		function(step) ns.db.alertFrom = GOLD[math.floor(step + 0.5)] end)
	alertSound = CreateDropdown(8, "Sound", "alertSound", ns.Alert.SOUNDS, function(sound)
		ns.Alert.Play(sound)
		return MenuResponse.Refresh -- stays open, to try the next one
	end)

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
	UpdateSlider(alertFrom, GoldStep(ns.db.alertFrom), ns.db.alert)
	Enable(alertSound, ns.db.alert)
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
