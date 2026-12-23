# Serveur STONY AI (Supabase) — guide pas à pas

Ce dossier contient le « cerveau en ligne » de STONY AI :
- il compte les installations (sans nom, sans e-mail) ;
- il reçoit les statistiques et les rapports de plantage **seulement si l'utilisateur a dit oui** ;
- il reçoit les messages « Signaler un problème » et vous permet d'y répondre ;
- il efface tout ce qui concerne un PC quand l'utilisateur clique « Supprimer mes données » ;
- (1.7.0) il gère les **comptes facultatifs** : connexion par code reçu par e-mail, liste des PC liés, export et suppression du compte ;
- (1.7.0) il donne accès à **l'espace admin** : vous (administrateur) et, si vous voulez, une ou deux personnes « support » qui répondent aux messages ;
- (1.8.0) il distribue les **mises à jour signées** (déploiement progressif, bêta, pause automatique), les **messages de l'équipe**, les **réglages de sécurité à distance** et les **fiches d'aide** nouvelles.

Tant que vous n'avez pas fait ce guide, STONY AI n'envoie **rien du tout** (l'adresse du serveur est vide dans l'application).

Durée : environ 30 minutes. Coût : 0 € avec l'offre gratuite de Supabase.

---

## Ce qu'il vous faut

1. Un ordinateur avec **Node.js 22** (https://nodejs.org → bouton « LTS »).
2. Un compte **Supabase** gratuit (https://supabase.com → « Start your project »). Vous pouvez vous connecter avec GitHub.

---

## Étape 1 — Créer le projet Supabase

1. Sur supabase.com, cliquez **New project**.
2. Nom : `stony-ai`.
3. Mot de passe de la base : cliquez **Generate a password** et **notez-le** dans un endroit sûr.
4. Région : choisissez la plus proche de vos utilisateurs.
   - Afrique de l'Ouest / Europe : **West EU (Paris)** ou **Central EU (Frankfurt)**.
   - Notez la région choisie : il faudra l'écrire dans la page « Confidentialité » (privacy.html, section « Où sont les données »).
5. Cliquez **Create new project** et attendez 2 minutes.
6. Dans **Project Settings → General**, copiez le **Reference ID** (une suite de lettres, par exemple `abcdefghijklmnop`).

## Étape 2 — Envoyer les tables dans la base

Ouvrez PowerShell **dans ce dossier `serveur`** puis tapez, une ligne à la fois :

```powershell
npx supabase login
npx supabase link --project-ref VOTRE_REFERENCE_ID
npx supabase db push
```

- `login` ouvre le navigateur : acceptez.
- `link` demande le mot de passe de la base noté à l'étape 1.
- `db push` crée les 12 tables (toutes protégées : personne ne peut les lire de l'extérieur). Si vous aviez déjà fait cette étape avec une version précédente, refaites seulement `npx supabase db push` : il ajoute les nouvelles tables.

## Étape 3 — Nettoyage automatique chaque nuit

1. Sur supabase.com : **Database → Extensions**, cherchez `pg_cron` et activez-le.
2. Ouvrez **SQL Editor → New query**.
3. Copiez tout le contenu du fichier `supabase/stony_cron.sql`, collez, cliquez **Run**. (1.8.0 : ce fichier ajoute aussi la « garde du déploiement », qui met en pause toute seule une version qui fait planter trop de PC, vérifiée chaque heure. Si vous l'aviez déjà collé, recollez seulement la dernière ligne.)

Les vieilles données sont alors effacées automatiquement selon les durées annoncées dans la page Confidentialité.

## Étape 4 — Créer vos secrets

Il faut deux longues phrases aléatoires. Pour les fabriquer, tapez dans PowerShell :

```powershell
-join ((1..48) | ForEach-Object { '{0:x}' -f (Get-Random -Maximum 16) })
```

Lancez-la **deux fois** : la première sera le **jeton admin**, la seconde le **sel** (sert à rendre les adresses IP illisibles). Puis, en mettant **votre** adresse e-mail à la place de `vous@exemple.com` :

```powershell
npx supabase secrets set STONY_ADMIN_TOKEN=COLLEZ_LE_PREMIER STONY_IP_SALT=COLLEZ_LE_SECOND STONY_OWNER_EMAIL=vous@exemple.com
```

- `STONY_MAX_INSTALLS_H` et `STONY_MAX_CODES_H` (facultatif, 1.25.0) = nombre maximum de nouvelles installations et de codes de connexion par heure, pour tout le monde réuni. Sans ces lignes : 2000 et 300. À relever seulement avant une grande annonce, et seulement si votre service d'e-mails accepte ce nombre de messages.
- `STONY_OWNER_EMAIL` = l'adresse du **seul administrateur** (vous). Personne d'autre ne peut devenir administrateur, même en modifiant la base.
- Gardez le jeton admin dans un gestionnaire de mots de passe. **Ne l'envoyez à personne, ne le mettez jamais dans le code ni sur GitHub.** Pour entrer dans l'espace admin, il faudra **à la fois** le code reçu par e-mail **et** ce jeton (double vérification).

## Étape 4 bis — Connexion par code e-mail (comptes, 1.7.0)

Sur supabase.com, dans votre projet :

1. **Authentication → Sign In / Providers → Email** : vérifiez que « Email » est activé. Laissez la longueur du code à **6** chiffres.
2. **Authentication → Emails → Templates → Magic Link** : remplacez le contenu du message par ce texte, puis **Save** :
   ```
   <h2>Votre code STONY AI</h2>
   <p>Entrez ce code dans STONY AI : <b>{{ .Token }}</b></p>
   <p>Il est valable quelques minutes. Si vous n'avez rien demandé, ignorez ce message.</p>
   ```
   Sans `{{ .Token }}`, l'e-mail contiendrait un lien au lieu du code.
3. **Très important — à qui partent les e-mails ?** Le service d'e-mails fourni par Supabase (celui que vous avez choisi pour commencer) **n'envoie qu'aux membres de votre équipe Supabase**, et seulement **2 e-mails par heure**. Concrètement :
   - **vous** et vos aides du support pouvez vous connecter (ajoutez-les dans **Organization → Team** sur supabase.com) ;
   - **les utilisateurs ne recevront pas de code** : l'appli leur dit que les comptes ne sont pas encore ouverts à tous. STONY AI marche entièrement sans compte, donc rien n'est cassé.
   - Pour ouvrir les comptes à tout le monde, il faudra brancher un vrai service d'e-mails (par exemple Resend ou Brevo, gratuits au début) dans **Authentication → Emails → SMTP Settings**. Il faut pour cela un **nom de domaine** à vous (par exemple `stonyai.app`). On le fera ensemble quand vous l'aurez acheté.

## Étape 4 ter — Votre clé de publication (mises à jour, 1.8.0)

C'est elle qui prouve aux PC qu'une mise à jour vient bien de **vous**. À faire **une seule fois**, sur votre PC, dans le dossier de STONY AI :

```powershell
node Outils/Publier-Version.mjs cle
```

- Le programme crée `Documents\STONY-AI-cle-publication\cle-privee.json`. **Faites-en une copie sur une clé USB rangée en lieu sûr.** Si vous la perdez, il faudra une nouvelle version de l'appli avec une nouvelle clé. Ne l'envoyez **jamais** à personne, jamais sur GitHub.
- Il affiche aussi la **clé publique** (une ligne de lettres). Celle-là n'est pas secrète. Mettez-la dans le serveur :
  ```powershell
  npx supabase secrets set STONY_RELEASE_PUBKEY=COLLEZ_LA_CLE_PUBLIQUE
  ```
- Envoyez-moi aussi cette clé publique : je la mets dans l'appli (`$StonyReleaseKey`). Sans elle, l'appli refuse toute mise à jour en ligne (c'est voulu).

## Étape 5 — Mettre le serveur en ligne

```powershell
npx supabase functions deploy api --no-verify-jwt
```

L'adresse de votre serveur sera :

```
https://VOTRE_REFERENCE_ID.supabase.co/functions/v1/api
```

## Étape 6 — Vérifier que ça marche

Ouvrez dans votre navigateur :

```
https://VOTRE_REFERENCE_ID.supabase.co/functions/v1/api/v1/health
```

Vous devez voir quelque chose comme `{"ok":true,"service":"stony-ai","version":"1.2.0","comptes":true}`.

## Étape 7 — Brancher l'application

Envoyez-moi l'adresse de l'étape 5 (**pas** le mot de passe admin). Je la mets dans `StonyAI.ps1` (ligne `$StonyServerUrl = '...'`) et je reconstruis le paquet. À partir de là :
- les utilisateurs voient la question « Aidez à améliorer STONY AI » au premier lancement ;
- ceux qui répondent « Ne rien envoyer » n'envoient jamais rien ;
- le bouton « Signaler un problème » fonctionne pour tout le monde (l'utilisateur voit le texte exact avant l'envoi).

## Étape 8 — Surveillance et sauvegardes

- **Être prévenu si le serveur tombe** : créez un compte gratuit sur https://uptimerobot.com, ajoutez un moniteur « HTTP(s) » sur l'adresse `/v1/health` de l'étape 6, toutes les 5 minutes, alerte par e-mail vers votre adresse personnelle.
- **Sauvegardes** : l'offre gratuite de Supabase ne fournit pas de sauvegardes téléchargeables. Une fois par mois, dans ce dossier, tapez :
  ```powershell
  npx supabase db dump --data-only -f sauvegarde-donnees.sql
  ```
  et rangez le fichier dans un endroit sûr (il contient les messages des utilisateurs).
- **Pause** : Supabase met en pause un projet gratuit resté sans activité pendant une semaine. Dès que de vrais utilisateurs envoient des statistiques, ce n'est plus un problème ; en attendant, si le projet est en pause, un clic sur **Restore** dans supabase.com le relance.

## Étape 9 — Votre espace admin

1. Ouvrez le fichier `tableau-de-bord.html` (double-clic) dans Edge ou Chrome.
2. Adresse du serveur : celle de l'étape 5.
3. Votre adresse e-mail (celle de `STONY_OWNER_EMAIL`) → **Recevoir un code** → tapez le code reçu → **Se connecter**.
4. Collez le **jeton admin** de l'étape 4 → **Valider le jeton**.

Onglets :
- **Messages** : les messages des utilisateurs, avec un champ pour répondre. La réponse apparaît dans STONY AI chez l'utilisateur (page Dépannage → « Mes messages »).
- **Chiffres** : installations, PC actifs, comptes, pays, versions, pages, réparations qui échouent, plantages.
- **Utilisateurs** : les comptes (adresse, nombre de PC et de messages), avec un bouton pour désactiver un compte en cas d'abus.
- **PC** : les installations connues (identifiant raccourci). Aucune action à distance n'est possible.
- **Équipe** : donnez le rôle **support** à une personne. Elle doit d'abord se connecter une fois (et faire partie de votre équipe Supabase tant que le service d'e-mails de Supabase est utilisé). Elle verra seulement l'onglet Messages, sans jeton.
- **Journal** : qui a lu ou répondu à quoi, et quand.

- **Versions** : ajoutez une version signée, choisissez le pourcentage de PC qui la reçoivent (0, 10, 25, 50, 100 %), mettez en pause. Voir « Publier une nouvelle version » ci-dessous.
- **Réglages à distance** : suspendez une réparation (ex. `print_spooler`) ou une opération de dépannage (ex. `app_close`) qui pose problème ; publiez un message pour les utilisateurs (texte simple, sans lien).
- **Aide** : envoyez un pack de fiches d'aide signé.

La session et le jeton sont gardés seulement le temps de l'onglet (ils disparaissent quand vous le fermez).

**Réponses par e-mail (facultatif, plus tard)** : avec un domaine et un compte Resend, ajoutez les secrets `RESEND_API_KEY` et `STONY_MAIL_FROM` (par exemple `STONY AI <support@stonyai.app>`). La case « Envoyer aussi par e-mail » enverra alors la réponse à l'utilisateur. Sans ces secrets, la réponse reste visible dans l'appli seulement.

## Publier une nouvelle version (1.8.0)

1. Construisez le paquet `STONY-AI-x.y.z-complet.zip` (ou prenez celui que je vous envoie).
2. Sur GitHub : votre dépôt → **Releases** → **Draft a new release** → tag `vx.y.z` → glissez le zip → **Publish release**. Copiez l'adresse du fichier (clic droit sur le zip → copier le lien). Elle ressemble à `https://github.com/elie595/STONY-AI/releases/download/vx.y.z/STONY-AI-x.y.z-complet.zip`.
3. Signez-la sur votre PC :
   ```powershell
   node Outils/Publier-Version.mjs version "$env:USERPROFILE\Downloads\STONY-AI-x.y.z-complet.zip" --url COLLEZ_L_ADRESSE --notes-fr "Ce qui change" --notes-en "What changes"
   ```
   Ajoutez `--canal beta` pour une version bêta. Le programme crée `publication-x.y.z.json` à côté du zip.
4. Espace admin → **Versions** → choisissez ce fichier → **Envoyer**. La version est à **0 %** : personne ne la reçoit encore.
5. Montez à **10 %**, attendez un ou deux jours en regardant l'onglet Chiffres (plantages) et les Messages, puis **50 %**, puis **100 %**. Si elle fait planter beaucoup plus de PC que la précédente, elle se met en pause toute seule (c'est écrit dans le Journal).

Les PC vérifient une fois par jour (si l'utilisateur n'a pas coupé l'option), téléchargent seulement sur clic, vérifient votre signature et l'empreinte du fichier, et installent seulement sur un deuxième clic.

## Un serveur de test, séparé du vrai (1.9.0)

Règle : **on n'essaie jamais rien sur le vrai serveur** (celui des utilisateurs).

1. Sur supabase.com, créez un deuxième projet nommé `stony-ai-test` (l'offre gratuite permet 2 projets).
2. Dans ce dossier `serveur`, refaites les étapes 2 à 5 **avec la référence du projet de test** :
   ```powershell
   npx supabase link --project-ref REFERENCE_DU_PROJET_TEST
   npx supabase db push
   npx supabase secrets set STONY_ADMIN_TOKEN=AUTRE_JETON STONY_IP_SALT=AUTRE_SEL STONY_OWNER_EMAIL=vous@exemple.com STONY_RELEASE_PUBKEY=VOTRE_CLE_PUBLIQUE
   npx supabase functions deploy api --no-verify-jwt
   ```
   Utilisez un **autre jeton admin** que celui du vrai serveur.
3. Essayez les nouveautés sur le serveur de test (espace admin avec l'adresse de test, publication d'une version bêta à 100 %, etc.).
4. Quand tout va bien, revenez au vrai : `npx supabase link --project-ref REFERENCE_DU_VRAI_PROJET`, puis `db push` et `functions deploy`.

Astuce : avant chaque `db push` ou `functions deploy`, tapez `npx supabase projects list` : le projet relié est marqué. Vérifiez que c'est le bon.

## Essai de restauration (à faire une fois, puis tous les 3 mois)

Une sauvegarde n'est utile que si on sait la remettre. Essai sur le **serveur de test**, jamais sur le vrai :

1. Sauvegarde du vrai serveur : `npx supabase link --project-ref REFERENCE_DU_VRAI_PROJET` puis
   `npx supabase db dump --data-only -f sauvegarde-donnees.sql`.
2. Reliez le projet de test : `npx supabase link --project-ref REFERENCE_DU_PROJET_TEST`.
3. Sur supabase.com, projet **de test** → **SQL Editor** → **New query** : collez le contenu de `sauvegarde-donnees.sql` → **Run**. (Si le fichier est trop gros pour l'éditeur, demandez-moi : on utilisera l'outil `psql`.)
4. Ouvrez l'espace admin avec l'adresse **de test** : les chiffres et les messages doivent être là.
5. Notez la date de l'essai et le résultat dans un fichier (par exemple `essais-restauration.txt`).

## Page d'état et centre d'aide publics (1.9.0)

- `docs/etat.html` : page « État du service STONY AI » qui vérifie en direct que le serveur répond. Envoyez-moi l'adresse du serveur : je la mets dans la page (ligne `const SERVER = ''`). Mettez ensuite ce fichier en ligne à côté de `privacy.html`. Vous pouvez aussi créer une page publique gratuite chez UptimeRobot (« Status page »), avec l'historique.
- `docs/aide.html` : centre d'aide public, construit à partir des fiches de l'appli (`node Outils/Construire-Aide.mjs`). À mettre en ligne à côté de `privacy.html` : `https://elie595.github.io/STONY-AI/aide.html`.

---

## Pour les développeurs

- Tests : `npm ci` puis `npm test` (83 tests, dont CORS de `/v1/health` pour la page d'état : logique, comptes, versions signées, base de données réelle PGlite, adaptateurs Supabase). Ils tournent aussi automatiquement sur GitHub.
- Faux serveur local pour tester l'application : `node --experimental-strip-types tests/fake-server.mjs 8787 jeton-admin-de-test-0123456789abcdef proprio@example.com` (le code « envoyé par e-mail » se lit sur `/__code?email=…`).
- Routes publiques : `/v1/health`, `/v1/install`, `/v1/install/update`, `/v1/events`, `/v1/crash`, `/v1/tickets` (GET/POST), `/v1/forget`.
- Comptes : `/v1/account/start`, `/verify`, `/refresh` (sans session) ; `/me`, `/link` (+ clé du PC), `/unlink`, `/rename`, `/tickets`, `/export`, `/delete`, `/logout` (session `Authorization: Bearer`). Équipe : `/v1/staff/me`.
- Mises à jour (publics, sans identifiant) : `/v1/update`, `/v1/config`, `/v1/kb`. Admin 1.8.0 : `/v1/admin/releases` (+ `/rollout`), `/v1/admin/config`, `/v1/admin/announcements` (+ `/off`), `/v1/admin/kb`.
- Admin (session + rôle ; l'administrateur ajoute `X-Stony-Admin`) : `/v1/admin/tickets`, `/tickets/reply` (support et admin) ; `/stats`, `/users`, `/users/disable`, `/pcs`, `/staff`, `/audit` (admin seulement).
- Chaque PC s'identifie avec `X-Stony-Install: id:clé`. La clé est gardée chiffrée sur le PC (DPAPI) ; le serveur n'en garde qu'une empreinte.
- Aucune donnée n'est lisible avec la clé publique « anon » de Supabase : la sécurité par ligne (RLS) est active sur toutes les tables et les droits par défaut sont retirés.
