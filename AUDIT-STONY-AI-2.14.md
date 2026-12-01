# Bilan STONY AI 3.0.4

- Les données réelles d'un PC qui a fait tourner la 3.0.2 peuvent contenir « "Count": 1 » en double avec « count » : réparées au démarrage (une fois, marqueur `.fix-count-304`), seulement la valeur parasite exacte avec C majuscule.
- Le dernier envoi d'Elie était encore le test de la 3.0.2 (même résumé, version 3.0.2) : la 3.0.3 n'avait pas été installée.

---

# Bilan STONY AI 3.0.3 : correctif de la 3.0.2

- Test Windows de la 3.0.2 : régression (beaucoup de séries en baisse, « duplicated keys 'count' and 'Count' »). Cause : `Update-TypeData` ajoutait une propriété Count à tous les PSCustomObject, que ConvertTo-Json écrivait dans les fichiers. Retiré.
- Remplacé par des corrections ciblées : `MonthCompare` (@() autour du sous-ensemble) et fonctions des tests qui renvoient une liste (`, @(...)`).
- Temps d'utilisation sur le PC d'Elie après la 3.0.2 : 50 h 49 sur 7 jours, 22 sessions à fin estimée (au lieu de 3 min) ; à confirmer par Elie.

---

# Bilan STONY AI 3.0.2 : deuxième test sur Windows

## Test sur Windows 11 Famille (PowerShell 5.1), version 3.0.1
- 430 vérifications sur 455 (379 en 3.0.0) ; Copilot 38/38 ; InputSecurity toujours bloqué (sortie vide, non diagnostiqué).
- Restes : objet seul sans `.Count` en PowerShell 5.1 (corrigé par une propriété Count pour PSCustomObject, seulement en 5.1) ; `WingetParse` vidait les lignes terminées par CRLF (vrai bogue Windows) ; tests dépendants du PC (Ollama et Edge réellement lancés).
- Temps d'utilisation : les événements du PC montrent des arrêts sans événement 13 (Kernel-Power 41 au démarrage suivant). Kernel-Power 41 juste après un démarrage effaçait la nouvelle session ; corrigé, et fin estimée au dernier événement du journal Système (`Heartbeats`, cache 10 min).

---

# Bilan STONY AI 3.0.1 : premier test sur un vrai Windows

## Test sur Windows 11 Famille 26200, PowerShell 5.1, Smart App Control activé (version 3.0.0)
- 379 vérifications sur 455 ; tests Copilot 38/38 (contre 29/38 sous Linux) ; Run-Tests-InputSecurity bloqué plus de 10 minutes.
- Relevés réels cohérents : activation OEM, SSD sain, température 79 °C (zone TZS0), plan Utilisation normale seul disponible, démarrage daté, points de restauration illisibles sans droits administrateur (attendu).
- Problème réel : temps d'utilisation très sous-estimé (3 min, 29 sessions « perdues ») ; le script de test relève maintenant les événements de veille pour le corriger.

## Corrections
- Windows PowerShell 5.1 renvoie un tableau JSON comme un seul objet et lit les fichiers en ANSI : fonction `ConvertFrom-Json` de compatibilité (énumère les tableaux, garde les tableaux imbriqués) et UTF-8 par défaut pour Get-Content / Add-Content / Set-Content / Select-String, dans le service et dans les tests.
- Test 231 : sous Windows, le dossier de sauvegarde porte le nom du PC.
- Disque prédictif : SMART n'indique pas quel disque ; la panne annoncée n'est attribuée que s'il n'y a qu'un disque.

---

# Bilan STONY AI 3.0.0 : tout voir, tout comprendre, les 100 évolutions terminées

## Ce qui change
- `ActivityOverview` (`/api/activity`) : 8 tâches gérées avec état, dernière fois et page à ouvrir ; tuiles de progrès (`Impact`), courbe de la note de santé, 40 dernières actions du journal.
- Notifications : toutes les alertes passent par une file d'entrée (`AlertIn`), notées dans `alerts.jsonl`, montrées tout de suite ou gardées pour un résumé quotidien (`notif.json`). `/api/notifications`, `/api/notifications/test`.
- `DiskPredict` : compteurs de fiabilité (usure, erreurs de lecture, SMART) relevés toutes les 12 h (`disk-rel.jsonl`), comparés à 7–60 jours ; mois restants estimés ; conseil de sauvegarde.
- `ErrorExplain` : codes 0x reconnus via `WinErrorExplain` et 15 familles de messages, réponses FR/EN, réparation ou page proposées.
- `SimpleReport` : page HTML lisible dans Documents\STONY AI Rapports, sans chemin ni donnée personnelle.
- `RestorePoints` / `RestoreOpen` : liste des points (Get-ComputerRestorePoint), création via la réparation existante « restore_point », assistant rstrui de Windows.
- `WeeklySummary` : faits relevés sur le PC ; réécriture par l'IA locale (LM Studio ou Ollama) seulement sur demande, IA en ligne seulement avec accord.
- `OnboardStatus` / `OnboardApply` : trois questions (entretien, notifications, niveau d'explication côté interface).
- Interface : pages « Ce que fait STONY AI » et « Comment ça marche » (catalogue FR/EN, aide locale de 24 fiches, message d'erreur), carte disque prédictif, restauration, bilan simple, apparence (accent, cartes masquables), fenêtre de première utilisation.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-300.ps1` : **13/13** (première utilisation, activité, historique et résumé des notifications, disque prédictif warn puis crit, message d'erreur, bilan simple, restauration, résumé sans IA puis par LM Studio simulé, marqueurs d'interface).
- Chrome : nouvelles pages et cartes en français et en anglais, 4 tailles, clair et sombre, sans débordement, sans erreur JavaScript et sans texte français restant en anglais ; masquer puis réafficher une carte vérifié.
- Non vérifiable ici : vraie bulle de notification Windows, vrais compteurs SMART, Get-ComputerRestorePoint et rstrui réels.

---

# Bilan STONY AI 2.38.1 : la nouvelle version s'affiche vraiment

## Problème signalé
« Quand j'ouvre l'app je ne vois aucun changement. » Le code livré contient bien toutes les cartes (vérifié : aucun identifiant de l'interface retiré entre 2.14 et 2.38, menu identique). Cause trouvée dans le lancement : si une copie de STONY AI tournait déjà et répondait (démarrage automatique, autre dossier, copie restée en arrière-plan), un nouveau lancement rouvrait simplement la fenêtre de cette copie, quelle que soit sa version.

## Correction
- Au lancement, si une copie répond déjà, STONY AI lit sa version (`/api/health`). Si elle est plus ancienne, il lui envoie sa propre commande d'arrêt (`/api/quit`), attend que le verrou soit libéré (15 s au plus), puis démarre. Une version égale ou plus récente est simplement rouverte, jamais arrêtée.
- Aucun autre programme n'est touché.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-2381.ps1` : **4/4** (copie 2.30.0 lancée puis remplacée par 2.38.1 ; une copie 9.0.0 garde la main face à une 2.30.0). Sous Linux, le verrou nommé n'est pas partagé entre processus : la suite utilise `STONY_TEST_SINGLE`, qui le remplace par « une copie répond sur active.port ». Le vrai verrou Windows n'est pas vérifiable ici.

---

# Bilan STONY AI 2.38.0 : énergie et espace

## Ce qui change
- `PowerAdvice` / `PowerApply` : plan actif (powercfg /getactivescheme), plans du PC (powercfg /list, liste fermée), batterie ou secteur. Conseil seulement ; application sur clic confirmé, plan précédent gardé dans `power-prev.json` pour l'annulation. Un plan absent du PC est refusé.
- `FocusStart` / `FocusEnd` / `FocusTick` : `ToastEnabled` (HKCU\…\PushNotifications) à 0, « Ne pas déranger » de STONY AI, Performances élevées sur secteur en option. L'état d'origine est écrit dans `focus.json` avant tout changement ; fin manuelle, à l'heure prévue, ou au lancement suivant si STONY AI était fermé. Historique dans `focus-history.jsonl`. Aucun processus arrêté.
- `OneDriveSpace` : dossiers OneDrive (variables d'environnement et comptes), attributs RECALL_ON_DATA_ACCESS / OFFLINE / PINNED / UNPINNED ; gros fichiers (≥ 50 Mo) non modifiés depuis 90 jours. « Afficher » ouvre l'Explorateur sur un fichier de l'analyse uniquement.
- `UpgradeSpace` : place libre du disque système, besoin indicatif 20 Go (10 Go minimum) ; Windows.old, SoftwareDistribution\Download, temporaires, corbeille, vieux installateurs.
- `CpuTemp` / `TempTick` : Win32_PerfFormattedData_Counters_ThermalZoneInformation, sinon MSAcpi_ThermalZoneTemperature ; relevé toutes les 10 minutes dans `temps.jsonl` ; valeur figée repérée.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-238.ps1` : **14/14** sur données simulées (conseil batterie et secteur, application, annulation, plan inconnu refusé ; concentration lancée, double lancement refusé, arrêt et fin automatique avec tout rétabli ; OneDrive local/en ligne/épinglé ; place manquante et pistes classées ; température chaude, figée, absente).
- Chrome : cinq cartes en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur. Corrigés : case à cocher sur sa propre ligne, décimales anglaises (8.0 GB).
- Non vérifiable ici : vrai powercfg, effet réel de ToastEnabled selon la version de Windows, vrais attributs OneDrive, vraies zones thermiques.

---

# Bilan STONY AI 2.37.0 : le PC au quotidien

## Ce qui change
- `PcUsage` : sessions reconstituées depuis le journal Système (Kernel-General 12/13, Kernel-Power 42/107/506/507, Power-Troubleshooter 1, Kernel-Power 41). Découpage à minuit, doublons de réveil fusionnés, session terminée par un arrêt brutal ignorée et comptée à part. 7 jours plus semaine précédente.
- `SettingsFind` / `SettingsOpen` : liste fermée de 42 pages `ms-settings:` ; recherche par mots-clés français et anglais (sans accents) ; toute clé hors liste est refusée (400), la route exige POST.
- `StartupDated` : Run HKCU/HKLM, dossiers Démarrage, tâches planifiées à l'ouverture de session ou au démarrage (hors \Microsoft\). Date de première apparition notée dans `startup-seen.json` (relevé toutes les 30 minutes), date du raccourci, date d'enregistrement de la tâche ; entrées retirées gardées 60 jours. Lecture seule.
- `DeviceAudit` : imprimantes via Win32_Printer (hors ligne, erreurs détectées, file d'attente) ; appareils présents (Get-PnpDevice -PresentOnly) relevés toutes les 30 minutes dans `devices-seen.json` pour repérer ceux débranchés.
- `WinActivation` : SoftwareLicensingProduct (LicenseStatus, ProductKeyChannel, GracePeriodRemaining, serveur KMS) ; KMS sur 127.x = danger, KMS hors domaine = à vérifier.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-237.ps1` : **13/13** sur données simulées (sessions qui passent minuit, doublon de réveil, arrêt brutal ; recherche « luminosité », « imprimante », « brightness » ; refus d'une clé hors liste et d'une injection ; démarrage daté puis nouveau programme et programme retiré ; imprimantes hors ligne et sans papier ; casque débranché ; cinq cas d'activation).
- Chrome : cinq cartes en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur.
- Non vérifiable ici : vrais journaux Windows (événements de veille moderne selon les PC), vraies pages ms-settings: (certaines varient entre Windows 10 et 11), WMI des imprimantes et de la licence, Get-PnpDevice.

---

# Bilan STONY AI 2.36.0 : navigateurs et réseau, coupures d'Internet

## Ce qui change
- `BrowserAudit` : fichiers Preferences des profils Chromium (Chrome, Edge, Brave) et prefs.js / extensions.json de Firefox, en lecture seule. Page d'accueil (si ce n'est pas la nouvelle page), pages au démarrage (si choisies), moteur de recherche : signalés si le domaine n'est pas dans une liste de sites connus. Extensions : nom (y compris traduit via _locales), magasin ou non, « accès à tous les sites », composants intégrés ignorés ; « en développeur » (location 4), hors magasin, ou non signée (Firefox) → à vérifier. Aucun historique, cookie ni mot de passe lu.
- `HostsAudit` : redirections et blocages ; sites sensibles (banques, Microsoft/Windows Update, Google, PayPal, antivirus) → danger ; listes anti-publicité reconnues comme volontaires.
- `ProxyAudit` : proxy utilisateur (local = info, distant = à vérifier), script de configuration automatique, proxy WinHTTP.
- `OutageTick` / `OutageReport` : état de connectivité lu dans Windows (Get-NetConnectionProfile, aucune requête), coupure enregistrée seulement si confirmée à deux relevés ; `outages.jsonl` ; rapport sur 30 jours avec heure récurrente.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-236.ps1` : **12/12** sur des profils simulés : page détournée repérée et sites connus laissés, nom d'extension traduit, extension « en développeur » et extension non signée repérées, composants ignorés, hosts dangereux, proxy distant, fichiers inchangés, clignotement non compté, coupure en cours puis enregistrée.
- Chrome : cartes en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur. Corrigé : accord « moteur de recherche inhabituel ».
- Non vérifiable ici : vrais profils de navigateurs sous Windows (format qui peut évoluer) et vrai état NCSI.

---

# Bilan STONY AI 2.35.0 : alléger le PC

## Ce qui change
- `InstallerScan` / `InstallerRecycle` : .exe, .msi, .msix(bundle), .appx(bundle) de Téléchargements (sous-dossiers compris, 2 niveaux) plus vieux que 30 jours ; « déjà installé » par mots du nom comparés aux programmes installés ; corbeille seulement pour des fichiers montrés par la dernière analyse (sauf l'option automatique : plus de 60 jours) ; jamais de suppression définitive.
- `DesktopTidy` : fichiers du Bureau (pas les raccourcis, cachés, desktop.ini) plus vieux que 2 jours (7 jours en automatique) → « Rangé par STONY AI\<type> » ; noms en double numérotés ; annulation par le mécanisme existant « Annuler le dernier rangement ».
- `UnusedApps` : dernière utilisation lue dans les compteurs UserAssist de Windows (ROT13, date en position 60) ; programmes Microsoft, pilotes et composants exclus ; 90 jours ; indicatif, aucune désinstallation (ouverture de ms-settings:appsfeatures).
- Entretien : deux options, `installers` et `desktop`, désactivées par défaut.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-235.ps1` : **14/14** (filtrage des installateurs, « déjà installé », fichier hors analyse refusé, corbeille récupérable, aperçu et rangement du Bureau, annulation, liste des logiciels peu utilisés et exclusions, options d'entretien et leurs seuils).
- Chrome : carte en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur. Corrigé : phrases avec le nom du dossier « Rangé par STONY AI » non traduites, « pas vu lancé » non traduit.
- Non vérifiable ici : vrais compteurs UserAssist et vraie corbeille de Windows.

---

# Bilan STONY AI 2.34.0 : réparations, lot 3 (25 sur 25)

## Ce qui change
- Catalogue : 21 réparations. Nouvelles : `disk_check` (chkdsk /scan en ligne, jamais /f ni /r), `cleanup_updates` (DISM StartComponentCleanup sans /ResetBase + cache de livraison), `pagefile_auto`, `defender_update`, `firewall_on`, `defender_scan`, `usb_suspend_off` (secteur et batterie du schéma actif) — avec autorisation Windows ; `gpu_updates` (ouvre seulement la page des mises à jour facultatives, n'installe rien).
- Détecteurs : ≥ 2 plantages en 7 jours → fichiers de Windows ; événements Ntfs 55/98 → vérification du disque ; < 5 % libres → nettoyage des mises à jour ; fichier d'échange manuel < 1 Go → gestion automatique ; définitions > 3 jours → mise à jour ; profil de pare-feu désactivé → réactivation ; tâche suspecte → analyse rapide ; Display 4101 ≥ 3 en 7 jours → pilote graphique. Fréquences limitées (de 1 jour à 1 mois) ; aucun ne lance de réparation seul.
- La tâche « STONY AI Réparations » n'est toujours pas créée (accord explicite attendu).

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-234.ps1` : **17/17** : catalogue, 16 scripts sans erreur, contenu sans option dangereuse, 8 détecteurs avec la bonne réparation, aucune alerte quand tout va bien, rien lancé seul, chaque alerte a son modèle anglais. Suite 2.33 ajustée (catalogue « au moins »).
- Chrome : carte en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur.
- Corrigé : pourcentage affiché « 3.4 » au lieu de « 3,4 ».
- Non vérifiable ici : exécution réelle des scripts avec les droits administrateur sous Windows.

---

# Bilan STONY AI 2.33.0 : réparations, lot 2

## Ce qui change
- Catalogue de réparations : 13 au lieu de 6. Nouvelles, écrites à l'avance : `time_sync` (w32time + w32tm /resync), `wu_reset` (arrêt wuauserv/bits/cryptsvc, SoftwareDistribution et catroot2 **renommés** en .old-AAAAMMJJHHMM, relance), `net_adapter` (seulement les cartes Wi-Fi actives), `bluetooth_restart`, `search_restart` — avec droits administrateur, autorisation Windows à chaque fois ; `store_reset` (wsreset) et `icon_cache` (caches iconcache/thumbcache, Explorateur relancé) — sans droits, lancées seulement par vous.
- Détecteurs (`AfTick`) : file d'impression avec un document de plus de 10 min ; Audiosrv arrêté alors qu'il démarre seul ; WSearch arrêté alors qu'il démarre seul ; même mise à jour en échec ≥ 2 fois en 14 jours (0x80072F8F → heure, sinon remise en état de Windows Update) ; Wi-Fi coupé ≥ 5 fois en 24 h. Chacun crée une alerte avec un bouton « Réparer » qui ouvre la confirmation de la bonne réparation ; aucun ne lance de réparation seul.
- La tâche « STONY AI Réparations » (réparations administrateur sans fenêtre) n'est **pas** créée : elle attend l'accord explicite d'Elie.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-233.ps1` : **16/16** : catalogue, droits, 14 scripts analysés sans erreur, renommage sans suppression, contenu des scripts, réparation simulée, cinq détecteurs avec la bonne réparation, rien lancé seul, pas de répétition. Suite 2.19 ajustée (catalogue « au moins les 6 d'origine »).
- Chrome : carte, boutons « Réparer » et confirmation, en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur.
- Non vérifiable ici : exécution réelle des scripts avec les droits administrateur sous Windows.

---

# Bilan STONY AI 2.32.0 : réparations automatiques, lot 1

## Ce qui change
- `AfTick` (avec les tâches de fond, chaque minute) : 9 détecteurs, actifs seulement si l'entretien automatique est activé (l'accord donné une fois), hors arrêt d'urgence et mode lecture seule ; chacun désactivable (`autofix.json`).
- Automatiques, sans droits administrateur : proxy utilisateur activé mais injoignable à deux contrôles espacés d'au moins 2 minutes → désactivé ; nouvelle entrée de démarrage du compte (référence prise au premier passage) sans signature valide → déplacée dans la clé de désactivation ; schéma « Performances élevées »/« Performances optimales » sur batterie → « Utilisation normale », schéma d'origine rétabli au secteur ; OneDrive installé et configuré mais arrêté à deux contrôles espacés de 10 minutes → relancé en arrière-plan (au plus une fois par 6 h) ; caches de Teams, Discord, Slack, Zoom (fichiers de plus d'un jour, application fermée) une fois par semaine ; téléchargements inachevés de plus de 7 jours → corbeille.
- Alertes seulement (fermeraient des programmes, contraire à la règle « STONY AI n'arrête aucun processus ») : même application en erreur 3 fois en 24 h (une alerte par jour et par application), redémarrage en attente depuis plus de 3 jours (une par jour), Explorateur qui ne répond pas à deux contrôles (une par heure).
- Annulation : proxy et démarrage ; une entrée remise au démarrage n'est plus redésactivée.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-232.ps1` : **19/19**, avec registre, alimentation, OneDrive et journaux simulés : pas de réparation sur une seule panne, chaque réparation et sa vérification, signé laissé actif, alertes sans répétition, annulations, retour au secteur, réparation désactivée respectée, identifiant inconnu refusé.
- Défaut trouvé en testant et corrigé : l'annulation échouait (propriété ajoutée à une entrée du journal relue du disque).
- Chrome : carte en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur. Corrigé : message de plantage non traduit (ordre des traductions).
- Non vérifiable ici : vrai registre, powercfg, OneDrive et journaux d'événements de Windows.

---

# Bilan STONY AI 2.31.0 : sauvegarde vérifiée, restauration, versions

## Ce qui change
- `BkKeepVersion` : avant de remplacer une copie modifiée, l'ancienne est copiée dans `.versions\<chemin>\nom.AAAAMMJJ-HHMMSS.ext` (seulement s'il reste au moins 1 Go en plus du double du fichier). Aucune suppression automatique ; `BkVersionsClean` seulement à la demande, et pas en dessous de 30 jours.
- `BkVerify` : jusqu'à 300 fichiers tirés au hasard (2 Go au plus), empreintes SHA-256 source/copie, seulement pour les fichiers inchangés depuis la copie. Copie abîmée : jamais supprimée, marquée (date 2000) pour être recopiée à la passe suivante, et non gardée comme version. Résultat dans le journal de sauvegarde ; automatique tous les 30 jours avec les tâches de fond (disque branché, hors « ne pas déranger » et batterie).
- `BkSearch` / `BkVersions` / `BkRestore` : recherche par mots du nom (versions exclues), origine retrouvée depuis la liste des dossiers sauvegardés, restauration sans écraser (« (restauré le AAAA-MM-JJ) » à côté), fichier perdu remis à sa place, origine inconnue → Documents\STONY AI Restaurés. Chemins contrôlés (pas de `..`, pas de chemin absolu, rester dans le dossier de sauvegarde).
- Interface : outils sous la carte Sauvegarde ; anglais complet.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-231.ps1` : **16/16** sur une clé simulée : version gardée au bon contenu, recherche (versions exclues), restauration à côté sans toucher l'original, ancienne version restaurée, fichier perdu remis à sa place, chemins dangereux refusés, vérification lisible puis copie abîmée détectée (même taille, même date, autre contenu), recopie sans garder la copie abîmée, nettoyage seulement à la demande, aucun fichier personnel supprimé.
- Défauts trouvés en testant et corrigés : le nettoyage ne reconnaissait pas les noms de version avec extension ; dans les traductions, un modèle finissant par une valeur vide ne s'appliquait pas (corrigé pour tous les modèles) ; les outils ne s'affichaient pas au premier chargement.
- Chrome : carte en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur.
- Non vérifiable ici : une vraie clé USB lente ou fatiguée sous Windows.

---

# Bilan STONY AI 2.30.0 : Windows, codes d'erreur, nouveau PC

## Ce qui change
- `WinSupport` : version lue (CIM et registre DisplayVersion/EditionID) ; dates Home/Pro publiées par Microsoft (21H2 → 26H2) ; Windows 10 : fin du support le 14/10/2025, ESU particuliers jusqu'au 12/10/2027 (prolongation annoncée en juin 2026) ; éditions Entreprise/Éducation renvoyées au service informatique ; moins de 90 jours restants → attention.
- `Win11Ready` : 8 points (64 bits, cœurs et fréquence, processeur dans la liste par estimation de génération, 4 Go, 64 Go, UEFI, Secure Boot lu dans le registre, TPM lu par CIM). Le TPM demande souvent les droits administrateur : « à vérifier », jamais supposé. Renvoi à « Contrôle d'intégrité du PC » pour la réponse officielle.
- `WinErrorExplain` : 35 codes ; formats 0x…, hexadécimal nu, décimal négatif ; code 0x8007xxxx inconnu → message Windows du code Win32 ; sinon « absent de la liste », sans invention. Réponse instantanée quand un code apparaît dans une question.
- `UpdateFailures` : événements 20 de Windows Update (90 jours), regroupés par mise à jour et code, expliqués.
- `NewPcList` : fichier texte dans Documents\STONY AI Rapports (logiciels dédoublonnés sans composants système, imprimantes réelles, noms des réseaux Wi-Fi), chemins et noms masqués, aucun mot de passe.
- Toutes les nouvelles phrases ont leur traduction anglaise.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-230.ps1` : **12/12** (Windows 10 simulé : dates exactes ; 8 points Windows 11 et verdict ; formats de code ; code inconnu ; saisie invalide refusée ; mises à jour regroupées ; deux réponses instantanées ; liste nouveau PC sans doublon ; tous les textes ressortent en anglais). Contrôle manuel : Windows 11 24H2 simulé → « plus de mises à jour depuis le 13 octobre 2026 », PC déjà sous Windows 11 → pas de questionnaire.
- Chrome : cartes en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur. Corrigé en regardant : étiquette « À activer » inadaptée pour le processeur (devenue « Douteux »), « Go » non traduit.
- Défaut de test trouvé : une variable `$u` du test écrasait l'adresse du service (PowerShell ne distingue pas les majuscules).
- Non vérifiable ici : lecture réelle du TPM, du Secure Boot et du journal de Windows Update ; la liste des processeurs de Microsoft n'est qu'estimée.

---

# Bilan STONY AI 2.29.0 : comparaison mois par mois

## Ce qui change
- `daily-metrics.jsonl` : une moyenne par jour complet (processeur, mémoire, disque moyen et dernière valeur), calculée à partir de history.jsonl (qui ne garde que ~14 jours) ; jours de moins d'une heure de mesures ignorés ; jamais de doublon ; mise à jour une fois par jour avec les tâches de fond et à chaque comparaison.
- `MonthCompare` et `/api/compare?mode=current|last` : santé (moyenne des notes quotidiennes), processeur et mémoire (moyennes), disque (dernière valeur de la période), plantages (Kernel-Power 41 et rapports 1001 sur la période exacte), espace libéré et actions d'entretien (journal d'entretien), sauvegardes réussies (journal), réparations. Tolérances : 3 points pour santé, processeur et mémoire, 2 pour le disque. Mois en cours comparé jour pour jour. Moins de 3 jours mesurés d'un côté : « Pas assez de données », sans verdict.
- Carte sur la page Rapports, section dans le rapport mensuel, réponse instantanée dans l'Assistant, traductions anglaises.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-229.ps1` : **13/13** sur deux mois de données semées : chaque valeur et chaque verdict, résumé mot pour mot, moyenne quotidienne tirée de l'historique (jour de 70 mesures gardé, jour de 30 écarté), pas de doublon, mois en cours sans données de santé (« Pas assez de données »), réponse instantanée, section du rapport mensuel.
- Chrome : carte en français et en anglais, 4 tailles, clair et sombre, sans débordement ni erreur ; aucun français restant dans la carte en anglais. Corrigés en testant : « de octobre » (devenu « d'octobre »), mois avec majuscule non traduit, mots coupés dans le tableau sur téléphone.
- Non vérifiable ici : les vrais journaux de plantages de Windows sur des périodes passées. Les premiers mois, la comparaison manquera de données : c'est dit à l'écran.

---

# Bilan STONY AI 2.28.0 : anglais complet

## Ce qui change
- **Traducteur du service** dans l'interface (aucun appel externe) : environ 700 phrases exactes et 200 modèles de phrases à trous (chiffres, noms, chemins) tirés du code du service, plus des compléments relevés en parcourant l'interface. Ordre : phrase exacte, préfixe connu, morceaux connus dans une phrase composée (≥ 14 caractères, les plus longs d'abord), puis modèles à trous (les plus spécifiques d'abord ; les modèles trop vagues comme « {0} à {1} » sont écartés, un défaut trouvé en testant).
- Jamais traduits : messages de l'utilisateur, notes de version (README, mention affichée), dates longues produites par Windows.
- Le service n'est pas modifié (seule la version change).

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-228.ps1` : **15/15**. Elle recharge les dictionnaires depuis la page servie, rejoue la même logique de traduction et mesure la couverture sur les **vraies réponses du service** : auto-test (titres et textes), noms, valeurs et détails des contrôles du Diagnostic, score de sécurité, questions suggérées, confidentialité, catalogue d'outils, réparations guidées, lenteur, disque, matériel, résumé du jour : 100 % sur ce qui est produit ici. Phrases réelles vérifiées mot pour mot ; une phrase libre reste intacte.
- Parcours Chrome en anglais sur les 14 pages : plus aucun texte français détecté hors notes de version ; 4 tailles, clair et sombre, sans débordement ni erreur JavaScript.
- Limites : la détection automatique repère le français par ses accents et mots courants ; d'anciens textes sans accents peuvent rester. Sur un vrai Windows, certains messages n'apparaissent pas ici (ils sont dans le dictionnaire, mais leur affichage n'a pas pu être vu).

---

# Bilan STONY AI 2.27.0 : version portable, interface en anglais

## Ce qui change
- **Mode portable** : un fichier `portable.txt` à côté de StonyAI.ps1 place les données dans `Donnees\` (test d'écriture au démarrage ; si la clé est en lecture seule, repli sur %APPDATA% signalé dans l'auto-test). Verrou d'instance propre à chaque copie portable (empreinte du dossier) : une copie installée et une copie sur clé ne se gênent pas, et la copie installée ne risque plus d'être prise pour une instance bloquée. Auto-test : élément « Version portable », démarrage avec Windows présenté comme normalement absent. Le message d'erreur de démarrage indique le vrai dossier de données.
- **Création de la clé** (`/api/portable`, `/api/portable/create`) : seulement vers une clé USB (lecteur amovible) ou un disque externe branché en USB, jamais vers un chemin libre ; refus de se recopier sur elle-même ; contrôle de la place libre ; copie des fichiers du programme, puis vérification SHA-256 de StonyAI.ps1 et de l'interface ; données de la clé gardées lors d'une mise à jour ; réglages copiés sur demande (jamais la clé API) ; journalisé.
- **Anglais** : sélecteur Langue / Language ; dictionnaire local d'environ 800 textes appliqué aux textes fixes, aux textes ajoutés par l'interface (observateur de modifications, y compris les préfixes du type « Échec : … ») et aux fenêtres de confirmation ; retour au français instantané ; les messages de l'utilisateur ne sont jamais traduits. Consigne `lang=en` transmise au modèle pour des réponses en anglais.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-227.ps1` : **13/13** : clé simulée listée, chemin non autorisé refusé, copie identique (empreintes) avec portable.txt et réglages sans clé API, mise à jour qui garde les données, **lancement réel depuis la clé** (données dans Donnees, réglages repris, aucun dossier créé dans le profil Windows), auto-test adapté, refus de se recopier, **repli lecture seule** (dossier Donnees bloqué), consigne anglaise reçue par le modèle et absente par défaut.
- Interface dans Chrome : création de la version portable depuis la carte, passage en anglais puis retour au français ; 4 tailles, clair et sombre, sans débordement ni erreur JavaScript. Mesure honnête du français restant en mode anglais : 0 sur les pages Sécurité, Projets, Laboratoire, Recherche, Rapports, Historique ; le reste vient des textes calculés par le service.
- Défaut trouvé en testant et corrigé : la liste des lecteurs était renvoyée imbriquée (menu vide).
- Non vérifiable ici : une vraie clé USB sous Windows (détection CIM / Get-Disk) et une vraie clé protégée en écriture.

---

# Bilan STONY AI 2.26.0 : LM Studio, assistant plus malin, écrans bleus expliqués

## Ce qui change
- **LM Studio** (fournisseur `lmstudio`) : adresse locale uniquement (http://127.0.0.1 ou localhost), modèle choisi parmi ceux que le serveur annonce (`/v1/models`, bouton « Détecter les modèles »). Chat en flux (`/v1/chat/completions`, même lecture SSE que xAI, sans clé), appels non diffusés pour les résumés et le Docteur (`max_tokens`, format JSON si demandé), état dans la barre et dans l'auto-test, préchauffage inutile annoncé, message clair si le serveur n'est pas démarré. Aucune donnée ne quitte le PC. Le chargeur de réglages accepte désormais ce fournisseur (défaut trouvé en testant : il revenait à Ollama).
- **Niveau des explications** (simples / normales / techniques), retenu dans le navigateur et transmis comme consigne au modèle.
- **Transparence** : le flux du chat commence par une ligne `context` (mesures transmises et heure, titres des notes utilisées, cas similaires, fournisseur) ; l'interface l'affiche sous la réponse (« Appuyé sur : … »). Consigne ajoutée : dire clairement « je ne sais pas » quand une information manque.
- **Questions suggérées** (jusqu'à 4) selon les contrôles en alerte, la durée d'allumage et l'absence de sauvegarde ; **export** de la conversation en .txt.
- **Écrans bleus expliqués** : code d'arrêt extrait des événements 1001 (messages anglais ou français), 19 codes courants traduits avec une piste, regroupement par code, présenté comme piste et non comme certitude.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-226.ps1` : **14/14** avec un **serveur LM Studio simulé** (HTTP local compatible OpenAI) : modèle obligatoire, adresse non locale refusée, détection, état prêt, chat en flux avec ligne de sources, niveau simple et consigne d'honnêteté réellement reçus par le serveur, niveau expert, résumé non diffusé, auto-test, suggestions, écrans bleus (anglais, français, code inconnu), retour à Ollama.
- Parcours réel dans Chrome : choix de LM Studio, détection, enregistrement, question suggérée, réponse affichée avec « Appuyé sur : mesures de ce PC ». Suites précédentes toutes repassées ; 4 tailles, clair et sombre, sans débordement ni erreur JavaScript.
- Non vérifiable ici : le vrai logiciel LM Studio (format identique à l'API OpenAI qu'il implémente) et les vrais rapports d'écran bleu.

---

# Bilan STONY AI 2.25.0 : réseau, Wi-Fi, débit, batterie, pilotes, puissance

## Ce qui change
- **Wi-Fi** : lecture de `netsh wlan show interfaces` en français ou en anglais (SSID, état, type de radio, authentification, chiffrement, bande, canal, débits, signal). Signal sous 45 % = à voir, sous 25 % = important ; réseau ouvert, WEP ou TKIP = important, WPA sans 2/3 = à voir. Coupures : événements 8003 du journal WLAN-AutoConfig sur 7 jours (à partir de 5, signalées), par jour.
- **Test de débit** : uniquement sur clic et après accord ; 5 mesures du temps de réponse (médiane) puis téléchargement d'environ 20 Mo depuis speed.cloudflare.com ; verdict en clair (≥ 50, 15, 5 Mbit/s) ; historique `speed-tests.jsonl` ; refusé pendant un arrêt d'urgence.
- **Batterie** : `powercfg /batteryreport /xml` (fichier temporaire supprimé ensuite) : capacité pleine charge / capacité d'origine, cycles ; ≥ 80 % bon état, ≥ 60 % usée, en dessous très usée ; conseils de ménagement.
- **Pilotes** : périphériques avec ConfigManagerErrorCode non nul, sens du code en français (28 pilote non installé, 43 arrêté après un problème, etc.) et marche à suivre ; appareils désactivés ou débranchés comptés à part.
- **Mon PC est-il assez puissant ?** : 7 usages jugés Oui / Juste / Non à partir de la mémoire, des cœurs, de la carte graphique (dédiée ou intégrée, mémoire vidéo), du SSD et de l'espace libre, avec les repères affichés et des conseils (mémoire, SSD, place).

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-225.ps1` : **10/10** (sortie française de netsh, signal et coupures signalés et WPA2 accepté, accord exigé pour le débit, **mesure réelle** sur un petit serveur HTTP local de 5 Mo, historique, rapport de batterie à 70 % et 412 cycles, pilotes 43 et 28 expliqués et webcam désactivée ignorée, verdicts de puissance).
- Suites précédentes toutes repassées. Cartes rendues aux 4 tailles, clair et sombre : aucun débordement, aucune erreur JavaScript.
- Non vérifiable ici : netsh, journal WLAN, powercfg, Gestionnaire de périphériques et accès à speed.cloudflare.com (pas d'Internet libre dans l'environnement de test).

---

# Bilan STONY AI 2.24.0 : accessibilité, voix, mini-fenêtre, visite guidée, protection des données

## Ce qui change
- **Affichage et accessibilité** (Paramètres, gardé dans le navigateur) : taille du texte normale, grande (115 %) ou très grande (130 %), contraste renforcé (textes secondaires et bordures plus marqués, contour de focus épais), animations réduites (activées aussi si Windows le demande).
- **Voix** : bouton « Écouter » sous chaque réponse de l'IA (synthèse vocale locale de Windows, voix française si disponible) et lecture automatique en option. Bouton « Dicter » dans l'Assistant quand la fenêtre le permet : avant la première utilisation, il est dit clairement que la dictée d'Edge envoie la voix au service en ligne de Microsoft ; accord gardé ensuite.
- **Mini-fenêtre** (`/?mini=1`) : santé, processeur, mémoire, disque, entretien du jour, boutons Entretien maintenant, Ne pas déranger 1 h, Ouvrir STONY AI ; rafraîchie toutes les 30 s. Un navigateur ne peut pas la garder au premier plan : c'est dit.
- **Visite guidée** en 5 étapes (Vue d'ensemble, Assistant, Diagnostic, Actions, Paramètres), lancée depuis la carte d'accueil, les Paramètres ou la palette ; jamais imposée.
- **Protection des données de STONY AI** : copie quotidienne de 9 fichiers de réglages valides dans `copies\AAAA-MM-JJ` (7 jours gardés, un fichier illisible n'est jamais copié) ; état de chaque fichier ; un fichier abîmé est remis d'un clic depuis la dernière copie valide, l'abîmé étant gardé à côté. Copies purgées avec les données personnelles.
- **Nouveautés** de chaque version lues dans le README, **export CSV** (format français) de l'historique des mesures sur 30 jours.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-224.ps1` : **11/11** (nouveautés, CSV : en-têtes, virgule décimale, période bornée ; copie du jour, fichier abîmé détecté avec sa copie, copie jamais écrasée par un fichier abîmé, restauration avec conservation de l'abîmé, fichier hors liste refusé, purge des copies, interface).
- Parcours réels dans Chrome : très grande taille + contraste appliqués, visite guidée jusqu'au bout, export CSV téléchargé, mini-fenêtre seule visible (défaut de mise en page trouvé et corrigé). Aucun débordement aux 4 tailles, clair et sombre, ni avec le texte à 115 % et 130 % sur 6 pages et 3 largeurs.
- Suites précédentes toutes repassées. Non vérifiable ici : voix de Windows, dictée d'Edge (micro et service en ligne).

---

# Bilan STONY AI 2.23.0 : sécurité en lecture seule

## Ce qui change
- **Score de sécurité sur 100** : 12 contrôles pondérés (antivirus 25, pare-feu 15, chiffrement 15, définitions 10, UAC 10, mises à jour Windows 10, dernière analyse 5, Bureau à distance 5, SMBv1 5, compte Invité 5, démarrage sécurisé 5, compte du quotidien 5). Un contrôle « à améliorer » compte pour moitié, « important » pour zéro. Le score est calculé seulement sur les contrôles que Windows a renseignés ; les autres sont affichés « non vérifiable ». Chaque point a sa marche à suivre. Sources : Get-MpComputerStatus (ou antivirus tiers via SecurityCenter2), Get-NetFirewallProfile, propriété BitLocker de l'Explorateur (sans droits administrateur), registre (UAC, Bureau à distance, démarrage sécurisé), service mrxsmb10, comptes locaux, groupes du jeton, Get-HotFix.
- **Tâches planifiées hors Microsoft** signalées selon leur commande : dossier temporaire ou de téléchargement, PowerShell encodé, mshta/wscript/cscript/regsvr32/rundll32 détournés, adresse Internet, fenêtre cachée ; priorité aux tâches récentes ou cumulant plusieurs signes. Chemins masqués. Aucune suppression.
- **Nouveaux ports ouverts** : relevé des ports en écoute vers le réseau (hors 127.0.0.1) une fois par jour, comparaison avec le relevé précédent ; pas d'alerte au premier relevé.
- **Mon PC est-il prêt si je le perds ?** : sauvegarde de moins de 7 jours, disque chiffré, et deux points à vérifier soi-même (clé de récupération, Localiser mon appareil) clairement marqués « à vérifier ».

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-223.ps1` : **11/11** (relevés simulés : 11 contrôles lus sur 12, score exact 68/100 = 75 points sur 110, tri par gravité avec conseils, tâche encodée récente prioritaire, tâche depuis Temp signalée et tâche légitime ignorée, premier relevé de ports sans fausse alerte puis nouveau port détecté, liste « PC perdu », aucune modification, interface).
- Suites précédentes toutes repassées. Page Sécurité rendue aux 4 tailles, clair et sombre : aucun débordement, aucune erreur JavaScript.
- Non vérifiable ici : les relevés réels sous Windows (Defender, pare-feu, BitLocker, tâches planifiées, ports). Les relevés sont simulés dans les tests ; sur un vrai PC, chaque relevé illisible est affiché comme tel.

---

# Bilan STONY AI 2.22.0 : diagnostics avancés

## Ce qui change
- **Pourquoi mon PC est lent ?** : moyennes des 10 dernières minutes (processeur, mémoire, disque, réception réseau) et processus les plus actifs mesurés sur 1,5 s, regroupés par programme. Règles fixes : processeur ≥ 80 %, mémoire ≥ 85 % (critique ≥ 92 %), disque système ≥ 95 %, téléchargement ≥ 5 Mo/s, tâches Windows connues reconnues et expliquées (Defender, mises à jour, indexation, OneDrive, installation), fuites de mémoire, PC non redémarré depuis 7 jours. Conseils seulement : STONY AI ne ferme rien. Accessible depuis Diagnostic, l'Assistant (« pourquoi mon pc est lent ? », sans IA) et la palette.
- **Fuites de mémoire** : mémoire des 20 plus gros programmes notée toutes les 10 minutes (`proc-history.jsonl`, environ 3 jours) ; suspect si +400 Mo en 3 heures avec une hausse à au moins 80 % des relevés.
- **Prévision du disque plein** : régression linéaire sur les moyennes journalières de 14 jours (3 jours minimum) ; « stable » si la hausse est sous 0,05 point par jour ; présentée comme une estimation.
- **Où est passé mon espace ?** : à partir de l'index de la recherche de fichiers, 15 dossiers les plus lourds (deux niveaux) et 10 plus gros fichiers, avec ouverture dans l'Explorateur limitée aux éléments analysés. Rien n'est supprimé depuis cette carte.
- **Chronologie** : services Windows arrêtés de façon inattendue (événements 7031/7034), regroupés par service.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-222.ps1` : **11/11** (causes expliquées avec mesures et processus simulés, conseils sans fermeture, fuite repérée et programme stable ignoré, tendance 0,5 point par jour retrouvée, réponse instantanée, dossiers et fichiers les plus lourds, ouverture refusée hors analyse, source services, interface).
- Défaut trouvé et corrigé : sur une table de hachage PowerShell, `.count` renvoyait le nombre de clés (« 3 fenêtres ou onglets » affiché à tort). Suites précédentes toutes repassées. Interface rendue aux 4 tailles, clair et sombre, avec parcours dans Diagnostic et dans l'Assistant : aucun débordement, aucune erreur JavaScript.
- Non vérifiable ici : mesures réelles du processeur et de la mémoire sous Windows, journaux des services.

---

# Bilan STONY AI 2.21.0 : rapports, réglages exportables, mode batterie, état de STONY AI, palette

## Ce qui change
- **Rapports HTML autonomes** (`Documents\STONY AI Rapports`) : « pour un technicien » à la demande, « du mois » à la demande ou automatiquement les 7 premiers jours du mois à partir de 10 h (option). Contenu : PC, état actuel avec note, santé par semaine, plantages 30 jours, chronologie (problèmes, installations, mises à jour, démarrages), démarrage, entretien, sauvegarde, réparations. Masquage du profil utilisateur, du nom d'utilisateur et du nom du PC ; aucune conversation, note ou liste de fichiers personnels. Bouton « Ouvrir » limité aux rapports créés dans la session.
- **Exporter / importer mes réglages** : fichier JSON (et copie téléchargeable) avec options d'entretien, rappels, routines, configuration de sauvegarde, mémoire des conversations. Jamais la clé API, le journal, les conversations ni les notes. À l'import : routines revalidées (une routine invalide est ignorée avec la raison), dossiers de sauvegarde inexistants écartés, dossiers autorisés non repris (à accorder de nouveau, par sécurité).
- **Mode batterie** (activé par défaut) : portable débranché (Win32_Battery) = entretien et sauvegarde automatiques en attente du secteur ; les actions manuelles restent possibles.
- **État de STONY AI** : mémoire et processeur moyen utilisés par STONY AI, erreurs des 7 derniers jours tirées de `startup-error.log` (masquées).
- **Palette de commandes** : Ctrl+Maj+K, recherche sans accents parmi les pages et une quinzaine d'actions, clavier complet. Ctrl+K reste la recherche de l'interface Copilot (conflit trouvé en testant, évité).

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-221.ps1` : **14/14** (rapport technicien et ses sections, masquage vérifié sur un nom d'utilisateur, un nom de PC et un chemin réels, rapport mensuel, liste, ouverture refusée hors rapports, export sans données sensibles, fichier étranger refusé, import avec routine piégée ignorée et dossiers autorisés non repris, batterie : report, manuel possible, option désactivable, état de STONY AI).
- Rapport HTML rendu dans Chrome : lisible, imprimable. Suites précédentes toutes repassées. Interface rendue aux 4 tailles, clair et sombre, parcours réels (palette, rapport, export puis import par fichier) : aucun débordement, aucune erreur JavaScript ; Ctrl+K donne toujours la recherche Copilot.
- Non vérifiable ici : détection réelle de la batterie, impression PDF, ouverture du rapport par Windows.

---

# Bilan STONY AI 2.20.0 : conversations, routines, ne pas déranger, résumé du matin, bilan

## Ce qui change
- **Mémoire des conversations** (désactivée par défaut, case dans l'Assistant) : chaque échange est enregistré sur ce PC (`conversations\<id>.json`, 60 derniers messages, 200 conversations au plus). Recherche dans les titres, résumés et messages (accents ignorés), reprise, effacement. « Nouvelle conversation » résume la précédente : par le modèle si disponible, sinon résumé de repli (question + première phrase de la réponse). Le résumé rejoint la mémoire de connaissance (catégorie Autre, étiquette conversation) et sert donc de contexte à l'assistant ; aucun résumé contenant un mot de passe ou une clé n'y est ajouté. Effacer une conversation retire aussi sa note. Purgé avec les autres données.
- **Ne pas déranger** : 1 h, 3 h ou jusqu'au lendemain 8 h. Les notifications ne s'affichent plus et les tâches automatiques (entretien, sauvegarde, rappels, routines) attendent ; les actions lancées à la main restent possibles.
- **Routines** (page Tâches) : déclencheur chaque jour à une heure, certains jours, à l'ouverture de session ou toutes les 30 min à 24 h (de 8 h à 22 h) ; 1 à 8 actions dans une liste fermée (rappel, entretien, sauvegarde, état du PC, diagnostic, ouvrir une application du menu Démarrer ou un site). Une routine manquée de moins de 2 heures (PC en veille) est rattrapée, pas au-delà. Vérification chaque minute, journal et audit, lancement à la main, activation/désactivation, trois modèles (Fin de journée, Démarrer ma journée, Pause régulière).
- **Résumé à l'ouverture** (une fois par jour, masquable) : santé, arrêts brutaux des dernières 24 h, entretien, sauvegarde, redémarrage conseillé, routines prévues, réparations récentes, état de « ne pas déranger ».
- **Ce que STONY AI a fait pour vous** : espace libéré, fichiers rangés, actions d'entretien, sauvegardes, doublons, logiciels mis à jour, réparations, routines ; tout vient du journal, rien n'est estimé.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-220.ps1` : **24/24** (mémoire désactivée par défaut, enregistrement, recherche, résumé de repli et note, pas de doublon, reprise, identifiant piégé refusé, effacement de la note ; ne pas déranger et entretien manuel ; routines : heure, action, adresse et intervalle invalides refusés, lancement à la main, déclenchement automatique unique, routine désactivée ; résumé du matin ; bilan ; purge).
- Suites précédentes toutes repassées. Interface rendue aux 4 tailles, clair et sombre, parcours réels (ne pas déranger, mémoire, nouvelle conversation, routine depuis un modèle, enregistrement et lancement) : aucun débordement, aucune erreur JavaScript. Lignes des routines et conversations réorganisées pour les petits écrans.
- Non vérifiable ici : résumé par le vrai modèle Ollama, notifications Windows en mode ne pas déranger, ouverture réelle d'applications.

---

# Bilan STONY AI 2.19.0 : réparations guidées

## Ce qui change
- **Réparations guidées** (page Actions), catalogue fermé de 6 réparations écrites dans le code : point de restauration ; fichiers de Windows (DISM /RestoreHealth puis SFC /scannow) ; connexion Internet (vidage DNS, réinitialisation Winsock et TCP/IP, redémarrage demandé ensuite) ; impression (arrêt du spouleur, vidage de la file, relance) ; son (redémarrage des services audio) ; barre des tâches (relance de l'Explorateur, sans droits administrateur).
- Chaque réparation : description, durée, mise en garde, confirmation ; Windows affiche sa fenêtre d'autorisation (UAC) pour les réparations système. Le script est passé encodé (`-EncodedCommand`) : aucun fichier exécutable n'est écrit. Il dépose son résultat (étapes réussies ou en échec, fin de sortie) dans le dossier des données.
- Point de restauration proposé (coché par défaut) avant les réparations lourdes (fichiers de Windows, réseau), dans le même script pour une seule autorisation.
- Mesure avant/après quand elle a un sens (résolution DNS, état du spouleur, du service audio, de l'Explorateur). Historique dans `repairs.jsonl`, journal d'audit, notification de fin.
- Une seule réparation à la fois ; refusées pendant un arrêt d'urgence ou en mode lecture seule ; autorisation refusée = « rien n'a été modifié ».
- Textes : les apostrophes manquantes des messages ajoutés depuis la 2.15 (« d urgence », « l image »…) sont rétablies.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-219.ps1` : **13/13** (catalogue, confirmation exigée, réparation inconnue refusée, 12 scripts générés analysés sans erreur de syntaxe, contenu attendu et point de restauration seulement si demandé, mécanique réellement exécutée avec étape en échec capturée en JSON, déroulé simulé avec avant/après, une seule à la fois, arrêt d'urgence, historique, audit).
- Scripts encodés : 1 800 à 3 100 caractères (limite Windows 32 767) ; chemin de données contenant une apostrophe correctement échappé.
- Suites précédentes toutes repassées. Interface rendue aux 4 tailles, clair et sombre, avec confirmation et point de restauration coché : aucun débordement, aucune erreur JavaScript.
- Non vérifiable ici : exécution réelle de DISM, SFC, netsh, du spouleur et des services audio sous Windows (il faut un vrai PC Windows et l'autorisation administrateur).

---

# Bilan STONY AI 2.18.0 : retrouver un fichier, doublons, captures d'écran, mises à jour, démarrage

## Ce qui change
- **Retrouver un fichier** : la phrase est comprise localement, sans IA. Type (PDF, photo, vidéo, Word, Excel, présentation, archive, musique…), période (aujourd'hui, hier, cette semaine, semaine dernière, ce mois-ci, mois dernier, nom du mois, année), taille (« gros », « plus de 100 Mo ») et mots du nom ou du dossier, accents et pluriels tolérés. L'interprétation est affichée (« Compris : pdf · avril 2026 · « facture » »). Index en mémoire des dossiers personnels (Documents, Bureau, Téléchargements, Images, Vidéos, Musique) et des dossiers autorisés, rafraîchi toutes les 10 minutes, sans suivre les liens ni les jonctions. Dans l'Assistant, une phrase commençant par « trouve », « cherche », « où est »… et parlant d'un fichier affiche les résultats sans IA. « Afficher » ouvre l'Explorateur sur le fichier ; seuls les chemins issus de la dernière recherche sont acceptés.
- **Fichiers en double** : regroupement par taille puis empreinte SHA-256 complète (fichiers ≥ 100 Ko, fichiers OneDrive non téléchargés ignorés, 40 s maximum par analyse). La copie proposée à garder est hors Téléchargements, au chemin le plus court ; l'utilisateur peut en choisir une autre. Avant chaque suppression, taille et empreinte sont recalculées : un fichier modifié depuis l'analyse est laissé en place. Mise à la corbeille Windows (récupérable), journalisée.
- **Captures d'écran** (option de l'entretien automatique) : fichiers du dossier Captures d'écran de plus de 7 jours rangés par mois ; captures de plus d'un jour sur le Bureau ramenées dans ce dossier. Annulable avec le même bouton que le rangement des Téléchargements.
- **Mises à jour des logiciels** : sortie de `winget upgrade` lue par colonnes (indépendante de la langue, lignes de progression ignorées, section « ciblage explicite » exclue). Mise à jour lancée avec un identifiant venu de la dernière liste, vérifié par expression régulière : `winget upgrade --id <id> --exact --silent`. Suivi de chaque installation (en cours, terminée, échec avec code). Refusée pendant un arrêt d'urgence ou en lecture seule.
- **Démarrage** : durée des derniers démarrages et programmes ralentisseurs (journal Diagnostics-Performance, événements 100 et 101) quand il est lisible ; sinon liste des programmes lancés à l'ouverture de session, sans durée inventée. Désactivation guidée pour les entrées du compte utilisateur (action existante, avec confirmation).
- **Reporté** : la détection des photos floues demande de décoder les images ; elle n'est pas testable dans l'environnement de développement (Linux) et n'est pas livrée à l'aveugle.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-218.ps1` : **20/20** (phrases naturelles, pluriels, dossier parent, période, taille, demande vide, chemin inconnu refusé ; doublons : détection, faux doublon de même taille, confirmation exigée, fichier hors analyse et fichier modifié jamais supprimés, copie à la corbeille ; captures rangées et restaurées ; winget : lecture, identifiant hors liste ou piégé refusé, lancement ; démarrage sans durée inventée).
- Lecteur winget vérifié aussi sur une sortie anglaise avec nom tronqué (« … ») et section « ciblage explicite » : 3 logiciels lus, section exclue.
- Suites 2.17 : 24/24, 2.16 : 19/19, 2.15 : 17/17, 2.14 : 23/23. Interface rendue aux 4 tailles, clair et sombre, parcours réels (recherche, doublons, mises à jour, recherche depuis l'Assistant) : aucun débordement, aucune erreur JavaScript.
- Non vérifiable ici : vrai winget, corbeille Windows réelle, Explorateur, journal Diagnostics-Performance.

---

# Bilan STONY AI 2.17.0 : sauvegarde automatique, rappels, bilan de la semaine, chronologie

## Ce qui change
- **Sauvegarde automatique** : l'utilisateur choisit une clé USB ou un disque externe et des dossiers (Documents, Images, Bureau proposés, ou un autre). Un marqueur `STONY AI Sauvegarde\.stony-backup-id` permet de reconnaître le disque même si sa lettre change. Vérification chaque minute : si la sauvegarde est due (chaque jour ou chaque semaine) et le disque branché, copie des fichiers nouveaux ou modifiés dans `STONY AI Sauvegarde\<nom du PC>\<dossier>`, date de modification conservée, taille vérifiée après copie. Par tranches de 3 000 fichiers ou 2 Go, reprises seules la minute suivante. Jamais de suppression (ni sur le disque, ni dans les dossiers). Arrêt propre et notification si le disque n'a plus 200 Mo de marge. Fichiers temporaires, `desktop.ini`, verrous Office `~$` et fichiers OneDrive non téléchargés ignorés. Dossiers système, disques entiers et dossiers situés sur le disque de sauvegarde refusés ; un sous-dossier déjà inclus n'est pas copié deux fois ; deux dossiers de même nom sont séparés. Rappel si aucune sauvegarde depuis 7 jours et disque absent.
- **Rappels** (réglables) : redémarrage après 7 jours sans redémarrage ; bilan de santé chaque lundi à partir de 9 h.
- **Bilan de la semaine** : la note (même formule que l'indice du Diagnostic) est enregistrée une fois par jour dans `health-scores.jsonl` ; moyenne par semaine sur 9 semaines et évolution.
- **Chronologie du PC** : démarrages (Kernel-General 12), arrêts brutaux (Kernel-Power 41), écrans bleus (1001), mises à jour (Get-HotFix, jour seulement), installations (registre, jour seulement) et journal de STONY AI, filtrables, sur 7/30/90 jours, mis en cache 5 minutes.
- **État des disques** : en plus de l'état Windows, usure SSD, température, erreurs de lecture non corrigées et heures d'utilisation quand `Get-StorageReliabilityCounter` répond (souvent réservé à l'administrateur : alors c'est dit).

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-217.ps1` : **24/24** (refus des mauvais dossiers, marqueur, première copie, fichiers inutiles ignorés, date conservée, passage sans changement, fichier modifié et nouveau, fichier supprimé conservé sur la sauvegarde, disque déplacé reconnu, disque absent, désactivation, sous-dossier et noms identiques, bilan, rappels, chronologie triée).
- Contrôles à part : disque presque plein (arrêt propre, 0 fichier, message clair) ; 3 005 fichiers : 3 000 au premier passage, les 5 derniers au passage automatique suivant.
- Suites 2.16 : 19/19, 2.15 : 17/17, 2.14 : 23/23. Interface rendue aux 4 tailles, clair et sombre : configuration et copie faites en cliquant, aucun débordement, aucune erreur JavaScript.
- Non vérifiable ici : vraie clé USB sous Windows, journaux d'événements, Get-HotFix, registre des installations, compteurs de fiabilité des disques, ouverture de l'Explorateur.

---

# Bilan STONY AI 2.16.0 : vitesse, entretien étendu, auto-test

## Ce qui change
- **Réponses instantanées** : avant d'appeler l'IA, l'Assistant reconnaît les questions de mesure simples (espace disque, RAM, processeur, durée d'allumage, version, heure, bilan de l'entretien) et répond en moins d'une seconde avec les mesures locales, en le signalant. Une question qui demande un conseil (« comment », « pourquoi », « libérer »…) ou longue va toujours à l'IA. Fonctionne même sans modèle installé.
- **Chronométrage** : chaque réponse de l'IA affiche le temps jusqu'au premier mot et le temps total (en plus de la vitesse Ollama), pour mesurer la lenteur réelle sur ce PC.
- **Modèle gardé chargé 30 minutes** (au lieu de 5) : moins d'attente au premier message après une pause.
- **Entretien automatique étendu** :
  - caches d'Edge, Chrome et Firefox, une fois par semaine au-delà de 200 Mo, seulement si le navigateur est fermé ; jamais les cookies, mots de passe ou l'historique ;
  - rapports d'erreurs et vidages mémoire d'applications de plus de 14 jours (dossiers de l'utilisateur), une fois par semaine ;
  - option séparée : éléments de la corbeille supprimés il y a plus de 30 jours (date lue dans les fichiers $I de Windows), une fois par jour ;
  - résumé du jour en notification à partir de 8 h s'il y a eu des actions, bilan des 7 derniers jours sur la carte.
- **Auto-test** (Paramètres > État de STONY AI) : moteur, dossier des données, Ollama et modèle choisi, recherche par le sens, démarrage avec Windows, entretien, notifications, Smart App Control, Edge ; chaque point a sa marche à suivre. Alerte rouge sur la Vue d'ensemble en cas de problème bloquant.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-216.ps1` : **19/19** (réponses instantanées et renvois à l'IA, auto-test, cache Edge vidé avec cookies et « Login Data » conservés, rapports anciens supprimés et récent gardé, corbeille : rien sans l'option, éléments de 35-40 jours effacés et élément de 5 jours gardé, résumé 7 jours, keep_alive). Suites 2.15 : **17/17**, 2.14 : **23/23**.
- Interface rendue (Playwright) 1920×1080, 1366×768, 768×1024, 390×844, clair et sombre : alerte, carte d'entretien, auto-test et réponse instantanée dans le Chat, sans débordement ni erreur JavaScript.
- Non vérifiable ici (Linux) : vraie corbeille Windows, vrais caches de navigateur, mesure RAM/processeur (indisponible sous Linux : la réponse instantanée n'invente rien et laisse l'IA répondre), Smart App Control, raccourci de démarrage.

---

# Bilan STONY AI 2.15.0 : entretien automatique

## Ce qui change
STONY AI fait maintenant seul l'entretien courant, sans confirmation à chaque fois, une fois que l'utilisateur l'a activé (carte « Entretien automatique » sur la Vue d'ensemble). Cette activation unique vaut accord pour la suite ; elle se retire d'un clic.

- **Fichiers temporaires** de plus de 24 h supprimés automatiquement : au plus toutes les 6 heures dès que le dossier Temp dépasse 50 Mo, toutes les heures si le disque système a moins de 10 % libres. Les fichiers utilisés sont ignorés.
- **Connexion Internet** : si une carte réseau est active mais que les noms ne se résolvent plus, le cache DNS est vidé (au plus une fois par heure). Notification seulement si cela a réparé la connexion.
- **Téléchargements (option séparée)** : les fichiers de plus de 30 jours sont rangés par type dans « Rangé par STONY AI » (Images, Documents, Vidéos, Musique, Archives, Installateurs, Autres). Déplacement seulement, jamais de suppression ni d'écrasement (« photo (1).jpg » si le nom existe). Bouton « Annuler le dernier rangement ». Les téléchargements en cours et les fichiers cachés ne sont pas touchés.
- Premier entretien lancé immédiatement à l'activation ; ensuite vérification chaque minute en arrière-plan, même fenêtre fermée (tant que STONY AI tourne). Chaque action est journalisée, notifiée et listée sur la carte avec l'espace libéré.

## Ce qui reste volontairement manuel
- Aucun programme n'est jamais fermé.
- Pas d'action administrateur (pare-feu, analyse Defender, mises à jour) : Windows impose sa fenêtre UAC, et Defender et Windows Update tournent déjà seuls.
- Programmes au démarrage et corbeille : pas automatiques, car ils peuvent toucher à des choix personnels.
- Rien pendant un arrêt d'urgence ni en mode lecture seule. Rien quand le PC est éteint ou en veille.

## Vérifications faites
- Nouvelle suite `Tests/Run-Tests-215.ps1` : **17/17** (désactivé par défaut, rien sans activation, nettoyage réel, seuil 50 Mo, rangement par type, fichiers récents et en cours épargnés, annulation, nom déjà pris, arrêt d'urgence, désactivation, journal d'audit). Suite 2.14 : **23/23**.
- Passage automatique réel sans clic : fichier temporaire de 60 Mo supprimé par la boucle d'arrière-plan en 58 s.
- Carte rendue dans Chrome (Playwright) en 1920×1080, 1366×768, 768×1024, 390×844, clair et sombre : aucun débordement, aucune erreur JavaScript ; activation et rangement faits en cochant les cases.
- Testé sous PowerShell 7 Linux. Non vérifié sur un vrai Windows : le vidage DNS (`ipconfig`), la notification Windows et le dossier Téléchargements réel (lu dans le registre).

---

# Bilan STONY AI 2.14.0

## Ce qui a été fait

La 2.14 part de la 2.13 construite avec Copilot (moteur `StonyAI.ps1`, interface `ui/index.html`, logo, tests) et la complète sans la redessiner. L'interface ne change que sur une vingtaine de lignes ; toutes ses pages, identifiants, fonctions et routes sont conservés.

### Interface (changements ciblés)
- **Défilement horizontal supprimé.** Les boutons du menu étaient remis en `content-box` par `all:unset` : `width:100%` plus le padding débordait de 10 px (barre horizontale sous le menu, visible sur les captures). Le tableau du Diagnostic débordait aussi de 167 px sur tablette et 307 px sur téléphone, et l'accueil de 19 à 33 px sur téléphone. Corrigé par 4 règles CSS ; les tableaux se replient ou défilent dans leur carte, jamais la page.
- **Diagnostic** : le contrôle « Plantages / écrans bleus (7 j) » apparaît dans le tableau et compte dans le score Stabilité ; nouvelle carte « Avant / après une réparation » (détecteur de régression).
- **Recherche et mémoire** : nouvelle carte « Mémoire de connaissance » (notes classées, recherche par le sens si `nomic-embed-text` est installé dans Ollama, sinon par mots-clés, le mode utilisé est toujours affiché) et bouton « Chercher des pistes » (analyse seulement, n'écrit aucun code).

### Fonctionnement amélioré (revue face aux attentes)
- **Docteur IA plus rapide** : avant d'écrire le premier mot, il relançait tout le diagnostic Windows (Defender, pare-feu, 3 journaux d'événements, disques, ping) et parcourait tout le dossier Temp, à chaque question. Il réutilise maintenant le bilan récent (moins de 2 minutes, celui déjà partagé avec la page Diagnostic), le scan Temp est gardé 5 minutes et la lecture des plantages 60 secondes. Mesuré ici avec un Ollama simulé instantané : 160 à 181 ms au lieu de 338 à 579 ms dès la deuxième question. Sous Windows, où ces lectures prennent plusieurs secondes, le gain devrait être plus grand ; il n'a pas été mesuré.
- **Modèle réveillé à l'avance** : la route `/api/warmup` existait mais l'interface ne l'appelait jamais. Le modèle Ollama est maintenant chargé dès l'ouverture de la page Assistant ou le clic dans la question (au plus une fois toutes les 4 minutes), pas au démarrage du PC. La première réponse ne paie plus le chargement du modèle si l'utilisateur ouvre la page avant d'écrire.
- **La mémoire de connaissance sert vraiment l'IA** : jusqu'à 3 notes pertinentes (sens proche, sinon mots de 4 lettres ou plus) sont jointes aux questions normales et au Docteur, jamais en réponse rapide, présentées comme données et non comme ordres. Vérifié : la note sur l'écran bleu est jointe aux 6 questions concernées, la note sans rapport ne l'est jamais. En mode xAI, ces notes partent chez xAI selon le consentement cloud, comme la mémoire locale (indiqué dans Confidentialité).
- **Recherche du haut** : inclut les notes de connaissance, sans doublon avec le journal d'audit.

### Lancement comme une application
- Icône STONY AI (logo hexagonal, fichier `.ico`) sur le Bureau et dans le menu Démarrer ; elle ouvre l'interface dans sa propre fenêtre Edge sans afficher PowerShell (`Ouvrir-STONY-AI.vbs`, mode `-Gui`). Elle peut être épinglée à la barre des tâches.
- **Cause du « rien ne se lance » corrigée** : quand une ancienne copie garde le verrou de STONY AI sans répondre, un nouveau lancement abandonnait au bout de 5 s sans rien afficher. Il propose maintenant de la redémarrer (fenêtre Oui/Non), arrête uniquement les processus qui exécutent `StonyAI.ps1`, puis démarre. Testé avec une vraie instance bloquée : question affichée, ancienne copie fermée, nouvelle copie démarrée (page servie en HTTP 200).
- En mode application, une erreur de démarrage s'affiche dans une fenêtre Windows au lieu d'une attente invisible. Cette fenêtre (WinForms) n'a pas pu être affichée dans l'environnement de test Linux.
- L'installateur installe toujours le logo officiel du paquet (un ancien « S » en ruban, différent du fichier connu, avait été conservé à tort).

### Moteur
Voir les sections suivantes : détection des plantages, régression, mémoire de connaissance sous verrou, pistes, registre de modèles, `/logo-dark.png`, message clair si Windows bride PowerShell.

### Bug trouvé en testant l'interface
Sans Ollama, l'écran annonçait « Note enregistrée, avec recherche par le sens » : en PowerShell `@($null)` compte pour un élément, donc une note sans vecteur passait pour une note avec vecteur. Corrigé (fonction `HasVec`) et couvert par un test.

### Encodage : correction d'une affirmation
Les fichiers reçus (`StonyAI.ps1`, `Run-Tests-InputSecurity.ps1`) n'avaient pas de BOM UTF-8 ; lus ainsi par Windows PowerShell 5.1, ils produisent des erreurs de syntaxe (reproduit). Mais les résultats de tests de la 2.13 et une capture montrent qu'elle tourne sur le PC d'Elie : l'envoi des fichiers a probablement retiré ce BOM. L'affirmation précédente « la 2.13 ne démarrait pas » n'est donc pas établie. Tous les `.ps1` sont livrés avec BOM, ce qui est sans risque dans les deux cas.

## Vérifications faites

- Interface rendue dans Chrome sans écran (Playwright), servie par le vrai moteur en `-TestMode` : 1920×1080, 1366×768, 768×1024, 390×844, thèmes clair et sombre, pages Vue d'ensemble, Diagnostic, Recherche et mémoire : **24/24 sans défilement horizontal, sans image cassée, sans erreur JavaScript** (avant : menu en débordement dans les 24 cas, contenu dans 5).
- Parcours réels dans l'interface : ajout de note, refus d'un mot de passe, recherche, pistes, comparaison avant/après, ligne « Plantages » dans le tableau : sans erreur, en clair 1366 et sombre 390.
- Nouvelle suite `Tests/Run-Tests-214.ps1` : **23/23**, stable sur deux passages ; ajoutée au workflow GitHub. Harnais complémentaire : 29/29. Réveil du modèle et recherche du haut vérifiés dans le navigateur.
- Suites de Copilot relancées : les seuls échecs (chiffrement DPAPI, inventaire CIM, chemins Windows) sont **identiques sur la 2.13 d'origine** dans le même environnement Linux : aucune régression introduite. Sous Windows, ces tests doivent repasser comme dans les résultats de la 2.13.
- Recherche par le sens exercée avec un serveur local imitant l'API `/api/embed` d'Ollama.
- Installateur : ancien logo installé par erreur remplacé par le logo STONY AI ; logo personnel conservé ; nouvelle interface installée.

## Limites restantes

- Rien n'a été exécuté sur un vrai Windows dans cette session : lecture réelle des journaux de plantage et minidumps, Ollama avec `nomic-embed-text`, rendu dans Edge.
- Aucun logo sombre (`stony-logo-dark.png`) n'a été fourni : l'interface utilise le logo clair dans les deux thèmes, comme en 2.13.
- Smart App Control activé bloque les scripts non signés ; seule sa désactivation ou une signature de code reconnue l'évite.

---

# Détails techniques 2.14

## Correction bloquante : le service 2.13.0 ne démarrait pas avec Windows PowerShell 5.1

`StonyAI.ps1` 2.13.0 était enregistré en UTF-8 **sans BOM**. Windows PowerShell 5.1 (celui que lancent `Start-StonyAI.cmd`, le `.vbs`, le raccourci du menu Démarrer et l'installateur) lit alors le fichier en Windows-1252 : chaque tiret long « — » devient une suite de caractères dont le dernier est un guillemet typographique, que PowerShell traite comme une fin de chaîne. Résultat reproduit : **8 erreurs de syntaxe (première à la ligne 1621), le service s'arrête avant d'ouvrir son port**. Corrigé en enregistrant tous les `.ps1` en UTF-8 avec BOM; vérifié en reproduisant la lecture Windows-1252 de PowerShell 5.1 : 0 erreur sur `StonyAI.ps1`, `Install-STONY-AI.ps1` et `Uninstall-STONY-AI.ps1`.

## Ajouts

- **Plantages et écrans bleus** : nouveau contrôle « Plantages / écrans bleus (7 j) » dans le diagnostic, fondé sur les événements Windows Kernel-Power 41 (arrêt inattendu), WER-SystemErrorReporting 1001 (BugCheck) et les fichiers `C:\Windows\Minidump`. Un plantage enregistré devient la première piste du moteur de causes et du Docteur IA, même si l'historique de mesures est encore court. Route `GET /api/crash`.
- **Détecteur de régression** : compare les moyennes CPU/RAM/disque 30 minutes avant et après une action, une mission ou une étape de projet terminée (`GET /api/regression/events`, `POST /api/regression/check {at}`). Sans mesures suffisantes, il le dit au lieu de conclure.
- **Mémoire de connaissance** : notes classées (décision, problème connu/résolu, tâche, architecture), stockées dans `knowledge.json`, écrites sous verrou par utilisateur pour ne rien perdre lors de requêtes simultanées. Les mots de passe, jetons et clés sont refusés. Routes `GET/POST /api/knowledge`, `POST /api/knowledge/search`.
- **Recherche sémantique locale** : si Ollama local dispose de `nomic-embed-text`, chaque note reçoit un vecteur de sens et la recherche compare le sens plutôt que les mots. Sinon, repli sur une recherche par mots-clés (accents ignorés); la réponse indique toujours le mode réellement utilisé (`semantique` ou `mots-cles`). Les vecteurs restent locaux, même en mode xAI, et ne sont jamais envoyés au navigateur.
- **Pistes d'amélioration** : analyse déterministe des échecs répétés du journal, des plantages et des contrôles critiques, enregistrée comme tâches dans la mémoire de connaissance, sans doublon (`GET /api/evolution/scan`, `POST /api/evolution/propose`). Aucune modification de code n'est faite.
- **Registre de modèles** : classement estimé des modèles Ollama installés par nom/taille et indicateur « recherche sémantique prête » (`GET /api/models/registry`).
- La purge complète et la page Confidentialité couvrent `knowledge.json`.
- L'installateur retire la marque « téléchargé depuis Internet » de la copie installée.

## Installation fiabilisée (revue complète)

- **Interface retrouvée automatiquement** : la mise à jour ne contient pas `ui\index.html`. L'installateur réutilise celle d'une installation précédente, sinon la cherche dans Téléchargements, Bureau et Documents (5 niveaux de dossiers au maximum), vérifie qu'il s'agit bien de l'interface 2.13 et demande confirmation avant de la copier. Sans interface trouvée, il s'arrête avec une explication. Testé : lancement depuis un dossier de mise à jour sans interface, interface 2.13 placée dans Téléchargements, installation complète et raccourci du menu Démarrer créés.
- **Bug corrigé pendant ce test** : la liste des dossiers à fouiller fusionnait les trois chemins en un seul (en PowerShell, la virgule est évaluée avant le `+`). Corrigé avec des parenthèses et revérifié.
- **Message clair si Windows bride PowerShell** : si Smart App Control ou une stratégie de contrôle des applications force PowerShell en mode restreint, le service et l'installateur s'arrêtent avec la marche à suivre au lieu d'erreurs incompréhensibles. Testé en forçant le mode restreint.
- **Lancement sans double-clic** : la procédure retire la marque « téléchargé » de tous les fichiers, puis lance l'installateur depuis une fenêtre PowerShell (voir `LISEZ-MOI-MISE-A-JOUR.txt`).

Limite honnête : Smart App Control activé bloque les applications non signées et Microsoft n'autorise pas d'exception par application. Si le retrait de la marque ne suffit pas sur ce PC, il faut le désactiver, ou signer STONY AI avec un certificat de signature de code reconnu.

## Logo restauré

- Le paquet 2.14 précédent contenait un ancien logo qui a remplacé `assets\stony-logo.png` lors de l'installation. Corrigé : le paquet ne contient plus de logo, l'installateur ne remplace jamais un logo déjà installé, et il restaure automatiquement le logo d'origine (clair et sombre) depuis le dossier `assets` d'une STONY AI 2.13 trouvée dans Téléchargements, Bureau ou Documents. Testé, y compris en présence d'un vieux dossier v1.0 qui contient le mauvais logo (ignoré).
- Le moteur sert maintenant `/logo-dark.png` (fichier `assets\stony-logo-dark.png`), que l'interface utilise en thème sombre. S'il manque, la route répond 404 pour que l'interface se rabatte sur `/logo.png`, comme prévu.
- L'interface `ui\index.html` n'est pas modifiée par cette mise à jour.

## Validation

Moteur lancé sur un hôte isolé (`-TestMode -NoBrowser`, PowerShell 7 sous Linux) : 28/28 contrôles réussis, dont 7 routes 2.13 existantes (santé, jeton, catalogue, paramètres, confidentialité, planification locale) et les nouvelles routes; 10 ajouts strictement simultanés sans aucune perte. Recherche sémantique exercée avec un serveur local imitant l'API `/api/embed` d'Ollama : « sqlite » retrouve la note « Choix du stockage » sans mot commun, « mon pc a fait un crash » retrouve « Écran bleu au démarrage ».

## Limites

- Non testé sur un vrai Windows dans cette session : lecture réelle des journaux d'événements, minidumps, et Ollama réel avec `nomic-embed-text` restent à confirmer sur le PC.
- L'interface (`ui\index.html` 2.13) n'était pas disponible pendant ce travail : les nouvelles fonctions sont accessibles par l'API et via le Docteur IA (plantages), mais n'ont pas encore de carte dédiée à l'écran.
- Le contenu d'un minidump (pilote fautif exact) n'est pas analysé; il faudrait WinDbg.
- **Smart App Control** bloque tout script non signé tant qu'il est activé; Microsoft indique qu'il n'existe pas d'exception par application. Voir README.

---

# Rappel : bilan STONY AI 2.13.0

## Changement livré

STONY AI peut maintenant utiliser Ollama local (choix par défaut) ou l’API officielle xAI pour Grok. Chat en continu, planification de missions, planification de projets, enquête et étapes Agent PC passent par le fournisseur choisi. Les modèles xAI sont récupérés depuis l’API quand elle répond; le modèle configuré reste sélectionnable en cas d’indisponibilité temporaire.

La clé xAI est enregistrée dans `xai-provider-key.bin`, chiffrée avec DPAPI pour le compte Windows courant; elle n’est ni placée dans `settings.json`, ni renvoyée après sauvegarde, ni journalisée. L’adresse de l’API est fixe (`https://api.x.ai`), pour ne pas créer un réglage d’URL distant arbitraire. Le mode cloud exige un consentement explicite. Le mode local reste le défaut, et aucun basculement automatique n’envoie les demandes vers le cloud.

## Frontières et limites

- L’utilisateur doit créer sa propre clé xAI, disposer de l’accès au modèle et d’un moyen de paiement si requis. Aucun secret n’est inclus dans le ZIP.
- En mode xAI, les messages et le contexte ajouté par STONY (mesures locales, mémoire, liste d’applications, contrôles visibles ou dossiers accordés selon la tâche) sont transmis à xAI. Les coûts, la conservation et le traitement relèvent des conditions du fournisseur.
- Le secret est protégé au repos par DPAPI et doit être reconfiguré si le compte Windows ou le profil de protection change. La clé reste nécessaire en mémoire au moment d’une requête HTTPS.
- La prise en charge xAI utilise l’API Chat Completions compatible documentée par xAI; les fonctionnalités particulières à l’application X et les capacités multimodales ne sont pas ajoutées par ce changement.
- Les tâches ne deviennent pas autonomes sans limites : les outils restent dans le catalogue fermé, les plans sont soumis aux confirmations existantes et les résultats incertains demandent une vérification humaine.

## Validation

Les tests automatisés contrôlent le mode local par défaut, le consentement obligatoire et l’absence de clé en clair dans les paramètres, les réponses et le journal. Ils ne contactent pas xAI et ne vérifient donc ni la clé d’un utilisateur, ni l’accès au modèle, ni les coûts du compte. La connexion réelle nécessite une clé fournie par l’utilisateur.

Documentation API : [xAI Chat Completions](https://docs.x.ai/developers/rest-api-reference/inference/chat-completions) et [modèles xAI](https://docs.x.ai/developers/models).
