// OMEGA 11 : test de charge du VRAI code serveur (core.ts + db_supabase.ts) sur PostgreSQL + PostgREST, avec 100 000 PC fictifs.
// Machine jetable de GitHub (tout tourne sur la même machine : serveur, base et générateur). Débit imposé (boucle ouverte).
import http from 'node:http'; import cluster from 'node:cluster'; import { createHmac } from 'node:crypto';
import { handle } from '../serveur/supabase/functions/api/core.ts'; import { supabaseDb } from '../serveur/supabase/functions/api/db_supabase.ts';
const N = 100000, b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const jwt = (() => { const h = b64({ alg: 'HS256', typ: 'JWT' }) + '.' + b64({ role: 'service_role' }); return h + '.' + createHmac('sha256', process.env.JWT).update(h).digest('base64url'); })();
if (!cluster.isPrimary) {
  const db = supabaseDb('http://127.0.0.1:8080', jwt), env = { ADMIN_TOKEN: 'x'.repeat(40), IP_SALT: 'sel', OWNER_EMAIL: 'a@example.com', RELEASE_PUBKEY: '' };
  http.createServer(async (q, a) => { try { const c = []; for await (const x of q) c.push(x); const r = await handle(new Request('http://127.0.0.1' + q.url, { method: q.method, headers: q.headers, body: q.method === 'GET' ? undefined : Buffer.concat(c) }), db, env); a.writeHead(r.status, Object.fromEntries(r.headers)); a.end(Buffer.from(await r.arrayBuffer())); } catch (e) { a.writeHead(599); a.end(String(e)); } }).listen(9000);
} else {
  // PostgREST est servi à la racine ; Supabase le sert sous /rest/v1 : petit relais, comme leur passerelle.
  const ag = new http.Agent({ keepAlive: true, maxSockets: 200 });
  http.createServer((q, a) => { const p = http.request({ port: 3000, path: q.url.replace('/rest/v1', ''), method: q.method, headers: q.headers, agent: ag }, (r) => { a.writeHead(r.statusCode, r.headers); r.pipe(a); }); p.on('error', () => { a.writeHead(502); a.end(); }); q.pipe(p); }).listen(8080);
  cluster.fork(); cluster.fork(); await new Promise((r) => setTimeout(r, 4000));
  const uid = (i) => { const h = i.toString(16).padStart(12, '0'); return `00000000-0000-4000-8000-${h}`; }, key = (i) => ('k' + i).padEnd(43, 'x'), g = new http.Agent({ keepAlive: true, maxSockets: 800 });
  const shot = () => new Promise((ok) => {
    const i = 1 + Math.floor(Math.random() * N), z = Math.random(), t = performance.now(), ip = `10.${i >> 16 & 255}.${i >> 8 & 255}.${i & 255}`; let m = 'GET', p, b, h = { 'x-forwarded-for': ip };
    if (z < .4) p = `/v1/update?version=1.24.1&bucket=${i % 100}&edition=zip`; else if (z < .6) p = '/v1/config?version=1.24.1&lang=fr';
    else { h['x-stony-install'] = uid(i) + ':' + key(i); if (z < .95) { m = 'POST'; p = '/v1/events'; b = JSON.stringify({ events: [1, 2, 3].map(() => ({ name: 'app_start', at: new Date().toISOString(), props: {} })) }); h['content-type'] = 'application/json'; } else p = '/v1/tickets'; }
    const r = http.request({ port: 9000, method: m, path: p, headers: h, agent: g, timeout: 15000 }, (x) => { let s = ''; x.on('data', (d) => { if (s.length < 200) s += d; }); x.on('end', () => ok({ c: x.statusCode, ms: performance.now() - t, p, s })); }); r.on('timeout', () => r.destroy()); r.on('error', () => ok({ c: -1, ms: performance.now() - t, p, s: '' })); r.end(b);
  });
  const w = []; for (let k = 0; k < 40; k++) w.push(await shot()); console.log('ESSAI', JSON.stringify(Object.groupBy(w, (x) => x.c + ' ' + x.p.split('?')[0]), (k, v) => Array.isArray(v) ? v.length + ' ' + v[0].s.slice(0, 90) : v));
  for (const rps of [60, 120, 250, 400, 600, 900]) {
    const D = 60, out = [], t0 = performance.now(); let sent = 0;
    await new Promise((fin) => { const iv = setInterval(() => { const due = Math.floor((performance.now() - t0) / 1000 * rps); while (sent < due && sent < rps * D) { sent++; shot().then((r) => { out.push(r); if (out.length >= rps * D) fin(); }); } if (sent >= rps * D) clearInterval(iv); }, 5); });
    const s = out.map((x) => x.ms).sort((a, b) => a - b), bad = out.filter((x) => x.c !== 200), q = (f) => s[Math.floor(s.length * f)].toFixed(0);
    console.log(`CHARGE ${rps}/s pendant ${D}s : ${out.length} demandes, erreurs ${bad.length} (${JSON.stringify([...new Set(bad.map((x) => x.c + ' ' + x.p.split('?')[0]))].slice(0, 5))}), mediane ${q(.5)} ms, p95 ${q(.95)} ms, p99 ${q(.99)} ms, max ${q(.9999)} ms, débit réel ${(out.length / ((performance.now() - t0) / 1000)).toFixed(0)}/s`);
    if (bad.length > out.length * .05) { console.log('ARRET : plus de 5 % d’erreurs'); break; }
    await new Promise((r) => setTimeout(r, 3000));
  }
  process.exit(0);
}
