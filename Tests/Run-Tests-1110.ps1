# Tests 1.11.0 : tâche Windows des réparations, 11 nouvelles surveillances, 4 nouvelles réparations. (Ancien en-tête : Tests 2.32 : réparations automatiques lot 1 (proxy, démarrage, alimentation, OneDrive, caches, téléchargements inachevés, plantages, redémarrage, barre des tâches).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-232.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1110-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $true; monthlyReport = $false; batterySaver = $true } | ConvertTo-Json))
$rnf = Join-Path $tmp 'run.json'; $rtExe = $(if ($env:OS -eq 'Windows_NT') { (Join-Path $env:SystemRoot 'System32\notepad.exe').Replace('\', '\\') } else { 'C:\\rt.exe' }); [IO.File]::WriteAllText($rnf, '{"run":{"Realtek":"__RT__","VieuxLogiciel":"\"/nexistepas/vieux/updater.exe\" /silent"},"off":{},"signed":{"Realtek":"Valid"}}'.Replace('__RT__', $rtExe)); $env:STONY_FAKE_RUNFILE = $rnf
$pwf = Join-Path $tmp 'power.txt'; [IO.File]::WriteAllText($pwf, 'a1841308-3541-4fab-bc81-f71556f20b4a'); $env:STONY_FAKE_POWERFILE = $pwf
$btf = Join-Path $tmp 'battery.txt'; [IO.File]::WriteAllText($btf, '0'); $env:STONY_ON_BATTERY_FILE = $btf
$thd = Join-Path $tmp 'Local/Microsoft/Windows/Explorer'; New-Item -ItemType Directory -Path $thd -Force | Out-Null; [IO.File]::WriteAllBytes((Join-Path $thd 'thumbcache_256.db'), (New-Object byte[] (2MB))); [IO.File]::WriteAllBytes((Join-Path $thd 'iconcache_32.db'), (New-Object byte[] 1000)); $env:STONY_FAKE_THUMBMIN = '1'
$env:STONY_FAKE_UPTIMEDAYS = '9'; $env:STONY_FAKE_REBOOTPENDING = '0'; $env:STONY_FAKE_BATTSAVER = '10'; $env:STONY_FAKE_NETSTATE = 'gw-ok-inet-ko'; $env:STONY_FAKE_WIFIDROPS = '4'
$env:STONY_FAKE_MICDENY = '1'; $env:STONY_FAKE_TOUCHPADOFF = '1'; $env:STONY_FAKE_PRINTMANAGED = '1'; $prf = Join-Path $tmp 'printer.txt'; [IO.File]::WriteAllText($prf, 'HP LaserJet'); $env:STONY_FAKE_DEFPRINTERFILE = $prf; $env:STONY_FAKE_DISKWEAR = '1'
$env:STONY_FAKE_REPAIRTASK = 'ready'; $env:STONY_FAKE_REPAIR = 'ok'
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
$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1')); $repTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyRepair.ps1'))
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
$r1 = Run
# A. Tâche Windows des réparations
T 'Tâche Windows : activée par défaut (choix d''Elie), état lisible' 'on' { $r = (Api 'GET' '/api/repairtask' $null).json; @{ ok = ($r.on -and $r.state -eq 'ready' -and $r.text -match 'liste fixe'); actual = "$($r.on) $($r.state) $($r.text)" } }
T 'Tâche Windows : une réparation administrateur passe par une demande, pas par la fenêtre' 'demande écrite' { $r = Api 'POST' '/api/repairs' @{ id = 'ip_renew'; confirm = $true }; Start-Sleep -Milliseconds 400; $q = Join-Path $sd 'repair-request.json.last'; $j = $null; if (Test-Path $q) { $j = Get-Content $q -Raw | ConvertFrom-Json }; @{ ok = ($r.code -eq 200 -and $j.id -eq 'ip_renew' -and ([string]$j.out) -match 'repair-ip_renew-[0-9a-f]{6}\.json$' -and $j.at); actual = "$($r.code) $($j | ConvertTo-Json -Compress)" } }
T 'Tâche Windows : la réparation se termine et donne son effet' 'done' { $st = $null; for ($i = 0; $i -lt 20; $i++) { $st = (Api 'GET' '/api/repairs' $null).json; $jb = @($st.jobs | Where-Object id -eq 'ip_renew')[0]; if ($jb.state -ne 'running') { break }; Start-Sleep -Milliseconds 300 }; @{ ok = ($jb.state -eq 'done'); actual = "$($jb.state) $($jb.result.text)" } }
T 'Tâche Windows : désactivable, et retirée par la tâche elle-même' 'off + demande de retrait' { $r = (Api 'POST' '/api/repairtask' @{ on = $false }).json; $j = Get-Content (Join-Path $sd 'repair-request.json.last') -Raw | ConvertFrom-Json; @{ ok = (-not $r.on -and $j.action -eq 'remove' -and $r.text -match 'Désactivé'); actual = "$($r.on) $($j.action)" } }
T 'Tâche Windows : désactivée, la réparation ne passe plus par elle' 'pas de nouvelle demande' { Remove-Item (Join-Path $sd 'repair-request.json.last') -Force; $r = Api 'POST' '/api/repairs' @{ id = 'wifi_power'; confirm = $true }; Start-Sleep -Milliseconds 400; @{ ok = ($r.code -eq 200 -and -not (Test-Path (Join-Path $sd 'repair-request.json.last'))); actual = "$($r.code)" } }
T 'StonyRepair : demande lue puis effacée, vieille de 2 min au plus, résultat seulement dans le dossier du compte' 'garde-fous' { @{ ok = ($repTxt.Contains('Remove-Item -LiteralPath $reqF -Force') -and $repTxt.Contains('$age -gt 120') -and $repTxt.Contains("[IO.Path]::GetFullPath(`$reqDir)") -and $repTxt.Contains("if (`$Id -notmatch '^[a-z_]{2,40}`$')")); actual = 'contrôle' } }
T 'StonyRepair : tâche créée seulement depuis la copie protégée (Program Files ou paquet Store), à la demande, sans déclencheur' 'protégé' { @{ ok = ($repTxt.Contains('$protected = $self.StartsWith($pf') -and $repTxt.Contains('-RunLevel Highest') -and $repTxt -notmatch 'New-ScheduledTaskTrigger' -and $repTxt.Contains("Move-Item -LiteralPath (`$Out + '.tmp')")); actual = 'contrôle' } }
T 'StonyRepair : se lit sans erreur' '0 erreur' { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyRepair.ps1'), [ref]$null, [ref]$e); @{ ok = ($e.Count -eq 0); actual = "$($e.Count)" } }
# B. Nouvelles surveillances (lot 1)
T 'Secteur + mode Économie : retour à Équilibré, annulable' 'balanced' { $c = @(LogOf $r1 'powerac'); @{ ok = ((Get-Content $pwf -Raw).Trim() -eq '381b4222-f694-41f0-9685-ff5bb260df2e' -and $c.Count -eq 1 -and $c[0].undoable); actual = "$((Get-Content $pwf -Raw).Trim()) / $($c.Count)" } }
T 'Annuler : mode Économie remis' 'saver' { $id = @(LogOf $r1 'powerac')[0].id; $u = (Api 'POST' '/api/autofix' @{ undo = $id }).json; @{ ok = ($u.ok -and (Get-Content $pwf -Raw).Trim() -eq 'a1841308-3541-4fab-bc81-f71556f20b4a'); actual = $u.text } }
T 'Démarrage vers un programme disparu : retiré (annulable), les autres gardés' 'VieuxLogiciel off' { $j = Get-Content $rnf -Raw | ConvertFrom-Json; $c = @(LogOf $r1 'deadrun'); @{ ok = ($null -eq $j.run.VieuxLogiciel -and $null -ne $j.off.VieuxLogiciel -and $null -ne $j.run.Realtek -and $c.Count -eq 1); actual = ($j | ConvertTo-Json -Compress) } }
T 'Cache des miniatures trop gros : vidé, cache des icônes gardé' 'thumbcache effacé' { @{ ok = (-not (Test-Path (Join-Path $thd 'thumbcache_256.db')) -and (Test-Path (Join-Path $thd 'iconcache_32.db')) -and @(LogOf $r1 'thumbs').Count -eq 1); actual = "thumb=$(Test-Path (Join-Path $thd 'thumbcache_256.db'))" } }
T 'PC pas redémarré depuis 9 jours : rappel, jamais de redémarrage' 'warn' { $c = @(LogOf $r1 'uptime'); @{ ok = ($c.Count -eq 1 -and $c[0].level -eq 'warn' -and $c[0].text -match '9 jours'); actual = $c[0].text } }
T 'Économiseur de batterie à 10 % : mis à 20 % une seule fois, annulable' '20' { $c = @(LogOf $r1 'battsaver'); @{ ok = ($c.Count -eq 1 -and $c[0].undoable -and $c[0].text -match '10 %'); actual = $c[0].text } }
T 'Box joignable sans Internet : 1er contrôle rien, 2e contrôle proposition « Renouveler l''adresse »' 'ip_renew' { $c1 = @(LogOf $r1 'ipfix').Count; $r2 = Run; $c = @(LogOf $r2 'ipfix'); @{ ok = ($c1 -eq 0 -and $c.Count -eq 1 -and $c[0].repair -eq 'ip_renew'); actual = "$c1 puis $($c.Count) $($c[0].repair)" } }
T 'Wi-Fi coupé 4 fois : proposition « Empêcher Windows de couper le Wi-Fi »' 'wifi_power' { $c = @(LogOf $r1 'wifisleep'); @{ ok = ($c.Count -eq 1 -and $c[0].repair -eq 'wifi_power'); actual = $c[0].text } }
T 'Micro bloqué : proposition en un clic' 'mic_allow' { $c = @(LogOf $r1 'micdeny'); @{ ok = ($c.Count -eq 1 -and $c[0].repair -eq 'mic_allow'); actual = $c[0].text } }
T 'Pavé tactile désactivé : proposition en un clic' 'touchpad_on' { $c = @(LogOf $r1 'touchpad'); @{ ok = ($c.Count -eq 1 -and $c[0].repair -eq 'touchpad_on'); actual = $c[0].text } }
T 'Imprimante par défaut changée 3 fois par Windows : prévenu une fois' 'printdef' { foreach ($n in 'Canon', 'HP LaserJet', 'Epson') { [IO.File]::WriteAllText($prf, $n); Run | Out-Null }; $c = @(LogOf (Run) 'printdef'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match 'Laisser Windows'); actual = "$($c.Count)" } }
T 'Aucune sauvegarde + disque usé : rappel (ne se répète pas tout de suite)' 'backupnone x1' { $c = @(LogOf (Run) 'backupnone'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match 'usure'); actual = "$($c.Count)" } }
T 'Nouvelles surveillances listées et désactivables une par une' '11 clés' { $k = @((Run).status.kinds | ForEach-Object key); $new = @('powerac', 'deadrun', 'thumbs', 'uptime', 'battsaver', 'ipfix', 'wifisleep', 'micdeny', 'touchpad', 'printdef', 'backupnone'); $miss = @($new | Where-Object { $k -notcontains $_ }); @{ ok = ($miss.Count -eq 0); actual = "manquantes : $($miss -join ', ')" } }
T 'Nouvelles réparations au catalogue (4), scripts lisibles' 'ip_renew, wifi_power, mic_allow, touchpad_on' { $cat = @((Api 'GET' '/api/repairs' $null).json.catalog | ForEach-Object id); $bad = @(); foreach ($id in 'ip_renew', 'wifi_power') { $sc = (Api 'POST' '/api/repairs' @{ id = $id; restore = $false; dryRun = $true }).json.script; $e = $null; [void][Management.Automation.Language.Parser]::ParseInput([string]$sc, [ref]$null, [ref]$e); if (-not $sc -or $e.Count) { $bad += $id } }; @{ ok = (@('ip_renew', 'wifi_power', 'mic_allow', 'touchpad_on' | Where-Object { $cat -notcontains $_ }).Count -eq 0 -and $bad.Count -eq 0); actual = "illisibles : $($bad -join ',')" } }
T 'Interface : carte « Réparations sans fenêtre Windows »' 'rtask-card' { @{ ok = ($html.Contains('id="rtask-card"') -and $html.Contains('loadAutofix();loadRt()')); actual = 'contrôle' } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.11.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.11.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1110.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
