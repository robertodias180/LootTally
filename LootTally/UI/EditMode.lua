local _, ns = ...

-- The window in the game's Edit Mode: it shows up with the test mode's loot in the usual blue box and is dragged like
-- everything else there. A click opens its settings; its lower edge can be dragged to set the height. Place and height
-- are kept by LootTally, not in the game's layouts.
local selection, edge
local startedTest = false

local function CreateEdge(frame)
	edge = CreateFrame("Button", nil, selection)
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
		local height = frame:GetTop() - y / frame:GetEffectiveScale() + edge.offset
		ns.Window:SetHeight(math.min(height, ns.Window:RoomBelow()))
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
end

local function Select()
	if ns.Settings:IsShown() then
		return -- the click may be the start of dragging the window
	end
	if not InCombatLockdown() then
		EventRegistry:TriggerEvent("EditModeExternal.hideDialog") -- what other addons have selected
		EditModeManagerFrame:ClearSelectedSystem()
	end
	selection:ShowSelected()
	ns.Settings:Show()
end

-- Only one thing is selected at a time: something else was clicked.
local function Unselect()
	if ns.Window.editing then
		ns.Settings:Hide()
	end
end

local function Create(frame)
	selection = CreateFrame("Frame", nil, frame, "EditModeSystemSelectionTemplate")
	selection:SetAllPoints()
	selection:SetFrameStrata("DIALOG")
	selection.system = { GetSystemName = function() return "LootTally" end }
	-- the template's own scripts are for the game's frames
	selection:SetScript("OnMouseDown", Select)
	selection:SetScript("OnDragStart", function() frame:StartMoving() end)
	selection:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		ns.Window:SavePosition()
	end)
	CreateEdge(frame)
	ns.Settings.onHide = function()
		if ns.Window.editing then
			selection:ShowHighlighted()
		end
	end
	hooksecurefunc(EditModeManagerFrame, "SelectSystem", Unselect)
	EventRegistry:RegisterCallback("EditModeExternal.hideDialog", Unselect, ns)
end

--- The edge can't be dragged while the height takes care of itself.
function ns.UpdateEdge()
	if edge then
		edge:SetShown(ns.db.heightMode ~= "auto")
	end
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
			ns.Test:Start(true)
		end
		ns.Window:SetEditing(true)
		selection:ShowHighlighted()
	end, ns)
	EventRegistry:RegisterCallback("EditMode.Exit", function()
		ns.Window:SetEditing(false)
		ns.Settings:Hide()
		if selection then
			selection:Hide()
		end
		if startedTest then
			startedTest = false
			ns.Test:Stop()
		end
	end, ns)
end)
