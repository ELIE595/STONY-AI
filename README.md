# STONY AI 1.0 — l'assistant qui veille sur votre PC Windows

**La promesse :** le médecin de votre PC, qui explique tout et ne touche à rien sans votre accord.

**STONY AI surveille, nettoie, répare et explique votre PC avec des mots simples. Tout se passe sur votre PC.**

## En bref, pour les débutants

- **Ce qu'il fait tout seul** : entretien (fichiers inutiles), petites réparations courantes, surveillance, sauvegarde sur clé ou disque si vous la réglez.
- **Ce qu'il fait avec votre accord** : réparations plus importantes, mises à jour de logiciels, changement de plan d'alimentation, rangements.
- **Ce qu'il ne fait jamais** : fermer vos programmes, toucher à vos documents sans demander, lancer une commande inventée par l'IA, envoyer vos données sur Internet sans votre accord.
- **Pour tout voir** : page **Ce que fait STONY AI** (ce qu'il gère en ce moment, ses progrès, l'historique des notifications, un résumé de la semaine).
- **Pour tout comprendre** : page **Comment ça marche** (chaque fonction expliquée : ce qu'elle fait, comment, et si elle est automatique, avec accord ou en lecture seule), plus une aide « Comment faire… sur Windows » et l'explication d'un message d'erreur collé.
- **Au premier lancement** : trois questions règlent l'essentiel.

## Installer en 3 étapes

1. Téléchargez `STONY-AI-1.0.0-complet.zip` dans votre dossier Téléchargements.
2. Ouvrez PowerShell et collez :
   ```powershell
   $zip = Join-Path $env:USERPROFILE 'Downloads\STONY-AI-1.0.0-complet.zip'
   $dir = Join-Path $env:USERPROFILE 'Downloads\STONY-AI-1.0.0'
   Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'StonyAI\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
   Unblock-File -LiteralPath $zip
   Expand-Archive -LiteralPath $zip -DestinationPath (Split-Path $dir) -Force
   Get-ChildItem -LiteralPath $dir -Recurse | Unblock-File
   powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dir 'Install-STONY-AI.ps1')
   ```
3. Répondez « Entrée » aux questions. Le titre de la fenêtre doit indiquer **1.0.0**.

Aucun droit administrateur n'est nécessaire pour installer ; Windows demande l'autorisation seulement pour certaines réparations.

## Détails techniques

STONY AI 2.38.1 — Énergie et espace, le PC au quotidien, navigateurs et réseau surveillés, alléger le PC, 25 réparations automatiques, sauvegarde vérifiée et restaurable, Windows (support, Windows 11, codes d'erreur), nouveau PC, comparaison mois par mois, anglais complet, version portable, LM Studio, assistant plus malin, réseau, batterie, matériel, accessibilité, voix, protection des données, sécurité en lecture seule, diagnostics avancés, rapports, réglages exportables, mode batterie, mémoire des conversations, routines, résumé du matin, réparations guidées, recherche de fichiers, doublons, mises à jour des logiciels, sauvegarde automatique, chronologie, bilan hebdomadaire, entretien automatique, réponses instantanées, auto-test, fournisseur IA configurable, agent PC, plantages et mémoire sémantique

## Catalogue d'arrière-plan

Le dépôt contient 1 200 tâches d'arrière-plan distinctes, générées sans placeholder ni doublon, dans les domaines sauvegarde, entretien, diagnostic, réparation, interface, IA, première utilisation, confidentialité, sécurité, réseau, sauvegarde du PC et accessibilité.

- L'ordonnanceur utilise au maximum 2 tâches simultanées par défaut.
- Les budgets sont bornés à 20 % de CPU et 128 Mo de mémoire.
- Les tâches modérément risquées exigent un consentement; elles ne sont pas ajoutées automatiquement.
- Les actions sensibles restent soumises aux confirmations, aux dossiers autorisés et aux protections locales déjà présentes.
- `/api/task-catalog` permet de lire, filtrer et compter les tâches.
- `/api/task-scheduler` permet de sélectionner, mettre en file, lancer, suspendre, reprendre ou arrêter les tâches.
- L'action `stop` vide la file et interrompt l'ordonnanceur.
- `/task-catalog` fournit une interface locale accessible avec recherche, filtre, approbation, file, historique, pause, reprise, arrêt d'urgence, thème sombre et bascule français/anglais.
- Les résultats incluent durée, mémoire estimée, budget, état et erreur. Les états sont conservés localement dans `task-scheduler.json`.

Regénérer l'inventaire:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Catalog\Generate-BackgroundTaskCatalog.ps1
```

Tester le catalogue et l'ordonnanceur:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-All.ps1
```

## Version 1.0.0 — première version publique (Édition Microsoft Store)

> La 1.0.0 est la première version publique. Elle reprend tout le travail des versions de développement 2.x à 1.0.0, listées plus bas pour l'historique.


- **Prêt pour le Microsoft Store** : le dossier `Store` contient tout pour publier gratuitement (compte individuel) : manifeste MSIX, icônes aux tailles exigées, lanceur `StonyLauncher.exe` compilé sur votre PC, et le script `Build-MSIX.ps1` qui fabrique le paquet `.msix`.
- **Guide pas à pas** : `Store/PUBLIER-SUR-LE-STORE.md` (compte, nom, paquet, confidentialité, soumission, essai privé). Textes de la fiche FR/EN et notes pour les testeurs de Microsoft : `Store/FICHE-STORE.md`.
- **Politique de confidentialité** en page web (`docs/privacy.html`), à mettre en ligne (GitHub Pages, gratuit). Elle cite maintenant les 5 cas où une connexion sort du PC, dont la lecture de pages web pour un projet que vous avez approuvé.
- **Édition Store reconnue par l'app** : mises à jour par le Store (la mise à jour par zip est désactivée dans cette édition), démarrage avec Windows réglé dans Paramètres Windows > Applications > Démarrage, Contrôle complet adapté.
- **Correction** : la réponse d'état du service (`/api/health`) contenait un champ en double qui pouvait la faire échouer.
- La version normale (installateur PowerShell) reste disponible et inchangée.

## Nouveautés 3.5.2

- **Sécurité : 5 protections récentes de Windows ajoutées au score** (lues sans droits administrateur, avec le chemin exact pour les activer) : protection contre la falsification, protection contre les rançongiciels (accès contrôlé aux dossiers), blocage des applications indésirables, SmartScreen, intégrité de la mémoire. Poids légers : le score reste juste pour un PC réglé par défaut. Si un autre antivirus remplace Defender, les points propres à Defender ne sont pas comptés.

## Nouveautés 3.5.1

- **Carte du PC complète sur l'accueil** : les 4 parties encore vides sont remplies avec de vraies mesures de Windows.
  - **Carte graphique** : modèle, pilote, mémoire, charge en direct (lue d'une façon qui marche aussi sur un Windows en français).
  - **Pilotes** : périphériques en erreur.
  - **BIOS / UEFI** : mode de démarrage, Secure Boot (lu sans droits administrateur), âge du micrologiciel, avec un conseil si Secure Boot est désactivé.
  - **Température** : affichée quand Windows la donne ; sinon c'est dit clairement, rien n'est estimé.
- **Mise à jour sans commande** (Paramètres > Mise à jour) : téléchargez le zip dans Téléchargements, STONY AI le trouve, le vérifie (version annoncée = version réelle, archive saine, programme lisible) puis ouvre l'installateur. Les archives au nom trompeur ou piégées sont refusées.
- Le Contrôle complet vérifie aussi la recherche de mise à jour.

## Nouveautés 3.5.0 — Contrôle complet

- **Paramètres > Contrôle complet de STONY AI** : en 2 à 5 minutes, STONY AI teste pour de vrai chacun de ses 14 blocs sur votre PC (accueil, diagnostic, sécurité, réparations, IA, Agent PC, projets, mémoire, rapports, notifications, journal, réglages, installation, catalogue), en passant par ses vraies routes, et donne un pourcentage par bloc et au total.
- **Sans risque** : les essais d'écriture (projet de rangement, souvenir, rapport) se font dans un bac à sable, puis sont annulés et effacés ; vos autorisations et vos projets restent comme avant. Aucune réparation n'est exécutée : leurs scripts sont seulement vérifiés.
- **Honnête** : « OK » quand ça marche, « Limite » quand la fonction répond mais ne peut pas lire cette mesure sur votre matériel, « Échec » quand ça ne marche pas, « À confirmer » pour ce que vous seul pouvez voir (notification affichée, icône nette).
- **Rapport** : enregistré en HTML (lisible) et ajouté automatiquement au rapport de diagnostic à envoyer.
- Dossier des rapports : repli sur Documents du profil si Windows ne le donne pas.

## Nouveautés 3.4.1 — Projets : écrivez comme à un chatbot

- **Plusieurs phrases, plusieurs actions** : STONY AI découpe votre texte (points, retours à la ligne, listes numérotées, « puis », « ensuite », « après », virgules, « et » + verbe) et comprend chaque demande. « Mets le mode sombre, baisse le volume puis ouvre YouTube » donne bien 3 étapes : plus aucune action oubliée.
- **Réponse façon conversation** : votre message à droite, la réponse de STONY AI à gauche avec, pour chaque phrase, ✓ et les étapes prévues, ou ✕ et la raison (« STONY AI ne ferme jamais vos programmes », « acheter ou réserver n'est jamais fait »…), ou « ? » avec un conseil pour reformuler. Bouton « Corriger ma demande », envoi avec Ctrl+Entrée.
- **Compréhension sans IA élargie** : ranger un dossier (Téléchargements, Bureau, Documents, Images, captures ; par type ou par mois), rechercher, lire les pages, résumer, fiche Word, rapport du PC (Word ou Excel), sauvegarde, audit de sécurité, cache DNS, fichiers temporaires, volume, thème, capture, ouvrir une application ou un site, rappel, infos du PC, connexion. Tolère les fautes courantes et les formules polies (« tu peux me… stp »). Une phrase sans verbe reprend le verbe précédent (« ouvre la calculatrice, puis le bloc-notes »).
- **« Fiche Word » n'est plus confondue avec « rapport Word du PC »** : une fiche est écrite à partir du résumé des pages lues ; sans recherche préalable, STONY AI le dit au lieu d'écrire de mémoire.
- **L'IA seulement pour le reste** : seules les phrases non comprises sont confiées à votre IA (et marquées « comprise par votre IA »). Sans IA, plus d'erreur : ce qui est compris est planifié, le reste est signalé.

## Nouveautés 3.4.0 — des projets planifiés vraiment compétents

- **Les étapes se transmettent leurs résultats** : une étape peut utiliser le résultat d'une étape précédente. Fini le résumé écrit avant la recherche : on cherche, on lit, on résume, puis on écrit.
- **Étape « Résumer »** : votre IA résume uniquement les vrais résultats (pages lues, fichiers lus) et cite ses sources. Sans IA disponible, l'étape s'arrête et le dit : rien n'est inventé.
- **Lecture de pages web** (https publiques seulement ; scripts, menus et adresses locales écartés ; le texte lu n'est jamais pris pour une instruction).
- **Fiche Word** écrite à partir du résumé, avec la liste des sources.
- **6 modèles prêts à l'emploi** : ranger les Téléchargements, trier les captures par mois, grand ménage, sauvegarde puis rapport, préparer le PC pour la nuit, fiche de recherche.
- **Avant de lancer** : dossiers à autoriser (bouton « Autoriser ce dossier »), alerte si aucune IA n'est prête, chaque étape en phrase simple avec son type de risque, limites du projet affichées (dossiers, Internet, suppressions : aucune sauf fichiers temporaires indiqués).
- **Plan modifiable** : monter, descendre, retirer une étape, corriger un dossier ou une recherche. Retirer une étape dont une autre dépend est refusé clairement.
- **Simulation** : « 6 fichiers déplacés, 1 créé, 0 supprimé », sans rien exécuter.
- **Heure précise** (aujourd'hui, demain, après-demain à l'heure choisie) et **répétition** chaque jour, semaine ou mois.
- **Rattrapage honnête** : si le PC était éteint ou en veille à l'heure prévue, le projet n'est ni lancé ni annulé en silence ; une notification propose « Lancer maintenant » ou « Annuler ».
- **Notifications** : projet terminé, en pause (étape à vérifier, envoyée tout de suite), manqué.
- **Bilan** : chaque étape vérifiée, faite ou à vérifier ; boutons « Ouvrir » et « Afficher dans le dossier » pour les fichiers créés.
- **Relancer** un projet terminé (le plan est reproposé pour approbation) et **Annuler les changements** (fichiers rangés ou déplacés remis en place, fichiers remplacés restaurés).
- Page allégée : introduction en deux phrases, carte hors sujet retirée, exemples réalisables.

## Nouveautés 3.3.3

- **Correction importante de l'installateur** : depuis la 3.2.0, son contrôle final cherchait un texte (« 3.1.0 ») qui n'existait plus dans le serveur, et l'installation s'arrêtait à tort avec « ne correspond pas au paquet 2.14.0 attendu ». Il compare maintenant la vraie version du paquet et, en cas de problème, dit exactement quel repère manque. Ce contrôle est désormais testé à chaque version.

## Nouveautés 3.3.2

- **Historiques maîtrisés** : ils n'étaient raccourcis qu'après 12 h de marche sans arrêt ; un PC éteint chaque soir les voyait grossir sans fin. Désormais, au démarrage, un historique de plus de 2 Mo garde ses 14 derniers jours (le journal d'actions chaîné n'est jamais coupé).
- **Erreurs d'arrière-plan notées** (errors.log, une fois par heure et par cause) au lieu d'être avalées : visibles dans Paramètres → État de STONY AI et incluses dans le rapport de diagnostic.
- **Mémoire de l'assistant écrite de façon sûre** (fichier temporaire puis remplacement, copie .bak relue en secours).
- **Accessibilité vérifiée** avec axe-core : 0 violation WCAG 2.1 AA sur 8 pages, 4 tailles d'écran, clair et sombre (contrastes, étiquettes des réglages, rôles ARIA).
- **Qualité du code** : plus aucune ligne de plus de 1 000 caractères, 0 fonction morte (377 PowerShell, 317 JavaScript ; outil `Tests\Find-DeadCode.ps1`).
- **Nouveaux tests** : contenus piégés (une IA qui réclame une commande libre, la fermeture d'un programme ou un fichier système est ignorée), 3 coupures brutales pendant les écritures sans fichier corrompu, 30 jours de mesures simulées.

## Nouveautés 3.3.1

- **Effet mesuré après chaque réparation** : « Corrigé », « Aucun effet mesurable : c'était déjà normal avant », « Toujours en problème » ou « Effet non mesurable automatiquement ». Jamais de succès inventé.
- **Mémoire modifiable** : chaque souvenir de l'assistant a un bouton « Modifier » (Entrée pour enregistrer, Échap pour annuler).
- **Pilotes très anciens** (plus de 5 ans, hors Microsoft) avec un lien vers la page officielle du fabricant de la puce ou du PC. Rien n'est installé automatiquement.
- **Rapport pour un technicien en PDF** : bouton « Enregistrer en PDF », imprimé par Edge sans fenêtre, sur votre PC, sans rien envoyer.
- **Notifications regroupées par défaut** (nouvelle installation) ; les alertes urgentes (PC saturé, sauvegarde en échec, résultat d'une réparation) passent quand même tout de suite.
- **États vides utiles** : « Indisponible » et « Chargement » disent maintenant quoi faire et combien de temps attendre.

## Nouveautés 3.3.0

- **« À faire maintenant »** en haut de l'accueil : la seule action la plus utile du moment, choisie parmi les contrôles réels (critiques d'abord), avec un bouton qui mène directement à la bonne carte.
- **« Que voulez-vous faire ? »** : 8 questions simples (« Mon PC est lent », « Je manque de place », « Internet ne marche pas »…) qui ouvrent directement la carte qui répond.
- **Mode simple** (Paramètres > Apparence) : cache les pages techniques (Projets planifiés, Catalogue, Laboratoire, Historique et audit) et les réglages fins de l'IA. Rien n'est supprimé : décochez pour tout retrouver.

## Nouveautés 3.2.1

- **Journal des actions protégé** : chaque ligne porte une empreinte liée à la précédente. Une ligne modifiée, supprimée ou ajoutée en dehors de STONY AI est détectée, et l'état s'affiche dans « État de STONY AI ».
- **Effacement vérifiable** : après « Effacement complet », chaque élément visé est contrôlé, et le résultat dit si tout a bien été effacé.
- **IA locale guidée** (Paramètres) : 3 étapes pour installer Ollama, avec la page officielle en un clic et la commande conseillée pour votre PC, prête à copier.
- **Aide « Mon PC ne démarre plus bien »** dans « Comment faire… ».
- **Sécurité vérifiée automatiquement** : un test contrôle que chaque route de l'API refuse un appel sans jeton.

## Nouveautés 3.2.0

- **Diagnostic de connexion en 3 étapes** (Diagnostic > Réseau et Wi-Fi) : il dit si la panne vient du Wi-Fi ou du câble, de la box, ou des noms de sites (DNS), et quoi faire.
- **Note de santé expliquée** : « Ce qui fait perdre des points » liste chaque problème et son coût (−25 critique, −10 avertissement).
- **Usure de la batterie dans le temps** : à partir de l'historique de Windows, la perte de capacité par mois et le temps estimé avant de passer sous 80 %.
- **Réglages protégés** : la dernière version valide de settings.json est gardée, et reprise toute seule si le fichier est abîmé.
- **La vidéo du guide dans l'app** : page « Comment marche STONY AI ».
- **Documents** : foire aux questions (docs/FAQ.md), feuille de route (docs/FEUILLE-DE-ROUTE.md), politique de confidentialité mise à jour.

## Nouveautés 3.1.2

- **STONY AI dans « Applications installées »** : il apparaît dans Paramètres > Applications de Windows, avec son icône et sa version, et se désinstalle depuis là. La désinstallation arrête d'abord STONY AI et propose d'effacer aussi ses données.
- **Traduction anglaise complétée** pour les derniers textes visibles qui restaient en français.
- **Documents pour la publication** (dossier `docs`) : politique de confidentialité en français et en anglais, liste des 156 routes de l'API générée depuis le code, liste de vérification avant chaque version.
- **Tous les tests d'un coup** : `Tests\Run-All.ps1` lance toutes les suites et affiche le total.

## Nouveautés 3.1.1

- **Rapport de diagnostic en un clic** : Paramètres > État de STONY AI > « Préparer un rapport de diagnostic ». Un zip est créé sur le Bureau avec l'auto-test, l'état de l'app et la fin des journaux, sans aucune clé, mot de passe, fichier personnel ni conversation. Rien n'est envoyé automatiquement.
- **Tests plus fiables** : le numéro de version est lu dans StonyAI.ps1 au lieu d'être recopié dans 28 fichiers de test (une adresse de test avait été abîmée par ces recopies ; elle est corrigée).

## Nouveautés 3.1.0

- **Une seule copie de STONY AI** : au démarrage, les anciennes copies restées en arrière-plan sont arrêtées automatiquement (seulement celles de STONY AI).
- **Mises à jour des logiciels qui ne restent plus bloquées** : winget a 75 secondes au maximum, ne peut plus attendre une réponse au clavier, et un bouton « Réessayer » apparaît avec un message clair.
- **Fichiers protégés des coupures de courant** : réglages, notifications, mode concentration et suivis sont écrits dans un fichier temporaire puis renommés.
- **Page « État de STONY AI » plus complète** : nombre de copies lancées, mémoire et processeur utilisés par STONY AI, état de l'icône de la fenêtre.
- **Installateur plus simple** : il arrête lui-même les anciennes copies, explique « O pour oui, N pour non », vérifie l'installation à la fin et rafraîchit les icônes de Windows.
- **Interface plus légère** : le logo affiché dans l'app passe de 407 Ko à 89 Ko.

## Nouveautés 3.0.14

- **Icône nette dans la barre des tâches, automatiquement** : la pose de l'icône à la bonne taille passe maintenant par la même boucle que l'icône près de l'horloge, avec la méthode vérifiée à la main sur un vrai PC. Un fichier `icon-status.log` indique si l'icône a été posée.

## Nouveautés 3.0.13

- **Correction de l'icône nette** : la recherche de la fenêtre STONY AI échouait (nom de fenêtre mal transmis à Windows), donc l'icône n'était jamais posée. Elle est maintenant trouvée de deux façons indépendantes.

## Nouveautés 3.0.12

- **Icône nette dans la barre des tâches, pour de bon** : Edge donnait à Windows une icône d'une autre taille, que Windows agrandissait. STONY AI pose maintenant lui-même, sur sa propre fenêtre, l'icône à la taille exacte de la barre des tâches (24, 30, 36, 42 ou 48 pixels selon l'échelle d'affichage). Aucun fichier programme n'est écrit, aucun processus n'est arrêté.

## Nouveautés 3.0.11

- **Nouveau logo officiel** : le logo redessiné en haute définition remplace l'ancien partout (interface, notifications, icône de la fenêtre, raccourcis, icône près de l'horloge).
- **Icône claire dans la barre des tâches** : chaque petite taille est calculée à partir du logo haute définition, avec des bords francs et des couleurs un peu plus lumineuses.

## Nouveautés 3.0.10

- **Icône plus claire** : le logo complet est redessiné au pixel près pour chaque taille (dont 36 pixels, la taille de la barre des tâches à 150 %), avec des bords plus francs et des couleurs plus vives.

## Nouveautés 3.0.9

- **Icône de fenêtre enfin nette** : Edge prenait la grande image détaillée et la réduisait lui-même. Toutes les icônes de la fenêtre utilisent maintenant la version nette, avec de nouvelles adresses pour qu'Edge oublie l'ancienne icône gardée en mémoire.

## Nouveautés 3.0.8

- **Icône nette dans la barre des tâches** : aux petites tailles (16 à 48 pixels), le logo est redessiné en couleurs franches à partir de son contour vectoriel, au lieu d'une réduction floue de la grande image.

## Nouveautés 3.0.7

- **Votre logo dans la barre des tâches** : la fenêtre de STONY AI affiche maintenant le logo STONY AI au lieu du globe d'Edge.
- **Nouvelle icône partout** : raccourcis du Bureau et du menu Démarrer, et icône près de l'horloge, avec le logo redessiné (net de 16 à 256 pixels).
- **Aucun autre changement** : fonctions, réglages et données restent identiques.

## Nouveautés 3.0.6

- **Chaque clic est confirmé** : un bandeau gris « En cours : … » apparaît dès qu'une action démarre, puis un bandeau vert « ✓ … » avec le résultat (ou rouge si elle échoue). Plus d'action qui semble ne rien faire.

## Nouveautés 3.0.5

- **Plus de clic « muet »** : si une action échoue, un bandeau rouge dit pourquoi, et l'erreur est notée dans `api-errors.log` (dossier de données de STONY AI) pour pouvoir la corriger.

## Nouveautés 3.0.4

- **Réparation automatique des fichiers abîmés par la 3.0.2** : au premier lancement, la clé parasite « Count » est retirée des fichiers de STONY AI (une seule fois).

## Nouveautés 3.0.3

- **Correctif de la 3.0.2** : la propriété ajoutée pour Windows PowerShell 5.1 s'écrivait dans les fichiers de données (clé « Count » en double) et cassait plusieurs fonctions ; elle est retirée. Les quelques endroits concernés sont corrigés un par un.

## Nouveautés 3.0.2

- **Deuxième test sur Windows 11** : 430 vérifications sur 455 en 3.0.1 ; les dernières différences de Windows PowerShell 5.1 sont corrigées (un seul résultat lu comme une liste vide, fins de ligne Windows qui vidaient la liste des mises à jour winget).
- **Temps d'utilisation juste sur les PC éteints « brutalement »** : quand le PC est coupé sans passer par « Arrêter », la fin de la session est estimée d'après la dernière activité de Windows au lieu d'être ignorée ; l'événement de plantage écrit au démarrage suivant n'efface plus la nouvelle session.
- Tests : IA absente et navigateur fermé simulés, même si Ollama ou Edge tournent sur le PC de test.

## Nouveautés 3.0.1

- **Compatibilité Windows PowerShell 5.1** (celui installé avec Windows) : lecture des listes JSON et des fichiers accentués corrigée. Testé sur Windows 11 Famille : 379 vérifications sur 455 passaient en 3.0.0 ; les échecs venaient surtout de ces deux différences.
- Alerte disque prédictive : une panne annoncée par SMART n'est plus attribuée à tous les disques quand le PC en a plusieurs.

## Nouveautés 3.0

- **Ce que fait STONY AI** (nouvelle page) : ce qu'il gère en ce moment (actif ou arrêté, dernière fois, bouton pour y aller), vos progrès (espace libéré, sauvegardes, réparations, courbe de la note de santé), ce qu'il a fait récemment.
- **Comment ça marche** (nouvelle page) : chaque fonction expliquée simplement, avec son mode (Automatique, Avec votre accord, Lecture seule) et un bouton pour l'ouvrir.
- **Notifications** : historique de toutes les alertes, et option pour les regrouper en un seul résumé par jour à l'heure choisie ; bouton de notification d'essai.
- **Comment faire… sur Windows** : petite base d'aide qui marche sans Internet (capture d'écran, Wi-Fi, PDF, Bluetooth…).
- **Expliquer un message d'erreur** : collez-le, STONY AI dit ce qu'il veut dire et propose la bonne réparation.
- **Alerte disque prédictive** (Diagnostic) : usure et erreurs comparées semaine après semaine, avec une estimation des mois restants et un conseil de sauvegarde.
- **Restauration du système** (Actions) : points de restauration listés, création d'un point, ouverture de l'assistant de Windows.
- **Bilan simple pour un proche** (Rapports) : une page claire sans jargon ni donnée personnelle.
- **Votre semaine en quelques mots** : résumé des faits de la semaine, réécrit par l'IA locale si vous le demandez.
- **Première utilisation en 3 questions**, **couleur d'accent** et **cartes masquables** (Paramètres > Apparence).

Assistant informatique pour Windows 10/11. Le backend reste en PowerShell et l’interface reste en HTML/CSS/JavaScript, servie par une API liée à `127.0.0.1`. Ollama local reste le fournisseur par défaut. Un mode Grok via l’API officielle xAI est optionnel; sans fournisseur connecté, les mesures et diagnostics locaux restent disponibles.

## Smart App Control (Windows 11)

Si Windows affiche « Smart App Control a bloqué un fichier potentiellement dangereux », aucun réglage de STONY AI ne peut l'éviter : Smart App Control bloque les scripts et programmes non signés, et Microsoft indique qu'il n'existe pas d'exception pour une seule application. Les options sont : désactiver Smart App Control dans **Sécurité Windows > Contrôle des applications et du navigateur > Paramètres de Smart App Control** (les mises à jour récentes de Windows permettent de le réactiver ensuite), ou distribuer STONY AI signé avec un certificat de signature de code reconnu. Avant d'extraire le zip, ouvrez ses **Propriétés** et cochez **Débloquer**; l'installateur retire aussi cette marque sur la copie installée.

## Nouveautés 2.38.1

- **Correction : la nouvelle version s'affiche vraiment.** Si une version plus ancienne de STONY AI tournait déjà (lancée au démarrage de Windows, depuis un autre dossier, ou restée en arrière-plan), ouvrir STONY AI rouvrait l'ancienne. Désormais la nouvelle version lui demande de s'arrêter et prend sa place. Une version plus récente n'est jamais arrêtée. Aucun autre programme n'est touché.

## Nouveautés 2.38

- **Plan d'alimentation conseillé** (Actions) : STONY AI dit si le plan actuel convient (batterie ou secteur) et propose le bon ; il ne change rien sans votre accord, et le changement s'annule en un clic.
- **Mode concentration** (Actions) : coupe les notifications de Windows et de STONY AI pendant 25 min à 2 h, avec Performances élevées si le PC est branché (en option). Tout est rétabli à la fin, même si STONY AI a été fermé entre-temps (au lancement suivant). Aucun programme n'est fermé.
- **OneDrive : place sur ce PC** (Recherche et mémoire) : ce qui est gardé sur le PC ou seulement en ligne, et les gros fichiers anciens à « libérer » (lecture des attributs seulement, rien n'est téléchargé).
- **Place pour la prochaine grosse mise à jour** (Diagnostic) : place libre sur le disque système, ce qu'il manque, et ce qui peut être récupéré (Windows.old, fichiers de mises à jour, temporaires, vieux installateurs), avec le bon bouton.
- **Température** (Diagnostic) : celle que Windows publie, avec le maximum sur 24 h ; une valeur figée ou absente est dite telle quelle.

## Nouveautés 2.37

- **Temps d'utilisation** (Diagnostic) : heures où le PC était allumé et pas en veille, jour par jour sur 7 jours, comparées à la semaine précédente, reconstituées depuis le journal de Windows (démarrage, arrêt, veille, réveil).
- **Trouver un réglage Windows** (Actions) : écrivez « luminosité », « imprimante », « mode sombre »… et STONY AI ouvre la bonne page des Paramètres. Liste fermée de 42 pages, rien n'est modifié.
- **Ajoutés au démarrage, avec leur date** (Actions) : programmes, raccourcis et tâches planifiées qui se lancent à l'ouverture de session, avec la date d'ajout ; ceux retirés sont notés aussi.
- **Imprimantes et appareils** (Diagnostic) : imprimante hors ligne, sans papier, capot ouvert, documents en attente (avec « Débloquer l'impression ») ; appareils vus branchés puis débranchés (casque, souris, disque…).
- **Activation de Windows** (Diagnostic) : activé ou non, type de licence, période de grâce ; une activation KMS sur un PC personnel est signalée (souvent un outil d'activation illégal).

## Nouveautés 2.36

- **Navigateurs et réseau** (page Sécurité, lecture seule) : page d'accueil, pages au démarrage et moteur de recherche inhabituels dans Chrome, Edge, Brave et Firefox ; extensions installées hors du magasin ou non signées ; fichier hosts qui détourne ou bloque des sites sensibles (banque, mises à jour, antivirus) ; proxy actif vers un autre ordinateur. Chaque point « à vérifier » vient avec quoi faire ; STONY AI ne change rien.
- **Coupures d'Internet** (Diagnostic) : relevées chaque minute d'après Windows, sans requête envoyée ; nombre, durée totale, plus longue, et heure à laquelle elles reviennent souvent (box ou appareil qui redémarre à heure fixe ?). Un simple clignotement n'est pas compté.
- Aucune donnée de navigation n'est lue : seulement les réglages et la liste des extensions.

## Nouveautés 2.35

- **Vieux installateurs** (Recherche et mémoire > Alléger le PC) : les .exe/.msi de plus de 30 jours dans Téléchargements, avec « déjà installé » quand le programme est présent ; mis à la corbeille d'un clic, récupérables. Option d'entretien : ceux de plus de 60 jours, tout seuls.
- **Ranger le Bureau** : les fichiers qui traînent sont rangés par type dans « Rangé par STONY AI » sur le Bureau ; les raccourcis restent ; annulable. Option d'entretien : chaque semaine, fichiers de plus de 7 jours.
- **Logiciels peu utilisés** : liste indicative d'après Windows (pas lancés depuis 90 jours ou jamais vus), pilotes et composants Microsoft exclus ; STONY AI ne désinstalle rien et ouvre « Applications installées » de Windows.

## Nouveautés 2.34

- **8 dernières réparations** (en un clic) : vérifier le disque sans le bloquer, libérer l'espace des mises à jour, mémoire virtuelle automatique, mettre à jour l'antivirus, réactiver le pare-feu, analyse rapide antivirus, empêcher la mise en veille des ports USB, chercher un pilote graphique plus récent.
- **8 nouvelles pannes repérées seules** avec la bonne réparation proposée : plantages répétés, erreurs du disque, disque système plein, mémoire virtuelle trop petite, antivirus pas à jour, pare-feu désactivé, tâche planifiée suspecte, carte graphique instable.
- Les **25 réparations automatiques** prévues sont intégrées : 6 se font seules, les autres sont repérées seules et proposées en un clic (elles demandent l'autorisation de Windows ou fermeraient un programme).

## Nouveautés 2.33

- **7 nouvelles réparations en un clic** (Actions > Réparations guidées) : remettre le PC à l'heure, remettre Windows Update en état (anciens dossiers renommés, jamais supprimés), relancer la carte Wi-Fi, relancer le Bluetooth, relancer la recherche Windows, réparer le Microsoft Store, reconstruire le cache des icônes. Les cinq premières demandent l'autorisation de Windows à chaque fois.
- **Pannes repérées toutes seules, avec la bonne réparation proposée** (Actions > Réparations automatiques, bouton « Réparer ») : impression coincée depuis plus de 10 minutes, son arrêté, recherche Windows arrêtée, même mise à jour Windows en échec deux fois (heure du PC proposée si l'erreur est 0x80072F8F), Wi-Fi coupé 5 fois en 24 h.
- Rien de ce lot ne se lance sans vous : ces réparations ferment un service ou demandent les droits administrateur.

## Nouveautés 2.32

- **Réparations automatiques, lot 1** (page Actions) : actives dès que l'entretien automatique est activé, sans droits administrateur et sans jamais fermer un programme. Automatiques : proxy bloqué désactivé (annulable), nouveau programme au démarrage sans éditeur vérifié désactivé (annulable), « Performances élevées » sur batterie remis en mode normal puis rétabli au branchement, OneDrive arrêté relancé, caches de Teams, Discord, Slack et Zoom vidés quand ils sont fermés, téléchargements inachevés de plus de 7 jours mis à la corbeille.
- **Vous prévient avec la solution** (car il faudrait fermer des programmes) : application qui plante en boucle, redémarrage en attente depuis plus de 3 jours, barre des tâches figée.
- Chaque réparation peut être désactivée ; chacune est vérifiée et notée dans le journal ; les dernières réparations s'affichent avec un bouton Annuler quand c'est possible.

## Nouveautés 2.31

- **Anciennes versions gardées** : avant de remplacer sur le disque de sauvegarde un fichier que vous avez modifié, STONY AI garde l'ancienne copie (dossier .versions). Rien n'est supprimé de lui-même ; un bouton permet, si vous le voulez, d'effacer les versions de plus de 90 jours.
- **Vérifier la sauvegarde** : STONY AI relit des fichiers sur le disque et compare leur empreinte avec l'original ; une copie abîmée est recopiée à la passe suivante. Vérification automatique une fois par mois quand le disque est branché, ou à la demande.
- **Retrouver et restaurer un fichier** (carte Sauvegarde) : recherche par mots du nom, restauration de la dernière copie ou d'une ancienne version. Jamais d'écrasement : si le fichier existe encore, la copie restaurée est posée à côté avec « (restauré le …) » ; un fichier perdu revient à sa place.

## Nouveautés 2.30

- **Windows : version et support** (Diagnostic) : votre version de Windows et la date de fin des mises à jour de sécurité publiée par Microsoft (Windows 10 : support terminé le 14 octobre 2025, mises à jour étendues ESU jusqu'au 12 octobre 2027 pour les PC inscrits ; Windows 11 : date selon la version), avec quoi faire.
- **PC prêt pour Windows 11 ?** : processeur, mémoire, disque, UEFI, démarrage sécurisé, TPM 2.0, chaque point expliqué ; ce qui ne se lit pas sans droits administrateur est dit « à vérifier », jamais deviné.
- **Codes d'erreur expliqués** : 35 codes courants (Windows Update, installation, système) en clair avec quoi faire ; aussi dans l'Assistant (« j'ai l'erreur 0x80070005 ») et pour les **mises à jour Windows en échec** lues dans le journal.
- **Préparer un nouveau PC** (Rapports) : liste de vos logiciels, imprimantes et réseaux Wi-Fi enregistrés, sans aucun mot de passe.

## Nouveautés 2.29

- **Ce mois-ci comparé au mois dernier** (page Rapports) : santé du PC, charge du processeur, mémoire, remplissage du disque, plantages, espace libéré, entretien, sauvegardes et réparations, avec Mieux / Moins bien / Stable et un résumé en clair. Deux choix : mois en cours comparé jour pour jour à la même période du mois précédent, ou dernier mois complet.
- **Moyennes par jour gardées dans le temps** : l'historique minute par minute ne couvre qu'environ 14 jours ; STONY AI en garde maintenant une moyenne par jour, pour pouvoir comparer des mois entiers. Sans au moins 3 jours mesurés dans chaque période, il le dit au lieu de conclure.
- **Rapport mensuel** : nouvelle section « Comparé au mois précédent ». Dans l'Assistant : « mon PC va mieux que le mois dernier ? » donne la réponse tout de suite. Le tout est aussi traduit en anglais.

## Nouveautés 2.28

- **Anglais complet** : les textes calculés par le service sont maintenant traduits aussi : auto-test, contrôles du Diagnostic, score de sécurité, confidentialité, catalogue d'outils, réparations guidées, lenteur, prévision du disque, matériel, Wi-Fi, batterie, pilotes, écrans bleus, résumé du jour, réponses instantanées, messages d'erreur (environ 700 phrases et 200 modèles de phrases avec chiffres).
- **Couverture mesurée** : une suite de tests interroge le vrai service et vérifie que ses réponses ressortent en anglais (100 % sur les écrans testés).
- **Notes de version** : elles restent en français (texte du README), avec une mention en mode anglais ; les dates longues et ce que vous écrivez ne sont jamais traduits.

## Nouveautés 2.27

- **Version portable** (Paramètres > Version portable) : STONY AI se copie sur une clé USB ou un disque externe USB, copie vérifiée (empreintes SHA-256). Sur n'importe quel PC Windows, double-cliquez sur Ouvrir-STONY-AI.vbs dans « STONY AI portable » : les données restent dans le dossier Donnees de la clé, rien n'est installé ni lancé au démarrage du PC utilisé. Une mise à jour de la clé garde ses données. Clé en lecture seule : repli sur le PC, signalé dans l'auto-test. La clé xAI (chiffrée pour un compte Windows) est à ressaisir sur un autre PC.
- **Interface en anglais** (Paramètres > Langue / Language) : menus, titres, boutons, aides, messages de l'interface et fenêtres de confirmation (environ 800 textes), traduction locale sans service externe. L'assistant IA répond en anglais. Les textes calculés par le service (diagnostics, auto-test, réponses instantanées, catalogue d'outils) restent en français pour l'instant.
- **Copie installée et copie sur clé côte à côte** : chacune a son propre verrou et ses propres données ; ouvrir l'une ne propose plus de fermer l'autre comme si elle était bloquée.

## Nouveautés 2.26

- **LM Studio** comme troisième moteur d'IA, local (serveur compatible OpenAI sur http://127.0.0.1:1234) : détection des modèles, chat en flux, résumés, auto-test.
- **Niveau des explications** dans l'Assistant : simples, normales ou techniques.
- **Sources des réponses** : sous chaque réponse, ce sur quoi l'IA s'est appuyée (mesures de ce PC et leur heure, vos notes, cas déjà rencontrés) ; consigne de dire « je ne sais pas » plutôt qu'inventer.
- **Questions suggérées** selon l'état réel du PC, et **export d'une conversation** en texte.
- **Écrans bleus expliqués** (Diagnostic) : codes d'arrêt lus dans les rapports Windows, traduits en français avec une piste.

## Nouveautés 2.25

- **Réseau et Wi-Fi** (Diagnostic) : nom du réseau, signal, bande, débit de liaison, sécurité (réseau ouvert, WEP/TKIP, WPA ancien signalés), coupures des 7 derniers jours, conseils.
- **Test de débit** sur clic et après accord (environ 20 Mo depuis speed.cloudflare.com) : débit, temps de réponse et verdict en clair ; historique.
- **Santé de la batterie** à partir du rapport officiel de Windows : capacité restante, cycles, conseils.
- **Pilotes et périphériques en erreur**, avec le sens du code et la marche à suivre.
- **Mon PC est-il assez puissant ?** : bureautique, visio, photo, montage, jeux, IA locale petite et moyenne.

## Nouveautés 2.24

- **Affichage et accessibilité** (Paramètres) : texte plus grand, contraste renforcé, animations réduites.
- **Voix** : bouton « Écouter » sur les réponses (voix de Windows) et lecture automatique en option ; dictée « Dicter » dans l'Assistant (service en ligne de Microsoft, avec accord préalable).
- **Mini-fenêtre** : santé, mesures, entretien et ne pas déranger dans une petite fenêtre.
- **Visite guidée** des pages principales.
- **Protection des données de STONY AI** : copie quotidienne des réglages (7 jours), fichier abîmé détecté et remis d'un clic.
- **Nouveautés** consultables dans Paramètres, **export CSV** de l'historique depuis Diagnostic.

## Nouveautés 2.23

- **Score de sécurité sur 100** (page Sécurité) : antivirus, définitions, dernière analyse, pare-feu, chiffrement du disque, UAC, mises à jour, Bureau à distance, SMBv1, compte Invité, démarrage sécurisé, compte du quotidien ; calculé seulement sur ce que Windows renseigne, avec la marche à suivre.
- **Tâches planifiées à vérifier** : programmes lancés depuis Temp ou Téléchargements, PowerShell encodé, lanceurs de scripts détournés, téléchargements, fenêtres cachées.
- **Nouveaux ports ouverts** vers le réseau depuis le relevé de la veille.
- **Mon PC est-il prêt si je le perds ?** : sauvegarde, chiffrement, clé de récupération, localisation.
- Lecture seule : rien n'est modifié.

## Nouveautés 2.22

- **Pourquoi mon PC est lent ?** (Diagnostic, et dans l'Assistant) : processeur, mémoire, disque, téléchargement, tâches Windows connues (antivirus, mises à jour, indexation), programme qui grossit en mémoire, redémarrage conseillé ; conseils en clair, rien n'est fermé à votre place.
- **Fuites de mémoire** : programmes qui grossissent sans arrêt repérés (mesure toutes les 10 minutes).
- **Prévision du disque plein** à partir de la tendance sur 14 jours (aussi : « quand mon disque sera plein ? »).
- **Où est passé mon espace ?** : dossiers et fichiers les plus lourds de vos dossiers personnels.
- **Chronologie** : services Windows arrêtés de façon inattendue.

## Nouveautés 2.21

- **Rapports** (page Rapports) : « pour un technicien » et « du mois » (automatique en début de mois, réglable), en HTML imprimable en PDF ; nom d'utilisateur, nom du PC et chemins personnels masqués, aucune conversation ni note.
- **Exporter / importer mes réglages** (Paramètres) : entretien, rappels, routines, sauvegarde, mémoire des conversations ; jamais la clé API ni les données personnelles ; routines revalidées à l'import, dossiers autorisés à redonner sur le nouveau PC.
- **Mode batterie** : sur un portable débranché, les tâches automatiques attendent le secteur (désactivable).
- **État de STONY AI** : mémoire et processeur utilisés par STONY AI, erreurs des 7 derniers jours.
- **Palette de commandes** : Ctrl+Maj+K (Ctrl+K reste la recherche de Copilot).

## Nouveautés 2.20

- **Mémoire des conversations** (Assistant, sur option) : conversations enregistrées sur ce PC, retrouvables par mot-clé, reprises ou effacées ; un court résumé rejoint la mémoire de connaissance pour que l'assistant s'en souvienne.
- **Routines** (Tâches) : chaque jour, certains jours, à l'ouverture de session ou à intervalle ; actions choisies dans une liste sûre (rappel, entretien, sauvegarde, état du PC, diagnostic, ouvrir une application ou un site) ; trois modèles prêts.
- **Ne pas déranger** : notifications et tâches automatiques en pause 1 h, 3 h ou jusqu'au lendemain matin.
- **Résumé à l'ouverture** (Vue d'ensemble) : santé, plantages, entretien, sauvegarde, redémarrage conseillé, routines du jour.
- **Ce que STONY AI a fait pour vous** : compteurs tirés du journal, sans estimation.

## Nouveautés 2.19

- **Réparations guidées** (Actions) : point de restauration, fichiers de Windows (DISM + SFC), connexion Internet (DNS, Winsock, TCP/IP), impression bloquée, son disparu, barre des tâches figée. Catalogue fermé de scripts écrits à l'avance, confirmation à chaque fois, autorisation Windows quand il le faut, point de restauration proposé avant les grosses réparations, mesure avant/après et historique.

## Nouveautés 2.18

- **Retrouver un fichier en langage courant** (Recherche et mémoire, et dans l'Assistant : « trouve le PDF de la facture d'avril ») : type, période, taille et mots du nom compris localement, sans IA, dans les dossiers personnels et autorisés. Bouton « Afficher » dans l'Explorateur.
- **Fichiers en double** : contenu vérifié octet par octet (SHA-256) ; vous choisissez la copie à garder, les autres vont à la corbeille Windows (récupérables). Revérification juste avant la suppression.
- **Captures d'écran** (option de l'entretien) : rangées par mois, y compris celles qui traînent sur le Bureau ; annulable.
- **Mises à jour des logiciels** (Actions) : liste winget, mise à jour d'un clic ou tout d'un coup, suivi de chaque installation.
- **Ce qui ralentit le démarrage** (Actions) : durée du dernier démarrage et programmes signalés par Windows, avec désactivation guidée.

## Nouveautés 2.17

- **Sauvegarde automatique** (Vue d'ensemble) : vos dossiers (Documents, Images, Bureau ou autre) sont copiés sur une clé USB ou un disque externe dès qu'il est branché, chaque jour ou chaque semaine. Seuls les fichiers nouveaux ou modifiés sont copiés, par tranches ; rien n'est jamais supprimé ; le disque est reconnu même si sa lettre change ; arrêt propre si le disque est plein ; fichiers OneDrive « en ligne seulement » ignorés.
- **Rappels** : redémarrage conseillé après 7 jours sans redémarrage, bilan de santé chaque lundi.
- **Bilan de la semaine** (Diagnostic) : note de santé sur 100 enregistrée chaque jour, moyenne par semaine sur 9 semaines.
- **Chronologie du PC** (Diagnostic) : démarrages, arrêts brutaux, écrans bleus, mises à jour Windows, installations et actions de STONY AI sur 7, 30 ou 90 jours.
- **État des disques détaillé** : usure SSD, température, erreurs et heures d'utilisation quand Windows les donne.

## Nouveautés 2.16

- **Réponses instantanées** dans l'Assistant pour les questions de mesure (espace disque, RAM, processeur, durée d'allumage, version, heure, bilan de l'entretien), sans attendre l'IA. Chaque réponse de l'IA affiche le temps jusqu'au premier mot et le temps total. Le modèle Ollama reste chargé 30 minutes au lieu de 5.
- **Entretien automatique étendu** : caches des navigateurs fermés (Edge, Chrome, Firefox ; jamais cookies ni mots de passe), vieux rapports d'erreurs, et en option la corbeille au-delà de 30 jours. Résumé du jour en notification et bilan sur 7 jours.
- **Auto-test** (Paramètres) : Ollama, modèle installé, démarrage avec Windows, entretien, notifications, Smart App Control, Edge, avec la marche à suivre. Une alerte apparaît sur la Vue d'ensemble si quelque chose bloque.

## Nouveautés 2.15

- **Entretien automatique** (carte sur la Vue d'ensemble) : une fois activé, STONY AI supprime seul les fichiers temporaires inutiles et relance la connexion quand le DNS se bloque, sans confirmation à chaque fois. Option : ranger les Téléchargements de plus de 30 jours par type (annulable, jamais de suppression). Aucun programme fermé, aucun droit administrateur. Détails dans `AUDIT-STONY-AI-2.14.md`.

## Nouveautés 2.14

- Interface Copilot 2.13 conservée ; plus aucun défilement horizontal (menu, tableaux), vérifié en 4 tailles et 2 thèmes.
- Diagnostic : contrôle « Plantages / écrans bleus (7 j) » et carte « Avant / après une réparation ».
- Recherche et mémoire : « Mémoire de connaissance » avec recherche par le sens locale (`ollama pull nomic-embed-text`), repli déclaré sur les mots-clés, et pistes d'amélioration.
- Docteur IA plus rapide (bilan récent réutilisé), modèle réveillé à l'ouverture de l'Assistant, notes de connaissance pertinentes jointes aux questions.
- Icône STONY AI sur le Bureau et dans le menu Démarrer : ouverture comme une application, sans fenêtre PowerShell ; une ancienne copie bloquée peut être redémarrée.
- Suite de tests `Tests\Run-Tests-214.ps1`. Détails, vérifications et limites : `AUDIT-STONY-AI-2.14.md`.

## Installation

1. Décompressez le paquet dans un dossier neuf.
2. Ouvrez PowerShell dans ce dossier et lancez `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-STONY-AI.ps1`.
3. L’installateur arrête proprement l’ancienne instance si elle répond, copie les fichiers dans `%LOCALAPPDATA%\Programs\STONY AI`, vérifie l’interface installée et crée un raccourci dans le menu Démarrer. Les paramètres et projets de `%APPDATA%\STONY AI` ne sont pas remplacés.

Pour remplacer une ancienne version, lancez le même installateur depuis le nouveau dossier. Si STONY AI est actif, il demande un arrêt local sécurisé avant la copie; s’il ne peut pas l’arrêter, il interrompt l’installation et vous demande de fermer l’application plutôt que de laisser une mise à jour partielle. Relancez ensuite depuis le menu Démarrer. Dans **Paramètres > Version et installation en cours**, vérifiez la version et le dossier réellement utilisés.

L’installation ne demande pas de droits administrateur. Lors d’une nouvelle installation, le démarrage automatique est proposé avec **oui par défaut**; une préférence déjà existante est conservée lors d’une mise à jour. Il lance le service local en lecture seule, sans précharger Ollama ni démarrer de nouvelles tâches. Pour le désactiver explicitement depuis PowerShell, utilisez `.\Install-STONY-AI.ps1 -DisableAutoStart`; pour le réactiver, `.\Install-STONY-AI.ps1 -EnableAutoStart`. Pour désinstaller, lancez `Uninstall-STONY-AI.ps1` depuis le dossier installé. Les paramètres et journaux dans `%APPDATA%\STONY AI` sont conservés.

Ollama et le modèle restent à installer séparément si vous souhaitez utiliser l’IA locale. STONY AI ne télécharge aucun modèle. Vous pouvez aussi configurer une clé personnelle xAI dans **Paramètres** pour utiliser Grok; STONY AI ne fournit pas de clé et n’envoie rien à xAI sans activation et consentement explicites.

Au premier lancement, le guide propose trois entrées : lancer le diagnostic local, poser une question à l’IA ou créer une tâche. Le diagnostic reste disponible sans fournisseur IA; les réponses conversationnelles et la planification libre nécessitent Ollama et un modèle installé, ou un compte/API xAI configuré. Le guide peut être masqué et réapparaît après une nouvelle version majeure de ce parcours.

## Diagnostic de démarrage

À l’ouverture de session, STONY AI démarre une collecte locale en lecture seule. Les contrôles détaillés sont mis en cache et partagés entre les fenêtres; ils sont actualisés à l’ouverture de la page Diagnostic ou avec « Analyser maintenant », jamais en boucle depuis l’accueil. L’accueil montre d’abord la carte système; l’inventaire des tailles logicielles et le scan des fichiers volumineux ne commencent qu’après un clic explicite. Les mesures instantanées de la carte système restent actualisées à une fréquence réglable de 5 à 60 secondes (10 secondes par défaut). Le contrôle de connectivité envoie un seul ping ICMP vers `1.1.1.1`; il ne transmet aucun contenu personnel ni télémétrie.

STONY AI identifie le type probable de PC, le fabricant et le modèle, Windows, le processeur, la RAM, les cartes graphiques et les volumes fixes. Les données viennent des informations exposées par Windows et le firmware; un fabricant peut omettre le type de châssis. Aucun numéro de série ni identifiant matériel unique n’est collecté. Une icône STONY AI apparaît dans la zone de notification Windows pour signaler l’activité et afficher les alertes même si le tableau de bord est fermé. Son menu permet d’ouvrir ou d’arrêter STONY AI.

Les alertes se déclenchent à partir des mesures observées : RAM à 90 % pendant 30 secondes, CPU à 90 % pendant 30 secondes et chaque volume fixe à 90 % d’espace utilisé. Elles se réarment quand la RAM/CPU repasse sous 85 % ou qu’un disque repasse sous 88 %. La fréquence d’échantillonnage choisie dans les paramètres détermine la rapidité de détection; à 60 secondes, un pic très bref peut ne pas être observé. STONY AI propose alors son analyse, mais ne tue pas les applications et ne supprime aucun fichier.

Sur l’accueil, la carte système précède les analyses coûteuses. L’inventaire des applications et le scan des fichiers se lancent uniquement à la demande. L’inventaire utilise la taille publiée par Windows quand elle existe; sinon, il additionne les fichiers du dossier d’installation s’il se trouve sous Program Files ou `%LOCALAPPDATA%\Programs`. L’estimation de dossier est limitée à 3 000 entrées au total et 500 par application, ignore les liens/jonctions et ne lit pas le contenu des fichiers. Une estimation marquée **partielle** est un minimum observé. Les logiciels du Microsoft Store, les fichiers partagés et les dossiers protégés peuvent rester inconnus ou fausser les totaux. Le diagnostic donne aussi l’inventaire des applications dont la taille est indisponible. Les fichiers volumineux sont analysés séparément dans les dossiers accordés dans **Missions > Accès**; ce scan est limité à 5 000 entrées. Un gros fichier ou un logiciel lourd ne suffit pas à prédire un plantage; la liste des processus signale à part la pression CPU/RAM mesurée.

La carte SVG interactive de l’accueil est désormais le premier contenu après le titre; elle relie visuellement le boîtier PC aux composants et le clavier permet aussi de les sélectionner. C’est une représentation de navigation, pas une image exacte du matériel. Le statut du service vient du backend local, au lieu d’un indicateur vert permanent. Une donnée non mesurable apparaît comme **indisponible**. Le thème suit Windows au premier lancement, puis conserve le choix manuel. Les réponses d’erreur du chat et des enquêtes affichent désormais le détail utile; l’inventaire et le scan d’accueil peuvent réessayer après une erreur temporaire.

L’interface 2.13/2.14 conserve la navigation adaptée aux petits écrans et place la carte système avant les analyses coûteuses sur l’accueil. Le titre affiche la version du service réellement lancé; la page Paramètres montre aussi le dossier du programme et celui des données. Le bilan distingue l’indice d’alertes de la couverture des contrôles lisibles. Les demandes simultanées de diagnostic partagent un résultat récent; une seule collecte Windows peut être active à la fois, afin de garder l’interface réactive. Les inventaires de logiciels et de fichiers sont déclenchés uniquement à la demande. Les tâches ponctuelles pilotées par UI Automation sont sauvegardées dans le stockage chiffré commun aux projets et peuvent être reprises manuellement après redémarrage, sans répéter une étape incertaine. Google Meet est reconnu comme site web connu. Le mode de réponse rapide réduit l’historique et la génération. Les actions simples reconnues sont planifiées directement par des règles locales; les tâches plus complexes utilisent le fournisseur choisi, avec les applications, sites, outils et dossiers autorisés comme contexte.

Dans **Missions** et **Projets**, écrivez une demande complète comme à un assistant : objectif, détails, ordre, contraintes et résultat attendu. Le planificateur doit conserver les résultats demandés et les dépendances, ordonner jusqu’à 12 actions, et distinguer les actions possibles des parties non prises en charge. Si la cible ou l’effet reste ambigu, il affiche une question et bloque le lancement jusqu’à une nouvelle demande. Une partie non prise en charge peut ouvrir une recherche proposée, mais DuckDuckGo n’est contacté qu’après une seconde confirmation explicite. La recherche ne télécharge rien, n’installe rien et ne modifie pas le programme; une procédure issue du Web doit être vérifiée et enregistrée manuellement. Un plan qui dépasse 12 actions n’est jamais exécuté en partie. Les projets font analyser la demande entière en une seule requête, puis affichent le plan global. Une mission approuvée est conservée dans le stockage chiffré commun aux projets : chaque étape et son résultat sont sauvegardés avant de continuer. Après redémarrage, la mission reprend au dernier résultat enregistré; une étape interrompue ou incertaine exige une vérification manuelle et n’est pas répétée automatiquement. Les résultats et références aux fichiers produits sont conservés jusqu’à suppression de la mission ou purge complète. « Ouvre Chrome et installe Visual Studio » ouvre Chrome comme application Windows puis propose le site officiel Microsoft; l’utilisateur doit encore lancer et confirmer le téléchargement et l’installation. Les résultats de recherche sont des données non fiables.

Cette compréhension libre dépend du modèle configuré; seules les phrases qui correspondent sans ambiguïté à une action locale connue évitent l’appel au modèle. En cas de doute sur une formulation, regardez le résumé, les questions et chaque étape avant d’approuver. Le catalogue fermé et les droits sur les dossiers continuent de limiter ce qui peut réellement être exécuté.

### Modèle Grok via xAI (optionnel)

Dans **Paramètres > Fournisseur IA**, sélectionnez **Grok — API xAI**, indiquez un modèle autorisé par votre compte (par défaut `grok-4.7`) et collez votre propre clé API. La clé est chiffrée avec DPAPI pour le compte Windows courant, enregistrée séparément des paramètres, jamais renvoyée à l’interface après sauvegarde et exclue du journal d’audit. Elle peut être effacée depuis la même page. Les échanges utilisent HTTPS vers `api.x.ai`; aucun téléchargement ni installation n’est effectué.

L’activation exige une case de consentement. En mode xAI, les requêtes et l’historique utile au modèle peuvent être accompagnés des mesures PC, de la mémoire, des fenêtres/contrôles visibles, des applications installées et des dossiers autorisés selon la fonctionnalité utilisée. Ces données quittent l’ordinateur et l’API peut être payante; vérifiez les tarifs et les règles de conservation de xAI. N’envoyez aucun mot de passe, code, secret ou contenu que vous ne souhaitez pas transmettre. Le mode **Ollama** reste local et peut être resélectionné à tout moment. Une erreur de connexion, de clé, d’accès modèle ou de facturation est signalée; STONY AI ne bascule pas silencieusement vers un autre fournisseur.

### Agent PC

Dans **Missions > Agent PC**, choisissez une fenêtre ouverte ou laissez ce choix vide pour demander l’ouverture d’une application, puis décrivez une tâche en français. Après l’autorisation de départ, la tâche est enregistrée dans `%APPDATA%\STONY AI\projects\state.bin`, chiffrée par DPAPI pour le compte Windows courant. L’agent observe les fenêtres et contrôles UI Automation accessibles, propose une action à la fois, l’exécute, puis observe de nouveau. Une tâche est limitée à 24 actions et vous pouvez l’arrêter à tout moment. Les actions ciblant l’envoi, la suppression, l’achat, la validation, l’enregistrement ou la fermeture demandent une confirmation supplémentaire. Les champs marqués comme mots de passe sont exclus de l’observation et l’agent ne peut pas les remplir.

Les tâches Agent PC en cours ne démarrent pas automatiquement après un redémarrage : elles passent en pause et doivent être reprises depuis **Tâches Agent PC enregistrées**. Une étape dont l’action avait commencé mais dont le résultat n’a pas été sauvegardé passe en **vérification nécessaire**. Vérifiez la fenêtre, puis choisissez de confirmer sans répétition ou de réessayer après un avertissement de doublon. Une étape planifiée mais non lancée est abandonnée et recalculée au prochain démarrage. Les journaux, résultats, fenêtre ciblée et paramètres de l’étape sont conservés chiffrés; supprimez l’historique ou utilisez la purge complète pour les effacer.

Le pilotage se limite aux contrôles que Windows expose via UI Automation. Les dialogues administrateur, captchas, champs personnalisés, commandes terminal et certains éléments d’applications web ou natives peuvent être inaccessibles. Le texte visible des contrôles est envoyé au modèle configuré pour planifier la prochaine action; avec Ollama, il reste local. En mode xAI, il est transmis à xAI selon le consentement donné dans les paramètres. L’agent ne peut donc pas garantir toutes les tâches dans toutes les applications.

### Évolution par apprentissage local

Après une mission réussie, l’Agent PC propose de retenir la consigne comme procédure. Vérifiez et modifiez le texte avant de l’enregistrer : seule cette procédure validée sera conservée, puis incluse automatiquement dans les plans ultérieurs comme contexte facultatif. Les compétences sont limitées à 20, peuvent être supprimées séparément et sont effacées par la purge complète. STONY AI ne modifie pas son propre code, n’installe pas de nouveaux outils et ne télécharge pas de modèles. Ce mécanisme améliore la réutilisation de vos méthodes, sans apprentissage des captures d’écran ni des valeurs saisies.

Les missions peuvent extraire et rechercher le texte des fichiers DOCX et XLSX, en plus des formats texte. Elles peuvent créer des documents Word simples à paragraphes et des classeurs Excel simples à partir de texte tabulé ou CSV. La mise en page Word, les formules Excel, les graphiques, les anciens formats DOC/XLS et les PDF ne sont pas pris en charge; une sauvegarde `.stony-bak` est créée avant remplacement.

### Écart avec un assistant généraliste

STONY AI est un assistant Windows, pas un modèle généraliste doté des mêmes capacités, connaissances ou services cloud que les grands assistants. Il utilise le fournisseur choisi et les actions d’un catalogue fermé. Une demande qu’il ne comprend pas ou qu’aucun outil ne couvre doit être clarifiée ou refusée — il ne faut pas la traiter comme réalisée.

Les principales limites fonctionnelles à combler, par priorité :

1. **Lecture documentaire** : DOCX/XLSX simples seulement; pas de PDF, OCR de scans, formules/classeurs complexes ni mise en page Office fiable.
2. **Navigation web visuelle** : l’Agent PC dépend des contrôles accessibles par UI Automation; pas de pilotage complet d’onglets, de capture visuelle/souris ni d’accès universel aux pages.
3. **Agent PC** : sa tâche et ses résultats sont désormais persistés et reprenables. L’observation reste limitée aux fenêtres et contrôles exposés par UI Automation; le pilotage visuel universel, les onglets Web et les applications protégées ne sont pas couverts.
4. **Santé matérielle et inventaire** : les applications Microsoft Store, températures, batterie selon le matériel, état SMART, GPU détaillé et pilotes restent partiels ou indisponibles lorsque Windows ne les expose pas.
5. **Mémoire et compétences** : les procédures approuvées sont réutilisables, mais STONY AI ne mesure pas automatiquement leur taux de réussite; l’historique de conversation n’est pas conservé après fermeture de la page.
6. **Services et comptes** : les connecteurs Gmail, Calendar et Drive ne sont pas activés; une configuration OAuth dans un projet Google Cloud appartenant à l’utilisateur et une validation des permissions minimales restent nécessaires. Les ressources d’intégration trouvées sont des guides, pas des connecteurs installables, et aucun outil tiers n’a été installé. Aucune commande depuis un téléphone n’est activée; cela nécessite un relais sécurisé, une association d’appareils, une authentification forte et la révocation. Le service reste lié à `127.0.0.1`; il ne doit pas être exposé directement sur Internet.
7. **Réparation vérifiable** : les outils intégrés peuvent rapporter un résultat ou un contrôle ciblé; il n’existe pas de vérification universelle des effets dans toutes les applications. Toute reprise incertaine exige une vérification manuelle et n’est jamais rejouée automatiquement.

Ces limites sont des frontières réelles, pas des boutons manquants : les captchas, mots de passe, achats, envois/publications et dialogues administrateur doivent rester sous contrôle humain. Une nouvelle intégration ne doit pas obtenir d’accès ou de permission simplement parce que le modèle la demande. Les missions et projets enregistrés sont chiffrés par DPAPI pour le compte Windows courant; les missions reprennent au dernier résultat enregistré, et une étape incertaine devient **vérification requise** au lieu d’être répétée. Les résultats restent chiffrés jusqu’à suppression de la mission ou purge complète. Les anciens journaux texte laissés par la 2.8 restent dans le dossier jusqu’à cette purge.

### Mesures actuellement reliées

- CPU, RAM, espace du disque système, volumes fixes et débit réseau : échantillonnage Windows.
- Sécurité : état de Microsoft Defender et profils du pare-feu accessibles.
- Stockage : état rapporté par Windows et espace disponible.
- Autres diagnostics hérités : batterie, dernier démarrage, services essentiels, erreurs système et connectivité, selon les permissions et composants présents.

Les températures, GPU détaillé, pilotes détaillés, BIOS/UEFI et périphériques ne sont pas encore mesurés par cette version. Leur état reste **indisponible** au lieu d’afficher une valeur simulée. Les processus les plus importants en mémoire et CPU sont listés; leur charge CPU est calculée entre deux mesures (au maximum 100 % de la capacité totale du PC). Au premier relevé, la charge CPU par processus est indisponible. L’indicateur de pression ne prédit pas un plantage. STONY AI ne tue ni ne suspend aucun processus.

## Actions et sécurité

- L’API reste liée à `127.0.0.1`, avec un jeton aléatoire par session.
- Les dossiers de mission sont limités aux chemins accordés. Les liens symboliques et jonctions sont refusés par contrôle de l’attribut NTFS `ReparsePoint` sur les segments du chemin, y compris la racine accordée; une erreur de vérification entraîne un refus.
- Les corps JSON sont plafonnés à 2 Mo pendant la lecture, y compris lorsque la longueur HTTP n’est pas annoncée.
- Les outils restent dans un catalogue fermé. Les modifications nécessitent un plan et l’accord de l’utilisateur; les actions à risque élevé demandent une confirmation supplémentaire.
- L’Agent PC n’utilise que les outils UI Automation du catalogue fermé, avec sélecteurs visibles exacts; il ne peut pas exécuter de commande ou de script arbitraire. Chaque action est revalidée par le serveur et une demande d’arrêt interrompt la planification suivante.
- Les compétences apprises sont des procédures textuelles choisies et validées par l’utilisateur. Elles ne peuvent pas ajouter d’outil, de chemin autorisé ou de permission et ne contiennent ni étapes exécutables ni historique d’écran.
- Le nettoyage automatique de fichiers est désactivé, y compris pour les anciens paramètres d’autonomie. Nettoyer Temp ou vider la corbeille exige une action manuelle approuvée; aucun processus n’est arrêté par STONY AI.
- Le préchauffage d’Ollama n’est pas lancé au démarrage pour limiter l’usage mémoire. Le modèle ne se charge qu’à l’usage; les réponses rapides et les plans connus réduisent les calculs nécessaires, sans supprimer la dépendance aux performances du modèle et du PC.
- Le lancement automatique est proposé activé par défaut lors d’une nouvelle installation, mais une préférence existante est conservée lors d’une mise à jour. Il lance uniquement le service local; il ne précharge pas Ollama, ne démarre pas de mission nouvelle, ne nettoie pas Temp, ne ferme pas de processus et ne change pas les paramètres Windows. Ces actions demandent une approbation.
- Le lancement caché et le raccourci du menu Démarrer partagent la même instance du service : ouvrir le raccourci affiche le tableau de bord déjà démarré au lieu de lancer une seconde collecte.

Le « mode test » (`-TestMode`) est réservé aux suites automatisées : il simule les outils qui changeraient le système et indique explicitement qu’aucune action n’a été effectuée.

## Fonctions conservées

STONY AI conserve l’assistant local, les missions avec aperçu et approbation, les projets, les rapports, l’historique, la mémoire contrôlable, la recherche web à confirmer, le catalogue d’outils, la confidentialité, les notifications et l’arrêt d’urgence.

## Données locales et limites

Les paramètres, l’historique et le journal restent dans `%APPDATA%\STONY AI`. Le contenu des conversations n’est pas ajouté au journal d’audit. Le diagnostic teste la connectivité avec un ping ICMP vers `1.1.1.1`. La recherche web, si elle est utilisée, demande une confirmation avant la requête.

La santé d’un PC ne peut pas être résumée à une note universelle : capteurs, droits et matériels varient. STONY AI distingue donc les faits mesurés, les hypothèses et les données indisponibles. La carte des composants est une représentation de navigation et de statut, pas une mesure du matériel en elle-même.

## Tests

Les suites de politique et de confidentialité lancent le backend avec `-TestMode`, afin de ne pas vider la vraie corbeille ni modifier les paramètres système. Les tests directs des limites JSON et des chemins ne dépendent ni d’Ollama ni de l’API :

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-InputSecurity.ps1
```

Les suites API sont disponibles dans `Tests\Run-Tests.ps1`, `Tests\Run-Tests-Policy.ps1`, `Tests\Run-Tests-Security.ps1` et `Tests\Run-Tests-Privacy.ps1`. Elles ont besoin d’un Windows où `HttpListener` peut ouvrir un port local. Voir `AUDIT-STONY-AI-2.14.md` pour les résultats de validation de cette version et les limites restantes.
