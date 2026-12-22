# Tests de l'entretien automatique 2.15 : nettoyage des fichiers temporaires, rangement annulable des Téléchargements,
# arrêt d'urgence respecté, désactivation. Hôte isolé : dossiers Temp et Téléchargements de test, jamais les vrais.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-215.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-215-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$fakeTemp = Join-Path $tmp 'Temp'; $fakeDl = Join-Path $tmp 'Downloads'; New-Item -ItemType Directory -Path $fakeTemp, $fakeDl -Force | Out-Null
$old = (Get-Date).AddDays(-40)
function OldFile($p, [int]$kb) { [IO.File]::WriteAllBytes($p, (New-Object byte[] ($kb * 1024))); $it = Get-Item -LiteralPath $p; $it.CreationTime = $old; $it.LastWriteTime = $old }
OldFile (Join-Path $fakeTemp 'vieux1.tmp') 300; OldFile (Join-Path $fakeTemp 'vieux2.log') 200; [IO.File]::WriteAllText((Join-Path $fakeTemp 'recent.tmp'), 'x')
OldFile (Join-Path $fakeDl 'photo.jpg') 5; OldFile (Join-Path $fakeDl 'facture.pdf') 5; OldFile (Join-Path $fakeDl 'setup.exe') 5; OldFile (Join-Path $fakeDl 'inconnu.xyz') 5; OldFile (Join-Path $fakeDl 'encours.crdownload') 5
[IO.File]::WriteAllText((Join-Path $fakeDl 'nouveau.pdf'), 'x')
$env:TEMP = $fakeTemp; $env:TMPDIR = $fakeTemp; $env:STONY_DOWNLOADS_DIR = $fakeDl; $env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin')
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

$rang = Join-Path $fakeDl 'Rangé par STONY AI'
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Entretien : désactivé par défaut' 'enabled=False' { $r = Api 'GET' '/api/maintenance' $null; @{ ok = ($r.code -eq 200 -and $r.json.enabled -eq $false -and $r.json.downloads -eq $false); actual = "enabled=$($r.json.enabled) downloads=$($r.json.downloads)" } }
T 'Entretien : rien ne se passe tant qu il est désactivé' 'reason=off, fichiers intacts' { $r = Api 'POST' '/api/maintenance/tick' @{ force = $true }; @{ ok = ($r.json.ran -eq $false -and $r.json.reason -eq 'off' -and (Test-Path (Join-Path $fakeTemp 'vieux1.tmp')) -and (Test-Path (Join-Path $fakeDl 'photo.jpg'))); actual = "reason=$($r.json.reason)" } }
T 'Entretien : activation = premier passage immédiat sans autre confirmation' 'temp nettoyé + Téléchargements rangés' { $r = Api 'POST' '/api/maintenance' @{ enabled = $true; downloads = $true }; $d = @($r.json.first.done); @{ ok = ($r.json.ok -and $r.json.status.enabled -and $r.json.first.ran -and $d.Count -ge 2); actual = ($d -join ' | ') } }
T 'Nettoyage : vieux fichiers temporaires supprimés, récent gardé' 'vieux supprimés, recent.tmp gardé' { $ok = -not (Test-Path (Join-Path $fakeTemp 'vieux1.tmp')) -and -not (Test-Path (Join-Path $fakeTemp 'vieux2.log')) -and (Test-Path (Join-Path $fakeTemp 'recent.tmp')); @{ ok = $ok; actual = ((Get-ChildItem $fakeTemp -Name) -join ',') } }
T 'Nettoyage : espace libéré comptabilisé' 'freedMb >= 0.4' { $r = Api 'GET' '/api/maintenance' $null; @{ ok = ([double]$r.json.freedMb -ge 0.4); actual = "freedMb=$($r.json.freedMb)" } }
T 'Rangement : fichiers classés par type' 'Images, Documents, Installateurs, Autres' { $ok = (Test-Path (Join-Path $rang 'Images\photo.jpg')) -and (Test-Path (Join-Path $rang 'Documents\facture.pdf')) -and (Test-Path (Join-Path $rang 'Installateurs\setup.exe')) -and (Test-Path (Join-Path $rang 'Autres\inconnu.xyz')); @{ ok = $ok; actual = ((Get-ChildItem $rang -Recurse -File -Name) -join ',') } }
T 'Rangement : fichiers récents et téléchargements en cours non touchés' 'nouveau.pdf et .crdownload restés' { $ok = (Test-Path (Join-Path $fakeDl 'nouveau.pdf')) -and (Test-Path (Join-Path $fakeDl 'encours.crdownload')); @{ ok = $ok; actual = ((Get-ChildItem $fakeDl -File -Name) -join ',') } }
T 'Journal : actions visibles avec annulation possible' 'log>=2, canUndo' { $r = Api 'GET' '/api/maintenance' $null; @{ ok = (@($r.json.log).Count -ge 2 -and $r.json.canUndo -eq $true); actual = "log=$(@($r.json.log).Count) canUndo=$($r.json.canUndo)" } }
T 'Audit : entretien journalisé' 'Entretien automatique dans audit' { $r = Api 'GET' '/api/audit' $null; $n = @($r.json.items | Where-Object { $_.action -eq 'Entretien automatique' }).Count; if (-not $n) { $n = ([regex]::Matches($r.text, 'Entretien automatique')).Count }; @{ ok = ($n -ge 2); actual = "entrees=$n" } }
T 'Rangement : annulation remet tout en place' '4 fichiers revenus' { $r = Api 'POST' '/api/maintenance/undo-downloads' '{}'; $ok = $r.json.ok -and $r.json.restored -eq 4 -and (Test-Path (Join-Path $fakeDl 'photo.jpg')) -and (Test-Path (Join-Path $fakeDl 'setup.exe')); @{ ok = $ok; actual = "restored=$($r.json.restored) skipped=$($r.json.skipped)" } }
T 'Rangement : seconde annulation refusée proprement' 'ok=False' { $r = Api 'POST' '/api/maintenance/undo-downloads' '{}'; @{ ok = ($r.json.ok -eq $false); actual = $r.json.error } }
T 'Rangement : nom déjà pris = renommé, jamais écrasé' 'photo (1).jpg' { New-Item -ItemType Directory -Path (Join-Path $rang 'Images') -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $rang 'Images\photo.jpg'), 'deja'); (Get-Item (Join-Path $fakeDl 'photo.jpg')).LastWriteTime = $old; Api 'POST' '/api/maintenance/tick' @{ force = $true } | Out-Null; $ok = ((Get-Content (Join-Path $rang 'Images\photo.jpg') -Raw) -eq 'deja') -and (Test-Path (Join-Path $rang 'Images\photo (1).jpg')); @{ ok = $ok; actual = ((Get-ChildItem (Join-Path $rang 'Images') -Name) -join ',') } }
T 'Arrêt d urgence : aucun entretien' 'reason=panic' { Api 'POST' '/api/panic' @{ on = $true } | Out-Null; OldFile (Join-Path $fakeTemp 'vieux3.tmp') 100; $r = Api 'POST' '/api/maintenance/tick' @{ force = $true }; $still = Test-Path (Join-Path $fakeTemp 'vieux3.tmp'); Api 'POST' '/api/panic' @{ on = $false } | Out-Null; @{ ok = ($r.json.reason -eq 'panic' -and $still); actual = "reason=$($r.json.reason) fichier_garde=$still" } }
T 'Passage normal : petit volume ignoré (seuil 50 Mo)' 'vieux3.tmp gardé' { $m = Get-Content (Join-Path $tmp 'STONY AI\maintenance.json') -Raw | ConvertFrom-Json; $m.lastTemp = $null; $m | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $tmp 'STONY AI\maintenance.json') -Encoding UTF8; $r = Api 'POST' '/api/maintenance/tick' '{}'; @{ ok = ($r.json.ran -and (Test-Path (Join-Path $fakeTemp 'vieux3.tmp'))); actual = "reason=$($r.json.reason)" } }
T 'Désactivation : plus aucune action' 'reason=off' { Api 'POST' '/api/maintenance' @{ enabled = $false } | Out-Null; $r = Api 'POST' '/api/maintenance/tick' @{ force = $true }; @{ ok = ($r.json.reason -eq 'off' -and (Test-Path (Join-Path $fakeTemp 'vieux3.tmp'))); actual = "reason=$($r.json.reason)" } }
T 'Interface : carte Entretien automatique présente' 'id=maint-card' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; @{ ok = ($h.Contains('id="maint-card"') -and $h.Contains('saveMaint(') -and $h.Contains('CARTE SYSTÈME')); actual = "ok" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-215.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
