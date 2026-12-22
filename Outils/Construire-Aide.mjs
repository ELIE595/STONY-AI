// STONY AI — construit le centre d'aide public (docs/aide.html) à partir de la base de connaissances de l'appli.
// Lancer depuis le dossier de STONY AI : node Outils/Construire-Aide.mjs
// Entrées : kb/windows-kb.json (fiches en 5 langues) et kb/outils-libelles.json (noms des outils de l'appli).
// Sortie : docs/aide.html, une seule page, sans aucun fichier ni service extérieur (rien n'est chargé d'ailleurs).
import { readFileSync, writeFileSync, realpathSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
// 1.10.0 : 5 langues, dans cet ordre : français, anglais, espagnol, arabe, swahili.
export const LANGS = ['fr', 'en', 'es', 'ar', 'sw'];
export const CATS = {
  lenteur: ['Lenteur', 'Slowness', 'Lentitud', 'البطء', 'Polepole'], demarrage: ['Démarrage', 'Startup', 'Arranque', 'بدء التشغيل', 'Kuwasha'], stockage: ['Espace disque', 'Disk space', 'Espacio en disco', 'مساحة القرص', 'Nafasi ya diski'], reseau: ['Internet et Wi-Fi', 'Internet and Wi-Fi', 'Internet y Wi-Fi', 'الإنترنت والواي فاي', 'Intaneti na Wi-Fi'],
  securite: ['Sécurité', 'Security', 'Seguridad', 'الأمان', 'Usalama'], applications: ['Programmes', 'Apps', 'Programas', 'البرامج', 'Programu'], affichage: ['Écran', 'Display', 'Pantalla', 'الشاشة', 'Skrini'], son: ['Son', 'Sound', 'Sonido', 'الصوت', 'Sauti'], plantages: ['Plantages', 'Crashes', 'Bloqueos', 'الأعطال', 'Kuanguka'],
  fichiers: ['Fichiers', 'Files', 'Archivos', 'الملفات', 'Faili'], peripheriques: ['Périphériques', 'Devices', 'Dispositivos', 'الأجهزة', 'Vifaa'], miseajour: ['Mises à jour', 'Updates', 'Actualizaciones', 'التحديثات', 'Masasisho'], imprimante: ['Imprimante', 'Printer', 'Impresora', 'الطابعة', 'Printa'],
  clavier: ['Clavier et souris', 'Keyboard and mouse', 'Teclado y ratón', 'لوحة المفاتيح والفأرة', 'Kibodi na kipanya'], batterie: ['Batterie', 'Battery', 'Batería', 'البطارية', 'Betri'], comptes: ['Comptes et connexion', 'Accounts and sign-in', 'Cuentas e inicio de sesión', 'الحسابات وتسجيل الدخول', 'Akaunti na kuingia'],
};
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const jsonForScript = (o) => JSON.stringify(o).replace(/</g, '\\u003c').replace(/>/g, '\\u003e').replace(/&/g, '\\u0026').replace(/\u2028/g, '\\u2028').replace(/\u2029/g, '\\u2029');

// ui : dictionnaires de l'appli { es: {...}, ar: {...}, sw: {...} } (clé = libellé français) pour traduire les noms d'outils.
export function build(kb, tools, today, ui = {}) {
  const part = (x, d) => (x && x.t ? { t: x.t, k: x.k || [], s: x.s || [] } : d);
  const tl = (t, l) => (l === 'fr' ? tools[t].fr : l === 'en' ? (tools[t].en || tools[t].fr) : ((ui[l] && ui[l][tools[t].fr]) || tools[t].en || tools[t].fr));
  const fiches = kb.filter((e) => e && e.id && e.fr && e.en && CATS[e.cat]).map((e) => {
    const en = part(e.en);
    return {
      id: e.id, cat: e.cat, fr: part(e.fr), en, es: part(e.es, en), ar: part(e.ar, en), sw: part(e.sw, en),
      tools: (e.tools || []).filter((t) => tools[t] && tools[t].fr).map((t) => Object.fromEntries(LANGS.map((l) => [l, tl(t, l)]))),
    };
  });
  // Version lisible sans JavaScript (et par les moteurs de recherche) : toutes les fiches en français.
  const noscript = Object.keys(CATS).map((c) => {
    const list = fiches.filter((f) => f.cat === c); if (!list.length) return '';
    return `<h2>${esc(CATS[c][0])}</h2>` + list.map((f) => `<article id="${esc(f.id)}"><h3>${esc(f.fr.t)}</h3><ol>${f.fr.s.map((s) => `<li>${esc(s)}</li>`).join('')}</ol></article>`).join('');
  }).join('');
  const faq = { '@context': 'https://schema.org', '@type': 'FAQPage', mainEntity: fiches.slice(0, 60).map((f) => ({ '@type': 'Question', name: f.fr.t, acceptedAnswer: { '@type': 'Answer', text: f.fr.s.join(' ') } })) };
  return `<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:; base-uri 'none'; form-action 'none'">
<title>Centre d'aide STONY AI — résoudre les problèmes courants de Windows</title>
<meta name="description" content="${fiches.length} fiches simples pour résoudre les pannes courantes de Windows : PC lent, Wi-Fi, imprimante, son, écran, mises à jour, plantages. Gratuit, en français, anglais, espagnol, arabe et swahili.">
<link rel="canonical" href="https://elie595.github.io/STONY-AI/aide.html">
<script type="application/ld+json">${jsonForScript(faq)}</script>
<style>
:root{--bg:#f6f7f9;--card:#fff;--ink:#1b2430;--mute:#5d6676;--line:#dde1e7;--acc:#2a5c9a;--chip:#eef2f8}
@media (prefers-color-scheme:dark){:root{--bg:#12151b;--card:#1b2029;--ink:#e8ebf0;--mute:#9aa3b2;--line:#2c3340;--acc:#8fb8f0;--chip:#232a36}}
[hidden]{display:none!important}*{box-sizing:border-box}
body{margin:0;font:16px/1.6 "Segoe UI",system-ui,Arial,sans-serif;background:var(--bg);color:var(--ink)}
header{background:var(--card);border-bottom:1px solid var(--line)}
.wrap{max-width:960px;margin:0 auto;padding:0 18px}
.top{display:flex;justify-content:space-between;align-items:center;gap:12px;padding:14px 18px;flex-wrap:wrap}
.brand{font-weight:700;font-size:18px;color:var(--ink);text-decoration:none}
.lang button{font:inherit;background:transparent;border:1px solid var(--line);color:var(--ink);border-radius:8px;padding:4px 10px;cursor:pointer}
.lang button[aria-pressed=true]{background:var(--acc);border-color:var(--acc);color:#fff}
h1{font-size:28px;line-height:1.25;margin:18px 0 6px}
.lead{color:var(--mute);margin:0 0 16px}
#q{width:100%;font:inherit;padding:12px 14px;border:1px solid var(--line);border-radius:10px;background:var(--card);color:var(--ink)}
#q:focus,button:focus-visible,a:focus-visible{outline:3px solid var(--acc);outline-offset:2px}
.chips{display:flex;gap:6px;flex-wrap:wrap;margin:12px 0 4px}
.chips button{font:inherit;font-size:14px;background:var(--chip);border:1px solid var(--line);color:var(--ink);border-radius:99px;padding:4px 12px;cursor:pointer}
.chips button[aria-pressed=true]{background:var(--acc);border-color:var(--acc);color:#fff}
#count{color:var(--mute);font-size:14px;margin:8px 0}
main{padding-bottom:40px}
.fiche{background:var(--card);border:1px solid var(--line);border-radius:12px;margin:10px 0}
.fiche summary{cursor:pointer;padding:12px 16px;font-weight:600;list-style:none;display:flex;justify-content:space-between;gap:10px}
.fiche summary::-webkit-details-marker{display:none}
.fiche summary .cat{font-weight:400;color:var(--mute);font-size:13px;white-space:nowrap}
.fiche .body{padding:0 16px 14px}
.fiche ol{margin:0 0 8px;padding-inline-start:22px}
[dir=rtl] body{font-family:"Segoe UI",Tahoma,Arial,sans-serif}.fiche li{margin:4px 0}
.tools{color:var(--mute);font-size:14px}
.cta{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:16px;margin:24px 0}
.cta a{color:var(--acc)}
footer{color:var(--mute);font-size:14px;border-top:1px solid var(--line);padding:16px 0 30px}
footer a{color:var(--acc)}
.empty{background:var(--card);border:1px dashed var(--line);border-radius:12px;padding:16px;color:var(--mute)}
</style>
</head>
<body>
<header><div class="wrap top"><a class="brand" href="#">STONY AI</a><div class="lang" role="group" aria-label="Langue / Language"><button id="l-fr" lang="fr" aria-pressed="true">Français</button> <button id="l-en" lang="en" aria-pressed="false">English</button> <button id="l-es" lang="es" aria-pressed="false">Español</button> <button id="l-ar" lang="ar" dir="rtl" aria-pressed="false">العربية</button> <button id="l-sw" lang="sw" aria-pressed="false">Kiswahili</button></div></div></header>
<div class="wrap">
<h1 id="t-h1">Centre d'aide STONY AI</h1>
<p class="lead" id="t-lead">Des solutions simples aux pannes courantes de Windows, expliquées étape par étape. Gratuit, sans compte.</p>
<label for="q" id="t-q" hidden>Rechercher</label>
<input id="q" type="search" autocomplete="off" placeholder="Décrivez le problème, par exemple : le Wi-Fi se coupe">
<div class="chips" id="chips" role="group" aria-label="Catégories"></div>
<p id="count" role="status" aria-live="polite"></p>
</div>
<main class="wrap" id="list"><noscript>${noscript}</noscript></main>
<div class="wrap">
<section class="cta"><b id="t-cta-h">Laissez STONY AI le faire pour vous</b><p id="t-cta" style="margin:6px 0 0">L'application gratuite STONY AI pour Windows trouve la cause, explique avec des mots simples et répare avec votre accord. Rien n'est envoyé sans votre accord.</p><p style="margin:8px 0 0"><a href="https://apps.microsoft.com/detail/9NMDBJ6BHFFJ" id="t-store" rel="noopener">Microsoft Store</a> · <a href="https://github.com/elie595/STONY-AI" rel="noopener">GitHub</a></p></section>
<footer><span id="t-upd">Mis à jour le ${esc(today)}</span> · ${fiches.length} <span id="t-fiches">fiches</span> · <a href="privacy.html" id="t-priv">Confidentialité</a> · <span id="t-contact">Contact</span> : <a href="mailto:eliestone27@gmail.com">eliestone27@gmail.com</a><br><span id="t-note">Ces conseils sont généraux. En cas de doute, faites une sauvegarde avant toute modification.</span></footer>
</div>
<script>
const F=${jsonForScript(fiches)};
const CATS=${jsonForScript(CATS)};
const TX={fr:{h1:"Centre d'aide STONY AI",lead:"Des solutions simples aux pannes courantes de Windows, expliquées étape par étape. Gratuit, sans compte.",ph:"Décrivez le problème, par exemple : le Wi-Fi se coupe",all:"Tout",n:(a,b)=>a===b?a+" fiches":a+" fiche(s) sur "+b,none:"Aucune fiche ne correspond. Essayez avec d'autres mots, ou posez la question à l'assistant de STONY AI.",tools:"Dans STONY AI :",ctah:"Laissez STONY AI le faire pour vous",cta:"L'application gratuite STONY AI pour Windows trouve la cause, explique avec des mots simples et répare avec votre accord. Rien n'est envoyé sans votre accord.",upd:"Mis à jour le",fiches:"fiches",priv:"Confidentialité",contact:"Contact",note:"Ces conseils sont généraux. En cas de doute, faites une sauvegarde avant toute modification.",q:"Rechercher",cats:"Catégories"},
en:{h1:"STONY AI help center",lead:"Simple fixes for common Windows problems, explained step by step. Free, no account.",ph:"Describe the problem, for example: the Wi-Fi keeps dropping",all:"All",n:(a,b)=>a===b?a+" cards":a+" of "+b+" cards",none:"No card matches. Try other words, or ask the STONY AI assistant.",tools:"In STONY AI:",ctah:"Let STONY AI do it for you",cta:"The free STONY AI app for Windows finds the cause, explains it in plain words and fixes it with your approval. Nothing is sent without your consent.",upd:"Updated on",fiches:"cards",priv:"Privacy",contact:"Contact",note:"This advice is general. If in doubt, make a backup before changing anything.",q:"Search",cats:"Categories"},
es:{h1:"Centro de ayuda de STONY AI",lead:"Soluciones sencillas a los problemas habituales de Windows, explicadas paso a paso. Gratis, sin cuenta.",ph:"Describe el problema, por ejemplo: el Wi-Fi se corta",all:"Todo",n:(a,b)=>a===b?a+" fichas":a+" de "+b+" fichas",none:"Ninguna ficha coincide. Prueba con otras palabras o pregunta al asistente de STONY AI.",tools:"En STONY AI:",ctah:"Deja que STONY AI lo haga por ti",cta:"La aplicación gratuita STONY AI para Windows encuentra la causa, la explica con palabras sencillas y la repara con tu permiso. No se envía nada sin tu consentimiento.",upd:"Actualizado el",fiches:"fichas",priv:"Privacidad",contact:"Contacto",note:"Estos consejos son generales. Si tienes dudas, haz una copia de seguridad antes de cambiar nada.",q:"Buscar",cats:"Categorías"},
ar:{h1:"مركز مساعدة STONY AI",lead:"حلول بسيطة لمشاكل Windows الشائعة، مشروحة خطوة بخطوة. مجاني، دون حساب.",ph:"صف المشكلة، مثلًا: الواي فاي ينقطع",all:"الكل",n:(a,b)=>a===b?a+" بطاقة":a+" من "+b+" بطاقة",none:"لا توجد بطاقة مطابقة. جرّب كلمات أخرى، أو اسأل مساعد STONY AI.",tools:"في STONY AI:",ctah:"دع STONY AI يقوم بذلك عنك",cta:"يجد تطبيق STONY AI المجاني لنظام Windows السبب، ويشرحه بكلمات بسيطة، ويصلحه بموافقتك. لا يُرسل شيء دون موافقتك.",upd:"آخر تحديث",fiches:"بطاقة",priv:"الخصوصية",contact:"اتصل بنا",note:"هذه نصائح عامة. إذا كنت مترددًا، احفظ نسخة احتياطية قبل أي تغيير.",q:"بحث",cats:"الفئات"},
sw:{h1:"Kituo cha msaada cha STONY AI",lead:"Suluhisho rahisi kwa matatizo ya kawaida ya Windows, yameelezwa hatua kwa hatua. Bure, bila akaunti.",ph:"Eleza tatizo, kwa mfano: Wi-Fi inakatika",all:"Zote",n:(a,b)=>a===b?"Maelezo "+a:a+" kati ya maelezo "+b,none:"Hakuna maelezo yanayolingana. Jaribu maneno mengine, au muulize msaidizi wa STONY AI.",tools:"Ndani ya STONY AI:",ctah:"Acha STONY AI ikufanyie",cta:"Programu ya bure ya STONY AI kwa Windows inapata sababu, inaieleza kwa maneno rahisi na inairekebisha kwa idhini yako. Hakuna kinachotumwa bila ridhaa yako.",upd:"Imesasishwa",fiches:"maelezo",priv:"Faragha",contact:"Mawasiliano",note:"Ushauri huu ni wa jumla. Ukiwa na shaka, hifadhi nakala kabla ya kubadilisha chochote.",q:"Tafuta",cats:"Aina"}};
const LANGS=${jsonForScript(LANGS)};const LI={fr:0,en:1,es:2,ar:3,sw:4};
const TITLES={fr:"Centre d'aide STONY AI — résoudre les problèmes courants de Windows",en:"STONY AI help center — fix common Windows problems",es:"Centro de ayuda de STONY AI — resolver los problemas habituales de Windows",ar:"مركز مساعدة STONY AI — حل مشاكل Windows الشائعة",sw:"Kituo cha msaada cha STONY AI — kutatua matatizo ya kawaida ya Windows"};
const pick=v=>{const x=String(v||'').slice(0,2).toLowerCase();return LANGS.includes(x)?x:''};
const QP=new URLSearchParams(location.search).get('lang');let L=pick(QP)||pick(navigator.language)||'en';let CAT='';
const $=id=>document.getElementById(id);
const norm=s=>String(s||'').toLowerCase().normalize('NFD').replace(/\\p{M}/gu,'').replace(/\\u0629/g,'\\u0647').replace(/\\u0649/g,'\\u064a').replace(/[^\\p{L}\\p{N}]+/gu,' ').trim();
const IDX=F.map(f=>{const r={f};for(const l of LANGS){r[l]=norm([f[l].t,...f[l].k,...f[l].s].join(' '));r['t'+l]=norm(f[l].t+' '+f[l].k.join(' '))}return r});
const STOP=new Set('le la les un une des de du d l et ou a au aux en mon ma mes ce cet cette qui que quoi pas ne plus est sont je j il elle on se sur pour par avec dans the a an of to is my it and or not in on for with does do el los las una y mi muy por para con na ya wa kwa ni yangu sana kwenye في من على لا هل'.split(' '));
function el(t,txt,c){const e=document.createElement(t);if(txt!=null)e.textContent=txt;if(c)e.className=c;return e}
function render(){const q=norm($('q').value);const words=q.split(' ').filter(w=>w&&!STOP.has(w));const T=TX[L];
 let rows=IDX.filter(r=>!CAT||r.f.cat===CAT).map(r=>{if(!words.length)return {r,s:1};let s=0;for(const w of words){if(r['t'+L].includes(w))s+=3;else if(r[L].includes(w))s+=1;else if(w.length>4&&r[L].includes(w.slice(0,w.length-1)))s+=1}return {r,s}}).filter(x=>x.s>0);
 if(words.length)rows.sort((a,b)=>b.s-a.s);
 const list=$('list');list.replaceChildren();
 if(!rows.length){list.appendChild(el('div',T.none,'empty'))}
 for(const {r} of rows.slice(0,words.length?40:400)){const f=r.f,x=f[L];const d=el('details','', 'fiche');d.id=f.id;const s=el('summary');s.appendChild(el('span',x.t));s.appendChild(el('span',CATS[f.cat][LI[L]],'cat'));d.appendChild(s);const b=el('div','','body');const ol=el('ol');x.s.forEach(t=>ol.appendChild(el('li',t)));b.appendChild(ol);if(f.tools.length){b.appendChild(el('div',T.tools+' '+f.tools.map(t=>(L==='fr'||L==='ar')?'« '+t[L]+' »':'“'+t[L]+'”').join(L==='ar'?'، ':', '),'tools'))}d.appendChild(b);list.appendChild(d)}
 $('count').textContent=T.n(rows.length,F.length);
 if(location.hash){const t=document.getElementById(decodeURIComponent(location.hash.slice(1)));if(t&&t.tagName==='DETAILS'){t.open=true}}}
function chips(){const c=$('chips');c.replaceChildren();c.setAttribute('aria-label',TX[L].cats);const mk=(k,lab,n)=>{const b=el('button',lab+(n?' ('+n+')':''));b.setAttribute('aria-pressed',String(CAT===k));b.onclick=()=>{CAT=k;chips();render()};c.appendChild(b)};mk('',TX[L].all,0);Object.keys(CATS).forEach(k=>{const n=F.filter(f=>f.cat===k).length;if(n)mk(k,CATS[k][LI[L]],n)})}
function setLang(l){L=l;const T=TX[L];document.documentElement.lang=L;document.documentElement.dir=L==='ar'?'rtl':'ltr';LANGS.forEach(x=>$('l-'+x).setAttribute('aria-pressed',String(L===x)));
 $('t-h1').textContent=T.h1;$('t-lead').textContent=T.lead;$('q').placeholder=T.ph;$('t-q').textContent=T.q;$('t-cta-h').textContent=T.ctah;$('t-cta').textContent=T.cta;$('t-upd').textContent=T.upd+' ${esc(today)}';$('t-fiches').textContent=T.fiches;$('t-priv').textContent=T.priv;$('t-contact').textContent=T.contact;$('t-note').textContent=T.note;
 document.title=TITLES[L];chips();render()}
LANGS.forEach(x=>{$('l-'+x).onclick=()=>setLang(x)});$('q').addEventListener('input',render);window.addEventListener('hashchange',render);
setLang(L);
</script>
</body>
</html>
`;
}

function isMain() { try { return !!process.argv[1] && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url)); } catch { return false; } }
if (isMain()) {
  const kb = JSON.parse(readFileSync(join(root, 'kb', 'windows-kb.json'), 'utf8').replace(/^\uFEFF/, ''));
  const tools = JSON.parse(readFileSync(join(root, 'kb', 'outils-libelles.json'), 'utf8').replace(/^\uFEFF/, ''));
  const today = new Date().toISOString().slice(0, 10);
  // Noms d'outils en espagnol, arabe et swahili : repris des dictionnaires de l'appli (ui/index.html).
  const ui = {};
  try {
    const h = readFileSync(join(root, 'ui', 'index.html'), 'utf8');
    for (const [l, n] of [['es', 'ES'], ['ar', 'AR'], ['sw', 'SW']]) { const m = h.match(new RegExp('const I18N_' + n + '=(\\{.*?\\});const I18N_' + n + '_N', 's')); if (m) ui[l] = JSON.parse(m[1]); }
  } catch { /* sans dictionnaire : noms d'outils en anglais */ }
  const html = build(kb, tools, today, ui);
  writeFileSync(join(root, 'docs', 'aide.html'), html);
  console.log('Centre d aide construit : docs/aide.html (' + kb.length + ' fiches, ' + Math.round(html.length / 1024) + ' Ko). Mettez ce fichier en ligne à côté de privacy.html.');
}
