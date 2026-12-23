// STONY AI — porte d'entrée du serveur (phase 2 du plan d'action).
//
// Toute la logique est ici, sans dépendance : elle tourne dans Supabase (Deno) et dans les tests locaux (Node).
// Règles :
//   * le serveur vérifie tout : liste fermée d'événements, tailles, types, consentement, limites d'essais ;
//   * aucune adresse IP n'est stockée (seulement une empreinte du jour, dans les compteurs de limites, effacée sous 2 jours) ;
//   * une installation prouve qui elle est avec sa clé secrète (en-tête X-Stony-Install: <id>:<clé>), dont le serveur
//     ne garde que l'empreinte SHA-256 ;
//   * comptes (1.7.0, facultatifs) : connexion par code reçu par e-mail (Supabase Auth), session « Bearer » vérifiée
//     à chaque appel auprès de Supabase ; un compte voit ses PC et ses messages, rien d'autre, et aucune action à distance ;
//   * rôles décidés par le serveur seulement : « user », « support » (répond aux messages), « admin ». Le seul admin est
//     l'adresse STONY_OWNER_EMAIL, et il doit en plus présenter le jeton secret (X-Stony-Admin) : double vérification.

//   * mises à jour (1.8.0) : une version n'est acceptée que signée par la clé de publication de l'éditeur (ECDSA P-256,
//     clé privée sur son PC seulement) ; le serveur vérifie, et l'appli revérifie. Déploiement progressif par tranche
//     (0–99) tirée au hasard sur chaque PC, sans identifiant ; pause manuelle ou automatique (stony_rollout_guard).

export const SERVER_VERSION = '1.2.1';

export type InstallRow = { id: string; key_hash: string; consent: string; version?: string | null; lang?: string | null; country?: string | null; edition?: string | null };
export type Db = {
  getInstall(id: string): Promise<InstallRow | null>;
  createInstall(row: InstallRow): Promise<void>;
  updateInstall(id: string, fields: Record<string, unknown>): Promise<void>;
  insertEvents(rows: Array<{ install_id: string; name: string; at: string; props: Record<string, unknown> }>): Promise<void>;
  insertCrashes(rows: Array<{ install_id: string; version: string | null; kind: string; place: string | null; message: string | null; count: number }>): Promise<void>;
  insertTicket(row: { id: string; install_id: string; subject: string; message: string; report: string | null; contact_email: string | null; lang: string | null; user_id?: string | null }): Promise<void>;
  listTickets(installId: string): Promise<Array<Record<string, unknown>>>;
  forget(installId: string): Promise<Record<string, number>>;
  rateHit(bucket: string, windowS: number, max: number): Promise<boolean>;
  stats(): Promise<unknown>;
  adminTickets(status: string | null): Promise<Array<Record<string, unknown>>>;
  adminReply(id: string, reply: string, status: string): Promise<boolean>;
  audit(action: string, detail: Record<string, unknown>, actor?: string | null): Promise<void>;
  // --- Comptes (1.7.0) ---
  getAccount(userId: string): Promise<AccountRow | null>;
  accountByEmail(email: string): Promise<AccountRow | null>;
  upsertAccount(userId: string, email: string): Promise<AccountRow>;
  setAccount(userId: string, fields: Record<string, unknown>): Promise<void>;
  deleteAccount(userId: string): Promise<Record<string, number>>;
  linkOf(installId: string): Promise<string | null>;
  linkInstall(installId: string, userId: string, pcName: string): Promise<void>;
  unlinkInstall(installId: string, userId: string): Promise<boolean>;
  renameInstall(installId: string, userId: string, pcName: string): Promise<boolean>;
  accountPcs(userId: string): Promise<Array<Record<string, unknown>>>;
  accountTickets(userId: string, full: boolean): Promise<Array<Record<string, unknown>>>;
  getTicket(id: string): Promise<Record<string, unknown> | null>;
  adminUsers(q: string | null, offset: number): Promise<Array<Record<string, unknown>>>;
  adminPcs(offset: number): Promise<Array<Record<string, unknown>>>;
  staffList(): Promise<Array<Record<string, unknown>>>;
  adminAudit(offset: number): Promise<Array<Record<string, unknown>>>;
  // --- Versions, réglages à distance, annonces, fiches (1.8.0) ---
  listReleases(): Promise<ReleaseRow[]>;
  insertRelease(row: ReleaseRow): Promise<boolean>;
  setRelease(version: string, fields: Record<string, unknown>): Promise<boolean>;
  getConfig(): Promise<Record<string, string[]>>;
  setConfig(key: string, value: string[]): Promise<void>;
  listAnnouncements(activeOnly: boolean): Promise<Array<Record<string, unknown>>>;
  insertAnnouncement(row: Record<string, unknown>): Promise<number>;
  setAnnouncement(id: number, fields: Record<string, unknown>): Promise<boolean>;
  latestKb(): Promise<{ version: number; pack_b64: string; signature: string; created_at?: string } | null>;
  insertKb(row: { version: number; pack_b64: string; signature: string }): Promise<boolean>;
};
export type ReleaseRow = { version: string; channel: string; manifest_b64: string; signature: string; rollout_pct: number; paused: boolean; paused_reason?: string | null; created_at?: string };
export type AccountRow = { user_id: string; email: string; role: string; disabled: boolean; created_at?: string; last_login?: string };
export type AuthUser = { id: string; email: string };
export type Session = { access_token: string; refresh_token: string; expires_in: number; user: AuthUser };
// Service de connexion (Supabase Auth en vrai, faux service en mémoire dans les tests).
export type Auth = {
  sendCode(email: string): Promise<boolean>;
  verifyCode(email: string, code: string): Promise<Session | null>;
  refresh(refreshToken: string): Promise<Session | null>;
  getUser(accessToken: string): Promise<AuthUser | null>;
  signOut(accessToken: string): Promise<void>;
  deleteUser(userId: string): Promise<void>;
};
// Envoi d'e-mails facultatif (réponse à un message). Absent = la réponse est visible seulement dans l'appli.
export type Mailer = { send(to: string, subject: string, text: string): Promise<boolean> };
export type Env = { ADMIN_TOKEN?: string; IP_SALT?: string; OWNER_EMAIL?: string; RELEASE_PUBKEY?: string; auth?: Auth | null; mail?: Mailer | null; now?: () => Date;
  /** 1.25.0 : plafonds pour tout le monde réuni, par heure (réglables sans changer le code). */
  MAX_INSTALLS_H?: number; MAX_CODES_H?: number };

// Liste fermée des événements et de leurs champs. Tout le reste est refusé.
const V = {
  slug: (x: unknown) => typeof x === 'string' && /^[a-z0-9_:-]{1,40}$/.test(x),
  ver: (x: unknown) => typeof x === 'string' && /^\d{1,3}(\.\d{1,4}){1,3}$/.test(x),
  lang: (x: unknown) => typeof x === 'string' && /^(fr|en|es|ar|sw)$/.test(x),
  edition: (x: unknown) => typeof x === 'string' && /^(zip|store|portable)$/.test(x),
  int: (x: unknown) => typeof x === 'number' && Number.isInteger(x) && x >= 0 && x <= 10000000,
  bool: (x: unknown) => typeof x === 'boolean',
  mode: (x: unknown) => typeof x === 'string' && /^(local|cloud|instant)$/.test(x),
  result: (x: unknown) => typeof x === 'string' && /^(done|stopped|error)$/.test(x),
};
export const EVENTS: Record<string, Record<string, (x: unknown) => boolean>> = {
  app_start: { version: V.ver, lang: V.lang, edition: V.edition, os_build: V.int },
  page_view: { page: V.slug },
  repair_result: { id: V.slug, ok: V.bool },
  fix_result: { kind: V.slug, ok: V.bool },
  assistant_used: { mode: V.mode, readings: V.int },
  agent_task: { result: V.result, steps: V.int },
  update_check: { found: V.int },
  answer_feedback: { useful: V.bool, mode: V.mode },
};

const LIMITS = { body: 32768, ticketBody: 32768, events: 50, crashes: 20 };
const enc = new TextEncoder();

function json(status: number, body: unknown, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', ...extra } });
}
async function sha256Hex(s: string): Promise<string> {
  const d = await crypto.subtle.digest('SHA-256', enc.encode(s));
  return Array.from(new Uint8Array(d)).map((b) => b.toString(16).padStart(2, '0')).join('');
}
function sameText(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let r = 0; for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}
function randomKey(bytes: number): string {
  const a = new Uint8Array(bytes); crypto.getRandomValues(a);
  let s = ''; for (const b of a) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
function ticketId(): string {
  const al = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; const a = new Uint8Array(6); crypto.getRandomValues(a);
  let s = 'STY-'; for (const b of a) s += al[b % al.length];
  return s;
}
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

// Nettoyage des textes techniques : chemins, noms d'utilisateur, e-mails, adresses IP, longs identifiants.
export function scrub(t: unknown, max: number): string | null {
  if (t === null || t === undefined) return null;
  let s = String(t);
  s = s.replace(/[A-Za-z]:\\[^\s"'<>|]*/g, '<chemin>')
    .replace(/\\\\[^\s"'<>|]+/g, '<chemin>')
    .replace(/\/(home|Users|mnt|tmp|var)\/[^\s"'<>|]*/g, '<chemin>')
    .replace(/[^\s@<>"']+@[^\s@<>"']+\.[a-z]{2,}/gi, '<e-mail>')
    .replace(/\b\d{1,3}(\.\d{1,3}){3}\b/g, '<ip>')
    .replace(/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/gi, '<id>')
    .replace(/\b[0-9a-fA-F]{24,}\b/g, '<id>');
  s = s.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '');
  return s.length > max ? s.slice(0, max) : s;
}

async function readJson(req: Request, limit: number): Promise<{ ok: true; body: Record<string, unknown> } | { ok: false; res: Response }> {
  const cl = Number(req.headers.get('content-length') || '0');
  if (cl > limit) return { ok: false, res: json(413, { error: 'trop_gros' }) };
  const text = await req.text();
  if (text.length > limit) return { ok: false, res: json(413, { error: 'trop_gros' }) };
  try {
    const b = text ? JSON.parse(text) : {};
    if (!b || typeof b !== 'object' || Array.isArray(b)) return { ok: false, res: json(400, { error: 'json_invalide' }) };
    return { ok: true, body: b as Record<string, unknown> };
  } catch { return { ok: false, res: json(400, { error: 'json_invalide' }) }; }
}

function clientIp(req: Request): string {
  const xf = req.headers.get('x-forwarded-for') || req.headers.get('x-real-ip') || '';
  return xf.split(',')[0].trim() || 'inconnue';
}
async function ipBucket(req: Request, env: Env): Promise<string> {
  const day = (env.now ? env.now() : new Date()).toISOString().slice(0, 10);
  return (await sha256Hex((env.IP_SALT || 'stony-sel-a-changer') + '|' + day + '|' + clientIp(req))).slice(0, 32);
}

/** Plafond réglable : un nombre entier de 1 à 1 000 000, sinon la valeur prudente d'origine. */
export function cap(v: number | undefined, dflt: number): number { return Number.isInteger(v) && (v as number) >= 1 && (v as number) <= 1000000 ? v as number : dflt; }

async function authInstall(req: Request, db: Db, env: Env): Promise<{ ok: true; inst: InstallRow } | { ok: false; res: Response }> {
  const h = req.headers.get('x-stony-install') || '';
  const m = /^([0-9a-f-]{36}):([A-Za-z0-9_-]{43})$/.exec(h);
  const fail = async () => {
    const allowed = await db.rateHit('authfail:' + (await ipBucket(req, env)), 3600, 30);
    return { ok: false as const, res: allowed ? json(401, { error: 'installation_inconnue' }) : json(429, { error: 'trop_de_demandes' }) };
  };
  if (!m || !UUID.test(m[1])) return fail();
  const inst = await db.getInstall(m[1]);
  if (!inst) return fail();
  if (!sameText(inst.key_hash, await sha256Hex(m[2]))) return fail();
  return { ok: true, inst };
}

function adminOk(req: Request, env: Env): 'ok' | 'off' | 'bad' {
  const t = env.ADMIN_TOKEN || '';
  if (t.length < 32) return 'off';
  const g = req.headers.get('x-stony-admin') || '';
  return sameText(g, t) ? 'ok' : 'bad';
}
const CORS: Record<string, string> = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'authorization, x-stony-admin, content-type', 'access-control-allow-methods': 'GET, POST, OPTIONS', 'access-control-max-age': '600' };

// --- Comptes : petits outils ---
export function normEmail(x: unknown): string | null {
  if (typeof x !== 'string') return null;
  const e = x.trim().toLowerCase();
  if (e.length > 254 || !/^[^@\s"'<>()\[\],;:\\]{1,64}@[a-z0-9.-]{1,190}\.[a-z]{2,24}$/.test(e) || e.includes('..')) return null;
  return e;
}
function pcName(x: unknown): string | null {
  if (x === undefined || x === null || x === '') return 'PC';
  if (typeof x !== 'string') return null;
  const n = x.replace(/[\u0000-\u001f<>]/g, '').trim();
  return n.length >= 1 && n.length <= 40 ? n : null;
}
function roleOf(acc: AccountRow, env: Env): string {
  const owner = normEmail(env.OWNER_EMAIL || '');
  if (owner && acc.email === owner) return 'admin';
  return acc.role === 'support' ? 'support' : 'user';   // « admin » ne s'obtient jamais par la base, seulement par STONY_OWNER_EMAIL
}
type Who = { user: AuthUser; acc: AccountRow; role: string };
async function authUser(req: Request, db: Db, env: Env): Promise<{ ok: true; who: Who } | { ok: false; res: Response }> {
  if (!env.auth) return { ok: false, res: json(503, { error: 'comptes_non_configures' }) };
  const m = /^Bearer ([A-Za-z0-9._~+\/=-]{20,4096})$/.exec(req.headers.get('authorization') || '');
  const fail = async (code: string) => {
    const allowed = await db.rateHit('userfail:' + (await ipBucket(req, env)), 3600, 60);
    return { ok: false as const, res: allowed ? json(401, { error: code }) : json(429, { error: 'trop_de_demandes' }) };
  };
  if (!m) return fail('connexion_requise');
  const user = await env.auth.getUser(m[1]);
  if (!user || !UUID_ANY.test(user.id)) return fail('session_expiree');
  const email = normEmail(user.email);
  if (!email) return fail('session_expiree');
  let acc = await db.getAccount(user.id);
  if (!acc) acc = await db.upsertAccount(user.id, email);
  if (acc.disabled) return { ok: false, res: json(403, { error: 'compte_desactive' }) };
  if (!(await db.rateHit('user:' + user.id, 3600, 600))) return { ok: false, res: json(429, { error: 'trop_de_demandes' }) };
  return { ok: true, who: { user, acc, role: roleOf(acc, env) } };
}
const UUID_ANY = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
function sessionOut(se: Session, acc: AccountRow, env: Env) {
  return { ok: true, access_token: se.access_token, refresh_token: se.refresh_token, expires_in: se.expires_in, account: { email: acc.email, role: roleOf(acc, env) } };
}
// --- Versions (1.8.0) ---
export function cmpVer(a: string, b: string): number {
  const x = a.split('.').map(Number), y = b.split('.').map(Number);
  for (let i = 0; i < 3; i++) { const d = (x[i] || 0) - (y[i] || 0); if (d) return d < 0 ? -1 : 1; }
  return 0;
}
const SEMVER = /^\d{1,3}\.\d{1,4}\.\d{1,4}$/;
const DL_HOSTS = /^(github\.com|objects\.githubusercontent\.com|release-assets\.githubusercontent\.com|[a-z0-9]{20}\.supabase\.co)$/;
function b64bytes(s: string): Uint8Array | null {
  try { if (!/^[A-Za-z0-9+/]+={0,2}$/.test(s)) return null; const bin = atob(s); const u = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) u[i] = bin.charCodeAt(i); return u; } catch { return null; }
}
// Signature ECDSA P-256 / SHA-256 au format brut (r||s, 64 octets) ; clé publique = X||Y (64 octets) en base64.
export async function verifySig(pubB64: string, data: Uint8Array, sigB64: string): Promise<boolean> {
  const pk = b64bytes(pubB64 || ''); const sig = b64bytes(sigB64 || '');
  if (!pk || pk.length !== 64 || !sig || sig.length !== 64) return false;
  try {
    const raw = new Uint8Array(65); raw[0] = 4; raw.set(pk, 1);
    const key = await crypto.subtle.importKey('raw', raw, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify']);
    return await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, key, sig, data);
  } catch { return false; }
}
export type Manifest = { version: string; channel: string; url: string; sha256: string; size: number; min_version?: string; notes_fr: string; notes_en: string; published_at: string };
export function checkManifest(m: unknown): Manifest | null {
  if (!m || typeof m !== 'object' || Array.isArray(m)) return null;
  const o = m as Record<string, unknown>;
  const allowed = ['channel', 'min_version', 'notes_en', 'notes_fr', 'published_at', 'sha256', 'size', 'url', 'version'];
  if (Object.keys(o).some((k) => !allowed.includes(k))) return null;
  if (typeof o.version !== 'string' || !SEMVER.test(o.version)) return null;
  if (o.channel !== 'stable' && o.channel !== 'beta') return null;
  if (typeof o.sha256 !== 'string' || !/^[0-9a-f]{64}$/.test(o.sha256)) return null;
  if (typeof o.size !== 'number' || !Number.isInteger(o.size) || o.size < 1000 || o.size > 200000000) return null;
  if (o.min_version !== undefined && (typeof o.min_version !== 'string' || !SEMVER.test(o.min_version))) return null;
  if (typeof o.notes_fr !== 'string' || o.notes_fr.length > 2000 || typeof o.notes_en !== 'string' || o.notes_en.length > 2000) return null;
  if (typeof o.published_at !== 'string' || isNaN(new Date(o.published_at).getTime())) return null;
  if (typeof o.url !== 'string' || o.url.length > 500) return null;
  let u: URL; try { u = new URL(o.url); } catch { return null; }
  if (u.protocol !== 'https:' || !DL_HOSTS.test(u.hostname) || u.username || u.password || u.port) return null;
  if (!new RegExp('STONY-AI-' + o.version.replace(/\./g, '\\.') + '-complet\\.zip$').test(u.pathname)) return null;
  return o as unknown as Manifest;
}
async function decodeSigned(env: Env, b64: unknown, sig: unknown, max: number): Promise<{ ok: true; obj: unknown; text: string } | { ok: false; error: string }> {
  if (!env.RELEASE_PUBKEY) return { ok: false, error: 'cle_publication_absente' };
  if (typeof b64 !== 'string' || typeof sig !== 'string' || b64.length > max) return { ok: false, error: 'publication_invalide' };
  const bytes = b64bytes(b64); if (!bytes) return { ok: false, error: 'publication_invalide' };
  if (!(await verifySig(env.RELEASE_PUBKEY, bytes, sig))) return { ok: false, error: 'signature_invalide' };
  const text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  try { return { ok: true, obj: JSON.parse(text), text }; } catch { return { ok: false, error: 'publication_invalide' }; }
}
const SLUG = /^[a-z0-9_:-]{1,40}$/;
function offsetOf(url: URL): number { const n = Number(url.searchParams.get('offset') || '0'); return Number.isInteger(n) && n >= 0 && n <= 100000 ? n : 0; }

function cleanEvent(e: unknown, now: Date): { name: string; at: string; props: Record<string, unknown> } | null {
  if (!e || typeof e !== 'object') return null;
  const o = e as Record<string, unknown>;
  const name = String(o.name || '');
  const schema = EVENTS[name];
  if (!schema) return null;
  const props = (o.props && typeof o.props === 'object' && !Array.isArray(o.props)) ? o.props as Record<string, unknown> : {};
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(props)) {
    const check = schema[k];
    if (!check || !check(v)) return null;
    out[k] = v;
  }
  let at = now;
  if (typeof o.at === 'string') {
    const d = new Date(o.at);
    if (!isNaN(d.getTime()) && d.getTime() <= now.getTime() + 86400000 && d.getTime() >= now.getTime() - 30 * 86400000) at = d;
  }
  return { name, at: at.toISOString(), props: out };
}

export async function handle(req: Request, db: Db, env: Env = {}): Promise<Response> {
  const url = new URL(req.url);
  const i = url.pathname.lastIndexOf('/v1/');   // l'adresse Supabase contient déjà « /functions/v1/api »
  const path = i >= 0 ? url.pathname.slice(i) : url.pathname;
  const corsPath = /^\/v1\/(admin|account|staff)\//.test(path) || path === '/v1/health';   // 1.9.0 : la page d'état publique lit /v1/health
  const res = await route(req, db, env, url, path);
  if (corsPath) for (const [k, v] of Object.entries(CORS)) res.headers.set(k, v);
  return res;
}

async function route(req: Request, db: Db, env: Env, url: URL, path: string): Promise<Response> {
  const method = req.method.toUpperCase();
  const now = env.now ? env.now() : new Date();
  try {
    if (/^\/v1\/(admin|account|staff)\//.test(path) && method === 'OPTIONS') return new Response(null, { status: 204 });
    if (method !== 'GET' && method !== 'POST') return json(405, { error: 'methode' });

    if (path === '/v1/health' && method === 'GET') return json(200, { ok: true, service: 'stony-ai', version: SERVER_VERSION, comptes: !!env.auth });
    // --- Nouvelle installation : identifiant + clé secrète, rendue une seule fois ---
    if (path === '/v1/install' && method === 'POST') {
      const ipb = await ipBucket(req, env);
      if (!(await db.rateHit('install:' + ipb, 3600, 10)) || !(await db.rateHit('install:global', 3600, cap(env.MAX_INSTALLS_H, 2000)))) return json(429, { error: 'trop_de_demandes' });
      const r = await readJson(req, 2048); if (!r.ok) return r.res;
      const b = r.body;
      const consent = String(b.consent || '');
      if (!/^(support|stats|stats_crash)$/.test(consent)) return json(400, { error: 'consentement_invalide' });
      const row: InstallRow = {
        id: crypto.randomUUID(), key_hash: '', consent,
        version: V.ver(b.version) ? String(b.version) : null,
        lang: V.lang(b.lang) ? String(b.lang) : null,
        country: typeof b.country === 'string' && /^[A-Z]{2}$/.test(b.country) ? b.country : null,
        edition: V.edition(b.edition) ? String(b.edition) : null,
      };
      const key = randomKey(32);
      row.key_hash = await sha256Hex(key);
      await db.createInstall(row);
      return json(201, { install_id: row.id, install_key: key });
    }

    // --- Mises à jour, réglages à distance, fiches (1.8.0) : publics, sans identifiant de PC ---
    if (path === '/v1/update' && method === 'GET') {
      if (!(await db.rateHit('upd:' + (await ipBucket(req, env)), 3600, 60))) return json(429, { error: 'trop_de_demandes' });
      const cur = url.searchParams.get('version') || ''; const ch = url.searchParams.get('channel') === 'beta' ? 'beta' : 'stable';
      const bucket = Number(url.searchParams.get('bucket')); const ed = url.searchParams.get('edition') || 'zip';
      if (!SEMVER.test(cur) || !Number.isInteger(bucket) || bucket < 0 || bucket > 99) return json(400, { error: 'demande_invalide' });
      if (ed !== 'zip' && ed !== 'portable') return json(200, { ok: true, available: false, reason: 'store' });
      const all = (await db.listReleases()).filter((r) => !r.paused && r.rollout_pct > bucket && (r.channel === 'stable' || ch === 'beta') && cmpVer(r.version, cur) > 0);
      all.sort((a, b) => cmpVer(b.version, a.version));
      const best = all[0];
      if (!best) return json(200, { ok: true, available: false });
      return json(200, { ok: true, available: true, release: { version: best.version, channel: best.channel, manifest_b64: best.manifest_b64, signature: best.signature } });
    }
    if (path === '/v1/config' && method === 'GET') {
      if (!(await db.rateHit('cfg:' + (await ipBucket(req, env)), 3600, 60))) return json(429, { error: 'trop_de_demandes' });
      const cur = url.searchParams.get('version') || ''; const lang = url.searchParams.get('lang') || 'fr';
      if (!SEMVER.test(cur) || !V.lang(lang)) return json(400, { error: 'demande_invalide' });
      const c = await db.getConfig(); const kb = await db.latestKb();
      const ann = (await db.listAnnouncements(true)).filter((a) => (!a.lang || a.lang === lang) && (!a.min_version || cmpVer(cur, String(a.min_version)) >= 0) && (!a.max_version || cmpVer(cur, String(a.max_version)) <= 0) && (!a.expires_at || new Date(String(a.expires_at)).getTime() > now.getTime()));
      return json(200, { ok: true, repairs_off: c.repairs_off || [], fixes_off: c.fixes_off || [], announcements: ann.slice(0, 5).map((a) => ({ id: a.id, title: a.title, body: a.body })), kb_version: kb ? kb.version : 0 });
    }
    if (path === '/v1/kb' && method === 'GET') {
      if (!(await db.rateHit('kb:' + (await ipBucket(req, env)), 3600, 20))) return json(429, { error: 'trop_de_demandes' });
      const kb = await db.latestKb();
      return json(200, kb ? { ok: true, version: kb.version, pack_b64: kb.pack_b64, signature: kb.signature } : { ok: true, version: 0 });
    }

    // --- Comptes : connexion par code e-mail ---
    if (path === '/v1/account/start' && method === 'POST') {
      if (!env.auth) return json(503, { error: 'comptes_non_configures' });
      const r = await readJson(req, 1024); if (!r.ok) return r.res;
      const email = normEmail(r.body.email); if (!email) return json(400, { error: 'email_invalide' });
      const ipb = await ipBucket(req, env); const eh = (await sha256Hex('mail|' + email)).slice(0, 32);
      if (!(await db.rateHit('otp:' + ipb, 3600, 10)) || !(await db.rateHit('otpm:' + eh, 3600, 5)) || !(await db.rateHit('otp:global', 3600, cap(env.MAX_CODES_H, 300)))) return json(429, { error: 'trop_de_demandes' });
      const known = await db.accountByEmail(email);
      if (known && known.disabled) return json(200, { ok: true });   // même réponse : on ne dit pas qu'un compte existe
      const sent = await env.auth.sendCode(email);
      return sent ? json(200, { ok: true }) : json(502, { error: 'envoi_impossible' });
    }
    if (path === '/v1/account/verify' && method === 'POST') {
      if (!env.auth) return json(503, { error: 'comptes_non_configures' });
      const r = await readJson(req, 1024); if (!r.ok) return r.res;
      const email = normEmail(r.body.email); const code = String(r.body.code || '').trim();
      if (!email || !/^\d{6,10}$/.test(code)) return json(400, { error: 'code_invalide' });
      const ipb = await ipBucket(req, env); const eh = (await sha256Hex('mail|' + email)).slice(0, 32);
      if (!(await db.rateHit('otpv:' + eh, 3600, 10)) || !(await db.rateHit('otpv:' + ipb, 3600, 30))) return json(429, { error: 'trop_d_essais' });
      const se = await env.auth.verifyCode(email, code);
      if (!se || !UUID_ANY.test(se.user.id)) return json(401, { error: 'code_invalide' });
      const acc = await db.upsertAccount(se.user.id, normEmail(se.user.email) || email);
      if (acc.disabled) { await env.auth.signOut(se.access_token); return json(403, { error: 'compte_desactive' }); }
      return json(200, sessionOut(se, acc, env));
    }
    if (path === '/v1/account/refresh' && method === 'POST') {
      if (!env.auth) return json(503, { error: 'comptes_non_configures' });
      const r = await readJson(req, 4096); if (!r.ok) return r.res;
      const rt = String(r.body.refresh_token || '');
      if (!/^[A-Za-z0-9._~+\/=-]{6,2048}$/.test(rt)) return json(400, { error: 'session_invalide' });
      if (!(await db.rateHit('refresh:' + (await ipBucket(req, env)), 3600, 120))) return json(429, { error: 'trop_de_demandes' });
      const se = await env.auth.refresh(rt);
      if (!se) return json(401, { error: 'session_expiree' });
      const acc = await db.getAccount(se.user.id);
      if (!acc || acc.disabled) return json(403, { error: 'compte_desactive' });
      return json(200, sessionOut(se, acc, env));
    }
    if (path.startsWith('/v1/account/')) {
      const au = await authUser(req, db, env); if (!au.ok) return au.res;
      const w = au.who;
      if (path === '/v1/account/me' && method === 'GET') {
        await db.setAccount(w.user.id, { last_login: now.toISOString() });
        return json(200, { ok: true, account: { email: w.acc.email, role: w.role, created_at: w.acc.created_at }, pcs: await db.accountPcs(w.user.id) });
      }
      if (path === '/v1/account/logout' && method === 'POST') {
        const tok = (req.headers.get('authorization') || '').slice(7);
        await env.auth!.signOut(tok);
        return json(200, { ok: true });
      }
      if (path === '/v1/account/link' && method === 'POST') {
        const ai = await authInstall(req, db, env); if (!ai.ok) return ai.res;
        const r = await readJson(req, 1024); if (!r.ok) return r.res;
        const name = pcName(r.body.pc_name); if (!name) return json(400, { error: 'nom_invalide' });
        const before = await db.linkOf(ai.inst.id);
        if (before !== w.user.id && (await db.accountPcs(w.user.id)).length >= 10) return json(409, { error: 'trop_de_pc', max: 10 });
        await db.linkInstall(ai.inst.id, w.user.id, name);
        await db.audit('pc_lie', { moved: !!before && before !== w.user.id }, w.acc.email);
        return json(200, { ok: true, install_id: ai.inst.id, pc_name: name });
      }
      if ((path === '/v1/account/unlink' || path === '/v1/account/rename') && method === 'POST') {
        const r = await readJson(req, 1024); if (!r.ok) return r.res;
        const id = String(r.body.install_id || ''); if (!UUID.test(id)) return json(400, { error: 'pc_invalide' });
        if (path === '/v1/account/unlink') return json(200, { ok: await db.unlinkInstall(id, w.user.id) });
        const name = pcName(r.body.pc_name); if (!name) return json(400, { error: 'nom_invalide' });
        return json(200, { ok: await db.renameInstall(id, w.user.id, name), pc_name: name });
      }
      if (path === '/v1/account/tickets' && method === 'GET') return json(200, { ok: true, tickets: await db.accountTickets(w.user.id, false) });
      if (path === '/v1/account/export' && method === 'GET') {
        if (!(await db.rateHit('export:' + w.user.id, 86400, 10))) return json(429, { error: 'trop_de_demandes' });
        const a = await db.getAccount(w.user.id);
        return json(200, { ok: true, exported_at: now.toISOString(), account: { email: a!.email, role: w.role, created_at: a!.created_at, last_login: a!.last_login }, pcs: await db.accountPcs(w.user.id), tickets: await db.accountTickets(w.user.id, true) });
      }
      if (path === '/v1/account/delete' && method === 'POST') {
        const r = await readJson(req, 1024); if (!r.ok) return r.res;
        if (r.body.confirm !== 'SUPPRIMER') return json(400, { error: 'confirmation_requise' });
        const n = await db.deleteAccount(w.user.id);
        await env.auth!.deleteUser(w.user.id);
        await db.audit('compte_supprime', n, null);
        return json(200, { ok: true, deleted: n });
      }
      return json(404, { error: 'inconnu' });
    }

    // --- Équipe : qui suis-je ? ---
    if (path === '/v1/staff/me' && method === 'GET') {
      const au = await authUser(req, db, env); if (!au.ok) return au.res;
      return json(200, { ok: true, email: au.who.acc.email, role: au.who.role, admin_token_required: au.who.role === 'admin' });
    }

    // --- Administration (support : messages ; admin : tout, avec le jeton secret en plus) ---
    if (path.startsWith('/v1/admin/')) {
      const ipb = await ipBucket(req, env);
      if (!(await db.rateHit('admin:' + ipb, 3600, 600))) return json(429, { error: 'trop_de_demandes' });
      const au = await authUser(req, db, env); if (!au.ok) return au.res;
      const w = au.who;
      if (w.role !== 'support' && w.role !== 'admin') return json(403, { error: 'acces_refuse' });
      const supportRoute = path === '/v1/admin/tickets' || path === '/v1/admin/tickets/reply';
      if (!supportRoute || w.role === 'admin') {
        if (w.role !== 'admin') return json(403, { error: 'acces_refuse' });
        const a = adminOk(req, env);
        if (a === 'off') return json(503, { error: 'administration_non_configuree' });
        if (a === 'bad') {
          const allowed = await db.rateHit('adminfail:' + ipb, 3600, 10);
          return json(allowed ? 401 : 429, { error: allowed ? 'jeton_admin_invalide' : 'trop_de_demandes' });
        }
      }
      const who = w.acc.email;
      if (path === '/v1/admin/tickets' && method === 'GET') {
        const st = url.searchParams.get('status');
        const status = st && /^(ouvert|en_cours|resolu|ferme)$/.test(st) ? st : null;
        await db.audit('tickets_lus', { status }, who);
        return json(200, { ok: true, tickets: await db.adminTickets(status) });
      }
      if (path === '/v1/admin/tickets/reply' && method === 'POST') {
        const r = await readJson(req, 8192); if (!r.ok) return r.res;
        const id = String(r.body.id || ''); const reply = String(r.body.reply || '').trim(); const status = String(r.body.status || 'en_cours');
        if (!/^STY-[A-Z0-9]{6}$/.test(id) || !/^(ouvert|en_cours|resolu|ferme)$/.test(status) || reply.length < 2 || reply.length > 4000) return json(400, { error: 'reponse_invalide' });
        const ok = await db.adminReply(id, reply, status);
        let emailed = false;
        if (ok && env.mail && r.body.send_email === true) {
          const t = await db.getTicket(id);
          let to = t && typeof t.contact_email === 'string' ? t.contact_email : null;
          if (!to && t && typeof t.user_id === 'string') { const a2 = await db.getAccount(t.user_id); to = a2 ? a2.email : null; }
          if (to) emailed = await env.mail.send(to, 'STONY AI — réponse à votre message ' + id, reply + '\n\nVous pouvez aussi lire cette réponse dans STONY AI (page Dépannage, « Mes messages »).');
        }
        await db.audit('ticket_repondu', { id, status, emailed }, who);
        return json(ok ? 200 : 404, { ok, emailed });
      }
      if (path === '/v1/admin/stats' && method === 'GET') { await db.audit('stats', {}, who); return json(200, { ok: true, stats: await db.stats() }); }
      if (path === '/v1/admin/users' && method === 'GET') {
        const q0 = (url.searchParams.get('q') || '').trim().toLowerCase();
        const q = q0 && /^[a-z0-9@._+-]{1,60}$/.test(q0) ? q0 : null;
        await db.audit('utilisateurs_lus', { q: !!q }, who);
        const list = await db.adminUsers(q, offsetOf(url));
        return json(200, { ok: true, users: list.map((u) => ({ ...u, role: roleOf(u as unknown as AccountRow, env) })) });
      }
      if (path === '/v1/admin/users/disable' && method === 'POST') {
        const r = await readJson(req, 1024); if (!r.ok) return r.res;
        const uid = String(r.body.user_id || ''); const dis = r.body.disabled;
        if (!UUID_ANY.test(uid) || typeof dis !== 'boolean') return json(400, { error: 'demande_invalide' });
        const target = await db.getAccount(uid); if (!target) return json(404, { error: 'compte_inconnu' });
        if (uid === w.user.id || roleOf(target, env) === 'admin') return json(400, { error: 'impossible_sur_ce_compte' });
        await db.setAccount(uid, { disabled: dis });
        await db.audit(dis ? 'compte_desactive' : 'compte_reactive', { email: target.email }, who);
        return json(200, { ok: true });
      }
      if (path === '/v1/admin/pcs' && method === 'GET') { await db.audit('pc_lus', {}, who); return json(200, { ok: true, pcs: await db.adminPcs(offsetOf(url)) }); }
      if (path === '/v1/admin/staff' && method === 'GET') {
        const list = await db.staffList();
        const owner = normEmail(env.OWNER_EMAIL || '');
        return json(200, { ok: true, owner, staff: list.map((u) => ({ email: u.email, role: roleOf(u as unknown as AccountRow, env), disabled: u.disabled })) });
      }
      if (path === '/v1/admin/staff' && method === 'POST') {
        const r = await readJson(req, 1024); if (!r.ok) return r.res;
        const email = normEmail(r.body.email); const role = String(r.body.role || '');
        if (!email || !/^(support|user)$/.test(role)) return json(400, { error: 'demande_invalide' });
        const target = await db.accountByEmail(email);
        if (!target) return json(404, { error: 'compte_inconnu', text: 'Cette personne doit d abord se connecter une fois (appli ou tableau de bord).' });
        if (roleOf(target, env) === 'admin') return json(400, { error: 'impossible_sur_ce_compte' });
        await db.setAccount(target.user_id, { role });
        await db.audit('role_change', { email, role }, who);
        return json(200, { ok: true });
      }
      if (path === '/v1/admin/releases' && method === 'GET') {
        const list = await db.listReleases();
        return json(200, { ok: true, signing_key: !!env.RELEASE_PUBKEY, releases: list.sort((a, b) => cmpVer(b.version, a.version)).map((r) => { let m: Record<string, unknown> = {}; try { m = JSON.parse(new TextDecoder().decode(b64bytes(r.manifest_b64)!)); } catch { /* rien */ } return { version: r.version, channel: r.channel, rollout_pct: r.rollout_pct, paused: r.paused, paused_reason: r.paused_reason ?? null, created_at: r.created_at, size: m.size, url: m.url, notes_fr: m.notes_fr }; }) });
      }
      if (path === '/v1/admin/releases' && method === 'POST') {
        const r = await readJson(req, 20000); if (!r.ok) return r.res;
        const d = await decodeSigned(env, r.body.manifest_b64, r.body.signature, 12000);
        if (!d.ok) return json(d.error === 'cle_publication_absente' ? 503 : 400, { error: d.error });
        const m = checkManifest(d.obj); if (!m) return json(400, { error: 'manifeste_invalide' });
        const ok = await db.insertRelease({ version: m.version, channel: m.channel, manifest_b64: String(r.body.manifest_b64), signature: String(r.body.signature), rollout_pct: 0, paused: false });
        if (!ok) return json(409, { error: 'version_deja_publiee' });
        await db.audit('version_ajoutee', { version: m.version, channel: m.channel }, who);
        return json(201, { ok: true, version: m.version, channel: m.channel, rollout_pct: 0 });
      }
      if (path === '/v1/admin/releases/rollout' && method === 'POST') {
        const r = await readJson(req, 1024); if (!r.ok) return r.res;
        const v = String(r.body.version || ''); const pct = r.body.rollout_pct; const pa = r.body.paused;
        if (!SEMVER.test(v) || (pct !== undefined && (!Number.isInteger(pct) || (pct as number) < 0 || (pct as number) > 100)) || (pa !== undefined && typeof pa !== 'boolean')) return json(400, { error: 'demande_invalide' });
        const f: Record<string, unknown> = {}; if (pct !== undefined) f.rollout_pct = pct; if (pa !== undefined) { f.paused = pa; f.paused_reason = pa ? 'Pause manuelle' : null; }
        const ok = await db.setRelease(v, f);
        await db.audit('deploiement', { version: v, ...f }, who);
        return json(ok ? 200 : 404, { ok });
      }
      if (path === '/v1/admin/config' && method === 'GET') return json(200, { ok: true, config: await db.getConfig() });
      if (path === '/v1/admin/config' && method === 'POST') {
        const r = await readJson(req, 4096); if (!r.ok) return r.res;
        const key = String(r.body.key || ''); const val = r.body.value;
        if (!/^(repairs_off|fixes_off)$/.test(key) || !Array.isArray(val) || val.length > 50 || !val.every((x) => typeof x === 'string' && SLUG.test(x))) return json(400, { error: 'demande_invalide' });
        await db.setConfig(key, [...new Set(val as string[])]);
        await db.audit('reglage_a_distance', { key, value: val }, who);
        return json(200, { ok: true });
      }
      if (path === '/v1/admin/announcements' && method === 'GET') return json(200, { ok: true, announcements: await db.listAnnouncements(false) });
      if (path === '/v1/admin/announcements' && method === 'POST') {
        const r = await readJson(req, 4096); if (!r.ok) return r.res;
        const b = r.body; const title = String(b.title || '').trim(); const body = String(b.body || '').trim();
        const lang = b.lang ? String(b.lang) : null; const minv = b.min_version ? String(b.min_version) : null; const maxv = b.max_version ? String(b.max_version) : null;
        const days = b.expires_days === undefined || b.expires_days === null ? null : Number(b.expires_days);
        if (title.length < 3 || title.length > 80 || body.length < 3 || body.length > 600 || (lang && !V.lang(lang)) || (minv && !SEMVER.test(minv)) || (maxv && !SEMVER.test(maxv)) || (days !== null && (!Number.isInteger(days) || days < 1 || days > 365))) return json(400, { error: 'annonce_invalide' });
        if (/https?:\/\/|www\./i.test(title + ' ' + body)) return json(400, { error: 'pas_de_lien', text: 'Pas de lien dans une annonce (protection contre l hameçonnage).' });
        const id = await db.insertAnnouncement({ title, body, lang, min_version: minv, max_version: maxv, expires_at: days ? new Date(now.getTime() + days * 86400000).toISOString() : null });
        await db.audit('annonce_publiee', { id, lang }, who);
        return json(201, { ok: true, id });
      }
      if (path === '/v1/admin/announcements/off' && method === 'POST') {
        const r = await readJson(req, 512); if (!r.ok) return r.res;
        const id = Number(r.body.id); if (!Number.isInteger(id) || id < 1) return json(400, { error: 'demande_invalide' });
        const ok = await db.setAnnouncement(id, { active: false });
        await db.audit('annonce_retiree', { id }, who);
        return json(ok ? 200 : 404, { ok });
      }
      if (path === '/v1/admin/kb' && method === 'GET') { const kb = await db.latestKb(); return json(200, { ok: true, version: kb ? kb.version : 0, created_at: kb ? kb.created_at : null }); }
      if (path === '/v1/admin/kb' && method === 'POST') {
        const r = await readJson(req, 720000); if (!r.ok) return r.res;
        const d = await decodeSigned(env, r.body.pack_b64, r.body.signature, 700000);
        if (!d.ok) return json(d.error === 'cle_publication_absente' ? 503 : 400, { error: d.error });
        const o = d.obj as Record<string, unknown>;
        if (!o || typeof o !== 'object' || !Number.isInteger(o.version) || (o.version as number) < 1 || !Array.isArray(o.fiches) || o.fiches.length > 300) return json(400, { error: 'pack_invalide' });
        const last = await db.latestKb();
        if (last && (o.version as number) <= last.version) return json(409, { error: 'version_trop_ancienne', current: last.version });
        await db.insertKb({ version: o.version as number, pack_b64: String(r.body.pack_b64), signature: String(r.body.signature) });
        await db.audit('fiches_publiees', { version: o.version, fiches: (o.fiches as unknown[]).length }, who);
        return json(201, { ok: true, version: o.version });
      }
      if (path === '/v1/admin/audit' && method === 'GET') return json(200, { ok: true, audit: await db.adminAudit(offsetOf(url)) });
      return json(404, { error: 'inconnu' });
    }

    // --- Tout le reste : une installation connue, avec sa clé ---
    const au = await authInstall(req, db, env); if (!au.ok) return au.res;
    const inst = au.inst;

    if (path === '/v1/install/update' && method === 'POST') {
      if (!(await db.rateHit('upd:' + inst.id, 3600, 20))) return json(429, { error: 'trop_de_demandes' });
      const r = await readJson(req, 2048); if (!r.ok) return r.res;
      const b = r.body; const f: Record<string, unknown> = { last_seen: now.toISOString() };
      if (b.consent !== undefined) { if (!/^(support|stats|stats_crash)$/.test(String(b.consent))) return json(400, { error: 'consentement_invalide' }); f.consent = String(b.consent); }
      if (V.ver(b.version)) f.version = b.version;
      if (V.lang(b.lang)) f.lang = b.lang;
      if (typeof b.country === 'string' && /^[A-Z]{2}$/.test(b.country)) f.country = b.country;
      await db.updateInstall(inst.id, f);
      return json(200, { ok: true });
    }

    if (path === '/v1/events' && method === 'POST') {
      if (!/^stats/.test(inst.consent)) return json(403, { error: 'pas_de_consentement' });
      if (!(await db.rateHit('ev:' + inst.id, 3600, 30))) return json(429, { error: 'trop_de_demandes' });
      const r = await readJson(req, LIMITS.body); if (!r.ok) return r.res;
      const list = Array.isArray(r.body.events) ? r.body.events : null;
      if (!list || list.length > LIMITS.events) return json(400, { error: 'liste_invalide', max: LIMITS.events });
      const rows = []; let rejected = 0;
      for (const e of list) { const c = cleanEvent(e, now); if (c) rows.push({ install_id: inst.id, ...c }); else rejected++; }
      if (rows.length) await db.insertEvents(rows);
      await db.updateInstall(inst.id, { last_seen: now.toISOString() });
      return json(200, { ok: true, accepted: rows.length, rejected });
    }

    if (path === '/v1/crash' && method === 'POST') {
      if (inst.consent !== 'stats_crash') return json(403, { error: 'pas_de_consentement' });
      if (!(await db.rateHit('cr:' + inst.id, 3600, 30))) return json(429, { error: 'trop_de_demandes' });
      const r = await readJson(req, LIMITS.body); if (!r.ok) return r.res;
      const list = Array.isArray(r.body.crashes) ? r.body.crashes : null;
      if (!list || list.length > LIMITS.crashes) return json(400, { error: 'liste_invalide', max: LIMITS.crashes });
      const rows = [];
      for (const c of list) {
        if (!c || typeof c !== 'object') continue;
        const o = c as Record<string, unknown>;
        const kind = String(o.kind || ''); if (!/^[a-z0-9_:-]{1,40}$/.test(kind)) continue;
        const count = Number.isInteger(o.count) ? Math.min(100000, Math.max(1, Number(o.count))) : 1;
        rows.push({ install_id: inst.id, version: V.ver(o.version) ? String(o.version) : null, kind, place: scrub(o.place, 120), message: scrub(o.message, 1000), count });
      }
      if (rows.length) await db.insertCrashes(rows);
      return json(200, { ok: true, accepted: rows.length });
    }

    if (path === '/v1/tickets' && method === 'POST') {
      if (!(await db.rateHit('tk:' + inst.id, 86400, 5))) return json(429, { error: 'trop_de_tickets' });
      const r = await readJson(req, LIMITS.ticketBody); if (!r.ok) return r.res;
      const b = r.body;
      const subject = String(b.subject || '').trim(); const message = String(b.message || '').trim();
      if (subject.length < 3 || subject.length > 120 || message.length < 3 || message.length > 4000) return json(400, { error: 'ticket_invalide' });
      let email: string | null = null;
      if (b.contact_email) { email = String(b.contact_email).trim(); if (email.length > 200 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return json(400, { error: 'email_invalide' }); }
      const row = { id: ticketId(), install_id: inst.id, subject, message, report: scrub(b.report, 20000), contact_email: email, lang: V.lang(b.lang) ? String(b.lang) : null, user_id: await db.linkOf(inst.id) };
      await db.insertTicket(row);
      return json(201, { ok: true, ticket_id: row.id, status: 'ouvert' });
    }

    if (path === '/v1/tickets' && method === 'GET') {
      if (!(await db.rateHit('tkl:' + inst.id, 3600, 60))) return json(429, { error: 'trop_de_demandes' });
      return json(200, { ok: true, tickets: await db.listTickets(inst.id) });
    }

    if (path === '/v1/forget' && method === 'POST') {
      if (!(await db.rateHit('fg:' + inst.id, 3600, 5))) return json(429, { error: 'trop_de_demandes' });
      const n = await db.forget(inst.id);
      return json(200, { ok: true, deleted: n });
    }

    return json(404, { error: 'inconnu' });
  } catch (_e) {
    return json(500, { error: 'erreur_serveur' });
  }
}
