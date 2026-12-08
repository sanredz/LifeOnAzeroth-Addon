local ADDON, NS = ...

NS.FONT = "Fonts\\FRIZQT__.TTF"
NS.TITLE_FONT = "Fonts\\MORPHEUS.TTF"

NS.COL = {
  bg = { 0.071, 0.055, 0.035 },
  panel = { 0, 0, 0, 0.35 },
  frame = { 0.478, 0.353, 0.102 },
  frameDim = { 0.35, 0.27, 0.13 },
  gold = { 0.973, 0.827, 0.42 },
  title = { 1, 0.878, 0.541 },
  title2 = { 0.851, 0.663, 0.251 },
  ink = { 0.953, 0.906, 0.812 },
  ink2 = { 0.788, 0.725, 0.604 },
  muted = { 0.561, 0.506, 0.439 },
  up = { 0.49, 0.863, 0.541 },
  dn = { 0.937, 0.49, 0.427 },
  sparkUp = { 0.373, 0.78, 0.478 },
  sparkDn = { 0.878, 0.392, 0.353 },
}

NS.SERIES = {
  { 0.224, 0.529, 0.898 },
  { 0.851, 0.349, 0.149 },
  { 0.098, 0.62, 0.439 },
  { 0.788, 0.522, 0 },
  { 0.835, 0.318, 0.506 },
}

NS.QC = {
  [0] = { 0.616, 0.616, 0.616 },
  [1] = { 1, 1, 1 },
  [2] = { 0.118, 1, 0 },
  [3] = { 0.227, 0.584, 0.961 },
  [4] = { 0.725, 0.298, 0.969 },
  [5] = { 1, 0.502, 0 },
}

NS.CLASS = { [0] = "Consumable", [1] = "Bag", [2] = "Weapon", [3] = "Gem", [4] = "Armour", [5] = "Reagent", [6] = "Ammo", [7] = "Trade good", [9] = "Recipe", [11] = "Quiver", [12] = "Quest item", [13] = "Key", [15] = "Miscellaneous" }
NS.REGION_NAME = { us = "Americas", eu = "Europe", kr = "Korea", tw = "Taiwan" }
NS.REGIONS = { "us", "eu", "kr", "tw" }
NS.RANGES = { { "6H", 6 * 3600 }, { "1D", 86400 }, { "1W", 7 * 86400 }, { "1M", 30 * 86400 }, { "ALL", 0 } }

function NS.hex(c)
  return string.format("ff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

function NS.color(c, s)
  return "|c" .. NS.hex(c) .. s .. "|r"
end

function NS.rangeSpan(key)
  for _, r in ipairs(NS.RANGES) do
    if r[1] == key then return r[2] end
  end
  return 0
end

local function splitFields(s, sep)
  local out, n = {}, 0
  if not s or s == "" then return out, 0 end
  local from = 1
  while true do
    local a = string.find(s, sep, from, true)
    n = n + 1
    if a then
      out[n] = string.sub(s, from, a - 1)
      from = a + 1
    else
      out[n] = string.sub(s, from)
      break
    end
  end
  return out, n
end
NS.split = splitFields

function NS.decodeNums(s, base)
  local f, n = splitFields(s, ",")
  local out = {}
  for i = 1, n do
    local v = f[i] ~= "" and tonumber(f[i], base) or nil
    out[i] = v or false
  end
  return out, n
end

function NS.Ensure()
  local D = LOA_DATA
  if not D or D.ready then return D end
  D.cat = {}
  for line in string.gmatch((D.catS or "") .. "\n", "([^\n]*)\n") do
    if line ~= "" then
      local f = splitFields(line, "\t")
      local id = tonumber(f[1])
      if id then
        D.cat[id] = { f[2], tonumber(f[3]) or 1, tonumber(f[4]) or 0, tonumber(f[5]) or 15, tonumber(f[6]) or 0, tonumber(f[7]) or 0, tonumber(f[8]) or 0, tonumber(f[9]) or 0 }
      end
    end
  end
  local function parseLat(s)
    local L = {}
    for line in string.gmatch((s or "") .. "\n", "([^\n]*)\n") do
      if line ~= "" then
        local f = splitFields(line, ",")
        local id = tonumber(f[1])
        if id then L[id] = { tonumber(f[2]) or 0, tonumber(f[3]) or 0, tonumber(f[4]) or 0, tonumber(f[5]) or 0, tonumber(f[6]) } end
      end
    end
    return L
  end
  D.lat = {}
  for rg, s in pairs(D.latS or {}) do D.lat[rg] = parseLat(s) end
  for _, R in pairs(D.houses or {}) do
    R.lat = parseLat(R.latS)
    R.latS = nil
    if R.sellS then
      R.sell = {}
      for line in string.gmatch(R.sellS .. "\n", "([^\n]*)\n") do
        local f = splitFields(line, ",")
        local id = tonumber(f[1])
        if id then
          local c = {}
          for i = 1, 4 + 2 * #NS.STEPN do c[i] = tonumber(f[i + 1]) or 0 end
          R.sell[id] = c
        end
      end
      R.sellS = nil
    end
  end
  D.catS, D.latS = nil, nil
  D.ready = true
  return D
end

NS.RULESETS = { "PvP", "Normal", "Roleplay", "Roleplay PvP" }
NS.RULESET_SHORT = { PvP = "PvP", Normal = "Normal", Roleplay = "RP", ["Roleplay PvP"] = "RP-PvP" }

local function rulesetOf(name)
  name = type(name) == "string" and string.lower(name) or ""
  if name == "" then return nil end
  if string.find(name, "rppvp", 1, true) or string.find(name, "rp-pvp", 1, true) or string.find(name, "rp pvp", 1, true) then return "Roleplay PvP" end
  if string.find(name, "pvp", 1, true) then return "PvP" end
  if string.find(name, "rp", 1, true) or string.find(name, "roleplay", 1, true) then return "Roleplay" end
  return "Normal"
end

local function realmId(guid)
  return type(guid) == "string" and string.match(guid, "^Player%-(%d+)%-") or nil
end

local function realmName()
  local ok, name = pcall(GetRealmName)
  if ok and type(name) == "string" and name ~= "" then return name end
  if GetNormalizedRealmName then
    ok, name = pcall(GetNormalizedRealmName)
    if ok and type(name) == "string" and name ~= "" then return name end
  end
end

local function knownRuleset(rid)
  local db = NS.db
  if not db or not rid then return nil end
  local m = type(db.realmRs) == "table" and db.realmRs[rid]
  if m then return m end
  for k, c in pairs(type(db.chars) == "table" and db.chars or {}) do
    if type(c) == "table" and realmId(c.guid or k) == rid then
      local rs = rulesetOf(c.realm)
      if rs then return rs end
      local d = type(c.house) == "string" and tonumber(string.match(c.house, "^([0-3])[AH]$"))
      if d then return NS.RULESETS[d + 1] end
    end
  end
end

function NS.detectRuleset()
  local rid = realmId(NS.charId())
  local rs = rulesetOf(realmName())
  if rs then
    if NS.db and rid then
      NS.db.realmRs = type(NS.db.realmRs) == "table" and NS.db.realmRs or {}
      NS.db.realmRs[rid] = rs
    end
    return rs
  end
  return knownRuleset(rid)
end

NS.FACTIONS = { A = "Alliance", H = "Horde", B = "Blackwater" }

function NS.charId()
  local ok, g = pcall(UnitGUID, "player")
  return ok and type(g) == "string" and g or nil
end

function NS.housePick()
  local m, id = NS.db and NS.db.myHouse, NS.charId()
  local k = type(m) == "table" and id and m[id]
  if type(k) == "string" and string.match(k, "^[0-3][AH]$") then return k end
end

function NS.setHousePick(k)
  local id = NS.charId()
  if not NS.db or not id then return end
  NS.db.myHouse = type(NS.db.myHouse) == "table" and NS.db.myHouse or {}
  NS.db.myHouse[id] = k
  local h = NS.myHouse()
  if h then
    NS.db.houses = NS.db.houses or {}
    NS.db.houses[h] = time()
  end
end

function NS.myHouse()
  return NS.housePick() or NS.detectedHouse()
end

function NS.mainPrice(l)
  if not l then return nil end
  if NS.db and NS.db.mainPrice == "cheapest" and l[2] and l[2] > 0 then return l[2], "Cheapest listed" end
  return l[1], "Typical price"
end

function NS.detectedHouse()
  local rs = NS.detectRuleset()
  local ok, fac = pcall(UnitFactionGroup, "player")
  local f = ok and fac == "Alliance" and "A" or ok and fac == "Horde" and "H" or nil
  if not rs or not f then return nil end
  for i, n in ipairs(NS.RULESETS) do
    if n == rs then return (i - 1) .. f end
  end
end

function NS.houseName(key, short)
  if not key then return nil end
  local rs = NS.RULESETS[tonumber(string.sub(key, 1, 1)) + 1] or "?"
  return (short and NS.RULESET_SHORT[rs] or rs) .. " " .. (NS.FACTIONS[string.sub(key, 2, 2)] or "?")
end

function NS.ruleset()
  local D = LOA_DATA
  if not D or not D.houses then return nil end
  local pick = NS.db and NS.db.house
  if pick == nil or pick == "auto" or not D.houses[pick] then pick = NS.myHouse() end
  if pick and D.houses[pick] then return pick end
  for _, k in ipairs({ "0A", "0H", "1A", "1H", "2A", "2H", "3A", "3H" }) do
    if D.houses[k] then return k end
  end
end

function NS.view()
  local D = LOA_DATA
  local key = NS.ruleset()
  if key then return D.houses[key], key end
  return D, nil
end

NS.IDX_START = 1795132800

local function gear(c) return c[4] == 2 or c[4] == 4 end
local IDX_TEST = {
  TRADE = function(c) return c[4] == 7 end,
  CONS = function(c) return c[4] == 0 end,
  GEAR = function(c) return gear(c) and c[2] >= 2 end,
  RECIPE = function(c) return c[4] == 9 end,
  BAGS = function(c) return c[4] == 1 end,
  ORE = function(c) return c[4] == 7 and c[5] == 7 end,
  CLOTH = function(c) return c[4] == 7 and c[5] == 5 end,
  LEATHER = function(c) return c[4] == 7 and c[5] == 6 end,
  HERB = function(c) return c[4] == 7 and c[5] == 9 end,
  ENCH = function(c) return c[4] == 7 and c[5] == 12 end,
  ELEM = function(c) return c[4] == 7 and c[5] == 10 end,
  MEAT = function(c) return c[4] == 7 and c[5] == 8 end,
  POT = function(c) return c[4] == 0 and c[5] == 1 end,
  ELIX = function(c) return c[4] == 0 and (c[5] == 2 or c[5] == 3) end,
  FOOD = function(c) return c[4] == 0 and c[5] == 5 end,
  BAND = function(c) return c[4] == 0 and c[5] == 7 end,
  SCROLL = function(c) return c[4] == 0 and c[5] == 4 end,
  BLUE = function(c) return gear(c) and c[2] >= 3 end,
  WEAP = function(c) return c[4] == 2 and c[2] >= 2 end,
  PETS = function(c) return c[4] == 15 and c[5] == 2 end,
}
for _, lo in ipairs({ 10, 20, 30, 40, 50 }) do
  IDX_TEST["G" .. lo] = function(c) return gear(c) and c[2] == 2 and c[6] >= lo and c[6] < lo + 10 end
end
for _, sc in ipairs({ 1, 2, 3, 4, 5, 6, 8 }) do
  IDX_TEST["R" .. sc] = function(c) return c[4] == 9 and c[5] == sc end
end
NS.IDX_TEST = IDX_TEST

local function trimmedMean(L)
  table.sort(L)
  local cut = math.floor(#L / 10)
  local s, n = 0, 0
  for i = cut + 1, #L - cut do s = s + L[i] n = n + 1 end
  return n > 0 and s / n or nil
end

local idxBuilt = {}
local function buildIdx(V, rs, yield)
  local D = NS.Ensure()
  local t = D and D.ht
  if not t or not V.hist then return nil end
  local b0
  for i = 1, #t do if t[i] >= NS.IDX_START then b0 = i break end end
  if not b0 then b0 = 1 end
  local top = {}
  for id, l in pairs(V.lat or {}) do
    if l[1] and l[1] > 0 and l[3] and l[3] > 0 then top[#top + 1] = { l[1] * l[3], id } end
  end
  table.sort(top, function(a, b) return a[1] > b[1] end)
  local f100 = {}
  for i = 1, math.min(100, #top) do f100[top[i][2]] = true end
  local logs, cnt = {}, {}
  local done = 0
  for id, hs in pairs(V.hist) do
    done = done + 1
    if yield and done % 300 == 0 then yield() end
    local c = D.cat[id]
    if c then
      local keys
      for k, test in pairs(IDX_TEST) do
        if test(c) then keys = keys or {} keys[#keys + 1] = k end
      end
      if f100[id] then keys = keys or {} keys[#keys + 1] = "F100" end
      if keys then
        local med = type(hs) == "string" and NS.decodeNums(string.match(hs, "^[^;]*"), 36)
        local base
        if med then
          for _, k in ipairs(keys) do cnt[k] = (cnt[k] or 0) + 1 end
          for i = b0, #t do
            local p = med[i]
            if p and p > 0 then
              if not base then base = p end
              local lg = math.log(p / base)
              for _, k in ipairs(keys) do
                local L = logs[k]
                if not L then L = {} logs[k] = L end
                local Li = L[i]
                if not Li then Li = {} L[i] = Li end
                Li[#Li + 1] = lg
              end
            end
          end
        end
      end
    end
  end
  local out = {}
  for k, L in pairs(logs) do
    local v = {}
    for i = 1, #t do
      local Li = L[i]
      local m = Li and #Li >= 3 and trimmedMean(Li)
      v[i] = m and 100 * math.exp(m) or false
    end
    out[k] = v
  end
  return out, cnt
end

local EMPTY = {}

function NS.idxCount(key)
  local _, rs = NS.view()
  local c = idxBuilt[rs or ""]
  return c and c.n and c.n[key]
end
local idxJob

function NS.idx(key)
  local V, rs = NS.view()
  if not V or not V.hist then return nil end
  local c = idxBuilt[rs or ""]
  if c and c.src == V.hist then return c.v[key] end
  if not idxJob and CreateFrame then
    local co = coroutine.create(function() return buildIdx(V, rs, coroutine.yield) end)
    idxJob = CreateFrame("Frame")
    idxJob:SetScript("OnUpdate", function(self)
      local ok, res, cnt = coroutine.resume(co)
      if not ok or coroutine.status(co) == "dead" then
        self:SetScript("OnUpdate", nil)
        idxJob = nil
        idxBuilt[rs or ""] = { src = V.hist, v = ok and res or {}, n = ok and cnt or {} }
        if NS.Refresh then NS.Refresh() end
      end
    end)
  end
  return EMPTY
end

function NS.sellCounts(id, hk)
  local V
  if hk then V = LOA_DATA and LOA_DATA.houses and LOA_DATA.houses[hk] else V = NS.view() end
  return V and V.sell and V.sell[id] or nil, V and V.sell ~= nil
end

NS.STEPS = { 0.7, 0.9, 1, 1.1, 1.25, 1.5 }
NS.STEPN = { "under 70%", "70-90%", "90-100%", "100-110%", "110-125%", "125-150%", "over 150%" }

function NS.stepOf(ratio)
  local k = 1
  while k <= #NS.STEPS and (k <= 2 and ratio >= NS.STEPS[k] or k > 2 and ratio > NS.STEPS[k]) do k = k + 1 end
  return k
end

function NS.stepRate(sc, k)
  local S = #NS.STEPN
  local s, e = sc[4 + k] or 0, sc[4 + S + k] or 0
  if s + e > 0 then return s / (s + e), s, s + e end
end

function NS.chanceColor(p)
  if p >= 0.8 then return NS.COL.up end
  if p >= 0.5 then return { 0.973, 0.827, 0.42 } end
  return NS.COL.dn
end

function NS.sellTip(sc, mine)
  if not sc then return end
  local m = NS.COL.muted
  local S = #NS.STEPN
  local function line(label, s, e, hl)
    local n = s + e
    local c = hl and NS.COL.title or { 1, 1, 1 }
    GameTooltip:AddDoubleLine(label, n > 0 and (math.floor(100 * s / n + 0.5) .. "%  " .. NS.color(m, NS.fmt(s) .. " of " .. NS.fmt(n))) or NS.color(m, "none ended yet"), c[1], c[2], c[3], 1, 1, 1)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Sell rate, last 7 days", NS.COL.title[1], NS.COL.title[2], NS.COL.title[3])
  line("Overall", sc[1] + sc[2], sc[3] + sc[4])
  local any = false
  for k = 1, S do if (sc[4 + k] or 0) + (sc[4 + S + k] or 0) > 0 then any = true end end
  if any then
    GameTooltip:AddLine("Listed at, vs the typical price", m[1], m[2], m[3])
    for k = 1, S do line("  " .. NS.STEPN[k], sc[4 + k] or 0, sc[4 + S + k] or 0, k == mine) end
  else
    line("At or below typical price", sc[1], sc[3])
    line("Above typical price", sc[2], sc[4])
  end
  GameTooltip:AddLine("Finished auctions on this auction house that sold instead of running out, by their price against the typical price in the last hour they were listed. A cancelled auction counts as sold.", m[1], m[2], m[3], true)
end

local histCache = {}
function NS.hist(id, hk)
  local V, rs
  if hk then
    V, rs = LOA_DATA and LOA_DATA.houses and LOA_DATA.houses[hk], hk
  else
    V, rs = NS.view()
  end
  local s = V and V.hist and V.hist[id]
  if not s then return nil end
  local ck = (rs or "") .. "|" .. id
  local c = histCache[ck]
  if c and c.src == s then return c.h end
  local parts = splitFields(s, ";")
  local h = { med = NS.decodeNums(parts[1] or "", 36), min = NS.decodeNums(parts[2] or "", 36), qty = NS.decodeNums(parts[3] or "", 36), sold = parts[4] and NS.decodeNums(parts[4], 36) or nil }
  histCache[ck] = { src = s, h = h }
  return h
end

function NS.def(key)
  local D = LOA_DATA
  if not D then return nil end
  for _, d in ipairs(D.defs) do
    if d[1] == key then return d end
  end
end

function NS.shortName(n)
  n = n:gsub("^Green gear (%d+)\226\128\147(%d+)$", "Green, lvl %1\226\128\147%2")
  n = n:gsub(" patterns$", "")
  n = n:gsub("^Blue gear$", "Blue and up")
  n = n:gsub(" and ", " & ", 1)
  return n
end

function NS.itemName(id)
  local c = LOA_DATA and LOA_DATA.cat and LOA_DATA.cat[id]
  return c and c[1] or ("Item " .. id)
end

function NS.itemIcon(id)
  local c = LOA_DATA and LOA_DATA.cat and LOA_DATA.cat[id]
  if c and c[3] and c[3] ~= 0 then return c[3] end
  local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  local ok, ic = pcall(get, id)
  if ok and ic then return ic end
  return 134400
end

function NS.iconPath(name)
  return "Interface\\Icons\\" .. name
end

function NS.latest(rg, id)
  local D = LOA_DATA
  if not D then return nil end
  if rg == D.region then
    local V = NS.view()
    return V.lat and V.lat[id]
  end
  local L = D.lat and D.lat[rg]
  return L and L[id]
end

function NS.latestAll(rg, id)
  local L = LOA_DATA and LOA_DATA.lat and LOA_DATA.lat[rg]
  return L and L[id]
end

function NS.lastVal(v)
  for i = #v, 1, -1 do
    if v[i] then return i, v[i] end
  end
  return nil, nil
end

function NS.change(t, v, span)
  local li, lv = NS.lastVal(v)
  if not li then return nil end
  local bi
  for i = 1, #v do
    if v[i] and (not span or span == 0 or t[i] >= t[li] - span) then bi = i break end
  end
  if not bi or bi == li or v[bi] == 0 then return nil end
  return 100 * (lv / v[bi] - 1)
end

local trendCache = {}
function NS.trend(id, hk, days)
  local D, h = LOA_DATA, NS.hist(id, hk)
  local t = D and D.ht
  if not h or not t then return nil end
  local v = h.med
  local li = NS.lastVal(v)
  if not li or not t[li] then return nil end
  local ck = (hk or "") .. "|" .. id .. "|" .. (days or 7)
  local c = trendCache[ck]
  if c and c.src == v and c.at == t[li] then return c.pct, c.fit end
  local from = t[li] - (days or 7) * 86400
  local B, keys = {}, {}
  for i = 1, #v do
    if v[i] and v[i] > 0 and t[i] and t[i] >= from then
      local k = math.floor((t[i] - from) / 21600)
      if not B[k] then B[k] = { ts = 0, ls = {} } keys[#keys + 1] = k end
      local b = B[k]
      b.ts = b.ts + t[i]
      b.ls[#b.ls + 1] = math.log(v[i])
    end
  end
  table.sort(keys)
  local xs, ys = {}, {}
  for _, k in ipairs(keys) do
    local b = B[k]
    table.sort(b.ls)
    local m = #b.ls
    xs[#xs + 1] = b.ts / m
    ys[#ys + 1] = m % 2 == 1 and b.ls[(m + 1) / 2] or (b.ls[m / 2] + b.ls[m / 2 + 1]) / 2
  end
  local n = #xs
  if n < 8 or xs[n] - xs[1] < 3 * 86400 then trendCache[ck] = { src = v, at = t[li] } return nil end
  local sl, up, dn = {}, 0, 0
  for a = 1, n - 1 do
    for b = a + 1, n do
      local dx = xs[b] - xs[a]
      if dx >= 86400 then
        local d = (ys[b] - ys[a]) / dx
        sl[#sl + 1] = d
        if d > 0 then up = up + 1 elseif d < 0 then dn = dn + 1 end
      end
    end
  end
  if #sl == 0 then return nil end
  table.sort(sl)
  local m = #sl % 2 == 1 and sl[(#sl + 1) / 2] or (sl[#sl / 2] + sl[#sl / 2 + 1]) / 2
  local pct = 100 * (math.exp(m * 7 * 86400) - 1)
  local fit = (up - dn) / #sl
  trendCache[ck] = { src = v, at = t[li], pct = pct, fit = fit }
  return pct, fit
end

function NS.trendText(pct, fit)
  if not pct then return nil end
  if math.abs(pct) < 3 or math.abs(fit or 0) < 0.25 then return NS.color(NS.COL.muted, "Steady") end
  local word = pct > 0 and "Rising " or "Falling "
  local col = pct > 0 and NS.COL.up or NS.COL.dn
  return NS.color(col, word .. (pct > 0 and "+" or "") .. string.format(math.abs(pct) >= 10 and "%.0f" or "%.1f", pct) .. "%") .. NS.color(NS.COL.muted, " a week")
end

function NS.pctText(v)
  if not v then return "\226\128\147" end
  local s = math.abs(v) < 10 and string.format("%.1f", v) or string.format("%.0f", v)
  return (v > 0 and "+" or "") .. s .. "%"
end

function NS.pctColored(v)
  if not v then return NS.color(NS.COL.muted, "\226\128\147") end
  local c = v > 0 and NS.COL.up or v < 0 and NS.COL.dn or NS.COL.ink2
  return NS.color(c, NS.pctText(v))
end

function NS.fmt(n)
  n = math.floor((n or 0) + 0.5)
  local s = tostring(n)
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  if out:sub(1, 1) == "," then out = out:sub(2) end
  return out
end

local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:1:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:1:0|t"

function NS.coin(c)
  c = math.floor((c or 0) + 0.5)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = NS.fmt(g) .. GOLD end
  if s > 0 and g < 1000 then out[#out + 1] = s .. SILVER end
  if (k > 0 and g < 10) or c == 0 then out[#out + 1] = k .. COPPER end
  return table.concat(out, " ")
end

function NS.coinShort(c)
  c = math.max(0, c or 0)
  if c >= 1000000 then return string.format("%.0fg", c / 10000) end
  if c >= 10000 then
    local g = c / 10000
    return (g < 10 and string.format("%.1fg", g) or string.format("%.0fg", g)):gsub("%.0g$", "g")
  end
  if c >= 100 then return string.format("%.0fs", c / 100) end
  return string.format("%.0fc", c)
end

function NS.ago(t)
  if not t then return "" end
  local s = time() - t
  if s < 90 then return "just now" end
  if s < 3600 then return math.floor(s / 60 + 0.5) .. " min ago" end
  if s < 86400 then
    local h = math.floor(s / 3600 + 0.5)
    return h .. (h == 1 and " hour ago" or " hours ago")
  end
  local d = math.floor(s / 86400 + 0.5)
  return d .. (d == 1 and " day ago" or " days ago")
end

local function verNum(v)
  local a, b, c = string.match(type(v) == "string" and v or "", "^(%d+)%.(%d+)%.?(%d*)")
  if not a then return nil end
  return tonumber(a) * 1000000 + tonumber(b) * 1000 + (tonumber(c) or 0)
end

function NS.appUpdate()
  local d = LOA_DATA
  if type(d) ~= "table" then return nil end
  local a = d.app
  if type(a) ~= "table" then return "" end
  local have, latest = verNum(a.v), verNum(a.latest)
  if have and latest and latest > have then return a.latest end
end

function NS.fmtTime(t, span)
  t = math.floor(t)
  if span > 3 * 86400 then return date("%b %d", t) end
  if span > 18 * 3600 then return date("%b %d, %H:%M", t) end
  return date("%H:%M", t)
end

function NS.font(fs, size, flags, title)
  fs:SetFont(title and NS.TITLE_FONT or NS.FONT, size, flags or "")
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetShadowOffset(1, -1)
  return fs
end

function NS.text(parent, size, col, title, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  NS.font(fs, size, nil, title)
  local c = col or NS.COL.ink
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return fs
end

function NS.fill(parent, r, g, b, a, layer, sub)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
  t:SetColorTexture(r, g, b, a or 1)
  return t
end

function NS.border(f, c, a, inset)
  inset = inset or 0
  local r, g, b = c[1], c[2], c[3]
  local edges = {}
  for i = 1, 4 do
    local t = f:CreateTexture(nil, "BORDER", nil, 7)
    t:SetColorTexture(r, g, b, a or 1)
    edges[i] = t
  end
  edges[1]:SetPoint("TOPLEFT", inset, -inset) edges[1]:SetPoint("TOPRIGHT", -inset, -inset) edges[1]:SetHeight(1)
  edges[2]:SetPoint("BOTTOMLEFT", inset, inset) edges[2]:SetPoint("BOTTOMRIGHT", -inset, inset) edges[2]:SetHeight(1)
  edges[3]:SetPoint("TOPLEFT", inset, -inset) edges[3]:SetPoint("BOTTOMLEFT", inset, inset) edges[3]:SetWidth(1)
  edges[4]:SetPoint("TOPRIGHT", -inset, -inset) edges[4]:SetPoint("BOTTOMRIGHT", -inset, inset) edges[4]:SetWidth(1)
  f.edges = edges
  return edges
end

function NS.setBorderColor(f, c, a)
  for _, t in ipairs(f.edges or {}) do t:SetColorTexture(c[1], c[2], c[3], a or 1) end
end

function NS.panel(parent, a)
  local f = CreateFrame("Frame", nil, parent)
  NS.fill(f, 0, 0, 0, a or 0.35):SetAllPoints()
  NS.border(f, { 1, 1, 1 }, 0.06)
  return f
end

function NS.iconBox(parent, size, q)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  local bd = f:CreateTexture(nil, "BACKGROUND")
  bd:SetAllPoints()
  bd:SetColorTexture(0, 0, 0, 1)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetPoint("TOPLEFT", 1, -1)
  f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  NS.border(f, NS.COL.frameDim, 1)
  function f:SetQuality(qq)
    local c = qq and NS.QC[qq] or NS.COL.frameDim
    NS.setBorderColor(self, c, qq and 0.9 or 1)
  end
  if q then f:SetQuality(q) end
  return f
end

function NS.button(parent, w, h, label, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.bg = NS.fill(b, 0, 0, 0, 0)
  b.bg:SetAllPoints()
  b.label = NS.text(b, size or 12, NS.COL.muted)
  b.label:SetPoint("CENTER")
  b.label:SetText(label)
  b:SetScript("OnEnter", function(self) if not self.on then self.label:SetTextColor(NS.COL.ink[1], NS.COL.ink[2], NS.COL.ink[3]) self.bg:SetColorTexture(1, 1, 1, 0.05) end end)
  b:SetScript("OnLeave", function(self) self:SetOn(self.on) end)
  function b:SetOn(on)
    self.on = on
    local c = on and NS.COL.gold or NS.COL.muted
    self.label:SetTextColor(c[1], c[2], c[3])
    self.bg:SetColorTexture(0.973, 0.827, 0.42, on and 0.16 or 0)
  end
  return b
end

function NS.segmented(parent, keys, onPick, w)
  local f = NS.panel(parent, 0.4)
  local bw = w or 34
  f:SetSize(#keys * bw + 6, 26)
  f.buttons = {}
  for i, k in ipairs(keys) do
    local b = NS.button(f, bw, 20, k, 11)
    b:SetPoint("LEFT", 3 + (i - 1) * bw, 0)
    b.key = k
    b:SetScript("OnClick", function() onPick(k) end)
    f.buttons[i] = b
  end
  function f:Select(key)
    for _, b in ipairs(self.buttons) do b:SetOn(b.key == key) end
  end
  return f
end

NS.events = CreateFrame("Frame")
NS.events:RegisterEvent("ADDON_LOADED")
NS.events:SetScript("OnEvent", function(self, ev, name)
  if ev == "ADDON_LOADED" and name == ADDON then
    LifeOnAzeroth_MarketDB = LifeOnAzeroth_MarketDB or {}
    local db = LifeOnAzeroth_MarketDB
    db.range = db.range or "ALL"
    db.minimap = db.minimap or { angle = 200, hide = false }
    NS.db = db
    if NS.OnLoad then NS.OnLoad() end
    self:UnregisterEvent("ADDON_LOADED")
  end
end)
