$ErrorActionPreference = 'Stop'

$catalogTest = Join-Path $PSScriptRoot 'Run-BackgroundTaskCatalog.ps1'
try {
    $result = & $catalogTest
    $result
} catch {
    throw ('Catalogue des taches d arriere-plan: echec. ' + $_.Exception.Message)
}
