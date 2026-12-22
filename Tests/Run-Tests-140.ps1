# Tests 1.4.0 : dépannage du quotidien, recherche dans le contenu, fichiers perdus, recherche Internet avec accord, langues.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-140.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-140-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$env:STONY_FAKE_OLDPC = (@{ media = 'HDD'; bus = 'SATA'; diskName = 'WDC WD5000'; ramGb = 4; slots = 2; usedSlots = 1; maxRamGb = 16; cpu = 'Intel Core i3-2120'; cores = 2; logical = 2; osName = 'Microsoft Windows 10 Famille'; build = 19045; bootSec = 145; boots = @(@{ at = '2026-12-01T08:00:00'; sec = 150 }, @{ at = '2026-12-02T08:00:00'; sec = 140 }); bootLog = $true; startupCount = 14; freePct = 8; freeGb = 9; diskHealth = 'ok'; tempMax = 84; uptimeDays = 9; crashes30 = 3 } | ConvertTo-Json -Compress -Depth 4)
$env:STONY_FAKE_UPDCHK = (@{ wu = @('Mise à jour cumulative 2026-12', 'Définitions Microsoft Defender'); sw = @('Google Chrome', 'VLC media player', '7-Zip') } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WINTHEME = '{"dark":true,"accent":"#0078d4","highContrast":false}'
$env:STONY_FAKE_AIHW = '{"ramGb":8,"freeRamGb":3.1,"cores":4,"gpu":"Intel HD Graphics 620","vramGb":1,"diskFreeGb":40}'
$env:STONY_FAKE_OLLAMA = '{"installed":true,"online":true,"models":["llama3.2:1b"],"tps":4.2}'
$env:STONY_FAKE_LLM = '1'

# --- Données simulées 1.4.0 (aucun vrai navigateur, scanner, Office ni journal Windows n'est touché) ---
$fx = Join-Path $tmp 'fx'; New-Item -ItemType Directory -Path $fx -Force | Out-Null
$udir = Join-Path $tmp 'Dl'; New-Item -ItemType Directory -Path $udir -Force | Out-Null
# Programme de test que l'on pourra fermer pour de vrai
if ($PSVersionTable.PSVersion.Major -ge 6 -and -not $IsWindows) { $victim = Start-Process -FilePath 'sleep' -ArgumentList '300' -PassThru } else { $victim = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\ping.exe') -ArgumentList '-n 300 127.0.0.1' -WindowStyle Hidden -PassThru }
Start-Sleep -Milliseconds 300; $victimName = (Get-Process -Id $victim.Id).ProcessName
$env:STONY_FAKE_APPS = (@(@{ id = $victim.Id; name = $victimName; title = 'Document sans titre - Bloc-notes simulé'; responding = $false; mb = 420; cpu = 3 }, @{ id = 4; name = 'explorer'; title = 'Explorateur'; responding = $true; mb = 120; cpu = 1 }, @{ id = 999999; name = 'msedge'; title = 'STONY AI'; responding = $true; mb = 300; cpu = 1 }) | ConvertTo-Json -Compress)
# Navigateur simulé (structure d'un profil Chrome)
$bdir = Join-Path $fx 'Chrome User Data'; $prof = Join-Path $bdir 'Default'; New-Item -ItemType Directory -Path $prof -Force | Out-Null
$good = Join-Path $prof 'Extensions\aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\1.0_0'; $bad = Join-Path $prof 'Extensions\bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\2.3_0'
New-Item -ItemType Directory -Path $good, $bad, (Join-Path $bad '_locales\fr') -Force | Out-Null
'{"name":"Traducteur officiel","version":"1.0","manifest_version":3,"update_url":"https://clients2.google.com/service/update2/crx","permissions":["storage"]}' | Set-Content -LiteralPath (Join-Path $good 'manifest.json') -Encoding UTF8
'{"name":"__MSG_appName__","default_locale":"fr","version":"2.3","manifest_version":3,"permissions":["proxy","tabs"],"host_permissions":["<all_urls>"],"chrome_settings_overrides":{"homepage":"https://super-recherche.example/","search_provider":{"name":"SuperRecherche","search_url":"https://super-recherche.example/?q={searchTerms}"}}}' | Set-Content -LiteralPath (Join-Path $bad 'manifest.json') -Encoding UTF8
'{"appName":{"message":"Super Recherche Express"}}' | Set-Content -LiteralPath (Join-Path $bad '_locales\fr\messages.json') -Encoding UTF8
$it = [string]((([datetime]::UtcNow.AddDays(-3)).ToFileTimeUtc()) / 10)
('{"extensions":{"settings":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"location":1,"from_webstore":true,"state":1},"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb":{"location":1,"from_webstore":false,"state":1,"install_time":"' + $it + '"}}}}') | Set-Content -LiteralPath (Join-Path $prof 'Secure Preferences') -Encoding UTF8
'{"homepage":"https://super-recherche.example/","homepage_is_newtabpage":false,"session":{"restore_on_startup":4,"startup_urls":["https://super-recherche.example/"]},"profile":{"content_settings":{"exceptions":{"notifications":{"https://alertes-virus.example:443,*":{"setting":1},"https://www.journal.example:443,*":{"setting":1},"https://bloque.example:443,*":{"setting":2}}}}}}' | Set-Content -LiteralPath (Join-Path $prof 'Preferences') -Encoding UTF8
$env:STONY_FAKE_BROWSER_DIR = $bdir
$env:STONY_FAKE_BROWSER_POLICIES = '{"HomepageLocation":"https://super-recherche.example/","ExtensionInstallForcelist":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb;https://evil.example/crx"}'
# Windows Update simulé
$env:STONY_FAKE_WU = (@{ events = @(@{ id = 20; at = (Get-Date).AddDays(-2).ToString('o'); code = '0x80070643'; title = 'Mise à jour de sécurité KB5034441' }, @{ id = 20; at = (Get-Date).AddDays(-1).ToString('o'); code = '0x80070643'; title = 'Mise à jour de sécurité KB5034441' }, @{ id = 31; at = (Get-Date).AddDays(-5).ToString('o'); code = '0x8024402C'; title = '' }, @{ id = 19; at = (Get-Date).AddDays(-10).ToString('o'); code = ''; title = 'Defender' }); checks = @{ freeGb = 7.5; wuauserv = 'Disabled'; bits = 'Manual'; reboot = $true } } | ConvertTo-Json -Depth 5 -Compress)
$env:STONY_FAKE_PC = '{"maker":"LENOVO"}'
$env:STONY_FAKE_PNPHW = '[{"name":"Contrôleur Ethernet","code":28,"cls":"Net","hwid":"PCI\\VEN_10EC&DEV_8168&SUBSYS_00000000","maker":""},{"name":"Périphérique inconnu","code":28,"cls":"","hwid":"USB\\VID_8087&PID_0A2B","maker":""}]'
$env:STONY_FAKE_BT = '{"service":"Running","devices":[{"name":"Intel(R) Wireless Bluetooth(R)","status":"OK","id":"USB\\VID_8087&PID_0A2B\\5&1"},{"name":"Casque JBL Tune","status":"OK","id":"BTHENUM\\{0000110b}_JBL"},{"name":"Souris MX","status":"Error","id":"BTHLE\\Dev_1234"}]}'
$env:STONY_FAKE_DISPLAYS = '{"monitors":[{"name":"Écran intégré","width":1920,"height":1080,"primary":true},{"name":"LG HDR 4K","width":3840,"height":2160,"primary":false}],"gpus":[{"name":"Intel UHD Graphics 620","hz":60,"status":"OK"}]}'
$env:STONY_FAKE_SCANNERS = '[{"id":"{6BDD1FC6}\\0001","name":"HP DeskJet 2700 (scanner)"}]'
$env:STONY_FAKE_RESCUE = (@{ model = 'ThinkPad E14'; windows = 'Windows 11 Famille (22631)'; events = @(@{ id = 41; at = (Get-Date).AddDays(-4).ToString('o'); src = 'Microsoft-Windows-Kernel-Power' }, @{ id = 6008; at = (Get-Date).AddDays(-4).ToString('o'); src = 'EventLog' }); srt = 'Root cause found: Boot critical file is corrupt.'; restorePoint = @{ at = (Get-Date).AddDays(-12).ToString('o'); text = 'Windows Update' } } | ConvertTo-Json -Depth 4 -Compress)
$env:STONY_FAKE_OFFICE = '{"installed":true,"version":"16.0.17928.20156","product":"O365HomePremRetail","platform":"x64","c2r":true,"apps":["word","excel","outlook"],"running":["excel"]}'
$od = Join-Path $fx 'Unsaved'; New-Item -ItemType Directory -Path $od -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $od 'Lettre au notaire((Récupération automatique-123)).asd'), 'x'); $env:STONY_FAKE_OFFICE_UNSAVED = $od
$env:STONY_FAKE_WEB = '[{"title":"Résoudre les erreurs de Windows Update","url":"https://learn.microsoft.com/fr-fr/troubleshoot/windows-client/installing-updates-features-roles/windows-update-issues-troubleshooting","text":"Étapes pour résoudre les erreurs courantes de Windows Update.","source":"Microsoft Learn"}]'
# Corbeille simulée (format $I version 2 de Windows 10/11)
$rb = Join-Path $fx 'RecycleBin'; New-Item -ItemType Directory -Path $rb -Force | Out-Null
$orig = Join-Path $udir 'Contrat location 2026.txt'; $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter($ms)
$bw.Write([int64]2); $bw.Write([int64]42); $bw.Write([int64]([datetime]::Now.AddDays(-1).ToFileTimeUtc())); $bw.Write([int32]($orig.Length + 1)); $bw.Write([Text.Encoding]::Unicode.GetBytes($orig + [char]0)); $bw.Flush()
[IO.File]::WriteAllBytes((Join-Path $rb '$IABC123.txt'), $ms.ToArray()); [IO.File]::WriteAllText((Join-Path $rb '$RABC123.txt'), 'Bail signé avec M. Dupont, loyer 750 euros.')
$env:STONY_FAKE_RECYCLE_ROOT = $rb; $env:STONY_RESTORE_DIR = Join-Path $tmp 'Restaures'
# Documents pour la recherche dans le contenu
[IO.File]::WriteAllText((Join-Path $udir 'notes.txt'), 'Rendez-vous avec le plombier Martinez jeudi, devis 380 euros.', [Text.Encoding]::UTF8)
Add-Type -AssemblyName System.IO.Compression; Add-Type -AssemblyName System.IO.Compression.FileSystem
$dx = Join-Path $udir 'Courrier banque.docx'; $zs = [IO.File]::Create($dx); $za = New-Object IO.Compression.ZipArchive($zs, [IO.Compression.ZipArchiveMode]::Create)
$en = $za.CreateEntry('word/document.xml'); $sw = New-Object IO.StreamWriter($en.Open(), [Text.UTF8Encoding]::new($false)); $sw.Write('<?xml version="1.0"?><w:document xmlns:w="x"><w:body><w:p><w:r><w:t>Madame, je conteste le prélèvement</w:t></w:r><w:r><w:t xml:space="preserve"> numéro FR76-ZEBRE-4521 du Crédit Exemple.</w:t></w:r></w:p></w:body></w:document>'); $sw.Dispose(); $za.Dispose(); $zs.Dispose()
$raw = [Text.Encoding]::ASCII.GetBytes('BT /F1 12 Tf 72 700 Td (Facture EDF numero 99 887) Tj ET BT [(Montant ) -250 (total 123,45 euros)] TJ ET')
$cms = New-Object IO.MemoryStream; $cms.WriteByte(0x78); $cms.WriteByte(0x9C); $dfl = New-Object IO.Compression.DeflateStream($cms, [IO.Compression.CompressionMode]::Compress, $true); $dfl.Write($raw, 0, $raw.Length); $dfl.Dispose(); $comp = $cms.ToArray()
$lat = [Text.Encoding]::GetEncoding(28591); $head = $lat.GetBytes("%PDF-1.4`n1 0 obj << /Length $($comp.Length) /Filter /FlateDecode >>`nstream`n"); $tail = $lat.GetBytes("`nendstream`nendobj`n2 0 obj << /Length 40 >>`nstream`nBT (Reference client ABC-77) Tj ET`nendstream`nendobj`n%%EOF")
[IO.File]::WriteAllBytes((Join-Path $udir 'facture-edf.pdf'), [byte[]]($head + $comp + $tail))
$env:STONY_TEST_ONBOARD = '1'; $env:STONY_REPORTS_DIR = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $env:STONY_REPORTS_DIR -Force | Out-Null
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


$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
function ChatNd($msgs, [bool]$fast, $extra) {
    $b = @{ messages = @($msgs); model = 'llama3.2:1b'; fast = $fast; lang = 'fr'; level = 'normal' }; if ($extra) { foreach ($k in $extra.Keys) { $b[$k] = $extra[$k] } }
    $r = Invoke-WebRequest -UseBasicParsing -Uri "$U/api/chat" -Method Post -Headers @{ 'X-Stony-Token' = $script:T } -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes(($b | ConvertTo-Json -Depth 6 -Compress))) -TimeoutSec 120
    $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content }
    $ctx = $null; $ans = ''
    foreach ($l in ($txt -split "`n")) { if (-not $l.Trim()) { continue }; $o = $l | ConvertFrom-Json; if ($o.context) { $ctx = $o.context } elseif ($o.message) { $ans += [string]$o.message.content } }
    [pscustomobject]@{ ctx = $ctx; answer = $ans }
}
function U1($t) { @{ role = 'user'; content = $t } }

function Plan($fix, $fargs) { Api 'POST' '/api/fix/plan' @{ fix = $fix; args = $fargs } }
function Run($nonce) { Api 'POST' '/api/fix/run' @{ nonce = $nonce } }

# A. Programmes figés
$ap = (Api 'GET' '/api/fix/apps' $null).json
$vic = @($ap.items | Where-Object { $_.id -eq $victim.Id })[0]
T 'Programmes : celui qui ne répond plus est signalé en premier' 'hung=1, en tête' { @{ ok = ($ap.hung -eq 1 -and $ap.items[0].id -eq $victim.Id -and -not $vic.responding); actual = "hung=$($ap.hung) premier=$($ap.items[0].name)" } }
T 'Programmes : Windows (explorer) et STONY AI protégés' 'protected' { $ex = @($ap.items | Where-Object { $_.name -eq 'explorer' })[0]; $st = @($ap.items | Where-Object { $_.title -eq 'STONY AI' })[0]; @{ ok = ($ex.protected -and $st.protected -and $st.why -match 'STONY'); actual = "$($ex.why) / $($st.why)" } }
T 'Fermer un élément de Windows : refusé dès l''aperçu' 'HTTP 400' { $x = Plan 'app_close' @{ pid = 4; mode = 'force' }; @{ ok = ($x.code -eq 400 -and $x.json.error -match 'Refus'); actual = "HTTP $($x.code) $($x.json.error)" } }
$pf = Plan 'app_close' @{ pid = $victim.Id; mode = 'force' }
T 'Forcer la fermeture : aperçu clair avec avertissement de perte' 'risque élevé + perdu' { @{ ok = ($pf.json.ok -and $pf.json.risk -eq 'high' -and $pf.json.preview -match 'perdu' -and $pf.json.nonce); actual = $pf.json.preview } }
T 'Sans accord, rien n''est fermé' 'toujours ouvert' { $alive = $null -ne (Get-Process -Id $victim.Id -ErrorAction SilentlyContinue); @{ ok = $alive; actual = "ouvert=$alive" } }
$rf = Run $pf.json.nonce
T 'Après accord : programme arrêté et vérifié' 'verified + processus disparu' { Start-Sleep -Milliseconds 300; $gone = $null -eq (Get-Process -Id $victim.Id -ErrorAction SilentlyContinue); @{ ok = ($rf.json.ok -and $rf.json.verified -and $gone); actual = "$($rf.json.message) gone=$gone" } }
T 'Autorisation à usage unique' 'HTTP 400 au 2e essai' { $x = Run $pf.json.nonce; @{ ok = ($x.code -eq 400); actual = "HTTP $($x.code)" } }
T 'Fermeture notée au journal' 'audit' { $au = [string](Api 'GET' '/api/audit' $null).text; @{ ok = ($au -match 'forcer la fermeture'); actual = 'audit' } }
Api 'POST' '/api/panic' @{ on = $true } | Out-Null
T 'Arrêt d''urgence : la fermeture est refusée' 'refus' { $ok0 = $true; $x = Plan 'app_close' @{ pid = $victim.Id; mode = 'close' }; if ($x.json.nonce) { $y = Run $x.json.nonce; $ok0 = ($y.code -eq 400 -and $y.json.error -match 'urgence') } else { $ok0 = ($x.code -eq 400) }; @{ ok = $ok0; actual = "$($x.code) $($x.json.error) $($y.json.error)" } }
Api 'POST' '/api/panic' @{ on = $false } | Out-Null

# B. Navigateurs
$br = (Api 'GET' '/api/fix/browsers' $null).json; $ch = @($br.browsers)[0]; $exts = @($ch.profiles[0].extensions)
$badE = @($exts | Where-Object { $_.id -like 'b*' })[0]; $goodE = @($exts | Where-Object { $_.id -like 'a*' })[0]
T 'Navigateur : extension douteuse détectée (nom traduit, raisons)' 'crit + proxy + page d''accueil' { @{ ok = ($badE.level -eq 'crit' -and $badE.name -eq 'Super Recherche Express' -and ($badE.why -join ' ') -match 'proxy' -and ($badE.why -join ' ') -match 'page d''accueil' -and ($badE.why -join ' ') -match '14 jours'); actual = "$($badE.name) $($badE.level) : $($badE.why -join ' | ')" } }
T 'Navigateur : extension de la boutique officielle jugée normale' 'ok' { @{ ok = ($goodE.level -eq 'ok' -and $goodE.store); actual = "$($goodE.name) $($goodE.level)" } }
T 'Navigateur : sites autorisés à notifier listés (pas les bloqués)' '2 sites' { $ns = @($ch.profiles[0].notifications); @{ ok = ($ns.Count -eq 2 -and $ns -contains 'https://alertes-virus.example' -and $ns -notcontains 'https://bloque.example'); actual = ($ns -join ', ') } }
T 'Navigateur : page d''accueil et démarrage détournés visibles' 'super-recherche' { @{ ok = ($ch.profiles[0].home -match 'super-recherche' -and @($ch.profiles[0].startup).Count -eq 1); actual = "$($ch.profiles[0].home) / $($ch.profiles[0].startup -join ',')" } }
T 'Navigateur : réglages imposés signalés (PC personnel → critique)' 'suspectPolicies=2, crit' { @{ ok = ($ch.suspectPolicies -eq 2 -and $br.level -eq 'crit'); actual = "$($ch.suspectPolicies) $($br.level) : $($br.text)" } }
$pn = Plan 'br_notif_block' @{ browser = 'chrome'; profile = 'Default'; sites = @('https://alertes-virus.example', 'https://inconnu.example') }
T 'Bloquer des notifications : seuls les sites réellement autorisés sont retenus' '1 site' { @{ ok = ($pn.json.ok -and $pn.json.title -match '1 site'); actual = $pn.json.title } }
$rn = Run $pn.json.nonce
T 'Bloquer des notifications : réglage écrit, copie gardée, vérifié' 'setting=2 + .bak' { $pj = Get-Content -LiteralPath (Join-Path $prof 'Preferences') -Raw | ConvertFrom-Json; $set = $pj.profile.content_settings.exceptions.notifications.'https://alertes-virus.example:443,*'.setting; $other = $pj.profile.content_settings.exceptions.notifications.'https://www.journal.example:443,*'.setting; $bak = @(Get-ChildItem -LiteralPath $prof -Filter 'Preferences.stony-*.bak').Count; @{ ok = ($rn.json.verified -and [int]$set -eq 2 -and [int]$other -eq 1 -and $bak -eq 1 -and $pj.homepage -match 'super'); actual = "setting=$set autre=$other bak=$bak $($rn.json.message)" } }
$pp = Plan 'br_policy_remove' @{ browser = 'chrome' }
T 'Réglages imposés : aperçu détaillé' 'HomepageLocation + ExtensionInstallForcelist' { @{ ok = ($pp.json.ok -and $pp.json.preview -match 'HomepageLocation' -and $pp.json.preview -match 'ExtensionInstallForcelist'); actual = $pp.json.title } }
$rp = Run $pp.json.nonce
T 'Réglages imposés retirés, copie JSON gardée' 'verified + fichier' { $bk = @(Get-ChildItem -LiteralPath (Join-Path $tmp 'STONY AI') -Filter 'browser-policies-chrome-*.json').Count; @{ ok = ($rp.json.verified -and $bk -eq 1); actual = "$($rp.json.message) copies=$bk" } }
T 'Ouvrir la page des extensions : adresse de la liste fixe' 'chrome://extensions' { $x = (Api 'POST' '/api/fix/browsers/open' @{ browser = 'chrome'; page = 'extensions' }).json; $y = Api 'POST' '/api/fix/browsers/open' @{ browser = 'chrome'; page = 'javascript:alert(1)' }; @{ ok = ($x.url -eq 'chrome://extensions' -and $y.code -eq 400); actual = "$($x.url) / $($y.code)" } }

# C. Windows Update
$wu = (Api 'GET' '/api/fix/wu' $null).json
T 'Windows Update : échecs regroupés par code, le plus récent d''abord' '0x80070643 ×2' { $f = @($wu.failures); @{ ok = ($f.Count -eq 2 -and $f[0].code -eq '0x80070643' -and $f[0].count -eq 2 -and $f[0].text -match 'KB5034441'); actual = (@($f | ForEach-Object { "$($_.code)x$($_.count)" }) -join ', ') } }
T 'Windows Update : vérifications (place, service désactivé, redémarrage)' '3 alertes' { $c = @($wu.checks | Where-Object { $_.level -ne 'ok' }); @{ ok = ($c.Count -ge 3 -and ($c.text -join ' ') -match 'DÉSACTIVÉ' -and ($c.text -join ' ') -match 'redémarrage'); actual = (@($c | ForEach-Object { $_.id }) -join ', ') } }
T 'Windows Update : réparations conseillées tirées de la liste fixe' 'system_files, network_reset, wu_reset, cleanup_updates' { $ids = @($wu.repairs | ForEach-Object { $_.id }); @{ ok = ($ids -contains 'system_files' -and $ids -contains 'wu_reset' -and $ids -contains 'cleanup_updates' -and $ids -contains 'network_reset'); actual = ($ids -join ', ') } }
T 'Windows Update : dernière installation réussie indiquée' 'texte' { @{ ok = ($wu.text -match 'réussie'); actual = $wu.text } }

# D. Pilotes, Bluetooth, écrans, scanner
$dv = (Api 'GET' '/api/fix/drivers' $null).json
T 'Pilotes : fabricant de la puce trouvé par l''identifiant matériel' 'Realtek + Intel' { $v = @($dv.items | ForEach-Object { $_.vendor }); @{ ok = ($v -contains 'Realtek' -and $v -contains 'Intel' -and @($dv.items | Where-Object { $_.missing }).Count -eq 2); actual = ($v -join ', ') } }
T 'Pilotes : site du fabricant du PC et assistant officiel proposés' 'Lenovo + Intel DSA' { $tid = @($dv.tools | ForEach-Object { $_.id }); @{ ok = ($dv.makerUrl -match 'lenovo' -and $tid -contains 'Lenovo.SystemUpdate' -and $tid -contains 'Intel.IntelDriverAndSupportAssistant'); actual = "$($dv.makerUrl) ; $($tid -join ', ')" } }
T 'Assistant de pilotes : seuls les outils prévus' 'refus d''un autre id' { $x = Plan 'vendor_tool' @{ id = 'Evil.DriverBooster' }; $y = Plan 'vendor_tool' @{ id = 'Lenovo.SystemUpdate' }; @{ ok = ($x.code -eq 400 -and $y.json.ok); actual = "$($x.code) / $($y.json.title)" } }
$bt = (Api 'GET' '/api/fix/bluetooth' $null).json
T 'Bluetooth : carte, appareils jumelés et appareil en erreur' 'JBL + souris en erreur' { @{ ok = (@($bt.adapters).Count -eq 1 -and @($bt.paired | ForEach-Object { $_.name }) -contains 'Casque JBL Tune' -and @($bt.errors) -contains 'Souris MX' -and $bt.level -eq 'warn'); actual = "$($bt.text) ; jumelés : $(@($bt.paired | ForEach-Object { $_.name }) -join ', ')" } }
$ds = (Api 'GET' '/api/fix/displays' $null).json
T 'Écrans : liste et carte graphique' '2 écrans' { @{ ok = (@($ds.monitors).Count -eq 2 -and @($ds.gpus).Count -eq 1); actual = $ds.text } }
T 'Écrans : seuls les 4 modes de Windows' 'extend ok, autre refusé' { $x = (Api 'POST' '/api/fix/displays/mode' @{ mode = 'extend' }).json; $y = Api 'POST' '/api/fix/displays/mode' @{ mode = '/shutdown' }; @{ ok = ($x.ok -and $y.code -eq 400); actual = "$($x.message) / $($y.code)" } }
$sl = (Api 'GET' '/api/fix/scanners' $null).json; $sc = (Api 'POST' '/api/fix/scan' @{ id = $sl.items[0].id; color = 'gray'; dpi = 300 }).json
T 'Scanner : liste et numérisation dans Numérisations' 'fichier créé' { @{ ok = (@($sl.items).Count -eq 1 -and $sc.ok -and (Test-Path -LiteralPath $sc.file) -and $sc.file -match 'Numerisations'); actual = "$($sl.items[0].name) → $($sc.name)" } }
T 'Scanner : le fichier numérisé peut être affiché' 'reveal autorisé' { $x = (Api 'POST' '/api/files/reveal' @{ path = $sc.file }).json; @{ ok = ($x.error -notmatch 'inconnu'); actual = [string]$x.error } }

# E. Fichiers : contenu et fichier perdu
$ci = (Api 'POST' '/api/content/index' @{ seconds = 15 }).json
T 'Lecture des documents : texte, Word et PDF compressé' 'complete, 3 docs' { @{ ok = ($ci.ok -and $ci.complete -and $ci.total -ge 3 -and $ci.emptyText -eq 0); actual = "total=$($ci.total) faits=$($ci.done) vides=$($ci.emptyText)" } }
foreach ($q in @(@('plombier martinez', 'notes.txt'), @('FR76-ZEBRE-4521', 'Courrier banque.docx'), @('prelevement credit', 'Courrier banque.docx'), @('facture EDF 99 887', 'facture-edf.pdf'), @('123,45', 'facture-edf.pdf'), @('reference ABC-77', 'facture-edf.pdf'))) {
    $cs = (Api 'GET' ('/api/content/search?q=' + [uri]::EscapeDataString($q[0])) $null).json
    T "Recherche dans le contenu : « $($q[0]) »" $q[1] { @{ ok = ($cs.ok -and @($cs.items)[0].name -eq $q[1]); actual = "$(@($cs.items | ForEach-Object { $_.name }) -join ', ') — $(@($cs.items)[0].snippet)" } }
}
T 'Recherche dans le contenu : mots absents → aucun résultat' '0' { $cs = (Api 'GET' '/api/content/search?q=zzzz%20introuvable' $null).json; @{ ok = ($cs.ok -and $cs.total -eq 0); actual = "total=$($cs.total)" } }
T 'Texte lu effaçable' 'index supprimé' { Api 'POST' '/api/content/clear' $null | Out-Null; $x = Api 'GET' '/api/content/search?q=plombier' $null; @{ ok = ($x.code -eq 400 -and $x.json.needIndex); actual = "HTTP $($x.code)" } }
$ls = (Api 'GET' ('/api/lost?q=' + [uri]::EscapeDataString('contrat')) $null).json
T 'Fichier perdu : trouvé dans la corbeille avec son emplacement d''origine' 'Contrat location 2026.txt' { $r0 = @($ls.recycle)[0]; @{ ok = ($r0.name -eq 'Contrat location 2026.txt' -and $r0.original -eq $orig); actual = "$($r0.name) ← $($r0.original)" } }
$pr = Plan 'rb_restore' @{ id = @($ls.recycle)[0].id }; $rr = Run $pr.json.nonce
T 'Corbeille : restauré à sa place d''origine, vérifié' 'fichier revenu' { @{ ok = ($rr.json.verified -and (Test-Path -LiteralPath $orig) -and (Get-Content -LiteralPath $orig -Raw) -match 'Dupont' -and -not (Test-Path -LiteralPath (Join-Path $rb '$RABC123.txt'))); actual = $rr.json.message } }
T 'Corbeille : élément inconnu refusé' 'HTTP 400' { $x = Plan 'rb_restore' @{ id = '..\..\Windows\win.ini' }; @{ ok = ($x.code -eq 400); actual = "HTTP $($x.code)" } }

# F. Secours et Office
$rs = (Api 'GET' '/api/fix/rescue' $null).json
T 'Secours : touches du fabricant (Lenovo) et arrêts brutaux' 'F12 + 2 arrêts' { @{ ok = ($rs.bootMenu -match 'F12' -and $rs.recovery -match 'Novo' -and $rs.unexpected -eq 2 -and $rs.srt -match 'Root cause'); actual = "$($rs.bootMenu) / $($rs.recovery) / $($rs.text)" } }
T 'Secours : liste de préparation (clé USB, BitLocker, point de restauration)' '5 points' { @{ ok = (@($rs.checklist).Count -eq 5 -and ($rs.checklist.text -join ' ') -match 'BitLocker' -and ($rs.checklist.text -join ' ') -match '/'); actual = (@($rs.checklist | ForEach-Object { $_.id }) -join ', ') } }
$sh = (Api 'POST' '/api/fix/rescue/sheet' $null).json
T 'Fiche de secours imprimable créée, sans mot de passe' 'HTML avec touches' { $h = Get-Content -LiteralPath $sh.file -Raw; @{ ok = ($sh.ok -and $h -match 'F12' -and $h -match 'Options avancées' -and $h -match 'recoverykey' -and $h -notmatch [regex]::Escape([string]$env:USERNAME + '\') ); actual = $sh.name } }
$of = (Api 'GET' '/api/fix/office' $null).json
T 'Office : version, applications et fichier non enregistré retrouvé' 'asd trouvé' { @{ ok = ($of.installed -and @($of.apps).Count -eq 3 -and @($of.recovered | Where-Object { $_.name -match 'notaire' }).Count -eq 1); actual = "$($of.text) ; $(@($of.recovered | ForEach-Object { $_.name }) -join ', ')" } }
T 'Office : Excel ouvert → démarrage sans échec refusé tant qu''il est ouvert' 'refus' { $x = Plan 'office' @{ op = 'safe'; app = 'excel' }; $y = Plan 'office' @{ op = 'safe'; app = 'word' }; @{ ok = ($x.code -eq 400 -and $x.json.error -match 'Fermez' -and $y.json.ok); actual = "$($x.json.error) / $($y.json.title)" } }
T 'Office : opération hors liste refusée' 'HTTP 400' { $x = Plan 'office' @{ op = 'uninstall'; app = 'word' }; @{ ok = ($x.code -eq 400); actual = "HTTP $($x.code)" } }
T 'Réparations ajoutées à la liste fixe (Office, secours, navigateurs)' '3 réparations' { $rc = (Api 'GET' '/api/repairs' $null).json; $ids = @($rc.catalog | ForEach-Object { $_.id }); @{ ok = ($ids -contains 'office_repair' -and $ids -contains 'rescue_check' -and $ids -contains 'browser_policies_machine'); actual = "$($ids.Count) réparations" } }
T 'Liste fixe des réparations toujours acceptée par StonyRepair (texte seulement)' 'aucun contenu exécutable' { $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$null, [ref]$null); $as = $ast.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$RepairCat' }, $true); $bad = @($as.Right.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -or $n -is [Management.Automation.Language.SubExpressionAst] -or $n -is [Management.Automation.Language.ScriptBlockExpressionAst] -or ($n -is [Management.Automation.Language.VariableExpressionAst] -and $n.VariablePath.UserPath -notin @('true', 'false', 'null')) }, $true)); @{ ok = ($bad.Count -eq 0); actual = "$($bad.Count) élément(s) refusé(s)" } }

# G. Agent PC
T 'Agent PC : comparaison tolérante et attente avant échec' 'UiNorm + attente' { @{ ok = ($srvTxt.Contains('function UiNorm') -and $srvTxt.Contains('[int]$waitMs = 2500') -and $srvTxt.Contains('Noms proches')); actual = 'contrôle' } }

# H. Recherche Internet
T 'Internet : refusé tant que l''option est désactivée (par défaut)' 'HTTP 403' { $x = Api 'POST' '/api/web/search' @{ q = 'erreur 0x80070643'; lang = 'fr' }; @{ ok = ($x.code -eq 403); actual = "HTTP $($x.code)" } }
$c0 = ChatNd @(U1 'quelle est la dernière version de Windows 11 sortie') $false $null
T 'Internet désactivé : le chat ne cherche pas en ligne' 'aucune source' { @{ ok = (@($c0.ctx.web).Count -eq 0); actual = "web=$(@($c0.ctx.web).Count)" } }
Api 'POST' '/api/assistant/prefs' @{ web = $true } | Out-Null
$c1 = ChatNd @(U1 'quelle est la dernière version de Windows 11 sortie') $false $null
T 'Internet activé : question d''actualité → sources jointes et affichées' 'Microsoft Learn' { @{ ok = (@($c1.ctx.web).Count -eq 1 -and $c1.ctx.web[0].source -eq 'Microsoft Learn' -and $c1.ctx.web[0].url -match '^https://learn\.microsoft\.com/'); actual = "$(@($c1.ctx.web).Count) : $($c1.ctx.web[0].title)" } }
$c2 = ChatNd @(U1 'mon imprimante est hors ligne') $false $null
T 'Internet activé : question ordinaire → pas de recherche (sauf demande)' 'aucune' { @{ ok = (@($c2.ctx.web).Count -eq 0); actual = "web=$(@($c2.ctx.web).Count)" } }
$c3 = ChatNd @(U1 'mon imprimante est hors ligne') $false @{ web = $true }
T 'Bouton « Chercher aussi sur Internet » → recherche faite' '1 source' { @{ ok = (@($c3.ctx.web).Count -eq 1); actual = "web=$(@($c3.ctx.web).Count)" } }
T 'Internet : jamais de chemin de fichier ni d''adresse mail envoyés' 'nettoyé' { @{ ok = ($srvTxt.Contains("-replace '[A-Za-z]:\\[^\s]+', ''") -and $srvTxt.Contains("-replace '\S+@\S+', ''")); actual = 'contrôle' } }
T 'Internet : recherche notée au journal sans le texte de la question' 'audit' { $au = [string](Api 'GET' '/api/audit' $null).text; @{ ok = ($au -match 'Recherche sur Internet' -and $au -notmatch 'derni.re version de Windows 11 sortie'); actual = 'audit' } }
Api 'POST' '/api/assistant/prefs' @{ web = $false } | Out-Null

# Assistant : nouveaux outils, lectures, fiches
$tl = (Api 'GET' '/api/assist/tools' $null).json; $tids = @($tl.items | ForEach-Object { $_.id })
T 'Assistant : outils de dépannage ajoutés à la liste fermée' '11 cartes + 3 réparations' { $need = @('card:fixapps', 'card:fixbr', 'card:fixwu', 'card:fixdrv', 'card:fixbt', 'card:fixdisp', 'card:fixscan', 'card:fixoffice', 'card:fixrescue', 'card:contentsearch', 'card:lostfile', 'repair:office_repair', 'repair:rescue_check', 'repair:browser_policies_machine'); $miss = @($need | Where-Object { $_ -notin $tids }); @{ ok = (-not $miss.Count); actual = "$($tids.Count) outils ; manquants : $($miss -join ', ')" } }
$rl = (Api 'GET' '/api/readings' $null).json
T 'Lectures : 6 nouvelles, toujours en lecture seule' '20' { @{ ok = (@($rl.items).Count -eq 20); actual = "$(@($rl.items).Count)" } }
T 'Lecture « Échecs de Windows Update » résumée' 'code' { $x = (Api 'POST' '/api/readings/run' @{ id = 'wu_errors' }).json; @{ ok = ($x.text -match '0x80070643'); actual = $x.text } }
foreach ($q in @(@('mon programme ne répond plus', 'app-frozen'), @('des fausses alertes virus apparaissent en bas de l''écran', 'sec-notif-spam'), @('erreur 0x80070643 windows update', 'wu-error-code'), @('récupérer un fichier supprimé par erreur', 'file-recycle-restore'), @('le pc demande une clé bitlocker', 'boot-bitlocker-key'), @('numériser un document', 'print-scan-pdf'))) {
    $k = (Api 'POST' '/api/kb/search' @{ q = $q[0] }).json
    T "Fiche trouvée : « $($q[0]) »" $q[1] { @{ ok = (@($k.items)[0].id -eq $q[1]); actual = (@($k.items | Select-Object -First 3 | ForEach-Object { $_.id }) -join ', ') } }
}

# Langues
$qs = (Api 'POST' '/api/quick' @{ q = 'hola'; lang = 'es' }).json
T 'Salutation en espagnol → réponse en espagnol' '¡Hola!' { @{ ok = ($qs.kind -eq 'talk' -and [string]$qs.answer -match '^¡Hola'); actual = [string]$qs.answer } }
$qa = (Api 'POST' '/api/quick' @{ q = 'مرحبا'; lang = 'ar' }).json
T 'Salutation en arabe → réponse en arabe' 'مرحبًا' { @{ ok = ($qa.kind -eq 'talk' -and [string]$qa.answer -match 'مرحب'); actual = [string]$qa.answer } }
$qw = (Api 'POST' '/api/quick' @{ q = 'habari'; lang = 'sw' }).json
T 'Salutation en swahili → réponse en swahili' 'Habari' { @{ ok = ($qw.kind -eq 'talk' -and [string]$qw.answer -match 'Habari|Jambo'); actual = [string]$qw.answer } }
T 'Chat : consigne de langue pour l''espagnol, l''arabe et le swahili' '3 consignes' { @{ ok = ($srvTxt.Contains('responde en español') -and $srvTxt.Contains('أجب بالعربية') -and $srvTxt.Contains('jibu kwa Kiswahili')); actual = 'contrôle' } }
T 'Interface : 5 langues proposées, arabe de droite à gauche' 'es, ar, sw + rtl' { @{ ok = ($html.Contains('<option value="es">') -and $html.Contains('<option value="ar">') -and $html.Contains('<option value="sw">') -and $html.Contains("dir=LANG==='ar'?'rtl':'ltr'")); actual = 'contrôle' } }
T 'Interface : dictionnaires espagnol, arabe et swahili complets' 'même nombre de clés que l''anglais' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW)_N=(\d+)'); $en = [regex]::Match($html, 'const I18N_EN_N=(\d+)').Groups[1].Value; @{ ok = ($m.Count -eq 3 -and @($m | Where-Object { $_.Groups[2].Value -ne $en }).Count -eq 0); actual = "en=$en ; " + (@($m | ForEach-Object { $_.Groups[1].Value + '=' + $_.Groups[2].Value }) -join ', ') } }

# Interface et version
T 'Interface : page Réparer un problème (ex-Dépannage) et ses 9 cartes' '9 cartes' { $ids = @('fixapps-card', 'fixwu-card', 'fixbr-card', 'fixdrv-card', 'fixbt-card', 'fixdisp-card', 'fixscan-card', 'fixoffice-card', 'fixrescue-card'); @{ ok = ($html.Contains('id="p-fix"') -and @($ids | Where-Object { -not $html.Contains("id=""$_""") }).Count -eq 0 -and $html.Contains("['fix','Réparer un problème']")); actual = 'contrôle' } }
T 'Interface : cartes « fichier perdu » et « mot dans mes documents »' '2 cartes' { @{ ok = ($html.Contains('id="lostfile-card"') -and $html.Contains('id="ci-card"')); actual = 'contrôle' } }
T 'Confidentialité : fermeture avec accord et lecture des documents expliquées' 'texte' { $pv = [IO.File]::ReadAllText((Join-Path $root 'docs\privacy.html')); @{ ok = ($pv -match 'choisissez et confirmez' -and $pv -match 'Lire mes documents' -and $pv -match 'Microsoft Learn'); actual = 'contrôle' } }
T 'Code : aucune fonction du service définie deux fois' 'aucun doublon' { $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' } | ForEach-Object { $_.Name }); @{ ok = ($dup.Count -eq 0); actual = "doublons : $($dup -join ', ')" } }
T 'Navigateurs : le bilan réseau garde Chrome, Edge et Firefox' 'NetAudit intact' { @{ ok = ($srvTxt.Contains('function NetAudit { $b = BrowserAudit;') -and $srvTxt.Contains('function BrFixAudit')); actual = 'contrôle' } }
T 'Version 1.4.0 annoncée par le service' 'version>=1.4.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.4.0'); actual = "version=$($r.version)" } }

try { Stop-Process -Id $victim.Id -Force -ErrorAction SilentlyContinue } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-140.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
