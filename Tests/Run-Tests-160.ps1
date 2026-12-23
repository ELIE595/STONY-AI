# Tests 1.6.0 : écouter les utilisateurs avec leur accord (statistiques, problèmes, support, effacement) contre le vrai code du serveur (faux serveur local, base en mémoire).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-160.ps1   (Node.js 22 ou plus récent requis pour le faux serveur)
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-160-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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
if (-not $node) { Write-Host 'Node.js absent : les tests 1.6.0 du serveur ne peuvent pas tourner sur ce PC (ils tournent dans la chaîne GitHub).'; Write-Host 'Resultat : 0 / 0 reussis (Node.js absent)'; exit 0 }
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
$env:STONY_TEST_NO_PAGE_TOKEN = '1'
$env:STONY_TEST_ONBOARD = '1'; $env:STONY_REPORTS_DIR = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $env:STONY_REPORTS_DIR -Force | Out-Null
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
$srv = Start-Process @sp
$U = $null; $script:T = $null; $activeFile = Join-Path $tmp 'STONY AI\active.port'
for ($i = 0; $i -lt 60 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $U = "http://127.0.0.1:$activePort"; $tf = Join-Path $tmp 'STONY AI\session.token'; if (Test-Path -LiteralPath $tf) { $tk = ([IO.File]::ReadAllText($tf)).Trim(); if ($tk -match '^[a-f0-9]{32}$') { $script:T = $tk } } } } } catch {} }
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
function Tel { (Api 'GET' '/api/telemetry' $null).json }
function Ev($page) { (Api 'POST' '/api/telemetry/event' @{ name = 'page_view'; props = @{ page = $page }; lang = 'fr' }).json }

# A. Par défaut : rien
T 'Par défaut : aucun accord, rien n''est envoyé' 'consent none' { $t = Tel; @{ ok = ($t.consent -eq 'none' -and -not $t.asked -and $t.server); actual = "$($t.consent) asked=$($t.asked) server=$($t.server)" } }
T 'Sans accord : un événement n''est pas noté' 'queued false' { $r = Ev 'fix'; $t = Tel; @{ ok = (-not $r.queued -and $t.queued -eq 0); actual = "queued=$($t.queued)" } }
T 'Sans accord : l''envoi ne contacte pas le serveur' 'serveur vide' { $f = (Api 'POST' '/api/telemetry/flush' @{}).json; $s = FakeState; @{ ok = (@($s.installs).Count -eq 0 -and $f.text -match 'pas accepté'); actual = "$(@($s.installs).Count) installation(s)" } }

# B. Statistiques anonymes
T 'Choix « statistiques anonymes » enregistré' 'stats' { $t = (Api 'POST' '/api/telemetry/consent' @{ consent = 'stats' }).json; @{ ok = ($t.consent -eq 'stats' -and $t.asked); actual = $t.consent } }
T 'Choix inconnu refusé' '400' { $r = Api 'POST' '/api/telemetry/consent' @{ consent = 'tout' }; @{ ok = ($r.code -eq 400); actual = $r.code } }
T 'Pages notées, une page au nom suspect refusée' '3 notées' { $null = Ev 'fix'; $null = Ev 'set'; $null = Ev 'chat'; $bad = Ev 'C:\Users\Elie'; $t = Tel; @{ ok = ($t.queued -eq 3 -and -not $bad.queued); actual = "queued=$($t.queued)" } }
T 'Depuis l''interface, seul « page ouverte » est accepté' 'refus' { $r = (Api 'POST' '/api/telemetry/event' @{ name = 'repair_result'; props = @{ id = 'x'; ok = $true } }).json; @{ ok = (-not $r.queued); actual = "$($r.queued)" } }
T 'Démarrage noté (version, langue, édition, build)' 'app_start' { $r = (Api 'POST' '/api/telemetry/start' @{}).json; $p = (Api 'GET' '/api/telemetry/preview' $null).json; @{ ok = ($r.queued -and @($p.events | Where-Object { $_.name -eq 'app_start' }).Count -eq 1); actual = "$($r.queued)" } }
T '« Voir ce qui sera envoyé » montre exactement la file' '4 événements' { $p = (Api 'GET' '/api/telemetry/preview' $null).json; @{ ok = (@($p.events).Count -eq 4); actual = @($p.events).Count } }
T 'Envoi : installation enregistrée, événements reçus par le serveur' '4 reçus' { $f = (Api 'POST' '/api/telemetry/flush' @{}).json; $s = FakeState; @{ ok = ($f.ok -and $f.sentEvents -eq 4 -and @($s.installs).Count -eq 1 -and @($s.events).Count -eq 4); actual = "$($f.text) / serveur=$(@($s.events).Count)" } }
T 'Le serveur ne reçoit que pays, version, langue, édition (pas de nom, pas de chemin)' 'KE, 1.6.0' { $s = FakeState; $i = @($s.installs)[0]; $all = ($s | ConvertTo-Json -Depth 6); @{ ok = ($i.country -eq 'KE' -and $i.version -eq $StonyVer -and $i.consent -eq 'stats' -and $all -notmatch [regex]::Escape([string]$env:USERNAME + '\') -and $all -notmatch 'Users'); actual = "$($i.country) $($i.version) $($i.consent)" } }
T 'La clé de l''installation reste sur le PC (le serveur n''a que l''empreinte)' 'empreinte' { $k = [IO.File]::ReadAllText((Join-Path $tmp 'STONY AI\install-key.bin')); $s = FakeState; $plain = ($k.Length -eq 43); if ($env:OS -eq 'Windows_NT') { $plain = ($k.Length -gt 43 -and $k -notmatch '^[A-Za-z0-9_-]{43}$') }   # sous Windows, la clé est chiffrée par le compte
    @{ ok = ($plain -and @($s.installs)[0].key_hash.Length -eq 64 -and -not (($s | ConvertTo-Json -Depth 6).Contains($k))); actual = 'contrôle' } }
T 'File vidée après un envoi réussi' '0 en attente' { $t = Tel; @{ ok = ($t.queued -eq 0 -and $t.lastSend -and $t.sentEvents -eq 4); actual = "queued=$($t.queued)" } }
T 'Réparation terminée : un événement repair_result est noté' 'code présent' { @{ ok = ($srvTxt.Contains("TelEvent 'repair_result' @{ id = [string]`$job.id; ok = (`$job.state -eq 'done') }")); actual = 'contrôle' } }

# C. Rapports de problèmes
T 'Avec « statistiques » seules, aucune erreur n''est gardée' '0 rapport' { $null = Api 'POST' '/api/test/oops' @{ where = 'TestA'; message = 'erreur A' }; $t = Tel; @{ ok = ($t.crashesQueued -eq 0); actual = $t.crashesQueued } }
T 'Avec « statistiques + problèmes » : erreur gardée, nettoyée' 'chemin retiré' { $null = Api 'POST' '/api/telemetry/consent' @{ consent = 'stats_crash' }; $null = Api 'POST' '/api/test/oops' @{ where = 'BkRun'; message = 'Accès refusé C:\Users\Elie\Documents\banque.pdf (elie@exemple.com)' }; $p = (Api 'GET' '/api/telemetry/preview' $null).json; $c = @($p.crashes)[0]; @{ ok = ($c.place -eq 'BkRun' -and $c.message -notmatch 'Elie|banque|elie@' -and $c.message -match '<chemin>'); actual = [string]$c.message } }
T 'Le serveur connaît le nouveau choix' 'stats_crash' { $s = FakeState; @{ ok = (@($s.installs)[0].consent -eq 'stats_crash'); actual = @($s.installs)[0].consent } }
T 'Envoi des rapports de problème' '1 reçu, nettoyé' { $f = (Api 'POST' '/api/telemetry/flush' @{}).json; $s = FakeState; $m = [string]@($s.crashes)[0].message; @{ ok = ($f.sentCrashes -eq 1 -and $m -notmatch 'Elie|banque'); actual = "$($f.sentCrashes) / $m" } }
T 'Retour à « statistiques » : les rapports en attente sont effacés' '0' { $null = Api 'POST' '/api/test/oops' @{ where = 'TestB'; message = 'erreur B' }; $null = Api 'POST' '/api/telemetry/consent' @{ consent = 'stats' }; $t = Tel; @{ ok = ($t.crashesQueued -eq 0 -and @((FakeState).installs)[0].consent -eq 'stats'); actual = $t.crashesQueued } }

# D. Signaler un problème
T 'Rapport technique : version et Windows, sans nom d''utilisateur' 'rapport' { $r = (Api 'GET' '/api/support/report' $null).json; $u = [string]$env:USERNAME; @{ ok = ($r.report -match 'STONY AI' -and $r.server -and ($u.Length -lt 3 -or -not $r.report.Contains($u))); actual = $r.report.Split("`n")[0] } }
T 'Titre trop court refusé (rien envoyé)' 'refus' { $r = (Api 'POST' '/api/support/send' @{ subject = 'ab'; message = 'Le Wi-Fi coupe' }).json; @{ ok = (-not $r.ok -and @((FakeState).tickets).Count -eq 0); actual = $r.text } }
T 'E-mail invalide refusé' 'refus' { $r = (Api 'POST' '/api/support/send' @{ subject = 'Wi-Fi coupé'; message = 'Le Wi-Fi coupe'; email = 'pas-un-mail' }).json; @{ ok = (-not $r.ok); actual = $r.text } }
$tk = $null
T 'Message envoyé avec numéro, rapport nettoyé' 'STY-…' { $r = (Api 'POST' '/api/support/send' @{ subject = 'Wi-Fi coupé'; message = 'Le Wi-Fi se coupe le soir'; report = 'Erreur dans C:\Users\Elie\AppData\x.log'; includeReport = $true; email = 'elie@example.com' }).json; $script:tk = $r.ticket; $s = FakeState; $t0 = @($s.tickets)[0]; @{ ok = ($r.ok -and $r.ticket -match '^STY-[A-Z0-9]{6}$' -and $t0.report -notmatch 'Elie' -and $t0.contact_email -eq 'elie@example.com'); actual = "$($r.ticket) $($t0.report)" } }
T 'Rapport non joint si la case est décochée' 'report vide' { $r = (Api 'POST' '/api/support/send' @{ subject = 'Imprimante'; message = 'Elle ne marche plus'; report = 'secret'; includeReport = $false }).json; $t1 = @((FakeState).tickets | Where-Object { $_.id -eq $r.ticket })[0]; @{ ok = ($r.ok -and -not $t1.report); actual = "$($t1.report)" } }
T 'La réponse de l''administrateur apparaît dans STONY AI' 'resolu + réponse' { $null = Invoke-WebRequest -UseBasicParsing -Uri "$FS/api/v1/admin/tickets/reply" -Method Post -Headers (FakeOwner) -ContentType 'application/json' -Body ([Text.Encoding]::UTF8.GetBytes((@{ id = $script:tk; reply = 'Lancez la réparation Wi-Fi dans Actions.'; status = 'resolu' } | ConvertTo-Json))); $l = (Api 'GET' '/api/support/tickets' $null).json; $t2 = @($l.tickets | Where-Object { $_.id -eq $script:tk })[0]; @{ ok = ($t2.status -eq 'resolu' -and $t2.reply -match 'réparation Wi-Fi'); actual = "$($t2.status)" } }
T 'Tableau de bord admin : chiffres disponibles avec le jeton' 'stats' { $r = (Invoke-WebRequest -UseBasicParsing -Uri "$FS/api/v1/admin/stats" -Headers (FakeOwner)).Content | ConvertFrom-Json; @{ ok = ($r.stats.installs_total -eq 1 -and $r.stats.par_pays.KE -eq 1); actual = "installs=$($r.stats.installs_total)" } }
T 'Tableau de bord admin : refusé sans jeton' '401' { try { $null = Invoke-WebRequest -UseBasicParsing -Uri "$FS/api/v1/admin/stats" -Headers @{ 'X-Stony-Admin' = ('x' * 36) }; $c = 200 } catch { $c = [int]$_.Exception.Response.StatusCode }; @{ ok = ($c -eq 401); actual = $c } }

# E. Effacement
T 'Effacer mes données envoyées : tout disparaît du serveur et du PC' 'serveur vide, consent none' { $r = (Api 'POST' '/api/telemetry/forget' @{}).json; $s = FakeState; $t = Tel; @{ ok = ($r.ok -and @($s.installs).Count -eq 0 -and @($s.events).Count -eq 0 -and @($s.tickets).Count -eq 0 -and @($s.crashes).Count -eq 0 -and $t.consent -eq 'none' -and -not $t.registered -and -not (Test-Path -LiteralPath (Join-Path $tmp 'STONY AI\install-key.bin'))); actual = $r.text } }
T 'Après effacement, plus rien n''est noté' 'queued false' { $r = Ev 'home'; @{ ok = (-not $r.queued); actual = "$($r.queued)" } }

# F. Code, interface, documents
T 'Adresse du serveur : vide dans le programme livré (rien n''est envoyé tant qu''il n''est pas en service)' '$StonyServerUrl vide' { @{ ok = ($srvTxt -match "(?m)^\`$StonyServerUrl = ''$"); actual = 'contrôle' } }
T 'Adresse du serveur : https obligatoire (http seulement en test, en local)' 'règle' { @{ ok = ($srvTxt.Contains("'^https://[A-Za-z0-9.-]+") -and $srvTxt.Contains("`$S.TestMode -and `$u -match '^http://127\.0\.0\.1:")); actual = 'contrôle' } }
T 'Clé d''installation chiffrée par Windows (DPAPI) hors tests' 'ProtectedData' { @{ ok = ($srvTxt.Contains("[Security.Cryptography.ProtectedData]::Protect(`$b, `$null")); actual = 'contrôle' } }
T 'Fenêtre de choix : trois boutons de même poids (aucun choix poussé)' 'pas de btn pri' { $m = [regex]::Match($html, '<div id="tel-modal".*?</div></div>').Value; @{ ok = ($m -and $m -notmatch 'btn pri' -and $m.Contains('[[&quot;telChoose&quot;,&quot;none&quot;]]') -and $m.Contains('[[&quot;telChoose&quot;,&quot;stats_crash&quot;]]')); actual = 'contrôle' } }
T 'Interface : carte Paramètres, carte « Signaler un problème », page notée à l''ouverture' '3 éléments' { @{ ok = ($html.Contains('id="tel-card"') -and $html.Contains('id="support-card"') -and $html.Contains('function go(k){setNavOpen(false);telPage(k);')); actual = 'contrôle' } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Confidentialité : statistiques, problèmes, support et effacement expliqués' 'privacy' { $pv = [IO.File]::ReadAllText((Join-Path $root 'docs\privacy.html')); @{ ok = ($pv -match 'Statistiques anonymes' -and $pv -match 'Signaler un problème' -and $pv -match 'Effacer mes données envoyées' -and $pv -match 'Supabase'); actual = 'contrôle' } }
T 'Serveur : RLS sur les 6 tables, fonctions retirées au public' 'migration' { $sq = [IO.File]::ReadAllText((Join-Path $root 'serveur\supabase\migrations\20261206000000_stony_init.sql')); $n = ([regex]::Matches($sq, 'enable row level security')).Count; @{ ok = ($n -eq 6 -and $sq -match 'from anon' -and $sq -match 'stony_forget'); actual = "$n tables" } }
T 'Serveur : vérification JWT coupée, clés secrètes hors du code' 'config' { $cf = [IO.File]::ReadAllText((Join-Path $root 'serveur\supabase\config.toml')); $ix = [IO.File]::ReadAllText((Join-Path $root 'serveur\supabase\functions\api\index.ts')); @{ ok = ($cf -match 'verify_jwt = false' -and $ix -match "Deno.env.get\('STONY_ADMIN_TOKEN'\)" -and $ix -notmatch 'eyJ'); actual = 'contrôle' } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup).Count)" } }
T ('Version ' + $StonyVer + ' annoncée par le service') 'version>=1.6.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.6.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}; try { $fakeProc.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-160.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
