// STONY AI — connexion par code e-mail avec Supabase Auth (1.7.0).
// La fonction appelle Supabase Auth pour l'utilisateur : l'appli ne connaît qu'une seule adresse (celle de la fonction).
// Réglage à faire une fois dans Supabase (voir serveur/README.md) : le modèle d'e-mail « Magic Link » doit contenir {{ .Token }}.
import type { Auth, AuthUser, Session } from './core.ts';

const UID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

export function supabaseAuth(baseUrl: string, publicKey: string, serviceKey: string): Auth {
  if (!baseUrl || !serviceKey) throw new Error('SUPABASE_URL ou SUPABASE_SERVICE_ROLE_KEY manquant');
  const root = baseUrl.replace(/\/+$/, '') + '/auth/v1';
  const pub = publicKey || serviceKey;
  async function post(path: string, body: unknown, bearer?: string): Promise<Response> {
    return await fetch(root + path, { method: 'POST', headers: { apikey: pub, 'content-type': 'application/json', ...(bearer ? { authorization: 'Bearer ' + bearer } : {}) }, body: JSON.stringify(body) });
  }
  function toSession(j: Record<string, unknown>): Session | null {
    const u = (j.user || {}) as Record<string, unknown>;
    if (typeof j.access_token !== 'string' || typeof j.refresh_token !== 'string' || typeof u.id !== 'string' || typeof u.email !== 'string') return null;
    return { access_token: j.access_token, refresh_token: j.refresh_token, expires_in: Number(j.expires_in) || 3600, user: { id: u.id, email: u.email } };
  }
  return {
    async sendCode(email) { const r = await post('/otp', { email, create_user: true }); return r.ok; },
    async verifyCode(email, code) {
      const r = await post('/verify', { type: 'email', email, token: code });
      if (!r.ok) return null;
      return toSession(await r.json());
    },
    async refresh(rt) {
      const r = await post('/token?grant_type=refresh_token', { refresh_token: rt });
      if (!r.ok) return null;
      return toSession(await r.json());
    },
    async getUser(at): Promise<AuthUser | null> {
      const r = await fetch(root + '/user', { headers: { apikey: pub, authorization: 'Bearer ' + at } });
      if (!r.ok) return null;
      const j = await r.json() as Record<string, unknown>;
      return typeof j.id === 'string' && typeof j.email === 'string' ? { id: j.id, email: j.email } : null;
    },
    async signOut(at) { try { await post('/logout?scope=global', {}, at); } catch { /* rien */ } },
    async deleteUser(id) {
      if (!UID.test(id)) return;
      const r = await fetch(root + '/admin/users/' + id, { method: 'DELETE', headers: { apikey: serviceKey, authorization: 'Bearer ' + serviceKey } });
      if (!r.ok && r.status !== 404) throw new Error('suppression du compte de connexion : ' + r.status);
    },
  };
}
