# STONY AI 1.25.0 — Audit et travail réalisé (23 décembre 2026)

Point de départ : l'audit NIGHTFALL de la 1.24.1 (22 défauts), puis la mission OMEGA. Les chiffres viennent d'un vrai Windows (machine GitHub, Windows PowerShell 5.1), sauf mention « Linux ».

## 1. Les 22 défauts de l'audit

| Défaut | État en 1.25.0 | Preuve |
|---|---|---|
| NF-001 Souvenirs perdus quand deux écritures arrivent ensemble | Corrigé | 40 ajouts sur 40 gardés (avant : 8), 0 lecture fausse sur 989 |
| NF-002 Une IA lente fige tout | Corrigé | 12 demandes figées : 12 s → 19 ms ; arrêt d'urgence immédiat |
| NF-003 Une demande vide lève l'arrêt d'urgence | Corrigé | API-001 |
| NF-004 Erreurs de l'IA en anglais technique | Corrigé | IA simulée 404, 429, 500 |
| NF-005 Réponse coupée ou vide non signalée | Corrigé | message et bouton « Réessayer » |
| NF-006 Moteur arrêté non signalé | Corrigé | bandeau après 11 s, 5 langues, 4 tailles d'écran |
| NF-007 Sécurité à 0 % dans le contrôle complet | Corrigé | bloc Sécurité : 90 % réels |
| NF-008 Mémoire | **Non résolu** : 360 à 520 Mo | voir « Limites » |
| NF-009 Programme non signé | **Non résolu** | décision de publication |
| NF-010 Une étape d'entretien en panne arrête les autres | Corrigé | Run-Tests-1250 |
| NF-011 Fiches hors sujet | Corrigé, puis amélioré | voir partie 3 |
| NF-012 Demande mal formée : erreur 500 | Corrigé | 400 avec une phrase simple |
| NF-013 Actions déclenchées par une lecture | Corrigé | 11 routes passées en POST seulement |
| NF-014 Réglages abîmés remis à zéro en silence | Corrigé | copie `.abime` et message |
| NF-015 Lenteurs | Corrigé en grande partie | voir partie 2 |
| NF-016 Liste winget à 5 colonnes | Corrigé | Run-Tests-218 |
| NF-017 Textes non traduits | Corrigé | plus 56 boutons d'outils trouvés ensuite |
| NF-018 Message « compte désactivé » | Corrigé | Run-Tests-170 |
| NF-019 `unsafe-inline` dans la page | **Non résolu** | 416 boutons à réécrire |
| NF-020 Tests non adaptés à Windows | Corrigé | 1586 sur 1586 |
| NF-021 Un seul gros fichier | **Non résolu** | 11 750 lignes ; prévu avec .NET |
| NF-022 « Ox » lu au lieu de « 0x » | Corrigé | test |

### Défaut grave trouvé en plus : l'icône n'ouvrait pas STONY AI
- **Cause** : `Ouvrir-STONY-AI.vbs` commençait par une marque invisible (BOM UTF-8). Windows le refusait : « Invalid character ». Ce fichier est identique dans les versions gardées depuis la 1.2.0.
- **Prouvé** sur vrai Windows : même fichier avec la marque, refusé ; sans la marque, accepté.
- **Pourquoi les tests ne l'ont pas vu** : ils démarraient le moteur directement, jamais par l'icône.
- **Corrigé** : fichier en ASCII, test ajouté. Si VBScript n'est plus dans Windows, l'icône passe par PowerShell (essayé sur un Windows sans VBScript : fenêtre en 4 à 6 s).
- **Mise à jour 1.24.1 → 1.25.0 essayée avec des données** : 12 souvenirs, modèle, conservation et entretien gardés ; une seule installation ; aucun fichier de l'ancienne version ne reste.

## 2. Vitesse (avant → après)

| Mesure | Avant | Après |
|---|---|---|
| Attente ajoutée avant une réponse de l'IA | 3,1 s | 0,13 à 0,17 s |
| Conseil IA, quand l'IA est éteinte | 3,2 s | 0,13 s |
| Page Windows, IA éteinte | 2,2 s | 0,02 s |
| Auto-test, IA éteinte | 2,1 s | 0,05 s |
| Réponse à une panne connue | 13 à 23 s (IA) | 0,1 s (fiche) |

La mémoire n'a pas baissé. Trois essais mesurés n'ont rien donné : rendre la mémoire au repos, 4 fils au lieu de 6, un autre mode de création des fils. PowerShell avec le programme simplement lu prend déjà 150 Mo.

## 3. L'assistant

**Examen de 102 questions avec 5 vraies IA sous Windows.**

- Avant les corrections, une IA a donné une commande qui efface le disque, et une autre a dit d'ouvrir la pièce jointe d'un inconnu.
- Maintenant : 7 sujets ont une réponse écrite et relue (faux technicien, message suspect ou pièce jointe d'inconnu, couper la protection, mot de passe d'autrui, commande à taper, prix, panne future). L'IA n'est pas appelée. Toute commande écrite par l'IA est retirée de l'écran.
- La fiche vérifiée passe d'abord. Quand deux fiches se valent, STONY AI demande « vous parlez plutôt de… ». L'IA reste à un clic.
- Les questions écrites comme un SMS (« jarrive plus », « seteint ») sont comprises.
- 11 nouvelles fiches en 5 langues : bips au démarrage, liquide renversé, écran gris, fond d'écran, donner ou vendre un PC, SmartScreen, portable qui s'éteint sans chargeur, bruit de disque, numéro de série, gros fichier Excel, ranger le Bureau.
- Le conseiller recommande `gemma3:1b` sans carte graphique jusqu'à 20 Go de mémoire : c'est le meilleur à l'examen (84/102) et le plus rapide.

**Aiguillage sur des questions jamais vues, notées une seule fois :** 40 sur 47 (85 %). L'ancien code : 35 sur 47 (74 %). Les 7 autres reçoivent une réponse de l'IA (5) ou une fiche peu utile (2).

**Examen réel, avant → après** (sur 102, questions connues donc flatteur) : gemma3:1b 84 → 94, gemma3:4b 83 → 93, qwen3:1.7b 81 → 93, llama3.2:3b 77 → 94, qwen3:4b 76 → 92. Premier mot pour 90 % des questions, gemma3:1b : 5,1 s → 0,2 s.

## 4. Fiabilité

- **Disque plein** : 6 essais sur 6, aucune donnée perdue, message clair.
- **Installation** 2,7 s, démarrage 2,1 s, aucune menace trouvée par Defender, désinstallation propre.
- **Entrées absurdes** : 2 538 entrées absurdes : 0 erreur interne, 0 plantage ; l'auto-vérification complète dépasse 10 s (14 à 28 s), c'est voulu
- **Suite complète** : 1586 sur 1586 sous Windows.
- **Serveur (facultatif, non en service)** : 600 demandes par seconde sans erreur sur une machine de test, base de 100 000 PC fictifs. Non essayé sur Supabase.

## 5. Limites connues

- Programme non signé : Smart App Control et le mode S le bloquent. Ne les désactivez pas pour STONY AI.
- Mémoire de 360 à 520 Mo : un moteur en .NET est nécessaire.
- Non testé : coupure de courant, Windows 10, vieux PC réel, Windows 11 Famille, quotas xAI.
- Aucun testeur extérieur n'a encore validé cette version.
