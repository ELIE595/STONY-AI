# Tests 1.29.0 : stockage intelligent (jugement prouvé, un seul accord, apprentissage, prévision, veille).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1290.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1290-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd


# --- un faux PC : de vrais inutiles, et des « faux amis » qui ne doivent JAMAIS être dits inutiles ---
$dl = Join-Path $tmp 'Dl'; $old = (Get-Date).AddDays(-20)
function Big([string]$rel, [double]$mb, [int]$days = 20, [int]$seed = 0) { $p = Join-Path $dl $rel; New-Item -ItemType Directory -Path (Split-Path $p) -Force | Out-Null; $fs = [IO.File]::Create($p); try { $fs.SetLength([long]($mb * 1MB)); if ($seed) { $fs.Position = 1000; $fs.WriteByte([byte]$seed) } } finally { $fs.Dispose() }; [IO.File]::SetLastWriteTime($p, (Get-Date).AddDays(-$days)); $p }
$unity = Big 'UnityInstallers/UnitySetup64-6000.3.30f1.exe' 40; $piece = Big 'UnityInstallers/android/ndk.zip' 12; $blend = Big 'blender-5.3.1-windows-x64.msi' 20
$porta = Big 'chrome-portable.exe' 30; $inco = Big 'InconnuSetup.exe' 25 60; $neuf = Big 'BlenderSetup-neuf.exe' 10 0; [IO.File]::SetLastWriteTime($neuf, (Get-Date).AddMinutes(-5))
$orig = Big 'rapport.zip' 6 20 7; $copie = Big 'rapport (1).zip' 6 20 7; $v1 = Big 'video.mp4' 8 20 1; $v2 = Big 'video (1).mp4' 8 20 2
$film = Big 'film.mp4' 320 200; $gard = Big 'BlenderSetup-ancien.msi' 15
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
function Zipped([string]$n, [bool]$same) { $d = Join-Path $dl $n; New-Item -ItemType Directory -Path "$d/sous" -Force | Out-Null; $r = New-Object byte[] (6MB); (New-Object Random 5).NextBytes($r); [IO.File]::WriteAllBytes("$d/a.bin", $r); [IO.File]::WriteAllText("$d/sous/b.txt", 'bonjour'); $z = Join-Path $dl "$n.zip"; [IO.Compression.ZipFile]::CreateFromDirectory($d, $z); if (-not $same) { [IO.File]::WriteAllText("$d/sous/b.txt", 'bonjour, texte modifié') }; [IO.File]::SetLastWriteTime($z, $old); $z }
$zOk = Zipped 'photos-ete' $true; $zNon = Zipped 'travail' $false
foreach ($g in 'MonJeu', 'PasUnJeu') { [void](Big "$g/Library/cache.bin" 110) }; New-Item -ItemType Directory -Path (Join-Path $dl 'MonJeu/Assets'), (Join-Path $dl 'MonJeu/ProjectSettings') -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $dl 'MonJeu/ProjectSettings/ProjectVersion.txt'), 'm_EditorVersion: 6000'); [IO.File]::WriteAllText((Join-Path $dl 'MonJeu/Assets/niveau.unity'), 'mon travail'); (Get-Item (Join-Path $dl 'MonJeu/Library')).LastWriteTime = $old
$env:STONY_STORE_DIRS = (@{ downloads = @($dl); documents = @(); desktop = @(); pictures = @(); videos = @(); music = @(); apps = @() } | ConvertTo-Json -Compress); $trash = Join-Path $tmp 'Corbeille'; $env:STONY_TRASH_DIR = $trash
$env:STONY_FAKE_APPS = '[{"name":"Unity 6000.3.30f1","publisher":"Unity","mb":9000,"exe":"Unity.exe"},{"name":"Blender 5.3","publisher":"BF","mb":900,"exe":"blender.exe"},{"name":"Google Chrome","publisher":"Google","mb":400,"exe":"chrome.exe"}]'
$env:STONY_FAKE_BOOSTFREE = '{"free":10737418240,"total":274877906944}'; $env:STONY_FAKE_SYSFREEPCT = '3.9'
$dm = 1..10 | ForEach-Object { '{"d":"' + (Get-Date).AddDays($_ - 11).ToString('yyyy-MM-dd') + '","n":900,"cpu":20,"ram":70,"disk":' + (85 + $_) + ',"diskLast":' + (85 + $_) + '}' }; [IO.File]::WriteAllLines((Join-Path $sd 'daily-metrics.jsonl'), [string[]]$dm)
[IO.File]::WriteAllText((Join-Path $sd 'storage.json'), '{"auto":false,"keep":[],"yes":{},"no":{},"freed":0,"runs":0,"snaps":[{"d":"' + (Get-Date).AddDays(-6).ToString('yyyy-MM-dd') + '","c":{"downloads":1000,"videos":5}}]}')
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
function Scan { $r = Api 'GET' '/api/storage?cat=downloads' $null; $script:L = @($r.json.items); $r.json }
function It([string]$p) { @($script:L | Where-Object { $_.path -eq $p })[0] }
$h = (Api 'GET' '/api/storage' $null).json
T 'Accueil : comme la page Stockage de Windows' '11 catégories, 246 Go utilisés' { @{ ok = ($h.ok -and @($h.cats).Count -eq 11 -and [math]::Round($h.used / 1GB) -eq 246 -and -not $h.auto); actual = "$(@($h.cats).Count) ; $($h.usedTxt)" } }
T 'Prévision : 1 % par jour, 3,9 % libres' 'environ 3 jours' { @{ ok = ($h.days -ge 3 -and $h.days -le 4); actual = "$($h.days) jour(s)" } }
$s1 = Scan
T 'Taille de la catégorie juste' '755 Mo environ' { $real = (Get-ChildItem $dl -Recurse -File | Measure-Object Length -Sum).Sum; @{ ok = ($s1.bytes -eq $real -and -not $s1.partial); actual = "$([math]::Round($s1.bytes/1MB)) / $([math]::Round($real/1MB)) Mo" } }
T 'Installateur récent d''un logiciel déjà installé : trouvé et coché' 'Unity et Blender' { $a = It $unity; $b = It $blend; @{ ok = ($a.kind -eq 'installer' -and $a.checked -and $a.why -match 'Unity' -and $b.kind -eq 'installer' -and $b.checked); actual = $a.why } }
T 'Copie identique : trouvée' 'rapport (1).zip' { $a = It $copie; @{ ok = ($a.kind -eq 'dup' -and $a.checked -and -not (It $orig)); actual = $a.why } }
T 'Archive déjà ouverte : prouvée' 'photos-ete.zip' { $a = It $zOk; @{ ok = ($a.kind -eq 'zipdone' -and $a.checked); actual = $a.why } }
T 'Copie de travail Unity : proposée' 'MonJeu › Library' { $a = It (Join-Path (Join-Path $dl 'MonJeu') 'Library'); @{ ok = ($a.kind -eq 'unity' -and $a.verdict -eq 'drop' -and $a.checked); actual = $a.why } }
T 'Faux ami : programme portable sans installateur' 'jamais inutile' { $a = It $porta; @{ ok = (-not $a -or $a.verdict -ne 'drop'); actual = "$($a.verdict)" } }
T 'Faux ami : installateur d''un logiciel absent' 'à vous de voir, non coché' { $a = It $inco; @{ ok = ($a.verdict -eq 'see' -and -not $a.checked); actual = "$($a.verdict) $($a.why)" } }
T 'Faux ami : installateur téléchargé il y a 5 minutes' 'non proposé' { $a = It $neuf; @{ ok = (-not $a); actual = "$($a.verdict)" } }
T 'Faux ami : même taille, contenu différent' 'non proposé' { @{ ok = (-not (It $v2) -and -not (It $v1)); actual = 'vérifié' } }
T 'Faux ami : archive dont le dossier a été modifié' 'non proposée' { $a = It $zNon; @{ ok = (-not $a -or $a.verdict -ne 'drop'); actual = "$($a.verdict)" } }
T 'Faux ami : dossier « Library » qui n''est pas un projet Unity' 'non proposé' { @{ ok = (-not @($script:L | Where-Object { $_.path -match 'PasUnJeu' -and $_.verdict -eq 'drop' }).Count); actual = 'vérifié' } }
T 'Gros fichier personnel : montré, jamais coché' 'film.mp4' { $a = It $film; @{ ok = ($a.verdict -eq 'see' -and -not $a.checked); actual = $a.why } }
T 'Pièce rangée avec l''installateur : montrée, non cochée' 'ndk.zip' { $a = It $piece; @{ ok = ($a.verdict -eq 'see' -and -not $a.checked); actual = $a.why } }
$pick = @($script:L | Where-Object { $_.checked }); $keepId = (It $gard).id
T 'Sans confirmation : rien n''est fait' '400' { $r = Api 'POST' '/api/storage' @{ ids = @($pick.id) }; @{ ok = ($r.code -eq 400 -and (Test-Path -LiteralPath $unity)); actual = "HTTP $($r.code)" } }
T 'Demande truquée : chemin ou identifiant inventé' '400' { $r = Api 'POST' '/api/storage' @{ ids = @($film, '../../Windows', 'abcdef123456'); confirm = $true }; @{ ok = ($r.code -eq 400 -and (Test-Path -LiteralPath $film)); actual = "HTTP $($r.code)" } }
T 'Arrêt d''urgence : rien n''est enlevé' '400' { [void](Api 'POST' '/api/panic' @{ on = $true }); $r = Api 'POST' '/api/storage' @{ ids = @($pick.id); confirm = $true }; [void](Api 'POST' '/api/panic' @{ on = $false }); @{ ok = ($r.code -eq 400 -and (Test-Path -LiteralPath $unity)); actual = "HTTP $($r.code)" } }
[IO.File]::AppendAllText($blend, 'x'); [IO.File]::WriteAllText($orig, 'original remplacé')
$run = (Api 'POST' '/api/storage' @{ ids = @(@($pick | Where-Object { $_.id -ne $keepId } | ForEach-Object { $_.id }) + (It $film).id); kept = @($keepId); confirm = $true }).json
T 'Un clic : l''inutile est parti' 'installateur, archive ouverte, copie Unity' { @{ ok = ($run.ok -and -not (Test-Path -LiteralPath $unity) -and -not (Test-Path -LiteralPath $zOk) -and @(Get-ChildItem (Join-Path $dl 'MonJeu/Library') -Recurse -File -ErrorAction SilentlyContinue).Count -eq 0); actual = "$($run.done) ; $($run.bytesTxt)" } }
T 'Fichier modifié depuis l''analyse : gardé' 'blender.msi présent' { @{ ok = (Test-Path -LiteralPath $blend); actual = "$(@($run.results | Where-Object { -not $_.ok } | ForEach-Object { $_.text }) -join ' | ')" } }
T 'Original changé entre-temps : la copie est gardée' 'rapport (1).zip présent' { @{ ok = (Test-Path -LiteralPath $copie); actual = 'vérifié' } }
T 'Fichier personnel choisi : à la Corbeille, récupérable' 'film.mp4' { $n = @(Get-ChildItem $trash -Filter '*film.mp4' -ErrorAction SilentlyContinue).Count; @{ ok = ($n -eq 1 -and -not (Test-Path -LiteralPath $film) -and $run.bin -gt 0); actual = "$n ; $($run.binTxt)" } }
T 'Le travail est intact' 'niveau, dossiers, faux amis' { $miss = @(@((Join-Path $dl 'MonJeu/Assets/niveau.unity'), (Join-Path $dl 'photos-ete/a.bin'), (Join-Path $dl 'photos-ete/sous/b.txt'), (Join-Path $dl 'PasUnJeu/Library/cache.bin'), $porta, $inco, $neuf, $v1, $v2, $zNon, $piece, $gard) | Where-Object { -not (Test-Path -LiteralPath $_) }); @{ ok = (-not $miss.Count); actual = "manquants : $($miss.Count) $($miss -join ',')" } }
[void](Scan)
T 'Il apprend : ce que vous gardez n''est plus proposé' 'à garder' { $a = It $gard; @{ ok = ($a.verdict -eq 'keep' -and -not $a.checked -and $a.kept); actual = "$($a.verdict) : $($a.why)" } }
T 'Mémoire des choix : aucun chemin en clair' 'empreinte seulement' { $x = [IO.File]::ReadAllText((Join-Path $sd 'storage.json')); @{ ok = ($x -match '"keep"' -and $x -notmatch 'Blender|ancien|Dl'); actual = "$($x.Length) caractères" } }
T 'Oublier mes choix' 'proposé de nouveau' { [void](Api 'POST' '/api/storage' @{ forget = $true }); [void](Scan); $a = It $gard; @{ ok = ($a.verdict -eq 'drop'); actual = "$($a.verdict)" } }
T 'Ce qui grossit : comparé à la mesure d''il y a 6 jours' 'rien sous 1 Go' { $q = (Api 'GET' '/api/storage' $null).json; @{ ok = ($q.ok -and @($q.grow | Where-Object { $_ }).Count -eq 0); actual = "$(@($q.grow | Where-Object { $_ }).Count)" } }
T 'Toutes les catégories répondent' '11 x ok' { $n = 0; foreach ($c in @($h.cats)) { $r = Api 'GET' "/api/storage?cat=$($c.key)" $null; if ($r.code -eq 200 -and $r.json.ok) { $n++ } }; $bad = (Api 'GET' '/api/storage?cat=..%2F' $null).code; @{ ok = ($n -eq 11 -and $bad -eq 400); actual = "$n ; inconnue=$bad" } }
# --- veille : disque à 3,9 % libres. 600 Mo d'installateurs déjà utilisés arrivent ---
$g1 = Big 'BlenderSetup-gros.msi' 600; [void](Api 'POST' '/api/maintenance' @{ enabled = $true })
[void](Api 'POST' '/api/autofix' @{ run = $true })
T 'Veille : il cherche tout seul et prévient avec le chiffre, sans rien toucher' 'alerte, fichier présent' { $au = [IO.File]::ReadAllText((Join-Path $sd 'audit.jsonl')); @{ ok = ($au -match 'STONY AI a trouvé 6\d\d Mo' -and (Test-Path -LiteralPath $g1)); actual = [regex]::Match($au, 'STONY AI a trouvé [^\\"]+').Value } }
T 'Nettoyage automatique autorisé : il enlève le prouvé, jamais le reste' 'installateur parti, MonJeu et faux amis intacts' {
    [void](Api 'POST' '/api/storage' @{ auto = $true }); $af = Join-Path $sd 'autofix.json'; $x = [IO.File]::ReadAllText($af); [IO.File]::WriteAllText($af, [regex]::Replace($x, '"smartNag":\s*"[^"]*"', '"smartNag":"2020-01-01T00:00:00"')); [void](Api 'POST' '/api/autofix' @{ run = $true })
    @{ ok = (-not (Test-Path -LiteralPath $g1) -and (Test-Path -LiteralPath $porta) -and (Test-Path -LiteralPath $inco) -and (Test-Path -LiteralPath $piece) -and (Test-Path -LiteralPath (Join-Path $dl 'MonJeu/Assets/niveau.unity'))); actual = "gros=$(Test-Path -LiteralPath $g1)" } }
T 'Petits nettoyages : notés, sans déranger' 'moins de 50 Mo : silence' { @{ ok = ($srvTxt.Contains("if (`$mb -lt 50 -and -not `$files -and `$kind -ne 'Réseau') { return }")); actual = 'vérifié' } }
T 'Interface : écran, 4 traductions, aucune trace de l''ancien écran' 'présent' { $n = ([regex]::Matches($ui, [regex]::Escape('"À vous de voir":'))).Count; @{ ok = ($ui.Contains('id="place-card"') -and $n -eq 4 -and $ui -notmatch 'placeRender'); actual = "traductions=$n" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1290.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
