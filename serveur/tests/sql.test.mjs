// STONY AI — tests de la base de données avec un vrai Postgres en mémoire (PGlite).
// Lancer : node serveur/tests/sql.test.mjs   (PGlite installé avec : npm i @electric-sql/pglite)
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import assert from 'node:assert/strict';
import test from 'node:test';

const here = dirname(fileURLToPath(import.meta.url));
const sql = readFileSync(join(here, '..', 'supabase', 'migrations', '20261206000000_stony_init.sql'), 'utf8') + '\n' + readFileSync(join(here, '..', 'supabase', 'migrations', '20261207000000_stony_comptes.sql'), 'utf8') + '\n' + readFileSync(join(here, '..', 'supabase', 'migrations', '20261208000000_stony_versions.sql'), 'utf8');
const db = new PGlite();
// Rôles comme chez Supabase : anon et authenticated (public), service_role (serveur, ignore la RLS).
await db.exec(`create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
  grant usage on schema public to anon, authenticated, service_role;
  alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public grant all on functions to anon, authenticated, service_role;`);
await db.exec(sql);
const tables = ['installs', 'events', 'crashes', 'tickets', 'rate_limits', 'admin_audit', 'accounts', 'account_installs', 'releases', 'remote_config', 'announcements', 'kb_packs'];
const id = '11111111-2222-4333-8444-555555555555';
const h = 'a'.repeat(64);

test('la migration se rejoue sans erreur', async () => { await db.exec(sql); });

test('RLS activée sur toutes les tables', async () => {
  const r = await db.query(`select relname, relrowsecurity from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r'`);
  for (const t of tables) { const row = r.rows.find(x => x.relname === t); assert.ok(row, t + ' existe'); assert.equal(row.relrowsecurity, true, t + ' RLS'); }
  assert.equal(r.rows.length, tables.length, 'aucune table en plus');
});

test('le serveur (service_role) écrit et lit', async () => {
  await db.exec(`set role service_role`);
  await db.query(`insert into public.installs (id, key_hash, consent, version, lang, country, edition) values ($1, $2, 'stats', '1.6.0', 'fr', 'KE', 'zip')`, [id, h]);
  await db.query(`insert into public.events (install_id, name, at, props) values ($1, 'page_view', now(), '{"page":"fix"}')`, [id]);
  await db.query(`insert into public.crashes (install_id, version, kind, place, message) values ($1, '1.6.0', 'oops', 'BkRun', 'Accès refusé')`, [id]);
  await db.query(`insert into public.tickets (id, install_id, subject, message) values ('STY-ABC123', $1, 'Wi-Fi coupé', 'Le Wi-Fi se coupe le soir')`, [id]);
  const r = await db.query(`select count(*)::int as n from public.events`);
  assert.equal(r.rows[0].n, 1);
  await db.exec(`reset role`);
});

for (const role of ['anon', 'authenticated']) {
  test(`le public (${role}) ne lit rien`, async () => {
    await db.exec(`set role ${role}`);
    for (const t of tables) { await assert.rejects(db.query(`select * from public.${t}`), /permission denied/, t); }
    await db.exec(`reset role`);
  });
  test(`le public (${role}) n'écrit rien`, async () => {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query(`insert into public.installs (id, key_hash, consent) values ('99999999-2222-4333-8444-555555555555', $1, 'stats')`, [h]), /permission denied/);
    await assert.rejects(db.query(`delete from public.tickets`), /permission denied/);
    await db.exec(`reset role`);
  });
  test(`le public (${role}) ne peut appeler aucune fonction STONY`, async () => {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query(`select public.stony_stats()`), /permission denied/);
    await assert.rejects(db.query(`select public.stony_forget($1)`, [id]), /permission denied/);
    await assert.rejects(db.query(`select public.stony_rate_hit('x', 60, 5)`), /permission denied/);
    await assert.rejects(db.query(`select public.stony_purge()`), /permission denied/);
    await assert.rejects(db.query(`select public.stony_delete_account($1)`, [id]), /permission denied/);
    await assert.rejects(db.query(`select public.stony_link($1, $1, 'PC')`, [id]), /permission denied/);
    await assert.rejects(db.query(`select public.stony_rollout_guard()`), /permission denied/);
    await db.exec(`reset role`);
  });
}

test('contrôles des valeurs : pays, ticket, e-mail, consentement', async () => {
  await assert.rejects(db.query(`insert into public.installs (id, key_hash, consent, country) values ('22222222-2222-4333-8444-555555555555', $1, 'stats', 'Kenya')`, [h]));
  await assert.rejects(db.query(`insert into public.installs (id, key_hash, consent) values ('22222222-2222-4333-8444-555555555555', $1, 'tout')`, [h]));
  await assert.rejects(db.query(`insert into public.tickets (id, install_id, subject, message) values ('BAD', $1, 'abc', 'abc')`, [id]));
  await assert.rejects(db.query(`insert into public.tickets (id, install_id, subject, message, contact_email) values ('STY-ZZZ999', $1, 'abc', 'abc', 'pas-un-mail')`, [id]));
});

test('limite d essais : 3 acceptées puis refus', async () => {
  await db.exec(`set role service_role`);
  const r = [];
  for (let i = 0; i < 5; i++) r.push((await db.query(`select public.stony_rate_hit('test-b', 3600, 3) as ok`)).rows[0].ok);
  assert.deepEqual(r, [true, true, true, false, false]);
  await db.exec(`reset role`);
});

test('statistiques : chiffres sans donnée personnelle', async () => {
  await db.exec(`set role service_role`);
  const s = (await db.query(`select public.stony_stats() as s`)).rows[0].s;
  assert.equal(s.installs_total, 1); assert.equal(s.par_pays.KE, 1); assert.equal(s.pages_30j.fix, 1); assert.equal(s.tickets_ouverts, 1);
  assert.ok(!JSON.stringify(s).includes(id), 'aucun identifiant');
  await db.exec(`reset role`);
});

test('oubli : tout ce qui appartient à l installation disparaît', async () => {
  await db.exec(`set role service_role`);
  const r = (await db.query(`select public.stony_forget($1) as r`, [id])).rows[0].r;
  assert.deepEqual(r, { events: 1, crashes: 1, tickets: 1 });
  for (const t of ['installs', 'events', 'crashes', 'tickets']) { const n = (await db.query(`select count(*)::int as n from public.${t}`)).rows[0].n; assert.equal(n, 0, t); }
  await db.exec(`reset role`);
});

test('purge : anciennes données effacées', async () => {
  await db.exec(`set role service_role`);
  await db.query(`insert into public.installs (id, key_hash, consent, last_seen) values ($1, $2, 'stats', now() - interval '14 months')`, [id, h]);
  await db.query(`insert into public.events (install_id, name, at) values ($1, 'app_start', now() - interval '14 months')`, [id]);
  const r = (await db.query(`select public.stony_purge() as r`)).rows[0].r;
  assert.equal(r.events, 1); assert.equal(r.installs, 1);
  await db.exec(`reset role`);
});

test('comptes : lier un PC, ses messages suivent ; supprimer le compte efface liens et messages, pas le PC', async () => {
  await db.exec(`set role service_role`);
  const pc = '33333333-2222-4333-8444-555555555555'; const u = '44444444-2222-4333-8444-555555555555';
  await db.query(`insert into public.installs (id, key_hash, consent) values ($1, $2, 'support')`, [pc, h]);
  await db.query(`insert into public.tickets (id, install_id, subject, message) values ('STY-CPT001', $1, 'Avant', 'Avant le lien')`, [pc]);
  await db.query(`insert into public.accounts (user_id, email) values ($1, 'elie@example.com')`, [u]);
  await db.query(`select public.stony_link($1, $2, 'Bureau')`, [pc, u]);
  await db.query(`select public.stony_link($1, $2, 'Salon')`, [pc, u]);
  assert.equal((await db.query(`select pc_name from public.account_installs where install_id = $1`, [pc])).rows[0].pc_name, 'Salon');
  assert.equal((await db.query(`select user_id from public.tickets where id = 'STY-CPT001'`)).rows[0].user_id, u);
  const s = (await db.query(`select public.stony_stats() as s`)).rows[0].s;
  assert.equal(s.comptes_total, 1); assert.equal(s.pc_lies, 1); assert.ok(!JSON.stringify(s).includes('elie@'), 'aucune adresse');
  const r = (await db.query(`select public.stony_delete_account($1) as r`, [u])).rows[0].r;
  assert.deepEqual(r, { pcs: 1, tickets: 1 });
  for (const t of ['accounts', 'account_installs', 'tickets']) assert.equal((await db.query(`select count(*)::int as n from public.${t}`)).rows[0].n, 0, t);
  assert.equal((await db.query(`select count(*)::int as n from public.installs where id = $1`, [pc])).rows[0].n, 1, 'le PC reste (ses statistiques dépendent de son propre choix)');
  await db.exec(`reset role`);
});

test('comptes : contrôles (adresse en minuscules, rôle connu, nom de PC)', async () => {
  await db.exec(`set role service_role`);
  await assert.rejects(db.query(`insert into public.accounts (user_id, email) values ('55555555-2222-4333-8444-555555555555', 'Elie@Example.com')`));
  await assert.rejects(db.query(`insert into public.accounts (user_id, email, role) values ('55555555-2222-4333-8444-555555555555', 'x@example.com', 'roi')`));
  await assert.rejects(db.query(`insert into public.account_installs (install_id, user_id, pc_name) values ('33333333-2222-4333-8444-555555555555', '55555555-2222-4333-8444-555555555555', '')`));
  await db.exec(`reset role`);
});

test('garde du déploiement : une version qui fait planter beaucoup plus que la stable est mise en pause toute seule', async () => {
  await db.exec(`set role service_role`);
  const mkId = (n) => `77777777-2222-4333-8444-${String(n).padStart(12, '0')}`;
  await db.query(`insert into public.releases (version, channel, manifest_b64, signature, rollout_pct) values ('1.8.0', 'stable', 'eA==', $1, 100), ('1.8.1', 'stable', 'eA==', $1, 20), ('1.8.2', 'stable', 'eA==', $1, 20)`, ['s'.repeat(88)]);
  for (let n = 1; n <= 30; n++) {
    const v = n <= 10 ? '1.8.0' : n <= 20 ? '1.8.1' : '1.8.2';
    await db.query(`insert into public.installs (id, key_hash, consent) values ($1, $2, 'stats_crash')`, [mkId(n), h]);
    await db.query(`insert into public.events (install_id, name, at, props) values ($1, 'app_start', now(), $2)`, [mkId(n), JSON.stringify({ version: v })]);
  }
  await db.query(`insert into public.crashes (install_id, version, kind) values ($1, '1.8.0', 'oops')`, [mkId(1)]);
  for (const n of [11, 12, 13, 14, 15]) await db.query(`insert into public.crashes (install_id, version, kind) values ($1, '1.8.1', 'oops')`, [mkId(n)]);
  await db.query(`insert into public.crashes (install_id, version, kind) values ($1, '1.8.2', 'oops')`, [mkId(21)]);
  const r = (await db.query(`select public.stony_rollout_guard() as r`)).rows[0].r;
  assert.deepEqual(r.paused, ['1.8.1'], '5 PC sur 10 : pause ; 1 sur 10 : rien');
  const row = (await db.query(`select paused, paused_reason from public.releases where version = '1.8.1'`)).rows[0];
  assert.equal(row.paused, true); assert.match(row.paused_reason, /Pause automatique : 5 PC sur 10/);
  assert.equal((await db.query(`select count(*)::int as n from public.admin_audit where action = 'pause_automatique'`)).rows[0].n, 1);
  assert.equal((await db.query(`select paused from public.releases where version = '1.8.2'`)).rows[0].paused, false);
  await db.exec(`reset role`);
});

test('versions : contrôles (numéro, canal, %, réglage connu, annonce courte)', async () => {
  await db.exec(`set role service_role`);
  await assert.rejects(db.query(`insert into public.releases (version, channel, manifest_b64, signature) values ('v2', 'stable', 'x', $1)`, ['s'.repeat(88)]));
  await assert.rejects(db.query(`insert into public.releases (version, channel, manifest_b64, signature) values ('2.0.0', 'nightly', 'x', $1)`, ['s'.repeat(88)]));
  await assert.rejects(db.query(`insert into public.releases (version, channel, manifest_b64, signature, rollout_pct) values ('2.0.0', 'beta', 'x', $1, 150)`, ['s'.repeat(88)]));
  await assert.rejects(db.query(`insert into public.remote_config (key, value) values ('script', '[]')`));
  await assert.rejects(db.query(`insert into public.announcements (title, body) values ('a', 'b')`));
  await db.exec(`reset role`);
});
