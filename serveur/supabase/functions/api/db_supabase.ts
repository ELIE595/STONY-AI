// STONY AI — accès à la base Supabase par son API REST (PostgREST), avec la clé « service_role ».
// Cette clé n'existe que sur le serveur (variable fournie par Supabase aux fonctions) : jamais dans l'appli ni dans GitHub.
import type { Db, InstallRow, AccountRow, ReleaseRow } from './core.ts';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const TICKET = /^STY-[A-Z0-9]{6}$/;
const SEMV = /^\d{1,3}\.\d{1,4}\.\d{1,4}$/;
const UID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const EMAIL = /^[^@\s"'<>()\[\],;:\\&?#%]{1,64}@[a-z0-9.-]{1,190}\.[a-z]{2,24}$/;
const ACC = 'user_id,email,role,disabled,created_at,last_login';
const first = <T>(r: unknown): T | null => (Array.isArray(r) && r.length ? r[0] as T : null);

export function supabaseDb(baseUrl: string, serviceKey: string): Db {
  if (!baseUrl || !serviceKey) throw new Error('SUPABASE_URL ou SUPABASE_SERVICE_ROLE_KEY manquant');
  const root = baseUrl.replace(/\/+$/, '') + '/rest/v1';
  const H = { apikey: serviceKey, authorization: 'Bearer ' + serviceKey, 'content-type': 'application/json' };
  async function call(method: string, path: string, body?: unknown, prefer = 'return=minimal'): Promise<unknown> {
    const r = await fetch(root + path, { method, headers: { ...H, prefer }, body: body === undefined ? undefined : JSON.stringify(body) });
    if (!r.ok) throw new Error('base ' + r.status);
    const t = await r.text();
    return t ? JSON.parse(t) : null;
  }
  const rpc = (fn: string, args: Record<string, unknown>) => call('POST', '/rpc/' + fn, args, 'return=representation');
  return {
    async getInstall(id) {
      if (!UUID.test(id)) return null;
      const rows = await call('GET', `/installs?id=eq.${id}&select=id,key_hash,consent&limit=1`, undefined, '') as InstallRow[];
      return rows && rows.length ? rows[0] : null;
    },
    async createInstall(row) { await call('POST', '/installs', row); },
    async updateInstall(id, fields) { if (UUID.test(id)) await call('PATCH', `/installs?id=eq.${id}`, fields); },
    async insertEvents(rows) { await call('POST', '/events', rows); },
    async insertCrashes(rows) { await call('POST', '/crashes', rows); },
    async insertTicket(row) { await call('POST', '/tickets', row); },
    async listTickets(id) {
      if (!UUID.test(id)) return [];
      return await call('GET', `/tickets?install_id=eq.${id}&select=id,subject,status,reply,created_at,updated_at&order=created_at.desc&limit=50`, undefined, '') as Array<Record<string, unknown>>;
    },
    async forget(id) { return (UUID.test(id) ? await rpc('stony_forget', { p_install: id }) : {}) as Record<string, number>; },
    async rateHit(bucket, windowS, max) { return (await rpc('stony_rate_hit', { p_bucket: bucket, p_window_s: windowS, p_max: max })) === true; },
    async stats() { return await rpc('stony_stats', {}); },
    async adminTickets(status) {
      const f = status ? `status=eq.${status}&` : '';
      return await call('GET', `/tickets?${f}select=id,subject,message,report,contact_email,lang,status,reply,created_at,updated_at&order=created_at.desc&limit=200`, undefined, '') as Array<Record<string, unknown>>;
    },
    async adminReply(id, reply, status) {
      if (!TICKET.test(id)) return false;
      const rows = await call('PATCH', `/tickets?id=eq.${id}`, { reply, status, updated_at: new Date().toISOString() }, 'return=representation') as unknown[];
      return Array.isArray(rows) && rows.length === 1;
    },
    async audit(action, detail, actor = null) { await call('POST', '/admin_audit', { action, detail, actor }); },
    // --- Comptes (1.7.0) ---
    async getAccount(uid) { return UID.test(uid) ? first<AccountRow>(await call('GET', `/accounts?user_id=eq.${uid}&select=${ACC}&limit=1`, undefined, '')) : null; },
    async accountByEmail(email) { return EMAIL.test(email) ? first<AccountRow>(await call('GET', `/accounts?email=eq.${encodeURIComponent(email)}&select=${ACC}&limit=1`, undefined, '')) : null; },
    async upsertAccount(uid, email) {
      if (!UID.test(uid) || !EMAIL.test(email)) throw new Error('compte invalide');
      const body = { user_id: uid, email, last_login: new Date().toISOString() };
      const up = () => call('POST', '/accounts?on_conflict=user_id', body, 'resolution=merge-duplicates,return=representation');
      try { return first<AccountRow>(await up())!; } catch (e) {
        // Même adresse, ancien identifiant (compte de connexion recréé dans Supabase) : l'ancienne fiche est remplacée.
        if (!String(e).includes('409')) throw e;
        await call('DELETE', `/accounts?email=eq.${encodeURIComponent(email)}&user_id=neq.${uid}`);
        return first<AccountRow>(await up())!;
      }
    },
    async setAccount(uid, f) {
      if (!UID.test(uid)) return;
      const ok: Record<string, unknown> = {};
      for (const k of ['role', 'disabled', 'last_login']) if (k in f) ok[k] = f[k];
      await call('PATCH', `/accounts?user_id=eq.${uid}`, ok);
    },
    async deleteAccount(uid) { return (UID.test(uid) ? await rpc('stony_delete_account', { p_user: uid }) : {}) as Record<string, number>; },
    async linkOf(iid) { if (!UUID.test(iid)) return null; const r = first<{ user_id: string }>(await call('GET', `/account_installs?install_id=eq.${iid}&select=user_id&limit=1`, undefined, '')); return r ? r.user_id : null; },
    async linkInstall(iid, uid, name) { if (UUID.test(iid) && UID.test(uid)) await rpc('stony_link', { p_install: iid, p_user: uid, p_name: name }); },
    async unlinkInstall(iid, uid) {
      if (!UUID.test(iid) || !UID.test(uid)) return false;
      const rows = await call('DELETE', `/account_installs?install_id=eq.${iid}&user_id=eq.${uid}`, undefined, 'return=representation') as unknown[];
      return Array.isArray(rows) && rows.length === 1;
    },
    async renameInstall(iid, uid, name) {
      if (!UUID.test(iid) || !UID.test(uid)) return false;
      const rows = await call('PATCH', `/account_installs?install_id=eq.${iid}&user_id=eq.${uid}`, { pc_name: name }, 'return=representation') as unknown[];
      return Array.isArray(rows) && rows.length === 1;
    },
    async accountPcs(uid) {
      if (!UID.test(uid)) return [];
      const rows = await call('GET', `/account_installs?user_id=eq.${uid}&select=install_id,pc_name,linked_at,installs(version,last_seen,country)&order=linked_at.asc&limit=20`, undefined, '') as Array<Record<string, unknown>>;
      return (rows || []).map((r) => { const i = (r.installs || {}) as Record<string, unknown>; return { install_id: r.install_id, pc_name: r.pc_name, linked_at: r.linked_at, version: i.version ?? null, last_seen: i.last_seen ?? null, country: i.country ?? null }; });
    },
    async accountTickets(uid, full) {
      if (!UID.test(uid)) return [];
      const cols = full ? 'id,subject,message,report,contact_email,status,reply,created_at,updated_at' : 'id,subject,status,reply,created_at,updated_at';
      return await call('GET', `/tickets?user_id=eq.${uid}&select=${cols}&order=created_at.desc&limit=200`, undefined, '') as Array<Record<string, unknown>>;
    },
    async getTicket(id) { return TICKET.test(id) ? first<Record<string, unknown>>(await call('GET', `/tickets?id=eq.${id}&select=id,contact_email,user_id,lang&limit=1`, undefined, '')) : null; },
    async adminUsers(q, offset) {
      const f = q && /^[a-z0-9@._+-]{1,60}$/.test(q) ? `email=ilike.*${encodeURIComponent(q)}*&` : '';
      const rows = await call('GET', `/accounts?${f}select=${ACC},account_installs(count),tickets(count)&order=created_at.desc&limit=50&offset=${Math.max(0, Math.floor(offset))}`, undefined, '') as Array<Record<string, unknown>>;
      const n = (x: unknown) => (Array.isArray(x) && x.length ? Number((x[0] as Record<string, unknown>).count) || 0 : 0);
      return (rows || []).map((r) => { const { account_installs, tickets, ...rest } = r; return { ...rest, pcs: n(account_installs), tickets: n(tickets) }; });
    },
    async adminPcs(offset) {
      const rows = await call('GET', `/installs?select=id,version,country,lang,edition,consent,created_at,last_seen,account_installs(user_id)&order=last_seen.desc&limit=100&offset=${Math.max(0, Math.floor(offset))}`, undefined, '') as Array<Record<string, unknown>>;
      return (rows || []).map((r) => { const { account_installs, id, ...rest } = r; const l = account_installs; return { id: String(id).slice(0, 8), ...rest, linked: Array.isArray(l) ? l.length > 0 : !!l }; });
    },
    async staffList() { return await call('GET', `/accounts?role=in.(support,admin)&select=${ACC}&order=email.asc&limit=100`, undefined, '') as Array<Record<string, unknown>>; },
    // --- Versions, réglages, annonces, fiches (1.8.0) ---
    async listReleases() { return await call('GET', '/releases?select=version,channel,manifest_b64,signature,rollout_pct,paused,paused_reason,created_at&limit=200', undefined, '') as ReleaseRow[]; },
    async insertRelease(row) {
      try { await call('POST', '/releases', { version: row.version, channel: row.channel, manifest_b64: row.manifest_b64, signature: row.signature, rollout_pct: 0, paused: false }); return true; }
      catch (e) { if (String(e).includes('409')) return false; throw e; }
    },
    async setRelease(v, f) {
      if (!SEMV.test(v)) return false;
      const ok: Record<string, unknown> = { updated_at: new Date().toISOString() };
      for (const k of ['rollout_pct', 'paused', 'paused_reason']) if (k in f) ok[k] = f[k];
      const rows = await call('PATCH', `/releases?version=eq.${v}`, ok, 'return=representation') as unknown[];
      return Array.isArray(rows) && rows.length === 1;
    },
    async getConfig() {
      const rows = await call('GET', '/remote_config?select=key,value', undefined, '') as Array<{ key: string; value: string[] }>;
      const o: Record<string, string[]> = { repairs_off: [], fixes_off: [] }; for (const r of rows || []) o[r.key] = Array.isArray(r.value) ? r.value : []; return o;
    },
    async setConfig(k, v) { if (/^(repairs_off|fixes_off)$/.test(k)) await call('POST', '/remote_config?on_conflict=key', { key: k, value: v, updated_at: new Date().toISOString() }, 'resolution=merge-duplicates,return=minimal'); },
    async listAnnouncements(activeOnly) { return await call('GET', `/announcements?${activeOnly ? 'active=eq.true&' : ''}select=id,lang,title,body,min_version,max_version,active,created_at,expires_at&order=id.desc&limit=50`, undefined, '') as Array<Record<string, unknown>>; },
    async insertAnnouncement(row) { const r = first<{ id: number }>(await call('POST', '/announcements', row, 'return=representation')); return r ? r.id : 0; },
    async setAnnouncement(id, f) {
      if (!Number.isInteger(id)) return false;
      const rows = await call('PATCH', `/announcements?id=eq.${id}`, { active: !!f.active }, 'return=representation') as unknown[];
      return Array.isArray(rows) && rows.length === 1;
    },
    async latestKb() { return first<{ version: number; pack_b64: string; signature: string; created_at: string }>(await call('GET', '/kb_packs?select=version,pack_b64,signature,created_at&order=version.desc&limit=1', undefined, '')); },
    async insertKb(row) { await call('POST', '/kb_packs', { version: row.version, pack_b64: row.pack_b64, signature: row.signature }); return true; },
    async adminAudit(offset) { return await call('GET', `/admin_audit?select=id,at,action,detail,actor&order=id.desc&limit=100&offset=${Math.max(0, Math.floor(offset))}`, undefined, '') as Array<Record<string, unknown>>; },
  };
}
