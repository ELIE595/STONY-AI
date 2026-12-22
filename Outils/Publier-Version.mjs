// STONY AI — outil de publication (1.8.0). À lancer sur le PC de l'éditeur seulement, avec Node.js 22 ou plus récent.
//
// La clé PRIVÉE de publication reste sur ce PC (par défaut : Documents\STONY-AI-cle-publication). Elle signe :
//   * chaque nouvelle version (le fichier STONY-AI-<version>-complet.zip publié sur GitHub Releases) ;
//   * chaque pack de fiches d'aide envoyé à distance.
// La clé PUBLIQUE est mise dans le serveur (secret STONY_RELEASE_PUBKEY) et dans l'appli ($StonyReleaseKey) :
// même si le serveur était piraté, l'appli refuserait toute version qui n'est pas signée avec votre clé privée.
//
// Commandes :
//   node Outils/Publier-Version.mjs cle
//   node Outils/Publier-Version.mjs cle-publique
//   node Outils/Publier-Version.mjs version <chemin du zip> --url <adresse https du zip> [--canal stable|beta] [--notes-fr "…"] [--notes-en "…"] [--min 1.6.0]
//   node Outils/Publier-Version.mjs fiches <fichier de fiches .json> --numero <n>
// Option commune : --cle <dossier de la clé>
import { generateKeyPairSync, createPrivateKey, createHash, sign as nodeSign } from 'node:crypto';
import { readFileSync, writeFileSync, existsSync, mkdirSync, statSync, realpathSync } from 'node:fs';
import { join, dirname, basename } from 'node:path';
import { homedir } from 'node:os';
import { fileURLToPath } from 'node:url';

const b64u = (s) => Buffer.from(s.replace(/-/g, '+').replace(/_/g, '/'), 'base64');

export function newKey() {
  const { privateKey, publicKey } = generateKeyPairSync('ec', { namedCurve: 'P-256' });
  return { privateJwk: privateKey.export({ format: 'jwk' }), publicB64: publicB64(publicKey.export({ format: 'jwk' })) };
}
export function publicB64(jwk) { return Buffer.concat([b64u(jwk.x), b64u(jwk.y)]).toString('base64'); }
// Signature ECDSA P-256 / SHA-256 au format brut r||s (64 octets), celui que lisent WebCrypto et .NET.
export function signBytes(privateJwk, bytes) {
  const key = createPrivateKey({ key: privateJwk, format: 'jwk' });
  return nodeSign('sha256', bytes, { key, dsaEncoding: 'ieee-p1363' }).toString('base64');
}
export function buildManifest({ version, channel, url, sha256, size, notesFr, notesEn, minVersion, publishedAt }) {
  const m = { version, channel, url, sha256, size, notes_fr: notesFr || '', notes_en: notesEn || '', published_at: publishedAt || new Date().toISOString() };
  if (minVersion) m.min_version = minVersion;
  return m;
}
export function signJson(privateJwk, obj) {
  const text = JSON.stringify(obj);
  const bytes = Buffer.from(text, 'utf8');
  return { b64: bytes.toString('base64'), signature: signBytes(privateJwk, bytes) };
}

function arg(name, def) { const i = process.argv.indexOf('--' + name); return i > 0 ? process.argv[i + 1] : def; }
function keyDir() { return arg('cle', join(homedir(), 'Documents', 'STONY-AI-cle-publication')); }
function loadKey() {
  const f = join(keyDir(), 'cle-privee.json');
  if (!existsSync(f)) { console.error('Clé introuvable : ' + f + '\nCréez-la d abord : node Outils/Publier-Version.mjs cle'); process.exit(1); }
  return JSON.parse(readFileSync(f, 'utf8'));
}
function main() {
  const cmd = process.argv[2];
  if (cmd === 'cle') {
    const dir = keyDir(); const f = join(dir, 'cle-privee.json');
    if (existsSync(f)) { console.error('Une clé existe déjà ici : ' + f + '\nNe la remplacez pas : les PC refuseraient vos prochaines versions.'); process.exit(1); }
    mkdirSync(dir, { recursive: true });
    const k = newKey();
    writeFileSync(f, JSON.stringify(k.privateJwk), { mode: 0o600 });
    writeFileSync(join(dir, 'cle-publique.txt'), k.publicB64 + '\n');
    console.log('Clé créée dans : ' + dir);
    console.log('GARDEZ cle-privee.json en lieu sûr (copie sur une clé USB rangée). Ne l envoyez à personne, jamais sur GitHub.');
    console.log('\nClé PUBLIQUE (à mettre dans Supabase et à m envoyer pour l appli) :\n' + k.publicB64);
    return;
  }
  if (cmd === 'cle-publique') { const p = join(keyDir(), 'cle-publique.txt'); console.log(existsSync(p) ? readFileSync(p, 'utf8').trim() : publicB64(loadKey())); return; }
  if (cmd === 'version') {
    const zip = process.argv[3]; const url = arg('url');
    if (!zip || !existsSync(zip) || !url) { console.error('Usage : node Outils/Publier-Version.mjs version <zip> --url <adresse https du zip> [--canal stable|beta] [--notes-fr "…"] [--notes-en "…"]'); process.exit(1); }
    const m0 = /^STONY-AI-(\d+\.\d+\.\d+)-complet\.zip$/.exec(basename(zip));
    if (!m0) { console.error('Le fichier doit s appeler STONY-AI-<version>-complet.zip'); process.exit(1); }
    if (!url.startsWith('https://') || !url.endsWith('/' + basename(zip))) { console.error('L adresse doit être en https:// et finir par /' + basename(zip)); process.exit(1); }
    const channel = arg('canal', 'stable'); if (!/^(stable|beta)$/.test(channel)) { console.error('Canal : stable ou beta'); process.exit(1); }
    const bytes = readFileSync(zip);
    const man = buildManifest({ version: m0[1], channel, url, sha256: createHash('sha256').update(bytes).digest('hex'), size: statSync(zip).size, notesFr: arg('notes-fr', ''), notesEn: arg('notes-en', ''), minVersion: arg('min') });
    const s = signJson(loadKey(), man);
    const out = join(dirname(zip), 'publication-' + m0[1] + '.json');
    writeFileSync(out, JSON.stringify({ manifest_b64: s.b64, signature: s.signature }, null, 1));
    console.log('Publication signée : ' + out);
    console.log('Version ' + man.version + ' (' + channel + '), ' + (man.size / 1048576).toFixed(1) + ' Mo, empreinte ' + man.sha256.slice(0, 16) + '…');
    console.log('Ensuite : espace admin > Versions > « Ajouter une version signée » et choisissez ce fichier.');
    return;
  }
  if (cmd === 'fiches') {
    const f = process.argv[3]; const n = Number(arg('numero'));
    if (!f || !existsSync(f) || !Number.isInteger(n) || n < 1) { console.error('Usage : node Outils/Publier-Version.mjs fiches <fichier .json> --numero <n> (n plus grand que le précédent)'); process.exit(1); }
    const fiches = JSON.parse(readFileSync(f, 'utf8').replace(/^﻿/, ''));
    if (!Array.isArray(fiches)) { console.error('Le fichier doit contenir une liste de fiches [ … ].'); process.exit(1); }
    const s = signJson(loadKey(), { version: n, fiches });
    const out = join(dirname(f), 'fiches-' + n + '-signees.json');
    writeFileSync(out, JSON.stringify({ pack_b64: s.b64, signature: s.signature }, null, 1));
    console.log('Pack de ' + fiches.length + ' fiche(s) signé : ' + out + '\nEnsuite : espace admin > Aide > « Envoyer un pack de fiches signé ».');
    return;
  }
  console.log('Commandes : cle | cle-publique | version <zip> --url … | fiches <fichier> --numero <n>   (voir l en-tête du fichier)');
}
function isMain() { try { return !!process.argv[1] && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url)); } catch { return false; } }
if (isMain()) main();
