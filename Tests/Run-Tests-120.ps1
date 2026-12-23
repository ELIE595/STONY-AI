# Tests 1.2.0 : outils proposés par l'assistant, base de connaissances Windows, choix du modèle d'IA selon le PC.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-120.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-120-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$env:STONY_FAKE_OLDPC = (@{ media = 'HDD'; bus = 'SATA'; diskName = 'WDC WD5000'; ramGb = 4; slots = 2; usedSlots = 1; maxRamGb = 16; cpu = 'Intel Core i3-2120'; cores = 2; logical = 2; osName = 'Microsoft Windows 10 Famille'; build = 19045; bootSec = 145; boots = @(@{ at = '2026-12-01T08:00:00'; sec = 150 }, @{ at = '2026-12-02T08:00:00'; sec = 140 }); bootLog = $true; startupCount = 14; freePct = 8; freeGb = 9; diskHealth = 'ok'; tempMax = 84; uptimeDays = 9; crashes30 = 3 } | ConvertTo-Json -Compress -Depth 4)
$env:STONY_FAKE_UPDCHK = (@{ wu = @('Mise à jour cumulative 2026-12', 'Définitions Microsoft Defender'); sw = @('Google Chrome', 'VLC media player', '7-Zip') } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WINTHEME = '{"dark":true,"accent":"#0078d4","highContrast":false}'
$env:STONY_FAKE_AIHW = '{"ramGb":8,"freeRamGb":3.1,"cores":4,"gpu":"Intel HD Graphics 620","vramGb":1,"diskFreeGb":40}'
$env:STONY_FAKE_OLLAMA = '{"installed":true,"online":true,"models":["llama3.2:1b"],"tps":4.2}'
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
function Kb($q, $lang) { $r = (Api 'POST' '/api/kb/search' @{ q = $q; lang = $(if ($lang) { $lang } else { 'fr' }); n = 3 }).json; @($r.items) }

# 1. Base de connaissances
$kbFile = Join-Path $root 'kb\windows-kb.json'
$kbAll = @([IO.File]::ReadAllText($kbFile, [Text.Encoding]::UTF8) | ConvertFrom-Json)
$st = (Api 'GET' '/api/kb/stats' $null).json
T 'Base : au moins 150 problèmes, 16 catégories' '>= 150 fiches' { @{ ok = ([int]$st.count -ge 150 -and @($st.categories).Count -ge 16 -and $kbAll.Count -eq [int]$st.count); actual = "$($st.count) fiches, $(@($st.categories).Count) catégories" } }
T 'Base : chaque fiche a un titre, des mots-clés et des étapes en FR et en EN' 'complètes' { $bad = @($kbAll | Where-Object { -not $_.fr.t -or -not @($_.fr.s).Count -or -not @($_.fr.k).Count -or -not $_.en.t -or -not @($_.en.s).Count -or -not @($_.en.k).Count -or @($_.fr.s).Count -ne @($_.en.s).Count }); @{ ok = ($bad.Count -eq 0); actual = "incomplètes : $(@($bad | ForEach-Object { $_.id }) -join ', ')" } }
T 'Base : identifiants uniques' 'aucun doublon' { $d = @($kbAll | Group-Object id | Where-Object Count -gt 1); @{ ok = ($d.Count -eq 0); actual = "doublons : $(@($d | ForEach-Object Name) -join ', ')" } }
$tools = @((Api 'GET' '/api/assist/tools' $null).json.items)
$toolIds = @($tools | ForEach-Object { $_.id })
T 'Base : chaque outil cité existe dans la liste fermée' 'tous connus' { $bad = @(foreach ($e in $kbAll) { foreach ($t in @($e.tools)) { if ($toolIds -notcontains $t) { "$($e.id)→$t" } } }); @{ ok = ($bad.Count -eq 0); actual = "inconnus : $($bad -join ', ')" } }
T 'Base : aucune commande à taper dans les étapes' 'pas de commande' { $bad = @($kbAll | Where-Object { ((@($_.fr.s) + @($_.en.s)) -join ' ') -match '(?i)\b(powershell|cmd\.exe|netsh|reg add|bcdedit|del /|rd /s|format c|diskpart)\b' }); @{ ok = ($bad.Count -eq 0); actual = "avec commande : $(@($bad | ForEach-Object id) -join ', ')" } }
# Mesure honnête sur 30 formulations NOUVELLES (jamais utilisées pour régler la recherche)
$held = @(
    @('mon ordi met une éternité à s''allumer', 'slow-boot'), @('il y a un bruit de ventilo énorme', 'slow-fan-noise'), @('la ram est toujours pleine', 'slow-ram'), @('effacer les fichiers temp', 'space-temp'),
    @('je n''ai plus d''espace de stockage', 'space-full'), @('trouver les doublons de mes photos', 'space-duplicates'), @('mon pc reste bloqué sur le logo au démarrage', 'boot-wont-start'), @('la date de mon pc est mauvaise', 'boot-time-wrong'),
    @('le pc redémarre sans arrêt', 'boot-loop'), @('internet ne marche pas mais le wifi est connecté', 'net-wifi-no-internet'), @('le signal wifi est très faible dans ma chambre', 'net-wifi-weak'), @('erreur certificat sur tous les sites', 'net-certificate'),
    @('aucun son ne sort des haut-parleurs', 'audio-no-sound'), @('ma caméra ne marche pas sur zoom', 'audio-camera'), @('les gens ne m''entendent pas en appel', 'audio-mic'), @('impression bloquée dans la file d''attente', 'print-wont-print'),
    @('ajouter une imprimante wifi', 'print-install'), @('agrandir les écritures à l''écran', 'display-too-small'), @('mon écran est à l''envers', 'display-rotated'), @('les touches A et Q sont inversées', 'input-keyboard-wrong'),
    @('je veux appairer mes écouteurs bluetooth', 'bt-wont-connect'), @('le disque dur externe n''apparaît pas', 'usb-not-recognised'), @('échec de la mise à jour windows', 'wu-fails'), @('mon pc est-il compatible windows 11', 'wu-win11-upgrade'),
    @('un faux technicien microsoft m''a téléphoné', 'sec-scam-call'), @('j''ai cliqué sur un lien dans un mail bizarre', 'sec-phishing'), @('écran bleu au démarrage', 'crash-bsod'), @('mon portable ne charge plus quand il est branché', 'bat-not-charging'),
    @('comment désinstaller un logiciel', 'app-uninstall'), @('remettre windows à zéro', 'file-reset-pc'))
$script:top1 = 0; $script:top3 = 0; $script:miss = @()
foreach ($h in $held) { $ids = @(Kb $h[0] | ForEach-Object { $_.id }); if ($ids.Count -and $ids[0] -eq $h[1]) { $script:top1++ }; if ($ids -contains $h[1]) { $script:top3++ } else { $script:miss += "$($h[0]) -> $($ids -join '/')" } }
T 'Recherche : 30 formulations nouvelles, bonne fiche dans les 3 premières' '>= 85 %' { @{ ok = ($script:top3 -ge 26); actual = "1re place : $($script:top1)/30 ; 3 premières : $($script:top3)/30$(if ($script:miss.Count) { ' ; manquées : ' + ($script:miss -join ' | ') })" } }
T 'Recherche : questions hors sujet → aucune fiche' 'vide' { $n = 0; foreach ($q in @('bonjour ça va', 'recette de crêpes', 'quel temps fait-il demain', 'merci beaucoup', 'qui a gagné le match')) { $n += @(Kb $q).Count }; @{ ok = ($n -eq 0); actual = "$n fiche(s) renvoyée(s)" } }
T 'Recherche : en anglais, fiche en anglais' 'No sound' { $r = @(Kb 'no sound at all' 'en'); @{ ok = ($r.Count -and $r[0].id -eq 'audio-no-sound' -and [string]$r[0].title -eq 'No sound'); actual = "$($r[0].id) / $($r[0].title)" } }
T 'Recherche : réponse rapide (base déjà chargée)' '< 3 s' { $sw = [Diagnostics.Stopwatch]::StartNew(); [void](Kb 'imprimante hors ligne'); $sw.Stop(); @{ ok = ($sw.Elapsed.TotalSeconds -lt 3); actual = "$([math]::Round($sw.Elapsed.TotalSeconds, 2)) s" } }

# 2. Outils proposables : liste fermée et cohérente avec l'interface
T 'Outils : liste fermée de plus de 90 outils' '> 90' { @{ ok = ($tools.Count -gt 90); actual = "$($tools.Count) outils" } }
T 'Outils : chaque carte et fonction existe dans l''interface' 'toutes présentes' { $bad = @(foreach ($t in @($tools | Where-Object { $_.kind -in 'card', 'lite' })) { if (-not $html.Contains('id="' + $t.card + '"')) { "$($t.id) carte $($t.card)" }; if ($t.fn -and -not $html.Contains('function ' + $t.fn + '(')) { "$($t.id) fonction $($t.fn)" } }); @{ ok = ($bad.Count -eq 0); actual = "manquants : $($bad -join ', ')" } }
T 'Outils : 95 réparations (21 + 3 en 1.4.0 + 4 en 1.11.0 + 2 en 1.11.1 + 19 en 1.12.0 + 46 en 1.13.0), actions du catalogue, réglages Windows' 'les 3 familles' { $r = @($tools | Where-Object kind -eq 'repair').Count; $a = @($tools | Where-Object kind -eq 'action').Count; $s = @($tools | Where-Object kind -eq 'set').Count; @{ ok = ($r -eq 95 -and $a -ge 5 -and $s -ge 25); actual = "réparations=$r actions=$a réglages=$s" } }
T 'Outils : aucune action d''export ni action à paramètre libre' 'exclues' { @{ ok = (-not @($tools | Where-Object { $_.id -match 'export_|startup_disable' }).Count); actual = 'contrôle' } }
T 'Interface : les boutons passent par les écrans de confirmation habituels' 'plan / repairAsk / oldPcLite' { @{ ok = ($html.Contains("go('act');plan(t.ref)") -and $html.Contains('repairAsk(t.ref)') -and $html.Contains("oldPcLite('apply')") -and -not $html.Contains('repairGo(t.') -and -not $html.Contains('runAct(t.')); actual = 'marqueurs' } }
T 'Interface : une proposition hors liste est ignorée et signalée' 'filtre + message' { @{ ok = ($html.Contains('if(ATOOLS&&ATOOLS[id]){') -and $html.Contains('ids.push(id)}else unknown++') -and $html.Contains('a été ignorée')); actual = 'marqueurs' } }

# 3. Ce que l'IA reçoit
$pv = [string](Api 'POST' '/api/chat/preview' @{ q = 'mon imprimante n''imprime plus'; fast = $false }).json.extra
T 'IA : fiche vérifiée et outils pertinents joints à la question' 'fiche + repair:print_spooler' { @{ ok = ($pv -match 'FICHES \(vérifiées' -and $pv -match '\[OUTIL:repair:print_spooler\]'); actual = $pv.Substring(0, [math]::Min(160, $pv.Length)) } }
T 'IA : consigne « jamais de commande à taper »' 'présente, ancienne liste de 2 actions retirée' { @{ ok = ($srvTxt.Contains("N'ecris jamais de commande a taper") -and -not $srvTxt.Contains('[ACTION:clean_temp] ou [ACTION:flush_dns]')); actual = 'contrôle du message système' } }
T 'IA : question hors sujet → pas de fiche jointe' 'aucune fiche' { $x = [string](Api 'POST' '/api/chat/preview' @{ q = 'raconte-moi une blague'; fast = $true }).json.extra; @{ ok = ($x -notmatch 'FICHES'); actual = $x.Substring(0, [math]::Min(120, $x.Length)) } }
T 'IA : aperçu du message réservé au mode test' 'route protégée' { @{ ok = ($srvTxt.Contains("'/api/chat/preview' { if (-not `$S.TestMode)")); actual = 'contrôle' } }

# 4. Choix du modèle selon le PC
function Adv($q) { (Api 'GET' ('/api/ai/advisor?lang=fr' + $q) $null).json }
$a4 = Adv '&fakeRam=4'; $a8 = Adv '&fakeRam=8'; $a12 = Adv '&fakeRam=12'; $a16 = Adv '&fakeRam=16'; $a32 = Adv '&fakeRam=32'; $aG = Adv '&fakeRam=8&fakeVram=8'; $aD = Adv '&fakeRam=16&fakeDisk=3'
T 'Conseil : 4 Go → pas d''IA locale, base de connaissances' 'none / kb' { @{ ok = ($a4.verdict -eq 'none' -and -not $a4.recommended -and $a4.step -eq 'kb' -and [string]$a4.why -match 'base de connaissances'); actual = "$($a4.verdict) / $($a4.step)" } }
T 'Conseil : 8, 12 et 16 Go sans carte graphique → gemma3:1b ; 32 Go → llama3.1:8b' 'paliers' { @{ ok = ($a8.recommended -eq 'gemma3:1b' -and $a12.recommended -eq 'gemma3:1b' -and $a16.recommended -eq 'gemma3:1b' -and $a32.recommended -eq 'llama3.1:8b'); actual = "$($a8.recommended) $($a12.recommended) $($a16.recommended) $($a32.recommended)" } }
T 'Conseil : carte graphique de 8 Go prise en compte' 'modèle plus grand' { @{ ok = ($aG.recommended -eq 'llama3.1:8b'); actual = [string]$aG.recommended } }
T 'Conseil : peu de place libre → modèle plus petit ou aucun' 'adapté à la place' { @{ ok = ($aD.recommended -eq 'gemma3:1b' -or $aD.verdict -eq 'nospace'); actual = "$($aD.recommended) / $($aD.verdict)" } }
T 'Conseil : liste blanche de 6 modèles avec taille' '6 modèles' { @{ ok = (@($a8.models).Count -eq 6 -and -not @($a8.models | Where-Object { -not $_.sizeGb }).Count); actual = (@($a8.models | ForEach-Object { "$($_.name)=$($_.sizeGb)" }) -join ' ') } }
T 'NVIDIA : proposé en option, jamais conseillé tout seul' 'option' { $nv = @($a16.models | Where-Object { $_.name -eq 'nemotron-3-nano:4b' })[0]; $rec = @($a4, $a8, $a12, $a16, $a32, $aG, $aD, (Adv '&fakeRam=32&fakeDisk=5') | ForEach-Object { [string]$_.recommended; [string]$_.alternative }); @{ ok = ($nv -and $nv.option -and $rec -notcontains 'nemotron-3-nano:4b'); actual = "option=$($nv.option) conseils=$($rec -join ' ')" } }
T 'NVIDIA : langues non prévues signalées' 'arabe et swahili non, français oui' { $f = { param($l) @((Api 'GET' ('/api/ai/advisor?lang=' + $l) $null).json.models | Where-Object { $_.name -eq 'nemotron-3-nano:4b' })[0].langOk }; $o = @((& $f 'fr'), (& $f 'es'), (& $f 'ar'), (& $f 'sw')); @{ ok = ($o[0] -and $o[1] -and -not $o[2] -and -not $o[3]); actual = ($o -join ' ') } }
T 'Modèles qui réfléchissent : réflexion coupée dans le chat, les tâches et le test de vitesse' '3 endroits' { $sv = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'), [Text.Encoding]::UTF8); $n = [regex]::Matches($sv, 'if \(AiThinks \$model\)').Count; @{ ok = ($n -ge 3); actual = "$n" } }
$a0 = Adv ''
T 'Conseil : étape suivante = tester la vitesse du modèle utilisé' 'bench' { @{ ok = ($a0.step -eq 'bench' -and $a0.current -eq 'llama3.2:1b'); actual = "$($a0.step) ($($a0.current))" } }
$b = (Api 'POST' '/api/ai/bench' @{ model = 'llama3.2:1b' }).json
T 'Test de vitesse : mesuré, classé et enregistré' '4,2 jetons/s = correct' { @{ ok = ($b.ok -and [double]$b.tps -eq 4.2 -and $b.level -eq 'ok' -and (Test-Path (Join-Path $tmp 'STONY AI\ai-bench.json'))); actual = "$($b.tps) $($b.level)" } }
T 'Test de vitesse : modèle non installé refusé' 'refus' { $r = Api 'POST' '/api/ai/bench' @{ model = 'gemma3:4b' }; @{ ok = ($r.code -eq 400); actual = "HTTP $($r.code)" } }
$bad = Api 'POST' '/api/ai/pull' @{ model = 'evil/model:latest' }
T 'Téléchargement : modèle hors liste blanche refusé' 'HTTP 400' { @{ ok = ($bad.code -eq 400 -and [string]$bad.json.error -match 'liste'); actual = "HTTP $($bad.code) $($bad.json.error)" } }
$p0 = (Api 'POST' '/api/ai/pull' @{ model = 'gemma3:1b' }).json
$pull = $null; for ($i = 0; $i -lt 40; $i++) { Start-Sleep -Milliseconds 300; $pull = (Api 'GET' '/api/ai/pull' $null).json.pull; if ($pull.state -ne 'running') { break } }
T 'Téléchargement : progression puis terminé' 'done 100 %' { @{ ok = ($p0.ok -and $pull.state -eq 'done' -and [int]$pull.pct -eq 100); actual = "$($pull.state) $($pull.pct) %" } }
$use = (Api 'POST' '/api/ai/use' @{ model = 'gemma3:1b' }).json
T 'Utiliser : le modèle téléchargé devient celui de STONY AI' 'settings.model = gemma3:1b' { $s = (Api 'GET' '/api/settings' $null).json.settings; @{ ok = ($use.ok -and $s.model -eq 'gemma3:1b' -and $s.provider -eq 'ollama'); actual = "$($s.model) / $($s.provider)" } }
T 'Utiliser : modèle absent refusé' 'refus' { $r = Api 'POST' '/api/ai/use' @{ model = 'llama3.1:8b' }; @{ ok = ($r.code -eq 400); actual = "HTTP $($r.code)" } }
T 'Installer Ollama : confirmation obligatoire' 'HTTP 400 sans confirm' { $r = Api 'POST' '/api/ai/install' @{}; @{ ok = ($r.code -eq 400); actual = "HTTP $($r.code)" } }
T 'Ancien conseil (/api/advice) aligné sur le nouveau' 'même modèle' { $o = (Api 'GET' '/api/advice' $null).json; $n = Adv ''; @{ ok = ([string]$o.model -eq [string]$n.recommended); actual = "$($o.model) / $($n.recommended)" } }
T 'Journal : téléchargement, choix et test notés' 'audit' { $au = [string](Api 'GET' '/api/audit' $null).text; @{ ok = ($au -match 'Modèle IA' -and $au -match 'Téléchargement demandé' -and $au -match 'Test de vitesse'); actual = 'audit' } }

# 5. Anglais, paquet et version
T 'Anglais : conseil traduit côté service' 'why en anglais' { $e = (Api 'GET' '/api/ai/advisor?lang=en&fakeRam=4' $null).json; @{ ok = ([string]$e.why -match 'knowledge base' -and [string]$e.why -notmatch 'mémoire'); actual = [string]$e.why } }
T 'Anglais : messages du service et de la carte traduits' 'dictionnaires' { @{ ok = ($html.Contains('"Modèle hors de la liste proposée par STONY AI.":"Model outside the list offered by STONY AI."') -and $html.Contains(':"Choose this PC') ); actual = 'contrôle' } }
T 'Installation et paquet Store : la base de connaissances est incluse' 'kb copié' { $bm = [IO.File]::ReadAllText((Join-Path $root 'Store\Build-MSIX.ps1')); $ins = [IO.File]::ReadAllText((Join-Path $root 'Install-STONY-AI.ps1')); @{ ok = ($bm -match "'(docs|assets)', 'kb'(, 'Catalog')?\)" -and $ins -match "'ui','kb'(,'Catalog')?(,'integrite\.json')?\)" -and $ins.Contains('kb\windows-kb.json')); actual = 'contrôle' } }
T 'Version 1.2.0 ou plus récente annoncée par le service' '>= 1.2.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.2.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-120.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
