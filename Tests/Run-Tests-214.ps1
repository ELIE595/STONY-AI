# Tests des ajouts 2.14 : plantages, régression, mémoire de connaissance, pistes, registre de modèles, logos.
# Lance un hôte isolé (données dans un dossier temporaire), sans Ollama : vérifie aussi les replis honnêtes.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-214.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-214-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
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

T ('Version : service ' + $StonyVer) ('version=' + $StonyVer) { $r = Api 'GET' '/api/health' $null; @{ ok = ($r.json.version -eq $StonyVer); actual = "version=$($r.json.version)" } }
T 'Interface : nouvelles cartes présentes, page Copilot conservée' 'cartes 2.14 + marqueurs 2.13' { $h = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 10).Content; $ok = $h.Contains('id="knowledge-card"') -and $h.Contains('id="regression-card"') -and $h.Contains('CARTE SYSTÈME') -and $h.Contains('projectToMission()') -and $h.Contains('s-cloud-consent') -and $h.Contains('nav button{box-sizing:border-box'); @{ ok = $ok; actual = "ok=$ok" } }
T 'Logo clair servi' '200 image/png' { $r = Invoke-WebRequest -UseBasicParsing -Uri "$U/logo.png" -TimeoutSec 10; @{ ok = ($r.StatusCode -eq 200 -and $r.Headers['Content-Type'] -like 'image/png*'); actual = "$($r.StatusCode)" } }
T 'Logo sombre absent : 404 pour que l interface garde /logo.png' '404' { try { Invoke-WebRequest -UseBasicParsing -Uri "$U/logo-dark.png" -TimeoutSec 10 | Out-Null; $c = 200 } catch { $c = [int]$_.Exception.Response.StatusCode }; $hasDark = Test-Path -LiteralPath (Join-Path $root 'assets\stony-logo-dark.png'); @{ ok = ($(if ($hasDark) { $c -eq 200 } else { $c -eq 404 })); actual = "code=$c logo_sombre_present=$hasDark" } }
T 'Plantages : compteurs toujours renvoyés' 'kernelPower, bugcheck, minidumps' { $r = Api 'GET' '/api/crash' $null; @{ ok = ($r.code -eq 200 -and $null -ne $r.json.kernelPower -and $null -ne $r.json.bugcheck -and $null -ne $r.json.minidumps); actual = "kp=$($r.json.kernelPower) bsod=$($r.json.bugcheck) dmp=$($r.json.minidumps)" } }
T 'Plantages : contrôle présent dans le diagnostic' 'id=crash' { $c = @(); for ($i = 0; $i -lt 60 -and $c.Count -eq 0; $i++) { $r = Api 'GET' $(if ($i -eq 0) { '/api/checks?refresh=1' } else { '/api/checks' }) $null; $c = @($r.json.checks | Where-Object { $_.id -eq 'crash' }); if ($c.Count -eq 0) { Start-Sleep -Milliseconds 500 } }; @{ ok = ($c.Count -eq 1); actual = "present=$($c.Count) statut=$($c[0].status)" } }
T 'Causes : réponse sans erreur' '200' { $r = Api 'GET' '/api/causes' $null; @{ ok = ($r.code -eq 200); actual = "liens=$(@($r.json.links).Count)" } }
T 'Régression : liste des actions' '200' { $r = Api 'GET' '/api/regression/events' $null; @{ ok = ($r.code -eq 200); actual = "items=$(@($r.json.items).Count)" } }
T 'Régression : date manquante refusée' 'Date manquante.' { $r = Api 'POST' '/api/regression/check' '{}'; @{ ok = ($r.json.ok -eq $false -and $r.json.note -eq 'Date manquante.'); actual = $r.json.note } }
T 'Régression : date invalide refusée' 'Date invalide.' { $r = Api 'POST' '/api/regression/check' @{ at = 'pas-une-date' }; @{ ok = ($r.json.ok -eq $false -and $r.json.note -eq 'Date invalide.'); actual = $r.json.note } }
T 'Régression : historique insuffisant dit honnêtement' 'aucun verdict inventé' { $r = Api 'POST' '/api/regression/check' @{ at = (Get-Date).ToString('o') }; @{ ok = ($r.json.ok -eq $false -and $r.json.note -match 'historique|mesures'); actual = $r.json.note } }
T 'Connaissance : titre vide refusé' '400' { $r = Api 'POST' '/api/knowledge' @{ category = 'decision'; title = ''; body = 'x' }; @{ ok = ($r.code -eq 400); actual = "code=$($r.code)" } }
T 'Connaissance : secret refusé' '400' { $r = Api 'POST' '/api/knowledge' @{ category = 'decision'; title = 'Acces'; body = 'mot de passe: hunter2' }; @{ ok = ($r.code -eq 400); actual = "code=$($r.code)" } }
T 'Connaissance : catégorie inconnue classée autre' 'autre' { $r = Api 'POST' '/api/knowledge' @{ category = 'zzz'; title = 'Test ajout'; body = 'corps' }; @{ ok = ($r.code -eq 200 -and $r.json.item.category -eq 'autre'); actual = "cat=$($r.json.item.category)" } }
T 'Connaissance : sans Ollama, note marquée sans vecteur' 'aVecteur=False' { $r = Api 'POST' '/api/knowledge' @{ category = 'autre'; title = 'Sans vecteur'; body = 'x' }; @{ ok = ($r.json.item.aVecteur -eq $false); actual = "aVecteur=$($r.json.item.aVecteur)" } }
T 'Connaissance : recherche mots-clés, accents ignorés, mode annoncé' 'mode=mots-cles' { Api 'POST' '/api/knowledge' @{ category = 'decision'; title = 'Choix de la base de données'; body = 'JSON plutôt que SQLite' } | Out-Null; $r = Api 'POST' '/api/knowledge/search' @{ q = 'donnees' }; @{ ok = (@($r.json.items).Count -ge 1 -and $r.json.mode -eq 'mots-cles'); actual = "resultats=$(@($r.json.items).Count) mode=$($r.json.mode)" } }
T 'Connaissance : vecteur brut jamais envoyé au navigateur' 'pas de champ embedding' { $r = Api 'GET' '/api/knowledge' $null; $f = @($r.json.items)[0]; @{ ok = (($f.PSObject.Properties.Name -notcontains 'embedding') -and ($f.PSObject.Properties.Name -contains 'aVecteur')); actual = ($f.PSObject.Properties.Name -join ',') } }
T 'Connaissance : suppression réelle' 'disparue' { $a = Api 'POST' '/api/knowledge' @{ category = 'autre'; title = 'A supprimer'; body = 'x' }; $id = $a.json.item.id; Api 'POST' '/api/knowledge' @{ action = 'delete'; id = $id } | Out-Null; $l = Api 'GET' '/api/knowledge' $null; @{ ok = (@($l.json.items | Where-Object { $_.id -eq $id }).Count -eq 0); actual = "id=$id" } }
T 'Connaissance : 10 ajouts simultanés, aucune perte' '10/10' {
    Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
    $mk = [guid]::NewGuid().ToString('N').Substring(0, 6); $cl = New-Object System.Net.Http.HttpClient; $cl.DefaultRequestHeaders.Add('X-Stony-Token', $script:T)
    $tasks = 0..9 | ForEach-Object { $cl.PostAsync("$U/api/knowledge", (New-Object System.Net.Http.StringContent((@{ category = 'autre'; title = "Conc-$mk-$_"; body = 'x' } | ConvertTo-Json -Compress), [Text.Encoding]::UTF8, 'application/json'))) }
    [System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]$tasks)
    $n = @((Api 'GET' '/api/knowledge' $null).json.items | Where-Object { $_.title -like "Conc-$mk-*" }).Count; @{ ok = ($n -eq 10); actual = "retrouvees=$n/10" } }
T 'Pistes : analyse sans erreur' '200' { $r = Api 'GET' '/api/evolution/scan' $null; @{ ok = ($r.code -eq 200); actual = "pistes=$(@($r.json.findings).Count)" } }
T 'Pistes : aucun doublon après 3 passages' '0 doublon' { 1..3 | ForEach-Object { Api 'POST' '/api/evolution/propose' '{}' | Out-Null }; $t = @((Api 'GET' '/api/knowledge' $null).json.items | Where-Object { @($_.tags) -contains 'auto-evolution' } | ForEach-Object { $_.title }); @{ ok = (@($t | Group-Object | Where-Object Count -gt 1).Count -eq 0); actual = "titres=$($t.Count)" } }
T 'Registre de modèles : Ollama absent géré proprement' 'online=false + note' { $r = Api 'GET' '/api/models/registry' $null; @{ ok = ($r.code -eq 200 -and $r.json.online -eq $false -and [bool]$r.json.note); actual = $r.json.note } }
T 'Confidentialité : mémoire de connaissance listée et purgée' 'knowledge.json supprimé' { $p = Api 'GET' '/api/privacy' $null; $r = Api 'POST' '/api/privacy/purge' '{}'; $l = Api 'GET' '/api/knowledge' $null; @{ ok = ([string]$p.json.stockage.connaissances -like '*knowledge.json' -and (@($r.json.removed) -contains 'knowledge.json') -and @($l.json.items).Count -eq 0); actual = "supprimes=$(@($r.json.removed) -join ',')" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-214.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
