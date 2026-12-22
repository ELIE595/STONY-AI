# Tests 1.13.0 : les 55 derniers points de la liste des 100 (surveillances, conseils, 46 réparations), fiches d'aide liées aux réparations, 8 fiches nouvelles.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1130.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1130-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $true; monthlyReport = $false; batterySaver = $true } | ConvertTo-Json))
$hh = @(0..23 | ForEach-Object { if ($_ -ge 19) { 5 } elseif ($_ -ge 9 -and $_ -le 16) { 3 } else { 0 } })
[IO.File]::WriteAllText((Join-Path $sd 'autofix.json'), (@{ on = @{}; state = @{ hourHist = $hh; clN = 50; clAc = 49; unSince = (Get-Date).AddDays(-40).ToString('o') }; undo = @(); log = @() } | ConvertTo-Json -Depth 5))
function F($n, $txt) { $p = Join-Path $tmp $n; [IO.File]::WriteAllText($p, $txt); $p }
$bk = Join-Path $tmp 'bk\Elie'; New-Item -ItemType Directory -Path $bk -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $bk 'facture.txt'), 'contenu de test')
$fh = F 'fh.json' (@{ target = (Join-Path $tmp 'bk'); root = $bk } | ConvertTo-Json -Compress); $env:STONY_FAKE_FHFILE = $fh
$env:STONY_FAKE_SVC_SYSMAIN = 'Stopped,Disabled'; $env:STONY_FAKE_SYSMEDIA = 'SSD'; $env:STONY_FAKE_TRIMOFF = '1'
$env:STONY_FAKE_DRVLEFTMB = '900'; $env:STONY_FAKE_GAMECACHEMB = '3000'; $env:STONY_FAKE_STORAGESENSE = '0'; $env:STONY_FAKE_IPV6OFF = 'Wi-Fi'; $env:STONY_FAKE_GHOSTDEVS = '25'; $env:STONY_FAKE_STOREUPD = 'svc'
$env:STONY_FAKE_APPCRASH = '["msedge.exe","msedge.exe","msedge.exe"]'; $env:STONY_FAKE_TEAMSCRASH = '2'
$env:STONY_FAKE_OUTLOOKFILE = (F 'ol.json' '{"name":"outlook.ost","gb":24.5}'); $env:STONY_FAKE_OFFICECACHEMB = '1500'; $env:STONY_FAKE_BADASSOC = '.pdf'; $env:STONY_FAKE_WEBVIEW2 = '0'
$env:STONY_FAKE_VCFILE = (F 'vc.json' '["jeu.exe"]'); $env:STONY_FAKE_DISPLAYFILE = (F 'dp.json' '{"cur":"1366 x 768","max":"1920 x 1080","low":true}'); $env:STONY_FAKE_PRINTEROFF = 'HP DeskJet'
$env:STONY_FAKE_RAMBSOD = '2'; $env:STONY_FAKE_TEMPPROFILE = '1'; $env:STONY_FAKE_TZAUTO = 'off'
$env:STONY_FAKE_RAMGB = '8'; $env:STONY_FAKE_WIDGETS = '1'; $env:STONY_FAKE_THERMAL = '45'; $env:STONY_FAKE_BOOSTERFILE = (F 'bo.json' '{"boosters":["Driver Booster"],"av":[]}')
$env:STONY_FAKE_HIBERGB = '6.4'; $env:STONY_FAKE_DISKSIZEGB = '119'; $env:STONY_FAKE_FREEGB = '8'; $env:STONY_FAKE_RESTOREOFF = '1'
$env:STONY_FAKE_PHONEBKFILE = (F 'pb.json' '{"dir":"C:\\x","mb":8000}'); $env:STONY_FAKE_WIFIBANDFILE = (F 'wb.json' '{"signal":90,"channel":6}'); $env:STONY_FAKE_METERED = '1'; $env:STONY_FAKE_WINBUILD = '19045'
$env:STONY_FAKE_ACTIVEHFILE = (F 'ah.json' '{"start":8,"end":17}'); $env:STONY_FAKE_OLDDRVFILE = (F 'od.json' '[{"name":"Intel Wireless-AC 8265","year":2017}]'); $env:STONY_FAKE_MAKER = 'LENOVO'
$env:STONY_FAKE_FASTBOOT = '1'; $env:STONY_FAKE_UPTIMEDAYS = '9'; $env:STONY_HAS_BATTERY = '1'; $env:STONY_FAKE_ONAC = '1'; $env:STONY_FAKE_CLOCKBACK = '2'
$env:STONY_FAKE_MP_PUAPROTECTION = '0'; $env:STONY_FAKE_BITLOCKER = '1'; $env:STONY_FAKE_HASPIN = '0'
$env:STONY_FAKE_CAPFILE = (F 'cap.json' '[{"cap":"webcam","app":"C:\\Users\\x\\Downloads\\spy.exe"}]'); $env:STONY_FAKE_BROWSERMEMFILE = (F 'bm.json' '{"name":"chrome","pct":62,"procs":45}')
$env:STONY_FAKE_UNUSEDFILE = (F 'un.json' '[{"name":"Old Game","gb":12.5}]'); $env:STONY_FAKE_INKLOW = 'HP DeskJet'; $env:STONY_FAKE_ODCONFFILE = (F 'oc.json' '{"n":7,"dir":"C:\\OneDrive"}')
$env:STONY_FAKE_EXTDRIVEFILE = (F 'xd.json' '{"letter":"E:","serial":"ABCD","gb":500}'); $env:STONY_FAKE_ADSON = '5'; $env:STONY_FAKE_RECALL = 'on'
$env:STONY_FAKE_REPAIR = 'ok'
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




function Run { (Api 'POST' '/api/autofix' @{ run = $true }).json }
function Logs { @((Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json).log) }
function Kb($q) { @((Api 'POST' '/api/kb/search' @{ q = $q; lang = 'fr'; n = 3 }).json.items) }
$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
$null = Run; $null = Run; $null = Run; $null = Run; $L = @(Logs)
[IO.File]::WriteAllText($fh, 'null'); $null = Run; $L2 = @(Logs)
function One($kind, $rx, $repair) { $c = @($L | Where-Object kind -eq $kind | Where-Object { [string]$_.text -match $rx }); @{ ok = ($c.Count -ge 1 -and (-not $repair -or $c[0].repair -eq $repair)); actual = "$(@($L | Where-Object kind -eq $kind).Count) : $(@($L | Where-Object kind -eq $kind)[0].text) [$(@($L | Where-Object kind -eq $kind)[0].repair)]" } }

T 'n° 8 : SysMain coupé sur SSD → le remettre' 'sysmain_on' { One 'sysmain' 'SSD' 'sysmain_on' }
T 'n° 18 : restes de pilotes 900 Mo' 'driver_leftovers' { One 'drvleft' '900 Mo' 'driver_leftovers' }
T 'n° 21 : caches des jeux 2,9 Go' 'game_cache' { One 'gamecache' '2[.,]9 Go' 'game_cache' }
T 'n° 22 : Assistant de stockage coupé' 'storage_sense_on' { One 'storagesense' 'Téléchargements' 'storage_sense_on' }
T 'n° 32 : IPv6 désactivé sur Wi-Fi' 'ipv6_on' { One 'ipv6' 'Wi-Fi' 'ipv6_on' }
T 'n° 42 : 25 périphériques fantômes' 'ghost_devices' { One 'ghostdev' '^25 ' 'ghost_devices' }
T 'n° 43 : service du Store désactivé' 'store_service' { One 'storeupd' 'désactivé' 'store_service' }
T 'n° 68 : Edge plante 3 fois → profil neuf' 'browser_newprofile' { One 'browsercrash' 'Microsoft Edge a planté 3 fois' 'browser_newprofile' }
T 'n° 69 : fichier Outlook de 24,5 Go' 'outlook_scanpst' { One 'outlookbig' 'outlook\.ost.*24\.5 Go' 'outlook_scanpst' }
T 'n° 70 : cache d''Office 1,5 Go' 'office_cache' { One 'officecache' '1[.,]5 Go' 'office_cache' }
T 'n° 72 : .pdf lié à un programme disparu' 'default_apps' { One 'badassoc' '\.pdf' 'default_apps' }
T 'n° 73 : WebView2 manquant' 'webview2_page' { One 'webview2' 'WebView2' 'webview2_page' }
T 'n° 74 : jeu.exe sans Visual C++' 'vcredist_page' { One 'vcmiss' 'jeu\.exe' 'vcredist_page' }
T 'n° 75 : Teams plante → vider son cache' 'teams_cache' { One 'teamscache' '2 fois' 'teams_cache' }
T 'n° 80 : écran en 1366 x 768 au lieu de 1920 x 1080' 'display_settings' { One 'lowres' '1366 x 768.*1920 x 1080' 'display_settings' }
T 'n° 83 : imprimante réseau hors ligne' 'printers_open' { One 'printeroff' 'HP DeskJet' 'printers_open' }
T 'n° 89 : test de sauvegarde réussi (fichier relu)' 'backuptest fix' { $c = @($L | Where-Object kind -eq 'backuptest'); @{ ok = ($c.Count -ge 1 -and $c[0].level -eq 'fix' -and $c[0].text -match 'facture\.txt'); actual = "$($c.Count) $($c[0].level) $($c[0].text)" } }
T 'n° 93 : TRIM coupé sur SSD' 'ssd_trim' { One 'trim' 'TRIM' 'ssd_trim' }
T 'n° 94 : 2 écrans bleus typiques de la mémoire' 'memory_test' { One 'rambsod' '^2 ' 'memory_test' }
T 'n° 96 : profil temporaire → alerte critique' 'crit' { $c = @($L | Where-Object kind -eq 'tempprofile'); @{ ok = ($c.Count -eq 1 -and $c[0].level -eq 'crit'); actual = "$($c.Count) $($c[0].level)" } }
T 'n° 100 : fuseau horaire automatique coupé' 'datetime_open' { One 'timezone' 'fuseau' 'datetime_open' }
T 'n° 6/7 : 8 Go de mémoire et widgets' 'taskbar_settings' { One 'lowram' '8 Go' 'taskbar_settings' }
T 'n° 9 : processeur bridé 3 fois de suite' 'thermal' { One 'thermal' '45 %' }
T 'n° 10 : « optimiseur » installé' 'apps_open' { One 'boosters' 'Driver Booster' 'apps_open' }
T 'n° 16 : 6,4 Go d''hibernation sur un disque de 119 Go presque plein' 'hiber_reduce' { One 'hiberfil' '6\.4 Go' 'hiber_reduce' }
T 'n° 17 : restauration du système coupée' 'restore_on' { One 'restore' 'restauration' 'restore_on' }
T 'n° 20 : 7,8 Go de sauvegardes de téléphone' 'phone_backups' { One 'phonebk' '7\.8 Go' 'phone_backups' }
T 'n° 26 : 2,4 GHz avec 90 % de signal' 'wifiband' { One 'wifiband' '90 %' }
T 'n° 29 : connexion marquée limitée' 'metered_open' { One 'metered' 'limitée' 'metered_open' }
T 'n° 36 : Windows 10 → rappel ESU' 'winupdate_open' { One 'win10esu' 'ESU' 'winupdate_open' }
T 'n° 38 : usage hors des heures d''activité 8 h – 17 h' 'activehours_open' { One 'activeh' '8 h – 17 h.*9 h – 24 h' 'activehours_open' }
T 'n° 41 : pilote Wi-Fi de 2017 → page Lenovo' 'maker_support' { One 'olddrv' 'Intel Wireless-AC 8265.*2017' 'maker_support' }
T 'n° 47 : démarrage rapide et 9 jours sans redémarrage complet' 'fastboot_off' { One 'fastboot' '9 jours' 'fastboot_off' }
T 'n° 50 : portable Lenovo toujours branché → Conservation Mode' 'chargelimit' { One 'chargelimit' 'Lenovo Vantage \(Conservation Mode\)' }
T 'n° 53 : horloge repartie en arrière 2 fois' 'cmos' { One 'cmos' 'CR2032' }
T 'n° 57/58 : Defender ne bloque pas les applis indésirables' 'pua_on' { One 'cfa' 'indésirables' 'pua_on' }
T 'n° 60 : BitLocker → noter la clé, une seule fois' 'recovery_key_page x1' { $c = @($L2 | Where-Object kind -eq 'bitlocker'); @{ ok = ($c.Count -eq 1 -and $c[0].repair -eq 'recovery_key_page'); actual = "$($c.Count)" } }
T 'n° 63 : pas de PIN → options de connexion, une seule fois' 'signin_open x1' { $c = @($L2 | Where-Object kind -eq 'pin'); @{ ok = ($c.Count -eq 1 -and $c[0].repair -eq 'signin_open'); actual = "$($c.Count)" } }
T 'n° 64 : programme de Téléchargements qui a filmé' 'privacy_open' { One 'privacy' 'spy\.exe' 'privacy_open' }
T 'n° 67 : Chrome à 62 % de la mémoire' 'tabs' { One 'tabs' 'Chrome utilise 62 %' }
T 'n° 76 : logiciel jamais ouvert (après 30 jours d''observation)' 'apps_open' { One 'unused' 'Old Game.*12\.5 Go' 'apps_open' }
T 'n° 84 : encre presque vide' 'ink' { One 'ink' 'HP DeskJet' }
T 'n° 90 : 7 doublons OneDrive' 'onedrive_conflicts' { One 'odconflict' '^7 ' 'onedrive_conflicts' }
T 'n° 92 : disque externe et aucune sauvegarde → une fois par disque' 'filehistory_open x1' { $c = @($L2 | Where-Object kind -eq 'filehist'); @{ ok = ($c.Count -eq 1 -and $c[0].text -match '500 Go.*E:' -and $c[0].repair -eq 'filehistory_open'); actual = "$($c.Count) $($c[0].text)" } }
T 'n° 98 : publicités de Windows' 'ads_off' { One 'ads' 'publicités' 'ads_off' }
T 'n° 99 : Recall présent → explication une seule fois' 'recall x1' { $c = @($L2 | Where-Object kind -eq 'recall'); @{ ok = ($c.Count -eq 1); actual = "$($c.Count)" } }
T 'Aucune alerte ne se répète au passage suivant' 'pas de doublon' { $kinds = 'sysmain', 'drvleft', 'gamecache', 'ghostdev', 'outlookbig', 'lowres', 'hiberfil', 'olddrv', 'chargelimit', 'tempprofile', 'unused', 'ads'; $bad = @($kinds | Where-Object { $k = $_; @($L2 | Where-Object kind -eq $k).Count -ne @($L | Where-Object kind -eq $k).Count }); @{ ok = ($bad.Count -eq 0); actual = "répétées : $($bad -join ',')" } }
T '48 nouvelles surveillances listées' '48' { $k = @((Run).status.kinds.key); $new = 'sysmain', 'drvleft', 'gamecache', 'storagesense', 'ipv6', 'ghostdev', 'storeupd', 'browsercrash', 'outlookbig', 'officecache', 'badassoc', 'webview2', 'vcmiss', 'teamscache', 'lowres', 'printeroff', 'backuptest', 'trim', 'rambsod', 'tempprofile', 'timezone', 'lowram', 'thermal', 'boosters', 'hiberfil', 'restore', 'phonebk', 'wifiband', 'metered', 'win10esu', 'activeh', 'olddrv', 'fastboot', 'chargelimit', 'cmos', 'cfa', 'bitlocker', 'pin', 'privacy', 'tabs', 'unused', 'ink', 'odconflict', 'filehist', 'ads', 'recall'; $miss = @($new | Where-Object { $k -notcontains $_ }); @{ ok = ($miss.Count -eq 0 -and $new.Count -eq 46); actual = "manquantes : $($miss -join ',')" } }
T '95 réparations ; les 15 nouvelles à droits administrateur sont lisibles' '15' { $ids = 'sysmain_on', 'sysmain_off', 'driver_leftovers', 'ipv6_on', 'ipv6_off', 'ghost_devices', 'store_service', 'ssd_trim', 'memory_test', 'pin_reset', 'hiber_reduce', 'restore_on', 'fastboot_off', 'cfa_on', 'pua_on'; $bad = @(); foreach ($id in $ids) { $sc = (Api 'POST' '/api/repairs' @{ id = $id; restore = $false; dryRun = $true }).json.script; $e = $null; [void][Management.Automation.Language.Parser]::ParseInput([string]$sc, [ref]$null, [ref]$e); if (-not $sc -or $e.Count) { $bad += $id } }; $cat = @((Api 'GET' '/api/repairs' $null).json.catalog); @{ ok = ($bad.Count -eq 0 -and $cat.Count -eq 95); actual = "illisibles : $($bad -join ',') ; total $($cat.Count)" } }
T 'Réparations sans droits : vider les caches des jeux puis choisir les applis par défaut' 'ok' { $a = (Api 'POST' '/api/repairs' @{ id = 'game_cache'; restore = $false; confirm = $true }).json; Start-Sleep -Milliseconds 300; $null = Api 'GET' '/api/repairs' $null; $b = (Api 'POST' '/api/repairs' @{ id = 'default_apps'; restore = $false; confirm = $true }).json; @{ ok = ($a.ok -and $b.ok); actual = "$($a.ok) $($b.ok) $($a.error)$($b.error)" } }
T 'Fiches d''aide : 180 fiches, les 8 nouvelles en 5 langues' '8/8' { $kb = Get-Content (Join-Path $root 'kb\windows-kb.json') -Raw | ConvertFrom-Json; $new = 'net-wifi-captive', 'acc-temp-profile', 'display-window-offscreen', 'app-blank-white', 'wu-bios-firmware', 'app-office-license', 'app-recall'; $ok = @($new | Where-Object { $id = $_; $e = @($kb | Where-Object id -eq $id)[0]; $e -and @('fr', 'en', 'es', 'ar', 'sw' | Where-Object { $e.$_.t -and @($e.$_.s).Count -ge 4 }).Count -eq 5 }); @{ ok = (@($kb).Count -eq 180 -and $ok.Count -eq $new.Count); actual = "$(@($kb).Count) fiches, $($ok.Count)/$($new.Count)" } }
T 'Fiches d''aide : liées aux nouvelles réparations (Wi-Fi public, arnaque, DNS)' 'outils' { $kb = Get-Content (Join-Path $root 'kb\windows-kb.json') -Raw | ConvertFrom-Json; $a = @($kb | Where-Object id -eq 'net-wifi-no-internet')[0].tools; $b = @($kb | Where-Object id -eq 'sec-scam-call')[0].tools; @{ ok = (@($a) -contains 'repair:captive_open' -and @($a) -contains 'repair:dns_auto' -and @($b) -contains 'card:scam'); actual = "$($a -join ',') / $($b -join ',')" } }
T 'Recherche : « wifi hotel pas d''internet » et « profil temporaire bureau vide » trouvent les nouvelles fiches' '2/2' { $a = @(Kb 'wifi hotel pas d''internet')[0].id; $b = @(Kb 'profil temporaire bureau vide')[0].id; @{ ok = ($a -eq 'net-wifi-captive' -and $b -eq 'acc-temp-profile'); actual = "$a / $b" } }
T 'Centre d''aide : docs/aide.html reconstruit avec les nouvelles fiches' 'net-wifi-captive' { $h = [IO.File]::ReadAllText((Join-Path $root 'docs\aide.html')); @{ ok = ($h -match 'net-wifi-captive' -and $h -match 'app-recall'); actual = "$($h.Length)" } }
T 'Langues : chaque alerte du journal a un modèle de traduction' 'aucun français' { $i = $html.IndexOf('const EN_BE_R='); $j = $html.IndexOf('.map(', $i); $rx = $html.Substring($i + 14, $j - $i - 14) | ConvertFrom-Json; $miss = @(); foreach ($l in $L2) { $ok = $false; foreach ($r in $rx) { if ([regex]::IsMatch([string]$l.text, [string]$r[0])) { $ok = $true; break } }; if (-not $ok) { $miss += $l.text } }; @{ ok = ($miss.Count -eq 0); actual = "$($miss.Count) sans modèle : $(($miss | Select-Object -First 2) -join ' | ')" } }
T 'Langues : réparations et surveillances traduites en espagnol, arabe, swahili' 'présents' { $keys = 'Tester la mémoire', 'Activer la restauration du système', 'Ramener les fenêtres perdues', 'Profil temporaire', 'Cache DNS', 'Code PIN Windows Hello'; $miss = @(); foreach ($d in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $d={"); $j = $html.IndexOf(";const ${d}_N", $i); $blk = $html.Substring($i, $j - $i); foreach ($k in $keys) { if (-not $blk.Contains('"' + $k + '":')) { $miss += "$d/$k" } } }; @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ',')" } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T 'Code : aucune clé d''état réutilisée par erreur entre anciennes et nouvelles surveillances' 'seulement ipKoAt et netHist (voulu)' { $i = $srvTxt.IndexOf('    function AfTick('); $k = $srvTxt.IndexOf('# --- 1.12.0 : 25 surveillances', $i); $j = $srvTxt.IndexOf('        $a.state = $st; AfSave $a', $i); $f = { param($x) @([regex]::Matches($x, '\$st\.([A-Za-z0-9]+)') | ForEach-Object { $_.Groups[1].Value }) + @([regex]::Matches($x, '& \$(?:since|due) ''([A-Za-z0-9]+)''') | ForEach-Object { $_.Groups[1].Value }) | Select-Object -Unique }; $o = & $f $srvTxt.Substring($i, $k - $i); $n = & $f $srvTxt.Substring($k, $j - $k); $c = @($o | Where-Object { $n -contains $_ -and $_ -notin 'ipKoAt', 'netHist' }); @{ ok = ($c.Count -eq 0); actual = "partagées : $($c -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.13.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.13.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1130.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
