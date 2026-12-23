# Dossier pour le service informatique (STONY AI 1.28.0)

Ce document décrit ce que fait le programme. Ce n'est ni une certification, ni un avis juridique.

## En une minute
- Assistant pour un PC Windows : surveillance, entretien, réparations avec accord. Écrit en PowerShell lisible, sans service Windows ni pilote.
- S'installe dans le compte de l'employé, sans droits administrateur.
- N'écoute que sur le PC lui-même (127.0.0.1, ports 47800 à 47815). Aucun port n'est ouvert au réseau.
- Pas de console centrale et pas de prise en main à distance : le service informatique règle, le PC applique.

## Où sont les données

| Donnée | Emplacement | Sort du PC ? |
|---|---|---|
| Réglages, journaux, mesures | `%APPDATA%\STONY AI` | Non |
| Programme | `%LOCALAPPDATA%\Programs\STONY AI` | Non |
| Clé d'une IA en ligne, si l'employé en met une | fichier chiffré par Windows (DPAPI, lié au compte) | Non |
| Rapport du mois et résumé | le dossier partagé choisi par l'entreprise | Vers ce dossier seulement |

Le résumé du mois contient : nom du PC, version, note de santé, place libérée, pourcentage de temps saturé, nombre de blocages et d'extinctions brutales. Il ne contient ni nom d'utilisateur, ni nom de programme, ni nom de fichier.

## Ce qui peut aller sur Internet, et comment le bloquer

| Sortie | Quand | Règle qui la bloque |
|---|---|---|
| IA en ligne (`api.x.ai`) | seulement si l'employé la choisit et accepte | Interdire l'IA en ligne |
| Statistiques et rapports d'erreur | seulement après accord | Interdire les statistiques |
| Mises à jour de STONY AI, modèles d'IA, outils de fabricant | sur clic | Interdire les téléchargements |
| Recherche web (`html.duckduckgo.com`, `learn.microsoft.com`) | si l'employé demande une recherche | aucune règle : à filtrer sur votre proxy |
| Test de débit (`speed.cloudflare.com`), test de connexion (`1.1.1.1`) | diagnostic réseau | aucune règle : à filtrer sur votre pare-feu |

## Protections
- Jeton aléatoire à chaque démarrage, demandé par toutes les commandes locales.
- La page n'exécute que le code livré avec STONY AI (empreintes SHA-256, sans « unsafe-inline »).
- L'IA ne lance jamais de commande libre : elle choisit dans une liste fermée, et une action sensible demande un accord.
- Journal des actions chaîné : une modification faite en dehors de STONY AI se voit.
- Contrôle des fichiers du programme par empreintes. Une personne capable de remplacer la liste peut aussi la refaire : ce n'est pas une signature.
- Bouton d'arrêt d'urgence, toujours disponible, même avec des règles d'entreprise.

## Limites à connaître avant de décider
- Programme **non signé** et lancé avec `-ExecutionPolicy Bypass`. Il ne marche pas là où AppLocker, WDAC ou Smart App Control exige une signature.
- Un employé administrateur de son PC peut modifier les règles.
- Pas d'audit de sécurité par un cabinet extérieur. Les essais sont faits par l'éditeur sur Windows Server 2025, pas encore sur un parc réel.
- Éditeur individuel : pas de contrat de support ni de délai garanti.

## Données personnelles
Le traitement reste sur le PC. Si vous activez le dossier des rapports, le nom du PC peut désigner une personne : informez vos employés et fixez une durée de conservation, selon les règles de votre pays.

## Essayer sans risque
Un ou deux PC, règles posées, deux semaines. Regardez ensuite dans les rapports le temps saturé et le nombre de blocages.
