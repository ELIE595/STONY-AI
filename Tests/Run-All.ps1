# Lance toutes les suites de tests STONY AI l'une après l'autre et affiche un résumé (3.1.2).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-All.ps1
# Chaque suite démarre sa propre copie de test de STONY AI (option -TestMode) ; aucune copie normale n'est touchée.
param([int]$TimeoutSec = 600, [string[]]$Skip = @('Run-Tests-InputSecurity.ps1'))
$here = $PSScriptRoot
$exe = (Get-Process -Id $PID).Path
$suites = @(Get-ChildItem -LiteralPath $here -Filter 'Run-Tests*.ps1' | Where-Object { $Skip -notcontains $_.Name } | Sort-Object Name)
$rows = @()
foreach ($s in $suites) {
    $log = Join-Path ([IO.Path]::GetTempPath()) ('stony-run-' + $s.BaseName + '.log')
    Write-Host ("Suite " + $s.Name + "…") -NoNewline
    $p = Start-Process -FilePath $exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $s.FullName + '"')) -PassThru -NoNewWindow -RedirectStandardOutput $log
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { try { $p.Kill() } catch {}; $res = 'délai dépassé' }
    else { $line = @(Get-Content -LiteralPath $log -ErrorAction SilentlyContinue | Where-Object { $_ -match 'Resultat' }) | Select-Object -Last 1; $res = if ($line) { ($line -replace '^.*Resultat\s*:\s*', '').Trim() } else { 'pas de résultat' } }
    Write-Host (' ' + $res)
    $rows += [pscustomobject]@{ suite = $s.Name; resultat = $res }
}
$ok = 0; $tot = 0
foreach ($r in $rows) { if ($r.resultat -match '^(\d+)\s*/\s*(\d+)') { $ok += [int]$Matches[1]; $tot += [int]$Matches[2] } }
Write-Host ''
$rows | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "Total : $ok / $tot tests réussis sur $($rows.Count) suites." -ForegroundColor $(if ($ok -eq $tot -and -not @($rows | Where-Object { $_.resultat -notmatch '^\d+\s*/' }).Count) { 'Green' } else { 'Yellow' })
# 1.23.0 : une suite qui plante avant la fin n'est plus oubliée dans le total.
$broken = @($rows | Where-Object { $_.resultat -notmatch '^(\d+)\s*/\s*(\d+)' } | ForEach-Object { $_.suite + ' (' + $_.resultat + ')' })
if ($broken.Count) { Write-Host ('Suites sans résultat (comptées comme échouées) : ' + ($broken -join ', ')) -ForegroundColor Red }
if ($Skip.Count) { Write-Host ('Suites ignorées : ' + ($Skip -join ', ')) }
