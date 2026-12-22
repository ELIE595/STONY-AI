// STONY AI — faux serveur local pour tester l'appli sans compte Supabase.
// Même code que le vrai serveur (core.ts), base et connexion en mémoire.
// Lancer : node --experimental-strip-types serveur/tests/fake-server.mjs <port> [jeton-admin] [e-mail-propriétaire]
// Routes réservées aux tests : /__state (contenu de la base), /__code?email=… (le code « envoyé par e-mail »), /__mails,
// /__pubkey et /__sign (clé de publication de test), /__dl/<fichier> (téléchargements de test, dossier STONY_FAKE_DL_DIR).
import http from 'node:http';
import { readFileSync, existsSync } from 'node:fs';
import { join, basename } from 'node:path';
import { handle } from '../supabase/functions/api/core.ts';
import { memoryDb, memoryAuth } from './memory_db.mjs';
import { newKey, signJson } from '../../Outils/Publier-Version.mjs';

// Clé de publication de TEST, créée à chaque démarrage (routes /__pubkey et /__sign réservées aux tests).
const TESTKEY = newKey();

const port = Number(process.argv[2] || 54321);
const mails = [];
const env = {
  ADMIN_TOKEN: process.argv[3] || 'jeton-admin-de-test-0123456789abcdef', IP_SALT: 'sel-de-test',
  OWNER_EMAIL: process.argv[4] || 'proprio@example.com',
  RELEASE_PUBKEY: TESTKEY.publicB64,
  auth: memoryAuth(),
  mail: { async send(to, subject, text) { mails.push({ to, subject, text }); return true; } },
};
const db = memoryDb();

http.createServer(async (req, res) => {
  const chunks = []; for await (const c of req) chunks.push(c);
  const body = Buffer.concat(chunks);
  const headers = new Headers(); for (const [k, v] of Object.entries(req.headers)) if (typeof v === 'string') headers.set(k, v);
  const u = new URL('http://127.0.0.1' + req.url);
  const send = (o) => { res.writeHead(200, { 'content-type': 'application/json' }); res.end(JSON.stringify(o)); };
  if (u.pathname === '/__state') return send({ installs: [...db._s.installs.values()], events: db._s.events, crashes: db._s.crashes, tickets: [...db._s.tickets.values()], accounts: [...db._s.accounts.values()], links: [...db._s.links.values()], audit: db._s.audit, releases: [...db._s.releases.values()] });
  if (u.pathname === '/__code') return send({ code: env.auth._st.codes.get(String(u.searchParams.get('email') || '').toLowerCase()) || null });
  if (u.pathname === '/__mails') return send({ mails });
  if (u.pathname.startsWith('/__dl/')) { const f = join(process.env.STONY_FAKE_DL_DIR || '.', basename(u.pathname)); if (!process.env.STONY_FAKE_DL_DIR || !existsSync(f)) { res.writeHead(404); res.end(); return; } res.writeHead(200, { 'content-type': 'application/zip' }); res.end(readFileSync(f)); return; }
  if (u.pathname === '/__pubkey') return send({ key: TESTKEY.publicB64 });
  if (u.pathname === '/__sign') { const o = JSON.parse(body.toString('utf8') || '{}'); const r = signJson(TESTKEY.privateJwk, o); return send({ b64: r.b64, signature: r.signature }); }
  const r = await handle(new Request('http://127.0.0.1:' + port + req.url, { method: req.method, headers, body: ['GET', 'HEAD'].includes(req.method) ? undefined : body }), db, env);
  res.writeHead(r.status, Object.fromEntries(r.headers)); res.end(Buffer.from(await r.arrayBuffer()));
}).listen(port, '127.0.0.1', () => console.log('READY ' + port));
