# Tests 2.21 : rapports (technicien, mensuel) avec masquage, export et import des réglages, mode batterie, état de STONY AI.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-221.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-221-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$rdir = Join-Path $tmp 'Rapports'; $dataDir = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $dataDir, $rdir -Force | Out-Null
$env:USERNAME = 'elietest'; $env:COMPUTERNAME = 'PCTESTSTONY'
$secretPath = Join-Path $tmp 'Profil\elietest\Documents'
Add-Content -LiteralPath (Join-Path $dataDir 'repairs.jsonl') -Value (@{ at = (Get-Date).AddDays(-1).ToString('o'); id = 'audio_restart'; title = 'Relancer le son'; state = 'done'; text = "Terminé pour elietest sur PCTESTSTONY dans $secretPath" } | ConvertTo-Json -Compress) -Encoding UTF8
Add-Content -LiteralPath (Join-Path $dataDir 'startup-error.log') -Value ((Get-Date).AddHours(-2).ToString('o') + ' Erreur de test : port occupé') -Encoding UTF8
$env:USERPROFILE = Join-Path $tmp 'Profil\elietest'
$env:STONY_REPORTS_DIR = $rdir; $env:STONY_ON_BATTERY = '1'; $env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp;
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
T 'Rapport technicien : créé avec ses sections' 'fichier HTML + sections' { $r = Api 'POST' '/api/report/html' @{ kind = 'tech' }; $script:rp = $r.json.path; $h = Get-Content $script:rp -Raw; @{ ok = ($r.json.ok -and (Test-Path $script:rp) -and $h.Contains('État actuel') -and $h.Contains('Chronologie') -and $h.Contains('Réparations') -and $h.StartsWith('<!DOCTYPE html>')); actual = "nom=$($r.json.name) sections=$($r.json.sections)" } }
T 'Rapport : nom d utilisateur, nom du PC et chemin personnel masqués' 'aucune donnée personnelle' { $h = Get-Content $script:rp -Raw; $ok = -not $h.Contains('elietest') -and -not $h.Contains('PCTESTSTONY') -and $h.Contains('%USERPROFILE%') -and $h.Contains('&lt;utilisateur&gt;'); @{ ok = $ok; actual = "elietest=$($h.Contains('elietest')) pc=$($h.Contains('PCTESTSTONY')) masque=$($h.Contains('%USERPROFILE%'))" } }
T 'Rapport mensuel : nommé par mois' 'rapport-mensuel-AAAA-MM.html' { $r = Api 'POST' '/api/report/html' @{ kind = 'month' }; @{ ok = ($r.json.ok -and $r.json.name -match '^rapport-mensuel-\d{4}-\d\d\.html$'); actual = $r.json.name } }
T 'Rapports : visibles dans la liste' '2 rapports listés' { $l = Api 'GET' '/api/reports/list' $null; $n = @($l.json.items | Where-Object { $_.name -like 'rapport-*.html' }).Count; @{ ok = ($n -ge 2); actual = "listes=$n" } }
T 'Rapports : ouverture d un chemin inconnu refusée' 'ok=False' { $r = Api 'POST' '/api/report/open' @{ path = '/etc/hosts' }; @{ ok = ($r.json.ok -eq $false); actual = $r.json.error } }
T 'Réglages : export sans données sensibles' 'entretien + routine, pas de clé' { Api 'POST' '/api/maintenance' @{ enabled = $true; downloads = $true; batterySaver = $true } | Out-Null; Api 'POST' '/api/routines' @{ action = 'save'; routine = @{ name = 'Soir'; trigger = @{ type = 'daily'; time = '20:00' }; actions = @(@{ type = 'health' }) } } | Out-Null; $r = Api 'POST' '/api/settings/export' '{}'; $t = Get-Content $r.json.path -Raw; $script:bundle = $t | ConvertFrom-Json; @{ ok = ($r.json.ok -and $script:bundle.maintenance.downloads -eq $true -and @($script:bundle.routines).Count -eq 1 -and $t -notmatch '(?i)cloudKey|apikey|token|messages'); actual = "fichier=$($r.json.name) routines=$(@($script:bundle.routines).Count)" } }
T 'Réglages : fichier étranger refusé' '400' { $r = Api 'POST' '/api/settings/import' @{ bundle = @{ app = 'Autre'; kind = 'x' } }; @{ ok = ($r.code -eq 400); actual = $r.json.error } }
T 'Réglages : import, routine invalide ignorée, dossiers autorisés à redonner' 'importé + ignorés expliqués' { $b = $script:bundle; $b.maintenance.recycle = $true; $b.routines = @(@{ name = 'Matin importé'; enabled = $true; trigger = @{ type = 'daily'; time = '07:30' }; actions = @(@{ type = 'health' }) }, @{ name = 'Piège'; trigger = @{ type = 'daily'; time = '07:30' }; actions = @(@{ type = 'run_command' }) }); $b | Add-Member -NotePropertyName access -NotePropertyValue @(@{ path = 'C:\Windows'; write = $true }) -Force; $r = Api 'POST' '/api/settings/import' @{ bundle = $b }; $m = Api 'GET' '/api/maintenance' $null; $rt = @((Api 'GET' '/api/routines' $null).json.items | ForEach-Object name); @{ ok = ($r.json.ok -and $m.json.recycle -eq $true -and $rt -contains 'Matin importé' -and $rt -notcontains 'Piège' -and (@($r.json.skipped) -join ' ') -match 'Piège' -and (@($r.json.skipped) -join ' ') -match 'autorisés'); actual = "importe=$(@($r.json.imported) -join ', ') ignore=$(@($r.json.skipped) -join ' | ')" } }
T 'Batterie : tâches automatiques en attente du secteur' 'reason=battery, onBattery=True' { $t = Api 'POST' '/api/maintenance/tick' '{}'; $m = Api 'GET' '/api/maintenance' $null; @{ ok = ($t.json.reason -eq 'battery' -and $m.json.onBattery -eq $true); actual = "raison=$($t.json.reason) batterie=$($m.json.onBattery)" } }
T 'Batterie : l entretien manuel reste possible' 'ran=True' { $t = Api 'POST' '/api/maintenance/tick' @{ force = $true }; @{ ok = ($t.json.ran -eq $true); actual = "ran=$($t.json.ran)" } }
T 'Batterie : option désactivable' 'plus de report' { Api 'POST' '/api/maintenance' @{ batterySaver = $false } | Out-Null; $t = Api 'POST' '/api/maintenance/tick' '{}'; @{ ok = ($t.json.reason -ne 'battery'); actual = "raison=$($t.json.reason)" } }
T 'État de STONY AI : consommation et erreurs récentes' 'ressources + journal warn' { $r = Api 'GET' '/api/selftest' $null; $res = @($r.json.items | Where-Object id -eq 'ressources')[0]; $j = @($r.json.items | Where-Object id -eq 'journal')[0]; @{ ok = ($res.detail -match 'Mo de mémoire' -and $j.status -eq 'warn' -and $j.detail -match 'port occupé'); actual = "$($res.detail) | $($j.detail)" } }
T 'Interface : rapports, réglages, options, palette' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ok = $h.Contains('id="report-card"') -and $h.Contains('id="settings-io-card"') -and $h.Contains('id="palette"') -and $h.Contains('id="rm-battery"') -and $h.Contains('CARTE SYSTÈME'); @{ ok = $ok; actual = "ok=$ok" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-221.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
