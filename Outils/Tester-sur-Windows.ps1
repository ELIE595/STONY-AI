# STONY AI 1.24.1 : vérifie sur un vrai Windows ce qui ne peut pas l'être ailleurs (chiffrement, matériel, tâches de fond, lecture d'image).
# En mode test, toute action qui modifierait le PC est simulée (Corbeille, réglages…) : copies de test de STONY AI dans le dossier temporaire, aucun droit administrateur, rien n'est envoyé.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Outils\Tester-sur-Windows.ps1
param([string]$Sortie = '')
$root = Split-Path $PSScriptRoot -Parent; $lines = @()
if (-not $Sortie) { $Sortie = Join-Path ([Environment]::GetFolderPath('Desktop')) 'STONY-AI-tests-windows.txt' }
$src = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$ver = [regex]::Match($src, "\`$AppVersion = '([^']+)'").Groups[1].Value
$lines += "STONY AI $ver - tests Windows - $((Get-Date).ToString('yyyy-MM-dd HH:mm'))"
$lines += "Windows : $([Environment]::OSVersion.VersionString) - PowerShell $($PSVersionTable.PSVersion)"
$exe = (Get-Process -Id $PID).Path; $n = 0; $suites = 'Run-Tests.ps1', 'Run-Tests-Policy.ps1'
$env:STONY_TEST_REAL_FILES = $null   # sécurité : jamais d'action réelle pendant ces tests
foreach ($s in $suites) {
    $n++; Write-Host "[$n/4] $s (1 à 4 minutes)..."
    $log = Join-Path ([IO.Path]::GetTempPath()) ('stony-win-' + $n + '.log')
    $p = Start-Process -FilePath $exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root "Tests\$s") + '"')) -PassThru -NoNewWindow -RedirectStandardOutput $log
    $done = $p.WaitForExit(600000); if (-not $done) { try { $p.Kill() } catch { Write-Verbose $_.Exception.Message } }
    $c = @(Get-Content -LiteralPath $log -ErrorAction SilentlyContinue); $r = @($c | Where-Object { $_ -match 'Resultat' }) | Select-Object -Last 1
    $lines += ''; $lines += "== $s : " + $(if (-not $done) { 'délai dépassé' } elseif ($r) { ([string]$r).Trim() } else { 'pas de résultat' })
    for ($i = 0; $i -lt $c.Count; $i++) { if ($c[$i] -match '\sechoue\s') { $lines += '   ' + ($c[$i] -replace '\s{2,}', ' | ') } }
}
Write-Host '[3/4] Mode Priorité sur deux petits programmes de test...'
$prio = 'non essayé'; $ps = @()
try {
    function FixFake($n) { $null }; function StonySoft($k, $e) { Write-Verbose ([string]$e) }; function AppsStonyPids { @($PID) }
    $i = $src.IndexOf('    function PrioProcs('); $j = $src.IndexOf('    function PrioLoad'); . ([scriptblock]::Create($src.Substring($i, $j - $i)))
    $ps = @(1..2 | ForEach-Object { if ($env:OS -eq 'Windows_NT') { Start-Process ping -ArgumentList '-n', '60', '127.0.0.1' -PassThru -WindowStyle Hidden } else { Start-Process sleep -ArgumentList '60' -PassThru } }); Start-Sleep -Milliseconds 500; foreach ($q in $ps) { $q.PriorityClass = 'Normal' }
    $see = { @($ps | ForEach-Object { [string](Get-Process -Id $_.Id).PriorityClass }) -join ',' }
    $ch = @(PrioApply $ps[0].ProcessName 'BelowNormal'); $mid = & $see; foreach ($x in $ch) { [void](PrioSwap $x 'BelowNormal' 'Normal') }; $end = & $see
    $prio = $(if ($mid -eq 'BelowNormal,BelowNormal' -and $end -eq 'Normal,Normal') { 'RÉUSSI' } else { "ÉCHEC : pendant=$mid après=$end" })
} catch { $prio = 'ÉCHEC : ' + $_.Exception.Message } finally { foreach ($q in $ps) { try { $q.Kill() } catch { Write-Verbose $_.Exception.Message } } }
$lines += ''; $lines += "== Mode Priorité (vrais programmes) : $prio"
Write-Host '[4/4] Lecture du texte sur une image (une petite fenêtre va s''afficher 2 secondes)...'
$ocr = 'non essayé'; $f = $null
try {
    Add-Type -AssemblyName System.Windows.Forms; Add-Type -AssemblyName System.Drawing
    $script:why = ''; function IsWin { $env:OS -eq 'Windows_NT' }; function Oops($w, $e) { $script:why = [string]$e.Exception.Message }
    $i = $src.IndexOf('    function ErrScreenOcr('); $j = $src.IndexOf('    function ErrScreenRead'); . ([scriptblock]::Create($src.Substring($i, $j - $i)))
    $f = New-Object Windows.Forms.Form; $f.Text = 'Test STONY'; $f.Width = 520; $f.Height = 180; $f.TopMost = $true; $f.StartPosition = 'CenterScreen'; $f.BackColor = [Drawing.Color]::White
    $f.Add_Paint({ param($o, $e) $ft = New-Object Drawing.Font 'Segoe UI', 20; $e.Graphics.DrawString('Erreur 0x80070643', $ft, [Drawing.Brushes]::Black, 20, 30); $ft.Dispose() })
    $f.Show(); for ($k = 0; $k -lt 10; $k++) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
    $txt = ErrScreenOcr $f.Bounds
    $ocr = $(if ($txt -match '80070643') { 'RÉUSSI' } elseif ($txt) { 'texte lu mais différent : ' + ($txt -replace '\s+', ' ') } else { 'rien lu' + $(if ($script:why) { ' : ' + $script:why } else { ' (langue de lecture absente de Windows ?)' }) })
} catch { $ocr = 'ÉCHEC : ' + $_.Exception.Message } finally { if ($f) { $f.Close(); $f.Dispose() } }
$lines += ''; $lines += "== Lecture d'une image par Windows : $ocr"
$out = ($lines -join "`r`n"); if ($env:USERNAME -and $env:USERNAME.Length -ge 3) { $out = $out -replace [regex]::Escape($env:USERNAME), 'UTILISATEUR' }
[IO.File]::WriteAllText($Sortie, $out, [Text.UTF8Encoding]::new($true))
Write-Host ''; Write-Host $out; Write-Host ''; Write-Host "Résultat enregistré : $Sortie" -ForegroundColor Green
