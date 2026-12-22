// STONY AI — vérifie que l'adaptateur Supabase appelle les bonnes adresses, avec la clé serveur et sans injection.
import test from 'node:test';
import assert from 'node:assert/strict';
import { supabaseDb } from '../supabase/functions/api/db_supabase.ts';

function stub(reply) {
  const calls = [];
  globalThis.fetch = async (url, init) => { calls.push({ url, init }); return new Response(reply === undefined ? '' : JSON.stringify(reply), { status: 200 }); };
  return calls;
}
const ID = '11111111-2222-4333-8444-555555555555';

test('clé serveur obligatoire', () => { assert.throws(() => supabaseDb('', 'k')); });

test('lecture d une installation : bonne adresse et en-têtes', async () => {
  const calls = stub([{ id: ID, key_hash: 'a'.repeat(64), consent: 'stats' }]);
  const db = supabaseDb('https://abc.supabase.co/', 'cle-service');
  const r = await db.getInstall(ID);
  assert.equal(r.consent, 'stats');
  assert.equal(calls[0].url, `https://abc.supabase.co/rest/v1/installs?id=eq.${ID}&select=id,key_hash,consent&limit=1`);
  assert.equal(calls[0].init.headers.apikey, 'cle-service'); assert.equal(calls[0].init.headers.authorization, 'Bearer cle-service');
});

test('identifiant malformé : aucune requête (pas d injection dans l adresse)', async () => {
  const calls = stub([]);
  const db = supabaseDb('https://abc.supabase.co', 'k');
  assert.equal(await db.getInstall('x&select=*'), null);
  assert.deepEqual(await db.listTickets('1 or 1=1'), []);
  assert.equal(await db.adminReply('STY-1;drop', 'r', 'resolu'), false);
  assert.equal(calls.length, 0);
});

test('limite d essais et oubli passent par les fonctions SQL', async () => {
  let calls = stub(true);
  const db = supabaseDb('https://abc.supabase.co', 'k');
  assert.equal(await db.rateHit('b', 60, 5), true);
  assert.match(calls[0].url, /\/rest\/v1\/rpc\/stony_rate_hit$/);
  assert.deepEqual(JSON.parse(calls[0].init.body), { p_bucket: 'b', p_window_s: 60, p_max: 5 });
  calls = stub({ events: 2, crashes: 0, tickets: 1 });
  assert.deepEqual(await db.forget(ID), { events: 2, crashes: 0, tickets: 1 });
  assert.match(calls[0].url, /rpc\/stony_forget$/);
});

test('erreur de la base remontée', async () => {
  globalThis.fetch = async () => new Response('non', { status: 500 });
  const db = supabaseDb('https://abc.supabase.co', 'k');
  await assert.rejects(db.insertEvents([]), /base 500/);
});

// --- Comptes (1.7.0) ---
const UID = '66666666-2222-4333-8444-555555555555';

test('comptes : adresses PostgREST et aucune injection', async () => {
  let calls = stub([]);
  const db = supabaseDb('https://abc.supabase.co', 'k');
  assert.equal(await db.getAccount('x;drop'), null);
  assert.equal(await db.accountByEmail('a@b.com&role=eq.admin'), null);
  assert.equal(await db.linkOf('pas-un-uuid'), null);
  assert.equal(await db.unlinkInstall(ID, 'x'), false);
  assert.deepEqual(await db.accountPcs('1 or 1=1'), []);
  assert.equal(calls.length, 0);
  calls = stub([{ user_id: UID, email: 'a+b@example.com', role: 'user', disabled: false }]);
  const a = await db.accountByEmail('a+b@example.com');
  assert.equal(a.user_id, UID);
  assert.equal(calls[0].url, 'https://abc.supabase.co/rest/v1/accounts?email=eq.a%2Bb%40example.com&select=user_id,email,role,disabled,created_at,last_login&limit=1');
});

test('comptes : setAccount ne laisse passer que role, disabled, last_login', async () => {
  const calls = stub(undefined);
  const db = supabaseDb('https://abc.supabase.co', 'k');
  await db.setAccount(UID, { role: 'support', email: 'pirate@example.com', user_id: 'x' });
  assert.deepEqual(JSON.parse(calls[0].init.body), { role: 'support' });
});

test('comptes : liste admin avec compteurs, PC raccourcis', async () => {
  let calls = stub([{ user_id: UID, email: 'a@example.com', role: 'user', disabled: false, account_installs: [{ count: 2 }], tickets: [{ count: 1 }] }]);
  const db = supabaseDb('https://abc.supabase.co', 'k');
  const u = await db.adminUsers('a@ex', 0);
  assert.equal(u[0].pcs, 2); assert.equal(u[0].tickets, 1);
  assert.match(calls[0].url, /email=ilike\.\*a%40ex\*&/);
  calls = stub([{ id: ID, version: '1.7.0', account_installs: { user_id: UID } }]);
  const p = await db.adminPcs(0);
  assert.equal(p[0].id, '11111111'); assert.equal(p[0].linked, true);
});

test('versions (1.8.0) : setRelease ne touche que %, pause et raison ; numéro contrôlé', async () => {
  let calls = stub([{ version: '1.8.1' }]);
  const db = supabaseDb('https://abc.supabase.co', 'k');
  assert.equal(await db.setRelease('1.8.1', { rollout_pct: 10, manifest_b64: 'pirate', signature: 'x' }), true);
  const b = JSON.parse(calls[0].init.body); assert.equal(b.rollout_pct, 10); assert.equal(b.manifest_b64, undefined); assert.equal(b.signature, undefined);
  calls = stub([]); assert.equal(await db.setRelease('1.8.1&paused=eq.true', { paused: true }), false); assert.equal(calls.length, 0);
});
