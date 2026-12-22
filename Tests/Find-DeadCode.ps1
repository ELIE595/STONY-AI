# Rapport de code mort (3.3.2) : fonctions PowerShell et JavaScript définies mais jamais appelées.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Find-DeadCode.ps1
# Ne modifie rien : affiche la liste et sort avec le code 1 s'il y a du code mort.
$root = Split-Path $PSScriptRoot -Parent
$f = Join-Path $root 'StonyAI.ps1'
$src = [IO.File]::ReadAllText($f)
$ast = [Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$null)
$fns = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true))
$others = (Get-ChildItem $root -Recurse -Include *.ps1, *.html | Where-Object { $_.FullName -ne $f -and $_.Name -ne 'Find-DeadCode.ps1' } | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
$deadPs = @(foreach ($fn in $fns) {
    $rx = '(?<![\w-])' + [regex]::Escape($fn.Name) + '(?![\w-])'
    if (([regex]::Matches($src, $rx).Count - 1) -le 0 -and [regex]::Matches($others, $rx).Count -eq 0) { "$($fn.Name) (ligne $($fn.Extent.StartLineNumber))" }
})
$html = [IO.File]::ReadAllText((Join-Path $root 'ui\index.html'))
$jsNames = @([regex]::Matches($html, '(?:async\s+)?function\s+([A-Za-z_$][\w$]*)\s*\(') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$deadJs = @($jsNames | Where-Object { [regex]::Matches($html, '(?<![\w$])' + [regex]::Escape($_) + '(?![\w$])').Count -le 1 })
Write-Host "Fonctions PowerShell : $($fns.Count), jamais appelées : $($deadPs.Count)"
$deadPs | ForEach-Object { Write-Host "  - $_" }
Write-Host "Fonctions JavaScript : $($jsNames.Count), jamais appelées : $($deadJs.Count)"
$deadJs | ForEach-Object { Write-Host "  - $_" }
if ($deadPs.Count -or $deadJs.Count) { exit 1 }
