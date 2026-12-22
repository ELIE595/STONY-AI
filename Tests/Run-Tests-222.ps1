# Tests 2.22 : pourquoi c'est lent (mesures simulées), fuites mémoire, prévision du disque plein, carte de l'espace.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-222.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-222-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$dataDir = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
$now = [DateTimeOffset]::Now.ToUnixTimeSeconds()
$ph = for ($i = 7; $i -ge 0; $i--) { @{ t = $now - $i * 1200; p = @(@{ n = 'chrome'; mb = 1500 + (7 - $i) * 120 }, @{ n = 'explorer'; mb = 300 + (($i % 2) * 5) }) } | ConvertTo-Json -Compress -Depth 4 }
Set-Content -LiteralPath (Join-Path $dataDir 'proc-history.jsonl') -Value $ph -Encoding UTF8
$hist = for ($i = 10 * 48; $i -ge 0; $i--) { @{ t = $now - $i * 1800; h = 0; cpu = 10; ram = 50; disk = [math]::Round(80 - $i * 1800 / 86400 * 0.5, 2) } | ConvertTo-Json -Compress }
Set-Content -LiteralPath (Join-Path $dataDir 'history.jsonl') -Value $hist -Encoding UTF8
$udir = Join-Path $tmp 'Perso'; New-Item -ItemType Directory -Path (Join-Path $udir 'Videos\Vacances'), (Join-Path $udir 'Docs\Travail') -Force | Out-Null
foreach ($x in @(@('Videos\Vacances\film.mp4', 30MB), @('Videos\Vacances\clip.mp4', 5MB), @('Docs\Travail\rapport.pdf', 2MB), @('Docs\notes.txt', 10KB))) { $fs = [IO.File]::Create((Join-Path $udir $x[0])); $fs.SetLength($x[1]); $fs.Close() }
$env:STONY_USER_DIRS = $udir; $env:STONY_FAKE_METRICS = '{"cpu":92,"ram":91,"disk":96,"rx":6291456}'
$env:STONY_FAKE_PROCS = '[{"n":"chrome","cpu":45,"mb":2600},{"n":"MsMpEng","cpu":30,"mb":250},{"n":"explorer","cpu":2,"mb":300}]'
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = $udir; $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null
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

T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Lenteur : causes expliquées (processeur, mémoire, disque, téléchargement, antivirus)' 'crit + 5 causes' { $r = Api 'GET' '/api/slow' $null; $t = (@($r.json.causes) | ForEach-Object text) -join ' | '; $ok = $r.json.level -eq 'crit' -and $t -match 'processeur est très occupé' -and $t -match 'chrome \(45' -and $t -match 'mémoire vive est presque pleine' -and $t -match 'disque système est presque plein' -and $t -match 'téléchargement' -and $t -match 'Defender'; @{ ok = $ok; actual = $t } }
T 'Lenteur : conseils sans jamais fermer à la place de l utilisateur' 'conseil « fermez-le vous-même »' { $r = Api 'GET' '/api/slow' $null; $a = (@($r.json.causes) | ForEach-Object advice) -join ' | '; @{ ok = ($a -match 'fermez-le vous-même' -and $a -match 'ne ferme rien'); actual = $a } }
T 'Fuites mémoire : programme qui grossit sans arrêt repéré, stable ignoré' 'chrome seul' { $r = Api 'GET' '/api/leaks' $null; $n = @($r.json.items | ForEach-Object name); @{ ok = ($n -contains 'chrome' -and $n -notcontains 'explorer' -and @($r.json.items)[0].growthMb -ge 800); actual = (($r.json.items | ForEach-Object { "$($_.name) +$($_.growthMb) Mo en $($_.hours) h" }) -join ', ') } }
T 'Fuites mémoire : citées dans l analyse de lenteur' 'chrome grossit' { $r = Api 'GET' '/api/slow' $null; @{ ok = ((@($r.json.causes) | ForEach-Object text) -join ' ' -match 'chrome grossit sans arrêt'); actual = 'ok' } }
T 'Disque plein : tendance calculée (0,5 point par jour)' 'pente ~0,5, jours ~40' { $r = Api 'GET' '/api/disk/forecast' $null; @{ ok = ($r.json.ok -and [double]$r.json.slopePerDay -ge 0.4 -and [double]$r.json.slopePerDay -le 0.6 -and [int]$r.json.days -ge 30 -and [int]$r.json.days -le 50); actual = $r.json.text } }
T 'Disque plein : réponse instantanée dans l assistant' 'plein dans environ' { $a = (Api 'POST' '/api/quick' @{ q = 'quand mon disque sera plein ?' }).json.answer; @{ ok = ([string]$a -match 'plein dans environ'); actual = $a } }
T 'Espace : dossiers les plus lourds en premier' 'Videos\Vacances en tête' { $r = Api 'GET' '/api/space' $null; $f = @($r.json.folders); @{ ok = ($f[0].path -like '*Vacances' -and $f[0].mb -ge 34 -and $f.Count -ge 2 -and @($r.json.bigFiles)[0].name -eq 'film.mp4'); actual = (($f | ForEach-Object { "$(Split-Path $_.path -Leaf)=$($_.mb) Mo" }) -join ', ') } }
T 'Espace : ouverture limitée aux éléments analysés' 'ok=False' { $r = Api 'POST' '/api/space/reveal' @{ path = '/etc' }; @{ ok = ($r.json.ok -eq $false); actual = $r.json.error } }
T 'Chronologie : services qui plantent pris en compte' 'source services annoncée' { $r = Api 'GET' '/api/timeline?days=7' $null; @{ ok = ($r.json.sources.PSObject.Properties.Name -contains 'services'); actual = "services=$($r.json.sources.services)" } }
T 'Interface : cartes lenteur et espace' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; @{ ok = ($h.Contains('id="slow-card"') -and $h.Contains('id="space-card"') -and $h.Contains("'/api/slow'") -and $h.Contains('CARTE SYSTÈME')); actual = 'ok' } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-222.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
