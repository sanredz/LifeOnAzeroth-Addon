export const REGIONS = ['us', 'eu', 'kr', 'tw'];
export const SET_NAMES = ['PvP', 'Normal', 'Roleplay', 'Roleplay PvP'];
export const HOUSE_KEYS = ['0A', '0H', '0B', '1A', '1H', '1B', '2A', '2H', '2B', '3A', '3H', '3B'];
export const FORMAT = 5;
export const DATA_NAME = 'LifeOnAzeroth_Data';
export const ADDON_NAME = 'LifeOnAzeroth_Market';

const HOME = location.hostname === 'lifeonazeroth.com' || location.hostname === 'www.lifeonazeroth.com' || location.hostname === 'localhost' || location.hostname === '127.0.0.1'
  ? 'https://forever-live.sanredz.workers.dev/v1'
  : `${location.origin}/forever-live/v1`;
let api = HOME;

const sleep = (ms) => new Promise((ok) => setTimeout(ok, ms));

async function get(path) {
  let last;
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const r = await fetch(api + path, { cache: 'no-store' });
      if (!r.ok) { const e = new Error(`HTTP ${r.status}`); e.status = r.status; throw e; }
      return await r.text();
    } catch (e) {
      last = e;
      if (e.status && e.status < 500 && e.status !== 429) break;
      await sleep(1500 * (attempt + 1));
    }
  }
  throw last;
}
const getJson = async (path) => JSON.parse(await get(path));

const obj = (o) => (o && typeof o === 'object' && !Array.isArray(o) ? o : {});
const arr = (o) => (Array.isArray(o) ? o : []);
const even = (x) => { const r = Math.round(x); return Math.abs(x % 1) === 0.5 ? 2 * Math.round(x / 2) : r; };
const num = (o) => (o == null ? 0 : Number(o) || 0);
const lng = (o) => (o == null ? 0 : even(Number(o) || 0));
const str = (o) => (o == null ? '' : String(o));

function luaStr(s) {
  let out = '"';
  for (const c of s) {
    if (c === '\\') out += '\\\\';
    else if (c === '"') out += '\\"';
    else if (c === '\n') out += '\\n';
    else if (c === '\r') out += '\\r';
    else if (c === '\0') out += '\\0';
    else out += c;
  }
  return out + '"';
}

const b36 = (v) => (v > 0 ? v.toString(36) : '');

function dec(v) {
  let s = (even(v * 100) / 100).toFixed(2);
  if (s.includes('.')) s = s.replace(/0+$/, '').replace(/\.$/, '');
  return s === '-0' ? '0' : s;
}

export function thin(T) {
  const keep = [];
  if (!T.length) return keep;
  const tmax = T[T.length - 1];
  let last = null;
  for (let i = 0; i < T.length; i++) {
    const t = T[i], age = tmax - t;
    let bucket;
    if (age <= 72 * 3600) bucket = 'h' + i;
    else if (age <= 14 * 86400) bucket = 'q' + Math.floor(t / 21600);
    else if (age <= 60 * 86400) bucket = 'd' + Math.floor(t / 86400);
    else bucket = 'w' + Math.floor(t / 604800);
    if (bucket !== last) { keep.push(i); last = bucket; }
  }
  return keep;
}

function align(arrs, st, pos, K) {
  if (arrs.length < 3) return null;
  const med = arr(arrs[0]), mn = arr(arrs[1]), q = arr(arrs[2]);
  const out = [new Array(K).fill(0), new Array(K).fill(0), new Array(K).fill(0)];
  let any = false;
  for (let j = 0; j < st.length && j < med.length; j++) {
    const p = pos.get(st[j]);
    if (p === undefined) continue;
    out[0][p] = lng(med[j]);
    out[1][p] = j < mn.length ? lng(mn[j]) : 0;
    out[2][p] = j < q.length ? lng(q[j]) : 0;
    if (out[0][p] > 0) any = true;
  }
  return any ? out : null;
}

function trim(a, ht) {
  if (!a || !ht.length) return null;
  const tmax = ht[ht.length - 1], cut = tmax - 30 * 86400;
  let lastSeen = -1;
  for (let p = 0; p < a[0].length; p++) if (a[0][p] > 0) lastSeen = p;
  if (lastSeen < 0 || ht[lastSeen] < cut) return null;
  for (let p = 0; p < a[1].length; p++) if (ht[p] < cut) { a[1][p] = 0; a[2][p] = 0; }
  return a;
}

function writeState(out, state) {
  const T = arr(state.t).map(lng), keep = thin(T);
  out.push('t = {', keep.map((i) => String(T[i])).join(','), '},\n', 'idx = {\n');
  for (const [k, v] of Object.entries(obj(state.idx))) {
    const all = arr(v);
    const vals = keep.map((i) => (i < all.length && all[i] != null ? dec(num(all[i])) : ''));
    out.push('[', luaStr(k), '] = ', luaStr(vals.join(',')), ',\n');
  }
  out.push('},\ncounts = {\n');
  for (const [k, v] of Object.entries(obj(state.counts))) out.push('[', luaStr(k), '] = ', String(lng(v)), ',\n');
  out.push('},\n');
}

function latestLines(lat) {
  let s = '';
  for (const [k, v] of Object.entries(lat)) {
    const l = arr(v);
    if (l.length < 4) continue;
    s += `${k},${lng(l[0])},${lng(l[1])},${lng(l[2])},${lng(l[3])},`;
    if (l.length > 4 && l[4] != null) s += dec(num(l[4]));
    s += '\n';
  }
  return s;
}

function sellLines(all, hk) {
  let s = '';
  for (const [k, v] of Object.entries(all)) {
    const c = arr(obj(v)[hk]);
    if (c.length < 4) continue;
    s += k + c.map((x) => ',' + lng(x)).join('') + '\n';
  }
  return s;
}

function writeHist(out, hist) {
  out.push('hist = {\n');
  for (const id of [...hist.keys()].sort((a, b) => a - b)) {
    out.push('[', String(id), '] = "', hist.get(id).map((a) => a.map(b36).join(',')).join(';'), '",\n');
  }
  out.push('},\n');
}

export function appVersion(info) {
  const v = info && info.app && typeof info.app.v === 'string' && /^\d+\.\d+/.test(info.app.v) ? info.app.v : '1.0.12';
  return v;
}

export async function peekLatest(region) {
  api = HOME;
  const lat = await getJson('/latest/' + region);
  const moved = str(lat.api);
  if (moved.startsWith('https://')) api = moved.replace(/\/+$/, '');
  return { t: lng(lat.t), cat: lng(lat.cat), app: appVersion(lat) };
}

export async function build({ region, wanted, cache, progress = () => {} }) {
  progress('Downloading prices', 0.04);
  const own = obj(await getJson('/market/' + region));
  const markets = new Map([[region, own]]);
  const version = appVersion(own);
  const state = obj(own.state);
  const T = arr(state.t).map(lng);
  if (!T.length) throw new Error('No market data for this region yet.');
  const latest = T[T.length - 1];
  let catVer = 0;
  try { catVer = (await peekLatest(region)).cat; } catch {}

  progress('Downloading the item catalog', 0.08);
  const cat = obj(JSON.parse(catVer ? await cache('catalog-' + catVer, 7 * 86400e3, () => get('/catalog')) : await get('/catalog')));
  let done = 0;
  for (const r of REGIONS) {
    if (r === region) continue;
    progress('Downloading prices in other regions', 0.12 + 0.03 * done++);
    try { markets.set(r, obj(JSON.parse(await cache('market-' + r, 3 * 3600e3, () => get('/market/' + r))))); } catch {}
  }

  progress('Downloading prices for each auction house', 0.22);
  const houses = new Map();
  try {
    const all = obj(await getJson('/market/' + region + '/houses'));
    for (const hk of HOUSE_KEYS) if (all[hk]) houses.set(hk, obj(all[hk]));
  } catch {}
  if (!houses.size) {
    for (const hk of HOUSE_KEYS) { try { houses.set(hk, obj(await getJson('/market/' + region + '/house/' + hk))); } catch {} }
  }
  let sellAll = null;
  try { sellAll = obj(await getJson('/sell/' + region)); } catch {}

  const keep = thin(T), HT = keep.map((i) => T[i]), K = keep.length;
  const pos = new Map(keep.map((i, k) => [T[i], k]));
  const histH = new Map(HOUSE_KEYS.map((hk) => [hk, new Map()]));

  progress('Downloading price history', 0.3);
  let parts = null;
  try {
    const all = await getJson('/shards/' + region);
    if (Array.isArray(all) && all.length === 64) parts = all;
  } catch (e) {
    if (!e.status || e.status >= 500) throw new Error('The price history is busy right now.');
  }
  for (let sh = 0; sh < 64; sh++) {
    const d = obj(parts ? parts[sh] : await getJson('/shard/' + region + '/' + sh));
    if (parts) parts[sh] = null;
    const st = arr(d.t).map(lng);
    for (const [key, v] of Object.entries(obj(d.i))) {
      const arrs = arr(v);
      if (arrs.length < 5) continue;
      const id = Number(key), soldBy = arrs.length > 5 ? obj(arrs[5]) : null;
      for (const [hk, hv] of Object.entries(obj(arrs[4]))) {
        if (!wanted.has(hk) || !histH.has(hk)) continue;
        let ha = trim(align(arr(hv), st, pos, K), HT);
        if (!ha) continue;
        const sold = new Array(K).fill(0);
        if (soldBy && soldBy[hk]) {
          const sa = arr(soldBy[hk]);
          for (let j = 0; j < st.length && j < sa.length; j++) { const p = pos.get(st[j]); if (p !== undefined) sold[p] = lng(sa[j]); }
        }
        histH.get(hk).set(id, [ha[0], ha[1], ha[2], sold]);
      }
    }
    if (sh % 4 === 3) { progress('Reading price history', 0.3 + 0.6 * (sh + 1) / 64); await sleep(0); }
  }

  progress('Writing the addon data', 0.94);
  const out = [];
  const built = Math.floor(Date.now() / 1000);
  out.push('LOA_DATA = {\nv = ', String(FORMAT), ',\n', `app = { v = ${luaStr(version)}, latest = ${luaStr(version)} },\n`, 'built = ', String(built), ',\nlatest = ', String(latest), ',\nregion = ', luaStr(region), ',\n');
  out.push('defs = {\n');
  for (const o of arr(own.defs)) {
    const d = obj(o);
    out.push('{', luaStr(str(d.k)), ',', luaStr(str(d.n)), ',', luaStr(str(d.g)), ',', luaStr(str(d.ic)), ',', luaStr(str(d.d)), '},\n');
  }
  out.push('},\n');
  writeState(out, state);
  out.push('ht = {', HT.map(String).join(','), '},\n');
  let catLines = '', items = 0;
  for (const [k, v] of Object.entries(cat)) {
    const c = arr(v);
    if (c.length < 8) continue;
    catLines += k + '\t' + str(c[0]).replace(/[\t\n]/g, ' ');
    for (let i = 1; i < 8; i++) catLines += '\t' + lng(c[i]);
    catLines += '\n';
    items++;
  }
  out.push('catS = ', luaStr(catLines), ',\n', 'latS = {\n');
  for (const [r, m] of markets) out.push(r, ' = ', luaStr(latestLines(obj(m.latest))), ',\n');
  out.push('},\n', 'houses = {\n');
  for (const hk of HOUSE_KEYS) {
    const hm = houses.get(hk);
    if (!hm) continue;
    const hst = obj(hm.state);
    if (!arr(hst.t).length) continue;
    out.push('[', luaStr(hk), '] = {\n');
    writeState(out, hst);
    out.push('latS = ', luaStr(latestLines(obj(hm.latest))), ',\n');
    if (sellAll) out.push('sellS = ', luaStr(sellLines(sellAll, hk)), ',\n');
    if (wanted.has(hk)) writeHist(out, histH.get(hk)); else out.push('hist = {},\nnohist = true,\n');
    out.push('},\n');
  }
  out.push('},\n}\n');
  return { text: out.join(''), built, latest, items, version };
}

export function tocText(iface, version) {
  return `${iface}\n## Title: Life on Azeroth: |cffffe08aData|r\n## Notes: Auction house prices for the Life on Azeroth Market, kept up to date by the companion app.\n## Author: sanredz\n## Version: ${version}\n\nData.lua\n`;
}

export function wantedFromSaved(text) {
  const found = new Set();
  const m = /\["houses"\]\s*=\s*\{([^}]*)\}/.exec(text || '');
  if (m) for (const n of m[1].matchAll(/\["([0-3][AHB])"\]/g)) { found.add(n[1]); found.add(n[1][0] + 'B'); }
  if (!found.size) {
    const r = /\["rulesets"\]\s*=\s*\{([^}]*)\}/.exec(text || '');
    if (r) for (const n of r[1].matchAll(/\["([^"]+)"\]/g)) { const si = SET_NAMES.indexOf(n[1]); if (si >= 0) for (const f of 'AHB') found.add(si + f); }
  }
  return found;
}

export function portalOf(text) {
  for (const line of (text || '').split(/\r?\n/)) {
    const l = line.trim();
    if (!/^SET portal /i.test(l)) continue;
    const v = l.slice(11).trim().replace(/^"|"$/g, '').toLowerCase();
    if (REGIONS.includes(v)) return v;
  }
  return null;
}
