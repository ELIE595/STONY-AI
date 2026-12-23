# Volet entreprise sur un vrai Windows : règles, installation silencieuse, détection, désinstallation, compte normal.
function M($t) { Write-Host "MINI $t" }
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"; $r = "$PWD"; $k = 'HKLM:\SOFTWARE\Policies\STONY AI'
# 1. règles, administrateur
& $ps -NoProfile -ExecutionPolicy Bypass -File .\Install-STONY-AI.ps1 -ReglesSeulement -Verrouiller -PlageEntretien "12-14" -NomEntreprise "Essai SA" -ImposerSecours -InterdireIAenLigne -InterdireTelechargements -InterdireStatistiques -InterdireReparationsAdmin -InterdireFermetureAuto -Journal "$env:TEMP\r.log" | Out-Null
M "règles code=$LASTEXITCODE valeurs=$(@((Get-Item $k).GetValueNames() | Sort-Object) -join ',') journal=$((Get-Item "$env:TEMP\r.log").Length)"
$u = 'stonynormal'; $pw = 'Aa1!' + [guid]::NewGuid().ToString('N').Substring(0, 16); $sec = ConvertTo-SecureString $pw -AsPlainText -Force
New-LocalUser -Name $u -Password $sec -PasswordNeverExpires | Out-Null; Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $u -ErrorAction SilentlyContinue
$d = 'C:\EssaiStony'; New-Item -ItemType Directory $d -Force | Out-Null; Copy-Item "$r\*" $d -Recurse -Force -Exclude '.git'; icacls $d /grant "${u}:(OI)(CI)M" /T /Q | Out-Null
$cred = New-Object Management.Automation.PSCredential($u, $sec)
@'
$o = 'C:\EssaiStony\sortie.txt'; function N($t) { Add-Content -LiteralPath $o -Value $t -Encoding UTF8 }
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"; $k = 'HKLM:\SOFTWARE\Policies\STONY AI'; Set-Location C:\EssaiStony
try {
N "compte $env:USERNAME admin=$(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) dossier=$env:LOCALAPPDATA"
& $ps -NoProfile -ExecutionPolicy Bypass -File .\Install-STONY-AI.ps1 -ReglesSeulement -ImposerSecours | Out-Null; N "règles sans droits code=$LASTEXITCODE (attendu 3)"
$w = 'non'; try { Set-ItemProperty $k -Name BlockCloudAI -Value 0 -ErrorAction Stop; $w = 'OUI' } catch { $w = 'refusé' }; N "le compte normal peut changer une règle : $w"
& $ps -NoProfile -ExecutionPolicy Bypass -File .\Entreprise\Detecter-STONY-AI.ps1; N "détection avant code=$LASTEXITCODE (attendu 1)"
$sw = [Diagnostics.Stopwatch]::StartNew(); & $ps -NoProfile -ExecutionPolicy Bypass -File .\Install-STONY-AI.ps1 -Silencieux -EntretienAuto -Journal C:\EssaiStony\i.log | Out-Null; N "installation silencieuse code=$LASTEXITCODE en $([int]$sw.Elapsed.TotalSeconds) s, journal=$((Get-Item C:\EssaiStony\i.log).Length)"
$det = & $ps -NoProfile -ExecutionPolicy Bypass -File .\Entreprise\Detecter-STONY-AI.ps1; N "détection après code=$LASTEXITCODE texte=$det"
$app = Join-Path $env:LOCALAPPDATA 'Programs\STONY AI'
$p = Start-Process $ps -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $app + '\StonyAI.ps1"'), '-NoBrowser' -PassThru -WindowStyle Hidden
$sd = Join-Path $env:APPDATA 'STONY AI'; $T0 = $null; for ($i = 0; $i -lt 90 -and -not $T0; $i++) { Start-Sleep 1; if ((Test-Path "$sd\active.port") -and (Test-Path "$sd\session.token")) { try { $port = [int](Get-Content "$sd\active.port" -Raw); $x = (Get-Content "$sd\session.token" -Raw).Trim(); [void](Invoke-RestMethod "http://127.0.0.1:$port/api/ping" -Headers @{ 'X-Stony-Token' = $x } -TimeoutSec 3); $T0 = $x } catch { } } }
N "démarré en $i s port=$port"
function Q($m, $a, $b) { try { $z = Invoke-WebRequest -UseBasicParsing "http://127.0.0.1:$port$a" -Method $m -Headers @{ 'X-Stony-Token' = $T0 } -ContentType 'application/json' -Body $b -TimeoutSec 60; "$($z.StatusCode) $([Text.Encoding]::UTF8.GetString($z.RawContentStream.ToArray()))" } catch { $rs = $_.Exception.Response; if ($rs) { "$([int]$rs.StatusCode) " + (New-Object IO.StreamReader($rs.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd() } else { "$_" } } }
N "règles lues : $(Q GET /api/policy $null)"
N "couper le secours : $(Q POST /api/relief '{"action":"off"}')"
N "statistiques : $(Q POST /api/telemetry/consent '{"consent":"stats"}')"
N "réparation admin : $(Q POST /api/repairs '{"id":"network_reset","confirm":true}')"
N "intégrité : $(Q GET /api/integrity $null)"
N "pourquoi : $((Q GET /api/why $null).Substring(0, 160))"
N "démarrage : $(Q GET /api/why/startup $null)"
[void](Q GET /api/quit $null); Start-Sleep 3
Add-Content "$app\ui\index.html" ' '; & $ps -NoProfile -ExecutionPolicy Bypass -File .\Entreprise\Detecter-STONY-AI.ps1; N "détection avec un fichier modifié code=$LASTEXITCODE (attendu 1)"
$q = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI').QuietUninstallString; N "commande silencieuse : $q"
& $ps -NoProfile -ExecutionPolicy Bypass -File "$app\Uninstall-STONY-AI.ps1" -Silencieux | Out-Null; N "désinstallation code=$LASTEXITCODE programme=$(Test-Path $app) données gardées=$(Test-Path $sd) menu=$(Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI')"
} catch { N "ERREUR $_ $($_.InvocationInfo.PositionMessage)" }
N 'FIN'
'@ | Set-Content C:\EssaiStony\norm.ps1 -Encoding UTF8
$pr = Start-Process $ps -Credential $cred -LoadUserProfile -WorkingDirectory $d -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$d\norm.ps1" -PassThru
for ($i = 0; $i -lt 420; $i++) { Start-Sleep 1; if ((Test-Path "$d\sortie.txt") -and (Get-Content "$d\sortie.txt" -Raw -Encoding UTF8) -match 'FIN\s*$') { break } }
if (Test-Path "$d\sortie.txt") { Get-Content "$d\sortie.txt" -Encoding UTF8 | ForEach-Object { M $_ } } else { M "aucune sortie, code=$($pr.ExitCode)" }
Remove-Item $k -Recurse -Force; Remove-LocalUser $u
# finale
