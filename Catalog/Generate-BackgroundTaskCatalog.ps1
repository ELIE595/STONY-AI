$ErrorActionPreference = 'Stop'

$domainTargets = [ordered]@{
    sauvegarde = @('Dossier de sauvegarde', 'Derniere sauvegarde', 'Source de sauvegarde', 'Version restauree', 'Espace de sauvegarde', 'Integrite des fichiers', 'Date de retention', 'Cle de copie', 'Chemin de restauration', 'Journal de sauvegarde')
    entretien = @('Fichiers temporaires', 'Cache DNS', 'Rapports anciens', 'Telechargements anciens', 'Caches applicatifs', 'Bureau', 'Installateurs anciens', 'Fichiers inutilises', 'Frequence du nettoyage', 'Journal d entretien')
    diagnostic = @('Etat du disque', 'Etat de la memoire', 'Charge du processeur', 'Temperature', 'Réseau', 'Pilotes', 'Evenements système', 'Démarrage', 'Batterie', 'Dispositifs')
    reparation = @('Configuration DNS', 'Proxy utilisateur', 'Connexion réseau', 'Recherche Windows', 'Bluetooth', 'Heure système', 'Microsoft Store', 'Pare-feu', 'Defender', 'Cache des icones')
    interface = @('Contraste', 'Taille du texte', 'Navigation clavier', 'Ordre de tabulation', 'Etiquettes', 'Themes clair/sombre', 'Fenetre active', 'Debordements', 'Notifications', 'Langue')
    ia = @('Contexte local', 'Mémoire approuvee', 'Compétences approuvees', 'Consentement cloud', 'Mode Ollama', 'Prompt non fiable', 'Réponse a verifier', 'Historique de conversation', 'Source du fournisseur', 'Arret de la conversation')
    onboarding = @('Premiere utilisation', 'Question entretien', 'Question notifications', 'Niveau d explication', 'Demonstration sûre', 'Validation des droits', 'Mode simple', 'Parametres essentiels', 'Guide d urgence', 'Confidentialite initiale')
    confidentialité = @('Dossier autorise', 'Envoi sortant', 'Cle enregistrée', 'Historique local', 'Rapport partageable', 'Memoire personnelle', 'Adresse IP locale', 'Applications autorisees', 'Rapport d incidents', 'Effacement des donnees')
    sécurité = @('Mise a jour Defender', 'Pare-feu actif', 'Ports ouverts', 'Partages locaux', 'Controle utilisateur', 'Acces administrateur', 'Extension navigateur', 'Redirection DNS', 'Tache planifiée', 'Applications au démarrage')
    réseau = @('Passerelle', 'Resolveur DNS', 'Connexion Wi-Fi', 'Connexion filaire', 'Coupures recentes', 'Proxy', 'Latence', 'Debit local', 'Cache DNS', 'Service Windows')
    sauvegarde_pc = @('Point de restauration', 'Historique Windows', 'Dossier systeme', 'Dossier utilisateur', 'Disque systeme', 'Corbeille', 'Version des fichiers', 'Dossier OneDrive', 'Cle USB', 'Restauration verifiee')
    accessibilité = @('Lecteur d ecran', 'Raccourcis clavier', 'Zoom', 'Sous-titres', 'Vitesse de lecture', 'Texte alternatif', 'Focus visible', 'Couleurs non essentielles', 'Actions avec temporisation', 'Confirmation des erreurs')
}

$operations = [ordered]@{
    verifier = 'Verifier'
    comparer = 'Comparer'
    mesurer = 'Mesurer'
    alerter = 'Préparer une alerte'
    expliquer = 'Expliquer'
    planifier = 'Planifier'
    restaurer = 'Préparer une restauration'
    sécuriser = 'Sécuriser'
    optimiser = 'Optimiser'
    documenter = 'Documenter'
}

$items = [System.Collections.Generic.List[object]]::new()
$sequence = 1
foreach ($domain in $domainTargets.Keys) {
    foreach ($target in $domainTargets[$domain]) {
        foreach ($operationName in $operations.Keys) {
            $risk = if ($operationName -in @('restaurer', 'securiser', 'optimiser')) { 2 } else { 0 }
            $priority = switch ($domain) {
                'sécurité' { 100 }
                'sauvegarde' { 95 }
                'sauvegarde_pc' { 95 }
                'reparation' { 90 }
                'confidentialité' { 90 }
                'diagnostic' { 80 }
                default { 60 }
            }
            $items.Add([pscustomobject]@{
                id = ('task-{0:D4}' -f $sequence)
                domain = $domain
                target = $target
                operation = $operationName
                title = ('{0} : {1}' -f $operations[$operationName], $target)
                description = ('{0} localement « {1} » dans le domaine « {2} », avec un résultat visible et aucune action externe implicite.' -f $operations[$operationName], $target, $domain)
                risk = $risk
                consentRequired = ($risk -ge 2)
                reversible = $true
                priority = $priority
                cpuPercentEstimate = if ($operationName -eq 'mesurer') { 5 } else { 3 }
                memoryMbEstimate = 24
                timeoutSeconds = 30
                resourceLock = ('catalog:' + $domain + ':' + $target)
                status = 'available'
            })
            $sequence++
        }
    }
}

$output = Join-Path $PSScriptRoot 'background-tasks.json'
$json = ConvertTo-Json -InputObject @($items) -Depth 5
[IO.File]::WriteAllText($output, $json, [Text.UTF8Encoding]::new($false))
Write-Output ('Generated {0} background tasks in {1}' -f $items.Count, $output)
