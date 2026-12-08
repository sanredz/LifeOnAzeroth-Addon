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

local function needFor(pool, n)
  if #pool < n then return nil end
  local p = {}
  for i, e in ipairs(pool) do p[i] = e.price end
  table.sort(p)
  return n * p[n]
end

function NS.InvestBasket(key, budget)
  local pool = members(key)
  local full = math.min(MAX_ITEMS, #pool)
  local res = { pool = #pool, min = needFor(pool, MIN_ITEMS), full = full, rec = full >= MIN_ITEMS and needFor(pool, full) or nil, items = {}, spent = 0, budget = budget }
  if not res.min or budget < res.min then return res end
  local pick, alloc
  for n = math.min(MAX_ITEMS, #pool), MIN_ITEMS, -1 do
    alloc = budget / n
    local p = {}
    for _, e in ipairs(pool) do
      if #p >= n then break end
      if e.price <= alloc then p[#p + 1] = e end
    end
    if #p == n then pick = p break end
  end
  if not pick then return res end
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
  if not bar or not bar.StartSearch then return false end
  local name = NS.itemName(id)
  if bar.SetSearchText then
    pcall(bar.SetSearchText, bar, name)
  elseif bar.SearchBox then
    bar.SearchBox:SetText(name)
  else
    return false
  end
  pcall(bar.StartSearch, bar)
  return true
end
NS.SearchAH = searchAH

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
  f.res = res
  f.track:SetShown(#res.items > 0)
  local gold = function(c) return NS.color(NS.COL.gold, NS.coin(math.ceil(c / 10000) * 10000)) end
  if res.rec and #res.items > 0 and #res.items < res.full then
    f.rec:SetText(NS.color(NS.COL.title2, "Only " .. #res.items .. " items, so this basket can swing a lot more than the index. ") .. NS.color(NS.COL.ink2, "About " .. gold(res.rec) .. " spreads it over " .. res.full .. "."))
  elseif res.rec then
    f.rec:SetText(NS.color(NS.COL.muted, "The more items, the closer it follows the index. " .. res.full .. " items need about ") .. gold(res.rec) .. NS.color(NS.COL.muted, "."))
  else
    f.rec:SetText("")
  end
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
    f:SetHeight(250)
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
  f:SetHeight(226 + #res.items * ROW_H + (f.note:GetStringHeight() or 0))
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
  head:SetPoint("TOPLEFT", 16, -144)
  head:SetPoint("TOPRIGHT", -16, -144)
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
  f.list:SetPoint("TOPLEFT", 16, -166)
  f.list:SetPoint("TOPRIGHT", -16, -166)
  f.list:SetHeight(MAX_ITEMS * ROW_H)
  f.msg = NS.text(f, 12, NS.COL.ink2)
  f.msg:SetPoint("TOPLEFT", 16, -152)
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
  f.track = NS.button(f, 116, 26, "Start tracking", 12)
  f.track:SetPoint("BOTTOMRIGHT", f.note, "TOPRIGHT", 0, 2)
  NS.border(f.track, NS.COL.frame, 1)
  f.track:SetOn(true)
  f.track:SetScript("OnLeave", function(self) self:SetOn(true) GameTooltip:Hide() end)
  f.track:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Track this basket", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine("What you buy of these items on the AH from now on counts toward it, up to the amounts on the list. Follow it on the Investments tab.", NS.COL.ink2[1], NS.COL.ink2[2], NS.COL.ink2[3], true)
    GameTooltip:Show()
  end)
  f.track:SetScript("OnClick", function()
    if f.res and #f.res.items > 0 then
      NS.InvestStart(f.key, f.res)
      f:Hide()
    end
  end)
  f.rec = NS.text(f, 11, NS.COL.muted)
  f.rec:SetPoint("TOPLEFT", 16, -122)
  f.rec:SetWidth(W - 32)
  f.rec:SetWordWrap(true)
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

local DAY = 86400

local function list()
  local db = NS.db
  if type(db.inv) ~= "table" then db.inv = {} end
  local mx = {}
  for _, inv in ipairs(db.inv) do if inv.num then mx[inv.key] = math.max(mx[inv.key] or 0, inv.num) end end
  for _, inv in ipairs(db.inv) do
    if not inv.num then
      mx[inv.key] = (mx[inv.key] or 0) + 1
      inv.num = mx[inv.key]
    end
  end
  return db.inv
end

local function ikey(inv) return inv.custom and "F100" or inv.key end

local function iicon(inv)
  if inv.custom then
    local id = inv.order[1]
    return id and NS.itemIcon(id) or NS.iconPath("inv_misc_bag_07")
  end
  local def = NS.def(inv.key)
  return def and NS.iconPath(def[4]) or 134400
end

function NS.InvestName(inv, word)
  if inv.custom then return inv.name or "My basket" end
  local def = NS.def(inv.key)
  local nm = (def and NS.shortName(def[2]) or inv.key) .. (word and (" " .. word) or "")
  local c = 0
  for _, x in ipairs(list()) do if x.key == inv.key then c = c + 1 end end
  if c > 1 or (inv.num or 1) > 1 then nm = nm .. " #" .. (inv.num or 1) end
  return nm
end

local function idxAt(key, t)
  local v = NS.idx(key)
  local ht = LOA_DATA and LOA_DATA.ht
  if not v or not ht then return nil end
  local best
  for i = 1, #ht do
    if v[i] then
      if ht[i] <= t or not best then best = v[i] end
      if ht[i] > t then break end
    end
  end
  return best
end

function NS.InvestStart(key, res)
  local inv = { uid = time(), key = key, t = time(), plan = {}, order = {}, base = idxAt(key, time()) }
  for _, e in ipairs(res.items) do
    inv.plan[e.id] = e.qty
    inv.order[#inv.order + 1] = e.id
  end
  local L = list()
  L[#L + 1] = inv
  NS.db.invSel = inv.uid
  NS.db.view = "inv"
  NS.InvestDirty()
  if NS.PaintShop then pcall(NS.PaintShop) end
  local m = NS.Main and NS.Main()
  if not m or not m:IsShown() then NS.Toggle() else NS.Refresh() end
end

function NS.InvestRemove(uid)
  local L = list()
  for i = #L, 1, -1 do if L[i].uid == uid then table.remove(L, i) end end
  NS.InvestDirty()
  if NS.PaintShop then pcall(NS.PaintShop) end
end

local function findInv(uid)
  for _, inv in ipairs(list()) do if inv.uid == uid then return inv end end
end

local function changed()
  NS.InvestDirty()
  if NS.PaintShop then pcall(NS.PaintShop) end
  if NS.PaintViews then pcall(NS.PaintViews) end
end

function NS.InvestSetQty(uid, id, qty)
  local inv = findInv(uid)
  if not inv or not inv.custom then return end
  inv.added = inv.added or {}
  if qty and qty > 0 then
    if not inv.plan[id] then inv.order[#inv.order + 1] = id end
    if (inv.plan[id] or 0) < qty then inv.doneT = nil end
    inv.plan[id] = qty
    inv.added[id] = inv.added[id] or time()
  else
    inv.plan[id] = nil
    inv.added[id] = nil
    if inv.manual then inv.manual[id] = nil end
    for i = #inv.order, 1, -1 do if inv.order[i] == id then table.remove(inv.order, i) end end
  end
  changed()
end

function NS.InvestAskQty(inv, id, done)
  local cur = inv.plan[id]
  NS.AskText("How many " .. NS.itemName(id) .. " do you want in " .. NS.InvestName(inv) .. "?", tostring(cur or 1), function(t)
    local n = tonumber(t)
    if not n or n < 1 then return end
    NS.InvestSetQty(inv.uid, id, math.floor(n))
    if done then done() end
  end)
end

function NS.InvestNewCustom(then_)
  NS.AskText("Name your new basket", "", function(name)
    local L = list()
    local uid = time()
    while findInv(uid) do uid = uid + 1 end
    local inv = { uid = uid, key = "CUSTOM", custom = true, name = name, t = time(), plan = {}, order = {}, added = {}, base = idxAt("F100", time()) }
    L[#L + 1] = inv
    NS.db.invSel = uid
    changed()
    if then_ then then_(inv) end
  end)
end

function NS.NewBasketMenu(anchor)
  NS.FavMenu(anchor, {
    { text = "Index basket", func = function()
      local secs, by = {}, {}
      for _, d in ipairs(LOA_DATA and LOA_DATA.defs or {}) do
        if not by[d[3]] then by[d[3]] = {} secs[#secs + 1] = d[3] end
        table.insert(by[d[3]], d)
      end
      local e = {}
      for _, sname in ipairs(secs) do
        e[#e + 1] = { text = sname, func = function()
          local m = {}
          for _, d in ipairs(by[sname]) do m[#m + 1] = { text = NS.shortName(d[2]), func = function() NS.OpenInvest(d[1]) end } end
          NS.FavMenu(anchor, m)
        end }
      end
      NS.FavMenu(anchor, e)
    end },
    { text = "Custom basket", func = function()
      NS.InvestNewCustom(function()
        NS.db.view = "inv"
        if NS.SetView then pcall(NS.SetView, "inv") end
        if NS.PaintViews then pcall(NS.PaintViews) end
      end)
    end },
  })
end

function NS.BasketMenu(anchor, id)
  local e = {}
  for _, inv in ipairs(list()) do
    if inv.custom then
      local q = inv.plan[id]
      e[#e + 1] = { text = NS.InvestName(inv) .. (q and ("  (" .. NS.fmt(q) .. ")") or ""), func = function()
        NS.InvestAskQty(inv, id)
      end }
    end
  end
  e[#e + 1] = { text = "+ New custom basket", gold = true, func = function()
    NS.InvestNewCustom(function(inv) NS.InvestAskQty(inv, id) end)
  end }
  NS.FavMenu(anchor, e)
end

function NS.MakeBasketButton(parent, getId)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(104, 24)
  NS.fill(b, 0.973, 0.827, 0.42, 0.08):SetAllPoints()
  NS.border(b, NS.COL.gold, 0.45)
  b.t = NS.text(b, 11, NS.COL.gold)
  b.t:SetPoint("CENTER")
  b.t:SetText("Add to basket")
  b:SetWidth(b.t:GetStringWidth() + 24)
  b:SetScript("OnEnter", function(self)
    NS.setBorderColor(self, NS.COL.gold, 0.9)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Investment baskets", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine("Add this item to a basket of your own and follow how it does on the Investments tab.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.gold, 0.45) GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    local id = getId()
    if id then NS.BasketMenu(self, id) end
  end)
  return b
end

local SHORT_WAIT = 600

local function events()
  local out = {}
  for _, e in ipairs(NS.db.ledger or {}) do
    local id = e.id or (e.name and NS.Ledger.IdByName(e.name))
    if id and (e.k == "bought" or e.k == "sold") and (e.n or 0) > 0 then
      out[#out + 1] = { t = e.t or e.r or 0, k = e.k, id = id, n = e.n, g = (e.g or 0) - (e.cut or 0) }
    end
  end
  for _, inv in ipairs(list()) do
    for id, m in pairs(inv.manual or {}) do
      out[#out + 1] = { t = m.t or inv.t, k = "bought", id = id, n = m.n, g = m.cost, inv = inv.uid }
    end
    for _, g in ipairs(inv.gone or {}) do
      out[#out + 1] = { t = g[3], k = "gone", id = g[1], n = g[2], g = 0, inv = inv.uid }
    end
  end
  table.sort(out, function(a, b) return a.t < b.t end)
  return out
end

local function price(id)
  local l = NS.latest(LOA_DATA.region, id)
  return l and l[1] and l[1] > 0 and l[1] or nil
end

local function pct1(x)
  x = math.floor(x * 10 + 0.5) / 10
  return (x > 0 and "+" or x < 0 and "\226\136\146" or "") .. string.format("%.1f", math.abs(x)) .. "%"
end

local function shadow(r, T, IT, held)
  local key = ikey(r.inv)
  local value, proceeds, paid = 0, 0, 0
  for _, it in ipairs(r.items) do
    local u, n = 0, 0
    for _, e in ipairs(it.ev) do
      if e[1] <= T then
        if e.I == nil then e.I = idxAt(key, e[1]) or false end
        local I = e.I
        if I and I > 0 then
          if e[2] > 0 then
            u = u + e[3] / I
            paid = paid + e[3]
            n = n + e[2]
          elseif n > 0 then
            local rm = u * math.min(1, -e[2] / n)
            u = u - rm
            n = n + e[2]
            if e[4] > 0 then proceeds = proceeds + rm * I end
          end
        end
      end
    end
    if held and n > 0 then u = u * math.min(1, it.n / n) end
    value = value + u * IT
  end
  if paid <= 0 then return nil end
  return ((value + proceeds) / paid - 1) * 100
end

local cache, cacheT = nil, 0
local doneQ
function NS.InvestDirty()
  cache = nil
  if doneQ or not C_Timer or type(NS.db.inv) ~= "table" or #NS.db.inv == 0 then return end
  doneQ = true
  C_Timer.After(2, function()
    doneQ = false
    pcall(NS.InvestCalc, true)
    if NS.PaintShop then pcall(NS.PaintShop) end
  end)
end

local toast
local function showToast(r)
  if not toast then
    toast = CreateFrame("Frame", nil, UIParent)
    toast:SetSize(340, 60)
    toast:SetPoint("TOP", 0, -150)
    toast:SetFrameStrata("HIGH")
    toast:EnableMouse(false)
    NS.fill(toast, 0.067, 0.059, 0.051, 0.94):SetAllPoints()
    NS.border(toast, { 1, 1, 1 }, 0.08)
    local bar = toast:CreateTexture(nil, "ARTWORK")
    bar:SetSize(3, 60)
    bar:SetPoint("LEFT")
    bar:SetColorTexture(NS.COL.gold[1], NS.COL.gold[2], NS.COL.gold[3], 1)
    toast.ic = NS.iconBox(toast, 34)
    toast.ic:SetPoint("LEFT", 16, 0)
    toast.t1 = NS.text(toast, 14, NS.COL.title, true)
    toast.t1:SetPoint("TOPLEFT", 62, -13)
    toast.t2 = NS.text(toast, 11, NS.COL.ink2)
    toast.t2:SetPoint("BOTTOMLEFT", 62, 13)
    toast:SetScript("OnUpdate", function(self, el)
      self.age = self.age + el
      local a = self.age
      if a < 0.35 then self:SetAlpha(a / 0.35)
      elseif a < 5 then self:SetAlpha(1)
      elseif a < 6.2 then self:SetAlpha(1 - (a - 5) / 1.2)
      else self:Hide() end
    end)
  end
  toast.ic.icon:SetTexture(iicon(r.inv))
  toast.t1:SetText(NS.InvestName(r.inv, "basket") .. " is complete")
  toast.t2:SetText("All " .. NS.fmt(r.want) .. " items bought for " .. NS.coin(math.floor(r.paid + 0.5)))
  toast.age = 0
  toast:SetAlpha(0)
  toast:Show()
end

function NS.InvestCalc(fresh)
  if cache and not fresh and GetTime and GetTime() - cacheT < 5 then return cache end
  local L = list()
  local out = {}
  if #L == 0 or not LOA_DATA then cache = out return out end
  local ev = events()
  local st = {}
  for _, inv in ipairs(L) do
    local s = {}
    for id, q in pairs(inv.plan) do s[id] = { plan = q, got = 0, n = 0, cost = 0, paid = 0, proceeds = 0, realized = 0, sold = 0, lost = 0, lostCost = 0, ev = {} } end
    st[inv.uid] = s
  end
  for _, e in ipairs(ev) do
    if e.k == "bought" then
      local left = e.n
      for _, inv in ipairs(L) do
        if left <= 0 then break end
        local x = st[inv.uid][e.id]
        if x and (e.inv == inv.uid or not e.inv and e.t >= ((inv.added and inv.added[e.id]) or inv.t) - 60) then
          local take = e.inv and left or math.min(left, x.plan - x.got)
          if take > 0 then
            local c = e.g * take / e.n
            x.got, x.n, x.cost, x.paid = x.got + take, x.n + take, x.cost + c, x.paid + c
            x.ev[#x.ev + 1] = { e.t, take, c, 0 }
            left = left - take
          end
        end
      end
    elseif e.k == "gone" then
      local x = st[e.inv] and st[e.inv][e.id]
      if x and x.n > 0 then
        local take = math.min(e.n, x.n)
        local avg = x.cost / x.n
        x.n, x.cost = x.n - take, x.cost - avg * take
        x.lost, x.lostCost = x.lost + take, x.lostCost + avg * take
        x.ev[#x.ev + 1] = { e.t, -take, -avg * take, 0 }
      end
    else
      local left = e.n
      for _, inv in ipairs(L) do
        if left <= 0 then break end
        local x = st[inv.uid][e.id]
        if x and x.n > 0 and e.t >= inv.t then
          local take = math.min(left, x.n)
          local avg = x.cost / x.n
          local got = e.g * take / e.n
          x.n, x.cost = x.n - take, x.cost - avg * take
          x.proceeds, x.realized, x.sold = x.proceeds + got, x.realized + got - avg * take, x.sold + take
          x.ev[#x.ev + 1] = { e.t, -take, -avg * take, got }
          left = left - take
        end
      end
    end
  end
  local owned = NS.Value.owned()
  local cut = NS.Value.cut()
  local nowT = time()
  local changed = false
  for _, inv in ipairs(L) do
    local s = st[inv.uid]
    inv.short = type(inv.short) == "table" and inv.short or {}
    local r = { inv = inv, items = {}, value = 0, paid = 0, proceeds = 0, cost = 0, got = 0, want = 0, net = 0, lostCost = 0 }
    for _, id in ipairs(inv.order) do
      local x = s[id]
      local held = math.min(x.n, math.max(0, owned[id] or 0))
      owned[id] = (owned[id] or 0) - held
      local short = x.n - held
      local sh = inv.short[id]
      if short <= 0 then
        inv.short[id] = nil
      elseif not sh or sh[1] ~= short then
        inv.short[id] = { short, nowT }
      elseif nowT - sh[2] >= SHORT_WAIT then
        inv.gone = inv.gone or {}
        inv.gone[#inv.gone + 1] = { id, short, sh[2] }
        inv.short[id] = nil
        changed = true
      end
      local p = price(id)
      local avg = x.n > 0 and x.cost / x.n or nil
      local it = { id = id, name = NS.itemName(id), plan = x.plan, got = x.got, n = held, sold = x.sold, lost = x.lost + short, cost = held * (avg or 0), avg = avg, price = p, value = held * (p or 0), paid = x.paid, proceeds = x.proceeds, realized = x.realized, lostCost = x.lostCost + short * (avg or 0), ev = x.ev }
      it.avgPaid = x.got > 0 and x.paid / x.got or nil
      it.ret = it.paid > 0 and ((it.value + it.proceeds) / it.paid - 1) * 100 or nil
      r.items[#r.items + 1] = it
      r.value = r.value + it.value
      r.paid = r.paid + x.paid
      r.proceeds = r.proceeds + x.proceeds
      r.cost = r.cost + it.cost
      r.lostCost = r.lostCost + it.lostCost
      r.got = r.got + math.min(x.got, x.plan)
      r.want = r.want + x.plan
    end
    r.gain = r.value + r.proceeds - r.paid
    r.pct = r.paid > 0 and r.gain / r.paid * 100 or nil
    r.net = r.value * (1 - cut) + r.proceeds - r.paid
    local now = idxAt(ikey(inv), nowT)
    r.idxPct = now and shadow(r, nowT, now, true) or nil
    if r.want > 0 and r.got >= r.want and not inv.doneT then
      inv.doneT = nowT
      pcall(showToast, r)
    end
    out[#out + 1] = r
  end
  if changed then return NS.InvestCalc(true) end
  cache, cacheT = out, GetTime and GetTime() or 0
  return out
end

function NS.InvestOf(id)
  local hits = {}
  local any = false
  for _, inv in ipairs(list()) do if inv.plan[id] then any = true break end end
  if not any then return hits end
  for _, r in ipairs(NS.InvestCalc()) do
    for _, it in ipairs(r.items) do
      if it.id == id then hits[#hits + 1] = { r = r, it = it } end
    end
  end
  return hits
end

function NS.InvestSeries(r)
  local ht = LOA_DATA and LOA_DATA.ht
  if not ht then return nil end
  local ts, vs, is = {}, {}, {}
  local T = {}
  for _, it in ipairs(r.items) do for _, e in ipairs(it.ev) do T[#T + 1] = e[1] end end
  if #T == 0 then return ts, vs, is end
  table.sort(T)
  local K = {}
  for i = 1, #T do if i == #T or T[i + 1] - T[i] > 600 then K[#K + 1] = T[i] end end
  T = K
  local nowT = time()
  local first = T[1]
  for i = 1, #ht do if ht[i] > first and ht[i] < nowT then T[#T + 1] = ht[i] end end
  table.sort(T)
  local H = {}
  for _, it in ipairs(r.items) do H[it.id] = NS.hist(it.id) end
  local hi, last, prev = 0, {}, nil
  for _, t in ipairs(T) do
    if t ~= prev and t < nowT then
      prev = t
      while hi < #ht and ht[hi + 1] <= t do
        hi = hi + 1
        for _, it in ipairs(r.items) do
          local h = H[it.id]
          local p = h and h.med[hi]
          if p and p > 0 then last[it.id] = p end
        end
      end
      local value, paid, proceeds = 0, 0, 0
      for _, it in ipairs(r.items) do
        local n = 0
        for _, e in ipairs(it.ev) do
          if e[1] <= t then
            n = n + e[2]
            if e[2] > 0 then paid = paid + e[3] end
            proceeds = proceeds + e[4]
          end
        end
        value = value + math.max(0, n) * (last[it.id] or it.price or 0)
      end
      if paid > 0 then
        ts[#ts + 1] = t
        vs[#vs + 1] = 100 + ((value + proceeds) / paid - 1) * 100
        local IT = idxAt(ikey(r.inv), t)
        local sp = IT and shadow(r, t, IT)
        is[#ts] = sp and (100 + sp) or false
      end
    end
  end
  if r.paid > 0 and (#ts == 0 or nowT > ts[#ts]) then
    ts[#ts + 1] = nowT
    vs[#vs + 1] = 100 + (r.gain / r.paid) * 100
    is[#ts] = r.idxPct and (100 + r.idxPct) or false
  end
  return ts, vs, is
end

function NS.InvestAddFromBags(uid)
  local calc = NS.InvestCalc(true)
  local owned = NS.Value.owned()
  for _, r in ipairs(calc) do
    for _, it in ipairs(r.items) do owned[it.id] = (owned[it.id] or 0) - it.n end
  end
  local added = 0
  for _, r in ipairs(calc) do
    if r.inv.uid == uid then
      local inv = r.inv
      inv.manual = inv.manual or {}
      for _, it in ipairs(r.items) do
        local free = owned[it.id] or 0
        local want = it.plan - math.min(it.got, it.plan)
        local take = math.min(free, want)
        if take > 0 and it.price then
          local m = inv.manual[it.id] or { n = 0, cost = 0, t = time() }
          m.n, m.cost = m.n + take, m.cost + take * it.price
          inv.manual[it.id] = m
          added = added + take
          if inv.short then inv.short[it.id] = nil end
        end
      end
    end
  end
  NS.InvestDirty()
  return added
end

local LEFT_W = 236
local BLUE = { 0.42, 0.66, 0.98 }

local function signed(c)
  local col = c >= 0 and NS.COL.up or NS.COL.dn
  return NS.color(col, (c >= 0 and "+" or "-") .. NS.coin(math.floor(math.abs(c) + 0.5)))
end

local function card(v, i)
  local c = v.cards[i]
  if c then return c end
  c = CreateFrame("Button", nil, v.left)
  c:SetSize(LEFT_W, 56)
  c:SetPoint("TOPLEFT", 0, -34 - (i - 1) * 62)
  c.bg = NS.fill(c, 0, 0, 0, 0.3)
  c.bg:SetAllPoints()
  NS.border(c, { 1, 1, 1 }, 0.06)
  c.sel = c:CreateTexture(nil, "ARTWORK")
  c.sel:SetSize(3, 56)
  c.sel:SetPoint("LEFT")
  c.sel:SetColorTexture(NS.COL.gold[1], NS.COL.gold[2], NS.COL.gold[3], 1)
  c.ic = NS.iconBox(c, 28)
  c.ic:SetPoint("LEFT", 12, 0)
  c.nm = NS.text(c, 13, NS.COL.ink)
  c.nm:SetPoint("TOPLEFT", 50, -11)
  c.nm:SetWidth(LEFT_W - 60)
  c.sub = NS.text(c, 11, NS.COL.muted)
  c.sub:SetPoint("BOTTOMLEFT", 50, 11)
  c.ret = NS.text(c, 13, NS.COL.ink)
  c.ret:SetPoint("BOTTOMRIGHT", -10, 11)
  c.ret:SetJustifyH("RIGHT")
  c:SetScript("OnEnter", function(self) if not self.on then self.bg:SetColorTexture(1, 1, 1, 0.05) end end)
  c:SetScript("OnLeave", function(self) self.bg:SetColorTexture(self.on and 0.973 or 0, self.on and 0.827 or 0, self.on and 0.42 or 0, self.on and 0.07 or 0.3) end)
  c:SetScript("OnClick", function(self) NS.db.invSel = self.uid NS.PaintViews() end)
  v.cards[i] = c
  return c
end

function NS.BuildInvestView(parent)
  local U = NS.VU
  local v = CreateFrame("Frame", nil, parent)
  v:SetPoint("TOPLEFT", 16, -112)
  v:SetPoint("BOTTOMRIGHT", -16, 16)
  v.left = CreateFrame("Frame", nil, v)
  v.left:SetPoint("TOPLEFT")
  v.left:SetPoint("BOTTOMLEFT")
  v.left:SetWidth(LEFT_W)
  v.cards = {}
  v.hint = NS.text(v.left, 11, NS.COL.muted)
  v.hint:SetWidth(LEFT_W)
  v.hint:SetWordWrap(true)
  v.hint:SetText("Right-click a row in a custom basket to change or remove it.")
  local R = CreateFrame("Frame", nil, v)
  R:SetPoint("TOPLEFT", LEFT_W + 16, 0)
  R:SetPoint("BOTTOMRIGHT")
  v.right = R
  v.icon = NS.iconBox(R, 32)
  v.icon:SetPoint("TOPLEFT", 0, 0)
  v.title = NS.text(R, 18, NS.COL.title, true)
  v.title:SetPoint("TOPLEFT", 44, -1)
  v.sub = NS.text(R, 11, NS.COL.muted)
  v.sub:SetPoint("TOPLEFT", 44, -22)
  v.stop = NS.button(R, 100, 24, "Stop tracking", 11)
  v.stop:SetPoint("TOPRIGHT", 0, -2)
  NS.border(v.stop, NS.COL.frameDim, 1)
  v.add = NS.button(R, 110, 24, "Add from bags", 11)
  v.add:SetPoint("RIGHT", v.stop, "LEFT", -8, 0)
  NS.border(v.add, NS.COL.frameDim, 1)
  v.add:SetScript("OnEnter", function(self)
    self.label:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Add from bags", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine("Counts items you already own toward this basket, up to the amounts still missing, at today's typical price. Use it for items you had before, or got outside the auction house.", NS.COL.ink2[1], NS.COL.ink2[2], NS.COL.ink2[3], true)
    GameTooltip:Show()
  end)
  v.add:SetScript("OnLeave", function(self) self:SetOn(false) GameTooltip:Hide() end)
  v.add:SetScript("OnClick", function()
    if v.sel then NS.InvestAddFromBags(v.sel) NS.PaintViews() end
  end)
  v.stop:SetScript("OnClick", function()
    if not v.sel then return end
    NS.Confirm("Stop tracking this basket? Your items stay where they are. Only the tracking is removed.", "Stop tracking", function()
      NS.InvestRemove(v.sel)
      NS.PaintViews()
    end)
  end)
  v.st = {}
  local labels = { "VALUE NOW", "PUT IN", "RETURN", "VS THE INDEX" }
  local sw = 0
  for i, lb in ipairs(labels) do
    local s = U.statBox(R, lb)
    s:SetPoint("TOPLEFT", (i - 1) * 189, -44)
    s:SetSize(182, 62)
    s.v:ClearAllPoints()
    s.v:SetPoint("BOTTOMLEFT", 12, 10)
    s.x = NS.text(s, 11, NS.COL.muted)
    s.x:SetPoint("BOTTOMRIGHT", -10, 11)
    s.x:SetJustifyH("RIGHT")
    if i == 4 then
      s:EnableMouse(true)
      s:SetScript("OnEnter", function(self)
        local c = v.cur and v.cur.inv.custom
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local r = v.cur
        GameTooltip:AddLine(c and "Your basket vs the market" or "Your basket vs the index", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
        if r and r.pct and r.idxPct then
          GameTooltip:AddDoubleLine("Your basket", pct1(r.pct), 1, 1, 1, 1, 1, 1)
          GameTooltip:AddDoubleLine((c and "The market" or "The index") .. " with the same gold", pct1(r.idxPct), 1, 1, 1, 1, 1, 1)
          GameTooltip:AddLine(" ")
        end
        GameTooltip:AddLine("Ahead is the gap between the two, in percentage points. The " .. (c and "market" or "index") .. " gets the same gold on the same days you bought, so the comparison stays fair.", NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3], true)
        GameTooltip:Show()
      end)
      s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    v.st[i] = s
  end
  local ch = U.box(R, "Your basket vs the index")
  ch:SetPoint("TOPLEFT", 0, -116)
  ch:SetPoint("TOPRIGHT", 0, -116)
  ch:SetHeight(176)
  ch.chart = NS.Chart.New(ch)
  ch.chart:SetPoint("TOPLEFT", ch, "TOPLEFT", 8, -34)
  ch.chart:SetPoint("BOTTOMRIGHT", ch, "BOTTOMRIGHT", -8, 8)
  ch.legend = NS.text(ch, 11, NS.COL.muted)
  ch.legend:SetPoint("TOPRIGHT", -12, -12)
  ch.legend:SetJustifyH("RIGHT")
  v.ch = ch
  local cols = {
    { title = "ITEM", x = 8, w = 196, icon = true, sort = "name", desc = false },
    { title = "OWNED", x = 206, w = 64, right = true, sort = "n" },
    { title = "SOLD", x = 274, w = 46, right = true, sort = "sold" },
    { title = "GONE", x = 324, w = 46, right = true, sort = "lost" },
    { title = "AVG PAID", x = 376, w = 88, right = true, sort = "avgPaid" },
    { title = "PRICE NOW", x = 470, w = 88, right = true, sort = "price" },
    { title = "VALUE", x = 564, w = 96, right = true, sort = "value" },
    { title = "RETURN", x = 666, w = 82, right = true, sort = "ret" },
  }
  v.list = U.makeList(R, cols, 26, function(d) NS.OpenItem(d.id) end)
  v.list:SetPoint("TOPLEFT", ch, "BOTTOMLEFT", 0, -10)
  v.list:SetPoint("BOTTOMRIGHT", 0, 38)
  v.list.sortKey, v.list.sortDesc = "value", true
  v.list.onSort = function() NS.PaintViews() end
  v.list.onEnter = function(row)
    local d = row.data
    local tl = U.tipLine
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(d.name, NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    tl("On the list", NS.fmt(d.plan))
    tl("Bought for this basket", NS.fmt(d.got))
    tl("Owned now", NS.fmt(d.n))
    if d.paid > 0 then tl("Paid in total", NS.coin(math.floor(d.paid + 0.5))) end
    if d.avgPaid then tl("Average price paid", NS.coin(math.floor(d.avgPaid + 0.5))) end
    if d.price then tl("Typical price now", NS.coin(d.price)) end
    if d.sold > 0 then
      tl("Sold, after the AH cut", NS.fmt(d.sold) .. " for " .. NS.coin(math.floor(d.proceeds + 0.5)))
      tl("Profit on what you sold", signed(d.realized))
    end
    if d.lost > 0 then tl("Used, traded or mailed away", NS.fmt(d.lost) .. ", " .. NS.color(NS.COL.dn, "-" .. NS.coin(math.floor(d.lostCost + 0.5)))) end
    GameTooltip:AddLine("Click for price history.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end
  v.foot = NS.text(R, 10, NS.COL.muted)
  v.foot:SetPoint("BOTTOMLEFT", 0, 0)
  v.foot:SetPoint("BOTTOMRIGHT", 0, 0)
  v.foot:SetWordWrap(true)
  v.empty = NS.text(v, 13, NS.COL.ink2)
  v.empty:SetPoint("CENTER", 0, 40)
  v.empty:SetWidth(520)
  v.empty:SetWordWrap(true)
  v.empty:SetJustifyH("CENTER")
  v.empty:SetText("No investments yet.\n\nAn index basket spreads your gold over an index so it moves with it. A custom basket holds the items you pick yourself. What you buy for it on the auction house counts toward it, and you can follow how it does here.")
  v.new = NS.button(v, LEFT_W, 26, "+ New basket", 12)
  NS.border(v.new, NS.COL.gold, 0.45)
  v.new.label:SetTextColor(NS.COL.gold[1], NS.COL.gold[2], NS.COL.gold[3])
  v.new:SetScript("OnLeave", function(self) self.label:SetTextColor(NS.COL.gold[1], NS.COL.gold[2], NS.COL.gold[3]) self.bg:SetColorTexture(0, 0, 0, 0) end)
  v.new:SetScript("OnClick", function(self) NS.NewBasketMenu(self) end)
  v.list.onRight = function(d, row)
    local r = v.cur
    if not r or not r.inv.custom then return end
    NS.FavMenu(row, {
      { text = "Change amount", func = function() NS.InvestAskQty(r.inv, d.id) end },
      { text = "Remove from basket", func = function()
        NS.Confirm("Remove " .. d.name .. " from " .. NS.InvestName(r.inv) .. "? What you bought of it stops counting toward this basket.", "Remove", function() NS.InvestSetQty(r.inv.uid, d.id, 0) end)
      end },
    })
  end
  return v
end

function NS.PaintInvestView(v)
  local calc = NS.InvestCalc()
  local has = #calc > 0
  v.empty:SetShown(not has)
  v.new:ClearAllPoints()
  if has then v.new:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0) else v.new:SetPoint("TOP", v.empty, "BOTTOM", 0, -18) end
  v.left:SetShown(has)
  v.right:SetShown(has)
  if not has then return end
  local sel
  for _, r in ipairs(calc) do if r.inv.uid == NS.db.invSel then sel = r end end
  sel = sel or calc[#calc]
  v.sel = sel.inv.uid
  for _, c in ipairs(v.cards) do c:Hide() end
  for i, r in ipairs(calc) do
    local c = card(v, i)
    c.uid = r.inv.uid
    c.on = r == sel
    c.bg:SetColorTexture(c.on and 0.973 or 0, c.on and 0.827 or 0, c.on and 0.42 or 0, c.on and 0.07 or 0.3)
    c.sel:SetShown(c.on)
    c.ic.icon:SetTexture(iicon(r.inv))
    c.nm:SetText(NS.InvestName(r.inv))
    c.sub:SetText(r.paid > 0 and NS.coin(math.floor(r.value + 0.5)) or ("Bought " .. r.got .. " of " .. r.want))
    c.ret:SetText(r.pct and NS.pctColored(r.pct) or "")
    c:Show()
  end
  v.hint:ClearAllPoints()
  v.hint:SetPoint("TOPLEFT", 4, -34 - (#calc * 62) - 6)
  local r = sel
  local def = NS.def(ikey(r.inv))
  local custom = r.inv.custom
  v.cur = r
  v.icon.icon:SetTexture(iicon(r.inv))
  local s4label = custom and "VS THE MARKET" or "VS THE INDEX"
  v.st[4].k:SetText(s4label)
  v.title:SetText(NS.InvestName(r.inv, "basket"))
  local status = r.want == 0 and "empty" or r.got >= r.want and "all items bought" or ("bought " .. NS.fmt(r.got) .. " of " .. NS.fmt(r.want) .. " items")
  v.sub:SetText("Started " .. date("%b %d", r.inv.t) .. "  \194\183  " .. status)
  local s = v.st
  s[1].v:SetText(NS.coin(math.floor(r.value + 0.5)))
  s[1].x:SetText(r.proceeds > 0 and ("+ " .. NS.coinShort(r.proceeds) .. " sold") or "")
  s[2].v:SetText(NS.coin(math.floor(r.paid + 0.5)))
  s[2].x:SetText("")
  if r.paid > 0 then
    s[3].v:SetText(signed(r.gain))
    s[3].x:SetText(NS.color(r.pct >= 0 and NS.COL.up or NS.COL.dn, pct1(r.pct)))
  else
    s[3].v:SetText(NS.color(NS.COL.muted, "\226\128\147"))
    s[3].x:SetText("")
  end
  if r.pct and r.idxPct then
    local d = math.floor(r.pct * 10 + 0.5) / 10 - math.floor(r.idxPct * 10 + 0.5) / 10
    s[4].v:SetText(NS.color(d >= 0 and NS.COL.up or NS.COL.dn, (d >= 0 and "Ahead " or "Behind ") .. string.format("%.1f", math.abs(d))))
    s[4].x:SetText(NS.color(NS.COL.muted, (custom and "market " or "index ") .. pct1(r.idxPct)))
  else
    s[4].v:SetText(NS.color(NS.COL.muted, "\226\128\147"))
    s[4].x:SetText("")
  end
  local bt, bv, bi = NS.InvestSeries(r)
  local series = {}
  if def and bt then
    local it2, iv = {}, {}
    for i = 1, #bt do if bi[i] then it2[#it2 + 1] = bt[i] iv[#iv + 1] = bi[i] end end
    if #iv > 0 then series[#series + 1] = { name = (custom and "The market" or NS.shortName(def[2]) .. " index") .. ", same buys", t = it2, v = iv, base = 100, unit = "idx", color = BLUE } end
  end
  if bt and #bt > 0 then table.insert(series, 1, { name = "Your basket", t = bt, v = bv, base = 100, unit = "idx", color = NS.COL.gold }) end
  v.ch.legend:SetText(NS.color(NS.COL.gold, "Your basket") .. "   " .. NS.color(BLUE, custom and "Market" or "Index") .. NS.color(NS.COL.muted, "   % on what you put in"))
  v.ch.chart:Draw(series, { span = 0, rel = true, emptyText = "The chart starts with your first purchase. Buy the items on the AH and open your mailbox to collect them." })
  local items = {}
  for _, it in ipairs(r.items) do items[#items + 1] = it end
  NS.VU.sortBy(items, v.list.sortKey, v.list.sortDesc)
  local D = LOA_DATA
  v.list:Paint(items, function(row, d)
    local cl = row.cells
    local cat = D.cat[d.id]
    row.ic.icon:SetTexture(NS.itemIcon(d.id))
    row.ic:SetQuality(cat and cat[2])
    local qc = cat and NS.QC[cat[2]] or NS.COL.ink
    cl[1]:SetTextColor(qc[1], qc[2], qc[3])
    cl[1]:SetText(d.name)
    local filled = d.got >= d.plan
    if not row.tint then
      row.tint = row:CreateTexture(nil, "BACKGROUND", nil, -2)
      row.tint:SetAllPoints()
      row.tint:SetColorTexture(NS.COL.up[1], NS.COL.up[2], NS.COL.up[3], 0.09)
    end
    row.tint:SetShown(filled)
    local full = d.n >= d.plan
    local mark = filled and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t " or ""
    cl[2]:SetText(mark .. NS.color(filled and NS.COL.up or full and NS.COL.ink or NS.COL.muted, NS.fmt(d.n)) .. NS.color(NS.COL.muted, " / " .. NS.fmt(d.plan)))
    local dash = NS.color(NS.COL.muted, "\226\128\147")
    cl[3]:SetText(d.sold > 0 and NS.fmt(d.sold) or dash)
    cl[4]:SetText(d.lost > 0 and NS.color(NS.COL.dn, NS.fmt(d.lost)) or dash)
    cl[5]:SetText(d.avgPaid and NS.coin(math.floor(d.avgPaid + 0.5)) or dash)
    cl[6]:SetText(d.price and NS.coin(d.price) or dash)
    cl[7]:SetText(d.n > 0 and NS.coin(math.floor(d.value + 0.5)) or dash)
    cl[8]:SetText(d.ret and NS.pctColored(d.ret) or dash)
  end, custom and "Nothing in this basket yet. Search for an item at the top of the Market, open it and press " .. NS.color(NS.COL.gold, "Add to basket") .. "." or "")
  local cut = NS.Value.cut()
  v.foot:SetText("Value uses today's typical prices. Selling it all would bring about " .. NS.coin(math.floor(math.max(0, r.value * (1 - cut)) + 0.5)) .. " after the " .. math.floor(cut * 100 + 0.5) .. "% AH cut. Purchases count once you collect them from the mailbox. Sold items leave the basket with their profit. Items you use, trade or mail away count as gone.")
end

local shop
local SHOP_W, SHOP_ROW = 320, 30

local function shopNeeds()
  local need, order = {}, {}
  local sel = NS.db.shopSel
  for _, r in ipairs(NS.InvestCalc()) do
    if not sel or r.inv.uid == sel then for _, it in ipairs(r.items) do
      local left = it.plan - math.min(it.got, it.plan)
      if left > 0 then
        if not need[it.id] then need[it.id] = { id = it.id, n = 0 } order[#order + 1] = need[it.id] end
        need[it.id].n = need[it.id].n + left
      end
    end end
  end
  for _, e in ipairs(order) do
    local l = NS.latest(LOA_DATA.region, e.id)
    e.typical = l and l[1] and l[1] > 0 and l[1] or nil
    e.cheap = l and l[2] and l[2] > 0 and l[2] or nil
  end
  table.sort(order, function(a, b) return (a.typical or 0) * a.n > (b.typical or 0) * b.n end)
  return order
end

local function shopRow(i)
  local r = shop.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, shop.child)
  r:SetSize(SHOP_W - 24, SHOP_ROW)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * SHOP_ROW)
  r.bg = NS.fill(r, 1, 1, 1, 0)
  r.bg:SetAllPoints()
  r.ic = NS.iconBox(r, 22)
  r.ic:SetPoint("LEFT", 2, 0)
  r.nm = NS.text(r, 12, NS.COL.ink)
  r.nm:SetPoint("TOPLEFT", 30, -3)
  r.nm:SetWidth(SHOP_W - 24 - 30 - 70)
  r.sub = NS.text(r, 10, NS.COL.muted)
  r.sub:SetPoint("BOTTOMLEFT", 30, 3)
  r.sub:SetWidth(SHOP_W - 24 - 30 - 70)
  r.n = NS.text(r, 13, NS.COL.title)
  r.n:SetPoint("RIGHT", -4, 0)
  r.n:SetJustifyH("RIGHT")
  r:SetScript("OnEnter", function(self)
    self.bg:SetColorTexture(1, 1, 1, 0.05)
    local e = self.e
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(NS.itemName(e.id), NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddDoubleLine("Still to buy", NS.fmt(e.n), 1, 1, 1, 1, 1, 1)
    if e.typical then GameTooltip:AddDoubleLine("Pay up to", NS.coin(e.typical), 1, 1, 1, 1, 1, 1) end
    if e.cheap then GameTooltip:AddDoubleLine("Cheapest an hour ago", NS.coin(e.cheap), 1, 1, 1, 1, 1, 1) end
    GameTooltip:AddLine("The typical price is what the index tracks. Paying more than that starts your basket behind it.", NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3], true)
    GameTooltip:AddLine("Click to search the auction house for it.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, self.on and 0.06 or 0) GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    for _, o in ipairs(shop.rows) do o.on = false o.bg:SetColorTexture(1, 1, 1, 0) end
    self.on = true
    self.bg:SetColorTexture(1, 1, 1, 0.06)
    searchAH(self.e.id)
  end)
  shop.rows[i] = r
  return r
end

local function buildShop()
  local f = CreateFrame("Frame", "LifeOnAzerothShop", UIParent)
  f:SetWidth(SHOP_W)
  f:SetFrameStrata("HIGH")
  f:EnableMouse(true)
  NS.fill(f, 0.071, 0.055, 0.035, 0.97):SetAllPoints()
  NS.border(f, NS.COL.frame, 1)
  f.title = NS.text(f, 16, NS.COL.title, true)
  f.title:SetPoint("TOPLEFT", 12, -12)
  f.title:SetText("Shopping list")
  f.sub = NS.text(f, 11, NS.COL.muted)
  f.sub:SetPoint("TOPLEFT", 12, -34)
  f.sub:SetWidth(SHOP_W - 24)
  f.sub:SetWordWrap(true)
  f.sub:SetText("For your investments. Click an item to search for it, and pay up to its typical price.")
  f.close = NS.button(f, 22, 22, "\195\151", 15)
  f.close:SetPoint("TOPRIGHT", -6, -6)
  f.close:SetScript("OnClick", function() NS.db.shopHidden = true f:Hide() end)
  f.pick = CreateFrame("Button", nil, f)
  f.pick:SetSize(SHOP_W - 24, 24)
  f.pick:SetPoint("TOPLEFT", 12, -64)
  NS.fill(f.pick, 0, 0, 0, 0.55):SetAllPoints()
  NS.border(f.pick, NS.COL.gold, 0.45)
  f.pick.key = NS.text(f.pick, 11, NS.COL.muted)
  f.pick.key:SetPoint("LEFT", 8, 0)
  f.pick.key:SetText("Basket:")
  f.pick.label = NS.text(f.pick, 12, NS.COL.ink)
  f.pick.label:SetPoint("LEFT", f.pick.key, "RIGHT", 6, 0)
  f.pick.label:SetPoint("RIGHT", -26, 0)
  f.pick.label:SetJustifyH("LEFT")
  f.pick.label:SetWordWrap(false)
  f.pick.arrow = f.pick:CreateTexture(nil, "OVERLAY")
  f.pick.arrow:SetSize(16, 16)
  f.pick.arrow:SetPoint("RIGHT", -5, 0)
  f.pick.arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
  f.pick:SetScript("OnEnter", function(self)
    NS.setBorderColor(self, NS.COL.gold, 0.95)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Click to pick which basket to shop for.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.pick:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.gold, 0.45) GameTooltip:Hide() end)
  f.pick:SetScript("OnClick", function() if f.menu:IsShown() then f.menu:Hide() else NS.ShopMenu() end end)
  f.menu = CreateFrame("Frame", nil, f)
  f.menu:SetFrameStrata("DIALOG")
  f.menu:SetPoint("TOPLEFT", f.pick, "BOTTOMLEFT", 0, -2)
  f.menu:SetWidth(SHOP_W - 24)
  f.menu:EnableMouse(true)
  NS.fill(f.menu, 0.071, 0.055, 0.035, 0.99):SetAllPoints()
  NS.border(f.menu, NS.COL.frame, 1)
  f.menu:Hide()
  f.menu.rows = {}
  f.list = CreateFrame("ScrollFrame", nil, f)
  f.list:SetPoint("TOPLEFT", 12, -94)
  f.list:SetPoint("TOPRIGHT", -12, -94)
  f.list:SetHeight(10)
  f.list:EnableMouseWheel(true)
  f.child = CreateFrame("Frame", nil, f.list)
  f.child:SetSize(SHOP_W - 24, 10)
  f.list:SetScrollChild(f.child)
  f.list:SetScript("OnMouseWheel", function(self, d)
    local max = math.max(0, f.child:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * SHOP_ROW * 2)))
  end)
  f.more = NS.text(f, 10, NS.COL.gold)
  f.more:SetPoint("TOPRIGHT", f.list, "BOTTOMRIGHT", 0, -4)
  f.foot = NS.text(f, 10, NS.COL.muted)
  f.foot:SetPoint("BOTTOMLEFT", 12, 10)
  f.foot:SetWidth(SHOP_W - 24)
  f.foot:SetWordWrap(true)
  f.foot:SetText("What you buy counts toward your baskets when you collect it from the mailbox.")
  f.rows = {}
  return f
end

local function leftOf(r)
  local n = 0
  for _, it in ipairs(r.items) do n = n + math.max(0, it.plan - math.min(it.got, it.plan)) end
  return n
end

local function paintShop()
  if not shop then return end
  local ah = AuctionHouseFrame
  if not ah or not ah:IsShown() or NS.db.shopHidden or not LOA_DATA then shop:Hide() return end
  local calc = NS.InvestCalc()
  local selR
  for _, r in ipairs(calc) do if r.inv.uid == NS.db.shopSel then selR = r end end
  if not selR then NS.db.shopSel = nil end
  local open = 0
  for _, r in ipairs(calc) do if leftOf(r) > 0 then open = open + 1 end end
  if open == 0 and not selR then shop:Hide() return end
  local needs = shopNeeds()
  local total = 0
  for _, e in ipairs(needs) do total = total + e.n end
  shop.pick.label:SetText((selR and NS.InvestName(selR.inv, "basket") or "All baskets"))
  for _, r in ipairs(shop.rows) do r:Hide() end
  for i, e in ipairs(needs) do
    local r = shopRow(i)
    r.e = e
    local cat = LOA_DATA.cat[e.id]
    local q = cat and NS.QC[cat[2]] or NS.COL.ink
    r.ic.icon:SetTexture(NS.itemIcon(e.id))
    r.ic:SetQuality(cat and cat[2])
    r.nm:SetText(NS.itemName(e.id))
    r.nm:SetTextColor(q[1], q[2], q[3])
    r.sub:SetText(e.typical and ("up to " .. NS.coin(e.typical) .. " each") or "")
    r.n:SetText(NS.fmt(e.n) .. "x")
    r:Show()
  end
  local maxRows = math.max(3, math.floor(((ah:GetHeight() or 600) - 150) / SHOP_ROW))
  local shown = math.max(1, math.min(#needs, maxRows))
  shop.child:SetHeight(math.max(1, #needs * SHOP_ROW))
  shop.list:SetHeight(shown * SHOP_ROW)
  shop.list:SetVerticalScroll(math.min(shop.list:GetVerticalScroll(), math.max(0, (#needs - shown) * SHOP_ROW)))
  shop.more:SetText(#needs > shown and ("Scroll for " .. (#needs - shown) .. " more") or "")
  shop.empty = shop.empty or NS.text(shop, 12, NS.COL.up)
  shop.empty:SetPoint("TOPLEFT", 12, -100)
  shop.empty:SetText(#needs == 0 and "Everything for this basket is bought." or "")
  shop.foot:SetText((total > 0 and (NS.fmt(total) .. " items left to buy. ") or "") .. "What you buy counts toward your baskets when you collect it from the mailbox.")
  shop:ClearAllPoints()
  shop:SetPoint("TOPLEFT", ah, "TOPRIGHT", 4, 0)
  shop:SetHeight(94 + shown * SHOP_ROW + 18 + 44)
  shop:Show()
end

function NS.ShopMenu()
  local m = shop.menu
  for _, b in ipairs(m.rows) do b:Hide() end
  local opts = { { nil, "All baskets" } }
  for _, r in ipairs(NS.InvestCalc()) do
    local n = leftOf(r)
    opts[#opts + 1] = { r.inv.uid, NS.InvestName(r.inv, "basket"), n }
  end
  for i, o in ipairs(opts) do
    local b = m.rows[i]
    if not b then
      b = CreateFrame("Button", nil, m)
      b:SetSize(SHOP_W - 26, 22)
      b:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 22)
      b.bg = NS.fill(b, 1, 1, 1, 0)
      b.bg:SetAllPoints()
      b.l = NS.text(b, 12, NS.COL.ink)
      b.l:SetPoint("LEFT", 8, 0)
      b.r = NS.text(b, 10, NS.COL.muted)
      b.r:SetPoint("RIGHT", -8, 0)
      b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(1, 1, 1, 0.06) end)
      b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0) end)
      b:SetScript("OnClick", function(self)
        NS.db.shopSel = self.uid
        m:Hide()
        shop.list:SetVerticalScroll(0)
        paintShop()
      end)
      m.rows[i] = b
    end
    b.uid = o[1]
    local on = NS.db.shopSel == o[1]
    local c = on and NS.COL.gold or NS.COL.ink
    b.l:SetTextColor(c[1], c[2], c[3])
    b.l:SetText(o[2])
    b.r:SetText(o[3] and (o[3] > 0 and (NS.fmt(o[3]) .. " left") or "done") or "")
    b:Show()
  end
  m:SetHeight(#opts * 22 + 2)
  m:Show()
end
NS.PaintShop = paintShop

local shopEv = CreateFrame("Frame")
shopEv:RegisterEvent("AUCTION_HOUSE_SHOW")
shopEv:RegisterEvent("AUCTION_HOUSE_CLOSED")
shopEv:SetScript("OnEvent", function(_, ev)
  if ev == "AUCTION_HOUSE_CLOSED" then
    if shop then shop:Hide() end
    return
  end
  NS.db.shopHidden = nil
  C_Timer.After(0.3, function()
    if not shop then shop = buildShop() end
    shop.menu:Hide()
    local sel = NS.db.shopSel
    if sel then
      for _, r in ipairs(NS.InvestCalc()) do if r.inv.uid == sel and leftOf(r) == 0 then NS.db.shopSel = nil end end
    end
    pcall(paintShop)
  end)
end)
