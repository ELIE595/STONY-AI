# Tests 2.18 : retrouver un fichier, doublons, captures d'écran, mises à jour winget (sortie simulée), démarrage.
# Hôte isolé : dossiers personnels, corbeille et winget simulés, jamais les vrais.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-218.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-218-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
function Mk($p, [string]$content, $when) { New-Item -ItemType Directory -Path (Split-Path $p) -Force | Out-Null; [IO.File]::WriteAllText($p, $content); if ($when) { (Get-Item -LiteralPath $p).LastWriteTime = $when } }
$docs = Join-Path $tmp 'Documents'; $dl = Join-Path $tmp 'Telechargements'; $pics = Join-Path $tmp 'Images'; $vids = Join-Path $tmp 'Videos'; $shots = Join-Path $pics 'Screenshots'; $desk = Join-Path $tmp 'Bureau'; $trash = Join-Path $tmp 'Corbeille'
$y = (Get-Date).Year; $apr = [datetime]::new($(if ((Get-Date).Month -ge 4) { $y } else { $y - 1 }), 4, 12); $mar = $apr.AddMonths(-1)
Mk (Join-Path $docs 'Factures\Facture EDF avril.pdf') 'a' $apr; Mk (Join-Path $docs 'Factures\facture-orange-mars.pdf') 'b' $mar; Mk (Join-Path $docs 'cv.docx') 'c' $null
Mk (Join-Path $pics 'IMG_001.jpg') 'p' (Get-Date).AddDays(-2); Mk (Join-Path $pics 'vieille.jpg') 'q' (Get-Date).AddDays(-200)
New-Item -ItemType Directory -Path $vids -Force | Out-Null; $fs = [IO.File]::Create((Join-Path $vids 'film-vacances.mp4')); $fs.SetLength(15MB); $fs.Close()
$big = New-Object byte[] (200KB); (New-Object Random 7).NextBytes($big); [IO.File]::WriteAllBytes((Join-Path $docs 'rapport.pdf'), $big); New-Item -ItemType Directory -Path $dl -Force | Out-Null; [IO.File]::WriteAllBytes((Join-Path $dl 'rapport (1).pdf'), $big)
$other = New-Object byte[] (200KB); (New-Object Random 9).NextBytes($other); [IO.File]::WriteAllBytes((Join-Path $pics 'meme-taille.png'), $other)
Mk (Join-Path $shots 'Capture vieille.png') 's' (Get-Date).AddDays(-10); Mk (Join-Path $shots 'Capture neuve.png') 's' (Get-Date)
Mk (Join-Path $desk ("Capture d" + [char]0x2019 + "écran 2026-11-01.png")) 's' (Get-Date).AddDays(-2); Mk (Join-Path $desk 'notes.txt') 'n' (Get-Date).AddDays(-30)
$wg = Join-Path $tmp 'winget.txt'
$wgText = "   - `r   \ `r" + "`n" + "Nom                          ID                  Version Disponible Source`n" + ('-' * 76) + "`n" + "Mozilla Firefox (x64 fr)     Mozilla.Firefox.fr  132.0   133.0.3    winget`n" + "7-Zip 23.01 (x64)            7zip.7zip           23.01   24.08      winget`n" + "2 mises à niveau disponibles.`n"
[IO.File]::WriteAllText($wg, $wgText)
$env:STONY_USER_DIRS = "$docs;$dl;$pics;$vids"; $env:STONY_DOWNLOADS_DIR = $dl; $env:STONY_TRASH_DIR = $trash; $env:STONY_SCREENSHOTS_DIR = $shots; $env:STONY_DESKTOP_DIR = $desk; $env:STONY_WINGET_FAKE = $wg
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null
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

function F($q) { (Api 'POST' '/api/files/find' @{ q = $q }).json }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Fichier : « le PDF de la facture d avril »' 'Facture EDF avril.pdf en premier' { $d = F "le PDF de la facture d'avril"; @{ ok = ($d.ok -and @($d.items)[0].name -eq 'Facture EDF avril.pdf' -and $d.total -eq 1 -and $d.understood -match 'pdf' -and $d.understood -match 'avril'); actual = "compris=$($d.understood) total=$($d.total) premier=$(@($d.items)[0].name)" } }
T 'Fichier : pluriel et accents tolérés' 'factures -> 2' { $d = F 'mes factures'; @{ ok = ($d.total -eq 2); actual = "total=$($d.total) compris=$($d.understood)" } }
T 'Fichier : nom d un dossier parent compte' 'factures pdf -> 2' { $d = F 'pdf factures'; @{ ok = ($d.total -eq 2); actual = "total=$($d.total)" } }
T 'Fichier : photos de cette semaine' 'IMG_001.jpg seule' { $d = F 'photos de cette semaine'; $n = @($d.items | ForEach-Object name); @{ ok = ($n -contains 'IMG_001.jpg' -and $n -notcontains 'vieille.jpg'); actual = "trouves=$($n -join ',') compris=$($d.understood)" } }
T 'Fichier : gros fichiers vidéo' 'film-vacances.mp4' { $d = F 'gros fichiers vidéo'; @{ ok = (@($d.items)[0].name -eq 'film-vacances.mp4'); actual = "premier=$(@($d.items)[0].name) compris=$($d.understood)" } }
T 'Fichier : demande vide refusée avec explication' 'ok=False' { $d = F 'trouve le'; @{ ok = ($d.ok -eq $false -and [bool]$d.error); actual = $d.error } }
T 'Fichier : ouverture d un chemin inconnu refusée' 'ok=False' { $r = Api 'POST' '/api/files/reveal' @{ path = '/etc/passwd' }; @{ ok = ($r.json.ok -eq $false); actual = $r.json.error } }
T 'Doublons : copie identique trouvée, fichier de même taille différent ignoré' '1 groupe de 2' { $r = Api 'GET' '/api/files/duplicates' $null; $g = @($r.json.groups); @{ ok = ($g.Count -eq 1 -and @($g[0].files).Count -eq 2 -and $g[0].keep -like '*Documents*rapport.pdf'); actual = "groupes=$($g.Count) garder=$($g[0].keep)" } }
T 'Doublons : confirmation exigée' '400' { $r = Api 'POST' '/api/files/dedupe' @{ groups = @() }; @{ ok = ($r.code -eq 400); actual = "code=$($r.code)" } }
T 'Doublons : fichier hors analyse jamais touché' 'ignoré' { $r = Api 'POST' '/api/files/dedupe' @{ confirm = $true; groups = @(@{ keep = (Join-Path $docs 'rapport.pdf'); remove = @((Join-Path $docs 'cv.docx')) }) }; @{ ok = ($r.json.removed -eq 0 -and (Test-Path (Join-Path $docs 'cv.docx')) -and @($r.json.skipped).Count -eq 1); actual = "retires=$($r.json.removed) ignores=$(@($r.json.skipped) -join ' | ')" } }
T 'Doublons : copie mise à la corbeille, original gardé' 'Téléchargements -> corbeille' { $r = Api 'POST' '/api/files/dedupe' @{ confirm = $true; groups = @(@{ keep = (Join-Path $docs 'rapport.pdf'); remove = @((Join-Path $dl 'rapport (1).pdf')) }) }; $ok = $r.json.removed -eq 1 -and (Test-Path (Join-Path $docs 'rapport.pdf')) -and -not (Test-Path (Join-Path $dl 'rapport (1).pdf')) -and @(Get-ChildItem $trash -Filter '*rapport (1).pdf').Count -eq 1; @{ ok = $ok; actual = $r.json.text } }
T 'Doublons : fichier modifié depuis l analyse non supprimé' 'ignoré' { [IO.File]::WriteAllBytes((Join-Path $dl 'copie.pdf'), $big); Api 'GET' '/api/files/duplicates' $null | Out-Null; [IO.File]::WriteAllText((Join-Path $dl 'copie.pdf'), 'modifié'); $r = Api 'POST' '/api/files/dedupe' @{ confirm = $true; groups = @(@{ keep = (Join-Path $docs 'rapport.pdf'); remove = @((Join-Path $dl 'copie.pdf')) }) }; @{ ok = ($r.json.removed -eq 0 -and (Test-Path (Join-Path $dl 'copie.pdf'))); actual = "retires=$($r.json.removed) $(@($r.json.skipped) -join ' | ')" } }
T 'Captures : rangées par mois, Bureau dégagé, autres fichiers intacts' 'vieille rangée, neuve gardée, notes.txt gardé' { $r = Api 'POST' '/api/maintenance' @{ enabled = $true; screenshots = $true }; $oldM = (Get-Date).AddDays(-10).ToString('yyyy-MM'); $ok = (Test-Path (Join-Path $shots "$oldM\Capture vieille.png")) -and (Test-Path (Join-Path $shots 'Capture neuve.png')) -and @(Get-ChildItem $desk -Filter '*.png').Count -eq 0 -and (Test-Path (Join-Path $desk 'notes.txt')); @{ ok = $ok; actual = (@($r.json.first.done) -join ' | ') } }
T 'Captures : annulation remet tout en place' 'Bureau et dossier restaurés' { $r = Api 'POST' '/api/maintenance/undo-downloads' '{}'; $ok = $r.json.restored -eq 2 -and (Test-Path (Join-Path $shots 'Capture vieille.png')) -and @(Get-ChildItem $desk -Filter '*.png').Count -eq 1; @{ ok = $ok; actual = "restaures=$($r.json.restored)" } }
T 'Mises à jour : sortie winget lue (colonnes, lignes parasites)' '2 logiciels, identifiants exacts' { $r = Api 'GET' '/api/updates' $null; $i = @($r.json.items); @{ ok = ($r.json.available -and $i.Count -eq 2 -and $i[0].id -eq 'Mozilla.Firefox.fr' -and $i[0].available -eq '133.0.3' -and $i[1].id -eq '7zip.7zip' -and $i[1].name -eq '7-Zip 23.01 (x64)'); actual = "dispo=$($r.json.available) n=$($i.Count) err=$($r.json.error) code=$($r.code) : " + (($i | ForEach-Object { "$($_.name)|$($_.id)|$($_.version)->$($_.available)" }) -join ' ; ') } }
T 'Mises à jour : identifiant hors liste refusé' 'ok=False' { $r = Api 'POST' '/api/updates' @{ id = 'Evil.Package' }; $r2 = Api 'POST' '/api/updates' @{ id = '7zip.7zip; rm -rf /' }; @{ ok = ($r.json.ok -eq $false -and $r2.json.ok -eq $false -and -not (Test-Path (Join-Path $tmp 'STONY AI\winget-calls.txt'))); actual = "$($r.json.error) / $($r2.json.error)" } }
T 'Mises à jour : lancement d un logiciel de la liste' 'appel enregistré, état done' { $r = Api 'POST' '/api/updates' @{ id = '7zip.7zip' }; $j = @((Api 'GET' '/api/updates/jobs' $null).json.jobs | Where-Object id -eq '7zip.7zip')[0]; $calls = Get-Content (Join-Path $tmp 'STONY AI\winget-calls.txt') -ErrorAction SilentlyContinue; @{ ok = ($r.json.ok -and $j.state -eq 'done' -and @($calls) -contains '7zip.7zip'); actual = "etat=$($j.state) appels=$($calls -join ',')" } }
T 'Démarrage : analyse sans erreur, aucune durée inventée' 'note honnête' { $r = Api 'GET' '/api/startup/impact' $null; $invent = @($r.json.entries | Where-Object { $null -ne $_.slowMs }).Count; @{ ok = ($r.code -eq 200 -and [bool]$r.json.note -and ($r.json.logReadable -or $invent -eq 0)); actual = "lisible=$($r.json.logReadable) entrees=$(@($r.json.entries).Count) note=$($r.json.note)" } }
T 'Interface : cartes fichier, doublons, mises à jour, démarrage, captures' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ok = $h.Contains('id="find-card"') -and $h.Contains('id="dup-card"') -and $h.Contains('id="upd-card"') -and $h.Contains('id="boot-card"') -and $h.Contains('id="maint-sh"') -and $h.Contains("'/api/files/find'") -and $h.Contains('CARTE SYSTÈME'); @{ ok = $ok; actual = "ok=$ok" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-218.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
