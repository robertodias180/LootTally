std = "lua51"
max_line_length = 120
codes = true
exclude_files = { "build/**", "dist/**" }
ignore = { "212/self" }

files["LootTally/**"] = {
	globals = { "LootTallyDB", "LootTallyCharDB", "SLASH_LOOTTALLY1", "SLASH_LOOTTALLY2", "SlashCmdList", "StaticPopupDialogs",
		"LootTally_OnAddonCompartmentClick", "LootTally_OnAddonCompartmentEnter",
		"LootTally_OnAddonCompartmentLeave" },
	read_globals = { "Ambiguate", "Auctionator", "CopyTable", "CreateFrame", "C_AddOns", "C_Item", "C_LootHistory", "C_Timer",
		"DEFAULT_CHAT_FRAME", "EditModeManagerFrame", "Enum", "EventRegistry", "GameTooltip", "GameTooltip_Hide",
		"GetCursorPosition", "GetInstanceInfo", "GetLootRollItemLink", "GetNumGroupMembers", "GetNumSubgroupMembers", "GetRealZoneText",
		"GetTime", "HandleModifiedItemClick", "INSTANCE_RESET_SUCCESS", "hooksecurefunc", "InCombatLockdown", "IsInGroup", "IsInRaid", "IsModifiedClick",
		"ITEM_QUALITY_COLORS", "issecretvalue", "MenuResponse", "MenuUtil", "MinimalSliderWithSteppersMixin", "NO", "NORMAL_FONT_COLOR", "PlaySound", "PlaySoundFile", "RAID_CLASS_COLORS", "StaticPopup_Show", "YES", "time",
		"UIParent", "UISpecialFrames", "date", "tContains", "UnitClass", "UnitIsDeadOrGhost", "UnitName", "UNKNOWNOBJECT", string = { fields = { "trim" } } },
}
files["tests/**"] = { allow_defined_top = true, ignore = { "111", "112", "113", "122", "142", "143", "131" } }
