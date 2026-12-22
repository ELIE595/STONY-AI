# Tests 2.28 : textes du service traduits en anglais (couverture mesurée sur les vraies réponses du service).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-228.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-228-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47963; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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



$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
function JsJson($name) { $i = $html.IndexOf("const $name="); if ($i -lt 0) { return $null }; $i += $name.Length + 7; $j = $html.IndexOf("`n", $i); $txt = $html.Substring($i, $j - $i).TrimEnd(';'); $k = $txt.IndexOf('.map('); if ($k -gt 0) { $txt = $txt.Substring(0, $k) }; $txt | ConvertFrom-Json }
function JsDict($name) { $h = New-Object Collections.Hashtable ([StringComparer]::Ordinal); $i = $html.IndexOf("const $name="); $j = $html.IndexOf("`n", $i); $line = $html.Substring($i, $j - $i); foreach ($m in [regex]::Matches($line, '"((?:[^"\\]|\\.)*)":"((?:[^"\\]|\\.)*)"')) { $h[[regex]::Unescape($m.Groups[1].Value)] = [regex]::Unescape($m.Groups[2].Value) }; $h }
$UI = JsDict 'EN_UI'; $BE = JsDict 'EN_BE'
$PFX = @($UI.Keys | Where-Object { $_ -match '[:«]$' } | Sort-Object Length -Descending)
$RX = @(JsJson 'EN_BE_R' | ForEach-Object { , @([regex]::new([string]$_[0]), [string]$_[1]) })
$SUBD = New-Object Collections.Hashtable ([StringComparer]::Ordinal); foreach ($k in $UI.Keys) { if ($k.Length -ge 20) { $SUBD[$k] = $UI[$k] } }; foreach ($k in $BE.Keys) { $SUBD[$k] = $BE[$k] }
$SUB = @($SUBD.Keys | Where-Object { $_.Length -ge 14 } | Sort-Object Length -Descending)
function Tr([string]$t) {
    $k = ($t -replace '\s+', ' ').Trim(); if (-not $k) { return $k }
    if ($UI.ContainsKey($k)) { return $UI[$k] }; if ($BE.ContainsKey($k)) { return $BE[$k] }
    $v = $k; foreach ($p in $PFX) { if ($v.Length -gt $p.Length -and $v.StartsWith($p, [StringComparison]::Ordinal)) { $v = $UI[$p] + $v.Substring($p.Length); break } }
    foreach ($s in $SUB) { if ($v.Contains($s)) { $v = $v.Replace($s, $SUBD[$s]) } }
    foreach ($r in $RX) { $v = $r[0].Replace($v, $r[1]) }; $v
}
$frRx = [regex]'(?i)[éèêàùçôû]|\b(le|la|les|des|du|une|est|pour|avec|dans|vous|votre|aucun|aucune|rien|pas)\b'
function Cover($label, $texts, [int]$min) {
    $fr = @($texts | Where-Object { $_ -and $frRx.IsMatch([string]$_) } | Select-Object -Unique)
    $left = @($fr | Where-Object { $tr = [string](Tr ([string]$_)); $tr = $tr -replace '\b\d{1,2} (janvier|février|mars|avril|mai|juin|juillet|août|septembre|octobre|novembre|décembre)\b', ''; $frRx.IsMatch($tr) })
    $pct = if ($fr.Count) { [math]::Round(100 * ($fr.Count - $left.Count) / $fr.Count) } else { 100 }
    T "Anglais : $label ($min % mini)" "$min %" { @{ ok = ($fr.Count -gt 0 -and $pct -ge $min); actual = "$pct % de $($fr.Count) textes" + $(if ($left.Count) { ' ; reste : ' + (($left | Select-Object -First 2) -join ' | ').Substring(0, [math]::Min(160, (($left | Select-Object -First 2) -join ' | ').Length)) } else { '' }) } }.GetNewClosure()
}
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Dictionnaires chargés' 'UI + service + modèles' { @{ ok = ($UI.Count -ge 800 -and $BE.Count -ge 600 -and $RX.Count -ge 150); actual = "UI=$($UI.Count) service=$($BE.Count) modeles=$($RX.Count)" } }
T 'Traduction : exemples réels' 'phrases attendues' { $a = Tr 'Disque système à 63 %, il se remplit d''environ 0,4 point(s) par jour : plein dans environ 92 jour(s) à ce rythme (tendance sur 14 jours, estimation).'; $b = Tr 'Échec : Ollama ne repond pas. Lancez Ollama puis reessayez.'; $c = Tr 'Mémoire vive : 71 % utilisée (mesure de la dernière minute).'; @{ ok = ($a -eq 'System disk at 63 %, filling up by about 0,4 point(s) per day: full in about 92 day(s) at this rate (trend over 14 days, estimate).' -and $b -eq 'Failed: Ollama is not responding. Start Ollama, then try again.' -and $c -eq 'Memory: 71 % used (measurement of the last minute).'); actual = "$a / $b / $c" } }
T 'Traduction : texte libre non modifié' 'inchangé' { $t = 'Bonjour, ma cousine arrive demain'; @{ ok = ((Tr $t) -eq $t); actual = (Tr $t) } }
$st = (Api 'GET' '/api/selftest' $null).json
Cover 'auto-test' (@($st.items | ForEach-Object { $_.label; $_.detail; $_.fix }) + $st.summary) 90
T 'Anglais : tous les titres de l''auto-test' 'aucun titre resté en français' { $lab = @($st.items | ForEach-Object { [string]$_.label } | Where-Object { $_ -ne 'Smart App Control' }); $left = @($lab | Where-Object { (Tr $_) -eq $_ }); @{ ok = ($lab.Count -ge 8 -and $left.Count -eq 0); actual = "$($lab.Count) titres, restés : $($left -join ', ')" } }
$ck = $null; for ($w = 0; $w -lt 40; $w++) { $ck = (Api 'GET' '/api/checks' $null).json; if (@($ck.checks).Count -gt 0) { break }; Start-Sleep -Seconds 2 }
T 'Anglais : noms des contrôles du Diagnostic' 'tous traduits' { $nm = @(@($ck.checks) + @($ck) | Where-Object { $_.title } | ForEach-Object { [string]$_.title } | Select-Object -Unique); $left = @($nm | Where-Object { (Tr $_) -eq $_ -and $_ -match '[a-zà-ÿ]{3}' -and $_ -notmatch '^(Windows Update|Microsoft Defender|BitLocker|SMART|DNS|Smart App Control)$' }); @{ ok = ($nm.Count -ge 5 -and $left.Count -eq 0); actual = "$($nm.Count) contrôles, restés : $($left -join ', ')" } }
$sec = (Api 'GET' '/api/security/score' $null).json
Cover 'score de sécurité' (@($sec.items | ForEach-Object { $_.label; $_.detail; $_.advice; $_.fix }) + $sec.note) 90
Cover 'questions suggérées' @((Api 'GET' '/api/suggestions' $null).json.items) 100
$pv = (Api 'GET' '/api/privacy' $null).text; $pvt = @([regex]::Matches($pv, '"(?:detail|label|title|what|note|text|where)":"((?:[^"\\]|\\.)*)"') | ForEach-Object { [regex]::Unescape($_.Groups[1].Value) })
Cover 'confidentialité' $pvt 90
$tl = (Api 'GET' '/api/tools' $null).text; $tlt = @([regex]::Matches($tl, '"(?:description|title|risk|effect|condition|summary)":"((?:[^"\\]|\\.)*)"') | ForEach-Object { [regex]::Unescape($_.Groups[1].Value) })
Cover 'catalogue d''outils' $tlt 90
$rp = (Api 'GET' '/api/repairs' $null).json; Cover 'réparations guidées' @($rp.catalog | ForEach-Object { $_.title; $_.description; $_.warning; $_.note }) 90
$pf = (Api 'GET' '/api/powerfit' $null).json; $mo = (Api 'GET' '/api/morning' $null).json; $sl = (Api 'GET' '/api/slow' $null).json; $df = (Api 'GET' '/api/disk/forecast' $null).json
Cover 'diagnostics (lenteur, disque, matériel, résumé du jour)' (@($sl.summary; $sl.items | ForEach-Object { $_.text; $_.advice }; $df.text; $df.note; $pf.note; $pf.items | ForEach-Object { $_.label; $_.detail }; $mo.lines; $mo.text; $mo.items | ForEach-Object { $_.text })) 85
Cover 'valeurs et détails du Diagnostic' @(@($ck.checks) + @($ck) | Where-Object { $_.title } | ForEach-Object { $_.value; $_.detail }) 90
T 'Interface : traducteur du service présent' 'marqueurs' { @{ ok = ($html.Contains('const EN_BE=') -and $html.Contains('function bePass(')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-228.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
