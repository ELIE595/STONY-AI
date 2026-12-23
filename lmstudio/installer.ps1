# Installe le vrai LM Studio sans fenêtre (programme officiel) sur la machine de test, jamais sur le PC de l'utilisateur.
$ErrorActionPreference = 'Continue'
$f = Join-Path $env:TEMP 'lms-install.ps1'; (New-Object Net.WebClient).DownloadFile('https://lmstudio.ai/install.ps1', $f)
Write-Host "SCRIPT $((Get-Item $f).Length) octets"; Select-String -Path $f -Pattern 'https?://|\.lmstudio|lms ' | Select-Object -First 25 | ForEach-Object { Write-Host "  L$($_.LineNumber) $($_.Line.Trim())" }
& powershell -NoProfile -ExecutionPolicy Bypass -File $f 2>&1 | Select-Object -Last 15 | ForEach-Object { Write-Host "  $_" }
$l = @(Get-ChildItem "$env:USERPROFILE\.lmstudio", "$env:USERPROFILE\.cache\lm-studio" -Recurse -Filter lms.exe -ErrorAction SilentlyContinue); $l | ForEach-Object { $g = Get-AuthenticodeSignature $_.FullName; Write-Host "LMS $($_.FullName) $($g.Status) $($g.SignerCertificate.Subject)" }
$lms = $l[0].FullName; & $lms version 2>&1 | Select-Object -Last 3; & $lms daemon up 2>&1 | Select-Object -Last 3; & $lms server start 2>&1 | Select-Object -Last 3; & $lms server status 2>&1
"LMS_EXE=$lms" | Out-File $env:GITHUB_ENV -Append -Encoding utf8
