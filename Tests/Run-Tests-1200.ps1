# Tests 1.20.0 : conformité Microsoft Store (règles 10.2.3, 10.2.7, 10.2.8, 11.16, 10.6.3) — édition Store simulée.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1200.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1200-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd
$env:STONY_TEST_PACKAGED = '1'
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
$man = [IO.File]::ReadAllText((Join-Path $root 'Store\AppxManifest.template.xml'))
$fiche = [IO.File]::ReadAllText((Join-Path $root 'Store\FICHE-STORE.md'))
$hl = (Api 'GET' '/api/health' $null).json
T 'Édition Store simulée' 'packaged' { @{ ok = ([bool]$hl.packaged); actual = "$($hl.packaged)" } }

T '10.6.3 : le paquet ne demande que runFullTrust' 'une capacité' { $caps = @([regex]::Matches($man, 'Capability Name="([^"]+)"') | ForEach-Object { $_.Groups[1].Value }); @{ ok = (($caps -join ',') -eq 'runFullTrust'); actual = ($caps -join ',') } }
T '10.2.3 : l''édition Store n''installe pas Ollama elle-même (page officielle à la place)' 'refus expliqué' { $r = Api 'POST' '/api/ai/install' @{ confirm = $true }; @{ ok = ($r.code -eq 400 -and [string]$r.json.error -match 'n.installe pas lui-même' -and [string]$r.json.error -match 'page officielle'); actual = "$($r.code) $($r.json.error)" } }
T '10.2.3 : outils de fabricants : page officielle, pas d''installation' 'code' { @{ ok = ($srvTxt -match "if \(\`$S\.Packaged\) \{ \`$pg = \`$VendorPages" -and @([regex]::Matches($srvTxt, 'https://[a-z.]+(intel|dell|lenovo)\.com')).Count -ge 3); actual = 'ok' } }
T '10.2.7 : pas de tâche Windows dans l''édition Store (désinstallation propre)' 'unsupported' { $r = (Api 'GET' '/api/repairtask' $null).json; @{ ok = ($r.state -eq 'unsupported' -and -not $r.on -and [string]$r.text -match 'désinstallation'); actual = "$($r.state) $($r.on)" } }
T '10.2.8 : « PC lent » ne modifie pas le registre dans l''édition Store (Paramètres à la place)' 'refus expliqué' { $r = Api 'POST' '/api/oldpc/lite' @{ action = 'apply' }; @{ ok = ($r.code -eq 400 -and [string]$r.json.error -match 'Paramètres Windows'); actual = "$($r.code) $($r.json.error)" } }
T '10.2.8 : tous les réglages du compte passent par les Paramètres dans l''édition Store' '12 réglages' { $n = ([regex]::Match($srvTxt, '\$PkgRegOpen = @\{([^}]*)\}').Groups[1].Value -split ';').Count; $g = @('AfRunMove', 'ToastSet', 'BrPolicyPlan') | Where-Object { $srvTxt -notmatch ("function $_[^\n]*\n?[^\n]*PkgRegBlocked") }; @{ ok = ($n -eq 12 -and $g.Count -eq 0 -and $srvTxt -match "'dark_mode' \{ if \(PkgRegBlocked 'dark_mode'\)" -and $srvTxt -match "startup_disable' -and \(PkgRegBlocked 'startup'\)"); actual = "$n ; sans garde : $($g -join ',')" } }

$r1 = Api 'POST' '/api/ai/report' @{ reason = 'harmful'; mode = 'local'; includeText = $false; text = 'TEXTE-SECRET-123' }
T '11.16 : signaler une réponse de l''IA (sans le texte par défaut)' 'noté, sans texte' { $t = [IO.File]::ReadAllText((Join-Path $sd 'ai-reports.jsonl')); @{ ok = ($r1.code -eq 200 -and $t -match '"reason":"harmful"' -and $t -notmatch 'TEXTE-SECRET'); actual = "$($r1.code)" } }
$r2 = Api 'POST' '/api/ai/report' @{ reason = 'wrong'; mode = 'cloud'; includeText = $true; text = 'Réponse fausse ABC' }
T '11.16 : le texte n''est joint que si la case est cochée' 'texte joint' { $t = [IO.File]::ReadAllText((Join-Path $sd 'ai-reports.jsonl')); @{ ok = ($t -match 'Réponse fausse ABC' -and [uri]::UnescapeDataString([string]$r2.json.url) -match 'Réponse fausse ABC'); actual = "$($r2.json.count)" } }
T '11.16 : STONY AI n''envoie rien : il prépare une page publique de signalement' 'github issues' { @{ ok = ([string]$r1.json.url -like 'https://github.com/elie595/STONY-AI/issues/new?*' -and [uri]::UnescapeDataString([string]$r1.json.url) -notmatch 'TEXTE-SECRET'); actual = ([string]$r1.json.url).Substring(0, 60) } }
T '11.16 : raison inconnue refusée' '400' { $r = Api 'POST' '/api/ai/report' @{ reason = 'xx' }; @{ ok = ($r.code -eq 400); actual = "$($r.code)" } }
T '11.16 : bouton « Signaler cette réponse » sur chaque réponse de l''IA' 'interface' { @{ ok = ($html -match 'function aiReportRow' -and $html -match "aiReportRow\(a,"); actual = 'ok' } }
T '10.5 : les signalements apparaissent dans « Ce que STONY AI garde » et dans « Tout effacer »' '11 catégories' { $inv = (Api 'GET' '/api/privacy/inventory' $null).json; @{ ok = (@($inv.items).Count -ge 11 -and @($inv.items | Where-Object id -eq 'aireports')[0].files -eq 1 -and ([regex]::Matches($srvTxt, "'ai-reports\.jsonl'\)\)")).Count -eq 2); actual = "$(@($inv.items).Count)" } }

T '10.1 : fiche Store exacte (5 langues, fermeture seulement si vous confirmez, IA signalable, compte facultatif)' 'fiche' { @{ ok = ($fiche -notmatch 'Interface en français et en anglais' -and $fiche -notmatch 'Ne ferme jamais vos programmes' -and $fiche -notmatch 'Never closes your programs' -and $fiche -match 'Signaler' -and $fiche -match 'Report this answer' -and $fiche -notmatch 'Aucun compte, ' -and $fiche -match '\[1\.2\d\.\d+\]'); actual = 'ok' } }
T '10.1 : 7 mots-clés au plus' '<= 7' { $kw = ([regex]::Match($fiche, '\*\*Mots-clés\*\* \[7 max\]\r?\n([^\r\n]+)').Groups[1].Value -split ','); $ke = ([regex]::Match($fiche, '\*\*Keywords\*\*\r?\n([^\r\n]+)').Groups[1].Value -split ','); @{ ok = ($kw.Count -le 7 -and $ke.Count -le 7 -and $kw.Count -ge 3); actual = "$($kw.Count) / $($ke.Count)" } }
T 'Interface : nouveaux textes traduits (es, ar, sw)' 'traduits' { $miss = @(foreach ($k in 'Signaler cette réponse', 'Faux ou trompeur', 'Ouvrir la page de signalement', 'Réponses de l''IA que vous avez signalées') { foreach ($n in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $n={"); $j = $html.IndexOf('"' + $k + '":', $i); if ($j -lt 0 -or $j -gt $html.IndexOf('};', $i)) { "$n/$k" } } }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ', ')" } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.20.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.20.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1200.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
