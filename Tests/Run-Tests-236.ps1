# Tests 2.36 : navigateurs (pages, moteur, extensions), fichier hosts, proxy en lecture seule ; journal des coupures Internet.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-236.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-236-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47971; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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
$la = Join-Path $tmp 'Local'; $cr = Join-Path $la 'Google/Chrome/User Data/Default'
W (Join-Path $cr 'Preferences') (@{ homepage = 'http://search-best.xyz/?q='; homepage_is_newtabpage = $false; session = @{ restore_on_startup = 4; startup_urls = @('https://www.google.com/') }; default_search_provider_data = @{ template_url_data = @{ url = 'https://www.bing.com/search?q={searchTerms}' } }; extensions = @{ settings = @{ aaaa = @{ from_webstore = $true; location = 1; state = 1 }; bbbb = @{ from_webstore = $false; location = 4; state = 1 }; cccc = @{ location = 5 } } } } | ConvertTo-Json -Depth 8)
W (Join-Path $cr 'Extensions/aaaa/1.2/manifest.json') '{"name":"__MSG_appName__","permissions":["<all_urls>","storage"]}'; W (Join-Path $cr 'Extensions/aaaa/1.2/_locales/fr/messages.json') '{"appName":{"message":"Bloqueur de pubs"}}'
W (Join-Path $cr 'Extensions/bbbb/0.1/manifest.json') '{"name":"Coupons Magiques","host_permissions":["*://*/*"]}'
W (Join-Path $la 'Microsoft/Edge/User Data/Default/Preferences') '{"homepage_is_newtabpage":true,"session":{"restore_on_startup":1}}'
$ffp = Join-Path $tmp 'Mozilla/Firefox/Profiles/abc.default-release'; W (Join-Path $ffp 'prefs.js') 'user_pref("browser.startup.homepage", "https://www.qwant.com/");'
W (Join-Path $ffp 'extensions.json') '{"addons":[{"id":"ublock@raymondhill.net","type":"extension","location":"app-profile","signedState":2,"active":true,"defaultLocale":{"name":"uBlock Origin"},"userPermissions":{"origins":["<all_urls>"]}},{"id":"bad@x","type":"extension","location":"app-profile","signedState":0,"active":true,"defaultLocale":{"name":"Super Promo"}},{"id":"screenshots@mozilla.org","type":"extension","location":"app-builtin","signedState":3,"defaultLocale":{"name":"Firefox Screenshots"}}]}'
$hf = Join-Path $tmp 'hosts'; W $hf "# commentaire`n127.0.0.1 localhost`n0.0.0.0 ads.example.com`n93.184.216.34 www.paypal.com`n0.0.0.0 update.microsoft.com`n"; $env:STONY_HOSTS_FILE = $hf
$pxf = Join-Path $tmp 'proxy.json'; W $pxf '{"enable":1,"server":"203.0.113.5:8080","autoconfig":""}'; $env:STONY_FAKE_PROXYFILE = $pxf; $env:STONY_FAKE_WINHTTP = 'Direct access (no proxy server).'
$nsf = Join-Path $tmp 'net.txt'; W $nsf 'ok'; $env:STONY_FAKE_NET_STATEFILE = $nsf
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




$na = (Api 'GET' '/api/netaudit' $null).json
function Tick { Api 'POST' '/api/maintenance/tick' @{} | Out-Null }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Navigateurs trouvés' 'Chrome, Edge, Firefox' { @{ ok = ($na.browsers -contains 'Chrome' -and $na.browsers -contains 'Edge' -and $na.browsers -contains 'Firefox'); actual = ($na.browsers -join ', ') } }
T 'Page d''accueil détournée repérée, sites connus laissés' 'search-best.xyz seulement' { $t = @($na.issues | ForEach-Object text); @{ ok = (@($t | Where-Object { $_ -match 'search-best\.xyz' }).Count -eq 1 -and -not @($t | Where-Object { $_ -match 'google|bing|qwant' }).Count -and @($t | Where-Object { $_ -match "page d'accueil inhabituelle" }).Count -eq 1); actual = ($t -join ' | ') } }
T 'Extensions : nom traduit, hors magasin repérée, composants ignorés' 'Bloqueur de pubs ok, Coupons Magiques à vérifier' { $e = @($na.extensions); $bp = @($e | Where-Object name -eq 'Bloqueur de pubs')[0]; $cm = @($e | Where-Object name -eq 'Coupons Magiques')[0]; @{ ok = ($bp -and $bp.store -and $bp.allSites -and -not $bp.flag -and $cm -and $cm.flag -match 'développeur' -and @($e | Where-Object browser -eq 'Chrome').Count -eq 2); actual = ($e | ForEach-Object { "$($_.browser):$($_.name):$($_.flag)" }) -join ' | ' } }
T 'Firefox : extension non signée repérée, intégrées ignorées' 'Super Promo' { $e = @($na.extensions | Where-Object browser -eq 'Firefox'); @{ ok = ($e.Count -eq 2 -and @($e | Where-Object { $_.name -eq 'Super Promo' -and $_.flag }).Count -eq 1 -and @($na.issues | Where-Object { $_.text -match 'Super Promo' }).Count -eq 1); actual = ($e | ForEach-Object name) -join ', ' } }
T 'Hosts : sites sensibles détournés ou bloqués' 'crit, paypal et update.microsoft' { $h = $na.hosts; @{ ok = ($h.level -eq 'crit' -and @($h.risky).Count -eq 2 -and ($h.risky -join ' ') -match 'paypal' -and ($h.risky -join ' ') -match 'update\.microsoft' -and ($h.risky -join ' ') -notmatch 'ads\.example'); actual = "$($h.level) : $($h.risky -join ' ; ')" } }
T 'Proxy : distant signalé, rien changé' 'warn, proxy toujours actif' { $p = $na.proxy; @{ ok = ($p.level -eq 'warn' -and (@($p.items)[0].text -match '203\.0\.113\.5') -and (Get-Content $pxf -Raw | ConvertFrom-Json).enable -eq 1); actual = "$($p.level) : $(@($p.items)[0].text)" } }
T 'Lecture seule : fichiers inchangés' 'Preferences et hosts identiques' { @{ ok = ((Get-Content $hf -Raw) -match 'paypal' -and (Get-Content (Join-Path $cr 'Preferences') -Raw) -match 'search-best'); actual = 'contrôle des fichiers' } }
Tick; [IO.File]::WriteAllText($nsf, 'nointernet'); Tick; [IO.File]::WriteAllText($nsf, 'ok'); Tick
T 'Coupures : un clignotement n''est pas compté' '0 coupure' { $o = (Api 'GET' '/api/outages' $null).json; @{ ok = ($o.count -eq 0 -and $o.text -match '^Aucune coupure'); actual = "$($o.count) : $($o.text)" } }
[IO.File]::WriteAllText($nsf, 'nointernet'); Tick; Tick
T 'Coupures : coupure en cours affichée' 'current nointernet' { $o = (Api 'GET' '/api/outages' $null).json; @{ ok = ($o.current -and $o.current.kind -eq 'nointernet'); actual = "en cours=$($o.current.kind)" } }
[IO.File]::WriteAllText($nsf, 'ok'); Tick
T 'Coupures : coupure confirmée enregistrée' '1 coupure, durée >= 1 min' { $o = (Api 'GET' '/api/outages' $null).json; @{ ok = ($o.count -eq 1 -and $o.items[0].minutes -ge 1 -and $o.items[0].kind -eq 'nointernet' -and -not $o.current -and $o.text -match '^1 coupure'); actual = "$($o.count) : $($o.text)" } }
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
T 'Interface : cartes et anglais' 'marqueurs' { @{ ok = ($html.Contains('id="netaudit-card"') -and $html.Contains('id="outage-card"') -and $html.Contains('"Navigateurs et réseau":"Browsers and network"')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-236.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
