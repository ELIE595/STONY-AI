# STONY AI — routes de l'API locale

Liste vérifiée contre `StonyAI.ps1` version 1.22.0 : **277 routes** (générée en 1.8.0, complétée à chaque version ; contrôle 1.22.0 : aucune route du code absente de ce document).

Règles communes : le serveur n'écoute que sur `127.0.0.1` (ports 47800 à 47815) ; chaque appel doit porter l'en-tête `X-Stony-Token`, un jeton renouvelé à chaque démarrage (vérifié pour chaque route par la suite de tests 321) ; aucune route n'exécute une commande écrite librement par l'IA.

Nouveau en 1.21.0 : famille `bgtasks` (tâches de fond). `GET /api/bgtasks` (état : file, programmes, derniers résultats, limites), `POST /api/bgtasks` (actions `queue`, `run`, `approve` avec `confirm`, `revoke`, `schedule`, `unschedule`, `pause`, `resume`, `stop`, `limits`, `clear-history` ; identifiants `bg-0001` à `bg-1200` seulement), `GET /api/bgtasks/catalog` (filtres `q`, `domain`, `risk`, `op`, `limit` ≤ 200, `offset`), `GET /api/bgtasks/task?id=`, `GET /api/bgtasks/journal`, `POST /api/bgtasks/tick` (passage de chaque minute). Alias gardés : `/api/task-catalog`, `/api/task-scheduler`. Les lectures (GET) de `/api/panic` et `/api/quiet` ne changent plus rien ; 13 routes d'action refusent GET (405).

Ajouté au contrôle 1.22.0 (routes déjà présentes, non documentées jusque-là) :
`GET /api/repairtask` (état de la tâche Windows des réparations), `POST /api/repairtask` (`{on}` : l'activer ou la retirer) ;
`POST /api/scamcheck` (`{text}` : repérer les signes d'arnaque dans un message collé, analyse locale) ;
`POST /api/security/tasks/toggle` (`{path,name,enable}` : activer ou désactiver une tâche planifiée choisie par l'utilisateur) ;
`POST /api/selfcheck` (auto-contrôle de STONY AI, lecture seule).

Nouveau en 1.8.0 : famille `appupdate` (mise à jour en ligne : réglages, vérification, téléchargement vérifié par signature ECDSA P-256 et empreinte SHA-256, installation, retour à la version précédente) et `/api/feedback` (avis 👍/👎, seulement avec l'accord pour les statistiques). Les réglages à distance (`repairs_off`, `fixes_off`) ne peuvent que refuser `/api/repairs` et `/api/fix/plan` pour les éléments listés.

Nouveau en 1.7.0 : famille `account` (compte facultatif : code par e-mail, liste des PC liés, renommer, retirer, télécharger ses données, supprimer le compte, se déconnecter). Les actions exigent POST. Le jeton de renouvellement est chiffré (DPAPI) dans `account-token.bin` ; le jeton d'accès reste en mémoire. Routes du serveur : voir `serveur/README.md`.

Nouveau en 1.6.0 : familles `telemetry` (choix d'envoi : rien, statistiques anonymes, ou statistiques + rapports de plantage ; `/api/telemetry/preview` montre exactement ce qui partirait ; `/api/telemetry/forget` efface tout sur le serveur) et `support` (« Signaler un problème » : rapport modifiable, envoi, réponses). Rien n'est envoyé tant que l'adresse du serveur est vide dans `StonyAI.ps1`, ni sans l'accord de l'utilisateur. Le serveur lui-même est décrit dans `serveur/README.md`.

Nouveau en 1.5.0 : le jeton n'est plus écrit dans la page `/` ; il est rangé dans `session.token` (dossier de données du compte) et transmis à la fenêtre par l'adresse (`#t=`). `/api/repair/helper` donne l'état du module de réparation protégé ; `/api/test/uirisk` n'existe qu'en mode test. Toutes les réponses portent un en-tête Content-Security-Policy.

Nouveau en 1.4.0 : famille `fix` (page Dépannage : `/api/fix/plan` prépare une opération et renvoie un jeton à usage unique, `/api/fix/run` l'exécute après confirmation), `content` (recherche dans le contenu des documents, index local), `lost` (fichier perdu) et `/api/web/search` (recherche Internet, refusée tant que l'option n'est pas activée). La recherche web DuckDuckGo de l'agent (`/api/web/plan`, `/api/web/run`) existe toujours et reste confirmée à chaque fois.

Les méthodes sont déduites du code et sont indicatives (GET = lecture, POST = action ou envoi de données).

| Famille | Route | Méthodes |
| --- | --- | --- |
| metrics | `/api/metrics` | GET |
| device | `/api/device` | GET |
| large-files | `/api/large-files` | GET |
| installed-apps | `/api/installed-apps` | GET |
| checks | `/api/checks` | GET |
| processes | `/api/processes` | GET |
| settings | `/api/settings` | GET |
| lmstudio | `/api/lmstudio/models` | GET |
| models | `/api/models` | GET |
| chat | `/api/chat` | POST |
| actions | `/api/actions` | GET |
| actions | `/api/actions/plan` | POST |
| actions | `/api/actions/run` | POST |
| actions | `/api/actions/undo` | POST |
| access | `/api/access` | GET |
| computer | `/api/computer/windows` | GET |
| computer | `/api/computer/start` | POST |
| computer | `/api/computer/jobs` | GET |
| computer | `/api/computer/resume` | POST |
| computer | `/api/computer/stop` | POST |
| computer | `/api/computer/recover` | POST |
| computer | `/api/computer/delete` | POST |
| computer | `/api/computer/plan` | POST |
| computer | `/api/computer/run` | POST |
| mission | `/api/mission/plan` | POST |
| mission | `/api/mission/run` | POST |
| warmup | `/api/warmup` | GET, POST |
| lab | `/api/lab` | GET |
| lab | `/api/lab/propose` | POST |
| lab | `/api/lab/decide` | POST |
| memory | `/api/memory` | GET |
| skills | `/api/skills` | GET |
| web | `/api/web/plan` | POST |
| web | `/api/web/run` | POST |
| alerts | `/api/alerts` | GET |
| advice | `/api/advice` | GET |
| investigate | `/api/investigate` | POST |
| projects | `/api/projects/restore` | GET |
| reminders | `/api/reminders` | GET |
| project | `/api/project/plan` | POST |
| project | `/api/project/templates` | POST |
| project | `/api/project/template` | POST |
| project | `/api/project/simulate` | POST |
| project | `/api/project/run` | POST |
| project | `/api/project/stop` | POST |
| project | `/api/project/recover` | POST |
| project | `/api/project/delete` | POST |
| project | `/api/project/rerun` | POST |
| project | `/api/project/undo` | POST |
| project | `/api/project/open` | POST |
| project | `/api/project/catchup` | POST |
| projects | `/api/projects` | GET |
| project | `/api/project/step` | POST |
| anomalies | `/api/anomalies` | GET |
| causes | `/api/causes` | GET |
| crash | `/api/crash` | GET |
| regression | `/api/regression/events` | POST |
| regression | `/api/regression/check` | GET, POST |
| quick | `/api/quick` | POST |
| selftest | `/api/selftest` | GET |
| support | `/api/support/bundle` | POST |
| backup | `/api/backup` | GET |
| backup | `/api/backup/tick` | GET |
| backup | `/api/backup/verify` | GET |
| backup | `/api/backup/search` | POST |
| backup | `/api/backup/versions` | GET, POST |
| backup | `/api/backup/restore` | GET, POST |
| health | `/api/health/weekly` | GET |
| files | `/api/files/safety` | GET |
| health | `/api/health/plan` | GET |
| health | `/api/health/usual` | GET |
| timeline | `/api/timeline` | POST |
| files | `/api/files/find` | POST |
| files | `/api/files/reveal` | POST |
| files | `/api/files/duplicates` | GET |
| files | `/api/files/dedupe` | POST |
| updates | `/api/updates` | GET, POST |
| updates | `/api/updates/jobs` | GET |
| startup | `/api/startup/impact` | GET |
| repairs | `/api/repairs` | GET |
| repairs | `/api/repairs/feedback` | POST |
| conversations | `/api/conversations` | GET |
| quiet | `/api/quiet` | POST |
| routines | `/api/routines` | GET |
| morning | `/api/morning` | GET |
| impact | `/api/impact` | POST |
| report | `/api/report/html` | GET, POST |
| report | `/api/report/open` | POST |
| report | `/api/report/pdf` | POST |
| settings | `/api/settings/export` | POST |
| settings | `/api/settings/import` | POST |
| assist | `/api/assist/tools` | POST |
| assist | `/api/assist/guide` | GET, POST |
| ai | `/api/ai/report` | POST |
| assist | `/api/assist/follow` | POST |
| assist | `/api/assist/solved` | GET |
| kb | `/api/kb/search` | POST |
| kb | `/api/kb/stats` | GET |
| ai | `/api/ai/advisor` | POST |
| ai | `/api/ai/pull` | GET, POST |
| ai | `/api/ai/pull/cancel` | POST |
| ai | `/api/ai/bench` | POST |
| ai | `/api/ai/use` | POST |
| ai | `/api/ai/start` | POST |
| ai | `/api/ai/install` | GET, POST |
| chat | `/api/chat/preview` | POST |
| readings | `/api/readings` | POST |
| readings | `/api/readings/run` | POST |
| assistant | `/api/assistant/prefs` | GET, POST |
| assistant | `/api/assistant/profile` | GET, POST |
| route | `/api/route` | POST |
| ai | `/api/ai/eval` | POST |
| ai | `/api/ai/eval/start` | POST |
| ai | `/api/ai/eval/step` | POST |
| ai | `/api/ai/eval/score` | POST |
| ai | `/api/ai/eval/run` | GET |
| oldpc | `/api/oldpc` | POST |
| oldpc | `/api/oldpc/lite` | POST |
| oldpc | `/api/oldpc/report` | POST |
| updcheck | `/api/updcheck` | GET, POST |
| updcheck | `/api/updcheck/run` | POST |
| wintheme | `/api/wintheme` | GET |
| slow | `/api/slow` | GET |
| leaks | `/api/leaks` | GET |
| disk | `/api/disk/forecast` | GET |
| space | `/api/space` | POST |
| space | `/api/space/reveal` | POST |
| security | `/api/security/score` | GET |
| security | `/api/security/tasks` | GET |
| security | `/api/security/ports` | GET |
| security | `/api/security/link` | POST |
| security | `/api/security/scammed` | GET |
| security | `/api/security/changes` | GET |
| security | `/api/security/lost` | GET |
| changelog | `/api/changelog` | GET |
| history | `/api/history/csv` | GET |
| data | `/api/data/health` | POST |
| data | `/api/data/restore` | POST |
| data | `/api/data/snapshot` | GET |
| net | `/api/net/wifi` | GET |
| net | `/api/net/speed` | POST |
| audit | `/api/audit/verify` | GET |
| next-action | `/api/next-action` | POST |
| ai | `/api/ai/ollama-page` | POST |
| net | `/api/net/steps` | POST |
| battery | `/api/battery` | GET |
| drivers | `/api/drivers` | GET |
| drivers | `/api/drivers/old` | GET |
| errors | `/api/errors/recent` | GET |
| update | `/api/update/scan` | POST |
| update | `/api/update/apply` | POST |
| fullcheck | `/api/fullcheck/blocks` | POST |
| fullcheck | `/api/fullcheck/block` | POST |
| fullcheck | `/api/fullcheck/save` | POST |
| powerfit | `/api/powerfit` | GET |
| suggestions | `/api/suggestions` | GET |
| crash | `/api/crash/explain` | GET |
| portable | `/api/portable` | POST |
| portable | `/api/portable/create` | POST |
| windows | `/api/windows` | GET |
| windows | `/api/windows/updates` | GET |
| errorcode | `/api/errorcode` | GET |
| newpc | `/api/newpc` | GET |
| autofix | `/api/autofix` | POST |
| lighten | `/api/lighten/installers` | GET, POST |
| lighten | `/api/lighten/desktop` | GET, POST |
| lighten | `/api/lighten/unused` | GET |
| lighten | `/api/lighten/open` | GET |
| activity | `/api/activity` | POST |
| notifications | `/api/notifications` | GET, POST |
| notifications | `/api/notifications/test` | POST |
| disk | `/api/disk/predict` | POST |
| error | `/api/error/explain` | GET, POST |
| report | `/api/report/simple` | POST |
| restore | `/api/restore` | GET, POST |
| weekly-summary | `/api/weekly-summary` | POST |
| onboarding | `/api/onboarding` | GET, POST |
| power | `/api/power` | POST |
| power | `/api/power/plan` | POST |
| focus | `/api/focus` | GET, POST |
| onedrive | `/api/onedrive` | POST |
| onedrive | `/api/onedrive/show` | POST |
| upgrade-space | `/api/upgrade-space` | GET |
| temperature | `/api/temperature` | GET |
| usage | `/api/usage` | GET |
| settings | `/api/settings/links` | POST |
| settings | `/api/settings/open` | POST |
| startup | `/api/startup/dated` | GET |
| devices | `/api/devices` | GET |
| activation | `/api/activation` | GET |
| netaudit | `/api/netaudit` | GET |
| outages | `/api/outages` | GET |
| compare | `/api/compare` | GET |
| maintenance | `/api/maintenance` | GET |
| maintenance | `/api/maintenance/tick` | POST |
| maintenance | `/api/maintenance/undo-downloads` | GET |
| knowledge | `/api/knowledge` | GET |
| knowledge | `/api/knowledge/search` | POST |
| evolution | `/api/evolution/scan` | GET |
| evolution | `/api/evolution/propose` | GET |
| models | `/api/models/registry` | GET |
| fix | `/api/fix/apps` | GET |
| fix | `/api/fix/browsers` | POST |
| fix | `/api/fix/browsers/open` | POST |
| fix | `/api/fix/wu` | GET |
| fix | `/api/fix/drivers` | GET |
| fix | `/api/fix/bluetooth` | GET |
| fix | `/api/fix/displays` | POST |
| fix | `/api/fix/displays/mode` | POST |
| fix | `/api/fix/scanners` | POST |
| fix | `/api/fix/scan` | POST |
| fix | `/api/fix/rescue` | GET |
| fix | `/api/fix/rescue/sheet` | POST |
| fix | `/api/fix/rescue/usb` | POST |
| fix | `/api/fix/office` | POST |
| content | `/api/content/index` | POST |
| content | `/api/content/search` | GET |
| content | `/api/content/clear` | POST |
| lost | `/api/lost` | GET |
| repair | `/api/repair/helper` | GET |
| test | `/api/test/uirisk` | POST (mode test seulement) |
| telemetry | `/api/telemetry` | GET |
| telemetry | `/api/telemetry/consent` | POST |
| telemetry | `/api/telemetry/event` | POST |
| telemetry | `/api/telemetry/start` | POST |
| telemetry | `/api/telemetry/preview` | GET |
| telemetry | `/api/telemetry/flush` | POST |
| telemetry | `/api/telemetry/forget` | POST |
| support | `/api/support/report` | GET |
| support | `/api/support/send` | POST |
| support | `/api/support/tickets` | GET |
| test | `/api/test/oops` | POST (mode test seulement) |
| account | `/api/account` | GET |
| account | `/api/account/start` | POST |
| account | `/api/account/verify` | POST |
| account | `/api/account/pcs` | GET |
| account | `/api/account/link` | POST |
| account | `/api/account/rename` | POST |
| account | `/api/account/unlink` | POST |
| account | `/api/account/export` | POST |
| account | `/api/account/delete` | POST |
| account | `/api/account/logout` | POST |
| appupdate | `/api/appupdate` | GET, POST |
| appupdate | `/api/appupdate/check` | POST |
| appupdate | `/api/appupdate/tick` | POST |
| appupdate | `/api/appupdate/download` | POST |
| appupdate | `/api/appupdate/install` | POST |
| appupdate | `/api/appupdate/rollback` | POST |
| feedback | `/api/feedback` | POST |
| fix | `/api/fix/plan` | POST |
| fix | `/api/fix/run` | POST |
| web | `/api/web/search` | POST |
| health | `/api/health` | GET |
| panic | `/api/panic` | POST |
| report | `/api/report` | GET |
| autopilot | `/api/autopilot/run` | GET |
| stop | `/api/stop` | GET |
| reports | `/api/reports/list` | GET |
| tools | `/api/tools` | GET |
| privacy | `/api/privacy` | GET |
| privacy | `/api/privacy/inventory` | GET |
| privacy | `/api/privacy/forget` | POST |
| privacy | `/api/privacy/purge` | GET |
| privacy | `/api/privacy/clean` | GET |
| audit | `/api/audit` | GET |
| quit | `/api/quit` | GET |
