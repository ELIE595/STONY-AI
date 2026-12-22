# STONY AI — construit le paquet STONY-AI-<version>-complet.zip (1.5.0)
# Utilisé par la chaîne automatique GitHub ; marche aussi à la main :
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\Outils\Construire-Paquet.ps1
param([string]$Root = (Split-Path $PSScriptRoot -Parent), [string]$OutDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'dist'))
$ErrorActionPreference = 'Stop'
$ver = [regex]::Match([IO.File]::ReadAllText((Join-Path $Root 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value
if (-not $ver) { throw 'Version introuvable dans StonyAI.ps1.' }
$name = "STONY-AI-$ver"
$stage = Join-Path ([IO.Path]::GetTempPath()) ('stony-paquet-' + [guid]::NewGuid().ToString('N').Substring(0, 6))
$dst = Join-Path $stage $name
New-Item -ItemType Directory -Path $dst -Force | Out-Null
# Tout le dépôt, sauf ce que .gitignore exclut (résultats de tests, paquets, secrets) et le dossier .git.
Get-ChildItem -LiteralPath $Root -Force | Where-Object { $_.Name -notin '.git', 'dist' } | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $dst -Recurse -Force }
Get-ChildItem -LiteralPath $dst -Recurse -File -Force | Where-Object { $_.Name -like 'resultats-*.json' -or $_.Extension -in '.pfx', '.p12', '.key', '.pem', '.zip', '.msix' -or $_.Name -in 'session.token', 'active.port', 'account-token.bin', 'account.json' } | Remove-Item -Force
$nm = Join-Path $dst 'serveur\node_modules'; if (Test-Path -LiteralPath $nm) { Remove-Item -LiteralPath $nm -Recurse -Force }
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$zip = Join-Path $OutDir "$name-complet.zip"
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path $dst -DestinationPath $zip
Remove-Item -LiteralPath $stage -Recurse -Force
$hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
Set-Content -LiteralPath ($zip + '.sha256') -Value "$hash  $name-complet.zip" -Encoding ASCII
Write-Host "Paquet construit : $zip"
Write-Host "Empreinte SHA-256 : $hash"
