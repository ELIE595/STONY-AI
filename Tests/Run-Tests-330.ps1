# Tests 3.3.0 : action conseillée de l'accueil, raccourcis par question, mode simple.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-330.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-330-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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
$env:STONY_DESKTOP_DIR = (Join-Path $tmp 'Bureau'); New-Item -ItemType Directory -Path $env:STONY_DESKTOP_DIR -Force | Out-Null
$nsf = Join-Path $tmp 'netsteps.txt'; [IO.File]::WriteAllText($nsf, 'fail,ok,ok'); $env:STONY_FAKE_NETSTEPS = $nsf
$bxml = Join-Path $tmp 'battery.xml'
$hist = (0..5 | ForEach-Object { $d = (Get-Date).AddDays(-150 + 30 * $_); '<HistoryEntry StartDate="' + $d.AddDays(-7).ToString('s') + '" EndDate="' + $d.ToString('s') + '" DesignCapacity="50000" FullChargeCapacity="' + (46000 - 400 * $_) + '" CycleCount="' + (100 + 10 * $_) + '" />' }) -join ''
[IO.File]::WriteAllText($bxml, '<?xml version="1.0" encoding="utf-8"?><BatteryReport xmlns="http://schemas.microsoft.com/battery/2012"><Batteries><Battery><Id>TEST 1</Id><Manufacturer>SMP</Manufacturer><DesignCapacity>50000</DesignCapacity><FullChargeCapacity>44000</FullChargeCapacity><CycleCount>150</CycleCount></Battery></Batteries><History>' + $hist + '</History></BatteryReport>')
$env:STONY_FAKE_BATTERY_XML = $bxml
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
$na = $null; for ($k = 0; $k -lt 20 -and -not $na.title; $k++) { $na = (Api 'GET' '/api/next-action' $null).json; if (-not $na.title) { Start-Sleep -Seconds 2 } }
T 'Accueil : une action conseillée avec titre, niveau et bouton' 'title, level, page, button' { @{ ok = ($na.title -and $na.level -in 'ok', 'warn', 'crit' -and $na.page -in 'diag', 'sec', 'act' -and $na.button); actual = ($na | ConvertTo-Json -Compress) } }
T 'Accueil : un problème de stockage mène à la carte de l''espace disque' 'space-card si stockage' { @{ ok = (-not ([string]$na.title -like 'Stockage*') -or $na.card -eq 'space-card'); actual = "titre=$($na.title) carte=$($na.card)" } }
$html = [IO.File]::ReadAllText((Join-Path $root 'ui\index.html'))
T 'Accueil : 8 raccourcis « Que voulez-vous faire ? » vers des cartes existantes' '8 cibles présentes' { $tg = @([regex]::Matches($html, "goCard\('(\w+)','([\w-]+)'\)") | ForEach-Object { $_.Groups[2].Value } | Sort-Object -Unique); $missing = @($tg | Where-Object { $html -notmatch ('id="' + [regex]::Escape($_) + '"') }); @{ ok = ($tg.Count -ge 8 -and -not $missing.Count); actual = "cibles=$($tg.Count) absentes=$($missing -join ',')" } }
T 'Mode simple : pages techniques et réglages fins masqués' 'règle CSS + interrupteur' { @{ ok = ($html -match 'body\.simple nav button\[data-k="lab"\]' -and $html -match 'id="simple-mode"' -and $html -match 'class="grid g2 adv"'); actual = 'vérifié dans index.html' } }
T 'Accueil : cartes placées en tête' 'ordre 0' { @{ ok = ($html -match '#p-overview\.on>#next-card\{order:0\}' -and $html -match '#p-overview\.on>#quick-card\{order:0\}'); actual = 'vérifié dans index.html' } }
try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-330.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
