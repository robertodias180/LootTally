local _, ns = ...

-- What an item is and what it is worth.
local Items = {}
ns.Items = Items

local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

function Items.ID(link)
	return tonumber(link:match("item:(%d+)"))
end

-- A link says its own quality, either as a number (|cnIQ4:) or as a colour (|cffa335ee).
local function QualityFromLink(link)
	local quality = tonumber(link:match("|cnIQ(%d)"))
	if quality then
		return quality
	end
	local hex = link:match("|cff(%x%x%x%x%x%x)")
	for i, color in pairs(ITEM_QUALITY_COLORS) do
		if hex and color.hex and color.hex:lower():find(hex:lower(), 1, true) then
			return i
		end
	end
	return 1
end

--- name, quality, icon, vendor price of one (nil while the client is still loading the item).
function Items.Info(link)
	local name, _, quality, _, _, _, _, _, _, icon, sellPrice = C_Item.GetItemInfo(link)
	if name then
		return name, quality, icon, sellPrice
	end
	icon = select(5, C_Item.GetItemInfoInstant(link))
	return link:match("%[(.-)%]") or "?", QualityFromLink(link), icon or UNKNOWN_ICON, nil
end

function Items.Color(quality)
	local color = ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]
	return color.r, color.g, color.b
end

-- Auctionator's last seen price. Its link lookup tells gear versions apart; the plain item is the fallback.
local function AuctionPrice(link)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not api then
		return nil
	end
	local ok, price = pcall(api.GetAuctionPriceByItemLink, "LootTally", link)
	if not ok or not price then
		ok, price = pcall(api.GetAuctionPriceByItemID, "LootTally", Items.ID(link))
	end
	return ok and price or nil
end

--- The higher of the vendor and the auction house price in copper, and which one it is ("vendor", "auction" or nil).
function Items.Value(link)
	local _, _, _, vendor = Items.Info(link)
	local auction = AuctionPrice(link) or 0
	vendor = vendor or 0
	if auction > vendor then
		return auction, "auction"
	end
	return vendor, vendor > 0 and "vendor" or nil
end

local COIN = "%d|TInterface\\MoneyFrame\\UI-%sIcon:12:12:2:0|t"

--- Copper as coins. At most the two largest kinds, so a column of them stays narrow.
function Items.Money(copper)
	copper = math.floor(copper)
	local gold, silver = math.floor(copper / 10000), math.floor(copper / 100) % 100
	local parts = {}
	if gold > 0 then
		table.insert(parts, COIN:format(gold, "Gold"))
	end
	if silver > 0 then
		table.insert(parts, COIN:format(silver, "Silver"))
	end
	if gold == 0 and (copper % 100 > 0 or silver == 0) then
		table.insert(parts, COIN:format(copper % 100, "Copper"))
	end
	return table.concat(parts, " ")
end
