// STONY AI — point d'entrée de la fonction Supabase « api ».
// Secrets à définir une fois (voir serveur/README.md) : STONY_ADMIN_TOKEN (32 caractères ou plus), STONY_IP_SALT,
// STONY_OWNER_EMAIL (l'adresse du propriétaire, seul administrateur), STONY_RELEASE_PUBKEY (clé PUBLIQUE de publication,
// 1.8.0). Facultatif : RESEND_API_KEY + STONY_MAIL_FROM.
// SUPABASE_URL, SUPABASE_ANON_KEY et SUPABASE_SERVICE_ROLE_KEY sont fournis par Supabase.
import { handle } from './core.ts';
import { supabaseDb } from './db_supabase.ts';
import { supabaseAuth } from './auth_supabase.ts';
import { resendMailer } from './mail_resend.ts';

const url = Deno.env.get('SUPABASE_URL') ?? '';
const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const db = supabaseDb(url, service);
const env = {
  ADMIN_TOKEN: Deno.env.get('STONY_ADMIN_TOKEN') ?? '',
  IP_SALT: Deno.env.get('STONY_IP_SALT') ?? '',
  OWNER_EMAIL: Deno.env.get('STONY_OWNER_EMAIL') ?? '',
  RELEASE_PUBKEY: Deno.env.get('STONY_RELEASE_PUBKEY') ?? '',
  MAX_INSTALLS_H: Number(Deno.env.get('STONY_MAX_INSTALLS_H') || NaN), MAX_CODES_H: Number(Deno.env.get('STONY_MAX_CODES_H') || NaN),
  auth: supabaseAuth(url, Deno.env.get('SUPABASE_ANON_KEY') ?? '', service),
  mail: resendMailer(Deno.env.get('RESEND_API_KEY') ?? '', Deno.env.get('STONY_MAIL_FROM') ?? ''),
};

Deno.serve((req: Request) => handle(req, db, env));
