# NIGHTFALL : vraie installation silencieuse, démarrage par le raccourci, mesures 20 min, désinstallation. Machine jetable de GitHub seulement.
if($env:GITHUB_ACTIONS -ne 'true'){ throw 'Réservé à une machine jetable.' }
function Say($id,$t){ Write-Host "INST $id | $t" }
$inst=Join-Path $env:LOCALAPPDATA 'Programs\STONY AI'; $data=Join-Path $env:APPDATA 'STONY AI'
$sw=[Diagnostics.Stopwatch]::StartNew(); & powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-STONY-AI.ps1 -Silencieux -EntretienAuto -PlageEntretien '2-3' *>&1|%{ "$_" }|select -Last 12|%{ Say 'LOG' $_ }; Say 'DUREE' "$([math]::Round($sw.Elapsed.TotalSeconds,1)) s, code=$LASTEXITCODE, fichiers=$(@(Get-ChildItem $inst -Recurse -File).Count), taille=$([math]::Round((Get-ChildItem $inst -Recurse -File|measure Length -Sum).Sum/1MB,1)) Mo"
Say 'MENU' "menu=$(@(Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu" -Recurse -Filter '*STONY*').Count) demarrage=$(@(Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup" -Filter '*STONY*' -EA 0).Count) desinstallation=$(Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI')"
$sw.Restart(); Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"'+$inst+'\StonyAI.ps1"'),'-NoBrowser'); $tok=$null
while($sw.Elapsed.TotalSeconds -lt 90){ Start-Sleep -Milliseconds 200; try{ $port=[int](gc "$data\active.port" -Raw -EA Stop); $tok=(gc "$data\session.token" -Raw -EA Stop).Trim(); $null=Invoke-RestMethod "http://127.0.0.1:$port/api/health" -Headers @{'X-Stony-Token'=$tok} -TimeoutSec 5; break }catch{} }
Say 'DEMARRAGE' "$([math]::Round($sw.Elapsed.TotalSeconds,1)) s, port=$port"
$pr=Get-CimInstance Win32_Process|?{$_.CommandLine -match 'StonyAI\.ps1' -and $_.Name -eq 'powershell.exe'}|select -First 1; $id=$pr.ProcessId
Say 'ACL' "session.token : $(((Get-Acl "$data\session.token").Access|%{"$($_.IdentityReference)=$($_.FileSystemRights)"}) -join ' ; ')"
Say 'PORT' ((netstat -ano -p TCP|Select-String ":$port .*LISTENING"|%{"$_".Trim()}) -join ' | ')
Say 'PAREFEU' "règles STONY=$(@(Get-NetFirewallRule -EA 0|?{$_.DisplayName -match 'STONY'}).Count)"
$h=@{'X-Stony-Token'=$tok}; foreach($r in '/api/metrics','/api/checks','/api/alerts','/api/settings','/api/maintenance','/api/device','/api/security/score','/api/repairs','/api/pilot','/'){ if($r -eq '/api/pilot'){continue}; $m=@(); $e=0; 1..40|%{ $w=[Diagnostics.Stopwatch]::StartNew(); try{ $wc=New-Object Net.WebClient; $wc.Proxy=$null; $wc.Headers['X-Stony-Token']=$tok; $null=$wc.DownloadData("http://127.0.0.1:$port$r") }catch{$e++}; $m+=$w.Elapsed.TotalMilliseconds }; $s=$m|sort; Say 'LATENCE' ("{0,-22} mediane={1:N1} p90={2:N1} p95={3:N1} max={4:N1} ms erreurs={5}" -f $r,$s[20],$s[35],$s[37],$s[39],$e) }
$c0=(Get-Process -Id $id).CPU; $t0=Get-Date; $k=0
while(((Get-Date)-$t0).TotalMinutes -lt 24){ if($k%4 -eq 0){ $p=Get-Process -Id $id -EA 0; if(-not $p){ Say 'MORT' "arrêté après $([math]::Round(((Get-Date)-$t0).TotalMinutes,1)) min"; break }; Say 'MEM' ("{0,5:N1} min privee={1:N0} Mo active={2:N0} Mo handles={3} fils={4} cpu={5:N2}%" -f ((Get-Date)-$t0).TotalMinutes,($p.PrivateMemorySize64/1MB),($p.WorkingSet64/1MB),$p.HandleCount,$p.Threads.Count,(100*($p.CPU-$c0)/[math]::Max(1,((Get-Date)-$t0).TotalSeconds)/[Environment]::ProcessorCount)) }
 if(((Get-Date)-$t0).TotalMinutes -gt 8 -and ((Get-Date)-$t0).TotalMinutes -lt 18){ 1..60|%{ try{ $null=Invoke-RestMethod "http://127.0.0.1:$port/api/checks" -Headers $h -TimeoutSec 20 }catch{} } }; Start-Sleep 30; $k++; try{ $mb=(Invoke-RestMethod "http://127.0.0.1:$port/api/health" -Headers $h -TimeoutSec 20).memBack; if($mb -and $mb.at -ne $script:lm){ $script:lm=$mb.at; Say 'MEMRENDUE' "avant=$($mb.before) apres=$($mb.after) utile=$($mb.live) Mo en $($mb.ms) ms" } }catch{} }
foreach($f in 'errors.log','api-errors.log','startup-error.log','icon-status.log'){ $q="$data\$f"; if(Test-Path $q){ Say 'JOURNAL' "$f : $(@(gc $q).Count) lignes"; gc $q -Encoding UTF8|select -Last 25|%{ Say $f $_ } } }
try{ Invoke-RestMethod "http://127.0.0.1:$port/api/quit" -Headers $h -TimeoutSec 5|Out-Null }catch{}; Start-Sleep 6; Say 'ARRET' "processus restants=$(@(Get-CimInstance Win32_Process|?{$_.CommandLine -match 'StonyAI\.ps1'}).Count) jeton=$(Test-Path "$data\session.token")"
$mp="$env:ProgramFiles\Windows Defender\MpCmdRun.exe"; if(Test-Path $mp){ $o=& $mp -Scan -ScanType 3 -File $inst -DisableRemediation 2>&1|Out-String; Say 'DEFENDER' "code=$LASTEXITCODE $(($o -replace '\s+',' ').Trim())" }
'O','N'|& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$inst\Uninstall-STONY-AI.ps1" *>&1|%{"$_"}|select -Last 8|%{ Say 'DESINST' $_ }
Say 'APRES' "programme=$(Test-Path $inst) données=$(Test-Path $data) menu=$(@(Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu" -Recurse -Filter '*STONY*').Count) registre=$(Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI') tâches=$(@(Get-ScheduledTask -EA 0|?{$_.TaskName -match 'STONY'}).Count)"
# 1.27.0
# usage prolongé, version finale
# 1.27.0 finale
# 1.28.0 finale
