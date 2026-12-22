# Tests 1.11.1 : programmes gourmands, fuites de mémoire, sonde réseau, veille, notifications, usure des disques. (Ancien en-tête : Tests 2.32 : réparations automatiques lot 1 (proxy, démarrage, alimentation, OneDrive, caches, téléchargements inachevés, plantages, redémarrage, barre des tâches).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-232.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1111-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $true; monthlyReport = $false; batterySaver = $true } | ConvertTo-Json))
New-Item -ItemType Directory -Path (Join-Path $tmp 'STONY AI') -Force | Out-Null
$sd0 = Join-Path $tmp 'STONY AI'
$pcf = Join-Path $tmp 'procs.json'; function Procs($k) { [IO.File]::WriteAllText($pcf, (@(@{ id = 101; name = 'Rendu'; cpu = (1000 + 2160 * $k); win = $true; path = 'C:\Apps\Rendu.exe' }, @{ id = 102; name = 'MsMpEng'; cpu = (500 + 2400 * $k); win = $false; path = '' }, @{ id = 103; name = 'JeuVideo'; cpu = (10 + 2400 * $k); win = $true; path = 'D:\SteamLibrary\steamapps\common\Jeu\jeu.exe' }, @{ id = 104; name = 'Calme'; cpu = (5 + 10 * $k); win = $true; path = '' }) | ConvertTo-Json -Compress)) }; Procs 0
$env:STONY_FAKE_PROCSFILE = $pcf; $env:STONY_FAKE_PROCDT = '300'; $env:STONY_FAKE_CORES = '8'
$t0 = [DateTimeOffset]::Now.ToUnixTimeSeconds(); $lines = @(); for ($i = 0; $i -lt 7; $i++) { $lines += (@{ t = $t0 - (6 - $i) * 1500; p = @(@{ n = 'chrome'; mb = 800 + 150 * $i }, @{ n = 'stable'; mb = 300 }) } | ConvertTo-Json -Compress -Depth 4) }; [IO.File]::WriteAllLines((Join-Path $sd0 'proc-history.jsonl'), $lines)
$npf = Join-Path $tmp 'netprobe.json'; [IO.File]::WriteAllText($npf, '{"gw":4,"inet":-1}'); $env:STONY_FAKE_NETPROBEFILE = $npf
$env:STONY_HAS_BATTERY = '1'; $env:STONY_FAKE_UPTIMEDAYS = '4'; $env:STONY_FAKE_SLEEPEVENTS = '0'; $env:STONY_FAKE_NOTIFSITES = '4'
$dr = Join-Path $tmp 'diskrel.json'; [IO.File]::WriteAllText($dr, '[{"id":"S1|Samsung SSD 870","name":"Samsung SSD 870","media":"SSD","health":"Healthy","predict":false,"wear":null,"readErr":null,"temp":null,"hours":9000},{"id":"S2|Vieux SSD","name":"Vieux SSD","media":"SSD","health":"Healthy","predict":false,"wear":93,"readErr":0,"temp":40,"hours":30000}]'); $env:STONY_FAKE_DISKREL = $dr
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
$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
$r1 = Run; Procs 1; $r2 = Run; Procs 2; $r3 = Run
T 'Processeur : rien après 5 minutes, alerte après 10 minutes à 90 %' '1 alerte au 3e relevé' { $c2 = @(LogOf $r2 'hog').Count; $c = @(LogOf $r3 'hog'); @{ ok = ($c2 -eq 0 -and $c.Count -eq 1 -and $c[0].text -match '^« Rendu » utilise presque tout le processeur' -and $c[0].text -match 'Programme figé'); actual = "$c2 puis $($c.Count) : $($c[0].text)" } }
T 'Processeur : antivirus, jeux et programmes calmes jamais signalés' 'seulement Rendu' { $t = (@(LogOf $r3 'hog') | ForEach-Object text) -join ' | '; @{ ok = ($t -notmatch 'MsMpEng|JeuVideo|Calme'); actual = $t } }
T 'Processeur : pas de nouvelle alerte le même jour' '1' { Procs 3; $r4 = Run; @{ ok = (@(LogOf $r4 'hog').Count -eq 1); actual = "$(@(LogOf $r4 'hog').Count)" } }
T 'Mémoire : programme qui grossit sans arrêt signalé, programme stable non' 'chrome' { $c = @(LogOf $r1 'leak'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match '^« chrome » grossit sans arrêt' -and $c[0].text -notmatch 'stable'); actual = $c[0].text } }
T 'Réseau : box qui répond mais Internet coupé 3 fois sur 6 h → c''est le fournisseur' 'netprobe' { $c = @(LogOf $r3 'netprobe'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match 'box ou du fournisseur'); actual = $c[0].text } }
T 'Réseau : historique des 12 derniers relevés gardé' '3 relevés' { $j = Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json; @{ ok = (@($j.state.netHist).Count -ge 3 -and [int]@($j.state.netHist)[-1].gw -eq 4); actual = "$(@($j.state.netHist).Count)" } }
T 'Veille : portable sans veille depuis 3 jours → « Voir ce qui empêche la mise en veille »' 'sleep_check' { $c = @(LogOf $r1 'sleepblock'); @{ ok = ($c.Count -eq 1 -and $c[0].repair -eq 'sleep_check'); actual = $c[0].text } }
T 'Notifications : 4 sites autorisés → prévenir' 'notifsites' { $c = @(LogOf $r1 'notifsites'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match '^4 sites'); actual = $c[0].text } }
T 'Usure : lecture administrateur lancée par la tâche Windows, jamais par une fenêtre' 'disk_wear par la tâche' { $jx = Get-Content (Join-Path $sd "autofix.json") -Raw; $rpx = $(if (Test-Path (Join-Path $sd "repairs.jsonl")) { Get-Content (Join-Path $sd "repairs.jsonl") -Raw } else { "" }); $q = Join-Path $sd 'repair-request.json.last'; $j = $null; if (Test-Path $q) { $j = Get-Content $q -Raw | ConvertFrom-Json }; @{ ok = ($j.id -eq 'disk_wear'); actual = (($j | ConvertTo-Json -Compress) + " DW=" + ([regex]::Match($jx, "dwLast[^,]*").Value) + " REP=" + $rpx.Substring(0, [math]::Min(200, $rpx.Length))) } }
T 'Usure : résultat de la lecture administrateur repris (41 %) pour le disque sans valeur' 'wear=41' { Add-Content -LiteralPath (Join-Path $sd 'repairs.jsonl') -Value ((@{ at = (Get-Date).AddDays(-1).ToString('o'); id = 'disk_wear'; state = 'done'; steps = @(@{ name = 'Usure des disques'; ok = $true; out = 'disk=Samsung SSD 870;wear=41;readErr=0;temp=36 | disk=Vieux SSD;wear=;readErr=;temp=' }) } | ConvertTo-Json -Compress -Depth 5)); $d = (Api 'GET' '/api/disk/predict' $null).json; $x = @($d.disks | Where-Object name -eq 'Samsung SSD 870')[0]; @{ ok = ([int]$x.wear -eq 41); actual = "wear=$($x.wear)" } }
T 'Usure : disque usé à 93 % → alerte' 'diskwear' { $c = @(LogOf $r1 'diskwear'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match 'Vieux SSD'); actual = $c[0].text } }
T 'Nouvelles surveillances listées' '6 clés' { $k = @((Run).status.kinds | ForEach-Object key); $miss = @('hog', 'leak', 'netprobe', 'sleepblock', 'notifsites', 'diskwear' | Where-Object { $k -notcontains $_ }); @{ ok = ($miss.Count -eq 0); actual = "manquantes : $($miss -join ',')" } }
T 'Nouvelles réparations en lecture seule : sleep_check, disk_wear, scripts lisibles' '2' { $bad = @(); foreach ($id in 'sleep_check', 'disk_wear') { $sc = (Api 'POST' '/api/repairs' @{ id = $id; restore = $false; dryRun = $true }).json.script; $e = $null; [void][Management.Automation.Language.Parser]::ParseInput([string]$sc, [ref]$null, [ref]$e); if (-not $sc -or $e.Count) { $bad += $id } }; @{ ok = ($bad.Count -eq 0); actual = "illisibles : $($bad -join ',')" } }
T 'Anglais : toutes les alertes ont un modèle de traduction' 'aucun français' { $i = $html.IndexOf('const EN_BE_R='); $j = $html.IndexOf('.map(', $i); $rx = $html.Substring($i + 14, $j - $i - 14) | ConvertFrom-Json; $miss = @(); foreach ($l in @((Run).status.log)) { $ok = $false; foreach ($r in $rx) { if ([regex]::IsMatch([string]$l.text, [string]$r[0])) { $ok = $true; break } }; if (-not $ok) { $miss += $l.text } }; @{ ok = ($miss.Count -eq 0); actual = "sans modèle : $(($miss | Select-Object -First 2) -join ' | ')" } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.11.1' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.11.1'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1111.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
