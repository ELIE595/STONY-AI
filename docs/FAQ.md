# STONY AI — Questions fréquentes

**STONY AI, c'est quoi ?**
Le médecin de votre PC : il le surveille, explique simplement ce qui ne va pas, et le répare seulement avec votre accord. Tout se passe sur votre PC.

## Installation et démarrage

**Windows bloque l'installation (Smart App Control ou « Windows a protégé votre ordinateur »).**
STONY AI n'est pas encore signé par un certificat. Suivez le fichier `LISEZ-MOI-MISE-A-JOUR.txt` : clic droit sur le zip > Propriétés > Débloquer, puis lancez l'installation en PowerShell. STONY AI ne contourne jamais Smart App Control.

**L'installateur demande « (O/n) ». Que taper ?**
La lettre **O** (ou simplement Entrée) pour oui, **N** pour non. Le chiffre 0 est aussi compris comme oui.

**Comment savoir quelle version j'ai ?**
Le numéro est affiché dans le titre de la fenêtre et dans Paramètres > Version et installation en cours.

**Plusieurs copies de STONY AI tournent en même temps.**
Depuis la 3.1.0, elles sont arrêtées toutes seules au démarrage. Vous pouvez le vérifier dans Paramètres > État de STONY AI > « Copies de STONY AI ».

**Comment désinstaller ?**
Paramètres de Windows > Applications > Applications installées > STONY AI > Désinstaller. On vous demande si vous voulez aussi effacer vos réglages.

## Utilisation

**Que veut dire « indisponible » ?**
Que Windows n'a pas donné la mesure. Ça ne veut pas dire que tout va bien : STONY AI préfère le dire plutôt que d'inventer une valeur.

**La température affichée me paraît fausse.**
Windows donne souvent la température d'une « zone thermique », proche du processeur sans être celle de ses cœurs. Si la valeur ne bouge jamais, STONY AI vous prévient qu'il s'agit sans doute d'une valeur fixe.

**Pourquoi ma note de santé a baissé ?**
Sous « Bilan de la semaine », la liste « Ce qui fait perdre des points » donne chaque problème et son coût (−25 pour un point critique, −10 pour un avertissement).

**Internet ne marche pas. Que faire ?**
Diagnostic > Réseau et Wi-Fi > « Diagnostiquer ma connexion ». En 3 vérifications, STONY AI dit si la panne vient du Wi-Fi ou du câble, de la box, ou des noms de sites (DNS), et quoi faire.

**Ma batterie tient moins longtemps.**
La carte Batterie donne la capacité restante, et quand Windows a assez d'historique, la vitesse d'usure et le temps estimé avant de passer sous 80 %.

**La vérification des mises à jour ne répond pas.**
Elle s'arrête au bout de 75 secondes avec un bouton « Réessayer ». Si le problème continue, ouvrez PowerShell, tapez `winget upgrade` une fois pour accepter ses conditions, puis réessayez.

## Intelligence artificielle

**Faut-il installer une IA ?**
Non. Le diagnostic, l'entretien et les réparations fonctionnent sans IA. L'IA sert à discuter et à expliquer.

**Quelle IA choisir ?**
Ollama ou LM Studio fonctionnent sur votre PC : rien ne sort. Grok (xAI) fonctionne en ligne : vos questions et les mesures jointes sont envoyées à xAI, après votre accord. Paramètres conseille un modèle selon la mémoire de votre PC.

**L'IA peut-elle faire n'importe quoi sur mon PC ?**
Non. Elle explique et propose. Les actions sont écrites à l'avance, vous voyez le plan, et rien n'est fait sans votre accord. Les actions sensibles (envoyer, supprimer, acheter) demandent un accord séparé.

## Confidentialité et sécurité

**Mes données partent-elles sur Internet ?**
Non, sauf dans quatre cas que vous déclenchez : Grok choisi comme IA, recherche web confirmée, test de débit, diagnostic de connexion. Le détail est dans `docs/CONFIDENTIALITE.md`.

**STONY AI peut-il fermer mes programmes ?**
Non, jamais. Il peut seulement arrêter ses propres copies.

**Comment obtenir de l'aide ?**
Paramètres > État de STONY AI > « Préparer un rapport de diagnostic ». Un zip est créé sur votre Bureau, sans clé, mot de passe ni fichier personnel. Envoyez-le à la personne qui vous aide.
