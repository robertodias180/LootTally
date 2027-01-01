local _, ns = ...

-- The window in the game's Edit Mode: it shows up with the test mode's loot in the usual blue box and is dragged like
-- everything else there. Its place is kept by LootTally, not in the game's layouts.
local selection
local startedTest = false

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
		selection:ShowHighlighted()
	end, ns)
	EventRegistry:RegisterCallback("EditMode.Exit", function()
		if selection then
			selection:Hide()
		end
		if startedTest then
			startedTest = false
			ns.Test:Stop()
		end
	end, ns)
end)
