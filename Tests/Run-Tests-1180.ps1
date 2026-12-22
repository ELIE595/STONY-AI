# Tests 1.18.0 : mes fichiers et rapports en profondeur (« Mes fichiers sont-ils à l'abri ? », rapport technicien enrichi).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1180.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1180-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

$fa = Join-Path $tmp 'Docs'; $fb = Join-Path $tmp 'OD\Images'; $fcd = Join-Path $tmp 'Bureau'; $fd = Join-Path $tmp 'Telech'; $fe = Join-Path $tmp 'Musique'; $ff = Join-Path $tmp 'Videos'
foreach ($x in $fa, $fb, $fcd, $fd, $fe, (Join-Path $ff 'Vacances'), (Join-Path $ff 'Autres')) { New-Item -ItemType Directory -Path $x -Force | Out-Null }
function MkF($p, $kb, $ageDays) { [IO.File]::WriteAllBytes($p, [byte[]]::new($kb * 1024)); (Get-Item -LiteralPath $p).LastWriteTime = (Get-Date).AddDays(-$ageDays) }
MkF (Join-Path $fa 'facture.pdf') 100 5; MkF (Join-Path $fa 'contrat.docx') 50 5; MkF (Join-Path $fa 'nouveau.xlsx') 20 0
MkF (Join-Path $fb 'photo1.jpg') 300 1; MkF (Join-Path $fcd 'notes.txt') 10 1; MkF (Join-Path $fcd 'cv.pdf') 80 3; MkF (Join-Path $fd 'setup.exe') 500 9
MkF (Join-Path $ff 'Vacances\v1.mp4') 400 20; MkF (Join-Path $ff 'Autres\v2.mp4') 400 20
$env:STONY_FAKE_SAFE_DIRS = "docs=$fa;pictures=$fb;desktop=$fcd;downloads=$fd;music=$fe;videos=$ff"
$env:STONY_FAKE_OD_DIRS = (Join-Path $tmp 'OD')
$sd0 = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd0 -Force | Out-Null
@{ enabled = $true; sources = @($fa, (Join-Path $ff 'Vacances')); lastOk = (Get-Date).AddDays(-2).ToString('o'); destLabel = 'Disque USB' } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $sd0 'backup.json') -Encoding UTF8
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
$fs = (Api 'GET' '/api/files/safety' $null).json
$byK = @{}; foreach ($x in $fs.items) { $byK[[string]$x.key] = $x }
T 'Abri : les 6 dossiers personnels sont analysés' '6' { @{ ok = (@($fs.items).Count -eq 6); actual = "$(@($fs.items).Count) : $((@($fs.items) | ForEach-Object key) -join ',')" } }
T 'Abri : Documents sauvegardés il y a 2 jours → à l''abri, 1 fichier modifié depuis' 'ok, 1 modifié' { $x = $byK['docs']; @{ ok = ($x.by -eq 'stony' -and $x.status -eq 'ok' -and $x.changed -eq 1 -and $x.files -eq 3); actual = "$($x.by) $($x.status) changed=$($x.changed) files=$($x.files)" } }
T 'Abri : Images dans OneDrive → à l''abri (synchronisé)' 'onedrive ok' { $x = $byK['pictures']; @{ ok = ($x.by -eq 'onedrive' -and $x.status -eq 'ok'); actual = "$($x.by) $($x.status)" } }
T 'Abri : Bureau non sauvegardé avec des fichiers → en danger' 'crit' { $x = $byK['desktop']; @{ ok = ($x.by -eq 'none' -and $x.status -eq 'crit' -and $x.files -eq 2); actual = "$($x.by) $($x.status) $($x.files)" } }
T 'Abri : Vidéos sauvegardées en partie (un sous-dossier seulement)' 'partial warn' { $x = $byK['videos']; @{ ok = ($x.by -eq 'partial' -and $x.status -eq 'warn'); actual = "$($x.by) $($x.status)" } }
T 'Abri : Téléchargements non sauvegardés → peu important (pas d''alarme)' 'info' { $x = $byK['downloads']; @{ ok = ($x.status -eq 'info'); actual = $x.status } }
T 'Abri : dossier vide → « vide », sans alarme' 'empty' { $x = $byK['music']; @{ ok = ($x.status -eq 'empty' -and $x.files -eq 0); actual = "$($x.status) $($x.files)" } }
T 'Abri : le plus grave d''abord' 'crit en premier' { @{ ok = ($fs.items[0].status -eq 'crit' -and $fs.level -eq 'crit'); actual = (@($fs.items) | ForEach-Object status) -join ',' } }
T 'Abri : part des fichiers à l''abri calculée sur les tailles (sans Téléchargements)' 'calculée' { $tot = (@($fs.items | Where-Object status -ne 'info') | ForEach-Object { [double]$_.bytes } | Measure-Object -Sum).Sum; $okb = (@($fs.items | Where-Object status -eq 'ok') | ForEach-Object { [double]$_.bytes } | Measure-Object -Sum).Sum; $exp = [int][math]::Round(100 * $okb / $tot); @{ ok = ($fs.protectedPct -eq $exp -and $fs.totalBytes -eq $tot); actual = "$($fs.protectedPct) % (attendu $exp)" } }
T 'Abri : dernière sauvegarde et destination indiquées' 'Disque USB' { @{ ok = ($fs.backup.enabled -and $fs.backup.dest -eq 'Disque USB' -and $fs.backup.ageDays -ge 1.9 -and $fs.backup.ageDays -le 2.1); actual = "$($fs.backup.dest) $($fs.backup.ageDays) j" } }
T 'Abri : lecture seule, aucun nom de fichier renvoyé' 'aucun nom' { $t = (Api 'GET' '/api/files/safety' $null).text; @{ ok = ($t -notmatch 'facture|contrat|photo1|setup\.exe'); actual = "$($t.Length) caractères" } }
T 'Abri : le code ne copie, ne déplace ni ne supprime rien' 'lecture seule' { $i = $srvTxt.IndexOf('function FilesSafety'); $j = $srvTxt.IndexOf('function UsualFr'); $blk = $srvTxt.Substring($i, $j - $i); @{ ok = ($blk -notmatch 'Copy-Item|Move-Item|Remove-Item|Set-Content|WriteAll|Rename-Item'); actual = 'ok' } }

$null = Api 'POST' '/api/assist/follow' @{ q = 'ça marche pas'; lang = 'fr'; lastKb = 'audio-no-sound'; prevQ = 'pas de son' }
$rp = (Api 'POST' '/api/report/html' @{ kind = 'tech' }).json
$rt = $(if ($rp.path -and (Test-Path -LiteralPath $rp.path)) { [IO.File]::ReadAllText($rp.path) } else { '' })
T 'Rapport technicien : section « Protection des fichiers »' 'présente' { @{ ok = ($rt -match '<h2>Protection des fichiers</h2>' -and $rt -match 'non protégé' -and $rt -match 'modifié\(s\) depuis la sauvegarde'); actual = "$($rt.Length) caractères" } }
T 'Rapport technicien : section « Déjà essayé avec l''assistant »' 'Pas de son' { @{ ok = ($rt -match 'Déjà essayé avec l.assistant' -and $rt -match '1 fois sans succès'); actual = 'ok' } }
T 'Rapport technicien : aucun nom de fichier personnel' 'aucun' { @{ ok = ($rt.Length -gt 1000 -and $rt -notmatch 'facture|contrat|photo1'); actual = 'ok' } }

T 'Interface : carte « Mes fichiers sont-ils à l''abri ? »' 'carte' { @{ ok = ($html -match 'id="safe-card"' -and $html -match 'async function loadSafety' -and $html -match 'function szTxt'); actual = 'ok' } }
T 'Interface : nouveaux textes traduits (es, ar, sw)' 'traduits' { $miss = @(foreach ($k in "Mes fichiers sont-ils à l’abri ?", 'Sauvegardé par STONY AI', 'En danger', 'Pas sauvegardé', 'Sauvegarder', 'Téléchargements') { foreach ($n in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $n={"); $j = $html.IndexOf('"' + $k + '":', $i); if ($j -lt 0 -or $j -gt $html.IndexOf('};', $i)) { "$n/$k" } } }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ', ')" } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.18.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.18.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1180.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
