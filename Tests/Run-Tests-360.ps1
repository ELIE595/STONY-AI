# Tests 1.0.0 : édition Microsoft Store — mode empaqueté, manifeste, icônes, script de paquet, lanceur.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-360.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-360-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$hm = Join-Path $tmp 'home'; $env:STONY_TEST_HOME = $hm; $env:USERPROFILE = $hm; New-Item -ItemType Directory -Path (Join-Path $hm 'Downloads'), (Join-Path $hm 'Documents') -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
$env:STONY_TEST_PACKAGED = '1'; $env:STONY_TEST_ONBOARD = '1'; $env:STONY_REPORTS_DIR = Join-Path $tmp 'Rapports'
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
# 1. Mode empaqueté (édition Store) vu par l'app
$h = Api 'GET' '/api/health' $null
T 'Store : /api/health répond et signale l''édition Store' 'packaged = true' { @{ ok = ($h.code -eq 200 -and $h.json.packaged -eq $true -and $h.json.version -eq $StonyVer); actual = "$($h.code) packaged=$($h.json.packaged) v$($h.json.version)" } }
$us = Api 'GET' '/api/update/scan' $null
T 'Store : la recherche de mise à jour renvoie vers le Store' 'packaged + note Store' { @{ ok = ($us.json.packaged -eq $true -and [string]$us.json.note -match 'Microsoft Store' -and $null -eq $us.json.newest); actual = [string]$us.json.note } }
$ua = Api 'POST' '/api/update/apply' @{ path = (Join-Path $hm 'Downloads\STONY-AI-9.9.9-complet.zip') }
T 'Store : la mise à jour par zip est refusée' 'refus' { @{ ok = ($ua.json.ok -ne $true -and [string]$ua.json.error -match 'Store'); actual = "$($ua.code) $($ua.json.error)" } }
$st = Api 'GET' '/api/selftest' $null
T 'Store : auto-test, démarrage avec Windows expliqué' 'ok + Paramètres Windows' { $i = @($st.json.items | Where-Object id -eq 'autostart') | Select-Object -First 1; @{ ok = ($i.status -eq 'ok' -and [string]$i.detail + [string]$i.message + [string]$i.text -match 'Démarrage'); actual = "$($i.status) | $(($i | ConvertTo-Json -Compress).Substring(0, [Math]::Min(160, ($i | ConvertTo-Json -Compress).Length)))" } }
$fb = Api 'POST' '/api/fullcheck/block' @{ id = 'installation' }
T 'Store : Contrôle complet, bloc Installation adapté' '« Édition Microsoft Store » ok' { $txt = $fb.text; @{ ok = ($fb.code -eq 200 -and $txt.Contains('Édition Microsoft Store')); actual = "$($fb.code) $([regex]::Match($txt, 'Édition Microsoft Store[^"]{0,40}').Value)" } }
# 2. Manifeste
$man = [IO.File]::ReadAllText((Join-Path $store 'AppxManifest.template.xml'))
T 'Manifeste : XML bien formé' 'lecture XML sans erreur' { $x = [xml]$man; @{ ok = ($x.Package.Identity -ne $null); actual = 'ok' } }
T 'Manifeste : 4 champs à remplir par le script' '{IDENTITY_NAME} {PUBLISHER} {VERSION} {PUBLISHER_DISPLAY_NAME}' { $m = @('{IDENTITY_NAME}', '{PUBLISHER}', '{VERSION}', '{PUBLISHER_DISPLAY_NAME}') | Where-Object { -not $man.Contains($_) }; @{ ok = ($m.Count -eq 0); actual = "manquants : $($m -join ', ')" } }
T 'Manifeste : full trust, sans unvirtualizedResources (refusée par Microsoft, 1.20.0)' 'runFullTrust seul' { $ok = $man.Contains('Windows.FullTrustApplication') -and $man.Contains('rescap:Capability Name="runFullTrust"') -and -not $man.Contains('Capability Name="unvirtualizedResources"') -and $man -notmatch 'WriteVirtualization>\s*disabled'; @{ ok = $ok; actual = "$ok" } }
T 'Manifeste : démarrage avec Windows désactivé par défaut' 'startupTask Enabled=false' { @{ ok = ($man -match 'StartupTask[^>]*Enabled="false"'); actual = [regex]::Match($man, '<uap5:StartupTask[^>]*>').Value } }
T 'Manifeste : Windows 10 2004 minimum, FR et EN' 'MinVersion 10.0.19041.0' { @{ ok = ($man.Contains('MinVersion="10.0.19041.0"') -and $man.Contains('fr-FR') -and $man.Contains('en-US')); actual = 'vérifié' } }
T 'Manifeste : chaque image citée existe' 'aucune image manquante' { $miss = @([regex]::Matches($man, '"(Assets\\[^"]+\.png)"') | ForEach-Object { $_.Groups[1].Value } | Where-Object { -not (Test-Path -LiteralPath (Join-Path $store $_)) }); @{ ok = ($miss.Count -eq 0); actual = "manquantes : $($miss -join ', ')" } }
# 3. Icônes aux tailles exigées
function PngSize($p) { $b = [IO.File]::ReadAllBytes($p); $w = ([int]$b[16] -shl 24) -bor ([int]$b[17] -shl 16) -bor ([int]$b[18] -shl 8) -bor [int]$b[19]; $hh = ([int]$b[20] -shl 24) -bor ([int]$b[21] -shl 16) -bor ([int]$b[22] -shl 8) -bor [int]$b[23]; "$($w)x$($hh)" }
$want = [ordered]@{ 'Assets\Square44x44Logo.png' = '44x44'; 'Assets\Square71x71Logo.png' = '71x71'; 'Assets\Square150x150Logo.png' = '150x150'; 'Assets\Square310x310Logo.png' = '310x310'; 'Assets\Wide310x150Logo.png' = '310x150'; 'Assets\StoreLogo.png' = '50x50'; 'Assets\SplashScreen.png' = '620x300'; 'Listing\Store-logo-300x300.png' = '300x300' }
foreach ($n in 16, 24, 32, 48, 256) { $want["Assets\Square44x44Logo.targetsize-$n.png"] = "$($n)x$n"; $want["Assets\Square44x44Logo.targetsize-$($n)_altform-unplated.png"] = "$($n)x$n" }
T 'Icônes : 18 images PNG aux tailles exactes' 'toutes conformes' { $bad = @(); foreach ($k in $want.Keys) { $p = Join-Path $store ($k -replace '\\', [IO.Path]::DirectorySeparatorChar); if (-not (Test-Path -LiteralPath $p)) { $bad += "$k absente" } elseif ((PngSize $p) -ne $want[$k]) { $bad += "$k = $(PngSize $p)" } }; @{ ok = ($bad.Count -eq 0 -and $want.Count -eq 18); actual = $(if ($bad) { $bad -join '; ' } else { "$($want.Count) conformes" }) } }
# 4. Script de paquet et lanceur
$bp = Join-Path $store 'Build-MSIX.ps1'; $bs = [IO.File]::ReadAllText($bp)
T 'Build-MSIX : script sans erreur de syntaxe' '0 erreur' { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($bp, [ref]$null, [ref]$e); @{ ok = ($e.Count -eq 0); actual = "$($e.Count) erreur(s)" } }
T 'Build-MSIX : compile les 2 lanceurs puis fabrique le .msix' 'csc + SILENT + makeappx pack' { $ok = $bs.Contains('csc.exe') -and $bs.Contains('/define:SILENT') -and $bs.Contains('StonyStartup.exe') -and $bs -match 'makeappx' -and $bs -match "'pack'|pack /"; @{ ok = $ok; actual = "$ok" } }
T 'Build-MSIX : outil Microsoft vérifié (signature)' 'Get-AuthenticodeSignature + Microsoft' { @{ ok = ($bs.Contains('Get-AuthenticodeSignature') -and $bs.Contains('O=Microsoft Corporation')); actual = 'vérifié' } }
T 'Build-MSIX : n''embarque ni installateur ni désinstallateur' 'liste fermée' { @{ ok = (-not ($bs -match "'Install-STONY-AI\.ps1'|Uninstall")); actual = 'vérifié' } }
T 'Build-MSIX : refuse des identifiants mal formés' 'validation Publisher CN=' { @{ ok = ($bs -match "CN=" -and $bs -match 'throw|exit 1'); actual = 'vérifié' } }
$cs = [IO.File]::ReadAllText((Join-Path $store 'Launcher\StonyLauncher.cs'))
T 'Lanceur : PowerShell de System32, -Gui ou -NoBrowser' 'chemin fixe + 2 modes' { $ok = $cs.Contains('WindowsPowerShell') -and $cs.Contains('-Gui') -and $cs.Contains('-NoBrowser') -and $cs.Contains('#if SILENT') -and $cs.Contains('StonyAI.ps1'); @{ ok = $ok; actual = "$ok" } }
# 5. Documents de publication
$ph = [IO.File]::ReadAllText((Join-Path $root 'docs\privacy.html'))
T 'Confidentialité : page web FR + EN, 5 cas, contact renseigné' 'privacy.html complète' { @{ ok = ($ph.StartsWith('<!DOCTYPE html>') -and $ph.Contains('lang="fr"') -and $ph.Contains('Privacy') -and $ph.Contains('cinq cas') -and $ph.Contains('five cases') -and $ph.Contains('mailto:eliestone27@gmail.com') -and -not $ph.Contains('[ADRESSE_')); actual = 'vérifié' } }
$fiche = [IO.File]::ReadAllText((Join-Path $store 'FICHE-STORE.md')); $guide = [IO.File]::ReadAllText((Join-Path $store 'PUBLIER-SUR-LE-STORE.md'))
T 'Fiche Store : FR, EN, justification des capacités restreintes' 'textes prêts' { @{ ok = ($fiche.Contains('## Français') -and $fiche.Contains('## English') -and $fiche.Contains('Restricted capability justification') -and $fiche.Contains('runFullTrust')); actual = 'vérifié' } }
T 'Guide : 7 étapes + essai privé' 'étapes 0 à 7' { $n = @(0..7 | Where-Object { $guide.Contains("## Étape $_ ") }).Count; @{ ok = ($n -eq 8 -and $guide.Contains('Smart App Control')); actual = "$n étapes" } }
T 'Version : 4 chiffres pour le Store' "$StonyVer.0" { @{ ok = ($StonyVer -match '^\d+\.\d+\.\d+$' -and $bs -match '\.0"'); actual = "$StonyVer.0" } }
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
Remove-Item Env:STONY_TEST_PACKAGED -ErrorAction SilentlyContinue
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-360.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
