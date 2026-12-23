# Tests 1.28.0 : cause des lenteurs, démarrage, action précoce, gros travail, protection de la page, règles d'entreprise.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1280.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1280-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd


# --- fausses mesures : 14 jours. « Montage » n'est ouvert que quand la mémoire sature ; « Discret » pèse peu ; « Toujours » est toujours là ---
$t0 = [DateTimeOffset]::Now.ToUnixTimeSeconds(); $hl = New-Object Collections.Generic.List[string]; $pl0 = New-Object Collections.Generic.List[string]
for ($i = 4000; $i -ge 1; $i--) {
    $ts = $t0 - $i * 300; $day = [math]::Floor(($t0 - $ts) / 86400); $slot = $i % 20; $ram = $(if ($slot -lt $(if ($day -ge 7) { 6 } else { 3 })) { 93.4 } else { 71.5 })
    if ($t0 - $ts -gt 14 * 86400 - 600) { continue }
    $hl.Add('{"cpu":20.1,"t":' + $ts + ',"ram":' + ([string]$ram).Replace(',', '.') + ',"disk":80,"h":1}')
    if ($i % 3 -eq 0) { $p = '{"n":"Toujours","mb":420},{"n":"svchost","mb":900}'; if ($ram -gt 90) { $p += ',{"n":"Montage","mb":1100},{"n":"Discret","mb":90}' } else { $p += ',{"n":"Discret","mb":60}' }; $pl0.Add('{"p":[' + $p + '],"t":' + $ts + '}') }
}
[IO.File]::WriteAllLines((Join-Path $sd 'history.jsonl'), $hl); [IO.File]::WriteAllLines((Join-Path $sd 'proc-history.jsonl'), $pl0)
$runf = Join-Path $tmp 'run.json'; [IO.File]::WriteAllText($runf, '{"run":{"Toujours":"\"C:\\Apps\\Toujours.exe\" --bg","Montage":"C:\\Apps\\Montage.exe","Inconnu":"C:\\Apps\\Inconnu.exe"},"off":{}}'); $env:STONY_FAKE_RUNFILE = $runf
$env:STONY_FAKE_RELIEF = '[{"name":"Montage","cpu":3,"mb":900},{"name":"Editeur","cpu":12,"mb":300,"fg":true}]'
$env:STONY_FAKE_RELIEFALERT = '{"rise":{"from":63,"to":82}}'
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

# --- cause des lenteurs ---
$w = (Api 'GET' '/api/why?fresh=1' $null).json; $c0 = @($w.culprits)[0]
T 'Le programme ouvert surtout quand le PC sature est nommé' 'Montage, 100 % contre 0 %' { @{ ok = ($c0.name -eq 'Montage' -and $c0.share -eq 100 -and $c0.calmShare -eq 0 -and $w.text -match 'Montage'); actual = $w.text } }
T 'Un petit programme et Windows ne sont pas accusés' '1 seul nom' { @{ ok = (@($w.culprits).Count -eq 1); actual = (@($w.culprits | ForEach-Object { $_.name }) -join ', ') } }
T 'Avant / après : chiffres justes' '15 % puis 30 %' { @{ ok = ([math]::Abs($w.now.pct - 15) -le 1.5 -and [math]::Abs($w.before.pct - 30) -le 1.5); actual = "$($w.now.pct) % ; avant $($w.before.pct) %" } }
T 'Programmes toujours ouverts' 'Toujours, 420 Mo' { $a0 = @($w.always)[0]; @{ ok = ($a0.name -eq 'Toujours' -and $a0.mb -eq 420); actual = "$($a0.name) $($a0.mb)" } }
# --- démarrage ---
$s1 = (Api 'GET' '/api/why/startup' $null).json
T 'Démarrage : du plus lourd au plus léger, mesure absente dite' 'Montage, Toujours, Inconnu sans chiffre' { $n = (@($s1.items | ForEach-Object { $_.name }) -join ','); @{ ok = ($n -eq 'Montage,Toujours,Inconnu' -and $null -eq $s1.items[2].mb); actual = $n } }
T 'Démarrage : sans confirmation, rien ne change' '400' { $r = Api 'POST' '/api/why/startup' @{ names = @('Montage') }; $f = [IO.File]::ReadAllText($runf) | ConvertFrom-Json; @{ ok = ($r.code -eq 400 -and $f.run.Montage); actual = "HTTP $($r.code)" } }
T 'Démarrage : deux coupés puis un remis, les autres intacts' 'Montage et Inconnu lancés, Toujours coupé' {
    [void](Api 'POST' '/api/why/startup' @{ names = @('Montage', 'Toujours'); confirm = $true }); [void](Api 'POST' '/api/why/startup' @{ names = @('Montage'); undo = $true; confirm = $true })
    $f = [IO.File]::ReadAllText($runf) | ConvertFrom-Json; @{ ok = ($f.run.Montage -and $f.run.Inconnu -and -not $f.run.Toujours -and $f.off.Toujours); actual = ($f | ConvertTo-Json -Compress) } }
T 'Vrai registre : créer une clé existante ne la vide plus' '2 valeurs gardées' {
    if ($env:OS -ne 'Windows_NT') { return @{ ok = ($srvTxt -match 'function RegKeyMake' -and $srvTxt -notmatch 'New-Item \$(dst|OffKey|RunKey)'); actual = 'hors Windows : code vérifié' } }
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$null, [ref]$null)
    foreach ($n in 'RegKeyMake', 'AfRunMove') { $fd = $ast.Find({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq $n }, $true); . ([scriptblock]::Create($fd.Extent.Text)) }
    function PkgRegBlocked { $false }; $S = @{ TestMode = $false }; $RunKey = 'HKCU:\Software\StonyEssai-Run'; $OffKey = 'HKCU:\Software\StonyEssai-Off'
    New-Item $RunKey -Force | Out-Null; foreach ($v in 'A', 'B', 'C') { New-ItemProperty $RunKey -Name $v -Value "$v.exe" | Out-Null }
    [void](AfRunMove 'A' $true); [void](AfRunMove 'B' $true); [void](AfRunMove 'A' $false)
    $a = (@((Get-Item $RunKey).GetValueNames() | Sort-Object) -join ''); $b = (@((Get-Item $OffKey).GetValueNames()) -join ''); Remove-Item $RunKey, $OffKey -Recurse -Force; @{ ok = ($a -eq 'AC' -and $b -eq 'B'); actual = "lancés=$a coupés=$b" } }
# --- agir plus tôt ---
$tk = (Api 'POST' '/api/relief/tick' @{}).json; $rs = (Api 'GET' '/api/relief' $null).json
T 'La mémoire monte vite : STONY AI agit avant 90 % et le dit' 'La mémoire monte vite' { @{ ok = (@($rs.log | Where-Object { $_.text -match 'La mémoire monte vite \(63 % puis 82 %\)' }).Count -ge 1); actual = [string]@($rs.log)[0].text } }
T 'Gros travail : sans confirmation, rien n''est fermé' '400' { $r = Api 'POST' '/api/relief' @{ action = 'work'; items = @(@{ id = 1; name = 'x' }) }; @{ ok = ($r.code -eq 400); actual = "HTTP $($r.code) $($r.json.error)" } }
T 'Gros travail : un programme de Windows est refusé' 'pas fermé' { $r = Api 'POST' '/api/relief' @{ action = 'work'; confirm = $true; items = @(@{ id = $PID; name = (Get-Process -Id $PID).ProcessName }) }; @{ ok = (@($r.json.closed).Count -eq 0 -and (Get-Process -Id $PID)); actual = [string]$r.json.text } }
# --- protection de la page et des fichiers ---
$pg = Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 60; $csp = [string]$pg.Headers['Content-Security-Policy']; $sc = $csp.Substring($csp.IndexOf('script-src')); $sc = $sc.Substring(0, $sc.IndexOf(';'))
T 'La page refuse tout code inconnu' 'pas de unsafe-inline, en-tête léger' { @{ ok = ($sc -notmatch 'unsafe-inline|unsafe-eval' -and $sc -match 'sha256-' -and $csp.Length -lt 12000); actual = "$($csp.Length) caractères, $(([regex]::Matches($sc, 'sha256-')).Count) empreintes" } }
T 'Le script de la page a son empreinte' 'présente' { $x = [string]$pg.Content; if ($pg.RawContentStream) { $x = [Text.Encoding]::UTF8.GetString($pg.RawContentStream.ToArray()) }; $i = $x.IndexOf('<script>') + 8; $b = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($x.Substring($i, $x.IndexOf('</script>', $i) - $i).Replace("`r`n", "`n"))); $k = [Convert]::ToBase64String($b); @{ ok = $sc.Contains($k); actual = $k } }
T 'Chaque bouton variable passe par la liste fermée' '0 bouton avec du code variable' { $n = @([regex]::Matches($ui, '(?<![\w-])on(click|change|input|keydown)=(\\?["''])(.*?)\2', 'Singleline') | Where-Object { $_.Groups[3].Value.Contains('${') }).Count; @{ ok = ($n -eq 0); actual = "$n" } }
$ig = (Api 'GET' '/api/integrity' $null).json
T 'Fichiers de STONY AI intacts' 'aucun modifié' { @{ ok = ($ig.ok -eq $true -and $ig.count -ge 20); actual = $ig.text } }
Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 2; try { $srv.Kill() } catch {}

# --- règles d'entreprise : second lancement, règles posées ---
$part = Join-Path $tmp 'Partage'; New-Item -ItemType Directory -Path $part -Force | Out-Null
$env:STONY_FAKE_POLICY = (@{ ReliefLocked = 1; BlockCloudAI = 1; BlockDownloads = 1; BlockTelemetry = 1; BlockAdminRepairs = 1; BlockAutoClose = 1; OrganizationName = 'Essai SA'; ReportFolder = $part } | ConvertTo-Json -Compress)
Remove-Item -LiteralPath (Join-Path $sd 'active.port') -Force -ErrorAction SilentlyContinue
$srv = Start-Process @sp
$U = $null; $script:T = $null; $activeFile = Join-Path $tmp 'STONY AI\active.port'
for ($i = 0; $i -lt 60 -and -not $script:T; $i++) { Start-Sleep -Milliseconds 500; try { if (Test-Path -LiteralPath $activeFile) { $activePort = [int](Get-Content -LiteralPath $activeFile -Raw); if ($activePort -ge 47800 -and $activePort -le 47815) { $U = "http://127.0.0.1:$activePort"; $pg = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 5).Content; if ($pg -match 'const TOKEN="([a-f0-9]+)"') { $script:T = $Matches[1] } } } } catch {} }
if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; try { $srv.Kill() } catch {}; exit 2 }
$po = (Api 'GET' '/api/policy' $null).json; $mt = (Api 'GET' '/api/maintenance' $null).json
T 'Règles lues et montrées à l''employé' '6 règles' { @{ ok = (@($po.rules).Count -eq 6 -and $mt.managed -and @($mt.rules).Count -eq 6 -and $mt.org -eq 'Essai SA'); actual = "$(@($po.rules).Count) ; $($mt.org)" } }
T 'Couper le Secours : refusé, il reste allumé' '400 et allumé' { $r = Api 'POST' '/api/relief' @{ action = 'off' }; $q = (Api 'GET' '/api/relief' $null).json; @{ ok = ($r.code -eq 400 -and $q.on -and $q.locked); actual = $r.json.error } }
T 'Fermeture automatique : refusée' '400' { $r = Api 'POST' '/api/relief' @{ action = 'trust'; name = 'Montage' }; @{ ok = ($r.code -eq 400); actual = $r.json.error } }
T 'IA en ligne : refusée' 'erreur entreprise' { $cf = (Api 'GET' '/api/settings' $null).json; $b = @{}; foreach ($pp in $(if ($cf.settings) { $cf.settings } else { $cf }).PSObject.Properties) { $b[$pp.Name] = $pp.Value }; $b.provider = 'xai'; $b.cloudConsent = $true; $r = Api 'POST' '/api/settings' $b; @{ ok = ($r.code -eq 400 -and ($r.json.errors -join ' ') -match 'Bloqué par votre entreprise \(Essai SA\)'); actual = "HTTP $($r.code) $($r.json.errors -join ' ')" } }
T 'Modèle d''IA à télécharger : refusé' '400' { $r = Api 'POST' '/api/lmstudio/pull' @{ model = 'google/gemma-3-1b'; confirm = $true }; $r2 = Api 'POST' '/api/ai/pull' @{ model = 'x' }; @{ ok = ($r.code -eq 400 -and $r.json.error -match 'entreprise' -and $r2.json.error -match 'entreprise'); actual = $r.json.error } }
T 'Mise à jour téléchargée par STONY AI : refusée' 'non' { $r = (Api 'POST' '/api/appupdate/download' @{}).json; @{ ok = (-not $r.ok -and $r.text -match 'entreprise'); actual = $r.text } }
T 'Statistiques : refusées, rien ne part' '400, aucun accord' { $r = Api 'POST' '/api/telemetry/consent' @{ consent = 'stats' }; $q = (Api 'GET' '/api/telemetry' $null).json; @{ ok = ($r.code -eq 400 -and $q.consent -ne 'stats'); actual = "HTTP $($r.code) consentement=$($q.consent)" } }
T 'Réparation administrateur : refusée' '400' { $r = Api 'POST' '/api/repairs' @{ id = 'network_reset'; confirm = $true }; @{ ok = ($r.text -match 'entreprise'); actual = "HTTP $($r.code) $($r.text)" } }
T 'Rapport d''entreprise : saturations et blocages, aucun nom de programme' '15 %' { $r = (Api 'POST' '/api/policy/report' @{}).json; $f = @(Get-ChildItem $part -Filter '*.json')[0]; $x = [IO.File]::ReadAllText($f.FullName); $j = $x | ConvertFrom-Json; @{ ok = ([math]::Abs($j.saturatedPct7d - 15) -le 1.5 -and $null -ne $j.freezes7d -and $x -notmatch 'Montage|Toujours'); actual = $x } }
T 'Modèles de stratégie : chaque règle du programme existe en français et en anglais' '6 / 6 / 6' {
    $keys = @('ReliefLocked', 'BlockCloudAI', 'BlockDownloads', 'BlockTelemetry', 'BlockAdminRepairs', 'BlockAutoClose'); $n = @(foreach ($f in 'STONYAI.admx', 'fr-FR/STONYAI.adml', 'en-US/STONYAI.adml') { $x = [xml][IO.File]::ReadAllText((Join-Path $root "Entreprise/$f")); $tx = $x.OuterXml; @($keys | Where-Object { $tx.Contains('"' + $_ + '"') }).Count }) -join ' / '; @{ ok = ($n -eq '6 / 6 / 6'); actual = $n } }
T 'Interface : carte et 4 traductions' 'présent' { $n = ([regex]::Matches($ui, [regex]::Escape('"Pourquoi mon PC rame":'))).Count; @{ ok = ($ui.Contains('id="why-card"') -and $n -ge 4); actual = "traductions=$n" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1280.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
