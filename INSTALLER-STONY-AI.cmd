@echo off
rem STONY AI - installation en un double-clic.
rem Retire la marque "telecharge depuis Internet" des fichiers du paquet, puis lance l installateur.
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-ChildItem -LiteralPath $PWD -Recurse | Unblock-File; & (Join-Path $PWD Install-STONY-AI.ps1)"
echo.
pause
