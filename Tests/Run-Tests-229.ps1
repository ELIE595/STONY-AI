# Tests 2.29 : comparaison mois par mois (données semées sur deux mois, moyennes quotidiennes, verdicts, rapport mensuel, réponse instantanée, anglais).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-229.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-229-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47964; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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

# --- Données semées : dernier mois complet (L) et le mois d'avant (M2) ---
$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$m0 = (Get-Date).Date.AddDays(1 - (Get-Date).Day); $L = $m0.AddMonths(-1); $M2 = $m0.AddMonths(-2)
$hsl = @(); $dml = @()
for ($i = 0; $i -lt 10; $i++) {
    $hsl += (@{ d = $L.AddDays($i).ToString('yyyy-MM-dd'); score = 90; crit = 0; warn = 1; problems = @() } | ConvertTo-Json -Compress)
    $hsl += (@{ d = $M2.AddDays($i).ToString('yyyy-MM-dd'); score = 70; crit = 1; warn = 0; problems = @() } | ConvertTo-Json -Compress)
    $dml += (@{ d = $L.AddDays($i).ToString('yyyy-MM-dd'); n = 600; cpu = 20; ram = 50; disk = 60; diskLast = 61 } | ConvertTo-Json -Compress)
    $dml += (@{ d = $M2.AddDays($i).ToString('yyyy-MM-dd'); n = 600; cpu = 40; ram = 52; disk = 55; diskLast = 56 } | ConvertTo-Json -Compress)
}
Set-Content (Join-Path $sd 'health-scores.jsonl') $hsl -Encoding UTF8; Set-Content (Join-Path $sd 'daily-metrics.jsonl') $dml -Encoding UTF8
$y = (Get-Date).Date.AddDays(-1); $y2 = (Get-Date).Date.AddDays(-2); $hl = @()
# Le 1er du mois, « hier » tombe dans le mois précédent semé : ses mesures reprennent alors les valeurs de ce mois pour ne pas fausser la comparaison (3.6.0).
$hc = if ($y.Month -eq $L.Month) { @{ cpu = 20; ram = 50; disk = 61 } } else { @{ cpu = 33; ram = 44; disk = 55 } }
for ($i = 0; $i -lt 70; $i++) { $hl += (@{ t = ([DateTimeOffset]$y.AddMinutes(60 + $i)).ToUnixTimeSeconds(); h = 1; cpu = $hc.cpu; ram = $hc.ram; disk = $hc.disk } | ConvertTo-Json -Compress) }
for ($i = 0; $i -lt 30; $i++) { $hl += (@{ t = ([DateTimeOffset]$y2.AddMinutes(60 + $i)).ToUnixTimeSeconds(); h = 1; cpu = 99; ram = 99; disk = 99 } | ConvertTo-Json -Compress) }
Set-Content (Join-Path $sd 'history.jsonl') $hl -Encoding UTF8
$log = @(@{ at = $L.AddDays(2).AddHours(10).ToString('o'); kind = 'Nettoyage'; text = 'x'; mb = 100; files = 3 }, @{ at = $L.AddDays(5).AddHours(10).ToString('o'); kind = 'Navigateurs'; text = 'x'; mb = 50; files = 0 }, @{ at = $M2.AddDays(3).AddHours(10).ToString('o'); kind = 'Nettoyage'; text = 'x'; mb = 30; files = 1 })
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $false; monthlyReport = $false; log = $log } | ConvertTo-Json -Depth 5))
$au = @(@{ at = $L.AddDays(3).AddHours(9).ToString('o'); action = 'Sauvegarde automatique'; status = 'Terminée'; detail = 'x' }, @{ at = $L.AddDays(8).AddHours(9).ToString('o'); action = 'Sauvegarde automatique'; status = 'À jour'; detail = 'x' }, @{ at = $M2.AddDays(8).AddHours(9).ToString('o'); action = 'Sauvegarde automatique'; status = 'Échec'; detail = 'x' }) | ForEach-Object { $_ | ConvertTo-Json -Compress }
Set-Content (Join-Path $sd 'audit.jsonl') $au -Encoding UTF8
Set-Content (Join-Path $sd 'repairs.jsonl') (@{ at = $L.AddDays(4).ToString('o'); id = 'dns'; title = 'x'; state = 'done' } | ConvertTo-Json -Compress) -Encoding UTF8
$env:STONY_REPORTS_DIR = (Join-Path $tmp 'Rapports')
$env:STONY_FAKE_CRASHLOG = (@($L.AddDays(6).AddHours(3).ToString('o'), $M2.AddDays(1).AddHours(3).ToString('o'), $M2.AddDays(2).AddHours(3).ToString('o'), $M2.AddDays(9).AddHours(3).ToString('o')) | ConvertTo-Json -Compress)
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




function Row($d, $key) { @($d.rows | Where-Object key -eq $key)[0] }
$c = (Api 'GET' '/api/compare?mode=last' $null).json
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Comparaison : périodes du dernier mois complet' 'L contre M2' { @{ ok = ($c.ok -and $c.mode -eq 'last' -and $c.current.from -eq $L.ToString('yyyy-MM-dd') -and $c.current.to -eq $m0.ToString('yyyy-MM-dd') -and $c.previous.from -eq $M2.ToString('yyyy-MM-dd')); actual = "$($c.current.from)→$($c.current.to) / $($c.previous.from)→$($c.previous.to)" } }
T 'Comparaison : santé en hausse' '70 → 90, Mieux' { $r = Row $c 'health'; @{ ok = ($r.prev -eq 70 -and $r.cur -eq 90 -and $r.delta -eq 20 -and $r.verdict -eq 'better'); actual = "$($r.prev)→$($r.cur) $($r.verdict)" } }
T 'Comparaison : processeur moins chargé, mémoire stable' 'cpu better, ram stable' { $a = Row $c 'cpu'; $b = Row $c 'ram'; @{ ok = ($a.prev -eq 40 -and $a.cur -eq 20 -and $a.verdict -eq 'better' -and $b.verdict -eq 'stable' -and $b.delta -eq -2); actual = "cpu $($a.prev)→$($a.cur) $($a.verdict) ; ram $($b.delta) $($b.verdict)" } }
T 'Comparaison : disque plus rempli' '56 → 61, Moins bien' { $r = Row $c 'disk'; @{ ok = ($r.prev -eq 56 -and $r.cur -eq 61 -and $r.verdict -eq 'worse'); actual = "$($r.prev)→$($r.cur) $($r.verdict)" } }
T 'Comparaison : plantages, sauvegardes, entretien, réparations' '3→1, 0→2, 30→150 Mo, 0→1' { $cr = Row $c 'crash'; $bk = Row $c 'backup'; $fr = Row $c 'freed'; $mt = Row $c 'maint'; $rp = Row $c 'repair'; @{ ok = ($cr.prev -eq 3 -and $cr.cur -eq 1 -and $cr.verdict -eq 'better' -and $bk.prev -eq 0 -and $bk.cur -eq 2 -and $bk.verdict -eq 'better' -and $fr.prev -eq 30 -and $fr.cur -eq 150 -and $fr.verdict -eq 'info' -and $mt.cur -eq 2 -and $mt.prev -eq 1 -and $rp.cur -eq 1 -and $rp.prev -eq 0); actual = "crash $($cr.prev)→$($cr.cur) ; backup $($bk.prev)→$($bk.cur) ; Mo $($fr.prev)→$($fr.cur) ; entretien $($mt.prev)→$($mt.cur) ; réparations $($rp.prev)→$($rp.cur)" } }
T 'Comparaison : résumé en clair' 'Mieux… Moins bien : disque' { @{ ok = ($c.summary -match '^Mieux : santé en hausse \(70 → 90/100\), processeur moins chargé \(40 → 20 %\), moins de plantages \(3 → 1\), plus de sauvegardes \(0 → 2\)\. Moins bien : disque plus rempli \(56 → 61 %\)\.$'); actual = $c.summary } }
T 'Moyennes quotidiennes tirées de l''historique' 'hier gardé (70 mesures), avant-hier ignoré (30)' { $dm = @(Get-Content (Join-Path $sd 'daily-metrics.jsonl') | ForEach-Object { $_ | ConvertFrom-Json }); $yd = @($dm | Where-Object d -eq $y.ToString('yyyy-MM-dd')); $y2d = @($dm | Where-Object d -eq $y2.ToString('yyyy-MM-dd')); @{ ok = ($yd.Count -eq 1 -and $yd[0].cpu -eq $hc.cpu -and $yd[0].n -eq 70 -and $y2d.Count -eq 0); actual = "hier=$($yd.Count) cpu=$($yd[0].cpu) n=$($yd[0].n) avant-hier=$($y2d.Count)" } }
T 'Moyennes quotidiennes : pas de doublon' 'une seule ligne par jour' { Api 'GET' '/api/compare?mode=last' $null | Out-Null; $dm = @(Get-Content (Join-Path $sd 'daily-metrics.jsonl') | ForEach-Object { $_ | ConvertFrom-Json }); $dup = @($dm | Group-Object d | Where-Object Count -gt 1); @{ ok = ($dup.Count -eq 0); actual = "$($dup.Count) jour(s) en double" } }
$cc = (Api 'GET' '/api/compare?mode=current' $null).json
T 'Mois en cours : même période, données manquantes honnêtes' 'pas assez de données pour la santé' { $r = Row $cc 'health'; @{ ok = ($cc.ok -and $cc.mode -eq 'current' -and $cc.current.from -eq $m0.ToString('yyyy-MM-dd') -and [datetime]$cc.previous.to -le $m0 -and $r.verdict -eq 'na' -and $cc.period -match 'même période (de |d'')'); actual = "$($cc.period) ; santé=$($r.verdict)" } }
T 'Réponse instantanée : mieux que le mois dernier ?' 'résumé du mois' { $q = (Api 'POST' '/api/quick' @{ q = 'mon pc va mieux que le mois dernier ?' }).json.answer; @{ ok = ($q -match '^Ce mois-ci \(du 1er au'); actual = [string]$q } }
T 'Rapport mensuel : section de comparaison' 'Comparé au mois précédent' { $env:STONY_REPORTS_DIR | Out-Null; $r = (Api 'POST' '/api/report/html' @{ kind = 'month' }).json; $h = if ($r.path -and (Test-Path $r.path)) { [Net.WebUtility]::HtmlDecode((Get-Content $r.path -Raw)) } else { "" }; @{ ok = ($r.ok -and $h.Contains('Comparé au mois précédent') -and $h.Contains('Santé du PC (sur 100)') -and $h.Contains('Moins bien')); actual = "ok=$($r.ok) section=$($h.Contains('Comparé au mois précédent')) $($r.error)" } }
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
T 'Interface : carte de comparaison et anglais' 'marqueurs' { @{ ok = ($html.Contains('id="compare-card"') -and $html.Contains("loadCompare()") -and $html.Contains('"Ce mois-ci comparé au mois dernier":"This month compared with last month"') -and $html.Contains('"Santé du PC (sur 100)":"PC health (out of 100)"')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-229.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
