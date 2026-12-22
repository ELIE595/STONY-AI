# STONY AI — Liste de vérification avant chaque version

À cocher avant de publier ou d'envoyer une nouvelle version.

## 1. Code et tests

- [ ] Le numéro de version est changé dans `StonyAI.ps1` (`$AppVersion`). Les tests le lisent seuls depuis la 3.1.1.
- [ ] Les nouveautés sont écrites en haut du `README.md` (section « Nouveautés X.Y.Z »).
- [ ] Toutes les suites passent : `powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-All.ps1`.
- [ ] Les seuls échecs restants sont connus et notés (sous Linux : 9 dans la suite d'origine, 1 dans « Policy »).

## 2. Sur un vrai PC Windows 11 (PowerShell 5.1)

- [ ] L'installation par le zip se termine par « Vérification : tout est en place ».
- [ ] Une seule copie tourne : Paramètres > État de STONY AI > « Copies de STONY AI : 1 ».
- [ ] L'icône de la barre des tâches est nette (ligne « Icône de la fenêtre » au vert).
- [ ] Les boutons de la page Actions affichent « En cours… », puis « ✓ ».
- [ ] « Vérifier les mises à jour » répond en moins de 75 secondes, ou affiche « Réessayer ».
- [ ] « Préparer un rapport de diagnostic » crée bien le zip sur le Bureau.
- [ ] STONY AI apparaît dans Paramètres > Applications > Applications installées, et la désinstallation fonctionne.
- [ ] L'interface est vérifiée à 1920×1080, 1366×768, 768×1024 et 390×844, en clair et en sombre, en français et en anglais.

## 3. Publication publique (à faire une fois)

- [ ] Le code et l'installateur sont signés avec un certificat de signature de code.
- [ ] La politique de confidentialité (`docs/CONFIDENTIALITE.md`) contient une adresse de contact.
- [ ] La page de téléchargement donne la version, les nouveautés et l'empreinte SHA-256 du zip.
- [ ] Le modèle économique est décidé.

## 4. Règles du projet, toujours vraies

- [ ] Aucune commande libre écrite par l'IA, aucun code qui se modifie lui-même.
- [ ] Aucun programme de l'utilisateur fermé : seuls les processus de STONY AI peuvent être arrêtés.
- [ ] Rien ne tourne quand le PC est éteint ou en veille, et Smart App Control n'est pas contourné.
- [ ] Aucun faux succès : une mesure illisible est affichée « indisponible ».
