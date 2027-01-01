local _, ns = ...

-- The sound that plays when an item worth a lot is being rolled on.
local Alert = {}
ns.Alert = Alert

local FOLDER = "Interface\\AddOns\\LootTally\\Sounds\\"
local GAP = 3 -- seconds: several valuable items from one boss sound once

--- What can be chosen: { value, name }, or a title. The value is the name of an own file, or the number of one of the
--- game's sounds.
Alert.SOUNDS = {
	"LootTally",
	{ "CashRegister", "Cash Register" },
	{ "CoinsAndBell", "Coins and Bell" },
	{ "FallingCoins", "Falling Coins" },
	"World of Warcraft",
	{ 316446, "Cash Register (game)" },
	{ 316718, "Jackpot Coins" },
	{ 316717, "Jackpot Bell" },
	{ 316770, "Warcraft III Gold" },
	{ 120, "Looting Money" },
	{ 5274, "Auction House" },
	{ 31578, "Epic Loot" },
	{ 63971, "Legendary Loot" },
	{ 878, "Quest Complete" },
	{ 316769, "Fanfare" },
	{ 316736, "Magic Chimes" },
	{ 8960, "Ready Check" },
	{ 8959, "Raid Warning" },
	{ 12889, "Alarm Clock" },
}

local waiting = {} -- [item ID] = link: the client is still loading the item, so its vendor price isn't known
local playedAt

-- On the master channel: it is heard with the sound effects turned off, too.
function Alert.Play(sound)
	if type(sound) == "number" then
		PlaySound(sound, "Master")
	else
		PlaySoundFile(FOLDER .. sound .. ".ogg", "Master")
	end
end

--- Plays the sound if the item is worth enough.
function Alert.Check(link)
	if not ns.db.alert then
		return
	end
	if ns.Items.Value(link) >= ns.db.alertFrom * 10000 then
		if not playedAt or GetTime() - playedAt >= GAP then
			playedAt = GetTime()
			Alert.Play(ns.db.alertSound)
		end
	elseif not select(4, ns.Items.Info(link)) then
		waiting[ns.Items.ID(link)] = link
	end
end

ns.On("GET_ITEM_INFO_RECEIVED", function(itemID)
	local link = waiting[itemID]
	if link then
		waiting[itemID] = nil
		Alert.Check(link)
	end
end)
