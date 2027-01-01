local ADDON, ns = ...

-- Options are shared by all characters; the current run's loot belongs to one.
local OPTIONS = {
	autoShow = true, -- open the window when something is being rolled on
	close = "timer", -- by itself: "timer": a while after the last roll; "leave": when leaving the dungeon; "never"
	closeAfter = 20, -- seconds the group's loot stays
	heightMode = "grow", -- "auto": as high as it needs; "grow": the same, but no higher than height; "fixed": height
	height = 380,
	alert = true, -- play a sound when a valuable item drops
	alertFrom = 30, -- valuable: from so much gold
	alertSound = "CashRegister", -- see Alert.lua
}

local handlers = {}
local frame = CreateFrame("Frame")

--- Calls fn(...) with the event's arguments. Several files can listen to the same event.
function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		frame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

frame:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event]) do
		fn(...)
	end
end)

--- The value, or nil while the game keeps it secret from addons (using a secret value raises an error).
function ns.Plain(value)
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

function ns.Print(text)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffd100LootTally:|r " .. text)
end

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON then
		return
	end
	LootTallyDB = LootTallyDB or {}
	LootTallyCharDB = LootTallyCharDB or {}
	if LootTallyDB.fixedHeight then -- 0.2.0
		LootTallyDB.heightMode = "fixed"
	end
	if LootTallyDB.autoHide == false then -- 0.3.0
		LootTallyDB.close = "never"
	end
	LootTallyDB.fixedHeight, LootTallyDB.autoHide = nil, nil
	for key, value in pairs(OPTIONS) do
		if LootTallyDB[key] == nil then
			LootTallyDB[key] = value
		end
	end
	ns.db, ns.charDB = LootTallyDB, LootTallyCharDB
end)
