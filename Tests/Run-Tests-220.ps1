# Tests 2.20 : mémoire des conversations, ne pas déranger, routines, résumé du matin, bilan de STONY AI.
# Hôte isolé sans Ollama (résumé de repli vérifié).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-220.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-220-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
New-Item -ItemType Directory -Path (Join-Path $env:APPDATA 'STONY AI') -Force | Out-Null; if (-not (Test-Path (Join-Path $env:APPDATA 'STONY AI/settings.json'))) { [IO.File]::WriteAllText((Join-Path $env:APPDATA 'STONY AI/settings.json'), '{"ollamaUrl":"http://127.0.0.1:9"}') }   # IA absente simulée, même si Ollama tourne sur ce PC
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

function C($b) { Api 'POST' '/api/conversations' $b }
function Rt($b) { Api 'POST' '/api/routines' $b }
$cid = 'a1b2c3d4e5f60718'
$msgs = @(@{ role = 'user'; content = 'Mon imprimante HP ne veut plus imprimer depuis hier' }, @{ role = 'assistant'; content = 'Le service d''impression était bloqué. Utilisez « Débloquer l''impression » dans Actions. Ensuite relancez le document.' })
T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Conversations : mémoire désactivée par défaut, rien enregistré' 'saved=False' { $l = Api 'GET' '/api/conversations' $null; $s = C @{ action = 'save'; id = $cid; messages = $msgs }; @{ ok = ($l.json.remember -eq $false -and $s.json.saved -eq $false -and -not (Test-Path (Join-Path $tmp "STONY AI\conversations\$cid.json"))); actual = "remember=$($l.json.remember) saved=$($s.json.saved)" } }
T 'Conversations : activée, enregistrée et listée avec son titre' 'titre = première question' { C @{ action = 'remember'; on = $true } | Out-Null; $s = C @{ action = 'save'; id = $cid; messages = $msgs }; $l = Api 'GET' '/api/conversations' $null; $c = @($l.json.items)[0]; @{ ok = ($s.json.saved -and $c.title -like 'Mon imprimante HP*' -and $c.count -eq 2); actual = "titre=$($c.title) messages=$($c.count)" } }
T 'Conversations : recherche dans le contenu, accents ignorés' 'extrait trouvé' { $l = Api 'GET' '/api/conversations?q=debloquer' $null; $c = @($l.json.items)[0]; @{ ok = (@($l.json.items).Count -eq 1 -and $c.snippet -match 'Débloquer'); actual = "resultats=$(@($l.json.items).Count) extrait=$($c.snippet)" } }
T 'Conversations : recherche sans résultat' '0' { $l = Api 'GET' '/api/conversations?q=volcan' $null; @{ ok = (@($l.json.items).Count -eq 0); actual = "resultats=$(@($l.json.items).Count)" } }
T 'Résumé : sans IA, résumé de repli et ajout à la mémoire de connaissance' 'mode=extrait, note conversation' { $s = C @{ action = 'summarize'; id = $cid }; $k = @((Api 'GET' '/api/knowledge' $null).json.items | Where-Object { $_.title -like 'Conversation : Mon imprimante*' }); @{ ok = ($s.json.ok -and $s.json.mode -eq 'extrait' -and $s.json.summary -match 'imprimante' -and $k.Count -eq 1 -and $s.json.remembered); actual = "mode=$($s.json.mode) notes=$($k.Count) resume=$($s.json.summary)" } }
T 'Résumé : pas refait si rien n a changé, pas de doublon de note' 'mode=deja, 1 note' { $s = C @{ action = 'summarize'; id = $cid }; $k = @((Api 'GET' '/api/knowledge' $null).json.items | Where-Object { $_.title -like 'Conversation : *' }); @{ ok = ($s.json.mode -eq 'deja' -and $k.Count -eq 1); actual = "mode=$($s.json.mode) notes=$($k.Count)" } }
T 'Conversations : reprise d une conversation' '2 messages relus' { $g = C @{ action = 'get'; id = $cid }; @{ ok = ($g.json.ok -and @($g.json.conversation.messages).Count -eq 2); actual = "messages=$(@($g.json.conversation.messages).Count)" } }
T 'Conversations : identifiant piégé refusé' '400' { $g = C @{ action = 'get'; id = '..\..\settings' }; @{ ok = ($g.code -eq 400); actual = "code=$($g.code) $($g.json.error)" } }
T 'Conversations : effacement supprime aussi la note' 'fichier et note retirés' { C @{ action = 'delete'; id = $cid } | Out-Null; $k = @((Api 'GET' '/api/knowledge' $null).json.items | Where-Object { $_.title -like 'Conversation : *' }); @{ ok = (-not (Test-Path (Join-Path $tmp "STONY AI\conversations\$cid.json")) -and $k.Count -eq 0); actual = "notes=$($k.Count)" } }
T 'Ne pas déranger : entretien automatique en pause' 'reason=quiet' { Api 'POST' '/api/maintenance' @{ enabled = $true } | Out-Null; $q = Api 'POST' '/api/quiet' @{ minutes = 60 }; $t = Api 'POST' '/api/maintenance/tick' '{}'; $st = Api 'GET' '/api/maintenance' $null; @{ ok = ($q.json.quietUntil -and $t.json.reason -eq 'quiet' -and $st.json.quietUntil); actual = "jusqua=$($q.json.quietUntil) raison=$($t.json.reason)" } }
T 'Ne pas déranger : l entretien manuel reste possible, reprise d un clic' 'force ran, quiet off' { $f = Api 'POST' '/api/maintenance/tick' @{ force = $true }; $q = Api 'POST' '/api/quiet' @{ minutes = 0 }; $st = Api 'GET' '/api/maintenance' $null; @{ ok = ($f.json.ran -eq $true -and $null -eq $q.json.quietUntil -and $null -eq $st.json.quietUntil); actual = "force=$($f.json.ran) apres=$($st.json.quietUntil)" } }
T 'Routines : heure invalide refusée' '400' { $r = Rt @{ action = 'save'; routine = @{ name = 'Test'; trigger = @{ type = 'daily'; time = '25:99' }; actions = @(@{ type = 'health' }) } }; @{ ok = ($r.code -eq 400); actual = $r.json.error } }
T 'Routines : action hors liste refusée' '400' { $r = Rt @{ action = 'save'; routine = @{ name = 'Test'; trigger = @{ type = 'startup' }; actions = @(@{ type = 'run_command'; text = 'format c:' }) } }; @{ ok = ($r.code -eq 400 -and $r.json.error -match 'inconnue'); actual = $r.json.error } }
T 'Routines : adresse de site invalide refusée' '400' { $r = Rt @{ action = 'save'; routine = @{ name = 'Test'; trigger = @{ type = 'startup' }; actions = @(@{ type = 'open_site'; url = 'javascript:alert(1)' }) } }; @{ ok = ($r.code -eq 400); actual = $r.json.error } }
T 'Routines : intervalle trop court refusé' '400' { $r = Rt @{ action = 'save'; routine = @{ name = 'Test'; trigger = @{ type = 'interval'; everyMin = 5 }; actions = @(@{ type = 'health' }) } }; @{ ok = ($r.code -eq 400); actual = $r.json.error } }
T 'Routines : lancement à la main, toutes les actions exécutées' 'rappel + santé + appli simulée' { $s = Rt @{ action = 'save'; routine = @{ name = 'Matin'; trigger = @{ type = 'weekly'; time = '08:30'; days = @(1, 2, 3, 4, 5) }; actions = @(@{ type = 'notify'; text = 'Bonjour' }, @{ type = 'health' }, @{ type = 'open_app'; name = 'Bloc-notes' }) } }; $script:rid = $s.json.routine.id; $r = Rt @{ action = 'run'; id = $script:rid }; @{ ok = ($s.json.ok -and $r.json.ok -and $r.json.result -match 'Rappel affiché' -and $r.json.result -match 'Santé du PC' -and $r.json.result -match 'TEST MODE'); actual = $r.json.result } }
T 'Routines : déclenchement automatique à l heure, une seule fois' 'exécutée puis pas répétée' { $hm = (Get-Date).ToString('HH:mm'); $s = Rt @{ action = 'save'; routine = @{ name = 'Auto test'; trigger = @{ type = 'daily'; time = $hm }; actions = @(@{ type = 'notify'; text = 'Coucou' }) } }; $t1 = Api 'POST' '/api/maintenance/tick' '{}'; $t2 = Api 'POST' '/api/maintenance/tick' '{}'; $it = @((Api 'GET' '/api/routines' $null).json.items | Where-Object name -eq 'Auto test')[0]; @{ ok = (@($t1.json.routines) -contains 'Auto test' -and @($t2.json.routines) -notcontains 'Auto test' -and $it.lastRun); actual = "1er=$(@($t1.json.routines) -join ',') 2e=$(@($t2.json.routines) -join ',')" } }
T 'Routines : désactivée = plus déclenchée' 'pas exécutée' { $it = @((Api 'GET' '/api/routines' $null).json.items | Where-Object name -eq 'Auto test')[0]; Rt @{ action = 'toggle'; id = $it.id; enabled = $false } | Out-Null; $p = Join-Path $tmp 'STONY AI\routines.json'; $j = Get-Content $p -Raw | ConvertFrom-Json; foreach ($x in $j) { if ($x.id -eq $it.id) { $x.lastRun = $null } }; ConvertTo-Json -InputObject @($j) -Depth 6 | Set-Content $p -Encoding UTF8; $t = Api 'POST' '/api/maintenance/tick' '{}'; @{ ok = (@($t.json.routines) -notcontains 'Auto test'); actual = "executees=$(@($t.json.routines) -join ',')" } }
T 'Routines : modèles proposés et suppression' '4 modèles (dont Contrôle du lundi, 1.19.0), suppression ok' { $g = Api 'GET' '/api/routines' $null; $d = Rt @{ action = 'delete'; id = $script:rid }; $g2 = Api 'GET' '/api/routines' $null; @{ ok = (@($g.json.templates).Count -eq 4 -and $d.json.ok -and -not @($g2.json.items | Where-Object id -eq $script:rid).Count -and @($g.json.history).Count -ge 2); actual = "modeles=$(@($g.json.templates).Count) historique=$(@($g.json.history).Count)" } }
T 'Résumé du matin : salutation et points concrets' 'greeting + entretien + sauvegarde' { $m = Api 'GET' '/api/morning' $null; $t = (@($m.json.items) | ForEach-Object text) -join ' | '; @{ ok = ($m.json.greeting -in 'Bonjour', 'Bon après-midi', 'Bonsoir' -and $t -match 'Entretien' -and $t -match 'auvegarde'); actual = "$($m.json.greeting) : $t" } }
T 'Bilan de STONY AI : 8 compteurs tirés du journal' '8 tuiles + note' { $i = Api 'GET' '/api/impact' $null; $rt = @($i.json.tiles | Where-Object label -eq 'Routines exécutées')[0]; @{ ok = (@($i.json.tiles).Count -eq 8 -and [int]$rt.value -ge 2 -and [bool]$i.json.note); actual = (($i.json.tiles | ForEach-Object { "$($_.label)=$($_.value)" }) -join ', ') } }
T 'Confidentialité : conversations purgées' 'dossier supprimé' { C @{ action = 'save'; id = 'ffffeeee'; messages = $msgs } | Out-Null; $r = Api 'POST' '/api/privacy/purge' '{}'; @{ ok = (@($r.json.removed) -contains 'conversations' -and -not (Test-Path (Join-Path $tmp 'STONY AI\conversations'))); actual = "supprimes=$(@($r.json.removed) -join ',')" } }
T 'Interface : conversations, matin, routines, bilan' 'marqueurs présents' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ok = $h.Contains('id="conv-card"') -and $h.Contains('id="conv-rem"') -and $h.Contains('id="morning-card"') -and $h.Contains('id="routine-card"') -and $h.Contains('id="impact-card"') -and $h.Contains('CARTE SYSTÈME'); @{ ok = $ok; actual = "ok=$ok" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-220.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
