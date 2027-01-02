local ADDON, ns = ...

local VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"

SLASH_LOOTTALLY1 = "/lt"
SLASH_LOOTTALLY2 = "/loottally"
SlashCmdList.LOOTTALLY = function(input)
	input = input:trim():lower()
	if input == "" then
		ns.Window:Toggle()
	elseif input == "history" then
		ns.HistoryWindow:Toggle()
	elseif input == "test" then
		ns.Test:Toggle()
	elseif input == "names" then -- to find out why someone isn't recognised
		local name, surname = UnitName("player")
		ns.Print(("version %s, the game calls you %s / %s, the loot history %s"):format(VERSION, tostring(name),
			tostring(surname), tostring(ns.charDB.me)))
	elseif input == "reset" then
		ns.Window:ResetPosition()
	else
		ns.Print("/lt opens or closes the window, /lt history shows earlier runs, "
			.. "/lt test turns the test mode on or off, /lt reset puts the window back in its first place.")
	end
end

function LootTally_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then
		ns.HistoryWindow:Toggle()
	else
		ns.Window:Toggle()
	end
end

function LootTally_OnAddonCompartmentEnter(_, button)
	GameTooltip:SetOwner(button, "ANCHOR_LEFT")
	GameTooltip:SetText("LootTally " .. VERSION)
	GameTooltip:AddLine("Click: rolls and group loot", 1, 1, 1)
	GameTooltip:AddLine("Right-click: history", 1, 1, 1)
	GameTooltip:Show()
end

function LootTally_OnAddonCompartmentLeave()
	GameTooltip:Hide()
end
