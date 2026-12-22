# Tests 1.1.0 : diagnostic vieux PC, mode « PC lent », vérification des mises à jour au démarrage, thème de Windows, anglais.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-110.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-110-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$env:STONY_FAKE_OLDPC = (@{ media = 'HDD'; bus = 'SATA'; diskName = 'WDC WD5000'; ramGb = 4; slots = 2; usedSlots = 1; maxRamGb = 16; cpu = 'Intel Core i3-2120'; cores = 2; logical = 2; osName = 'Microsoft Windows 10 Famille'; build = 19045; bootSec = 145; boots = @(@{ at = '2026-12-01T08:00:00'; sec = 150 }, @{ at = '2026-12-02T08:00:00'; sec = 140 }); bootLog = $true; startupCount = 14; freePct = 8; freeGb = 9; diskHealth = 'ok'; tempMax = 84; uptimeDays = 9; crashes30 = 3 } | ConvertTo-Json -Compress -Depth 4)
$env:STONY_FAKE_UPDCHK = (@{ wu = @('Mise à jour cumulative 2026-12', 'Définitions Microsoft Defender'); sw = @('Google Chrome', 'VLC media player', '7-Zip') } | ConvertTo-Json -Compress)
$env:STONY_FAKE_WINTHEME = '{"dark":true,"accent":"#0078d4","highContrast":false}'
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

$store = Join-Path $root 'Store'
# 1. Diagnostic vieux PC
$d = (Api 'GET' '/api/oldpc' $null).json
T 'Vieux PC : diagnostic en lecture seule' 'ok + causes + note' { @{ ok = ($d.ok -eq $true -and @($d.causes).Count -ge 5 -and [string]$d.note -match 'lecture seule'); actual = "$(@($d.causes).Count) cause(s) ; score $($d.score)" } }
T 'Vieux PC : disque dur mécanique = cause n°1' '1re cause = hdd (crit, matériel)' { $c = @($d.causes)[0]; @{ ok = ($c.id -eq 'hdd' -and $c.level -eq 'crit' -and $c.kind -eq 'materiel' -and [string]$c.fix -match 'SSD'); actual = "$($c.id) / $($c.level) / $($c.kind)" } }
T 'Vieux PC : mémoire 4 Go, emplacement libre signalé' 'ram warn + emplacement libre + 16 Go' { $c = @($d.causes | Where-Object id -eq 'ram')[0]; @{ ok = ($c.level -eq 'warn' -and [string]$c.fix -match '1 emplacement' -and [string]$c.fix -match '16 Go'); actual = [string]$c.fix } }
T 'Vieux PC : démarrage, programmes, place, chaleur, plantages, redémarrage' 'toutes les causes attendues' { $ids = @($d.causes | ForEach-Object id); $want = 'boot', 'startup', 'space', 'heat', 'crash', 'uptime', 'cpu', 'win10', 'lite'; $miss = @($want | Where-Object { $ids -notcontains $_ }); @{ ok = ($miss.Count -eq 0); actual = "présentes : $($ids -join ',') ; manquantes : $($miss -join ',')" } }
T 'Vieux PC : ordre crit > warn > info' 'trié par importance' { $r = @{ crit = 0; warn = 1; info = 2 }; $lv = @($d.causes | ForEach-Object { $r[[string]$_.level] }); $sorted = $true; for ($i = 1; $i -lt $lv.Count; $i++) { if ($lv[$i] -lt $lv[$i - 1]) { $sorted = $false } }; @{ ok = $sorted; actual = ($d.causes | ForEach-Object level) -join ',' } }
T 'Vieux PC : Windows 10 → mises à jour de sécurité jusqu''au 12 octobre 2027' 'ESU 2027' { $c = @($d.causes | Where-Object id -eq 'win10')[0]; @{ ok = ([string]$c.text -match '12 octobre 2027' -and $c.action -eq 'esu'); actual = [string]$c.text } }
T 'Vieux PC : matériel à prévoir listé' 'SSD + mémoire' { $h = @($d.hardware) -join ' | '; @{ ok = ($h -match 'SSD' -and $h -match 'mémoire'); actual = $h.Substring(0, [math]::Min(140, $h.Length)) } }
T 'Vieux PC : faits du PC renvoyés' 'HDD, 4 Go, build 19045' { $f = $d.facts; @{ ok = ($f.media -eq 'HDD' -and [double]$f.ramGb -eq 4 -and [int]$f.build -eq 19045 -and [int]$f.bootSec -eq 145); actual = "$($f.media) $($f.ramGb) Go $($f.build) $($f.bootSec) s" } }
# 2. Mode « PC lent » (annulable)
$h0 = (Api 'GET' '/api/health' $null).json
$a = (Api 'POST' '/api/oldpc/lite' @{ action = 'apply' }).json
$reg = Get-Content -LiteralPath (Join-Path $tmp 'STONY AI\fake-registry.json') -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json
T 'Mode PC lent : activé, effets visuels et transparence réglés' 'VisualFXSetting=2, EnableTransparency=0' { @{ ok = ($a.ok -eq $true -and [int]$reg.VisualFXSetting -eq 2 -and [int]$reg.EnableTransparency -eq 0 -and @($a.done).Count -eq 3); actual = "fx=$($reg.VisualFXSetting) transp=$($reg.EnableTransparency) ; $(@($a.done) -join ' ; ')" } }
$d2 = (Api 'GET' '/api/oldpc' $null).json
T 'Mode PC lent : état visible, conseil retiré' 'lite.on + plus de cause lite' { @{ ok = ($d2.lite.on -eq $true -and -not @($d2.causes | Where-Object id -eq 'lite').Count -and $d2.compare.text); actual = "on=$($d2.lite.on) ; $($d2.compare.text)" } }
$a2 = (Api 'POST' '/api/oldpc/lite' @{ action = 'apply' }).json
T 'Mode PC lent : deuxième activation sans effet' 'already' { @{ ok = ($a2.already -eq $true); actual = [string]$a2.text } }
$undoR = (Api 'POST' '/api/oldpc/lite' @{ action = 'undo' }).json
$reg2 = Get-Content -LiteralPath (Join-Path $tmp 'STONY AI\fake-registry.json') -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json
T 'Mode PC lent : annulation complète' 'réglages retirés (absents avant)' { @{ ok = ($undoR.ok -eq $true -and $null -eq $reg2.VisualFXSetting -and $null -eq $reg2.EnableTransparency -and -not (Test-Path -LiteralPath (Join-Path $tmp 'STONY AI\oldpc-lite.json'))); actual = "fx=$($reg2.VisualFXSetting) transp=$($reg2.EnableTransparency)" } }
T 'Mode PC lent : action inconnue refusée' '400' { $r = Api 'POST' '/api/oldpc/lite' @{ action = 'format-c' }; @{ ok = ($r.code -eq 400); actual = "$($r.code)" } }
T 'Mode PC lent : noté dans le journal' 'Activé + Annulé' { $au = (Api 'GET' '/api/audit' $null).text; @{ ok = ($au -match 'Mode PC lent' -and $au -match 'Annul'); actual = 'journal lu' } }
# 3. Rapport imprimable
$rp = (Api 'POST' '/api/oldpc/report' @{}).json
T 'Rapport vieux PC : fichier HTML créé' 'bilan-vieux-pc-*.html avec causes' { $ok = $rp.ok -and (Test-Path -LiteralPath $rp.path); $txt = if ($ok) { [IO.File]::ReadAllText($rp.path) } else { '' }; @{ ok = ($ok -and $txt.Contains('Bilan vieux PC') -and $txt.Contains('SSD') -and $txt.Contains('Matériel à prévoir')); actual = [string]$rp.name } }
T 'Rapport vieux PC : ouvrable par les routes de rapport' 'path accepté par /api/report/pdf' { $r = Api 'POST' '/api/report/pdf' @{ path = [string]$rp.path }; @{ ok = ($r.json.error -notmatch 'Rapport introuvable'); actual = "$($r.code) $($r.json.error)" } }
# 4. Vérification des mises à jour au démarrage
$v0 = (Api 'GET' '/api/updcheck' $null).json
T 'Mises à jour au démarrage : désactivé par défaut' 'enabled=false' { @{ ok = ($v0.enabled -eq $false -and [string]$v0.note -match 'Rien n'); actual = "enabled=$($v0.enabled)" } }
$r0 = (Api 'POST' '/api/updcheck/run' @{ auto = $true }).json
T 'Mises à jour au démarrage : rien lancé si désactivé' 'ran=false (off)' { @{ ok = ($r0.ran -eq $false -and $r0.reason -eq 'off'); actual = "ran=$($r0.ran) $($r0.reason)" } }
$v1 = (Api 'POST' '/api/updcheck' @{ enabled = $true }).json
$r1 = (Api 'POST' '/api/updcheck/run' @{ auto = $true }).json
T 'Mises à jour au démarrage : recherche seule, résultat clair' '2 Windows + 3 logiciels, rien installé' { @{ ok = ($v1.enabled -eq $true -and $r1.ran -eq $true -and [int]$r1.last.wu -eq 2 -and [int]$r1.last.sw -eq 3 -and [string]$r1.last.text -match 'Rien n'); actual = [string]$r1.last.text } }
T 'Mises à jour au démarrage : aucune installation lancée' 'winget-calls.txt absent' { @{ ok = (-not (Test-Path -LiteralPath (Join-Path $tmp 'STONY AI\winget-calls.txt'))); actual = 'vérifié' } }
$al = $null; for ($w = 0; $w -lt 25; $w++) { Start-Sleep -Seconds 1; $al = (Api 'GET' '/api/notifications' $null).text; if ($al -match 'Mises à jour disponibles') { break } }
T 'Mises à jour au démarrage : notification envoyée' 'alerte « Mises à jour disponibles »' { @{ ok = ($al -match 'Mises à jour disponibles'); actual = $(if ($al) { $al.Substring(0, [math]::Min(120, $al.Length)) } else { 'vide' }) } }
[void](Api 'POST' '/api/updcheck' @{ enabled = $false })
# 5. Thème de Windows
$wt = (Api 'GET' '/api/wintheme' $null).json
T 'Thème de Windows : sombre + couleur d''accentuation' 'dark=true, #0078d4' { @{ ok = ($wt.dark -eq $true -and $wt.accent -eq '#0078d4' -and $wt.highContrast -eq $false); actual = "dark=$($wt.dark) accent=$($wt.accent)" } }

$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
function JsJson($name) { $i = $html.IndexOf("const $name="); if ($i -lt 0) { return $null }; $i += $name.Length + 7; $j = $html.IndexOf("`n", $i); $txt = $html.Substring($i, $j - $i).TrimEnd(';'); $k = $txt.IndexOf('.map('); if ($k -gt 0) { $txt = $txt.Substring(0, $k) }; $txt | ConvertFrom-Json }
function JsDict($name) { $h = New-Object Collections.Hashtable ([StringComparer]::Ordinal); $i = $html.IndexOf("const $name="); $j = $html.IndexOf("`n", $i); $line = $html.Substring($i, $j - $i); foreach ($m in [regex]::Matches($line, '"((?:[^"\\]|\\.)*)":"((?:[^"\\]|\\.)*)"')) { $h[[regex]::Unescape($m.Groups[1].Value)] = [regex]::Unescape($m.Groups[2].Value) }; $h }
$UI = JsDict 'EN_UI'; $BE = JsDict 'EN_BE'
$PFX = @($UI.Keys | Where-Object { $_ -match '[:«]$' } | Sort-Object Length -Descending)
$RX = @(JsJson 'EN_BE_R' | ForEach-Object { , @([regex]::new([string]$_[0]), [string]$_[1]) })
$SUBD = New-Object Collections.Hashtable ([StringComparer]::Ordinal); foreach ($k in $UI.Keys) { if ($k.Length -ge 20) { $SUBD[$k] = $UI[$k] } }; foreach ($k in $BE.Keys) { $SUBD[$k] = $BE[$k] }
$SUB = @($SUBD.Keys | Where-Object { $_.Length -ge 14 } | Sort-Object Length -Descending)
function Tr([string]$t) {
    $k = ($t -replace '\s+', ' ').Trim(); if (-not $k) { return $k }
    if ($UI.ContainsKey($k)) { return $UI[$k] }; if ($BE.ContainsKey($k)) { return $BE[$k] }
    $v = $k; foreach ($p in $PFX) { if ($v.Length -gt $p.Length -and $v.StartsWith($p, [StringComparison]::Ordinal)) { $v = $UI[$p] + $v.Substring($p.Length); break } }
    foreach ($s in $SUB) { if ($v.Contains($s)) { $v = $v.Replace($s, $SUBD[$s]) } }
    foreach ($r in $RX) { $v = $r[0].Replace($v, $r[1]) }; $v
}
$frRx = [regex]'(?i)[éèêàùçôû]|\b(le|la|les|des|du|une|est|pour|avec|dans|vous|votre|aucun|aucune|rien|pas)\b'
function Cover($label, $texts, [int]$min) {
    $fr = @($texts | Where-Object { $_ -and $frRx.IsMatch([string]$_) } | Select-Object -Unique)
    $left = @($fr | Where-Object { $tr = [string](Tr ([string]$_)); $tr = $tr -replace '\b\d{1,2} (janvier|février|mars|avril|mai|juin|juillet|août|septembre|octobre|novembre|décembre)\b', ''; $frRx.IsMatch($tr) })
    $pct = if ($fr.Count) { [math]::Round(100 * ($fr.Count - $left.Count) / $fr.Count) } else { 100 }
    T "Anglais : $label ($min % mini)" "$min %" { @{ ok = ($fr.Count -gt 0 -and $pct -ge $min); actual = "$pct % de $($fr.Count) textes" + $(if ($left.Count) { ' ; reste : ' + (($left | Select-Object -First 2) -join ' | ').Substring(0, [math]::Min(160, (($left | Select-Object -First 2) -join ' | ').Length)) } else { '' }) } }.GetNewClosure()
}
# 6. Anglais : textes du bilan, du mode « PC lent » et de la vérification des mises à jour
$dEn = (Api 'GET' '/api/oldpc' $null).json
Cover 'bilan vieux PC' (@($dEn.verdict; $dEn.note; $dEn.causes | ForEach-Object { $_.title; $_.text; $_.fix }; $dEn.hardware; $dEn.good; $d2.compare.text)) 100
$ucEn = (Api 'GET' '/api/updcheck' $null).json
Cover 'mode PC lent et mises à jour au démarrage' (@($a.text; $a.done; $ucEn.note; $ucEn.last.text)) 100
T 'Anglais : phrase du bilan bien traduite' 'Main cause: Windows is on a mechanical hard drive.' { $v = Tr ([string]$dEn.verdict); @{ ok = ($v -eq 'Main cause: Windows is on a mechanical hard drive.'); actual = $v } }
T 'Anglais : mémoire limitée (valeur conservée)' 'Limited memory (4 GB)' { $v = Tr 'Mémoire vive limitée (4 Go)'; @{ ok = ($v -eq 'Limited memory (4 GB)'); actual = $v } }
# 7. Interface : cartes et accessibilité présentes
T 'Interface : carte « Bilan vieux PC » et ses actions' 'oldpc-card + runOldPc + ESU' { @{ ok = ($html.Contains('id="oldpc-card"') -and $html.Contains('function runOldPc(') -and $html.Contains("openSet('windowsupdate')") -and $html.Contains('function oldPcShare(')); actual = 'marqueurs' } }
T 'Interface : carte « Vérifier au démarrage »' 'updchk-card + uc-on' { @{ ok = ($html.Contains('id="updchk-card"') -and $html.Contains('id="uc-on"')); actual = 'marqueurs' } }
T 'Interface : thème « Comme Windows » et couleur de Windows' 'theme-sel auto + useWinAccent' { @{ ok = ($html.Contains('<option value="auto">Comme Windows</option>') -and $html.Contains('function useWinAccent(') -and $html.Contains("prefers-color-scheme: dark)').addEventListener('change'")); actual = 'marqueurs' } }
T 'Interface : lien d''évitement et mode contraste de Windows' 'skip + forced-colors' { @{ ok = ($html.Contains('class="skip" href="#main"') -and $html.Contains('<main id="main"') -and $html.Contains('@media (forced-colors: active)')); actual = 'marqueurs' } }
T 'Interface : visite guidée avec l''étape bilan vieux PC' 'TOUR2 + oldpc-card + flèches' { @{ ok = ($html.Contains("const TOUR2=") -and $html.Contains("'diag','oldpc-card'") -and $html.Contains("ArrowRight")); actual = 'marqueurs' } }
T ('Version 1.1.0 ou plus récente annoncée par le service') '>= 1.1.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.1.0'); actual = "version=$($r.version)" } }
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-110.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
