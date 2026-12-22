# Tests 1.25.0 : Pilote automatique (un seul accord, travail fait seul, bilan compté, besoin unique).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1250.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1250-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

# --- 1.23.0 : faux PC pour « Accélérer mon PC » (avant le démarrage du serveur de test) ---
$env:STONY_DESKTOP_DIR = (Join-Path $tmp 'Bureau'); New-Item -ItemType Directory -Path $env:STONY_DESKTOP_DIR -Force | Out-Null
New-Item -ItemType Directory -Path $env:STONY_DOWNLOADS_DIR -Force | Out-Null; New-Item -ItemType Directory -Path $env:STONY_RECYCLE_DIR -Force | Out-Null
$env:STONY_FAKE_APPS = '[{"id":424242,"name":"GrosEditeur","title":"Projet - GrosEditeur","responding":true,"mb":1300,"cpu":3},{"id":434343,"name":"explorer","title":"Explorateur","responding":true,"mb":900,"cpu":1},{"id":444444,"name":"PetitOutil","title":"Petit","responding":true,"mb":120,"cpu":0}]'
$env:STONY_FAKE_BOOSTRAM = '88.5'; $env:STONY_FAKE_NETQUICK = '"ok"'; $env:STONY_FAKE_UPTIMEDAYS = '5'; $env:STONY_FAKE_HOUR = '10'
$env:STONY_FAKE_ERRSCREEN = '[{"title":"Installateur","text":"","ocr":"Erreur 0x80070643 pendant l installation"},{"title":"Erreur de mise à jour","text":"Il y a eu des problèmes. Code d\u0027erreur : 0x80070005"},{"title":"Bloc-notes","text":"Voulez-vous enregistrer ?"}]'
$env:STONY_FAKE_CHECKS = '[{"id":"disk","title":"Espace disque","status":"crit","value":"97 %","detail":"x"},{"id":"mem","title":"Mémoire","status":"warn","value":"88 %","detail":"x"}]'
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
$ui = [IO.File]::ReadAllText((Join-Path $root 'ui\index.html'))

$old = (Get-Date).AddDays(-45)
function OldFile($p) { $d = Split-Path $p; if (-not (Test-Path $d)) { New-Item -ItemType Directory $d -Force | Out-Null }; [IO.File]::WriteAllText($p, ('z' * 100)); [IO.File]::SetCreationTime($p, $old); [IO.File]::SetLastWriteTime($p, $old) }
$desk = $env:STONY_DESKTOP_DIR; $dl = $env:STONY_DOWNLOADS_DIR
1..3 | ForEach-Object { OldFile (Join-Path $desk "vieux$_.txt") }; [IO.File]::WriteAllText((Join-Path $desk 'recent.txt'), 'x'); [IO.File]::WriteAllText((Join-Path $desk 'Word.lnk'), 'x'); [IO.File]::SetLastWriteTime((Join-Path $desk 'Word.lnk'), $old)
1..4 | ForEach-Object { OldFile (Join-Path $dl "facture$_.pdf") }; [IO.File]::WriteAllText((Join-Path $dl 'nouveau.pdf'), 'x')
$p0 = (Api 'GET' '/api/pilot' $null).json
T 'Pilote : éteint tant que l''utilisateur n''a pas dit oui, rien de rangé' 'off' { @{ ok = ($p0.ok -and -not $p0.on -and (Test-Path (Join-Path $desk 'vieux1.txt'))); actual = "on=$($p0.on)" } }
$nc = (Api 'POST' '/api/pilot' @{ on = $true }).json
T 'Pilote : refusé sans confirmation' 'refusé' { @{ ok = ($nc.ok -eq $false -and $nc.error -match 'Confirmation manquante' -and (Test-Path (Join-Path $desk 'vieux1.txt'))); actual = [string]$nc.error } }
$on = (Api 'POST' '/api/pilot' @{ on = $true; recycle = $false; confirm = $true }).json; $ms = (Api 'GET' '/api/maintenance' $null).json
T 'Pilote : un seul oui active entretien, Bureau, Téléchargements et captures ; Corbeille respectée' 'tout sauf Corbeille' { @{ ok = ($on.ok -and $on.status.on -and $ms.enabled -and $ms.downloads -and $ms.desktop -and $ms.screenshots -and -not $ms.recycle); actual = "entretien=$($ms.enabled) bureau=$($ms.desktop) tél=$($ms.downloads) captures=$($ms.screenshots) corbeille=$($ms.recycle)" } }
T 'Pilote : travail fait tout de suite (vieux fichiers rangés)' '7 rangés' { $g = -not (Test-Path (Join-Path $desk 'vieux1.txt')) -and -not (Test-Path (Join-Path $dl 'facture1.pdf')); @{ ok = ($g -and $on.status.week.files -ge 7); actual = "rangés=$($on.status.week.files)" } }
T 'Pilote : fichiers récents et raccourcis du Bureau jamais déplacés' 'intacts' { $k = (Test-Path (Join-Path $desk 'recent.txt')) -and (Test-Path (Join-Path $desk 'Word.lnk')) -and (Test-Path (Join-Path $dl 'nouveau.pdf')); @{ ok = $k; actual = "intacts=$k" } }
T 'Pilote : aucun fichier perdu (rangé, pas supprimé)' '7 retrouvés' { $n = @(Get-ChildItem -LiteralPath $desk, $dl -Recurse -File | Where-Object { $_.Name -match '^(vieux|facture)\d' }).Count; @{ ok = ($n -eq 7); actual = "retrouvés=$n" } }
T 'Pilote : bilan de la semaine compté dans les journaux' 'Cette semaine : …rangé(s)' { @{ ok = ($on.status.text -match '^Cette semaine : .*7 fichier\(s\) rangé\(s\)' -and $on.status.text -match 'rien eu à faire' -and @($on.status.week.last).Count -ge 1); actual = [string]$on.status.text } }
T 'Pilote : une seule chose à la fois demandée à l''utilisateur, la plus grave' 'Espace disque' { @{ ok = ($on.status.need.title -eq 'Espace disque' -and $on.status.needCount -eq 2); actual = "$($on.status.need.title) sur $($on.status.needCount)" } }
T 'Entretien : chaque étape est isolée (une panne n''arrête plus les suivantes et le bilan est gardé)' '10 étapes' { $n = ([regex]::Matches($srvTxt, "catch \{ Oops 'MaintTick/")).Count; @{ ok = ($n -eq 10); actual = "étapes=$n" } }
$rc = (Api 'POST' '/api/pilot' @{ on = $true; recycle = $true; confirm = $true }).json; $ms2 = (Api 'GET' '/api/maintenance' $null).json
T 'Pilote : Corbeille seulement si l''utilisateur l''a acceptée' 'recycle=True' { @{ ok = ($rc.ok -and $ms2.recycle); actual = "corbeille=$($ms2.recycle)" } }
$of = (Api 'POST' '/api/pilot' @{ on = $false }).json; $ms3 = (Api 'GET' '/api/maintenance' $null).json; OldFile (Join-Path $desk 'apres.txt'); [void](Api 'POST' '/api/maintenance/tick' @{ force = $true })
T 'Pilote : arrêt → plus rien n''est fait seul' 'off' { @{ ok = ($of.ok -and -not $of.status.on -and -not $ms3.enabled -and (Test-Path (Join-Path $desk 'apres.txt'))); actual = "on=$($of.status.on) entretien=$($ms3.enabled)" } }
$ob = Api 'POST' '/api/onboarding' @{ maintenance = $true; pilot = $true; recycle = $false; digest = $true }; $p2 = (Api 'GET' '/api/pilot' $null).json
T 'Première utilisation : une seule réponse suffit à activer le pilote, premier ménage fait' 'on + premier' { @{ ok = ($ob.json.ok -and $ob.json.first -and $p2.on -and -not $p2.recycle -and -not (Test-Path (Join-Path $desk 'apres.txt'))); actual = "on=$($p2.on) fait=$(@($ob.json.first.done).Count)" } }
[void](Api 'POST' '/api/panic' @{ on = $true }); $p3 = (Api 'GET' '/api/pilot' $null).json; [void](Api 'POST' '/api/panic' @{ on = $false })
T 'Pilote : l''arrêt d''urgence le suspend et l''affiche' 'panic' { @{ ok = ($p3.paused -eq 'panic'); actual = "paused=$($p3.paused)" } }
T 'Interface : une seule question à l''installation, carte Pilote, tout en un clic' 'présent' { $ok = ($ui.Contains('id="pilot-card"') -and $ui.Contains('function obPick') -and -not $ui.Contains("'1 / 3 ·") -and $ui.Contains('function boostOne') -and $ui.Contains("confirm(tS('Arrêter le pilote automatique ?")); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Interface : la question dit clairement que la Corbeille est effacée pour de bon' 'texte' { $ok = $ui.Contains('Il efface pour de bon ce qui est dans la Corbeille depuis plus de 30 jours'); @{ ok = $ok; actual = "$ok" } }
T 'Traductions : Pilote en 4 langues' 'complet' { $keys = 'Pilote automatique activé', 'Tout faire en un clic', 'Arrêter le pilote'; $miss = @($keys | Where-Object { ([regex]::Matches($ui, [regex]::Escape('"' + $_ + '":'))).Count -lt 4 }); @{ ok = ($miss.Count -eq 0); actual = $(if ($miss.Count) { $miss -join ' ; ' } else { 'complet' }) } }
T 'Compatibilité PowerShell 5.1 et lignes de moins de 1000 caractères' 'ok' { $tk = $null; $pe = $null; [void][System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$tk, [ref]$pe); $bad = @($tk | Where-Object { $_.Kind -in 'QuestionQuestion', 'QuestionDot', 'AndAnd', 'OrOr' }).Count; $long = @($srvTxt -split "`n" | Where-Object { $_.Length -gt 1000 }).Count; @{ ok = ($bad -eq 0 -and $long -eq 0 -and $pe.Count -eq 0); actual = "jetons=$bad longues=$long" } }
T ('Version ' + $StonyVer) 'version>=1.25.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.25.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1250.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
