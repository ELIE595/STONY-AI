# Tests 1.12.0 : 25 surveillances de plus, 19 réparations, « Est-ce une arnaque ? », tâches cachées, recherche tolérante aux fautes, noms accessibles.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1120.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1120-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $true; monthlyReport = $false; batterySaver = $true } | ConvertTo-Json))
# État de départ : batterie à 90 % il y a 6 h (sans chargeur), administrateur connu « Elie ».
[IO.File]::WriteAllText((Join-Path $sd 'autofix.json'), (@{ on = @{}; state = @{ bLast = @{ at = (Get-Date).AddHours(-6).ToString('o'); pct = 90; ac = $false }; adminKnown = @('Elie') }; undo = @(); log = @() } | ConvertTo-Json -Depth 5))
function F($n, $txt) { $p = Join-Path $tmp $n; [IO.File]::WriteAllText($p, $txt); $p }
$idx = F 'idx.txt' '0'; $env:STONY_FAKE_INDEXCPUFILE = $idx; $env:STONY_FAKE_PROCDT = '300'; $env:STONY_FAKE_CORES = '8'
$env:STONY_FAKE_GAMEMODEFILE = (F 'gm.txt' '0')
$env:STONY_FAKE_BOOTSFILE = (F 'boots.json' '{"secs":[130,50,55,60,52],"culprit":"Updater Pro"}')
$env:STONY_FAKE_WERMB = '900'; $env:STONY_FAKE_DOCACHEMB = '3000'
$env:STONY_FAKE_WIFIFAILFILE = (F 'wf.json' '[{"ssid":"Box-Maison","n":4}]')
$env:STONY_FAKE_VPNGHOST = 'TAP-Windows Adapter V9'; $env:STONY_FAKE_NETSTATE = 'gw-ok-inet-ko'; $env:STONY_FAKE_CAPTIVE = '1'
$env:STONY_FAKE_DNSDEAD = '192.168.50.1'
$env:STONY_FAKE_NETMBS = '3.2'; $env:STONY_FAKE_BWAPPS = 'Steam,OneDrive'; $env:STONY_FAKE_NETPROBEFILE = (F 'np.json' '{"gw":4,"inet":-1}')
$wu = @(1..3 | ForEach-Object { @{ at = (Get-Date).AddDays(-$_).ToString('o'); code = '0x800f0922'; title = 'KB5099999' } }); $env:STONY_FAKE_WUFAIL = ($wu | ConvertTo-Json -Compress)
$env:STONY_FAKE_SVC_WUAUSERV = 'Stopped,Disabled'
$env:STONY_FAKE_REBOOTPENDING = '1'; $env:STONY_HAS_BATTERY = '1'; $env:STONY_FAKE_BATTPCT = '30'; $env:STONY_FAKE_ONAC = '0'; $env:STONY_FAKE_FREEGB = '10'
$env:STONY_FAKE_DRVCRASHFILE = (F 'dc.json' '{"crashes":2,"driver":"NVIDIA GeForce","at":"2026-12-01T10:00:00"}')
$env:STONY_FAKE_NIGHTWAKEFILE = (F 'nw.json' '{"n":3,"source":"Souris HID"}')
$env:STONY_FAKE_SLOWOFFFILE = (F 'so.json' '{"sec":140,"culprit":"Service de synchro"}')
$env:STONY_FAKE_HARDOFF = '2'
$env:STONY_FAKE_REMOTEFILE = (F 'rt.json' '{"running":["AnyDesk"],"recent":["TeamViewer"]}')
$env:STONY_FAKE_ADMINSFILE = (F 'ad.json' '{"admins":["Elie","Intrus"],"guest":true,"ok":true}')
$env:STONY_FAKE_HOSTSFILE = (F 'hosts' ("127.0.0.1 localhost`n203.0.113.5 www.paypal.com`n0.0.0.0 ads.example.com`n0.0.0.0 update.microsoft.com # bloque`n"))
$env:STONY_FAKE_SOFTFILE = (F 'soft.json' '[{"name":"7-Zip 23.01 (x64)","version":"23.01"},{"name":"VLC media player","version":"3.0.21"},{"name":"Adobe Flash Player 32 NPAPI","version":"32.0.0.465"},{"name":"WinRAR 7.13 (64 bits)","version":"7.13.0"}]')
$env:STONY_FAKE_SMARTSCREEN = 'off'
$env:STONY_FAKE_APPCRASH = '["StartMenuExperienceHost.exe","StartMenuExperienceHost.exe","chrome.exe"]'
$env:STONY_FAKE_TASKS = '[{"name":"Updater","path":"\\","exec":"C:\\Users\\x\\AppData\\Roaming\\up.exe","args":"","date":"2026-12-01","author":"","state":"Ready","hidden":true,"signed":false},{"name":"Propre","path":"\\","exec":"C:\\Program Files\\Ok\\ok.exe","args":"","date":"2025-01-01","author":"","state":"Ready","hidden":true,"signed":true}]'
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
function LogOf($d, $kind) { @((Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json).log | Where-Object kind -eq $kind) }   # journal complet (l'état ne montre que les 30 dernières lignes)
function Kb($q) { @((Api 'POST' '/api/kb/search' @{ q = $q; lang = 'fr'; n = 3 }).json.items) }
$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
$r1 = Run; [IO.File]::WriteAllText($idx, '700'); $r2 = Run; [IO.File]::WriteAllText($idx, '1400'); $r3 = Run; [IO.File]::WriteAllText($idx, '2100'); $r4 = Run
function One($kind, $rx, $repair) { $c = @(LogOf $r4 $kind); @{ ok = ($c.Count -ge 1 -and [string]$c[0].text -match $rx -and (-not $repair -or $c[0].repair -eq $repair)); actual = "$($c.Count) : $($c[0].text) [$($c[0].repair)]" } }

T 'n° 4 : indexation en boucle 15 min → « Relancer la recherche Windows »' 'indexloop' { One 'indexloop' 'environ 29 %' 'search_restart' }
T 'n° 5 : mode Jeu coupé → remis automatiquement, annulable' 'gamemode fix' { $c = @(LogOf $r4 'gamemode'); @{ ok = ($c.Count -eq 1 -and $c[0].level -eq 'fix' -and $c[0].undoable -and ([string](Get-Content $env:STONY_FAKE_GAMEMODEFILE -Raw)).Trim() -eq '1'); actual = "$($c.Count) $($c[0].level)" } }
T 'n° 5 : annuler → mode Jeu recoupé et plus jamais remis' 'gmKeepOff' { $id = @(LogOf $r4 'gamemode')[0].id; $u = (Api 'POST' '/api/autofix' @{ undo = $id }).json; $null = Run; $j = Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json; $c = @($j.log | Where-Object kind -eq 'gamemode'); @{ ok = ($u.ok -and ([string](Get-Content $env:STONY_FAKE_GAMEMODEFILE -Raw)).Trim() -eq '0' -and $c.Count -eq 1); actual = "undo=$($u.ok) logs=$($c.Count)" } }
T 'n° 12 : démarrage 2 fois plus long → cause nommée' 'bootslow' { One 'bootslow' '130 s.*52 s.*Updater Pro' }
T 'n° 14 : vieux rapports d''erreurs 900 Mo → « Supprimer les vieux rapports d''erreurs »' 'wer_clean' { One 'werdumps' '900 Mo' 'wer_clean' }
T 'n° 15 : cache des mises à jour partagées 3 Go → do_cache' 'do_cache' { One 'docache' '2.9 Go|2,9 Go' 'do_cache' }
T 'n° 27 : 4 échecs sur « Box-Maison » → oublier le réseau' 'wifi_forget' { One 'wififail' 'Box-Maison.*4 échecs' 'wifi_forget' }
T 'n° 28 : carte VPN orpheline et pas d''Internet → vpn_off' 'vpn_off' { One 'vpnghost' 'TAP-Windows' 'vpn_off' }
T 'n° 31 : Wi-Fi public à page de connexion → captive_open, sans alerte « sans Internet »' 'captive' { $c = @(LogOf $r4 'captive'); $ip = @(LogOf $r4 'ipfix'); @{ ok = ($c.Count -eq 1 -and $c[0].repair -eq 'captive_open' -and $ip.Count -eq 0); actual = "captive=$($c.Count) ipfix=$($ip.Count)" } }
T 'n° 33 : DNS manuel muet → dns_auto' 'dns_auto' { One 'dnsdead' '192\.168\.50\.1' 'dns_auto' }
T 'n° 34 : Internet saturé 15 min → programmes nommés' 'bwhog' { One 'bwhog' 'Steam, OneDrive' 'net_usage' }
T 'n° 35 : mise à jour en échec 3 fois → masquer' 'wu_hide' { One 'wuloop' 'KB5099999.*3 fois' 'wu_hide' }
T 'n° 37 : service Windows Update désactivé → wu_services' 'wu_services' { One 'wusvc' 'wuauserv' 'wu_services' }
T 'n° 39 : batterie à 30 % avant une installation, et 10 Go libres → 2 alertes' 'preupdate x2' { $c = @(LogOf $r4 'preupdate'); @{ ok = ($c.Count -eq 2 -and ($c.text -join ' ') -match '30 %' -and ($c.text -join ' ') -match '10 Go'); actual = "$($c.Count)" } }
T 'n° 40 : écran bleu après un pilote → revenir à l''ancien pilote' 'driver_rollback' { One 'drvcrash' 'NVIDIA GeForce.*01/12' 'driver_rollback' }
T 'n° 45 : 3 réveils la nuit → bloquer les réveils programmés' 'wake_timers_off' { One 'nightwake' 'Souris HID' 'wake_timers_off' }
T 'n° 48 : arrêt de 140 s → coupable nommé' 'slowoff' { One 'slowoff' '140 s.*Service de synchro' }
T 'n° 49 : 60 % perdus en veille → hiberner après 2 h' 'hibernate_after' { One 'sleepdrain' 'perdu 60 %' 'hibernate_after' }
T 'n° 52 : 2 extinctions brutales → vérifier le disque' 'disk_check' { One 'hardoff' '2 fois' 'disk_check' }
T 'n° 55 : tâche cachée sans éditeur vérifié signalée, tâche cachée signée ignorée' '1 sur 2' { $t = (Api 'GET' '/api/security/tasks' $null).json; $u = @($t.items | Where-Object name -eq 'Updater')[0]; @{ ok = ($u -and ($u.reasons -join ';') -match 'tâche cachée' -and -not @($t.items | Where-Object name -eq 'Propre').Count); actual = "$(@($t.items).Count) : $($u.reasons -join ';')" } }
T 'n° 55 : désactiver puis réactiver une tâche signalée' 'Disabled puis Ready' { $p = @{ path = '\'; name = 'Updater'; enable = $false }; $d = (Api 'POST' '/api/security/tasks/toggle' $p).json; $s1 = @((Api 'GET' '/api/security/tasks' $null).json.items | Where-Object name -eq 'Updater')[0].state; $p.enable = $true; $e = (Api 'POST' '/api/security/tasks/toggle' $p).json; $s2 = @((Api 'GET' '/api/security/tasks' $null).json.items | Where-Object name -eq 'Updater')[0].state; @{ ok = ($d.ok -and $s1 -eq 'Disabled' -and $e.ok -and $s2 -eq 'Ready'); actual = "$s1 / $s2" } }
T 'n° 55 : une tâche hors de la liste est refusée' 'refus' { $d = (Api 'POST' '/api/security/tasks/toggle' @{ path = '\Microsoft\Windows\'; name = 'Defrag'; enable = $false }).json; @{ ok = (-not $d.ok); actual = $d.error } }
T 'n° 59 : AnyDesk ouvert et TeamViewer installé → 2 alertes, une seule fois par jour' 'remotetool' { $c = @(LogOf $r4 'remotetool'); @{ ok = ($c.Count -eq 2 -and ($c.text -join ' ') -match 'AnyDesk' -and ($c.text -join ' ') -match 'TeamViewer'); actual = "$($c.Count)" } }
T 'n° 61 : nouvel administrateur « Intrus » et compte Invité → 2 alertes' 'admins' { $c = @(LogOf $r4 'admins'); $g = @($c | Where-Object repair -eq 'guest_off'); $n = @($c | Where-Object { $_.text -match 'Intrus' }); @{ ok = ($g.Count -eq 1 -and $n.Count -eq 1 -and $n[0].repair -eq 'accounts_open'); actual = "invité=$($g.Count) intrus=$($n.Count)" } }
T 'n° 62 : hosts qui détourne PayPal et bloque Windows Update → hosts_reset' 'hosts' { One 'hosts' '2 site' 'hosts_reset' }
T 'n° 62 : un bloqueur de pub (0.0.0.0 ads…) n''est pas signalé' 'ads ignoré' { $c = @(LogOf $r4 'hosts'); @{ ok = ($c.Count -ge 1 -and $c[0].text -notmatch 'ads\.example'); actual = $c[0].text } }
T 'n° 65 : 7-Zip 23.01 et Flash → 2 logiciels, VLC 3.0.21 et WinRAR 7.13 ignorés' 'oldsoft' { One 'oldsoft' '^2 logiciel.*7-Zip.*24\.09' 'apps_open' }
T 'n° 66 : SmartScreen coupé → smartscreen_on' 'smartscreen_on' { One 'smartscreen' 'coupé' 'smartscreen_on' }
T 'n° 95 : menu Démarrer planté 2 fois → start_repair' 'start_repair' { One 'startfail' '2 fois' 'start_repair' }
T 'Alertes : aucune ne se répète au passage suivant' 'pas de doublon' { $j1 = Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json; $null = Run; $j2 = Get-Content (Join-Path $sd 'autofix.json') -Raw | ConvertFrom-Json; $kinds = 'indexloop', 'bootslow', 'werdumps', 'wififail', 'hosts', 'oldsoft', 'remotetool', 'admins', 'sleepdrain', 'captive', 'bwhog'; $bad = @($kinds | Where-Object { $k = $_; @($j2.log | Where-Object kind -eq $k).Count -ne @($j1.log | Where-Object kind -eq $k).Count }); @{ ok = ($bad.Count -eq 0); actual = "répétées : $($bad -join ',')" } }
T '25 nouvelles surveillances listées, mode Jeu automatique' '25' { $k = @((Run).status.kinds); $new = 'indexloop', 'gamemode', 'bootslow', 'werdumps', 'docache', 'wififail', 'vpnghost', 'captive', 'dnsdead', 'bwhog', 'wuloop', 'wusvc', 'preupdate', 'drvcrash', 'nightwake', 'slowoff', 'sleepdrain', 'hardoff', 'remotetool', 'admins', 'hosts', 'oldsoft', 'smartscreen', 'startfail'; $miss = @($new | Where-Object { @($k.key) -notcontains $_ }); $gm = @($k | Where-Object key -eq 'gamemode')[0]; @{ ok = ($miss.Count -eq 0 -and $gm.auto); actual = "manquantes : $($miss -join ',') auto=$($gm.auto)" } }
T '19 nouvelles réparations : scripts lisibles et acceptés par StonyRepair' '19' { $ids = 'wer_clean', 'do_cache', 'vpn_off', 'dns_auto', 'wu_hide', 'wu_unhide', 'wu_services', 'wake_timers_off', 'hibernate_after', 'guest_off', 'hosts_reset', 'smartscreen_on'; $bad = @(); foreach ($id in $ids) { $sc = (Api 'POST' '/api/repairs' @{ id = $id; restore = $false; dryRun = $true }).json.script; $e = $null; [void][Management.Automation.Language.Parser]::ParseInput([string]$sc, [ref]$null, [ref]$e); if (-not $sc -or $e.Count) { $bad += $id } }; $cat = @((Api 'GET' '/api/repairs' $null).json.catalog | ForEach-Object id); $all = $ids + 'captive_open', 'wifi_forget', 'net_usage', 'driver_rollback', 'accounts_open', 'apps_open', 'start_repair'; $miss = @($all | Where-Object { $cat -notcontains $_ }); @{ ok = ($bad.Count -eq 0 -and $miss.Count -eq 0 -and $all.Count -eq 19); actual = "illisibles : $($bad -join ',') ; absentes : $($miss -join ',')" } }
T 'Réparations sans droits : start_repair et captive_open se lancent' 'ok' { $a = (Api 'POST' '/api/repairs' @{ id = 'start_repair'; restore = $false; confirm = $true }).json; Start-Sleep -Milliseconds 300; $null = Api 'GET' '/api/repairs' $null; $b = (Api 'POST' '/api/repairs' @{ id = 'captive_open'; restore = $false; confirm = $true }).json; @{ ok = ($a.ok -and $b.ok); actual = "$($a.ok) $($b.ok) $($a.error)$($b.error)" } }
T 'StonyRepair : le catalogue reste sans commande ni variable (49 réparations ou plus)' '0 contenu inattendu' { $ast = [Management.Automation.Language.Parser]::ParseInput($srvTxt, [ref]$null, [ref]$null); $as = $ast.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$RepairCat' }, $true); $un = @($as.Right.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -or $n -is [Management.Automation.Language.SubExpressionAst] -or $n -is [Management.Automation.Language.ScriptBlockExpressionAst] -or ($n -is [Management.Automation.Language.VariableExpressionAst] -and $n.VariablePath.UserPath -notin @('true', 'false', 'null')) }, $true)); $cat = & ([scriptblock]::Create($as.Right.Extent.Text)); @{ ok = ($un.Count -eq 0 -and $cat.Count -ge 49); actual = "$($un.Count) / $($cat.Count)" } }
T 'Arnaque : fausse alerte virus avec numéro et AnyDesk → très probable' 'high' { $d = (Api 'POST' '/api/scamcheck' @{ text = "ALERTE VIRUS ! Votre PC est bloqué. N'éteignez pas. Appelez le support Microsoft au 01 23 45 67 89 et installez AnyDesk." }).json; @{ ok = ($d.ok -and $d.level -eq 'high' -and @($d.reasons).Count -ge 4); actual = "$($d.level) $($d.score) $(@($d.reasons).Count)" } }
T 'Arnaque : faux colis avec lien raccourci → suspect' 'medium' { $d = (Api 'POST' '/api/scamcheck' @{ text = 'Votre colis est en attente, réglez les frais de livraison : https://bit.ly/3xYz' }).json; @{ ok = ($d.level -eq 'medium'); actual = "$($d.level) $($d.score)" } }
T 'Arnaque : faux site Microsoft repéré, vrai site Microsoft accepté' 'fakedomain' { $a = (Api 'POST' '/api/scamcheck' @{ text = 'Connectez-vous sur https://microsoft-support-secure.com' }).json; $b = (Api 'POST' '/api/scamcheck' @{ text = 'Infos sur https://www.microsoft.com/fr-fr/windows' }).json; @{ ok = ((@($a.reasons) -join ' ') -match 'imite' -and -not ((@($b.reasons) -join ' ') -match 'imite')); actual = "$($a.score) / $($b.score)" } }
T 'Arnaque : message banal → pas de signe, mais conseil de prudence' 'low' { $d = (Api 'POST' '/api/scamcheck' @{ text = 'Bonjour, la réunion est déplacée à 15 h demain.' }).json; @{ ok = ($d.level -eq 'low' -and @($d.reasons).Count -eq 0 -and @($d.advice).Count -eq 1); actual = "$($d.level)" } }
T 'Arnaque : texte vide refusé, texte jamais enregistré' 'vide + journal propre' { $e = (Api 'POST' '/api/scamcheck' @{ text = '  ' }).json; $au = $(if (Test-Path (Join-Path $sd 'audit.jsonl')) { Get-Content (Join-Path $sd 'audit.jsonl') -Raw } else { '' }); @{ ok = (-not $e.ok -and $au -notmatch '01 23 45 67 89|bit\.ly/3xYz'); actual = "$($e.error)" } }
T 'Recherche : fautes de frappe (imprimente, blutooth, wifii) → même fiche que bien écrit' '3/3' { $ok = 0; $miss = @(); foreach ($p in @(@('imprimante ne marche pas', 'imprimente ne marche pas'), @('le bluetooth ne marche plus', 'le blutooth ne marche plus'), @('le wifi se coupe', 'le wifii se coupe'))) { $a = @(Kb $p[0])[0]; $b = @(Kb $p[1])[0]; if ($a -and $b -and $a.id -eq $b.id) { $ok++ } else { $miss += $p[1] } }; @{ ok = ($ok -eq 3); actual = "$ok/3 $($miss -join ' | ')" } }
T 'Recherche : un mot inventé ne trouve rien de faux' 'vide' { $r = @(Kb 'zorglubeux frimpatent'); @{ ok = ($r.Count -eq 0); actual = "$($r.Count)" } }
T 'Accessibilité : chaque champ de saisie a un nom lisible (étiquette, aria-label ou nom calculé)' 'a11yNames + 5 noms' { $ok = ($html -match 'function a11yNames' -and $html -match 'aria-label="Modèle d.IA"' -and $html -match 'aria-label="Fréquence"' -and $html -match 'aria-label="Type d.action"' -and $html -match 'aria-label="Heure"' -and $html -match 'aria-label="Type de nouveauté"'); @{ ok = $ok; actual = "$ok" } }
T 'Interface : carte « Est-ce une arnaque ? » et boutons des tâches' 'présents' { $ok = ($html -match 'id="scam-card"' -and $html -match 'function scamCheck' -and $html -match 'function taskToggle' -and $html -match 'id="scam-text"'); @{ ok = $ok; actual = "$ok" } }
T 'Langues : toutes les alertes ont un modèle de traduction (anglais)' 'aucun français' { $i = $html.IndexOf('const EN_BE_R='); $j = $html.IndexOf('.map(', $i); $rx = $html.Substring($i + 14, $j - $i - 14) | ConvertFrom-Json; $miss = @(); foreach ($l in @((Run).status.log)) { $ok = $false; foreach ($r in $rx) { if ([regex]::IsMatch([string]$l.text, [string]$r[0])) { $ok = $true; break } }; if (-not $ok) { $miss += $l.text } }; @{ ok = ($miss.Count -eq 0); actual = "sans modèle : $(($miss | Select-Object -First 2) -join ' | ')" } }
T 'Langues : textes de l''arnaque et des réparations traduits en espagnol, arabe, swahili' 'présents' { $keys = 'Est-ce une arnaque ?', 'Réparer le menu Démarrer et la recherche', 'Désactiver le compte Invité', 'Prise en main à distance'; $miss = @(); foreach ($d in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $d={"); foreach ($k in $keys) { if ($html.IndexOf('"' + $k + '":', $i) -lt 0 -or $html.IndexOf('"' + $k + '":', $i) -gt $html.IndexOf(";const ${d}_N", $i)) { $miss += "$d/$k" } } }; @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ',')" } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double, jamais msdt' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); $ms = ($srvTxt -match '(?i)msdt\.exe'); @{ ok = ($n -eq 0 -and $dup.Count -eq 0 -and -not $ms); actual = "$n / $(@($dup | ForEach-Object Name) -join ',') / msdt=$ms" } }
T ('Version ' + $StonyVer) 'version>=1.12.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.12.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1120.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
