# Tests 2.17 : sauvegarde automatique (disque simulé), rappels, bilan de la semaine, chronologie.
# Hôte isolé : disques et dossiers de test, jamais les vrais.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-217.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-217-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$usb1 = Join-Path $tmp 'USB1'; $usb2 = Join-Path $tmp 'USB2'; $docs = Join-Path $tmp 'Docs'; New-Item -ItemType Directory -Path $usb1, (Join-Path $docs 'sous') -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $docs 'a.txt'), 'version 1'); [IO.File]::WriteAllText((Join-Path $docs 'sous\b.pdf'), 'pdf'); [IO.File]::WriteAllText((Join-Path $docs '~$verrou.docx'), 'x'); [IO.File]::WriteAllText((Join-Path $docs 'desktop.ini'), 'x')
(Get-Item (Join-Path $docs 'a.txt')).LastWriteTime = (Get-Date).AddDays(-3)
$env:STONY_DRIVES = "$usb1;$usb2"; $env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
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

$pcName = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { 'PC' }
function BkDest($sub) { Join-Path (Join-Path (Join-Path $usb1 'STONY AI Sauvegarde') $pcName) (Join-Path 'Docs' $sub) }
function Bk($b) { Api 'POST' '/api/backup' $b }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Sauvegarde : non configurée, disque détecté' 'configured=False, USB1 listé' { $r = Api 'GET' '/api/backup' $null; @{ ok = ($r.json.configured -eq $false -and @($r.json.drives | Where-Object { $_.root -eq $usb1 }).Count -eq 1); actual = "configured=$($r.json.configured) disques=$(@($r.json.drives).Count)" } }
T 'Sauvegarde : dossier introuvable refusé' '400' { $r = Bk @{ action = 'setup'; drive = $usb1; sources = @((Join-Path $tmp 'nexistepas')) }; @{ ok = ($r.code -eq 400); actual = "$($r.code) $($r.json.error)" } }
T 'Sauvegarde : dossier situé sur le disque de sauvegarde refusé' '400' { $inside = Join-Path $usb1 'perso'; New-Item -ItemType Directory -Path $inside -Force | Out-Null; $r = Bk @{ action = 'setup'; drive = $usb1; sources = @($inside) }; @{ ok = ($r.code -eq 400); actual = "$($r.code) $($r.json.error)" } }
T 'Sauvegarde : aucun dossier refusé' '400' { $r = Bk @{ action = 'setup'; drive = $usb1; sources = @() }; @{ ok = ($r.code -eq 400); actual = "$($r.code) $($r.json.error)" } }
T 'Sauvegarde : configuration = marqueur et LISEZ-MOI sur le disque' 'ok + marqueur' { $r = Bk @{ action = 'setup'; drive = $usb1; sources = @($docs); everyHours = 24 }; $mk = Join-Path $usb1 'STONY AI Sauvegarde\.stony-backup-id'; @{ ok = ($r.json.ok -and (Test-Path $mk) -and (Test-Path (Join-Path $usb1 'STONY AI Sauvegarde\LISEZ-MOI.txt')) -and $r.json.status.configured -and $r.json.status.destPresent); actual = "ok=$($r.json.ok) marqueur=$(Test-Path $mk)" } }
T 'Sauvegarde : première copie, fichiers inutiles ignorés' '2 copiés, ~$ et desktop.ini ignorés' { $r = Bk @{ action = 'run' }; $ok = $r.json.result.copied -eq 2 -and (Test-Path (BkDest 'a.txt')) -and (Test-Path (BkDest 'sous\b.pdf')) -and -not (Test-Path (BkDest '~$verrou.docx')) -and -not (Test-Path (BkDest 'desktop.ini')); @{ ok = $ok; actual = "copies=$($r.json.result.copied) raison=$($r.json.result.reason)" } }
T 'Sauvegarde : date de modification conservée' 'même date' { $d1 = (Get-Item (Join-Path $docs 'a.txt')).LastWriteTimeUtc; $d2 = (Get-Item (BkDest 'a.txt')).LastWriteTimeUtc; @{ ok = ([math]::Abs(($d1 - $d2).TotalSeconds) -lt 2); actual = "$d1 / $d2" } }
T 'Sauvegarde : deuxième passage, rien à copier' 'copied=0, À jour' { $r = Bk @{ action = 'run' }; $log = @($r.json.status.log)[0]; @{ ok = ($r.json.result.copied -eq 0 -and $log.kind -eq 'À jour'); actual = "copies=$($r.json.result.copied) journal=$($log.kind)" } }
T 'Sauvegarde : fichier modifié et nouveau fichier copiés' '2 copiés, contenu à jour' { [IO.File]::WriteAllText((Join-Path $docs 'a.txt'), 'version 2'); [IO.File]::WriteAllText((Join-Path $docs 'c.txt'), 'nouveau'); $r = Bk @{ action = 'run' }; @{ ok = ($r.json.result.copied -eq 2 -and (Get-Content (BkDest 'a.txt') -Raw) -eq 'version 2'); actual = "copies=$($r.json.result.copied) contenu=$(Get-Content (BkDest 'a.txt') -Raw)" } }
T 'Sauvegarde : fichier supprimé du PC reste sur la sauvegarde' 'c.txt toujours sauvegardé' { Remove-Item (Join-Path $docs 'c.txt'); Bk @{ action = 'run' } | Out-Null; @{ ok = (Test-Path (BkDest 'c.txt')); actual = "present=$(Test-Path (BkDest 'c.txt'))" } }
T 'Sauvegarde : disque reconnu même si son emplacement change' 'trouvé sous USB2' { Move-Item $usb1 $usb2; [IO.File]::WriteAllText((Join-Path $docs 'd.txt'), 'x'); $r = Bk @{ action = 'run' }; $ok = $r.json.result.ran -and $r.json.result.copied -eq 1 -and (Test-Path (Join-Path $usb2 "STONY AI Sauvegarde\$pcName\Docs\d.txt")); Move-Item $usb2 $usb1; @{ ok = $ok; actual = "raison=$($r.json.result.reason) copies=$($r.json.result.copied)" } }
T 'Sauvegarde : disque débranché = attente, aucune erreur' 'reason=nodrive' { Move-Item $usb1 (Join-Path $tmp 'ailleurs'); $r = Bk @{ action = 'run' }; $s = Api 'GET' '/api/backup' $null; Move-Item (Join-Path $tmp 'ailleurs') $usb1; @{ ok = ($r.json.result.reason -eq 'nodrive' -and $s.json.destPresent -eq $false); actual = "raison=$($r.json.result.reason) present=$($s.json.destPresent)" } }
T 'Sauvegarde : passage automatique sans clic quand rien n est dû' 'reason=notdue' { $r = Api 'POST' '/api/backup/tick' '{}'; @{ ok = ($r.json.reason -eq 'notdue'); actual = "raison=$($r.json.reason)" } }
T 'Sauvegarde : désactivée = plus rien' 'reason=off' { Bk @{ action = 'disable' } | Out-Null; $r = Bk @{ action = 'run' }; Bk @{ action = 'enable' } | Out-Null; @{ ok = ($r.json.result.reason -eq 'off'); actual = "raison=$($r.json.result.reason)" } }
T 'Sauvegarde : journal d audit' 'Sauvegarde automatique' { $r = Api 'GET' '/api/audit' $null; $n = ([regex]::Matches($r.text, 'Sauvegarde automatique')).Count; @{ ok = ($n -ge 3); actual = "entrees=$n" } }
T 'Sauvegarde : sous-dossier déjà inclus ignoré, noms identiques séparés' 'Docs seul ; deux Photos distincts' { $p1 = Join-Path $tmp 'A\Photos'; $p2 = Join-Path $tmp 'B\Photos'; New-Item -ItemType Directory -Path $p1, $p2 -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $p1 'x.jpg'), '1'); [IO.File]::WriteAllText((Join-Path $p2 'x.jpg'), '2'); $r = Bk @{ action = 'setup'; drive = $usb1; sources = @($docs, (Join-Path $docs 'sous'), $p1, $p2) }; $srcs = @($r.json.status.sources); Bk @{ action = 'run' } | Out-Null; $base = Join-Path (Join-Path $usb1 'STONY AI Sauvegarde') $pcName; $ok = $srcs.Count -eq 3 -and (Get-Content (Join-Path $base 'Photos (A)\x.jpg') -Raw) -eq '1' -and (Get-Content (Join-Path $base 'Photos (B)\x.jpg') -Raw) -eq '2' -and -not (Test-Path (Join-Path $base 'sous')); @{ ok = $ok; actual = "sources=$($srcs.Count) dossiers=$((Get-ChildItem $base -Name) -join ',')" } }
T 'Bilan de la semaine : 9 semaines et note' 'weeks=9' { $r = Api 'GET' '/api/health/weekly' $null; @{ ok = ($r.code -eq 200 -and @($r.json.weeks).Count -eq 9 -and [bool]$r.json.note); actual = "weeks=$(@($r.json.weeks).Count) now=$($r.json.now.score)" } }
T 'Rappels : réglables' 'restartReminder=False' { $r = Api 'POST' '/api/maintenance' @{ restartReminder = $false; weeklyReport = $true }; @{ ok = ($r.json.status.restartReminder -eq $false -and $r.json.status.weeklyReport -eq $true); actual = "redemarrage=$($r.json.status.restartReminder) lundi=$($r.json.status.weeklyReport)" } }
T 'Rappels : passage de fond sans erreur' 'champ reminders' { $r = Api 'POST' '/api/maintenance/tick' '{}'; @{ ok = ($r.code -eq 200 -and $r.json.PSObject.Properties.Name -contains 'reminders'); actual = "code=$($r.code) champs=$($r.json.PSObject.Properties.Name -join ',')" } }
T 'Chronologie : actions STONY AI présentes, sources annoncées' 'événements stony' { $r = Api 'GET' '/api/timeline?days=7' $null; $n = @($r.json.events | Where-Object kind -eq 'stony').Count; @{ ok = ($r.json.days -eq 7 -and $n -ge 3 -and $null -ne $r.json.sources); actual = "stony=$n sources=$(($r.json.sources.PSObject.Properties | ForEach-Object { $_.Name + ':' + $_.Value }) -join ',')" } }
T 'Chronologie : période invalide ramenée à 30 jours' 'days=30' { $r = Api 'GET' '/api/timeline?days=12345' $null; @{ ok = ($r.json.days -eq 30); actual = "days=$($r.json.days)" } }
T 'Chronologie : triée du plus récent au plus ancien' 'ordre décroissant' { $e = @((Api 'GET' '/api/timeline?days=30' $null).json.events); $ok = $true; for ($i = 1; $i -lt $e.Count; $i++) { if ([datetime]$e[$i].at -gt [datetime]$e[$i - 1].at) { $ok = $false } }; @{ ok = ($ok -and $e.Count -ge 1); actual = "n=$($e.Count)" } }
T 'Interface : cartes Sauvegarde, Bilan, Chronologie, Rappels' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ok = $h.Contains('id="backup-card"') -and $h.Contains('id="weekly-card"') -and $h.Contains('id="timeline-card"') -and $h.Contains('id="rm-restart"') -and $h.Contains('CARTE SYSTÈME'); @{ ok = $ok; actual = "ok=$ok" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-217.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
