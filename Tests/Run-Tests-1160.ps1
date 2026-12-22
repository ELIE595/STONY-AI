# Tests 1.16.0 : santé du PC et Accueil en profondeur (plan pour remonter la note, « différent d'habitude », contrôles illisibles).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1160.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1160-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

# Faux relevés : contrôles, dernière heure, 10 jours de mesures, démarrages, plantages, notes passées.
$fc = Join-Path $tmp 'checks.json'
@(@{ id = 'defender'; title = 'Microsoft Defender'; status = 'crit'; value = 'Antivirus False / temps reel False' }, @{ id = 'fw-Public'; title = 'Pare-feu Public'; status = 'crit'; value = 'desactive' },
  @{ id = 'disk'; title = 'Stockage C:'; status = 'warn'; value = '85 % utilises' }, @{ id = 'uptime'; title = 'Dernier démarrage'; status = 'warn'; value = 'il y a 31 jour(s)' },
  @{ id = 'zzz-inconnu'; title = 'Contrôle sans action'; status = 'warn'; value = '' }, @{ id = 'ram'; title = 'Memoire vive'; status = 'ok'; value = '40 % utilises' },
  @{ id = 'temperature'; title = 'Température'; status = 'unavailable' }, @{ id = 'gpu'; title = 'Carte graphique'; status = 'unavailable' }) | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $fc -Encoding UTF8
$env:STONY_FAKE_CHECKS = $fc
$env:STONY_FAKE_USUALNOW = '{"cpu":15,"ram":80,"disk":72}'
$fb = Join-Path $tmp 'boots.json'; '{"secs":[95,40,42,38,41,45]}' | Set-Content -LiteralPath $fb -Encoding UTF8; $env:STONY_FAKE_BOOTSFILE = $fb
$env:STONY_FAKE_CRASHLOG = (@((Get-Date).AddDays(-1).ToString('o'), (Get-Date).AddDays(-2).ToString('o'), (Get-Date).AddDays(-3).ToString('o')) | ConvertTo-Json -Compress)
$sd0 = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd0 -Force | Out-Null
$dmL = @(for ($i = 10; $i -ge 1; $i--) { @{ d = (Get-Date).AddDays(-$i).ToString('yyyy-MM-dd'); n = 600; cpu = 10; ram = 50; disk = (60 + (10 - $i)); diskLast = (60 + (10 - $i)) } | ConvertTo-Json -Compress })
[IO.File]::WriteAllLines((Join-Path $sd0 'daily-metrics.jsonl'), [string[]]$dmL)
$hsL = @(for ($i = 10; $i -ge 1; $i--) { @{ d = (Get-Date).AddDays(-$i).ToString('yyyy-MM-dd'); score = 90; crit = 0; warn = 1; problems = @() } | ConvertTo-Json -Compress })
[IO.File]::WriteAllLines((Join-Path $sd0 'health-scores.jsonl'), [string[]]$hsL)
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




$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
$pl = $null; for ($i = 0; $i -lt 20; $i++) { $pl = (Api 'GET' '/api/health/plan' $null).json; if (@($pl.items).Count) { break }; Start-Sleep -Milliseconds 500 }
T 'Plan : la note et la note atteignable après correction' '20 → 100' { @{ ok = ($pl.score -eq 20 -and $pl.after -eq 100); actual = "$($pl.score) → $($pl.after)" } }
T 'Plan : les points critiques d''abord (+25), puis les points à surveiller (+10)' 'ordre' { $p = @($pl.items | ForEach-Object { $_.points }); @{ ok = (($p -join ',') -eq '25,25,10,10,10'); actual = ($p -join ',') } }
T 'Plan : chaque point a une action en français et en anglais' '5 actions' { $bad = @($pl.items | Where-Object { -not $_.fr -or -not $_.en }); @{ ok = (@($pl.items).Count -eq 5 -and $bad.Count -eq 0); actual = "$(@($pl.items).Count) points, $($bad.Count) sans texte" } }
T 'Plan : le bon outil pour chaque point (antivirus, pare-feu, espace, redémarrage)' 'outils' { $m = @{}; foreach ($x in $pl.items) { $m[$x.id] = [string]$x.tool }; @{ ok = ($m['defender'] -eq 'card:security' -and $m['fw-Public'] -eq 'card:security' -and $m['disk'] -eq 'card:space' -and $m['uptime'] -eq '' -and $m['zzz-inconnu'] -eq ''); actual = (($m.Keys | Sort-Object | ForEach-Object { "$_=$($m[$_])" }) -join ' ') } }
T 'Plan : les outils proposés existent tous dans STONY AI' 'tous connus' { $ids = @((Api 'GET' '/api/assist/tools' $null).json.items | ForEach-Object id); $miss = @(); $fixKeys = [regex]::Matches($srvTxt, "tool = '([a-z]+:[a-z_]+)'; fr = ") | ForEach-Object { $_.Groups[1].Value }; foreach ($t in $fixKeys) { if ($ids -notcontains $t) { $miss += $t } }; @{ ok = (@($fixKeys).Count -ge 15 -and $miss.Count -eq 0); actual = "$(@($fixKeys).Count) outils ; inconnus : $($miss -join ', ')" } }
T 'Plan : les contrôles illisibles sont nommés, sans retirer de points' 'Température, Carte graphique' { $u = @($pl.unavailable); @{ ok = ($u -contains 'Température' -and $u -contains 'Carte graphique' -and $pl.read -eq 6 -and $pl.total -eq 8); actual = "$($u -join ', ') ; lus $($pl.read)/$($pl.total)" } }
T 'Plan : même note que le bilan de la semaine' 'identique' { $w = (Api 'GET' '/api/health/weekly' $null).json; @{ ok = ($w.now.score -eq $pl.score); actual = "$($w.now.score) / $($pl.score)" } }

$us = (Api 'GET' '/api/health/usual' $null).json
$byK = @{}; foreach ($x in $us.items) { $byK[[string]$x.key] = $x }
T 'Habitude : 10 jours de mesures suffisent pour comparer' 'ready, 10 jours' { @{ ok = ($us.ready -and $us.days -eq 10 -and $us.need -eq 5); actual = "ready=$($us.ready) jours=$($us.days)" } }
T 'Habitude : mémoire à 80 % au lieu de 50 % → signalée' 'ram' { $x = $byK['ram']; @{ ok = ($x -and $x.now -eq 80 -and $x.usual -eq 50 -and $x.level -eq 'warn' -and $x.tool -eq 'card:slow'); actual = "$($x.now) / $($x.usual)" } }
T 'Habitude : processeur à 15 % au lieu de 10 % → pas d''alerte (écart trop petit)' 'pas cpu' { @{ ok = (-not $byK.ContainsKey('cpu')); actual = ($byK.Keys -join ',') } }
T 'Habitude : disque rempli de 9 points en 7 jours' 'diskgrow' { $x = $byK['diskgrow']; @{ ok = ($x -and $x.delta -ge 3 -and $x.now -eq 72); actual = "delta=$($x.delta) now=$($x.now) usual=$($x.usual)" } }
T 'Habitude : démarrage en 95 s au lieu d''environ 41 s' 'boot' { $x = $byK['boot']; @{ ok = ($x -and $x.now -eq 95 -and $x.usual -eq 41 -and $x.tool -eq 'card:startup'); actual = "$($x.now) / $($x.usual)" } }
T 'Habitude : 3 plantages cette semaine, aucun avant' 'crash' { $x = $byK['crash']; @{ ok = ($x -and $x.now -eq 3 -and $x.usual -eq 0); actual = "$($x.now) / $($x.usual)" } }
T 'Habitude : note tombée à 20 au lieu de 90' 'score' { $x = $byK['score']; @{ ok = ($x -and $x.now -eq 20 -and $x.usual -eq 90 -and $x.tool -eq 'plan'); actual = "$($x.now) / $($x.usual)" } }
T 'Habitude : les alertes d''abord, l''information ensuite' 'warn avant info' { $l = @($us.items | ForEach-Object level); $fi = [array]::IndexOf($l, 'info'); $lw = [array]::LastIndexOf($l, 'warn'); @{ ok = ($fi -lt 0 -or $fi -gt $lw); actual = ($l -join ',') } }
T 'Habitude : comparaison avec ce PC seulement, rien d''envoyé' 'note' { @{ ok = ([string]$us.note -match 'ce PC' -and [string]$us.note -match 'rien n''est envoy'); actual = [string]$us.note } }
T 'Médiane : fonction présente (base de la comparaison)' 'présente' { $ok = ($srvTxt -match 'function MedianOf'); @{ ok = $ok; actual = "$ok" } }

T 'Accueil : cartes « Différent d''habitude » et « Remonter la note » présentes' 'cartes' { @{ ok = ($html -match 'id="usual-card"' -and $html -match 'id="plan-card"' -and $html -match 'async function loadPlan' -and $html -match 'async function loadUsual' -and $html -match 'loadPlan\(\);loadUsual\(\)'); actual = 'ok' } }
T 'Accueil : chaque phrase « habitude » a son modèle de texte' '8 modèles' { $keys = 'ram', 'cpu', 'diskgrow', 'boot', 'bootfast', 'crash', 'score', 'scoreup'; $miss = @($keys | Where-Object { $html -notmatch ("\b" + $_ + ":\['") }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ',')" } }
T 'Interface : nouveaux textes traduits (es, ar, sw)' 'traduits' { $miss = @(foreach ($k in "Différent d’habitude", 'Remonter la note de votre PC', 'Corriger', 'À regarder', "Le dernier démarrage a pris {N} s, d’habitude {U} s.", 'Rallumer le pare-feu de Windows.') { foreach ($n in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $n={"); $j = $html.IndexOf('"' + $k + '":', $i); if ($j -lt 0 -or $j -gt $html.IndexOf('};', $i)) { "$n/$k" } } }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ', ')" } }
T 'Sécurité : les faux relevés ne marchent qu''en mode test' 'AfJ' { @{ ok = ($srvTxt -match "fkc = AfJ 'CHECKS'" -and $srvTxt -match "function AfFake\(\[string\]\`$n\) \{ if \(\`$S\.TestMode\)"); actual = 'ok' } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.16.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.16.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1160.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
