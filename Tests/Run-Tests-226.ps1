# Tests 2.26 : LM Studio (serveur local compatible OpenAI simulé), niveau d'explication, sources, suggestions, écrans bleus.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-226.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-226-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$lmPort = 47961; $lmLog = Join-Path $tmp 'lm-last.json'; $lmScript = Join-Path $tmp 'lmsrv.ps1'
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
$env:STONY_FAKE_BUGCHECKS = ('[{"at":"' + (Get-Date).AddDays(-3).ToString('s') + '","message":"The computer has rebooted from a bugcheck.  The bugcheck was: 0x0000009f (0x0000000000000003, 0xffffd30a)."},' + '{"at":"' + (Get-Date).AddDays(-10).ToString('s') + '","message":"Le contrôle de bogue était : 0x0000009f (0x3)."},' + '{"at":"' + (Get-Date).AddDays(-20).ToString('s') + '","message":"The bugcheck was: 0x00000133 (0x1)."},' + '{"at":"' + (Get-Date).AddDays(-30).ToString('s') + '","message":"The bugcheck was: 0x12345678 (0x1)."}]')
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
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

$lmUrl = "http://127.0.0.1:$lmPort"
function SaveSet($extra) { $cur = (Api 'GET' '/api/settings' $null).json.settings; $b = @{}; foreach ($pp in $cur.PSObject.Properties) { $b[$pp.Name] = $pp.Value }; foreach ($k in $extra.Keys) { $b[$k] = $extra[$k] }; Api 'POST' '/api/settings' $b }
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'LM Studio : modèle obligatoire' '400 avec message' { $r = SaveSet @{ provider = 'lmstudio'; lmstudioUrl = $lmUrl; lmModel = '' }; @{ ok = ($r.code -eq 400 -and (@($r.json.errors) -join ' ') -match 'modèle LM Studio'); actual = (@($r.json.errors) -join ' | ') } }
T 'LM Studio : adresse non locale refusée' '400' { $r = SaveSet @{ provider = 'lmstudio'; lmstudioUrl = 'http://192.168.1.20:1234'; lmModel = 'x' }; @{ ok = ($r.code -eq 400 -and (@($r.json.errors) -join ' ') -match 'locale'); actual = (@($r.json.errors) -join ' | ') } }
T 'LM Studio : détection des modèles' '2 modèles' { $r = Api 'GET' "/api/lmstudio/models?url=$lmUrl" $null; @{ ok = ($r.json.online -and @($r.json.models).Count -eq 2 -and @($r.json.models) -contains 'qwen2.5-7b-instruct'); actual = (@($r.json.models) -join ', ') } }
T 'LM Studio : enregistré et reconnu comme prêt' 'online, modèle présent' { $r = SaveSet @{ provider = 'lmstudio'; lmstudioUrl = $lmUrl; lmModel = 'qwen2.5-7b-instruct' }; $m = Api 'GET' '/api/models' $null; @{ ok = ($r.json.ok -and $m.json.online -and $m.json.provider -eq 'lmstudio' -and $m.json.configuredInstalled); actual = "ok=$($r.json.ok) online=$($m.json.online) pret=$($m.json.configuredInstalled)" } }
T 'Chat via LM Studio : sources annoncées puis réponse en flux' 'context puis « Bonjour STONY »' { $r = Api 'POST' '/api/chat' @{ messages = @(@{ role = 'user'; content = 'Bonjour' }); fast = $false; level = 'simple' }; $lines = @($r.text -split "`n" | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json }); $txt = (@($lines | Where-Object { $_.message } | ForEach-Object { $_.message.content }) -join ''); @{ ok = ($null -ne $lines[0].context -and $lines[0].context.provider -eq 'lmstudio' -and $txt -eq 'Bonjour STONY' -and @($lines | Where-Object { $_.done }).Count -eq 1); actual = "premiere=$(($lines[0] | ConvertTo-Json -Compress -Depth 4)) texte=$txt" } }
T 'Niveau simple et règle d honnêteté transmis au modèle' 'français simple + « Je ne sais pas »' { $j = Get-Content $lmLog -Raw | ConvertFrom-Json; $sys = [string]$j.messages[0].content; @{ ok = ($sys -match 'français simple' -and $sys -match 'Je ne sais pas' -and $j.model -eq 'qwen2.5-7b-instruct' -and $j.stream -eq $true); actual = "modele=$($j.model) français simple=$($sys -match 'français simple')" } }
T 'Niveau expert transmis' 'technique' { Api 'POST' '/api/chat' @{ messages = @(@{ role = 'user'; content = 'Explique le DNS' }); fast = $true; level = 'expert' } | Out-Null; $sys = [string]((Get-Content $lmLog -Raw | ConvertFrom-Json).messages[0].content); @{ ok = ($sys -match 'technique' -and $sys -notmatch 'débute'); actual = 'ok' } }
T 'LM Studio : appels non diffusés (résumé de conversation)' 'mode=ia, texte du modèle' { Api 'POST' '/api/conversations' @{ action = 'remember'; on = $true } | Out-Null; Api 'POST' '/api/conversations' @{ action = 'save'; id = 'abcdef0123456789'; messages = @(@{ role = 'user'; content = 'Mon imprimante bloque' }, @{ role = 'assistant'; content = 'Utilisez Débloquer l impression.' }) } | Out-Null; $r = Api 'POST' '/api/conversations' @{ action = 'summarize'; id = 'abcdef0123456789' }; @{ ok = ($r.json.mode -eq 'ia' -and $r.json.summary -match 'LM Studio'); actual = "mode=$($r.json.mode) resume=$($r.json.summary)" } }
T 'LM Studio : préchauffage inutile annoncé, auto-test OK' 'note + ia ok' { $w = Api 'POST' '/api/warmup' '{}'; $st = Api 'GET' '/api/selftest' $null; $ia = @($st.json.items | Where-Object id -eq 'ia')[0]; @{ ok = ($w.json.note -match 'LM Studio' -and $ia.status -eq 'ok' -and $ia.label -match 'LM Studio'); actual = "$($w.json.note) | $($ia.status) $($ia.detail)" } }
T 'Suggestions : 4 questions selon l état du PC' '4 questions' { $r = Api 'GET' '/api/suggestions' $null; @{ ok = (@($r.json.items).Count -eq 4 -and (@($r.json.items) -join ' ') -match 'sauvegarder'); actual = (@($r.json.items) -join ' | ') } }
T 'Écrans bleus : codes regroupés et expliqués (anglais et français)' '0x9f x2 en tête, 0x133, inconnu' { $r = Api 'GET' '/api/crash/explain' $null; $i = @($r.json.items); @{ ok = ($r.json.total -eq 4 -and $i[0].code -eq '0x0000009f' -and $i[0].count -eq 2 -and $i[0].name -eq 'DRIVER_POWER_STATE_FAILURE' -and @($i | Where-Object code -eq '0x00000133')[0].name -eq 'DPC_WATCHDOG_VIOLATION' -and @($i | Where-Object code -eq '0x12345678')[0].name -eq 'Code inconnu'); actual = (($i | ForEach-Object { "$($_.code)=$($_.name) x$($_.count)" }) -join ' | ') } }
T 'Retour à Ollama possible' 'provider=ollama' { $r = SaveSet @{ provider = 'ollama' }; @{ ok = ($r.json.ok -and $r.json.settings.provider -eq 'ollama' -and $r.json.settings.lmModel -eq 'qwen2.5-7b-instruct'); actual = "ok=$($r.json.ok) lmModel garde=$($r.json.settings.lmModel)" } }
T 'Interface : LM Studio, niveau, suggestions, export, écrans bleus' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; @{ ok = ($h.Contains('value="lmstudio"') -and $h.Contains('id="s-lm-model"') -and $h.Contains('id="lvl"') -and $h.Contains('id="sugg"') -and $h.Contains('exportConversation()') -and $h.Contains('id="bsod-card"') -and $h.Contains('CARTE SYSTÈME')); actual = 'ok' } }

try { $lmProc.Kill() } catch {}
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-226.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
