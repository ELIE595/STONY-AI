# Tests 1.5.0 : sécurité (audit du 06/12/2026) — jeton hors de la page, module de réparation protégé, Agent PC prudent, CSP, échappement, signature et chaîne GitHub.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-150.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-150-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$env:STONY_FAKE_OLDPC = (@{ media = 'HDD'; bus = 'SATA'; diskName = 'WDC WD5000'; ramGb = 4; slots = 2; usedSlots = 1; maxRamGb = 16; cpu = 'Intel Core i3-2120'; cores = 2; logical = 2; osName = 'Microsoft Windows 10 Famille'; build = 19045; bootSec = 145; boots = @(@{ at = '2026-12-01T08:00:00'; sec = 150 }, @{ at = '2026-12-02T08:00:00'; sec = 140 }); bootLog = $true; startupCount = 14; freePct = 8; freeGb = 9; diskHealth = 'ok'; tempMax = 84; uptimeDays = 9; crashes30 = 3 } | ConvertTo-Json -Compress -Depth 4)
$env:STONY_FAKE_UPDCHK = (@{ wu = @('Mise à jour cumulative 2026-12', 'Définitions Microsoft Defender'); sw = @('Google Chrome', 'VLC media player', '7-Zip') } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WINTHEME = '{"dark":true,"accent":"#0078d4","highContrast":false}'
$env:STONY_FAKE_AIHW = '{"ramGb":8,"freeRamGb":3.1,"cores":4,"gpu":"Intel HD Graphics 620","vramGb":1,"diskFreeGb":40}'
$env:STONY_FAKE_OLLAMA = '{"installed":true,"online":true,"models":["llama3.2:1b"],"tps":4.2}'
$env:STONY_FAKE_LLM = '1'
$env:STONY_TEST_NO_PAGE_TOKEN = '1'; $env:STONY_REPAIR_PF = (Join-Path $tmp 'PF\STONY AI\Repair')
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

$html = ''; $hdr = $null; try { $r0 = Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20; $html = [string]$r0.Content; $hdr = $r0.Headers } catch {}
$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$repTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyRepair.ps1'))
$pf = $env:STONY_REPAIR_PF
function Helper { (Api 'GET' '/api/repair/helper' $null).json }
function Risk2($tool, $a) { (Api 'POST' '/api/test/uirisk' @{ tool = $tool; args = $a }).json }

# A. Jeton
T 'Jeton : la page / ne contient plus le jeton' 'TOKEN vide' { @{ ok = ($html.Contains('const TOKEN=""||stonyKey()') -and -not ($html -match 'const TOKEN="[a-f0-9]{32}"') -and -not $html.Contains($script:T)); actual = $(if ($html.Contains($script:T)) { 'jeton présent !' } else { 'absent' }) } }
T 'Jeton : rangé dans session.token du dossier du compte' 'fichier = jeton du service' { $tk = ([IO.File]::ReadAllText((Join-Path $tmp 'STONY AI\session.token'))).Trim(); @{ ok = ($tk -match '^[a-f0-9]{32}$' -and $tk -eq $script:T); actual = $tk.Length } }
T 'Jeton : le service répond avec le jeton du fichier' '200' { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.code -eq 200 -and $r.json.version); actual = $r.code } }
T 'Jeton : refus sans jeton' '403' { try { $null = Invoke-WebRequest -UseBasicParsing -Uri "$U/api/health" -TimeoutSec 10; $c = 200 } catch { $c = [int]$_.Exception.Response.StatusCode }; @{ ok = ($c -eq 403); actual = $c } }
T 'Jeton : refus avec un faux jeton' '403' { try { $null = Invoke-WebRequest -UseBasicParsing -Uri "$U/api/health" -Headers @{ 'X-Stony-Token' = ('0' * 32) } -TimeoutSec 10; $c = 200 } catch { $c = [int]$_.Exception.Response.StatusCode }; @{ ok = ($c -eq 403); actual = $c } }
T 'Jeton : la fenêtre est ouverte avec #t= (démarrage, icône, deuxième lancement)' '3 endroits' { $n = ([regex]::Matches($srvTxt, "#t=")).Count; @{ ok = ($n -ge 3 -and $srvTxt.Contains("'session.token'")); actual = "$n occurrence(s)" } }
T 'Jeton : l''interface lit #t=, le garde pour la fenêtre et l''efface de l''adresse' 'lecture + effacement' { @{ ok = ($html.Contains("location.hash.match(") -and $html.Contains("sessionStorage.setItem('stony-tk'") -and $html.Contains('history.replaceState(null')); actual = 'contrôle' } }
T 'Jeton : message clair si la fenêtre n''a pas de clé' 'bandeau' { @{ ok = ($html.Contains("b.id='no-token'") -and $html.Contains("n’a pas reçu sa clé d’accès")); actual = 'contrôle' } }
T 'Jeton : fichier effacé à l''arrêt du service' 'Remove-Item session.token' { @{ ok = ($srvTxt.Contains("Remove-Item -LiteralPath (Join-Path `$Data 'session.token')")); actual = 'contrôle' } }
T 'Jeton : installateur et testeur Store lisent session.token' '2 fichiers' { $i = [IO.File]::ReadAllText((Join-Path $root 'Install-STONY-AI.ps1')); $s = [IO.File]::ReadAllText((Join-Path $root 'Store\Tester-Paquet.ps1')); @{ ok = ($i.Contains('session.token') -and $s.Contains('session.token')); actual = 'contrôle' } }
T 'Jeton : la page reste injectée seulement pour les autres suites de tests' 'TestMode seulement' { @{ ok = ($srvTxt.Contains("`$(if (`$S.TestMode -and `$env:STONY_TEST_NO_PAGE_TOKEN -ne '1') { `$S.Token } else { '' })")); actual = 'contrôle' } }

# B. En-têtes et échappement
T 'CSP : la page interdit scripts, images et requêtes vers un autre site' 'en-tête présent' { $c = [string]$hdr['Content-Security-Policy']; @{ ok = ($c -match "default-src 'self'" -and $c -match "connect-src 'self'" -and $c -match "object-src 'none'" -and $c -match "frame-ancestors 'none'"); actual = $c.Substring(0, [math]::Min(60, $c.Length)) } }
T 'CSP : aussi sur les réponses de l''API' 'en-tête présent' { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U/api/health" -Headers @{ 'X-Stony-Token' = $script:T } -TimeoutSec 10; @{ ok = ([string]$r.Headers['Content-Security-Policy'] -match "default-src 'self'"); actual = 'contrôle' } }
T 'Échappement : esc() neutralise aussi l''apostrophe' '&#39;' { @{ ok = ($html.Contains("""'"":'&#39;'") -and $html.Contains('const jq=s=>esc(JSON.stringify(')); actual = 'contrôle' } }
T 'Échappement : plus aucune valeur entre apostrophes dans un onclick' '0' { $n = ([regex]::Matches($html, "on(?:click|change|input)=""[^""]*'\$\{esc\(")).Count; @{ ok = ($n -eq 0); actual = $n } }
T 'Échappement : valeurs des boutons passées par jq()' '≥ 30' { $n = ([regex]::Matches($html, 'data-c=(?:"\$\{|"''\+|\\"''\+)esc\(JSON\.stringify\(')).Count; @{ ok = ($n -ge 30); actual = $n } }

# C. Module de réparation protégé
T 'Réparations : sans copie protégée, installation demandée' 'needs-install' { $h = Helper; @{ ok = ($h.mode -eq 'needs-install'); actual = $h.mode } }
T 'Réparations : la commande copie dans le dossier protégé puis lance cette copie' 'Copy-Item + PF' { $h = Helper; @{ ok = ($h.args -match 'Copy-Item' -and $h.args.Contains($pf) -and $h.args -match '-Id dns_flush' -and $h.args -match '-Restore' -and $h.args -match 'version\.txt'); actual = $h.args.Substring(0, [math]::Min(90, $h.args.Length)) } }
New-Item -ItemType Directory -Path $pf -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'StonyRepair.ps1') -Destination (Join-Path $pf 'StonyRepair.ps1'); Copy-Item -LiteralPath (Join-Path $root 'StonyAI.ps1') -Destination (Join-Path $pf 'StonyAI.ps1'); Set-Content -LiteralPath (Join-Path $pf 'version.txt') -Value $StonyVer -Encoding ASCII
T 'Réparations : copie identique → lancée depuis le dossier protégé, sans recopie' 'installed, pas de Copy-Item' { $h = Helper; @{ ok = ($h.mode -eq 'installed' -and $h.args -notmatch 'Copy-Item' -and $h.args.Contains((Join-Path $pf 'StonyRepair.ps1'))); actual = "$($h.mode)" } }
T 'Réparations : la copie protégée lit sa propre liste' 'code 4 (inconnue)' { $o = Join-Path $tmp 'STONY AI\repair-nope-abc123.json'; $p0 = Start-Process -FilePath $exe -ArgumentList @('-NoProfile', '-File', ('"' + (Join-Path $pf 'StonyRepair.ps1') + '"'), '-Id', 'nope', '-Out', ('"' + $o + '"')) -PassThru -Wait -NoNewWindow -RedirectStandardError (Join-Path $tmp 'rep-err.txt'); @{ ok = ($p0.ExitCode -eq 4); actual = $p0.ExitCode } }
Set-Content -LiteralPath (Join-Path $pf 'StonyAI.ps1') -Value '# ancienne version' -Encoding UTF8; Set-Content -LiteralPath (Join-Path $pf 'version.txt') -Value '1.4.0' -Encoding ASCII
T 'Réparations : après une mise à jour, recopie proposée' 'needs-update' { $h = Helper; @{ ok = ($h.mode -eq 'needs-update' -and $h.args -match 'Copy-Item'); actual = $h.mode } }
Set-Content -LiteralPath (Join-Path $pf 'version.txt') -Value $StonyVer -Encoding ASCII
T 'Réparations : fichiers modifiés sans nouvelle version → bloqué' 'modified, refus' { $h = Helper; @{ ok = ($h.mode -eq 'modified' -and $h.args -match '^refusé' -and $h.text -match 'bloquées'); actual = "$($h.mode) / $($h.args)" } }
T 'Réparations : la désinstallation retire le dossier protégé (avec autorisation)' 'Program Files' { $u = [IO.File]::ReadAllText((Join-Path $root 'Uninstall-STONY-AI.ps1')); @{ ok = ($u.Contains("Join-Path ([string]`$env:ProgramFiles) 'STONY AI'") -and $u -match 'RunAs'); actual = 'contrôle' } }
T 'Réparations : plus de lancement depuis le dossier du compte' 'RepairElevArgs' { @{ ok = ($srvTxt.Contains('$argLine = RepairElevArgs $id $out') -and -not $srvTxt.Contains("`$helper = Join-Path `$S.Root 'StonyRepair.ps1'; if")); actual = 'contrôle' } }

# D. Agent PC
T 'Agent PC : toute saisie de texte demande votre accord' 'niveau 3' { $r = Risk2 'ui_type' @{ windowTitle = 'Bloc-notes'; selector = 'Texte'; text = 'bonjour' }; @{ ok = ($r.level -eq 3); actual = "$($r.level) $($r.confirm)" } }
T 'Agent PC : « Partager » demande votre accord' 'niveau 3' { $r = Risk2 'ui_click' @{ windowTitle = 'Edge'; selector = 'Partager'; controlType = 'Button' }; @{ ok = ($r.level -eq 3); actual = $r.level } }
T 'Agent PC : « Répondre », « Exécuter », « Suivant » demandent votre accord' '3 × niveau 3' { $l = @('Répondre', 'Exécuter', 'Suivant', 'Run', 'Forward') | ForEach-Object { (Risk2 'ui_click' @{ windowTitle = 'X'; selector = $_; controlType = 'Button' }).level }; @{ ok = (@($l | Where-Object { $_ -ne 3 }).Count -eq 0); actual = ($l -join ',') } }
T 'Agent PC : « Rechercher », « Annuler », un onglet passent sans demander' 'niveau < 3' { $a = (Risk2 'ui_click' @{ windowTitle = 'X'; selector = 'Rechercher'; controlType = 'Button' }).level; $b = (Risk2 'ui_click' @{ windowTitle = 'X'; selector = 'Annuler'; controlType = 'Button' }).level; $c = (Risk2 'ui_click' @{ windowTitle = 'X'; selector = 'Mise en page'; controlType = 'TabItem' }).level; @{ ok = ($a -lt 3 -and $b -lt 3 -and $c -lt 3); actual = "$a,$b,$c" } }
T 'Agent PC : « Envoyer » reste bloqué comme avant' 'niveau 3' { $r = Risk2 'ui_click' @{ windowTitle = 'Mail'; selector = 'Envoyer'; controlType = 'Button' }; @{ ok = ($r.level -eq 3); actual = $r.level } }
T 'Agent PC : la touche Entrée et Alt+F4 sont reconnues comme sensibles (bug $args corrigé)' 'niveau 3' { $a = (Risk2 'ui_key' @{ windowTitle = 'X'; key = 'ENTER' }).level; $b = (Risk2 'ui_key' @{ windowTitle = 'X'; key = 'ALT+F4' }).level; @{ ok = ($a -eq 3 -and $b -eq 3); actual = "$a,$b" } }
T 'Agent PC : Tab et flèches passent sans demander' 'niveau < 3' { $a = (Risk2 'ui_key' @{ windowTitle = 'X'; key = 'TAB' }).level; $b = (Risk2 'ui_key' @{ windowTitle = 'X'; key = 'DOWN' }).level; @{ ok = ($a -lt 3 -and $b -lt 3); actual = "$a,$b" } }
T 'Agent PC : plus aucun paramètre nommé $args' 'UiRisk($tool, $ua)' { @{ ok = ($srvTxt.Contains('function UiRisk($tool, $ua)') -and -not ($srvTxt -match 'function \w+\([^)]*\$args\b')); actual = 'contrôle' } }
T 'Agent PC : autre fenêtre ou lien non demandé → accord demandé' 'règles présentes' { @{ ok = ($srvTxt.Contains("`$pol.confirm = 'Autre fenêtre : '") -and $srvTxt.Contains("`$pol.confirm = 'Lien non cité dans votre tâche'")); actual = 'contrôle' } }
T 'Agent PC : la route de test n''existe qu''en mode test' 'garde TestMode' { @{ ok = ($srvTxt.Contains("'/api/test/uirisk' { if (-not `$S.TestMode) { Send @{ error = 'inconnu' } 404 }")); actual = 'contrôle' } }
T 'Agent PC : la fenêtre de confirmation explique pourquoi' 's.confirm' { @{ ok = ($html.Contains("`${s.confirm?s.confirm+' · ':''}") -and $html.Contains('Votre accord est demandé avant cette action')); actual = 'contrôle' } }

# E. Signature, dépôt et chaîne automatique
T '.gitignore : certificats, clés et données exclus' '*.pfx, .env, session.token' { $g = [IO.File]::ReadAllText((Join-Path $root '.gitignore')); @{ ok = ($g -match '\*\.pfx' -and $g -match '\.env' -and $g -match 'session\.token' -and $g -match 'xai-provider-key\.bin'); actual = 'contrôle' } }
T 'Signature : script prêt, inactif sans certificat, liste fermée de fichiers' 'Signer-STONY-AI.ps1' { $s = [IO.File]::ReadAllText((Join-Path $root 'Outils\Signer-STONY-AI.ps1')); @{ ok = ($s -match 'Set-AuthenticodeSignature' -and $s -match "'StonyRepair\.ps1'" -and $s -match 'Aucun certificat de signature fourni' -and $s -match 'TimestampServer'); actual = 'contrôle' } }
T 'Chaîne GitHub : toutes les suites sous Windows, paquet construit, signature si secret' 'workflow' { $w = [IO.File]::ReadAllText((Join-Path $root '.github\workflows\tests.yml')); @{ ok = ($w -match 'windows-latest' -and $w -match 'Run-All\.ps1' -and $w -match 'Construire-Paquet\.ps1' -and $w -match 'SIGN_PFX_BASE64'); actual = 'contrôle' } }
T 'Paquet : le script de construction exclut secrets et résultats' 'exclusions' { $s = [IO.File]::ReadAllText((Join-Path $root 'Outils\Construire-Paquet.ps1')); @{ ok = ($s -match "'\.pfx'" -and $s -match 'resultats-\*\.json' -and $s -match 'session\.token' -and $s -match 'SHA256'); actual = 'contrôle' } }

# F. Langues et version
T 'Langues : dictionnaires toujours complets' 'même nombre partout' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Langues : nouveaux messages 1.5.0 traduits' 'es, ar, sw, en' { @{ ok = ($html.Contains('"Bouton hors de la liste sûre":"Botón fuera de la lista segura"') -and $html.Contains('"Bouton hors de la liste sûre":"Button outside the safe list"') -and $html.Contains('Moduli ya marekebisho inayolindwa')); actual = 'contrôle' } }
T 'Code : aucune ligne de plus de 1000 caractères' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; @{ ok = ($n -eq 0); actual = $n } }
T 'Code : aucune fonction du service définie deux fois' 'aucun doublon' { $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' } | ForEach-Object { $_.Name }); @{ ok = ($dup.Count -eq 0); actual = "doublons : $($dup -join ', ')" } }
T ('Version ' + $StonyVer + ' annoncée par le service') 'version>=1.5.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.5.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-150.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
