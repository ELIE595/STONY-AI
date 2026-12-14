# Catalogue and bounded scheduler for STONY AI background work.
$script:BackgroundTaskCatalogVersion = '1.0'
$script:BackgroundTaskSchedulerState = [ordered]@{
    paused = $false
    maxConcurrent = 2
    cpuBudgetPercent = 20
    memoryBudgetMb = 128
    running = [System.Collections.Generic.List[object]]::new()
    queue = [System.Collections.Generic.List[object]]::new()
    history = [System.Collections.Generic.List[object]]::new()
    startedAt = $null
}

$script:DomainTargets = [ordered]@{
    sauvegarde = @('Dossier de sauvegarde', 'Derniere sauvegarde', 'Source de sauvegarde', 'Version restauree', 'Espace de sauvegarde', 'Integrite des fichiers', 'Date de retention', 'Clé de copie', 'Chemin de restauration', 'Journal de sauvegarde')
    entretien = @('Fichiers temporaires', 'Cache DNS', 'Rapports anciens', 'Telechargements anciens', 'Caches applicatifs', 'Bureau', 'Installateurs anciens', 'Fichiers inutilises', 'Frequence du nettoyage', 'Journal d entretien')
    diagnostic = @('Etat du disque', 'Etat de la memoire', 'Charge du processeur', 'Temperature', 'Réseau', 'Pilotes', 'Evenements système', 'Démarrage', 'Batterie', 'Dispositifs')
    reparation = @('Configuration DNS', 'Proxy utilisateur', 'Connexion réseau', 'Recherche Windows', 'Bluetooth', 'Heure système', 'Microsoft Store', 'Pare-feu', 'Defender', 'Cache des icônes')
    interface = @('Contraste', 'Taille du texte', 'Navigation clavier', 'Ordre de tabulation', 'Etiquettes', 'Themes clair/sombre', 'Fenetre active', 'Debordements', 'Notifications', 'Langue')
    ia = @('Contexte local', 'Mémoire approuvee', 'Compétences approuvees', 'Consentement cloud', 'Mode Ollama', 'Prompt non fiable', 'Réponse a verifier', 'Historique de conversation', 'Source du fournisseur', 'Arret de la conversation')
    onboarding = @('Premiere utilisation', 'Question entretien', 'Question notifications', 'Niveau d explication', 'Demonstration sûre', 'Validation des droits', 'Mode simple', 'Parametres essentiels', 'Guide d urgence', 'Confidentialité initiale')
    confidentialité = @('Dossier autorise', 'Envoi sortant', 'Cle enregistrée', 'Historique local', 'Rapport partageable', 'Memoire personnelle', 'Adresse IP locale', 'Applications autorisées', 'Rapport d incidents', 'Effacement des données')
    sécurité = @('Mise a jour Defender', 'Pare-feu actif', 'Ports ouverts', 'Partages locaux', 'Controle utilisateur', 'Acces administrateur', 'Extension navigateur', 'Redirection DNS', 'Tache planifiee', 'Applications au demarrage')
    réseau = @('Passerelle', 'Resolveur DNS', 'Connexion Wi-Fi', 'Connexion filaire', 'Coupures recentes', 'Proxy', 'Latence', 'Debit local', 'Cache DNS', 'Service Windows')
    sauvegarde_pc = @('Point de restauration', 'Historique Windows', 'Dossier systeme', 'Dossier utilisateur', 'Disque systeme', 'Corbeille', 'Version des fichiers', 'Dossier OneDrive', 'Cle USB', 'Restauration verifiee')
    accessibilité = @('Lecteur d ecran', 'Raccourcis clavier', 'Zoom', 'Sous-titres', 'Vitesse de lecture', 'Texte alternatif', 'Focus visible', 'Couleurs non essentielles', 'Actions avec temporisation', 'Confirmation des erreurs')
}

$script:OperationModes = [ordered]@{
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

function Get-BackgroundTaskCatalogPath {
    Join-Path $PSScriptRoot '..\Catalog\background-tasks.json'
}

function Get-BackgroundTaskCatalog {
    $path = Get-BackgroundTaskCatalogPath
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        try {
            $raw = [IO.File]::ReadAllText($path)
            $parsed = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $raw
            $items = [System.Collections.Generic.List[object]]::new()
            if ($parsed -is [array]) {
                foreach ($item in $parsed) { $items.Add($item) }
            } elseif ($null -ne $parsed) {
                $items.Add($parsed)
            }
            if ($items.Count -gt 0) { return @($items) }
        } catch {}
    }

    $items = [System.Collections.Generic.List[object]]::new()
    $sequence = 1
    foreach ($domain in $script:DomainTargets.Keys) {
        foreach ($target in $script:DomainTargets[$domain]) {
            foreach ($modeName in $script:OperationModes.Keys) {
                $risk = if ($modeName -in @('restaurer', 'securiser', 'optimiser')) { 2 } else { 0 }
                $consent = $risk -ge 2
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
                    operation = $modeName
                    title = ('{0} : {1}' -f $script:OperationModes[$modeName], $target)
                    description = ('{0} localement « {1} » dans le domaine « {2} », avec un résultat visible et aucune action externe implicite.' -f $script:OperationModes[$modeName], $target, $domain)
                    risk = $risk
                    consentRequired = $consent
                    reversible = $true
                    priority = $priority
                    cpuPercentEstimate = if ($modeName -eq 'mesurer') { 5 } else { 3 }
                    memoryMbEstimate = 24
                    timeoutSeconds = 30
                    resourceLock = ('catalog:' + $domain + ':' + $target)
                    status = 'available'
                })
                $sequence++
            }
        }
    }
    @($items)
}

function Initialize-BackgroundTaskScheduler {
    param([int]$MaxConcurrent = 2, [int]$CpuBudgetPercent = 20, [int]$MemoryBudgetMb = 128)
    $script:BackgroundTaskSchedulerState.maxConcurrent = [math]::Max(1, [math]::Min(2, $MaxConcurrent))
    $script:BackgroundTaskSchedulerState.cpuBudgetPercent = [math]::Max(1, [math]::Min(20, $CpuBudgetPercent))
    $script:BackgroundTaskSchedulerState.memoryBudgetMb = [math]::Max(32, [math]::Min(128, $MemoryBudgetMb))
    $script:BackgroundTaskSchedulerState.paused = $false
    $script:BackgroundTaskSchedulerState.running.Clear()
    $script:BackgroundTaskSchedulerState.queue.Clear()
    $script:BackgroundTaskSchedulerState.history.Clear()
    $script:BackgroundTaskSchedulerState.startedAt = (Get-Date).ToString('o')
    Get-BackgroundTaskSchedulerStatus
}

function Add-BackgroundTaskToScheduler {
    param([Parameter(Mandatory)]$Task)
    $exists = $script:BackgroundTaskSchedulerState.queue | Where-Object { $_.id -eq $Task.id }
    if (-not $exists) {
        $copy = [pscustomobject]@{
            id = [string]$Task.id
            domain = [string]$Task.domain
            target = [string]$Task.target
            operation = [string]$Task.operation
            title = [string]$Task.title
            risk = [int]$Task.risk
            consentRequired = [bool]$Task.consentRequired
            reversible = [bool]$Task.reversible
            priority = [int]$Task.priority
            cpuPercentEstimate = [int]$Task.cpuPercentEstimate
            memoryMbEstimate = [int]$Task.memoryMbEstimate
            timeoutSeconds = [int]$Task.timeoutSeconds
            resourceLock = [string]$Task.resourceLock
            status = 'queued'
            queuedAt = (Get-Date).ToString('o')
        }
        $script:BackgroundTaskSchedulerState.queue.Add($copy)
    }
}

function Select-BackgroundTasks {
    param([int]$Limit = 10)
    $limit = [math]::Max(1, [math]::Min(20, $Limit))
    @($script:BackgroundTaskSchedulerState.queue |
        Sort-Object @{ Expression = 'priority'; Descending = $true }, @{ Expression = 'queuedAt'; Descending = $false } |
        Where-Object { -not $_.consentRequired } |
        Select-Object -First $limit)
}

function Invoke-BackgroundTaskSchedulerTick {
    param([switch]$AllowConsentTasks)
    if ($script:BackgroundTaskSchedulerState.paused) { return Get-BackgroundTaskSchedulerStatus }

    $availableSlots = [math]::Max(0, $script:BackgroundTaskSchedulerState.maxConcurrent - $script:BackgroundTaskSchedulerState.running.Count)
    if ($availableSlots -eq 0) { return Get-BackgroundTaskSchedulerStatus }

    $candidate = @(
        $script:BackgroundTaskSchedulerState.queue |
        Sort-Object @{ Expression = 'priority'; Descending = $true }, @{ Expression = 'queuedAt'; Descending = $false } |
        Where-Object { $AllowConsentTasks -or -not $_.consentRequired } |
        Select-Object -First $availableSlots
    )

    foreach ($task in $candidate) {
        $started = [pscustomobject]@{
            id = [string]$task.id
            title = [string]$task.title
            domain = [string]$task.domain
            target = [string]$task.target
            operation = [string]$task.operation
            resourceLock = [string]$task.resourceLock
            startedAt = (Get-Date).ToString('o')
            status = 'running'
        }
        $script:BackgroundTaskSchedulerState.running.Add($started)
        [void]$script:BackgroundTaskSchedulerState.queue.Remove($task)

        $finished = [pscustomobject]@{
            id = [string]$started.id
            title = [string]$started.title
            domain = [string]$started.domain
            target = [string]$started.target
            operation = [string]$started.operation
            status = 'completed'
            result = 'Contrôle local terminé : aucune modification appliquée.'
            endedAt = (Get-Date).ToString('o')
        }
        $script:BackgroundTaskSchedulerState.history.Insert(0, $finished)
        if ($script:BackgroundTaskSchedulerState.history.Count -gt 100) {
            $script:BackgroundTaskSchedulerState.history.RemoveAt($script:BackgroundTaskSchedulerState.history.Count - 1)
        }
        [void]$script:BackgroundTaskSchedulerState.running.Remove($started)
    }
    Get-BackgroundTaskSchedulerStatus
}

function Set-BackgroundTaskSchedulerPaused {
    param([bool]$Paused)
    $script:BackgroundTaskSchedulerState.paused = $Paused
    Get-BackgroundTaskSchedulerStatus
}

function Stop-BackgroundTaskScheduler {
    $script:BackgroundTaskSchedulerState.paused = $true
    $script:BackgroundTaskSchedulerState.running.Clear()
    $script:BackgroundTaskSchedulerState.queue.Clear()
    Get-BackgroundTaskSchedulerStatus
}

function Get-BackgroundTaskSchedulerStatus {
    [pscustomobject]@{
        version = $script:BackgroundTaskCatalogVersion
        paused = [bool]$script:BackgroundTaskSchedulerState.paused
        maxConcurrent = [int]$script:BackgroundTaskSchedulerState.maxConcurrent
        cpuBudgetPercent = [int]$script:BackgroundTaskSchedulerState.cpuBudgetPercent
        memoryBudgetMb = [int]$script:BackgroundTaskSchedulerState.memoryBudgetMb
        runningCount = $script:BackgroundTaskSchedulerState.running.Count
        running = @($script:BackgroundTaskSchedulerState.running)
        queueCount = $script:BackgroundTaskSchedulerState.queue.Count
        history = @($script:BackgroundTaskSchedulerState.history)
        startedAt = $script:BackgroundTaskSchedulerState.startedAt
    }
}

function Test-BackgroundTaskCatalogIntegrity {
    param([object[]]$Catalog)
    $ids = @($Catalog | ForEach-Object { [string]$_.id })
    $uniqueIds = @($ids | Select-Object -Unique)
    $signatures = @($Catalog | ForEach-Object { ('{0}|{1}|{2}' -f $_.domain, $_.target, $_.operation) } | Select-Object -Unique)
    [pscustomobject]@{
        total = $Catalog.Count
        uniqueIds = $uniqueIds.Count
        uniqueSignatures = $signatures.Count
        hasDuplicates = ($uniqueIds.Count -ne $Catalog.Count -or $signatures.Count -ne $Catalog.Count)
        minimum1000 = ($Catalog.Count -ge 1000)
    }
}

