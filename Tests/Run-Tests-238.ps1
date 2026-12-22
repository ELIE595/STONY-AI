# Tests 2.38 : plan d'alimentation conseillé (avec accord, annulable), mode concentration (rétabli à la fin), OneDrive, place avant une grosse mise à jour, température.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-238.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-238-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47973; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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
function Big($p, [long]$len, [int]$age) { New-Item -ItemType Directory -Path (Split-Path $p -Parent) -Force | Out-Null; $fs = [IO.File]::Create($p); $fs.SetLength($len); $fs.Close(); if ($age) { (Get-Item $p).LastWriteTime = (Get-Date).AddDays(-$age) } }
$BAL = '381b4222-f694-41f0-9685-ff5bb260df2e'; $HI = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'; $SAV = 'a1841308-3541-4fab-bc81-f71556f20b4a'
$pwf = Join-Path $tmp 'power.txt'; W $pwf $HI; $env:STONY_FAKE_POWERFILE = $pwf
$env:STONY_FAKE_POWERLIST = (@(@{ guid = $BAL; name = 'Utilisation normale' }, @{ guid = $HI; name = 'Performances élevées' }, @{ guid = $SAV; name = 'Économie d''énergie' }) | ConvertTo-Json -Compress)
$env:STONY_HAS_BATTERY = '1'; $bf = Join-Path $tmp 'onbat.txt'; W $bf '1'; $env:STONY_ON_BATTERY_FILE = $bf
$tf = Join-Path $tmp 'toast.txt'; W $tf '1'; $env:STONY_FAKE_TOASTFILE = $tf
$od = Join-Path $tmp 'OneDrive'; Big (Join-Path $od 'Vidéos/vacances.mp4') 60MB 200; Big (Join-Path $od 'Docs/cloud.pdf') 5MB 300; Big (Join-Path $od 'Docs/pinned.docx') 70MB 300; Big (Join-Path $od 'recent.zip') 80MB 0; W (Join-Path $od 'notes.txt') 'bonjour'
$env:STONY_FAKE_OD_DIRS = $od; $env:STONY_FAKE_OD_ATTRS = '{"Docs/cloud.pdf":4194336,"Docs/pinned.docx":524320}'
$env:STONY_FAKE_UPGRADE = (@{ free = 12GB; total = 128GB; temp = 2GB; winold = 15GB; recycle = 50MB; wu = 3GB } | ConvertTo-Json -Compress)
Big (Join-Path $tmp 'Dl/ChromeSetup-old.exe') 150MB 60
$th = Join-Path $tmp 'thermal.json'; W $th '[{"name":"CPUZ","k10":3438},{"name":"TZ01","k10":3082}]'; $env:STONY_FAKE_THERMAL = $th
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





function PwNow { ([string](Get-Content $pwf -Raw)).Trim() }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
$p1 = (Api 'GET' '/api/power' $null).json
T 'Alimentation : Performances élevées sur batterie → conseil Utilisation normale' 'warn, recommandé équilibré, rien changé' { @{ ok = ($p1.level -eq 'warn' -and $p1.recommended -eq $BAL -and $p1.currentName -eq 'Performances élevées' -and $p1.text -match 'sur batterie' -and (PwNow) -eq $HI); actual = "$($p1.level) $($p1.recommendedName) : $($p1.reason)" } }
$a1 = Api 'POST' '/api/power/plan' @{ guid = $BAL }; $p2 = (Api 'GET' '/api/power' $null).json
T 'Alimentation : appliqué sur accord, annulable' 'plan équilibré, précédent noté' { @{ ok = ($a1.code -eq 200 -and (PwNow) -eq $BAL -and $a1.json.text -match 'annulable' -and $p2.prev.guid -eq $HI -and $p2.level -eq 'ok'); actual = "$($a1.json.text) | prev=$($p2.prev.name)" } }
$a2 = Api 'POST' '/api/power/plan' @{ guid = $HI; undo = $true }; $p3 = (Api 'GET' '/api/power' $null).json; $a3 = Api 'POST' '/api/power/plan' @{ guid = '11111111-2222-3333-4444-555555555555' }; $a4 = Api 'GET' '/api/power/plan' $null
T 'Alimentation : annulation, plan inconnu refusé' 'retour, 400, 405' { @{ ok = ($a2.code -eq 200 -and (PwNow) -eq $HI -and -not $p3.prev -and $a3.code -eq 400 -and $a4.code -eq 405 -and (PwNow) -eq $HI); actual = "$($a2.code) $(PwNow) $($a3.code) $($a4.code)" } }
W $bf '0'; W $pwf $SAV; $p4 = (Api 'GET' '/api/power' $null).json
T 'Alimentation : Économie d''énergie sur secteur → conseil' 'warn' { @{ ok = ($p4.level -eq 'warn' -and $p4.recommended -eq $BAL -and $p4.reason -match 'bride'); actual = "$($p4.level) : $($p4.reason)" } }
W $pwf $BAL
$f1 = Api 'POST' '/api/focus' @{ action = 'start'; minutes = 25; perf = $true }; $fs1 = (Api 'GET' '/api/focus' $null).json; $f2 = Api 'POST' '/api/focus' @{ action = 'start'; minutes = 25 }; $mq = (Api 'GET' '/api/maintenance' $null).json
T 'Concentration : notifications coupées, Performances sur secteur' 'toast=0, plan haut, actif' { @{ ok = ($f1.code -eq 200 -and ([string](Get-Content $tf -Raw)).Trim() -eq '0' -and (PwNow) -eq $HI -and $fs1.active -and $fs1.remaining -ge 24 -and $fs1.perf -and $f2.code -eq 400 -and $mq.quietUntil); actual = "$($f1.json.text) | restant=$($fs1.remaining) | 2e=$($f2.code) | calme=$($mq.quietUntil)" } }
$f3 = Api 'POST' '/api/focus' @{ action = 'stop' }; $fs2 = (Api 'GET' '/api/focus' $null).json; $mq2 = (Api 'GET' '/api/maintenance' $null).json
T 'Concentration : arrêt, tout rétabli' 'toast=1, plan équilibré, 1 séance' { @{ ok = ($f3.code -eq 200 -and ([string](Get-Content $tf -Raw)).Trim() -eq '1' -and (PwNow) -eq $BAL -and -not $fs2.active -and @($fs2.sessions).Count -eq 1 -and $f3.json.text -match 'rétablis' -and -not $mq2.quietUntil); actual = "$($f3.json.text) | calme=$($mq2.quietUntil)" } }
[void](Api 'POST' '/api/focus' @{ action = 'start'; minutes = 5 }); $ff = Join-Path $tmp 'STONY AI/focus.json'; $j = Get-Content $ff -Raw | ConvertFrom-Json; $j.until = (Get-Date).AddMinutes(-1).ToString('o'); [IO.File]::WriteAllText($ff, ($j | ConvertTo-Json -Compress))
$tk = (Api 'POST' '/api/maintenance/tick' @{}).json; $fs3 = (Api 'GET' '/api/focus' $null).json
T 'Concentration : fin automatique par les tâches de fond' 'rétabli, 2 séances' { @{ ok = (-not $fs3.active -and ([string](Get-Content $tf -Raw)).Trim() -eq '1' -and @($fs3.sessions).Count -eq 2 -and -not (Test-Path $ff) -and $tk.focus -match 'terminé'); actual = "focus=$($tk.focus)" } }
$o1 = (Api 'GET' '/api/onedrive' $null).json
T 'OneDrive : local / en ligne, gros fichier ancien repéré' 'vacances.mp4 seul candidat' { @{ ok = ($o1.ok -and $o1.cloudFiles -eq 1 -and $o1.cloudBytes -eq 5MB -and $o1.onDemand -and $o1.pinned -eq 1 -and @($o1.candidates).Count -eq 1 -and $o1.candidates[0].name -eq 'vacances.mp4' -and $o1.text -match '5 Mo seulement en ligne' -and $o1.advice -match 'Libérer'); actual = $o1.text } }
$s1 = Api 'POST' '/api/onedrive/show' @{ path = $o1.candidates[0].path }; $s2 = Api 'POST' '/api/onedrive/show' @{ path = (Join-Path $od 'recent.zip') }
T 'OneDrive : afficher seulement un fichier de l''analyse' '200 puis 400' { @{ ok = ($s1.code -eq 200 -and $s2.code -eq 400 -and (Get-Content (Join-Path $tmp 'STONY AI/explorer-opened.log') -Raw) -match 'vacances'); actual = "$($s1.code) $($s2.code)" } }
$u1 = (Api 'GET' '/api/upgrade-space' $null).json
T 'Grosse mise à jour : place manquante et pistes classées' 'warn, 8 Go manquants, Windows.old en tête' { $k = @($u1.items | ForEach-Object key); @{ ok = ($u1.level -eq 'warn' -and $u1.missing -eq 8GB -and ($k -join ',') -eq 'winold,wu,temp,installers' -and $u1.text -match 'Il manque environ 8,0 Go' -and $u1.text -match 'repéré 20 Go' -and $u1.items[1].action.id -eq 'cleanup_updates'); actual = "$($k -join ',') | $($u1.text)" } }
$t1 = (Api 'GET' '/api/temperature' $null).json
T 'Température : chaud signalé' 'warn ~70,6 °C' { @{ ok = ($t1.level -eq 'warn' -and $t1.current -gt 70 -and $t1.current -lt 71 -and @($t1.zones).Count -eq 2 -and $t1.text -match '°C'); actual = "$($t1.level) : $($t1.text)" } }
W $th '[{"name":"CPUZ","k10":3082}]'; $v = [math]::Round(3082 / 10 - 273.15, 1); $tfile = Join-Path $tmp 'STONY AI/temps.jsonl'; [IO.File]::WriteAllLines($tfile, @(1..6 | ForEach-Object { (@{ at = (Get-Date).AddMinutes(-10 * $_).ToString('o'); max = $v } | ConvertTo-Json -Compress) }))
$t2 = (Api 'GET' '/api/temperature' $null).json; Remove-Item $th; $t3 = (Api 'GET' '/api/temperature' $null).json
T 'Température : valeur figée repérée, absente dite honnêtement' 'info fixe, puis indisponible' { @{ ok = ($t2.fixed -and $t2.level -eq 'info' -and $t2.advice -match 'fixe' -and -not $t3.ok -and $t3.text -match 'ne donne pas'); actual = "$($t2.level) $($t2.fixed) | $($t3.text)" } }
T 'Interface : cartes et anglais' '5 cartes, traductions' { $html = [string](Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ids = 'power-card', 'focus-card', 'onedrive-card', 'upgrade-card', 'temp-card'; @{ ok = (@($ids | Where-Object { $html.Contains("id=`"$_`"") }).Count -eq 5 -and $html.Contains('"Mode concentration":"Focus mode"')); actual = (@($ids | Where-Object { $html.Contains("id=`"$_`"") }) -join ', ') } }
try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-238.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
