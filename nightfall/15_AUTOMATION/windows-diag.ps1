# NIGHTFALL : diagnostics propres à Windows PowerShell 5.1 (version 1.24.1). Lecture du code, essais isolés.
$root=(Get-Location).Path; $src=[IO.File]::ReadAllText("$root\StonyAI.ps1"); function Say($id,$t){ Write-Host "DIAG $id | $t" }
function Cut($a,$b){ $i=$src.IndexOf($a); $j=$src.IndexOf($b,$i); $src.Substring($i,$j-$i) }
# 1. Mode Priorité
function FixFake($n){$null}; function StonySoft($k,$e){ Say 'PRIO-ERR' "$k : $($e.Exception.Message)" }; function AppsStonyPids{@($PID)}
. ([scriptblock]::Create((Cut '    function PrioProcs(' '    function PrioLoad')))
$q=Start-Process ping -ArgumentList '-n','90','127.0.0.1' -PassThru -WindowStyle Hidden; Start-Sleep -Milliseconds 600
$x=@(PrioProcs $q.ProcessName)[0]; Say 'PRIO-1' "procs=$(@(PrioProcs $q.ProcessName).Count) mark=$($x.mark) type=$($x.mark.GetType().Name)"
$f=PrioFind $x; Say 'PRIO-2' "trouvé=$([bool]$f) prio='$(PrioGet $x)'"
$r=@(PrioSwap $x 'Normal' 'BelowNormal'); Say 'PRIO-3' "retour(s)=$($r.Count) [$($r -join ';')] maintenant='$(PrioGet $x)' refresh='$((Get-Process -Id $q.Id).PriorityClass)'"
try{ $p2=Get-Process -Id $q.Id; $p2.PriorityClass='Normal'; $p2.Refresh(); Say 'PRIO-4' "direct -> $($p2.PriorityClass) / $((Get-Process -Id $q.Id).PriorityClass)" }catch{ Say 'PRIO-4' $_.Exception.Message }
$q.Kill()
# 2. winget
. ([scriptblock]::Create((Cut '    function WingetParse(' '    function WingetRun(')))
$t1="Name              Id                 Version  Available Source`r`n---------------------------------------------------------------`r`nMozilla Firefox   Mozilla.Firefox.fr 120.0    133.0.3   winget`r`n7-Zip 23.01 (x64) 7zip.7zip          23.01    24.09     winget`r`n2 upgrades available."
$t2="Name              Id                 Version  Available`r`n---------------------------------------------------------------`r`nMozilla Firefox   Mozilla.Firefox.fr 120.0    133.0.3`r`n7-Zip 23.01 (x64) 7zip.7zip          23.01    24.09`r`n2 upgrades available."
foreach($k in 1,2){ try{ $o=@(WingetParse (Get-Variable "t$k" -ValueOnly)); Say "WG-$k" "n=$($o.Count) ids=$(($o|%{$_.id}) -join ',')" }catch{ Say "WG-$k" "ERREUR $($_.Exception.Message) L$($_.InvocationInfo.ScriptLineNumber) $($_.InvocationInfo.Line.Trim())" } }
$cut={param($a,$b) "a=$a/$($a.GetType().Name) b=$b/$($b.GetType().Name) lt0=$($b -lt 0)"}; Say 'WG-3' (& $cut 5 -1)
try{ $w=(& winget upgrade --source winget --accept-source-agreements --disable-interactivity 2>&1|Out-String); Say 'WG-4' "winget réel : $($w.Length) caractères ; lu : $(@(WingetParse $w).Count) mises à jour" }catch{ Say 'WG-4' $_.Exception.Message }
# 3. GET avec corps
try{ $null=Invoke-RestMethod -Uri 'http://127.0.0.1:9/' -Method GET -Body ([Text.Encoding]::UTF8.GetBytes('120')) -TimeoutSec 3; Say 'FC-1' 'ok' }catch{ Say 'FC-1' $_.Exception.Message }
# 4. lecture d'image : tailles et échelles
Add-Type -AssemblyName System.Windows.Forms,System.Drawing; $script:why=''; function IsWin{$true}; function Oops($w,$e){$script:why=[string]$e.Exception.Message}
. ([scriptblock]::Create((Cut '    function ErrScreenOcr(' '    function ErrScreenRead')))
foreach($c in @(@(520,180,20),@(520,180,12),@(700,260,28),@(420,160,9))){ $fm=New-Object Windows.Forms.Form; $fm.Text='Test'; $fm.Width=$c[0]; $fm.Height=$c[1]; $fm.TopMost=$true; $fm.StartPosition='CenterScreen'; $fm.BackColor=[Drawing.Color]::White; $sz=$c[2]
 $fm.Add_Paint({param($o,$e)$ft=New-Object Drawing.Font 'Segoe UI',$sz;$e.Graphics.DrawString('Erreur 0x80070643 pendant',$ft,[Drawing.Brushes]::Black,20,30);$ft.Dispose()}); $fm.Show(); 1..10|%{[Windows.Forms.Application]::DoEvents();Start-Sleep -Milliseconds 80}; $v=ErrScreenOcr $fm.Bounds; Say 'OCR' "$($c -join 'x') -> '$($v -replace '\s+',' ')' $script:why"; $fm.Close() }
try{ $null=[Windows.Media.Ocr.OcrEngine,Windows.Foundation,ContentType=WindowsRuntime]; Say 'OCR-L' ((@([Windows.Media.Ocr.OcrEngine]::AvailableRecognizerLanguages|%{$_.LanguageTag})) -join ',') }catch{}
# 5. écriture atomique
$d="$env:TEMP\nfat"; mkdir $d -Force|Out-Null; $f="$d\a.json"; [IO.File]::WriteAllText($f,'{"v":1}'); $job=Start-Job { param($f) 1..1500|%{ $t="$f.tmp"; [IO.File]::WriteAllText($t,'{"v":1}'); Move-Item -LiteralPath $t -Destination $f -Force -ErrorAction SilentlyContinue } } -Arg $f
$miss=0;$n=0; while($job.State -in 'NotStarted','Running'){ $n++; if(-not (Test-Path -LiteralPath $f)){$miss++} }; Say 'ATOM' "Move-Item -Force : fichier absent $miss fois sur $n lectures"; Remove-Job $job -Force
# 6. langue du tri (fiches de la base de connaissances)
Say 'SORT' "'a-b' vs 'ab' : $(('a-b','ab','a b'|Sort-Object) -join ' < ') ; culture=$((Get-Culture).Name)"
# 7. analyseur officiel
try{ Set-PSRepository PSGallery -InstallationPolicy Trusted; Install-Module PSScriptAnalyzer -Scope CurrentUser -Force -ErrorAction Stop; foreach($s in 'StonyAI.ps1','StonyRepair.ps1','Install-STONY-AI.ps1','Uninstall-STONY-AI.ps1'){ $r=@(Invoke-ScriptAnalyzer -Path "$root\$s"); Say 'PSSA' "$s total=$($r.Count) : $(($r|Group-Object RuleName|Sort-Object Count -Descending|%{"$($_.Name)[$($_.Group[0].Severity)]=$($_.Count)"}) -join ', ')"; $r|?{$_.Severity -eq 'Error' -or $_.RuleName -in 'PSAvoidUsingInvokeExpression','PSAvoidUsingPlainTextForPassword','PSAvoidUsingConvertToSecureStringWithPlainText','PSAvoidAssignmentToAutomaticVariable','PSPossibleIncorrectComparisonWithNull','PSAvoidUsingComputerNameHardcoded'}|select -First 40|%{ Say 'PSSA-D' "$s L$($_.Line) $($_.RuleName) $($_.Message)" } } }catch{ Say 'PSSA' $_.Exception.Message }
