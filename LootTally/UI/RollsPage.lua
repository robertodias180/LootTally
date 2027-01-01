local _, ns = ...

-- One item: what it is, how long the roll still runs or who won, and every player's choice and number.
local RollsPage = {}
ns.RollsPage = RollsPage

local Art, Items = ns.Art, ns.Items

local WIDTH = 306
local HEADER, ROW = 64, 23

local FILL = { need = { 0.1, 0.42, 0.12 }, greed = { 0.5, 0.34, 0.06 } }
local CHOICE = { need = "Need", greed = "Greed", pass = "Pass", waiting = "..." }

local page, item, name, counts, timer, timerText, result, scroll, empty
local rows = {}
local shown -- the item drawn last

local function CreateRow(index)
	local row = CreateFrame("Frame", nil, scroll.content)
	row:SetHeight(ROW)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
	row:SetPoint("RIGHT")
	row.choice = row:CreateTexture(nil, "ARTWORK")
	row.choice:SetSize(18, 18)
	row.choice:SetPoint("LEFT", 2, 0)
	row.bar = Art.SkillBar(row, 15)
	row.bar:SetPoint("LEFT", 27, 0)
	row.bar:SetPoint("RIGHT", -5, 0)
	row.name = Art.Text(row.bar, "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", 7, 0)
	row.number = Art.Text(row.bar, "GameFontHighlightSmall", "RIGHT")
	row.number:SetPoint("RIGHT", -8, 0)
	row.crown = row.bar:CreateTexture(nil, "OVERLAY")
	row.crown:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
	row.crown:SetSize(14, 14)
	row.crown:SetPoint("LEFT", row.name, "RIGHT", 5, 0)
	return row
end

local function UpdateRow(row, player, drop)
	local isWinner = player == drop.winner
	local fill = FILL[player.kind]
	local icon = Art.ICONS[player.kind]
	row.choice:SetShown(icon ~= nil)
	if icon then
		row.choice:SetTexture(icon)
	end
	row.bar:SetValue(fill and player.roll and player.roll / 100 or 0)
	if fill then
		row.bar:SetStatusBarColor(fill[1], fill[2], fill[3])
	end
	row.bar:SetWinner(isWinner)
	row.crown:SetShown(isWinner)
	row.name:SetText(player.name)
	row.name:SetTextColor(Art.ClassColor(player.class))
	row.number:SetText(player.roll or CHOICE[player.kind])
	if isWinner then
		row.number:SetTextColor(0.1, 1, 0.1)
	elseif player.roll then
		row.number:SetTextColor(1, 1, 1)
	else
		row.number:SetTextColor(0.5, 0.5, 0.5)
	end
	-- out of the race: passed, or chose Greed while someone rolled Need
	local out = not isWinner and (player.kind == "pass" or drop.done and not player.roll)
	row:SetAlpha(out and 0.55 or 1)
end

function RollsPage.Create(parent)
	page = CreateFrame("Frame", nil, parent)
	item = Art.ItemButton(page, 37)
	item:SetPoint("TOPLEFT", 2, -2)
	name = Art.Text(page, "GameFontNormal")
	name:SetPoint("TOPLEFT", 47, -5)
	name:SetWidth(WIDTH - 50)
	counts = Art.Text(page, "GameFontHighlightSmall")
	counts:SetPoint("TOPLEFT", 47, -22)
	timer = Art.SkillBar(page, 11)
	timer:SetPoint("TOPLEFT", 5, -46)
	timer:SetPoint("RIGHT", -5, 0)
	timer:SetStatusBarColor(0.15, 0.25, 0.6)
	timerText = Art.Text(timer, "GameFontHighlightSmall", "CENTER")
	timerText:SetPoint("CENTER")
	result = Art.Text(page, "GameFontNormalSmall", "CENTER")
	result:SetPoint("TOP", 0, -46)
	scroll = Art.ScrollList("LootTallyRollsScroll", page, WIDTH)
	scroll:SetPoint("TOPLEFT", 0, -HEADER)
	empty = Art.Text(page, "GameFontDisable", "CENTER")
	empty:SetPoint("CENTER", 0, 10)
	empty:SetText("Nothing is being rolled on.")
	return page
end

--- The height this page would like to have for so many players.
function RollsPage.Height(players)
	return HEADER + players * ROW
end

function RollsPage.Refresh(height, drop)
	for _, part in ipairs({ item, name, counts, scroll }) do
		part:SetShown(drop ~= nil)
	end
	empty:SetShown(drop == nil)
	timer:SetShown(drop ~= nil and not drop.done)
	result:SetShown(drop ~= nil and drop.done)
	if not drop then
		return
	end
	if drop ~= shown then
		shown = drop
		scroll:SetVerticalScroll(0)
	end
	item:SetItem(drop.link)
	local itemName, quality = Items.Info(drop.link)
	name:SetText(itemName)
	name:SetTextColor(Items.Color(quality))

	local number = ns.Session.Counts(drop)
	local parts = {}
	for _, kind in ipairs({ "need", "greed", "pass" }) do
		table.insert(parts, ("|T%s:15:15:0:-1|t %d %s"):format(Art.ICONS[kind], number[kind], CHOICE[kind]))
	end
	counts:SetText(table.concat(parts, "   "))

	timerText:SetText(number.waiting > 0 and ("Waiting for %d"):format(number.waiting) or "")
	local winner = drop.winner
	if winner then
		result:SetText(("%s won with %s%s"):format(winner.name, CHOICE[winner.kind],
			winner.roll and " " .. winner.roll or ""))
	else
		result:SetText("Everyone passed")
	end

	scroll:Fit(#drop.players * ROW, height - HEADER)
	for i, player in ipairs(drop.players) do
		rows[i] = rows[i] or CreateRow(i)
		UpdateRow(rows[i], player, drop)
		rows[i]:Show()
	end
	for i = #drop.players + 1, #rows do
		rows[i]:Hide()
	end
	RollsPage.Tick(drop)
end

--- The time left runs on between updates.
function RollsPage.Tick(drop)
	if drop and not drop.done then
		local left = drop.TimeLeft and drop.TimeLeft()
		timer:SetValue(left and math.min(1, math.max(0, left)) or 0)
	end
end
