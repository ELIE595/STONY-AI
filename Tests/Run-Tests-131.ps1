# Tests 1.3.1 : réponses instantanées, état pendant l'attente, textes longs, Grok optionnel pour les très longs textes.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-131.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-131-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$env:STONY_FAKE_OLDPC = (@{ media = 'HDD'; bus = 'SATA'; diskName = 'WDC WD5000'; ramGb = 4; slots = 2; usedSlots = 1; maxRamGb = 16; cpu = 'Intel Core i3-2120'; cores = 2; logical = 2; osName = 'Microsoft Windows 10 Famille'; build = 19045; bootSec = 145; boots = @(@{ at = '2026-12-01T08:00:00'; sec = 150 }, @{ at = '2026-12-02T08:00:00'; sec = 140 }); bootLog = $true; startupCount = 14; freePct = 8; freeGb = 9; diskHealth = 'ok'; tempMax = 84; uptimeDays = 9; crashes30 = 3 } | ConvertTo-Json -Compress -Depth 4)
$env:STONY_FAKE_UPDCHK = (@{ wu = @('Mise à jour cumulative 2026-12', 'Définitions Microsoft Defender'); sw = @('Google Chrome', 'VLC media player', '7-Zip') } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WINTHEME = '{"dark":true,"accent":"#0078d4","highContrast":false}'
$env:STONY_FAKE_AIHW = '{"ramGb":8,"freeRamGb":3.1,"cores":4,"gpu":"Intel HD Graphics 620","vramGb":1,"diskFreeGb":40}'
$env:STONY_FAKE_OLLAMA = '{"installed":true,"online":true,"models":["llama3.2:1b"],"tps":4.2}'
$env:STONY_FAKE_LLM = '1'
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

function ChatRaw($msgs, [bool]$fast) {
    $b = @{ messages = @($msgs); model = 'llama3.2:1b'; fast = $fast; lang = 'fr'; level = 'normal' }
    $r = Invoke-WebRequest -UseBasicParsing -Uri "$U/api/chat" -Method Post -Headers @{ 'X-Stony-Token' = $script:T } -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes(($b | ConvertTo-Json -Depth 6 -Compress))) -TimeoutSec 120
    $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content }
    $st = @(); $ste = @(); $ctx = $null; $ans = ''; $first = ''
    foreach ($l in ($txt -split "`n")) { if (-not $l.Trim()) { continue }; $o = $l | ConvertFrom-Json; if (-not $first) { $first = $(if ($o.status) { 'status' } elseif ($o.context) { 'context' } else { 'autre' }) }; if ($o.status) { $st += [string]$o.status; $ste += [string]$o.statusEn } elseif ($o.context) { $ctx = $o.context } elseif ($o.message) { $ans += [string]$o.message.content } }
    [pscustomobject]@{ status = $st; statusEn = $ste; ctx = $ctx; answer = $ans; first = $first }
}
function Quick($q) { $sw = [Diagnostics.Stopwatch]::StartNew(); $x = (Api 'POST' '/api/quick' @{ q = $q }).json; $sw.Stop(); [pscustomobject]@{ answer = [string]$x.answer; kind = [string]$x.kind; ms = $sw.ElapsedMilliseconds } }

# 1. Petites phrases : réponse immédiate sans IA
$q1 = Quick 'hey'
T 'Salutation « hey » : réponse instantanée sans IA' 'kind=talk, < 1 s' { @{ ok = ($q1.kind -eq 'talk' -and $q1.answer -match 'STONY AI' -and $q1.ms -lt 1000); actual = "$($q1.kind) en $($q1.ms) ms : $($q1.answer)" } }
foreach ($w in @('Salut', 'bonjour stony', 'ça va ?', 'Merci beaucoup !', 'qui es-tu', 'que sais-tu faire ?', 'bonne nuit', 'hello')) {
    $qq = Quick $w; T "Petite phrase « $w » reconnue" 'kind=talk' { @{ ok = ($qq.kind -eq 'talk' -and $qq.answer); actual = "$($qq.kind) : $($qq.answer)" } }
}
foreach ($w in @('salut mon wifi se coupe tout le temps', 'merci de vérifier mon antivirus', 'bonjour pourquoi mon pc chauffe autant')) {
    $qq = Quick $w; T "Vraie question « $w » non prise pour une salutation" 'pas talk' { @{ ok = ($qq.kind -ne 'talk'); actual = "$($qq.kind) : $($qq.answer)" } }
}
$qe = (Api 'POST' '/api/quick' @{ q = 'hey'; lang = 'en' }).json
T 'Petite phrase en anglais quand l''interface est en anglais' 'Hello!' { @{ ok = ($qe.kind -eq 'talk' -and [string]$qe.answer -match '^Hello!'); actual = [string]$qe.answer } }
T 'Petites phrases : aucune mesure, aucune IA appelée' 'code' { $f = [regex]::Match($srvTxt, '(?s)function SmallTalk.+?\n    \}').Value; @{ ok = ($f -and $f -notmatch 'ModelComplete|Ctx\b|Invoke-RestMethod'); actual = "$($f.Length) caractères" } }

# 2. Lectures : règles d'abord, état visible tout de suite
$c1 = ChatRaw @(U1 'mon disque est plein') $false
T 'Question claire : lectures choisies par règles, sans appel IA en plus' 'regles + disk_space' { $ids = @($c1.ctx.readings | ForEach-Object { $_.id }); @{ ok = ($c1.ctx.readingsBy -eq 'regles' -and $ids -contains 'disk_space'); actual = "$($c1.ctx.readingsBy) : $($ids -join ', ')" } }
T 'Flux : la première ligne envoyée est un message d''état' 'status en premier' { @{ ok = ($c1.first -eq 'status'); actual = "première ligne : $($c1.first)" } }
T 'Flux : « Je lis : Espace des disques… » affiché pendant l''attente (et en anglais)' 'Je lis + Reading' { @{ ok = (@($c1.status | Where-Object { $_ -match '^Je lis : Espace des disques' }).Count -eq 1 -and @($c1.statusEn | Where-Object { $_ -match '^Reading: Disk space' }).Count -eq 1); actual = ($c1.status -join ' | ') + ' / ' + ($c1.statusEn -join ' | ') } }
$c2 = ChatRaw @(U1 'je voudrais comprendre exactement ce qui se passe avec cet ordinateur depuis mardi soir') $false
T 'Question détaillée sans règle : l''IA choisit ses lectures' 'ia' { @{ ok = ($c2.ctx.readingsBy -eq 'ia'); actual = "$($c2.ctx.readingsBy) : $(@($c2.ctx.readings | ForEach-Object { $_.id }) -join ', ')" } }
$c3 = ChatRaw @(U1 'pourquoi ?') $false
T 'Question courte sans règle : pas d''appel IA pour choisir' 'regles, 0 lecture' { @{ ok = ($c3.ctx.readingsBy -eq 'regles' -and @($c3.ctx.readings).Count -eq 0); actual = "$($c3.ctx.readingsBy) : $(@($c3.ctx.readings).Count)" } }

# 3. Textes longs
$para = 'Le client explique que son ordinateur portable redemarre seul pendant les visioconferences, surtout le matin, et que le ventilateur souffle tres fort. '
$mid = ($para * 40); $c4 = ChatRaw @(U1 ($mid + 'Peux-tu me dire quoi faire ?')) $false
T 'Texte moyen (~6 000 caractères) : lu en entier, contexte agrandi' 'entier, num_ctx > 1536' { $lt = $c4.ctx.longText; @{ ok = ($lt.mode -eq 'entier' -and [int]$lt.numCtx -gt 1536 -and [int]$lt.numCtx -le 8192); actual = "$($lt.mode) num_ctx=$($lt.numCtx) chars=$($lt.chars)" } }
T 'Texte moyen : le message complet arrive au modèle' 'fin du texte présente' { @{ ok = ($c4.answer -match 'quoi faire'); actual = $c4.answer.Substring(0, [math]::Min(100, $c4.answer.Length)) } }
$big = ($para * 280) + 'FIN : resume-moi tout cela en 5 points.'
$c5 = ChatRaw @(U1 $big) $false
T 'Texte très long (~40 000 caractères) : lu par morceaux sur ce PC' 'morceaux >= 3' { $lt = $c5.ctx.longText; @{ ok = ($lt.mode -eq 'morceaux' -and [int]$lt.chunks -ge 3 -and [int]$lt.chunks -le 10 -and [int]$lt.numCtx -le 8192); actual = "$($lt.mode) morceaux=$($lt.chunks) num_ctx=$($lt.numCtx)" } }
T 'Texte très long : l''avancement « morceau i sur n » est affiché' 'morceau 1 sur' { @{ ok = (@($c5.status | Where-Object { $_ -match 'morceau 1 sur \d' }).Count -eq 1); actual = (@($c5.status) -join ' | ').Substring(0, [math]::Min(200, (@($c5.status) -join ' | ').Length)) } }
T 'Texte très long : le modèle reçoit les résumés, le début et la fin exacts (avec la demande)' 'résumés + FIN' { @{ ok = ($c5.answer -match 'Mon message est tr' -and $c5.answer -match 'FIN : resume-moi'); actual = $c5.answer.Substring(0, [math]::Min(140, $c5.answer.Length)) } }
T 'Contexte plafonné selon la mémoire (8 Go → 8 192)' 'AiCtxCap' { @{ ok = ($srvTxt -match 'if \(\$g -lt 8\) \{ 4096 \} elseif \(\$g -lt 16\) \{ 8192 \} else \{ 16384 \}'); actual = 'contrôle' } }
T 'Réponse plus longue autorisée pour un long texte, même en mode rapide' '>= 500 jetons' { @{ ok = ($srvTxt.Contains('if ($lenQ -gt 1200) { $maxTokens = [math]::Max($maxTokens, 500) }')); actual = 'contrôle' } }

# 4. Grok pour les très longs textes : désactivé par défaut, jamais sans clé ni accord
$pr = (Api 'GET' '/api/assistant/prefs' $null).json
T 'Préférence « textes très longs vers Grok » désactivée par défaut' 'false' { @{ ok = ($pr.prefs.longCloud -eq $false); actual = "longCloud=$($pr.prefs.longCloud)" } }
$c6 = ChatRaw @(U1 ($mid)) $false
T 'Préférence désactivée : rien n''est envoyé en ligne' 'pas de longCloud' { @{ ok = (-not $c6.ctx.longCloud -and $c6.ctx.provider -ne 'xai'); actual = "longCloud=$($c6.ctx.longCloud) provider=$($c6.ctx.provider)" } }
$ps = (Api 'POST' '/api/assistant/prefs' @{ longCloud = $true }).json
T 'Préférence activable' 'true' { @{ ok = ($ps.prefs.longCloud -eq $true); actual = "longCloud=$($ps.prefs.longCloud)" } }
$c7 = ChatRaw @(U1 ($mid)) $false
T 'Activée mais sans clé xAI ni accord : le texte reste sur ce PC, et c''est dit' 'local' { @{ ok = ($c7.ctx.longCloud -eq 'local' -and $c7.ctx.provider -ne 'xai'); actual = "longCloud=$($c7.ctx.longCloud) provider=$($c7.ctx.provider)" } }
Api 'POST' '/api/assistant/prefs' @{ longCloud = $false } | Out-Null

# 5. Vitesse de chaque requête : le script de traitement n'est plus relu à chaque appel
$times = foreach ($k in 1..12) { (Quick 'merci').ms }; $med = @($times | Sort-Object)[6]
T 'Vitesse : réponse médiane de l''API sous 400 ms (avant 1.3.1 : plus d''une seconde)' '< 400 ms' { @{ ok = ($med -lt 400); actual = "médiane $med ms ; mesures : $($times -join ', ')" } }
T 'Vitesse : script de traitement préparé une fois par fil' 'StonyHandlerSb ou StonyInitSb (1.23.0)' { @{ ok = (($srvTxt.Contains('$global:StonyHandlerSb = [scriptblock]::Create($H)') -or ($srvTxt.Contains('$global:StonyInitSb') -and $srvTxt.Contains('$global:StonyRoutes'))) -and $srvTxt.Contains('AddScript($handlerBoot)')); actual = 'contrôle' } }

# 5. Préchauffage et interface
T 'IA gardée en mémoire 60 minutes' '60m, plus de 30m' { @{ ok = ($srvTxt.Contains("keep_alive = '60m'") -and -not $srvTxt.Contains("keep_alive = '30m'")); actual = 'contrôle' } }
T 'Statut « Je charge l''IA en mémoire » prévu quand le modèle est froid' '/api/ps' { @{ ok = ($srvTxt.Contains("/api/ps") -and $srvTxt.Contains('Je charge l''''IA en mémoire')); actual = 'contrôle' } }
T 'Interface : messages d''état et chrono pendant l''attente' 'o.status + tick' { @{ ok = ($html.Contains('if(o.status){stTxt=LANG!==''fr''&&o.statusEn?L2(o.status,o.statusEn):o.status;tick();return}') -and $html.Contains('clearInterval(tmr)')); actual = 'contrôle' } }
T 'Interface : l''IA est préchauffée dès qu''elle est prête' 'warmModel' { @{ ok = ($html.Contains('AIREADY=!!(m.online&&configured);if(AIREADY)warmModel()')); actual = 'contrôle' } }
T 'Interface : note différente pour les petites phrases' 'kind talk' { @{ ok = ($html.Contains("qd.kind==='talk'")); actual = 'contrôle' } }
T 'Interface : long texte replié dans la conversation' 'Afficher tout le texte' { @{ ok = ($html.Contains('t.length>900') -and $html.Contains('Afficher tout le texte')); actual = 'contrôle' } }
T 'Interface : réglage Grok pour textes très longs' 'longCloud' { @{ ok = ($html.Contains("tg('longCloud'")); actual = 'contrôle' } }
T 'Version 1.3.1 annoncée par le service' 'version>=1.3.1' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.3.1'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-131.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
