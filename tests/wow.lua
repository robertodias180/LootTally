-- A small stand-in for the game: frames with real anchors and sizes, events, timers on a clock of its own, a group and
-- a loot history. Enough to run the whole addon outside the game, and to draw its window (Snapshot, tools/render.py).
local wow = { now = 1000, items = {}, auction = {}, history = {}, group = {}, instance = { "Ashenvale", "none" } }

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local Region = {}
local FONTS = { -- size, colour
	GameFontNormal = { 12, 1, 0.82, 0 }, GameFontHighlight = { 12, 1, 1, 1 }, GameFontDisable = { 12, 0.5, 0.5, 0.5 },
	GameFontHighlightMedium = { 14, 1, 1, 1 }, GameFontHighlightLarge = { 16, 1, 1, 1 },
	GameFontDisableSmall = { 10, 0.5, 0.5, 0.5 },
	GameFontNormalSmall = { 10, 1, 0.82, 0 }, GameFontHighlightSmall = { 10, 1, 1, 1 },
}
local all = {}
local events = {}

local function New(kind, parent, name)
	local region = { kind = kind, parent = parent, points = {}, children = {}, scripts = {}, shown = true, alpha = 1,
		w = 0, h = 0, color = { 1, 1, 1, 1 }, level = parent and parent.kind and (parent.level or 0) + 1 or 0 }
	setmetatable(region, { __index = function(_, key)
		if Region[key] then
			return Region[key]
		elseif type(key) == "string" and key:match("^[A-Z]%l") and not key:match("^Scroll") then
			error("the stand-in has no frame method " .. key, 2)
		end
	end })
	if parent then
		table.insert(parent.children, region)
	end
	if name then
		_G[name] = region
	end
	table.insert(all, region)
	return region
end

local function Nop() end
for _, name in ipairs({ "SetFrameStrata", "SetToplevel", "SetClampedToScreen", "EnableMouse", "SetMovable",
	"SetDontSavePosition", "RegisterForDrag", "RegisterForClicks", "SetWordWrap", "SetPushedTexture",
	"SetHighlightTexture", "SetClampRectInsets", "SetHitRectInsets", "StartMoving", "StopMovingOrSizing" }) do
	Region[name] = Nop
end

function Region:SetPoint(point, a, b, c, d)
	local relative, relativePoint, x, y = self.parent, point, 0, 0
	if type(a) == "number" then
		x, y = a, b
	elseif a then
		relative, relativePoint, x, y = a, b or point, c or 0, d or 0
	end
	assert(relative, "anchored to nothing")
	self.points[point] = { relative, relativePoint, x, y }
end
function Region:ClearAllPoints() self.points = {} end
function Region:SetAllPoints(other)
	self.points = { TOPLEFT = { other or self.parent, "TOPLEFT", 0, 0 },
		BOTTOMRIGHT = { other or self.parent, "BOTTOMRIGHT", 0, 0 } }
end
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetWidth(w) self.w = w end
function Region:SetHeight(h) self.h = h end

local function Plain(text)
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "##"))
end
function Region:GetStringWidth() return #Plain(self.text or "") * self.font[1] * 0.55 end

local X = { LEFT = 0, RIGHT = 1 }
local Y = { TOP = 1, BOTTOM = 0 }
local function Fractions(point)
	return X[point:match("LEFT") or point:match("RIGHT")] or 0.5, Y[point:match("TOP") or point:match("BOTTOM")] or 0.5
end

--- left, bottom, width, height on the screen (y grows upwards).
function Region:GetRect()
	if self == UIParent then
		return 0, 0, self.w, self.h
	end
	local xs, ys = {}, {}
	for point, anchor in pairs(self.points) do
		local l, b, w, h = anchor[1]:GetRect()
		local fx, fy = Fractions(anchor[2])
		local mx, my = Fractions(point)
		-- a single LEFT or RIGHT also gives the middle's height, unless other points give the height
		xs[mx], ys[my] = l + w * fx + anchor[3], b + h * fy + anchor[4]
	end
	local function Resolve(at, size)
		if at[0] and at[1] then
			return at[0], at[1] - at[0]
		elseif at[0] then
			return at[0], size
		elseif at[1] then
			return at[1] - size, size
		end
		return (at[0.5] or 0) - size / 2, size
	end
	local w, h = self.w, self.h
	if self.kind == "FontString" then
		w = w > 0 and w or self:GetStringWidth()
		h = self.font[1] + 2
	end
	local left, width = Resolve(xs, w)
	local bottom, height = Resolve(ys, h)
	return left, bottom, width, height
end
function Region:GetLeft() return (self:GetRect()) end
function Region:GetTop()
	local _, bottom, _, height = self:GetRect()
	return bottom + height
end
function Region:GetWidth() return (select(3, self:GetRect())) end
function Region:GetHeight() return (select(4, self:GetRect())) end

function Region:Run(script, ...)
	if self.scripts[script] then
		self.scripts[script](self, ...)
	end
end
function Region:Show()
	if not self.shown then
		self.shown = true
		self:Run("OnShow")
	end
end
function Region:Hide()
	if self.shown then
		self.shown = false
		self:Run("OnHide")
	end
end
function Region:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Region:IsShown() return self.shown end
function Region:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Region:IsMouseOver() return self.mouseOver or false end
function Region:SetScript(script, fn) self.scripts[script] = fn end
function Region:RegisterEvent(event)
	events[event] = events[event] or {}
	table.insert(events[event], self)
end
function Region:SetAlpha(alpha) self.alpha = alpha end
function Region:SetFrameLevel(level) self.level = level end
function Region:GetFrameLevel() return self.level end

function Region:CreateTexture(_, layer)
	local texture = New("Texture", self)
	texture.layer = layer or "ARTWORK"
	return texture
end
function Region:CreateMaskTexture() return New("Mask", self) end
function Region:AddMaskTexture() self.round = true end
function Region:CreateFontString(_, layer, font)
	local text = New("FontString", self)
	text.layer, text.text = layer, ""
	text:SetFontObject(font)
	return text
end
function Region:SetFontObject(font)
	self.font = assert(FONTS[font], font)
	self.color = { self.font[2], self.font[3], self.font[4], 1 }
end
function Region:SetJustifyH(justify) self.justify = justify end
function Region:SetText(text) self.text = tostring(text) end
function Region:GetText() return self.text end
function Region:SetTextColor(r, g, b) self.color = { assert(r), assert(g), assert(b), 1 } end

function Region:SetTexture(file) self.file, self.solid = assert(file), nil end
function Region:SetTexCoord(left, right, top, bottom) self.coords = { left, right, top, bottom } end
function Region:SetColorTexture(r, g, b, a) self.solid = { r, g, b, a or 1 } end
function Region:SetVertexColor(r, g, b) self.color = { assert(r), assert(g), assert(b), 1 } end
function Region:SetDrawLayer(layer, sublevel) self.layer, self.sublevel = layer, sublevel or 0 end
function Region:GetEffectiveScale() return 1 end
function Region:SetBlendMode(mode) self.blend = mode end
function Region:SetDesaturated(gray) self.gray = gray and true or false end
function Region:SetNormalTexture(file)
	local texture = self:CreateTexture(nil, "ARTWORK")
	texture:SetTexture(file)
	texture:SetAllPoints()
end

function Region:SetStatusBarTexture(file)
	self.fill = self:CreateTexture(nil, "ARTWORK")
	self.fill:SetTexture(file)
	self.fill:SetPoint("TOPLEFT")
	self.fill:SetPoint("BOTTOMLEFT")
end
function Region:SetStatusBarColor(...) self.fill:SetVertexColor(...) end
function Region:SetMinMaxValues() end
function Region:SetValue(value)
	self.value = value
	self.fill.share = value
end
function Region:SetScrollChild(child)
	child:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
	child.clip = self
end
function Region:SetVerticalScroll(scroll) self.scroll = scroll end
-- the box of the Edit Mode
function Region:ShowHighlighted()
	self.selected = false
	self:Show()
end
function Region:ShowSelected()
	self.selected = true
	self:Show()
end

-- The parts of the settings. What they look like here is only close to the game.
local function Box(frame, r, g, b, left, top, right, bottom, layer)
	local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetColorTexture(r, g, b, 1)
	texture:SetPoint("TOPLEFT", left, -top)
	texture:SetPoint("BOTTOMRIGHT", -right, bottom)
	return texture
end

local PARTS = {}
function PARTS.DialogBorderTranslucentTemplate(frame)
	Box(frame.parent, 0.45, 0.45, 0.45, 4, 4, 4, 4) -- it is on its parent's level
	Box(frame.parent, 0.06, 0.06, 0.06, 7, 7, 7, 7)
end
function PARTS.UIPanelCloseButton(frame)
	frame:SetSize(32, 32)
	frame:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
end
function PARTS.UIPanelButtonTemplate(frame)
	local texture = frame:CreateTexture(nil, "BACKGROUND")
	texture:SetTexture("Interface\\Buttons\\UI-Panel-Button-Up")
	texture:SetTexCoord(0, 0.625, 0, 0.6875)
	texture:SetAllPoints()
	local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("CENTER")
	frame.SetText = function(self, value)
		self.text = value
		text:SetText(value)
	end
	frame.SetEnabled = function(self, enabled)
		self.enabled = enabled
		text:SetTextColor(enabled and 1 or 0.5, enabled and 0.82 or 0.5, enabled and 0 or 0.5)
	end
end
function PARTS.UICheckButtonTemplate(frame)
	frame:SetSize(32, 32)
	frame:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
	local mark = frame:CreateTexture(nil, "OVERLAY")
	mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	mark:SetAllPoints()
	frame.SetChecked = function(_, checked) mark:SetShown(checked) end
	frame.GetChecked = function() return mark:IsShown() end
	-- as in the game: a click changes the mark first
	frame.Click = function(self)
		self:SetChecked(not self:GetChecked())
		self:Run("OnClick")
	end
end
function PARTS.WowStyle1DropdownTemplate(frame)
	frame:SetSize(60, 24)
	Box(frame, 0.45, 0.45, 0.45, 0, 0, 0, 0)
	Box(frame, 0.1, 0.1, 0.1, 1, 1, 1, 1, "BORDER")
	local arrow = frame:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
	arrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
	arrow:SetSize(20, 18)
	arrow:SetPoint("RIGHT", -2, 0)
	local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("RIGHT", -26, 0)
	frame.choices = {}
	local function Show()
		for _, choice in ipairs(frame.choices) do
			if choice.get(choice.value) then
				text:SetText(choice.label)
				frame.text = choice.label
			end
		end
	end
	frame.SetEnabled = function(self, enabled)
		self.enabled = enabled
		text:SetTextColor(enabled and 1 or 0.5, enabled and 1 or 0.5, enabled and 1 or 0.5)
	end
	frame.SetupMenu = function(_, build)
		build(frame, { CreateTitle = Nop, CreateRadio = function(_, label, get, set, value)
			table.insert(frame.choices, { label = label, get = get, set = set, value = value })
		end })
		Show()
	end
	frame.Pick = function(_, value)
		for _, choice in ipairs(frame.choices) do
			if choice.value == value then
				choice.set(value)
			end
		end
		Show()
	end
end
function PARTS.MinimalSliderWithSteppersTemplate(frame)
	Box(frame, 0.3, 0.3, 0.3, 19, 14, 19, 14)
	local thumb = frame:CreateTexture(nil, "OVERLAY")
	thumb:SetTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
	thumb:SetTexCoord(0.2, 0.8, 0.125, 0.875)
	thumb:SetSize(14, 18)
	local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("LEFT", frame, "RIGHT", 6, 0)
	local low, high, step, format, callback
	frame.SetValue = function(self, value)
		value = math.max(low, math.min(high, low + math.floor((value - low) / step + 0.5) * step))
		local old = self.value
		self.value = value
		thumb:SetPoint("CENTER", frame, "LEFT", 26 + (frame:GetWidth() - 52) * (value - low) / (high - low), 0)
		text:SetText(format(value))
		if old and old ~= value and callback then
			callback(value)
		end
	end
	frame.Init = function(self, value, from, to, steps, formatters)
		low, high, step, format = from, to, (to - from) / steps, formatters[2]
		self:SetValue(value)
	end
	frame.RegisterCallback = function(_, event, fn, owner)
		assert(event == "OnValueChanged")
		callback = function(value) fn(owner, value) end
	end
	frame.SetEnabled = function(self, enabled)
		self.enabled = enabled
		text:SetTextColor(enabled and 1 or 0.5, enabled and 0.82 or 0.5, enabled and 0 or 0.5)
	end
end
MinimalSliderWithSteppersMixin = { Label = { Left = 1, Right = 2 }, Event = { OnValueChanged = "OnValueChanged" } }

function CreateFrame(kind, name, parent, template)
	local frame = New(kind, parent, name)
	frame.template = template
	if template == "UIPanelScrollFrameTemplate" then
		frame.ScrollBar = New("Slider", frame)
		frame.ScrollBar.w = 16
		frame.ScrollBar:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, -16)
		frame.ScrollBar:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 6, 16)
		for _, part in ipairs({ { "ScrollUpButton-Disabled", "BOTTOM", "TOP", 16, 0.25, 0.75 },
			{ "Knob", "TOP", "TOP", 24, 0.125, 0.875 }, { "ScrollDownButton-Up", "TOP", "BOTTOM", 16, 0.25, 0.75 } }) do
			local texture = frame.ScrollBar:CreateTexture()
			texture:SetTexture("Interface\\Buttons\\UI-ScrollBar-" .. part[1])
			texture:SetTexCoord(0.2, 0.8, part[5], part[6])
			texture:SetSize(18, part[4])
			texture:SetPoint(part[2], frame.ScrollBar, part[3], 0, 0)
		end
	elseif template == "EditModeSystemSelectionTemplate" then
		frame:Hide()
	elseif PARTS[template] then
		PARTS[template](frame)
	end
	return frame
end

---------------------------------------------------------------------------
-- The game around them
---------------------------------------------------------------------------
UIParent = New("Frame")
UIParent.w, UIParent.h = 1366, 768
wow.cursor = { 0, 0 }
function GetCursorPosition() return wow.cursor[1], wow.cursor[2] end
GameTooltip = setmetatable({}, { __index = function() return Nop end })
GameTooltip_Hide = Nop
UNKNOWNOBJECT = "Unknown"
INSTANCE_RESET_SUCCESS = "%s has been reset."
NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) wow.chat = text end }
IsModifiedClick = function() return false end
HandleModifiedItemClick = Nop
-- wow.sounds: what was played
function PlaySound(kit, channel)
	assert(channel == "Master")
	table.insert(wow.sounds, kit)
end
function PlaySoundFile(file, channel)
	assert(channel == "Master")
	local path = file:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/")
	assert(io.open(path), "no such file: " .. path):close()
	table.insert(wow.sounds, path)
end
issecretvalue = function(value) return value == wow.SECRET end
wow.SECRET = {}

local function Color(r, g, b)
	local hex = ("ff%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
	return { r = r, g = g, b = b, hex = "|c" .. hex,
		WrapTextInColorCode = function(_, text) return "|c" .. hex .. text .. "|r" end }
end
RAID_CLASS_COLORS = {
	WARRIOR = Color(0.78, 0.61, 0.43), PALADIN = Color(0.96, 0.55, 0.73), HUNTER = Color(0.67, 0.83, 0.45),
	ROGUE = Color(1, 0.96, 0.41), PRIEST = Color(1, 1, 1), SHAMAN = Color(0, 0.44, 0.87),
	MAGE = Color(0.25, 0.78, 0.92), WARLOCK = Color(0.53, 0.53, 0.93), DRUID = Color(1, 0.49, 0.04),
}
ITEM_QUALITY_COLORS = { [0] = Color(0.62, 0.62, 0.62), Color(1, 1, 1), Color(0.12, 1, 0), Color(0, 0.44, 0.87),
	Color(0.639, 0.208, 0.933), Color(1, 0.5, 0) }

Enum = { EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4,
	Pass = 5 } }

string.trim = function(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end
function CopyTable(from)
	local to = {}
	for key, value in pairs(from) do
		to[key] = type(value) == "table" and CopyTable(value) or value
	end
	return to
end
function GetTime() return wow.now end
function time() return 1798800000 + math.floor(wow.now) end
date = os.date
function tContains(list, value)
	for _, other in ipairs(list) do
		if other == value then
			return true
		end
	end
	return false
end

C_AddOns = { GetAddOnMetadata = function() return "1.2.3" end }
C_Item = {
	GetItemInfo = function(link)
		local item = wow.items[tonumber(link:match("item:(%d+)"))]
		if item and not item.loading then
			return item.name, link, item.quality, 60, 60, "", "", 1, "", item.icon, item.vendor
		end
	end,
	GetItemInfoInstant = function(link)
		local id = tonumber(link:match("item:(%d+)"))
		return id, "", "", "", wow.items[id] and wow.items[id].icon
	end,
}

function wow.InstallAuctionator()
	Auctionator = { API = { v1 = {
		GetAuctionPriceByItemLink = function(_, link) return wow.auction[tonumber(link:match("item:(%d+)"))] end,
		GetAuctionPriceByItemID = function(_, id) return wow.auction[id] end,
	} } }
end

-- group: { { name, class, surname }, ... }, the player first
local function Unit(unit)
	return wow.group[unit == "player" and 1 or tonumber(unit:match("%d+")) + (unit:match("party") and 1 or 0)]
end
function UnitName(unit) return Unit(unit).name, Unit(unit).surname end
function UnitClass(unit) return "", Unit(unit).class end
function UnitIsDeadOrGhost() return wow.ghost or false end
function IsInGroup() return #wow.group > 1 end
function IsInRaid() return #wow.group > 5 end
function GetNumGroupMembers() return #wow.group end
function GetNumSubgroupMembers() return #wow.group - 1 end
function Ambiguate(name) return (name:gsub("%-Home$", "")) end
function GetInstanceInfo()
	return wow.instance[1], wow.instance[2], 1, "", 5, 0, false, wow.instance[3] or 0
end
function GetRealZoneText() return wow.instance[1] end

-- history: [encounterID] = { drop, ... }
C_LootHistory = {
	GetLootHistoryTime = function() return wow.now end,
	GetAllEncounterInfos = function()
		local infos = {}
		for id in pairs(wow.history) do
			table.insert(infos, { encounterID = id })
		end
		return infos
	end,
	GetSortedDropsForEncounter = function(id) return wow.history[id] end,
	GetSortedInfoForDrop = function(id, key)
		for _, drop in ipairs(wow.history[id] or {}) do
			if drop.lootListKey == key then
				return drop
			end
		end
	end,
}
function GetLootRollItemLink(rollID) return wow.rollLinks and wow.rollLinks[rollID] end

MenuResponse = { Refresh = 2 }
YES, NO = "Yes", "No"
StaticPopupDialogs = {}
-- wow.popup: the question on the screen; wow.popup.Yes() answers it
function StaticPopup_Show(which, text1, text2, data)
	local dialog = StaticPopupDialogs[which]
	wow.popup = { text = dialog.text:format(text1, text2), Yes = function()
		wow.popup = nil
		dialog.OnAccept(nil, data)
	end }
end
MenuUtil = { CreateContextMenu = function(owner, build)
	wow.menu = {}
	local root = { CreateTitle = Nop, CreateDivider = Nop }
	function root.CreateCheckbox(_, label, get, set) wow.menu[label] = { get = get, click = set } end
	function root.CreateButton(_, label, click)
		local button = { click = click, enabled = true }
		function button.SetEnabled(_, enabled) button.enabled = enabled end
		wow.menu[label] = button
		return button
	end
	function root.CreateRadio(_, label, get, set, value)
		wow.menu[label] = { get = function() return get(value) end, click = function() set(value) end }
	end
	build(owner, root)
end }

local callbacks = {}
EditModeManagerFrame = { SelectSystem = Nop, ClearSelectedSystem = Nop }
EventRegistry = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end,
	TriggerEvent = function(_, event) if callbacks[event] then callbacks[event]() end end }
InCombatLockdown = function() return false end
UISpecialFrames = {}
function hooksecurefunc(object, name, hook)
	local original = object[name]
	object[name] = function(...)
		original(...)
		hook(...)
	end
end
function wow.EditMode(event) callbacks["EditMode." .. event]() end

---------------------------------------------------------------------------
-- Time and events
---------------------------------------------------------------------------
local timers = {}
C_Timer = { After = function(delay, fn) table.insert(timers, { at = wow.now + delay, fn = fn }) end }

local function Frame()
	for _, region in ipairs(all) do
		if region.scripts.OnUpdate and region:IsVisible() then
			region.scripts.OnUpdate(region, 0.05)
		end
	end
end

--- Lets so many seconds go by.
function wow.Wait(seconds)
	local goal = wow.now + seconds
	while true do
		table.sort(timers, function(a, b) return a.at < b.at end)
		if not timers[1] or timers[1].at > goal then
			break
		end
		local timer = table.remove(timers, 1)
		wow.now = math.max(wow.now, timer.at)
		timer.fn()
		Frame()
	end
	wow.now = goal
	Frame()
end

function wow.Fire(event, ...)
	for _, frame in ipairs(events[event] or {}) do
		frame.scripts.OnEvent(frame, event, ...)
	end
	Frame()
end

--- Loads the addon as the game does: the files of the .toc in order, then the events of a login.
function wow.Login(root)
	all, events, timers, callbacks = { UIParent }, {}, {}, {}
	UIParent.children = {}
	local ns = {}
	for line in io.lines(root .. "/LootTally/LootTally.toc") do
		if line:match("%.lua") then
			assert(loadfile(root .. "/LootTally/" .. line:gsub("\\", "/"):gsub("%s+$", "")))("LootTally", ns)
		end
	end
	wow.Fire("ADDON_LOADED", "LootTally")
	wow.Fire("PLAYER_LOGIN")
	wow.Fire("PLAYER_ENTERING_WORLD")
	wow.Wait(5)
	return ns
end

---------------------------------------------------------------------------
-- What is on the screen, for tools/render.py: one line per picture or text, in drawing order
---------------------------------------------------------------------------
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }

function wow.Snapshot(path)
	local out = assert(io.open(path, "w"))
	local function Walk(frame, alpha, clip)
		if not frame.shown then
			return
		end
		alpha, clip = alpha * frame.alpha, frame.clip or clip
		local regions, frames = {}, {}
		for i, child in ipairs(frame.children) do
			child.index = i
			table.insert(LAYER[child.layer] and regions or frames, child)
		end
		table.sort(regions, function(a, b)
			if a.layer ~= b.layer then
				return LAYER[a.layer] < LAYER[b.layer]
			elseif (a.sublevel or 0) ~= (b.sublevel or 0) then
				return (a.sublevel or 0) < (b.sublevel or 0)
			end
			return a.index < b.index
		end)
		table.sort(frames, function(a, b)
			if a.level ~= b.level then
				return a.level < b.level
			end
			return a.index < b.index
		end)
		for _, region in ipairs(regions) do
			if region.shown then
				local l, b, w, h = region:GetRect()
				local coords, color = region.coords or { 0, 1, 0, 1 }, region.solid or region.color
				if region.share then
					w = select(3, frame:GetRect()) * region.share
					coords = { 0, region.share, 0, 1 }
				end
				local cl, cb, cw, ch = 0, 0, UIParent.w, UIParent.h
				if clip then
					cl, cb, cw, ch = clip:GetRect()
				end
				out:write(table.concat({ region.kind, l, UIParent.h - b - h, w, h, cl, UIParent.h - cb - ch, cw, ch,
					color[1], color[2], color[3], (color[4] or 1) * alpha, coords[1], coords[2], coords[3], coords[4],
					region.round and "round" or region.blend or region.gray and "gray" or "-", region.font and region.font[1] or 0,
					region.justify or "CENTER", region.text or region.solid and "solid" or region.file or "none" }, "\t"), "\n")
			end
		end
		for _, child in ipairs(frames) do
			if child.kind ~= "Mask" then
				Walk(child, alpha, clip)
			end
		end
	end
	Walk(UIParent, 1)
	out:close()
end

return wow
