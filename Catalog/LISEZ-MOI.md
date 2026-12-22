# Tâches de fond de STONY AI (1.21.0)

Ce dossier contient le catalogue des **1 200 tâches de fond** :

- `BackgroundTaskCatalog.ps1` : la liste des 21 domaines, des 120 éléments du PC et des 10 opérations, et les règles de l'ordonnanceur (file, dépendances, verrous, limites). Ce fichier ne lit et ne modifie rien sur le PC.
- `Generate-BackgroundTaskCatalog.ps1` : refait `background-tasks.json` à l'identique (même fichier, octet pour octet).
- `background-tasks.json` : l'inventaire publié des 1 200 tâches, pour le lire ou le vérifier. STONY AI ne le lit pas au démarrage (il construit la liste en mémoire, plus vite).

## Pour les débutants

- Une tâche ne s'exécute **que si vous la lancez ou la programmez**, depuis la page **Outils > Tâches de fond**.
- Au plus **2 tâches à la fois** et 2 par minute. Rien ne tourne pendant un arrêt d'urgence, « Ne pas déranger », sur batterie (si le mode batterie est actif) ou quand le PC est déjà très chargé.
- Les tâches qui **lisent** (vérifier, mesurer, comparer, expliquer) ne changent rien.
- « Prévenir » envoie une notification, « Noter dans le journal » écrit une ligne sur ce PC, « Programmer » ajoute une vérification chaque jour : tout est annulable.
- Les 3 tâches **« Préparer… »** demandent votre accord, **ne modifient rien** et vous disent où agir. L'accord ne sert qu'une fois et n'est pas gardé après un redémarrage.
- Chaque résultat dit s'il a été **lu**, **limité**, **illisible sur ce PC**, **annulé** ou en **échec**.

## Régénérer et tester

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Catalog\Generate-BackgroundTaskCatalog.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1210.ps1
```
