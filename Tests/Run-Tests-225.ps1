# Tests 2.25 : Wi-Fi (netsh simulé), test de débit (serveur local réel), batterie (rapport simulé), pilotes, puissance du PC.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-225.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-225-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$netsh = Join-Path $tmp 'netsh.txt'
[IO.File]::WriteAllText($netsh, "Il existe 1 interface sur le système :`r`n`r`n    Nom                    : Wi-Fi`r`n    Description            : Intel(R) Wi-Fi 6 AX201`r`n    État                   : connecté`r`n    SSID                   : Livebox-1234`r`n    BSSID                  : aa:bb:cc:dd:ee:ff`r`n    Type de radio          : 802.11ax`r`n    Authentification       : WPA2 - Personnel`r`n    Chiffrement            : CCMP`r`n    Bande                  : 5 GHz`r`n    Canal                  : 36`r`n    Débit de réception (Mbits/s)    : 866.7`r`n    Débit de transmission (Mbits/s) : 866.7`r`n    Signal                 : 38%`r`n    Profil                 : Livebox-1234`r`n", [Text.UTF8Encoding]::new($false))
$bxml = Join-Path $tmp 'battery.xml'
[IO.File]::WriteAllText($bxml, '<?xml version="1.0" encoding="utf-8"?><BatteryReport xmlns="http://schemas.microsoft.com/battery/2012"><Batteries><Battery><Id>DELL 1234</Id><Manufacturer>SMP</Manufacturer><DesignCapacity>54000</DesignCapacity><FullChargeCapacity>37800</FullChargeCapacity><CycleCount>412</CycleCount></Battery></Batteries></BatteryReport>', [Text.UTF8Encoding]::new($false))
$evs = @(); for ($i = 0; $i -lt 6; $i++) { $evs += (Get-Date).AddDays(-$i).AddHours(-1).ToString('s') }
$env:STONY_FAKE_NETSH = $netsh; $env:STONY_FAKE_WLANEVENTS = (ConvertTo-Json -InputObject $evs -Compress); $env:STONY_FAKE_BATTERY_XML = $bxml
$env:STONY_FAKE_PNP = '[{"name":"Carte Wi-Fi Intel","code":43,"cls":"Net"},{"name":"Imprimante","code":28,"cls":"Printer"},{"name":"Webcam","code":22,"cls":"Camera"}]'
$env:STONY_FAKE_HW = '{"ramGb":8,"cores":8,"cpu":"Intel Core i5","gpu":"Intel(R) Iris(R) Xe Graphics","vramGb":1,"ssd":true,"freeGb":120}'
# Petit serveur local pour un vrai test de débit (aucun accès Internet).
$spPort = 47950; $spScript = Join-Path $tmp 'speedsrv.ps1'
Set-Content -LiteralPath $spScript -Value @'
param($port)
$l = [Net.HttpListener]::new(); $l.Prefixes.Add("http://127.0.0.1:$port/"); $l.Start()
while ($true) { $c = $l.GetContext(); $n = 0; [void][int]::TryParse($c.Request.QueryString['bytes'], [ref]$n); $buf = New-Object byte[] $n; $c.Response.ContentLength64 = $n; $c.Response.OutputStream.Write($buf, 0, $n); $c.Response.Close() }
'@
$spArgs = @{ FilePath = (Get-Process -Id $PID).Path; ArgumentList = @('-NoProfile', '-File', $spScript, $spPort); PassThru = $true }; if ($IsWindows -or $PSVersionTable.PSVersion.Major -lt 6) { $spArgs.WindowStyle = 'Hidden' }
$spProc = Start-Process @spArgs
Start-Sleep -Seconds 2
$env:STONY_SPEED_URL = "http://127.0.0.1:$spPort/x?bytes="; $env:STONY_SPEED_BYTES = '5000000'
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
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

T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Wi-Fi : sortie française de netsh lue' 'Livebox-1234, 38 %, WPA2, 5 GHz' { $r = Api 'GET' '/api/net/wifi' $null; @{ ok = ($r.json.connected -and $r.json.ssid -eq 'Livebox-1234' -and $r.json.signal -eq 38 -and $r.json.auth -match 'WPA2' -and $r.json.band -eq '5 GHz' -and $r.json.rxMbps -eq '866.7'); actual = "$($r.json.ssid) $($r.json.signal)% $($r.json.auth) $($r.json.band) $($r.json.rxMbps)" } }
T 'Wi-Fi : signal moyen et coupures signalés, sécurité WPA2 acceptée' 'warn : signal + 6 coupures' { $r = Api 'GET' '/api/net/wifi' $null; $t = (@($r.json.issues) | ForEach-Object text) -join ' | '; @{ ok = ($r.json.level -eq 'warn' -and $t -match 'Signal moyen' -and $t -match '6 coupure' -and $t -notmatch 'Sécurité'); actual = $t } }
T 'Débit : accord exigé' '400' { $r = Api 'POST' '/api/net/speed' '{}'; @{ ok = ($r.code -eq 400); actual = $r.json.error } }
T 'Débit : mesure réelle sur serveur local (5 Mo)' 'Mbit/s mesuré, verdict' { $r = Api 'POST' '/api/net/speed' @{ confirm = $true }; @{ ok = ($r.json.ok -and [double]$r.json.mbps -gt 1 -and $r.json.mb -ge 4.7 -and [bool]$r.json.verdict -and $null -ne $r.json.pingMs); actual = "$($r.json.mbps) Mbit/s, $($r.json.pingMs) ms, $($r.json.mb) Mo — $($r.json.verdict) $($r.json.error) $($r.code)" } }
T 'Débit : historique gardé' '1 test' { $r = Api 'GET' '/api/net/speed' $null; @{ ok = (@($r.json.history).Count -eq 1); actual = "tests=$(@($r.json.history).Count)" } }
T 'Batterie : rapport Windows lu, usure calculée' '70 %, usée, 412 cycles' { $r = Api 'GET' '/api/battery' $null; $b = @($r.json.batteries)[0]; @{ ok = ($r.json.present -and $b.health -eq 70 -and $b.level -eq 'warn' -and $b.cycles -eq 412 -and $b.text -match 'usée'); actual = "$($b.health) % $($b.level) $($b.cycles) cycles" } }
T 'Pilotes : erreurs expliquées, appareils désactivés ignorés' '43 et 28 signalés, webcam ignorée' { $r = Api 'GET' '/api/drivers' $null; $c = @($r.json.items | ForEach-Object code); @{ ok = ($c -contains 43 -and $c -contains 28 -and $c -notcontains 22 -and $r.json.ignored -eq 1 -and @($r.json.items | Where-Object code -eq 28)[0].meaning -eq 'pilote non installé'); actual = (($r.json.items | ForEach-Object { "$($_.name)=$($_.code) $($_.meaning)" }) -join ' | ') } }
T 'Puissance : verdicts selon le matériel' 'bureautique oui, jeux non, IA 1-3B oui, IA 7-8B juste ou non' { $r = Api 'GET' '/api/powerfit' $null; $u = @{}; foreach ($x in @($r.json.uses)) { $u[$x.use] = $x.verdict }; @{ ok = ($u['Bureautique, Internet, mails'] -eq 'ok' -and $u['Jeux récents'] -eq 'insuffisant' -and $u['IA locale petite (Ollama 1 à 3 B)'] -eq 'ok' -and $u['IA locale moyenne (Ollama 7 à 8 B)'] -eq 'insuffisant' -and $u['Visioconférence (Teams, Zoom)'] -eq 'ok' -and $u['Retouche photo'] -eq 'limite'); actual = (($r.json.uses | ForEach-Object { "$($_.use)=$($_.verdict)" }) -join ' | ') } }
T 'Interface : cartes réseau, batterie, pilotes, puissance' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; @{ ok = ($h.Contains('id="wifi-card"') -and $h.Contains('id="battery-card"') -and $h.Contains('id="drivers-card"') -and $h.Contains('id="powerfit-card"') -and $h.Contains('CARTE SYSTÈME')); actual = 'ok' } }

try { $spProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-225.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
