# Passage 1.29.0 -> 1.30.0 -> 1.29.0 -> 1.30.0 sur les mêmes données fictives : rien n'est perdu, journal toujours lisible.
param([string]$V129, [string]$V130)
$tmp = Join-Path $env:RUNNER_TEMP ('retour-' + (Get-Random)); $sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd | Out-Null; $env:APPDATA = $tmp; $bad = 0
function Tour([string]$app, [string]$note, [scriptblock]$plus) {
    Remove-Item "$sd\active.port" -ErrorAction SilentlyContinue
    $p = Start-Process powershell.exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$app\StonyAI.ps1`"", '-NoBrowser', '-TestMode' -PassThru -WindowStyle Hidden
    $u = $null; for ($i = 0; $i -lt 120 -and -not $u; $i++) { Start-Sleep -Milliseconds 500; try { $pt = (Get-Content "$sd\active.port" -Raw).Trim(); $h = @{ 'X-Stony-Token' = (Get-Content "$sd\session.token" -Raw).Trim() }; $z = Invoke-RestMethod "http://127.0.0.1:$pt/api/health" -Headers $h -TimeoutSec 5; $u = "http://127.0.0.1:$pt" } catch { $u = $null } }
    if (-not $u) { Write-Host "ECHEC $note : ne démarre pas"; $script:bad++; $p.Kill(); return }
    1..3 | ForEach-Object { [void](Invoke-RestMethod "$u/api/memory" -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body (@{ text = "$note $_" } | ConvertTo-Json)) }
    $v = Invoke-RestMethod "$u/api/audit/verify" -Headers $h; $n = @((Invoke-RestMethod "$u/api/memory" -Headers $h).items).Count; $script:tot += 3; $q = Invoke-RestMethod "$u/api/panic" -Headers $h
    $ok = $v.ok -and $n -eq $script:tot -and -not $q.panic; if (-not $ok) { $script:bad++ }; Write-Host "$(if ($ok) { 'ok   ' } else { 'ECHEC' }) $note : version $($z.version), souvenirs $n sur $($script:tot), bloqué=$($q.panic), journal ok=$($v.ok) ; $($v.note)"
    $p.Kill(); $p.WaitForExit(); Start-Sleep 1
}
$script:tot = 0
Tour $V129 'départ 1.29.0'; Tour $V130 'mise à jour 1.30.0'; Tour $V129 'retour 1.29.0'; Tour $V130 'de nouveau 1.30.0'
exit $bad
