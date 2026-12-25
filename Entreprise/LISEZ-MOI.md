# STONY AI pour les entreprises (1.29.0)

Ce dossier sert au service informatique. L'employé n'a rien à faire.

## Ce que l'entreprise peut imposer

| Règle | Effet sur le PC de l'employé |
|---|---|
| **Imposer l'entretien automatique** | L'entretien reste allumé. L'employé ne peut pas le couper. Le bouton d'arrêt d'urgence reste toujours disponible. |
| **Plage horaire** | L'entretien ne tourne qu'entre deux heures, par exemple 12 h → 14 h, ou 18 h → 8 h la nuit. |
| **Dossier partagé des rapports** | Chaque mois, le rapport du mois (sans nom d'utilisateur) et un petit résumé JSON y sont copiés, sous la forme `NOMDUPC-2026-12.html` et `NOMDUPC-2026-12.json`. |
| **Imposer le Secours automatique** (1.28) | Le Secours (PC saturé) reste allumé. |
| **Interdire l'IA en ligne** (1.28) | Aucune question ne part vers un service d'IA. L'IA installée sur le PC reste possible. |
| **Interdire les téléchargements** (1.28) | Pas de modèle d'IA, de mise à jour ni d'outil de fabricant téléchargé par STONY AI. |
| **Interdire les statistiques** (1.28) | Rien n'est envoyé, même si l'employé avait accepté. |
| **Interdire les réparations administrateur** (1.28) | Elles sont refusées par le programme. |
| **Interdire la fermeture automatique** (1.28) | Aucun programme n'est fermé sans clic de l'employé. |
| **Nom de l'entreprise** | Affiché à l'employé à côté des réglages gérés. |

Toutes ces règles sont lues dans `HKLM\SOFTWARE\Policies\STONY AI`. Un compte normal ne peut pas modifier cet endroit.

## Méthode 1 : stratégie de groupe ou Intune (plusieurs PC)
1. Copiez `STONYAI.admx` dans `C:\Windows\PolicyDefinitions` (ou dans le magasin central du domaine).
2. Copiez `fr-FR\STONYAI.adml` dans `C:\Windows\PolicyDefinitions\fr-FR`. Faites de même pour `en-US`.
3. Ouvrez l'éditeur de stratégie de groupe : Configuration ordinateur → Modèles d'administration → **STONY AI**.
4. Avec Intune, importez le fichier ADMX dans « Modèles d'administration importés ».

## Méthode 2 : à la main, sur un seul PC
STONY AI s'installe dans le compte de la personne qui lance l'installation. Il faut donc deux étapes si l'employé a un compte normal.

**Étape 1, administrateur : poser les règles.** Ouvrez PowerShell **en tant qu'administrateur**, dans le dossier de STONY AI :
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-STONY-AI.ps1 -ReglesSeulement -Verrouiller -PlageEntretien "12-14" -DossierRapports "\\serveur\STONY" -NomEntreprise "Mon entreprise"
```

**Étape 2, session de l'employé : installer**, dans un PowerShell normal :
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-STONY-AI.ps1 -Silencieux -EntretienAuto
```
Sans droits administrateur, les règles de l'étape 1 ne sont **pas** posées et un message l'indique. STONY AI ne demande jamais ces droits lui-même.

Options de la 1.28 pour l'étape 1 : `-ImposerSecours`, `-InterdireIAenLigne`, `-InterdireTelechargements`, `-InterdireStatistiques`, `-InterdireReparationsAdmin`, `-InterdireFermetureAuto`.

## Méthode 3 : Intune (application Win32) ou autre outil de déploiement
STONY AI s'installe par utilisateur : choisissez le contexte **Utilisateur**.

| Champ | Valeur |
|---|---|
| Installation | `powershell -NoProfile -ExecutionPolicy Bypass -File Install-STONY-AI.ps1 -Silencieux -EntretienAuto -Journal "%TEMP%\STONY-AI-installation.log"` |
| Désinstallation | `powershell -NoProfile -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\Programs\STONY AI\Uninstall-STONY-AI.ps1" -Silencieux` |
| Détection | script `Entreprise\Detecter-STONY-AI.ps1` (dans le contexte de l'utilisateur) |

Codes de fin : **0** réussi, **1** échec (voir le journal), **2** PowerShell bridé par Windows, **3** règles demandées mais non posées (il faut être administrateur). La désinstallation garde les données de l'employé ; ajoutez `-EffacerDonnees` pour les effacer.

## Vérifier
- Sur le PC, la carte « Entretien automatique » affiche « Géré par votre entreprise ».
- Les réglages gérés ne sont plus modifiables.
- Pour tester tout de suite la copie du rapport, dans cette même carte, cliquez sur **« Envoyer le rapport du mois au dossier de l'entreprise »**.

## Retirer les règles
Désactivez les stratégies, ou supprimez la clé `HKLM\SOFTWARE\Policies\STONY AI`. Désinstaller STONY AI ne supprime pas cette clé, parce qu'elle appartient à l'entreprise.

## Limites
- Les règles et l'installation silencieuse sont essayées sur un vrai Windows Server 2025, avec un compte administrateur et un compte normal. Elles n'ont pas encore été essayées dans un vrai domaine ni avec un vrai Intune.
- Le programme n'est pas signé : un PC où AppLocker, WDAC ou Smart App Control exige une signature le bloquera.
- Le dossier partagé doit être joignable depuis le PC, et les comptes des employés doivent pouvoir y écrire.
