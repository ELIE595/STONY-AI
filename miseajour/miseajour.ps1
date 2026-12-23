param([string]$Vieux,[string]$Neuf)
function Say($t){ Write-Host "MAJ $t" }
Say "vbscript.dll : $(Test-Path "$env:SystemRoot\System32\vbscript.dll") ; build $([Environment]::OSVersion.Version)"
try{ Get-WindowsCapability -Online -Name 'VBSCRIPT*' | %{ Say "option Windows $($_.Name) $($_.State)" } }catch{ Say "option illisible $($_.Exception.Message)" }
$d="$env:TEMP\ab"; New-Item -ItemType Directory $d -Force|Out-Null
$c='WScript.Echo "MARCHE"'; [IO.File]::WriteAllText("$d\sans.vbs","' essai`r`n$c",[Text.Encoding]::ASCII); [IO.File]::WriteAllText("$d\bom.vbs","' essai`r`n$c",[Text.UTF8Encoding]::new($true)); [IO.File]::WriteAllText("$d\utf16.vbs","' essai`r`n$c",[Text.Encoding]::Unicode)
foreach($f in 'sans','bom','utf16'){ $o=& cmd /c "cscript //nologo `"$d\$f.vbs`" 2>&1"; Say "$f -> $($o -join ' ')" }
$o=& cmd /c "cscript //nologo `"$Neuf\Lancer-STONY-AI-silencieux.vbs`" 2>&1"; Say "silencieux -> $($o -join ' ')"
