# Tests 1.10.1 « Plus clair » : menu rangé en 4 groupes avec « Plus d'outils », accueil en mots simples, une seule case, « Vos outils », Réparer d'abord, mêmes identifiants qu'avant.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1101.ps1   (Node.js 22 ou plus récent requis pour le faux serveur)
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1101-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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

# A. Menu
T 'Menu : 4 groupes (Mon PC, Réparer, Assistant, Mes données) puis Réglages et Confidentialité' 'navGroups' { @{ ok = ($html.Contains("{title:'MON PC',items:[['overview','Accueil'],['diag','Santé du PC'],['sec','Sécurité']]}") -and $html.Contains("{title:'RÉPARER',items:[['fix','Réparer un problème'],['act','Actions rapides']]}") -and $html.Contains("{title:'MES DONNÉES',items:[['sav','Mes fichiers'],['rap','Rapports']]}") -and $html.Contains("['set','Réglages'],['priv','Confidentialité']")); actual = 'contrôle' } }
T 'Menu : les 17 pages existent toujours (outils techniques repliés dans « Plus d''outils »)' '17 pages' { $ks = @([regex]::Matches($html, "\['(overview|activity|guide|diag|sec|chat|mis|prj|fix|act|tool|lab|sav|rap|audit|priv|set)','") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique); $pages = @($ks | Where-Object { $html.Contains('id="p-' + $_ + '"') }); @{ ok = ($ks.Count -eq 17 -and $pages.Count -eq 17 -and $html.Contains("more:true,items:[['activity'") -and $html.Contains('id="nav-more-btn"')); actual = "$($ks.Count) / $($pages.Count)" } }
T 'Menu : « Plus d''outils » s''ouvre tout seul quand on va sur une page repliée' 'navMore(true)' { @{ ok = ($html.Contains("function navMore(open)") -and $html.Contains("if(document.querySelector('#nav-more [data-k=`"'+k+'`"]'))navMore(true);") -and $html.Contains('.nav-more[hidden]{display:none!important}')); actual = 'contrôle' } }
# B. Accueil
T 'Accueil : plus de jargon (surveillance locale, donnée illisible, carte interactive, service local)' 'mots simples' { $bad = @('STONY HEALTH · SURVEILLANCE LOCALE', 'Une donnée illisible apparaît comme indisponible', 'CARTE INTERACTIVE · DONNÉES WINDOWS RÉELLES', "'Service local actif'", 'Projets planifiés · Automatique chaque jour'); $left = @($bad | Where-Object { $html.Contains('>' + $_) -or $html.Contains($_ + '<') -or ($_ -like "'*" -and $html.Contains($_)) }); @{ ok = ($left.Count -eq 0 -and $html.Contains('<span class="eyebrow">VOTRE PC</span>') -and $html.Contains("'STONY AI fonctionne'")); actual = "restants : $($left -join ' ; ')" } }
T 'Accueil : une seule case pour écrire (celle du haut), la case de l''accueil est masquée mais qaGo garde qa-in' 'une case' { @{ ok = ($html.Contains('<div class="row" style="display:none;gap:8px;margin-bottom:8px"><label for="qa-in"') -and $html.Contains('id="qa-in"') -and $html.Contains('Ou décrivez-le avec vos mots dans la case en haut de l')); actual = 'contrôle' } }
T 'Accueil : rangée « Vos outils » juste après « Un souci ? », vers des pages qui existent' 'tools-card' { @{ ok = ($html.Contains('id="tools-card"') -and $html.Contains('#p-overview.on>#tools-card{order:0}') -and $html.Contains("goCard('overview','backup-card')") -and $html.Contains('id="backup-card"')); actual = 'contrôle' } }
T 'Action conseillée : disque en mots simples, sans « seuils »' 'Il reste / Utilisé à' { $r = (Api 'GET' '/api/next-action' $null).json; @{ ok = ([string]$r.detail -notmatch 'Seuils' -and ($r.level -eq 'ok' -or [string]$r.detail -match 'Un disque trop plein ralentit le PC\.' -or [string]$r.id -notlike 'disk*')); actual = "$($r.title) — $($r.detail)" } }
T 'Action conseillée : « (et N autre(s) point(s) à voir) » traduit à part (regex dans les 4 langues)' 'span séparé' { @{ ok = ($html.Contains("s2.textContent='(et '+d.others+' autre(s) point(s) à voir)'") -and $html.Contains('autre\\(s\\) point\\(s\\) à voir')); actual = 'contrôle' } }
# C. Réparer
T 'Réparer : titre simple, solutions d''abord, « Signaler un problème » en bas' 'ordre' { $i = $html.IndexOf('<section class="page" id="p-fix">'); $j = $html.IndexOf('</section>', $i); $sec = $html.Substring($i, $j - $i); @{ ok = ($sec.Contains('<h1>Réparer un problème</h1>') -and $sec.IndexOf('id="fixapps-card"') -lt $sec.IndexOf('id="support-card"') -and $sec.IndexOf('id="fixrescue-card"') -lt $sec.IndexOf('id="support-card"')); actual = 'contrôle' } }
# D. Traductions et code
T 'Langues : nouveaux libellés traduits (es, ar, sw, en)' 'présents' { $keys = @('Santé du PC', 'Réparer un problème', 'Tâches automatiques', 'MES DONNÉES', ('Plus d' + [char]0x2019 + 'outils'), 'Vos outils', ('Tout est mesuré sur ce PC, rien n' + [char]0x2019 + 'est envoyé sur Internet.')); $miss = @($keys | Where-Object { ([regex]::Matches($html, [regex]::Escape(($_ | ConvertTo-Json) + ':'))).Count -lt 4 }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ', ')" } }
T 'Langues : arabe sans balise <bdi> affichée en texte' '0' { @{ ok = (-not $html.Contains('<\/bdi>')); actual = 'contrôle' } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1); actual = ($v -join ',') } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup).Count)" } }
T ('Version ' + $StonyVer + ' annoncée par le service') 'version>=1.10.1' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.10.1'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1101.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
