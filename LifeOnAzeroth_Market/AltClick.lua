-- Alt+click an item or recipe to look it up in the Market.
local ADDON, NS = ...

local RECIPE_PREFIX = { Pattern = true, Plans = true, Recipe = true, Formula = true, Schematic = true }

local function plain(v)
  if v ~= nil and not (issecretvalue and issecretvalue(v)) then return v end
end

local function linkID(link)
  link = plain(link)
  return link and tonumber(string.match(link, "item:(%d+)"))
end

local function itemName(id)
  local c = LOA_DATA.cat[id]
  return c and c[1] or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id))
end

-- The item a recipe spell makes: the Market's own table first, then the game.
local function madeBy(spellID)
  for _, line in ipairs(NS.RECIPES or {}) do
    local item, spell = string.match(line, "^(%d+) (%d+) ")
    if tonumber(spell) == spellID and tonumber(item) > 0 then return tonumber(item) end
  end
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeItemLink then
    local ok, link = pcall(C_TradeSkillUI.GetRecipeItemLink, spellID)
    if ok then return linkID(link) end
  end
end

-- "Pattern: X" and friends become X, when X is on the auction house.
local function crafted(id)
  local kind, name = string.match(itemName(id) or "", "^(%a+): (.+)$")
  if not RECIPE_PREFIX[kind] then return id end
  for other, c in pairs(LOA_DATA.cat) do
    if c[1] == name then return other end
  end
  return id
end

-- A recipe row under the mouse (profession window or WhatsTraining), which may have no tooltip.
local function rowRecipe()
  local foci = GetMouseFoci and GetMouseFoci()
  local f = foci and foci[1]
  if not f or (f.IsForbidden and f:IsForbidden()) then return end
  local d = f.data
  if not d and f.GetElementData then d = f:GetElementData() end
  if type(d) == "table" and d.GetData then d = d:GetData() end
  if type(d) ~= "table" then return end
  local r = d.recipeInfo or d.recipe
  return type(r) == "table" and plain(r.recipeID or r.spell) or nil
end

-- Action bar buttons (the game's and bar addons'): Alt+click there already casts on yourself.
local function onActionButton()
  local foci = GetMouseFoci and GetMouseFoci()
  local f = foci and foci[1]
  if not f or (f.IsForbidden and f:IsForbidden()) then return false end
  if type(f.action) == "number" then return true end
  return f.GetAttribute ~= nil and (f:GetAttribute("type") ~= nil or f:GetAttribute("action") ~= nil)
end

local function underMouse()
  local ok, spell = pcall(rowRecipe)
  if ok and spell then return madeBy(spell) end
  if not GameTooltip:IsShown() then return end
  local _, link = GameTooltip:GetItem()
  local id = linkID(link)
  if id then return crafted(id) end
  local _, spellID = GameTooltip:GetSpell()
  spellID = plain(spellID)
  if spellID then return madeBy(spellID) end
end

local function lookUp()
  if not LOA_DATA or not LOA_DATA.cat then return end
  local id = underMouse()
  if not id then return end
  local listed = LOA_DATA.cat[id]
  local name = itemName(id)
  if not listed and not name then return end
  if not (NS.Main() and NS.Main():IsShown()) then NS.Toggle() end
  if listed then
    NS.OpenItem(id)
  else
    -- Not on the auction house: show the search saying so.
    if NS.CloseItem then NS.CloseItem() end
    local box = NS.Main().body and NS.Main().body.search
    if box then box:SetText(name) end
  end
end

local atAuctionHouse = false

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
watcher:RegisterEvent("AUCTION_HOUSE_SHOW")
watcher:RegisterEvent("AUCTION_HOUSE_CLOSED")
watcher:SetScript("OnEvent", function(_, event, button)
  if event ~= "GLOBAL_MOUSE_DOWN" then
    -- Stand aside at the auction house, where other addons use Alt+click.
    atAuctionHouse = event == "AUCTION_HOUSE_SHOW"
    return
  end
  if atAuctionHouse then return end
  if button ~= "LeftButton" or not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown() then return end
  local ok, err = pcall(function() if not onActionButton() then lookUp() end end)
  if not ok then geterrorhandler()(err) end
end)
