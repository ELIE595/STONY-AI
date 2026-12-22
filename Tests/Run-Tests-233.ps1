# Tests 2.33 : réparations lot 2 (7 réparations écrites à l'avance, détection des pannes avec la bonne réparation proposée).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-233.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-233-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47968; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
Set-Content -LiteralPath $lmScript -Value @'
param($port, $log)
$l = [Net.HttpListener]::new(); $l.Prefixes.Add("http://127.0.0.1:$port/"); $l.Start()
while ($true) {
    $c = $l.GetContext(); $p = $c.Request.Url.AbsolutePath; $out = ''
    if ($p -eq '/v1/models') { $out = '{"data":[{"id":"qwen2.5-7b-instruct"},{"id":"llama-3.2-3b"}]}'; $c.Response.ContentType = 'application/json' }
    elseif ($p -eq '/v1/chat/completions') {
        $sr = New-Object IO.StreamReader($c.Request.InputStream, [Text.Encoding]::UTF8); $body = $sr.ReadToEnd(); [IO.File]::WriteAllText($log, $body); $j = $body | ConvertFrom-Json
        if ($j.stream) { $c.Response.ContentType = 'text/event-stream'; $out = "data: {`"choices`":[{`"delta`":{`"content`":`"Bonjour `"}}]}`n`ndata: {`"choices`":[{`"delta`":{`"content`":`"STONY`"}}]}`n`ndata: [DONE]`n`n" }
        else { $c.Response.ContentType = 'application/json'; $out = '{"choices":[{"message":{"content":"Résumé par LM Studio : imprimante débloquée."}}]}' }
    } else { $c.Response.StatusCode = 404 }
    $b = [Text.Encoding]::UTF8.GetBytes($out); $c.Response.ContentLength64 = $b.Length; $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close()
}
'@
$lmArgs = @{ FilePath = (Get-Process -Id $PID).Path; ArgumentList = @('-NoProfile', '-File', $lmScript, $lmPort, $lmLog); PassThru = $true }; if ($IsWindows -or $PSVersionTable.PSVersion.Major -lt 6) { $lmArgs.WindowStyle = 'Hidden' }
$lmProc = Start-Process @lmArgs; Start-Sleep -Seconds 2
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $true; monthlyReport = $false } | ConvertTo-Json))
$env:STONY_FAKE_REPAIR = 'ok'; $env:STONY_FAKE_PRINTJOBS = '[15, 2]'; $env:STONY_FAKE_SVC_AUDIOSRV = 'Stopped,Automatic'; $env:STONY_FAKE_SVC_WSEARCH = 'Stopped,AutomaticDelayedStart'
$env:STONY_FAKE_WUFAIL = (@(@{ at = '2026-11-20T10:00:00'; code = '0x80072F8F'; title = 'Mise à jour KB5099999' }, @{ at = '2026-11-21T10:00:00'; code = '0x80072F8F'; title = 'Mise à jour KB5099999' }) | ConvertTo-Json -Compress)
$env:STONY_FAKE_WIFIDROPS = '6'; $env:STONY_FAKE_PROXYFILE = (Join-Path $tmp 'none.json'); $env:STONY_FAKE_RUNFILE = ''; $env:STONY_FAKE_ONEDRIVE = '{"installed":false,"configured":false,"running":false}'; $env:STONY_FAKE_APPCRASH = '[]'; $env:STONY_FAKE_REBOOTPENDING = '0'; $env:STONY_FAKE_EXPLORER_HUNG = '0'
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




function Dry($id, $rp) { (Api 'POST' '/api/repairs' @{ id = $id; restore = $rp; dryRun = $true }).json.script }
$new = 'time_sync', 'wu_reset', 'net_adapter', 'bluetooth_restart', 'search_restart', 'store_reset', 'icon_cache'
$cat = @((Api 'GET' '/api/repairs' $null).json.catalog)
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Catalogue : les 13 réparations des lots 1 et 2' '6 + 7 nouvelles' { $ids = @($cat | ForEach-Object id); @{ ok = ($ids.Count -ge 13 -and -not @($new | Where-Object { $ids -notcontains $_ }).Count); actual = ($ids -join ',') } }
T 'Droits : administrateur seulement quand il le faut' 'Store et icônes sans droits' { $na = @($cat | Where-Object { -not $_.admin } | ForEach-Object id); @{ ok = ($na -contains 'store_reset' -and $na -contains 'icon_cache' -and $na -contains 'explorer_restart' -and $na.Count -ge 3); actual = ($na -join ',') } }
T 'Scripts : valides en PowerShell, avec et sans point de restauration' '0 erreur' { $errs = @(); foreach ($id in $new) { foreach ($rp in $true, $false) { $sc = Dry $id $rp; $e = $null; [void][Management.Automation.Language.Parser]::ParseInput($sc, [ref]$null, [ref]$e); if (-not $sc -or $e.Count) { $errs += "$id/$rp : $($e[0].Message)" } } }; @{ ok = (-not $errs.Count); actual = $(if ($errs.Count) { $errs -join ' | ' } else { '14 scripts valides' }) } }
T 'Windows Update : dossiers renommés, jamais supprimés' 'Rename-Item, pas de Remove-Item' { $sc = Dry 'wu_reset' $false; @{ ok = ($sc -match 'Rename-Item' -and $sc -match "\.old-" -and $sc -notmatch 'Remove-Item' -and $sc -match 'wuauserv' -and $sc -match 'catroot2'); actual = "rename=$($sc -match 'Rename-Item') remove=$($sc -match 'Remove-Item')" } }
T 'Heure : service et resynchronisation' 'w32time + w32tm /resync' { $sc = Dry 'time_sync' $false; @{ ok = ($sc -match 'w32time' -and $sc -match 'w32tm\.exe /resync'); actual = 'contrôle du script' } }
T 'Wi-Fi : seulement la carte sans fil active' 'filtre Wi-Fi + Restart-NetAdapter' { $sc = Dry 'net_adapter' $false; @{ ok = ($sc -match 'Restart-NetAdapter' -and $sc -match "Status -eq 'Up'" -and $sc -match 'Wireless'); actual = 'contrôle du script' } }
T 'Réparation simulée : heure du PC' 'done' { $r = Api 'POST' '/api/repairs' @{ id = 'time_sync'; confirm = $true }; Start-Sleep -Milliseconds 300; $st = $null; for ($i = 0; $i -lt 20; $i++) { $st = (Api 'GET' '/api/repairs' $null).json; if (@($st.jobs | Where-Object { $_.id -eq 'time_sync' -and $_.state -ne 'running' }).Count) { break }; Start-Sleep -Milliseconds 300 }; $j = @($st.jobs | Where-Object id -eq 'time_sync')[0]; @{ ok = ($r.json.ok -and $j.state -eq 'done'); actual = "lancée=$($r.json.ok) état=$($j.state)" } }
$af = (Api 'POST' '/api/autofix' @{ run = $true }).json
function L($k) { @($af.status.log | Where-Object kind -eq $k) }
T 'Impression coincée : « Débloquer l''impression » proposé' 'print_spooler' { $l = @(L 'printstuck'); @{ ok = ($l.Count -eq 1 -and $l[0].repair -eq 'print_spooler' -and $l[0].level -eq 'warn'); actual = "$($l.Count) $($l[0].repair)" } }
T 'Son arrêté : « Relancer le son » proposé' 'audio_restart' { $l = @(L 'soundoff'); @{ ok = ($l.Count -eq 1 -and $l[0].repair -eq 'audio_restart'); actual = "$($l.Count) $($l[0].repair)" } }
T 'Recherche arrêtée (démarrage différé) : réparation proposée' 'search_restart' { $l = @(L 'searchoff'); @{ ok = ($l.Count -eq 1 -and $l[0].repair -eq 'search_restart'); actual = "$($l.Count) $($l[0].repair)" } }
T 'Windows Update 0x80072F8F : heure du PC proposée' 'time_sync' { $l = @(L 'wufail'); @{ ok = ($l.Count -eq 1 -and $l[0].repair -eq 'time_sync' -and $l[0].text -match 'heure du PC'); actual = "$($l[0].repair) : $($l[0].text)" } }
T 'Wi-Fi qui décroche : carte Wi-Fi proposée' 'net_adapter' { $l = @(L 'wifidrops'); @{ ok = ($l.Count -eq 1 -and $l[0].repair -eq 'net_adapter' -and $l[0].text -match '6 fois'); actual = "$($l[0].repair) : $($l[0].text)" } }
T 'Rien n''est lancé sans vous' 'aucune réparation de ce lot exécutée seule' { $h = @((Api 'GET' '/api/repairs' $null).json.history | Where-Object { $_.id -in 'print_spooler', 'audio_restart', 'search_restart', 'net_adapter', 'wu_reset' }); @{ ok = ($h.Count -eq 0 -and @($af.status.log | Where-Object level -eq 'fix').Count -eq 0); actual = "lancées seules=$($h.Count)" } }
T 'Pas de répétition au contrôle suivant' 'aucune nouvelle alerte' { $af2 = (Api 'POST' '/api/autofix' @{ run = $true }).json; @{ ok = (@($af2.status.log).Count -eq @($af.status.log).Count); actual = "$(@($af.status.log).Count) → $(@($af2.status.log).Count)" } }
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
T 'Interface : bouton Réparer et anglais' 'marqueurs' { @{ ok = ($html.Contains('function afRepair(') -and $html.Contains('"Remettre Windows Update en état":"Reset Windows Update"') -and $html.Contains('"Réparer":"Repair"')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-233.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
