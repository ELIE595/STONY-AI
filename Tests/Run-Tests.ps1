# Tests STONY AI : lance un hote isole (donnees dans un dossier temporaire) et verifie l'API.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
Add-Type -AssemblyName System.Security -ErrorAction Stop
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-test-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }
$activeFile = Join-Path $tmp 'STONY AI\active.port'
function StartTestHost {
    $script:srv = Start-Process @script:sp; $script:U = $null; $script:T = $null
    for ($i = 0; $i -lt 60 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $script:activeFile) { $activePort = [int](Get-Content -LiteralPath $script:activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $script:U = "http://127.0.0.1:$activePort"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$script:U/" -TimeoutSec 5).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { $script:T = $Matches[1] } } } } catch {} }
    [bool]$script:T
}
if (-not (StartTestHost)) { Write-Host 'ECHEC : hote injoignable.'; try { $script:srv.Kill() } catch {}; exit 2 }
function Api($m, $p, $b) {
    $body = if ($null -ne $b) { $b | ConvertTo-Json -Depth 6 -Compress } else { $null }
    try { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U$p" -Method $m -Headers @{ 'X-Stony-Token' = $script:T } -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 90; $code = [int]$r.StatusCode; $txt = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { [string]$r.Content } }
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
$set = @{ ollamaUrl = 'http://127.0.0.1:11434'; model = 'llama3.2:1b'; numCtx = 1536; numPredict = 220; temperature = 0.2; useContext = $true; autonomy = 'approved' }
$ws = Join-Path $tmp 'espace'; New-Item -ItemType Directory -Path $ws | Out-Null

T 'Securite : appel sans jeton' '403' { try { Invoke-WebRequest -UseBasicParsing -Uri "$U/api/settings" -TimeoutSec 10 | Out-Null; @{ ok = $false; actual = '200' } } catch { $c = [int]$_.Exception.Response.StatusCode; @{ ok = ($c -eq 403); actual = "$c" } } }
T 'Parametres : valeurs invalides refusees' '400' { $b = $set.Clone(); $b.ollamaUrl = 'http://evil.com:1'; $b.numCtx = 99999; $r = Api 'POST' '/api/settings' $b; @{ ok = ($r.code -eq 400); actual = "$($r.code)" } }
T 'Parametres : enregistrement valide' 'ok=true' { $r = Api 'POST' '/api/settings' $set; @{ ok = ($r.json.ok -eq $true); actual = "ok=$($r.json.ok)" } }
T 'Parametres : frequence analyse reglable' 'sampleSeconds=15' { $b = $set.Clone(); $b.sampleSeconds = 15; $r = Api 'POST' '/api/settings' $b; @{ ok = ($r.json.ok -eq $true -and $r.json.settings.sampleSeconds -eq 15); actual = "code=$($r.code) fréquence=$($r.json.settings.sampleSeconds)" } }
T 'Parametres : fréquence trop courte refusée' '400' { $b = $set.Clone(); $b.sampleSeconds = 4; $r = Api 'POST' '/api/settings' $b; @{ ok = ($r.code -eq 400); actual = "code=$($r.code)" } }
T 'Fournisseur xAI : consentement obligatoire' '400 sans accord explicite' { $b = $set.Clone(); $b.provider = 'xai'; $b.cloudModel = 'grok-4.7'; $b.cloudConsent = $false; $r = Api 'POST' '/api/settings' $b; @{ ok = ($r.code -eq 400 -and $r.json.errors -match 'Confirmez le partage'); actual = "code=$($r.code) erreur=$(@($r.json.errors)[0])" } }
T 'Fournisseur xAI : clé chiffrée, masquée et effaçable' 'aucune clé en clair dans les fichiers ou réponses' {
    $key = 'xai-test-key-never-store-in-plain-text-42'
    $b = $set.Clone(); $b.provider = 'xai'; $b.cloudModel = 'grok-4.7'; $b.cloudConsent = $true; $b.providerApiKey = $key
    $saved = Api 'POST' '/api/settings' $b; $path = Join-Path $tmp 'STONY AI\xai-provider-key.bin'; $settingsPath = Join-Path $tmp 'STONY AI\settings.json'; $auditPath = Join-Path $tmp 'STONY AI\audit.jsonl'
    $cipher = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($path)); $stored = Get-Content -LiteralPath $settingsPath -Raw; $audit = Get-Content -LiteralPath $auditPath -Raw
    $got = Api 'GET' '/api/settings' $null; $hidden = ($saved.text -notmatch [regex]::Escape($key) -and $got.text -notmatch [regex]::Escape($key) -and $stored -notmatch [regex]::Escape($key) -and $audit -notmatch [regex]::Escape($key) -and $cipher -notmatch [regex]::Escape($key) -and $got.json.settings.PSObject.Properties.Name -notcontains 'providerApiKey')
    $clear = $set.Clone(); $clear.provider = 'ollama'; $clear.clearProviderKey = $true; $removed = Api 'POST' '/api/settings' $clear; $exists = Test-Path -LiteralPath $path
    $restored = Api 'POST' '/api/settings' $set
    @{ ok = ($saved.json.ok -and $got.json.providerKeyConfigured -and $hidden -and $removed.json.ok -and -not $exists -and $restored.json.ok); actual = "clé_chiffrée=$([bool]$got.json.providerKeyConfigured) fuite=$(-not $hidden) supprimée=$(-not $exists)" }
}
T 'Acces : racine de disque refusee' '400' { $r = Api 'POST' '/api/access' @{ path = [IO.Path]::GetPathRoot($tmp); write = $true }; @{ ok = ($r.code -eq 400); actual = "$($r.code)" } }
T 'Acces : dossier de test accorde' 'ok=true' { $r = Api 'POST' '/api/access' @{ path = $ws; write = $true }; @{ ok = ($r.json.ok -eq $true); actual = "ok=$($r.json.ok)" } }
T 'Inventaire : détection du matériel' 'type et modèle transmis' { $r = Api 'GET' '/api/device' $null; @{ ok = ($r.code -eq 200 -and $r.json.ok -eq $true -and [bool]$r.json.device.type -and $r.json.device.PSObject.Properties.Name -notcontains 'serialNumber'); actual = "code=$($r.code) type=$($r.json.device.type) modèle=$($r.json.device.model)" } }
T 'Applications : tailles connues et limites visibles' 'inventaire borné, source indiquée' { $r = Api 'GET' '/api/installed-apps' $null; @{ ok = ($r.code -eq 200 -and @($r.json.apps).Count -le 50 -and $r.json.note -match '3 000 entrées au total et 500 par application' -and $r.json.programCount -ge 0 -and $r.json.folderEntriesScanned -le 3000 -and $r.json.PSObject.Properties.Name -contains 'folderScanTruncated'); actual = "code=$($r.code) applications=$(@($r.json.apps).Count) estimées=$($r.json.appCountWithEstimate) analysées=$($r.json.folderEntriesScanned)" } }
$videoFixture = Join-Path $ws 'video-test.mp4'; Set-Content -LiteralPath $videoFixture -Value 'métadonnée de test'
T 'Fichiers : scan dans le dossier accordé' 'vidéo de test détectée' { $r = Api 'GET' '/api/large-files' $null; $video = @($r.json.videos | Where-Object { $_.name -eq 'video-test.mp4' }); @{ ok = ($r.code -eq 200 -and $r.json.rootsScanned -eq 1 -and $video.Count -eq 1); actual = "code=$($r.code) racines=$($r.json.rootsScanned) vidéos=$(@($r.json.videos).Count)" } }
T 'Alertes : seuils configurés et relâchement' '90% et hystérésis documentées' { $r = Api 'GET' '/api/alerts' $null; @{ ok = ($r.code -eq 200 -and $r.json.thresholds.ram -eq 90 -and $r.json.thresholds.disk -eq 90 -and $r.json.clearBelow.disk -eq 88); actual = "code=$($r.code) RAM=$($r.json.thresholds.ram) disque=$($r.json.thresholds.disk)" } }
T 'Comprehension : phrase avec fautes (fond d ecran)' 'wallpaper_random' { $r = Api 'POST' '/api/mission/plan' @{ task = 'chnage mon fon decran stp' }; $t = @($r.json.steps)[0].tool; @{ ok = ($t -eq 'wallpaper_random'); actual = "$t" } }
T 'Comprehension : phrase composée découpée en étapes' 'mode sombre puis page officielle Visual Studio' { $r = Api 'POST' '/api/mission/plan' @{ task = 'mets le mode sombre puis installe-moi Visual Studio' }; $s = @($r.json.steps); @{ ok = ($s.Count -eq 2 -and $s[0].tool -eq 'dark_mode' -and $s[1].tool -eq 'open_url' -and $s[1].target -eq 'https://visualstudio.microsoft.com/downloads/'); actual = (($s | ForEach-Object { $_.tool + ':' + $_.target }) -join ' -> ') } }
T 'Comprehension : Google Meet reconnu comme site' 'open_url vers meet.google.com' { $r = Api 'POST' '/api/mission/plan' @{ task = 'va sur Google Meet' }; $s = @($r.json.steps)[0]; @{ ok = ($s.tool -eq 'open_url' -and $s.target -eq 'https://meet.google.com'); actual = "$($s.tool) : $($s.target)" } }
T 'Comprehension : application puis navigation Google Meet' 'deux étapes dans le bon ordre' { $r = Api 'POST' '/api/mission/plan' @{ task = 'ouvre calculatrice et vas sur Google Meet' }; $s = @($r.json.steps); @{ ok = ($s.Count -eq 2 -and $s[0].tool -in @('open_app','open_startapp') -and $s[1].tool -eq 'open_url' -and $s[1].target -eq 'https://meet.google.com'); actual = (($s | ForEach-Object { $_.tool + ':' + $_.target }) -join ' -> ') } }
T 'Web : requête affichée dans le plan' 'web_search avec le texte demandé' { $r = Api 'POST' '/api/mission/plan' @{ task = 'cherche sur le web configuration requise de Visual Studio' }; $s = @($r.json.steps)[0]; @{ ok = ($s.tool -eq 'web_search' -and $s.target -eq 'configuration requise de visual studio'); actual = "$($s.tool) : $($s.target)" } }
T 'Projet : demande complète analysée en un plan' '1 instruction, 2 étapes ordonnées' { $r = Api 'POST' '/api/project/plan' @{ title = 'test'; instructions = 'mets le mode sombre et ouvre google' }; $lines = @($r.json.lines); $steps = @($lines[0].steps); @{ ok = ($r.code -eq 200 -and $lines.Count -eq 1 -and $lines[0].line -eq 'mets le mode sombre et ouvre google' -and $steps.Count -eq 2 -and $steps[0].tool -eq 'dark_mode' -and $steps[1].tool -eq 'open_url'); actual = "code=$($r.code) instructions=$($lines.Count) étapes=$($steps.tool -join ' -> ')" } }
T 'Comprehension : cible inconnue sans action devinée' 'aucune étape ni nonce exécutable' { $r = Api 'POST' '/api/mission/plan' @{ task = 'ouvre zzqsite' }; @{ ok = ($r.code -eq 200 -and @($r.json.steps).Count -eq 0 -and -not $r.json.nonce); actual = "code=$($r.code) steps=$(@($r.json.steps).Count) nonce=$([bool]$r.json.nonce) questions=$(@($r.json.questions).Count)" } }
T 'Securite : fermeture de msedge refusee' 'rejete' { $r = Api 'POST' '/api/mission/plan' @{ task = 'ferme msedge' }; @{ ok = (@($r.json.steps).Count -eq 0 -and @($r.json.rejected).Count -ge 1); actual = "steps=$(@($r.json.steps).Count) refuse=$(@($r.json.rejected).Count)" } }
T 'Memoire : ajout puis effacement' 'ok' { $a = Api 'POST' '/api/memory' @{ text = 'test de memoire' }; $l = Api 'GET' '/api/memory'; $id = @($l.json.items)[0].id; Api 'POST' '/api/memory' @{ action = 'delete'; id = $id } | Out-Null; $l2 = Api 'GET' '/api/memory'; @{ ok = ($a.json.ok -and @($l.json.items).Count -eq 1 -and @($l2.json.items).Count -eq 0); actual = "avant=$(@($l.json.items).Count) apres=$(@($l2.json.items).Count)" } }
T 'Evolution : procedure approuvee reutilisable puis effacee' 'ok' { $a = Api 'POST' '/api/skills' @{ title = 'Rapport de test'; instruction = 'Lire les notes fournies et produire un résumé vérifié.' }; $l = Api 'GET' '/api/skills'; $s = @($l.json.items | Where-Object { $_.title -eq 'Rapport de test' })[0]; $d = Api 'POST' '/api/skills' @{ action = 'delete'; id = $s.id }; $l2 = Api 'GET' '/api/skills'; @{ ok = ($a.json.ok -and $s.instruction -eq 'Lire les notes fournies et produire un résumé vérifié.' -and $d.json.ok -and @($l2.json.items | Where-Object { $_.title -eq 'Rapport de test' }).Count -eq 0); actual = "cree=$($a.json.ok) efface=$($d.json.ok)" } }
T 'Laboratoire : proposer, approuver, retirer' 'actif puis retire' { Api 'POST' '/api/lab/propose' @{ kind = 'site'; name = 'testsite'; target = 'example.com' } | Out-Null; $id = @((Api 'GET' '/api/lab').json.items)[0].id; Api 'POST' '/api/lab/decide' @{ id = $id; action = 'approve' } | Out-Null; $s1 = @((Api 'GET' '/api/lab').json.items)[0].status; Api 'POST' '/api/lab/decide' @{ id = $id; action = 'remove' } | Out-Null; $s2 = @((Api 'GET' '/api/lab').json.items)[0].status; @{ ok = ($s1 -eq 'active' -and $s2 -eq 'removed'); actual = "$s1 puis $s2" } }
T 'Projet : execution autonome en arriere-plan' 'status=done' { $p = Api 'POST' '/api/project/plan' @{ title = 'Test'; instructions = "rappelle moi dans 1 minute de tester`nrappelle moi dans 2 minutes de verifier" }; $n = $p.json.nonce; Api 'POST' '/api/project/run' @{ nonce = $n; delay = 0 } | Out-Null; $st = ''; for ($i = 0; $i -lt 20 -and $st -ne 'done'; $i++) { Start-Sleep -Seconds 1; $st = @((Api 'GET' '/api/projects').json.items)[0].status }; @{ ok = ($st -eq 'done'); actual = "status=$st" } }
T 'Projet : stockage chiffré et reprise après redémarrage' 'projet planifié conservé et texte chiffré' {
    $title = 'RECOVERY_SENTINEL_42'; $p = Api 'POST' '/api/project/plan' @{ title = $title; instructions = 'rappelle moi dans 1 minute de tester' }; $n = $p.json.nonce
    if (-not $n) { return @{ ok = $false; actual = 'pas de nonce de plan' } }
    $started = Api 'POST' '/api/project/run' @{ nonce = $n; delay = 60 }; $state = Join-Path $tmp 'STONY AI\projects\state.bin'
    if (-not $started.json.ok -or -not (Test-Path -LiteralPath $state)) { return @{ ok = $false; actual = "lancement=$($started.json.ok) stockage=$([bool](Test-Path $state))" } }
    $cipherText = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($state)); $encrypted = $cipherText -notmatch [regex]::Escape($title)
    Api 'POST' '/api/quit' @{} | Out-Null; try { [void]$script:srv.WaitForExit(5000); if (-not $script:srv.HasExited) { $script:srv.Kill(); [void]$script:srv.WaitForExit(3000) } } catch {}
    if (-not (StartTestHost)) { return @{ ok = $false; actual = 'service non redémarré' } }
    $items = @((Api 'GET' '/api/projects' $null).json.items); $restored = @($items | Where-Object { $_.title -eq $title -and $_.status -eq 'scheduled' })[0]
    if ($restored) { Api 'POST' '/api/project/stop' @{ id = $restored.id } | Out-Null }
    @{ ok = ($encrypted -and [bool]$restored); actual = "chiffré=$encrypted projet_restauré=$([bool]$restored)" }
}
T 'Mission : résultat chiffré et conservé après redémarrage' 'mission terminée et résultat restauré' {
    $task = 'vide le cache DNS'
    $p = Api 'POST' '/api/mission/plan' @{ task = $task }
    if (-not $p.json.nonce) { return @{ ok = $false; actual = 'pas de nonce de mission' } }
    $run = Api 'POST' '/api/mission/run' @{ nonce = $p.json.nonce }
    $state = Join-Path $tmp 'STONY AI\projects\state.bin'
    $items = @((Api 'GET' '/api/projects' $null).json.items)
    $mission = @($items | Where-Object { $_.kind -eq 'mission' -and $_.title -eq "Mission : $task" })[0]
    $result = @($mission.results)[0]
    $cipherText = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($state))
    $encrypted = $cipherText -notmatch [regex]::Escape($task) -and $cipherText -notmatch 'TEST MODE'
    if ($run.code -ne 200 -or -not $mission -or $mission.status -ne 'done' -or $result.result -notmatch 'TEST MODE' -or -not $encrypted) { return @{ ok = $false; actual = "code=$($run.code) status=$($mission.status) résultat=$($result.result) chiffré=$encrypted" } }
    Api 'POST' '/api/quit' @{} | Out-Null; try { [void]$script:srv.WaitForExit(5000); if (-not $script:srv.HasExited) { $script:srv.Kill(); [void]$script:srv.WaitForExit(3000) } } catch {}
    if (-not (StartTestHost)) { return @{ ok = $false; actual = 'service non redémarré' } }
    $restored = @((Api 'GET' '/api/projects' $null).json.items | Where-Object { $_.kind -eq 'mission' -and $_.title -eq "Mission : $task" })[0]
    $savedResult = @($restored.results)[0]
    @{ ok = ($restored.status -eq 'done' -and $savedResult.result -match 'TEST MODE'); actual = "status=$($restored.status) résultat conservé=$($savedResult.result -match 'TEST MODE')" }
}
T 'Mission : reprise au dernier checkpoint confirmé' 'reprend la seconde étape sans rejouer la première' {
    $state = Join-Path $tmp 'STONY AI\projects\state.bin'
    $cipher = [IO.File]::ReadAllBytes($state)
    $plain = [Security.Cryptography.ProtectedData]::Unprotect($cipher, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
    $data = [Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json
    $fixture = [pscustomobject]@{
        id = 'c0ffee42'; kind = 'mission'; title = 'Mission checkpoint fixture'; summary = 'Test de reprise après arrêt propre.'
        status = 'running'; start = (Get-Date).AddHours(-8).ToString('o')
        steps = @(
            @{ tool = 'reminder'; args = @{ minutes = 1; text = 'première étape déjà faite' }; target = 'checkpoint' },
            @{ tool = 'reminder'; args = @{ minutes = 1; text = 'seconde étape reprise' }; target = 'reprise' }
        )
        idx = 1; log = @('Étape 1 confirmée avant le redémarrage.')
        results = @(@{ idx = 0; tool = 'reminder'; status = 'done'; result = 'checkpoint-sentinel'; verification = 'result_recorded'; artifacts = @() })
        created = (Get-Date).AddHours(-8).ToString('o'); inFlight = $null; stopRequested = $false
    }
    $data.items = @($data.items) + @($fixture)
    $seed = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $data -Depth 24 -Compress))
    $protected = [Security.Cryptography.ProtectedData]::Protect($seed, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
    [IO.File]::WriteAllBytes($state, $protected)
    Api 'POST' '/api/quit' @{} | Out-Null; try { [void]$script:srv.WaitForExit(5000); if (-not $script:srv.HasExited) { $script:srv.Kill(); [void]$script:srv.WaitForExit(3000) } } catch {}
    if (-not (StartTestHost)) { return @{ ok = $false; actual = 'service non redémarré' } }
    $restored = $null
    for ($i = 0; $i -lt 30 -and (-not $restored -or $restored.status -ne 'done'); $i++) {
        Start-Sleep -Milliseconds 500
        $restored = @((Api 'GET' '/api/projects' $null).json.items | Where-Object { $_.id -eq 'c0ffee42' })[0]
    }
    $results = @($restored.results)
    $firstCount = @($results | Where-Object { $_.idx -eq 0 }).Count
    $second = @($results | Where-Object { $_.idx -eq 1 })[0]
    @{ ok = ($restored.status -eq 'done' -and $firstCount -eq 1 -and $second.result -match 'TEST MODE'); actual = "status=$($restored.status) checkpoint_initial=$firstCount seconde_étape_exécutée=$($second.result -match 'TEST MODE')" }
}
T 'Agent PC : tâche chiffrée et reprise manuelle après redémarrage' 'restaure la tâche en pause sans exécuter d''action' {
    $task = 'PC_RECOVERY_SENTINEL_73'; $state = Join-Path $tmp 'STONY AI\projects\state.bin'
    $started = Api 'POST' '/api/computer/start' @{ task = $task; windowTitle = 'Fenêtre de test' }
    if (-not $started.json.ok -or -not (Test-Path -LiteralPath $state)) { return @{ ok = $false; actual = "démarrée=$($started.json.ok) fichier=$([bool](Test-Path $state))" } }
    $id = [string]$started.json.id; $dup = Api 'POST' '/api/computer/start' @{ task = 'tâche parallèle de test'; windowTitle = '' }
    $cipherText = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($state)); $encrypted = $cipherText -notmatch [regex]::Escape($task)
    Api 'POST' '/api/quit' @{} | Out-Null; try { [void]$script:srv.WaitForExit(5000); if (-not $script:srv.HasExited) { $script:srv.Kill(); [void]$script:srv.WaitForExit(3000) } } catch {}
    if (-not (StartTestHost)) { return @{ ok = $false; actual = 'service non redémarré' } }
    $job = @((Api 'GET' '/api/computer/jobs' $null).json.items | Where-Object { $_.id -eq $id })[0]
    $resume = Api 'POST' '/api/computer/resume' @{ id = $id }
    $stop = Api 'POST' '/api/computer/stop' @{ id = $id }
    $delete = Api 'POST' '/api/computer/delete' @{ id = $id }
    @{ ok = ($encrypted -and $dup.code -eq 409 -and $job.status -eq 'paused' -and $resume.json.ok -and $resume.json.task -eq $task -and $stop.json.status -eq 'stopped' -and $delete.json.ok); actual = "chiffré=$encrypted doublon_refusé=$($dup.code -eq 409) reprise_pause=$($job.status) réouverture=$($resume.json.ok) arrêt=$($stop.json.status) suppression=$($delete.json.ok)" }
}
T 'Agent PC : étape incertaine exige vérification humaine sans répétition' 'récupération non automatique; le plan expiré est recalculable' {
    $state = Join-Path $tmp 'STONY AI\projects\state.bin'; $cipher = [IO.File]::ReadAllBytes($state)
    $plain = [Security.Cryptography.ProtectedData]::Unprotect($cipher, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
    $data = [Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json
    $step = @{ tool = 'ui_click'; args = @{ windowTitle = 'Test'; selector = 'Enregistrer'; automationId = ''; controlType = 'Button' }; target = 'Test — Enregistrer'; why = 'Fixture de reprise'; level = 0; risk = 'low'; reversible = 'inconnu' }
    $running = [pscustomobject]@{ id = 'c0ffee43'; kind = 'computer'; title = 'Agent PC : état incertain'; summary = ''; status = 'running'; start = (Get-Date).ToString('o'); steps = @(); idx = 0; log = @(); results = @(); created = (Get-Date).ToString('o'); inFlight = @{ idx = 0; tool = 'ui_click'; startedAt = (Get-Date).ToString('o'); phase = 'executing'; step = $step }; stopRequested = $false; pcTask = 'Vérifie une action incertaine'; pcWindow = 'Test'; pcHistory = @(); pcTurns = 1 }
    $planned = [pscustomobject]@{ id = 'c0ffee44'; kind = 'computer'; title = 'Agent PC : plan expiré'; summary = ''; status = 'running'; start = (Get-Date).ToString('o'); steps = @(); idx = 0; log = @(); results = @(); created = (Get-Date).ToString('o'); inFlight = @{ idx = 0; tool = 'ui_click'; startedAt = (Get-Date).ToString('o'); phase = 'planned'; step = $step }; stopRequested = $false; pcTask = 'Recalcule une étape planifiée'; pcWindow = 'Test'; pcHistory = @(); pcTurns = 1 }
    $data.items = @($data.items) + @($running,$planned)
    $seed = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $data -Depth 24 -Compress))
    [IO.File]::WriteAllBytes($state, [Security.Cryptography.ProtectedData]::Protect($seed, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser))
    Api 'POST' '/api/quit' @{} | Out-Null; try { [void]$script:srv.WaitForExit(5000); if (-not $script:srv.HasExited) { $script:srv.Kill(); [void]$script:srv.WaitForExit(3000) } } catch {}
    if (-not (StartTestHost)) { return @{ ok = $false; actual = 'service non redémarré' } }
    $jobs = @((Api 'GET' '/api/computer/jobs' $null).json.items)
    $uncertain = @($jobs | Where-Object { $_.id -eq 'c0ffee43' })[0]; $safePlanned = @($jobs | Where-Object { $_.id -eq 'c0ffee44' })[0]
    $retryWithoutAck = Api 'POST' '/api/computer/recover' @{ id = 'c0ffee43'; action = 'retry'; acknowledgeDuplicate = $false }
    $confirmed = Api 'POST' '/api/computer/recover' @{ id = 'c0ffee43'; action = 'done' }
    $plannedResume = Api 'POST' '/api/computer/resume' @{ id = 'c0ffee44' }
    if ($plannedResume.json.ok) { Api 'POST' '/api/computer/stop' @{ id = 'c0ffee44' } | Out-Null }
    Api 'POST' '/api/computer/delete' @{ id = 'c0ffee43' } | Out-Null; Api 'POST' '/api/computer/delete' @{ id = 'c0ffee44' } | Out-Null
    @{ ok = ($uncertain.status -eq 'needs_review' -and $safePlanned.status -eq 'paused' -and $retryWithoutAck.code -eq 400 -and $confirmed.json.status -eq 'paused' -and $plannedResume.json.ok); actual = "incertain=$($uncertain.status) plan_non_lancé=$($safePlanned.status) répétition_sans_accord=$($retryWithoutAck.code) confirmation=$($confirmed.json.status) reprise_planifiée=$($plannedResume.json.ok)" }
}
T 'Autonomie : mode lecture seule bloque une modification' 'echec "lecture seule"' { $b = $set.Clone(); $b.autonomy = 'readonly'; Api 'POST' '/api/settings' $b | Out-Null; $p = Api 'POST' '/api/mission/plan' @{ task = 'vide le cache dns' }; $r = Api 'POST' '/api/mission/run' @{ nonce = $p.json.nonce }; Api 'POST' '/api/settings' $set | Out-Null; @{ ok = ($r.text -match 'lecture seule'); actual = $r.text.Substring(0, [math]::Min(110, $r.text.Length)) } }
T 'Arret d urgence : bloque l execution' 'plan invalide ou refus' { $p = Api 'POST' '/api/mission/plan' @{ task = 'vide le cache dns' }; Api 'POST' '/api/panic' @{ on = $true } | Out-Null; $h = Api 'GET' '/api/health'; $r = Api 'POST' '/api/mission/run' @{ nonce = $p.json.nonce }; Api 'POST' '/api/panic' @{ on = $false } | Out-Null; @{ ok = ($h.json.panic -eq $true -and ($r.code -eq 400 -or $r.text -match 'urgence')); actual = "panic=$($h.json.panic) run=$($r.code)" } }
T 'Sante de l agent : RAM mesuree' 'hostRamMb > 0' { $h = Api 'GET' '/api/health'; @{ ok = ([double]$h.json.hostRamMb -gt 0); actual = "$($h.json.hostRamMb) Mo ; $($h.json.uptimeMin) min" } }
T 'Application : version et dossier réellement servis' 'version et chemins présents dans la réponse locale' {
    $h = Api 'GET' '/api/health' $null
    $page = Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10
    $expectedData = Join-Path $tmp 'STONY AI'
    $hasNewFlow = $page.Content.Contains('#p-overview.on>.system-layout') -and $page.Content.Contains('projectToMission()') -and $page.Content.Contains('researchUnsupported(text)')
    $hasResponsiveDiagnostics = $page.Content.Contains('function runDiag(force=false)') -and -not $page.Content.Contains('runDiag().catch(()=>{})')
    $hasLazyInventory = -not $page.Content.Contains('if(!homeStorageLoaded)loadHomeStorage();') -and $page.Content.Contains('Cette analyse locale se lance à votre demande.')
    $hasBoundedAppNote = $page.Content.Contains('plafond 3 000 au total / 500 par application')
    $hasPcRecovery = $page.Content.Contains('Tâches Agent PC enregistrées') -and $page.Content.Contains('api/computer/resume') -and $page.Content.Contains('api/computer/recover')
    $hasCloudProvider = $page.Content.Contains('s-cloud-consent') -and $page.Content.Contains('Grok — API xAI')
    $ok = ($h.code -eq 200 -and $h.json.version -eq $StonyVer -and [IO.Path]::GetFullPath([string]$h.json.installRoot) -eq [IO.Path]::GetFullPath($root) -and [IO.Path]::GetFullPath([string]$h.json.dataRoot) -eq [IO.Path]::GetFullPath($expectedData) -and $page.Content.Contains('STONY AI ' + $StonyVer) -and $page.Content.Contains('CARTE SYSTÈME') -and $hasNewFlow -and $hasResponsiveDiagnostics -and $hasLazyInventory -and $hasBoundedAppNote -and $hasPcRecovery -and $hasCloudProvider -and -not $page.Content.Contains('__APP_VERSION__'))
    @{ ok = $ok; actual = "version=$($h.json.version) racine=$($h.json.installRoot) pageVersion=$($page.Content.Contains('STONY AI ' + $StonyVer)) nouveaux_parcours=$hasNewFlow diagnostics_adaptatifs=$hasResponsiveDiagnostics inventaire_a_la_demande=$hasLazyInventory reprise_pc=$hasPcRecovery fournisseur_xai=$hasCloudProvider limite_inventaire=$hasBoundedAppNote" }
}
T 'Anomalies : historique insuffisant signale' 'note presente' { $a = Api 'GET' '/api/anomalies'; @{ ok = ($a.code -eq 200 -and [bool]$a.json.note); actual = [string]$a.json.note } }
T 'Rapport : JSON exporte avec verifications' 'checks>0 et fichier' { $ready = $null; for ($i = 0; $i -lt 40 -and @($ready.json.checks).Count -eq 0; $i++) { $ready = Api 'GET' '/api/checks' $null; if (@($ready.json.checks).Count -eq 0) { Start-Sleep -Milliseconds 250 } }; $r = Api 'POST' '/api/report' @{}; $f = @(Get-ChildItem (Join-Path $tmp 'STONY AI\reports') -Filter *.json -ErrorAction SilentlyContinue).Count; @{ ok = (@($r.json.checks).Count -gt 0 -and $f -ge 1); actual = "checks=$(@($r.json.checks).Count) fichier=$f diagnostic_pret=$(@($ready.json.checks).Count)" } }
T 'Diagnostic : résultat réutilisé entre les requêtes' 'même bilan retourné depuis le cache' {
    $a = Api 'GET' '/api/checks' $null
    $b = Api 'GET' '/api/checks' $null
    $ok = ($a.code -eq 200 -and $b.code -eq 200 -and @($a.json.checks).Count -gt 0 -and $a.json.at -eq $b.json.at -and -not $b.json.refreshing)
    @{ ok = $ok; actual = "code=$($a.code)/$($b.code) contrôles=$(@($b.json.checks).Count) même_horodatage=$($a.json.at -eq $b.json.at)" }
}
T 'Audit : evenements enregistres' 'audit entries' { $a = Api 'GET' '/api/audit'; $count = @($a.json.items).Count; @{ ok = ($count -gt 5); actual = "$count entries" } }
Api 'GET' '/api/quit' | Out-Null; Start-Sleep -Seconds 1; try { $script:srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 200 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
