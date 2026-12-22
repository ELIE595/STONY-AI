# Tests 3.0 : activité et progrès, notifications (historique, résumé du jour), disque prédictif, message d'erreur expliqué, bilan simple, restauration guidée, résumé de la semaine (IA locale ou sans IA), première utilisation.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-300.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-300-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47976; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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
$env:STONY_TEST_ONBOARD = '1'; $env:STONY_REPORTS_DIR = Join-Path $tmp 'Rapports'
$dr = Join-Path $tmp 'diskrel.json'; W $dr '[{"id":"S1|Samsung SSD 870","name":"Samsung SSD 870","media":"SSD","health":"Healthy","predict":false,"wear":62,"readErr":0,"temp":38,"hours":9000}]'; $env:STONY_FAKE_DISKREL = $dr
$old = @{ at = (Get-Date).AddDays(-30).ToString('o'); disks = @(@{ id = 'S1|Samsung SSD 870'; wear = 52; readErr = 0 }) } | ConvertTo-Json -Depth 4 -Compress
W (Join-Path $tmp 'STONY AI/disk-rel.jsonl') $old
$rs = Join-Path $tmp 'restore.json'; W $rs (@(@{ at = (Get-Date).AddDays(-3).ToString('o'); description = 'Installed Zoom'; type = 0 }, @{ at = (Get-Date).AddDays(-20).ToString('o'); description = 'Windows Update'; type = 12 }) | ConvertTo-Json); $env:STONY_FAKE_RESTORE = $rs
W (Join-Path $tmp 'STONY AI/settings.json') ('{"provider":"lmstudio","lmstudioUrl":"http://127.0.0.1:' + $lmPort + '","lmModel":"qwen2.5-7b-instruct"}')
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





function AlertLines { $f = Join-Path $tmp 'STONY AI/alerts.jsonl'; if (Test-Path $f) { @(Get-Content $f | ForEach-Object { $_ | ConvertFrom-Json }) } else { @() } }
function WaitAlert($rx, [int]$sec = 30) { for ($i = 0; $i -lt $sec; $i++) { $x = @(AlertLines | Where-Object { $_.title -match $rx }); if ($x.Count) { return $x }; Start-Sleep -Seconds 1 }; @() }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
$ob0 = (Api 'GET' '/api/onboarding' $null).json; $a0 = (Api 'GET' '/api/activity' $null).json
T 'Première utilisation : proposée au premier lancement' 'done=false, entretien arrêté' { @{ ok = (-not $ob0.done -and -not @($a0.jobs | Where-Object key -eq 'maint')[0].on); actual = "done=$($ob0.done)" } }
$ob1 = Api 'POST' '/api/onboarding' @{ maintenance = $true; digest = $true }; $ob2 = (Api 'GET' '/api/onboarding' $null).json; $a1 = (Api 'GET' '/api/activity' $null).json; $al1 = (Api 'GET' '/api/notifications' $null).json
T 'Première utilisation : 3 réponses appliquées' 'entretien actif, notifications regroupées' { $mj = @($a1.jobs | Where-Object key -eq 'maint')[0]; $nj = @($a1.jobs | Where-Object key -eq 'notif')[0]; @{ ok = ($ob1.code -eq 200 -and $ob2.done -and $mj.on -and $al1.digest -and $nj.text -match 'un seul résumé par jour'); actual = "$($mj.on) | $($nj.text)" } }
T 'Activité : ce que STONY AI gère, avec la page à ouvrir' '8 tâches, compteurs' { $k = @($a1.jobs | ForEach-Object key); @{ ok = ($k.Count -eq 8 -and ($k -join ',') -eq 'maint,backup,autofix,live,background,remind,notif,quiet' -and $a1.activeCount -ge 4 -and @($a1.timeline).Count -ge 1 -and @($a1.tiles).Count -ge 4); actual = "$($k -join ',') actives=$($a1.activeCount) journal=$(@($a1.timeline).Count)" } }
$hh = (Get-Date).Hour; if ($hh -le 21) { [void](Api 'POST' '/api/notifications' @{ hour = $hh + 1 }) }
[void](Api 'POST' '/api/notifications/test' @{}); [void](Api 'POST' '/api/notifications/test' @{ normal = $true })
$t1 = @(WaitAlert 'essai'); Start-Sleep -Seconds 2; $lines = @(AlertLines)
T 'Notifications : historique gardé, essai montré, autre alerte gardée pour le résumé' 'test montré, essai normal gardé' { $tt = @($lines | Where-Object { $_.id -like 'test-*' }); $nn = @($lines | Where-Object { $_.id -like 'essai-*' }); $st = (Api 'GET' '/api/notifications' $null).json; @{ ok = ($tt.Count -eq 1 -and -not $tt[0].held -and $nn.Count -eq 1 -and $nn[0].held -and ($st.pending -ge 1 -or $hh -gt 21) -and @($st.items | Where-Object { $_.title -match 'essai' }).Count -eq 2); actual = "test held=$($tt[0].held) normal held=$($nn[0].held) attente=$($st.pending)" } }
$h = (Get-Date).Hour
if ($h -ge 6 -and $h -le 22) { [void](Api 'POST' '/api/notifications' @{ hour = $h }); $dg = @(WaitAlert 'information\(s\) aujourd') }
T 'Notifications : un seul résumé à l''heure choisie' 'résumé envoyé, plus rien en attente' { if ($h -lt 6 -or $h -gt 22) { return @{ ok = $true; actual = 'heure hors plage, non testé' } }; $st = (Api 'GET' '/api/notifications' $null).json; @{ ok = ($dg.Count -eq 1 -and $dg[0].kind -eq 'digest' -and $st.pending -eq 0 -and $dg[0].title -match '^STONY AI : \d+ information'); actual = "$($dg[0].title) | attente=$($st.pending)" } }
[void](Api 'POST' '/api/notifications' @{ digest = $false })
$dp = (Api 'GET' '/api/disk/predict' $null).json
T 'Disque : usure qui accélère → mois restants et conseil de sauvegarde' 'warn, ~11 mois' { $d = $dp.disks[0]; @{ ok = ($dp.level -eq 'warn' -and $d.monthsLeft -eq 3 -and $d.compared -and $d.why -match 'usure complète dans environ 3 mois' -and $dp.advice -match 'sauvegarde' -and $dp.backup -match 'Aucune sauvegarde'); actual = "$($dp.level) $($d.monthsLeft) mois : $($d.why)" } }
W $dr '[{"id":"S1|Samsung SSD 870","name":"Samsung SSD 870","media":"SSD","health":"Warning","predict":true,"wear":62,"readErr":4,"temp":38,"hours":9000}]'; $dp2 = (Api 'GET' '/api/disk/predict' $null).json
T 'Disque : panne annoncée par SMART = danger' 'crit, erreurs de lecture' { @{ ok = ($dp2.level -eq 'crit' -and $dp2.disks[0].why -match 'SMART' -and $dp2.disks[0].why -match '4 nouvelle' -and $dp2.advice -match 'aujourd'); actual = "$($dp2.level) : $($dp2.disks[0].why)" } }
$e1 = (Api 'POST' '/api/error/explain' @{ text = "Le programme ne peut pas démarrer car MSVCP140.dll est introuvable sur votre ordinateur. Code 0x80070005" }).json; $e2 = Api 'POST' '/api/error/explain' @{ text = '  ' }; $e3 = (Api 'POST' '/api/error/explain' @{ text = 'blablabla rien de connu' }).json
T 'Message d''erreur : code et phrases reconnus, en FR et EN' 'DLL + accès refusé + code' { $k = @($e1.found | ForEach-Object { $_.fr[0] }); @{ ok = ($e1.known -and ($e1.codes -contains '0x80070005') -and @($e1.found | Where-Object { $_.kind -eq 'code' }).Count -eq 1 -and ($k -join '|') -match 'DLL' -and ($k -join '|') -match 'Accès refusé' -and @($e1.found | Where-Object { $_.en })[0].en[0] -match 'missing' -and $e2.code -eq 400 -and -not $e3.known); actual = ($k -join ' | ') } }
$srr = Api 'POST' '/api/report/simple' @{}; $sr = $srr.json
T 'Bilan simple pour un proche : page lisible créée' 'fichier HTML, conseils, pas de jargon' { $html = Get-Content -LiteralPath $sr.path -Raw; @{ ok = ($sr.ok -and (Test-Path $sr.path) -and $html -match 'Les fichiers sont-ils sauvegardés' -and $html -match 'sauvegarde automatique' -and $html -notmatch 'TOKEN|C:\\Users'); actual = "$($sr.name) | $($sr.verdict)" } }
$rp = (Api 'GET' '/api/restore' $null).json; $ro = Api 'POST' '/api/restore' @{}
T 'Restauration : points listés, assistant Windows ouvert sur demande' '2 points, 3 jours' { @{ ok = ($rp.readable -and @($rp.points).Count -eq 2 -and $rp.newestDays -eq 3 -and $rp.points[0].kind -eq 'Installation d''un programme' -and $ro.code -eq 200 -and (Test-Path (Join-Path $tmp 'STONY AI/rstrui.log'))); actual = $rp.text } }
$w0 = (Api 'GET' '/api/weekly-summary' $null).json; $w1 = (Api 'GET' '/api/weekly-summary?ai=1' $null).json
T 'Résumé de la semaine : sans IA, puis écrit par l''IA locale' 'auto puis local' { $lg = Get-Content $lmLog -Raw -ErrorAction SilentlyContinue; @{ ok = ($w0.source -eq 'auto' -and $w0.text -match 'STONY AI a fait' -and $w1.source -eq 'local' -and $w1.text -match 'LM Studio' -and $lg -match 'ne connaît rien'); actual = "$($w0.source) / $($w1.source) : $($w1.text)" } }
T 'Interface : pages Activité et Guide, première utilisation' 'marqueurs présents' { $html = [string](Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ids = 'p-activity', 'p-guide', 'alerts-card', 'onboard', 'howto-q', 'err-text', 'diskp-card', 'restore-card', 'wsum-card', 'accent-row'; $miss = @($ids | Where-Object { -not $html.Contains("id=`"$_`"") }); @{ ok = (-not $miss.Count); actual = "manquants=$($miss -join ',')" } }
try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-300.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
