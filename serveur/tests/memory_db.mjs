// STONY AI — fausse base en mémoire, mêmes règles que la vraie (pour les tests et le faux serveur).
export function memoryDb() {
  const s = { installs: new Map(), events: [], crashes: [], tickets: new Map(), rate: new Map(), audit: [], accounts: new Map(), links: new Map(), releases: new Map(), config: {}, ann: [], kb: [] };
  return {
    _s: s,
    async getInstall(id) { return s.installs.get(id) || null; },
    async createInstall(row) { s.installs.set(row.id, { ...row, created_at: new Date().toISOString(), last_seen: new Date().toISOString() }); },
    async updateInstall(id, f) { const r = s.installs.get(id); if (r) Object.assign(r, f); },
    async insertEvents(rows) { s.events.push(...rows); },
    async insertCrashes(rows) { s.crashes.push(...rows); },
    async insertTicket(row) { s.tickets.set(row.id, { user_id: null, ...row, status: 'ouvert', reply: null, created_at: new Date().toISOString(), updated_at: new Date().toISOString() }); },
    async listTickets(id) { return [...s.tickets.values()].filter((t) => t.install_id === id).map(({ id, subject, status, reply, created_at, updated_at }) => ({ id, subject, status, reply, created_at, updated_at })); },
    async forget(id) {
      const n = { events: s.events.filter((e) => e.install_id === id).length, crashes: s.crashes.filter((e) => e.install_id === id).length, tickets: [...s.tickets.values()].filter((t) => t.install_id === id).length };
      s.events = s.events.filter((e) => e.install_id !== id); s.crashes = s.crashes.filter((e) => e.install_id !== id);
      for (const [k, t] of s.tickets) if (t.install_id === id) s.tickets.delete(k);
      s.installs.delete(id); s.links.delete(id); return n;
    },
    async rateHit(bucket, windowS, max) {
      const now = Date.now(); const r = s.rate.get(bucket);
      if (!r || r.start < now - windowS * 1000) { s.rate.set(bucket, { start: now, hits: 1 }); return 1 <= max; }
      r.hits++; return r.hits <= max;
    },
    async stats() {
      const by = (k) => { const o = {}; for (const i of s.installs.values()) { const v = i[k] || '?'; o[v] = (o[v] || 0) + 1; } return o; };
      const pages = {}; for (const e of s.events) if (e.name === 'page_view') pages[e.props.page] = (pages[e.props.page] || 0) + 1;
      return { installs_total: s.installs.size, actifs_1j: s.installs.size, par_pays: by('country'), par_version: by('version'), pages_30j: pages, tickets_ouverts: [...s.tickets.values()].filter((t) => t.status === 'ouvert' || t.status === 'en_cours').length, plantages_7j: s.crashes.length };
    },
    async adminTickets(status) { return [...s.tickets.values()].filter((t) => !status || t.status === status); },
    async adminReply(id, reply, status) { const t = s.tickets.get(id); if (!t) return false; t.reply = reply; t.status = status; t.updated_at = new Date().toISOString(); return true; },
    async audit(action, detail, actor = null) { s.audit.push({ id: s.audit.length + 1, at: new Date().toISOString(), action, detail, actor }); },
    // --- Comptes (1.7.0) ---
    async getAccount(uid) { return s.accounts.get(uid) || null; },
    async accountByEmail(email) { return [...s.accounts.values()].find((a) => a.email === email) || null; },
    async upsertAccount(uid, email) {
      const now = new Date().toISOString(); let a = s.accounts.get(uid);
      if (a) { a.email = email; a.last_login = now; } else { a = { user_id: uid, email, role: 'user', disabled: false, created_at: now, last_login: now }; s.accounts.set(uid, a); }
      return a;
    },
    async setAccount(uid, f) { const a = s.accounts.get(uid); if (a) Object.assign(a, f); },
    async deleteAccount(uid) {
      const pcs = [...s.links.values()].filter((l) => l.user_id === uid).length;
      let tickets = 0; for (const [k, t] of s.tickets) if (t.user_id === uid) { s.tickets.delete(k); tickets++; }
      for (const [k, l] of s.links) if (l.user_id === uid) s.links.delete(k);
      s.accounts.delete(uid); return { pcs, tickets };
    },
    async linkOf(iid) { const l = s.links.get(iid); return l ? l.user_id : null; },
    async linkInstall(iid, uid, name) {
      s.links.set(iid, { install_id: iid, user_id: uid, pc_name: name, linked_at: new Date().toISOString() });
      for (const t of s.tickets.values()) if (t.install_id === iid && !t.user_id) t.user_id = uid;
    },
    async unlinkInstall(iid, uid) { const l = s.links.get(iid); if (!l || l.user_id !== uid) return false; s.links.delete(iid); return true; },
    async renameInstall(iid, uid, name) { const l = s.links.get(iid); if (!l || l.user_id !== uid) return false; l.pc_name = name; return true; },
    async accountPcs(uid) {
      return [...s.links.values()].filter((l) => l.user_id === uid).map((l) => { const i = s.installs.get(l.install_id) || {}; return { install_id: l.install_id, pc_name: l.pc_name, linked_at: l.linked_at, version: i.version || null, last_seen: i.last_seen || null, country: i.country || null }; });
    },
    async accountTickets(uid, full) {
      return [...s.tickets.values()].filter((t) => t.user_id === uid).map((t) => full ? { id: t.id, subject: t.subject, message: t.message, report: t.report, contact_email: t.contact_email, status: t.status, reply: t.reply, created_at: t.created_at, updated_at: t.updated_at } : { id: t.id, subject: t.subject, status: t.status, reply: t.reply, created_at: t.created_at, updated_at: t.updated_at });
    },
    async getTicket(id) { const t = s.tickets.get(id); return t ? { id: t.id, contact_email: t.contact_email, user_id: t.user_id, lang: t.lang } : null; },
    async adminUsers(q, offset) {
      return [...s.accounts.values()].filter((a) => !q || a.email.includes(q)).slice(offset, offset + 50).map((a) => ({ ...a, pcs: [...s.links.values()].filter((l) => l.user_id === a.user_id).length, tickets: [...s.tickets.values()].filter((t) => t.user_id === a.user_id).length }));
    },
    async adminPcs(offset) {
      return [...s.installs.values()].slice(offset, offset + 100).map((i) => ({ id: i.id.slice(0, 8), version: i.version, country: i.country, lang: i.lang, edition: i.edition, consent: i.consent, created_at: i.created_at, last_seen: i.last_seen, linked: s.links.has(i.id) }));
    },
    async staffList() { return [...s.accounts.values()].filter((a) => a.role === 'support' || a.role === 'admin'); },
    async adminAudit(offset) { return s.audit.slice().reverse().slice(offset, offset + 100); },
    // --- Versions, réglages, annonces, fiches (1.8.0) ---
    async listReleases() { return [...s.releases.values()].map((r) => ({ ...r })); },
    async insertRelease(row) { if (s.releases.has(row.version)) return false; s.releases.set(row.version, { ...row, paused_reason: null, created_at: new Date().toISOString() }); return true; },
    async setRelease(v, f) { const r = s.releases.get(v); if (!r) return false; Object.assign(r, f); return true; },
    async getConfig() { return { repairs_off: [], fixes_off: [], ...s.config }; },
    async setConfig(k, v) { s.config[k] = v; },
    async listAnnouncements(activeOnly) { return s.ann.filter((a) => !activeOnly || a.active).map((a) => ({ ...a })).reverse(); },
    async insertAnnouncement(row) { const id = s.ann.length + 1; s.ann.push({ id, active: true, created_at: new Date().toISOString(), ...row }); return id; },
    async setAnnouncement(id, f) { const a = s.ann.find((x) => x.id === id); if (!a) return false; Object.assign(a, f); return true; },
    async latestKb() { return s.kb.length ? { ...s.kb[s.kb.length - 1] } : null; },
    async insertKb(row) { s.kb.push({ ...row, created_at: new Date().toISOString() }); return true; },
  };
}

// Faux service de connexion : le « code » reçu par e-mail est gardé en mémoire (lisible par les tests).
export function memoryAuth() {
  const st = { codes: new Map(), users: new Map(), sessions: new Map(), refresh: new Map(), sent: [], deleted: [] };
  const rnd = () => Array.from(crypto.getRandomValues(new Uint8Array(24))).map((b) => b.toString(16).padStart(2, '0')).join('');
  const issue = (u) => { const at = 'at_' + rnd(); const rt = 'rt_' + rnd(); st.sessions.set(at, u); st.refresh.set(rt, u); return { access_token: at, refresh_token: rt, expires_in: 3600, user: u }; };
  return {
    _st: st,
    async sendCode(email) { const c = String(100000 + (crypto.getRandomValues(new Uint32Array(1))[0] % 900000)); st.codes.set(email, c); st.sent.push(email); return true; },
    async verifyCode(email, code) {
      if (st.codes.get(email) !== code) return null;
      st.codes.delete(email);
      let u = [...st.users.values()].find((x) => x.email === email);
      if (!u) { u = { id: crypto.randomUUID(), email }; st.users.set(u.id, u); }
      return issue(u);
    },
    async refresh(rt) { const u = st.refresh.get(rt); if (!u) return null; st.refresh.delete(rt); return issue(u); },
    async getUser(at) { return st.sessions.get(at) || null; },
    async signOut(at) { const u = st.sessions.get(at); if (u) for (const [k, v] of st.sessions) if (v === u) st.sessions.delete(k); },
    async deleteUser(id) { st.deleted.push(id); st.users.delete(id); for (const [k, v] of st.sessions) if (v.id === id) st.sessions.delete(k); },
  };
}
