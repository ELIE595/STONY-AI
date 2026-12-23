# Installe le vrai LM Studio sans fenêtre (programme officiel) sur la machine de test, jamais sur le PC de l'utilisateur.
$ErrorActionPreference = 'Continue'
$f = Join-Path $env:TEMP 'lms-install.ps1'; (New-Object Net.WebClient).DownloadFile('https://lmstudio.ai/install.ps1', $f)
Write-Host "SCRIPT $((Get-Item $f).Length) octets"; Select-String -Path $f -Pattern 'https?://|\.lmstudio|lms ' | Select-Object -First 25 | ForEach-Object { Write-Host "  L$($_.LineNumber) $($_.Line.Trim())" }
function Lance([string]$exe, [string]$al, [int]$sec) { $o = Join-Path $env:TEMP ([guid]::NewGuid().ToString('N')); $p = Start-Process $exe -ArgumentList $al -PassThru -WindowStyle Hidden -RedirectStandardOutput $o -RedirectStandardError "$o.e"; $fini = $p.WaitForExit($sec * 1000); Write-Host "> $al (fini=$fini)"; Get-Content $o, "$o.e" -ErrorAction SilentlyContinue | Select-Object -Last 12 | ForEach-Object { Write-Host "  $($_.Substring(0, [math]::Min(300, $_.Length)))" } }
Lance 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File `"$f`"" 420
$l = @(Get-ChildItem "$env:USERPROFILE\.lmstudio", "$env:USERPROFILE\.cache\lm-studio" -Recurse -Filter lms.exe -ErrorAction SilentlyContinue); $l | ForEach-Object { $g = Get-AuthenticodeSignature $_.FullName; Write-Host "LMS $($_.FullName) $($g.Status) $($g.SignerCertificate.Subject)" }
$lms = $l[0].FullName
Lance $lms 'version' 30; Lance $lms 'daemon up' 90; Lance $lms 'server start' 60; Lance $lms 'server status' 30
"LMS_EXE=$lms" | Out-File $env:GITHUB_ENV -Append -Encoding utf8
