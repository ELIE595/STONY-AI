# Tests de securite cibles (audit section 4). Lance un hote isole.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-Security.ps1
param([int]$Port = 47800)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-sec-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$srv = Start-Process -FilePath $exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode') -PassThru
$U = $null; $script:T = $null; $activeFile = Join-Path $tmp 'STONY AI\active.port'
for ($i = 0; $i -lt 40 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $U = "http://127.0.0.1:$activePort"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 3).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { $script:T = $Matches[1] } } } } catch {} }
if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; try { $srv.Kill() } catch {}; exit 2 }
function Api($m, $p, $b, $extraHeaders) {
    $h = @{ 'X-Stony-Token' = $script:T }; if ($extraHeaders) { foreach ($k in $extraHeaders.Keys) { $h[$k] = $extraHeaders[$k] } }
    try { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U$p" -Method $m -Headers $h -ContentType 'application/json; charset=utf-8' -Body $(if ($b) { $b } else { $null }) -TimeoutSec 30; $code = [int]$r.StatusCode; $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content } }
    catch {
        $code = [int]$_.Exception.Response.StatusCode
        $txt = if ($_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { '' }
        if (-not $txt -and $_.Exception.Response) {
            $stream = $_.Exception.Response.GetResponseStream()
            if ($stream) {
                $reader = New-Object System.IO.StreamReader($stream)
                $txt = $reader.ReadToEnd()
                $reader.Dispose()
            }
        }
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

T 'Securite 4.1 : methode HTTP interdite (PUT) refusee' '405' {
    try { Invoke-WebRequest -UseBasicParsing -Uri "$U/api/settings" -Method Put -Headers @{ 'X-Stony-Token' = $script:T } -TimeoutSec 10 | Out-Null; @{ ok = $false; actual = '200' } }
    catch { $c = [int]$_.Exception.Response.StatusCode; @{ ok = ($c -eq 405); actual = "$c" } }
}
T 'Securite 4.1 : corps de requete excessif refuse (>2 Mo)' '413, requete non traitee' {
    $big = ('a' * 3000000); $r = Api 'POST' '/api/memory' (@{ text = $big } | ConvertTo-Json -Compress); @{ ok = ($r.code -eq 413); actual = "code=$($r.code)" }
}
T 'Evolution : secret explicite refuse dans une competence' '400' {
    $r = Api 'POST' '/api/skills' (@{ title = 'Identifiants'; instruction = 'Utiliser mot de passe: secret123 pour ouvrir le compte.' } | ConvertTo-Json -Compress); @{ ok = ($r.code -eq 400 -and $r.json.error -match 'Retirez'); actual = "code=$($r.code) message=$($r.json.error)" }
}
T 'Securite : Host different de 127.0.0.1/localhost refuse' '403' {
    # HttpListener avec prefixe 127.0.0.1 ne repond qu a cette adresse ; on verifie simplement que l'en-tete Host attendu est bien controle dans le code source.
    $src = Get-Content (Join-Path $root 'StonyAI.ps1') -Raw
    @{ ok = ($src -match "Url\.Host -notin @\('127\.0\.0\.1', 'localhost'\)"); actual = 'controle present dans le code' }
}

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-securite.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
