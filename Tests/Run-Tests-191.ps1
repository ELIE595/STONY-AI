# Tests 1.9.1 : erreurs traduites, cartes en ligne cachées sans serveur, une seule carte de mise à jour, assistant plus simple, messages du compte sur tous les PC (sans serveur ici : comportement « hors ligne »).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-191.ps1   (Node.js 22 ou plus récent requis pour le faux serveur)
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-191-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$env:STONY_FAKE_OLDPC = (@{ media = 'HDD'; bus = 'SATA'; diskName = 'WDC WD5000'; ramGb = 4; slots = 2; usedSlots = 1; maxRamGb = 16; cpu = 'Intel Core i3-2120'; cores = 2; logical = 2; osName = 'Microsoft Windows 10 Famille'; build = 19045; bootSec = 145; boots = @(@{ at = '2026-12-01T08:00:00'; sec = 150 }, @{ at = '2026-12-02T08:00:00'; sec = 140 }); bootLog = $true; startupCount = 14; freePct = 8; freeGb = 9; diskHealth = 'ok'; tempMax = 84; uptimeDays = 9; crashes30 = 3 } | ConvertTo-Json -Compress -Depth 4)
$env:STONY_FAKE_UPDCHK = (@{ wu = @('Mise à jour cumulative 2026-12', 'Définitions Microsoft Defender'); sw = @('Google Chrome', 'VLC media player', '7-Zip') } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WINTHEME = '{"dark":true,"accent":"#0078d4","highContrast":false}'
$env:STONY_FAKE_AIHW = '{"ramGb":8,"freeRamGb":3.1,"cores":4,"gpu":"Intel HD Graphics 620","vramGb":1,"diskFreeGb":40}'
$env:STONY_FAKE_OLLAMA = '{"installed":true,"online":true,"models":["llama3.2:1b"],"tps":4.2}'
$env:STONY_FAKE_LLM = '1'
$env:STONY_TEST_NO_PAGE_TOKEN = '1'; Remove-Item Env:STONY_SERVER_URL -ErrorAction SilentlyContinue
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

# A. Erreurs traduites (sur cette machine de test, plusieurs outils Windows manquent : bon terrain d'essai)
T 'Erreur « outil Windows absent » remplacée par une phrase simple' 'pas d''anglais brut' { $r = Api 'GET' '/api/device' $null; @{ ok = ($r.text -notmatch 'is not recognized as' -and ($r.code -eq 200 -or $r.text -match 'outil de Windows est absent' -or $r.text -notmatch 'cmdlet')); actual = $r.text.Substring(0, [math]::Min(160, $r.text.Length)) } }
T 'Erreur « paramètre vide » remplacée par une phrase simple' 'pas d''anglais brut' { $r = Api 'GET' '/api/repair/helper' $null; @{ ok = ($r.text -notmatch 'Cannot bind argument'); actual = $r.text.Substring(0, [math]::Min(160, $r.text.Length)) } }
T 'Traducteur d''erreurs : 13 cas courants couverts, appliqué à toutes les réponses' 'Send' { @{ ok = ($srvTxt.Contains('function FriendlyErrors') -and $srvTxt.Contains('(FriendlyErrors ($o | ConvertTo-Json') -and ([regex]::Matches($srvTxt, "(?m)^        @\('")).Count -ge 13); actual = 'contrôle' } }
T 'Une erreur française normale n''est pas touchée' 'intacte' { $r = (Api 'POST' '/api/account/start' @{ email = 'pas-une-adresse' }).json; @{ ok = ($r.text -eq 'Adresse e-mail invalide.'); actual = $r.text } }

# B. Sans serveur : rien ne promet ce qui ne marche pas
T 'Sans serveur : carte Compte cachée par défaut' 'hidden' { @{ ok = ($html -match '<div class="card" id="acc-card" hidden'); actual = 'contrôle' } }
T 'Sans serveur : carte « Mises à jour de STONY AI » cachée, ancienne carte gardée (une seule visible)' 'une seule' { $a = (Api 'GET' '/api/appupdate' $null).json; @{ ok = ($html -match '<div class="card" id="au-card" hidden' -and -not $a.server -and $html.Contains("const online=!!(d.server&&d.key&&!d.packaged);`$('au-card').hidden=!online;`$('update-card').hidden=online;")); actual = "server=$($a.server)" } }
T 'Sans serveur : « Signaler un problème » explique comment écrire par e-mail, bouton Envoyer désactivé' 'sp-offline' { @{ ok = ($html.Contains('id="sp-offline" hidden') -and $html.Contains("`$('sp-offline').hidden=!!r.server;`$('sp-send').disabled=!r.server;")); actual = 'contrôle' } }

# C. Simplicité
T 'Assistant : réglages techniques repliés dans « Options de l''assistant », phrase d''accueil simple' 'details' { @{ ok = ($html.Contains('<details id="chat-opts"') -and $html -notmatch '<p class="sub">Choisissez Ollama' -and $html.Contains('#chat{height:calc(100vh - 340px)')); actual = 'contrôle' } }
T 'Premier lancement : « Débutant » active le mode simple' 'setSimple' { @{ ok = ($html.Contains("function obFinish(){try{setSimple((obAns.level||'normal')==='simple')}catch{}")); actual = 'contrôle' } }
T 'En-tête : « Ce PC · Tout reste sur ce PC » (ou l''adresse du compte), plus « compte cloud »' 'whoami' { @{ ok = ($html.Contains('id="who-name">Ce PC') -and $html -notmatch '<b>Session locale</b>' -and $html.Contains('function whoSet(')); actual = 'contrôle' } }
T 'Recherche du haut : propose d''abord une solution au problème décrit' 'solution' { @{ ok = ($html.Contains("Trouver une solution pour : ") -and $html.Contains('Décrivez un problème ou cherchez dans STONY AI')); actual = 'contrôle' } }
T 'Carte Langue : décrit honnêtement les 5 langues et ce qui reste en français' 'texte' { @{ ok = ($html.Contains('interface existe en 5 langues') -and $html -notmatch '<p class="note" style="margin-top:8px">L.interface est traduite en anglais'); actual = 'contrôle' } }
T 'Sécurité : « Illisible. » remplacé par une phrase compréhensible' 'phrase' { @{ ok = ($srvTxt -notmatch "'Illisible\.'" -and $srvTxt.Contains("'Windows ne donne pas cette information sur ce PC.'")); actual = 'contrôle' } }

# D. Fils rebranchés
T 'Messages au support : avec un compte, ceux des autres PC aussi (/v1/account/tickets)' 'branché' { @{ ok = ($srvTxt.Contains("AccHttp 'GET' '/v1/account/tickets'")); actual = 'contrôle' } }
T 'Statistique « recherche de mises à jour » enfin envoyée (avec accord)' 'update_check' { @{ ok = ($srvTxt.Contains("TelEvent 'update_check'")); actual = 'contrôle' } }

T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup).Count)" } }
T ('Version ' + $StonyVer + ' annoncée par le service') 'version>=1.9.1' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.9.1'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-191.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
