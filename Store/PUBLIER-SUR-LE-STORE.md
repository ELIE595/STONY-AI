# Publier STONY AI sur le Microsoft Store — guide pas à pas (débutant)

Durée totale : environ 1 h de travail, puis 1 à 3 jours d'attente pour la vérification de Microsoft.
Coût : **gratuit** pour un compte développeur individuel.

> Important : Microsoft signe lui-même le paquet lors de la publication. Vous n'avez **pas** besoin d'acheter un certificat.

---

## Étape 0 — Vérifier STONY AI sur votre PC (10 min)

1. Installez la version 1.21.0 normale (code PowerShell du README).
2. Ouvrez STONY AI > **Paramètres** > **Contrôle complet** > **Lancer**.
3. Corrigez ce qui est rouge si possible, puis cliquez **Enregistrer le rapport**.
4. Prenez vos **captures d'écran** maintenant (Windows + Maj + S, fenêtre agrandie, 1366 × 768 ou plus). Gardez-les dans un dossier.

## Étape 1 — Créer le compte développeur (15 min)

1. Allez sur **https://storedeveloper.microsoft.com** et cliquez **Commencer**.
2. Connectez-vous avec votre compte Microsoft (Outlook/Hotmail).
3. Choisissez **Individuel** (Individual), pays **France** (ou le vôtre).
4. Saisissez votre nom d'éditeur : par exemple **Elie Stone**. Il sera visible sur le Store.
5. Vérifiez votre identité (pièce d'identité + selfie) quand c'est demandé.

## Étape 2 — Réserver le nom « STONY AI » (2 min)

1. Dans **Partner Center** (https://partner.microsoft.com/dashboard), menu **Apps et jeux** > **+ Nouveau produit** > **Application MSIX ou PWA**.
2. Tapez **STONY AI** > **Vérifier la disponibilité** > **Réserver le nom du produit**.
   - Si le nom est pris, essayez « STONY AI Assistant PC ».

## Étape 3 — Copier vos 3 identifiants (2 min)

1. Dans la page du produit : **Gestion des produits** > **Identité du produit**.
2. Copiez dans un bloc-notes ces 3 valeurs **exactement** :

| Dans Partner Center | Exemple | Paramètre du script |
|---|---|---|
| Package/Identity/Name | `12345ElieStone.STONYAI` | `-IdentityName` |
| Package/Identity/Publisher | `CN=1A2B3C4D-....` | `-Publisher` |
| Package/Properties/PublisherDisplayName | `Elie Stone` | `-PublisherDisplayName` |

## Étape 4 — Fabriquer le paquet .msix (5 min)

Ouvrez **PowerShell** (pas besoin d'être administrateur) et collez, en remplaçant les 3 valeurs entre guillemets :

```powershell
$dir = Join-Path $env:USERPROFILE 'Downloads\STONY-AI-1.25.0'
Set-Location (Join-Path $dir 'Store')
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-MSIX.ps1 `
  -IdentityName "COLLEZ-ICI-Package-Identity-Name" `
  -Publisher "CN=COLLEZ-ICI-Publisher" `
  -PublisherDisplayName "Elie Stone"
```

Ce que fait le script :
- il vérifie le code de STONY AI ;
- il fabrique `StonyLauncher.exe` et `StonyStartup.exe` avec le compilateur déjà présent dans Windows ;
- s'il ne trouve pas l'outil Microsoft `makeappx`, il le télécharge depuis NuGet (paquet officiel Microsoft, environ 100 Mo) et vérifie sa signature Microsoft ;
- il crée `STONY-AI_1.25.0.0_x64.msix` dans le dossier **Bureau\STONY-AI-Store**.

À la fin, la fenêtre doit afficher **« Paquet prêt »** avec le chemin du fichier.

### Étape 4 bis — Tester le paquet sur votre PC avant de l'envoyer (recommandé, 10 à 20 min)

Ouvrez **PowerShell en administrateur** (clic droit sur PowerShell > Exécuter en tant qu'administrateur) et collez :

```powershell
Set-Location (Join-Path $env:USERPROFILE 'Downloads\STONY-AI-1.21.0\Store')
powershell -NoProfile -ExecutionPolicy Bypass -File .\Tester-Paquet.ps1 -Wack
```

- Le script signe une **copie de test** du paquet (le vrai paquet envoyé au Store n'est pas modifié), lance le test officiel de Microsoft (`-Wack`, si le Windows App Certification Kit est installé ; sinon il explique comment l'installer), installe la copie comme le Store et vérifie que STONY AI répond.
- Vérifiez ensuite le Contrôle complet et une réparation avec accord Windows.
- Pour tout enlever : relancez avec `-Remove`.

## Étape 5 — Mettre en ligne la politique de confidentialité (10 min)

Le Store exige une adresse web publique.

1. Votre adresse de contact (eliestone27@gmail.com) est déjà dans `docs\privacy.html` : rien à modifier.
2. Le plus simple et gratuit : **GitHub Pages**.
   - Créez un compte sur https://github.com, puis un dépôt public nommé `stony-ai`.
   - **Add file** > **Upload files** > déposez `privacy.html` > **Commit changes**.
   - **Settings** > **Pages** > Source : **Deploy from a branch**, branche **main**, dossier **/ (root)** > **Save**.
   - Après 1 à 2 minutes, votre adresse est : `https://VOTRE-NOM.github.io/stony-ai/privacy.html`.
3. Ouvrez cette adresse dans Edge pour vérifier qu'elle s'affiche.

## Étape 6 — Remplir la soumission (20 min)

Dans Partner Center, produit STONY AI > **Démarrer votre soumission** :

1. **Tarification et disponibilité**
   - Prix : **Gratuit**.
   - Visibilité : **Masquée / privée** pour le premier essai (voir étape 7). Choisissez « Disponibilité privée » et ajoutez votre propre adresse e-mail Microsoft.
2. **Propriétés** : remplissez avec le tableau de `Store\FICHE-STORE.md` (catégorie *Utilitaires et outils*, URL de confidentialité de l'étape 5).
3. **Classification par âge** : questionnaire IARC, réponses dans `FICHE-STORE.md`.
4. **Packages** : glissez le fichier `.msix` du Bureau\STONY-AI-Store. Partner Center doit afficher le nom, la version **1.25.0.0** et l'architecture **x64** sans erreur.
5. **Fiches du Store** : ajoutez **Français (France)** et **Anglais (États-Unis)**, copiez les textes de `FICHE-STORE.md`, déposez vos captures et `Store\Listing\Store-logo-300x300.png`.
6. **Options de soumission** > **Notes pour la certification** : collez le bloc en anglais de `FICHE-STORE.md`.
   - Partner Center demande aussi une justification des **capacités restreintes** : depuis la 1.20.0, seulement `runFullTrust` (`unvirtualizedResources` a été refusée par Microsoft le 14/12/2026 et retirée du paquet) : collez la partie « Restricted capability justification ».
7. Cliquez **Envoyer au Store**.

## Étape 7 — Premier essai privé (obligatoire avant le public)

Quand la soumission est **publiée** en privé (1 à 3 jours) :

1. Ouvrez le lien Store reçu, installez STONY AI **depuis le Store**.
2. Désinstallez d'abord la version normale si elle est installée (pour ne pas confondre les deux).
3. Vérifiez sur votre PC, et notez le résultat :
   - [ ] STONY AI s'ouvre depuis le menu Démarrer (aucun blocage **Smart App Control** ni message rouge).
   - [ ] **Contrôle complet** : le bloc *Installation* affiche « Édition Microsoft Store ».
   - [ ] Une réparation avec droits administrateur (ex. *Vider le cache DNS*) demande l'accord Windows **puis affiche son résultat**.
   - [ ] Paramètres Windows > Applications > **Démarrage** : STONY AI y figure et peut être activé.
   - [ ] Paramètres > Mise à jour dans STONY AI indique « les mises à jour arrivent par le Microsoft Store ».
4. Si tout est coché : Partner Center > **Tarification et disponibilité** > **Public** > nouvelle soumission. Sinon, envoyez-moi le rapport du Contrôle complet.

## Mises à jour futures

1. Je vous livre une nouvelle version (par exemple 3.6.1).
2. Vous relancez l'étape 4 avec **les mêmes** 3 valeurs → nouveau `.msix` (3.6.1.0).
3. Partner Center > **Mettre à jour** > remplacez le paquet > Envoyer. Les utilisateurs la reçoivent automatiquement.

---

## Si Microsoft refuse le paquet

| Message | Que faire |
|---|---|
| *Restricted capability* / justification insuffisante | Recopiez la justification de `FICHE-STORE.md`, en précisant que les réparations admin ne démarrent qu'après un clic et l'accord Windows. |
| *10.2.x Security — app runs scripts* | Répondez que le script est **inclus et signé dans le paquet**, que l'IA ne génère jamais de commande, et que la liste des outils est fixe. |
| *App does not launch* | Envoyez-moi `%APPDATA%\STONY AI\startup-error.log` et `errors.log` de votre test privé. |
| *Identity mismatch* à l'envoi | Les 3 valeurs de l'étape 3 sont mal copiées : relancez l'étape 4 avec les bonnes. |

## Ce qui reste incertain (honnêtement)

- **Smart App Control** : il peut bloquer des scripts PowerShell même dans un paquet signé par le Store. Seul l'essai privé de l'étape 7 le dira.
- **Certification** : Microsoft accepte des applications avec `runFullTrust`, mais l'usage de PowerShell et des droits administrateur peut entraîner des questions. La justification est prête ; une deuxième soumission est parfois nécessaire.
