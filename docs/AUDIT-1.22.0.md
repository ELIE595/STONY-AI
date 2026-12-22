# STONY AI 1.22.0 — audit vitesse et plantages

Date : 21 décembre 2026. Version auditée : 1.21.0 (celle du Microsoft Store). Version livrée : 1.22.0.
Rappel des règles suivies : aucune réparation du PC de l'utilisateur, aucune commande administrateur, rien envoyé en ligne. Les journaux de son PC ont été lus en **lecture seule**, avec son accord. Aucun résultat n'est annoncé « 100 % » : ce qui n'a pas pu être mesuré est dit.

## 1. Ce que disent les vrais journaux du PC (5 → 21 décembre 2026)

Fichiers lus : `errors.log`, `api-errors.log`, `history.jsonl` (7 063 mesures), `proc-history.jsonl` (485 relevés), `alerts.jsonl`.

| Constat | Chiffre réel | Cause trouvée |
|---|---|---|
| Erreurs « MaintTick » | 60 sur 102 lignes | Le nettoyage du dossier Temp effaçait, fichier par fichier, des fichiers de plus de 24 h **à l'intérieur des dossiers de travail d'autres logiciels encore utilisés** (vu : un projet Unity complet). Fichiers verrouillés ou déjà partis = une ligne d'erreur chacun. |
| Erreurs « DiskHealth » | 41 | Les compteurs d'usure du disque demandent les droits administrateur. Refus normal, mais noté comme erreur et redemandé à chaque contrôle. |
| Erreurs d'écriture dans `api-errors.log` | 27 sur 29 récentes | La fenêtre a été fermée ou rechargée pendant une réponse. Ce n'est pas un plantage. |
| Alertes « mémoire très sollicitée » | 781 en 16 jours (≈ 49 par jour) | La RAM du PC oscillait entre 85 et 92 % : l'alerte se fermait puis se rouvrait sans arrêt. |
| RAM du PC | médiane 80 %, au-dessus de 90 % pendant 11,7 % du temps | Le PC est à la limite : Claude ≈ 1,1 Go, WebView2, Chrome, ChatGPT, compression mémoire. |
| Disque C: | médiane 86 %, au-dessus de 90 % pendant 24 % du temps | Disque presque plein (92,4 % au dernier relevé). |
| Processus PowerShell (STONY AI) | médiane 257 Mo, maximum 914 Mo | Voir §4. |

Ce que ces journaux **ne prouvent pas** : que STONY AI soit la cause des plantages du PC. Le PC manque de RAM et de place sur C:, et d'autres logiciels lourds tournent en même temps. Le nettoyage du Temp abîmait des dossiers d'autres logiciels ; c'est une cause **possible** d'erreurs dans ces logiciels, pas une certitude.

## 2. Corrections de la 1.22.0 (aucune nouvelle fonction)

1. **Nettoyage du dossier Temp sans danger pour les autres logiciels** (`TempScan`, `TempDelete`).
   - Fichiers posés directement dans Temp : effacés seulement s'ils n'ont pas changé depuis 2 jours.
   - Sous-dossiers : effacés seulement si **rien** dedans n'a changé depuis 7 jours. Sinon, le dossier reste entier.
   - Les liens et jonctions ne sont jamais suivis. Le parcours est limité à 15 s et 200 000 fichiers.
   - Un fichier verrouillé ou déjà parti est compté « ignoré », sans ligne d'erreur. Les dossiers vidés sont retirés.
   - La liste des fichiers n'est plus gardée 5 minutes en mémoire partagée : seuls les compteurs le sont.
2. **Compteurs de disque (droits administrateur)** : un refus n'est plus noté comme erreur et n'est redemandé qu'après 24 h.
3. **Fenêtre fermée pendant une réponse** : n'est plus notée dans `api-errors.log` (messages Windows anglais et français, et Linux).
4. **Alertes RAM et processeur** : une notification au plus toutes les 2 h par type. L'alerte reste visible dans l'application.
5. **Page principale** : préparée une seule fois, au lieu de relire et réencoder 2,5 Mo à chaque ouverture.
6. **Mesures du processeur et de la RAM** : compteurs .NET gardés ouverts au lieu d'une requête WMI toutes les 10 s. Retour automatique à WMI si le compteur n'existe pas.
7. **Lanceurs du paquet Store** :
   - manifeste propre (identité STONY AI, écran haute résolution PerMonitorV2, sans droits administrateur) ;
   - fiche du fichier : nom, éditeur, version = celle de `StonyAI.ps1`.
8. **Versions cohérentes** : en-tête de `StonyAI.ps1`, politique de confidentialité (1.22.0) et `docs/API.md` (277 routes, vérifiées contre le code).

## 3. Mesures avant / après

Machine de test : Linux, PowerShell 7, sans fenêtre ouverte. Ce **n'est pas** le PC de l'utilisateur. Les chiffres comparent 1.21.0 et 1.22.0 dans les mêmes conditions. Ils ne promettent rien sur Windows. Script : `Outils/Mesurer-STONY-AI.ps1` sur Windows (voir §6).

| Mesure | 1.21.0 | 1.22.0 |
|---|---|---|
| Ouverture de la page principale (médiane de 30) | 63 à 78 ms | 21 à 30 ms |
| Dossier d'un logiciel actif dans Temp (4 001 fichiers dont 1 récent) | **4 000 effacés** | 0 effacé |
| Dossier abandonné depuis 20 jours (test automatique) | effacé | effacé, puis dossier retiré |
| Démarrage jusqu'à la première page | 3,4 à 4,3 s | 4,4 s (écart dans le bruit de mesure) |
| Processeur au repos, après la première minute | 0,3 à 1 % (pics à la minute) | pas de changement mesurable |
| Mémoire (PowerShell 7) | plateau ≈ 600 Mo après 4 min, pas de fuite sur 8 min | même plateau |

Essai **non retenu** : réduire le nombre de fils de l'API de 8 à 4 n'a rien changé à la mémoire (595 contre 608 Mo). Le réglage est donc laissé tel quel.

**Non vérifié sur Windows** : le gain des compteurs .NET (point 6), qui soulage surtout le service Windows WmiPrvSE, et le manifeste des lanceurs. Il faudra relancer le kit de certification (WACK) sur Windows pour le vérifier.

**Tests automatiques** (Run-All, 70 suites) : **1 431 / 1 441**. Les 10 échecs sont les mêmes qu'en 1.21.0 : ce sont des tests qui ont besoin d'un vrai Windows (Run-Tests 29/38, Policy 4/5) et ne peuvent pas passer sur la machine de test Linux. Nouvelle suite `Run-Tests-1220.ps1` : 14/14. Un test de la suite 1130 dépendait de l'heure (il échouait entre minuit et 1 h) : il a été corrigé.

## 4. Vérification des affirmations de l'audit externe

| Affirmation | Verdict | Détail |
|---|---|---|
| WACK : avertissement, échec « Blocked executables » | Plausible, non bloquant | La certification Microsoft de la 1.21.0 a réussi. Les mentions de powershell, cmd, reg et wscript sont au cœur de l'architecture PowerShell : impossible de les retirer sans changer d'architecture (§5). |
| WACK : avertissement DPI sur les deux lanceurs | Exact | Corrigé dans `Store/Build-MSIX.ps1` (manifeste PerMonitorV2). À revérifier avec WACK. |
| Pas de `AppxSignature.p7x` | Exact mais normal | Un paquet envoyé au Store n'est pas signé : c'est Microsoft qui le signe à la publication. Pour installer hors Store, utiliser `Outils/Signer-STONY-AI.ps1`. |
| Lanceurs « x86 » | Inexact | Compilés en `anycpu` : l'en-tête PE32 est normal pour du .NET neutre, et ils tournent en 64 bits sur Windows 64 bits. L'identité « MyApplication.app 1.0.0.0 » était exacte : corrigée. |
| Versions contradictoires | Exact en partie | En-tête « v3.0.0 », politique « 1.8.0 » et API « 1.8.0 / 253 routes » corrigés. Les « 2.x / 3.x » des commentaires et de l'historique du README sont l'ancienne numérotation interne. Ils sont gardés comme historique, et l'en-tête le dit. La seule source de version est `$AppVersion`, lue par le paquet, l'interface et les tests. |
| 1,45 Mo, 10 902 lignes, 795 fonctions, 1 056 `catch` dont 655 vides | Confirmé (1.22.0 : 1,46 Mo, 10 971 lignes, 796 fonctions, 1 066 `catch`, 657 vides) | Les `catch` vides n'ont **pas** tous été remplacés. Les chemins d'erreur vus dans les vrais journaux sont traités. Remplacer 657 blocs à l'aveugle créerait plus de risques que de gains (§5, étape 2). |
| index.html de 2,56 Mo, 397 `onclick`, 19 minuteries | Confirmé (432 `onclick`) | Les minuteries sont déjà suspendues quand la fenêtre est cachée (1.21.0). Le découpage reste à faire (§5). |
| Test Copilot : RAM 404 à 439 Mo, processeur 6,6 % | Non reproductible ici | Les mesures Linux ne sont pas comparables. À remesurer sur le PC avec le script. |
| « lastTick vide » | Normal | Aucune tâche de fond n'est activée par défaut, donc rien ne s'exécute. |

## 5. Verdict sur l'architecture PowerShell monolithique

Critères demandés : démarrage à froid sous 5 s, processeur au repos sous 1 %, RAM mesurée, 100 cycles sans plantage, aucun `catch` silencieux.

- **Démarrage et processeur au repos** : atteignables avec PowerShell (mesuré ici : 3,4 à 4,4 s et moins de 1 % hors pics).
- **RAM** : c'est la vraie limite. Chaque fil de l'API garde sa propre copie compilée du script de 1,46 Mo. Le service tourne donc autour de 250 Mo sur Windows (médiane réelle) avec des pics jusqu'à 914 Mo. Sur un PC dont la RAM est déjà à 80 %, c'est lourd.
- **WACK « Blocked executables »** : impossible à effacer tant que le produit lance PowerShell.

**Conclusion honnête** : le monolithe peut être rendu fiable et silencieux, mais il ne deviendra pas léger. Plan de migration proposé, par étapes, sans tout réécrire d'un coup :

1. **Hôte .NET** (C#, .NET 8, une seule application). Il remplace `HttpListener` en PowerShell et les lanceurs, et sert l'interface et les routes simples (santé, mesures, alertes) en code compilé. Mémoire visée : moins de 80 Mo. Ce chiffre reste à mesurer.
2. **Modules PowerShell chargés à la demande** pour les diagnostics et réparations, découpés par domaine (disque, réseau, pilotes…), avec un `catch` qui journalise toujours via une fonction commune. Les `catch` vides sont retirés module par module, avec un test pour chacun.
3. **Interface découpée** : un fichier par page, `onclick` remplacés par des écouteurs, une seule boucle de rafraîchissement centrale.
4. **WACK** : une fois PowerShell lancé seulement pour les diagnostics demandés, et plus en permanence, l'échec « Blocked executables » peut disparaître. Ce point est à confirmer par un vrai passage WACK.

## 6. À faire sur le PC Windows

1. Installer la 1.22.0, l'utiliser normalement une journée.
2. Lancer `Outils/Mesurer-STONY-AI.ps1`. Il travaille en lecture seule, sans droits administrateur et sans rien envoyer en ligne. Il écrit un rapport dans `Documents\STONY AI Rapports`. L'option `-Demarrage` mesure le démarrage à froid, après accord, car elle ferme puis relance STONY AI.
3. Relancer le kit WACK sur le nouveau paquet MSIX.
4. Non fait volontairement : les 100 cycles de lancement et fermeture. Ils fermeraient l'application en boucle sur le PC de l'utilisateur, ce qui doit se faire sur un PC de test.
