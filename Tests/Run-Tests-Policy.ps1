# Tests du moteur de politiques (section 5 de l'audit). Lance un hote isole.
param([int]$Port = 47800)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-pol-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$srv = Start-Process -FilePath $exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode') -PassThru
$U = $null; $script:T = $null; $activeFile = Join-Path $tmp 'STONY AI\active.port'
for ($i = 0; $i -lt 40 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $U = "http://127.0.0.1:$activePort"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 3).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { $script:T = $Matches[1] } } } } catch {} }
if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; try { $srv.Kill() } catch {}; exit 2 }
function Api($m, $p, $b) {
    try { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U$p" -Method $m -Headers @{ 'X-Stony-Token' = $script:T } -ContentType 'application/json; charset=utf-8' -Body $(if ($b) { $b } else { $null }) -TimeoutSec 30; $code = [int]$r.StatusCode; $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content } }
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

T 'Politique : vider la corbeille est classee niveau 3 / irreversible' 'level=3 irreversible' {
    $r = Api 'POST' '/api/mission/plan' (@{ task = 'vide ma corbeille' } | ConvertTo-Json -Compress)
    $s1 = @($r.json.steps)[0]
    @{ ok = ($s1.level -eq 3 -and $s1.reversible -eq 'sans retour possible' -and $s1.risk -eq 'high'); actual = "level=$($s1.level) reversible=$($s1.reversible) risk=$($s1.risk)" }
}
T 'Politique : executer une action de niveau 3 sans confirmation renforcee est refuse' 'refuse avec message explicite' {
    $r = Api 'POST' '/api/mission/plan' (@{ task = 'vide ma corbeille' } | ConvertTo-Json -Compress)
    $r2 = Api 'POST' '/api/mission/run' (@{ nonce = $r.json.nonce } | ConvertTo-Json -Compress)
    @{ ok = ($r2.code -eq 400 -and $r2.json.error -match 'risque élevé'); actual = "code=$($r2.code) msg=$($r2.json.error)" }
}
T 'Politique : avec confirmation renforcee (ack), l executionest tentee' 'passe le controle de politique' {
    $r = Api 'POST' '/api/mission/plan' (@{ task = 'vide ma corbeille' } | ConvertTo-Json -Compress)
    $r2 = Api 'POST' '/api/mission/run' (@{ nonce = $r.json.nonce; ack = $true } | ConvertTo-Json -Compress)
    @{ ok = ($r2.code -eq 200 -and $r2.text -match 'TEST MODE'); actual = "code=$($r2.code) simulation=$($r2.text -match 'TEST MODE')" }
}
T 'Politique : une action de niveau 0/1 ne necessite aucune confirmation renforcee' 'execution normale' {
    $r = Api 'POST' '/api/mission/plan' (@{ task = 'vide le cache dns' } | ConvertTo-Json -Compress)
    $r2 = Api 'POST' '/api/mission/run' (@{ nonce = $r.json.nonce } | ConvertTo-Json -Compress)
    @{ ok = ($r2.json.error -notmatch 'risque élevé'); actual = "code=$($r2.code)" }
}
T 'Politique : mode lecture seule bloque meme avec confirmation renforcee' 'toujours refuse' {
    $set = @{ ollamaUrl = 'http://127.0.0.1:11434'; model = 'llama3.2:1b'; numCtx = 1536; numPredict = 220; temperature = 0.2; useContext = $true; autonomy = 'readonly'; autopilot = $false }
    Api 'POST' '/api/settings' ($set | ConvertTo-Json -Compress) | Out-Null
    $r = Api 'POST' '/api/mission/plan' (@{ task = 'vide ma corbeille' } | ConvertTo-Json -Compress)
    $r2 = Api 'POST' '/api/mission/run' (@{ nonce = $r.json.nonce; ack = $true } | ConvertTo-Json -Compress)
    $set.autonomy = 'approved'; Api 'POST' '/api/settings' ($set | ConvertTo-Json -Compress) | Out-Null
    $blocked = ($r2.code -eq 400) -or ($r2.text -match 'lecture seule')
    @{ ok = $blocked; actual = "code=$($r2.code) texte=$($r2.text.Substring(0,[math]::Min(100,$r2.text.Length)))" }
}

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-politiques.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
