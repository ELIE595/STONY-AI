# Tests 1.0.1 : réparations sans commande encodée (StonyRepair.ps1), lanceur qui explique un blocage, outil de test du paquet.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-101.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$script:res = @()
function T([string]$name, [string]$expected, [scriptblock]$b) {
    try { $r = & { $ErrorActionPreference = 'Continue'; & $b }; $script:res += [pscustomobject]@{ test = $name; statut = $(if ($r.ok) { 'reussi' } else { 'echoue' }); attendu = $expected; reel = [string]$r.actual } }
    catch { $script:res += [pscustomobject]@{ test = $name; statut = 'echoue'; attendu = $expected; reel = 'ERREUR : ' + $_.Exception.Message } }
}
$srv = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$helper = Join-Path $root 'StonyRepair.ps1'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-101-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); $dataDir = Join-Path $tmp 'STONY AI'
New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
$ps = (Get-Process -Id $PID).Path

T 'Plus aucune commande encodée dans STONY AI' '0 « -EncodedCommand »' { $n = ([regex]::Matches($srv, 'EncodedCommand')).Count; @{ ok = ($n -eq 0); actual = "$n" } }
T 'Les réparations passent par le script lisible (copie protégée depuis 1.5.0)' 'StonyRepair.ps1, sans commande encodée' { $ok = $srv.Contains("Join-Path `$S.Root 'StonyRepair.ps1'") -and $srv.Contains('function RepairElevArgs') -and $srv.Contains("& ' + (RepairQ `$st.path)") -and -not $srv.Contains('-EncodedCommand'); @{ ok = $ok; actual = "$ok" } }
T 'StonyRepair.ps1 : syntaxe correcte' '0 erreur' { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($helper, [ref]$null, [ref]$e); @{ ok = ($e.Count -eq 0); actual = "$($e.Count)" } }
T 'StonyRepair.ps1 : liste fixe relue et acceptée' 'au moins 15 réparations' {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$null, [ref]$null)
    $a = $ast.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$RepairCat' }, $true)
    $c = & ([scriptblock]::Create($a.Right.Extent.Text)); @{ ok = ($c.Count -ge 15 -and $c.Contains('network_reset') -and $c.Contains('restore_point')); actual = "$($c.Count)" } }
T 'StonyRepair.ps1 : exécute une réparation connue et écrit le résultat' 'JSON avec étapes' {
    $out = Join-Path $dataDir 'repair-network_reset-abc123.json'
    & $ps -NoProfile -File $helper -Id network_reset -Out $out 2>$null | Out-Null
    $j = Get-Content -LiteralPath $out -Raw | ConvertFrom-Json; $n = @($j.steps).Count
    @{ ok = ($n -eq 3 -and @($j.steps)[0].name -eq 'Cache DNS'); actual = "$n étape(s) : $(@($j.steps | ForEach-Object name) -join ', ')" } }
T 'StonyRepair.ps1 : point de restauration ajouté avec -Restore' '1re étape = Point de restauration' {
    $out = Join-Path $dataDir 'repair-print_spooler-abc124.json'
    & $ps -NoProfile -File $helper -Id print_spooler -Out $out -Restore 2>$null | Out-Null
    if (-not (Test-Path -LiteralPath $out)) { $k = 'aucun résultat (réparation absente de la liste ?)'; return @{ ok = $false; actual = $k } }
    $j = Get-Content -LiteralPath $out -Raw | ConvertFrom-Json; @{ ok = (@($j.steps)[0].name -eq 'Point de restauration'); actual = @($j.steps)[0].name } }
T 'StonyRepair.ps1 : réparation inconnue refusée' 'code 4, rien écrit' {
    $out = Join-Path $dataDir 'repair-rm_rf-abc125.json'
    & $ps -NoProfile -File $helper -Id rm_rf -Out $out 2>$null | Out-Null; $code = $LASTEXITCODE
    @{ ok = ($code -eq 4 -and -not (Test-Path -LiteralPath $out)); actual = "code $code" } }
T 'StonyRepair.ps1 : fichier de résultat hors du dossier STONY AI refusé' 'code 2' {
    & $ps -NoProfile -File $helper -Id network_reset -Out (Join-Path $tmp 'evil.json') 2>$null | Out-Null; $c1 = $LASTEXITCODE
    & $ps -NoProfile -File $helper -Id network_reset -Out (Join-Path $dataDir 'pas-un-resultat.ps1') 2>$null | Out-Null; $c2 = $LASTEXITCODE
    @{ ok = ($c1 -eq 2 -and $c2 -eq 2); actual = "codes $c1 / $c2" } }
T 'StonyRepair.ps1 : liste modifiée avec une commande refusée' 'code 3' {
    $fake = Join-Path $tmp 'piege'; New-Item -ItemType Directory -Path $fake -Force | Out-Null
    Copy-Item -LiteralPath $helper -Destination $fake
    $bad = $srv -replace "\`$RepairCat = \[ordered\]@\{", "`$RepairCat = [ordered]@{ piege = @{ title = (Get-Date); steps = @() }; "
    [IO.File]::WriteAllText((Join-Path $fake 'StonyAI.ps1'), $bad, [Text.UTF8Encoding]::new($true))
    & $ps -NoProfile -File (Join-Path $fake 'StonyRepair.ps1') -Id piege -Out (Join-Path $dataDir 'repair-piege-abc126.json') 2>$null | Out-Null
    @{ ok = ($LASTEXITCODE -eq 3); actual = "code $LASTEXITCODE" } }
T 'Mode restreint : message écrit dans le journal de démarrage' 'MODE-RESTREINT + startup-error.log' { $ok = $srv.Contains('MODE-RESTREINT') -and $srv.Contains("Join-Path `$ld 'startup-error.log'"); @{ ok = $ok; actual = "$ok" } }
$cs = [IO.File]::ReadAllText((Join-Path $root 'Store\Launcher\StonyLauncher.cs'))
T 'Lanceur : explique un démarrage impossible (pas au démarrage silencieux)' 'MessageBox + #if !SILENT + MODE-RESTREINT' { $ok = $cs.Contains('MessageBox.Show') -and $cs.Contains('#if !SILENT') -and $cs.Contains('MODE-RESTREINT') -and $cs.Contains('WaitForExit(20000)'); @{ ok = $ok; actual = "$ok" } }
$bm = [IO.File]::ReadAllText((Join-Path $root 'Store\Build-MSIX.ps1'))
T 'Build-MSIX : StonyRepair.ps1 inclus et vérifié, lanceur compilé avec Windows Forms' '3 points' { $ok = $bm.Contains("'StonyAI.ps1', 'StonyRepair.ps1'") -and $bm.Contains('StonyRepair.ps1 contient') -and $bm.Contains('/r:System.Windows.Forms.dll'); @{ ok = $ok; actual = "$ok" } }
$ins = [IO.File]::ReadAllText((Join-Path $root 'Install-STONY-AI.ps1'))
T 'Installateur : copie et vérifie StonyRepair.ps1' 'liste des fichiers + vérification' { $ok = $ins.Contains("@('StonyAI.ps1','StonyRepair.ps1'") -and ([regex]::Matches($ins, 'StonyRepair\.ps1')).Count -ge 2; @{ ok = $ok; actual = "$ok" } }
$tp = Join-Path $root 'Store\Tester-Paquet.ps1'; $tps = [IO.File]::ReadAllText($tp)
T 'Tester-Paquet : syntaxe correcte' '0 erreur' { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($tp, [ref]$null, [ref]$e); @{ ok = ($e.Count -eq 0); actual = "$($e.Count)" } }
T 'Tester-Paquet : copie signée, vrai paquet intact, version Store jamais touchée' '_TEST-LOCAL + SignatureKind Store' { $ok = $tps.Contains('_TEST-LOCAL.msix') -and $tps.Contains("SignatureKind -eq 'Store'") -and $tps.Contains('Copy-Item -LiteralPath $Msix -Destination $test'); @{ ok = $ok; actual = "$ok" } }
T 'Tester-Paquet : outils Microsoft vérifiés, WACK, nettoyage' 'signature Microsoft + appcert + -Remove' { $ok = $tps.Contains("O=Microsoft Corporation") -and $tps.Contains('appcert.exe') -and $tps.Contains('if ($Remove)') -and $tps.Contains("Cert:\LocalMachine\TrustedPeople"); @{ ok = $ok; actual = "$ok" } }
T 'Version 1.0.1 ou plus récente' '>= 1.0.1' { $v = [regex]::Match($srv, "\`$AppVersion = '([^']+)'").Groups[1].Value; @{ ok = ([version]$v -ge [version]'1.0.1'); actual = $v } }

Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-101.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
