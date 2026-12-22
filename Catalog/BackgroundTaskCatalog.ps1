# STONY AI 1.21.0 — catalogue des tâches de fond et ordonnanceur borné (logique pure, sans accès à Windows).
# Ce fichier est chargé par StonyAI.ps1 (une seule fois par fil de traitement) et par les tests.
# Il ne lit et n'écrit rien sur le PC : les lectures réelles passent par les routes locales de STONY AI,
# appelées par StonyAI.ps1 (fonction BgRun). Compatible Windows PowerShell 5.1.
#
# Modèle : 21 domaines, 120 cibles réelles (chacune lit une route locale de STONY AI déjà utilisée par l'interface),
# 10 opérations par cible = 1 200 tâches. Aucune tâche n'est un doublon : chaque cible a sa propre source.

$BgCatalogVersion = '1.21.0'

# Domaines : clé, libellé, page de l'interface où agir.
$BgDomains = [ordered]@{
    diagnostic = @{ fr = 'Diagnostic'; page = 'diag' }
    reparation = @{ fr = 'Réparation'; page = 'fix' }
    securite = @{ fr = 'Sécurité'; page = 'sec' }
    reseau = @{ fr = 'Réseau'; page = 'diag' }
    sauvegarde = @{ fr = 'Sauvegarde et restauration'; page = 'overview' }
    sauvegarde_pc = @{ fr = 'Sauvegarde du PC'; page = 'act' }
    entretien = @{ fr = 'Entretien'; page = 'overview' }
    interface = @{ fr = 'Interface'; page = 'set' }
    accessibilite = @{ fr = 'Accessibilité'; page = 'set' }
    ia = @{ fr = 'IA'; page = 'chat' }
    onboarding = @{ fr = 'Première utilisation'; page = 'overview' }
    batterie = @{ fr = 'Batterie et alimentation'; page = 'diag' }
    peripheriques = @{ fr = 'Périphériques et pilotes'; page = 'diag' }
    mises_a_jour = @{ fr = 'Mises à jour'; page = 'diag' }
    stockage = @{ fr = 'Stockage'; page = 'diag' }
    rapports = @{ fr = 'Rapports et historique'; page = 'rap' }
    memoire = @{ fr = 'Mémoire de l''application'; page = 'chat' }
    projets = @{ fr = 'Projets et routines'; page = 'mis' }
    donnees = @{ fr = 'Données locales'; page = 'priv' }
    confidentialite = @{ fr = 'Confidentialité'; page = 'priv' }
    windows = @{ fr = 'Contrôles Windows (lecture seule)'; page = 'diag' }
}

# Cibles : domaine, clé, route locale (lecture seule), élément (tableau:clé=valeur ou sous-objet), champ chiffré, règle d'alerte, libellé, lecture lourde.
# Règles d'alerte : gt0 (plus de 0 = à regarder), false (faux = à regarder), true (vrai = à regarder), lt:N (moins de N = à regarder).
$BgTargets = @(
    @('diagnostic', 'cpu', '/api/checks', 'checks:id=cpu', 'value', '', 'Processeur', 0),
    @('diagnostic', 'ram', '/api/checks', 'checks:id=ram', 'value', '', 'Mémoire vive', 0),
    @('diagnostic', 'events', '/api/checks', 'checks:id=events', 'value', '', 'Erreurs système (24 h)', 0),
    @('diagnostic', 'services', '/api/checks', 'checks:id=services', 'value', '', 'Services essentiels', 0),
    @('diagnostic', 'slow', '/api/slow', '', 'causes', 'gt0', 'Causes de lenteur', 1),
    @('diagnostic', 'healthplan', '/api/health/plan', '', 'score', 'lt:70', 'Note de santé', 0),
    @('reparation', 'hungapps', '/api/fix/apps', '', 'hung', 'gt0', 'Programmes qui ne répondent plus', 0),
    @('reparation', 'browsers', '/api/fix/browsers', '', 'browsers', '', 'Navigateurs', 0),
    @('reparation', 'wurepair', '/api/fix/wu', '', 'failures', 'gt0', 'Échecs de Windows Update', 1),
    @('reparation', 'bluetooth', '/api/fix/bluetooth', '', 'devices', '', 'Bluetooth', 0),
    @('reparation', 'displays', '/api/fix/displays', '', 'monitors', '', 'Écrans', 0),
    @('reparation', 'scanners', '/api/fix/scanners', '', 'items', '', 'Scanners', 0),
    @('reparation', 'repairhist', '/api/repairs', '', 'history', '', 'Réparations déjà faites', 0),
    @('securite', 'antivirus', '/api/security/score', 'items:id=antivirus', '', '', 'Antivirus', 1),
    @('securite', 'firewall', '/api/security/score', 'items:id=firewall', '', '', 'Pare-feu', 1),
    @('securite', 'encryption', '/api/security/score', 'items:id=encryption', '', '', 'Chiffrement du disque', 1),
    @('securite', 'signatures', '/api/security/score', 'items:id=signatures', '', '', 'Définitions antivirus', 1),
    @('securite', 'uac', '/api/security/score', 'items:id=uac', '', '', 'Contrôle de compte (UAC)', 1),
    @('securite', 'secupdates', '/api/security/score', 'items:id=updates', '', '', 'Mises à jour de sécurité', 1),
    @('securite', 'lastscan', '/api/security/score', 'items:id=scan', '', '', 'Dernière analyse antivirus', 1),
    @('securite', 'rdp', '/api/security/score', 'items:id=rdp', '', '', 'Bureau à distance', 1),
    @('securite', 'smb1', '/api/security/score', 'items:id=smb1', '', '', 'Ancien partage SMBv1', 1),
    @('securite', 'guest', '/api/security/score', 'items:id=guest', '', '', 'Compte Invité', 1),
    @('securite', 'secureboot', '/api/security/score', 'items:id=secureboot', '', '', 'Démarrage sécurisé', 1),
    @('securite', 'admin', '/api/security/score', 'items:id=admin', '', '', 'Compte du quotidien', 1),
    @('securite', 'secscore', '/api/security/score', '', 'score', 'lt:70', 'Score de sécurité', 1),
    @('securite', 'schedtasks', '/api/security/tasks', '', 'items', 'gt0', 'Tâches planifiées à vérifier', 1),
    @('securite', 'lostready', '/api/security/lost', '', 'items', '', 'Prêt si le PC est perdu', 0),
    @('reseau', 'internet', '/api/checks', 'checks:id=net', 'value', '', 'Connexion Internet', 0),
    @('reseau', 'wifi', '/api/net/wifi', '', 'connected', '', 'Wi-Fi', 0),
    @('reseau', 'outages', '/api/outages', '', 'count', 'gt0', 'Coupures d''Internet (30 jours)', 0),
    @('reseau', 'proxy', '/api/netaudit', 'proxy', '', '', 'Proxy', 0),
    @('reseau', 'hosts', '/api/netaudit', 'hosts', 'risky', 'gt0', 'Fichier hosts', 0),
    @('reseau', 'netissues', '/api/netaudit', '', 'issues', 'gt0', 'Navigateurs et réseau à vérifier', 0),
    @('sauvegarde', 'backupcfg', '/api/backup', '', 'configured', 'false', 'Sauvegarde automatique', 0),
    @('sauvegarde', 'backupdrives', '/api/backup', '', 'drives', '', 'Disques de sauvegarde branchés', 0),
    @('sauvegarde', 'backuplast', '/api/backup', '', 'lastOk', '', 'Dernière sauvegarde réussie', 0),
    @('sauvegarde', 'filesafety', '/api/files/safety', '', 'protectedPct', '', 'Fichiers protégés', 0),
    @('sauvegarde', 'onedrive', '/api/onedrive', '', '', '', 'OneDrive', 0),
    @('sauvegarde_pc', 'restorepoints', '/api/restore', '', 'points', '', 'Points de restauration', 0),
    @('sauvegarde_pc', 'crash', '/api/crash', '', 'kernelPower', 'gt0', 'Arrêts brutaux (7 jours)', 1),
    @('sauvegarde_pc', 'bsod', '/api/crash/explain', '', 'items', 'gt0', 'Écrans bleus expliqués', 1),
    @('sauvegarde_pc', 'timeline', '/api/timeline', '', 'events', '', 'Chronologie du PC', 1),
    @('sauvegarde_pc', 'regressions', '/api/regression/events', '', 'items', 'gt0', 'Changements après une mise à jour', 0),
    @('entretien', 'maintenance', '/api/maintenance', '', 'freedMb', '', 'Entretien automatique', 0),
    @('entretien', 'autofix', '/api/autofix', '', 'log', '', 'Réparations automatiques', 0),
    @('entretien', 'unused', '/api/lighten/unused', '', 'items', '', 'Logiciels peu utilisés', 0),
    @('entretien', 'desktop', '/api/lighten/desktop', '', 'files', 'gt0', 'Fichiers sur le Bureau', 0),
    @('entretien', 'leaks', '/api/leaks', '', 'items', 'gt0', 'Programmes qui grossissent en mémoire', 0),
    @('entretien', 'startupnew', '/api/startup/dated', '', 'recentCount', 'gt0', 'Ajoutés au démarrage', 0),
    @('interface', 'notifications', '/api/notifications', '', 'pending', '', 'Notifications en attente', 0),
    @('interface', 'quiet', '/api/maintenance', '', 'quietUntil', '', 'Ne pas déranger', 0),
    @('interface', 'focus', '/api/focus', '', 'weekMinutes', '', 'Mode concentration', 0),
    @('interface', 'settingslinks', '/api/settings/links', '', 'total', '', 'Pages de réglages Windows connues', 0),
    @('interface', 'alerts', '/api/alerts', '', 'alerts', 'gt0', 'Alertes actives', 0),
    @('accessibilite', 'contrast', '/api/wintheme', '', 'highContrast', '', 'Contraste élevé de Windows', 0),
    @('accessibilite', 'darkmode', '/api/wintheme', '', 'dark', '', 'Mode sombre de Windows', 0),
    @('accessibilite', 'accent', '/api/wintheme', '', 'accent', '', 'Couleur d''accent de Windows', 0),
    @('ia', 'ollama', '/api/models', '', 'online', '', 'Ollama (IA locale)', 0),
    @('ia', 'ollamamodels', '/api/models', '', 'models', '', 'Modèles installés', 0),
    @('ia', 'semantic', '/api/models/registry', '', 'semanticSearchReady', '', 'Recherche par le sens', 0),
    @('ia', 'lmstudio', '/api/lmstudio/models', '', 'online', '', 'LM Studio', 0),
    @('ia', 'aiadvice', '/api/advice', '', 'ramGb', '', 'Modèle conseillé pour ce PC', 0),
    @('ia', 'aipull', '/api/ai/pull', '', 'pull', '', 'Téléchargement de modèle', 0),
    @('onboarding', 'firstrun', '/api/onboarding', '', 'done', 'false', 'Première utilisation', 0),
    @('onboarding', 'suggestions', '/api/suggestions', '', 'items', '', 'Questions suggérées', 0),
    @('onboarding', 'morning', '/api/morning', '', 'items', '', 'Résumé à l''ouverture', 0),
    @('onboarding', 'nextaction', '/api/next-action', '', 'others', '', 'À faire maintenant', 0),
    @('onboarding', 'weeklysum', '/api/weekly-summary', '', 'facts', '', 'Votre semaine en quelques mots', 0),
    @('batterie', 'batterycheck', '/api/checks', 'checks:id=battery', 'value', '', 'Batterie', 0),
    @('batterie', 'batteryhealth', '/api/battery', '', 'present', '', 'Santé de la batterie', 1),
    @('batterie', 'powerplan', '/api/power', '', '', '', 'Plan d''alimentation', 0),
    @('batterie', 'powerfit', '/api/powerfit', '', '', '', 'PC assez puissant pour vos usages', 0),
    @('batterie', 'temperature', '/api/temperature', '', 'zones', '', 'Température', 0),
    @('peripheriques', 'driverscheck', '/api/checks', 'checks:id=drivers', 'value', '', 'Pilotes et périphériques', 0),
    @('peripheriques', 'driverserr', '/api/drivers', '', 'items', 'gt0', 'Périphériques en erreur', 1),
    @('peripheriques', 'driversold', '/api/drivers/old', '', 'items', 'gt0', 'Pilotes très anciens', 1),
    @('peripheriques', 'devices', '/api/devices', '', 'absent', '', 'Imprimantes et appareils', 0),
    @('peripheriques', 'gpu', '/api/checks', 'checks:id=gpu', 'value', '', 'Carte graphique', 0),
    @('peripheriques', 'bios', '/api/checks', 'checks:id=bios', 'value', '', 'BIOS / UEFI', 0),
    @('mises_a_jour', 'wuhistory', '/api/windows/updates', '', 'items', '', 'Mises à jour Windows récentes', 1),
    @('mises_a_jour', 'winsupport', '/api/windows', 'support', '', '', 'Fin du support de Windows', 0),
    @('mises_a_jour', 'win11', '/api/windows', 'win11', 'verdict', '', 'PC prêt pour Windows 11', 0),
    @('mises_a_jour', 'appupdate', '/api/appupdate', '', 'lastError', '', 'Mise à jour de STONY AI', 0),
    @('mises_a_jour', 'updcheck', '/api/updcheck', '', 'enabled', '', 'Recherche des mises à jour au démarrage', 0),
    @('stockage', 'disk', '/api/checks', 'checks:id=disk', 'value', '', 'Disque système', 0),
    @('stockage', 'diskhealth', '/api/checks', 'checks:id=diskhealth', 'value', '', 'État des disques', 0),
    @('stockage', 'diskpredict', '/api/disk/predict', '', '', '', 'Alerte disque prédictive', 0),
    @('stockage', 'diskforecast', '/api/disk/forecast', '', '', '', 'Prévision du disque plein', 0),
    @('rapports', 'reports', '/api/reports/list', '', 'items', '', 'Rapports enregistrés', 0),
    @('rapports', 'compare', '/api/compare', '', 'rows', '', 'Ce mois comparé au mois dernier', 0),
    @('rapports', 'weekly', '/api/health/weekly', '', 'trend', '', 'Bilan de la semaine', 0),
    @('rapports', 'impact', '/api/impact', '', 'tiles', '', 'Ce que STONY AI a fait pour vous', 0),
    @('rapports', 'usual', '/api/health/usual', '', 'ready', '', 'Comparaison avec l''habitude', 0),
    @('rapports', 'anomalies', '/api/anomalies', '', 'anomalies', 'gt0', 'Mesures inhabituelles', 0),
    @('memoire', 'memory', '/api/memory', '', 'items', '', 'Souvenirs de l''assistant', 0),
    @('memoire', 'knowledge', '/api/knowledge', '', 'items', '', 'Notes de connaissance', 0),
    @('memoire', 'conversations', '/api/conversations', '', 'remember', '', 'Mémoire des conversations', 0),
    @('memoire', 'readings', '/api/readings', '', 'items', '', 'Lectures de l''assistant', 0),
    @('memoire', 'kb', '/api/kb/stats', '', 'count', '', 'Fiches d''aide hors ligne', 0),
    @('projets', 'projects', '/api/projects', '', 'items', '', 'Projets planifiés', 0),
    @('projets', 'routines', '/api/routines', '', 'items', '', 'Routines', 0),
    @('projets', 'reminders', '/api/reminders', '', 'due', 'gt0', 'Rappels à afficher', 0),
    @('projets', 'pcjobs', '/api/computer/jobs', '', 'items', '', 'Tâches de l''Agent PC', 0),
    @('projets', 'skills', '/api/skills', '', 'items', '', 'Compétences apprises', 0),
    @('donnees', 'datahealth', '/api/data/health', '', 'broken', 'gt0', 'Fichiers de réglages abîmés', 0),
    @('donnees', 'errors', '/api/errors/recent', '', 'last24h', 'gt0', 'Erreurs d''arrière-plan (24 h)', 0),
    @('donnees', 'auditchain', '/api/audit/verify', '', 'checked', '', 'Journal des actions protégé', 0),
    @('donnees', 'selftest', '/api/selftest', '', 'crit', 'gt0', 'Auto-test de STONY AI', 1),
    @('donnees', 'panic', '/api/health', '', 'panic', 'true', 'Arrêt d''urgence', 0),
    @('confidentialite', 'privinv', '/api/privacy/inventory', '', 'totalBytes', '', 'Données gardées sur ce PC', 0),
    @('confidentialite', 'telemetry', '/api/telemetry', '', 'consent', '', 'Statistiques anonymes', 0),
    @('confidentialite', 'access', '/api/access', '', 'grants', '', 'Dossiers autorisés', 0),
    @('confidentialite', 'account', '/api/account', '', 'signedIn', '', 'Compte STONY AI', 0),
    @('windows', 'activation', '/api/activation', '', '', '', 'Activation de Windows', 0),
    @('windows', 'usage', '/api/usage', '', '', '', 'Temps d''utilisation', 1),
    @('windows', 'bootimpact', '/api/startup/impact', '', 'lastBootSec', '', 'Durée du dernier démarrage', 1),
    @('windows', 'processes', '/api/processes', '', 'items', '', 'Applications ouvertes', 0),
    @('windows', 'uptime', '/api/checks', 'checks:id=uptime', 'value', '', 'Dernier démarrage', 0),
    @('windows', 'oldpc', '/api/oldpc', '', 'score', 'lt:60', 'Forme du PC pour son âge', 1)
)

# Opérations : clé, libellé, niveau de risque, consentement, fréquence conseillée, dépendance (opération de la même cible).
$BgOps = [ordered]@{
    verifier = @{ fr = 'Vérifier'; risk = 'lecture'; consent = $false; freq = 'quotidien'; dep = '' }
    mesurer = @{ fr = 'Mesurer'; risk = 'lecture'; consent = $false; freq = 'quotidien'; dep = '' }
    comparer = @{ fr = 'Comparer à la dernière mesure'; risk = 'lecture'; consent = $false; freq = 'hebdomadaire'; dep = 'mesurer' }
    expliquer = @{ fr = 'Expliquer'; risk = 'lecture'; consent = $false; freq = 'manuel'; dep = '' }
    alerter = @{ fr = 'Prévenir en cas de problème'; risk = 'reversible'; consent = $false; freq = 'quotidien'; dep = 'verifier' }
    documenter = @{ fr = 'Noter dans le journal'; risk = 'reversible'; consent = $false; freq = 'hebdomadaire'; dep = 'verifier' }
    planifier = @{ fr = 'Programmer la vérification quotidienne'; risk = 'reversible'; consent = $false; freq = 'manuel'; dep = '' }
    restaurer = @{ fr = 'Préparer un retour en arrière'; risk = 'sensible'; consent = $true; freq = 'manuel'; dep = 'verifier' }
    securiser = @{ fr = 'Préparer la sécurisation'; risk = 'sensible'; consent = $true; freq = 'manuel'; dep = 'verifier' }
    optimiser = @{ fr = 'Préparer l''optimisation'; risk = 'sensible'; consent = $true; freq = 'manuel'; dep = 'verifier' }
}

# Construit les 1 200 tâches, toujours dans le même ordre (génération reproductible).
function BgCatalogBuild {
    $list = New-Object System.Collections.Generic.List[object]
    $n = 0
    $ti = 0
    foreach ($t in $BgTargets) {
        $ti++
        $dom = [string]$t[0]; $key = [string]$t[1]; $heavy = ([int]$t[7] -eq 1)
        $tid = 't{0:D3}' -f $ti
        foreach ($op in $BgOps.Keys) {
            $n++
            $o = $BgOps[$op]
            $id = 'bg-{0:D4}' -f $n
            $depId = ''
            if ($o.dep) { $depId = 'bg-{0:D4}' -f ($n - [array]::IndexOf(@($BgOps.Keys), $op) + [array]::IndexOf(@($BgOps.Keys), $o.dep)) }
            $res = @('src:' + [string]$t[2])
            if ($op -eq 'documenter') { $res += 'journal' }
            if ($op -eq 'planifier') { $res += 'schedules' }
            $kind = switch ($op) { 'alerter' { 'alerte' } 'documenter' { 'journal' } 'planifier' { 'planification' } { $_ -in 'restaurer', 'securiser', 'optimiser' } { 'preparation' } default { 'lecture' } }
            $list.Add([ordered]@{
                id = $id
                domain = $dom
                domainLabel = [string]$BgDomains[$dom].fr
                target = $key
                targetId = $tid
                targetLabel = [string]$t[6]
                operation = $op
                operationLabel = [string]$o.fr
                title = ([string]$o.fr + ' : ' + [string]$t[6])
                description = (BgDescribe $op ([string]$t[6]) ([string]$t[2]))
                riskLevel = [string]$o.risk
                requiresConsent = [bool]$o.consent
                frequency = [string]$o.freq
                estimatedCpuPercent = $(if ($heavy) { 8 } else { 3 })
                estimatedMemoryMb = $(if ($heavy) { 48 } else { 16 })
                estimatedDurationSeconds = $(if ($heavy) { 30 } else { 10 })
                dependencies = @($(if ($depId) { $depId }))
                resources = @($res)
                enabledByDefault = $false
                status = 'disponible'
                adapter = [ordered]@{ kind = $kind; route = [string]$t[2]; item = [string]$t[3]; field = [string]$t[4]; rule = [string]$t[5]; page = [string]$BgDomains[$dom].page }
            })
        }
    }
    , $list.ToArray()
}

function BgDescribe([string]$op, [string]$label, [string]$route) {
    switch ($op) {
        'verifier' { "Lit l'état de « $label » sur ce PC et dit s'il est bon, à surveiller ou à corriger. Rien n'est modifié." }
        'mesurer' { "Relève la valeur actuelle de « $label » et la garde dans l'historique des tâches pour la comparer plus tard." }
        'comparer' { "Compare « $label » à la dernière mesure : stable, en hausse, en baisse ou changé." }
        'expliquer' { "Explique en mots simples l'état de « $label » et où agir dans STONY AI." }
        'alerter' { "Si « $label » pose problème, envoie une notification (en respectant « Ne pas déranger » et le regroupement des notifications)." }
        'documenter' { "Ajoute l'état de « $label » au journal des tâches de fond, gardé sur ce PC et effaçable dans Confidentialité." }
        'planifier' { "Programme la vérification de « $label » une fois par jour. Annulable à tout moment." }
        'restaurer' { "Prépare, avec votre accord, la marche à suivre pour revenir en arrière sur « $label ». STONY AI ne modifie rien ici : vous lancez l'action vous-même." }
        'securiser' { "Prépare, avec votre accord, les étapes pour sécuriser « $label ». STONY AI ne modifie rien ici : vous lancez l'action vous-même." }
        'optimiser' { "Prépare, avec votre accord, les étapes pour améliorer « $label ». STONY AI ne modifie rien ici : vous lancez l'action vous-même." }
    }
}

# Contrôle d'intégrité : nombre, identifiants et signatures uniques, sources uniques par cible.
function BgIntegrity($cat) {
    $ids = @{}; $sig = @{}; $src = @{}
    foreach ($t in $cat) { $ids[[string]$t.id] = 1; $sig[([string]$t.domain + '|' + [string]$t.target + '|' + [string]$t.operation)] = 1; $src[([string]$t.adapter.route + '|' + [string]$t.adapter.item + '|' + [string]$t.adapter.field)] = 1 }
    @{ total = @($cat).Count; uniqueIds = $ids.Count; uniqueSignatures = $sig.Count; uniqueSources = $src.Count; targets = $BgTargets.Count; domains = $BgDomains.Count; operations = $BgOps.Count
       hasDuplicates = ($ids.Count -ne @($cat).Count -or $sig.Count -ne @($cat).Count); sourcesPerTarget = ($src.Count -eq $BgTargets.Count) }
}

# Lit un champ « a.b » dans un objet JSON (PSCustomObject ou hashtable).
function BgField($node, [string]$path) {
    if ($null -eq $node -or -not $path) { return $null }
    $cur = $node
    foreach ($p in $path.Split('.')) {
        if ($null -eq $cur) { return $null }
        if ($cur -is [System.Collections.IDictionary]) { $cur = $cur[$p] } else { $pp = $cur.PSObject.Properties[$p]; $cur = $(if ($pp) { $pp.Value } else { $null }) }
    }
    $cur
}

function BgNormStatus([string]$s) {
    switch -regex ($s.ToLowerInvariant()) {
        '^(ok|good|bon|green|pass|ready)$' { return 'ok' }
        '^(warn|warning|attention|maybe|watch|info-warn)$' { return 'warn' }
        '^(crit|critical|bad|error|fail|danger|problem)$' { return 'crit' }
        '^(unavailable|unknown|unsupported|unreadable|na|n/a)$' { return 'unavailable' }
        default { return '' }
    }
}

# Extrait l'état, la valeur et le texte d'une réponse de route selon la définition de la cible.
function BgExtract($json, $adapter) {
    $node = $json
    $item = [string]$adapter.item
    if ($item) {
        if ($item.Contains(':')) {
            $arr = [string]$item.Split(':')[0]; $kv = $item.Substring($arr.Length + 1); $k = $kv.Split('=')[0]; $v = $kv.Substring($k.Length + 1)
            $node = $null
            foreach ($e in @(BgField $json $arr)) { if ($null -ne $e -and [string](BgField $e $k) -eq $v) { $node = $e; break } }
            if ($null -eq $node) { return @{ status = 'unavailable'; value = $null; text = 'Cet élément n''est pas lu sur ce PC.' } }
        } else { $node = BgField $json $item; if ($null -eq $node) { return @{ status = 'unavailable'; value = $null; text = 'Cet élément n''est pas lu sur ce PC.' } } }
    }
    $st = BgNormStatus ([string](BgField $node 'status'))
    if (-not $st) { $st = BgNormStatus ([string](BgField $node 'level')) }
    $okv = BgField $node 'ok'
    if (-not $st) { if ($okv -is [bool]) { $st = $(if ($okv) { 'ok' } else { 'unavailable' }) } else { $st = 'info' } }
    $val = $null; $f = [string]$adapter.field
    if ($f) {
        $raw = BgField $node $f
        if ($null -eq $raw -and $node -ne $json) { $raw = BgField $json $f }
        if ($raw -is [System.Collections.IEnumerable] -and -not ($raw -is [string])) { $val = @($raw).Count } else { $val = $raw }
    }
    $rule = [string]$adapter.rule
    if ($st -in 'ok', 'info' -and $rule -and $null -ne $val) {
        $num = $null; try { $num = [double]$val } catch { Write-Verbose ('BackgroundTaskCatalog 1 : ' + $_.Exception.Message) }
        if ($rule -eq 'gt0' -and $null -ne $num -and $num -gt 0) { $st = 'warn' }
        elseif ($rule -eq 'false' -and $val -is [bool] -and -not $val) { $st = 'warn' }
        elseif ($rule -eq 'true' -and $val -is [bool] -and $val) { $st = 'warn' }
        elseif ($rule -like 'lt:*' -and $null -ne $num -and $num -lt [double]$rule.Substring(3)) { $st = 'warn' }
    }
    $txt = ''
    foreach ($src in @($node, $json)) { foreach ($k in 'detail', 'text', 'note', 'summary', 'verdict', 'suggestion') { $x = [string](BgField $src $k); if ($x.Trim()) { $txt = $x.Trim(); break } }; if ($txt) { break } }
    if ($txt.Length -gt 300) { $txt = $txt.Substring(0, 297) + '…' }
    @{ status = $st; value = $(if ($val -is [bool] -or $val -is [int] -or $val -is [long] -or $val -is [double] -or $val -is [decimal]) { $val } elseif ($null -ne $val) { [string]$val } else { $null }); text = $txt }
}

# État de l'ordonnanceur (gardé dans $S, partagé entre les fils de traitement).
function BgStateNew {
    [hashtable]::Synchronized(@{
        paused = $false; maxConcurrent = 2; cpuBudgetPercent = 20; memoryBudgetMb = 128; historyMax = 200
        queue = New-Object System.Collections.ArrayList
        running = @{}
        history = New-Object System.Collections.ArrayList
        schedules = @{}
        approvals = @{}
        lastTick = $null; lastTickReason = ''; interrupted = 0
    })
}

# Bornes dures : 1 à 2 tâches simultanées, 5 à 20 % de processeur, 32 à 128 Mo, 50 à 500 résultats gardés.
function BgClampLimits($st, $in) {
    if ($null -ne $in.maxConcurrent) { $st.maxConcurrent = [math]::Max(1, [math]::Min(2, [int]$in.maxConcurrent)) }
    if ($null -ne $in.cpuBudgetPercent) { $st.cpuBudgetPercent = [math]::Max(5, [math]::Min(20, [int]$in.cpuBudgetPercent)) }
    if ($null -ne $in.memoryBudgetMb) { $st.memoryBudgetMb = [math]::Max(32, [math]::Min(128, [int]$in.memoryBudgetMb)) }
    if ($null -ne $in.historyMax) { $st.historyMax = [math]::Max(50, [math]::Min(500, [int]$in.historyMax)) }
}

function BgStateToJson($st) {
    $sch = @{}; foreach ($k in @($st.schedules.Keys)) { $sch[$k] = $st.schedules[$k] }
    $q = @(@($st.queue.ToArray()) | Where-Object { -not $_.sensitive })   # une tâche sensible n'est jamais reprise après un redémarrage
    @{ version = $BgCatalogVersion; paused = [bool]$st.paused; maxConcurrent = $st.maxConcurrent; cpuBudgetPercent = $st.cpuBudgetPercent; memoryBudgetMb = $st.memoryBudgetMb; historyMax = $st.historyMax
       queue = @($q); running = @($st.running.Keys); schedules = $sch; history = @($st.history.ToArray()); savedAt = (Get-Date).ToString('o') } | ConvertTo-Json -Depth 8
}

# Recharge l'état après un redémarrage. Les consentements ne sont jamais rechargés ; une tâche coupée en cours est notée « interrompue ».
function BgStateLoad($st, [string]$text, $index) {
    if (-not $text) { return }
    $j = $null; try { $j = $text | ConvertFrom-Json } catch { return }
    if ($null -eq $j) { return }
    $st.paused = [bool]$j.paused
    BgClampLimits $st $j
    foreach ($h in @($j.history)) { if ($h -and $st.history.Count -lt $st.historyMax) { [void]$st.history.Add((BgPlain $h)) } }
    foreach ($id in @($j.running)) {
        if (-not $id) { continue }
        $t = $index[[string]$id]
        $st.history.Insert(0, @{ id = [string]$id; title = $(if ($t) { $t.title } else { [string]$id }); at = (Get-Date).ToString('o'); outcome = 'interrompue'; status = 'unavailable'; text = 'STONY AI s''est arrêté pendant cette tâche. Elle n''est pas relancée toute seule.'; durationMs = 0 })
        $st.interrupted++
    }
    foreach ($q in @($j.queue)) { if ($q -and $index.ContainsKey([string]$q.id) -and -not $index[[string]$q.id].requiresConsent) { [void]$st.queue.Add(@{ id = [string]$q.id; at = [string]$q.at; by = [string]$q.by; sensitive = $false }) } }
    if ($j.schedules) { foreach ($pp in $j.schedules.PSObject.Properties) { if ($index.ContainsKey($pp.Name)) { $st.schedules[$pp.Name] = @{ every = [string]$pp.Value.every; next = [string]$pp.Value.next } } } }
}

function BgPlain($o) {
    $h = @{}
    if ($o -is [System.Collections.IDictionary]) { foreach ($k in $o.Keys) { $h[$k] = $o[$k] } } else { foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = $p.Value } }
    $h
}

# Mise en file : identifiant connu, pas de doublon, dépendance ajoutée avant (si elle n'a pas réussi dans les 24 h).
function BgEnqueue($st, $index, [string]$id, [string]$by) {
    if (-not $index.ContainsKey($id)) { return @{ ok = $false; code = 404; error = 'Tâche inconnue.' } }
    $t = $index[$id]
    if ($t.requiresConsent -and -not $st.approvals.ContainsKey($id)) { return @{ ok = $false; code = 403; error = 'Cette tâche demande votre accord avant d''être mise en file.'; needsConsent = $true } }
    if ($st.running.ContainsKey($id) -or @($st.queue.ToArray() | Where-Object { $_.id -eq $id }).Count) { return @{ ok = $true; added = 0; duplicate = $true } }
    if ($st.queue.Count -ge 100) { return @{ ok = $false; code = 429; error = 'La file est pleine (100 tâches). Attendez qu''elle se vide.' } }
    $added = 0
    foreach ($d in @($t.dependencies)) {
        if ($d -and -not (BgDepDone $st $d) -and -not @($st.queue.ToArray() | Where-Object { $_.id -eq $d }).Count -and -not $st.running.ContainsKey($d)) { [void]$st.queue.Add(@{ id = $d; at = (Get-Date).ToString('o'); by = 'dépendance'; sensitive = $false }); $added++ }
    }
    [void]$st.queue.Add(@{ id = $id; at = (Get-Date).ToString('o'); by = $by; sensitive = [bool]$t.requiresConsent }); $added++
    @{ ok = $true; added = $added; duplicate = $false }
}

# Une dépendance est remplie si la tâche a réussi (lecture réelle) dans les dernières 24 h.
function BgDepDone($st, [string]$id) {
    $lim = (Get-Date).AddHours(-24)
    foreach ($h in @($st.history.ToArray())) { if ([string]$h.id -eq $id -and [string]$h.outcome -in 'lu', 'limité', 'simulé' -and $h.at) { try { if ([datetime]$h.at -ge $lim) { return $true } } catch { Write-Verbose ('BackgroundTaskCatalog 1 : ' + $_.Exception.Message) } } }
    $false
}

# Choisit la prochaine tâche : priorité à la file (ordre d'arrivée), dépendances remplies, consentement présent, ressource libre.
function BgPickNext($st, $index) {
    if ($st.paused) { return $null }
    if ($st.running.Count -ge $st.maxConcurrent) { return $null }
    $locks = @{}; foreach ($r in @($st.running.Values)) { foreach ($l in @($r.resources)) { $locks[[string]$l] = 1 } }
    foreach ($q in @($st.queue.ToArray())) {
        $t = $index[[string]$q.id]; if (-not $t) { $st.queue.Remove($q); continue }
        if ($t.requiresConsent -and -not $st.approvals.ContainsKey([string]$t.id)) { continue }
        $blocked = $false; foreach ($d in @($t.dependencies)) { if ($d -and -not (BgDepDone $st $d)) { $blocked = $true } }
        if ($blocked) { continue }
        $busy = $false; foreach ($l in @($t.resources)) { if ($locks.ContainsKey([string]$l)) { $busy = $true } }
        if ($busy) { continue }
        return $q
    }
    $null
}

# Échéances : une tâche programmée dont l'heure est passée rejoint la file (une seule fois).
function BgDueSchedules($st, $index, [datetime]$now) {
    $n = 0
    foreach ($id in @($st.schedules.Keys)) {
        $s = $st.schedules[$id]; $nx = $null; try { $nx = [datetime]$s.next } catch { Write-Verbose ('BackgroundTaskCatalog 1 : ' + $_.Exception.Message) }
        if ($null -eq $nx -or $nx -le $now) {
            $r = BgEnqueue $st $index $id 'programmée'; if ($r.ok -and -not $r.duplicate) { $n++ }
            $step = $(if ($s.every -eq 'hebdomadaire') { 7 } else { 1 })
            $s.next = $now.AddDays($step).ToString('o')
        }
    }
    $n
}

function BgRecord($st, $entry) {
    $st.history.Insert(0, $entry)
    while ($st.history.Count -gt $st.historyMax) { $st.history.RemoveAt($st.history.Count - 1) }
}

# Une tâche dont la dépendance n'a pas pu lire l'information (illisible, échec, annulée) est retirée de la file et notée « annulée »,
# au lieu d'attendre indéfiniment.
function BgPruneBlocked($st, $index) {
    $n = 0
    foreach ($q in @($st.queue.ToArray())) {
        $t = $index[[string]$q.id]; if (-not $t) { continue }
        foreach ($d in @($t.dependencies)) {
            if (-not $d -or (BgDepDone $st $d)) { continue }
            if ($st.running.ContainsKey([string]$d) -or @($st.queue.ToArray() | Where-Object { $_.id -eq $d }).Count) { continue }
            $last = $null; foreach ($h in @($st.history.ToArray())) { if ([string]$h.id -eq [string]$d) { $last = $h; break } }
            if ($last -and [string]$last.outcome -in 'indisponible', 'échec', 'annulée') {
                $st.queue.Remove($q); [void]$st.approvals.Remove([string]$t.id)
                $dt = $index[[string]$d]
                BgRecord $st @{ id = [string]$t.id; title = [string]$t.title; target = [string]$t.targetLabel; operation = [string]$t.operation; at = (Get-Date).ToString('o'); by = [string]$q.by; outcome = 'annulée'; status = 'unavailable'; value = $null; durationMs = 0
                    text = "Annulée : la tâche dont elle dépend n'a pas pu lire l'information."; detail = $(if ($dt) { [string]$dt.title } else { [string]$d }) }
                $n++; break
            }
        }
    }
    $n
}
