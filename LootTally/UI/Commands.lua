local _, ns = ...

SLASH_LOOTTALLY1 = "/lt"
SLASH_LOOTTALLY2 = "/loottally"
SlashCmdList.LOOTTALLY = function(input)
	input = input:trim():lower()
	if input == "" then
		ns.Window:Toggle()
	elseif input == "history" then
		ns.Window:ShowHistory()
	elseif input == "test" then
		ns.Test:Toggle()
	elseif input == "reset" then
		ns.Window:ResetPosition()
	else
		ns.Print("/lt opens or closes the window, /lt history shows all runs, /lt test turns the test mode on or off, "
			.. "/lt reset puts the window back in its first place.")
	end
end

function LootTally_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then
		ns.Test:Toggle()
	else
		ns.Window:Toggle()
	end
end
