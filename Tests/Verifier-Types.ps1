# Cherche les types .NET utilisés par StonyAI.ps1 qui n'existent pas dans un PowerShell neuf : chacun doit être chargé (Add-Type) par la
# fonction qui s'en sert, sinon elle ne marche que « par chance », quand autre chose l'a déjà chargé (panne des fiches Word, 1.27.0).
$f = Join-Path (Split-Path $PSScriptRoot -Parent) 'StonyAI.ps1'; $a = [Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$null)
$miss = @{}
foreach ($n in $a.FindAll({ param($x) $x -is [Management.Automation.Language.TypeExpressionAst] -or $x -is [Management.Automation.Language.TypeConstraintAst] -or ($x -is [Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'New-Object') }, $true)) {
    if ($n -is [Management.Automation.Language.CommandAst]) { $e1 = @($n.CommandElements | Select-Object -Skip 1 | Where-Object { $_ -is [Management.Automation.Language.StringConstantExpressionAst] })[0]; if (-not $e1 -or $n.CommandElements[1].Extent.Text -match '(?i)^-Com') { continue }; $nm = $e1.Value -replace '\[\]$|\(.*$', ''; if ($nm -match '\[') { continue } } else { $t = $n.TypeName; if ($t.IsGeneric) { continue }; $nm = $t.FullName -replace '\[\]$', '' }
     $ok = $null -ne ($nm -as [type]); if ($ok) { continue }
    $p = $n.Parent; while ($p -and $p -isnot [Management.Automation.Language.FunctionDefinitionAst]) { $p = $p.Parent }
    $ctx = $(if ($p) { $p.Extent.Text } else { '' }); $who = $(if ($p) { $p.Name } else { "ligne $($n.Extent.StartLineNumber)" })
    $asm = $(if ($nm -match 'ZipFile$') { 'Compression\.FileSystem' } elseif ($nm -match 'IO\.Compression') { 'System\.IO\.Compression(?!\.FileSystem)' } elseif ($nm -match 'Windows\.Automation') { 'UIAutomation' } elseif ($nm -match 'Windows\.Forms') { 'Windows\.Forms' } elseif ($nm -match 'Drawing') { 'System\.Drawing' } elseif ($nm -match 'Cryptography\.Protected|DataProtection') { 'System\.Security' } else { 'Add-Type|ContentType|LoadWithPartialName|AssemblyName' })
    if (-not $p -or $ctx -notmatch $asm) { $miss["$nm dans $who"] = 1 + [int]$miss["$nm dans $who"] }
}
$miss.Keys | Sort-Object | ForEach-Object { Write-Host "TYPE $_" }; if ($miss.Count) { $global:LASTEXITCODE = 1 }; Write-Host "TYPES a verifier : $($miss.Count)"
