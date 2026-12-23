# Tests 1.15.0 : assistant en profondeur (suivi de conversation, dépannage guidé, question de précision, mémoire de ce PC).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1150.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1150-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd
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
function Fk($q, $lang = 'fr') { [string](Api 'POST' '/api/assist/follow' @{ q = $q; lang = $lang }).json.kind }
$cases = @(
  @('ça marche pas', 'fail'), @('Ça ne marche toujours pas.', 'fail'), @('toujours pareil', 'fail'), @('non, rien n''a changé', 'fail'), @('ça n''a pas marché', 'fail'), @('pas mieux', 'fail'),
  @('still not working', 'fail'), @('it didn''t work', 'fail'), @('sigue igual', 'fail'), @('no funciona', 'fail'), @('bado haifanyi kazi', 'fail'), @([regex]::Unescape('لم ينجح'), 'fail'),
  @('autre chose ?', 'more'), @('une autre solution', 'more'), @('something else', 'more'), @('otra solución', 'more'), @('suluhisho lingine', 'more'),
  @('et après ?', 'next'), @('étape suivante', 'next'), @('c''est fait', 'next'), @('next step', 'next'), @('siguiente', 'next'), @('kisha', 'next'), @([regex]::Unescape('التالي'), 'next'),
  @('ça marche !', 'ok'), @('c''est réglé, merci', 'ok'), @('ça remarche', 'ok'), @('problème résolu', 'ok'), @('it works now', 'ok'), @('fixed', 'ok'), @('ya funciona', 'ok'), @('imefanya kazi', 'ok'), @([regex]::Unescape('تم الحل'), 'ok'))
$neg = @('ma souris ne marche pas', 'l''imprimante ne fonctionne pas', 'merci', 'pas de son', 'le wifi ne marche pas depuis hier', 'my keyboard does not work', 'el wifi no funciona', 'ok', 'bonjour', 'le pc est lent toujours')
$fres = @(foreach ($c in $cases) { $g = Fk $c[0]; [pscustomobject]@{ q = $c[0]; want = $c[1]; got = $g; ok = ($g -eq $c[1]) } })
$nres = @(foreach ($q in $neg) { $g = Fk $q; [pscustomobject]@{ q = $q; got = $g; ok = (-not $g) } })

T "Suivi : « ça marche pas », « et après ? », « c'est réglé »… compris en 5 langues ($($cases.Count) phrases)" 'toutes' { $bad = @($fres | Where-Object { -not $_.ok }); @{ ok = ($bad.Count -eq 0); actual = "$($fres.Count - $bad.Count) / $($fres.Count) ; ratées : $(($bad | ForEach-Object { $_.q + ' → ' + $_.got }) -join ' ; ')" } }
T 'Suivi : une nouvelle panne (« ma souris ne marche pas ») n''est pas prise pour une réponse' 'aucune' { $bad = @($nres | Where-Object { -not $_.ok }); @{ ok = ($bad.Count -eq 0); actual = "$($bad.Count) : $(($bad | ForEach-Object { $_.q + ' → ' + $_.got }) -join ' ; ')" } }
T 'Suivi : sans fiche en cours, STONY AI demande de quel problème on parle' 'noContext' { $d = (Api 'POST' '/api/assist/follow' @{ q = 'ça marche pas'; lang = 'fr' }).json; @{ ok = ($d.kind -eq 'fail' -and $d.noContext); actual = "$($d.kind) $($d.noContext)" } }

$f1 = (Api 'POST' '/api/assist/follow' @{ q = 'ça ne marche toujours pas'; lang = 'fr'; lastKb = 'audio-no-sound'; prevQ = 'pas de son sur mon pc'; step = 4 }).json
T 'Suivi : « ça ne marche pas » après la fiche son → autres pistes, sans répéter la même fiche' '1 à 3 pistes' { $ids = @($f1.alts | ForEach-Object id); @{ ok = ($f1.kind -eq 'fail' -and $ids.Count -ge 1 -and $ids.Count -le 3 -and $ids -notcontains 'audio-no-sound' -and @($ids | Select-Object -Unique).Count -eq $ids.Count); actual = "$($f1.kind) : $($ids -join ', ')" } }
T 'Suivi : les outils de la fiche sont reproposés et l''échec est compté' 'outils + 1 échec' { @{ ok = (@($f1.tools).Count -ge 1 -and $f1.history.unsolved -ge 1); actual = "outils $(@($f1.tools) -join ',') ; échecs $($f1.history.unsolved)" } }
$f2 = (Api 'POST' '/api/assist/follow' @{ q = 'ça marche, merci !'; lang = 'fr'; lastKb = 'audio-no-sound'; prevQ = 'pas de son sur mon pc'; step = 3 }).json
T 'Suivi : « ça marche, merci » note la réussite sur ce PC' 'solved = 1' { @{ ok = ($f2.kind -eq 'ok' -and $f2.history.solved -eq 1 -and $f2.history.lastSolved); actual = "$($f2.kind) solved=$($f2.history.solved) $($f2.history.lastSolved)" } }
T 'Mémoire de ce PC : la recherche signale que cette fiche a déjà réglé le problème ici' 'history.solved' { $d = (Api 'POST' '/api/kb/search' @{ q = 'pas de son sur mon pc'; lang = 'fr' }).json; @{ ok = ($d.items[0].id -eq 'audio-no-sound' -and $d.history.solved -ge 1); actual = "$($d.items[0].id) solved=$($d.history.solved)" } }
T 'Mémoire de ce PC : liste « ce qui a déjà marché »' 'audio-no-sound' { $d = (Api 'GET' '/api/assist/solved' $null).json; @{ ok = (@($d.items | Where-Object id -eq 'audio-no-sound').Count -eq 1); actual = "$(@($d.items).Count) : $((@($d.items) | ForEach-Object id) -join ',')" } }
T 'Confidentialité : le fichier de suivi ne garde que des numéros de fiche, des compteurs et des dates' 'aucun texte' { $gf = Join-Path $sd 'guide-stats.json'; $t = $(if (Test-Path $gf) { [IO.File]::ReadAllText($gf) } else { '' }); @{ ok = ($t -match 'audio-no-sound' -and $t -notmatch 'marche|merci|pas de son'); actual = "$($t.Length) caractères" } }

$g1 = Api 'GET' '/api/assist/guide?id=net-wifi-no-internet&lang=fr' $null
T 'Guide pas à pas : la fiche arrive avec toutes ses étapes et 3 fiches voisines' 'étapes + 3 voisines' { $j = $g1.json; $rel = @($j.related | ForEach-Object id); @{ ok = ($g1.code -eq 200 -and $j.total -ge 3 -and $j.total -eq @($j.sheet.steps).Count -and $rel.Count -eq 3 -and $rel -notcontains 'net-wifi-no-internet'); actual = "$($j.total) étapes ; voisines : $($rel -join ', ')" } }
T 'Guide pas à pas : dans la langue choisie (es, ar, sw)' 'titres traduits' { $t = @(foreach ($l in 'es', 'ar', 'sw') { (Api 'GET' "/api/assist/guide?id=net-wifi-no-internet&lang=$l" $null).json.sheet.title }); @{ ok = ($t.Count -eq 3 -and @($t | Select-Object -Unique).Count -eq 3 -and $t -notcontains $g1.json.sheet.title); actual = ($t -join ' | ') } }
T 'Guide pas à pas : fiche inconnue refusée (404)' '404' { $r = Api 'GET' '/api/assist/guide?id=..%2F..%2Fsecret&lang=fr' $null; @{ ok = ($r.code -eq 404); actual = "$($r.code)" } }
T 'Guide pas à pas : seuls start, solved et unsolved sont acceptés' '400 x2' { $a = Api 'POST' '/api/assist/guide' @{ id = 'net-wifi-no-internet'; result = 'delete' }; $b = Api 'POST' '/api/assist/guide' @{ id = 'inconnue'; result = 'start' }; $c = Api 'POST' '/api/assist/guide' @{ id = 'net-wifi-no-internet'; result = 'start'; step = 0 }; @{ ok = ($a.code -eq 400 -and $b.code -eq 400 -and $c.code -eq 200 -and $c.json.history.start -ge 1); actual = "$($a.code) $($b.code) $($c.code)" } }

$bench = @(Get-Content (Join-Path $PSScriptRoot 'efficacite-recherche.txt') -Encoding UTF8 | Where-Object { $_ -match '\|' -and ($_ -split '\|')[2] -ne '-' })
$amb = @(foreach ($l in $bench) { $p = $l -split '\|'; $d = (Api 'POST' '/api/kb/search' @{ q = $p[1]; lang = $p[0]; n = 3 }).json; if ($d.ambiguous) { $top = @($d.items | Select-Object -First 3 | ForEach-Object id); [pscustomobject]@{ q = $p[1]; want = $p[2]; top = $top; ok = ($top -contains $p[2]) } } })
T "Précision : la question « vous parlez de A ou de B ? » reste rare (moins de 20 % des $($bench.Count) questions)" '< 20 %' { @{ ok = ($amb.Count / $bench.Count -lt 0.2); actual = "$($amb.Count) / $($bench.Count)" } }
T 'Précision : quand STONY AI demande, la bonne fiche fait toujours partie des choix' 'toujours' { $bad = @($amb | Where-Object { -not $_.ok }); @{ ok = ($bad.Count -eq 0); actual = "$($amb.Count - $bad.Count) / $($amb.Count) ; ratées : $(($bad | ForEach-Object { $_.q + ' → ' + ($_.top -join ',') }) -join ' ; ')" } }

$msgs = @(@{ role = 'user'; content = 'pas de son sur mon pc' }, @{ role = 'assistant'; content = 'Vérifiez le volume.' }, @{ role = 'user'; content = 'ça marche toujours pas' })
$pv = (Api 'POST' '/api/chat/preview' @{ q = 'ça marche toujours pas'; messages = $msgs; lastKb = 'audio-no-sound' }).json
T 'IA : « ça marche toujours pas » garde le sujet (la fiche son reste dans le contexte)' 'fiche son' { @{ ok = ($pv.follow.kind -eq 'fail' -and $pv.follow.q -eq 'pas de son sur mon pc' -and [string]$pv.extra -match 'FICHES \(vérifiées'); actual = "$($pv.follow.kind) / $($pv.follow.q)" } }
T 'IA : on lui dit de ne pas répéter la fiche essayée et de proposer la suite' 'consigne' { $t = [string]$pv.follow.txt; @{ ok = ($t -match 'ne le repete pas' -and $t -match 'Fiche deja essayee' -and $t -match 'card:simplereport'); actual = $t.Substring(0, [math]::Min(140, $t.Length)) } }
$pv2 = (Api 'POST' '/api/chat/preview' @{ q = 'et après ?'; messages = @(@{ role = 'user'; content = 'le wifi est connecté mais pas internet' }, @{ role = 'assistant'; content = '1. Redémarrez la box.' }, @{ role = 'user'; content = 'et après ?' }) }).json
T 'IA : « et après ? » demande UNE étape à la fois' 'une étape' { @{ ok = ($pv2.follow.kind -eq 'next' -and [string]$pv2.follow.txt -match 'UNE seule etape'); actual = "$($pv2.follow.kind)" } }
T 'IA : sait que la fiche a déjà réglé ce problème sur ce PC' 'SUR CE PC' { $p3 = (Api 'POST' '/api/chat/preview' @{ q = 'pas de son sur mon pc' }).json; @{ ok = ([string]$p3.guide -match 'SUR CE PC' -and $null -eq $p3.follow); actual = [string]$p3.guide } }

T 'Interface : guide, question de précision et suivi présents' 'fonctions' { @{ ok = ($html -match 'function guideStart' -and $html -match 'function clarifyBox' -and $html -match 'async function followUp' -and $html -match 'function failBubble' -and $html -match 'lastKb:LASTKB' -and $html -match 'progressbar'); actual = 'ok' } }
T 'Interface : nouveaux textes traduits (es, ar, sw)' 'traduits' { $miss = @(foreach ($k in 'Me guider pas à pas', 'Étape suivante', 'Arrêter le guide', 'Aucun des deux', 'Créer un bilan pour un technicien', 'Déjà réglé ici') { foreach ($n in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $n={"); $j = $html.IndexOf('"' + $k + '":', $i); if ($j -lt 0 -or $j -gt $html.IndexOf('};', $i)) { "$n/$k" } } }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ', ')" } }
T 'Interface : plus de nombre de fiches figé (« 159 problèmes »)' 'absent' { @{ ok = ($html -notmatch '159 probl'); actual = "$($html -match '159 probl')" } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.15.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.15.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1150.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
