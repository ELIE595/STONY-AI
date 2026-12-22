# Tests 1.8.0 : mises à jour signées en ligne (vérification, téléchargement, empreinte, installation, retour arrière, bêta, pause, déploiement progressif), réglages à distance, annonces, fiches à distance, avis — contre le vrai code du serveur (faux serveur local).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-180.ps1   (Node.js 22 ou plus récent requis pour le faux serveur)
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-180-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$env:STONY_FAKE_OLDPC = (@{ media = 'HDD'; bus = 'SATA'; diskName = 'WDC WD5000'; ramGb = 4; slots = 2; usedSlots = 1; maxRamGb = 16; cpu = 'Intel Core i3-2120'; cores = 2; logical = 2; osName = 'Microsoft Windows 10 Famille'; build = 19045; bootSec = 145; boots = @(@{ at = '2026-12-01T08:00:00'; sec = 150 }, @{ at = '2026-12-02T08:00:00'; sec = 140 }); bootLog = $true; startupCount = 14; freePct = 8; freeGb = 9; diskHealth = 'ok'; tempMax = 84; uptimeDays = 9; crashes30 = 3 } | ConvertTo-Json -Compress -Depth 4)
$env:STONY_FAKE_UPDCHK = (@{ wu = @('Mise à jour cumulative 2026-12', 'Définitions Microsoft Defender'); sw = @('Google Chrome', 'VLC media player', '7-Zip') } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WINTHEME = '{"dark":true,"accent":"#0078d4","highContrast":false}'
$env:STONY_FAKE_AIHW = '{"ramGb":8,"freeRamGb":3.1,"cores":4,"gpu":"Intel HD Graphics 620","vramGb":1,"diskFreeGb":40}'
$env:STONY_FAKE_OLLAMA = '{"installed":true,"online":true,"models":["llama3.2:1b"],"tps":4.2}'
$env:STONY_FAKE_LLM = '1'
# --- Faux serveur STONY (même code que Supabase, base en mémoire) ---
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) { Write-Host 'Node.js absent : les tests 1.8.0 du serveur ne peuvent pas tourner sur ce PC (ils tournent dans la chaîne GitHub).'; Write-Host 'Resultat : 0 / 0 reussis (Node.js absent)'; exit 0 }
$dlDir = Join-Path $tmp 'dl-serveur'; New-Item -ItemType Directory -Path $dlDir -Force | Out-Null; $env:STONY_FAKE_DL_DIR = $dlDir
$fakePort = 0; $fakeProc = $null; $ADMIN = 'jeton-admin-de-test-0123456789abcdef'
foreach ($fp in 54321..54340) {
    $fakeProc = Start-Process -FilePath $node.Source -ArgumentList @('--experimental-strip-types', '--no-warnings', ('"' + (Join-Path $root 'serveur\tests\fake-server.mjs') + '"'), $fp, $ADMIN) -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $tmp "fake-$fp.txt") -RedirectStandardError (Join-Path $tmp "fake-err-$fp.txt")
    for ($w = 0; $w -lt 40; $w++) { Start-Sleep -Milliseconds 250; try { $null = Invoke-WebRequest -UseBasicParsing -Uri "http://127.0.0.1:$fp/api/v1/health" -TimeoutSec 2; $fakePort = $fp; break } catch {} ; if ($fakeProc.HasExited) { break } }
    if ($fakePort) { break } else { try { $fakeProc.Kill() } catch {} }
}
if (-not $fakePort) { Write-Host 'ECHEC : faux serveur injoignable.'; exit 2 }
$FS = "http://127.0.0.1:$fakePort"
$env:STONY_SERVER_URL = "$FS/api"; $env:STONY_FAKE_COUNTRY = 'KE'
function FakeState { (Invoke-WebRequest -UseBasicParsing -Uri "$FS/__state" -TimeoutSec 10).Content | ConvertFrom-Json }
function FakeOwner {
    # 1.7.0 : l'administration exige la connexion du propriétaire (code par e-mail) ET le jeton admin.
    if ($script:OwnerH) { return $script:OwnerH }
    $em = 'proprio@example.com'
    $null = Invoke-WebRequest -UseBasicParsing -Uri "$FS/api/v1/account/start" -Method Post -ContentType 'application/json' -Body (@{ email = $em } | ConvertTo-Json -Compress)
    $cd = ((Invoke-WebRequest -UseBasicParsing -Uri "$FS/__code?email=$em").Content | ConvertFrom-Json).code
    $v = (Invoke-WebRequest -UseBasicParsing -Uri "$FS/api/v1/account/verify" -Method Post -ContentType 'application/json' -Body (@{ email = $em; code = $cd } | ConvertTo-Json -Compress)).Content | ConvertFrom-Json
    $script:OwnerH = @{ 'X-Stony-Admin' = $ADMIN; Authorization = 'Bearer ' + $v.access_token }; $script:OwnerH
}
$env:STONY_RELEASE_KEY = ((Invoke-WebRequest -UseBasicParsing -Uri "$FS/__pubkey").Content | ConvertFrom-Json).key
$env:STONY_TEST_DOWNLOAD_BASE = "$FS/__dl"
$env:STONY_TEST_NO_PAGE_TOKEN = '1'
$env:STONY_TEST_ONBOARD = '1'; $env:STONY_REPORTS_DIR = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $env:STONY_REPORTS_DIR -Force | Out-Null
$exe = (Get-Process -Id $PID).Path
function StartHost {
    $sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
    if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
    $activeFile = Join-Path $tmp 'STONY AI\active.port'; Remove-Item -LiteralPath $activeFile -Force -ErrorAction SilentlyContinue
    $script:srv = Start-Process @sp; $script:T = $null
    for ($i = 0; $i -lt 60 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $script:U = "http://127.0.0.1:$activePort"; $tf = Join-Path $tmp 'STONY AI\session.token'; if (Test-Path -LiteralPath $tf) { $tk = ([IO.File]::ReadAllText($tf)).Trim(); if ($tk -match '^[a-f0-9]{32}$') { $script:T = $tk } } } } } catch {} }
}
StartHost
if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; try { $srv.Kill() } catch {}; try { $fakeProc.Kill() } catch {}; exit 2 }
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




$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$D = Join-Path $tmp 'STONY AI'
function FS($m, $p, $b) { $prm = @{ UseBasicParsing = $true; Uri = "$FS/api$p"; Method = $m; Headers = (FakeOwner); ContentType = 'application/json' }; if ($null -ne $b) { $prm.Body = [Text.Encoding]::UTF8.GetBytes(($b | ConvertTo-Json -Depth 6 -Compress)) }; try { $r = Invoke-WebRequest @prm; [pscustomobject]@{ code = [int]$r.StatusCode; json = ($r.Content | ConvertFrom-Json) } } catch { [pscustomobject]@{ code = [int]$_.Exception.Response.StatusCode; json = $null } } }
function Sign($obj) { (Invoke-WebRequest -UseBasicParsing -Uri "$FS/__sign" -Method Post -ContentType 'application/json' -Body ([Text.Encoding]::UTF8.GetBytes(($obj | ConvertTo-Json -Depth 6 -Compress)))).Content | ConvertFrom-Json }
# Fabrique un vrai paquet STONY-AI-<v>-complet.zip (programme + installateur factice) servi par le faux serveur.
function MakeZip([string]$v) {
    $w = Join-Path $tmp ('pkg-' + $v); $pk = Join-Path $w ('STONY-AI-' + $v); New-Item -ItemType Directory -Path $pk -Force | Out-Null
    $pad = [Convert]::ToBase64String([byte[]](1..3000 | ForEach-Object { Get-Random -Maximum 256 }))   # le serveur refuse un paquet de moins de 1000 octets
    [IO.File]::WriteAllText((Join-Path $pk 'StonyAI.ps1'), "`$AppVersion = '$v'`n'version de test'`n# $pad`n")
    [IO.File]::WriteAllText((Join-Path $pk 'Install-STONY-AI.ps1'), "'installateur de test'`n")
    $z = Join-Path $dlDir ('STONY-AI-' + $v + '-complet.zip'); Remove-Item -LiteralPath $z -Force -ErrorAction SilentlyContinue
    Compress-Archive -Path $pk -DestinationPath $z
    $z
}
function Publish([string]$v, [string]$ch, [int]$pct, [string]$shaOverride) {
    $z = MakeZip $v; $sha = $(if ($shaOverride) { $shaOverride } else { (Get-FileHash -LiteralPath $z -Algorithm SHA256).Hash.ToLowerInvariant() })
    $m = [ordered]@{ version = $v; channel = $ch; url = "https://github.com/elie595/STONY-AI/releases/download/v$v/STONY-AI-$v-complet.zip"; sha256 = $sha; size = [long](Get-Item -LiteralPath $z).Length; notes_fr = "Nouveautés de la $v"; notes_en = "What's new in $v"; published_at = (Get-Date).ToUniversalTime().ToString('o') }
    $s = Sign $m
    $r = FS 'POST' '/v1/admin/releases' @{ manifest_b64 = $s.b64; signature = $s.signature }
    if ($pct -gt 0) { $null = FS 'POST' '/v1/admin/releases/rollout' @{ version = $v; rollout_pct = $pct } }
    $r
}
function AU { (Api 'GET' '/api/appupdate' $null).json }
function Check { (Api 'POST' '/api/appupdate/check' @{}).json }

# A. Réglages par défaut
T 'Par défaut : vérification quotidienne active, bêta non, clé et serveur réglés (test)' 'auto, pas bêta' { $a = AU; @{ ok = ($a.auto -and -not $a.beta -and $a.key -and $a.server -and -not $a.packaged); actual = "auto=$($a.auto) beta=$($a.beta) key=$($a.key)" } }
T 'Tranche de déploiement tirée au hasard (0 à 99), gardée sur ce PC' '0..99' { $j = [IO.File]::ReadAllText((Join-Path $D 'app-update.json')) | ConvertFrom-Json; @{ ok = ([int]$j.bucket -ge 0 -and [int]$j.bucket -le 99); actual = $j.bucket } }
T 'Aucune version publiée : « STONY AI est à jour »' 'à jour' { $c = Check; @{ ok = ($c.ok -and -not $c.available -and $c.text -match 'à jour'); actual = $c.text } }

# B. Une version signée, publiée à 100 %
T 'L''éditeur publie la 9.9.9 signée (le serveur vérifie la signature)' '201' { $r = Publish '9.9.9' 'stable' 100 ''; @{ ok = ($r.code -eq 201); actual = $r.code } }
T 'Vérifier : nouvelle version 9.9.9 trouvée, notes affichées' '9.9.9' { $c = Check; @{ ok = ($c.available -and $c.version -eq '9.9.9' -and $c.notes -match '9\.9\.9'); actual = $c.text } }
T 'La requête n''envoie ni identifiant ni clé du PC' 'aucun' { $s = (Invoke-WebRequest -UseBasicParsing -Uri "$FS/__state").Content | ConvertFrom-Json; @{ ok = (@($s.installs).Count -eq 0); actual = "$(@($s.installs).Count) installation(s) connue(s)" } }
T 'Télécharger et vérifier : signature + empreinte SHA-256 contrôlées, fichier gardé' 'vérifié' { $r = (Api 'POST' '/api/appupdate/download' @{}).json; $f = Join-Path $D 'mises-a-jour\STONY-AI-9.9.9-complet.zip'; @{ ok = ($r.ok -and (Test-Path -LiteralPath $f) -and $r.text -match 'vérifiée'); actual = $r.text } }
T 'Installer maintenant : paquet vérifié, installateur prêt, version actuelle gardée pour revenir en arrière' 'prêt + sauvegarde' { $r = (Api 'POST' '/api/appupdate/install' @{}).json; $log = Get-Content -LiteralPath (Join-Path $D 'update-launch.log') -Raw -ErrorAction SilentlyContinue; $bk = Join-Path $D ('mises-a-jour\precedente-' + $StonyVer + '\STONY-AI-' + $StonyVer + '\StonyAI.ps1'); @{ ok = ($r.ok -and $log -match 'STONY-AI-9\.9\.9' -and (Test-Path -LiteralPath $bk)); actual = $r.text } }
T 'Revenir en arrière : refusé si la version gardée n''est pas plus ancienne' 'refus' { $r = (Api 'POST' '/api/appupdate/rollback' @{}).json; @{ ok = (-not $r.ok -and $r.text -match 'pas plus ancienne'); actual = $r.text } }
T 'Revenir en arrière : lance l''installateur de la version gardée (simulation d''une 1.7.0 gardée)' 'lancé' { $f = Join-Path $D 'app-update.json'; $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json; $j.previous.version = '1.7.0'; [IO.File]::WriteAllText($f, ($j | ConvertTo-Json -Depth 6)); $r = (Api 'POST' '/api/appupdate/rollback' @{}).json; $log = Get-Content -LiteralPath (Join-Path $D 'update-launch.log') -Raw; @{ ok = ($r.ok -and $log -match 'precedente-'); actual = $r.text } }

# C. Fichiers modifiés ou faux
T 'Empreinte différente de celle signée : fichier refusé et effacé' 'refus' { $null = Publish '9.9.11' 'stable' 100 ('0' * 64); $c = Check; $r = (Api 'POST' '/api/appupdate/download' @{}).json; @{ ok = ($c.version -eq '9.9.11' -and -not $r.ok -and $r.text -match 'Empreinte|Taille' -and -not (Test-Path -LiteralPath (Join-Path $D 'mises-a-jour\STONY-AI-9.9.11-complet.zip'))); actual = $r.text } }
T 'Annonce modifiée après signature : refusée par l''appli (même si le serveur était piraté)' 'signature refusée' { $f = Join-Path $D 'app-update.json'; $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json; $txt = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($j.found.manifest_b64)) -replace 'github\.com/elie595', 'github.com/pirate'; $j.found.manifest_b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($txt)); [IO.File]::WriteAllText($f, ($j | ConvertTo-Json -Depth 6)); $r = (Api 'POST' '/api/appupdate/download' @{}).json; @{ ok = (-not $r.ok -and $r.text -match 'Signature refusée'); actual = $r.text } }
T 'Le serveur refuse une version signée avec une autre clé' '400' { $m = [ordered]@{ version = '9.9.12' }; $r = FS 'POST' '/v1/admin/releases' @{ manifest_b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('{"version":"9.9.12"}')); signature = [Convert]::ToBase64String([byte[]](1..64)) }; @{ ok = ($r.code -eq 400); actual = $r.code } }

# D. Bêta, pause, déploiement progressif, option coupée
T 'Bêta : invisible sans la case, proposée avec la case' 'stable puis bêta' { $null = FS 'POST' '/v1/admin/releases/rollout' @{ version = '9.9.11'; paused = $true }; $null = Publish '9.9.20' 'beta' 100 ''; $c1 = Check; $null = Api 'POST' '/api/appupdate' @{ beta = $true }; $c2 = Check; @{ ok = ($c1.version -eq '9.9.9' -and $c2.version -eq '9.9.20' -and $c2.channel -eq 'beta'); actual = "$($c1.version) puis $($c2.version)" } }
T 'Pause par l''éditeur : la bêta n''est plus proposée' '9.9.9' { $null = FS 'POST' '/v1/admin/releases/rollout' @{ version = '9.9.20'; paused = $true }; $c = Check; @{ ok = ($c.version -eq '9.9.9'); actual = $c.version } }
T 'Déploiement à 0 % : personne ne la reçoit encore' 'à jour' { $null = FS 'POST' '/v1/admin/releases/rollout' @{ version = '9.9.9'; rollout_pct = 0 }; $c = Check; @{ ok = (-not $c.available); actual = $c.text } }
T 'Vérification quotidienne coupée : rien n''est demandé automatiquement' 'désactivée' { $null = Api 'POST' '/api/appupdate' @{ auto = $false; beta = $false }; $t1 = (Api 'POST' '/api/appupdate/tick' @{}).json; $c = (Api 'POST' '/api/appupdate/check' @{ auto = $true }).json; $null = Api 'POST' '/api/appupdate' @{ auto = $true }; @{ ok = ($t1.skipped -and $c.text -match 'désactivée'); actual = $c.text } }

# E. Réglages à distance, annonces, fiches
T 'Interrupteur : une réparation coupée à distance est refusée sur le PC' 'suspendue' { $null = FS 'POST' '/v1/admin/config' @{ key = 'repairs_off'; value = @('print_spooler') }; $null = Check; $r = (Api 'POST' '/api/repairs' @{ id = 'print_spooler'; confirm = $true }).json; @{ ok = (-not $r.ok -and $r.error -match 'suspendue'); actual = $r.error } }
T 'Interrupteur : une opération de dépannage coupée est refusée' '403' { $null = FS 'POST' '/v1/admin/config' @{ key = 'fixes_off'; value = @('app_close') }; $null = Check; $r = Api 'POST' '/api/fix/plan' @{ fix = 'app_close'; args = @{ pid = 1 } }; @{ ok = ($r.code -eq 403 -and $r.json.error -match 'suspendue'); actual = "$($r.code) $($r.json.error)" } }
T 'Les interrupteurs ne peuvent que couper : une autre réparation marche toujours (contrôle de la liste)' 'liste exacte' { $c = [IO.File]::ReadAllText((Join-Path $D 'remote-config.json')) | ConvertFrom-Json; @{ ok = (@($c.repairs_off) -join ',' -eq 'print_spooler' -and @($c.fixes_off) -join ',' -eq 'app_close'); actual = (@($c.repairs_off) -join ',') } }
T 'Annonce de l''équipe : reçue et affichée en texte simple' 'annonce' { $null = FS 'POST' '/v1/admin/announcements' @{ title = 'Maintenance dimanche'; body = 'Le serveur sera en pause dimanche matin.'; lang = 'fr' }; $null = Check; $a = AU; @{ ok = (@($a.announcements).Count -eq 1 -and $a.announcements[0].title -eq 'Maintenance dimanche'); actual = "$(@($a.announcements).Count) annonce(s)" } }
T 'Fiches à distance : pack signé reçu, nouvelle fiche trouvée par la recherche' 'fiche trouvée' {
    $ok1 = [ordered]@{ id = 'remote-imprimante-bt'; cat = 'imprimante'; fr = [ordered]@{ t = 'Imprimante Bluetooth invisible'; k = @('imprimante bluetooth invisible', 'imprimante bluetooth'); s = @('Allumez le Bluetooth de l imprimante.', 'Ajoutez-la dans Paramètres > Bluetooth.') }; en = [ordered]@{ t = 'Bluetooth printer not found'; k = @('bluetooth printer not found'); s = @('Turn on the printer Bluetooth.') }; tools = @() }
    $bad1 = [ordered]@{ id = 'remote-lien'; cat = 'reseau'; fr = [ordered]@{ t = 'Fiche avec lien'; k = @('fiche lien piege'); s = @('Allez sur https://evil.example') }; en = [ordered]@{ t = 'Link card'; k = @('link'); s = @('Go to the site.') }; tools = @() }
    $bad2 = [ordered]@{ id = 'remote-outil'; cat = 'reseau'; fr = [ordered]@{ t = 'Fiche avec outil'; k = @('fiche outil piege'); s = @('Lancez l outil.') }; en = [ordered]@{ t = 'Tool card'; k = @('tool'); s = @('Run it.') }; tools = @('run:powershell') }
    $s = Sign ([ordered]@{ version = 1; fiches = @($ok1, $bad1, $bad2) }); $p = FS 'POST' '/v1/admin/kb' @{ pack_b64 = $s.b64; signature = $s.signature }
    $null = Check; $k = (Api 'POST' '/api/kb/search' @{ q = 'imprimante bluetooth invisible'; lang = 'fr' }).json; $txt = ($k | ConvertTo-Json -Depth 6)
    $k2 = ((Api 'POST' '/api/kb/search' @{ q = 'fiche lien piege'; lang = 'fr' }).json | ConvertTo-Json -Depth 6); $k3 = ((Api 'POST' '/api/kb/search' @{ q = 'fiche outil piege'; lang = 'fr' }).json | ConvertTo-Json -Depth 6)
    @{ ok = ($p.code -eq 201 -and $txt -match 'remote-imprimante-bt' -and $k2 -notmatch 'remote-lien' -and $k3 -notmatch 'remote-outil'); actual = "pack=$($p.code)" } }
T 'Fiches à distance : fichier local modifié (signature cassée) → ignoré, fiches d''origine gardées' 'ignoré' { $f = Join-Path $D 'kb-remote.json'; $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json; $j.signature = [Convert]::ToBase64String([byte[]](1..64)); [IO.File]::WriteAllText($f, ($j | ConvertTo-Json -Compress)); Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 2; try { $srv.Kill() } catch {}; StartHost; $k = ((Api 'POST' '/api/kb/search' @{ q = 'imprimante bluetooth invisible'; lang = 'fr' }).json | ConvertTo-Json -Depth 6); $k0 = ((Api 'POST' '/api/kb/search' @{ q = 'pc lent'; lang = 'fr' }).json | ConvertTo-Json -Depth 6); @{ ok = ($k -notmatch 'remote-imprimante-bt' -and $k0 -match 'slow-general'); actual = 'contrôle' } }

# F. Avis sur les réponses
T 'Avis : sans accord pour les statistiques, rien n''est noté' 'queued false' { $r = (Api 'POST' '/api/feedback' @{ useful = $true; mode = 'local' }).json; @{ ok = (-not $r.queued); actual = "$($r.queued)" } }
T 'Avis : avec les statistiques, « utile oui/non » noté sans aucun texte' 'answer_feedback' { $null = Api 'POST' '/api/telemetry/consent' @{ consent = 'stats' }; $r = (Api 'POST' '/api/feedback' @{ useful = $false; mode = 'pirate'; text = 'mon mot de passe' }).json; $p = (Api 'GET' '/api/telemetry/preview' $null).json; $e = @($p.events | Where-Object { $_.name -eq 'answer_feedback' })[0]; @{ ok = ($r.queued -and $e.props.useful -eq $false -and $e.props.mode -eq 'local' -and (($e | ConvertTo-Json -Depth 4) -notmatch 'passe')); actual = ($e | ConvertTo-Json -Compress -Depth 4) } }

# G. Code, interface, documents
T 'Programme livré : clé de publication vide (mises à jour en ligne coupées tant qu''elle n''est pas réglée)' '$StonyReleaseKey vide' { @{ ok = ($srvTxt -match "(?m)^\`$StonyReleaseKey = ''"); actual = 'contrôle' } }
T 'Vérification ECDSA P-256 / SHA-256 avec la clé publique, et empreinte SHA-256 du fichier' 'code' { @{ ok = ($srvTxt.Contains("CreateFromValue('1.2.840.10045.3.1.7')") -and $srvTxt.Contains('HashAlgorithmName]::SHA256') -and $srvTxt.Contains("Get-FileHash -LiteralPath `$part -Algorithm SHA256")); actual = 'contrôle' } }
T 'Interface : carte « Mises à jour de STONY AI » avant le compte, règles [hidden], avis dans l''assistant' 'au-card' { $i1 = $html.IndexOf('id="au-card"'); $i2 = $html.IndexOf('id="acc-card"'); @{ ok = ($i1 -gt 0 -and $i1 -lt $i2 -and $html.Contains('#au-found[hidden],#au-dl[hidden]') -and $html.Contains("fbRow(qa,'instant')") -and $html.Contains("if(k==='set'){loadTel();loadAcc();loadAu()}")); actual = "$i1 < $i2" } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Confidentialité : vérification quotidienne, bêta et avis expliqués' 'privacy' { $pv = [IO.File]::ReadAllText((Join-Path $root 'docs\privacy.html')); @{ ok = ($pv -match 'une fois par jour' -and $pv -match 'bêta' -and $pv -match 'Cette réponse vous a aidé'); actual = 'contrôle' } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup).Count)" } }
T ('Version ' + $StonyVer + ' annoncée par le service') 'version>=1.8.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.8.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}; try { $fakeProc.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-180.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
