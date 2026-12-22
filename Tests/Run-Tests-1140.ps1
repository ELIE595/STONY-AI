# Tests 1.14.0 : efficacité permanente de la recherche (103 questions en 5 langues), vérification de STONY AI sur ce PC.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1140.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1140-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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
$bench = @(Get-Content (Join-Path $PSScriptRoot 'efficacite-recherche.txt') -Encoding UTF8 | Where-Object { $_ -match '\|' }); $bres = @()
foreach ($l in $bench) { $p = $l -split '\|'; $r = @((Api 'POST' '/api/kb/search' @{ q = $p[1]; lang = $p[0]; n = 3 }).json.items); $top = $(if ($r.Count) { $r[0].id } else { '-' }); $conf = ($r.Count -and $r[0].confident); $bres += [pscustomobject]@{ q = $p[1]; want = $p[2]; got = $top; conf = $conf; ok = ($top -eq $p[2]) -or ($p[2] -eq '-' -and -not $conf) } }
$sc = (Api 'POST' '/api/selfcheck' @{}).json

T "Recherche : au moins 98 % des $(@($bres | Where-Object want -ne '-').Count) questions trouvent la bonne fiche en premier" '>= 98 %' { $q = @($bres | Where-Object want -ne '-'); $ok = @($q | Where-Object ok).Count; @{ ok = ($ok / $q.Count -ge 0.98); actual = "$ok / $($q.Count) ; ratées : $((@($q | Where-Object { -not $_.ok }) | ForEach-Object { $_.q + ' → ' + $_.got }) -join ' | ')" } }
T 'Recherche : aucune réponse sûre d''elle pour les 10 questions hors sujet' '0' { $h = @($bres | Where-Object want -eq '-'); $bad = @($h | Where-Object { -not $_.ok }); @{ ok = ($h.Count -ge 10 -and $bad.Count -eq 0); actual = "$($bad.Count) : $(($bad | ForEach-Object { $_.q + ' → ' + $_.got }) -join ' | ')" } }
T 'Recherche : aucune mauvaise fiche donnée avec assurance' '0' { $bad = @($bres | Where-Object { $_.want -ne '-' -and -not $_.ok -and $_.conf }); @{ ok = ($bad.Count -eq 0); actual = "$($bad.Count)" } }
T 'Recherche : questions en anglais, espagnol, swahili et arabe comprises' 'toutes' { $l = @($bres | Where-Object { $_.want -ne '-' } | Select-Object -Last 8); @{ ok = (@($l | Where-Object ok).Count -eq $l.Count); actual = "$(@($l | Where-Object ok).Count) / $($l.Count)" } }
T 'Vérification : chaque lecture du système est testée (aucune fonction absente)' 'absent = 0' { $abs = @($sc.items | Where-Object st -eq 'absent'); @{ ok = ($sc.ok -and $sc.total -ge 80 -and $abs.Count -eq 0); actual = "$($sc.total) lectures ; absentes : $(($abs | ForEach-Object name) -join ', ')" } }
T 'Vérification : chaque ligne dit marche, vide ou erreur, avec sa durée' 'statuts' { $bad = @($sc.items | Where-Object { $_.st -notin 'ok', 'vide', 'erreur' -or $null -eq $_.ms }); @{ ok = ($bad.Count -eq 0 -and ($sc.okCount + $sc.empty + $sc.errors) -eq $sc.total); actual = "$($sc.okCount) ok, $($sc.empty) vides, $($sc.errors) erreurs" } }
T 'Vérification : rapport enregistré dans Rapports, sans nom d''utilisateur ni nom du PC' 'propre' { $t = [string]$sc.text; $f = [string]$sc.path; $u = [string]$env:USERNAME; $c = [string]$env:COMPUTERNAME; @{ ok = ($f -and (Test-Path -LiteralPath $f) -and $f.StartsWith($rd) -and $t -match 'aucun nom de fichier' -and (-not $u -or $t -notmatch [regex]::Escape($u)) -and (-not $c -or $t -notmatch [regex]::Escape($c))); actual = "$f" } }
T 'Vérification : le rapport peut être ouvert depuis l''appli (liste des rapports autorisés)' 'autorisé' { $d = (Api 'POST' '/api/report/open' @{ path = $sc.path }).json; @{ ok = ($d.ok -or [string]$d.error -match 'seulement sous Windows'); actual = "$($d.ok) $($d.error)" } }
T 'Vérification : en lecture seule, rien n''est réparé ni modifié' 'journal intact' { $af = Join-Path $sd 'autofix.json'; $before = $(if (Test-Path $af) { (Get-Item $af).LastWriteTime } else { $null }); $null = Api 'POST' '/api/selfcheck' @{}; $after = $(if (Test-Path $af) { (Get-Item $af).LastWriteTime } else { $null }); @{ ok = ($before -eq $after); actual = "$before / $after" } }
T 'Interface : carte « Vérifier STONY AI sur ce PC » dans Rapports, traduite' 'présente' { $ok = ($html -match 'id="selfcheck-card"' -and $html -match 'function selfCheck' -and $html -match 'function selfCopy'); $i = $html.IndexOf('const I18N_SW={'); $tr = ($html.IndexOf('"Vérifier STONY AI sur ce PC":', $i) -gt 0); @{ ok = ($ok -and $tr); actual = "$ok $tr" } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.14.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.14.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1140.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
