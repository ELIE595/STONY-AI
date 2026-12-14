$ErrorActionPreference = 'Stop'
$modulePath = Join-Path $PSScriptRoot '..\Catalog\BackgroundTaskCatalog.ps1'
. $modulePath

$rawCatalog = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Catalog\background-tasks.json') -Raw -Encoding UTF8
$parsedCatalog = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $rawCatalog
$directItems = [System.Collections.Generic.List[object]]::new()
if ($parsedCatalog -is [array]) { foreach ($item in $parsedCatalog) { $directItems.Add($item) } } elseif ($null -ne $parsedCatalog) { $directItems.Add($parsedCatalog) }
Write-Output ('Direct JSON count: {0}; firstId: {1}' -f $directItems.Count, $directItems[0].id)
$catalog = @(Get-BackgroundTaskCatalog)
$integrity = Test-BackgroundTaskCatalogIntegrity -Catalog $catalog
Write-Output ('Catalog count from function: {0}; integrity total: {1}' -f $catalog.Count, $integrity.total)

if (-not $integrity.minimum1000) { throw "Minimum 1000 not reached: $($integrity.total)" }
if ($integrity.hasDuplicates) { throw "Duplicate catalog ids or signatures found" }

Initialize-BackgroundTaskScheduler -MaxConcurrent 2 -CpuBudgetPercent 20 -MemoryBudgetMb 128 | Out-Null
foreach ($task in ($catalog | Select-Object -First 25)) {
    Add-BackgroundTaskToScheduler -Task $task
}
$selected = @(Select-BackgroundTasks -Limit 20)
if ($selected.Count -gt 20) { throw 'Selection limit violated' }
$status = Invoke-BackgroundTaskSchedulerTick
if ($status.runningCount -ne 0) { throw 'Running tasks remained after tick' }
if ([int]$status.maxConcurrent -ne 2) { throw 'Concurrency limit not enforced' }
$status = Stop-BackgroundTaskScheduler
if (-not $status.paused) { throw 'Emergency stop not activated' }

[pscustomobject]@{
    ok = $true
    total = $integrity.total
    uniqueIds = $integrity.uniqueIds
    uniqueSignatures = $integrity.uniqueSignatures
    maxConcurrent = $status.maxConcurrent
    emergencyStop = $status.paused
}
