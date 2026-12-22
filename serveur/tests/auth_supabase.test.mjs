// STONY AI — vérifie que la connexion appelle Supabase Auth aux bonnes adresses.
import test from 'node:test';
import assert from 'node:assert/strict';
import { supabaseAuth } from '../supabase/functions/api/auth_supabase.ts';

function stub(status, reply) {
  const calls = [];
  globalThis.fetch = async (url, init = {}) => { calls.push({ url, init }); return new Response(reply === undefined ? '' : JSON.stringify(reply), { status }); };
  return calls;
}
const U = { id: '66666666-2222-4333-8444-555555555555', email: 'a@example.com' };

test('envoi du code : /auth/v1/otp avec la clé publique', async () => {
  const calls = stub(200, {});
  const a = supabaseAuth('https://abc.supabase.co/', 'cle-publique', 'cle-service');
  assert.equal(await a.sendCode('a@example.com'), true);
  assert.equal(calls[0].url, 'https://abc.supabase.co/auth/v1/otp');
  assert.equal(calls[0].init.headers.apikey, 'cle-publique');
  assert.deepEqual(JSON.parse(calls[0].init.body), { email: 'a@example.com', create_user: true });
});

test('vérification : session complète ou rien', async () => {
  let calls = stub(200, { access_token: 'at', refresh_token: 'rt', expires_in: 3600, user: U });
  const a = supabaseAuth('https://abc.supabase.co', 'p', 's');
  const se = await a.verifyCode('a@example.com', '123456');
  assert.equal(se.user.id, U.id); assert.deepEqual(JSON.parse(calls[0].init.body), { type: 'email', email: 'a@example.com', token: '123456' });
  stub(403, { error: 'expired' }); assert.equal(await a.verifyCode('a@example.com', '000000'), null);
  stub(200, { access_token: 'at' }); assert.equal(await a.verifyCode('a@example.com', '123456'), null, 'réponse incomplète refusée');
});

test('utilisateur courant et suppression (clé serveur seulement pour la suppression)', async () => {
  let calls = stub(200, U);
  const a = supabaseAuth('https://abc.supabase.co', 'p', 's');
  assert.deepEqual(await a.getUser('jeton'), U);
  assert.equal(calls[0].init.headers.authorization, 'Bearer jeton');
  calls = stub(200, {});
  await a.deleteUser(U.id);
  assert.equal(calls[0].url, 'https://abc.supabase.co/auth/v1/admin/users/' + U.id); assert.equal(calls[0].init.method, 'DELETE'); assert.equal(calls[0].init.headers.apikey, 's');
  calls = stub(200, {}); await a.deleteUser('../../x'); assert.equal(calls.length, 0);
});
