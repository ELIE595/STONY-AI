# Mise à jour réelle 1.24.1 -> 1.25.0 avec des données, comme chez une personne. Machine jetable de GitHub seulement.
param([string]$Vieux, [string]$Neuf)
if($env:GITHUB_ACTIONS -ne 'true'){ throw 'Réservé à une machine jetable.' }
function Say($t){ Write-Host "MAJ $t" }
$inst=Join-Path $env:LOCALAPPDATA 'Programs\STONY AI'; $data=Join-Path $env:APPDATA 'STONY AI'
function Lance([switch]$Direct) { $s=[Diagnostics.Stopwatch]::StartNew(); Remove-Item "$data\active.port","$data\session.token" -EA 0
 if($Direct){ Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"'+$inst+'\StonyAI.ps1"'),'-NoBrowser') } else { Start-Process wscript.exe -ArgumentList ('"' + (Join-Path $env:LOCALAPPDATA 'Programs\STONY AI\Ouvrir-STONY-AI.vbs') + '"') }
 while($s.Elapsed.TotalSeconds -lt 90){ Start-Sleep -Milliseconds 300; try{ $script:port=[int](gc "$data\active.port" -Raw -EA Stop); $script:h=@{'X-Stony-Token'=(gc "$data\session.token" -Raw -EA Stop).Trim()}; $r=Invoke-RestMethod "http://127.0.0.1:$port/api/health" -Headers $h -TimeoutSec 5; Say "ouvert version=$($r.version) en $([math]::Round($s.Elapsed.TotalSeconds,1)) s, réglages perdus=$($r.settingsLost)"; return }catch{} }; Say 'ECHEC ouverture'; Get-CimInstance Win32_Process|?{$_.CommandLine -match 'STONY'}|%{ Say "proc $($_.Name) $($_.CommandLine)" }; Say "data : $((Get-ChildItem $data|%{$_.Name}) -join ' ')"; gc "$data\startup-error.log" -EA 0|%{ Say "journal $_" }; gc (Join-Path $inst 'Ouvrir-STONY-AI.vbs') -EA 0|%{ Say "vbs $_" }; Say "inst : $((Get-ChildItem $inst|%{$_.Name}) -join ' ')" }
function P($r,$b){ $j=[Text.Encoding]::UTF8.GetBytes(($b|ConvertTo-Json -Compress -Depth 5)); try{ Invoke-RestMethod "http://127.0.0.1:$port$r" -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body $j -TimeoutSec 30 }catch{ Say "refus $r : $($_.Exception.Message)" } }
function G($r){ Invoke-RestMethod "http://127.0.0.1:$port$r" -Headers $h -TimeoutSec 60 }
$out="$env:TEMP\e.txt"; $vide="$env:TEMP\entrees.txt"; [IO.File]::WriteAllText($vide,("`r`n"*20))
function Installe($d){ $p=Start-Process powershell.exe -PassThru -NoNewWindow -RedirectStandardInput $vide -RedirectStandardOutput $out -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"'+$d+'\Install-STONY-AI.ps1"')); $null=$p.Handle; if(-not $p.WaitForExit(180000)){ Say 'ECHEC installateur bloqué'; $p.Kill() }; Say "installateur code=$($p.ExitCode)"; gc $out -Encoding UTF8 -EA 0|select -Last 8|%{ Say "  $_" } }
Installe $Vieux; Start-Sleep 3; Get-CimInstance Win32_Process|?{$_.CommandLine -match 'StonyAI\.ps1'}|%{Stop-Process -Id $_.ProcessId -Force}; Start-Sleep 2; Lance -Direct; Get-Process wscript -EA 0|Stop-Process -Force
1..12|%{ $null=P '/api/memory' @{action='add';text="Souvenir numéro $_ été"} }
$q=(G '/api/settings').settings; $q.model='gemma3:1b'; $q.retentionDays=30; $q.temperature=0.4; $null=P '/api/settings' $q
$null=P '/api/maintenance' @{enabled=$true}
$a=G '/api/settings'; Say "avant : souvenirs=$(@((G '/api/memory').items).Count) modele=$($a.settings.model) conservation=$($a.settings.retentionDays) temperature=$($a.settings.temperature) entretien=$((G '/api/maintenance').enabled)"
Say "fichiers avant : $((Get-ChildItem $data -File|%{$_.Name}) -join ' ')"
# le bloc donné à la personne, application encore ouverte
Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'StonyAI\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Get-ChildItem -LiteralPath $Neuf -Recurse | Unblock-File
Remove-Item "$data\active.port" -EA 0; Installe $Neuf; $w=[Diagnostics.Stopwatch]::StartNew(); while($w.Elapsed.TotalSeconds -lt 60 -and -not (Test-Path "$data\active.port")){Start-Sleep -Milliseconds 300}; Say "ouvert tout seul après l'installation=$(Test-Path "$data\active.port") en $([math]::Round($w.Elapsed.TotalSeconds,1)) s ; erreurs affichées=$(@(Get-Process wscript -EA 0).Count) ; fenêtre Edge=$(@(Get-CimInstance Win32_Process|?{$_.Name -eq 'msedge.exe' -and $_.CommandLine -match '127.0.0.1'}).Count -gt 0)"; $w.Restart(); $ed=0; while($w.Elapsed.TotalSeconds -lt 40 -and -not $ed){ Start-Sleep 1; $ed=@(Get-Process msedge -EA 0|?{$_.MainWindowTitle -match 'STONY'}).Count }; Say "fenêtre STONY AI visible=$($ed -gt 0) titre=$((Get-Process msedge -EA 0|?{$_.MainWindowTitle}|select -First 1).MainWindowTitle) après $([math]::Round($w.Elapsed.TotalSeconds,1)) s ; Edge en marche=$(@(Get-Process msedge -EA 0).Count)"; gc "$data\icon-status.log" -EA 0|select -Last 3|%{ Say "icône $_" }; Get-CimInstance Win32_Process|?{$_.CommandLine -match 'StonyAI\.ps1'}|%{Stop-Process -Id $_.ProcessId -Force}; Start-Sleep 2; Lance
$a=G '/api/settings'; $m=@((G '/api/memory').items); Say "après : souvenirs=$($m.Count) modele=$($a.settings.model) conservation=$($a.settings.retentionDays) temperature=$($a.settings.temperature) entretien=$((G '/api/maintenance').enabled) texte=$($m[0].text)"
$k=P '/api/kb/search' @{q='jai renversé de leau sur mon clavier';lang='fr';n=2}; Say "fiche nouvelle : $(@($k.items)[0].id)"
Say "copies en marche=$(@(Get-CimInstance Win32_Process|?{$_.CommandLine -match 'StonyAI\.ps1' -and $_.Name -eq 'powershell.exe'}).Count) installations=$(@(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -EA 0|?{$_.DisplayName -match 'STONY'}|%{$_.DisplayName+' '+$_.DisplayVersion}) -join ',') raccourcis=$(@(Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu",([Environment]::GetFolderPath('Desktop')) -Recurse -Filter '*STONY*' -EA 0|%{$_.Name}) -join ',')"
$r=@(Get-ChildItem $inst -Recurse -File|?{ -not (Test-Path (Join-Path $Neuf $_.FullName.Substring($inst.Length+1))) }|%{$_.FullName.Substring($inst.Length+1)}); Say "restes de l'ancienne version : $($r.Count) $($r -join ' ')"
foreach($f in 'errors.log','startup-error.log'){ if(Test-Path "$data\$f"){ gc "$data\$f" -Encoding UTF8|select -Last 6|%{ Say "$f $($_.Substring(0,[math]::Min(220,$_.Length)))" } } }
# essai 1.24.1 -> 1.26.0
# 1.24.1 -> 1.27.0
# 1.27.0 finale
# 1.28.0
# 1.28.0 finale
