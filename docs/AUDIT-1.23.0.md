# STONY AI 1.23.0 — « Accélérer mon PC », actions visibles

Date : 22 décembre 2026. Base : 1.22.0. Cette version regroupe la 1.22.1, jamais livrée seule.

## Pourquoi cette version

Trois sources disent la même chose :

- **Elie** : « il ne répare pas assez, il n'organise pas ». La plupart des utilisateurs ne sont pas à l'aise en informatique : STONY AI doit faire à leur place.
- **Le rapport de test de Kimi** : beaucoup de surveillance, peu d'actions concrètes, pas d'avant/après visible.
- **La mesure sur le vrai PC** (22/12, 00:39) :
  - mémoire à 91,3 % sur 7,9 Go ;
  - disque C: plein à 93,1 % ;
  - 27 plantages Windows sur 7 jours, dont 0 de STONY AI ou de PowerShell (Unity x4, Explorateur, userinit, audiodg) ;
  - STONY AI à 512 Mo une minute après son démarrage.

## Ce qui change

### 1. « Accélérer mon PC » (page d'accueil)

- **Analyse en lecture seule** (`GET /api/boost`). Elle donne une liste précise, avec la taille de chaque point :
  - **fichiers temporaires inutilisés**, avec les règles sûres de la 1.22.0 ;
  - **éléments de la Corbeille de plus de 30 jours** : seule la date de suppression est lue ;
  - **programmes de plus de 300 Mo** à fermer : les programmes protégés et STONY AI ne sont jamais proposés ;
  - **Téléchargements** (fichiers de plus de 30 jours) et **Bureau** à ranger.
- **Cases cochées d'avance** : seulement les deux nettoyages sûrs. Les programmes et les rangements sont décochés.
- **Exécution** (`POST /api/boost/run`) :
  - elle exige `confirm`, une analyse de moins de 30 minutes, et pas d'arrêt d'urgence ni de mode lecture seule ;
  - l'analyse est « consommée » : pour recommencer, il faut analyser de nouveau ;
  - un programme ne peut être fermé que s'il figurait dans la dernière analyse, et seulement poliment (comme la croix de sa fenêtre) ;
  - un élément inconnu est ignoré.
- **Avant/après mesuré** juste avant et juste après : place libre et mémoire utilisée. Le résultat est gardé dans `boost.json` et noté au journal d'activité.
- **Un seul « Annuler »** remet Bureau et Téléchargements en place.
- **Apprend des choix**, sur ce PC seulement :
  - un rangement fait est pré-coché la fois suivante ;
  - proposé mais décoché, il est oublié ;
  - une fermeture de programme n'est jamais pré-cochée.
- **« Le faire automatiquement »** : il active l'entretien automatique, avec confirmation, pour les seules actions sûres déjà faites (Corbeille et rangements seulement si l'utilisateur les a faits). Il ne ferme jamais un programme.
- **Confidentialité** : nouvelle catégorie « Accélérer mon PC ». `boost.json` est inclus dans « Tout effacer ».
- **Interface** : 49 textes et 15 phrases avec chiffres traduits (anglais, espagnol, arabe, swahili).

### 2. Premier vrai ménage dès l'installation

- À la première utilisation, si la personne répond « Oui (conseillé) » à « Voulez-vous que STONY AI entretienne le PC tout seul ? », STONY AI fait **tout de suite** un premier ménage avec les actions sûres de l'entretien automatique. Avant, il attendait en silence la tâche suivante.
- L'écran « C'est prêt ! » montre :
  - la place libérée ;
  - ce qui a été fait ;
  - l'état d'Internet : il fonctionne, il ne répond pas bien (cache DNS déjà vidé, conseil de redémarrer la box) ou il n'y a aucune connexion.
- Réponse « Non » : rien n'est fait.

### 3. Icône dans la barre des tâches (venue de la 1.22.1)

- Windows 11 rangeait la fenêtre STONY AI sous l'identité d'Edge, et la barre des tâches montrait donc le logo d'Edge.
- STONY AI donne maintenant à **sa propre fenêtre seulement** son identité (`ElieStone.STONYAI`), son icône et sa commande de relance. On peut donc l'épingler. Edge n'est pas modifié.
- Le résultat est noté dans `icon-status.log`. Si Windows refuse, l'ancien comportement reste.
- **Non vérifié sur Windows** : à confirmer dans `icon-status.log` après l'installation.

### 4. Plus léger

- **Préparation du démarrage** (base de connaissances, fiche du PC, contrôles) repoussée de 60 s après le démarrage de Windows.
  - Mesure (PowerShell 7, Linux) : 496 → 358 Mo pendant les 2 premières minutes.
  - Ensuite, environ 8 % de moins à 4 minutes (602 → 554 Mo).
  - Contrepartie : pendant la première minute, la première réponse de l'assistant peut être plus lente.
- **Mémoire rendue** après le démarrage, puis toutes les 5 minutes. Mesure : 630 → 595 Mo à 5 minutes.

### 5. Paquet Microsoft Store allégé

Ces éléments ne partent plus dans le MSIX (ils restent dans le zip) :
- le README et le dossier `docs` ;
- le générateur du catalogue ;
- les notes LISEZ-MOI ;
- le jeu d'évaluation de l'IA.

Ils ne servent pas à l'application, et ils contenaient le texte signalé par le contrôle « Blocked executables » du WACK. **À confirmer** par un nouveau passage du WACK sur Windows.

### 6. Outil de mesure corrigé (venu de la 1.22.1)

- Sous Windows PowerShell 5.1, `Invoke-WebRequest` analyse toute la page de 2,5 Mo. Les « 11 s » mesurées sur le PC d'Elie venaient de la lenteur de l'outil lui-même, pas de STONY AI.
- La page est maintenant mesurée avec `WebClient` : environ 50 ms en test.
- Les plantages Windows sont listés par programme, en séparant « fermé » et « bloqué ».


### 7. Travail de nuit (22/12, après 01 h 45) : backend revu bloc par bloc

**Vitesse de chaque requête : la plus grosse découverte**
- Tout le traitement des requêtes tenait dans un seul bloc : environ 800 fonctions, puis un `switch` de **279 routes sur 1 460 lignes**. PowerShell interprétait ce `switch` à chaque appel, même quand la route ne correspondait pas. Mesure isolée : 15 à 30 ms perdus par appel.
- Le traitement est maintenant coupé en deux :
  - **préparation** : fonctions et tables fixes, faite **une seule fois par fil** ;
  - **requête** : faite à chaque appel. Les extensions de l'utilisateur sont rejouées à chaque requête, comme avant.
- Les routes sont servies par une **table**. Chaque route est un petit bloc préparé une fois. Il s'exécute dans la portée de la requête, dans une boucle d'un seul tour, pour que `break` et `continue` gardent leur sens. Si le découpage échoue au démarrage, l'ancien `switch` est gardé tel quel et l'échec est noté dans `startup-error.log`.
- Mesure avec curl (PowerShell 7, Linux, 15 appels par route, médiane), entre la 1.22.0 et la 1.23.0 :

  | Route | 1.22.0 | 1.23.0 |
  |---|---|---|
  | `/api/metrics` | 13,9 ms | 8,8 ms |
  | `/api/alerts` | 14,1 ms | 7,3 ms |
  | `/api/checks` | 16,7 ms | 8,0 ms |
  | `/api/settings` | 14,7 ms | 5,5 ms |
  | `/api/repairs` | 17,8 ms | 9,6 ms |
  | page `/` | 12,9 ms | 7,7 ms |

  Sous Windows PowerShell 5.1, plus lent à interpréter, le gain devrait être plus grand. Ce n'est **pas encore mesuré** : à vérifier avec `Outils/Mesurer-STONY-AI.ps1`.

**« Santé du PC » plus rapide**
- À l'ouverture, la page lançait **18 analyses d'un coup**. Le serveur pouvait en traiter jusqu'à 8 en parallèle, dont des lectures lourdes des journaux de Windows, et le bilan principal attendait derrière.
- Maintenant, le bilan part d'abord. Ensuite, chaque carte ne se charge que **quand elle arrive à l'écran**, et 3 au plus à la fois.

**Bug corrigé : deux fonctions `explainErr` dans l'interface**
- La carte « Expliquer un code d'erreur » appelait en réalité la fonction de la carte « Expliquer un message d'erreur ». Elle lisait la mauvaise case et ne répondait jamais.
- La fonction a été renommée. C'était le seul doublon de fonction dans l'interface : je l'ai vérifié sur les 2,6 Mo de script.

**« Il ne voit pas mon écran »**
- Bouton « Lire le message affiché à l'écran ». **Seulement au clic**, STONY AI lit le **texte** des petites fenêtres de message ouvertes, puis l'explique avec la base d'erreurs locale.
- Pas d'image, pas de champ de saisie ni de mot de passe. Rien n'est gardé ni envoyé.

**« Accélérer mon PC », complété** à partir des fonctions que les guides de Microsoft et les outils du même genre (Microsoft PC Manager, CCleaner, BleachBit) mettent en avant :
- **caches des navigateurs fermés** : connexions, mots de passe et historique conservés, navigateur ouvert jamais touché ;
- **vieux rapports d'erreurs** (plus de 14 jours) ;
- **« Relancer Internet »** quand le PC est connecté mais que les sites ne répondent plus : cache DNS vidé, puis nouvelle vérification ;
- **mode « PC lent »** proposé sur les PC à 4 cœurs ou moins, ou quand la mémoire dépasse 80 % ;
- **conseils** à faire soi-même : redémarrer un PC allumé depuis 3 jours ou plus, programmes trop nombreux au démarrage, disque presque plein. Ces conseils ne font rien seuls ; un bouton « Voir » ouvre la bonne carte.

**Journaux d'erreurs** : les caches de navigateur et les rapports d'erreurs verrouillés ne produisent plus une ligne d'erreur par fichier. C'est le même défaut que celui du nettoyage du dossier Temp en 1.22.0.

**PC qui n'arrivent pas à lancer STONY AI** (« certains PC fixes »)
- **Constat** : Windows en **mode S** et certains contrôles d'applications (y compris Smart App Control) bloquent PowerShell. STONY AI ne peut alors pas fonctionner.
- **Ce qui a changé** : le lanceur Store échouait **en silence** ; il affiche maintenant un message clair, sans demander de désactiver une protection.
- **Ce qui reste à faire** : le vrai remède est l'hôte .NET (§5 de `AUDIT-1.22.0.md`).
- **Windows 32 bits** : `Build-MSIX.ps1` accepte maintenant `-Architecture x86`, pour fabriquer un paquet à ajouter à côté du x64 dans Partner Center. Ce n'est **pas encore essayé** dans Partner Center.

**Conseil « heures d'activité »** : une seule minute d'usage ne compte plus comme une « vraie heure » d'utilisation. Avant, une connexion à minuit faussait le conseil.


**Entreprises : maintenance automatique sans gêner le travail**
- **Plage horaire d'entretien**, dans « Entretien automatique » : par exemple 12 h → 14 h, ou 18 h → 8 h la nuit. En dehors de cette plage, l'entretien automatique attend. Un entretien demandé à la main reste toujours possible.
- **Installation pré-réglée** pour l'informaticien : `Install-STONY-AI.ps1 -Silencieux -EntretienAuto -PlageEntretien "12-14"`. Aucune question n'est posée, l'entretien est activé d'avance, l'écran de première utilisation n'est pas montré, et la plage est enregistrée. Une plage invalide est refusée avant toute installation.
- **Non fait** (prévu en 1.24.0) :
  - réglages verrouillés pour l'employé ;
  - rapport mensuel déposé automatiquement dans un dossier partagé.

**Sécurité de Windows** : les messages d'installation et de démarrage ne disent plus « désactivez Smart App Control ». Ils expliquent la cause, sans demander d'affaiblir une protection (règle du projet).

## Tests

- Nouvelle suite `Run-Tests-1230.ps1`, 41 tests :
  - l'analyse ;
  - les refus : pas de confirmation, GET, rien coché, arrêt d'urgence, analyse trop ancienne ;
  - Temp, Corbeille, rangements, annulation unique ;
  - apprentissage des choix, confidentialité, traductions, paquet ;
  - premier ménage à l'installation ;
  - lecture du message d'erreur à l'écran, conseils, routes servies par table, Santé du PC progressive ;
  - plage horaire et installation pré-réglée pour les entreprises ;
  - compatibilité PowerShell 5.1.
- `Run-Tests-1220` complétée (icône, mémoire, outil de mesure).
- `Run-Tests-1130` : un test qui dépendait de l'heure de la journée a été corrigé.
- Tests corrigés parce qu'ils étaient faux, pas le produit :
  - `Run-Tests-230` : un commentaire mal placé empêchait la suite de démarrer ;
  - `Run-Tests-321` : le test dépendait de la vitesse du démarrage ;
  - `Run-Tests-131` : il cherchait l'ancien nom interne.
- `Run-All` signale maintenant en rouge une suite qui plante avant la fin. Avant, elle disparaissait du total sans prévenir.
- **Résultat complet (Linux, PowerShell 7) : 1475 / 1485 tests réussis sur 72 suites.**
  - Les 10 échecs sont les mêmes qu'en 1.22.0. Ils viennent de fonctions qui n'existent que sous Windows : chiffrement Windows (DPAPI), inventaire matériel (CIM), lancement en arrière-plan.
  - `Run-Tests.ps1` : 29 / 38. `Run-Tests-Policy` : 4 / 5.
  - Ces deux suites sont à lancer sur le PC Windows.
- Démarrage à froid mesuré :
  - la page répond en 2,7 s, comme en 1.22.0 ;
  - le premier diagnostic arrive en 7,6 s, comme en 1.22.0 ;
  - le découpage des routes ne ralentit donc pas le démarrage.
- Captures vérifiées à 1920, 1366, 768 et 390 px, en thème clair et sombre, dans les 5 langues (français, anglais, espagnol, arabe de droite à gauche, swahili). Deux corrections ont suivi : la mise en page des cases à cocher, et les nombres en français (« 91,3 % »).
- Le nouveau code n'ajoute aucun `catch` vide : chaque erreur est notée (`Oops`) ou gardée dans un champ d'état.

## Limites honnêtes

- **Mémoire** : STONY AI reste lourd (environ 500 Mo sous PowerShell 7 en test, 512 Mo mesurés sur le PC d'Elie au démarrage). Il ne deviendra vraiment léger qu'avec la migration .NET décrite dans `AUDIT-1.22.0.md`.
- **Non mesuré sur Windows** : l'icône, les gains réels d'« Accélérer mon PC » sur le PC d'Elie et le WACK. À mesurer avec `Outils/Mesurer-STONY-AI.ps1` et le kit WACK.
- **« Gérer tous les problèmes »** : STONY AI traite automatiquement les petites pannes connues (fichiers inutiles, Internet bloqué par le DNS, 25 réparations automatiques). Une panne de box, de matériel ou de Windows lui-même reste expliquée, pas réparée seule.
- **Signature du paquet** : le Store signe à la publication. Une signature locale avec un certificat de confiance est payante et n'est pas faite.
- **`catch` vides restants dans le reste du code** : 657. Ils ne sont pas remplacés à l'aveugle ; le plan prévoit de le faire module par module, avec des tests (§5 de `AUDIT-1.22.0.md`).
