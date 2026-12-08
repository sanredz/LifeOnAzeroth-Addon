local ADDON, NS = ...

local W, H = 1060, 660
local SIDE_W = 340
local st = { series = { { kind = "idx", key = "F100" } } }
NS.st = st

local main

local function D() return NS.Ensure() end

function NS.seriesData(s)
  local d = D()
  if s.kind == "idx" then
    local def = NS.def(s.key)
    return { name = def and def[2] or s.key, t = LOA_DATA.ht, v = NS.idx(s.key) or {}, unit = "idx", icon = def and NS.iconPath(def[4]) }
  end
  local h = NS.hist(s.id)
  return { name = NS.itemName(s.id), t = d.ht, v = h and h.med or {}, unit = "coin", icon = NS.itemIcon(s.id) }
end

local function windowFrame(f)
  NS.fill(f, 0.071, 0.055, 0.035, 0.97, "BACKGROUND", -8):SetAllPoints()
  local glow = f:CreateTexture(nil, "BACKGROUND", nil, -7)
  glow:SetTexture("Interface\\Buttons\\WHITE8X8")
  glow:SetPoint("TOPLEFT")
  glow:SetPoint("TOPRIGHT")
  glow:SetHeight(140)
  glow:SetGradient("VERTICAL", CreateColor(1, 0.78, 0.31, 0), CreateColor(1, 0.78, 0.31, 0.07))
  NS.border(f, { 0.478, 0.353, 0.102 }, 1)
  local inner = CreateFrame("Frame", nil, f)
  inner:SetAllPoints()
  NS.border(inner, { 0, 0, 0 }, 0.9, 1)
  local inner2 = CreateFrame("Frame", nil, f)
  inner2:SetAllPoints()
  NS.border(inner2, { 0.388, 0.282, 0.086 }, 0.55, 3)
end

local function rule(parent, y)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetTexture("Interface\\Buttons\\WHITE8X8")
  t:SetPoint("TOPLEFT", 14, y)
  t:SetPoint("TOPRIGHT", -14, y)
  t:SetHeight(1)
  t:SetGradient("HORIZONTAL", CreateColor(0.973, 0.827, 0.42, 0.45), CreateColor(0.973, 0.827, 0.42, 0.05))
  return t
end

local function spark(row, v)
  local sp = row.spark
  sp.lines = sp.lines or {}
  for _, l in ipairs(sp.lines) do l:Hide() end
  local pts = {}
  for i = 1, #v do if v[i] then pts[#pts + 1] = { i, v[i] } end end
  if #pts < 2 then return end
  local n = #v - 1
  if n < 1 then n = 1 end
  local lo, hi = math.huge, -math.huge
  for _, p in ipairs(pts) do lo = math.min(lo, p[2]) hi = math.max(hi, p[2]) end
  local w, h = sp:GetWidth(), sp:GetHeight()
  local step = math.max(1, math.ceil(#pts / 24))
  local draw = {}
  for i = 1, #pts, step do draw[#draw + 1] = pts[i] end
  if draw[#draw] ~= pts[#pts] then draw[#draw + 1] = pts[#pts] end
  local up = pts[#pts][2] >= pts[1][2]
  local c = up and NS.COL.sparkUp or NS.COL.sparkDn
  local function xy(p) return 1 + (p[1] - 1) / n * (w - 2), 2 + (hi > lo and (p[2] - lo) / (hi - lo) or 0.5) * (h - 4) end
  for i = 1, #draw - 1 do
    local l = sp.lines[i]
    if not l then l = sp:CreateLine(nil, "ARTWORK") l:SetThickness(1.4) sp.lines[i] = l end
    l:SetColorTexture(c[1], c[2], c[3], 1)
    local x1, y1 = xy(draw[i])
    local x2, y2 = xy(draw[i + 1])
    l:SetStartPoint("BOTTOMLEFT", sp, x1, y1)
    l:SetEndPoint("BOTTOMLEFT", sp, x2, y2)
    l:Show()
  end
end

NS.spark = spark

local function seriesIndex(kind, key)
  for i, s in ipairs(st.series) do
    if s.kind == kind and (s.key == key or s.id == key) then return i end
  end
end
NS.seriesAt = seriesIndex

function NS.ToggleSeries(kind, key)
  local at = seriesIndex(kind, key)
  if at then
    table.remove(st.series, at)
    NS.Refresh()
  elseif kind == "item" then
    NS.AddSeries({ kind = "item", id = key })
  else
    NS.AddSeries({ kind = kind, key = key })
  end
end

function NS.AddSeries(s)
  if s.kind == "item" and seriesIndex("item", s.id) then return end
  if #st.series < 5 then st.series[#st.series + 1] = s else st.series[5] = s end
  NS.Refresh()
end

local function toggleIndex(key)
  local at = seriesIndex("idx", key)
  if at then
    table.remove(st.series, at)
  else
    NS.AddSeries({ kind = "idx", key = key })
    return
  end
  NS.Refresh()
end

local function buildSide(f)
  local side = CreateFrame("Frame", nil, f)
  side:SetPoint("TOPLEFT", 16, -112)
  side:SetPoint("BOTTOMLEFT", 16, 16)
  side:SetWidth(SIDE_W)
  side.mode = NS.segmented(side, { "idx", "fav", "mov" }, function(k) NS.db.sideMode = k NS.Refresh() end, 111)
  side.mode:SetPoint("TOPLEFT", 0, 0)
  side.mode.buttons[1].label:SetText("Indexes")
  side.mode.buttons[2].label:SetText("Favorites")
  side.mode.buttons[3].label:SetText("Today's movers")
  side.per = NS.text(side, 12, NS.COL.ink2)
  side.per:SetPoint("TOPLEFT", 4, -36)
  side.perSub = NS.text(side, 10, NS.COL.muted)
  side.perSub:SetPoint("TOPLEFT", 4, -52)
  side.perSub:SetText("Follows the chart's time range")
  local head = CreateFrame("Frame", nil, side)
  side.head = head
  head:SetPoint("TOPLEFT", 0, -72)
  head:SetPoint("TOPRIGHT", 0, -72)
  head:SetHeight(22)
  NS.fill(head, 0, 0, 0, 0.3):SetAllPoints()
  local function hcol(txt, x, w, just)
    local t = NS.text(head, 10, NS.COL.muted)
    t:SetPoint("LEFT", x, 0)
    t:SetWidth(w)
    t:SetJustifyH(just or "LEFT")
    t:SetText(txt)
    return t
  end
  hcol("INDEX", 34, 100)
  hcol("TREND", SIDE_W - 160, 50)
  hcol("VALUE", SIDE_W - 110, 46, "RIGHT")
  side.hch = hcol("ALL TIME", SIDE_W - 62, 54, "RIGHT")
  local sf = CreateFrame("ScrollFrame", nil, side)
  sf:SetPoint("TOPLEFT", 0, -96)
  sf:SetPoint("BOTTOMRIGHT", -6, 0)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(SIDE_W - 8, 10)
  sf:SetScrollChild(child)
  sf:EnableMouseWheel(true)
  local bar = sf:CreateTexture(nil, "OVERLAY")
  bar:SetColorTexture(0.353, 0.275, 0.125, 0.9)
  bar:SetWidth(3)
  local function updBar()
    local vis, tot = sf:GetHeight(), child:GetHeight()
    if tot <= vis + 1 then bar:Hide() return end
    local h = math.max(24, vis * vis / tot)
    local off = sf:GetVerticalScroll() / (tot - vis) * (vis - h)
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 5, -off)
    bar:SetHeight(h)
    bar:Show()
  end
  sf:SetScript("OnMouseWheel", function(self, d)
    local max = math.max(0, child:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * 48)))
    updBar()
  end)
  side.sf, side.child, side.rows, side.heads, side.updBar = sf, child, {}, {}, updBar
  return side
end

local function indexRow(side, i)
  local r = side.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, side.child)
  r:SetSize(SIDE_W - 8, 26)
  r.bg = NS.fill(r, 1, 1, 1, 0)
  r.bg:SetAllPoints()
  r.sw = r:CreateTexture(nil, "ARTWORK")
  r.sw:SetSize(3, 18)
  r.sw:SetPoint("LEFT", 2, 0)
  r.ic = NS.iconBox(r, 20)
  r.ic:SetPoint("LEFT", 10, 0)
  r.nm = NS.text(r, 12, NS.COL.ink)
  r.nm:SetPoint("LEFT", 36, 0)
  r.nm:SetWidth(SIDE_W - 36 - 168)
  r.spark = CreateFrame("Frame", nil, r)
  r.spark:SetSize(48, 18)
  r.spark:SetPoint("LEFT", SIDE_W - 168, 0)
  r.vl = NS.text(r, 12, { 1, 0.949, 0.812 })
  r.vl:SetPoint("RIGHT", -62, 0)
  r.vl:SetWidth(46)
  r.vl:SetJustifyH("RIGHT")
  r.ch = NS.text(r, 11, NS.COL.ink2)
  r.ch:SetPoint("RIGHT", -6, 0)
  r.ch:SetWidth(54)
  r.ch:SetJustifyH("RIGHT")
  r:SetScript("OnEnter", function(self)
    if not self.on then self.bg:SetColorTexture(1, 1, 1, 0.04) end
    if self.def then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(self.def[2], NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
      if self.def[5] and self.def[5] ~= "" then GameTooltip:AddLine(self.def[5], NS.COL.ink2[1], NS.COL.ink2[2], NS.COL.ink2[3], true) end
      local cnt = NS.idxCount(self.def[1])
      if cnt then GameTooltip:AddLine(NS.fmt(cnt) .. " items.", NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3]) end
      GameTooltip:AddLine("Click to add to the chart.", 0.6, 0.6, 0.6)
      GameTooltip:AddLine("Right-click to invest in it.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end
  end)
  r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.973, 0.827, 0.42, self.on and 0.07 or 0) GameTooltip:Hide() end)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then NS.OpenInvest(self.def[1]) return end
    toggleIndex(self.def[1])
  end)
  side.rows[i] = r
  return r
end

local function paintSide()
  local side = main.side
  local d = D()
  local span = NS.rangeSpan(NS.db.range)
  local per = ({ ["6H"] = "over the last 6 hours", ["1D"] = "over the last 24 hours", ["1W"] = "over the last 7 days", ["1M"] = "over the last 30 days", ALL = "since tracking began" })[NS.db.range]
  local short = ({ ["6H"] = "6H", ["1D"] = "24H", ["1W"] = "7D", ["1M"] = "30D", ALL = "ALL TIME" })[NS.db.range]
  side.per:SetText("Change " .. NS.color(NS.COL.gold, per))
  side.hch:SetText(short)
  for _, r in ipairs(side.rows) do r:Hide() end
  for _, h in ipairs(side.heads) do h:Hide() end
  local y, n, hn, lastG = 0, 0, 0, nil
  for _, def in ipairs(d.defs) do
    local v = NS.idx(def[1])
    if v then
      if def[3] ~= lastG then
        lastG = def[3]
        hn = hn + 1
        local h = side.heads[hn]
        if not h then h = NS.text(side.child, 14, NS.COL.title2, true) side.heads[hn] = h end
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 2, -y - (hn > 1 and 8 or 2))
        h:SetText(def[3])
        h:Show()
        y = y + (hn > 1 and 30 or 24)
      end
      n = n + 1
      local r = indexRow(side, n)
      r.def = def
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y)
      r:Show()
      y = y + 27
      local on = seriesIndex("idx", def[1])
      r.on = on and true or false
      r.bg:SetColorTexture(0.973, 0.827, 0.42, on and 0.07 or 0)
      local sc = on and NS.SERIES[on]
      r.sw:SetColorTexture(sc and sc[1] or 0, sc and sc[2] or 0, sc and sc[3] or 0, sc and 1 or 0)
      r.ic.icon:SetTexture(NS.iconPath(def[4]))
      r.nm:SetText(NS.shortName(def[2]))
      local _, lv = NS.lastVal(v)
      r.vl:SetText(lv and string.format("%.1f", lv) or "\226\128\147")
      r.ch:SetText(NS.pctColored(NS.change(LOA_DATA.ht, v, span)))
      local t, sv = LOA_DATA.ht, {}
      local tmax = t and t[#t] or 0
      for i = 1, #v do
        if span == 0 or (t and t[i] and t[i] >= tmax - span) then sv[#sv + 1] = v[i] end
      end
      spark(r, sv)
    end
  end
  side.child:SetHeight(math.max(10, y))
  local max = math.max(0, y - side.sf:GetHeight())
  if side.sf:GetVerticalScroll() > max then side.sf:SetVerticalScroll(max) end
  side.updBar()
end

local function chip(parent, i)
  local c = parent.chips[i]
  if c then return c end
  c = CreateFrame("Frame", nil, parent)
  c:SetHeight(26)
  NS.fill(c, 0, 0, 0, 0.35):SetAllPoints()
  NS.border(c, { 1, 1, 1 }, 0.07)
  c.dot = c:CreateTexture(nil, "ARTWORK")
  c.dot:SetSize(9, 9)
  c.dot:SetPoint("LEFT", 8, 0)
  c.ic = NS.iconBox(c, 18)
  c.ic:SetPoint("LEFT", 22, 0)
  c.nm = NS.text(c, 12, NS.COL.ink)
  c.nm:SetPoint("LEFT", 46, 0)
  c.ch = NS.text(c, 11, NS.COL.ink2)
  c.ch:SetPoint("LEFT", c.nm, "RIGHT", 8, 0)
  c.x = CreateFrame("Button", nil, c)
  c.x:SetSize(16, 16)
  c.x:SetPoint("RIGHT", -4, 0)
  c.x.t = NS.text(c.x, 14, NS.COL.muted)
  c.x.t:SetPoint("CENTER", 0, 1)
  c.x.t:SetText("\195\151")
  c.x:SetScript("OnEnter", function(self) self.t:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3]) end)
  c.x:SetScript("OnLeave", function(self) self.t:SetTextColor(NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3]) end)
  c.x:SetScript("OnClick", function(self)
    table.remove(st.series, self.idx)
    NS.Refresh()
  end)
  parent.chips[i] = c
  return c
end

local function paintChart()
  local area = main.right
  local d = D()
  local span = NS.rangeSpan(NS.db.range)
  local mov = NS.db.sideMode == "mov" and NS.MoverSeries and NS.MoverSeries()
  local S = mov or st.series
  if not mov then
    for i = #st.series, 1, -1 do
      local s = st.series[i]
      if (s.kind == "idx" and not NS.idx(s.key)) or (s.kind == "item" and not d.cat[s.id]) or (s.kind ~= "idx" and s.kind ~= "item") then table.remove(st.series, i) end
    end
  end
  local list = {}
  for k, s in ipairs(S) do
    local x = NS.seriesData(s)
    x.color = NS.SERIES[k]
    list[k] = x
  end
  for _, c in ipairs(area.chips) do c:Hide() end
  local maxW = area:GetWidth() - main.ranges:GetWidth() - 16
  local x, y = 0, 0
  for k, s in ipairs(list) do
    local c = chip(area, k)
    local col = NS.SERIES[k]
    c.dot:SetColorTexture(col[1], col[2], col[3], 1)
    c.ic.icon:SetTexture(s.icon)
    local it = S[k]
    if it.kind == "item" then
      local cat = d.cat[it.id]
      c.ic:SetQuality(cat and cat[2])
      local q = cat and NS.QC[cat[2]] or NS.COL.ink
      c.nm:SetTextColor(q[1], q[2], q[3])
    else
      c.ic:SetQuality(nil)
      c.nm:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
    end
    c.nm:SetText(s.name)
    c.ch:SetText(NS.pctColored(NS.change(s.t, s.v, span)))
    c.x.idx = k
    c.x:SetShown(not mov)
    local w = 46 + c.nm:GetStringWidth() + 8 + c.ch:GetStringWidth() + 26
    c:SetWidth(w)
    if x > 0 and x + w > maxW then x, y = 0, y + 32 end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", x, -y)
    c:Show()
    x = x + w + 6
  end
  if #list < 5 and not mov then
    area.hint:ClearAllPoints()
    if x > 0 and x + area.hint:GetStringWidth() + 8 > maxW then x, y = 0, y + 32 end
    area.hint:SetPoint("TOPLEFT", x + 4, -y - 7)
    area.hint:Show()
  else
    area.hint:Hide()
  end
  area.chart:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -y - 40)
  area.foot:SetText(#list > 1 and "Compared as % change from the start of the range." or "Index value; every index starts at 100 on Nov 20, after the launch prices settled.")
  if #list == 1 and S[1].kind == "item" then area.foot:SetText("Typical price each hour.") end
  if mov then area.foot:SetText("The top " .. #list .. " in the list on the left, as % change from the start of the range.") end
  if #list == 0 then area.foot:SetText("") end
  area.chart:Draw(list, { span = span, rel = mov and true or nil, emptyText = #list == 0 and (mov and "No movers to chart yet." or "Nothing on the chart. Click an index on the left, or search an item, to add it.") or nil })
end

local function paintHeader()
  local d = D()
  local rn = NS.REGION_NAME[d.region] or string.upper(d.region or "")
  main.note:SetText(rn)
  main.fresh:SetText("Prices " .. NS.ago(d.built) .. " \194\183 " .. date("%b %d, %H:%M", d.built))
  local old = time() - (d.built or 0) > 3 * 3600
  local c = old and NS.COL.dn or NS.COL.muted
  main.fresh:SetTextColor(c[1], c[2], c[3])
  local tw = math.min(300, math.max(main.note:GetStringWidth(), main.fresh:GetStringWidth()))
  main.reload:ClearAllPoints()
  main.reload:SetPoint("RIGHT", main, "TOPRIGHT", -44 - tw - 14, -35)
  local up = NS.appUpdate()
  main.appBtn:SetShown(up ~= nil)
  if not up then main.appPanel:Hide() return end
  local P = main.appPanel
  if up == "" then
    P.head:SetText("A new companion app is out")
    P.body:SetText("Download it from the link below and run it. It replaces the old one and keeps your settings. From then on, updates are a single click inside the app.")
  else
    P.head:SetText("Companion app " .. up .. " is out")
    P.body:SetText("Open " .. NS.color(NS.COL.ink, "Life on Azeroth Companion") .. " from its tray icon by the clock and click " .. NS.color(NS.COL.ink, "Update") .. ". It takes a few seconds and keeps your settings. Or download it from the link below.")
  end
  P:SetHeight(42 + P.body:GetStringHeight() + 14 + 30 + 30)
end

local function f_view()
  local v = NS.db and NS.db.view
  if v == "items" or v == "port" then return v end
  return "market"
end

function NS.Refresh()
  if not main or not main:IsShown() then return end
  if not D() then
    main.emptyState:Show()
    main.body:Hide()
    return
  end
  main.emptyState:Hide()
  main.body:Show()
  main.ranges:Select(NS.db.range)
  local d = D()
  local key, mine = NS.ruleset(), NS.myHouse()
  main.rsSeg:Select(key and string.sub(key, 1, 1))
  main.facSeg:Select(key and string.sub(key, 2, 2))
  for _, b in ipairs(main.rsSeg.buttons) do
    b.mine = mine and string.sub(mine, 1, 1) == b.key
    b.label:SetText(b.text .. (b.mine and " \226\128\162" or ""))
  end
  for _, b in ipairs(main.facSeg.buttons) do
    local hk = (key and string.sub(key, 1, 1) or "0") .. b.key
    local ok = d.houses and d.houses[hk]
    b:SetEnabled(ok and true or false)
    b:SetAlpha(ok and 1 or 0.4)
    b.mine = mine and string.sub(mine, 2, 2) == b.key
    b.label:SetText(b.text .. (b.mine and " \226\128\162" or ""))
  end
  paintHeader()
  if NS.PaintViews then NS.PaintViews() end
  if f_view() == "market" then
    local mode = NS.db.sideMode
    local mov, fav = mode == "mov", mode == "fav"
    local side = main.side
    side.mode:Select(mov and "mov" or fav and "fav" or "idx")
    side.per:SetShown(not mov)
    side.perSub:SetShown(not mov)
    side.head:SetShown(not mov and not fav)
    side.sf:SetShown(not mov and not fav)
    if NS.PaintMovers then NS.PaintMovers(side, mov) end
    if NS.PaintFavs then NS.PaintFavs(side, fav) end
    if not mov then paintSide() end
    paintChart()
  end
end

local function searchHits(q)
  local d = D()
  local words = {}
  for w in string.gmatch(string.lower(q), "%S+") do words[#words + 1] = w end
  if #words == 0 then return {} end
  local ql = string.lower(strtrim and strtrim(q) or q)
  local hits = {}
  for id, c in pairs(d.cat) do
    local n = string.lower(c[1])
    local ok = true
    for _, w in ipairs(words) do
      if not string.find(n, w, 1, true) then ok = false break end
    end
    if ok then
      local rank = n == ql and 0 or string.sub(n, 1, #ql) == ql and 1 or (string.find(" " .. n, " " .. words[1], 1, true) and 2) or 3
      local l = NS.latest(d.region, id)
      hits[#hits + 1] = { id, c, l, rank, l and l[4] or 0 }
    end
  end
  table.sort(hits, function(a, b) if a[4] ~= b[4] then return a[4] < b[4] end if a[5] ~= b[5] then return a[5] > b[5] end return a[2][1] < b[2][1] end)
  local out = {}
  for i = 1, math.min(8, #hits) do out[i] = hits[i] end
  return out
end

local function buildSearch(f)
  local box = CreateFrame("EditBox", nil, f)
  box:SetSize(470, 34)
  box:SetPoint("TOPLEFT", 16, -64)
  box:SetAutoFocus(false)
  box:SetFont(NS.FONT, 13, "")
  box:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
  box:SetTextInsets(34, 10, 0, 0)
  box:SetMaxLetters(60)
  NS.fill(box, 0, 0, 0, 0.55):SetAllPoints()
  NS.border(box, { 0.353, 0.275, 0.125 }, 1)
  local mag = box:CreateTexture(nil, "OVERLAY")
  mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  mag:SetSize(14, 14)
  mag:SetPoint("LEFT", 12, -1)
  mag:SetVertexColor(0.973, 0.827, 0.42)
  local ph = NS.text(box, 13, NS.COL.muted)
  ph:SetPoint("LEFT", 34, 0)
  ph:SetText("Search any item: Copper Ore, Linen Bag, Thunderfury\226\128\166")
  local res = CreateFrame("Frame", nil, f)
  res:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -6)
  res:SetWidth(470)
  res:SetFrameLevel(f:GetFrameLevel() + 40)
  NS.fill(res, 0.055, 0.043, 0.027, 0.98):SetAllPoints()
  NS.border(res, { 0.353, 0.275, 0.125 }, 1)
  res.rows = {}
  res.none = NS.text(res, 12, NS.COL.muted)
  res.none:SetPoint("TOPLEFT", 12, -12)
  res.none:SetText("No item by that name on the auction house.")
  res:Hide()
  local function row(i)
    local r = res.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, res)
    r:SetSize(468, 36)
    r:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 36)
    r.bg = NS.fill(r, 0.973, 0.827, 0.42, 0)
    r.bg:SetAllPoints()
    r.ic = NS.iconBox(r, 26)
    r.ic:SetPoint("LEFT", 10, 0)
    r.nm = NS.text(r, 13, NS.COL.ink)
    r.nm:SetPoint("LEFT", 46, 0)
    r.nm:SetWidth(220)
    r.pr = NS.text(r, 12, NS.COL.ink)
    r.pr:SetPoint("RIGHT", -70, 0)
    r.pr:SetJustifyH("RIGHT")
    r.ch = NS.text(r, 11, NS.COL.ink2)
    r.ch:SetPoint("RIGHT", -12, 0)
    r.ch:SetWidth(54)
    r.ch:SetJustifyH("RIGHT")
    r:SetScript("OnEnter", function(self) self.bg:SetColorTexture(0.973, 0.827, 0.42, 0.08) end)
    r:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.973, 0.827, 0.42, 0) end)
    r:SetScript("OnClick", function(self)
      box:SetText("")
      box:ClearFocus()
      res:Hide()
      NS.OpenItem(self.id)
    end)
    res.rows[i] = r
    return r
  end
  local function show()
    local q = box:GetText() or ""
    ph:SetShown(q == "")
    if not D() or q:gsub("%s", "") == "" then res:Hide() return end
    local hits = searchHits(q)
    for _, r in ipairs(res.rows) do r:Hide() end
    res.first = hits[1] and hits[1][1]
    if #hits == 0 then
      res.none:Show()
      res:SetHeight(38)
    else
      res.none:Hide()
      for i, h in ipairs(hits) do
        local r = row(i)
        r.id = h[1]
        r.ic.icon:SetTexture(NS.itemIcon(h[1]))
        r.ic:SetQuality(h[2][2])
        local qc = NS.QC[h[2][2]] or NS.COL.ink
        r.nm:SetTextColor(qc[1], qc[2], qc[3])
        r.nm:SetText(h[2][1])
        r.pr:SetText(h[3] and NS.coin((NS.mainPrice(h[3]))) or NS.color(NS.COL.muted, "not listed now"))
        r.ch:SetText(h[3] and h[3][5] and NS.pctColored(h[3][5]) or "")
        r:Show()
      end
      res:SetHeight(#hits * 36 + 2)
    end
    res:Show()
  end
  box:SetScript("OnTextChanged", show)
  box:SetScript("OnEditFocusGained", function(self) NS.setBorderColor(self, NS.COL.gold, 0.8) show() end)
  box:SetScript("OnEditFocusLost", function(self) NS.setBorderColor(self, { 0.353, 0.275, 0.125 }, 1) C_Timer.After(0.15, function() if not box:HasFocus() then res:Hide() end end) end)
  box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() res:Hide() end)
  box:SetScript("OnEnterPressed", function(self)
    if res:IsShown() and res.first then
      local id = res.first
      self:SetText("")
      self:ClearFocus()
      res:Hide()
      NS.OpenItem(id)
    end
  end)
  f.search, f.results = box, res
end

local function buildEmpty(f)
  local e = CreateFrame("Frame", nil, f)
  e:SetPoint("TOPLEFT", 16, -64)
  e:SetPoint("BOTTOMRIGHT", -16, 16)
  NS.fill(e, 0, 0, 0, 0.3):SetAllPoints()
  NS.border(e, { 1, 1, 1 }, 0.06)
  local glow = e:CreateTexture(nil, "BACKGROUND", nil, 1)
  glow:SetTexture("Interface\\Buttons\\WHITE8X8")
  glow:SetPoint("TOPLEFT")
  glow:SetPoint("TOPRIGHT")
  glow:SetHeight(220)
  glow:SetGradient("VERTICAL", CreateColor(1, 0.78, 0.31, 0), CreateColor(1, 0.78, 0.31, 0.06))
  local ic = NS.iconBox(e, 60)
  ic.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_17")
  ic:SetQuality(5)
  NS.setBorderColor(ic, NS.COL.gold, 0.9)
  ic:SetPoint("TOP", 0, -46)
  local h = NS.text(e, 28, NS.COL.title, true)
  h:SetPoint("TOP", ic, "BOTTOM", 0, -16)
  h:SetText("The Market needs its companion app")
  local p = NS.text(e, 13, NS.COL.ink2)
  p:SetPoint("TOP", h, "BOTTOM", 0, -10)
  p:SetWidth(600)
  p:SetWordWrap(true)
  p:SetJustifyH("CENTER")
  p:SetSpacing(3)
  p:SetText("Addons can't go online, so a small free Windows app downloads the auction house prices for you every hour. Set it up once and it keeps running quietly in the tray.")

  local steps = {
    { "Download the app", "LifeOnAzerothCompanion.exe, about 350 KB. There is nothing to install." },
    { "Run it once", "It finds your game and fetches fresh prices every hour from then on." },
    { "Load the prices", "Type " .. NS.color(NS.COL.gold, "/reload") .. ", or shift-click the coin by your minimap." },
  }
  local sw, gap = 270, 14
  local left = -(3 * sw + 2 * gap) / 2
  for i, s in ipairs(steps) do
    local b = CreateFrame("Frame", nil, e)
    b:SetSize(sw, 92)
    b:SetPoint("TOPLEFT", e, "TOP", left + (i - 1) * (sw + gap), -238)
    NS.fill(b, 0, 0, 0, 0.35):SetAllPoints()
    NS.border(b, { 1, 1, 1 }, 0.07)
    local dot = b:CreateTexture(nil, "ARTWORK")
    dot:SetTexture("Interface\\Buttons\\WHITE8X8")
    dot:SetVertexColor(NS.COL.gold[1], NS.COL.gold[2], NS.COL.gold[3], 1)
    dot:SetSize(24, 24)
    dot:SetPoint("TOPLEFT", 12, -12)
    local m = b:CreateMaskTexture()
    m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(dot)
    dot:AddMaskTexture(m)
    local n = NS.text(b, 12, { 0.1, 0.07, 0.02 })
    n:SetShadowOffset(0, 0)
    n:SetPoint("CENTER", dot, "CENTER", 0, 0)
    n:SetText(tostring(i))
    local t = NS.text(b, 14, NS.COL.ink)
    t:SetPoint("LEFT", dot, "RIGHT", 10, 0)
    t:SetText(s[1])
    local d = NS.text(b, 11, NS.COL.ink2)
    d:SetPoint("TOPLEFT", 12, -44)
    d:SetWidth(sw - 24)
    d:SetWordWrap(true)
    d:SetSpacing(2)
    d:SetText(s[2])
  end

  local URL = "https://github.com/sanredz/LifeOnAzeroth-Addon/releases/latest"
  local row = CreateFrame("Frame", nil, e)
  row:SetSize(3 * sw + 2 * gap, 36)
  row:SetPoint("TOP", e, "TOP", 0, -352)
  local box = CreateFrame("EditBox", nil, row)
  box:SetPoint("TOPLEFT")
  box:SetPoint("BOTTOMRIGHT", -146, 0)
  box:SetAutoFocus(false)
  box:SetFont(NS.FONT, 13, "")
  box:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
  box:SetTextInsets(12, 12, 0, 0)
  NS.fill(box, 0, 0, 0, 0.6):SetAllPoints()
  NS.border(box, { 0.353, 0.275, 0.125 }, 1)
  box:SetText(URL)
  box:SetCursorPosition(0)
  local hint = NS.text(e, 11, NS.COL.muted)
  hint:SetPoint("TOP", row, "BOTTOM", 0, -8)
  hint:SetText("Click Copy link, then press Ctrl+C and paste it into your browser.")
  local function grab()
    box:SetFocus()
    box:HighlightText()
    hint:SetText("Copied to the box. Now press " .. NS.color(NS.COL.gold, "Ctrl+C") .. " and paste it into your browser.")
    NS.setBorderColor(box, NS.COL.gold, 0.9)
  end
  box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(URL) self:HighlightText() end end)
  box:SetScript("OnEditFocusGained", function(self) self:HighlightText() NS.setBorderColor(self, NS.COL.gold, 0.9) end)
  box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) self:SetCursorPosition(0) NS.setBorderColor(self, { 0.353, 0.275, 0.125 }, 1) end)
  box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  local copy = CreateFrame("Button", nil, row)
  copy:SetPoint("TOPRIGHT")
  copy:SetPoint("BOTTOMRIGHT")
  copy:SetWidth(134)
  local cbg = copy:CreateTexture(nil, "BACKGROUND")
  cbg:SetTexture("Interface\\Buttons\\WHITE8X8")
  cbg:SetAllPoints()
  cbg:SetGradient("VERTICAL", CreateColor(0.835, 0.647, 0.282, 1), CreateColor(1, 0.89, 0.604, 1))
  NS.border(copy, { 0.953, 0.812, 0.455 }, 1)
  local ct = NS.text(copy, 13, { 0.1, 0.07, 0.02 })
  ct:SetShadowOffset(0, 0)
  ct:SetPoint("CENTER")
  ct:SetText("Copy link")
  copy:SetScript("OnEnter", function() cbg:SetGradient("VERTICAL", CreateColor(0.9, 0.72, 0.33, 1), CreateColor(1, 0.94, 0.7, 1)) end)
  copy:SetScript("OnLeave", function() cbg:SetGradient("VERTICAL", CreateColor(0.835, 0.647, 0.282, 1), CreateColor(1, 0.89, 0.604, 1)) end)
  copy:SetScript("OnClick", grab)

  local foot = NS.text(e, 11, NS.COL.muted)
  foot:SetPoint("BOTTOM", 0, 22)
  foot:SetWidth(700)
  foot:SetWordWrap(true)
  foot:SetJustifyH("CENTER")
  foot:SetText("Already running the app? Make sure " .. NS.color(NS.COL.ink2, "Life on Azeroth: Data") .. " is ticked in your AddOns list, then type /reload. If WoW was open when the app first ran, restart the game once.")
  e:Hide()
  f.emptyState = e
end

local function build()
  local f = CreateFrame("Frame", "LifeOnAzerothMarketFrame", UIParent)
  f:SetSize(W, H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    NS.db.pos = { p, rp, x, y }
  end)
  if NS.db.pos then
    f:ClearAllPoints()
    f:SetPoint(NS.db.pos[1], UIParent, NS.db.pos[2], NS.db.pos[3], NS.db.pos[4])
  end
  windowFrame(f)
  local kick = NS.text(f, 10, NS.COL.title2)
  kick:SetPoint("TOPLEFT", 18, -12)
  kick:SetText("LIFE ON AZEROTH \194\183 AUCTION HOUSE")
  local title = NS.text(f, 28, NS.COL.title, true)
  title:SetPoint("TOPLEFT", 16, -24)
  title:SetText("The Market")
  rule(f, -56)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  close:SetScript("OnClick", function() f:Hide() end)
  f.note = NS.text(f, 12, NS.COL.muted)
  f.note:SetPoint("TOPRIGHT", -44, -22)
  f.note:SetJustifyH("RIGHT")
  f.note:SetWidth(300)
  f.note:SetWordWrap(false)
  f.fresh = NS.text(f, 10, NS.COL.muted)
  f.fresh:SetPoint("TOPRIGHT", -44, -38)
  f.fresh:SetJustifyH("RIGHT")
  local rl = CreateFrame("Button", nil, f)
  rl:SetSize(84, 28)
  f.reload = rl
  NS.fill(rl, 0.973, 0.827, 0.42, 0.1):SetAllPoints()
  NS.border(rl, NS.COL.gold, 0.35)
  rl.t = NS.text(rl, 13, NS.COL.gold)
  rl.t:SetPoint("CENTER")
  rl.t:SetText("Reload")
  rl:SetScript("OnClick", function() ReloadUI() end)
  rl:SetScript("OnEnter", function(self)
    NS.setBorderColor(self, NS.COL.gold, 0.9)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Reload the interface", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine("Loads the newest prices the companion app has downloaded. Same as typing /reload.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  rl:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.gold, 0.35) GameTooltip:Hide() end)
  local cz = CreateFrame("Button", nil, f)
  cz:SetSize(100, 28)
  cz:SetPoint("RIGHT", rl, "LEFT", -8, 0)
  NS.fill(cz, 0, 0, 0, 0.3):SetAllPoints()
  NS.border(cz, NS.COL.frame, 1)
  cz.t = NS.text(cz, 13, NS.COL.ink2)
  cz.t:SetPoint("CENTER")
  cz.t:SetText("Customize")
  cz:SetScript("OnClick", function() NS.ToggleCustomize() end)
  cz:SetScript("OnEnter", function(self)
    NS.setBorderColor(self, NS.COL.gold, 0.7)
    self.t:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Customize", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine("Choose the lines in item tooltips and the columns in Your Items.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  cz:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.frame, 1) self.t:SetTextColor(NS.COL.ink2[1], NS.COL.ink2[2], NS.COL.ink2[3]) GameTooltip:Hide() end)
  f.customize = cz
  local ab = CreateFrame("Button", nil, f)
  ab:SetSize(92, 18)
  ab:SetPoint("LEFT", kick, "RIGHT", 12, 0)
  NS.fill(ab, NS.COL.up[1], NS.COL.up[2], NS.COL.up[3], 0.08):SetAllPoints()
  NS.border(ab, NS.COL.up, 0.4)
  ab.t = NS.text(ab, 11, NS.COL.up)
  ab.t:SetPoint("CENTER")
  ab.t:SetText("App update")
  ab:Hide()
  f.appBtn = ab
  local ap = CreateFrame("Frame", nil, f)
  ap:SetWidth(380)
  ap:SetPoint("TOPLEFT", ab, "BOTTOMLEFT", 0, -8)
  ap:SetFrameLevel(f:GetFrameLevel() + 50)
  ap:EnableMouse(true)
  NS.fill(ap, 0.071, 0.055, 0.035, 0.98):SetAllPoints()
  NS.border(ap, NS.COL.frame, 1)
  ap.head = NS.text(ap, 15, NS.COL.title, true)
  ap.head:SetPoint("TOPLEFT", 16, -14)
  ap.body = NS.text(ap, 12, NS.COL.ink2)
  ap.body:SetPoint("TOPLEFT", 16, -42)
  ap:SetHeight(200)
  ap.body:SetWidth(348)
  ap.body:SetWordWrap(true)
  ap.body:SetJustifyH("LEFT")
  ap.body:SetSpacing(2)
  local URL = "https://github.com/sanredz/LifeOnAzeroth-Addon/releases/latest"
  local box = CreateFrame("EditBox", nil, ap)
  box:SetPoint("BOTTOMLEFT", 16, 32)
  box:SetPoint("BOTTOMRIGHT", -16, 32)
  box:SetHeight(30)
  box:SetAutoFocus(false)
  box:SetFont(NS.FONT, 12, "")
  box:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3])
  box:SetTextInsets(10, 10, 0, 0)
  NS.fill(box, 0, 0, 0, 0.6):SetAllPoints()
  NS.border(box, { 0.353, 0.275, 0.125 }, 1)
  box:SetText(URL)
  box:SetCursorPosition(0)
  box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(URL) self:HighlightText() end end)
  box:SetScript("OnEditFocusGained", function(self) self:HighlightText() NS.setBorderColor(self, NS.COL.gold, 0.9) end)
  box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) self:SetCursorPosition(0) NS.setBorderColor(self, { 0.353, 0.275, 0.125 }, 1) end)
  box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() ap:Hide() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  local hint = NS.text(ap, 11, NS.COL.muted)
  hint:SetPoint("BOTTOMLEFT", 16, 12)
  hint:SetText("Press " .. NS.color(NS.COL.gold, "Ctrl+C") .. " to copy the link, then paste it into your browser.")
  ap:Hide()
  f.appPanel = ap
  ab:SetScript("OnClick", function()
    ap:SetShown(not ap:IsShown())
    if ap:IsShown() then box:SetFocus() box:HighlightText() end
  end)
  ab:SetScript("OnEnter", function(self) NS.setBorderColor(self, NS.COL.up, 0.9) end)
  ab:SetScript("OnLeave", function(self) NS.setBorderColor(self, NS.COL.up, 0.4) end)
  buildEmpty(f)
  local body = CreateFrame("Frame", nil, f)
  body:SetAllPoints()
  f.body = body
  buildSearch(body)
  main = f
  local function pick(rsKey, facKey)
    local cur = NS.ruleset() or NS.myHouse() or "0A"
    local hk = (rsKey or string.sub(cur, 1, 1)) .. (facKey or string.sub(cur, 2, 2))
    if LOA_DATA and LOA_DATA.houses and not LOA_DATA.houses[hk] then hk = (rsKey or string.sub(cur, 1, 1)) .. "A" end
    NS.db.house = (hk == NS.myHouse()) and "auto" or hk
    NS.db.houses = NS.db.houses or {}
    NS.db.houses[hk] = time()
    if NS.CloseItem then NS.CloseItem() end
    NS.Refresh()
  end
  f.rsSeg = NS.segmented(body, { "0", "1", "2", "3" }, function(k) pick(k, nil) end, 64)
  f.rsSeg:SetPoint("LEFT", body.search, "RIGHT", 14, 0)
  f.facSeg = NS.segmented(body, { "A", "H", "B" }, function(k) pick(nil, k) end, 84)
  f.facSeg:SetPoint("LEFT", f.rsSeg, "RIGHT", 8, 0)
  local rsLabels = { ["0"] = "PvP", ["1"] = "Normal", ["2"] = "RP", ["3"] = "RP-PvP" }
  local facLabels = { A = "Alliance", H = "Horde", B = "Blackwater" }
  local function tip(self, title, body)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(title, NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine(body, 1, 1, 1, true)
    if self.mine then GameTooltip:AddLine("Your character's.", NS.COL.up[1], NS.COL.up[2], NS.COL.up[3]) end
    if not self:IsEnabled() then GameTooltip:AddLine("No data for this auction house yet.", NS.COL.dn[1], NS.COL.dn[2], NS.COL.dn[3]) end
    GameTooltip:Show()
  end
  for _, b in ipairs(f.rsSeg.buttons) do
    b.text = rsLabels[b.key]
    b.label:SetText(b.text)
    b:HookScript("OnEnter", function(self) tip(self, NS.RULESETS[tonumber(self.key) + 1], "Every ruleset has its own auction houses.") end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end
  for _, b in ipairs(f.facSeg.buttons) do
    b.text = facLabels[b.key]
    b.label:SetText(b.text)
    b:HookScript("OnEnter", function(self) tip(self, facLabels[self.key] .. " auction house", self.key == "B" and "The neutral goblin auction house that both factions can use." or "Only " .. facLabels[self.key] .. " players can buy here.") end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end
  f.side = buildSide(body)
  local right = CreateFrame("Frame", nil, body)
  right:SetPoint("TOPLEFT", f.side, "TOPRIGHT", 18, 0)
  right:SetPoint("BOTTOMRIGHT", -16, 16)
  right.chips = {}
  right.hint = NS.text(right, 11, NS.COL.muted)
  right.hint:SetText("Click indexes on the left, or search an item, to compare up to 5.")
  f.ranges = NS.segmented(right, { "6H", "1D", "1W", "1M", "ALL" }, function(k) NS.db.range = k NS.Refresh() end, 36)
  f.ranges:SetPoint("TOPRIGHT", 0, 0)
  right.chart = NS.Chart.New(right)
  right.chart:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 20)
  right.chart:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -40)
  right.foot = NS.text(right, 11, NS.COL.muted)
  right.foot:SetPoint("BOTTOMLEFT", 0, 0)
  f.right = right
  tinsert(UISpecialFrames, "LifeOnAzerothMarketFrame")
  f:SetScript("OnShow", function() NS.Refresh() end)
  f:SetScript("OnHide", function() if NS.CloseItem then NS.CloseItem() end end)
  if NS.BuildViews then NS.BuildViews(f) end
  f:Hide()
  return f
end

function NS.Toggle()
  if not main then build() end
  if main:IsShown() then main:Hide() else main:Show() end
end

function NS.Main() return main end

local function minimapButton()
  local b = CreateFrame("Button", "LifeOnAzerothMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local ov = b:CreateTexture(nil, "OVERLAY")
  ov:SetSize(53, 53)
  ov:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  ov:SetPoint("TOPLEFT")
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("TOPLEFT", 7, -5)
  local ic = b:CreateTexture(nil, "ARTWORK")
  ic:SetSize(18, 18)
  ic:SetTexture("Interface\\Icons\\INV_Misc_Coin_17")
  ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  ic:SetPoint("TOPLEFT", 7, -6)
  local mask = b:CreateMaskTexture()
  mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetAllPoints(ic)
  ic:AddMaskTexture(mask)
  local function place()
    local a = math.rad(NS.db.minimap.angle or 200)
    local r = (Minimap:GetWidth() / 2) + 5
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
  end
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      NS.db.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      place()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", function(_, btn) if btn == "RightButton" then NS.ToggleCustomize() elseif IsShiftKeyDown() then ReloadUI() else NS.Toggle() end end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Life on Azeroth", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
    GameTooltip:AddLine("Click to open The Market.", 1, 1, 1)
    GameTooltip:AddLine("Shift-click to reload and load new prices.", 1, 1, 1)
    GameTooltip:AddLine("Right-click to customize.", 1, 1, 1)
    local d = LOA_DATA
    if d and d.built then
      GameTooltip:AddLine("Prices " .. NS.ago(d.built) .. ".", NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3])
      if NS.appUpdate() then GameTooltip:AddLine("A companion app update is out. Open the Market to see how.", NS.COL.up[1], NS.COL.up[2], NS.COL.up[3], true) end
    else
      GameTooltip:AddLine("No prices yet: run the companion app.", NS.COL.muted[1], NS.COL.muted[2], NS.COL.muted[3])
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place()
  b:SetShown(not NS.db.minimap.hide)
  NS.minimapButton = b
end

function NS.OnLoad()
  if NS.SetupTooltips then NS.SetupTooltips() end
  NS.events:RegisterEvent("PLAYER_ENTERING_WORLD")
  NS.events:HookScript("OnEvent", function(_, ev)
    if ev ~= "PLAYER_ENTERING_WORLD" then return end
    local h = NS.myHouse()
    if h then
      NS.db.houses = NS.db.houses or {}
      NS.db.houses[h] = time()
    end
    local rs = NS.detectRuleset()
    if rs then
      NS.db.rulesets = NS.db.rulesets or {}
      NS.db.rulesets[rs] = time()
    end
  end)
  if type(NS.db.series) == "table" then st.series = NS.db.series else NS.db.series = st.series end
  minimapButton()
  if NS.SetupOptions then NS.SetupOptions() end
end

SLASH_LIFEONAZEROTH1 = "/market"
SLASH_LIFEONAZEROTH2 = "/loa"
SlashCmdList.LIFEONAZEROTH = function(msg)
  msg = string.lower(msg or "")
  if msg == "tooltip" then
    NS.db.tooltip = NS.db.tooltip == false
    DEFAULT_CHAT_FRAME:AddMessage(NS.color(NS.COL.title, "Life on Azeroth:") .. " prices in item tooltips " .. (NS.db.tooltip and "on." or "off."))
    return
  end
  if msg == "options" or msg == "config" or msg == "customize" then
    NS.ToggleCustomize(true)
    return
  end
  if msg == "minimap" then
    NS.db.minimap.hide = not NS.db.minimap.hide
    if NS.minimapButton then NS.minimapButton:SetShown(not NS.db.minimap.hide) end
    return
  end
  NS.Toggle()
end
