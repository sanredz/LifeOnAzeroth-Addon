import { gzipSync } from 'node:zlib';
import { readFileSync, writeFileSync, existsSync, mkdirSync } from 'node:fs';

globalThis.location = { hostname: 'localhost', origin: '' };
const realFetch = globalThis.fetch;
const memo = new Map();
globalThis.fetch = async (url, opt) => {
  const keep = !url.includes('/latest/');
  if (keep && memo.has(url)) return new Response(memo.get(url));
  const r = await realFetch(url, opt);
  if (!r.ok) return r;
  const text = await r.text();
  if (keep) memo.set(url, text);
  return new Response(text);
};
const { build, peekLatest, REGIONS, HOUSE_KEYS } = await import('./sync.mjs');

const out = process.argv[2] || 'out';
mkdirSync(out, { recursive: true });
const stampFile = `${out}/latest.json`;
const prev = existsSync(stampFile) ? JSON.parse(readFileSync(stampFile, 'utf8') || '{}') : {};
const next = { ...prev };
const changed = [];
const force = process.env.FORCE === '1';
for (const region of REGIONS) for (let attempt = 0; attempt < 2; attempt++) {
  try {
    const peek = await peekLatest(region);
    if (!force && prev[region] && prev[region].t === peek.t) break;
    let app = null;
    try {
      const lat = await (await fetch(`https://forever-live.sanredz.workers.dev/v1/latest/${region}`)).json();
      if (lat && lat.app && typeof lat.app.v === 'string') app = lat.app;
    } catch (e) {}
    const files = {}, names = [];
    let res;
    for (const rs of [0, 1, 2, 3, 'all']) {
      res = await build({ region, wanted: new Set(HOUSE_KEYS.filter((hk) => rs === 'all' || +hk[0] === rs)), cache: async (k, ms, f) => f() });
      if (!res.text.startsWith('LOA_DATA = {') || !res.text.endsWith('},\n}\n') || res.text.length < 100000) throw new Error('bad output');
      const gz = gzipSync(res.text, { level: 9 });
      const name = `Data-${region}-${rs}.lua.gz`;
      writeFileSync(`${out}/${name}`, gz);
      files[rs] = { size: res.text.length, gz: gz.length };
      names.push(`${out}/${name}`);
      console.log(region, rs, res.latest, res.text.length, gz.length);
    }
    next[region] = { t: peek.t, latest: res.latest, built: res.built, v: res.version, app, files };
    changed.push(...names);
    break;
  } catch (e) {
    console.log(region, 'failed', e && e.message);
    await new Promise((ok) => setTimeout(ok, 20000));
  }
  for (const k of [...memo.keys()]) if (!k.endsWith('/catalog') && !/\/market\/(us|eu|kr|tw)$/.test(k)) memo.delete(k);
}
if (changed.length) {
  const toc = readFileSync(new URL('../LifeOnAzeroth_Market/LifeOnAzeroth_Market.toc', import.meta.url), 'utf8');
  const iface = (/^## Interface:.*$/m.exec(toc) || ['## Interface: 11509'])[0].trim();
  const v = (Object.values(next)[0] || {}).v || '1.1.0';
  writeFileSync(`${out}/LifeOnAzeroth_Data.toc`, `${iface}
## Title: Life on Azeroth: |cffffe08aData|r
## Notes: Auction house prices for the Life on Azeroth Market.
## Author: sanredz
## Version: ${v}

Data.lua
`);
  changed.push(`${out}/LifeOnAzeroth_Data.toc`);
}
writeFileSync(stampFile, JSON.stringify(next));
writeFileSync(`${out}/changed.txt`, changed.join('\n'));
