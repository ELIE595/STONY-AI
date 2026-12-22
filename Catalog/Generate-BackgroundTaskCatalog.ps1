# STONY AI 1.21.0 : génère l'inventaire publié des 1 200 tâches de fond (Catalog\background-tasks.json).
# Génération reproductible : même entrée = même fichier, octet pour octet (aucune date, ordre fixe).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Catalog\Generate-BackgroundTaskCatalog.ps1 [-OutFile chemin]
param([string]$OutFile = (Join-Path $PSScriptRoot 'background-tasks.json'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BackgroundTaskCatalog.ps1')
$cat = BgCatalogBuild
$integ = BgIntegrity $cat
if ($integ.total -ne 1200 -or $integ.hasDuplicates -or -not $integ.sourcesPerTarget) { throw "Catalogue incohérent : $($integ | ConvertTo-Json -Compress)" }
$doc = [ordered]@{ version = $BgCatalogVersion; total = $integ.total; domains = $integ.domains; targets = $integ.targets; operations = $integ.operations; tasks = @($cat) }
$json = ($doc | ConvertTo-Json -Depth 6 -Compress) -replace '\r?\n', ''
[IO.File]::WriteAllText($OutFile, $json + "`n", [Text.UTF8Encoding]::new($false))
Write-Output ("{0} tâches générées dans {1}" -f $integ.total, $OutFile)
