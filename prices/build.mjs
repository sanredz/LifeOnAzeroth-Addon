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
    const files = {}, names = [];
    let res;
    for (let rs = 0; rs < 4; rs++) {
      res = await build({ region, wanted: new Set(HOUSE_KEYS.filter((hk) => +hk[0] === rs)), cache: async (k, ms, f) => f() });
      if (!res.text.startsWith('LOA_DATA = {') || !res.text.endsWith('},\n}\n') || res.text.length < 100000) throw new Error('bad output');
      const gz = gzipSync(res.text, { level: 9 });
      const name = `Data-${region}-${rs}.lua.gz`;
      writeFileSync(`${out}/${name}`, gz);
      files[rs] = { size: res.text.length, gz: gz.length };
      names.push(`${out}/${name}`);
      console.log(region, rs, res.latest, res.text.length, gz.length);
    }
    next[region] = { t: peek.t, latest: res.latest, built: res.built, v: res.version, files };
    changed.push(...names);
    break;
  } catch (e) {
    console.log(region, 'failed', e && e.message);
    await new Promise((ok) => setTimeout(ok, 20000));
  }
  for (const k of [...memo.keys()]) if (!k.endsWith('/catalog') && !/\/market\/(us|eu|kr|tw)$/.test(k)) memo.delete(k);
}
writeFileSync(stampFile, JSON.stringify(next));
writeFileSync(`${out}/changed.txt`, changed.join('\n'));
