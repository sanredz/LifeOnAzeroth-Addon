local ADDON, NS = ...

local MAX_ITEMS, MIN_ITEMS, POOL = 15, 5, 40
local W, ROW_H = 470, 24
local win

local function members(key)
  local V = NS.view()
  local D = NS.Ensure()
  if not V or not V.lat or not V.hist or not D then return {} end
  local test = NS.IDX_TEST[key]
  local top
  if key == "F100" then
    local L = {}
    for id, l in pairs(V.lat) do
      if l[1] and l[1] > 0 and l[3] and l[3] > 0 then L[#L + 1] = { l[1] * l[3], id } end
    end
    table.sort(L, function(a, b) return a[1] > b[1] end)
    top = {}
    for i = 1, math.min(100, #L) do top[L[i][2]] = true end
  end
  local out = {}
  for id, l in pairs(V.lat) do
    local c = D.cat[id]
    if c and V.hist[id] and l[1] and l[1] > 0 and l[3] and l[3] > 0 and (top and top[id] or not top and test and test(c)) then
      out[#out + 1] = { id = id, price = l[1], cheap = l[2], listed = l[3] }
    end
  end
  table.sort(out, function(a, b) return a.price * a.listed > b.price * b.listed end)
  local pool = {}
  for i = 1, math.min(#out, POOL * 2) do
    local e = out[i]
    local ok, perDay = pcall(NS.Value.flow, e.id)
    if ok and perDay and perDay >= 1 then
      e.perDay = perDay
      e.liq = perDay * e.price
      pool[#pool + 1] = e
    end
  end
  table.sort(pool, function(a, b) return a.liq > b.liq end)
  for i = #pool, POOL + 1, -1 do pool[i] = nil end
  return pool
end

local function minBudget(pool)
  if #pool < MIN_ITEMS then return nil end
  local p = {}
  for i, e in ipairs(pool) do p[i] = e.price end
  table.sort(p)
  return MIN_ITEMS * p[MIN_ITEMS]
end

function NS.InvestBasket(key, budget)
  local pool = members(key)
  local res = { pool = #pool, min = minBudget(pool), items = {}, spent = 0, budget = budget }
  if not res.min or budget < res.min then return res end
  local n = math.min(MAX_ITEMS, #pool)
  local pick, alloc
  for _ = 1, 20 do
    alloc = budget / n
    pick = {}
    for _, e in ipairs(pool) do
      if #pick >= n then break end
      if e.price <= alloc then pick[#pick + 1] = e end
    end
    if #pick == n or #pick < MIN_ITEMS then break end
    n = #pick
  end
  if #pick < MIN_ITEMS then return res end
  alloc = budget / #pick
  for _, e in ipairs(pick) do
    local cap = math.max(1, math.min(math.floor(e.perDay * 3), e.listed))
    local q = math.max(1, math.min(math.floor(alloc / e.price), cap))
    res.items[#res.items + 1] = { id = e.id, qty = q, price = e.price, cheap = e.cheap, listed = e.listed, perDay = e.perDay, cost = q * e.price }
    res.spent = res.spent + q * e.price
  end
  for _ = 1, 2000 do
    local best
    for _, it in ipairs(res.items) do
      local cap = math.max(1, math.min(math.floor(it.perDay * 3), it.listed))
      if it.qty < cap and it.price <= budget - res.spent and it.cost + it.price <= alloc * 1.25 and (not best or it.cost + it.price < best.cost + best.price) then best = it end
    end
    if not best then break end
    best.qty = best.qty + 1
    best.cost = best.cost + best.price
    res.spent = res.spent + best.price
  end
  for _, it in ipairs(res.items) do
    it.capped = it.qty >= math.max(1, math.min(math.floor(it.perDay * 3), it.listed))
    res.capped = res.capped or it.capped
  end
  table.sort(res.items, function(a, b) return a.cost > b.cost end)
  return res
end

local function searchAH(id)
  local f = AuctionHouseFrame
  if not f or not f:IsShown() then return false end
  local bar = f.SearchBar
  local box = bar and bar.SearchBox
  if not box then return false end
  box:SetText(NS.itemName(id))
  pcall(bar.StartSearch, bar)
  return true
end

local function row(f, i)
  local r = f.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, f.list)
  r:SetSize(W - 32, ROW_H)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = NS.fill(r, 1, 1, 1, 0)
  r.bg:SetAllPoints()
  r.ic = NS.iconBox(r, 18)
  r.ic:SetPoint("LEFT", 4, 0)
  r.nm = NS.text(r, 12, NS.COL.ink)
  r.nm:SetPoint("LEFT", 28, 0)
  r.nm:SetWidth(W - 32 - 28 - 230)
  r.qty = NS.text(r, 12, NS.COL.ink)
  r.qty:SetPoint("RIGHT", -190, 0)
  r.qty:SetWidth(44)
  r.qty:SetJustifyH("RIGHT")
  r.each = NS.text(r, 11, NS.COL.ink2)
  r.each:SetPoint("RIGHT", -96, 0)
  r.each:SetWidth(90)
  r.each:SetJustifyH("RIGHT")
  r.cost = NS.text(r, 12, { 1, 0.949, 0.812 })
  r.cost:SetPoint("RIGHT", -4, 0)
  r.cost:SetWidth(90)
  r.cost:SetJustifyH("RIGHT")
  r:SetScript("OnEnter", function(self)
    self.bg:SetColorTexture(1, 1, 1, 0.05)
    local e = self.e
    if not e then return end
    local m = NS.COL.muted
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(NS.itemName(e.id), NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddDoubleLine("Typical price", NS.coin(e.price), 1, 1, 1, 1, 1, 1)
    if e.cheap and e.cheap > 0 then GameTooltip:AddDoubleLine("Cheapest listed", NS.coin(e.cheap), 1, 1, 1, 1, 1, 1) end
    GameTooltip:AddDoubleLine("Sold per day", e.perDay >= 10 and NS.fmt(e.perDay) or string.format("%.1f", e.perDay), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Listed now", NS.fmt(e.listed), 1, 1, 1, 1, 1, 1)
    if e.capped then GameTooltip:AddLine("Kept to about three days of sales, so you can sell it again.", m[1], m[2], m[3], true) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(AuctionHouseFrame and AuctionHouseFrame:IsShown() and "Click to search the auction house." or "Click to open the item. With the auction house open, click to search for it.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0) GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    if not self.e then return end
    if not searchAH(self.e.id) then NS.OpenItem(self.e.id) end
  end)
  f.rows[i] = r
  return r
end

local function paint()
  local f = win
  local def = NS.def(f.key)
  if not def then f:Hide() return end
  f.icon.icon:SetTexture(NS.iconPath(def[4]))
  f.title:SetText("Invest in " .. NS.shortName(def[2]))
  local g = tonumber(f.box:GetText() or "") or 0
  local res = NS.InvestBasket(f.key, g * 10000)
  for _, r in ipairs(f.rows) do r:Hide() r.e = nil end
  local cut = NS.Value.cut()
  local need = (1 / (1 - cut) - 1) * 100
  if #res.items == 0 then
    f.head:Hide()
    if not res.min then
      f.msg:SetText("Not enough of this index sells every day to build a basket here. Try a bigger index, like Trade goods.")
    else
      f.msg:SetText("This index needs at least " .. NS.color(NS.COL.gold, NS.coin(math.ceil(res.min / 10000) * 10000)) .. " to spread over " .. MIN_ITEMS .. " items.")
    end
    f.msg:Show()
    f.total:SetText("")
    f.note:SetText("")
    f:SetHeight(230)
    return
  end
  f.msg:Hide()
  f.head:Show()
  for i, e in ipairs(res.items) do
    local r = row(f, i)
    r.e = e
    local cat = LOA_DATA.cat[e.id]
    local q = cat and NS.QC[cat[2]] or NS.COL.ink
    r.ic.icon:SetTexture(NS.itemIcon(e.id))
    r.ic:SetQuality(cat and cat[2])
    r.nm:SetText(NS.itemName(e.id))
    r.nm:SetTextColor(q[1], q[2], q[3])
    r.qty:SetText(NS.fmt(e.qty) .. "x")
    r.each:SetText(NS.coin(e.price))
    r.cost:SetText(NS.coin(e.cost))
    r:Show()
  end
  local left = res.budget - res.spent
  local why = res.capped and left > res.budget * 0.1 and ", more than these sell in 3 days" or ""
  f.total:SetText("Total " .. NS.color(NS.COL.gold, NS.coin(res.spent)) .. (left >= 100 and NS.color(NS.COL.muted, "   " .. NS.coin(left) .. " left over" .. why) or ""))
  f.note:SetText(string.format("The auction house keeps %d%% of each sale, so the index has to rise about %.1f%% before this basket makes money. Same gold in each item, picked from the ones that sell most, so it moves with the index. Buy near the typical price.", math.floor(cut * 100 + 0.5), need))
  f:SetHeight(206 + #res.items * ROW_H + (f.note:GetStringHeight() or 0))
end

local function build()
  local f = CreateFrame("Frame", "LifeOnAzerothInvest", UIParent)
  f:SetSize(W, 420)
  f:SetPoint("CENTER", 0, 60)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  NS.fill(f, 0.071, 0.055, 0.035, 0.98):SetAllPoints()
  NS.border(f, NS.COL.frame, 1)
  f.icon = NS.iconBox(f, 28)
  f.icon:SetPoint("TOPLEFT", 16, -14)
  f.title = NS.text(f, 18, NS.COL.title, true)
  f.title:SetPoint("LEFT", f.icon, "RIGHT", 10, 0)
  local close = NS.button(f, 24, 24, "\195\151", 16)
  close:SetPoint("TOPRIGHT", -8, -8)
  close:SetScript("OnClick", function() f:Hide() end)
  local sub = NS.text(f, 11, NS.COL.ink2)
  sub:SetPoint("TOPLEFT", 16, -52)
  sub:SetWidth(W - 32)
  sub:SetWordWrap(true)
  sub:SetText("Spreads your gold evenly over the items in this index that sell most, so your basket rises and falls with it.")
  local lb = NS.text(f, 12, NS.COL.ink)
  lb:SetPoint("TOPLEFT", 16, -88)
  lb:SetText("Gold to spend")
  local box = CreateFrame("EditBox", nil, f)
  box:SetPoint("LEFT", lb, "RIGHT", 12, 0)
  box:SetSize(90, 26)
  box:SetAutoFocus(false)
  box:SetNumeric(true)
  box:SetMaxLetters(7)
  box:SetFont(NS.FONT, 12, "")
  box:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
  box:SetTextInsets(8, 8, 0, 0)
  NS.fill(box, 0, 0, 0, 0.6):SetAllPoints()
  NS.border(box, { 0.353, 0.275, 0.125 }, 1)
  local gi = NS.text(f, 12, NS.COL.ink)
  gi:SetPoint("LEFT", box, "RIGHT", 4, 0)
  gi:SetText("|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t")
  local go = NS.button(f, 70, 26, "Build", 12)
  go:SetPoint("LEFT", box, "RIGHT", 24, 0)
  NS.border(go, NS.COL.frameDim, 1)
  local function run()
    box:ClearFocus()
    NS.db.investGold = tonumber(box:GetText() or "") or NS.db.investGold
    paint()
  end
  go:SetScript("OnClick", run)
  box:SetScript("OnEnterPressed", run)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 16, -124)
  head:SetPoint("TOPRIGHT", -16, -124)
  head:SetHeight(20)
  NS.fill(head, 0, 0, 0, 0.3):SetAllPoints()
  local function hcol(txt, x, w, just)
    local t = NS.text(head, 10, NS.COL.muted)
    if just == "RIGHT" then t:SetPoint("RIGHT", x, 0) else t:SetPoint("LEFT", x, 0) end
    t:SetWidth(w)
    t:SetJustifyH(just or "LEFT")
    t:SetText(txt)
  end
  hcol("ITEM", 28, 120)
  hcol("BUY", -190, 44, "RIGHT")
  hcol("PRICE EACH", -96, 90, "RIGHT")
  hcol("COST", -4, 90, "RIGHT")
  f.head = head
  f.list = CreateFrame("Frame", nil, f)
  f.list:SetPoint("TOPLEFT", 16, -146)
  f.list:SetPoint("TOPRIGHT", -16, -146)
  f.list:SetHeight(MAX_ITEMS * ROW_H)
  f.msg = NS.text(f, 12, NS.COL.ink2)
  f.msg:SetPoint("TOPLEFT", 16, -132)
  f.msg:SetWidth(W - 32)
  f.msg:SetWordWrap(true)
  f.total = NS.text(f, 13, NS.COL.ink)
  f.total:SetPoint("BOTTOMLEFT", f.list, "TOPLEFT", 0, 0)
  f.note = NS.text(f, 11, NS.COL.muted)
  f.note:SetWidth(W - 32)
  f.note:SetWordWrap(true)
  f.note:SetPoint("BOTTOMLEFT", 16, 16)
  f.total:ClearAllPoints()
  f.total:SetPoint("BOTTOMLEFT", f.note, "TOPLEFT", 0, 10)
  f.rows, f.box = {}, box
  tinsert(UISpecialFrames, "LifeOnAzerothInvest")
  return f
end

function NS.OpenInvest(key)
  if not NS.def(key) then return end
  win = win or build()
  win.key = key
  win.box:SetText(tostring(NS.db.investGold or 100))
  win:Show()
  win:Raise()
  paint()
end
