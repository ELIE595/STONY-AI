# STONY AI 1.21.0 — analyse et corrections

## 1. Exigences Microsoft Store (Policies 7.20, en vigueur depuis le 22/10/2026)

| Règle | Exigence | État 1.21.0 |
|---|---|---|
| 10.1 | Description exacte, valeur claire au premier lancement | Fiche mise à jour : les tâches de fond sont décrites comme « facultatives, en lecture seule, lancées ou programmées par vous ». Aucune promesse de 1 200 réparations. |
| 10.2.2 | Pas de code téléchargé qui change le fonctionnement | Le catalogue est livré dans le paquet (`Catalog/`), jamais téléchargé. |
| 10.2.8 | Accord avant tout changement de Windows | Les tâches de fond ne modifient jamais Windows. Les 360 tâches « Préparer… » demandent un accord et ne font que dire où agir. |
| 10.4.2 | Démarrage rapide, application réactive | Rien n'est chargé au démarrage tant qu'aucune tâche n'est programmée ; au plus 2 tâches à la fois ; contrôles coûteux espacés (voir 3). |
| 10.5 | Données personnelles décrites et maîtrisées | Nouvelle catégorie « Tâches de fond » dans Confidentialité (effaçable) et dans « Tout effacer » ; politique de confidentialité mise à jour. |
| 10.6 | Capacités justifiées | Inchangé : `runFullTrust` seul (depuis 1.20.0). |
| 10.9 | Respect des réglages de notification | « Prévenir » passe par le circuit existant (Ne pas déranger, regroupement). |
| 11.16 | IA générative signalable | Inchangé (bouton « Signaler cette réponse » depuis 1.20.0). |

## 2. Travail Copilot (branche `elie595-catalogue-taches-stony-ai`) : ce qui a été trouvé

Le travail partait de la version **1.0.0** (le dépôt GitHub), pas de la 1.20.0 : il aurait effacé 20 versions de travail. Il a été **réécrit dans la 1.21.0** au lieu d'être copié. Défauts corrigés :

1. **Tâches sensibles lancées sans accord** : l'opération « sécuriser » était écrite sans accent dans la règle de risque (`securiser`) et avec accent dans le catalogue (`sécuriser`) : 120 tâches sensibles ne demandaient aucun accord.
2. **Le passage automatique vidait la file** : il était appelé sans adaptateur, donc chaque tâche en file passait « indisponible » et disparaissait.
3. **État perdu entre les requêtes** : l'état était gardé dans le script (une copie par fil) et réinitialisé à chaque appel de `/api/task-scheduler`.
4. **Lenteur** : le fichier JSON de 800 Ko était relu et analysé à chaque requête.
5. **Faux résultats** : les adaptateurs renvoyaient le même texte pour toutes les cibles d'un domaine (« Mesurer : Température » disait « N contrôles lus »), avec l'état « terminée ».
6. **Jeton écrit dans la page `/task-catalog`** : recul par rapport à la protection 1.5.0. Cette page n'est pas reprise ; la carte est intégrée à l'interface (page Outils).
7. **`Tests/Run-All.ps1` remplacé** par un script qui ne lançait plus que le catalogue (les 140 autres suites étaient ignorées). L'original est gardé.
8. Interface en français seulement, avec `confirm()` sans traduction ; accords gardés après un redémarrage.

## 3. Efficacité

- **Réparations automatiques** : 16 contrôles coûteux étaient refaits chaque minute quand ils ne trouvaient rien (tâches planifiées, journaux de Windows, antivirus, pare-feu, Wi-Fi, carte graphique…). Chacun a maintenant son rythme : de 5 minutes à 24 heures (`AfDue`).
- **Démarrage** : la liste des programmes et la vérification de leurs signatures étaient lues deux fois par minute ; une seule lecture, sauf si une entrée a été déplacée.
- **Alimentation** : `powercfg` n'est plus lancé chaque minute sur secteur.
- **Périphériques** : une liste illisible était relue chaque minute ; maintenant toutes les 30 minutes.
- **Note de santé du jour** : cherchée une fois par jour au lieu de chaque minute.
- **Interface** : quand la fenêtre est cachée ou réduite, elle n'interroge plus STONY AI (environ 50 requêtes par minute en moins) ; tout est relu dès son retour.
- **Tâches de fond** : catalogue construit une fois en mémoire ; une même source lue au plus une fois par 5 minutes pour toutes ses tâches ; rien n'est chargé si rien n'est programmé.

Les gains de temps sont estimés d'après le code ; ils ne sont pas mesurés sur un vrai Windows (l'environnement de test est Linux).

## 4. Sécurité

- `GET /api/panic` levait l'arrêt d'urgence ; `GET /api/quiet` annulait « Ne pas déranger » ; `GET /api/privacy/clean` effaçait d'anciennes données. Corrigé.
- 13 routes d'action refusent maintenant une simple lecture (405).

## 5. Limites

- Les 360 tâches « Préparer… » ne réparent pas : elles disent où agir. C'est voulu (règle 10.2.8 et vos consignes).
- Une partie des 120 éléments est illisible sur certains PC (droits, matériel) : la tâche le dit (« illisible sur ce PC »).
- La part de processeur affichée par tâche est une estimation haute (elle compte tout STONY AI pendant la lecture).
- Les textes renvoyés par Windows dans le détail d'un résultat restent en français quand ils n'ont pas de traduction.
