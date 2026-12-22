# Tests 2.37 : temps allumé par jour, raccourcis Paramètres (liste fermée), démarrage daté, imprimantes et appareils débranchés, activation de Windows.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-237.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-237-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47972; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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

function W($p, $c) { New-Item -ItemType Directory -Path (Split-Path $p -Parent) -Force | Out-Null; [IO.File]::WriteAllText($p, $c) }
function D([int]$day, [string]$hm, [int]$sec = 0) { (Get-Date).Date.AddDays(-$day).Add([TimeSpan]::Parse($hm)).AddSeconds($sec).ToString('o') }
$pe = Join-Path $tmp 'power.json'
W $pe (@(
  @{ at = (D 9 '10:00'); kind = 'on' }, @{ at = (D 9 '12:00'); kind = 'off' },
  @{ at = (D 5 '08:00'); kind = 'on' }, @{ at = (D 5 '20:00'); kind = 'on' }, @{ at = (D 5 '20:00' 3); kind = 'crash' }, @{ at = (D 5 '21:00'); kind = 'off' },
  @{ at = (D 3 '10:00'); kind = 'on' }, @{ at = (D 3 '15:00'); kind = 'crash' }, @{ at = (D 3 '15:01'); kind = 'on' }, @{ at = (D 3 '16:00'); kind = 'off' },
  @{ at = (D 2 '22:00'); kind = 'on' }, @{ at = (D 1 '01:00'); kind = 'off' },
  @{ at = (D 1 '09:00'); kind = 'on' }, @{ at = (D 1 '12:30'); kind = 'off' }, @{ at = (D 1 '14:00'); kind = 'on' }, @{ at = (D 1 '14:00' 20); kind = 'on' }, @{ at = (D 1 '23:30'); kind = 'off' }
) | ConvertTo-Json); $env:STONY_FAKE_POWER_EVENTS = $pe
$hb = Join-Path $tmp 'beats.json'; W $hb (@((D 5 '09:00'), (D 5 '12:00'), (D 5 '20:30')) | ConvertTo-Json); $env:STONY_FAKE_HEARTBEATS = $hb
$rf = Join-Path $tmp 'run.json'; W $rf '{"run":{"OneDrive":"C:\\OD\\OneDrive.exe /background","Spotify":"C:\\Sp\\Spotify.exe"},"off":{},"signed":{"OneDrive":"Valid"}}'; $env:STONY_FAKE_RUNFILE = $rf
W (Join-Path $tmp 'Microsoft/Windows/Start Menu/Programs/Startup/Notes.lnk') 'x'
$env:STONY_FAKE_LOGON_TASKS = (@(@{ name = 'Updater'; path = '\'; date = (Get-Date).AddDays(-5).ToString('s'); command = 'C:\x\up.exe' }, @{ name = 'Ancienne'; path = '\'; date = '2024-01-01T10:00:00'; command = 'o.exe' }) | ConvertTo-Json -Compress)
$pf = Join-Path $tmp 'printers.json'; W $pf '[{"name":"HP LaserJet","default":true,"workOffline":true,"status":7,"error":9,"jobs":2,"virtual":false},{"name":"Canon MG","default":false,"workOffline":false,"status":3,"error":4,"jobs":0,"virtual":false},{"name":"Microsoft Print to PDF","default":false,"workOffline":false,"status":3,"error":2,"jobs":0,"virtual":true}]'; $env:STONY_FAKE_PRINTERSTATE = $pf
$pn = Join-Path $tmp 'pnp.json'; W $pn '[{"id":"USB\\1","name":"Souris Logitech","class":"Mouse"},{"id":"USB\\2","name":"Casque USB Jabra","class":"AudioEndpoint"}]'; $env:STONY_FAKE_PNP_PRESENT = $pn
$lf = Join-Path $tmp 'lic.json'; W $lf '{"status":1,"channel":"Volume:GVLK","grace":259200,"kms":"127.0.0.2","domain":false,"name":"Windows(R), Professional edition","partial":"8HVX7"}'; $env:STONY_FAKE_LICENSE = $lf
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
$us = (Api 'GET' '/api/usage' $null).json
T 'Temps allumé : jours découpés à minuit, veilles et doublons gérés' 'J-1 840 min, J-2 120 min, J-3 59 min' { $d = @($us.days); @{ ok = ($d.Count -eq 7 -and $d[5].minutes -eq 840 -and $d[4].minutes -eq 120 -and $d[3].minutes -eq 59 -and $d[4].last -eq '24:00' -and $d[5].first -eq '00:00' -and $d[5].last -eq '23:30'); actual = ($d | ForEach-Object { "$($_.date)=$($_.minutes) [$($_.first)-$($_.last)]" }) -join ' ' } }
T 'Temps allumé : arrêt sans « Arrêter », fin estimée au dernier signe de vie' 'J-5 : 240 + 60 min' { $d = @($us.days); @{ ok = ($d[1].minutes -eq 300 -and $us.estimated -eq 1 -and $us.note -match 'fin estimée'); actual = "J-5=$($d[1].minutes) estimées=$($us.estimated) : $($us.note)" } }
T 'Temps allumé : arrêt brutal non compté, semaine précédente, soirées tardives' 'lost=1, prev=120, late=2' { @{ ok = ($us.lost -eq 1 -and $us.prevWeekMinutes -eq 120 -and $us.lateDays -eq 2 -and $us.weekMinutes -eq 1319 -and $us.text -match '21 h 59 au total' -and $us.note -match 'arrêt brutal'); actual = "lost=$($us.lost) prev=$($us.prevWeekMinutes) late=$($us.lateDays) week=$($us.weekMinutes) : $($us.text)" } }
T 'Raccourcis : recherche en langage courant' 'luminosité → display, imprimante → printers, brightness → display' { $a = (Api 'GET' '/api/settings/links?q=r%C3%A9gler%20la%20luminosit%C3%A9' $null).json; $b = (Api 'GET' '/api/settings/links?q=mon%20imprimante' $null).json; $c = (Api 'GET' '/api/settings/links?q=brightness' $null).json; $e = (Api 'GET' '/api/settings/links' $null).json; @{ ok = ($a.items[0].key -eq 'display' -and $b.items[0].key -eq 'printers' -and $c.items[0].key -eq 'display' -and @($e.items).Count -eq 12 -and $e.total -ge 40); actual = "$($a.items[0].key) $($b.items[0].key) $($c.items[0].key) populaires=$(@($e.items).Count)/$($e.total)" } }
T 'Raccourcis : ouverture d''une page de la liste' 'ms-settings:bluetooth noté' { $r = Api 'POST' '/api/settings/open' @{ key = 'bluetooth' }; $log = Get-Content (Join-Path $tmp 'STONY AI/settings-opened.log') -Raw; @{ ok = ($r.code -eq 200 -and $r.json.ok -and $log -match 'ms-settings:bluetooth'); actual = "$($r.code) $($r.json.text)" } }
T 'Raccourcis : rien hors de la liste fermée' '400 pour cmd et une injection' { $a = Api 'POST' '/api/settings/open' @{ key = 'cmd' }; $b = Api 'POST' '/api/settings/open' @{ key = 'display; calc' }; $c = Api 'GET' '/api/settings/open' $null; $log = @(Get-Content (Join-Path $tmp 'STONY AI/settings-opened.log')); @{ ok = ($a.code -eq 400 -and $b.code -eq 400 -and $c.code -eq 405 -and $log.Count -eq 1); actual = "$($a.code) $($b.code) $($c.code) lignes=$($log.Count)" } }
$s1 = (Api 'GET' '/api/startup/dated' $null).json
T 'Démarrage daté : premier relevé (sans date) et dates réelles' 'OneDrive/Spotify sans date, Notes et Updater récents' { $i = @($s1.items); $od = @($i | Where-Object name -eq 'OneDrive')[0]; $up = @($i | Where-Object name -eq 'Updater')[0]; $old = @($i | Where-Object name -eq 'Ancienne')[0]; @{ ok = ($i.Count -eq 5 -and $od.initial -and -not $od.date -and $od.signed -eq $true -and $up.recent -and $up.dateKind -eq 'enregistré' -and -not $old.recent -and @($i | Where-Object { $_.name -eq 'Notes' -and $_.recent -and $_.dateKind -eq 'créé' }).Count -eq 1 -and $s1.recentCount -eq 2 -and $s1.firstScan); actual = "$($s1.recentCount) récents : " + (($i | ForEach-Object { "$($_.name):$($_.dateKind)" }) -join ', ') } }
W $rf '{"run":{"OneDrive":"C:\\OD\\OneDrive.exe /background","Coupons":"C:\\Users\\x\\coupons.exe"},"off":{},"signed":{"OneDrive":"Valid"}}'
$s2 = (Api 'GET' '/api/startup/dated' $null).json
T 'Démarrage daté : nouveau programme « vu le », retiré noté' 'Coupons vu aujourd''hui, Spotify retiré' { $c = @($s2.items | Where-Object name -eq 'Coupons')[0]; @{ ok = ($c -and $c.dateKind -eq 'vu' -and $c.recent -and $c.signed -eq $false -and $s2.recentCount -eq 3 -and @($s2.removed | Where-Object name -eq 'Spotify').Count -eq 1 -and $s2.items[0].name -eq 'Coupons' -and -not $s2.firstScan -and $s2.text -match '^3 programme'); actual = "$($c.dateKind) récents=$($s2.recentCount) retirés=$(($s2.removed | ForEach-Object name) -join ',') : $($s2.text)" } }
$dv = (Api 'GET' '/api/devices' $null).json
T 'Imprimantes : hors ligne et sans papier signalées, PDF ignorée' 'HP hors ligne (2 docs), Canon plus de papier' { $p = @($dv.printers); $hp = @($p | Where-Object name -eq 'HP LaserJet')[0]; $cn = @($p | Where-Object name -eq 'Canon MG')[0]; @{ ok = ($hp.state -eq 'Hors ligne' -and $hp.level -eq 'warn' -and $hp.jobs -eq 2 -and $hp.advice -match 'Débloquer' -and $cn.state -eq 'Plus de papier' -and $cn.level -eq 'warn' -and $p[-1].virtual -and $dv.level -eq 'warn' -and $dv.text -match '^2 imprimante\(s\) sur 2 à regarder'); actual = (($p | ForEach-Object { "$($_.name)=$($_.state)/$($_.level)" }) -join ', ') + " | $($dv.text)" } }
W $pn '[{"id":"USB\\1","name":"Souris Logitech","class":"Mouse"}]'
$dv2 = (Api 'GET' '/api/devices' $null).json
T 'Appareils : casque débranché repéré' 'Casque USB Jabra absent' { $a = @($dv2.absent); @{ ok = ($a.Count -eq 1 -and $a[0].name -eq 'Casque USB Jabra' -and $a[0].kind -match '^Son' -and $dv2.text -match '1 appareil\(s\) vu\(s\) branché'); actual = "$(($a | ForEach-Object { "$($_.name) ($($_.kind))" }) -join ', ') | $($dv2.text)" } }
$ac = (Api 'GET' '/api/activation' $null).json
T 'Activation : serveur KMS sur le PC même = danger' 'crit, KMSpico' { @{ ok = ($ac.level -eq 'crit' -and $ac.text -match 'serveur KMS installé sur ce PC' -and $ac.advice -match 'KMSpico'); actual = "$($ac.level) : $($ac.text)" } }
W $lf '{"status":1,"channel":"Volume:GVLK","grace":259200,"kms":"kms.example.net","domain":false,"name":"Windows Pro","partial":"8HVX7"}'; $ac2 = (Api 'GET' '/api/activation' $null).json
W $lf '{"status":1,"channel":"Retail","grace":0,"kms":"","domain":false,"name":"Windows Home","partial":"3V66T"}'; $ac3 = (Api 'GET' '/api/activation' $null).json
W $lf '{"status":5,"channel":"Retail","grace":43200,"kms":"","domain":false,"name":"Windows Home","partial":"3V66T"}'; $ac4 = (Api 'GET' '/api/activation' $null).json
W $lf '{"status":0,"channel":"OEM:DM","grace":0,"kms":"","domain":false,"name":"Windows Home","partial":"3V66T"}'; $ac5 = (Api 'GET' '/api/activation' $null).json
T 'Activation : KMS hors entreprise, Retail, période de grâce, non activé' 'warn, ok, warn 30 j, crit' { @{ ok = ($ac2.level -eq 'warn' -and $ac2.text -match '180 jour' -and $ac3.level -eq 'ok' -and $ac3.text -eq 'Windows est activé : clé achetée séparément (Retail).' -and $ac4.level -eq 'warn' -and $ac4.graceDays -eq 30 -and $ac5.level -eq 'crit' -and $ac5.advice -match 'Résoudre'); actual = "$($ac2.level) | $($ac3.text) | $($ac4.level) $($ac4.graceDays) | $($ac5.level)" } }

T 'Interface : cartes et anglais' '5 cartes, traductions' { $html = [string](Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ids = 'usage-card', 'activation-card', 'devices-card', 'settings-card', 'startnew-card'; @{ ok = (@($ids | Where-Object { $html.Contains("id=`"$_`"") }).Count -eq 5 -and $html.Contains('"Trouver un réglage Windows":"Find a Windows setting"') -and $html.Contains('"Hors ligne":"Offline"')); actual = (@($ids | Where-Object { $html.Contains("id=`"$_`"") }) -join ', ') } }
try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-237.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
