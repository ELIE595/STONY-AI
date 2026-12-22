# Tests 2.34 : réparations lot 3 (8 réparations, 8 détecteurs ; 25 réparations sur 25).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-234.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-234-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47969; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
Set-Content -LiteralPath $lmScript -Value @'
param($port, $log)
$l = [Net.HttpListener]::new(); $l.Prefixes.Add("http://127.0.0.1:$port/"); $l.Start()
while ($true) {
    $c = $l.GetContext(); $p = $c.Request.Url.AbsolutePath; $out = ''
    if ($p -eq '/v1/models') { $out = '{"data":[{"id":"qwen2.5-7b-instruct"},{"id":"llama-3.2-3b"}]}'; $c.Response.ContentType = 'application/json' }
    elseif ($p -eq '/v1/chat/completions') {
        $sr = New-Object IO.StreamReader($c.Request.InputStream, [Text.Encoding]::UTF8); $body = $sr.ReadToEnd(); [IO.File]::WriteAllText($log, $body); $j = $body | ConvertFrom-Json
        if ($j.stream) { $c.Response.ContentType = 'text/event-stream'; $out = "data: {`"choices`":[{`"delta`":{`"content`":`"Bonjour `"}}]}`n`ndata: {`"choices`":[{`"delta`":{`"content`":`"STONY`"}}]}`n`ndata: [DONE]`n`n" }
        else { $c.Response.ContentType = 'application/json'; $out = '{"choices":[{"message":{"content":"Résumé par LM Studio : imprimante débloquée."}}]}' }
    } else { $c.Response.StatusCode = 404 }
    $b = [Text.Encoding]::UTF8.GetBytes($out); $c.Response.ContentLength64 = $b.Length; $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close()
}
'@
$lmArgs = @{ FilePath = (Get-Process -Id $PID).Path; ArgumentList = @('-NoProfile', '-File', $lmScript, $lmPort, $lmLog); PassThru = $true }; if ($IsWindows -or $PSVersionTable.PSVersion.Major -lt 6) { $lmArgs.WindowStyle = 'Hidden' }
$lmProc = Start-Process @lmArgs; Start-Sleep -Seconds 2
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), (@{ enabled = $true; monthlyReport = $false } | ConvertTo-Json))
$env:STONY_FAKE_REPAIR = 'ok'; $env:STONY_FAKE_PRINTJOBS = '[2]'; $env:STONY_FAKE_SVC_AUDIOSRV = 'Running,Automatic'; $env:STONY_FAKE_SVC_WSEARCH = 'Stopped,Disabled'
$env:STONY_FAKE_WUFAIL = '[]'
$env:STONY_FAKE_WIFIDROPS = '0'; $env:STONY_FAKE_CRASHCOUNT = '3'; $env:STONY_FAKE_NTFSERR = '2'; $env:STONY_FAKE_SYSFREEPCT = '3.4'; $env:STONY_FAKE_PAGEFILE = '0,512'; $env:STONY_FAKE_DEFAGE = '9'; $env:STONY_FAKE_FWOFF = '1'; $env:STONY_FAKE_SUSPTASKS = '2'; $env:STONY_FAKE_TDR = '4'; $env:STONY_FAKE_PROXYFILE = (Join-Path $tmp 'none.json'); $env:STONY_FAKE_RUNFILE = ''; $env:STONY_FAKE_ONEDRIVE = '{"installed":false,"configured":false,"running":false}'; $env:STONY_FAKE_APPCRASH = '[]'; $env:STONY_FAKE_REBOOTPENDING = '0'; $env:STONY_FAKE_EXPLORER_HUNG = '0'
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





function Dry($id, $rp) { (Api 'POST' '/api/repairs' @{ id = $id; restore = $rp; dryRun = $true }).json.script }
$new = 'disk_check', 'cleanup_updates', 'pagefile_auto', 'defender_update', 'firewall_on', 'defender_scan', 'usb_suspend_off', 'gpu_updates'
$cat = @((Api 'GET' '/api/repairs' $null).json.catalog)
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Catalogue : 95 réparations écrites à l''avance (21 + 3 en 1.4.0 + 4 en 1.11.0 + 2 en 1.11.1 + 19 en 1.12.0 + 46 en 1.13.0)' '13 + 8 + 3 + 4 + 2 + 19 + 46' { $ids = @($cat | ForEach-Object id); @{ ok = ($ids.Count -eq 95 -and -not @($new | Where-Object { $ids -notcontains $_ }).Count); actual = "$($ids.Count) : " + ($new | Where-Object { $ids -notcontains $_ }) -join ',' } }
T 'Scripts : valides en PowerShell, avec et sans point de restauration' '0 erreur' { $errs = @(); foreach ($id in $new) { foreach ($rp in $true, $false) { $sc = Dry $id $rp; $e = $null; [void][Management.Automation.Language.Parser]::ParseInput($sc, [ref]$null, [ref]$e); if (-not $sc -or $e.Count) { $errs += "$id/$rp : $($e[0].Message)" } } }; @{ ok = (-not $errs.Count); actual = $(if ($errs.Count) { $errs -join ' | ' } else { '16 scripts valides' }) } }
T 'Vérification du disque : en ligne, sans blocage' 'chkdsk /scan, pas de /f' { $sc = Dry 'disk_check' $false; @{ ok = ($sc -match 'chkdsk\.exe' -and $sc -match '/scan' -and $sc -notmatch '/f\b' -and $sc -notmatch '/r\b'); actual = 'contrôle du script' } }
T 'Nettoyage des mises à jour : composants + cache, rien d''autre' 'StartComponentCleanup sans /ResetBase' { $sc = Dry 'cleanup_updates' $false; @{ ok = ($sc -match 'StartComponentCleanup' -and $sc -notmatch 'ResetBase' -and $sc -match 'Delete-DeliveryOptimizationCache'); actual = 'contrôle du script' } }
T 'Pilote graphique : rien installé, page ouverte' 'sans droits, sans étape' { $g = @($cat | Where-Object id -eq 'gpu_updates')[0]; @{ ok = (-not $g.admin); actual = "admin=$($g.admin)" } }
$af = (Api 'POST' '/api/autofix' @{ run = $true }).json
function L($k) { @($af.status.log | Where-Object kind -eq $k) }
$want = [ordered]@{ sysfiles = 'system_files'; ntfs = 'disk_check'; lowdisk = 'cleanup_updates'; pagefile = 'pagefile_auto'; defsig = 'defender_update'; firewall = 'firewall_on'; susptask = 'defender_scan'; gpu = 'gpu_updates' }
foreach ($k in $want.Keys) { $exp = $want[$k]; T "Détection « $k » : réparation proposée" $exp { $l = @(L $k); @{ ok = ($l.Count -eq 1 -and $l[0].repair -eq $exp -and $l[0].level -eq 'warn'); actual = "$($l.Count) $($l[0].repair) : $($l[0].text)" } }.GetNewClosure() }
T 'Pas d''alerte quand tout va bien' 'son, impression, recherche désactivée, Wi-Fi, Windows Update : rien' { $quiet = @($af.status.log | Where-Object { $_.kind -in 'soundoff', 'printstuck', 'searchoff', 'wifidrops', 'wufail' }); @{ ok = ($quiet.Count -eq 0); actual = "$($quiet.Count) alerte(s)" } }
T 'Rien n''est lancé sans vous' 'aucune réparation exécutée' { $h = @((Api 'GET' '/api/repairs' $null).json.history); @{ ok = ($h.Count -eq 0 -and @($af.status.log | Where-Object level -eq 'fix').Count -eq 0); actual = "lancées=$($h.Count)" } }
T 'Anglais : alertes traduites' 'aucun français' { $html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $miss = @(); foreach ($l in @($af.status.log)) { $ok = $false; $i = $html.IndexOf('const EN_BE_R='); $j = $html.IndexOf('.map(', $i); $rx = $html.Substring($i + 14, $j - $i - 14) | ConvertFrom-Json; foreach ($r in $rx) { if ([regex]::IsMatch([string]$l.text, [string]$r[0])) { $ok = $true; break } }; if (-not $ok) { $miss += $l.text } }; @{ ok = ($miss.Count -eq 0); actual = "$(@($af.status.log).Count) alertes ; sans modèle : $(($miss | Select-Object -First 1))" } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-234.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
