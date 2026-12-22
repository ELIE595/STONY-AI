# Tests de confidentialite (section 10 de l'audit). Lance un hote isole.
param([int]$Port = 47800)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-priv-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$srv = Start-Process -FilePath $exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode') -PassThru
$U = $null; $script:T = $null; $activeFile = Join-Path $tmp 'STONY AI\active.port'
for ($i = 0; $i -lt 40 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $U = "http://127.0.0.1:$activePort"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 3).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { $script:T = $Matches[1] } } } } catch {} }
if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; try { $srv.Kill() } catch {}; exit 2 }
function Api($m, $p, $b) {
    try { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U$p" -Method $m -Headers @{ 'X-Stony-Token' = $script:T } -ContentType 'application/json; charset=utf-8' -Body $(if ($b) { $b } else { $null }) -TimeoutSec 30; $code = [int]$r.StatusCode; $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content } }
    catch {
        $code = [int]$_.Exception.Response.StatusCode
        $txt = if ($_.ErrorDetails.Message) { $_.ErrorDetails.Message } else { '' }
        if (-not $txt -and $_.Exception.Response) {
            $stream = $_.Exception.Response.GetResponseStream()
            if ($stream) {
                $reader = New-Object System.IO.StreamReader($stream)
                $txt = $reader.ReadToEnd()
                $reader.Dispose()
            }
        }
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
$baseSet = @{ ollamaUrl = 'http://127.0.0.1:11434'; model = 'llama3.2:1b'; numCtx = 1536; numPredict = 220; temperature = 0.2; useContext = $true; autonomy = 'approved'; autopilot = $false; modelAdvanced = '' }

T 'Confidentialite : statut sans erreur, Ollama detecte local' 'localOnly=true' {
    $r = Api 'GET' '/api/privacy' $null
    $w = @($r.json.internetUsage | Where-Object { $_.feature -eq 'Modele IA (Ollama)' })[0]
    @{ ok = ($r.code -eq 200 -and $w.usesInternet -eq $false); actual = "usesInternet=$($w.usesInternet)" }
}
T 'Confidentialite : parametres sans retentionDays toujours acceptes (regression)' 'ok=true' {
    $s = $baseSet.Clone(); $r = Api 'POST' '/api/settings' ($s | ConvertTo-Json -Compress)
    @{ ok = ($r.json.ok -eq $true -and $r.json.settings.retentionDays -gt 0); actual = "ok=$($r.json.ok) retentionDays=$($r.json.settings.retentionDays)" }
}
T 'Confidentialite : retentionDays hors bornes refuse' '400' {
    $s = $baseSet.Clone(); $s.retentionDays = 5000; $r = Api 'POST' '/api/settings' ($s | ConvertTo-Json -Compress)
    @{ ok = ($r.code -eq 400); actual = "code=$($r.code)" }
}
T 'Confidentialite : mode lecture seule reellement actif apres enregistrement' 'blocage reel' {
    $s = $baseSet.Clone(); $s.autonomy = 'readonly'; Api 'POST' '/api/settings' ($s | ConvertTo-Json -Compress) | Out-Null
    $p = Api 'POST' '/api/mission/plan' (@{ task = 'vide le cache dns' } | ConvertTo-Json -Compress)
    $r = Api 'POST' '/api/mission/run' (@{ nonce = $p.json.nonce } | ConvertTo-Json -Compress)
    $s.autonomy = 'approved'; Api 'POST' '/api/settings' ($s | ConvertTo-Json -Compress) | Out-Null
    @{ ok = ($r.text -match 'lecture seule'); actual = ($r.text -replace '\s+', ' ') }
}
T 'Confidentialite : nettoyage par anciennete supprime seulement le vieux' '1 supprime' {
    $old = (Get-Date).AddDays(-60).ToString('o'); $recent = (Get-Date).ToString('o')
    $f = Join-Path $tmp 'STONY AI\audit.jsonl'
    Add-Content $f (@{ at = $old; action = 'Vieux'; status = 'Terminee'; detail = '' } | ConvertTo-Json -Compress)
    Add-Content $f (@{ at = $recent; action = 'Recent'; status = 'Terminee'; detail = '' } | ConvertTo-Json -Compress)
    $s = $baseSet.Clone(); $s.retentionDays = 30; Api 'POST' '/api/settings' ($s | ConvertTo-Json -Compress) | Out-Null
    $r = Api 'POST' '/api/privacy/clean' '{}'
    $items = (Api 'GET' '/api/audit' $null).json.items
    $hasOld = @($items | Where-Object { $_.action -eq 'Vieux' }).Count -gt 0
    $hasRecent = @($items | Where-Object { $_.action -eq 'Recent' }).Count -gt 0
    @{ ok = ((-not $hasOld) -and $hasRecent); actual = "vieux present=$hasOld recent present=$hasRecent supprime=$($r.json.auditSupprime)" }
}
T 'Confidentialite : purge complete efface memoire et competences' '0 item' {
    Api 'POST' '/api/memory' (@{ text = 'donnee de test a purger' } | ConvertTo-Json -Compress) | Out-Null
    $addSkill = Api 'POST' '/api/skills' (@{ title = 'Compétence test'; instruction = 'Préparer un résultat puis le vérifier.' } | ConvertTo-Json -Compress)
    $before = @((Api 'GET' '/api/memory' $null).json.items).Count
    $skillsBefore = @((Api 'GET' '/api/skills' $null).json.items).Count
    Api 'POST' '/api/privacy/purge' '{}' | Out-Null
    $after = @((Api 'GET' '/api/memory' $null).json.items).Count
    $skillsAfter = @((Api 'GET' '/api/skills' $null).json.items).Count
    @{ ok = ($before -ge 1 -and $after -eq 0 -and $skillsBefore -ge 1 -and $skillsAfter -eq 0); actual = "memoire=$before->$after competences=$skillsBefore->$skillsAfter ajout=$($addSkill.code) $($addSkill.text)" }
}

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-confidentialite.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
