local _, ns = ...

-- The window in the game's Edit Mode: it shows up with the test mode's loot in the usual blue box and is dragged like
-- everything else there. Its lower edge sets the height, a button whether it may be lower than that while there is
-- little to show. Place and height are kept by LootTally, not in the game's layouts.
local selection, heightButton
local startedTest = false

local function UpdateButton()
	heightButton:SetText((ns.db.fixedHeight and "Height: always %d" or "Height: grows up to %d"):format(ns.db.height))
end

local function CreateHeightControls(frame)
	local edge = CreateFrame("Button", nil, selection)
	edge:SetPoint("BOTTOMLEFT")
	edge:SetPoint("BOTTOMRIGHT")
	edge:SetHeight(18)
	local line = edge:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.9)
	line:SetPoint("BOTTOMLEFT", 2, 1)
	line:SetPoint("BOTTOMRIGHT", -2, 1)
	line:SetHeight(3)
	local grip = edge:CreateTexture(nil, "OVERLAY")
	grip:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	local highlight = edge:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 0.82, 0, 0.25)

	local function FollowMouse()
		local _, y = GetCursorPosition()
		ns.Window:SetHeight(frame:GetTop() - y / frame:GetEffectiveScale() + edge.offset)
		UpdateButton()
	end
	edge:SetScript("OnMouseDown", function(self)
		local _, y = GetCursorPosition()
		self.offset = y / frame:GetEffectiveScale() - frame:GetTop() + frame:GetHeight()
		self:SetScript("OnUpdate", FollowMouse)
	end)
	local function Stop(self)
		self:SetScript("OnUpdate", nil)
	end
	edge:SetScript("OnMouseUp", Stop)
	edge:SetScript("OnHide", Stop)
	edge:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Drag up or down to set the height")
		GameTooltip:Show()
	end)
	edge:SetScript("OnLeave", GameTooltip_Hide)

	heightButton = CreateFrame("Button", nil, selection, "UIPanelButtonTemplate")
	heightButton:SetSize(190, 22)
	heightButton:SetPoint("BOTTOM", 0, 22)
	heightButton:SetScript("OnClick", function()
		ns.db.fixedHeight = not ns.db.fixedHeight
		UpdateButton()
	end)
	heightButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Click to change")
		GameTooltip:AddLine("Grows up to: as high as the loot needs, and no higher than this. Then it scrolls.", 1, 1, 1,
			true)
		GameTooltip:AddLine("Always: this high, however much there is to show.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	heightButton:SetScript("OnLeave", GameTooltip_Hide)
end

local function Create(frame)
	selection = CreateFrame("Frame", nil, frame, "EditModeSystemSelectionTemplate")
	selection:SetAllPoints()
	selection:SetFrameStrata("DIALOG")
	selection.system = { GetSystemName = function() return "LootTally" end }
	-- the template's own scripts are for the game's frames
	selection:SetScript("OnMouseDown", function(self) self:ShowSelected() end)
	selection:SetScript("OnDragStart", function() frame:StartMoving() end)
	selection:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		ns.Window:SavePosition()
	end)
	CreateHeightControls(frame)
end

ns.On("PLAYER_LOGIN", function()
	if not EventRegistry or not EditModeManagerFrame then
		return
	end
	EventRegistry:RegisterCallback("EditMode.Enter", function()
		if not selection then
			Create(ns.Window.frame)
		end
		if not ns.Test.active and not ns.Window.frame:IsShown() then
			startedTest = true
			ns.Test:Start()
		end
		ns.Window:SetEditing(true)
		UpdateButton()
		selection:ShowHighlighted()
	end, ns)
	EventRegistry:RegisterCallback("EditMode.Exit", function()
		if selection then
			selection:Hide()
		end
		ns.Window:SetEditing(false)
		if startedTest then
			startedTest = false
			ns.Test:Stop()
		end
	end, ns)
end)
