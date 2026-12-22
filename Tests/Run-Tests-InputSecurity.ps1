# Unit tests for request limits, filesystem boundaries, Office documents, and learned skills.
# Functions are extracted from the production script; Ollama and HttpListener are not required.
param()
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Split-Path $PSScriptRoot -Parent
$source = Join-Path $root 'StonyAI.ps1'
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($source, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors) { $parseErrors | ForEach-Object { Write-Error $_.Message }; exit 1 }
$needed = @('ReadJsonBody', 'HasReparse', 'AssertNoReparse', 'SafePath', 'Get-DeviceClass', 'Get-PressureLabel', 'Get-LargeFiles', 'Measure-AppFolder', 'Get-AlertDecision', 'SplitNaturalTask', 'CountTaskActions', 'Lev', 'Has', 'Norm', 'NormUrl', 'UrlRequestedOrKnown', 'Shortcut', 'ResolveOpen', 'PlanLine', 'ReadZipXml', 'ReadOfficeText', 'AddZipText', 'XmlEscape', 'ParseCsvRow', 'WriteOfficeFile', 'SkillList', 'SkillSave', 'SkillCtx')
$defs = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -in $needed }, $true))
foreach ($name in $needed) {
    $def = $defs | Where-Object Name -eq $name | Select-Object -First 1
    if (-not $def) { Write-Error "Function missing from source: $name"; exit 1 }
    Invoke-Expression $def.Extent.Text
}
$Apps = @{ chrome = 'chrome.exe'; 'bloc-notes' = 'notepad.exe' }
$Sites = @{ google = 'https://www.google.com' }
$AppAlias = @{ word = 'WINWORD'; excel = 'EXCEL' }
function StartAppsCached { return @() }
$script:testGrants = @()
function Grants { return $script:testGrants }
$results = @()
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-input-security-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
$safe = Join-Path $tmp 'allowed'
$outside = Join-Path $tmp 'outside'
New-Item -ItemType Directory -Path $safe,$outside -Force | Out-Null
$insideFile = Join-Path $safe 'notes.txt'
$outsideFile = Join-Path $outside 'secret.txt'
$SkillsF = Join-Path $safe 'skills.json'
Set-Content -LiteralPath $insideFile -Value 'test'
Set-Content -LiteralPath $outsideFile -Value 'private'

$docxPath = Join-Path $safe 'sample.docx'; $xlsxPath = Join-Path $safe 'sample.xlsx'

$script:testGrants = @(@{ path = $safe; write = $true })
try {
    $resolved = SafePath $insideFile $false
    $results += [pscustomobject]@{ test = 'allowed path'; status = 'passed'; detail = $resolved }
} catch { $results += [pscustomobject]@{ test = 'allowed path'; status = 'failed'; detail = $_.Exception.Message } }

$blocked = $false
try { [void](SafePath $outsideFile $false) } catch { $blocked = $true }
if ($blocked) { $results += [pscustomobject]@{ test = 'outside path'; status = 'passed'; detail = 'refused' } }
else { $results += [pscustomobject]@{ test = 'outside path'; status = 'failed'; detail = 'accepted' } }

$script:testGrants = @(@{ path = $safe; write = $false })
$blocked = $false
try { [void](SafePath $insideFile $true) } catch { $blocked = $true }
if ($blocked) { $results += [pscustomobject]@{ test = 'write without grant'; status = 'passed'; detail = 'refused' } }
else { $results += [pscustomobject]@{ test = 'write without grant'; status = 'failed'; detail = 'accepted' } }

$laptop = Get-DeviceClass @(10) 'Fabricant portable' 0
$desktop = Get-DeviceClass @(3) 'Fabricant bureau' 0
$vm = Get-DeviceClass @() 'Virtual Machine' 0
if ($laptop.type -eq 'Ordinateur portable' -and $desktop.type -eq 'Ordinateur de bureau' -and $vm.type -eq 'Machine virtuelle probable') { $results += [pscustomobject]@{ test = 'device type classification'; status = 'passed'; detail = "$($laptop.type), $($desktop.type), $($vm.type)" } }
else { $results += [pscustomobject]@{ test = 'device type classification'; status = 'failed'; detail = "$($laptop.type), $($desktop.type), $($vm.type)" } }
$compound = @(SplitNaturalTask 'ouvre Chrome et installe-moi Visual Studio')
$after = @(SplitNaturalTask 'ouvre Word, puis crée un document et envoie un courriel')
if ($compound.Count -eq 2 -and $compound[0] -eq 'ouvre Chrome' -and $compound[1] -eq 'installe-moi Visual Studio' -and $after.Count -eq 3) { $results += [pscustomobject]@{ test = 'natural language task decomposition'; status = 'passed'; detail = ($compound -join ' → ') } }
else { $results += [pscustomobject]@{ test = 'natural language task decomposition'; status = 'failed'; detail = "compound=$($compound -join ' | '); after=$($after -join ' | ')" } }
$verbCount = CountTaskActions 'ouvre Chrome pour installer Blender et écris un résumé'
$frenchPair = CountTaskActions 'je voudrais que tu ouvres Chrome pour installer Visual Studio'; $englishPair = CountTaskActions 'open Chrome to install Visual Studio'
if ($verbCount -ge 3 -and $frenchPair -ge 2 -and $englishPair -ge 2) { $results += [pscustomobject]@{ test = 'multi-intent fast-path guard'; status = 'passed'; detail = "compound French/English requests route to the full planner ($verbCount, $frenchPair, $englishPair action verbs)" } }
else { $results += [pscustomobject]@{ test = 'multi-intent fast-path guard'; status = 'failed'; detail = "detected $verbCount, $frenchPair, $englishPair action verbs" } }
$openChrome = @(PlanLine 'ouvre Chrome'); $installVs = @(PlanLine 'installe-moi Visual Studio'); $webQuery = @(PlanLine 'cherche sur le web configuration requise de Visual Studio')
if ($openChrome.Count -eq 1 -and $openChrome[0].tool -eq 'open_app' -and $installVs[0].tool -eq 'open_url' -and $installVs[0].args.url -eq 'https://visualstudio.microsoft.com/downloads/' -and $webQuery[0].tool -eq 'web_search' -and $webQuery[0].args.query -eq 'configuration requise de visual studio') { $results += [pscustomobject]@{ test = 'application, official install page, and web search plan'; status = 'passed'; detail = 'Chrome stays a Windows app; Visual Studio uses Microsoft; web query is explicit.' } }
else { $results += [pscustomobject]@{ test = 'application, official install page, and web search plan'; status = 'failed'; detail = "open=$($openChrome[0].tool) install=$($installVs[0].tool) url=$($installVs[0].args.url) search=$($webQuery[0].tool) query=$($webQuery[0].args.query)" } }
$installOther = @(PlanLine 'installe-moi Blender'); $officialKnown = UrlRequestedOrKnown 'ouvre Visual Studio' 'https://visualstudio.microsoft.com/downloads/'; $explicitHost = UrlRequestedOrKnown 'ouvre example.test' 'https://example.test'; $userNamedDomain = UrlRequestedOrKnown 'ouvre Chrome, vas sur TryHackMe' 'https://tryhackme.com'; $unrelatedHost = UrlRequestedOrKnown 'ouvre zzqsite' 'https://unrelated.test'; $substringHost = UrlRequestedOrKnown 'ouvre notgoogle.com' 'https://www.google.com'
if ($installOther[0].tool -eq 'web_search' -and $installOther[0].args.query -match 'blender' -and $installOther[0].args.query -match 'officiel' -and $officialKnown -and $explicitHost -and $userNamedDomain -and -not $unrelatedHost -and -not $substringHost) { $results += [pscustomobject]@{ test = 'generic install research and URL grounding'; status = 'passed'; detail = 'requested site names resolve to matching domains; unrelated substring domains are rejected' } }
else { $results += [pscustomobject]@{ test = 'generic install research and URL grounding'; status = 'failed'; detail = "install=$($installOther[0].tool) query=$($installOther[0].args.query) official=$officialKnown explicit=$explicitHost named=$userNamedDomain unrelated=$unrelatedHost substring=$substringHost" } }
$lowPressure = Get-PressureLabel 4 ([Nullable[double]]10)
$mediumPressure = Get-PressureLabel 9 ([Nullable[double]]10)
$highPressure = Get-PressureLabel 5 ([Nullable[double]]55)
if ($lowPressure -eq 'faible' -and $mediumPressure -eq 'modérée' -and $highPressure -eq 'forte') { $results += [pscustomobject]@{ test = 'process pressure thresholds'; status = 'passed'; detail = 'low, moderate, high' } }
else { $results += [pscustomobject]@{ test = 'process pressure thresholds'; status = 'failed'; detail = "$lowPressure, $mediumPressure, $highPressure" } }
$now = Get-Date; $alertState = @{ since = $now.AddSeconds(-31); notified = $false }
$alertStart = Get-AlertDecision ([Nullable[double]]90) 90 85 30 $null $now
$alertFire = Get-AlertDecision ([Nullable[double]]90) 90 85 30 $alertState $now
$alertReset = Get-AlertDecision ([Nullable[double]]87) 90 85 30 $alertState $now
$alertClear = Get-AlertDecision ([Nullable[double]]84) 90 85 30 $alertState $now
$diskFire = Get-AlertDecision ([Nullable[double]]90) 90 88 0 $null $now
if ($alertStart -eq 'start' -and $alertFire -eq 'fire' -and $alertReset -eq 'reset' -and $alertClear -eq 'clear' -and $diskFire -eq 'start') { $results += [pscustomobject]@{ test = 'alert duration and hysteresis'; status = 'passed'; detail = '90% thresholds, 30s hold, 85/88% rearm levels' } }
else { $results += [pscustomobject]@{ test = 'alert duration and hysteresis'; status = 'failed'; detail = "$alertStart, $alertFire, $alertReset, $alertClear, $diskFire" } }

$scanDir = Join-Path $safe 'scan'; New-Item -ItemType Directory -Path $scanDir -Force | Out-Null
Set-Content -LiteralPath (Join-Path $scanDir 'movie.mp4') -Value 'metadata fixture'
Set-Content -LiteralPath (Join-Path $scanDir 'notes.txt') -Value 'metadata fixture'
$folderMeasure = Measure-AppFolder $scanDir @($safe) 100; $blockedMeasure = Measure-AppFolder $outside @($safe) 100
if ($folderMeasure.ok -and $folderMeasure.bytes -gt 0 -and -not $blockedMeasure.ok) { $results += [pscustomobject]@{ test = 'install folder size estimate boundary'; status = 'passed'; detail = "measured=$($folderMeasure.bytes) bytes; path outside approved roots refused" } }
else { $results += [pscustomobject]@{ test = 'install folder size estimate boundary'; status = 'failed'; detail = "ok=$($folderMeasure.ok) bytes=$($folderMeasure.bytes) outside=$($blockedMeasure.ok)" } }
$scan = Get-LargeFiles @(@{ path = $scanDir }) 100 10
$outsideScan = Get-LargeFiles @(@{ path = $safe }) 100 10
$limitedScan = Get-LargeFiles @(@{ path = $safe }) 1 10
if ($scan.rootsScanned -eq 1 -and @($scan.videos).Count -eq 1 -and @($scan.files | Where-Object { $_.path -match 'outside\\secret' }).Count -eq 0 -and @($outsideScan.files | Where-Object { $_.path -eq $outsideFile }).Count -eq 0) { $results += [pscustomobject]@{ test = 'large file scan grant boundary'; status = 'passed'; detail = "scanned=$($scan.scannedEntries), video=$(@($scan.videos).Count), outside excluded" } }
else { $results += [pscustomobject]@{ test = 'large file scan grant boundary'; status = 'failed'; detail = "roots=$($scan.rootsScanned), files=$(@($scan.files).Count), videos=$(@($scan.videos).Count)" } }
if ($limitedScan.truncated -and $limitedScan.scannedEntries -eq 1) { $results += [pscustomobject]@{ test = 'large file scan hard limit'; status = 'passed'; detail = 'scan stops at configured entry cap' } }
else { $results += [pscustomobject]@{ test = 'large file scan hard limit'; status = 'failed'; detail = "count=$($limitedScan.scannedEntries), truncated=$($limitedScan.truncated)" } }

try {
    WriteOfficeFile $docxPath '.docx' "Bonjour document Word`nDeuxième paragraphe"
    $wordText = ReadOfficeText $docxPath
    if ($wordText -match 'Bonjour document Word' -and $wordText -match 'Deuxième paragraphe') { $results += [pscustomobject]@{ test = 'DOCX write/read'; status = 'passed'; detail = 'document package written and extracted' } }
    else { $results += [pscustomobject]@{ test = 'DOCX write/read'; status = 'failed'; detail = 'text missing' } }
} catch { $results += [pscustomobject]@{ test = 'DOCX write/read'; status = 'failed'; detail = $_.Exception.Message } }
try {
    WriteOfficeFile $xlsxPath '.xlsx' "Nom,`"Valeur 42`"`nAline,120"
    $excelText = ReadOfficeText $xlsxPath
    if ($excelText -match 'Nom.*Valeur 42' -and $excelText -match 'Aline.*120') { $results += [pscustomobject]@{ test = 'XLSX write/read'; status = 'passed'; detail = 'CSV rows round-tripped as cells' } }
    else { $results += [pscustomobject]@{ test = 'XLSX write/read'; status = 'failed'; detail = 'cell values missing' } }
} catch { $results += [pscustomobject]@{ test = 'XLSX write/read'; status = 'failed'; detail = $_.Exception.Message } }
try {
    $candidateSkills = @(1..22 | ForEach-Object { [pscustomobject]@{ id = "s$_"; title = "Procedure $_"; instruction = "Approved guidance $_"; at = (Get-Date).ToString('o') } })
    SkillSave $candidateSkills; $storedSkills = @(SkillList); $skillContext = SkillCtx
    if ($storedSkills.Count -eq 20 -and $storedSkills[-1].title -eq 'Procedure 22' -and $skillContext -match 'Procedure 22' -and $skillContext -notmatch 'Procedure 1 :') { $results += [pscustomobject]@{ test = 'Local learning storage'; status = 'passed'; detail = 'bounded, persistent, recent context' } }
    else { $results += [pscustomobject]@{ test = 'Local learning storage'; status = 'failed'; detail = "count=$($storedSkills.Count) latest=$($storedSkills[-1].title)" } }
} catch { $results += [pscustomobject]@{ test = 'Local learning storage'; status = 'failed'; detail = $_.Exception.Message } }

$validText = ConvertTo-Json -InputObject @{ ok = $true } -Compress
$validBytes = [Text.Encoding]::UTF8.GetBytes($validText)
$validStream = [IO.MemoryStream]::new($validBytes)
try {
    $json = ReadJsonBody $validStream $validBytes.Length 64
    if ($json.ok -eq $true) { $results += [pscustomobject]@{ test = 'valid bounded JSON'; status = 'passed'; detail = 'decoded' } }
    else { $results += [pscustomobject]@{ test = 'valid bounded JSON'; status = 'failed'; detail = 'unexpected result' } }
} catch { $results += [pscustomobject]@{ test = 'valid bounded JSON'; status = 'failed'; detail = $_.Exception.Message } }
$validStream.Dispose()

$largeBytes = [Text.Encoding]::UTF8.GetBytes(('x' * 128))
$chunkedStream = [IO.MemoryStream]::new($largeBytes)
$blocked = $false
try { [void](ReadJsonBody $chunkedStream -1 32) } catch { $blocked = $_.Exception.Message -match 'trop volumineuse' }
if ($blocked) { $results += [pscustomobject]@{ test = 'oversized chunked body'; status = 'passed'; detail = 'refused' } }
else { $results += [pscustomobject]@{ test = 'oversized chunked body'; status = 'failed'; detail = 'accepted' } }
$chunkedStream.Dispose()

$knownStream = [IO.MemoryStream]::new($validBytes)
$blocked = $false
try { [void](ReadJsonBody $knownStream 65 64) } catch { $blocked = $_.Exception.Message -match 'trop volumineuse' }
if ($blocked -and $knownStream.Position -eq 0) { $results += [pscustomobject]@{ test = 'oversized content length'; status = 'passed'; detail = 'rejected before read' } }
else { $results += [pscustomobject]@{ test = 'oversized content length'; status = 'failed'; detail = 'not rejected before read' } }
$knownStream.Dispose()

$systemLink = 'C:\Users\All Users'
if (Test-Path -LiteralPath $systemLink) {
    try {
        $isReparse = [bool]([IO.File]::GetAttributes($systemLink) -band [IO.FileAttributes]::ReparsePoint)
        if ($isReparse) {
            $script:testGrants = @(@{ path = $systemLink; write = $true })
            $blocked = $false
            try { [void](SafePath $systemLink $false) } catch { $blocked = $true }
            if ($blocked) { $results += [pscustomobject]@{ test = 'reparse grant root'; status = 'passed'; detail = 'real reparse point refused' } }
            else { $results += [pscustomobject]@{ test = 'reparse grant root'; status = 'failed'; detail = 'root link accepted' } }
        } else { $results += [pscustomobject]@{ test = 'reparse grant root'; status = 'skipped'; detail = 'reference path has no ReparsePoint attribute' } }
    } catch { $results += [pscustomobject]@{ test = 'reparse grant root'; status = 'skipped'; detail = $_.Exception.Message } }
} else { $results += [pscustomobject]@{ test = 'reparse grant root'; status = 'skipped'; detail = 'reference link unavailable' } }

$link = Join-Path $safe 'escape'
$linkMade = $false
try { New-Item -ItemType Junction -Path $link -Target $outside -ErrorAction Stop | Out-Null; $linkMade = $true } catch {}
if (-not $linkMade) {
    try { New-Item -ItemType SymbolicLink -Path $link -Target $outside -ErrorAction Stop | Out-Null; $linkMade = $true } catch {}
}
if ($linkMade) {
    $script:testGrants = @(@{ path = $safe; write = $true })
    $blocked = $false
    try { [void](SafePath (Join-Path $link 'secret.txt') $false) } catch { $blocked = $true }
    if ($blocked) { $results += [pscustomobject]@{ test = 'child link escape'; status = 'passed'; detail = 'refused' } }
    else { $results += [pscustomobject]@{ test = 'child link escape'; status = 'failed'; detail = 'accepted' } }
    $linkScan = Get-LargeFiles @(@{ path = $safe }) 100 30
    if (@($linkScan.files | Where-Object { $_.path -eq $outsideFile }).Count -eq 0) { $results += [pscustomobject]@{ test = 'large file scan skips reparse points'; status = 'passed'; detail = 'junction target omitted' } }
    else { $results += [pscustomobject]@{ test = 'large file scan skips reparse points'; status = 'failed'; detail = 'junction target was included' } }
    try { Remove-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue } catch {}
} else { $results += [pscustomobject]@{ test = 'child link escape'; status = 'skipped'; detail = 'environment blocks creating NTFS links' } }

$tmpFull = [IO.Path]::GetFullPath($tmp)
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
if ($tmpFull.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $tmpFull -Recurse -Force -ErrorAction SilentlyContinue }
$results | Format-Table test,status,detail -AutoSize -Wrap | Out-String -Width 160 | Write-Host
$failures = @($results | Where-Object status -eq 'failed').Count
$skips = @($results | Where-Object status -eq 'skipped').Count
$results | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'resultats-integrite.json') -Encoding UTF8
Write-Host "Result: $(@($results | Where-Object status -eq 'passed').Count) passed, $failures failed, $skips skipped."
if ($failures) { exit 1 }
