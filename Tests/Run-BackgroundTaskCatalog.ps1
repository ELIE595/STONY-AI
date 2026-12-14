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

$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('stony-catalog-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $sandbox -Force | Out-Null
$stateFile = Join-Path $sandbox 'task-scheduler.json'
Initialize-BackgroundTaskScheduler -MaxConcurrent 99 -CpuBudgetPercent 99 -MemoryBudgetMb 999 -StateFile $stateFile | Out-Null
$statusLimits = Get-BackgroundTaskSchedulerStatus
if ($statusLimits.maxConcurrent -ne 2 -or $statusLimits.cpuBudgetPercent -ne 20 -or $statusLimits.memoryBudgetMb -ne 128) { throw 'Hard scheduler budgets were not enforced' }

$safeTasks = @($catalog | Where-Object { -not $_.consentRequired } | Select-Object -First 25)
foreach ($task in $safeTasks) {
    Add-BackgroundTaskToScheduler -Task $task
}
$selected = @(Select-BackgroundTasks -Limit 20)
if ($selected.Count -gt 20) { throw 'Selection limit violated' }
$adapters = @{
    diagnostic = { param($task) "sandbox diagnostic adapter: $($task.target)" }
    entretien = { param($task) "sandbox maintenance adapter: $($task.target)" }
    confidentialité = { param($task) "sandbox privacy adapter: $($task.target)" }
}
$status = Invoke-BackgroundTaskSchedulerTick -Adapters $adapters
if ($status.runningCount -ne 0) { throw 'Running tasks remained after tick' }
if ([int]$status.maxConcurrent -ne 2) { throw 'Concurrency limit not enforced' }

$status = Stop-BackgroundTaskScheduler
Set-BackgroundTaskSchedulerPaused -Paused $false | Out-Null
$consentTask = @($catalog | Where-Object { $_.consentRequired } | Select-Object -First 1)[0]
Add-BackgroundTaskToScheduler -Task $consentTask
$beforeApproval = Invoke-BackgroundTaskSchedulerTick -Adapters $adapters
if (@($beforeApproval.history | Where-Object { $_.id -eq $consentTask.id }).Count -gt 0) { throw 'Consent task ran before approval' }
Approve-BackgroundTask -TaskId $consentTask.id | Out-Null
$afterApproval = Invoke-BackgroundTaskSchedulerTick -Adapters $adapters
if (@($afterApproval.history | Where-Object { $_.id -eq $consentTask.id }).Count -eq 0) { throw 'Approved consent task was not executed' }

Set-BackgroundTaskDependency -TaskId $safeTasks[1].id -DependencyIds @($safeTasks[0].id) | Out-Null
Initialize-BackgroundTaskScheduler -MaxConcurrent 2 -CpuBudgetPercent 20 -MemoryBudgetMb 128 -StateFile $stateFile | Out-Null

$status = Stop-BackgroundTaskScheduler
if (-not $status.paused) { throw 'Emergency stop not activated' }
Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue

[pscustomobject]@{
    ok = $true
    total = $integrity.total
    uniqueIds = $integrity.uniqueIds
    uniqueSignatures = $integrity.uniqueSignatures
    maxConcurrent = $status.maxConcurrent
    emergencyStop = $status.paused
}
