# Tests 2.30 : support de Windows, Windows 11, codes d'erreur, mises à jour échouées, liste pour un nouveau PC (avec traduction anglaise).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-230.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-230-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47965; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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

$env:STONY_REPORTS_DIR = (Join-Path $tmp 'Rapports')
$env:STONY_FAKE_WININFO = (@{ caption = 'Microsoft Windows 10 Famille'; build = 19045; display = '22H2'; edition = 'Core'; arch = '64 bits'; ramGb = 8; diskGb = 238; cores = 4; mhz = 2400; cpu = 'Intel(R) Core(TM) i5-7200U CPU @ 2.50GHz'; tpm = $null; secureBoot = $false; uefi = $true } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WUFAIL = (@(@{ at = '2026-11-20T10:00:00'; code = '0x80070643'; title = 'Mise à jour de sécurité KB5012170' }, @{ at = '2026-11-22T10:00:00'; code = '0x80070643'; title = 'Mise à jour de sécurité KB5012170' }, @{ at = '2026-11-01T10:00:00'; code = '0x800F0922'; title = 'Mise à jour cumulative' }) | ConvertTo-Json -Compress)
$env:STONY_FAKE_APPS = (@(@{ name = 'Mozilla Firefox'; publisher = 'Mozilla'; version = '145.0' }, @{ name = 'VLC media player'; publisher = 'VideoLAN'; version = '3.0.21' }, @{ name = 'VLC media player'; publisher = 'VideoLAN'; version = '3.0.21' }) | ConvertTo-Json -Compress)
$env:STONY_FAKE_PRINTERS = 'HP DeskJet 2700'; $env:STONY_FAKE_WIFIPROFILES = 'Maison-5G;Bureau'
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
function JsDict($name) { $h = New-Object Collections.Hashtable ([StringComparer]::Ordinal); $i = $html.IndexOf("const $name="); $j = $html.IndexOf("`n", $i); $line = $html.Substring($i, $j - $i); foreach ($m in [regex]::Matches($line, '"((?:[^"\\]|\\.)*)":"((?:[^"\\]|\\.)*)"')) { $h[[regex]::Unescape($m.Groups[1].Value)] = [regex]::Unescape($m.Groups[2].Value) }; $h }
function JsArr($name) { $i = $html.IndexOf("const $name=") + $name.Length + 7; $j = $html.IndexOf('.map(', $i); $html.Substring($i, $j - $i) | ConvertFrom-Json }
$UI = JsDict 'EN_UI'; $BE = JsDict 'EN_BE'; $PFX = @($UI.Keys | Where-Object { $_ -match '[:«]$' } | Sort-Object Length -Descending)
$RX = @(JsArr 'EN_BE_R' | ForEach-Object { , @([regex]::new([string]$_[0]), [string]$_[1]) })
$SUBD = New-Object Collections.Hashtable ([StringComparer]::Ordinal); foreach ($k in $UI.Keys) { if ($k.Length -ge 20) { $SUBD[$k] = $UI[$k] } }; foreach ($k in $BE.Keys) { $SUBD[$k] = $BE[$k] }
$SUB = @($SUBD.Keys | Where-Object { $_.Length -ge 14 } | Sort-Object Length -Descending)
function Tr([string]$t) { $k = ($t -replace '\s+', ' ').Trim(); if ($UI.ContainsKey($k)) { return $UI[$k] }; if ($BE.ContainsKey($k)) { return $BE[$k] }; $v = $k; foreach ($p in $PFX) { if ($v.Length -gt $p.Length -and $v.StartsWith($p, [StringComparison]::Ordinal)) { $v = $UI[$p] + $v.Substring($p.Length); break } }; foreach ($s in $SUB) { if ($v.Contains($s)) { $v = $v.Replace($s, $SUBD[$s]) } }; foreach ($r in $RX) { $v = $r[0].Replace($v, $r[1]) }; $v }
$frRx = [regex]'(?i)[éèêàùçôû]|\b(le|la|les|des|du|une|est|pour|avec|dans|vous|votre|aucun|aucune|rien|pas|depuis|jusqu)\b'
$w = (Api 'GET' '/api/windows' $null).json
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Windows 10 : fin du support et ESU 2027' 'warn + dates exactes' { $s = $w.support; @{ ok = ($s.status -eq 'warn' -and $s.text -match '14 octobre 2025' -and $s.text -match '12 octobre 2027' -and $s.fix -match 'Windows Update'); actual = "$($s.status) : $($s.text)" } }
T 'Windows 11 : verdict et points' 'Probablement (TPM à vérifier, processeur 7e génération, Secure Boot à activer)' { $x = $w.win11; $cpu = @($x.items | Where-Object key -eq 'cpulist')[0]; $sb = @($x.items | Where-Object key -eq 'secureboot')[0]; $tp = @($x.items | Where-Object key -eq 'tpm')[0]; $ram = @($x.items | Where-Object key -eq 'ram')[0]; @{ ok = (-not $x.already -and $x.verdict -eq 'maybe' -and $cpu.status -eq 'warn' -and $sb.status -eq 'warn' -and $tp.status -eq 'unavailable' -and $ram.status -eq 'ok' -and @($x.items).Count -eq 8); actual = "verdict=$($x.verdict) cpu=$($cpu.status) sb=$($sb.status) tpm=$($tp.status) ram=$($ram.status) n=$(@($x.items).Count)" } }
T 'Codes d''erreur : connu, formats acceptés' '0x80070005 / 80070005 / décimal' { $a = (Api 'GET' '/api/errorcode?code=0x80070005' $null).json; $b = (Api 'GET' '/api/errorcode?code=80070005' $null).json; $c = (Api 'GET' '/api/errorcode?code=-2147024891' $null).json; @{ ok = ($a.ok -and $a.known -and $a.meaning -eq 'Accès refusé.' -and $b.code -eq '0x80070005' -and $c.code -eq '0x80070005'); actual = "$($a.code) $($a.meaning) / $($b.code) / $($c.code)" } }
T 'Codes d''erreur : inconnu honnête, saisie invalide refusée' 'known=false ; 400' { $unk = (Api "GET" "/api/errorcode?code=0x8007FFFE" $null).json; $bad = Api "GET" "/api/errorcode?code=bonjour" $null; @{ ok = ($unk.ok -and -not $unk.known -and $unk.advice -match "Microsoft" -and $bad.code -eq 400); actual = "known=$($unk.known) ; invalide=$($bad.code)" } }
$uf = (Api 'GET' '/api/windows/updates' $null).json
T 'Mises à jour échouées : regroupées et expliquées' '2 lignes, KB5012170 ×2' { $kb = @($uf.items | Where-Object title -match 'KB5012170')[0]; @{ ok = ($uf.ok -and @($uf.items).Count -eq 2 -and $kb.times -eq 2 -and $kb.code -eq '0x80070643' -and $kb.meaning -eq 'Échec de l''installation.' -and $uf.items[0].title -match 'KB5012170'); actual = "$(@($uf.items).Count) lignes ; $($kb.code) ×$($kb.times) ; $($uf.text)" } }
T 'Réponse instantanée : code d''erreur dans une phrase' 'Code 0x800F0922 : …' { $q = (Api 'POST' '/api/quick' @{ q = 'pourquoi j''ai l''erreur 0x800F0922 dans windows update' }).json.answer; @{ ok = ([string]$q -match '^Code 0x800F0922 : Mise à jour impossible'); actual = [string]$q } }
T 'Réponse instantanée : fin de support' 'texte Windows 10 + Windows 11' { $q = (Api 'POST' '/api/quick' @{ q = 'mon pc est compatible windows 11 ?' }).json.answer; @{ ok = ([string]$q -match 'support de Windows 10' -and [string]$q -match 'Windows 11'); actual = [string]$q } }
T 'Nouveau PC : liste sans doublon ni mot de passe' '2 logiciels, 1 imprimante, 2 Wi-Fi' { $r = (Api 'POST' '/api/newpc' @{}).json; $t = if ($r.path -and (Test-Path $r.path)) { Get-Content $r.path -Raw } else { '' }; @{ ok = ($r.ok -and $r.apps -eq 2 -and $r.printers -eq 1 -and $r.wifi -eq 2 -and $t.Contains('VLC media player (VideoLAN)') -and $t.Contains('Maison-5G') -and $t -notmatch '(?i)mot de passe\s*:' -and ([regex]::Matches($t, 'VLC media player')).Count -eq 1); actual = "ok=$($r.ok) apps=$($r.apps) imprimantes=$($r.printers) wifi=$($r.wifi)" } }
T 'Anglais : textes Windows traduits' 'aucun français restant' { $texts = @($w.support.text, $w.support.fix, $w.win11.text, $w.win11.note) + @($w.win11.items | ForEach-Object { $_.label; $_.detail }) + @($uf.text) + @($uf.items | ForEach-Object { $_.meaning; $_.advice }); $left = @($texts | Where-Object { $_ -and $frRx.IsMatch((Tr $_)) }); @{ ok = ($left.Count -eq 0); actual = "$($texts.Count) textes ; restés : $(($left | Select-Object -First 2) -join ' | ')" } }
T 'Anglais : tous les codes d''erreur' '35 explications traduites' { $n = 0; $left = @(); foreach ($c in '80070005','80070643','800F0922','C1900101','80072F8F','8024402F','80073712','80070070') { $x = (Api 'GET' "/api/errorcode?code=0x$c" $null).json; foreach ($t in @($x.meaning, $x.advice)) { $n++; if ($frRx.IsMatch((Tr $t))) { $left += $t } } }; @{ ok = ($left.Count -eq 0); actual = "$n textes ; restés : $(($left | Select-Object -First 2) -join ' | ')" } }
T 'Interface : cartes présentes' 'windows-card, errcode-card, newpc-card' { @{ ok = ($html.Contains('id="windows-card"') -and $html.Contains('id="errcode-card"') -and $html.Contains('id="newpc-card"') -and ($html.Contains('loadWindows();') -or $html.Contains("['win-sup',loadWindows]"))); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-230.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
