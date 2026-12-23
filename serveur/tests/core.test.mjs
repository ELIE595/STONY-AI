// STONY AI — tests de la porte d'entrée (core.ts) avec la fausse base en mémoire.
// Lancer : node --experimental-strip-types --test serveur/tests/
import test from 'node:test';
import assert from 'node:assert/strict';
import { handle, scrub, EVENTS } from '../supabase/functions/api/core.ts';
import { memoryDb, memoryAuth } from './memory_db.mjs';

const ADMIN = 'jeton-admin-de-test-0123456789abcdef';
function mk() { return { db: memoryDb(), env: { ADMIN_TOKEN: ADMIN, IP_SALT: 'sel', OWNER_EMAIL: 'proprio@example.com', auth: memoryAuth() } }; }
async function login(t, email) {
  await call(t, 'POST', '/v1/account/start', { email });
  const r = await call(t, 'POST', '/v1/account/verify', { email, code: t.env.auth._st.codes.get(email) });
  assert.equal(r.status, 200); return { authorization: 'Bearer ' + r.j.access_token };
}
async function call(t, method, path, body, headers = {}) {
  const r = await handle(new Request('http://x/api' + path, { method, headers: { 'content-type': 'application/json', 'x-forwarded-for': headers.ip || '203.0.113.7', ...headers }, body: body === undefined ? undefined : (typeof body === 'string' ? body : JSON.stringify(body)) }), t.db, t.env);
  let j = null; try { j = await r.json(); } catch {}
  return { status: r.status, j, h: r.headers };
}
async function install(t, consent = 'stats_crash') {
  const r = await call(t, 'POST', '/v1/install', { consent, version: '1.6.0', lang: 'fr', country: 'KE', edition: 'zip' });
  assert.equal(r.status, 201);
  return { id: r.j.install_id, key: r.j.install_key, h: { 'x-stony-install': r.j.install_id + ':' + r.j.install_key } };
}

test('santé', async () => { const t = mk(); const r = await call(t, 'GET', '/v1/health'); assert.equal(r.status, 200); assert.equal(r.j.ok, true); assert.equal(r.h.get('cache-control'), 'no-store'); });

test('installation : identifiant + clé, seule l empreinte est gardée', async () => {
  const t = mk(); const i = await install(t);
  assert.match(i.id, /^[0-9a-f-]{36}$/); assert.equal(i.key.length, 43);
  const row = t.db._s.installs.get(i.id);
  assert.equal(row.key_hash.length, 64); assert.ok(!JSON.stringify(row).includes(i.key)); assert.equal(row.country, 'KE');
});

test('installation : consentement obligatoire et valide', async () => {
  const t = mk();
  assert.equal((await call(t, 'POST', '/v1/install', { version: '1.6.0' })).status, 400);
  assert.equal((await call(t, 'POST', '/v1/install', { consent: 'tout' })).status, 400);
});

test('installation : pays faux ou champ inconnu ignoré', async () => {
  const t = mk(); const r = await call(t, 'POST', '/v1/install', { consent: 'stats', country: 'Kenya', role: 'admin', is_admin: true });
  const row = t.db._s.installs.get(r.j.install_id); assert.equal(row.country, null); assert.equal(row.role, undefined); assert.equal(row.is_admin, undefined);
});

test('installation : limite de 10 par heure et par adresse', async () => {
  const t = mk(); let last;
  for (let i = 0; i < 11; i++) last = await call(t, 'POST', '/v1/install', { consent: 'stats' });
  assert.equal(last.status, 429);
  assert.equal((await call(t, 'POST', '/v1/install', { consent: 'stats' }, { ip: '198.51.100.2' })).status, 201);
});

test('authentification : sans clé, fausse clé, clé d une autre installation', async () => {
  const t = mk(); const a = await install(t); const b = await install(t);
  assert.equal((await call(t, 'GET', '/v1/tickets')).status, 401);
  assert.equal((await call(t, 'GET', '/v1/tickets', undefined, { 'x-stony-install': a.id + ':' + 'A'.repeat(43) })).status, 401);
  assert.equal((await call(t, 'GET', '/v1/tickets', undefined, { 'x-stony-install': a.id + ':' + b.key })).status, 401);
  assert.equal((await call(t, 'GET', '/v1/tickets', undefined, a.h)).status, 200);
});

test('authentification : trop d échecs → 429', async () => {
  const t = mk(); const a = await install(t); let r;
  for (let i = 0; i < 31; i++) r = await call(t, 'GET', '/v1/tickets', undefined, { 'x-stony-install': a.id + ':' + 'B'.repeat(43), ip: '192.0.2.9' });
  assert.equal(r.status, 429);
});

test('événements : liste fermée, champs vérifiés, le reste refusé', async () => {
  const t = mk(); const a = await install(t, 'stats');
  const r = await call(t, 'POST', '/v1/events', { events: [
    { name: 'page_view', props: { page: 'fix' } },
    { name: 'repair_result', props: { id: 'dns_flush', ok: true } },
    { name: 'page_view', props: { page: 'C:\\Users\\Elie' } },
    { name: 'keylogger', props: {} },
    { name: 'page_view', props: { page: 'fix', file: 'secret.docx' } },
    { name: 'app_start', props: { version: '1.6.0', lang: 'fr', edition: 'zip', os_build: 22631 } },
  ] }, a.h);
  assert.equal(r.status, 200); assert.equal(r.j.accepted, 3); assert.equal(r.j.rejected, 3);
  assert.ok(!JSON.stringify(t.db._s.events).includes('Elie')); assert.ok(!JSON.stringify(t.db._s.events).includes('secret'));
});

test('événements : 50 au plus par envoi, date ramenée à maintenant si absurde', async () => {
  const t = mk(); const a = await install(t, 'stats');
  const many = Array.from({ length: 51 }, () => ({ name: 'page_view', props: { page: 'home' } }));
  assert.equal((await call(t, 'POST', '/v1/events', { events: many }, a.h)).status, 400);
  await call(t, 'POST', '/v1/events', { events: [{ name: 'page_view', at: '2099-01-01T00:00:00Z', props: { page: 'home' } }] }, a.h);
  assert.ok(new Date(t.db._s.events.at(-1).at).getFullYear() < 2099);
});

test('événements : refusés sans consentement statistiques', async () => {
  const t = mk(); const a = await install(t, 'support');
  assert.equal((await call(t, 'POST', '/v1/events', { events: [{ name: 'page_view', props: { page: 'home' } }] }, a.h)).status, 403);
});

test('corps trop gros refusé', async () => {
  const t = mk(); const a = await install(t, 'stats');
  const r = await call(t, 'POST', '/v1/events', JSON.stringify({ events: [], pad: 'x'.repeat(40000) }), a.h);
  assert.equal(r.status, 413);
});

test('plantages : nettoyés (chemins, e-mails, IP, identifiants) et seulement avec accord', async () => {
  const t = mk(); const s = await install(t, 'stats');
  assert.equal((await call(t, 'POST', '/v1/crash', { crashes: [{ kind: 'oops', message: 'x' }] }, s.h)).status, 403);
  const a = await install(t, 'stats_crash');
  const r = await call(t, 'POST', '/v1/crash', { crashes: [{ kind: 'oops', place: 'BkRun', version: '1.6.0', count: 3, message: 'Accès refusé C:\\Users\\Elie\\Documents\\banque.pdf pour elie@mail.com depuis 192.168.1.4 id 0123456789abcdef0123456789abcdef' }] }, a.h);
  assert.equal(r.j.accepted, 1);
  const m = t.db._s.crashes[0].message;
  assert.ok(!m.includes('Elie') && !m.includes('banque') && !m.includes('elie@') && !m.includes('192.168') && !m.includes('0123456789abcdef0123'), m);
});

test('tickets : création, liste par installation seulement, 5 par jour', async () => {
  const t = mk(); const a = await install(t, 'support'); const b = await install(t, 'support');
  const r = await call(t, 'POST', '/v1/tickets', { subject: 'Wi-Fi coupé', message: 'Le Wi-Fi se coupe le soir', report: 'Windows 11 22631, dossier C:\\Users\\Elie', contact_email: 'elie@example.com', lang: 'fr' }, a.h);
  assert.equal(r.status, 201); assert.match(r.j.ticket_id, /^STY-[A-Z0-9]{6}$/);
  assert.ok(!t.db._s.tickets.get(r.j.ticket_id).report.includes('Elie'));
  const la = await call(t, 'GET', '/v1/tickets', undefined, a.h); const lb = await call(t, 'GET', '/v1/tickets', undefined, b.h);
  assert.equal(la.j.tickets.length, 1); assert.equal(lb.j.tickets.length, 0);
  for (let i = 0; i < 4; i++) await call(t, 'POST', '/v1/tickets', { subject: 'abc', message: 'abc' }, a.h);
  assert.equal((await call(t, 'POST', '/v1/tickets', { subject: 'abc', message: 'abc' }, a.h)).status, 429);
});

test('tickets : e-mail invalide et textes trop longs refusés', async () => {
  const t = mk(); const a = await install(t, 'support');
  assert.equal((await call(t, 'POST', '/v1/tickets', { subject: 'abc', message: 'abc', contact_email: 'pas-un-mail' }, a.h)).status, 400);
  assert.equal((await call(t, 'POST', '/v1/tickets', { subject: 'a'.repeat(121), message: 'abc' }, a.h)).status, 400);
});

test('mise à jour : consentement changé, champs vérifiés', async () => {
  const t = mk(); const a = await install(t, 'stats');
  assert.equal((await call(t, 'POST', '/v1/install/update', { consent: 'support', lang: 'sw' }, a.h)).status, 200);
  assert.equal(t.db._s.installs.get(a.id).consent, 'support'); assert.equal(t.db._s.installs.get(a.id).lang, 'sw');
  assert.equal((await call(t, 'POST', '/v1/install/update', { consent: 'admin' }, a.h)).status, 400);
});

test('oubli : tout est effacé, la clé ne marche plus', async () => {
  const t = mk(); const a = await install(t, 'stats_crash');
  await call(t, 'POST', '/v1/events', { events: [{ name: 'page_view', props: { page: 'home' } }] }, a.h);
  await call(t, 'POST', '/v1/tickets', { subject: 'abc', message: 'abc' }, a.h);
  const r = await call(t, 'POST', '/v1/forget', {}, a.h);
  assert.deepEqual(r.j.deleted, { events: 1, crashes: 0, tickets: 1 });
  assert.equal(t.db._s.installs.size, 0);
  assert.equal((await call(t, 'GET', '/v1/tickets', undefined, a.h)).status, 401);
});

test('admin : désactivé sans jeton configuré', async () => {
  const t = mk(); t.env.ADMIN_TOKEN = 'court'; const o = await login(t, 'proprio@example.com');
  assert.equal((await call(t, 'GET', '/v1/admin/stats', undefined, { ...o, 'x-stony-admin': 'court' })).status, 503);
});

test('admin : propriétaire + bon jeton accepté et journalisé ; mauvais jeton refusé puis bloqué', async () => {
  const t = mk(); const o = await login(t, 'proprio@example.com'); let r;
  r = await call(t, 'GET', '/v1/admin/stats', undefined, { ...o, 'x-stony-admin': ADMIN });
  assert.equal(r.status, 200); assert.ok(r.j.stats); assert.equal(t.db._s.audit.at(-1).action, 'stats'); assert.equal(t.db._s.audit.at(-1).actor, 'proprio@example.com');
  assert.equal(r.h.get('access-control-allow-origin'), '*');
  for (let i = 0; i < 11; i++) r = await call(t, 'GET', '/v1/admin/stats', undefined, { ...o, 'x-stony-admin': 'x'.repeat(36) });
  assert.equal(r.status, 429);
});

test('admin : le jeton seul ne suffit plus (connexion obligatoire)', async () => {
  const t = mk();
  assert.equal((await call(t, 'GET', '/v1/admin/stats', undefined, { 'x-stony-admin': ADMIN })).status, 401);
});

test('admin : une installation ne peut pas utiliser les routes admin', async () => {
  const t = mk(); const a = await install(t);
  assert.equal((await call(t, 'GET', '/v1/admin/stats', undefined, a.h)).status, 401);
});

test('admin : un compte normal est refusé, même avec le jeton', async () => {
  const t = mk(); const u = await login(t, 'ami@example.com');
  assert.equal((await call(t, 'GET', '/v1/admin/stats', undefined, { ...u, 'x-stony-admin': ADMIN })).status, 403);
  assert.equal((await call(t, 'GET', '/v1/admin/tickets', undefined, u)).status, 403);
});

test('admin : répondre à un ticket, l utilisateur voit la réponse', async () => {
  const t = mk(); const a = await install(t, 'support'); const o = { ...(await login(t, 'proprio@example.com')), 'x-stony-admin': ADMIN };
  const tk = (await call(t, 'POST', '/v1/tickets', { subject: 'Imprimante', message: 'Elle ne marche plus' }, a.h)).j.ticket_id;
  const r = await call(t, 'POST', '/v1/admin/tickets/reply', { id: tk, reply: 'Essayez la réparation « Débloquer l impression ».', status: 'resolu' }, o);
  assert.equal(r.status, 200); assert.equal(r.j.emailed, false);
  const l = await call(t, 'GET', '/v1/tickets', undefined, a.h);
  assert.equal(l.j.tickets[0].status, 'resolu'); assert.match(l.j.tickets[0].reply, /Débloquer/);
  assert.equal((await call(t, 'POST', '/v1/admin/tickets/reply', { id: 'STY-ZZZZZZ', reply: 'ok ok', status: 'resolu' }, o)).status, 404);
});

test('méthodes et routes inconnues', async () => {
  const t = mk();
  assert.equal((await call(t, 'DELETE', '/v1/health')).status, 405);
  const a = await install(t);
  assert.equal((await call(t, 'GET', '/v1/rien', undefined, a.h)).status, 404);
});

test('nettoyage : fonction scrub', () => {
  assert.equal(scrub('fichier C:\\Users\\Elie\\a.txt', 200), 'fichier <chemin>');
  assert.equal(scrub(null, 10), null);
  assert.equal(scrub('x'.repeat(50), 10).length, 10);
});

test('liste fermée : 8 événements', () => { assert.deepEqual(Object.keys(EVENTS).sort(), ['agent_task', 'answer_feedback', 'app_start', 'assistant_used', 'fix_result', 'page_view', 'repair_result', 'update_check']); });

test('adresse : même route avec ou sans « /functions/v1/api » devant (bug corrigé en 1.7.0)', async () => {
  const t = mk();
  for (const pre of ['', '/api', '/functions/v1/api']) {
    const r = await handle(new Request('http://x' + pre + '/v1/health'), t.db, t.env);
    assert.equal(r.status, 200, pre);
  }
});

test('plafonds par heure : valeur prudente par défaut, réglable, valeurs absurdes ignorées (1.25.0)', async () => {
  const { cap, handle: h } = await import('../supabase/functions/api/core.ts');
  assert.equal(cap(undefined, 2000), 2000); assert.equal(cap(NaN, 2000), 2000); assert.equal(cap(0, 2000), 2000); assert.equal(cap(-5, 300), 300); assert.equal(cap(1e12, 300), 300); assert.equal(cap(1.5, 300), 300); assert.equal(cap(20000, 2000), 20000);
  const seen = []; const db = { rateHit: async (b, w, m) => { seen.push([b, m]); return true; }, createInstall: async () => {} };
  const req = () => new Request('http://x/v1/install', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ consent: 'support' }) });
  await h(req(), db, { IP_SALT: 's' }); await h(req(), db, { IP_SALT: 's', MAX_INSTALLS_H: 9000 });
  assert.deepEqual(seen.filter((x) => x[0] === 'install:global').map((x) => x[1]), [2000, 9000]);
});
