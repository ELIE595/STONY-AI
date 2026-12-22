# NIGHTFALL : diagnostics propres à Windows PowerShell 5.1 (version 1.24.1). Lecture du code, essais isolés.
$root=(Get-Location).Path; $src=[IO.File]::ReadAllText("$root\StonyAI.ps1"); function Say($id,$t){ Write-Host "DIAG $id | $t" }
function Cut($a,$b){ $i=$src.IndexOf($a); $j=$src.IndexOf($b,$i); $src.Substring($i,$j-$i) }
# 1. Mode Priorité, dans les conditions d'un PC normal (les machines de GitHub héritent d'une priorité basse)
function FixFake($n){$null}; function StonySoft($k,$e){ Say 'PRIO-ERR' "$k : $($e.Exception.Message)" }; function AppsStonyPids{@($PID)}
. ([scriptblock]::Create((Cut '    function PrioProcs(' '    function PrioLoad')))
$q=1..3|%{ Start-Process ping -ArgumentList '-n','90','127.0.0.1' -PassThru -WindowStyle Hidden }; Start-Sleep -Milliseconds 800; $see={ ($q|%{[string](Get-Process -Id $_.Id).PriorityClass}) -join ',' }
Say 'PRIO-0' "héritée : $(& $see)"; foreach($i in 0,1){ (Get-Process -Id $q[$i].Id).PriorityClass='Normal' }; (Get-Process -Id $q[2].Id).PriorityClass='Idle'; Say 'PRIO-1' "départ : $(& $see)"
$ch=@(PrioApply $q[0].ProcessName 'BelowNormal'); Say 'PRIO-2' "ralentis=$($ch.Count) : $(& $see)"; $js=(@{p=$ch}|ConvertTo-Json -Depth 5)|ConvertFrom-Json; $n=@($js.p|?{ PrioSwap $_ 'BelowNormal' 'Normal' }).Count; Say 'PRIO-3' "remis=$n : $(& $see)"
$up=@(PrioApply $q[0].ProcessName 'AboveNormal'); Say 'PRIO-4' "priorité=$($up.Count) : $(& $see)"; $q|%{$_.Kill()}
# 5. écriture atomique
$d="$env:TEMP\nfat"; mkdir $d -Force|Out-Null; $f="$d\a.json"; [IO.File]::WriteAllText($f,'{"v":1}'); $job=Start-Job { param($f) 1..1500|%{ $t="$f.tmp"; [IO.File]::WriteAllText($t,'{"v":1}'); Move-Item -LiteralPath $t -Destination $f -Force -ErrorAction SilentlyContinue } } -Arg $f
$miss=0;$n=0; while($job.State -in 'NotStarted','Running'){ $n++; try{ $null=[IO.File]::ReadAllText($f) }catch{$miss++; $script:mw=$_.Exception.InnerException.GetType().Name} }; Say 'ATOM' "Move-Item -Force : lecture impossible $miss fois sur $n (dernière raison : $script:mw)"; Remove-Job $job -Force
# 6. langue du tri (fiches de la base de connaissances)
Say 'SORT' "'a-b' vs 'ab' : $(('a-b','ab','a b'|Sort-Object) -join ' < ') ; culture=$((Get-Culture).Name)"
# 7. analyseur officiel
try{ Set-PSRepository PSGallery -InstallationPolicy Trusted; Install-Module PSScriptAnalyzer -Scope CurrentUser -Force -ErrorAction Stop; foreach($s in 'StonyAI.ps1','StonyRepair.ps1','Install-STONY-AI.ps1','Uninstall-STONY-AI.ps1'){ $r=@(Invoke-ScriptAnalyzer -Path "$root\$s"); Say 'PSSA' "$s total=$($r.Count) : $(($r|Group-Object RuleName|Sort-Object Count -Descending|%{"$($_.Name)[$($_.Group[0].Severity)]=$($_.Count)"}) -join ', ')"; $r|?{$_.Severity -eq 'Error' -or $_.RuleName -in 'PSAvoidUsingInvokeExpression','PSAvoidUsingPlainTextForPassword','PSAvoidUsingConvertToSecureStringWithPlainText','PSAvoidAssignmentToAutomaticVariable','PSPossibleIncorrectComparisonWithNull','PSAvoidUsingComputerNameHardcoded'}|select -First 40|%{ Say 'PSSA-D' "$s L$($_.Line) $($_.RuleName) $($_.Message)" } } }catch{ Say 'PSSA' $_.Exception.Message }
