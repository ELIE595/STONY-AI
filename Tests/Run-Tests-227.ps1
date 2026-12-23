# Tests 2.27 : version portable (copie sur une clé simulée, lancement depuis la clé, repli lecture seule), réponses en anglais, interface traduite.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-227.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-227-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47962; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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


$lmUrl = "http://127.0.0.1:$lmPort"
$usb = $env:STONY_FAKE_REMOVABLE; $pdir = Join-Path $usb 'STONY AI portable'
function SaveSet($extra) { $cur = (Api 'GET' '/api/settings' $null).json.settings; $b = @{}; foreach ($pp in $cur.PSObject.Properties) { $b[$pp.Name] = $pp.Value }; foreach ($k in $extra.Keys) { $b[$k] = $extra[$k] }; Api 'POST' '/api/settings' $b }
function StartFrom($dir, $appdata) {
    $saved = $env:APPDATA; $env:APPDATA = $appdata; New-Item -ItemType Directory -Path $appdata -Force | Out-Null
    $a = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $dir 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
    if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $a.WindowStyle = 'Hidden' }
    $pr = Start-Process @a; $env:APPDATA = $saved; $pr
}
function WaitHost($portFile) {
    for ($i = 0; $i -lt 60; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $portFile) { $pp = [int](Get-Content -LiteralPath $portFile -Raw); $u = "http://127.0.0.1:$pp"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$u/" -TimeoutSec 5).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { return @{ U = $u; T = $Matches[1] } } } } catch {} }
    $null
}
function OnHost($h, [scriptblock]$b) { $sU = $script:U; $sT = $script:T; $script:U = $h.U; $script:T = $h.T; try { & $b } finally { $script:U = $sU; $script:T = $sT } }

T ('Version : service ' + $StonyVer) ('version=' + $StonyVer + ', non portable') { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer -and $r.json.portable -eq $false); actual = "version=$($r.json.version) portable=$($r.json.portable)" } }
T 'Portable : clés USB listées' '1 lecteur' { $r = Api 'GET' '/api/portable' $null; @{ ok = (-not $r.json.portable -and @($r.json.drives).Count -eq 1 -and $r.json.drives[0].root -is [string] -and $r.json.drives[0].root -eq $usb -and $r.json.drives[0].kind -eq 'Clé USB'); actual = "portable=$($r.json.portable) drives=$(@($r.json.drives).Count)" } }
T 'Portable : lecteur non autorisé refusé' '400' { $r = Api 'POST' '/api/portable/create' @{ root = $tmp; withSettings = $false }; @{ ok = ($r.code -eq 400 -and $r.json.error -match 'clé USB' -and -not (Test-Path (Join-Path $tmp 'STONY AI portable'))); actual = "$($r.code) $($r.json.error)" } }
SaveSet @{ provider = 'lmstudio'; lmstudioUrl = $lmUrl; lmModel = 'qwen2.5-7b-instruct'; ctx = 2048 } | Out-Null
T 'Portable : copie complète et vérifiée' 'fichiers identiques + portable.txt + réglages' { $r = Api 'POST' '/api/portable/create' @{ root = $usb; withSettings = $true }; $same = (Get-FileHash (Join-Path $root 'StonyAI.ps1')).Hash -eq (Get-FileHash (Join-Path $pdir 'StonyAI.ps1')).Hash -and (Get-FileHash (Join-Path $root 'ui/index.html')).Hash -eq (Get-FileHash (Join-Path $pdir 'ui/index.html')).Hash; $st = Get-Content (Join-Path $pdir 'Donnees/settings.json') -Raw | ConvertFrom-Json; @{ ok = ($r.json.ok -and $same -and (Test-Path (Join-Path $pdir 'portable.txt')) -and (Test-Path (Join-Path $pdir 'Ouvrir-STONY-AI.vbs')) -and $r.json.settingsCopied -and $st.provider -eq 'lmstudio' -and -not (Test-Path (Join-Path $pdir 'Donnees/xai-provider-key.bin'))); actual = "ok=$($r.json.ok) identiques=$same fichiers=$($r.json.files) reglages=$($r.json.settingsCopied) $($r.json.error)" } }
T 'Portable : mise à jour sans perdre les données de la clé' 'keptData + fichier gardé' { Set-Content (Join-Path $pdir 'Donnees/memo.txt') 'garde-moi'; $r = Api 'POST' '/api/portable/create' @{ root = $usb; withSettings = $true }; @{ ok = ($r.json.ok -and $r.json.keptData -and -not $r.json.settingsCopied -and (Get-Content (Join-Path $pdir 'Donnees/memo.txt') -Raw).Trim() -eq 'garde-moi' -and $r.json.message -match 'gardées'); actual = "kept=$($r.json.keptData) settingsCopied=$($r.json.settingsCopied)" } }
$appdata2 = Join-Path $tmp 'AppData2'; $p2 = StartFrom $pdir $appdata2; $h2 = WaitHost (Join-Path $pdir 'Donnees/active.port')
T 'Portable : démarre depuis la clé, données sur la clé' 'portable=true, Donnees, réglages repris' { if (-not $h2) { return @{ ok = $false; actual = 'hôte portable injoignable' } }; OnHost $h2 { $r = Api 'GET' '/api/health' $null; $s = Api 'GET' '/api/settings' $null; @{ ok = ($r.json.portable -and -not $r.json.portableFallback -and $r.json.dataRoot -eq (Join-Path $pdir 'Donnees') -and $s.json.settings.provider -eq 'lmstudio'); actual = "portable=$($r.json.portable) data=$($r.json.dataRoot) provider=$($s.json.settings.provider)" } } }
T 'Portable : rien écrit dans le profil Windows' 'aucun dossier STONY AI dans APPDATA' { @{ ok = ($h2 -and -not (Test-Path (Join-Path $appdata2 'STONY AI'))); actual = "existe=$(Test-Path (Join-Path $appdata2 'STONY AI'))" } }
T 'Portable : auto-test adapté' 'portable ok, démarrage auto normal' { if (-not $h2) { return @{ ok = $false; actual = 'hôte injoignable' } }; OnHost $h2 { $st = Api 'GET' '/api/selftest' $null; $po = @($st.json.items | Where-Object id -eq 'portable')[0]; $au = @($st.json.items | Where-Object id -eq 'autostart')[0]; @{ ok = ($po.status -eq 'ok' -and $au.status -eq 'ok' -and $au.detail -match 'portable'); actual = "portable=$($po.status) autostart=$($au.status)" } } }
T 'Portable : refuse de se recopier sur elle-même' '400' { if (-not $h2) { return @{ ok = $false; actual = 'hôte injoignable' } }; OnHost $h2 { $r = Api 'POST' '/api/portable/create' @{ root = $usb; withSettings = $false }; @{ ok = ($r.code -eq 400 -and $r.json.error -match 'elle-même'); actual = "$($r.code) $($r.json.error)" } } }
if ($h2) { OnHost $h2 { Api 'GET' '/api/quit' $null | Out-Null } }; Start-Sleep -Milliseconds 500; try { $p2.Kill() } catch {}
$ro = Join-Path $tmp 'RO'; New-Item -ItemType Directory -Path (Join-Path $ro 'ui') -Force | Out-Null; Copy-Item (Join-Path $root 'StonyAI.ps1') $ro; Copy-Item (Join-Path $root 'ui/index.html') (Join-Path $ro 'ui'); Set-Content (Join-Path $ro 'portable.txt') 'x'; Set-Content (Join-Path $ro 'Donnees') 'fichier qui bloque le dossier'
$appdata3 = Join-Path $tmp 'AppData3'; $p3 = StartFrom $ro $appdata3; $h3 = WaitHost (Join-Path $appdata3 'STONY AI/active.port')
T 'Portable : clé en lecture seule, repli honnête' 'fallback + avertissement' { if (-not $h3) { return @{ ok = $false; actual = 'hôte injoignable' } }; OnHost $h3 { $r = Api 'GET' '/api/health' $null; $st = Api 'GET' '/api/selftest' $null; $po = @($st.json.items | Where-Object id -eq 'portable')[0]; @{ ok = ($r.json.portable -and $r.json.portableFallback -and $po.status -eq 'warn' -and $po.detail -match 'lecture seule'); actual = "fallback=$($r.json.portableFallback) item=$($po.status)" } } }
if ($h3) { OnHost $h3 { Api 'GET' '/api/quit' $null | Out-Null } }; Start-Sleep -Milliseconds 500; try { $p3.Kill() } catch {}
function LmLast { for ($i = 0; $i -lt 20; $i++) { try { $j = Get-Content $lmLog -Raw -ErrorAction Stop | ConvertFrom-Json; if ($j.messages) { return $j } } catch {}; Start-Sleep -Milliseconds 300 }; $null }
T 'Assistant : réponse en anglais demandée au modèle' 'consigne English' { Remove-Item $lmLog -ErrorAction SilentlyContinue; Api 'POST' '/api/chat' @{ messages = @(@{ role = 'user'; content = 'Hello' }); fast = $true; lang = 'en' } | Out-Null; $sys = [string]((LmLast).messages[0].content); @{ ok = ($sys -match 'Answer in simple English'); actual = $(if ($sys -match 'English') { 'consigne présente' } else { 'absente' }) } }
T 'Assistant : français par défaut' 'pas de consigne anglaise' { Remove-Item $lmLog -ErrorAction SilentlyContinue; Api 'POST' '/api/chat' @{ messages = @(@{ role = 'user'; content = 'Bonjour' }); fast = $true } | Out-Null; $sys = [string]((LmLast).messages[0].content); @{ ok = ($sys -notmatch 'Answer in simple English'); actual = $(if ($sys -match 'English') { 'consigne présente' } else { 'absente' }) } }
T 'Interface : langue, portable, dictionnaire' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; @{ ok = ($h.Contains('id="lang-sel"') -and $h.Contains('id="portable-card"') -and $h.Contains('const EN_UI=') -and $h.Contains('"Paramètres":"Settings"') -and $h.Contains('lang:LANG')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-227.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
