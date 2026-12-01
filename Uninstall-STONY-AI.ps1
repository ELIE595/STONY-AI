$ErrorActionPreference = 'Stop'
$expected = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs\STONY AI')).TrimEnd('\')
$target = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')
$allowedParent = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs')).TrimEnd('\') + '\'
if (-not $target.StartsWith($allowedParent, [StringComparison]::OrdinalIgnoreCase) -or $target -ne $expected) {
    throw "Dossier d’installation refusé : $target"
}
$answer = Read-Host 'Désinstaller STONY AI ? (tapez O pour oui, N pour non)'
if ($answer -notmatch '^(o|0|oui|y|yes)$') { Write-Host 'Désinstallation annulée.'; exit 0 }
$wipe = Read-Host 'Effacer aussi vos réglages, journaux et rapports de STONY AI ? (O pour oui, N pour non ; Entrée = non, ils sont conservés)'
# Arrêter d'abord STONY AI (uniquement ses propres processus), puis retirer son entrée des Applications installées.
try { @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object { $_.ProcessId -ne $PID -and [string]$_.CommandLine -match 'StonyAI\.ps1' }) | ForEach-Object { try { Stop-Process -Id $_.ProcessId -Force -ErrorAction Stop } catch {} }; Start-Sleep -Milliseconds 800 } catch {}
try { Remove-Item -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI' -Recurse -Force -ErrorAction SilentlyContinue } catch {}
$menuDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\STONY AI'
$startupShortcut = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup\STONY AI.lnk'
if (Test-Path -LiteralPath $startupShortcut) { Remove-Item -LiteralPath $startupShortcut -Force }
$desktopShortcut = Join-Path ([Environment]::GetFolderPath('Desktop')) 'STONY AI.lnk'
if (Test-Path -LiteralPath $desktopShortcut) { Remove-Item -LiteralPath $desktopShortcut -Force }
if (Test-Path -LiteralPath $menuDir) { Remove-Item -LiteralPath $menuDir -Recurse -Force }
if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
$dataDir = Join-Path $env:APPDATA 'STONY AI'
if ($wipe -match '^(o|0|oui|y|yes)$' -and (Test-Path -LiteralPath $dataDir)) {
    Remove-Item -LiteralPath ([IO.Path]::GetFullPath($dataDir)) -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host 'STONY AI désinstallé, et ses données effacées.'
} else { Write-Host 'STONY AI désinstallé. Vos réglages et journaux sont conservés dans AppData\Roaming\STONY AI.' }
Start-Sleep -Seconds 3
