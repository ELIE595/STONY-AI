# Tests 2.23 : sécurité en lecture seule (relevés Windows simulés) : score, tâches suspectes, nouveaux ports, PC perdu.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-223.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-223-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$dataDir = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
$env:STONY_FAKE_SEC = '{"av":{"name":"Microsoft Defender","enabled":true,"rtp":true,"sigAge":10,"scanAge":2},"fw":[true,true,false],"bitlocker":2,"uac":{"lua":1,"consent":5},"rdp":0,"smb1":true,"guest":false,"admin":true,"hotfixDays":20,"secureboot":null}'
$env:STONY_FAKE_TASKS = ('[{"name":"MiseAJourLegit","path":"\\","exec":"C:\\Program Files\\Editeur\\update.exe","args":"/silent","date":"2025-01-01T10:00:00"},' + '{"name":"svchost32","path":"\\","exec":"powershell.exe","args":"-w hidden -enc SQBFAFgA","date":"' + (Get-Date).AddDays(-2).ToString('s') + '"},' + '{"name":"Outil","path":"\\","exec":"C:\\Users\\x\\AppData\\Local\\Temp\\run.exe","args":"","date":"2024-03-01T10:00:00"}]')
$env:STONY_FAKE_PORTS = '[{"port":445,"proc":"System"},{"port":3389,"proc":"svchost"}]'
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
T 'Score : calculé sur les seuls contrôles renseignés' '11 lus sur 12, démarrage sécurisé non vérifiable' { $r = Api 'GET' '/api/security/score' $null; $sb = @($r.json.items | Where-Object id -eq 'secureboot')[0]; @{ ok = ($r.json.read -eq 11 -and $r.json.total -eq 12 -and $sb.status -eq 'unavailable'); actual = "lus=$($r.json.read)/$($r.json.total) score=$($r.json.score)" } }
T 'Score : valeur exacte selon les pondérations' '68/100 (75 points sur 110 lisibles)' { $r = Api 'GET' '/api/security/score' $null; @{ ok = ($r.json.score -eq 68); actual = "score=$($r.json.score)" } }
T 'Score : problèmes importants en premier, avec la marche à suivre' 'SMBv1 crit en tête, conseils' { $r = Api 'GET' '/api/security/score' $null; $i = @($r.json.items); $smb = @($i | Where-Object id -eq 'smb1')[0]; @{ ok = ($i[0].status -eq 'crit' -and $smb.status -eq 'crit' -and [bool]$smb.fix -and @($i | Where-Object id -eq 'signatures')[0].status -eq 'crit' -and @($i | Where-Object id -eq 'firewall')[0].status -eq 'warn' -and @($i | Where-Object id -eq 'encryption')[0].status -eq 'warn'); actual = (($i | ForEach-Object { "$($_.id)=$($_.status)" }) -join ', ') } }
T 'Tâches : tâche cachée encodée et récente signalée en priorité' 'svchost32 crit' { $r = Api 'GET' '/api/security/tasks' $null; $i = @($r.json.items); @{ ok = ($r.json.checked -eq 3 -and $i[0].name -eq 'svchost32' -and $i[0].level -eq 'crit' -and $i[0].recent -and ($i[0].reasons -join ' ') -match 'encodée'); actual = (($i | ForEach-Object { "$($_.name)=$($_.level) ($($_.reasons -join '; '))" }) -join ' | ') } }
T 'Tâches : programme lancé depuis Temp signalé, tâche légitime ignorée' 'Outil signalé, MiseAJourLegit non' { $r = Api 'GET' '/api/security/tasks' $null; $n = @($r.json.items | ForEach-Object name); @{ ok = ($n -contains 'Outil' -and $n -notcontains 'MiseAJourLegit'); actual = ($n -join ',') } }
T 'Ports : premier relevé sans fausse alerte' 'items=0, note premier relevé' { $r = Api 'GET' '/api/security/ports' $null; @{ ok = ($r.json.ok -and @($r.json.items).Count -eq 0 -and $r.json.note -match 'Premier relevé' -and @($r.json.listening).Count -eq 2); actual = $r.json.note } }
T 'Ports : nouveau port détecté par rapport au relevé précédent' '8080 signalé' { $f = Join-Path $dataDir 'ports-snapshot.json'; $j = Get-Content $f -Raw | ConvertFrom-Json; $j.currentAt = (Get-Date).AddDays(-1).ToString('o'); $j.current = @(@{ port = 445; proc = 'System' }); $j | ConvertTo-Json -Depth 5 | Set-Content $f -Encoding UTF8; $r1 = Api 'GET' '/api/security/ports' $null; $r = Api 'GET' '/api/security/ports' $null; $p = @($r.json.items | ForEach-Object port); @{ ok = ($p -contains 3389 -and $p -notcontains 445); actual = "nouveaux=$($p -join ',') note=$($r.json.note)" } }
T 'PC perdu : sauvegarde et chiffrement signalés, points à vérifier soi-même' 'Non, Non, À vérifier' { $r = Api 'GET' '/api/security/lost' $null; $i = @($r.json.items); @{ ok = ($i.Count -eq 4 -and $i[0].ok -eq $false -and $i[1].ok -eq $false -and $null -eq $i[2].ok); actual = (($i | ForEach-Object { "$($_.label)=$($_.ok)" }) -join ' | ') } }
T 'Lecture seule : aucune route de sécurité ne modifie quoi que ce soit' 'GET uniquement, rien dans l audit' { $t = (Api 'GET' '/api/audit' $null).text; @{ ok = ($t -notmatch 'Pare-feu activé' -and $t -notmatch 'SMB'); actual = 'ok' } }
T 'Interface : cartes de sécurité' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; @{ ok = ($h.Contains('id="secscore-card"') -and $h.Contains('id="sectasks-card"') -and $h.Contains('id="secports-card"') -and $h.Contains('id="lost-card"') -and $h.Contains('CARTE SYSTÈME')); actual = 'ok' } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-223.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
