# Détection pour Intune ou un script (contexte : utilisateur). Code 0 + texte = installé, à la bonne version et intact ; code 1 = à (ré)installer.
param([string]$VersionMinimum = '1.28.0')
$d = Join-Path $env:LOCALAPPDATA 'Programs\STONY AI'; $f = Join-Path $d 'StonyAI.ps1'
if (-not (Test-Path -LiteralPath $f)) { exit 1 }
$v = [regex]::Match([IO.File]::ReadAllText($f), "\`$AppVersion = '([^']+)'").Groups[1].Value
if (-not $v -or [version]$v -lt [version]$VersionMinimum) { exit 1 }
$i = Join-Path $d 'integrite.json'
if (Test-Path -LiteralPath $i) {
    $j = [IO.File]::ReadAllText($i) | ConvertFrom-Json
    foreach ($p in $j.files.PSObject.Properties) { $x = Join-Path $d $p.Name.Replace('/', '\'); if (-not (Test-Path -LiteralPath $x) -or (Get-FileHash -LiteralPath $x -Algorithm SHA256).Hash -ne $p.Value) { exit 1 } }
}
Write-Output "STONY AI $v"
exit 0
