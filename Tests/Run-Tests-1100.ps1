# Tests 1.10.0 « Vraiment dans votre langue » : fiches d'aide en swahili, espagnol et arabe, recherche dans les 5 langues, centre d'aide en 5 langues, messages du service traduits.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1100.ps1   (Node.js 22 ou plus récent requis pour le faux serveur)
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1100-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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
$kbAll = @([IO.File]::ReadAllText((Join-Path $root 'kb\windows-kb.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json)
$aide = [IO.File]::ReadAllText((Join-Path $root 'docs\aide.html'), [Text.Encoding]::UTF8)
function Kb($q, $lang) { @((Api 'POST' '/api/kb/search' @{ q = $q; lang = $lang; n = 3 }).json.items) }
function Score($pairs, $lang) {
    $ok = 0; $bad = @()
    foreach ($p in $pairs) { $h = @(Kb $p[0] $lang); if ($h.Count -and $h[0].id -eq $p[1] -and $h[0].confident) { $ok++ } else { $bad += ($p[0] + ' -> ' + $(if ($h.Count) { $h[0].id } else { 'rien' })) } }
    @{ ok = $ok; bad = $bad }
}

# A. Base de connaissances : les 173 fiches existent en 5 langues
T 'Fiches : toutes en swahili, espagnol et arabe (titre, mots-clés, autant d''étapes qu''en anglais)' '173 / 173' { $n = 0; foreach ($e in $kbAll) { $g = $true; foreach ($l in 'sw', 'es', 'ar') { $x = $e.$l; if (-not $x -or ([string]$x.t).Length -lt 3 -or @($x.k).Count -lt 1 -or @($x.s).Count -ne @($e.en.s).Count) { $g = $false } }; if ($g) { $n++ } }; @{ ok = ($n -eq $kbAll.Count -and $n -ge 173); actual = "$n / $($kbAll.Count)" } }
T 'Fiches : aucune adresse web dans les traductions (même règle que FR/EN)' '0' { $n = 0; foreach ($e in $kbAll) { foreach ($l in 'sw', 'es', 'ar') { foreach ($t in @($e.$l.t) + @($e.$l.s)) { if ([string]$t -match '(?i)https?://|www\.') { $n++ } } } }; @{ ok = ($n -eq 0); actual = "$n" } }

# B. Recherche en swahili (objectif : au moins 12 sur 15 ; en 1.9.1 : 1 sur 15)
$sw = @(@('kompyuta yangu ni polepole sana', 'slow-general'), @('kompyuta inachelewa kuwasha', 'slow-boot'), @('hakuna sauti kwenye kompyuta', 'audio-no-sound'), @('printa haichapishi', 'print-wont-print'), @('wifi imeunganishwa lakini hakuna intaneti', 'net-wifi-no-internet'), @('diski imejaa, sina nafasi', 'space-full'), @('nimesahau nenosiri la windows', 'boot-password-forgotten'), @('kompyuta haiwaki kabisa', 'boot-wont-start'), @('betri inaisha haraka', 'bat-drains'), @('skrini ya bluu', 'crash-bsod'), @('nadhani kompyuta ina virusi', 'sec-virus'), @('kibodi haifanyi kazi', 'input-keyboard-dead'), @('kamera haifanyi kazi kwenye zoom', 'audio-camera'), @('laptop haichaji', 'bat-not-charging'), @('kompyuta inapata joto sana', 'slow-overheat'))
T 'Swahili : 15 questions courantes trouvent la bonne fiche' '>= 12 / 15' { $r = Score $sw 'sw'; @{ ok = ($r.ok -ge 12); actual = "$($r.ok) / 15 $($r.bad -join ' ; ')" } }
T 'Swahili : la fiche est affichée en swahili' 'titre sw' { $h = @(Kb 'printa haichapishi' 'sw')[0]; $e = @($kbAll | Where-Object { $_.id -eq 'print-wont-print' })[0]; @{ ok = ($h.title -eq $e.sw.t -and [string]$h.steps[0] -eq [string]$e.sw.s[0]); actual = [string]$h.title } }
# C. Espagnol et arabe
$es = @(@('mi ordenador va muy lento', 'slow-general'), @('no hay sonido', 'audio-no-sound'), @('la impresora no imprime', 'print-wont-print'), @('wifi sin internet', 'net-wifi-no-internet'), @('disco lleno', 'space-full'), @('pantalla azul', 'crash-bsod'), @('el portátil no carga', 'bat-not-charging'), @('creo que tengo un virus', 'sec-virus'))
T 'Espagnol : 8 questions courantes' '>= 7 / 8' { $r = Score $es 'es'; @{ ok = ($r.ok -ge 7); actual = "$($r.ok) / 8 $($r.bad -join ' ; ')" } }
$arq = @(@('الحاسوب بطيء جدا', 'slow-general'), @('لا يوجد صوت', 'audio-no-sound'), @('الطابعة لا تطبع', 'print-wont-print'), @('الواي فاي متصل بدون إنترنت', 'net-wifi-no-internet'), @('القرص ممتلئ', 'space-full'), @('الشاشة الزرقاء', 'crash-bsod'), @('نسيت كلمة المرور', 'boot-password-forgotten'), @('جهازي فيه فيروس', 'sec-virus'))
T 'Arabe : 8 questions courantes (أ/ا, ة/ه, article « ال » tolérés)' '>= 7 / 8' { $r = Score $arq 'ar'; @{ ok = ($r.ok -ge 7); actual = "$($r.ok) / 8 $($r.bad -join ' ; ')" } }
T 'Arabe : fiche affichée en arabe' 'titre ar' { $h = @(Kb 'الطابعة لا تطبع' 'ar')[0]; @{ ok = ($h.title -match '\p{IsArabic}'); actual = [string]$h.title } }
# D. Rien de cassé en français et en anglais, rien d'inventé hors sujet
$fr = @(@('mon pc est lent', 'slow-general'), @('pas de son', 'audio-no-sound'), @('Mon imprimante ne marche plus', 'print-wont-print'), @('le wifi se coupe tout le temps', 'net-wifi-drops'), @('my printer won''t print', 'print-wont-print'), @('blue screen error', 'crash-bsod'))
T 'Français et anglais : toujours bons' '6 / 6' { $r = Score $fr 'fr'; @{ ok = ($r.ok -eq 6); actual = "$($r.ok) / 6 $($r.bad -join ' ; ')" } }
T 'Hors sujet en 5 langues : aucune fiche' 'vide' { $n = 0; foreach ($q in @('bonjour ça va', 'habari yako', 'mpira wa miguu leo', 'receta de tortilla', 'quien gano el partido', 'ما هو الطقس غدا')) { $n += @(Kb $q 'fr').Count }; @{ ok = ($n -eq 0); actual = "$n fiche(s)" } }
T 'Fiches reçues à distance : sw/es/ar facultatives mais vérifiées si présentes' 'KrFicheOk' { @{ ok = ($srvTxt.Contains("foreach (`$l in 'fr', 'en', 'sw', 'es', 'ar') {") -and $srvTxt.Contains("sw/es/ar facultatives")); actual = 'contrôle' } }

# E. Centre d'aide public en 5 langues
T 'Centre d''aide : 5 boutons de langue, arabe de droite à gauche' '5 langues' { @{ ok = ($aide.Contains('id="l-sw"') -and $aide.Contains('id="l-ar"') -and $aide.Contains('id="l-es"') -and $aide.Contains("dir=L==='ar'?'rtl':'ltr'")); actual = 'contrôle' } }
T 'Centre d''aide : fiches swahili et arabes incluses, recherche qui garde les lettres arabes' 'contenu' { @{ ok = ($aide.Contains('Printa haichapishi') -and $aide.Contains('الطابعة لا تطبع') -and $aide.Contains('\p{L}\p{N}')); actual = 'contrôle' } }

# F. Messages du service traduits
T 'Messages du service : 64 phrases ajoutées (projets, compte, mises à jour, archive)' 'EN_BE' { $keys = @('Arrêtez d''abord le projet.', 'Mode concentration / Ne pas déranger', 'Texte de 3 à 300 caractères.', 'État de la sécurité', 'Corrigé :'); $miss = @($keys | Where-Object { -not $html.Contains(($_ | ConvertTo-Json) + ':') }); @{ ok = ($miss.Count -eq 0 -and $html.Contains('Disque (.+) presque plein') -and $html.Contains('Rapport du mois prêt')); actual = "manquants : $($miss.Count)" } }
T 'Langues : dictionnaires toujours complets' 'même nombre' { $m = [regex]::Matches($html, 'const I18N_(ES|AR|SW|EN)_N=(\d+)'); $v = @($m | ForEach-Object { $_.Groups[2].Value } | Select-Object -Unique); @{ ok = ($m.Count -eq 4 -and $v.Count -eq 1 -and [int]$v[0] -ge 3150); actual = ($v -join ',') } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup).Count)" } }
T ('Version ' + $StonyVer + ' annoncée par le service') 'version>=1.10.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.10.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1100.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
