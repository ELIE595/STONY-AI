# Tests 1.26.0 : Secours automatique (PC saturé, programme bloqué, extinction brutale), LM Studio renforcé.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1260.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1260-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

# --- faux PC saturé : un navigateur et un jeu lourds derrière, un éditeur devant, un appel vidéo et l'antivirus à ne jamais toucher ---
$env:STONY_FAKE_APPS = '[{"id":511,"name":"GrosNavigateur","title":"Page","responding":true,"mb":900,"cpu":3},{"id":512,"name":"GrosNavigateur","title":"","responding":true,"mb":400,"cpu":3},{"id":521,"name":"Montage","title":"Film","responding":true,"mb":700,"cpu":9},{"id":531,"name":"Editeur","title":"Lettre","responding":true,"mb":300,"cpu":2},{"id":541,"name":"Teams","title":"Appel","responding":true,"mb":800,"cpu":9}]'
$env:STONY_FAKE_RELIEF = '[{"name":"GrosNavigateur","cpu":22,"mb":1300},{"name":"Montage","cpu":35,"mb":700},{"name":"Editeur","cpu":12,"mb":300,"fg":true},{"name":"Teams","cpu":15,"mb":800},{"name":"MsMpEng","cpu":30,"mb":250},{"name":"svchost","cpu":12,"mb":900},{"name":"Petit","cpu":1,"mb":40}]'
$env:STONY_FAKE_RELIEFALERT = '{"cpu":true,"ram":true}'
$t41 = (Get-Date).AddHours(-3); $env:STONY_FAKE_BOOT41 = $t41.ToString('o'); $u41 = ([DateTimeOffset]$t41).ToUnixTimeSeconds()
[IO.File]::WriteAllText((Join-Path $sd 'history.jsonl'), ((@(420, 360, 300, 240) | ForEach-Object { '{"t":' + ($u41 - $_) + ',"h":9,"cpu":58.1,"ram":92.3,"disk":92}' }) -join "`n") + "`n")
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



$srvTxt = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
$ui = [IO.File]::ReadAllText((Join-Path $root 'ui\index.html'))

# --- Secours automatique ---
$s0 = (Api 'GET' '/api/relief' $null).json
T 'Secours : allumé par défaut, garde en marche' 'on, watching' { for ($i = 0; $i -lt 20 -and -not $s0.watching; $i++) { Start-Sleep 1; $s0 = (Api 'GET' '/api/relief' $null).json }; @{ ok = ($s0.on -and $s0.watching -and -not $s0.active); actual = "on=$($s0.on) garde=$($s0.watching)" } }
$k1 = (Api 'POST' '/api/relief/tick' '{}').json; $s1 = (Api 'GET' '/api/relief' $null).json
T 'PC saturé : les programmes lourds d''arrière-plan passent après, tout de suite' 'GrosNavigateur et Montage' { @{ ok = ($k1.acted -and (@($s1.lowered | Sort-Object) -join ',') -eq 'GrosNavigateur,Montage'); actual = (@($s1.lowered) -join ',') } }
T 'Jamais touchés : programme utilisé, appel vidéo, antivirus, Windows, petits programmes' 'aucun' { $bad = @($s1.lowered | Where-Object { $_ -in 'Editeur', 'Teams', 'MsMpEng', 'svchost', 'Petit' }); @{ ok = ($bad.Count -eq 0); actual = "$($bad.Count)" } }
T 'Le message dit ce qui a été FAIT, et que rien n''est fermé' 'action + rien fermé' { $m = @($s1.log | Where-Object { $_.kind -eq 'action' })[0].text; @{ ok = ($m -match 'fait passer' -and $m -match 'Rien n.a été fermé'); actual = $m } }
T 'Extinction brutale : les dernières mesures sont relues et la piste est dite comme probable' 'mémoire 92 %' { $m = @($s1.log | Where-Object { $_.kind -eq 'coupure' })[0].text; @{ ok = ($m -match 'mémoire 92 %' -and $m -match 'sans doute'); actual = $m } }
$k2 = (Api 'POST' '/api/relief/tick' '{}').json; $s2 = (Api 'GET' '/api/relief' $null).json
T 'Deuxième passage : rien n''est refait deux fois, une seule extinction notée' 'pas de doublon' { $n = @($s2.log | Where-Object { $_.kind -eq 'coupure' }).Count; $a = @($s2.log | Where-Object { $_.kind -eq 'action' }).Count; @{ ok = ($n -eq 1 -and $a -eq 1 -and @($s2.lowered).Count -eq 2); actual = "coupures=$n actions=$a" } }
T 'Liste « fermer tout seul » : un élément de Windows est refusé' '400' { $r = Api 'POST' '/api/relief' @{ action = 'trust'; name = 'explorer' }; @{ ok = ($r.code -eq 400); actual = "HTTP $($r.code)" } }
T 'Liste « fermer tout seul » : ajout puis retrait' '1 puis 0' { $a = (Api 'POST' '/api/relief' @{ action = 'trust'; name = 'Montage' }).json.status; $b = (Api 'POST' '/api/relief' @{ action = 'untrust'; name = 'Montage' }).json.status; @{ ok = (@($a.trusted).Count -eq 1 -and @($b.trusted).Count -eq 0); actual = "$(@($a.trusted).Count) puis $(@($b.trusted).Count)" } }
T 'Remettre comme avant : tout est rendu' 'plus rien de ralenti' { $r = (Api 'POST' '/api/relief' @{ action = 'back' }).json.status; @{ ok = (-not $r.active -and @($r.lowered).Count -eq 0 -and @($r.log | Where-Object { $_.kind -eq 'retour' }).Count -eq 1); actual = "actif=$($r.active)" } }
T 'Éteint : STONY AI ne touche plus à rien' 'aucune action' { [void](Api 'POST' '/api/relief' @{ action = 'off' }); $k = (Api 'POST' '/api/relief/tick' '{}').json; $s = (Api 'GET' '/api/relief' $null).json; [void](Api 'POST' '/api/relief' @{ action = 'on' }); @{ ok = (-not $k.acted -and -not $s.on -and -not $s.active); actual = "acted=$($k.acted)" } }
T 'Arrêt d''urgence : aucune action' 'aucune' { [void](Api 'POST' '/api/panic' @{ on = $true }); $k = (Api 'POST' '/api/relief/tick' '{}').json; [void](Api 'POST' '/api/panic' @{ on = $false }); @{ ok = (-not $k.acted); actual = "acted=$($k.acted)" } }
T 'Programmes à fermer pour libérer de la mémoire : fenêtres seulement, les plus gros d''abord' 'GrosNavigateur' { $b = @((Api 'GET' '/api/relief?apps=1' $null).json.big); @{ ok = ($b[0].name -eq 'GrosNavigateur' -and [int]$b[0].mb -eq 1300 -and 'svchost' -notin @($b.name)); actual = (@($b.name) -join ',') } }
T 'Action réservée au POST' '405' { $r = Api 'GET' '/api/relief/tick' $null; @{ ok = ($r.code -eq 405); actual = "HTTP $($r.code)" } }
T 'Interface : carte Secours et 4 traductions' 'présent' { $n = ([regex]::Matches($ui, [regex]::Escape('"Secours automatique":'))).Count; @{ ok = ($ui.Contains('id="relief-card"') -and $n -ge 4); actual = "traductions=$n" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1260.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
