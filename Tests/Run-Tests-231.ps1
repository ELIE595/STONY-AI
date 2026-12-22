# Tests 2.31 : sauvegarde — anciennes versions gardées, vérification par empreintes, recherche et restauration sans écraser.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-231.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-231-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47966; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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

$usb = Join-Path $tmp 'CleUSB'; New-Item -ItemType Directory -Path $usb -Force | Out-Null; $env:STONY_DRIVES = $usb
$docs = Join-Path $tmp 'MesDocs'; New-Item -ItemType Directory -Path (Join-Path $docs 'Factures') -Force | Out-Null
Set-Content (Join-Path $docs 'Factures/facture-avril.txt') 'version 1 de la facture' -NoNewline; (Get-Item (Join-Path $docs 'Factures/facture-avril.txt')).LastWriteTime = (Get-Date).AddDays(-3)
Set-Content (Join-Path $docs 'notes.txt') 'mes notes' -NoNewline; Set-Content (Join-Path $docs 'photo-vacances.jpg') ('x' * 5000) -NoNewline
$env:STONY_RESTORE_DIR = (Join-Path $tmp 'Restaurés')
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




$bkBase = Join-Path $usb ('STONY AI Sauvegarde/' + $(if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { 'PC' }))
$set = Api 'POST' '/api/backup' @{ action = 'setup'; drive = $usb; sources = @($docs); everyHours = 24 }
$r1 = (Api 'POST' '/api/backup' @{ action = 'run' }).json.result
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Sauvegarde : première copie' '3 fichiers' { @{ ok = ($set.json.ok -and $r1.copied -eq 3 -and (Test-Path (Join-Path $bkBase 'MesDocs/Factures/facture-avril.txt'))); actual = "setup=$($set.json.ok) copiés=$($r1.copied)" } }
Set-Content (Join-Path $docs 'Factures/facture-avril.txt') 'version 2 corrigée de la facture' -NoNewline
$r2 = (Api 'POST' '/api/backup' @{ action = 'run' }).json.result
T 'Versions : l''ancienne copie est gardée' '1 version, contenu v1' { $v = @(Get-ChildItem (Join-Path $bkBase '.versions/MesDocs/Factures') -File -ErrorAction SilentlyContinue); @{ ok = ($r2.copied -eq 1 -and $v.Count -eq 1 -and (Get-Content $v[0].FullName -Raw) -eq 'version 1 de la facture' -and (Get-Content (Join-Path $bkBase 'MesDocs/Factures/facture-avril.txt') -Raw) -eq 'version 2 corrigée de la facture'); actual = "copiés=$($r2.copied) versions=$($v.Count) $($v[0].Name)" } }
$sr = (Api 'GET' '/api/backup/search?q=facture%20avril' $null).json
T 'Recherche dans la sauvegarde' '1 résultat, origine connue, 1 version' { $h = @($sr.items)[0]; @{ ok = ($sr.ok -and @($sr.items).Count -eq 1 -and $h.name -eq 'facture-avril.txt' -and $h.versions -eq 1 -and $h.original -eq (Join-Path $docs 'Factures/facture-avril.txt')); actual = "$(@($sr.items).Count) ; $($h.rel) ; versions=$($h.versions) ; origine=$($h.original)" } }
T 'Recherche : ne montre pas les anciennes versions' 'un seul résultat pour « facture »' { $x = (Api 'GET' '/api/backup/search?q=facture' $null).json; @{ ok = (@($x.items).Count -eq 1); actual = "$(@($x.items).Count) résultat(s)" } }
$rel = @($sr.items)[0].rel
T 'Restaurer : jamais d''écrasement' 'copie posée à côté, original intact' { $r = (Api 'POST' '/api/backup/restore' @{ file = $rel }).json; @{ ok = ($r.ok -and $r.besideOriginal -and $r.path -match 'restauré le \d{4}-\d\d-\d\d' -and (Get-Content $r.path -Raw) -eq 'version 2 corrigée de la facture' -and (Get-Content (Join-Path $docs 'Factures/facture-avril.txt') -Raw) -eq 'version 2 corrigée de la facture'); actual = "$($r.ok) $($r.path)" } }
T 'Restaurer une ancienne version' 'contenu v1' { $vs = (Api 'GET' ('/api/backup/versions?file=' + [uri]::EscapeDataString($rel)) $null).json; $r = (Api 'POST' '/api/backup/restore' @{ file = $rel; version = $vs.versions[0].id }).json; @{ ok = ($vs.ok -and @($vs.versions).Count -eq 1 -and $r.ok -and (Get-Content $r.path -Raw) -eq 'version 1 de la facture' -and $r.text -match 'version du'); actual = "versions=$(@($vs.versions).Count) ; $($r.text)" } }
Remove-Item (Join-Path $docs 'notes.txt')
T 'Restaurer un fichier perdu à sa place' 'notes.txt revient dans le dossier' { $h = @((Api 'GET' '/api/backup/search?q=notes' $null).json.items)[0]; $r = (Api 'POST' '/api/backup/restore' @{ file = $h.rel }).json; @{ ok = ($r.ok -and $r.path -eq (Join-Path $docs 'notes.txt') -and (Get-Content $r.path -Raw) -eq 'mes notes'); actual = "$($r.path)" } }
T 'Restaurer : chemins dangereux refusés' '400 pour ..\ et chemin absolu, version inconnue' { $a = Api 'POST' '/api/backup/restore' @{ file = '../../../etc/passwd' }; $b2 = Api 'POST' '/api/backup/restore' @{ file = $tmp }; $c = Api 'POST' '/api/backup/restore' @{ file = $rel; version = '20990101-000000' }; @{ ok = ($a.code -eq 400 -and $b2.code -eq 400 -and $c.code -eq 400); actual = "$($a.code) $($b2.code) $($c.code) $($c.json.error)" } }
$v1 = (Api 'POST' '/api/backup/verify' @{}).json
T 'Vérification : sauvegarde lisible' '3 relus, 0 abîmé' { @{ ok = ($v1.ok -and $v1.checked -eq 3 -and $v1.good -eq 3 -and @($v1.bad).Count -eq 0 -and $v1.text -match '^Sauvegarde lisible'); actual = "$($v1.checked)/$($v1.good) $($v1.text)" } }
$cp = Join-Path $bkBase 'MesDocs/photo-vacances.jpg'; $mt = (Get-Item $cp).LastWriteTimeUtc; Set-Content $cp ('y' * 5000) -NoNewline; (Get-Item $cp).LastWriteTimeUtc = $mt
$v2 = (Api 'POST' '/api/backup/verify' @{}).json
T 'Vérification : copie abîmée repérée' '1 abîmée, marquée pour recopie' { @{ ok = ($v2.ok -and @($v2.bad).Count -eq 1 -and $v2.bad[0] -match 'photo-vacances' -and (Get-Item $cp).LastWriteTimeUtc.Year -eq 2000 -and $v2.text -match 'abîmé'); actual = "$(@($v2.bad).Count) : $($v2.text)" } }
$r3 = (Api 'POST' '/api/backup' @{ action = 'run' }).json.result
T 'Recopie après vérification, sans garder la copie abîmée' 'contenu réparé (+ 2 copies restaurées sauvegardées), pas de version abîmée' { $vv = @(Get-ChildItem (Join-Path $bkBase '.versions/MesDocs') -Filter 'photo-vacances*' -File -ErrorAction SilentlyContinue); @{ ok = ($r3.copied -eq 3 -and (Get-Content $cp -Raw) -eq ('x' * 5000) -and $vv.Count -eq 0); actual = "copiés=$($r3.copied) versions abîmées=$($vv.Count)" } }
$old = Join-Path $bkBase '.versions/MesDocs/notes.20200101-000000.txt'; Set-Content $old 'ancienne' -NoNewline
T 'Anciennes versions : suppression seulement à la demande' 'refus < 30 j, 1 supprimée à 90 j, récente gardée' { $a = Api 'POST' '/api/backup/versions' @{ olderDays = 10 }; $b2 = (Api 'POST' '/api/backup/versions' @{ olderDays = 90 }).json; $keep = @(Get-ChildItem (Join-Path $bkBase '.versions/MesDocs/Factures') -File).Count; @{ ok = ($a.code -eq 400 -and $b2.ok -and $b2.removed -eq 1 -and -not (Test-Path $old) -and $keep -eq 1); actual = "refus=$($a.code) supprimées=$($b2.removed) gardée=$keep" } }
T 'État : dernière vérification et versions' 'lastVerify + versions' { $st = (Api 'GET' '/api/backup' $null).json; @{ ok = ($st.lastVerify.checked -ge 1 -and $null -ne $st.versions -and $st.versions.files -eq 1); actual = "verif=$($st.lastVerify.checked) versions=$($st.versions.files)" } }
T 'Aucun fichier personnel supprimé' 'sources intactes' { @{ ok = ((Test-Path (Join-Path $docs 'Factures/facture-avril.txt')) -and (Test-Path (Join-Path $docs 'photo-vacances.jpg')) -and (Test-Path (Join-Path $docs 'notes.txt'))); actual = 'contrôle des sources' } }
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content
T 'Interface : outils de sauvegarde et anglais' 'marqueurs' { @{ ok = ($html.Contains('id="bk-tools"') -and $html.Contains('function bkRestore(') -and $html.Contains('"Retrouver un fichier sauvegardé":"Find a backed-up file"')); actual = 'contrôle des marqueurs' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-231.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
