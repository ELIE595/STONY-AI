# STONY AI — Politique de confidentialité

Version du 22 décembre 2026, valable pour STONY AI 1.24.0. Éditeur : Elie Stone.

## En bref

STONY AI fonctionne sur votre PC. Il n'exige aucun compte (un compte facultatif existe), n'envoie des statistiques anonymes que si vous l'acceptez, et ne vend aucune donnée. Rien ne quitte votre PC, sauf dans les cas listés plus bas, que vous déclenchez vous-même, et la vérification quotidienne des mises à jour (sans identifiant, désactivable).

## Ce que STONY AI lit sur votre PC

- **Des mesures de santé** : processeur, mémoire, disques, réseau, batterie, température, état de Windows, journaux d'événements de Windows (plantages, mises à jour, démarrages).
- **Des listes** : applications installées, programmes au démarrage, pilotes, appareils, tâches planifiées.
- **Les noms et tailles de fichiers**, seulement dans les dossiers que vous autorisez, pour trouver les gros fichiers et les doublons. Le contenu des fichiers n'est pas lu, sauf pour comparer des doublons octet par octet.
- **Les titres et libellés visibles des fenêtres**, seulement quand vous lancez une tâche de l'Agent PC. Les champs de mot de passe sont masqués et ne sont jamais remplis.
- **Le texte des petites fenêtres de message** (1.23.0 et 1.24.0), seulement quand vous cliquez sur « Lire le message affiché à l'écran ». Si une fenêtre dessine son texte comme une image, STONY AI photographie seulement le rectangle de cette petite fenêtre et le fait lire par la reconnaissance de texte intégrée à Windows, hors ligne. L'image est effacée aussitôt : rien n'est enregistré ni envoyé.
- **La liste des programmes ouverts**, pour le Mode Priorité (1.24.0) : leur nom, la mémoire utilisée et leur priorité d'avant, gardés dans `priority.json` jusqu'à l'arrêt du mode.

## Ce qui est gardé, et où

Tout est rangé dans votre dossier `AppData\Roaming\STONY AI`, sur votre PC :

| Donnée | Durée |
| --- | --- |
| Mesures détaillées | environ 14 jours, puis une moyenne par jour |
| Journal des actions et rapports | durée choisie dans Paramètres (7 à 730 jours, 90 par défaut) |
| Conversations avec l'assistant | seulement si vous cochez « Se souvenir de nos conversations », effaçables à tout moment |
| Mémoire et compétences apprises | jusqu'à ce que vous les effaciez |
| Clé xAI (si vous en saisissez une) | chiffrée avec la protection de Windows, lisible seulement par votre compte |

## Sur un PC d'entreprise (1.24.0)

Votre service informatique peut régler trois choses. Ces réglages sont affichés dans la carte « Entretien automatique » :
- garder l'entretien automatique allumé ;
- fixer sa plage horaire ;
- copier chaque mois le rapport du mois dans un dossier partagé de l'entreprise.

Ce rapport ne contient pas votre nom d'utilisateur. Le nom du PC sert seulement à nommer le fichier. Le résumé joint ne contient que :
- le nom du PC ;
- le mois et la version de STONY AI ;
- la note de santé ;
- l'état de l'entretien et l'espace libéré.

## Les cinq cas où des connexions sortent de votre PC

1. **Vous choisissez Grok (xAI) comme assistant.** Vos questions et les mesures jointes sont envoyées à xAI, après un consentement explicite dans Paramètres. Si vous gardez Ollama mais activez l'option « Textes très longs : les envoyer à Grok » (désactivée par défaut), seuls les messages de plus de 4 000 caractères partent chez xAI, et seulement si la clé et le consentement existent. Pour l'Agent PC, les titres et libellés visibles des fenêtres le sont aussi. Avec Ollama ou LM Studio, tout reste sur votre PC.
2. **Vous confirmez une recherche web.** La recherche passe par DuckDuckGo (`html.duckduckgo.com`), en lecture seule, et elle est confirmée à chaque fois.
3. **Vous lancez un test de débit.** Environ 20 Mo sont téléchargés depuis `speed.cloudflare.com`, seulement quand vous cliquez.
4. **Vous approuvez un projet qui lit des pages web** (par exemple « Fiche de recherche »). STONY AI télécharge le texte des pages https publiques trouvées par la recherche que vous avez approuvée, pour les résumer sur votre PC. Les adresses locales sont refusées et rien d'autre n'est envoyé.
5. **Vous lancez le diagnostic de connexion.** STONY AI ouvre des connexions de test vers votre box, vers `1.1.1.1` et `8.8.8.8` (port 443), et demande l'adresse de `www.microsoft.com`. Aucune donnée n'est envoyée : il vérifie seulement que la connexion s'établit.
6. **Vous activez « Chercher sur Internet quand c'est utile » (assistant, désactivé par défaut).** Seule votre question, sans chemin de fichier ni adresse mail ni donnée du PC, est envoyée à Microsoft Learn (`learn.microsoft.com`) et à Wikipédia ; les sources sont affichées sous la réponse.
7. **Vous installez l'assistant officiel d'un fabricant ou lancez une mise à jour d'Office.** winget ou l'outil de Microsoft contactent leurs propres serveurs, seulement après votre clic et votre accord.

Les mises à jour des logiciels passent par winget, l'outil officiel de Windows, qui contacte ses propres sources quand vous cliquez sur « Vérifier les mises à jour ». Si vous activez « Vérifier les mises à jour au démarrage » (désactivé par défaut), STONY AI fait la même recherche à chaque démarrage et demande aussi à Windows Update (service de Microsoft) la liste des mises à jour de Windows. Seule la recherche est faite : rien n'est installé sans votre clic. Si vous le demandez dans « Choisir l'IA de ce PC », STONY AI peut installer Ollama avec winget et télécharger un modèle d'IA depuis la bibliothèque officielle d'Ollama, uniquement sur votre clic, sans envoyer de donnée personnelle. La base de connaissances est incluse dans l'application et fonctionne sans Internet. L'assistant IA peut lire au plus 3 informations de ce PC dans une liste fermée et les donner au modèle choisi : elles restent sur ce PC avec Ollama ou LM Studio, et ne vont à xAI (Grok) que si vous l'avez accepté. La fiche du PC et vos notes restent sur ce PC, effaçables ; les lectures sont désactivables.

## Statistiques anonymes et rapports de problèmes (seulement avec votre accord)

Au premier lancement, STONY AI vous demande de choisir entre Ne rien envoyer, Statistiques anonymes et Statistiques + rapports de problèmes. Le choix se change à tout moment dans Paramètres > Aider à améliorer STONY AI. Tant que le serveur de STONY AI n'est pas en service, rien n'est envoyé, même si vous avez accepté.

- Statistiques anonymes : version de STONY AI, langue, édition (zip, Store, portable), numéro de version de Windows, pays réglé dans Windows (pas votre adresse IP), pages ouvertes, réparations et dépannages réussis ou échoués, utilisation de l'assistant (locale, en ligne ou instantanée, sans le texte). La liste est fermée : le serveur refuse tout le reste.
- Rapports de problèmes : les erreurs internes de STONY AI, nettoyées des chemins de fichiers, du nom d'utilisateur, des adresses e-mail et des adresses IP avant l'envoi.
- Jamais envoyé : noms ou contenus de fichiers, conversations, mots de passe, nom d'utilisateur, adresse IP enregistrée.
- Identifiant : un numéro tiré au hasard pour ce PC, avec une clé secrète gardée chiffrée sur votre PC. Le serveur ne garde que l'empreinte de cette clé.
- Bouton « Voir ce qui sera envoyé » : montre exactement ce qui attend d'être envoyé.

## Signaler un problème

La page Dépannage permet d'envoyer un message à l'équipe de STONY AI. Vous voyez et pouvez modifier le rapport technique joint (version, Windows, mémoire, dernières erreurs de STONY AI, nettoyées), ou ne pas le joindre. Votre e-mail est facultatif et ne sert qu'à vous répondre. La réponse apparaît dans STONY AI. Un message est possible même si vous avez choisi « Ne rien envoyer ».

## Compte STONY AI (facultatif)

STONY AI fonctionne entièrement sans compte. Si vous créez un compte (Paramètres > Compte STONY AI), vous vous connectez avec un code à 6 chiffres reçu par e-mail, sans mot de passe. Le compte sert seulement à retrouver vos PC et vos messages au support. Aucune action à distance n'est possible sur vos PC.

- **Ce qui est gardé** : votre adresse e-mail, la date de création et de dernière connexion, la liste de vos PC liés (le nom que vous leur donnez, la version de STONY AI, la date du dernier contact) et vos messages au support.
- **Connexion** : gérée par Supabase Auth, qui envoie le code par e-mail. Sur votre PC, un jeton de connexion est gardé chiffré pour votre compte Windows ; « Se déconnecter » l'efface.
- **Télécharger mes données** : un fichier avec tout ce que le compte contient est enregistré dans votre dossier Téléchargements.
- **Supprimer mon compte** : efface immédiatement le compte, la liste de vos PC et vos messages, ainsi que votre compte de connexion chez Supabase. Les statistiques de chaque PC dépendent de son propre choix et se suppriment avec « Effacer mes données envoyées ».
- **Équipe** : seuls l'éditeur et, si besoin, une ou deux personnes chargées du support peuvent lire les messages. Chaque consultation et chaque réponse sont notées dans un journal.

## Mises à jour de STONY AI, messages de l'équipe et réglages de sécurité

Si l'option est active (Paramètres > Mises à jour de STONY AI, activée par défaut et désactivable), STONY AI demande au serveur **une fois par jour** s'il existe une nouvelle version, des messages de l'équipe, des fiches d'aide nouvelles et des réglages de sécurité. Il n'envoie que son numéro de version, sa langue, son canal (stable ou bêta) et un nombre tiré au hasard entre 0 et 99. Aucun identifiant du PC, aucun compte, aucune donnée personnelle.

- **Nouvelle version** : téléchargée seulement sur votre clic, depuis GitHub, puis vérifiée (signature de l'éditeur et empreinte du fichier). L'installation demande encore votre clic, et la version précédente est gardée pour pouvoir revenir en arrière.
- **Versions bêta** : seulement si vous cochez « Je veux tester les versions bêta ».
- **Réglages de sécurité** : ils peuvent seulement suspendre une réparation ou une opération de dépannage qui pose problème ; ils ne peuvent rien ajouter ni rien lancer.
- **Messages de l'équipe et fiches d'aide** : du texte simple, sans lien ; les fiches sont signées par l'éditeur.

**« Cette réponse vous a aidé ? »** : si vous avez accepté les statistiques, un clic sur 👍 ou 👎 envoie seulement « utile oui/non » et le type d'assistant, jamais le texte de la conversation.

## Où vont ces données, et combien de temps

Sur le serveur de STONY AI, hébergé chez Supabase (base de données Postgres protégée : personne d'autre que le serveur ne peut lire ou écrire). La région d'hébergement sera indiquée ici à la mise en service. Durées : événements 13 mois, rapports de problèmes 6 mois, messages 12 mois après leur clôture ; un PC silencieux depuis 13 mois est effacé. Pour limiter les abus, une empreinte de l'adresse IP, changée chaque jour, sert seulement de compteur et s'efface sous 2 jours.
Effacer mes données envoyées (Paramètres) efface tout ce que ce PC a envoyé (statistiques, rapports, messages) et arrête les envois.

## Ce que STONY AI ne fait jamais

- Il n'envoie rien automatiquement sans votre accord : les statistiques sont désactivées tant que vous ne les avez pas choisies.
- Il ne lit pas vos mails, mots de passe ou conversations privées. Le texte de vos documents n'est lu que si vous cliquez sur « Lire mes documents » (recherche par mot), et il reste sur ce PC, effaçable d'un clic.
- Il ne ferme un de vos programmes que si vous le choisissez et confirmez (jamais tout seul), et il n'exécute aucune commande écrite librement par l'IA.
- Il ne surveille pas d'autres ordinateurs.

## Le rapport de diagnostic

Le bouton « Préparer un rapport de diagnostic » crée un zip sur votre Bureau. Il contient l'auto-test, l'état de l'app, les réglages sans clé et la fin des journaux de STONY AI. Il n'est envoyé à personne : c'est vous qui décidez de le partager.

## Effacer vos données

- **Une partie** : Paramètres > Protection des données de STONY AI, ou les boutons d'effacement de chaque page (conversations, mémoire).
- **Tout** : Paramètres > Effacement complet. Ou bien désinstallez STONY AI depuis Paramètres > Applications et répondez « O » à « Effacer aussi vos réglages, journaux et rapports ».
- **Édition Microsoft Store** : la désinstallation se fait depuis le menu Démarrer ou Paramètres > Applications. Pour effacer aussi vos données, utilisez d'abord Paramètres > Effacement complet dans STONY AI.

## Contact

Pour toute question sur vos données : Elie Stone — eliestone27@gmail.com.

---

# STONY AI — Privacy policy (English)

Version of 6 December 2026, for STONY AI 1.8.0. Publisher: Elie Stone.

**In short:** STONY AI runs on your PC. It has no online account, sends anonymous statistics only if you accept, and sells no data. Nothing leaves your PC except in the cases below, which you trigger yourself, and the daily update check (no identifier, can be turned off).

**What it reads:** health measurements (processor, memory, disks, network, battery, temperature, Windows event logs); lists of installed apps, startup programs, drivers, devices and scheduled tasks; file names and sizes only in folders you allow (file contents are not read, except to compare duplicates byte by byte); visible window titles and labels only when you start a PC Agent task (password fields are masked and never filled).

**Where it is kept:** in `AppData\Roaming\STONY AI` on your PC. Detailed measurements about 14 days, then one daily average; action log and reports for the period chosen in Settings (7 to 730 days, 90 by default); conversations only if you tick "Remember our conversations"; an xAI key, if you enter one, is encrypted with Windows data protection.

**The five cases where connections leave your PC:**

1. You choose Grok (xAI): your questions and attached measurements are sent to xAI after explicit consent in Settings (if you keep Ollama but turn on “Very long texts: send them to Grok”, off by default, only messages over 4,000 characters go to xAI, and only with a key and consent), and window labels too for PC Agent tasks. With Ollama or LM Studio, everything stays local.
2. You confirm a web search: it goes through DuckDuckGo, read-only, confirmed each time.
3. You run a speed test: about 20 MB are downloaded from speed.cloudflare.com, only when you click.
4. You approve a project that reads web pages (for example "Research sheet"): STONY AI downloads the text of the public https pages found by the search you approved, to summarize them on your PC. Local addresses are refused and nothing else is sent.
5. You run the connection check: test connections to your router, to 1.1.1.1 and 8.8.8.8 (port 443), and a lookup of www.microsoft.com. No data is sent.
6. You turn on “Search the web when useful” (assistant, off by default): only your question, without file paths, email addresses or PC data, is sent to Microsoft Learn (learn.microsoft.com) and Wikipedia; sources are shown under the answer.
7. You install a maker's official assistant or start an Office update: winget or Microsoft's tool contact their own servers, only after your click and approval.

Software updates use winget, Windows' official tool, which contacts its own sources when you click "Check for updates". If you turn on "Check for updates at startup" (off by default), STONY AI runs the same check at each start and also asks Windows Update (a Microsoft service) for the list of Windows updates. Only the check is done: nothing is installed without your click. If you ask for it in "Choose this PC's AI", STONY AI can install Ollama with winget and download an AI model from Ollama's official library, only when you click, without sending personal data. The knowledge base is included in the app and works without Internet. The AI assistant can read at most 3 pieces of information from this PC from a closed list and give them to the chosen model: they stay on this PC with Ollama or LM Studio, and only go to xAI (Grok) if you accepted it. The PC profile and your notes stay on this PC, erasable; readings can be turned off.

**Anonymous statistics and problem reports (only with your consent):** on first launch, STONY AI asks you to choose between Send nothing, Anonymous statistics, and Statistics + problem reports; you can change it anytime in Settings. Nothing is sent while the STONY AI server is not in service. Statistics: STONY AI version, language, edition, Windows build, country set in Windows (not your IP address), pages opened, repairs and fixes that worked or failed, assistant use (local, online or instant, without the text) — a closed list, the server refuses anything else. Problem reports: STONY AI's internal errors, cleaned of file paths, user name, e-mail and IP addresses. Never sent: file names or contents, conversations, passwords, user name, stored IP address. A random ID identifies the PC, with a secret key kept encrypted on the PC (the server keeps only its fingerprint). “See what will be sent” shows the exact queue. Report a problem (Troubleshooting page): you see and can edit the attached technical report, or leave it out; your e-mail is optional. Data is stored on the STONY AI server hosted by Supabase (region to be stated here when it goes live): events 13 months, problem reports 6 months, messages 12 months after closing. A daily-changing fingerprint of the IP address is used only as an anti-abuse counter and deleted within 2 days. “Delete my sent data” (Settings) deletes everything this PC sent and stops sending.

**Never:** no automatic sending without your consent; no reading of your mail, passwords or private conversations; your documents are read only if you click “Read my documents” (word search, on this PC only); no program closed unless you choose it and confirm; no free command written by the AI; no monitoring of other computers.

**Deleting your data:** Settings > STONY AI data protection, Settings > Full erase, or uninstall from Settings > Apps and answer "O" to the erase question.

**Contact:** Elie Stone (contact address to be added before publication).

**Contact:** Elie Stone — eliestone27@gmail.com.
