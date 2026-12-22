// STONY AI — tests 1.8.0 : versions signées, déploiement progressif, bêta, réglages à distance, annonces, fiches.
import test from 'node:test';
import assert from 'node:assert/strict';
import { handle, cmpVer, checkManifest, verifySig } from '../supabase/functions/api/core.ts';
import { memoryDb, memoryAuth } from './memory_db.mjs';
import { newKey, signJson, buildManifest, signBytes } from '../../Outils/Publier-Version.mjs';

const ADMIN = 'jeton-admin-de-test-0123456789abcdef';
const KEY = newKey(); const OTHER = newKey();
const SHA = 'a'.repeat(64);
function mk() { return { db: memoryDb(), env: { ADMIN_TOKEN: ADMIN, IP_SALT: 'sel', OWNER_EMAIL: 'proprio@example.com', RELEASE_PUBKEY: KEY.publicB64, auth: memoryAuth() } }; }
async function call(t, method, path, body, headers = {}) {
  const r = await handle(new Request('http://x/functions/v1/api' + path, { method, headers: { 'content-type': 'application/json', 'x-forwarded-for': headers.ip || '203.0.113.7', ...headers }, body: body === undefined ? undefined : JSON.stringify(body) }), t.db, t.env);
  let j = null; try { j = await r.json(); } catch {}
  return { status: r.status, j };
}
async function owner(t) {
  await call(t, 'POST', '/v1/account/start', { email: 'proprio@example.com' });
  const v = await call(t, 'POST', '/v1/account/verify', { email: 'proprio@example.com', code: t.env.auth._st.codes.get('proprio@example.com') });
  return { authorization: 'Bearer ' + v.j.access_token, 'x-stony-admin': ADMIN };
}
function man(version, channel = 'stable', extra = {}) { return buildManifest({ version, channel, url: `https://github.com/elie595/STONY-AI/releases/download/v${version}/STONY-AI-${version}-complet.zip`, sha256: SHA, size: 11000000, notesFr: 'Nouveautés ' + version, notesEn: 'New ' + version, ...extra }); }
function pub(m, key = KEY) { const s = signJson(key.privateJwk, m); return { manifest_b64: s.b64, signature: s.signature }; }

test('versions : comparaison numérique (1.10.0 > 1.9.0)', () => {
  assert.equal(cmpVer('1.10.0', '1.9.0'), 1); assert.equal(cmpVer('1.8.0', '1.8.0'), 0); assert.equal(cmpVer('1.7.9', '1.8.0'), -1);
});

test('signature : vraie clé acceptée ; autre clé, texte modifié ou signature tronquée refusés', async () => {
  const bytes = new TextEncoder().encode('bonjour'); const sig = signBytes(KEY.privateJwk, bytes);
  assert.equal(await verifySig(KEY.publicB64, bytes, sig), true);
  assert.equal(await verifySig(OTHER.publicB64, bytes, sig), false);
  assert.equal(await verifySig(KEY.publicB64, new TextEncoder().encode('bonjouR'), sig), false);
  assert.equal(await verifySig(KEY.publicB64, bytes, sig.slice(0, 40)), false);
});

test('manifeste : adresses de téléchargement autorisées seulement, nom de fichier cohérent', () => {
  assert.ok(checkManifest(man('1.8.1')));
  assert.equal(checkManifest({ ...man('1.8.1'), url: 'http://github.com/x/STONY-AI-1.8.1-complet.zip' }), null, 'http refusé');
  assert.equal(checkManifest({ ...man('1.8.1'), url: 'https://evil.example.com/STONY-AI-1.8.1-complet.zip' }), null, 'hôte inconnu');
  assert.equal(checkManifest({ ...man('1.8.1'), url: 'https://github.com/x/STONY-AI-1.9.9-complet.zip' }), null, 'nom différent');
  assert.equal(checkManifest({ ...man('1.8.1'), sha256: 'xyz' }), null);
  assert.equal(checkManifest({ ...man('1.8.1'), script: 'rm -rf' }), null, 'champ inconnu');
});

test('publication : signée → acceptée à 0 % (personne ne la reçoit encore) ; mauvaise signature refusée ; double refusée', async () => {
  const t = mk(); const o = await owner(t);
  assert.equal((await call(t, 'POST', '/v1/admin/releases', pub(man('1.8.1'), OTHER), o)).j.error, 'signature_invalide');
  const r = await call(t, 'POST', '/v1/admin/releases', pub(man('1.8.1')), o);
  assert.equal(r.status, 201); assert.equal(r.j.rollout_pct, 0);
  assert.equal((await call(t, 'POST', '/v1/admin/releases', pub(man('1.8.1')), o)).status, 409);
  assert.equal((await call(t, 'GET', '/v1/update?version=1.8.0&channel=stable&bucket=0&edition=zip')).j.available, false);
});

test('publication : sans clé publique sur le serveur → refus clair', async () => {
  const t = mk(); const o = await owner(t); t.env.RELEASE_PUBKEY = '';
  const r = await call(t, 'POST', '/v1/admin/releases', pub(man('1.8.1')), o);
  assert.equal(r.status, 503); assert.equal(r.j.error, 'cle_publication_absente');
});

test('déploiement progressif : 10 % → seules les tranches 0 à 9 la reçoivent ; 100 % → tout le monde', async () => {
  const t = mk(); const o = await owner(t);
  await call(t, 'POST', '/v1/admin/releases', pub(man('1.8.1')), o);
  await call(t, 'POST', '/v1/admin/releases/rollout', { version: '1.8.1', rollout_pct: 10 }, o);
  const got = async (b) => (await call(t, 'GET', `/v1/update?version=1.8.0&channel=stable&bucket=${b}&edition=zip`, undefined, { ip: '198.51.100.' + b })).j;
  assert.equal((await got(9)).available, true); assert.equal((await got(10)).available, false);
  const rel = (await got(0)).release; assert.equal(rel.version, '1.8.1'); assert.ok(rel.manifest_b64 && rel.signature);
  await call(t, 'POST', '/v1/admin/releases/rollout', { version: '1.8.1', rollout_pct: 100 }, o);
  assert.equal((await got(99)).available, true);
  assert.equal((await call(t, 'GET', '/v1/update?version=1.8.1&channel=stable&bucket=5&edition=zip')).j.available, false, 'déjà à jour');
  assert.equal((await call(t, 'GET', '/v1/update?version=1.8.0&channel=stable&bucket=5&edition=store')).j.reason, 'store');
});

test('bêta : seulement pour qui a coché la case ; pause → plus personne', async () => {
  const t = mk(); const o = await owner(t);
  await call(t, 'POST', '/v1/admin/releases', pub(man('1.9.0', 'beta')), o);
  await call(t, 'POST', '/v1/admin/releases/rollout', { version: '1.9.0', rollout_pct: 100 }, o);
  assert.equal((await call(t, 'GET', '/v1/update?version=1.8.0&channel=stable&bucket=1&edition=zip')).j.available, false);
  assert.equal((await call(t, 'GET', '/v1/update?version=1.8.0&channel=beta&bucket=1&edition=zip')).j.release.version, '1.9.0');
  await call(t, 'POST', '/v1/admin/releases/rollout', { version: '1.9.0', paused: true }, o);
  assert.equal((await call(t, 'GET', '/v1/update?version=1.8.0&channel=beta&bucket=1&edition=zip')).j.available, false);
  const l = await call(t, 'GET', '/v1/admin/releases', undefined, o);
  assert.equal(l.j.releases[0].paused, true); assert.equal(l.j.releases[0].paused_reason, 'Pause manuelle'); assert.equal(l.j.signing_key, true);
});

test('demande de mise à jour : champs contrôlés, aucun identifiant demandé', async () => {
  const t = mk();
  assert.equal((await call(t, 'GET', '/v1/update?version=abc&bucket=1')).status, 400);
  assert.equal((await call(t, 'GET', '/v1/update?version=1.8.0&bucket=100')).status, 400);
});

test('réglages à distance : couper des réparations (liste contrôlée), lus par tous les PC', async () => {
  const t = mk(); const o = await owner(t);
  assert.equal((await call(t, 'POST', '/v1/admin/config', { key: 'repairs_off', value: ['dns_flush', 'C:\\\\x'] }, o)).status, 400);
  assert.equal((await call(t, 'POST', '/v1/admin/config', { key: 'scripts', value: [] }, o)).status, 400, 'clé inconnue');
  assert.equal((await call(t, 'POST', '/v1/admin/config', { key: 'repairs_off', value: ['dns_flush', 'dns_flush'] }, o)).status, 200);
  const c = await call(t, 'GET', '/v1/config?version=1.8.0&lang=fr');
  assert.deepEqual(c.j.repairs_off, ['dns_flush']); assert.deepEqual(c.j.fixes_off, []);
});

test('annonces : sans lien, filtrées par langue et version, retirables', async () => {
  const t = mk(); const o = await owner(t);
  assert.equal((await call(t, 'POST', '/v1/admin/announcements', { title: 'Promo', body: 'Allez sur https://evil.example' }, o)).j.error, 'pas_de_lien');
  const a = await call(t, 'POST', '/v1/admin/announcements', { title: 'Maintenance', body: 'Le serveur sera en pause dimanche matin.', lang: 'fr', max_version: '1.8.0' }, o);
  assert.equal(a.status, 201);
  assert.equal((await call(t, 'GET', '/v1/config?version=1.8.0&lang=fr')).j.announcements.length, 1);
  assert.equal((await call(t, 'GET', '/v1/config?version=1.8.0&lang=en')).j.announcements.length, 0, 'autre langue');
  assert.equal((await call(t, 'GET', '/v1/config?version=1.8.1&lang=fr')).j.announcements.length, 0, 'version trop récente');
  await call(t, 'POST', '/v1/admin/announcements/off', { id: a.j.id }, o);
  assert.equal((await call(t, 'GET', '/v1/config?version=1.8.0&lang=fr')).j.announcements.length, 0);
});

test('fiches d aide : pack signé, numéro toujours croissant, servi avec sa signature', async () => {
  const t = mk(); const o = await owner(t);
  const pk = (n, key = KEY) => { const s = signJson(key.privateJwk, { version: n, fiches: [{ id: 'wifi-x', cat: 'reseau', fr: { t: 'Wi-Fi', k: ['wifi coupe'], s: ['Redémarrez la box.'] }, en: { t: 'Wi-Fi', k: ['wifi drops'], s: ['Restart the router.'] }, tools: [] }] }); return { pack_b64: s.b64, signature: s.signature }; };
  assert.equal((await call(t, 'POST', '/v1/admin/kb', pk(1, OTHER), o)).j.error, 'signature_invalide');
  assert.equal((await call(t, 'POST', '/v1/admin/kb', pk(2), o)).status, 201);
  assert.equal((await call(t, 'POST', '/v1/admin/kb', pk(2), o)).status, 409);
  const k = await call(t, 'GET', '/v1/kb');
  assert.equal(k.j.version, 2); assert.ok(await verifySig(KEY.publicB64, Buffer.from(k.j.pack_b64, 'base64'), k.j.signature));
  assert.equal((await call(t, 'GET', '/v1/config?version=1.8.0&lang=fr')).j.kb_version, 2);
});

test('avis sur les réponses : nouvel événement « answer_feedback » accepté, champ inconnu refusé', async () => {
  const t = mk();
  const i = await call(t, 'POST', '/v1/install', { consent: 'stats', version: '1.8.0' });
  const h = { 'x-stony-install': i.j.install_id + ':' + i.j.install_key };
  const r = await call(t, 'POST', '/v1/events', { events: [{ name: 'answer_feedback', props: { useful: true, mode: 'local' } }, { name: 'answer_feedback', props: { useful: true, question: 'mon mot de passe' } }] }, h);
  assert.equal(r.j.accepted, 1); assert.equal(r.j.rejected, 1);
});

test('versions et réglages : réservés à l administrateur (pas au support)', async () => {
  const t = mk(); const o = await owner(t);
  await call(t, 'POST', '/v1/account/start', { email: 'aide@example.com' }, { ip: '198.51.100.70' });
  const v = await call(t, 'POST', '/v1/account/verify', { email: 'aide@example.com', code: t.env.auth._st.codes.get('aide@example.com') }, { ip: '198.51.100.70' });
  await call(t, 'POST', '/v1/admin/staff', { email: 'aide@example.com', role: 'support' }, o);
  const s = { authorization: 'Bearer ' + v.j.access_token, 'x-stony-admin': ADMIN };
  for (const [m, p, b] of [['GET', '/v1/admin/releases'], ['POST', '/v1/admin/releases', pub(man('2.0.0'))], ['POST', '/v1/admin/config', { key: 'repairs_off', value: [] }], ['POST', '/v1/admin/announcements', { title: 'abc', body: 'abcdef' }], ['GET', '/v1/admin/kb']]) assert.equal((await call(t, m, p, b, s)).status, 403, p);
});
