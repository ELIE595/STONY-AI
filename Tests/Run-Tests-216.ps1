# Tests 2.16 : réponses instantanées, auto-test, caches des navigateurs fermés, rapports d'erreurs, corbeille, résumé.
# Hôte isolé sans Ollama : dossiers AppData local, corbeille et Temp de test, jamais les vrais.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-216.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-216-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$old = (Get-Date).AddDays(-40)
function OldFile($p, [int]$kb, $when = $old) { New-Item -ItemType Directory -Path (Split-Path $p) -Force | Out-Null; [IO.File]::WriteAllBytes($p, (New-Object byte[] ($kb * 1024))); (Get-Item -LiteralPath $p).LastWriteTime = $when }
$fakeTemp = Join-Path $tmp 'Temp'; $fakeLa = Join-Path $tmp 'Local'; $fakeBin = Join-Path $tmp 'Bin'; New-Item -ItemType Directory -Path $fakeTemp, $fakeLa, $fakeBin -Force | Out-Null
$edgeDef = Join-Path $fakeLa 'Microsoft\Edge\User Data\Default'
OldFile (Join-Path $edgeDef 'Cache\Cache_Data\f_000001') 50 (Get-Date); OldFile (Join-Path $edgeDef 'Cache\Cache_Data\f_000002') 50 (Get-Date); OldFile (Join-Path $edgeDef 'Code Cache\js\abc') 20 (Get-Date)
OldFile (Join-Path $edgeDef 'Cookies') 4 (Get-Date); OldFile (Join-Path $edgeDef 'Login Data') 4 (Get-Date)
OldFile (Join-Path $fakeLa 'CrashDumps\app.exe.100.dmp') 30; OldFile (Join-Path $fakeLa 'CrashDumps\app.exe.200.dmp') 30 (Get-Date)
OldFile (Join-Path $fakeLa 'Microsoft\Windows\WER\ReportArchive\AppCrash_x\Report.wer') 10
function RecycleItem([string]$id, $deleted, [switch]$Folder) {
    $b = New-Object byte[] 40; [BitConverter]::GetBytes([long]2).CopyTo($b, 0); [BitConverter]::GetBytes([long]2048).CopyTo($b, 8); [BitConverter]::GetBytes($deleted.ToFileTimeUtc()).CopyTo($b, 16)
    [IO.File]::WriteAllBytes((Join-Path $fakeBin ('$I' + $id)), $b)
    if ($Folder) { New-Item -ItemType Directory -Path (Join-Path $fakeBin ('$R' + $id)) -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $fakeBin ('$R' + $id + '\dedans.txt')), 'x') } else { [IO.File]::WriteAllBytes((Join-Path $fakeBin ('$R' + $id)), (New-Object byte[] 2048)) }
}
RecycleItem 'OLD001.txt' (Get-Date).AddDays(-40); RecycleItem 'OLD002' (Get-Date).AddDays(-35) -Folder; RecycleItem 'NEW003.pdf' (Get-Date).AddDays(-5)
$env:TEMP = $fakeTemp; $env:TMPDIR = $fakeTemp; $env:STONY_LOCALAPPDATA = $fakeLa; $env:STONY_RECYCLE_DIR = $fakeBin; $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Downloads')
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
New-Item -ItemType Directory -Path (Join-Path $env:APPDATA 'STONY AI') -Force | Out-Null; if (-not (Test-Path (Join-Path $env:APPDATA 'STONY AI/settings.json'))) { [IO.File]::WriteAllText((Join-Path $env:APPDATA 'STONY AI/settings.json'), '{"ollamaUrl":"http://127.0.0.1:9"}') }   # IA absente simulée, même si Ollama tourne sur ce PC
$env:STONY_TEST_IGNORE_RUNNING = '1'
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

function Q($q) { (Api 'POST' '/api/quick' @{ q = $q }).json.answer }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Instantané : espace disque' 'Go libres' { $a = Q "combien d'espace disque il me reste ?"; @{ ok = ([string]$a -match 'Go libres'); actual = $a } }
T 'Instantané : version' $StonyVer { $a = Q 'quelle version de stony ai ?'; @{ ok = ([string]$a -match [regex]::Escape($StonyVer)); actual = $a } }
T 'Instantané : heure' 'Nous sommes le' { $a = Q 'quelle heure est-il'; @{ ok = ([string]$a -like 'Nous sommes le*'); actual = $a } }
T 'Instantané : durée d allumage' 'tourne depuis' { $a = Q 'depuis quand mon pc est allumé ?'; @{ ok = ([string]$a -match 'tourne depuis \d+ h'); actual = $a } }
T 'Instantané : RAM selon la mesure réelle' 'Mémoire vive si mesurée, sinon rien d inventé' { $pts = @(); for ($i = 0; $i -lt 30 -and -not $pts.Count; $i++) { $pts = @((Api 'GET' '/api/metrics' $null).json.points); if (-not $pts.Count) { Start-Sleep -Milliseconds 700 } }; $ram = if ($pts.Count) { $pts[-1].ram } else { $null }; $a = Q 'combien de ram utilisée ?'; $ok = if ($null -ne $ram) { [string]$a -like 'Mémoire vive*' } else { $null -eq $a }; @{ ok = $ok; actual = "ram_mesuree=$ram reponse=$a" } }
T 'Instantané : une demande de conseil va à l IA' 'null' { $a = Q "comment libérer de l'espace disque ?"; @{ ok = ($null -eq $a); actual = "reponse=$a" } }
T 'Instantané : question libre va à l IA' 'null' { $a = Q 'écris-moi un poème sur la mer'; @{ ok = ($null -eq $a); actual = "reponse=$a" } }
T 'Instantané : question longue va à l IA' 'null' { $a = Q ('combien d espace disque ' + ('vraiment ' * 12)); @{ ok = ($null -eq $a); actual = "reponse=$a" } }
T 'Auto-test : structure et IA absente signalée comme bloquante' 'ia=crit, conseil fourni' { $r = Api 'GET' '/api/selftest' $null; $ia = @($r.json.items | Where-Object id -eq 'ia')[0]; $ids = @($r.json.items | ForEach-Object id); @{ ok = ($r.code -eq 200 -and $ia.status -eq 'crit' -and [bool]$ia.fix -and $ids -contains 'moteur' -and $ids -contains 'donnees' -and $ids -contains 'entretien' -and $r.json.crit -ge 1); actual = "ids=$($ids -join ',') resume=$($r.json.summary)" } }
T 'Auto-test : dossier des données accessible' 'donnees=ok' { $r = Api 'GET' '/api/selftest' $null; $d = @($r.json.items | Where-Object id -eq 'donnees')[0]; @{ ok = ($d.status -eq 'ok'); actual = "$($d.status) $($d.detail)" } }
T 'Corbeille : option désactivée par défaut, rien d effacé' 'recycle=False, 3 $I' { $r = Api 'POST' '/api/maintenance' @{ enabled = $true }; $n = @(Get-ChildItem -LiteralPath $fakeBin -Force -Filter '$I*').Count; @{ ok = ($r.json.status.recycle -eq $false -and $n -eq 3); actual = "recycle=$($r.json.status.recycle) I=$n" } }
T 'Navigateurs : cache Edge vidé, cookies et mots de passe gardés' 'cache vide, Cookies + Login Data présents' { $left = @(Get-ChildItem -LiteralPath (Join-Path $edgeDef 'Cache') -Recurse -File -ErrorAction SilentlyContinue).Count + @(Get-ChildItem -LiteralPath (Join-Path $edgeDef 'Code Cache') -Recurse -File -ErrorAction SilentlyContinue).Count; $ok = $left -eq 0 -and (Test-Path (Join-Path $edgeDef 'Cookies')) -and (Test-Path (Join-Path $edgeDef 'Login Data')); @{ ok = $ok; actual = "fichiers_cache_restants=$left" } }
T 'Rapports d erreurs : vieux supprimés, récent gardé' 'ancien .dmp et .wer supprimés' { $ok = -not (Test-Path (Join-Path $fakeLa 'CrashDumps\app.exe.100.dmp')) -and (Test-Path (Join-Path $fakeLa 'CrashDumps\app.exe.200.dmp')) -and -not (Test-Path (Join-Path $fakeLa 'Microsoft\Windows\WER\ReportArchive\AppCrash_x')); @{ ok = $ok; actual = ((Get-ChildItem (Join-Path $fakeLa 'CrashDumps') -Name) -join ',') } }
T 'Corbeille : activation = éléments de plus de 30 jours effacés, récent gardé' 'OLD001 et OLD002 effacés, NEW003 gardé' { $r = Api 'POST' '/api/maintenance' @{ recycle = $true }; $names = @(Get-ChildItem -LiteralPath $fakeBin -Force -Name); $ok = ($names -notcontains '$IOLD001.txt') -and ($names -notcontains '$ROLD001.txt') -and ($names -notcontains '$ROLD002') -and ($names -contains '$INEW003.pdf') -and ($names -contains '$RNEW003.pdf'); @{ ok = $ok; actual = ($names -join ',') + ' | ' + (@($r.json.first.done) -join ' | ') } }
T 'Résumé : 7 derniers jours calculé' 'week.actions >= 3' { $r = Api 'GET' '/api/maintenance' $null; @{ ok = ([int]$r.json.week.actions -ge 3 -and [string]$r.json.week.text -match 'Mo libérés'); actual = $r.json.week.text } }
T 'Instantané : bilan de l entretien' '7 derniers jours' { $a = Q "qu'est-ce que l'entretien a fait cette semaine ?"; @{ ok = ([string]$a -like 'Ces 7 derniers jours*'); actual = $a } }
T 'Modèle gardé chargé 60 minutes (1.3.1)' 'keep_alive 60m partout' { $src = Get-Content -LiteralPath (Join-Path $root 'StonyAI.ps1') -Raw; @{ ok = ($src -notmatch "keep_alive = '5m'" -and ([regex]::Matches($src, "keep_alive = '60m'")).Count -ge 3); actual = "60m=$(([regex]::Matches($src, "keep_alive = '60m'")).Count)" } }
T 'Interface : auto-test, corbeille, réponses instantanées, chronométrage' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ok = $h.Contains('id="selftest-card"') -and $h.Contains('id="selftest-alert"') -and $h.Contains('id="maint-rc"') -and $h.Contains("'/api/quick'") -and $h.Contains('Premier mot en') -and $h.Contains('CARTE SYSTÈME'); @{ ok = $ok; actual = "ok=$ok" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-216.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
