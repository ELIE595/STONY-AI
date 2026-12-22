# Tests 2.35 : alléger le PC (vieux installateurs, Bureau rangé et annulable, logiciels peu utilisés, options d'entretien).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-235.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-235-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47970; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
Set-Content -LiteralPath $lmScript -Value @'
param($port, $log)
$l = [Net.HttpListener]::new(); $l.Prefixes.Add("http://127.0.0.1:$port/"); $l.Start()
while ($true) {
    $c = $l.GetContext(); $p = $c.Request.Url.AbsolutePath; $out = ''
    if ($p -eq '/v1/models') { $out = '{"data":[{"id":"qwen2.5-7b-instruct"},{"id":"llama-3.2-3b"}]}'; $c.Response.ContentType = 'application/json' }
    elseif ($p -eq '/v1/chat/completions') {
        $sr = New-Object IO.StreamReader($c.Request.InputStream, [Text.Encoding]::UTF8); $body = $sr.ReadToEnd(); [IO.File]::WriteAllText($log, $body); $j = $body | ConvertFrom-Json
        if ($j.stream) { $c.Response.ContentType = 'text/event-stream'; $out = "data: {`"choices`":[{`"delta`":{`"content`":`"Bonjour `"}}]}`n`ndata: {`"choices`":[{`"delta`":{`"content`":`"STONY`"}}]}`n`ndata: [DONE]`n`n" }
        else { $c.Response.ContentType = 'application/json'; $out = '{"choices":[{"message":{"content":"Résumé par LM Studio : imprimante débloquée."}}]}' }
    } else { $c.Response.StatusCode = 404 }
    $b = [Text.Encoding]::UTF8.GetBytes($out); $c.Response.ContentLength64 = $b.Length; $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close()
}
'@
$lmArgs = @{ FilePath = (Get-Process -Id $PID).Path; ArgumentList = @('-NoProfile', '-File', $lmScript, $lmPort, $lmLog); PassThru = $true }; if ($IsWindows -or $PSVersionTable.PSVersion.Major -lt 6) { $lmArgs.WindowStyle = 'Hidden' }
$lmProc = Start-Process @lmArgs; Start-Sleep -Seconds 2
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

function Old($p, $days, $content = 'x') { $d = Split-Path $p -Parent; New-Item -ItemType Directory -Path $d -Force | Out-Null; Set-Content $p $content; (Get-Item $p).LastWriteTime = (Get-Date).AddDays(-$days) }
$dl = Join-Path $tmp 'Dl'; Old (Join-Path $dl 'Firefox Setup 145.0.exe') 40 ('f' * 3000); Old (Join-Path $dl 'jeu-inconnu-setup.msi') 50; Old (Join-Path $dl 'recent.exe') 5; Old (Join-Path $dl 'doc.pdf') 90; Old (Join-Path $dl 'Rangé par STONY AI/Programmes/vlc-3.0.21-win64.exe') 70
$dk = Join-Path $tmp 'Bureau'; Old (Join-Path $dk 'rapport.pdf') 10; Old (Join-Path $dk 'photo.jpg') 10; Old (Join-Path $dk 'nouveau.txt') 0; Old (Join-Path $dk 'Chrome.lnk') 30
$env:STONY_DESKTOP_DIR = $dk; $env:STONY_TRASH_DIR = (Join-Path $tmp 'Trash')
$env:STONY_FAKE_APPS = (@(@{ name = 'Mozilla Firefox'; publisher = 'Mozilla'; mb = 250; exe = 'firefox.exe' }, @{ name = 'VLC media player'; publisher = 'VideoLAN'; mb = 150; exe = 'vlc.exe' }, @{ name = 'GIMP 2.10'; publisher = 'The GIMP Team'; mb = 800; exe = 'gimp-2.10.exe' }, @{ name = 'Microsoft Teams'; publisher = 'Microsoft Corporation'; mb = 300; exe = 'ms-teams.exe' }, @{ name = 'NVIDIA Graphics Driver 560'; publisher = 'NVIDIA'; mb = 900; exe = '' }) | ConvertTo-Json -Compress)
$env:STONY_FAKE_USERASSIST = (@(@{ exe = 'firefox.exe'; last = (Get-Date).AddDays(-2).ToString('o') }, @{ exe = 'vlc.exe'; last = (Get-Date).AddDays(-200).ToString('o') }) | ConvertTo-Json -Compress)
$srv = Start-Process @sp
$U = $null; $script:T = $null; $activeFile = Join-Path $tmp 'STONY AI\active.port'
for ($i = 0; $i -lt 60 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $U = "http://127.0.0.1:$activePort"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 5).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { $script:T = $Matches[1] } } } } catch {} }
if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; try { $srv.Kill() } catch {}; exit 2 }
function Api($m, $p, $b) {
    $body = if ($null -ne $b) { if ($b -is [string]) { $b } else { $b | ConvertTo-Json -Depth 6 -Compress } } else { $null }
    try { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U$p" -Method $m -Headers @{ 'X-Stony-Token' = $script:T } -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 60; $code = [int]$r.StatusCode; $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content } }
    catch {
        $response = $_.Exception.Response; $code = [int]$response.StatusCode
        if ($_.ErrorDetails.Message) { $txt = $_.ErrorDetails.Message }
        elseif ($response) { $reader = New-Object IO.StreamReader($response.GetResponseStream()); try { $txt = $reader.ReadToEnd() } finally { $reader.Dispose() } }
        else { $txt = '' }
    }
    $j = $null; try { $j = $txt | ConvertFrom-Json } catch {}
    [pscustomobject]@{ code = $code; json = $j; text = $txt }
}
$script:res = @()
function T($name, $expect, [scriptblock]$act) {
    $ok = $false; $actual = ''
    try { $o = & $act; $ok = [bool]$o.ok; $actual = [string]$o.actual } catch { $actual = 'exception : ' + $_.Exception.Message }
    $script:res += [pscustomobject]@{ test = $name; attendu = $expect; reel = $actual; statut = $(if ($ok) { 'reussi' } else { 'echoue' }) }
}




$sc = (Api 'GET' '/api/lighten/installers' $null).json
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Installateurs : seulement les vieux .exe/.msi' '3 (dont le sous-dossier), récent et PDF exclus' { $n = @($sc.items | ForEach-Object name); @{ ok = (@($sc.items).Count -eq 3 -and $n -contains 'vlc-3.0.21-win64.exe' -and $n -notcontains 'recent.exe' -and $n -notcontains 'doc.pdf'); actual = ($n -join ', ') } }
T 'Installateurs : déjà installé reconnu' 'Firefox installé, jeu inconnu non' { $f = @($sc.items | Where-Object name -like 'Firefox*')[0]; $j = @($sc.items | Where-Object name -like 'jeu*')[0]; @{ ok = ($f.installed -and -not $j.installed); actual = "firefox=$($f.installed) jeu=$($j.installed)" } }
T 'Corbeille : fichier hors analyse refusé' 'doc.pdf ignoré' { $r = (Api 'POST' '/api/lighten/installers' @{ paths = @((Join-Path $dl 'doc.pdf')) }).json; @{ ok = ($r.n -eq 0 -and $r.skipped -eq 1 -and (Test-Path (Join-Path $dl 'doc.pdf'))); actual = "n=$($r.n) ignorés=$($r.skipped)" } }
T 'Corbeille : installateur choisi, récupérable' 'Firefox à la corbeille' { $p = @($sc.items | Where-Object name -like 'Firefox*')[0].path; $r = (Api 'POST' '/api/lighten/installers' @{ paths = @($p) }).json; @{ ok = ($r.n -eq 1 -and -not (Test-Path $p) -and @(Get-ChildItem (Join-Path $tmp 'Trash') -File).Count -eq 1); actual = "n=$($r.n) Mo=$($r.mb)" } }
$pv = (Api 'GET' '/api/lighten/desktop' $null).json
T 'Bureau : aperçu' '2 fichiers, 1 raccourci' { @{ ok = ($pv.files -eq 2 -and $pv.shortcuts -eq 1); actual = "fichiers=$($pv.files) raccourcis=$($pv.shortcuts)" } }
$dt = (Api 'POST' '/api/lighten/desktop' @{}).json
T 'Bureau : rangé par type, raccourcis et fichier du jour laissés' 'PDF → Documents, photo → Images' { $r = Join-Path $dk 'Rangé par STONY AI'; @{ ok = ($dt.n -eq 2 -and (Test-Path (Join-Path $r 'Documents/rapport.pdf')) -and (Test-Path (Join-Path $r 'Images/photo.jpg')) -and (Test-Path (Join-Path $dk 'Chrome.lnk')) -and (Test-Path (Join-Path $dk 'nouveau.txt'))); actual = "rangés=$($dt.n)" } }
T 'Bureau : annulable' 'fichiers revenus' { $u = (Api 'POST' '/api/maintenance/undo-downloads' @{}).json; @{ ok = ((Test-Path (Join-Path $dk 'rapport.pdf')) -and (Test-Path (Join-Path $dk 'photo.jpg'))); actual = "restaurés=$($u.restored)" } }
$un = (Api 'GET' '/api/lighten/unused' $null).json
T 'Logiciels peu utilisés : liste indicative' 'VLC (200 j) puis GIMP (pas vu) ; Firefox, Microsoft et pilotes exclus' { $n = @($un.items | ForEach-Object name); @{ ok = ($n.Count -eq 2 -and $n[0] -eq 'VLC media player' -and $un.items[0].lastDays -ge 199 -and $n[1] -eq 'GIMP 2.10' -and -not $un.items[1].seen); actual = ($n -join ', ') } }
T 'Logiciels : rien n''est désinstallé' 'note honnête' { @{ ok = ($un.note -match 'ne désinstalle rien'); actual = 'note présente' } }
Old (Join-Path $dk 'vieux.docx') 10
$m = (Api 'POST' '/api/maintenance' @{ enabled = $true; downloads = $false; recycle = $false; screenshots = $false; installers = $true; desktop = $true }).json
T 'Entretien : options enregistrées' 'installers + desktop' { @{ ok = ($m.status.installers -and $m.status.desktop); actual = "installateurs=$($m.status.installers) bureau=$($m.status.desktop)" } }
T 'Entretien : installateurs de plus de 60 jours seulement' 'VLC (70 j) à la corbeille, MSI (50 j) gardé' { @{ ok = (-not (Test-Path (Join-Path $dl 'Rangé par STONY AI/Programmes/vlc-3.0.21-win64.exe')) -and (Test-Path (Join-Path $dl 'jeu-inconnu-setup.msi'))); actual = "vlc=$(Test-Path (Join-Path $dl 'Rangé par STONY AI/Programmes/vlc-3.0.21-win64.exe')) msi=$(Test-Path (Join-Path $dl 'jeu-inconnu-setup.msi'))" } }
T 'Entretien : Bureau rangé chaque semaine (plus de 7 jours)' 'docx rangé' { @{ ok = (Test-Path (Join-Path $dk 'Rangé par STONY AI/Documents/vieux.docx')) -and (Test-Path (Join-Path $dk 'nouveau.txt')); actual = "docx rangé=$(Test-Path (Join-Path $dk 'Rangé par STONY AI/Documents/vieux.docx'))" } }
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
T 'Interface : carte et options, anglais' 'marqueurs' { @{ ok = ($html.Contains('id="lighten-card"') -and $html.Contains('id="maint-in"') -and $html.Contains('id="maint-dk"') -and $html.Contains('"Alléger le PC":"Lighten the PC"')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-235.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
