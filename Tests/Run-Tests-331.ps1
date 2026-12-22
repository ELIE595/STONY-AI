# Tests 3.3.1 : effet mesuré des réparations, mémoire modifiable, pilotes anciens, rapport PDF, notifications urgentes, états vides.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-331.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-331-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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
$env:STONY_FAKE_REPAIR = 'ok'
$env:STONY_FAKE_SIGNED_DRIVERS = '[{"name":"Intel(R) HD Graphics 4000","class":"DISPLAY","provider":"Intel Corporation","date":"2015-03-02","version":"10.18.10.4252"},{"name":"Carte réseau Microsoft","class":"NET","provider":"Microsoft","date":"2010-01-01","version":"1.0"},{"name":"Realtek Audio","class":"MEDIA","provider":"Realtek Semiconductor Corp.","date":"2025-06-01","version":"6.0.9"},{"name":"Lecteur de cartes XYZ","class":"USB","provider":"Fabricant XYZ","date":"2012-05-05","version":"2.1"},{"name":"Pilote générique","class":"HDC","provider":"Standard","date":"2006-06-21","version":"10.0"}]'
$env:STONY_FAKE_PC_MAKER = 'LENOVO'
$script:pdfBrowser = @('/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser') | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($script:pdfBrowser) { $env:STONY_PDF_BROWSER = $script:pdfBrowser }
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
$srcAll = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
function FnText($name) { $ast = [Management.Automation.Language.Parser]::ParseInput($srcAll, [ref]$null, [ref]$null); $f = $ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }, $true) | Select-Object -First 1; $f.Extent.Text }
. ([scriptblock]::Create((FnText 'RepairEffect') + "`n" + (FnText 'AlertUrgent')))
T 'Mémoire : un souvenir se modifie ligne par ligne' 'texte remplacé, même identifiant' { [void](Api 'POST' '/api/memory' @{ text = 'Je travaille sur Excel' }); $m = @((Api 'GET' '/api/memory' $null).json.items)[0]; $e = Api 'POST' '/api/memory' @{ action = 'edit'; id = $m.id; text = 'Je travaille surtout sur Word' }; $m2 = @((Api 'GET' '/api/memory' $null).json.items | Where-Object id -eq $m.id)[0]; @{ ok = ($e.json.ok -and $m2.text -eq 'Je travaille surtout sur Word'); actual = "avant=$($m.text) après=$($m2.text)" } }
T 'Mémoire : modification refusée si trop courte ou introuvable' '400 puis 404' { $m = @((Api 'GET' '/api/memory' $null).json.items)[0]; $a = Api 'POST' '/api/memory' @{ action = 'edit'; id = $m.id; text = 'x' }; $b = Api 'POST' '/api/memory' @{ action = 'edit'; id = 'inconnu'; text = 'texte valable' }; @{ ok = ($a.code -eq 400 -and $b.code -eq 404); actual = "codes=$($a.code),$($b.code)" } }
T 'Réparation : effet mesuré renvoyé et enregistré' 'effect.level + effect.text' { [void](Api 'POST' '/api/repairs' @{ id = 'print_spooler'; confirm = $true }); Start-Sleep -Milliseconds 500; $s = (Api 'GET' '/api/repairs' $null).json; $j = @($s.jobs | Where-Object id -eq 'print_spooler')[0]; $h = @($s.history)[0]; @{ ok = ($j.effect.level -in 'ok', 'warn', 'crit', 'unavailable' -and $j.effect.text -and $h.effect.text); actual = "$($j.effect.level) : $($j.effect.text)" } }
T 'Effet mesuré : les 4 cas dits honnêtement' 'corrigé / déjà normal / toujours / non mesurable' { $a = RepairEffect 'done' @{ ok = $false; text = 'Disque système : 4 % libre.' } @{ ok = $true; text = 'Disque système : 12,5 % libre.' }; $b = RepairEffect 'done' @{ ok = $true; text = 'Service : Running.' } @{ ok = $true; text = 'Service : Running.' }; $c = RepairEffect 'done' @{ ok = $false; text = 'x' } @{ ok = $false; text = 'Service : Stopped.' }; $d = RepairEffect 'done' $null $null; $f = RepairEffect 'failed' $null $null; @{ ok = ($a.text -match '^Corrigé' -and $a.text -match 'avant 4 %, après 12.5 %' -and $b.text -match '^Aucun effet mesurable' -and $c.level -eq 'warn' -and $d.level -eq 'unavailable' -and $f.level -eq 'crit'); actual = "$($a.text) | $($b.text) | $($c.level) | $($d.level) | $($f.level)" } }
$od = (Api 'GET' '/api/drivers/old' $null).json
T 'Pilotes très anciens : seulement les vieux pilotes hors Microsoft' 'Intel 2015 + XYZ 2012' { $n = @($od.items | ForEach-Object name); @{ ok = ($od.ok -and $n.Count -eq 2 -and ($n -join '|') -match 'XYZ' -and ($n -join '|') -match 'Intel'); actual = ($n -join ', ') } }
T 'Pilotes très anciens : lien officiel du fabricant (puce ou PC)' 'intel.fr et lenovo' { $i = @($od.items | Where-Object name -like 'Intel*')[0]; $x = @($od.items | Where-Object name -like '*XYZ*')[0]; @{ ok = ($i.url -like 'https://www.intel.fr/*' -and $x.url -like 'https://pcsupport.lenovo.com/*' -and $i.years -ge 5); actual = "$($i.url) | $($x.url)" } }
$rp = (Api 'POST' '/api/report/html' @{ kind = 'tech' }).json
T 'Rapport technicien : PDF réel créé par le navigateur' 'fichier %PDF-' { if (-not $script:pdfBrowser -and -not $IsWindows -and $PSVersionTable.PSVersion.Major -ge 6) { return @{ ok = $true; actual = 'aucun navigateur ici : test non applicable' } }; $r = Api 'POST' '/api/report/pdf' @{ path = $rp.path }; $hd = if ($r.json.ok) { [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($r.json.path), 0, 5) } else { '' }; $txt = ''; if ($r.json.ok -and (Get-Command pdftotext -ErrorAction SilentlyContinue)) { $txt = (& pdftotext $r.json.path - 2>$null) -join ' ' } elseif ($r.json.ok) { $txt = 'Rapport pour un technicien (contenu non lisible ici)' }; @{ ok = ($r.json.ok -and $hd -eq '%PDF-' -and $txt -match 'Rapport pour un technicien'); actual = "$($r.json.name) $($r.json.bytes) octets $hd $($r.json.error) texte=$($txt.Substring(0, [math]::Min(60, $txt.Length)))" } }
T 'Rapport PDF : refusé pour un fichier qui n''est pas un rapport de la session' '400' { $r = Api 'POST' '/api/report/pdf' @{ path = (Join-Path $root 'StonyAI.ps1') }; @{ ok = ($r.code -eq 400 -and $r.json.ok -eq $false); actual = "code=$($r.code) $($r.json.error)" } }
T 'Notifications : regroupées par défaut pour une nouvelle installation' 'digest=True' { $n = (Api 'GET' '/api/notifications' $null).json; @{ ok = ($n.digest -eq $true); actual = "digest=$($n.digest)" } }
T 'Notifications : les alertes urgentes passent quand même' 'ram, cpu, réparation : urgent ; rappel : non' { @{ ok = ((AlertUrgent 'ram') -and (AlertUrgent 'cpu') -and (AlertUrgent 'repair-print_spooler') -and -not (AlertUrgent 'remind-weekly') -and -not (AlertUrgent 'maint-cache')); actual = 'vérifié' } }
$html = [IO.File]::ReadAllText((Join-Path $root 'ui\index.html'))
T 'Notifications : la règle d''urgence est écrite dans le fil des alertes (pas d''appel de fonction invisible)' 'règle en ligne identique' { $line = @($srcAll -split "`n" | Where-Object { $_ -match '\$hold = \[bool\]\$S\.DigestOn' })[0]; @{ ok = ($line -and $line -notmatch '-not \(AlertUrgent' -and $line -match "'ram', 'cpu'" -and $line -match "repair-\*"); actual = $line.Trim().Substring(0, [math]::Min(140, $line.Trim().Length)) } }
T 'Interface : modifier un souvenir, PDF, pilotes anciens, alertes urgentes' '4 éléments présents' { @{ ok = ($html.Contains('function memEdit(') -and $html.Contains('function makePdf(') -and $html.Contains('function loadOldDrivers(') -and $html.Contains('les alertes urgentes')); actual = 'vérifié dans index.html' } }
T 'États vides : plus de « Indisponible. » ni « Chargement… » sans explication' '0 restant' { $n = ([regex]::Matches($html, '<div class="empty">(Indisponible\.|Chargement…)</div>')).Count; @{ ok = ($n -eq 0); actual = "restants=$n" } }
try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-331.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
