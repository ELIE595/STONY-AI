# STONY AI 1.24.0 — Audit et travail réalisé (22 décembre 2026)

Cette version termine toute la partie « code » restante de la liste du 22/12. Le passage en .NET reste à part : c'est un chantier de plusieurs semaines (voir « Limites »).

## 1. Erreurs cachées (P0 du rapport Kimi : « Ne masque pas les erreurs avec catch vides »)

**Avant** : le serveur contenait 654 `catch {}` vides. Une erreur y disparaissait sans aucune trace.

**Maintenant** :
- **0 `catch` vide dans `StonyAI.ps1`.** Un test le vérifie en analysant la syntaxe du fichier.
- Chaque erreur volontairement ignorée appelle `StonySoft`. Exemples : fichier verrouillé, programme déjà fermé, mesure absente sur ce PC. Elle est alors :
  - comptée ;
  - gardée **en mémoire seulement** (les 200 dernières, aucune écriture sur le disque, donc rien de plus lent) ;
  - visible dans `/api/errors/recent` (champ `ignored`) et dans le rapport « Signaler un problème » (les 5 endroits les plus fréquents).
- La fonction est écrite une seule fois et donnée à tous les fils d'exécution à leur création (mesure, tâches, notifications, requêtes).
- **Les 13 tâches de l'entretien automatique** (rappels, réparations automatiques, réseau, disques, Mode Priorité…) notent maintenant leur échec dans `errors.log` (`Oops`). Avant, cet échec était caché.
- Les autres scripts ont aussi 0 `catch` vide :
  - installation et désinstallation ;
  - réparations ;
  - outil de mesure ;
  - test du paquet ;
  - catalogue.

  Ils écrivent l'erreur avec `Write-Verbose`, visible en lançant le script avec `-Verbose`.
- **Mesure** (Linux, PowerShell 7, trois passages alternés de 60 appels par route) : même vitesse que la 1.23.0. `/api/checks` 9,0 à 11,4 ms en 1.23.0 et 9,4 à 11,7 ms en 1.24.0 ; `/api/settings` 6,0 à 9,7 ms et 6,0 à 8,7 ms. La 1.24.0 n'est donc ni plus lente ni plus rapide sur ce point.

## 2. Entreprises : réglages verrouillés et rapport partagé

**Les règles** sont lues dans `HKLM\SOFTWARE\Policies\STONY AI`. Un compte normal ne peut pas écrire à cet endroit. Il y a quatre règles :
- `MaintenanceLocked` = 1 ;
- `MaintenanceHoursFrom` et `MaintenanceHoursTo` (heures de 0 à 23) ;
- `ReportFolder` ;
- `OrganizationName`.

Il n'y a pas de fichier de secours dans `ProgramData` : un compte normal pourrait le créer.

**Trois façons de les poser** :
- **Stratégie de groupe ou Intune** : modèles `Entreprise\STONYAI.admx` et `fr-FR` / `en-US\STONYAI.adml`. Mode d'emploi dans `Entreprise\LISEZ-MOI.md`.
- **Installation en administrateur** : `-Verrouiller`, `-PlageEntretien "12-14"`, `-DossierRapports "\\serveur\STONY"`, `-NomEntreprise "…"`.
- **`-ReglesSeulement`** pose les règles sans installer. C'est nécessaire si l'employé a un compte normal, car STONY AI s'installe dans le compte de la personne qui lance l'installation.
- Sans droits administrateur, l'installation continue, mais un message clair indique que les règles ne sont pas posées. STONY AI ne demande jamais ces droits lui-même.

**Ce que voit l'employé** :
- La carte « Entretien automatique » affiche « Géré par votre entreprise : <nom> ».
- La case et la plage horaire sont grisées.
- S'il essaie quand même par l'API, la demande est refusée avec un message clair, et le refus est noté dans le journal.
- Ses autres choix restent libres (rangements).
- **L'arrêt d'urgence reste toujours possible.**

**Le rapport mensuel partagé** :
- Le rapport du mois, déjà anonymisé, est copié dans le dossier sous la forme `NOMDUPC-AAAA-MM.html`.
- Un résumé `NOMDUPC-AAAA-MM.json` l'accompagne, avec 7 champs : PC, mois, version, note de santé, entretien, Mo libérés, date.
- Un dossier injoignable donne une erreur claire, notée, sans planter.
- Le bouton « Envoyer le rapport du mois au dossier de l'entreprise » permet à l'informaticien de tester tout de suite.

## 3. Mode Priorité (lenteur)

**Ce que fait l'utilisateur** :
- il choisit le programme sur lequel il travaille, qui passe en priorité « Supérieure à la normale » ;
- il coche les programmes lourds à faire passer après lui (ceux de 300 Mo ou plus sont proposés cochés), qui passent en « Inférieure à la normale » ;
- il confirme avant que quoi que ce soit change.

**Garde-fous** :
- jamais « Haute » ni « Temps réel », qui peuvent figer Windows ;
- jamais de fermeture ni de suspension ;
- jamais un élément de Windows ni STONY AI lui-même ;
- refusé en arrêt d'urgence et en mode lecture seule ;
- durée de 1, 2 ou 4 h, plafonnée à 4 h.

**Retour à la normale**, vérifié chaque minute. Tout revient comme avant :
- à l'arrêt ;
- quand la durée est écoulée ;
- si le programme choisi se ferme ;
- à l'arrêt d'urgence ;
- au redémarrage de STONY AI (état gardé dans `priority.json`).

**Précautions** :
- Tous les processus du programme sont concernés : Chrome et Edge en ont des dizaines.
- Seuls les processus en priorité « Normale » sont changés. Un réglage fait par le programme lui-même ou par l'utilisateur n'est jamais écrasé.
- Un processus n'est remis comme avant que s'il s'agit bien du même : même numéro, même nom, même heure de démarrage.
- La fenêtre de STONY AI utilise Edge. Si l'utilisateur ralentit Edge, elle peut être ralentie aussi.

## 4. Lecture d'écran : messages dessinés comme une image

Quand l'automatisation de Windows ne trouve aucun texte dans une petite fenêtre de message, STONY AI procède ainsi, toujours sur clic :
1. il photographie **seulement le rectangle de cette fenêtre** (1200 × 900 au plus) ;
2. il le fait lire par la reconnaissance de texte intégrée à Windows (`Windows.Media.Ocr`, hors ligne) ;
3. il jette l'image : elle n'est ni enregistrée ni envoyée ;
4. il explique le code d'erreur trouvé.

L'interface signale ce cas par « texte lu sur l'image de la fenêtre, sur ce PC ».

## 5. Autres corrections
- Carte « Entretien automatique » : la ligne de résumé (« 7 derniers jours… ») restait en français dans les autres langues. Elle est maintenant traduite morceau par morceau, et les nombres suivent la langue choisie.
- La note de santé (« Note = 100 − 25 par point critique… ») est traduite.
- Le zip ne contient plus `serveur\node_modules` (22 Mo) : ces fichiers se réinstallent avec `npm ci`, comme l'indique `serveur\README.md`.
- Toutes les mentions de version sont passées en 1.24.0 : README, LISEZ-MOI, guide de publication, fiche Store (notes de version en français et en anglais, 547 caractères), confidentialité.

## Tests
- Nouvelle suite `Run-Tests-1240.ps1`, avec **39 tests** :
  - aucun `catch` vide ;
  - erreurs ignorées visibles ;
  - règles d'entreprise : lecture, verrouillage, refus, choix libres, arrêt d'urgence, copie du rapport, contenu sans nom d'utilisateur, dossier injoignable ;
  - installateur et ADMX ;
  - lecture d'écran par reconnaissance de texte (simulée) ;
  - Mode Priorité, simulé puis sur de vrais processus (Linux) : liste, confirmation, refus, plafond, retour à la normale, arrêt d'urgence, code sûr ;
  - interface, traductions, compatibilité PowerShell 5.1.
- Captures vérifiées : carte Mode Priorité et carte « Entretien automatique » gérée par l'entreprise, en français, anglais, espagnol, arabe (de droite à gauche) et swahili, à 1920, 1366, 768 et 390 px, en thème clair et sombre. Une correction a suivi : un programme n'est plus présélectionné, il faut choisir.
- **Résultat complet (Linux, PowerShell 7) : 1514 / 1524 tests réussis sur 72 suites.** Les 10 échecs sont les mêmes qu'en 1.23.0 (`Run-Tests.ps1` 29 / 38, `Run-Tests-Policy` 4 / 5) : ils demandent un vrai Windows (chiffrement DPAPI, inventaire matériel, exécution en arrière-plan).
- `Run-Tests-1190` : un test cherchait le texte exact `catch {}` ; il accepte maintenant un `catch` rempli.

## Limites honnêtes
- **Pas encore essayé sur un vrai Windows** :
  - la reconnaissance de texte, faute de Windows ici ; elle est testée avec une fenêtre simulée ;
  - le changement de priorité : il est vérifié sur de vrais processus, mais sous Linux. Le gain de vitesse ressenti n'est pas mesuré ;
  - la lecture des règles dans le registre ;
  - la copie vers un vrai partage réseau.
- **Le passage en .NET n'est pas fait** : il faudrait réécrire environ 11 000 lignes de serveur. C'est la seule vraie solution pour la mémoire (500 à 600 Mo) et pour les PC en mode S ou avec Smart App Control. À planifier comme un projet à part.
- **Paquet x86** : on peut le fabriquer (`Build-MSIX.ps1 -Architecture x86`, lanceur « AnyCPU »), mais il n'a pas encore été soumis dans Partner Center.
- Une erreur ignorée est comptée, pas expliquée à l'utilisateur. C'est voulu : ces erreurs sont sans gravité. Les erreurs qui comptent passent par `errors.log`.

## Ajout 1.24.1 (23 décembre 2026) : les 10 tests qui échouaient sous Linux
Un labo jetable, hors du produit, a remplacé les deux éléments propres à Windows : le chiffrement DPAPI et la lecture du matériel (CIM).
- **8 tests** échouaient seulement faute de DPAPI. Avec un chiffrement de remplacement, ils passent : la logique (projets, missions, agent PC, clé d'IA, confirmation renforcée) est bonne.
- **1 test** (rapport exporté) montrait un vrai défaut, corrigé : une partie illisible faisait perdre tout le rapport.
- **1 test** (inventaire du matériel) passe avec un faux matériel.
- Le labo ne prouve pas que DPAPI et CIM répondent bien sur un PC donné : `Outils\Tester-sur-Windows.ps1` sert à cela.
- **Résultat complet 1.24.1 (Linux) : 1516 / 1525 sur 72 suites.** Il reste 9 échecs : 8 demandent DPAPI, 1 demande CIM.
- `Tester-sur-Windows.ps1` a été essayé sous Linux (la partie « lecture d'image » n'y fonctionne pas), pas encore sous Windows.
