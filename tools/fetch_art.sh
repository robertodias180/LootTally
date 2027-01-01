#!/bin/sh
# Downloads the game pictures the window uses (as PNG, from the public export of WoW: Forever's art) into build/art, for
# tools/render.py. They are Blizzard's: build/ is not in the repository.
set -e
cd "$(dirname "$0")/.."
mkdir -p build
[ -d build/art ] || git clone -q --depth 1 --filter=blob:none --no-checkout -b forever \
	https://github.com/Gethe/wow-ui-textures build/art
cd build/art
git config core.ignorecase false
git sparse-checkout init --no-cone
git sparse-checkout set '/PaperDollInfoFrame/UI-C*' '/SPELLBOOK/SpellBook-SkillLineTab.PNG' '/Buttons/UI-GroupLoot-*' \
	'/Buttons/UI-Panel-MinimizeButton-Up.PNG' '/Buttons/CheckButtonHilight.PNG' '/COMMON/WhiteIconFrame.PNG' \
	'/Buttons/UI-ScrollBar-*' '/Buttons/UI-CheckBox-*' '/Buttons/UI-Panel-Button-Up.PNG' '/CHATFRAME/UI-ChatIM-SizeGrabber-Up.PNG' \
	'/GROUPFRAME/UI-Group-LeaderIcon.PNG' '/MONEYFRAME/UI-*' '/ICONS/INV_Helmet_36.PNG' \
	'/ICONS/INV_Misc_Cape_20.PNG' '/ICONS/INV_Weapon_ShortBlade_25.PNG' '/ICONS/INV_Bracer_09.PNG' \
	'/ICONS/INV_Jewelry_Ring_15.PNG' '/ICONS/INV_Hammer_05.PNG' '/ICONS/INV_Chest_Chain_07.PNG' \
	'/ICONS/INV_Chest_Cloth_17.PNG'
git checkout -q
