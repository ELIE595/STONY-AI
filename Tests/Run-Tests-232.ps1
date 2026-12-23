# Tests 2.32 : réparations automatiques lot 1 (proxy, démarrage, alimentation, OneDrive, caches, téléchargements inachevés, plantages, redémarrage, barre des tâches).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-232.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-232-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47967; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $true; monthlyReport = $false; batterySaver = $true } | ConvertTo-Json))
$pxf = Join-Path $tmp 'proxy.json'; [IO.File]::WriteAllText($pxf, '{"enable":1,"server":"127.0.0.1:8899"}'); $env:STONY_FAKE_PROXYFILE = $pxf; $env:STONY_FAKE_PROXY_UP = '0'
$rnf = Join-Path $tmp 'run.json'; $rtExe = $(if ($env:OS -eq 'Windows_NT') { (Join-Path $env:SystemRoot 'System32\notepad.exe').Replace('\', '\\') } else { 'C:\\rt.exe' }); [IO.File]::WriteAllText($rnf, '{"run":{"Realtek":"__RT__"},"off":{},"signed":{"Realtek":"Valid","Spotify":"Valid"}}'.Replace('__RT__', $rtExe)); $env:STONY_FAKE_RUNFILE = $rnf
$pwf = Join-Path $tmp 'power.txt'; [IO.File]::WriteAllText($pwf, '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'); $env:STONY_FAKE_POWERFILE = $pwf
$btf = Join-Path $tmp 'battery.txt'; [IO.File]::WriteAllText($btf, '1'); $env:STONY_ON_BATTERY_FILE = $btf
$env:STONY_FAKE_ONEDRIVE = '{"installed":true,"configured":true,"running":false}'
$dc = Join-Path $tmp 'discord/Cache'; New-Item -ItemType Directory -Path $dc -Force | Out-Null; 1..3 | ForEach-Object { $f = Join-Path $dc "data_$_"; Set-Content $f ('c' * 2000); (Get-Item $f).LastWriteTime = (Get-Date).AddDays(-3) }
$dl = Join-Path $tmp 'Dl'; New-Item -ItemType Directory -Path $dl -Force | Out-Null; $pf = Join-Path $dl 'film.mp4.crdownload'; Set-Content $pf 'x'; (Get-Item $pf).LastWriteTime = (Get-Date).AddDays(-10); $pf2 = Join-Path $dl 'recent.part'; Set-Content $pf2 'y'
$env:STONY_TRASH_DIR = (Join-Path $tmp 'Trash')
$env:STONY_FAKE_APPCRASH = '["jeu.exe","jeu.exe","jeu.exe","ok.exe"]'; $env:STONY_FAKE_REBOOTPENDING = '1'; $env:STONY_FAKE_REBOOT_SINCE = (Get-Date).AddDays(-5).ToString('o'); $env:STONY_FAKE_EXPLORER_HUNG = '1'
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




function Run { (Api 'POST' '/api/autofix' @{ run = $true }).json }
function LogOf($d, $kind) { @($d.status.log | Where-Object kind -eq $kind) }
$r1 = Run
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Proxy : pas de réparation sur une seule panne' 'toujours actif après 1 contrôle' { @{ ok = ((Get-Content $pxf -Raw | ConvertFrom-Json).enable -eq 1 -and @(LogOf $r1 'proxy').Count -eq 0); actual = "enable=$((Get-Content $pxf -Raw | ConvertFrom-Json).enable)" } }
T 'Alimentation : batterie + Performances élevées → normal' 'balanced' { @{ ok = ((Get-Content $pwf -Raw).Trim() -eq '381b4222-f694-41f0-9685-ff5bb260df2e' -and @(LogOf $r1 'power').Count -eq 1); actual = (Get-Content $pwf -Raw).Trim() } }
T 'Caches d''applications fermées vidés' 'cache Discord vidé' { @{ ok = (@(Get-ChildItem $dc -File).Count -eq 0 -and @(LogOf $r1 'appcache')[0].text -match 'Discord'); actual = "$(@(Get-ChildItem $dc -File).Count) fichier(s) restant(s) ; $(@(LogOf $r1 'appcache')[0].text)" } }
T 'Téléchargements inachevés : seulement les vieux, à la corbeille' 'vieux à la corbeille, récent gardé' { @{ ok = (-not (Test-Path $pf) -and (Test-Path $pf2) -and @(Get-ChildItem (Join-Path $tmp 'Trash') -File).Count -eq 1); actual = "vieux=$(Test-Path $pf) récent=$(Test-Path $pf2)" } }
T 'Plantages en boucle : prévenu une fois' 'jeu.exe seulement' { $c = @(LogOf $r1 'crash'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match '^jeu\.exe a planté 3 fois' -and $c[0].level -eq 'warn'); actual = ($c | ForEach-Object text) -join ' | ' } }
T 'Redémarrage en attente depuis 5 jours : rappel, aucun redémarrage' 'warn' { $c = @(LogOf $r1 'reboot'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match 'depuis 5 jours' -and $c[0].level -eq 'warn'); actual = $c[0].text } }
T 'Démarrage : référence prise sans rien toucher' 'Realtek reste' { $j = Get-Content $rnf -Raw | ConvertFrom-Json; @{ ok = ($null -ne $j.run.Realtek -and @(LogOf $r1 'startup').Count -eq 0); actual = "Realtek=$($j.run.Realtek)" } }
$j = Get-Content $rnf -Raw | ConvertFrom-Json; $j.run | Add-Member -NotePropertyName 'SuperToolbar' -NotePropertyValue 'C:\Users\x\AppData\Local\Temp\tb.exe' -Force; $j.run | Add-Member -NotePropertyName 'Spotify' -NotePropertyValue $(if ($env:OS -eq 'Windows_NT') { Join-Path $env:SystemRoot 'System32\notepad.exe' } else { 'C:\sp.exe' }) -Force; [IO.File]::WriteAllText($rnf, ($j | ConvertTo-Json -Depth 5))
$r2 = Run
T 'Proxy injoignable deux fois : désactivé' 'enable=0, annulable' { $l = @(LogOf $r2 'proxy'); @{ ok = ((Get-Content $pxf -Raw | ConvertFrom-Json).enable -eq 0 -and $l.Count -eq 1 -and $l[0].undoable); actual = "enable=$((Get-Content $pxf -Raw | ConvertFrom-Json).enable) ; $($l[0].text)" } }
T 'Démarrage : nouveau programme sans éditeur désactivé, signé laissé' 'SuperToolbar off, Spotify on' { $j = Get-Content $rnf -Raw | ConvertFrom-Json; $l = @(LogOf $r2 'startup'); @{ ok = ($null -eq $j.run.SuperToolbar -and $null -ne $j.off.SuperToolbar -and $null -ne $j.run.Spotify -and @($l | Where-Object level -eq 'fix').Count -eq 1 -and @($l | Where-Object level -eq 'info').Count -eq 1); actual = ($l | ForEach-Object text) -join ' | ' } }
T 'OneDrive arrêté deux fois : relancé' '1 relance' { $st = Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json; @{ ok = ([int]$st.state.odLaunched -eq 1 -and @(LogOf $r2 'onedrive').Count -eq 1); actual = "relances=$($st.state.odLaunched)" } }
T 'Barre des tâches figée : prévenu, rien fermé' 'warn avec la réparation en un clic' { $l = @(LogOf $r2 'explorer'); @{ ok = ($l.Count -eq 1 -and $l[0].level -eq 'warn' -and $l[0].text -match 'un clic'); actual = $l[0].text } }
T 'Pas de répétition des alertes' 'crash et redémarrage une seule fois' { @{ ok = (@(LogOf $r2 'crash').Count -eq 1 -and @(LogOf $r2 'reboot').Count -eq 1); actual = "crash=$(@(LogOf $r2 'crash').Count) reboot=$(@(LogOf $r2 'reboot').Count)" } }
T 'Annuler : proxy réactivé' 'enable=1' { $id = @(LogOf $r2 'proxy')[0].id; $ur = Api 'POST' '/api/autofix' @{ undo = $id }; $u = $ur.json; @{ ok = ($u.ok -and (Get-Content $pxf -Raw | ConvertFrom-Json).enable -eq 1); actual = "id=$id code=$($ur.code) $($ur.text) undo=$((Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json).undo | ConvertTo-Json -Compress)" } }
T 'Annuler : programme remis au démarrage, pas redésactivé' 'SuperToolbar on après un nouveau contrôle' { $id = @(LogOf $r2 'startup' | Where-Object undoable)[0].id; $u = (Api 'POST' '/api/autofix' @{ undo = $id }).json; Run | Out-Null; $j = Get-Content $rnf -Raw | ConvertFrom-Json; @{ ok = ($u.ok -and $null -ne $j.run.SuperToolbar); actual = "$($u.text) ; actif=$($null -ne $j.run.SuperToolbar)" } }
[IO.File]::WriteAllText($btf, '0')
T 'Secteur rebranché : mode d''origine rétabli' 'performances élevées' { Run | Out-Null; @{ ok = ((Get-Content $pwf -Raw).Trim() -eq '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'); actual = (Get-Content $pwf -Raw).Trim() } }
T 'Réparation désactivée : rien n''est fait' 'partial désactivé' { Api 'POST' '/api/autofix' @{ key = 'partial'; on = $false } | Out-Null; $pf3 = Join-Path $dl 'vieux.part'; Set-Content $pf3 'z'; (Get-Item $pf3).LastWriteTime = (Get-Date).AddDays(-9); Run | Out-Null; @{ ok = (Test-Path $pf3); actual = "fichier présent=$(Test-Path $pf3)" } }
T 'Annulation d''un identifiant inconnu refusée' '400' { $u = Api 'POST' '/api/autofix' @{ undo = 'nimportequoi' }; @{ ok = ($u.code -eq 400); actual = "$($u.code)" } }
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
T 'Interface : carte et anglais' 'marqueurs' { @{ ok = ($html.Contains('id="autofix-card"') -and $html.Contains('loadAutofix()') -and $html.Contains('"Réparations automatiques":"Automatic repairs"')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-232.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
