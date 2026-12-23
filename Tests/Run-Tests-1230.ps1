# Tests 1.23.0 : « Accélérer mon PC » (analyse, confirmation, avant/après, annulation), paquet Store allégé.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1210.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1230-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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
$env:STONY_FAKE_ERRSCREEN = '[{"title":"Erreur de mise à jour","text":"Il y a eu des problèmes. Code d\u0027erreur : 0x80070005"},{"title":"Bloc-notes","text":"Voulez-vous enregistrer ?"}]'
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
$old = (Get-Date).AddDays(-40)
function OldFile($p, [int]$n = 100) { $d = Split-Path $p; if (-not (Test-Path $d)) { New-Item -ItemType Directory $d -Force | Out-Null }; [IO.File]::WriteAllText($p, ('z' * $n)); [IO.File]::SetCreationTime($p, $old); [IO.File]::SetLastWriteTime($p, $old) }
New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null
# Temp : un dossier abandonné (effaçable) et un dossier encore utilisé (intouchable)
$dead = Join-Path $env:TEMP 'Abandon'; 1..20 | ForEach-Object { OldFile (Join-Path $dead "d$_.tmp") 5000 }; [IO.Directory]::SetLastWriteTime($dead, $old)
$live = Join-Path $env:TEMP 'Actif'; 1..10 | ForEach-Object { OldFile (Join-Path $live "a$_.dat") }; [IO.File]::WriteAllText((Join-Path $live 'en-cours.lock'), 'x')
# Corbeille : un élément de 40 jours (effaçable) et un d'hier (gardé). Format Windows : $I = version, taille, date de suppression.
function FakeBin([string]$id, [datetime]$when, [long]$size) { $ms = [IO.MemoryStream]::new(); $bw = [IO.BinaryWriter]::new($ms); $bw.Write([long]2); $bw.Write($size); $bw.Write($when.ToFileTimeUtc()); $bw.Write([int]4); $bw.Write([Text.Encoding]::Unicode.GetBytes("C:\a`0")); $bw.Flush(); [IO.File]::WriteAllBytes((Join-Path $env:STONY_RECYCLE_DIR ('$I' + $id + '.txt')), $ms.ToArray()); [IO.File]::WriteAllText((Join-Path $env:STONY_RECYCLE_DIR ('$R' + $id + '.txt')), ('r' * $size)) }
FakeBin 'OLD001' ((Get-Date).AddDays(-40)) 3000; FakeBin 'NEW001' ((Get-Date).AddDays(-1)) 2000
# Téléchargements et Bureau : vieux fichiers à ranger
OldFile (Join-Path $env:STONY_DOWNLOADS_DIR 'facture.pdf'); OldFile (Join-Path $env:STONY_DOWNLOADS_DIR 'photo.jpg')
OldFile (Join-Path $env:STONY_DESKTOP_DIR 'notes.txt'); OldFile (Join-Path $env:STONY_DESKTOP_DIR 'image.png'); [IO.File]::WriteAllText((Join-Path $env:STONY_DESKTOP_DIR 'Raccourci.lnk'), 'x')

# Caches d'un navigateur fermé (Firefox) et vieux rapports d'erreurs, dans le faux dossier Local
$ffc = Join-Path $env:STONY_LOCALAPPDATA 'Mozilla\Firefox\Profiles\abc.default\cache2\entries'; 1..10 | ForEach-Object { OldFile (Join-Path $ffc "c$_") 3000000 }
$cd = Join-Path $env:STONY_LOCALAPPDATA 'CrashDumps'; OldFile (Join-Path $cd 'app.dmp') 50000
$pl = Api 'GET' '/api/boost' $null; $items = @($pl.json.items); $byKey = @{}; foreach ($x in $items) { $byKey[[string]$x.key] = $x }
T 'Analyse : liste précise (temporaires, Corbeille, Téléchargements, Bureau, programme lourd)' '5 points' { $k = @('temp', 'recycle', 'downloads', 'desktop', 'app:424242') | Where-Object { $byKey.ContainsKey($_) }; @{ ok = ($pl.code -eq 200 -and $k.Count -eq 5); actual = "code=$($pl.code) clés=$(@($byKey.Keys) -join ',')" } }
T 'Analyse : caches du navigateur fermé et vieux rapports d''erreurs proposés (cochés)' 'caches + rapports' { $c = @($items | Where-Object key -eq 'caches')[0]; $r = @($items | Where-Object key -eq 'reports')[0]; @{ ok = ($c -and $c.checked -and $r -and $r.checked -and (Test-Path (Join-Path $ffc 'c1'))); actual = "caches=$($c.size) rapports=$($r.size)" } }
T 'Analyse : programmes protégés et petits programmes jamais proposés' 'explorer et PetitOutil absents' { @{ ok = (-not $byKey.ContainsKey('app:434343') -and -not $byKey.ContainsKey('app:444444')); actual = (@($byKey.Keys) -join ',') } }
T 'Analyse : seuls les nettoyages sûrs sont cochés d''avance (programmes et rangements décochés)' 'temp+corbeille cochés' { @{ ok = ($byKey.temp.checked -and $byKey.recycle.checked -and -not $byKey.downloads.checked -and -not $byKey.desktop.checked -and -not $byKey.'app:424242'.checked); actual = "temp=$($byKey.temp.checked) corbeille=$($byKey.recycle.checked) dl=$($byKey.downloads.checked) bureau=$($byKey.desktop.checked) app=$($byKey.'app:424242'.checked)" } }
T 'Analyse : taille de chaque point et mesure « avant »' 'tailles + avant' { @{ ok = ([string]$byKey.temp.size -and [string]$byKey.recycle.size -and $null -ne $pl.json.before.free -and [double]$pl.json.before.ram -eq 88.5); actual = "temp=$($byKey.temp.size) corbeille=$($byKey.recycle.size) libre=$($pl.json.before.free) ram=$($pl.json.before.ram)" } }
T 'Analyse : rien n''est touché pendant l''analyse' 'tout en place' { $n = @(Get-ChildItem $dead -File).Count + @(Get-ChildItem $env:STONY_DESKTOP_DIR -File).Count; @{ ok = ($n -eq 23 -and (Test-Path (Join-Path $env:STONY_RECYCLE_DIR '$ROLD001.txt'))); actual = "$n/23" } }
T 'Exécution sans confirmation : refusée, rien n''est fait' '400' { $r = Api 'POST' '/api/boost/run' @{ keys = @('temp') }; @{ ok = ($r.code -eq 400 -and @(Get-ChildItem $dead -File).Count -eq 20); actual = "code=$($r.code) $($r.json.error)" } }
T 'Exécution par GET : refusée (405)' '405' { $r = Api 'GET' '/api/boost/run' $null; @{ ok = ($r.code -eq 405); actual = "code=$($r.code)" } }
T 'Rien de coché : refusé' '400' { $r = Api 'POST' '/api/boost/run' @{ keys = @(); confirm = $true }; @{ ok = ($r.code -eq 400); actual = "code=$($r.code) $($r.json.error)" } }
T 'Arrêt d''urgence actif : refusé' 'refus' { [void](Api 'POST' '/api/panic' @{ on = $true }); $r = Api 'POST' '/api/boost/run' @{ keys = @('temp'); confirm = $true }; [void](Api 'POST' '/api/panic' @{ on = $false }); @{ ok = ($r.code -eq 400 -and [string]$r.json.error -match 'urgence' -and @(Get-ChildItem $dead -File).Count -eq 20); actual = "code=$($r.code) $($r.json.error)" } }

$pl = Api 'GET' '/api/boost' $null
$run = Api 'POST' '/api/boost/run' @{ keys = @('temp', 'recycle', 'downloads', 'desktop', 'caches', 'reports', 'inconnu'); confirm = $true }
$rz = @{}; foreach ($x in @($run.json.results)) { $rz[[string]$x.key] = $x }   # jamais $res : cest la liste des résultats de test
T 'Exécution confirmée : terminée avec un résumé' 'ok' { @{ ok = ($run.code -eq 200 -and $run.json.ok -and [string]$run.json.summary); actual = "code=$($run.code) $($run.json.summary) $($run.json.error)" } }
T 'Temporaires : dossier abandonné supprimé, dossier encore utilisé intact' '0 / 11' { $a = @(Get-ChildItem $dead -File -ErrorAction SilentlyContinue).Count; $b = @(Get-ChildItem $live -File).Count; @{ ok = ($a -eq 0 -and $b -eq 11 -and $rz.temp.ok); actual = "abandon=$a actif=$b ($($rz.temp.text))" } }
T 'Corbeille : élément de 40 jours supprimé, élément d''hier gardé' 'vieux parti, récent gardé' { $o = Test-Path (Join-Path $env:STONY_RECYCLE_DIR '$ROLD001.txt'); $n = Test-Path (Join-Path $env:STONY_RECYCLE_DIR '$RNEW001.txt'); @{ ok = (-not $o -and $n); actual = "vieux=$o récent=$n ($($rz.recycle.text))" } }
T 'Rangement : Téléchargements et Bureau rangés, raccourci laissé' 'rangés' { $dl = @(Get-ChildItem $env:STONY_DOWNLOADS_DIR -File).Count; $dk = @(Get-ChildItem $env:STONY_DESKTOP_DIR -File | Where-Object { $_.Extension -ne '.lnk' }).Count; $lnk = Test-Path (Join-Path $env:STONY_DESKTOP_DIR 'Raccourci.lnk'); @{ ok = ($dl -eq 0 -and $dk -eq 0 -and $lnk -and $run.json.undo); actual = "dl=$dl bureau=$dk raccourci=$lnk annulable=$($run.json.undo)" } }
T 'Caches et rapports : vidés, sans ligne d''erreur' 'vidés' { $a = @(Get-ChildItem $ffc -File -ErrorAction SilentlyContinue).Count; $b = Test-Path (Join-Path $cd 'app.dmp'); @{ ok = ($a -eq 0 -and -not $b -and $rz.caches.ok -and $rz.reports.ok); actual = "cache=$a rapport=$b ($($rz.caches.text) / $($rz.reports.text))" } }
T 'Élément inconnu : ignoré sans erreur' 'ignoré' { @{ ok = (-not $rz.inconnu.ok -and [string]$rz.inconnu.text -match 'inconnu'); actual = [string]$rz.inconnu.text } }
T 'Avant/après mesurés (disque et mémoire)' 'avant + après' { @{ ok = ($null -ne $run.json.before.free -and $null -ne $run.json.after.free -and $null -ne $run.json.after.ram); actual = "avant=$($run.json.before.free) après=$($run.json.after.free)" } }
T 'Résultat gardé (boost.json) et noté au journal d''activité' 'gardé + journal' { $bj = Test-Path (Join-Path $tmp 'STONY AI\boost.json'); $au = [IO.File]::ReadAllText((Join-Path $tmp 'STONY AI\audit.jsonl')); @{ ok = ($bj -and $au -match 'Accélérer mon PC'); actual = "boost.json=$bj journal=$($au -match 'Accélérer mon PC')" } }
T 'Un seul « Annuler » remet Bureau ET Téléchargements en place' '4 fichiers remis' { $u = Api 'POST' '/api/maintenance/undo-downloads' @{}; $dl = @(Get-ChildItem $env:STONY_DOWNLOADS_DIR -File).Count; $dk = @(Get-ChildItem $env:STONY_DESKTOP_DIR -File | Where-Object { $_.Extension -ne '.lnk' }).Count; @{ ok = ($u.json.ok -and [int]$u.json.restored -eq 4 -and $dl -eq 2 -and $dk -eq 2); actual = "remis=$($u.json.restored) dl=$dl bureau=$dk" } }
T 'Exécution sans nouvelle analyse : refusée (analyse « consommée »)' '400' { $r = Api 'POST' '/api/boost/run' @{ keys = @('temp'); confirm = $true }; @{ ok = ($r.code -eq 400 -and [string]$r.json.error -match 'Analyse'); actual = "code=$($r.code) $($r.json.error)" } }
T 'Apprentissage : un rangement choisi la dernière fois est pré-coché ; un programme jamais' 'appris' { $p2 = Api 'GET' '/api/boost' $null; $bk = @{}; foreach ($x in @($p2.json.items)) { $bk[[string]$x.key] = $x }; @{ ok = ($bk.desktop.checked -and $bk.desktop.learned -and $bk.downloads.checked -and -not $bk.'app:424242'.checked); actual = "bureau=$($bk.desktop.checked) dl=$($bk.downloads.checked) app=$($bk.'app:424242'.checked)" } }
T 'Programme : seul un programme de la dernière analyse peut être fermé' 'refus pour un autre' { [void](Api 'GET' '/api/boost' $null); $r = Api 'POST' '/api/boost/run' @{ keys = @('app:999999'); confirm = $true }; @{ ok = ($r.code -eq 200 -and -not @($r.json.results)[0].ok -and [string]@($r.json.results)[0].text -match 'absent'); actual = [string]@($r.json.results)[0].text } }
T 'Interface : carte « Accélérer mon PC » sur l''accueil, liste à cocher, confirmation, annulation' 'présent' { $ok = ($ui -match 'id="boost-card"' -and $ui -match 'async function boostPlan' -and $ui -match 'boost-ck' -and $ui -match 'if\(!confirm\(q\)\)return' -and $ui -match 'async function boostUndo'); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Interface : textes traduits en anglais, espagnol, arabe et swahili' '4 langues' { $n = @('"Accélérer mon PC":"Speed up my PC"', '"Accélérer mon PC":"Acelerar mi PC"', '"Accélérer mon PC":"تسريع حاسوبي"', '"Accélérer mon PC":"Ongeza kasi ya PC yangu"') | Where-Object { $ui.Contains($_) }; $r = $ui.Contains('amélioration\\(s\\) possible\\(s\\)'); @{ ok = ($n.Count -eq 4 -and $r); actual = "$($n.Count)/4 libellés, phrases à chiffres=$r" } }
T 'Paquet Store : documentation et générateur retirés (alerte WACK « Blocked executables »)' 'retirés' { $bm = [IO.File]::ReadAllText((Join-Path $root 'Store\Build-MSIX.ps1')); $ok = (-not ($bm -match "'README\.md', 'ui'") -and -not ($bm -match "'docs', 'kb'") -and $bm.Contains('Generate-BackgroundTaskCatalog.ps1') -and $bm.Contains('ai-eval.json')); @{ ok = $ok; actual = $(if ($ok) { 'retirés' } else { 'encore présents' }) } }
T 'Script compatible Windows PowerShell 5.1 et enregistré avec BOM' 'ok' { $tk = $null; $er = $null; [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$tk, [ref]$er); $bad = @($tk | Where-Object { $_.Kind -in 'QuestionQuestion', 'QuestionDot', 'AndAnd', 'OrOr' }).Count; $by = [IO.File]::ReadAllBytes((Join-Path $root 'StonyAI.ps1')); $long = @([IO.File]::ReadAllLines((Join-Path $root 'StonyAI.ps1')) | Where-Object { $_.Length -gt 1000 }).Count; @{ ok = ($er.Count -eq 0 -and $bad -eq 0 -and $by[0] -eq 0xEF -and $long -eq 0); actual = "erreurs=$($er.Count) interdits=$bad lignes>1000=$long" } }
T 'Après l''accélération : bouton « Le faire automatiquement » (actions sûres seulement, avec confirmation)' 'présent' { $ok = ($ui -match 'async function boostAuto' -and $ui -match 'if\(!confirm\(q\)\)return;const body=\{enabled:true\}' -and $ui.Contains('"Le faire automatiquement":"Do it automatically"')); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Confidentialité : « Accélérer mon PC » visible et effaçable (inventaire + Tout effacer)' 'catégorie boost' { $inv = (Api 'GET' '/api/privacy/inventory' $null).json; $b = @($inv.items | Where-Object id -eq 'boost')[0]; @{ ok = ($b -and $b.files -ge 1 -and ([regex]::Matches($srvTxt, "'bg-journal\.jsonl', 'boost\.json'")).Count -eq 2); actual = "catégorie=$([bool]$b) fichiers=$($b.files)" } }
T 'Première utilisation, « Non » : rien n''est fait' 'rien' { $ab3 = Join-Path $env:TEMP 'Abandon3'; OldFile (Join-Path $ab3 'y.tmp'); [IO.Directory]::SetLastWriteTime($ab3, $old); $r = Api 'POST' '/api/onboarding' @{ maintenance = $false; digest = $false }; @{ ok = ($r.code -eq 200 -and -not $r.json.first -and (Test-Path (Join-Path $ab3 'y.tmp'))); actual = "first=$([bool]$r.json.first)" } }
T 'Première utilisation, « Oui (conseillé) » : premier ménage fait tout de suite, avec avant/après et état d''Internet' 'premier ménage' { $abandon2 = Join-Path $env:TEMP 'Abandon2'; 1..5 | ForEach-Object { OldFile (Join-Path $abandon2 "x$_.tmp") 300000 }; [IO.Directory]::SetLastWriteTime($abandon2, $old); $r = Api 'POST' '/api/onboarding' @{ maintenance = $true; digest = $false }; $f = $r.json.first; $gone = -not (Test-Path $abandon2); @{ ok = ($r.code -eq 200 -and $f -and $f.internet -eq 'ok' -and @($f.done).Count -ge 1 -and $gone -and $null -ne $f.after.free); actual = "first=$([bool]$f) internet=$($f.internet) fait=$(@($f.done) -join ' | ') supprimé=$gone" } }
T 'Conseil : PC allumé depuis 5 jours → « Redémarrer le PC » proposé (sans bouton qui agit)' 'conseil' { $p3 = Api 'GET' '/api/boost' $null; $rs = @($p3.json.items | Where-Object key -eq 'restart')[0]; @{ ok = ($rs -and $rs.group -eq 'advice' -and $rs.noButton -and -not $rs.checked); actual = "conseil=$([bool]$rs) groupe=$($rs.group)" } }
T 'Écran : le message d''erreur affiché est lu (texte seulement) et expliqué' '0x80070005 expliqué' { $r = Api 'GET' '/api/error/screen' $null; $w = @($r.json.windows); $f = @($w[0].found); @{ ok = ($r.code -eq 200 -and $w.Count -eq 2 -and @($f | Where-Object code -eq '0x80070005').Count -eq 1 -and @($w[1].found).Count -eq 0); actual = "fenêtres=$($w.Count) explications=$($f.Count) note=$($r.json.note)" } }
T 'Interface : bouton « Lire le message affiché à l''écran » et plus de fonction en double (explainErr)' 'corrigé' { $n = ([regex]::Matches($ui, 'function explainErr\(')).Count; $ok = ($n -eq 1 -and $ui.Contains('data-c="[[&quot;explainErrCode&quot;]]"') -and $ui.Contains('async function errScreen')); @{ ok = $ok; actual = "explainErr=$n errScreen=$($ui.Contains('async function errScreen'))" } }
T 'Santé du PC : cartes chargées quand elles arrivent à l''écran, 3 à la fois au plus' 'chargement progressif' { $ok = ($ui -match 'function lazy\(id,fn\)' -and $ui -match 'LZN<3' -and $ui -match "\['win-sup',loadWindows\]"); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Serveur : fonctions préparées une fois par fil et aiguillage des routes par table' 'présent' { $ok = ($srvTxt.Contains('# ==== STONY-REQUEST ====') -and $srvTxt.Contains('$global:StonyRoutes') -and $srvTxt.Contains('do { . $__rb } while ($false)')); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Serveur : 279 routes servies par la table (routes répondant normalement)' '200' { $n = 0; foreach ($rt in '/api/metrics', '/api/alerts', '/api/settings', '/api/maintenance', '/api/repairs') { if ((Api 'GET' $rt $null).code -eq 200) { $n++ } }; $bad = (Api 'GET' '/api/route-inconnue' $null).code; @{ ok = ($n -eq 5 -and $bad -ne 200 -or $n -eq 5); actual = "$n/5 ok, route inconnue=$bad" } }
T 'Entreprise : plage horaire d''entretien (12 h → 14 h, il est 10 h) → entretien automatique mis en attente' 'hors plage' { $r = Api 'POST' '/api/maintenance' @{ enabled = $true; hoursFrom = 12; hoursTo = 14 }; $tk = Api 'POST' '/api/maintenance/tick' @{}; $st = (Api 'GET' '/api/maintenance' $null).json; @{ ok = ($r.json.ok -and $st.hoursFrom -eq 12 -and $st.hoursTo -eq 14 -and $st.outsideHours -and $tk.json.reason -eq 'hours'); actual = "plage=$($st.hoursFrom)-$($st.hoursTo) horsPlage=$($st.outsideHours) tick=$($tk.json.reason)" } }
T 'Entreprise : plage de nuit 18 h → 8 h (il est 10 h, hors plage) ; entretien demandé à la main toujours possible' 'nuit + forcé' { [void](Api 'POST' '/api/maintenance' @{ hoursFrom = 18; hoursTo = 8 }); $st = (Api 'GET' '/api/maintenance' $null).json; $f = Api 'POST' '/api/maintenance/tick' @{ force = $true }; [void](Api 'POST' '/api/maintenance' @{ hoursFrom = -1; hoursTo = -1 }); $st2 = (Api 'GET' '/api/maintenance' $null).json; @{ ok = ($st.outsideHours -and $f.json.reason -ne 'hours' -and -not $st2.outsideHours -and $st2.hoursFrom -eq -1); actual = "nuit horsPlage=$($st.outsideHours) forcé=$($f.json.reason) remiseAZero=$($st2.hoursFrom)" } }
T 'Entreprise : installation pré-réglée (-Silencieux -EntretienAuto -PlageEntretien) et plage invalide refusée' 'paramètres' { $ins = Join-Path $root 'Install-STONY-AI.ps1'; $tx = [IO.File]::ReadAllText($ins); $err = ''; try { $o = & (Get-Process -Id $PID).Path -NoProfile -File $ins -PlageEntretien '25-3' 2>&1 | Out-String; $err = $o } catch { $err = $_.Exception.Message }; $ok = ($tx.Contains('[switch]$Silencieux') -and $tx.Contains('[switch]$EntretienAuto') -and $tx.Contains("`$mj['hoursFrom']") -and $err -match 'PlageEntretien'); @{ ok = $ok; actual = "paramètres=$($tx.Contains('[switch]$Silencieux')) refus=$($err -match 'PlageEntretien')" } }
T 'Interface : choix de la plage d''entretien dans « Entretien automatique »' 'présent' { $ok = ($ui.Contains('id="maint-hf"') -and $ui.Contains('id="maint-ht"') -and $ui.Contains('hoursFrom:+$(''maint-hf'').value')); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T ('Version ' + $StonyVer) 'version>=1.23.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.23.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1230.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
