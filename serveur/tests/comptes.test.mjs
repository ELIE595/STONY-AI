// STONY AI — tests des comptes (1.7.0) : connexion par code, PC liés, droits, rôles, suppression.
import test from 'node:test';
import assert from 'node:assert/strict';
import { handle, normEmail } from '../supabase/functions/api/core.ts';
import { memoryDb, memoryAuth } from './memory_db.mjs';

const ADMIN = 'jeton-admin-de-test-0123456789abcdef';
function mk() { const mails = []; return { mails, db: memoryDb(), env: { ADMIN_TOKEN: ADMIN, IP_SALT: 'sel', OWNER_EMAIL: 'Proprio@Example.com', auth: memoryAuth(), mail: { async send(to, subject, text) { mails.push({ to, subject, text }); return true; } } } }; }
async function call(t, method, path, body, headers = {}) {
  const r = await handle(new Request('http://x/functions/v1/api' + path, { method, headers: { 'content-type': 'application/json', 'x-forwarded-for': headers.ip || '203.0.113.7', ...headers }, body: body === undefined ? undefined : JSON.stringify(body) }), t.db, t.env);
  let j = null; try { j = await r.json(); } catch {}
  return { status: r.status, j, h: r.headers };
}
async function login(t, email, ip) {
  assert.equal((await call(t, 'POST', '/v1/account/start', { email }, { ip })).status, 200);
  const r = await call(t, 'POST', '/v1/account/verify', { email, code: t.env.auth._st.codes.get(email.toLowerCase()) }, { ip });
  assert.equal(r.status, 200);
  return { h: { authorization: 'Bearer ' + r.j.access_token }, j: r.j };
}
async function install(t, ip) {
  const r = await call(t, 'POST', '/v1/install', { consent: 'support', version: '1.7.0' }, { ip });
  return { id: r.j.install_id, h: { 'x-stony-install': r.j.install_id + ':' + r.j.install_key } };
}

test('e-mail : normalisation et refus', () => {
  assert.equal(normEmail('  Elie@Exemple.COM '), 'elie@exemple.com');
  for (const bad of ['', 'a', 'a@b', 'a b@c.com', 'a@b..com', 'x'.repeat(250) + '@a.com', '<a>@b.com', 42]) assert.equal(normEmail(bad), null, String(bad));
});

test('connexion : code envoyé, bon code → session, compte créé en « user »', async () => {
  const t = mk(); const u = await login(t, 'Ami@Example.com');
  assert.equal(u.j.account.email, 'ami@example.com'); assert.equal(u.j.account.role, 'user');
  assert.ok(u.j.refresh_token); assert.equal(t.db._s.accounts.size, 1);
  const me = await call(t, 'GET', '/v1/account/me', undefined, u.h);
  assert.equal(me.status, 200); assert.deepEqual(me.j.pcs, []);
});

test('connexion : mauvais code refusé, 10 essais par heure puis blocage (même avec le bon code)', async () => {
  const t = mk(); await call(t, 'POST', '/v1/account/start', { email: 'a@example.com' });
  const good = t.env.auth._st.codes.get('a@example.com');
  let r;
  for (let i = 0; i < 10; i++) { r = await call(t, 'POST', '/v1/account/verify', { email: 'a@example.com', code: '000000' }); assert.equal(r.status, 401); }
  r = await call(t, 'POST', '/v1/account/verify', { email: 'a@example.com', code: good });
  assert.equal(r.status, 429);
});

test('connexion : 5 demandes de code par heure et par adresse, 10 par adresse IP', async () => {
  const t = mk(); let r;
  for (let i = 0; i < 6; i++) r = await call(t, 'POST', '/v1/account/start', { email: 'b@example.com' }, { ip: '198.51.100.' + i });
  assert.equal(r.status, 429);
  const t2 = mk();
  for (let i = 0; i < 11; i++) r = await call(t2, 'POST', '/v1/account/start', { email: `c${i}@example.com` });
  assert.equal(r.status, 429);
});

test('connexion : champs invalides et service non configuré', async () => {
  const t = mk();
  assert.equal((await call(t, 'POST', '/v1/account/start', { email: 'pas-un-email' })).status, 400);
  assert.equal((await call(t, 'POST', '/v1/account/verify', { email: 'a@example.com', code: 'abc' })).status, 400);
  t.env.auth = null;
  assert.equal((await call(t, 'POST', '/v1/account/start', { email: 'a@example.com' })).status, 503);
  assert.equal((await call(t, 'GET', '/v1/account/me')).status, 503);
});

test('session : sans jeton ou faux jeton → 401 ; renouvellement ; déconnexion', async () => {
  const t = mk(); const u = await login(t, 'd@example.com');
  assert.equal((await call(t, 'GET', '/v1/account/me')).status, 401);
  assert.equal((await call(t, 'GET', '/v1/account/me', undefined, { authorization: 'Bearer faux-jeton-tres-long-1234567' })).status, 401);
  const r = await call(t, 'POST', '/v1/account/refresh', { refresh_token: u.j.refresh_token });
  assert.equal(r.status, 200); assert.notEqual(r.j.access_token, u.j.access_token);
  assert.equal((await call(t, 'POST', '/v1/account/refresh', { refresh_token: u.j.refresh_token })).status, 401, 'un jeton de renouvellement ne sert qu une fois');
  const h2 = { authorization: 'Bearer ' + r.j.access_token };
  assert.equal((await call(t, 'POST', '/v1/account/logout', {}, h2)).status, 200);
  assert.equal((await call(t, 'GET', '/v1/account/me', undefined, h2)).status, 401);
});

test('PC : lier (avec la clé du PC), renommer, lister, délier ; jamais le PC d un autre', async () => {
  const t = mk(); const u = await login(t, 'e@example.com'); const v = await login(t, 'f@example.com', '198.51.100.9');
  const pc = await install(t);
  assert.equal((await call(t, 'POST', '/v1/account/link', { pc_name: 'Bureau' }, u.h)).status, 401, 'il faut la clé du PC');
  let r = await call(t, 'POST', '/v1/account/link', { pc_name: 'Bureau' }, { ...u.h, ...pc.h });
  assert.equal(r.status, 200);
  r = await call(t, 'GET', '/v1/account/me', undefined, u.h);
  assert.equal(r.j.pcs.length, 1); assert.equal(r.j.pcs[0].pc_name, 'Bureau'); assert.equal(r.j.pcs[0].version, '1.7.0');
  assert.equal((await call(t, 'POST', '/v1/account/rename', { install_id: pc.id, pc_name: 'Salon' }, v.h)).j.ok, false, 'un autre compte ne renomme pas');
  assert.equal((await call(t, 'POST', '/v1/account/unlink', { install_id: pc.id }, v.h)).j.ok, false, 'un autre compte ne délie pas');
  assert.equal((await call(t, 'POST', '/v1/account/rename', { install_id: pc.id, pc_name: 'Salon' }, u.h)).j.ok, true);
  assert.equal((await call(t, 'POST', '/v1/account/rename', { install_id: pc.id, pc_name: 'x'.repeat(41) }, u.h)).status, 400);
  assert.equal((await call(t, 'POST', '/v1/account/unlink', { install_id: pc.id }, u.h)).j.ok, true);
  assert.equal((await call(t, 'GET', '/v1/account/me', undefined, u.h)).j.pcs.length, 0);
});

test('PC : 10 au maximum par compte', async () => {
  const t = mk(); const u = await login(t, 'g@example.com');
  for (let i = 0; i < 10; i++) { const pc = await install(t, '192.0.2.' + i); assert.equal((await call(t, 'POST', '/v1/account/link', {}, { ...u.h, ...pc.h, ip: '192.0.2.' + i })).status, 200); }
  const pc = await install(t, '192.0.2.50');
  const r = await call(t, 'POST', '/v1/account/link', {}, { ...u.h, ...pc.h, ip: '192.0.2.50' });
  assert.equal(r.status, 409);
});

test('messages : ceux d un PC lié vont au compte ; export complet ; jamais ceux des autres', async () => {
  const t = mk(); const u = await login(t, 'h@example.com'); const v = await login(t, 'i@example.com', '198.51.100.9');
  const pc = await install(t);
  const before = (await call(t, 'POST', '/v1/tickets', { subject: 'Avant', message: 'Envoyé avant le lien' }, pc.h)).j.ticket_id;
  await call(t, 'POST', '/v1/account/link', {}, { ...u.h, ...pc.h });
  const after = (await call(t, 'POST', '/v1/tickets', { subject: 'Après', message: 'Envoyé après le lien' }, pc.h)).j.ticket_id;
  const l = await call(t, 'GET', '/v1/account/tickets', undefined, u.h);
  assert.deepEqual(l.j.tickets.map((x) => x.id).sort(), [before, after].sort());
  assert.equal((await call(t, 'GET', '/v1/account/tickets', undefined, v.h)).j.tickets.length, 0);
  const ex = await call(t, 'GET', '/v1/account/export', undefined, u.h);
  assert.equal(ex.status, 200); assert.equal(ex.j.account.email, 'h@example.com'); assert.equal(ex.j.tickets.length, 2); assert.ok(ex.j.tickets[0].message); assert.equal(ex.j.pcs.length, 1);
});

test('suppression du compte : confirmation obligatoire, tout est effacé, le compte de connexion aussi', async () => {
  const t = mk(); const u = await login(t, 'j@example.com'); const pc = await install(t);
  await call(t, 'POST', '/v1/account/link', {}, { ...u.h, ...pc.h });
  await call(t, 'POST', '/v1/tickets', { subject: 'Un souci', message: 'Mon message' }, pc.h);
  assert.equal((await call(t, 'POST', '/v1/account/delete', {}, u.h)).status, 400);
  const uid = [...t.db._s.accounts.values()][0].user_id;
  const r = await call(t, 'POST', '/v1/account/delete', { confirm: 'SUPPRIMER' }, u.h);
  assert.equal(r.status, 200); assert.deepEqual(r.j.deleted, { pcs: 1, tickets: 1 });
  assert.equal(t.db._s.accounts.size, 0); assert.equal(t.db._s.links.size, 0); assert.equal(t.db._s.tickets.size, 0);
  assert.deepEqual(t.env.auth._st.deleted, [uid]);
  assert.equal((await call(t, 'GET', '/v1/account/me', undefined, u.h)).status, 401);
});

test('rôles : un compte ne peut pas se donner un rôle ; « admin » seulement pour STONY_OWNER_EMAIL', async () => {
  const t = mk(); const u = await login(t, 'k@example.com');
  const uid = [...t.db._s.accounts.values()][0].user_id;
  t.db._s.accounts.get(uid).role = 'admin';   // même écrit dans la base, « admin » n'est pas reconnu
  assert.equal((await call(t, 'GET', '/v1/staff/me', undefined, u.h)).j.role, 'user');
  const o = await login(t, 'proprio@example.com', '198.51.100.20');
  assert.equal(o.j.account.role, 'admin');
  assert.equal((await call(t, 'GET', '/v1/staff/me', undefined, o.h)).j.admin_token_required, true);
});

test('support : répond aux messages sans jeton admin, mais ne voit ni chiffres, ni utilisateurs, ni journal', async () => {
  const t = mk(); const o = await login(t, 'proprio@example.com'); const oa = { ...o.h, 'x-stony-admin': ADMIN };
  const s = await login(t, 'aide@example.com', '198.51.100.30');
  assert.equal((await call(t, 'POST', '/v1/admin/staff', { email: 'aide@example.com', role: 'support' }, oa)).status, 200);
  assert.equal((await call(t, 'POST', '/v1/admin/staff', { email: 'inconnu@example.com', role: 'support' }, oa)).status, 404);
  assert.equal((await call(t, 'POST', '/v1/admin/staff', { email: 'proprio@example.com', role: 'user' }, oa)).status, 400);
  assert.equal((await call(t, 'POST', '/v1/admin/staff', { email: 'aide@example.com', role: 'admin' }, oa)).status, 400, 'admin impossible à donner');
  const pc = await install(t);
  const tk = (await call(t, 'POST', '/v1/tickets', { subject: 'Écran noir', message: 'Au démarrage', contact_email: 'client@example.com' }, pc.h)).j.ticket_id;
  assert.equal((await call(t, 'GET', '/v1/admin/tickets', undefined, s.h)).status, 200);
  const r = await call(t, 'POST', '/v1/admin/tickets/reply', { id: tk, reply: 'Essayez le mode sans échec.', status: 'resolu', send_email: true }, s.h);
  assert.equal(r.status, 200); assert.equal(r.j.emailed, true); assert.equal(t.mails[0].to, 'client@example.com');
  for (const p of ['/v1/admin/stats', '/v1/admin/users', '/v1/admin/pcs', '/v1/admin/audit', '/v1/admin/staff']) assert.equal((await call(t, 'GET', p, undefined, { ...s.h, 'x-stony-admin': ADMIN })).status, 403, p);
  const au = await call(t, 'GET', '/v1/admin/audit', undefined, oa);
  assert.ok(au.j.audit.some((x) => x.action === 'ticket_repondu' && x.actor === 'aide@example.com'));
  assert.equal((await call(t, 'POST', '/v1/admin/staff', { email: 'aide@example.com', role: 'user' }, oa)).status, 200);
  assert.equal((await call(t, 'GET', '/v1/admin/tickets', undefined, s.h)).status, 403, 'rôle retiré : accès retiré');
});

test('admin : utilisateurs, PC, désactivation (jamais soi-même) ; un compte désactivé ne passe plus', async () => {
  const t = mk(); const o = await login(t, 'proprio@example.com'); const oa = { ...o.h, 'x-stony-admin': ADMIN };
  const u = await login(t, 'l@example.com', '198.51.100.40'); const pc = await install(t);
  await call(t, 'POST', '/v1/account/link', {}, { ...u.h, ...pc.h });
  const us = await call(t, 'GET', '/v1/admin/users?q=l@ex', undefined, oa);
  assert.equal(us.j.users.length, 1); assert.equal(us.j.users[0].pcs, 1);
  const pcs = await call(t, 'GET', '/v1/admin/pcs', undefined, oa);
  assert.equal(pcs.j.pcs[0].id.length, 8, 'identifiant raccourci'); assert.equal(pcs.j.pcs[0].linked, true);
  const oid = [...t.db._s.accounts.values()].find((a) => a.email === 'proprio@example.com').user_id;
  assert.equal((await call(t, 'POST', '/v1/admin/users/disable', { user_id: oid, disabled: true }, oa)).status, 400);
  const lid = us.j.users[0].user_id;
  assert.equal((await call(t, 'POST', '/v1/admin/users/disable', { user_id: lid, disabled: true }, oa)).status, 200);
  assert.equal((await call(t, 'GET', '/v1/account/me', undefined, u.h)).status, 403);
  assert.equal((await call(t, 'POST', '/v1/account/start', { email: 'l@example.com' }, { ip: '198.51.100.41' })).status, 200, 'même réponse');
  assert.equal(t.env.auth._st.sent.filter((e) => e === 'l@example.com').length, 1, 'aucun nouveau code envoyé');
});

test('CORS sur les routes compte et admin et sur /v1/health (page d état), pas ailleurs', async () => {
  const t = mk();
  const r = await call(t, 'OPTIONS', '/v1/account/start');
  assert.equal(r.status, 204); assert.match(r.h.get('access-control-allow-headers'), /authorization/);
  assert.equal((await call(t, 'GET', '/v1/health')).h.get('access-control-allow-origin'), '*');
  assert.equal((await call(t, 'GET', '/v1/update?version=1.9.0&bucket=1')).h.get('access-control-allow-origin'), null);
});
