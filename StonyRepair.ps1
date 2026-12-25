# STONY AI — réparations avec droits administrateur (1.0.1).
#
# Ce fichier est lancé par STONY AI, avec l'accord de l'utilisateur (fenêtre UAC de Windows), quand il clique sur
# une réparation. Il remplace l'ancienne commande encodée (-EncodedCommand) : tout ce qui s'exécute est lisible ici
# et dans la liste fixe des réparations ($RepairCat) de StonyAI.ps1, à côté de ce fichier.
#
# Règles :
#   - seules les réparations de la liste fixe peuvent être lancées (aucune commande libre, aucune commande d'IA) ;
#   - la liste est relue depuis StonyAI.ps1 et refusée si elle contient autre chose que du texte et des valeurs simples ;
#   - le résultat est écrit uniquement dans un fichier repair-<nom>-<code>.json du dossier de données « STONY AI ».
#   - 1.11.0 : peut aussi être lancé par la tâche Windows « STONY AI Reparations » (choix de l'utilisateur dans Réglages),
#     créée une seule fois avec son accord. La tâche ne reçoit aucun paramètre : elle lit une demande (nom d'une
#     réparation de la liste fixe) écrite par STONY AI dans le dossier de données de l'utilisateur, vieille de 2 minutes au plus.
#     Elle n'est créée que si ce fichier est lancé depuis un dossier protégé (Program Files ou dossier du paquet Store).
param(
    [string]$Id = '',
    [string]$Out = '',
    [switch]$Restore,
    [switch]$FromTask,
    [switch]$InstallTask,
    [string]$ForUser = '',
    [switch]$RemoveTask
)
$ErrorActionPreference = 'Continue'
$TaskPath = '\STONY AI\'; $TaskName = 'STONY AI Reparations'
# 1.20.0 : édition Microsoft Store sans « unvirtualizedResources ». Les fichiers que l'app crée dans %APPDATA%\STONY AI sont rangés
# par Windows dans le dossier privé du paquet (%LOCALAPPDATA%\Packages\<paquet>\LocalCache\Roaming\STONY AI). Ce processus
# (lancé en administrateur, hors du paquet) lit la demande et écrit le résultat LÀ : l'app les voit à leur place habituelle.
$PkgData = $null
try {
    $leaf = Split-Path $PSScriptRoot -Leaf
    if ($PSScriptRoot -match '\\WindowsApps\\' -and $leaf -match '^([^_]+)_[^_]+_[^_]*_[^_]*_([a-z0-9]+)$') {
        $pd = Join-Path $env:LOCALAPPDATA ('Packages\' + $Matches[1] + '_' + $Matches[2] + '\LocalCache\Roaming\STONY AI')
        if ([IO.Directory]::Exists($pd)) { $PkgData = $pd }
    }
} catch { Write-Verbose ('StonyRepair 1 : ' + $_.Exception.Message) }

# 0. Tâche Windows (1.11.0) : retrait, ou lecture de la demande écrite par STONY AI.
if ($RemoveTask) { Unregister-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue; exit 0 }
if ($FromTask) {
    $reqDir = Join-Path $env:APPDATA 'STONY AI'; $reqF = Join-Path $reqDir 'repair-request.json'
    if (-not (Test-Path -LiteralPath $reqF) -and $PkgData) { $reqF = Join-Path $PkgData 'repair-request.json' }
    if (-not (Test-Path -LiteralPath $reqF)) { exit 5 }
    $req = $null; try { $req = Get-Content -LiteralPath $reqF -Raw -Encoding UTF8 | ConvertFrom-Json } catch { Write-Verbose ('StonyRepair 2 : ' + $_.Exception.Message) } finally { Remove-Item -LiteralPath $reqF -Force -ErrorAction SilentlyContinue }
    if (-not $req) { exit 5 }
    $age = 999; try { $age = ((Get-Date).ToUniversalTime() - ([datetime]::Parse([string]$req.at)).ToUniversalTime()).TotalSeconds } catch { Write-Verbose ('StonyRepair 3 : ' + $_.Exception.Message) }
    if ($age -lt -5 -or $age -gt 120) { exit 5 }
    if ([string]$req.action -eq 'remove') { Unregister-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue; exit 0 }
    $Id = [string]$req.id; $Out = [string]$req.out; $Restore = [bool]$req.restore
    # Le résultat va obligatoirement dans le dossier de données de ce compte.
    try { if ([IO.Path]::GetFullPath([IO.Path]::GetDirectoryName($Out)).TrimEnd('\') -ne [IO.Path]::GetFullPath($reqDir).TrimEnd('\')) { exit 2 } } catch { exit 2 }
}
if ($Id -notmatch '^[a-z_]{2,40}$') { Write-Error 'Réparation inconnue.'; exit 4 }

# 1. Fichier de résultat : nom et dossier imposés.
# Édition Store : le chemin donné par l'app (%APPDATA%\STONY AI\…) est remplacé par le même fichier dans le dossier du paquet.
if ($PkgData -and $Out) { try { if ([IO.Path]::GetFullPath([IO.Path]::GetDirectoryName($Out)).TrimEnd('\') -eq [IO.Path]::GetFullPath((Join-Path $env:APPDATA 'STONY AI')).TrimEnd('\')) { $Out = Join-Path $PkgData ([IO.Path]::GetFileName($Out)) } } catch { Write-Verbose ('StonyRepair 4 : ' + $_.Exception.Message) } }
$outName = [IO.Path]::GetFileName($Out)
$outDir = [IO.Path]::GetDirectoryName($Out)
if ($outName -notmatch '^repair-[a-z_]+-[0-9a-f]{6}\.json$' -or [IO.Path]::GetFileName($outDir) -ne 'STONY AI' -or -not [IO.Directory]::Exists($outDir)) {
    Write-Error 'Fichier de résultat refusé.'; exit 2
}

# 2. Liste fixe des réparations, relue depuis StonyAI.ps1 (même dossier).
$main = Join-Path $PSScriptRoot 'StonyAI.ps1'
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($main, [ref]$null, [ref]$parseErrors)
if ($parseErrors.Count) { Write-Error 'StonyAI.ps1 illisible.'; exit 3 }
$assign = $ast.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$RepairCat' }, $true)
if (-not $assign) { Write-Error 'Liste des réparations introuvable.'; exit 3 }
# Refus si la liste contient une commande, une variable (hors $true/$false/$null) ou une sous-expression.
$unsafe = $assign.Right.FindAll({ param($n)
        $n -is [Management.Automation.Language.CommandAst] -or
        $n -is [Management.Automation.Language.SubExpressionAst] -or
        $n -is [Management.Automation.Language.ScriptBlockExpressionAst] -or
        ($n -is [Management.Automation.Language.VariableExpressionAst] -and $n.VariablePath.UserPath -notin @('true', 'false', 'null'))
    }, $true)
if (@($unsafe).Count) { Write-Error 'Liste des réparations refusée (contenu inattendu).'; exit 3 }
$catalog = & ([scriptblock]::Create($assign.Right.Extent.Text))
if (-not $catalog.Contains($Id)) { Write-Error "Réparation inconnue : $Id"; exit 4 }

# 3. Exécution des étapes, une par une ; chaque étape note son résultat.
$r = @{ steps = @() }
function Step($n, [scriptblock]$b) {
    # 1.30.0 : arrêt d'urgence de STONY AI, regardé avant chaque étape (fichier témoin posé dans le dossier de données).
    if ([IO.File]::Exists([IO.Path]::Combine($outDir, 'arret.actif'))) { $script:r.steps += @{ name = $n; ok = $false; out = 'Non exécutée : arrêt d''urgence.'; stopped = $true }; return }
    try {
        $o = (& $b 2>&1 | Out-String).Trim()
        if ($o.Length -gt 1500) { $o = $o.Substring($o.Length - 1500) }
        $script:r.steps += @{ name = $n; ok = $true; out = $o }
    } catch {
        $script:r.steps += @{ name = $n; ok = $false; out = $_.Exception.Message }
    }
}
$steps = @()
if ($Restore -and $Id -ne 'restore_point') { $steps += $catalog['restore_point'].steps }
$steps += $catalog[$Id].steps
foreach ($s in $steps) { . ([scriptblock]::Create([string]$s)) }

# 4. Tâche Windows demandée par l'utilisateur (1.11.0) : seulement depuis la copie protégée.
if ($InstallTask) {
    $r.task = 'refusée'
    try {
        $self = [IO.Path]::GetFullPath($PSCommandPath)
        $pf = [IO.Path]::GetFullPath([string]$env:ProgramFiles).TrimEnd('\') + '\'
        $protected = $self.StartsWith($pf, [StringComparison]::OrdinalIgnoreCase) -or ($self -match '(?i)\\WindowsApps\\')
        if ($protected -and $ForUser -match '^[^"''`;|&<>]{1,120}$') {
            $act = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument ('-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $self + '" -FromTask')
            $pr = New-ScheduledTaskPrincipal -UserId $ForUser -LogonType Interactive -RunLevel Highest
            $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 2) -MultipleInstances IgnoreNew
            Register-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -Action $act -Principal $pr -Settings $set -Description 'STONY AI : lance seulement les reparations de sa liste fixe, a la demande de l''utilisateur. Desactivable dans STONY AI > Reglages.' -Force -ErrorAction Stop | Out-Null
            $r.task = 'créée'
        }
    } catch { $r.task = 'erreur : ' + $_.Exception.Message }
}

# 5. Résultat pour STONY AI (écrit d'un coup : STONY AI ne lit jamais un fichier à moitié écrit).
$r | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath ($Out + '.tmp') -Encoding UTF8
Move-Item -LiteralPath ($Out + '.tmp') -Destination $Out -Force
exit 0
