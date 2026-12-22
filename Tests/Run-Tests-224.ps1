# Tests 2.24 : nouveautés, export CSV, protection des données (copie, détection, restauration), interface d'accessibilité.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-224.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-224-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$dataDir = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
$now = [DateTimeOffset]::Now.ToUnixTimeSeconds(); $hist = for ($i = 100; $i -ge 0; $i--) { @{ t = $now - $i * 600; cpu = 12.5; ram = 40; disk = 70.25 } | ConvertTo-Json -Compress }; Set-Content -LiteralPath (Join-Path $dataDir 'history.jsonl') -Value $hist -Encoding UTF8
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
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

T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Nouveautés : versions lues depuis le README' 'versions récentes listées' { $r = Api 'GET' '/api/changelog' $null; $v = @($r.json.items | ForEach-Object version); @{ ok = ($v[0] -like '1.*' -and $v -contains '1.0.0' -and $v -contains '2.15' -and @($r.json.items | Where-Object { $_.version -eq '3.0' })[0].items.Count -ge 3); actual = ($v -join ',') } }
T 'Export CSV : en-têtes et mesures au format français' '101 lignes, virgule décimale' { $r = Api 'GET' '/api/history/csv?days=30' $null; $l = $r.json.csv -split "`r`n"; @{ ok = ($l[0] -eq 'date;processeur_pct;memoire_pct;disque_systeme_pct' -and $r.json.rows -ge 100 -and $l[1] -match ';12,5;40;70,3$'); actual = "lignes=$($r.json.rows) exemple=$($l[1])" } }
T 'Export CSV : période invalide ramenée à 30 jours' 'days=30' { $r = Api 'GET' '/api/history/csv?days=999' $null; @{ ok = ($r.json.days -eq 30); actual = "days=$($r.json.days)" } }
T 'Données : copie du jour créée' 'copie avec maintenance.json' { Api 'POST' '/api/maintenance' @{ enabled = $true; downloads = $true } | Out-Null; $r = Api 'POST' '/api/data/snapshot' '{}'; $day = (Get-Date).ToString('yyyy-MM-dd'); @{ ok = ($r.json.ok -and $r.json.files -ge 1 -and (Test-Path (Join-Path $dataDir "copies\$day\maintenance.json"))); actual = "fichiers=$($r.json.files)" } }
T 'Données : fichier abîmé détecté avec sa copie' 'maintenance.json illisible, copie du jour' { Set-Content -LiteralPath (Join-Path $dataDir 'maintenance.json') -Value '{ "enabled": tr' -Encoding UTF8; $r = Api 'GET' '/api/data/health' $null; $m = @($r.json.items | Where-Object file -eq 'maintenance.json')[0]; @{ ok = ($r.json.broken -eq 1 -and $m.ok -eq $false -and $m.copy -eq (Get-Date).ToString('yyyy-MM-dd')); actual = "abimes=$($r.json.broken) copie=$($m.copy)" } }
T 'Données : une copie abîmée n est jamais prise comme sauvegarde' 'snapshot ignore le fichier illisible' { $r = Api 'POST' '/api/data/snapshot' '{}'; $day = (Get-Date).ToString('yyyy-MM-dd'); $j = Get-Content (Join-Path $dataDir "copies\$day\maintenance.json") -Raw; @{ ok = ($j -match '"downloads":\s*true'); actual = 'copie intacte' } }
T 'Données : restauration, fichier abîmé conservé à côté' 'réglages revenus + .abime' { $r = Api 'POST' '/api/data/restore' @{ file = 'maintenance.json' }; $m = Api 'GET' '/api/maintenance' $null; $ab = @(Get-ChildItem $dataDir -Filter 'maintenance.json.abime-*').Count; @{ ok = ($r.json.ok -and $m.json.enabled -eq $true -and $m.json.downloads -eq $true -and $ab -eq 1); actual = "ok=$($r.json.ok) enabled=$($m.json.enabled) abime=$ab" } }
T 'Données : fichier hors liste refusé' 'ok=False' { $r = Api 'POST' '/api/data/restore' @{ file = '..\..\Windows\win.ini' }; @{ ok = ($r.json.ok -eq $false); actual = $r.json.error } }
T 'Données : copies purgées avec les données personnelles' 'copies supprimées' { $r = Api 'POST' '/api/privacy/purge' '{}'; @{ ok = (@($r.json.removed) -contains 'copies des réglages' -and -not (Test-Path (Join-Path $dataDir 'copies'))); actual = (@($r.json.removed) -join ', ') } }
T 'Interface : accessibilité, voix, mini-fenêtre, visite, données, nouveautés' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ok = $h.Contains('id="a11y-card"') -and $h.Contains('id="mini-panel"') -and $h.Contains('id="tour"') -and $h.Contains('id="data-card"') -and $h.Contains('id="changelog-card"') -and $h.Contains('id="dict"') -and $h.Contains('CARTE SYSTÈME'); @{ ok = $ok; actual = "ok=$ok" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-224.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
