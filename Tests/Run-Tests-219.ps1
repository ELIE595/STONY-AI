# Tests 2.19 : réparations guidées (catalogue fermé, scripts générés, exécution simulée, historique, garde-fous).
# Aucune réparation réelle n'est lancée : exécution simulée (STONY_FAKE_REPAIR) et scripts seulement analysés.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-219.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-219-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REPAIR = 'ok'; $env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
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

function Dry($id, $rp) { (Api 'POST' '/api/repairs' @{ id = $id; restore = $rp; dryRun = $true }).json.script }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Réparations : catalogue fermé (les 6 d''origine présents)' '6 ids attendus' { $r = Api 'GET' '/api/repairs' $null; $ids = @($r.json.catalog | ForEach-Object id); $want = 'restore_point', 'system_files', 'network_reset', 'print_spooler', 'audio_restart', 'explorer_restart'; @{ ok = ($ids.Count -ge 6 -and -not @($want | Where-Object { $ids -notcontains $_ }).Count); actual = ($ids -join ',') } }
T 'Réparations : confirmation exigée' '400' { $r = Api 'POST' '/api/repairs' @{ id = 'audio_restart' }; @{ ok = ($r.code -eq 400); actual = "code=$($r.code)" } }
T 'Réparations : réparation inconnue refusée' 'ok=False' { $r = Api 'POST' '/api/repairs' @{ id = 'format_c'; confirm = $true }; @{ ok = ($r.json.ok -eq $false); actual = $r.json.error } }
T 'Scripts : tous valides en PowerShell, avec et sans point de restauration' '0 erreur de syntaxe' { $errs = @(); foreach ($id in 'restore_point', 'system_files', 'network_reset', 'print_spooler', 'audio_restart', 'explorer_restart') { foreach ($rp in $true, $false) { $sc = Dry $id $rp; $e = $null; [void][System.Management.Automation.Language.Parser]::ParseInput($sc, [ref]$null, [ref]$e); if (-not $sc -or $e.Count) { $errs += "$id/$rp : $($e[0].Message)" } } }; @{ ok = (-not $errs.Count); actual = $(if ($errs.Count) { $errs -join ' | ' } else { '12 scripts valides' }) } }
T 'Scripts : contenu attendu, point de restauration seulement si demandé' 'dism+sfc, winsock, spool' { $a = Dry 'system_files' $true; $b = Dry 'system_files' $false; $n = Dry 'network_reset' $false; $p = Dry 'print_spooler' $false; $ok = $a.Contains('Checkpoint-Computer') -and $a.Contains('dism.exe') -and $a.Contains('sfc.exe') -and -not $b.Contains('Checkpoint-Computer') -and $n.Contains('winsock reset') -and $p.Contains('spool\PRINTERS') -and -not $n.Contains('Remove-Item'); @{ ok = $ok; actual = "ok=$ok" } }
T 'Scripts : exécution réelle de la mécanique (résultat JSON écrit, échec capturé)' 'JSON avec étape en échec' { $out = Join-Path $tmp 'res-audio.json'; $sc = (Dry 'audio_restart' $false) -replace [regex]::Escape((Join-Path $tmp 'STONY AI\x.json')), $out; $sc = $sc -replace "Set-Content -LiteralPath '[^']+'", "Set-Content -LiteralPath '$out'"; & (Get-Process -Id $PID).Path -NoProfile -Command $sc 2>&1 | Out-Null; $j = Get-Content $out -Raw | ConvertFrom-Json; $st = @($j.steps); $expect = if ($IsWindows -or $PSVersionTable.PSVersion.Major -lt 6) { $true } else { $st.Count -eq 1 -and -not $st[0].ok }; @{ ok = ((Test-Path $out) -and $st.Count -eq 1 -and $expect); actual = "etapes=$($st.Count) ok=$($st[0].ok) sortie=$($st[0].out)" } }
T 'Réparation simulée : en cours puis terminée, avant/après mesurés' 'done, restore, 2 étapes' { $r = Api 'POST' '/api/repairs' @{ id = 'print_spooler'; restore = $true; confirm = $true }; $s = Api 'GET' '/api/repairs' $null; $j = @($s.json.jobs | Where-Object id -eq 'print_spooler')[0]; @{ ok = ($r.json.ok -and $j.state -eq 'done' -and $j.restore -eq $true -and @($j.result.steps).Count -eq 2 -and $null -ne $j.before); actual = "etat=$($j.state) etapes=$(@($j.result.steps).Count) avant=$($j.before.text)" } }
T 'Réparations : une seule à la fois' 'deuxième refusée' { $a = Api 'POST' '/api/repairs' @{ id = 'audio_restart'; confirm = $true }; $b = Api 'POST' '/api/repairs' @{ id = 'network_reset'; confirm = $true }; Api 'GET' '/api/repairs' $null | Out-Null; @{ ok = ($a.json.ok -and $b.json.ok -eq $false -and $b.json.error -match 'déjà en cours'); actual = $b.json.error } }
T 'Réparations : refusées pendant un arrêt d urgence' 'ok=False' { Api 'POST' '/api/panic' @{ on = $true } | Out-Null; $r = Api 'POST' '/api/repairs' @{ id = 'audio_restart'; confirm = $true }; Api 'POST' '/api/panic' @{ on = $false } | Out-Null; @{ ok = ($r.json.ok -eq $false -and $r.json.error -match 'urgence'); actual = $r.json.error } }
T 'Historique : réparations enregistrées avec avant/après' 'repairs.jsonl >= 2' { $s = Api 'GET' '/api/repairs' $null; $h = @($s.json.history); @{ ok = ($h.Count -ge 2 -and $h[0].title -and (Test-Path (Join-Path $tmp 'STONY AI\repairs.jsonl'))); actual = "historique=$($h.Count) dernier=$($h[0].title) $($h[0].state)" } }
T 'Audit : lancement et fin journalisés' 'Réparation Lancée + Terminée' { $t = (Api 'GET' '/api/audit' $null).text; @{ ok = ($t -match 'Lancée' -and $t -match 'Terminée'); actual = "lancees=$(([regex]::Matches($t, 'Lancée')).Count)" } }
T 'Interface : carte Réparations guidées' 'id=repair-card' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; @{ ok = ($h.Contains('id="repair-card"') -and $h.Contains('repairGo()') -and $h.Contains('CARTE SYSTÈME')); actual = 'ok' } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-219.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
