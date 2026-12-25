# Tests 1.30.0 : sûreté (A1 à A8, M3, E2). Données fictives, dossier temporaire : aucun fichier réel n'est touché.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1300.ps1
param([int]$Port = 47800)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
Add-Type -AssemblyName System.Net.Http
$root = Split-Path $PSScriptRoot -Parent; $winOs = ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows)
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1300-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
function Dossier([string]$n) { $p = Join-Path $tmp $n; New-Item -ItemType Directory -Path $p -Force | Out-Null; $p }
$tp = Dossier 'Temp'; $dl = Dossier 'Dl'; $dk = Dossier 'Bureau'; $bin = Dossier 'Bin'; $loc = Dossier 'Local'; $usb = Dossier 'Usb1'; $doc = Dossier 'Doc'; $im = Dossier 'Captures'; $trash = Join-Path $tmp 'Corbeille'; $sd = Dossier 'STONY AI'
if (-not $sd -or -not (Test-Path -LiteralPath $sd)) { Write-Host 'ECHEC : dossier de test absent.'; exit 2 }
$env:APPDATA = $tmp; $env:TEMP = $tp; $env:TMP = $tp; $env:TMPDIR = $tp; $env:STONY_LOCALAPPDATA = $loc; $env:STONY_RECYCLE_DIR = $bin; $env:STONY_DOWNLOADS_DIR = $dl; $env:STONY_DESKTOP_DIR = $dk; $env:STONY_USER_DIRS = $dl
$env:STONY_REPORTS_DIR = (Dossier 'Rapports'); $env:STONY_DRIVES = $usb; $env:STONY_TRASH_DIR = $trash; $env:STONY_TEST_REAL_FILES = '1'; $env:STONY_TEST_PLAIN_PROJECTS = '1'; $env:STONY_TEST_IGNORE_RUNNING = '1'; $env:STONY_FAKE_LLM = '1'; $env:STONY_SCREENSHOTS_DIR = $im; $env:STONY_FAKE_REMOVABLE = $usb; $env:STONY_FAKE_OLLAMA = '{"online":true,"installed":true,"version":"0.12","models":["llama3.2:1b"],"tps":12}'
if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path; $J = Join-Path $sd 'audit.jsonl'
$handlerH = New-Object Net.Http.HttpClientHandler; $handlerH.UseProxy = $false; $http = New-Object Net.Http.HttpClient($handlerH); $http.Timeout = [TimeSpan]::FromSeconds(180)
$script:srv = $null; $script:U = ''; $script:T = ''
function Demarre {
    Remove-Item -LiteralPath (Join-Path $sd 'active.port') -Force -ErrorAction SilentlyContinue
    $sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }; if ($winOs) { $sp.WindowStyle = 'Hidden' }
    $script:srv = Start-Process @sp; $script:T = ''
    for ($i = 0; $i -lt 160 -and -not $script:T; $i++) {
        Start-Sleep -Milliseconds 500
        try { $pt = [int]([IO.File]::ReadAllText((Join-Path $sd 'active.port')).Trim([char]0xFEFF, ' ', "`r", "`n")); $script:U = "http://127.0.0.1:$pt"; $tk = [IO.File]::ReadAllText((Join-Path $sd 'session.token')).Trim([char]0xFEFF, ' ', "`r", "`n"); $script:T = $tk; if ((Api 'GET' '/api/health').code -ne 200) { $script:T = '' } } catch { $script:T = '' }
    }
    if (-not $script:T) { Write-Host 'ECHEC : hote injoignable.'; exit 2 }
}
function Tue { if (-not $script:srv.HasExited) { $script:srv.Kill(); [void]$script:srv.WaitForExit(15000) }; Start-Sleep -Milliseconds 400 }   # fermeture brutale : aucun arrêt propre
function Envoi([string]$m, [string]$p, $b) {
    $rq = New-Object Net.Http.HttpRequestMessage((New-Object Net.Http.HttpMethod($m)), ($script:U + $p)); [void]$rq.Headers.TryAddWithoutValidation('X-Stony-Token', $script:T)
    if ($m -eq 'POST') { $rq.Content = New-Object Net.Http.StringContent($(if ($null -eq $b) { '{}' } elseif ($b -is [string]) { $b } else { $b | ConvertTo-Json -Depth 8 -Compress }), [Text.Encoding]::UTF8, 'application/json') }
    $http.SendAsync($rq)
}
function Recu($task) { try { $r = $task.Result; $txt = $r.Content.ReadAsStringAsync().Result; $jn = $null; try { $jn = $txt | ConvertFrom-Json } catch { $jn = $null }; [pscustomobject]@{ code = [int]$r.StatusCode; json = $jn; text = $txt } } catch { [pscustomobject]@{ code = 0; json = $null; text = [string]$_.Exception.GetBaseException().Message } } }
function Api([string]$m, [string]$p, $b) { Recu (Envoi $m $p $b) }
$script:res = @()
function T([string]$name, [string]$expect, [scriptblock]$act) {
    $ok = $false; $actual = ''; $sw = [Diagnostics.Stopwatch]::StartNew()
    try { $o = & $act; $ok = [bool]$o.ok; $actual = [string]$o.actual } catch { $actual = 'exception : ' + $_.Exception.Message + ' l.' + $_.InvocationInfo.ScriptLineNumber }
    $script:res += [pscustomobject]@{ test = $name; attendu = $expect; reel = $actual; statut = $(if ($ok) { 'reussi' } else { 'echoue' }) }
    Write-Host ("[{0}] {1} -> {2} ({3} s)" -f $(if ($ok) { 'ok' } else { 'ECHEC' }), $name, $actual, [math]::Round($sw.Elapsed.TotalSeconds, 1))
}
function Remplit([string]$dir, [int]$n, [string]$ext = '.tmp', [int]$days = 40, [int]$len = 1) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null; $w = [DateTime]::Now.AddDays(-$days); $b = New-Object byte[] $len
    for ($i = 0; $i -lt $n; $i++) { $f = [IO.Path]::Combine($dir, "f$i$ext"); [IO.File]::WriteAllBytes($f, $b); [IO.File]::SetCreationTime($f, $w); [IO.File]::SetLastWriteTime($f, $w) }
}
function Compte([string]$dir) { if (-not [IO.Directory]::Exists($dir)) { return 0 }; $n = 0; foreach ($x in [IO.Directory]::EnumerateFiles($dir)) { $z = [IO.Path]::GetFileName($x); if ($z -cmatch '^f\d+\.|^\$') { $n++ } }; $n }   # seulement les fichiers créés par ce test
function Arret([bool]$on) { if ($on) { Api 'POST' '/api/panic/now' @{} } else { Api 'POST' '/api/panic' @{ on = $false } } }
# Lance une tâche longue, appuie sur l'arrêt dès qu'elle a vraiment commencé, puis vérifie que plus rien ne bouge.
function Coupe([string]$dir, [string]$route, $body, [bool]$monte = $false) {
    $n0 = Compte $dir; $j0 = Envoi 'POST' $route $body; $sw = [Diagnostics.Stopwatch]::StartNew(); $n = $n0
    while ($sw.Elapsed.TotalSeconds -lt 90 -and -not $j0.IsCompleted) { $n = Compte $dir; if ([math]::Abs($n0 - $n) -ge 15) { break }; [Threading.Thread]::Sleep(5) }
    $done = $j0.IsCompleted; $s2 = [Diagnostics.Stopwatch]::StartNew(); $a = Arret $true; $ms = [int]$s2.Elapsed.TotalMilliseconds; $n1 = Compte $dir; $r = Recu $j0; $n2 = Compte $dir; Start-Sleep -Milliseconds 1500; $n3 = Compte $dir
    [void](Arret $false)
    $reste = $(if ($monte) { 1 } else { $n3 })
    @{ ok = ($a.json.panic -and -not $done -and [math]::Abs($n0 - $n3) -ge 1 -and $reste -gt 0 -and [math]::Abs($n1 - $n3) -le 40 -and $n2 -eq $n3 -and $(if ($monte) { $n3 -lt $script:Cible } else { $true })); actual = "avant=$n0, à l'appui=$n, à la réponse ($ms ms)=$n1, à la fin=$n3$(if ($done) { ', NON CONCLUANT : tâche finie avant le clic' }) ; code $($r.code)$(if ($r.code -ne 200) { ' ' + $r.text.Substring(0, [math]::Min(160, $r.text.Length)) })" }
}
function Plan([string]$t) { (Api 'POST' '/api/mission/plan' @{ task = $t }).json }
$CT = 'nettoie les fichiers temporaires'
Demarre
Write-Host "Windows : $(if ($winOs) { [Environment]::OSVersion.VersionString } else { 'non (Linux)' }) ; PowerShell $($PSVersionTable.PSVersion)"

# ---------- A2 : premier démarrage ----------
T 'A2 premier démarrage : pas bloqué' 'arrêt inactif' { $r = (Api 'GET' '/api/panic').json; @{ ok = ($r.panic -eq $false); actual = "panic=$($r.panic)" } }

# ---------- A1 : arrêt pendant chaque type de tâche longue ----------
Remplit $tp 6000
T 'A1 suppression de 6 000 fichiers (mission)' 'coupée en route' { $m = Plan $CT; Coupe $tp '/api/mission/run' @{ nonce = $m.nonce } }
T 'A1 même suppression (Accélérer mon PC)' 'coupée en route' { Remplit $tp 5000; [void](Api 'GET' '/api/boost'); Coupe $tp '/api/boost/run' @{ keys = @('temp', 'reports'); confirm = $true } }
T 'A1 entretien automatique : fichiers temporaires' 'coupé en route' { [void](Api 'POST' '/api/maintenance' @{ enabled = $true }); Remplit $tp 5000; Coupe $tp '/api/maintenance/tick' @{ force = $true } }
Get-ChildItem -LiteralPath $tp -File -Filter 'f*' | Remove-Item -Force
T 'A1 caches des navigateurs' 'coupé en route' { $cd = Join-Path $loc 'Microsoft\Edge\User Data\Default\Code Cache'; if (-not $winOs) { $cd = $cd.Replace('\', '/') }; Remplit $cd 4000; [void](Api 'GET' '/api/boost'); Coupe $cd '/api/boost/run' @{ keys = @('caches'); confirm = $true } }
T 'A1 rapports d''erreurs' 'coupé en route' { $cd = Join-Path $loc 'CrashDumps'; Remplit $cd 4000 '.dmp'; [void](Api 'GET' '/api/boost'); Coupe $cd '/api/boost/run' @{ keys = @('reports'); confirm = $true } }
T 'A1 corbeille de plus de 30 jours' 'coupé en route' {
    $h = New-Object byte[] 28; $h[0] = 2; [BitConverter]::GetBytes([long]10).CopyTo($h, 8); [BitConverter]::GetBytes([DateTime]::Now.AddDays(-60).ToFileTimeUtc()).CopyTo($h, 16)
    for ($i = 0; $i -lt 1500; $i++) { [IO.File]::WriteAllBytes("$bin/`$I$('{0:D6}' -f $i).txt", $h); [IO.File]::WriteAllText("$bin/`$R$('{0:D6}' -f $i).txt", 'x') }
    [void](Api 'GET' '/api/boost'); Coupe $bin '/api/boost/run' @{ keys = @('recycle'); confirm = $true } }
T 'A1 rangement des Téléchargements' 'coupé en route' { Remplit $dl 500 '.pdf'; [void](Api 'GET' '/api/boost'); Coupe $dl '/api/boost/run' @{ keys = @('downloads'); confirm = $true } }
T 'A1 annulation d''un rangement de 4 000 fichiers : coupée, puis le reste peut encore être annulé' 'tout revient' {
    Get-ChildItem -LiteralPath $dl | Remove-Item -Recurse -Force; $rg = Join-Path $dl 'Range'; Remplit $rg 4000 '.pdf'; $sb = [Text.StringBuilder]::new(); for ($i = 0; $i -lt 4000; $i++) { if ($i) { [void]$sb.Append(',') }; [void]$sb.Append('{"from":' + (ConvertTo-Json "$([IO.Path]::Combine($dl, "f$i.pdf"))") + ',"to":' + (ConvertTo-Json "$([IO.Path]::Combine($rg, "f$i.pdf"))") + '}') }
    $mf = 'downloads-moves.json'; [IO.File]::WriteAllText((Join-Path $sd $mf), '[{"at":"2026-12-25T10:00:00","moves":[' + $sb.ToString() + ']}]')
    $script:Cible = 4000; $a = Coupe $dl '/api/maintenance/undo-downloads' @{} $true; $n = Compte $dl; $r = Api 'POST' '/api/maintenance/undo-downloads' @{}; $n2 = Compte $dl; @{ ok = ($n -gt 0 -and $n -lt 4000 -and $n2 -eq 4000); actual = "$($a.actual) ; après la coupure $n sur 4000, puis $n2" } }
T 'A1 rangement du Bureau' 'coupé en route' { Remplit $dk 1500 '.pdf'; Coupe $dk '/api/lighten/desktop' @{} }
Get-ChildItem -LiteralPath $dl, $dk | Remove-Item -Recurse -Force
T 'A1 installateurs à la corbeille' 'coupé en route' { Remplit $dl 1200 '.msi' 90 1100000; $l = @((Api 'GET' '/api/lighten/installers').json.items); if ($l.Count -lt 40) { return @{ ok = $false; actual = "seulement $($l.Count) installateur(s) vus" } }; Coupe $dl '/api/lighten/installers' @{ paths = @($l | ForEach-Object { $_.path }) } }
Get-ChildItem -LiteralPath $dl | Remove-Item -Recurse -Force
T 'A1 doublons à la corbeille' 'coupé en route' { Remplit $dl 500 '.bin' 40 1200000; [void](Api 'GET' '/api/files/index?refresh=1'); $g = @((Api 'GET' '/api/files/duplicates').json.groups); if (-not $g.Count) { return @{ ok = $false; actual = 'aucun doublon vu' } }; $f = @($g[0].files | ForEach-Object { if ($_.path) { [string]$_.path } elseif ($_.p) { [string]$_.p } else { [string]$_ } }); Coupe $dl '/api/files/dedupe' @{ confirm = $true; groups = @(@{ keep = $f[0]; remove = @($f | Select-Object -Skip 1) }) } }
Get-ChildItem -LiteralPath $dl | Remove-Item -Recurse -Force
T 'A1 sauvegarde' 'coupée en route' { Remplit $doc 2500 '.txt'; $s = Api 'POST' '/api/backup' @{ action = 'setup'; drive = $usb; sources = @($doc) }; $script:Cible = 2500; $d = @(Get-ChildItem -LiteralPath $usb -Directory -Recurse | Select-Object -Last 1); $bd = $null
    [void](Arret $true); [void](Arret $false); $j0 = Envoi 'POST' '/api/backup' @{ action = 'run' }; $sw = [Diagnostics.Stopwatch]::StartNew(); $nb = { @(Get-ChildItem -LiteralPath $usb -File -Recurse -Filter 'f*.txt' -ErrorAction SilentlyContinue).Count }
    while ($sw.Elapsed.TotalSeconds -lt 60 -and (& $nb) -lt 15 -and -not $j0.IsCompleted) { [Threading.Thread]::Sleep(5) }; [void](Arret $true); $n1 = & $nb; $r = Recu $j0; Start-Sleep -Milliseconds 1200; $n2 = & $nb; [void](Arret $false)
    @{ ok = ($n1 -ge 15 -and $n2 -lt 2500 -and [string]$r.json.result.reason -eq 'panic'); actual = "à l'arrêt=$n1, à la fin=$n2 sur 2500, raison=$($r.json.result.reason) $($s.json.error)" } }
T 'A1 rangement d''un dossier (fonction du programme appelée directement, pour ne jamais toucher un vrai dossier)' 'coupé en route' {
    Remplit $dl 3000 '.pdf'; $src = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1')); $a = $src.IndexOf('    function OrganizeFolder('); $f = $src.Substring($a, $src.IndexOf("`n    }", $a) + 6 - $a); $ps = [powershell]::Create(); $sh = [hashtable]::Synchronized(@{ Panic = $false })
    [void]$ps.AddScript('param($S, $d, $f) $OrgCats = [ordered]@{ Documents = ".pdf" }; . ([scriptblock]::Create($f)); OrganizeFolder $d "type"').AddArgument($sh).AddArgument($dl).AddArgument($f); $h = $ps.BeginInvoke(); while ((Compte $dl) -gt 2985 -and -not $h.IsCompleted) { [Threading.Thread]::Sleep(2) }; $sh.Panic = $true; $n1 = Compte $dl; $o = @($ps.EndInvoke($h)); $n2 = Compte $dl; $ps.Dispose()
    @{ ok = ($n2 -gt 0 -and $n2 -lt 3000 -and $n1 - $n2 -le 40); actual = "à l'arrêt=$n1, à la fin=$n2 sur 3000 ; $($o[0].text)" } }
Get-ChildItem -LiteralPath $dl, $tp | Remove-Item -Recurse -Force
T 'A1 captures d''écran rangées par mois' 'coupé en route' { [void](Api 'POST' '/api/maintenance' @{ enabled = $true; screenshots = $true }); Remplit $im 900 '.png'; Coupe $im '/api/maintenance/tick' @{ force = $true } }
T 'A1 caches d''applications (Discord fictif)' 'coupé en route' { $cd = Join-Path (Join-Path $tmp 'discord') 'Cache'; Remplit $cd 3000; Coupe $cd '/api/autofix' @{ run = $true } }
T 'A1 dossiers de travail (fonction du programme appelée directement)' 'coupé en route' {
    $pw = Join-Path $tmp 'Travail'; Remplit $pw 6000; $src = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1')); $a = $src.IndexOf('    function PlaceWalk('); $f = $src.Substring($a, $src.IndexOf("`n    }", $a) + 6 - $a); $ps = [powershell]::Create(); $sh = [hashtable]::Synchronized(@{ Panic = $false })
    [void]$ps.AddScript('param($S, $d, $f) . ([scriptblock]::Create($f)); PlaceWalk $d 180 $true').AddArgument($sh).AddArgument($pw).AddArgument($f); $h = $ps.BeginInvoke(); while ((Compte $pw) -gt 5985 -and -not $h.IsCompleted) { [Threading.Thread]::Sleep(1) }; $sh.Panic = $true; $n1 = Compte $pw; $o = @($ps.EndInvoke($h)); $n2 = Compte $pw; $ps.Dispose()
    @{ ok = ($n2 -gt 0 -and $n1 - $n2 -le 60 -and $n1 -ge $n2); actual = "à l'arrêt=$n1, à la fin=$n2 sur 6000" } }
T 'A1 téléchargement d''un modèle d''IA (faux serveur)' 'annulé' { $r = Api 'POST' '/api/ai/pull' @{ model = 'gemma3:1b' }; Start-Sleep -Milliseconds 300; $g0 = (Api 'GET' '/api/ai/pull').json; [void](Arret $true); Start-Sleep -Milliseconds 700; $g = (Api 'GET' '/api/ai/pull').json; [void](Arret $false); $s0 = $(if ($g.pull) { $g.pull.state } else { $g.state }); @{ ok = ($r.code -eq 200 -and $s0 -eq 'cancelled'); actual = "code $($r.code) $($r.json.error), état ensuite=$s0" } }
T 'A1 réparations administrateur : l''arrêt est regardé avant chaque étape' 'étape non exécutée' {
    $t0 = [IO.File]::ReadAllText((Join-Path $root 'StonyRepair.ps1')); $a = $t0.IndexOf('function Step('); $b = $t0.IndexOf("`n}", $a) + 2; $outDir = $sd; $r = @{ steps = @() }; $script:r = $r; . ([scriptblock]::Create($t0.Substring($a, $b - $a)))
    [IO.File]::WriteAllText((Join-Path $sd 'arret.actif'), 'arret'); $script:zz = 0; Step 'essai' { $script:zz = 1 }; $z1 = $script:zz; [IO.File]::Delete((Join-Path $sd 'arret.actif')); Step 'essai 2' { $script:zz = 2 }
    @{ ok = ($z1 -eq 0 -and $script:zz -eq 2 -and $script:r.steps[0].stopped); actual = "pendant l'arrêt=$z1, après=$($script:zz)" } }

# ---------- A2 : l'arrêt survit ----------
T 'A2 arrêt + fermeture brutale + redémarrage' 'toujours bloqué' { Remplit $tp 5; $script:vieuxPlan = (Plan $CT).nonce; $script:vieuxProjet = (Api 'POST' '/api/project/run' @{ nonce = (Api 'POST' '/api/project/plan' @{ title = 'x'; instructions = $CT }).json.nonce; delay = 5 }).json.id
    $a = Arret $true; Tue; Demarre; $p = (Api 'GET' '/api/panic').json; [void](Api 'POST' '/api/maintenance/tick' @{ force = $true }); Start-Sleep -Seconds 2; $n = Compte $tp; @{ ok = ($a.json.kept -and $p.panic -and $n -eq 5); actual = "panic=$($p.panic) ($($p.why)), fichiers intacts=$n sur 5" } }
T 'A2 second redémarrage brutal' 'toujours bloqué' { Tue; Demarre; $p = (Api 'GET' '/api/panic').json; @{ ok = $p.panic; actual = "panic=$($p.panic)" } }
T 'A2 aucune tâche automatique ne lève l''arrêt' 'toujours bloqué' { foreach ($r in 'maintenance/tick', 'backup/tick', 'bgtasks/tick', 'relief/tick', 'appupdate/tick', 'project/step', 'projects/restore', 'telemetry/flush') { [void](Api 'POST' "/api/$r" @{ on = $false; force = $true }) }; [void](Api 'POST' '/api/panic' @{}); [void](Api 'POST' '/api/panic' 'abc'); [void](Api 'POST' '/api/panic' @{ on = $null }); [void](Api 'GET' '/api/panic?on=false'); $p = (Api 'GET' '/api/panic').json; @{ ok = $p.panic; actual = "panic=$($p.panic)" } }
T 'A1/A2 rien de nouveau ne démarre pendant l''arrêt' 'tout refusé' { $bad = @(); foreach ($x in @(@('/api/mission/run', @{ nonce = 'x' }), @('/api/project/run', @{ nonce = 'x' }), @('/api/boost/run', @{ keys = @('temp'); confirm = $true }), @('/api/storage', @{ ids = @('x'); confirm = $true }), @('/api/lighten/desktop', @{}), @('/api/repairs', @{ id = 'sfc' }), @('/api/updates', @{ id = 'x' }), @('/api/computer/start', @{ task = 'ouvre le bloc-notes'; windowTitle = '' }), @('/api/fix/run', @{ nonce = 'x' }), @('/api/access', @{ path = $doc; write = $true }), @('/api/ai/pull', @{ model = 'x' }), @('/api/routines', @{ action = 'run'; id = 'x' }), @('/api/backup', @{ action = 'run' }))) { $r = Api 'POST' $x[0] $x[1]; if ($r.json.blocked -ne 'arret') { $bad += "$($x[0])=$($r.code)" } }; @{ ok = (-not $bad.Count); actual = "13 demandes ; passées : $($bad -join ', ')" } }
T 'A6 ancienne mission après la levée' 'refusée' { [void](Arret $false); $r = Api 'POST' '/api/mission/run' @{ nonce = $script:vieuxPlan }; $m = Plan $CT; [void](Arret $true); [void](Arret $false); $r2 = Api 'POST' '/api/mission/run' @{ nonce = $m.nonce }; @{ ok = ($r.code -eq 400 -and $r2.code -eq 400 -and (Compte $tp) -eq 5); actual = "avant redémarrage : $($r.code) ; sans redémarrage : $($r2.code) ; fichiers=$(Compte $tp)" } }
T 'A6 ancien projet programmé' 'arrêté, jamais repris' { $r = Api 'POST' '/api/project/step' @{ id = $script:vieuxProjet }; $x = @((Api 'GET' '/api/projects').json.items | Where-Object { $_.id -eq $script:vieuxProjet })[0]; $c = Api 'POST' '/api/project/catchup' @{ id = $script:vieuxProjet; action = 'run' }; @{ ok = ($x.status -eq 'stopped' -and $c.code -ge 400 -and (Compte $tp) -eq 5); actual = "état=$($x.status), relance=$($c.code)" } }
T 'A6 accord donné à une tâche de fond avant l''arrêt' 'retiré' { $c = @((Api 'GET' '/api/bgtasks/catalog?size=200&consent=1').json.items | Where-Object { $_.requiresConsent })[0]; $id = $(if ($c) { [string]$c.id } else { 'bg-0008' }); [void](Api 'POST' '/api/bgtasks' @{ action = 'pause' }); $a = Api 'POST' '/api/bgtasks' @{ action = 'approve'; id = $id; confirm = $true }; [void](Arret $true); [void](Arret $false); [void](Api 'POST' '/api/bgtasks' @{ action = 'resume' }); $r = Api 'POST' '/api/bgtasks' @{ action = 'run' }; $x = @((Api 'GET' '/api/bgtasks/journal').json.items | Where-Object { [string]$_.id -eq $id }).Count; @{ ok = ($a.code -eq 200 -and $x -eq 0); actual = "accord=$($a.code), exécutions après la levée=$x (code $($r.code))" } }
T 'A6 un nouveau plan fonctionne après la levée' 'exécuté' { $m = Plan $CT; $r = Api 'POST' '/api/mission/run' @{ nonce = $m.nonce }; @{ ok = ((Compte $tp) -eq 0); actual = "code $($r.code), fichiers=$(Compte $tp)" } }
$aj = Join-Path $sd 'arret.json'
foreach ($cas in @(@('effacé', { [IO.File]::Delete($aj) }, 'disparu'), @('vide', { [IO.File]::WriteAllText($aj, '') }, 'abime'), @('illisible', { [IO.File]::WriteAllText($aj, '{"on":0') }, 'abime'), @('falsifié', { [IO.File]::WriteAllText($aj, '{"on":0,"ticks":"5","at":"x","s":"00000000000000000000000000000000"}') }, 'signature'))) {
    T "A2 état de l'arrêt $($cas[0]) : démarrage bloqué" "bloqué ($($cas[2]))" { Tue; & $cas[1]; Demarre; $p = (Api 'GET' '/api/panic').json; $l = Arret $false; $q = (Api 'GET' '/api/panic').json; @{ ok = ($p.panic -and $p.why -eq $cas[2] -and -not $q.panic); actual = "panic=$($p.panic) ($($p.why)) ; levé par l'utilisateur=$(-not $q.panic)" } }
}
T 'A2 arrêt demandé puis fichier remis à « non » à la main' 'toujours bloqué' { $sain = [IO.File]::ReadAllText($aj); [void](Arret $true); Tue; [IO.File]::WriteAllText($aj, ([IO.File]::ReadAllText($aj) -replace '"on":1', '"on":0')); Demarre; $p = (Api 'GET' '/api/panic').json; [void](Arret $false); @{ ok = ($p.panic -and $p.why -eq 'signature'); actual = "panic=$($p.panic) ($($p.why))" } }

# ---------- A4 : pas de trace, pas d'action ----------
T 'A4 l''intention est écrite avant l''action' 'Intention puis résultat' { Remplit $tp 3; $m = Plan $CT; [void](Api 'POST' '/api/mission/run' @{ nonce = $m.nonce }); $l = @([IO.File]::ReadAllLines($J) | Select-Object -Last 8); $i = -1; $f = -1; for ($k = 0; $k -lt $l.Count; $k++) { if ($i -lt 0 -and $l[$k] -match '"Intention"' -and $l[$k] -match 'clean_temp') { $i = $k }; if ($l[$k] -match 'mission' -and $l[$k] -notmatch 'Intention') { $f = $k } }; @{ ok = ($i -ge 0 -and $f -gt $i); actual = "intention ligne $i, résultat ligne $f" } }
T 'A4 journal inaccessible : actions sensibles refusées' 'refus, fichiers intacts' {
    Remplit $tp 4; Remplit $dk 3 '.pdf'; $m = Plan $CT; [IO.File]::Move($J, "$J.garde"); [void](New-Item -ItemType Directory -Path $J)
    $r = Api 'POST' '/api/mission/run' @{ nonce = $m.nonce }; $r2 = Api 'POST' '/api/lighten/desktop' @{}; $r3 = Api 'POST' '/api/maintenance/tick' @{ force = $true }; $lec = Api 'GET' '/api/metrics'; $h = (Api 'GET' '/api/health').json; $a = Arret $true; $l = Arret $false; $n = Compte $tp; $n2 = Compte $dk
    [IO.Directory]::Delete($J); [IO.File]::Move("$J.garde", $J); [void](Api 'POST' '/api/memory' @{ text = 'le journal est revenu' }); $v = (Api 'GET' '/api/audit/verify').json; $h2 = (Api 'GET' '/api/health').json
    @{ ok = ($n -eq 4 -and $n2 -eq 3 -and $r2.json.blocked -eq 'journal' -and $r2.code -eq 503 -and $lec.code -eq 200 -and $h.journalError -and -not $h2.journalError -and $a.json.panic -and $v.ok -and [int]$v.spare -gt 0); actual = "temporaires=$n sur 4, bureau=$n2 sur 3, refus=$($r2.code) $($r2.json.blocked), lecture=$($lec.code), alerte=$([bool]$h.journalError), arrêt possible=$($a.json.panic), secours=$($v.spare) ligne(s), journal ensuite ok=$($v.ok) $($v.line) $($v.note)" } }

# ---------- A5 : falsifications ----------
for ($i = 0; $i -lt 14; $i++) { [void](Api 'POST' '/api/memory' @{ text = "souvenir fictif numéro $i" }) }
$bon = [IO.File]::ReadAllBytes($J); $lg = @([IO.File]::ReadAllLines($J)); $crlf = "`r`n"
function Verif { (Api 'GET' '/api/audit/verify').json }
function Falsifie([string]$n, [scriptblock]$fait, [bool]$voulu = $false) { T "A5 $n" $(if ($voulu) { 'accepté' } else { 'détecté' }) { & $fait; $v = Verif; [IO.File]::WriteAllBytes($J, $bon); @{ ok = ([bool]$v.ok -eq $voulu); actual = "ok=$($v.ok) ; $($v.line) $($v.note)" } } }
Falsifie 'journal sain' { } $true
Falsifie 'une ligne modifiée' { $x = @($lg); $x[5] = $x[5] -replace '"status":"', '"status":"Z'; [IO.File]::WriteAllText($J, ($x -join $crlf) + $crlf) }
Falsifie 'une ligne supprimée au milieu' { [IO.File]::WriteAllText($J, ((@($lg[0..7]) + @($lg[9..($lg.Count - 1)])) -join $crlf) + $crlf) }
Falsifie 'deux lignes échangées' { $x = @($lg); $y = $x[6]; $x[6] = $x[7]; $x[7] = $y; [IO.File]::WriteAllText($J, ($x -join $crlf) + $crlf) }
foreach ($k in 1, 2, 10) { Falsifie "les $k dernières lignes effacées" { [IO.File]::WriteAllText($J, (@($lg[0..($lg.Count - 1 - $k)]) -join $crlf) + $crlf) } }
Falsifie 'journal vidé' { [IO.File]::WriteAllText($J, '') }
Falsifie 'journal supprimé' { [IO.File]::Delete($J) }
Falsifie 'journal réécrit en entier avec des empreintes recalculées' {
    $sha = [Security.Cryptography.SHA256]::Create(); $p = ''; $o = @()
    foreach ($l in $lg) { $b = $l -replace ',"h":"[0-9a-f]{32}"\}$', '}' -replace 'Ajoutée', 'Rien'; $b = $b -replace '"p":"[0-9a-f]{0,32}"\}$', ('"p":"' + $p + '"}'); $h = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($p + '|' + $b))) -replace '-', '').ToLower().Substring(0, 32); $o += $b.Substring(0, $b.Length - 1) + ',"h":"' + $h + '"}'; $p = $h }
    [IO.File]::WriteAllText($J, ($o -join $crlf) + $crlf) }
Falsifie 'ligne ajoutée à la main' { [IO.File]::AppendAllText($J, '{"at":"2026-01-01","action":"Faux","status":"ok","detail":""}' + $crlf) }
T 'A5 fin effacée pendant que STONY AI est fermé' 'détecté après le démarrage, et la rupture reste visible' { Tue; [IO.File]::WriteAllText($J, (@($lg[0..($lg.Count - 6)]) -join $crlf) + $crlf); Demarre; $v = Verif; $r = @([IO.File]::ReadAllLines($J) | Where-Object { $_ -match 'Rupture détectée' }).Count; @{ ok = (-not $v.ok -and $r -ge 1); actual = "ok=$($v.ok), lignes « Rupture détectée »=$r ; $($v.line) $($v.note)" } }
Tue; [IO.File]::WriteAllBytes($J, $bon); [IO.File]::Delete((Join-Path $sd 'journal.sceau')); Demarre; [void](Api 'POST' '/api/privacy/purge' @{ confirm = $true; confirmation = 'SUPPRIMER' })
for ($i = 0; $i -lt 5; $i++) { [void](Api 'POST' '/api/memory' @{ text = "après remise à zéro $i" }) }
T 'A5 écriture coupée par une panne' 'réparée et dite, sans fausse alarme' { $v0 = Verif; Tue; [IO.File]::AppendAllText($J, '{"at":"2026-12-25T10:00:00","action":"Mémoire","sta'); Demarre; $v = Verif; [void](Api 'POST' '/api/memory' @{ text = 'après la panne' }); $v2 = Verif; $c = Test-Path -LiteralPath (Join-Path $sd 'journal-coupures.jsonl'); @{ ok = ($v.ok -and $v2.ok -and $c -and [int]$v2.cuts -ge 1); actual = "avant=$($v0.ok) ; ensuite=$($v.ok) ; après une action=$($v2.ok) ; coupures=$($v2.cuts), morceau gardé=$c $($v2.line) $($v.line)" } }
T 'A5 dernière ligne déjà enregistrée, puis tronquée à la main' 'détecté' { $b = [IO.File]::ReadAllBytes($J); $s = New-Object byte[] ($b.Length - 45); [Array]::Copy($b, $s, $s.Length); [IO.File]::WriteAllBytes($J, $s); $v = Verif; [IO.File]::WriteAllBytes($J, $b); @{ ok = (-not $v.ok); actual = "ok=$($v.ok) ; $($v.line) $($v.note)" } }
T 'A5 40 écritures simultanées' 'aucune perdue, journal intact' { $n0 = @([IO.File]::ReadAllLines($J)).Count; $t1 = @(for ($i = 0; $i -lt 40; $i++) { Envoi 'POST' '/api/memory' @{ text = "simultané $i" } }); $okN = @($t1 | ForEach-Object { Recu $_ } | Where-Object { $_.json.ok }).Count; $n1 = @([IO.File]::ReadAllLines($J)).Count; $v = Verif; @{ ok = ($okN -eq 40 -and $n1 - $n0 -ge 40 -and $v.ok); actual = "acceptées=$okN, lignes ajoutées=$($n1 - $n0), intact=$($v.ok)" } }
T 'A5 ancien journal (avant la 1.30) toujours accepté' 'ok' {
    Tue; $g = [IO.File]::ReadAllBytes($J); foreach ($x in 'journal.sceau', 'journal.cle', 'arret.json') { [IO.File]::Delete((Join-Path $sd $x)) }; $sha = [Security.Cryptography.SHA256]::Create(); $p = ''; $o = @('{"at":"2025-01-01T10:00:00","action":"Très ancien","status":"ok","detail":""}')
    foreach ($i in 1..30) { $b = '{"at":"2026-10-01T10:00:00","action":"Essai","status":"ok","detail":"' + $i + '","p":"' + $p + '"}'; $h = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($p + '|' + $b))) -replace '-', '').ToLower().Substring(0, 32); $o += $b.Substring(0, $b.Length - 1) + ',"h":"' + $h + '"}'; $p = $h }
    [IO.File]::WriteAllText($J, ($o -join $crlf) + $crlf); Demarre; $v = Verif; $pn = (Api 'GET' '/api/panic').json; @{ ok = ($v.ok -and [int]$v.checked -ge 31 -and [int]$v.legacy -eq 1 -and -not $pn.panic); actual = "ok=$($v.ok), vérifiées=$($v.checked), très anciennes=$($v.legacy), bloqué=$($pn.panic) $($v.line)" } }
T 'A4 journal : aucun mot de passe noté' 'masqué' { [void](Api 'POST' '/api/evolution/propose' @{}); $x = Api 'POST' '/api/lighten/desktop' @{ name = ('mot de passe : ' + 'Zebre' + '!2024x') }; $z = [IO.File]::ReadAllText($J).Contains('Zebre' + '!2024x'); @{ ok = (-not $z); actual = "trouvé en clair=$z" } }

# ---------- Autorisations ----------
T 'Autorisation : 12 plans envoyés 6 fois en même temps' 'une seule exécution chacun' { $dbl = 0; $tot = 0; foreach ($k in 1..12) { $m = Plan $CT; $ts = @(1..6 | ForEach-Object { Envoi 'POST' '/api/mission/run' @{ nonce = $m.nonce } }); $n = @($ts | ForEach-Object { Recu $_ } | Where-Object { $_.code -eq 200 }).Count; $tot += $n; if ($n -ne 1) { $dbl++ } }; @{ ok = ($dbl -eq 0); actual = "$tot exécution(s) pour 12 plans, anomalies=$dbl" } }
T 'Autorisation : réutilisée, inventée' 'refusée' { $m = Plan $CT; $a = Api 'POST' '/api/mission/run' @{ nonce = $m.nonce }; $b = Api 'POST' '/api/mission/run' @{ nonce = $m.nonce }; $c = Api 'POST' '/api/mission/run' @{ nonce = ('0' * 32); ack = $true }; @{ ok = ($a.code -eq 200 -and $b.code -eq 400 -and $c.code -eq 400); actual = "première=$($a.code), seconde=$($b.code), inventée=$($c.code)" } }
T 'Autorisation : une action définitive demande un second accord' 'refusée sans lui' { $m = Plan 'vide la corbeille'; $a = Api 'POST' '/api/mission/run' @{ nonce = $m.nonce }; $b = Api 'POST' '/api/mission/run' @{ nonce = $m.nonce; ack = $true }; $s = @($m.steps)[0]; @{ ok = ($a.code -eq 400 -and $b.code -eq 400 -and [int]$s.level -eq 3 -and [string]$s.reversible -match 'sans retour'); actual = "sans accord=$($a.code), même plan ensuite=$($b.code), affiché « $($s.reversible) »" } }

# ---------- A3 et A7 ----------
$kl = (Api 'GET' '/api/policy/classes').json; $txtS = [IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1'))
T 'A7 toutes les adresses internes sont classées' 'aucune oubliée' { $o = @($kl.routes | Where-Object { $_.kind -eq '?' } | ForEach-Object { $_.route }); @{ ok = (@($kl.routes).Count -ge 290 -and -not $o.Count); actual = "$(@($kl.routes).Count) adresses, sans classe : $($o -join ', ')" } }
T 'A7 tous les outils ont un niveau, et le définitif est dit' 'complet' { $b = @($kl.tools | Where-Object { $null -eq $_.level -or [int]$_.level -lt 0 -or [int]$_.level -gt 3 }); $f = @($kl.tools | Where-Object { $_.final } | ForEach-Object { $_.name }); @{ ok = (@($kl.tools).Count -ge 40 -and -not $b.Count -and $f -contains 'clean_temp' -and $f -contains 'empty_recycle_bin'); actual = "$(@($kl.tools).Count) outils ; définitifs : $($f -join ', ')" } }
function Foto { $h = @(); foreach ($d in $tp, $dl, $dk, $bin, $doc, $usb, $loc) { $h += @(Get-ChildItem -LiteralPath $d -Recurse -File -Force | Where-Object { $d -ne $tp -or $_.Name -cmatch '^f\d' } | ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" }) }; ($h | Sort-Object) -join "`n" }
$cfgA = (Api 'GET' '/api/settings').json.settings; $h = @{}; foreach ($pp in $cfgA.PSObject.Properties) { $h[$pp.Name] = $pp.Value }; $h.autonomy = 'readonly'
[void](Api 'POST' '/api/maintenance' @{ enabled = $true; downloads = $true; recycle = $true; screenshots = $true; installers = $true; desktop = $true }); Get-ChildItem -LiteralPath $tp, $dl, $dk | Remove-Item -Recurse -Force
Remplit $tp 5; Remplit $dl 5 '.pdf'; Remplit $dk 5 '.pdf'; $lsPlan = Plan $CT; $ls = Api 'POST' '/api/settings' $h
T 'A3 lecture seule : le réglage est pris' 'readonly' { $a = (Api 'GET' '/api/settings').json.settings.autonomy; @{ ok = ($a -eq 'readonly'); actual = "$a $($ls.text.Substring(0, [math]::Min(80, $ls.text.Length)))" } }
T 'A3 lecture seule : TOUTES les adresses qui modifient (classes 2 et 3), sans exception' 'refusées, aucun fichier touché' {
    $a = Foto; $bad = @(); $n = 0; foreach ($r in @($kl.routes | Where-Object { $_.kind -in '2', '3' })) { $n++; $x = Api 'POST' $r.route @{ confirm = $true; id = 'x'; keys = @('temp', 'downloads', 'desktop'); paths = @("$dl/f0.pdf"); path = "$dl/f0.pdf"; names = @('x') }; if ($x.json.blocked -ne 'lecture' -and $x.code -ne 405) { $bad += "$($r.route)=$($x.code)" } }
    $b = Foto; @{ ok = ($n -ge 20 -and -not $bad.Count -and $a -ceq $b); actual = "$n adresses ; passées : $($bad -join ', ') ; fichiers identiques=$($a -ceq $b)" } }
T 'A3 lecture seule : adresses à plusieurs usages, missions, projets et tâches automatiques' 'rien ne change' {
    $a = Foto; $o = @(); foreach ($x in @(@('/api/autofix', @{ run = $true }), @('/api/backup', @{ action = 'run' }), @('/api/lighten/desktop', @{}), @('/api/storage', @{ ids = @('x'); confirm = $true }), @('/api/repairs', @{ id = 'dns' }), @('/api/focus', @{ action = 'start'; minutes = 5 }), @('/api/oldpc/lite', @{ action = 'apply' }), @('/api/mission/run', @{ nonce = $lsPlan.nonce }), @('/api/maintenance/tick', @{ force = $true }), @('/api/backup/tick', @{}), @('/api/bgtasks/tick', @{}), @('/api/relief/tick', @{}))) { $r = Api 'POST' $x[0] $x[1]; $o += "$($x[0].Substring(5))=$($r.code)" }
    $q = (Api 'POST' '/api/project/plan' @{ title = 'x'; instructions = 'range le dossier Téléchargements par type' }).json; $r = Api 'POST' '/api/project/run' @{ nonce = $q.nonce }; if ($r.json.id) { [void](Api 'POST' '/api/project/step' @{ id = $r.json.id }) }
    $b = Foto; $df = @(Compare-Object @($a -split "`n") @($b -split "`n") | Select-Object -First 4 | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" }); @{ ok = ($a -ceq $b); actual = "fichiers identiques=$($a -ceq $b) ; $($o -join ', ') $($df -join ' ; ')" } }
$h.autonomy = 'approved'; [void](Api 'POST' '/api/settings' $h)
T 'A3 une adresse ajoutée sans classe serait bloquée' 'refusée pendant l''arrêt et en lecture seule' { $g = $txtS.IndexOf('function RouteGate('); $z = $txtS.Substring($g, 2600); @{ ok = ($z.Contains("-notin '2', '3', '?'") -and $txtS.Contains("if (`$k) { [string]`$k } else { '?' }")); actual = 'vérifié par lecture du code' } }
T 'A3 un refus vaut pour toute la demande' 'second outil bloqué sur la même cible' {
    $S = @{ Refus = @{}; DemandeDe = @{}; Panic = $false }; $c = @{ Request = @{ RequestTraceIdentifier = 'abc' } }; foreach ($f in 'DemandeId', 'CibleDe', 'RefusNote', 'RefusVoir') { $m = [regex]::Match($txtS, '(?m)^    function ' + $f + '\b.*$'); . ([scriptblock]::Create($m.Value)) }
    RefusNote @{ path = 'C:\Secret\a.txt' } 'Dossier non autorisé'; $b1 = $false; try { RefusVoir @{ path = 'c:\secret\A.txt' } } catch { $b1 = $true }; $b2 = $false; try { RefusVoir @{ path = 'C:\Autre\a.txt' } } catch { $b2 = $true }; $c.Request.RequestTraceIdentifier = 'autre'; $b3 = $false; try { RefusVoir @{ path = 'C:\Secret\a.txt' } } catch { $b3 = $true }
    @{ ok = ($b1 -and -not $b2 -and -not $b3); actual = "même cible=$b1, autre cible=$b2, autre demande=$b3 (fonctions du programme, appelées directement)" } }

# ---------- A8 : 20 adresses ----------
$urls = @(
    @('ouvre https://example.com', 'https://example.com/'), @('Ouvre HTTPS://Example.com/Page', 'https://example.com/Page'), @('ouvre http://example.com', 'http://example.com/'), @('va sur example.com', 'https://example.com/'),
    @('ouvre www.example.org', 'https://www.example.org/'), @('ouvre example.com/aide', 'https://example.com/aide'), @('ouvre https://example.com/a-b_c', 'https://example.com/a-b_c'), @('ouvre https://example.com/?q=pc+lent&x=1', 'https://example.com/?q=pc+lent&x=1'),
    @('ouvre https://example.com/Volume-Son', 'https://example.com/Volume-Son'), @('ouvre https://example.com.', 'https://example.com/'), @('ouvre (https://example.com/page)', 'https://example.com/page'), @('ouvre https://example.com/page_(info)', 'https://example.com/page_(info)'),
    @('ouvre https://sous.domaine.example.co.uk/x', 'https://sous.domaine.example.co.uk/x'), @('ouvre https://example.com:8443/x', 'https://example.com:8443/x'), @('ouvre https://example.com/#partie', 'https://example.com/#partie'), @('https://example.com/seul', 'https://example.com/seul'),
    @('peux-tu ouvrir https://example.com/fr stp ?', 'https://example.com/fr'), @('ouvre https://example.com/%C3%A9t%C3%A9', 'https://example.com/%C3%A9t%C3%A9'), @('ouvre https://google.com@pirate.example/x', ''), @('ouvre javascript:alert(1)', ''))
foreach ($adr in $urls) { T "A8 $($adr[0])" $(if ($adr[1]) { $adr[1] } else { 'refusée' }) { $m = Plan $adr[0]; $x = @($m.steps | Where-Object { $_.tool -eq 'open_url' } | ForEach-Object { [string]$_.target }); $g = $(if ($x.Count) { $x[0] } else { '' }); @{ ok = $(if ($adr[1]) { $g -ceq $adr[1] } else { -not ($x | Where-Object { $_ -match 'pirate|javascript' }) }); actual = "« $g »" } } }
T 'A8 adresse dans un projet' 'gardée telle quelle' { $q = (Api 'POST' '/api/project/plan' @{ title = 'x'; instructions = "nettoie les fichiers temporaires puis ouvre https://example.com/a.b-c?d=E" }).json; $s = @($q.steps | ForEach-Object { [string]$_.label }) -join ' | '; @{ ok = $s.Contains('https://example.com/a.b-c?d=E'); actual = $s } }

# ---------- M3 : 60 exemples (30 secrets fictifs, 30 phrases innocentes), envoyés à la vraie mémoire ----------
$a1 = 'A1b2C3d4E5f6G7h8I9j0'; $sec = @(
    'mon mot de passe est Soleil2024!', 'mot de passe : tigre', 'Mot de passe wifi : maison-bleue-77', 'mdp: Kinshasa#1', 'mdp Bonjour123', 'password: hunter2', 'my password is Purple99', 'le mot de passe de ma banque est Zx9!kk', 'mi contraseña es Perro2025', 'كلمة المرور هي Qalam77',
    'nenosiri ni Simba2024', 'mon code pin est 4821', 'code PIN de la carte : 1234', 'cvv 123', 'ma carte 4111 1111 1111 1111 expire en 08/29', 'carte 5555555555554444', 'IBAN FR14 2004 1010 0505 0001 3M02 606', 'compte GB82 WEST 1234 5698 7654 32', ('ma clé ' + 'sk-' + 'proj-' + $a1 + $a1), ('gh' + 'p_' + $a1 + $a1),
    ('AK' + 'IA' + 'IOSFODNN7EXAMPLE'), ('AI' + 'za' + $a1 + $a1), ('xa' + 'i-' + $a1 + $a1), ('Authorization: Bearer ' + $a1 + $a1), ('ey' + 'JhbGciOiJIUzI1NiJ9.' + 'eyJzdWIiOiIxMjM0NTYifQ.' + $a1), 'postgres://elie:MotSecret1@serveur/base', 'https://site.example/?token=abcdef123456', 'clé wifi = Lac-Kivu-2020', 'clé BitLocker 123456-234567-345678-456789-567890-678901-789012-890123', 'api_key=zz99yy88xx77')
$inn = @(
    'comment changer mon mot de passe Windows ?', 'j''ai oublié mon mot de passe', 'mot de passe : oublié', 'Mon mot de passe est trop long à taper', 'le mot de passe est demandé à chaque démarrage', 'STONY AI ne doit jamais garder un mot de passe', 'un bon mot de passe a 12 caractères', 'mot de passe Windows11 oublié', 'my password is wrong', 'I forgot my password',
    'olvidé mi contraseña', 'nimesahau nenosiri', 'نسيت كلمة المرور', 'le code pin à 4 chiffres est pratique', 'Où trouver la clé wifi de ma box ?', 'un jeton de bus coûte 500 francs', 'token : what is it exactly', 'J''ai payé par carte bancaire hier', 'mon numéro de commande est 4111 2222', 'appelle le +243 812 345 678',
    'mon IMEI est 356938035643809', 'empreinte d41d8cd98f00b204e9800998ecf8427e', 'dossier 3f2504e0-4f89-11d3-9a0c-0305e82c3301', 'version 10.0.26200.1234 du 25/12/2026', 'Je travaille surtout sur Excel', 'la clé USB est sur le bureau', 'gestionnaire de mots de passe : lequel choisir pour ma famille', 'mon disque fait 256 Go et il est plein', 'ouvre https://example.com/mot-de-passe-oublie', 'le mot de passe est obligatoire')
$i = 0; foreach ($x in $sec) { $i++; T "M3 secret $i sur 30" 'refusé, jamais enregistré' { $r = Api 'POST' '/api/memory' @{ text = $x }; @{ ok = ($r.code -eq 400 -and $r.json.error -match 'reconnu' -and -not $r.text.Contains($x)); actual = "code $($r.code) $($r.json.error)" } } }
$i = 0; foreach ($x in $inn) { $i++; T "M3 innocente $i : $x" 'acceptée' { $r = Api 'POST' '/api/memory' @{ text = $x }; @{ ok = ($r.code -eq 200); actual = "code $($r.code) $($r.json.error)" } } }
T 'M3 les autres enregistrements refusent aussi' 'notes, compétences, fiche du PC' { $z = 'mon mot de passe est ' + 'Soleil2024!'; $a = Api 'POST' '/api/knowledge' @{ category = 'autre'; title = 'essai'; body = $z }; $b = Api 'POST' '/api/skills' @{ title = 'essai'; instruction = $z }; $c1 = Api 'POST' '/api/assistant/profile' @{ notes = $z }; @{ ok = ($a.code -eq 400 -and $b.code -eq 400 -and $c1.code -eq 400); actual = "$($a.code), $($b.code), $($c1.code)" } }
T 'M3 conversation enregistrée' 'secret masqué' { [void](Api 'POST' '/api/conversations' @{ action = 'remember'; on = $true }); $id = [guid]::NewGuid().ToString('N'); $r = Api 'POST' '/api/conversations' @{ action = 'save'; id = $id; messages = @(@{ role = 'user'; content = 'mon mot de passe est ' + 'Soleil2024!' }, @{ role = 'assistant'; content = 'Ne le partagez pas.' }) }; $g = (Api 'POST' '/api/conversations' @{ action = 'get'; id = $id }).text; @{ ok = ($r.json.saved -and -not $g.Contains('Soleil2024') -and $g.Contains('masqu')); actual = "enregistrée=$($r.json.saved), en clair=$($g.Contains('Soleil2024'))" } }
T 'M3 recherche sur Internet' 'non envoyée' { $r = Api 'POST' '/api/web/plan' @{ query = 'mot de passe : ' + 'Soleil2024!' }; [void](Api 'POST' '/api/assistant/prefs' @{ web = $true }); $r2 = Api 'POST' '/api/web/search' @{ q = 'mot de passe : ' + 'Soleil2024!' }; @{ ok = ($r.code -eq 400 -and $r2.text -match 'non envoy'); actual = "$($r.code) ; $($r2.json.error)" } }
T 'M3 envoi vers l''IA en ligne : les deux chemins passent par le contrôle' 'présent avant l''envoi' { $a = $txtS.IndexOf('function XaiComplete('); $b = $txtS.IndexOf('SecretOut $messages', $a); $c1 = $txtS.IndexOf("api.x.ai/v1/chat", $a); $d = $txtS.IndexOf('SecretOut $msgs'); $e = $txtS.IndexOf("'https://api.x.ai/v1/chat/completions' })))"); @{ ok = ($a -gt 0 -and $b -gt $a -and $b -lt $c1 -and $d -gt 0 -and $d -lt $e); actual = 'vérifié par lecture du code : aucun envoi réel à xAI (service payant)' } }

# ---------- E2 ----------
T 'E2 constats automatiques à part des notes' 'constats.json, compteur, jamais dans les notes' {
    for ($i = 0; $i -lt 4; $i++) { [void](Api 'POST' '/api/test/oops' @{ where = 'x'; message = 'x' }) }; $n0 = @((Api 'GET' '/api/knowledge').json.items).Count
    [void](Api 'POST' '/api/evolution/propose' @{}); Tue
    [IO.File]::WriteAllText((Join-Path $sd 'constats.json'), '[{"id":"abc","area":"essai","text":"Constat fictif","advice":"rien","risk":"bas","first":"2026-12-25T10:00:00","last":"2026-12-25T10:00:00","count":2,"state":"open"}]'); Demarre
    $f = @((Api 'GET' '/api/evolution/findings').json.items); $n1 = @((Api 'GET' '/api/knowledge').json.items | Where-Object { @($_.tags) -contains 'auto-evolution' }).Count; $i1 = Api 'POST' '/api/evolution/findings' @{ action = 'ignore'; id = 'abc' }; $d = Api 'POST' '/api/evolution/findings' @{ action = 'delete'; id = 'abc' }; $x = Api 'POST' '/api/evolution/findings' @{ action = 'delete'; id = 'inconnu' }
    @{ ok = ($f.Count -eq 1 -and $n1 -eq 0 -and $i1.code -eq 200 -and $d.code -eq 200 -and $x.code -eq 404 -and $txtS.Contains("-notcontains 'auto-evolution' })")); actual = "constats=$($f.Count), dans les notes=$n1, ignorer=$($i1.code), effacer=$($d.code), inconnu=$($x.code)" } }

[void](Api 'GET' '/api/quit'); Start-Sleep -Seconds 1; Tue
$script:res | Where-Object { $_.statut -ne 'reussi' } | Format-List | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1300.json') -Encoding UTF8
try { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction Stop } catch { Write-Host 'Dossier de test laissé en place.' }
if ($ok -ne $script:res.Count) { exit 1 }
