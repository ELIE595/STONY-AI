// STONY AI — envoi facultatif des réponses par e-mail avec Resend (1.7.0).
// Désactivé tant que les secrets RESEND_API_KEY et STONY_MAIL_FROM ne sont pas réglés : la réponse reste visible dans l'appli.
import type { Mailer } from './core.ts';

export function resendMailer(apiKey: string, from: string): Mailer | null {
  if (!apiKey || !from) return null;
  return {
    async send(to, subject, text) {
      try {
        const r = await fetch('https://api.resend.com/emails', { method: 'POST', headers: { authorization: 'Bearer ' + apiKey, 'content-type': 'application/json' }, body: JSON.stringify({ from, to: [to], subject, text }) });
        return r.ok;
      } catch { return false; }
    },
  };
}
