local ADDON, NS = ...

local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local SIDE_W = 340

function NS.favGroups()
  local db = NS.db
  if not db then return {} end
  if type(db.favs) ~= "table" then db.favs = {} end
  local g = db.favs
  for i = #g, 1, -1 do
    if type(g[i]) ~= "table" or type(g[i].ids) ~= "table" then table.remove(g, i) end
  end
  if #g == 0 then g[1] = { name = "Favorites", ids = {} } end
  return g
end

function NS.favIn(gi, id)
  local g = NS.favGroups()[gi]
  if not g then return nil end
  for i, x in ipairs(g.ids) do if x == id then return i end end
end

function NS.favAny(id)
  for gi in ipairs(NS.favGroups()) do if NS.favIn(gi, id) then return true end end
  return false
end

function NS.favToggle(gi, id)
  local g = NS.favGroups()[gi]
  if not g then return end
  local at = NS.favIn(gi, id)
  if at then table.remove(g.ids, at) else g.ids[#g.ids + 1] = id end
  NS.FavChanged()
end

function NS.FavChanged()
  if NS.PaintFavButton then NS.PaintFavButton() end
  if NS.Refresh then NS.Refresh() end
end

local dlg

local function buildDialog()
  local f = CreateFrame("Frame", "LifeOnAzerothFavDialog", UIParent)
  f:SetSize(340, 132)
  f:SetPoint("CENTER", 0, 140)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  NS.fill(f, 0.071, 0.055, 0.035, 0.98):SetAllPoints()
  NS.border(f, NS.COL.frame, 1)
  local msg = NS.text(f, 12, NS.COL.ink2)
  msg:SetPoint("TOPLEFT", 16, -16)
  msg:SetWidth(308)
  msg:SetWordWrap(true)
  msg:SetJustifyH("LEFT")
  local box = CreateFrame("EditBox", nil, f)
  box:SetPoint("TOPLEFT", 16, -44)
  box:SetPoint("TOPRIGHT", -16, -44)
  box:SetHeight(28)
  box:SetAutoFocus(false)
  box:SetMaxLetters(32)
  box:SetFont(NS.FONT, 12, "")
  box:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
  box:SetTextInsets(8, 8, 0, 0)
  NS.fill(box, 0, 0, 0, 0.6):SetAllPoints()
  NS.border(box, { 0.353, 0.275, 0.125 }, 1)
  local ok = NS.button(f, 84, 26, "OK", 12)
  ok:SetPoint("BOTTOMRIGHT", -16, 14)
  NS.border(ok, NS.COL.frameDim, 1)
  local no = NS.button(f, 84, 26, "Cancel", 12)
  no:SetPoint("RIGHT", ok, "LEFT", -8, 0)
  NS.border(no, NS.COL.frameDim, 1)
  local function close() box:ClearFocus() f:Hide() end
  local function accept()
    local cb = f.cb
    close()
    if cb then cb(f.edit and box:GetText() or nil) end
  end
  ok:SetScript("OnClick", accept)
  no:SetScript("OnClick", close)
  box:SetScript("OnEnterPressed", accept)
  box:SetScript("OnEscapePressed", close)
  tinsert(UISpecialFrames, "LifeOnAzerothFavDialog")
  f.msg, f.box, f.ok = msg, box, ok
  f:Hide()
  return f
end

local function dialog(text, okText, edit, initial, cb)
  dlg = dlg or buildDialog()
  dlg.msg:SetText(text)
  dlg.ok.label:SetText(okText)
  dlg.edit, dlg.cb = edit, cb
  if edit then
    dlg.box:Show()
    dlg.box:SetText(initial or "")
    dlg:SetHeight(122)
  else
    dlg.box:Hide()
    dlg:SetHeight(math.max(96, dlg.msg:GetStringHeight() + 72))
  end
  dlg:Show()
  dlg:Raise()
  if edit then dlg.box:SetFocus() dlg.box:HighlightText() end
end

function NS.Confirm(text, okText, cb)
  dialog(text, okText, false, nil, cb)
end

local function askName(prompt, initial, cb)
  dialog(prompt, "OK", true, initial, function(t)
    t = t and string.gsub(t, "^%s+", "") or ""
    t = string.gsub(t, "%s+$", "")
    if t ~= "" then cb(t) end
  end)
end

NS.AskText = askName

function NS.favNewGroup(then_)
  askName("Name the new group", "", function(name)
    local g = NS.favGroups()
    g[#g + 1] = { name = name, ids = {} }
    if then_ then then_(#g) end
    NS.FavChanged()
  end)
end

local menu, catcher
local function closeMenu()
  if menu then menu:Hide() end
  if catcher then catcher:Hide() end
end

function NS.FavMenu(anchor, entries)
  if not menu then
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("AnyUp")
    catcher:SetScript("OnClick", closeMenu)
    menu = CreateFrame("Frame", nil, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
    menu:EnableMouse(true)
    NS.fill(menu, 0.071, 0.055, 0.035, 0.98):SetAllPoints()
    NS.border(menu, NS.COL.frame, 1)
    menu.rows = {}
  end
  for _, r in ipairs(menu.rows) do r:Hide() end
  local w = 160
  for i, e in ipairs(entries) do
    local r = menu.rows[i]
    if not r then
      r = CreateFrame("Button", nil, menu)
      r:SetHeight(22)
      r.bg = NS.fill(r, 1, 1, 1, 0)
      r.bg:SetAllPoints()
      r.ic = r:CreateTexture(nil, "ARTWORK")
      r.ic:SetSize(12, 12)
      r.ic:SetPoint("LEFT", 8, 0)
      r.t = NS.text(r, 12, NS.COL.ink)
      r.t:SetPoint("LEFT", 26, 0)
      r:SetScript("OnEnter", function(self) self.bg:SetColorTexture(1, 1, 1, 0.07) end)
      r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0) end)
      menu.rows[i] = r
    end
    r.t:SetText(e.text)
    local c = e.muted and NS.COL.muted or e.gold and NS.COL.gold or NS.COL.ink
    r.t:SetTextColor(c[1], c[2], c[3])
    if e.checked ~= nil then
      r.ic:SetTexture(STAR)
      r.ic:SetDesaturated(not e.checked)
      r.ic:SetAlpha(e.checked and 1 or 0.35)
      r.ic:Show()
    else
      r.ic:Hide()
    end
    r:SetScript("OnClick", function()
      if not e.keep then closeMenu() end
      if e.func then e.func() end
    end)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
    r:SetPoint("RIGHT", -4, 0)
    r:Show()
    w = math.max(w, r.t:GetStringWidth() + 44)
  end
  menu:SetSize(w, 8 + #entries * 22)
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  menu:SetClampedToScreen(true)
  catcher:Show()
  menu:Show()
end

function NS.FavItemMenu(anchor, id)
  local entries = {}
  for gi, g in ipairs(NS.favGroups()) do
    entries[#entries + 1] = { text = g.name, checked = NS.favIn(gi, id) and true or false, keep = true, func = function()
      NS.favToggle(gi, id)
      NS.FavItemMenu(anchor, id)
    end }
  end
  entries[#entries + 1] = { text = "+ New group", gold = true, func = function()
    NS.favNewGroup(function(gi) NS.favToggle(gi, id) end)
  end }
  NS.FavMenu(anchor, entries)
end

local favBtn, favId
function NS.MakeFavButton(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(104, 24)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = NS.fill(b, 0.973, 0.827, 0.42, 0.08)
  b.bg:SetAllPoints()
  NS.border(b, NS.COL.gold, 0.45)
  b.ic = b:CreateTexture(nil, "ARTWORK")
  b.ic:SetSize(14, 14)
  b.ic:SetPoint("LEFT", 10, 0)
  b.ic:SetTexture(STAR)
  b.t = NS.text(b, 11, NS.COL.gold)
  b.t:SetPoint("LEFT", b.ic, "RIGHT", 6, 0)
  b:SetScript("OnEnter", function(self)
    NS.setBorderColor(self, NS.COL.gold, 0.9)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Favorites", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine("Keep this item in the Favorites tab of the Market, with its price and change at a glance.", 1, 1, 1, true)
    GameTooltip:AddLine(#NS.favGroups() > 1 and "Click to pick groups." or "Right-click to add it to another group.", NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3], true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.gold, 0.45) GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, btn)
    GameTooltip:Hide()
    if not favId then return end
    if btn == "RightButton" or #NS.favGroups() > 1 then NS.FavItemMenu(self, favId) else NS.favToggle(1, favId) end
  end)
  favBtn = b
  return b
end

function NS.PaintFavButton(id)
  if id then favId = id end
  if not favBtn or not favId then return end
  local on = NS.favAny(favId)
  favBtn.ic:SetDesaturated(not on)
  favBtn.ic:SetAlpha(on and 1 or 0.5)
  favBtn.t:SetText(on and "Favorite" or "Add to favorites")
  favBtn:SetWidth(favBtn.t:GetStringWidth() + 40)
  favBtn.bg:SetColorTexture(0.973, 0.827, 0.42, on and 0.18 or 0.08)
end

local function groupMenu(anchor, gi)
  local g = NS.favGroups()[gi]
  NS.FavMenu(anchor, {
    { text = "Put on the chart", func = function() NS.FavChart(gi) end },
    { text = "Rename", func = function()
      askName("Rename the group", g.name, function(name) g.name = name NS.FavChanged() end)
    end },
    { text = "Delete group", func = function()
      dialog("Delete the group " .. NS.color(NS.COL.gold, g.name) .. "? The items in it are only removed from this list.", "Delete", false, nil, function()
        table.remove(NS.favGroups(), gi)
        NS.FavChanged()
      end)
    end },
    { text = "+ New group", gold = true, func = function() NS.favNewGroup() end },
  })
end

function NS.FavChart(gi)
  local g = NS.favGroups()[gi]
  if not g or not NS.st then return end
  local D = NS.Ensure()
  local s = {}
  for _, id in ipairs(g.ids) do
    if #s >= 5 then break end
    if D and D.cat[id] then s[#s + 1] = { kind = "item", id = id } end
  end
  if #s == 0 then return end
  NS.st.series = s
  NS.Refresh()
end

local function head(fv, i)
  local h = fv.heads[i]
  if h then return h end
  h = CreateFrame("Button", nil, fv.child)
  h:SetSize(SIDE_W - 8, 28)
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  h.t = NS.text(h, 14, NS.COL.title2, true)
  h.t:SetPoint("LEFT", 2, 0)
  h.n = NS.text(h, 10, NS.COL.muted)
  h.n:SetPoint("LEFT", h.t, "RIGHT", 8, -1)
  h.chart = CreateFrame("Button", nil, h)
  h.chart:SetSize(52, 18)
  h.chart:SetPoint("RIGHT", -26, 0)
  NS.border(h.chart, NS.COL.gold, 0.35)
  h.chart.t = NS.text(h.chart, 10, NS.COL.gold)
  h.chart.t:SetPoint("CENTER")
  h.chart.t:SetText("Chart")
  h.chart:SetScript("OnEnter", function(self)
    NS.setBorderColor(self, NS.COL.gold, 0.9)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Compare this group on the chart (up to 5 items).", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  h.chart:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.gold, 0.35) GameTooltip:Hide() end)
  h.chart:SetScript("OnClick", function(self) NS.FavChart(self:GetParent().gi) end)
  h.more = CreateFrame("Button", nil, h)
  h.more:SetSize(20, 18)
  h.more:SetPoint("RIGHT", -2, 0)
  h.more.t = NS.text(h.more, 14, NS.COL.muted)
  h.more.t:SetPoint("CENTER", 0, 3)
  h.more.t:SetText("...")
  h.more:SetScript("OnEnter", function(self) self.t:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3]) end)
  h.more:SetScript("OnLeave", function(self) self.t:SetTextColor(NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3]) end)
  h.more:SetScript("OnClick", function(self) groupMenu(self, self:GetParent().gi) end)
  h:SetScript("OnClick", function(self, btn) if btn == "RightButton" then groupMenu(self.more, self.gi) end end)
  fv.heads[i] = h
  return h
end

local function row(fv, i)
  local r = fv.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, fv.child)
  r:SetSize(SIDE_W - 8, 26)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = NS.fill(r, 1, 1, 1, 0)
  r.bg:SetAllPoints()
  r.sw = r:CreateTexture(nil, "ARTWORK")
  r.sw:SetSize(3, 18)
  r.sw:SetPoint("LEFT", 2, 0)
  r.ic = NS.iconBox(r, 20)
  r.ic:SetPoint("LEFT", 10, 0)
  r.nm = NS.text(r, 12, NS.COL.ink)
  r.nm:SetPoint("LEFT", 36, 0)
  r.nm:SetWidth(SIDE_W - 36 - 172)
  r.nm:SetWordWrap(false)
  r.spark = CreateFrame("Frame", nil, r)
  r.spark:SetSize(44, 18)
  r.spark:SetPoint("LEFT", SIDE_W - 168, 0)
  r.vl = NS.text(r, 11, { 1, 0.949, 0.812 })
  r.vl:SetPoint("RIGHT", -60, 0)
  r.vl:SetWidth(58)
  r.vl:SetJustifyH("RIGHT")
  r.ch = NS.text(r, 11, NS.COL.ink2)
  r.ch:SetPoint("RIGHT", -6, 0)
  r.ch:SetWidth(52)
  r.ch:SetJustifyH("RIGHT")
  r:SetScript("OnEnter", function(self)
    if not self.on then self.bg:SetColorTexture(1, 1, 1, 0.04) end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(NS.itemName(self.id) or "?", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine(self.on and "Click to take it off the chart." or "Click to add it to the chart.", 1, 1, 1)
    GameTooltip:AddLine("Right-click for price history or to remove it.", NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3])
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.973, 0.827, 0.42, self.on and 0.07 or 0) GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self, btn)
    GameTooltip:Hide()
    if btn == "RightButton" then
      local id, gi = self.id, self.gi
      NS.FavMenu(self, {
        { text = "Price history", func = function() NS.OpenItem(id) end },
        { text = "Remove from " .. (NS.favGroups()[gi] and NS.favGroups()[gi].name or "group"), func = function() NS.favToggle(gi, id) end },
      })
    else
      NS.ToggleSeries("item", self.id)
    end
  end)
  fv.rows[i] = r
  return r
end

local function build(side)
  local fv = CreateFrame("Frame", nil, side)
  fv:SetPoint("TOPLEFT", 0, -72)
  fv:SetPoint("BOTTOMRIGHT")
  local hd = CreateFrame("Frame", nil, fv)
  hd:SetPoint("TOPLEFT")
  hd:SetPoint("TOPRIGHT")
  hd:SetHeight(22)
  NS.fill(hd, 0, 0, 0, 0.3):SetAllPoints()
  local function hcol(txt, x, w, just)
    local t = NS.text(hd, 10, NS.COL.muted)
    t:SetPoint("LEFT", x, 0)
    t:SetWidth(w)
    t:SetJustifyH(just or "LEFT")
    t:SetText(txt)
    return t
  end
  hcol("ITEM", 34, 100)
  hcol("TREND", SIDE_W - 168, 50)
  hcol("PRICE", SIDE_W - 126, 58, "RIGHT")
  fv.hch = hcol("", SIDE_W - 60, 52, "RIGHT")
  local sf = CreateFrame("ScrollFrame", nil, fv)
  sf:SetPoint("TOPLEFT", 0, -24)
  sf:SetPoint("BOTTOMRIGHT", -6, 34)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(SIDE_W - 8, 10)
  sf:SetScrollChild(child)
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, d)
    local max = math.max(0, child:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * 48)))
  end)
  local add = CreateFrame("Button", nil, fv)
  add:SetSize(110, 24)
  add:SetPoint("BOTTOMLEFT", 0, 2)
  NS.fill(add, 0.973, 0.827, 0.42, 0.08):SetAllPoints()
  NS.border(add, NS.COL.gold, 0.35)
  add.t = NS.text(add, 11, NS.COL.gold)
  add.t:SetPoint("CENTER")
  add.t:SetText("+ New group")
  add:SetScript("OnEnter", function(self) NS.setBorderColor(self, NS.COL.gold, 0.9) end)
  add:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.gold, 0.35) end)
  add:SetScript("OnClick", function() NS.favNewGroup() end)
  fv.empty = NS.text(child, 11, NS.COL.muted)
  fv.empty:SetWidth(SIDE_W - 40)
  fv.empty:SetJustifyH("LEFT")
  fv.empty:SetWordWrap(true)
  fv.sf, fv.child, fv.rows, fv.heads, fv.notes = sf, child, {}, {}, {}
  return fv
end

local function note(fv, i)
  local t = fv.notes[i]
  if not t then
    t = NS.text(fv.child, 11, NS.COL.muted)
    t:SetWidth(SIDE_W - 40)
    t:SetJustifyH("LEFT")
    t:SetWordWrap(true)
    fv.notes[i] = t
  end
  return t
end

function NS.PaintFavs(side, show)
  if not side.favs then
    if not show then return end
    side.favs = build(side)
  end
  local fv = side.favs
  fv:SetShown(show)
  if not show then return end
  local D = NS.Ensure()
  local span = NS.rangeSpan(NS.db.range)
  fv.hch:SetText(({ ["6H"] = "6H", ["1D"] = "24H", ["1W"] = "7D", ["1M"] = "30D", ALL = "ALL TIME" })[NS.db.range] or "")
  for _, r in ipairs(fv.rows) do r:Hide() end
  for _, h in ipairs(fv.heads) do h:Hide() end
  for _, t in ipairs(fv.notes) do t:Hide() end
  fv.empty:Hide()
  local t = D and D.ht or {}
  local tmax = t[#t] or 0
  local y, n, nn = 0, 0, 0
  local groups = NS.favGroups()
  for gi, g in ipairs(groups) do
    local h = head(fv, gi)
    h.gi = gi
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", 0, -y - (gi > 1 and 6 or 0))
    h.t:SetText(g.name)
    h.n:SetText(#g.ids == 1 and "1 item" or (#g.ids .. " items"))
    h.chart:SetShown(#g.ids > 0)
    h:Show()
    y = y + (gi > 1 and 34 or 28)
    if #g.ids == 0 then
      nn = nn + 1
      local tx = note(fv, nn)
      tx:ClearAllPoints()
      tx:SetPoint("TOPLEFT", 10, -y - 2)
      tx:SetText(gi == 1 and #groups == 1 and "Open any item and click " .. NS.color(NS.COL.gold, "Add to favorites") .. " to keep it here with its price and change." or "Empty. Open an item and click its star to add it here.")
      tx:Show()
      y = y + tx:GetStringHeight() + 10
    end
    for _, id in ipairs(g.ids) do
      if D and D.cat[id] then
        n = n + 1
        local r = row(fv, n)
        r.id, r.gi = id, gi
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:Show()
        y = y + 27
        local cat = D.cat[id]
        r.ic.icon:SetTexture(NS.itemIcon(id))
        r.ic:SetQuality(cat[2])
        local qc = NS.QC[cat[2]] or NS.COL.ink
        r.nm:SetTextColor(qc[1], qc[2], qc[3])
        r.nm:SetText(cat[1])
        local on = NS.seriesAt and NS.seriesAt("item", id)
        r.on = on and true or false
        r.bg:SetColorTexture(0.973, 0.827, 0.42, on and 0.07 or 0)
        local sc = on and NS.SERIES[on]
        r.sw:SetColorTexture(sc and sc[1] or 0, sc and sc[2] or 0, sc and sc[3] or 0, sc and 1 or 0)
        local l = NS.latest(D.region, id)
        local p = l and NS.mainPrice(l)
        r.vl:SetText(p and p > 0 and NS.coinShort(p) or NS.color(NS.COL.muted, "\226\128\147"))
        local hh = NS.hist(id)
        local v = {}
        if hh then
          for i = 1, #hh.med do
            if span == 0 or (t[i] and t[i] >= tmax - span) then v[#v + 1] = hh.med[i] end
          end
        end
        r.ch:SetText(hh and NS.pctColored(NS.change(t, hh.med, span)) or "")
        if NS.spark then NS.spark(r, v) end
      end
    end
  end
  fv.child:SetHeight(math.max(10, y))
  local max = math.max(0, y - fv.sf:GetHeight())
  if fv.sf:GetVerticalScroll() > max then fv.sf:SetVerticalScroll(max) end
end
