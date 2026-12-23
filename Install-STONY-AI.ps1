param([switch]$NoLaunch, [switch]$EnableAutoStart, [switch]$DisableAutoStart, [switch]$Silencieux, [switch]$EntretienAuto, [string]$PlageEntretien = '', [switch]$Verrouiller, [string]$DossierRapports = '', [string]$NomEntreprise = '', [switch]$ReglesSeulement,
    [switch]$ImposerSecours, [switch]$InterdireIAenLigne, [switch]$InterdireTelechargements, [switch]$InterdireStatistiques, [switch]$InterdireReparationsAdmin, [switch]$InterdireFermetureAuto, [string]$Journal = '')
# 1.23.0 (entreprises) : installation pré-réglée, sans questions, pour l'informaticien.
#   -Silencieux      : aucune question (réponses par défaut : oui), STONY AI n'est pas ouvert à la fin.
#   -EntretienAuto   : l'entretien automatique est activé d'avance et l'écran de première utilisation n'est pas montré.
#   -PlageEntretien  : par exemple "12-14" ou "18-8" : l'entretien ne tourne que dans cette plage horaire.
#   -Verrouiller     : (1.24.0, administrateur) l'employé ne peut plus couper l'entretien ni changer la plage.
#   -DossierRapports : (1.24.0, administrateur) dossier partagé, par exemple "\\serveur\STONY" : le rapport du mois y est copié.
#   -NomEntreprise   : (1.24.0) nom affiché à l'employé à côté des réglages gérés.
#   -ReglesSeulement : (1.24.0, administrateur) pose les règles ci-dessus sans rien installer. À utiliser si l'employé a un compte normal :
#                      les règles d'abord (administrateur), puis l'installation dans la session de l'employé.
#   Ces trois réglages vont dans HKLM\SOFTWARE\Policies\STONY AI. On peut aussi les poser par stratégie de groupe : voir le dossier Entreprise.
# 1.28.0 (administrateur) : autres règles, chacune bloquée dans le programme et pas seulement dans la page :
#   -ImposerSecours, -InterdireIAenLigne, -InterdireTelechargements, -InterdireStatistiques, -InterdireReparationsAdmin, -InterdireFermetureAuto
#   -Journal         : écrit tout le déroulé dans ce fichier texte (utile avec Intune ou un script).
# Codes de fin : 0 = réussi ; 1 = échec ; 2 = PowerShell bridé par Windows ; 3 = règles demandées mais non posées (il faut être administrateur).
# Exemple : powershell -NoProfile -File Install-STONY-AI.ps1 -Silencieux -EntretienAuto -PlageEntretien "12-14"
$script:PolicyMissed = $false
function Stop-StonyLog { if ($Journal) { try { [void](Stop-Transcript) } catch { Write-Verbose ('Journal : ' + $_.Exception.Message) } } }
if ($Journal) { try { $jd = Split-Path $Journal -Parent; if ($jd -and -not (Test-Path -LiteralPath $jd)) { New-Item -ItemType Directory -Path $jd -Force | Out-Null }; [void](Start-Transcript -LiteralPath $Journal -Force) } catch { Write-Host ('Journal impossible à écrire : ' + $_.Exception.Message) -ForegroundColor Yellow; $Journal = '' } }
trap { Write-Host ('ECHEC : ' + $_.Exception.Message) -ForegroundColor Red; Stop-StonyLog; exit 1 }
if ($Silencieux) { $NoLaunch = $true; if (-not $DisableAutoStart) { $EnableAutoStart = $true } }
$plage = $null
if ($PlageEntretien) { if ($PlageEntretien -match '^\s*(\d{1,2})\s*-\s*(\d{1,2})\s*$' -and [int]$Matches[1] -le 23 -and [int]$Matches[2] -le 23 -and [int]$Matches[1] -ne [int]$Matches[2]) { $plage = @([int]$Matches[1], [int]$Matches[2]) } else { throw 'PlageEntretien : écrivez deux heures de 0 à 23, par exemple "12-14" ou "18-8".' } }
# 1.24.0 : règles verrouillées (stratégie locale). Il faut lancer l'installation en administrateur : STONY AI ne demande jamais ces droits lui-même.
function Set-StonyPolicy {
$ErrorActionPreference = 'Stop'   # une écriture refusée arrête tout : jamais de faux « posées »
$more = [ordered]@{ ReliefLocked = $ImposerSecours; BlockCloudAI = $InterdireIAenLigne; BlockDownloads = $InterdireTelechargements; BlockTelemetry = $InterdireStatistiques; BlockAdminRepairs = $InterdireReparationsAdmin; BlockAutoClose = $InterdireFermetureAuto }; $asked = @($more.Keys | Where-Object { $more[$_] })
if ($Verrouiller -or $DossierRapports -or $NomEntreprise -or $asked.Count) {
    $isAdmin = $false
    if ($env:OS -eq 'Windows_NT') { $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
    if (-not $isAdmin) {
        $script:PolicyMissed = $true
        Write-Host 'Règles d''entreprise NON posées : relancez l''installation dans un PowerShell ouvert « en tant qu''administrateur », ou utilisez la stratégie de groupe (dossier Entreprise).' -ForegroundColor Yellow
    } else {
        $pk = 'HKLM:\SOFTWARE\Policies\STONY AI'
        if (-not (Test-Path -LiteralPath $pk)) { New-Item -Path $pk -Force | Out-Null }
        if ($Verrouiller) { New-ItemProperty -LiteralPath $pk -Name 'MaintenanceLocked' -PropertyType DWord -Value 1 -Force | Out-Null }
        if ($Verrouiller -and $plage) { New-ItemProperty -LiteralPath $pk -Name 'MaintenanceHoursFrom' -PropertyType DWord -Value $plage[0] -Force | Out-Null; New-ItemProperty -LiteralPath $pk -Name 'MaintenanceHoursTo' -PropertyType DWord -Value $plage[1] -Force | Out-Null }
        if ($DossierRapports) { New-ItemProperty -LiteralPath $pk -Name 'ReportFolder' -PropertyType String -Value $DossierRapports.Trim() -Force | Out-Null; if (-not (Test-Path -LiteralPath $DossierRapports)) { Write-Host "Attention : le dossier $DossierRapports est injoignable d'ici pour l'instant." -ForegroundColor Yellow } }
        if ($NomEntreprise) { New-ItemProperty -LiteralPath $pk -Name 'OrganizationName' -PropertyType String -Value $NomEntreprise.Trim() -Force | Out-Null }
        foreach ($k in $asked) { New-ItemProperty -LiteralPath $pk -Name $k -PropertyType DWord -Value 1 -Force | Out-Null }
        Write-Host ('Règles d''entreprise posées pour tous les comptes de ce PC' + $(if ($Verrouiller) { ' : entretien verrouillé' } else { '' }) + $(if ($DossierRapports) { ', rapports copiés dans ' + $DossierRapports } else { '' }) + $(if ($asked.Count) { ', ' + ($asked -join ', ') } else { '' }) + '.') -ForegroundColor Green
    }
}
}
if ($ReglesSeulement) { Set-StonyPolicy; Stop-StonyLog; exit $(if ($script:PolicyMissed) { 3 } else { 0 }) }
$ErrorActionPreference = 'Stop'
if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host ''
    Write-Host 'Installation impossible : Windows a bride PowerShell (mode restreint).' -ForegroundColor Red
    # 1.23.0 : on explique sans demander de désactiver une protection de Windows (règle du projet).
    Write-Host 'Cause habituelle : Smart App Control ou une regle de l''entreprise. STONY AI ne peut pas fonctionner dans ce mode pour l''instant ; rien n''a ete modifie. Plus d''informations : README, section Smart App Control.' -ForegroundColor Yellow
    Stop-StonyLog; exit 2
}
if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA indisponible.' }
if ($EnableAutoStart -and $DisableAutoStart) { throw 'Choisissez EnableAutoStart ou DisableAutoStart, pas les deux.' }
$source = [IO.Path]::GetFullPath($(if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path })).TrimEnd('\')
$installRoot = Join-Path $env:LOCALAPPDATA 'Programs\STONY AI'
$installRoot = [IO.Path]::GetFullPath($installRoot).TrimEnd('\')
$expectedInstallRoot = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetFullPath($env:LOCALAPPDATA)) 'Programs\STONY AI')).TrimEnd('\')
if (-not [string]::Equals($installRoot, $expectedInstallRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Chemin local invalide.' }

# Ancienne instance qui ne répond plus (bloquée, ou lancée en arrière-plan par le démarrage automatique) :
# on cherche uniquement les processus PowerShell qui exécutent StonyAI.ps1 et on demande l'accord avant de les arrêter.
# Aucun autre programme n'est touché. Si aucun processus STONY AI n'existe, le fichier active.port est périmé.
function Stop-StonyInstances($portFile, $reason) {
    $procs = @()
    try { $procs = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object { $_.ProcessId -ne $PID -and [string]$_.CommandLine -match 'StonyAI\.ps1' }) }
    catch { throw "$reason Fermez STONY AI (icône près de l’horloge, ou Gestionnaire des tâches) puis relancez l’installation." }
    if (-not $procs.Count) { Remove-Item -LiteralPath $portFile -Force -ErrorAction SilentlyContinue; Write-Host 'Aucune instance STONY AI en cours : ancien fichier de lancement supprimé.'; return }
    Write-Host "$reason Instance(s) STONY AI trouvée(s) : PID $((@($procs | ForEach-Object { $_.ProcessId })) -join ', ')." -ForegroundColor Yellow
    $answer = $(if ($Silencieux) { 'o' } else { Read-Host 'Arrêter cette ancienne instance de STONY AI pour continuer la mise à jour ? (tapez O pour oui, N pour non ; Entrée = oui)' })
    if ($answer -match '^(n|non|no)$') { throw "Installation annulée : fermez STONY AI puis relancez l’installation." }
    foreach ($p in $procs) { try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop } catch { Write-Verbose ('Install-STONY-AI 1 : ' + $_.Exception.Message) } }
    for ($i = 0; $i -lt 20; $i++) { Start-Sleep -Milliseconds 250; if (-not @($procs | Where-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue }).Count) { break } }
    if (@($procs | Where-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue }).Count) { throw "L’ancienne instance de STONY AI ne s’est pas arrêtée. Fermez-la depuis le Gestionnaire des tâches puis relancez l’installation." }
    Remove-Item -LiteralPath $portFile -Force -ErrorAction SilentlyContinue
    Write-Host 'Ancienne instance de STONY AI arrêtée.' -ForegroundColor Green
}

function Stop-ExistingService {
    $portFile = Join-Path $env:APPDATA 'STONY AI\active.port'
    if (-not (Test-Path -LiteralPath $portFile)) { return }
    try { $port = [int](Get-Content -LiteralPath $portFile -Raw -ErrorAction Stop) } catch { throw "Le fichier active.port est illisible. Fermez STONY AI avant de relancer l’installation." }
    if ($port -lt 1 -or $port -gt 65535) { throw "Le port actif de STONY AI est invalide. Fermez STONY AI avant de relancer l’installation." }
    $url = "http://127.0.0.1:$port/"
    # Fichier laissé par un lancement précédent qui s'est arrêté brutalement : si rien n'écoute sur ce port,
    # aucune instance ne tourne. On supprime ce fichier périmé au lieu de bloquer l'installation.
    $listening = $false
    try { $tcp = [Net.Sockets.TcpClient]::new(); $listening = $tcp.ConnectAsync('127.0.0.1', $port).Wait(1500) -and $tcp.Connected; $tcp.Dispose() } catch { $listening = $false }
    if (-not $listening) { Remove-Item -LiteralPath $portFile -Force -ErrorAction SilentlyContinue; Write-Host 'Ancien fichier de lancement périmé supprimé (aucune instance active).'; return }
    try { $page = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop }
    catch { Stop-StonyInstances $portFile 'STONY AI semble encore actif, mais son interface locale ne répond pas.'; return }
    # 1.5.0 : le jeton est dans session.token (dossier du compte) ; les versions plus anciennes l'écrivaient encore dans la page.
    $tok = ''; try { $tok = ([IO.File]::ReadAllText((Join-Path $env:APPDATA 'STONY AI\session.token'))).Trim() } catch { Write-Verbose ('Install-STONY-AI 1 : ' + $_.Exception.Message) }
    if ($tok -notmatch '^[a-f0-9]{32}$') { $tok = [regex]::Match([string]$page.Content, 'const TOKEN="([a-f0-9]+)"').Groups[1].Value }
    if (-not $tok) { Stop-StonyInstances $portFile 'Le programme qui occupe ce port ne répond pas comme STONY AI.'; return }
    try {
        Invoke-WebRequest -Uri ($url + 'api/quit') -Method Get -Headers @{ 'X-Stony-Token' = $tok } -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop | Out-Null
    } catch { Stop-StonyInstances $portFile "STONY AI n’a pas accepté sa demande d’arrêt."; return }
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        try { Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 1 -ErrorAction Stop | Out-Null }
        catch { return }
        if (-not (Test-Path -LiteralPath $portFile)) { return }
    }
    Stop-StonyInstances $portFile "STONY AI ne s’est pas arrêté à temps."
}

Stop-ExistingService
# Correctif : d'anciennes copies de STONY AI pouvaient rester en arrière-plan sans répondre. Elles sont arrêtées ici
# (uniquement les processus qui exécutent StonyAI.ps1 ; aucun autre programme n'est touché).
try {
    $stale = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object { $_.ProcessId -ne $PID -and [string]$_.CommandLine -match 'StonyAI\.ps1' -and [string]$_.CommandLine -notmatch '-Portable' })
    if ($stale.Count) { foreach ($sp in $stale) { try { Stop-Process -Id $sp.ProcessId -Force -ErrorAction Stop } catch { Write-Verbose ('Install-STONY-AI 1 : ' + $_.Exception.Message) } }; Start-Sleep -Milliseconds 800; Write-Host "Anciennes copies de STONY AI arrêtées : $($stale.Count)." -ForegroundColor Green }
} catch { Write-Verbose ('Install-STONY-AI 2 : ' + $_.Exception.Message) }
New-Item -ItemType Directory -Path $installRoot -Force | Out-Null
$files = @('StonyAI.ps1','StonyRepair.ps1','Start-StonyAI.cmd','Lancer-STONY-AI-silencieux.vbs','Ouvrir-STONY-AI.vbs','README.md','AUDIT-STONY-AI-2.14.md','Install-STONY-AI.ps1','Uninstall-STONY-AI.ps1','assets','docs','ui','kb','Catalog','integrite.json')
foreach ($item in $files) {
    $from = Join-Path $source $item
    # Le paquet contient le logo officiel STONY AI (hexagone) : il est toujours installé, pour remplacer tout ancien logo.
    if (Test-Path -LiteralPath $from) { Copy-Item -LiteralPath $from -Destination $installRoot -Recurse -Force }
}
# Retire la « marque du web » (Zone.Identifier) héritée du zip téléchargé, sur la copie installée uniquement.
# Cela évite les avertissements SmartScreen aux lancements suivants. Cela ne contourne PAS Smart App Control,
# qui bloque tout script non signé tant qu'il est activé (voir README, section Smart App Control).
Get-ChildItem -LiteralPath $installRoot -Recurse -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

# Mise a jour livree sans interface : on reutilise l'interface 2.13 deja presente sur ce PC.
# Ordre : installation precedente (deja en place) puis dossiers Telechargements, Bureau et Documents.
function Test-StonyUi($dir) {
    $html = Join-Path $dir 'ui\index.html'
    if (-not (Test-Path -LiteralPath $html -PathType Leaf)) { return $false }
    try { $c = Get-Content -LiteralPath $html -Raw -Encoding UTF8 } catch { return $false }
    return ($c -match 'CARTE SYST' -and $c -match '__APP_VERSION__' -and $c -match 's-cloud-consent')
}
if (-not (Test-StonyUi $installRoot)) {
    $roots = @((Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads'), ([Environment]::GetFolderPath('Desktop')), ([Environment]::GetFolderPath('MyDocuments'))) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
    Write-Host "Recherche de l'interface STONY AI 2.13 deja presente sur ce PC (Telechargements, Bureau, Documents)..."
    $found = @()
    foreach ($r in $roots) {
        $found += @(Get-ChildItem -LiteralPath $r -Filter 'index.html' -Recurse -Depth 5 -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Directory.Name -eq 'ui' } | ForEach-Object { $_.Directory.Parent.FullName } | Where-Object { Test-StonyUi $_ })
    }
    $found = @($found | Select-Object -Unique | Sort-Object { (Get-Item -LiteralPath (Join-Path $_ 'ui\index.html')).LastWriteTime } -Descending)
    if (-not $found.Count) {
        throw "Interface introuvable. Copiez le dossier 'ui' de votre STONY AI 2.13 a cote de ce fichier Install-STONY-AI.ps1, puis relancez l'installation."
    }
    $uiSource = $found[0]
    Write-Host "Interface trouvee : $uiSource" -ForegroundColor Green
    $ok = $(if ($Silencieux) { 'o' } else { Read-Host "Utiliser cette interface ? (O/n, defaut O)" })
    if ($ok -match '^(n|non|no)$') { throw "Installation annulee. Copiez le dossier 'ui' voulu a cote de Install-STONY-AI.ps1 puis relancez." }
    Copy-Item -LiteralPath (Join-Path $uiSource 'ui') -Destination $installRoot -Recurse -Force
    if (-not (Test-Path -LiteralPath (Join-Path $installRoot 'assets\stony-logo.png')) -and (Test-Path -LiteralPath (Join-Path $uiSource 'assets'))) { Copy-Item -LiteralPath (Join-Path $uiSource 'assets') -Destination $installRoot -Recurse -Force }
    Get-ChildItem -LiteralPath $installRoot -Recurse -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
}
foreach ($required in @('StonyAI.ps1','StonyRepair.ps1','Ouvrir-STONY-AI.vbs','assets\stony-logo.ico','Start-StonyAI.cmd','README.md','AUDIT-STONY-AI-2.14.md','assets\stony-logo.png','ui\index.html','kb\windows-kb.json','kb\ai-eval.json','Catalog\BackgroundTaskCatalog.ps1')) {
    if (-not (Test-Path -LiteralPath (Join-Path $installRoot $required) -PathType Leaf)) { throw "Installation incomplete : $required manquant." }
}
$installedHtml = Get-Content -LiteralPath (Join-Path $installRoot 'ui\index.html') -Raw -Encoding UTF8
$installedBackend = Get-Content -LiteralPath (Join-Path $installRoot 'StonyAI.ps1') -Raw -Encoding UTF8
# Correctif : le contrôle cherchait « 3.1.0 » dans le serveur, texte absent depuis la 3.2.0 : l'installation échouait à tort. On compare maintenant la version réelle du paquet, et on dit quel repère manque.
$expectedVer = [regex]::Match((Get-Content -LiteralPath (Join-Path $source 'StonyAI.ps1') -Raw -Encoding UTF8), "\`$AppVersion = '([^']+)'").Groups[1].Value
$installedVer = [regex]::Match($installedBackend, "\`$AppVersion = '([^']+)'").Groups[1].Value
if (-not $expectedVer -or $installedVer -ne $expectedVer) { throw "Le service installé est en version '$installedVer' au lieu de '$expectedVer'. Fermez STONY AI puis relancez l'installation." }
$markers = @(
    @('html', 'CARTE SYSTÈME'),
    @('html', 'projectToMission\(\)'),
    @('html', 'researchUnsupported\(text\)'),
    @('html', 'Tâches Agent PC enregistrées'),
    @('html', 's-cloud-consent'),
    @('html', '__APP_VERSION__'),
    @('serveur', '/api/activity'),
    @('html', 'p-guide'),
    @('serveur', '/api/focus'),
    @('html', 'upgrade-card'),
    @('serveur', '/api/activation'),
    @('html', 'usage-card'),
    @('serveur', '/api/netaudit'),
    @('html', 'outage-card'),
    @('serveur', '/api/lighten/unused'),
    @('html', 'lighten-card'),
    @('serveur', 'defender_update'),
    @('serveur', 'wu_reset'),
    @('html', 'function afRepair'),
    @('serveur', '/api/autofix'),
    @('html', 'autofix-card'),
    @('serveur', '/api/backup/restore'),
    @('html', 'bk-tools'),
    @('serveur', '/api/errorcode'),
    @('html', 'windows-card'),
    @('serveur', '/api/compare'),
    @('html', 'compare-card'),
    @('serveur', '/api/portable/create'),
    @('html', 'portable-card'),
    @('html', 'const EN_BE='),
    @('serveur', '/api/powerfit'),
    @('html', 'wifi-card'),
    @('serveur', '/api/data/health'),
    @('html', 'a11y-card'),
    @('serveur', '/api/security/score'),
    @('html', 'secscore-card'),
    @('serveur', '/api/slow'),
    @('html', 'space-card'),
    @('serveur', '/api/report/html'),
    @('html', 'settings-io-card'),
    @('serveur', '/api/routines'),
    @('html', 'routine-card'),
    @('serveur', '/api/repairs'),
    @('html', 'repair-card'),
    @('serveur', '/api/files/find'),
    @('html', 'find-card'),
    @('serveur', '/api/backup/tick'),
    @('html', 'backup-card'),
    @('serveur', '/api/selftest'),
    @('html', 'selftest-card'),
    @('serveur', '/api/maintenance/tick'),
    @('html', 'maint-card'),
    @('serveur', '/api/computer/resume'),
    @('serveur', 'xai-provider-key\.bin'),
    @('serveur', '/api/knowledge/search'),
    @('html', 'knowledge-card')
)
$missing = @($markers | Where-Object { $t = $(if ($_[0] -eq 'html') { $installedHtml } else { $installedBackend }); $t -notmatch $_[1] } | ForEach-Object { $_[0] + ' : ' + $_[1] })
if ($missing.Count) { throw ("Fichiers installés incomplets (version $installedVer). Repère(s) absent(s) : " + ($missing -join ' ; ')) }

$menuDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\STONY AI'
New-Item -ItemType Directory -Path $menuDir -Force | Out-Null
$shell = New-Object -ComObject WScript.Shell
$shortcutPath = Join-Path $menuDir 'STONY AI.lnk'
$shortcut = $shell.CreateShortcut($shortcutPath)
# Raccourcis « comme une application » : un clic ouvre l'interface STONY AI dans sa propre fenêtre, sans console PowerShell.
# 1.25.0 : Microsoft retire peu à peu VBScript de Windows. S'il est absent, PowerShell ouvre STONY AI directement (fenêtre cachée).
$hasVbs = Test-Path -LiteralPath (Join-Path $env:SystemRoot 'System32\vbscript.dll')
function Get-StonyLauncher([switch]$Quiet) {
    if ($hasVbs) { return @{ exe = (Join-Path $env:SystemRoot 'System32\wscript.exe'); arg = '"' + (Join-Path $installRoot $(if ($Quiet) { 'Lancer-STONY-AI-silencieux.vbs' } else { 'Ouvrir-STONY-AI.vbs' })) + '"' } }
    @{ exe = (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'); arg = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $installRoot 'StonyAI.ps1') + '" ' + $(if ($Quiet) { '-NoBrowser' } else { '-Gui' }) }
}
function New-StonyShortcut($path) {
    $sc = $shell.CreateShortcut($path)
    $ln = Get-StonyLauncher
    $sc.TargetPath = $ln.exe
    $sc.Arguments = $ln.arg
    $sc.WorkingDirectory = $installRoot
    $sc.IconLocation = (Join-Path $installRoot 'assets\stony-logo.ico') + ',0'
    $sc.Description = 'STONY AI : santé et assistance du PC'
    $sc.Save()
}
New-StonyShortcut $shortcutPath
$desktopDir = [Environment]::GetFolderPath('Desktop')
if ($desktopDir -and (Test-Path -LiteralPath $desktopDir)) { New-StonyShortcut (Join-Path $desktopDir 'STONY AI.lnk'); Write-Host 'Icône STONY AI créée sur le Bureau et dans le menu Démarrer.' }

$startupDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup'
$startupShortcutPath = Join-Path $startupDir 'STONY AI.lnk'
if ($EnableAutoStart -or $DisableAutoStart -or -not (Test-Path -LiteralPath $startupShortcutPath)) {
    if (-not $EnableAutoStart -and -not $DisableAutoStart -and -not $NoLaunch) {
        $autoAnswer = Read-Host "Lancer STONY AI automatiquement à chaque ouverture de session ? (tapez O pour oui, N pour non ; Entrée = oui)"
        if ($autoAnswer -notmatch '^(n|non|no)$') { $EnableAutoStart = $true }
    }
    if ($EnableAutoStart) {
        New-Item -ItemType Directory -Path $startupDir -Force | Out-Null
        $startup = $shell.CreateShortcut($startupShortcutPath)
        $ln = Get-StonyLauncher -Quiet
        $startup.TargetPath = $ln.exe
        $startup.Arguments = $ln.arg
        $startup.WorkingDirectory = $installRoot
        $startup.Save()
        Write-Host 'Démarrage automatique activé.'
    } elseif ($DisableAutoStart -and (Test-Path -LiteralPath $startupShortcutPath)) {
        Remove-Item -LiteralPath $startupShortcutPath -Force
        Write-Host 'Démarrage automatique désactivé.'
    } else {
        Write-Host "Démarrage automatique désactivé. Pour l’activer plus tard : Install-STONY-AI.ps1 -EnableAutoStart."
    }
} else {
    Write-Host 'Le démarrage automatique existant est conservé.'
}

$instVer = ''; try { $instVer = [regex]::Match([IO.File]::ReadAllText((Join-Path $installRoot 'StonyAI.ps1')), "AppVersion = '([^']+)'").Groups[1].Value } catch { Write-Verbose ('Install-STONY-AI 3 : ' + $_.Exception.Message) }
Write-Host "STONY AI $instVer installé dans : $installRoot"
# STONY AI apparaît dans Paramètres > Applications > Applications installées, avec sa désinstallation
# (clé de l'utilisateur seulement, aucun droit administrateur).
if ($env:OS -eq 'Windows_NT') {
    try {
        $uk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI'
        if (-not (Test-Path -LiteralPath $uk)) { New-Item -Path $uk -Force | Out-Null }
        $sizeKb = [int]((Get-ChildItem -LiteralPath $installRoot -Recurse -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1KB)
        $verTxt = [regex]::Match([IO.File]::ReadAllText((Join-Path $installRoot 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value
        $vals = [ordered]@{ DisplayName = 'STONY AI'; DisplayVersion = $verTxt; Publisher = 'Elie Stone'; DisplayIcon = (Join-Path $installRoot 'assets\stony-logo.ico'); InstallLocation = $installRoot
            UninstallString = ('"' + (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') + '" -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $installRoot 'Uninstall-STONY-AI.ps1') + '"')
            QuietUninstallString = ('"' + (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') + '" -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $installRoot 'Uninstall-STONY-AI.ps1') + '" -Silencieux') }
        foreach ($k in $vals.Keys) { New-ItemProperty -Path $uk -Name $k -Value $vals[$k] -PropertyType String -Force | Out-Null }
        foreach ($k in 'NoModify', 'NoRepair') { New-ItemProperty -Path $uk -Name $k -Value 1 -PropertyType DWord -Force | Out-Null }
        New-ItemProperty -Path $uk -Name 'EstimatedSize' -Value $sizeKb -PropertyType DWord -Force | Out-Null
    } catch { Write-Verbose ('Install-STONY-AI 4 : ' + $_.Exception.Message) }
}
# Correctif : vérification de l'installation et rafraîchissement des icônes de Windows.
$checks = @(
    @('Programme STONY AI', (Test-Path -LiteralPath (Join-Path $installRoot 'StonyAI.ps1'))),
    @('Interface', (Test-Path -LiteralPath (Join-Path $installRoot 'ui\index.html'))),
    @('Icône', (Test-Path -LiteralPath (Join-Path $installRoot 'assets\stony-logo.ico'))),
    @('Raccourci du menu Démarrer', (Test-Path -LiteralPath $shortcutPath)),
    @('Désinstallation dans Windows', ($env:OS -ne 'Windows_NT' -or (Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI')))
)
Set-StonyPolicy
# 1.23.0 : réglages d'entreprise déposés dans le dossier de données de STONY AI (ils sont gardés lors des mises à jour).
if ($EntretienAuto -or $plage) {
    $dd = Join-Path $env:APPDATA 'STONY AI'; if (-not (Test-Path -LiteralPath $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    $mf = Join-Path $dd 'maintenance.json'; $mj = [ordered]@{}
    if (Test-Path -LiteralPath $mf) { try { $o = Get-Content -LiteralPath $mf -Raw -Encoding UTF8 | ConvertFrom-Json; foreach ($pp in $o.PSObject.Properties) { $mj[$pp.Name] = $pp.Value } } catch { Write-Host "maintenance.json illisible : remplacé par les réglages d'entreprise." -ForegroundColor Yellow } }
    if ($EntretienAuto) { $mj['enabled'] = $true }
    if ($plage) { $mj['hoursFrom'] = $plage[0]; $mj['hoursTo'] = $plage[1] }
    [IO.File]::WriteAllText($mf, ($mj | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
    if ($EntretienAuto) {
        $nf = Join-Path $dd 'notif.json'; $nj = [ordered]@{}
        if (Test-Path -LiteralPath $nf) { try { $o = Get-Content -LiteralPath $nf -Raw -Encoding UTF8 | ConvertFrom-Json; foreach ($pp in $o.PSObject.Properties) { $nj[$pp.Name] = $pp.Value } } catch { Write-Host 'notif.json illisible : recréé.' -ForegroundColor Yellow } }
        $nj['onboarded'] = $true; [IO.File]::WriteAllText($nf, ($nj | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
    }
    Write-Host ('Réglages d''entreprise : entretien automatique ' + $(if ($EntretienAuto) { 'activé' } else { 'inchangé' }) + $(if ($plage) { ", plage $($plage[0]) h → $($plage[1]) h" } else { '' }) + '.') -ForegroundColor Green
}
$missing = @($checks | Where-Object { -not $_[1] } | ForEach-Object { $_[0] })
if ($missing.Count) { Write-Host ('À vérifier : ' + ($missing -join ', ') + '.') -ForegroundColor Yellow } else { Write-Host 'Vérification : tout est en place.' -ForegroundColor Green }
if ($env:OS -eq 'Windows_NT') { try { Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\ie4uinit.exe') -ArgumentList '-show' -WindowStyle Hidden -ErrorAction Stop } catch { Write-Verbose ('Install-STONY-AI 5 : ' + $_.Exception.Message) } }
if (-not $NoLaunch) {
    $launch = Read-Host 'Lancer STONY AI maintenant pour son premier bilan en lecture seule ? (tapez O pour oui, N pour non ; Entrée = oui)'
    if ($launch -notmatch '^(n|non|no)$') {
        $scriptPath = Join-Path $installRoot 'StonyAI.ps1'
        $ln = Get-StonyLauncher; Start-Process -FilePath $ln.exe -ArgumentList $ln.arg -WorkingDirectory $installRoot
    }
}
Stop-StonyLog
exit $(if ($script:PolicyMissed) { 3 } else { 0 })
