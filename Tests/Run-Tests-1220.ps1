# Tests 1.22.0 : nettoyage du dossier Temp sans danger pour les autres logiciels, journaux d'erreurs sans bruit, alertes espacées.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1210.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1220-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd
$srv = Start-Process @sp
$U = $null; $script:T = $null; $activeFile = Join-Path $tmp 'STONY AI\active.port'
for ($i = 0; $i -lt 60 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $U = "http://127.0.0.1:$activePort"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 5).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { $script:T = $Matches[1] } } } } catch {} }
if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; try { $srv.Kill() } catch {}; exit 2 }
function Api($m, $p, $b) {
    $body = if ($null -ne $b) { if ($b -is [string]) { $b } else { $b | ConvertTo-Json -Depth 6 -Compress } } else { $null }
    try { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U$p" -Method $m -Headers @{ 'X-Stony-Token' = $script:T } -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 60; $code = [int]$r.StatusCode; $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content } }
    catch {
        $response = $_.Exception.Response; $code = [int]$response.StatusCode
        if ($_.ErrorDetails.Message) { $txt = $_.ErrorDetails.Message }
        elseif ($response) { $reader = New-Object IO.StreamReader($response.GetResponseStream()); try { $txt = $reader.ReadToEnd() } finally { $reader.Dispose() } }
        else { $txt = '' }
    }
    $j = $null; try { $j = $txt | ConvertFrom-Json } catch {}
    [pscustomobject]@{ code = $code; json = $j; text = $txt }
}
$script:res = @()
function T($name, $expect, [scriptblock]$act) {
    $ok = $false; $actual = ''
    try { $o = & $act; $ok = [bool]$o.ok; $actual = [string]$o.actual } catch { $actual = 'exception : ' + $_.Exception.Message }
    $script:res += [pscustomobject]@{ test = $name; attendu = $expect; reel = $actual; statut = $(if ($ok) { 'reussi' } else { 'echoue' }) }
}


$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null
$old = (Get-Date).AddDays(-20)
function OldFile($p, [int]$n = 100) { $d = Split-Path $p; if (-not (Test-Path $d)) { New-Item -ItemType Directory $d -Force | Out-Null }; [IO.File]::WriteAllText($p, ('z' * $n)); [IO.File]::SetCreationTime($p, $old); [IO.File]::SetLastWriteTime($p, $old) }
# Dossier d'un logiciel encore utilisé : 300 vieux fichiers + 1 fichier récent tout au fond (cas réel : projet Unity dans Temp)
$live = Join-Path $env:TEMP 'Outil\scratchpad\Projet\Library\PackageCache'
1..300 | ForEach-Object { OldFile (Join-Path $live "p$_.meta") }
[IO.File]::WriteAllText((Join-Path $live 'recent.lock'), 'en cours')
foreach ($d in @((Join-Path $env:TEMP 'Outil\scratchpad\Projet\Library'), (Join-Path $env:TEMP 'Outil\scratchpad\Projet'), (Join-Path $env:TEMP 'Outil\scratchpad'), (Join-Path $env:TEMP 'Outil'))) { [IO.Directory]::SetLastWriteTime($d, $old) }
[IO.Directory]::SetLastWriteTime($live, $old)
# Dossier abandonné : tout est vieux
$dead = Join-Path $env:TEMP 'Abandon\sous'
1..50 | ForEach-Object { OldFile (Join-Path $dead "d$_.tmp") 4000 }
[IO.Directory]::SetLastWriteTime($dead, $old); [IO.Directory]::SetLastWriteTime((Join-Path $env:TEMP 'Abandon'), $old)
# Fichiers posés à la racine : un vieux, un d'hier
OldFile (Join-Path $env:TEMP 'vieux.tmp')
[IO.File]::WriteAllText((Join-Path $env:TEMP 'hier.tmp'), 'x'); [IO.File]::SetLastWriteTime((Join-Path $env:TEMP 'hier.tmp'), (Get-Date).AddHours(-30)); [IO.File]::SetCreationTime((Join-Path $env:TEMP 'hier.tmp'), (Get-Date).AddHours(-30))

$an = Api 'POST' '/api/maintenance' @{ enabled = $true }
T 'Entretien : nettoyage Temp exécuté' 'ok' { @{ ok = ($an.code -eq 200 -and $an.json.ok); actual = "code=$($an.code)" } }
T 'Temp : le dossier d''un logiciel encore utilisé est laissé ENTIER (avant 1.22.0 : 300 fichiers sur 301 effacés)' '301/301' { $n = @(Get-ChildItem $live -File).Count; @{ ok = ($n -eq 301); actual = "$n/301" } }
T 'Temp : le dossier abandonné depuis plus de 7 jours est vidé, puis retiré' '0 fichier, dossier retiré' { $n = @(Get-ChildItem (Join-Path $env:TEMP 'Abandon') -Recurse -File -ErrorAction SilentlyContinue).Count; $gone = -not (Test-Path (Join-Path $env:TEMP 'Abandon')); @{ ok = ($n -eq 0 -and $gone); actual = "$n fichier(s), retiré=$gone" } }
T 'Temp : vieux fichier à la racine supprimé, fichier d''hier gardé (règle des 2 jours)' 'vieux parti, hier gardé' { $a = Test-Path (Join-Path $env:TEMP 'vieux.tmp'); $b = Test-Path (Join-Path $env:TEMP 'hier.tmp'); @{ ok = (-not $a -and $b); actual = "vieux=$a hier=$b" } }
T 'Temp : le résumé de l''entretien annonce ce qui a vraiment été fait' '51 fichiers' { $st = (Api 'GET' '/api/maintenance' $null).json; $txt = ((@($st.log) | Select-Object -First 1).text); @{ ok = ($txt -match '\b51 fichier'); actual = [string]$txt } }
T 'Temp : aucune ligne d''erreur par fichier dans errors.log' '0 MaintTick' { $lf = Join-Path $tmp 'STONY AI\errors.log'; $n = if (Test-Path $lf) { @(Get-Content $lf | Where-Object { $_ -match 'MaintTick' }).Count } else { 0 }; @{ ok = ($n -eq 0); actual = "$n ligne(s)" } }
T 'Fichier verrouillé : compté comme ignoré, sans erreur' 'ignoré' {
    $lk = Join-Path $env:TEMP 'verrou.tmp'; OldFile $lk; $fs = [IO.File]::Open($lk, 'Open', 'ReadWrite', 'None')
    try { $r = Api 'POST' '/api/maintenance/tick' @{ force = $true } } finally { $fs.Dispose() }
    $lf = Join-Path $tmp 'STONY AI\errors.log'; $n = if (Test-Path $lf) { @(Get-Content $lf | Where-Object { $_ -match 'MaintTick' }).Count } else { 0 }
    @{ ok = ($r.code -eq 200 -and $n -eq 0); actual = "code=$($r.code) erreurs=$n (sous Linux le verrou n'empêche pas l'effacement ; sous Windows le fichier est ignoré)" } }
T 'Code : la fonction TempScan ne garde plus la liste des fichiers en mémoire partagée' 'compteurs seulement' { @{ ok = ($srvTxt -match '\$S\.TempCache = @\{ count = \$r\.count; mb = \$r\.mb'); actual = 'cache allégé' } }
T 'Code : compteurs du disque (droits admin) — refus non journalisé, nouvel essai après 24 h' 'RcDeniedAt' { @{ ok = ($srvTxt -match 'RcDeniedAt' -and $srvTxt -match 'not available to the client'); actual = 'présent' } }
T 'Code : fenêtre fermée pendant une réponse — pas d''erreur dans api-errors.log' 'filtre présent' { @{ ok = ($srvTxt -match 'network name is no longer available\|I/O operation has been aborted'); actual = 'présent' } }
T 'Code : alertes RAM/processeur espacées de 2 h' 'AlertLastFire 120 min' { @{ ok = ($srvTxt -match 'AlertLastFire' -and $srvTxt -match 'TotalMinutes -lt 120'); actual = 'présent' } }
T 'Fenêtre fermée en pleine réponse : rien dans api-errors.log' '0 ligne' {
    $c = [Net.Sockets.TcpClient]::new('127.0.0.1', ([uri]$U).Port); $st = $c.GetStream(); $b = [Text.Encoding]::ASCII.GetBytes("GET /api/metrics HTTP/1.1`r`nHost: 127.0.0.1`r`nX-Stony-Token: $($script:T)`r`n`r`n"); $st.Write($b, 0, $b.Length); $c.Close(); Start-Sleep -Seconds 2
    $lf = Join-Path $tmp 'STONY AI\api-errors.log'; $n = if (Test-Path $lf) { @(Get-Content $lf).Count } else { 0 }; @{ ok = ($n -eq 0); actual = "$n ligne(s)" } }
T 'Script compatible Windows PowerShell 5.1 (pas de ??, ?., &&, ||) et enregistré avec BOM' 'ok' { $tk = $null; $er = $null; [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$tk, [ref]$er); $bad = @($tk | Where-Object { $_.Kind -in 'QuestionQuestion', 'QuestionDot', 'AndAnd', 'OrOr' }).Count; $by = [IO.File]::ReadAllBytes((Join-Path $root 'StonyAI.ps1')); $bom = ($by[0] -eq 0xEF -and $by[1] -eq 0xBB -and $by[2] -eq 0xBF); @{ ok = ($er.Count -eq 0 -and $bad -eq 0 -and $bom); actual = "erreurs=$($er.Count) interdits=$bad bom=$bom" } }
T 'Code 1.22.1 : identité STONY AI dans la barre des tâches (fenêtre STONY AI seulement, échec noté sans casser l''icône)' 'présent' { $ok = ($srvTxt -match 'SHGetPropertyStoreForWindow' -and $srvTxt -match "'ElieStone\.STONYAI'" -and $srvTxt -match '\$setAumid -and -not \$aumidDone' -and $srvTxt -match 'identité barre des tâches indisponible'); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Code 1.22.1 : mémoire rendue après le démarrage puis après un gros travail (1.27.0)' 'GC' { $ok = ($srvTxt -match '\[GC\]::Collect\(\); \[GC\]::WaitForPendingFinalizers\(\)' -and $srvTxt -match 'GetTotalMemory\(\$false\) - \[long\]\$S\.GcBase'); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Outil de mesure : mesure STONY AI avec WebClient (pas Invoke-WebRequest, trop lent sous PowerShell 5.1) et compatible 5.1' 'ok' { $mf = Join-Path $root 'Outils\Mesurer-STONY-AI.ps1'; $tx = [IO.File]::ReadAllText($mf); $tk = $null; $er = $null; [void][Management.Automation.Language.Parser]::ParseFile($mf, [ref]$tk, [ref]$er); $bad = @($tk | Where-Object { $_.Kind -in 'QuestionQuestion', 'QuestionDot', 'AndAnd', 'OrOr' }).Count; $ok = ($tx -match 'DownloadData' -and $er.Count -eq 0 -and $bad -eq 0); @{ ok = $ok; actual = "WebClient=$($tx -match 'DownloadData') erreurs=$($er.Count) interdits=$bad" } }
T ('Version ' + $StonyVer) 'version>=1.22.1' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.22.1'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1220.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
