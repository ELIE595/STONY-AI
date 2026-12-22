# Tests 1.19.0 : Réparer (est-ce réglé ?), Confidentialité (ce que STONY AI garde, effacer par catégorie, effacement complet), Tâches automatiques (prochaine exécution, contrôle sécurité et fichiers), filtres.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1190.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1190-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

$sd0 = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd0 -Force | Out-Null
$repAt = (Get-Date).AddHours(-1).ToString('o')
(@{ at = $repAt; end = (Get-Date).ToString('o'); id = 'network_reset'; title = 'Réparer la connexion Internet'; state = 'done'; steps = @() } | ConvertTo-Json -Compress) | Set-Content -LiteralPath (Join-Path $sd0 'repairs.jsonl') -Encoding UTF8
$env:STONY_FAKE_SEC = '{"av":{"name":"Microsoft Defender","enabled":true,"rtp":true,"sigAge":1,"scanAge":2},"fw":[true,true,true],"bitlocker":1,"uac":{"lua":1,"consent":5},"rdp":1,"smb1":false,"guest":false,"admin":false,"hotfixDays":20,"secureboot":1}'
$fdk = Join-Path $tmp 'Bureau'; New-Item -ItemType Directory -Path $fdk -Force | Out-Null; [IO.File]::WriteAllBytes((Join-Path $fdk 'cv.pdf'), [byte[]]::new(2048))
$env:STONY_FAKE_SAFE_DIRS = "desktop=$fdk"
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
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content

$fb = (Api 'POST' '/api/repairs/feedback' @{ at = $repAt; id = 'network_reset'; fixed = $false; lang = 'fr' })
T 'Réparer : « pas réglé » est noté et la suite est proposée (fiches liées)' 'fiches réseau' { $ids = @($fb.json.next.sheets | ForEach-Object id); @{ ok = ($fb.code -eq 200 -and $fb.json.stats.notFixed -eq 1 -and $ids.Count -ge 1 -and $ids.Count -le 3 -and ($ids -join ',') -match 'net-'); actual = "$($fb.code) : $($ids -join ',')" } }
T 'Réparer : la suite ne repropose pas la même réparation' 'autres outils' { $tl = @($fb.json.next.tools); @{ ok = ($tl -notcontains 'repair:network_reset'); actual = ($tl -join ',') } }
$rs = (Api 'GET' '/api/repairs' $null).json
T 'Réparer : la réponse est rattachée à la réparation dans l''historique' 'feedback' { $h0 = @($rs.history | Where-Object { $_.id -eq 'network_reset' })[0]; $v = $h0.fb; @{ ok = ($v -eq $false -and $rs.stats.network_reset.notFixed -eq 1); actual = "fb=$v" } }
$fb2 = (Api 'POST' '/api/repairs/feedback' @{ at = $repAt; id = 'network_reset'; fixed = $true })
T 'Réparer : on peut changer d''avis (la dernière réponse compte)' 'réglé 1, pas réglé 0' { @{ ok = ($fb2.json.stats.fixed -eq 1 -and $fb2.json.stats.notFixed -eq 0 -and -not $fb2.json.next); actual = "fixed=$($fb2.json.stats.fixed) notFixed=$($fb2.json.stats.notFixed)" } }
T 'Réparer : réparation inconnue ou absente de l''historique → refus (400)' '400 x2' { $a = Api 'POST' '/api/repairs/feedback' @{ at = $repAt; id = 'inconnue'; fixed = $true }; $b = Api 'POST' '/api/repairs/feedback' @{ at = '2001-01-01'; id = 'network_reset'; fixed = $true }; @{ ok = ($a.code -eq 400 -and $b.code -eq 400); actual = "$($a.code) $($b.code)" } }

$null = Api 'POST' '/api/assist/follow' @{ q = 'ça marche'; lang = 'fr'; lastKb = 'audio-no-sound' }
$null = Api 'GET' '/api/security/score' $null
$inv = (Api 'GET' '/api/privacy/inventory' $null).json
$ik = @{}; foreach ($x in $inv.items) { $ik[[string]$x.id] = $x }
T 'Confidentialité : 11 catégories décrites (français et anglais)' '9' { $bad = @($inv.items | Where-Object { -not $_.fr -or -not $_.en -or -not $_.dfr -or -not $_.den }); @{ ok = (@($inv.items).Count -ge 11 -and $bad.Count -eq 0); actual = "$(@($inv.items).Count) ; incomplètes $($bad.Count)" } }
T 'Confidentialité : ce qui existe est compté (réussites, sécurité, réparations)' 'fichiers présents' { @{ ok = ($ik['guide'].files -eq 1 -and $ik['sechist'].files -eq 1 -and $ik['repairfb'].files -eq 1 -and $ik['guide'].bytes -gt 0); actual = "guide=$($ik['guide'].files) sec=$($ik['sechist'].files) rep=$($ik['repairfb'].files)" } }
T 'Confidentialité : effacer sans confirmation → refusé' '400' { $r = Api 'POST' '/api/privacy/forget' @{ item = 'guide' }; @{ ok = ($r.code -eq 400 -and (Test-Path (Join-Path $sd 'guide-stats.json'))); actual = "$($r.code)" } }
T 'Confidentialité : catégorie inconnue ou chemin détourné → refusé' '400' { $r = Api 'POST' '/api/privacy/forget' @{ item = '..\settings'; confirm = $true }; @{ ok = ($r.code -eq 400 -and (Test-Path (Join-Path $sd 'sec-history.jsonl'))); actual = "$($r.code)" } }
$fg = (Api 'POST' '/api/privacy/forget' @{ item = 'guide'; confirm = $true }).json
T 'Confidentialité : effacer « ce qui a réglé vos problèmes » → effacé et vérifié' 'allGone' { $s2 = (Api 'GET' '/api/assist/solved' $null).json; @{ ok = ($fg.ok -and $fg.allGone -and -not (Test-Path (Join-Path $sd 'guide-stats.json')) -and @($s2.items).Count -eq 0); actual = "allGone=$($fg.allGone) restants=$(@($s2.items).Count)" } }
T 'Confidentialité : les autres catégories ne sont pas touchées' 'sec-history' { @{ ok = ((Test-Path (Join-Path $sd 'sec-history.jsonl')) -and (Test-Path (Join-Path $sd 'repair-feedback.jsonl'))); actual = 'ok' } }
T 'Confidentialité : l''effacement complet couvre aussi l''historique des mesures et les nouveaux fichiers' 'liste' { $n = ([regex]::Matches($srvTxt, "'health-scores\.jsonl', 'daily-metrics\.jsonl', 'guide-stats\.json', 'sec-history\.jsonl', 'repair-feedback\.jsonl', 'ports-snapshot\.json'")).Count; @{ ok = ($n -eq 2); actual = "$n listes" } }

$rt = Api 'POST' '/api/routines' @{ action = 'save'; routine = @{ name = 'Contrôle test'; trigger = @{ type = 'weekly'; time = '10:00'; days = @(1, 2, 3, 4, 5, 6, 7) }; actions = @(@{ type = 'security' }, @{ type = 'files' }) } }
T 'Tâches : une routine « sécurité + fichiers » est acceptée' 'ok' { @{ ok = ($rt.code -eq 200 -and $rt.json.ok); actual = "$($rt.code) $($rt.text.Substring(0, [math]::Min(120, $rt.text.Length)))" } }
$rid = [string]$rt.json.routine.id
$st = (Api 'GET' '/api/routines' $null).json
T 'Tâches : chaque routine affiche sa prochaine exécution' 'next' { $x = @($st.items | Where-Object id -eq $rid)[0]; $nx = $null; try { $nx = [datetime]$x.next } catch {}; @{ ok = ($nx -and $nx -gt (Get-Date).AddHours(-2) -and $nx -lt (Get-Date).AddDays(1.1) -and $nx.Hour -eq 10); actual = [string]$x.next } }
T 'Tâches : modèle « Contrôle du lundi » proposé' 'modèle' { @{ ok = (@($st.templates | Where-Object name -eq 'Contrôle du lundi').Count -eq 1); actual = (@($st.templates | ForEach-Object name) -join ', ') } }
$run = Api 'POST' '/api/routines' @{ action = 'run'; id = $rid }
$st2 = (Api 'GET' '/api/routines' $null).json; $x2 = @($st2.items | Where-Object id -eq $rid)[0]
T 'Tâches : la routine vérifie la sécurité et les fichiers, et dit ce qui n''est pas sauvegardé' 'Sécurité + Bureau' { $t = [string]$x2.lastResult; @{ ok = ($t -match 'Sécurité : \d+/100' -and $t -match 'pas sauvegardé : Bureau'); actual = $t } }
T 'Tâches : une routine d''intervalle ne tourne pas la nuit' 'entre 8 h et 22 h' { @{ ok = ($srvTxt -match "if \(\`$t\.Hour -lt 8\) \{ \`$t = \`$t\.Date\.AddHours\(8\) \}"); actual = 'ok' } }

T 'Interface : réparation « est-ce réglé ? », inventaire, prochaine exécution, filtres' 'présents' { @{ ok = ($html -match 'function repFbHtml' -and $html -match 'id="inv-card"' -and $html -match 'function rtNextHtml' -and $html -match 'id="rep-filter"' -and $html -match 'id="set-filter"' -and $html -match 'Confirmer l.effacement'); actual = 'ok' } }
T 'Interface : nouveaux textes traduits (es, ar, sw)' 'traduits' { $miss = @(foreach ($k in 'Le problème est-il réglé ?', 'Ce que STONY AI garde sur ce PC', 'Effacer', 'Prochaine fois :', 'Ce qui a réglé vos problèmes', 'Vérifier la sécurité (me prévenir si ça se dégrade)') { foreach ($n in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $n={"); $j = $html.IndexOf('"' + $k + '":', $i); if ($j -lt 0 -or $j -gt $html.IndexOf('};', $i)) { "$n/$k" } } }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ', ')" } }
T 'Windows PowerShell 5.1 : aucun index à virgule dans un appel de méthode (STONY AI ne démarrait pas)' '0' { $tk = $null; $er = $null; $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$tk, [ref]$er); $bad = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.IndexExpressionAst] -and $n.Index -is [System.Management.Automation.Language.ArrayLiteralAst] }, $true)); @{ ok = ($bad.Count -eq 0 -and $er.Count -eq 0); actual = "$($bad.Count) index, $($er.Count) erreurs" } }
T 'Windows PowerShell 5.1 : aucun opérateur réservé à PowerShell 7 (?? ?. && || ternaire)' '0' { $tk = $null; $er = $null; [void][System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$tk, [ref]$er); $k = 'QuestionQuestion', 'QuestionQuestionEquals', 'AndAnd', 'OrOr', 'QuestionMark', 'QuestionDot', 'QuestionLBracket'; $bad = @($tk | Where-Object { $k -contains [string]$_.Kind }); @{ ok = ($bad.Count -eq 0); actual = "$($bad.Count)" } }
$wc = [regex]::Match($srvTxt, "(?s)\`$StonyWinCode = @'\r?\n(.*?)\r?\n'@").Groups[1].Value
T 'Une seule fenêtre : clic sur une notification ou sur l''icône → la fenêtre ouverte revient devant' 'StonyFocus d''abord' { $i = $srvTxt.IndexOf('$openAction = {'); $l = $srvTxt.Substring($i, $srvTxt.IndexOf("`n", $i) - $i); @{ ok = ($l -match 'StonyFocus' -and $l.IndexOf('StonyFocus') -lt $l.IndexOf('StonyOpenWindow') -and $srvTxt -match '\$S\.WinCode = \$StonyWinCode'); actual = 'ok' } }
T 'Une seule fenêtre : relancer l''app propose de fermer l''ancienne fenêtre (Non par défaut = revenir à la fenêtre ouverte)' 'dialogue' { @{ ok = ($srvTxt -match 'if \(\$Gui\) \{ \$again = StonyAskReopen \}' -and $srvTxt -match "'YesNo', 'Question', 'Button2'" -and $srvTxt -match 'StonyCloseWindows\) \} catch \{[^\n]*?\}; StonyOpenWindow \$openUrl \} else \{ try \{ \[void\]\(StonyFocus\)'); actual = 'ok' } }
T 'Une seule fenêtre : seules les fenêtres de l''application STONY AI sont visées (pas les onglets d''un navigateur)' 'filtre' { @{ ok = ($wc -match "'Chrome_WidgetWin_1'" -and $wc -match "StartsWith\('STONY AI'\) -and \`$t -notmatch 'Edge" -and $wc -match '0x0010'); actual = "$($wc.Length) caractères" } }
T 'Une seule fenêtre : le code se charge sans erreur et ne trouve rien hors de Windows' '0 fenêtre' { $n = -1; try { . ([scriptblock]::Create($wc)); $n = @(StonyWindows).Count } catch { $n = "erreur $($_.Exception.Message)" }; @{ ok = ($wc.Length -gt 1000 -and $n -eq 0); actual = "$n" } }
$rpTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyRepair.ps1'))
T 'Store (1.20.0) : les réglages HKCU ouvrent les Paramètres Windows au lieu d''être écrits dans la copie privée du paquet' '7 réglages' { $n = ([regex]::Match($srvTxt, '\$PkgRegOpen = @\{([^}]*)\}').Groups[1].Value -split ';').Count; @{ ok = ($n -ge 7 -and $srvTxt -match "if \(PkgRegBlocked \`$id\) \{ Start-Process \`$PkgRegOpen\[\`$id\]" -and $srvTxt -match "-not \(PkgRegBlocked 'gamemode'\)" -and $srvTxt -match "if \(PkgRegBlocked 'proxy'\)"); actual = "$n" } }
T 'Store (1.20.0) : le module de réparation lit la demande et écrit le résultat dans le dossier du paquet' 'LocalCache' { @{ ok = ($rpTxt -match 'LocalCache\\Roaming\\STONY AI' -and $rpTxt -match "\`$reqF = Join-Path \`$PkgData 'repair-request.json'" -and $rpTxt -match '\$Out = Join-Path \$PkgData'); actual = 'ok' } }
$pg = Api 'POST' '/api/privacy/purge' @{}
T 'Confidentialité : effacement complet vérifié, y compris les journaux de sécurité et de réparations' 'allGone' { @{ ok = ($pg.json.ok -and $pg.json.allGone -and -not (Test-Path (Join-Path $sd 'sec-history.jsonl')) -and -not (Test-Path (Join-Path $sd 'repair-feedback.jsonl'))); actual = "allGone=$($pg.json.allGone)" } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.20.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.20.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1190.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
