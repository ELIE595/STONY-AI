# Tests 1.7.0 : compte facultatif (code par e-mail, PC liés, renommer, retirer, export, suppression, déconnexion, compte désactivé) contre le vrai code du serveur (faux serveur local).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-170.ps1   (Node.js 22 ou plus récent requis pour le faux serveur)
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-170-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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
if (-not $node) { Write-Host 'Node.js absent : les tests 1.7.0 du serveur ne peuvent pas tourner sur ce PC (ils tournent dans la chaîne GitHub).'; Write-Host 'Resultat : 0 / 0 reussis (Node.js absent)'; exit 0 }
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
$EM = 'elie@example.com'
function Acc { (Api 'GET' '/api/account' $null).json }
function Code($e) { ((Invoke-WebRequest -UseBasicParsing -Uri "$FS/__code?email=$e").Content | ConvertFrom-Json).code }
function Login {
    $null = Api 'POST' '/api/account/start' @{ email = $EM }
    (Api 'POST' '/api/account/verify' @{ email = $EM; code = (Code $EM); pcName = 'Bureau' }).json
}

# A. Sans compte
T 'Par défaut : pas connecté, STONY AI marche sans compte' 'signedIn false' { $a = Acc; @{ ok = (-not $a.signedIn -and $a.server); actual = "signedIn=$($a.signedIn) server=$($a.server)" } }
T 'Adresse e-mail invalide refusée sans contacter le serveur' 'invalide' { $r = (Api 'POST' '/api/account/start' @{ email = 'pas-une-adresse' }).json; @{ ok = (-not $r.ok -and $r.text -match 'invalide'); actual = $r.text } }
T 'Les actions du compte exigent POST' '405' { $r = Api 'GET' '/api/account/delete' $null; @{ ok = ($r.code -eq 405); actual = $r.code } }
T 'Sans connexion : la liste des PC demande de se connecter' 'pas connecté' { $r = (Api 'GET' '/api/account/pcs' $null).json; @{ ok = (-not $r.ok -and $r.text -match 'pas connecté'); actual = $r.text } }

# B. Connexion par code
T 'Demande de code : envoyé à l''adresse (le faux serveur garde le code)' 'code à 6 chiffres' { $r = (Api 'POST' '/api/account/start' @{ email = ' Elie@Example.com ' }).json; $c = Code $EM; @{ ok = ($r.ok -and $c -match '^\d{6}$' -and $r.text -match 'indésirables'); actual = $r.text } }
T 'Mauvais code refusé' 'incorrect' { $r = (Api 'POST' '/api/account/verify' @{ email = $EM; code = '000000' }).json; @{ ok = (-not $r.ok -and $r.text -match 'incorrect'); actual = $r.text } }
T 'Bon code : connecté, ce PC ajouté au compte sous le nom choisi' 'Bureau' { $r = (Api 'POST' '/api/account/verify' @{ email = $EM; code = (Code $EM); pcName = 'Bureau' }).json; $s = FakeState; @{ ok = ($r.ok -and @($s.accounts).Count -eq 1 -and @($s.links).Count -eq 1 -and @($s.links)[0].pc_name -eq 'Bureau'); actual = $r.text } }
T 'Sans statistiques acceptées : le PC est connu du serveur seulement pour le support (consentement « support »)' 'support' { $s = FakeState; @{ ok = (@($s.installs)[0].consent -eq 'support' -and @($s.events).Count -eq 0); actual = @($s.installs)[0].consent } }
T 'Statut : connecté, adresse et PC lié' 'signedIn' { $a = Acc; @{ ok = ($a.signedIn -and $a.email -eq $EM -and $a.linked -and $a.role -eq 'user'); actual = "$($a.email) linked=$($a.linked) role=$($a.role)" } }
T 'Jeton de renouvellement gardé à part (jamais dans account.json), jeton d''accès seulement en mémoire' 'séparé' { $af = [IO.File]::ReadAllText((Join-Path $tmp 'STONY AI\account.json')); $tk = [IO.File]::ReadAllText((Join-Path $tmp 'STONY AI\account-token.bin')); $tkOk = $(if ($env:OS -eq 'Windows_NT') { $tk.Length -gt 40 -and $tk -notmatch 'rt_' } else { $tk -match '^rt_' })   # sous Windows, le jeton est chiffré par le compte
    @{ ok = ($tkOk -and $af -notmatch 'rt_|at_' -and $af -match [regex]::Escape($EM)); actual = 'contrôle' } }

# C. Mes PC
T 'Liste des PC : ce PC marqué « ce PC »' '1 PC courant' { $r = (Api 'GET' '/api/account/pcs' $null).json; @{ ok = ($r.ok -and @($r.pcs).Count -eq 1 -and $r.pcs[0].current -and $r.pcs[0].name -eq 'Bureau' -and $r.pcs[0].version -eq $StonyVer); actual = "$(@($r.pcs).Count) / $($r.pcs[0].name)" } }
T 'Renommer : nom changé sur le serveur ; nom trop long refusé' 'Salon' { $id = (Api 'GET' '/api/account/pcs' $null).json.pcs[0].id; $r = (Api 'POST' '/api/account/rename' @{ id = $id; name = 'Salon' }).json; $bad = (Api 'POST' '/api/account/rename' @{ id = $id; name = ('x' * 41) }).json; $s = FakeState; @{ ok = ($r.ok -and -not $bad.ok -and @($s.links)[0].pc_name -eq 'Salon'); actual = @($s.links)[0].pc_name } }
T 'Un message envoyé depuis ce PC arrive dans le compte' 'user_id' { $null = Api 'POST' '/api/support/send' @{ subject = 'Imprimante'; message = 'Elle ne répond plus'; includeReport = $false }; $s = FakeState; $uid = @($s.accounts)[0].user_id; @{ ok = (@($s.tickets).Count -eq 1 -and @($s.tickets)[0].user_id -eq $uid); actual = "$(@($s.tickets).Count) message(s)" } }
T 'Après redémarrage de STONY AI : la session est renouvelée sans redemander de code' 'liste OK' { Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 2; try { $srv.Kill() } catch {}; StartHost; $r = (Api 'GET' '/api/account/pcs' $null).json; @{ ok = ($r.ok -and @($r.pcs).Count -eq 1); actual = "$($r.ok) $($r.text)" } }
T 'Télécharger mes données : fichier dans Téléchargements avec compte, PC et messages' 'fichier JSON' { $r = (Api 'POST' '/api/account/export' @{}).json; $f = Get-ChildItem -LiteralPath (Join-Path $hm 'Downloads') -Filter 'mon-compte-stony-ai-*.json' | Select-Object -First 1; $j = if ($f) { [IO.File]::ReadAllText($f.FullName) | ConvertFrom-Json } else { $null }; @{ ok = ($r.ok -and $j.account.email -eq $EM -and @($j.pcs).Count -eq 1 -and @($j.tickets).Count -eq 1 -and $j.tickets[0].message -match 'répond'); actual = $r.text } }
T 'Retirer ce PC : retiré du compte, rien effacé sur le PC ; puis « Ajouter ce PC »' 'retiré puis remis' { $id = (Api 'GET' '/api/account/pcs' $null).json.pcs[0].id; $r = (Api 'POST' '/api/account/unlink' @{ id = $id }).json; $s1 = @((FakeState).links).Count; $a = Acc; $l = (Api 'POST' '/api/account/link' @{ name = 'Bureau' }).json; $s2 = @((FakeState).links).Count; @{ ok = ($r.ok -and $s1 -eq 0 -and -not $a.linked -and $l.ok -and $s2 -eq 1); actual = "$s1 puis $s2" } }

# D. Déconnexion, suppression, compte désactivé
T 'Se déconnecter : jeton effacé du PC, PC toujours dans le compte' 'déconnecté' { $r = (Api 'POST' '/api/account/logout' @{}).json; $a = Acc; @{ ok = ($r.ok -and -not $a.signedIn -and -not (Test-Path -LiteralPath (Join-Path $tmp 'STONY AI\account-token.bin')) -and @((FakeState).links).Count -eq 1); actual = $r.text } }
T 'Supprimer le compte : refusé sans « SUPPRIMER »' 'refus' { $null = Login; $r = (Api 'POST' '/api/account/delete' @{ confirm = 'supprimer' }).json; @{ ok = (-not $r.ok -and @((FakeState).accounts).Count -eq 1); actual = $r.text } }
T 'Supprimer le compte : compte, PC liés et messages effacés du serveur ; STONY AI continue sans compte' 'tout effacé' { $r = (Api 'POST' '/api/account/delete' @{ confirm = 'SUPPRIMER' }).json; $s = FakeState; $a = Acc; @{ ok = ($r.ok -and @($s.accounts).Count -eq 0 -and @($s.links).Count -eq 0 -and @($s.tickets).Count -eq 0 -and -not $a.signedIn -and @($s.installs).Count -eq 1); actual = $r.text } }
T 'Compte désactivé par l''administrateur : déconnecté proprement avec un message clair' 'désactivé' { $null = Login; $uid = @((FakeState).accounts)[0].user_id; $null = Invoke-WebRequest -UseBasicParsing -Uri "$FS/api/v1/admin/users/disable" -Method Post -Headers (FakeOwner) -ContentType 'application/json' -Body (@{ user_id = $uid; disabled = $true } | ConvertTo-Json -Compress); $r = (Api 'GET' '/api/account/pcs' $null).json; $a = Acc; @{ ok = (-not $r.ok -and $r.text -match 'désactivé' -and -not $a.signedIn); actual = $r.text } }
T 'Effacer mes données envoyées retire aussi ce PC du compte' 'lien supprimé' { $null = Invoke-WebRequest -UseBasicParsing -Uri "$FS/api/v1/admin/users/disable" -Method Post -Headers (FakeOwner) -ContentType 'application/json' -Body (@{ user_id = @((FakeState).accounts | Where-Object { $_.email -eq $EM })[0].user_id; disabled = $false } | ConvertTo-Json -Compress); $null = Login; $before = @((FakeState).links).Count; $null = Api 'POST' '/api/telemetry/forget' @{}; $s = FakeState; $a = Acc; @{ ok = ($before -eq 1 -and @($s.links).Count -eq 0 -and -not $a.linked); actual = "$before puis $(@($s.links).Count)" } }

# E. Code, interface, documents
T 'Interface : carte « Compte STONY AI (facultatif) » dans Réglages, avant le choix des statistiques' 'acc-card' { $i1 = $html.IndexOf('id="acc-card"'); $i2 = $html.IndexOf('id="tel-card"'); @{ ok = ($i1 -gt 0 -and $i1 -lt $i2 -and ($html -match "if\(k==='set'\)\{loadTel\(\);loadAcc\(\)")); actual = "$i1 < $i2" } }
T 'Interface : chaque bloc masqué a sa règle CSS [hidden]' 'règles' { @{ ok = ($html.Contains('#acc-out-box[hidden],#acc-in-box[hidden],#acc-code-box[hidden],#acc-link[hidden]{display:none!important}')); actual = 'contrôle' } }
T 'Interface : noms de PC échappés (esc / jq), jamais insérés bruts' 'esc+jq' { $m = [regex]::Match($html, 'async function accPcs\(\).*?\n').Value; @{ ok = ($m.Contains("esc(x.name)") -and $m.Contains("esc(JSON.stringify([['accRename',String(x.id),String(x.name)]]))") -and $m -notmatch "\+x\.name\+"); actual = 'contrôle' } }
T 'Jeton du compte chiffré par Windows (DPAPI) hors tests' 'ProtectedData' { $f = [regex]::Match($srvTxt, 'function AccTokSet.*?\n.*?\n.*?\n').Value; @{ ok = ($f.Contains('ProtectedData]::Protect')); actual = 'contrôle' } }
T 'Serveur : comptes avec RLS, « admin » réservé à STONY_OWNER_EMAIL' 'migration + core' { $sq = [IO.File]::ReadAllText((Join-Path $root 'serveur\supabase\migrations\20261207000000_stony_comptes.sql')); $co = [IO.File]::ReadAllText((Join-Path $root 'serveur\supabase\functions\api\core.ts')); @{ ok = (([regex]::Matches($sq, 'enable row level security')).Count -eq 2 -and $sq -match 'from anon' -and $co.Contains("acc.role === 'support' ? 'support' : 'user'")); actual = 'contrôle' } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Confidentialité : compte, adresse e-mail, suppression expliqués' 'privacy' { $pv = [IO.File]::ReadAllText((Join-Path $root 'docs\privacy.html')); @{ ok = ($pv -match 'Compte STONY AI' -and $pv -match 'adresse e-mail' -and $pv -match 'Supprimer mon compte'); actual = 'contrôle' } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup).Count)" } }
T ('Version ' + $StonyVer + ' annoncée par le service') 'version>=1.7.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.7.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}; try { $fakeProc.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-170.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
