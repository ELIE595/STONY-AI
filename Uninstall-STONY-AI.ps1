# -Silencieux : aucune question (pour Intune ou un script) ; vos données sont gardées sauf avec -EffacerDonnees. Codes : 0 = réussi, 1 = échec.
param([switch]$Silencieux, [switch]$EffacerDonnees)
$ErrorActionPreference = 'Stop'
trap { Write-Host ('ECHEC : ' + $_.Exception.Message); exit 1 }
$expected = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs\STONY AI')).TrimEnd('\')
$target = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')
$allowedParent = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs')).TrimEnd('\') + '\'
if (-not $target.StartsWith($allowedParent, [StringComparison]::OrdinalIgnoreCase) -or $target -ne $expected) {
    throw "Dossier d’installation refusé : $target"
}
$answer = if ($Silencieux) { 'o' } else { Read-Host 'Désinstaller STONY AI ? (tapez O pour oui, N pour non)' }
if ($answer -notmatch '^(o|0|oui|y|yes)$') { Write-Host 'Désinstallation annulée.'; exit 0 }
$wipe = if ($EffacerDonnees) { 'o' } elseif ($Silencieux) { 'n' } else { Read-Host 'Effacer aussi vos réglages, journaux et rapports de STONY AI ? (O pour oui, N pour non ; Entrée = non, ils sont conservés)' }
# Arrêter d'abord STONY AI (uniquement ses propres processus), puis retirer son entrée des Applications installées.
try { @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object { $_.ProcessId -ne $PID -and [string]$_.CommandLine -match 'StonyAI\.ps1' }) | ForEach-Object { try { Stop-Process -Id $_.ProcessId -Force -ErrorAction Stop } catch { Write-Verbose ('Uninstall-STONY-AI 1 : ' + $_.Exception.Message) } }; Start-Sleep -Milliseconds 800 } catch { Write-Verbose ('Uninstall-STONY-AI 2 : ' + $_.Exception.Message) }
try { Remove-Item -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\STONY AI' -Recurse -Force -ErrorAction SilentlyContinue } catch { Write-Verbose ('Uninstall-STONY-AI 3 : ' + $_.Exception.Message) }
$menuDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\STONY AI'
$startupShortcut = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup\STONY AI.lnk'
if (Test-Path -LiteralPath $startupShortcut) { Remove-Item -LiteralPath $startupShortcut -Force }
$desktopShortcut = Join-Path ([Environment]::GetFolderPath('Desktop')) 'STONY AI.lnk'
if (Test-Path -LiteralPath $desktopShortcut) { Remove-Item -LiteralPath $desktopShortcut -Force }
if (Test-Path -LiteralPath $menuDir) { Remove-Item -LiteralPath $menuDir -Recurse -Force }
if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
# 1.5.0 : le module de réparation protégé (C:\Program Files\STONY AI) ne peut être retiré qu'avec les droits administrateur.
$pfDir = Join-Path ([string]$env:ProgramFiles) 'STONY AI'
if ($Silencieux -and $env:ProgramFiles -and (Test-Path -LiteralPath $pfDir)) {
    try { Remove-Item -LiteralPath $pfDir -Recurse -Force -ErrorAction Stop } catch { Write-Host 'Le module de réparation (C:\Program Files\STONY AI) reste en place : il faut les droits administrateur pour le retirer.' }
} elseif ($env:ProgramFiles -and (Test-Path -LiteralPath $pfDir)) {
    Write-Host 'Windows va demander votre autorisation pour retirer le module de réparation (C:\Program Files\STONY AI).'
    try { Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList @('-NoProfile', '-Command', ("Remove-Item -LiteralPath '" + $pfDir.Replace("'", "''") + "' -Recurse -Force")) } catch { Write-Host 'Autorisation refusée : le dossier C:\Program Files\STONY AI reste en place (vous pouvez le supprimer vous-même).' -ForegroundColor Yellow }
}
$dataDir = Join-Path $env:APPDATA 'STONY AI'
if ($wipe -match '^(o|0|oui|y|yes)$' -and (Test-Path -LiteralPath $dataDir)) {
    Remove-Item -LiteralPath ([IO.Path]::GetFullPath($dataDir)) -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host 'STONY AI désinstallé, et ses données effacées.'
} else { Write-Host 'STONY AI désinstallé. Vos réglages et journaux sont conservés dans AppData\Roaming\STONY AI.' }
if (-not $Silencieux) { Start-Sleep -Seconds 3 }
exit 0
