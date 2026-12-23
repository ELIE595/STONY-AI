# Tests 1.27.0 : « Faire de la place », code partagé entre les fils.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1270.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1270-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

# --- faux disque presque plein : 10 Go libres sur 128 ; copies de travail, machine virtuelle, et un lien vers un dossier précieux ---
$home0 = Join-Path $tmp 'Compte'; $env:USERPROFILE = $home0; $env:STONY_FAKE_BOOSTFREE = '{"free":10737418240,"total":137438953472}'
function Gros([string]$f, [int]$mb) { New-Item -ItemType Directory -Path (Split-Path $f) -Force | Out-Null; $x = [IO.File]::Create($f); $x.SetLength($mb * 1MB); $x.Close() }
$grad = Join-Path $home0 '.gradle/caches'; Gros (Join-Path $grad 'modules/a.jar') 90; Gros (Join-Path $grad 'modules/deep/b.jar') 60; $ro = Join-Path $grad 'modules/deep/lecture.jar'; Gros $ro 1; (Get-Item $ro).IsReadOnly = $true
$vm = Join-Path $home0 'VirtualBox VMs/Test/disque.vdi'; Gros $vm 200
$prec = Join-Path $tmp 'Precieux'; Gros (Join-Path $prec 'photo.jpg') 2; $lien = Join-Path $grad 'lien'
if ($env:OS -eq 'Windows_NT') { New-Item -ItemType Junction -Path $lien -Target $prec | Out-Null } else { New-Item -ItemType SymbolicLink -Path $lien -Target $prec | Out-Null }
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

# --- Faire de la place ---
$p1 = (Api 'GET' '/api/place' $null).json; $gi = @($p1.auto | Where-Object { $_.key -eq 'gradle' })[0]; $vi = @($p1.you | Where-Object { $_.key -eq 'vbox' })[0]
T 'But chiffré : 15 % d''un disque de 128 Go' '19,2 Go' { @{ ok = ($p1.ok -and [math]::Round($p1.goal / 1GB, 1) -eq 19.2 -and [math]::Round($p1.need / 1GB, 1) -eq 9.2); actual = "$([math]::Round($p1.goal / 1GB, 1)) / $([math]::Round($p1.need / 1GB, 1))" } }
T 'Copies de travail trouvées, taille juste, lien non suivi, cochées car il manque de la place' '151 Mo' { @{ ok = ($gi -and [math]::Round($gi.bytes / 1MB) -eq 151 -and $gi.checked); actual = "$([math]::Round($gi.bytes / 1MB)) Mo coché=$($gi.checked)" } }
T 'Machine virtuelle : montrée, jamais dans la liste à enlever' 'you seulement' { @{ ok = ($vi -and [string]$vi.path -and @($p1.auto | Where-Object { $_.key -eq 'vbox' }).Count -eq 0); actual = [string]$vi.size } }
T 'Le texte dit la vérité : ce qui est coché ne suffit pas' 'pour le reste' { @{ ok = ($p1.text -match 'pour le reste, choisissez plus bas'); actual = $p1.text } }
T 'Sans confirmation : rien n''est fait' '400' { $r = Api 'POST' '/api/place' @{ keys = @('gradle') }; @{ ok = ($r.code -eq 400 -and (Test-Path (Join-Path $grad 'modules/a.jar'))); actual = "HTTP $($r.code)" } }
T 'Une demande truquée pour effacer une machine virtuelle est refusée' '400, intacte' { $r = Api 'POST' '/api/place' @{ keys = @('vbox', '..\..\Windows', 'file'); confirm = $true }; @{ ok = ($r.code -eq 400 -and (Test-Path $vm)); actual = "HTTP $($r.code)" } }
$r1 = (Api 'POST' '/api/place' @{ keys = @('gradle'); confirm = $true }).json
T 'Copies de travail enlevées, même en lecture seule' '0 fichier' { $n = @(Get-ChildItem (Join-Path $grad 'modules') -Recurse -File -ErrorAction SilentlyContinue).Count; @{ ok = ($r1.ok -and $n -eq 0); actual = "reste $n ; $($r1.results[0].text)" } }
T 'Le dossier précieux derrière le lien est intact' 'photo présente' { @{ ok = (Test-Path (Join-Path $prec 'photo.jpg')); actual = 'vérifié' } }
T 'Refaire sans nouvelle analyse : refusé' '400' { $r = Api 'POST' '/api/place' @{ keys = @('gradle'); confirm = $true }; @{ ok = ($r.code -eq 400); actual = "HTTP $($r.code)" } }
T 'Arrêt d''urgence : rien n''est enlevé' '400' { [void](Api 'GET' '/api/place' $null); [void](Api 'POST' '/api/panic' @{ on = $true }); $r = Api 'POST' '/api/place' @{ keys = @('temp'); confirm = $true }; [void](Api 'POST' '/api/panic' @{ on = $false }); @{ ok = ($r.code -eq 400); actual = "HTTP $($r.code)" } }
T 'Code partagé : une seule copie pour tous les fils' 'plus de 800 fonctions' { $n = [int](Api 'GET' '/api/health' $null).json.sharedCode; @{ ok = ($n -gt 800); actual = "$n" } }
T 'Six demandes en même temps : toutes répondent' '6 x 200' { $js = @(1..6 | ForEach-Object { $q = [Net.WebRequest]::Create("$U/api/repairs"); $q.Headers.Add('X-Stony-Token', $script:T); $q.Proxy = $null; $q.GetResponseAsync() }); $ok6 = @($js | Where-Object { [int]$_.Result.StatusCode -eq 200 }).Count; $js | ForEach-Object { $_.Result.Close() }; @{ ok = ($ok6 -eq 6); actual = "$ok6" } }
T 'État du disque rendu en chiffres par Windows : « 0 » veut dire sain, jamais une panne' 'Healthy SSD NVMe' {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$null, [ref]$null); foreach ($n in 'RdWord', 'RdDisks') { $fd = $ast.Find({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq $n }, $true); . ([scriptblock]::Create($fd.Extent.Text)) }
    function Get-CimInstance { @([pscustomobject]@{ DeviceId = '0'; FriendlyName = 'D'; SerialNumber = 'x'; Size = 1; MediaType = [uint16]4; HealthStatus = [uint16]0; BusType = [uint16]17 }, [pscustomobject]@{ DeviceId = '1'; FriendlyName = 'E'; SerialNumber = 'y'; Size = 1; MediaType = 'HDD'; HealthStatus = 'Warning'; BusType = 'SATA' }) }
    $d = @(RdDisks); $r = "$($d[0].HealthStatus) $($d[0].MediaType) $($d[0].BusType) / $($d[1].HealthStatus) $($d[1].MediaType)"; @{ ok = ($r -eq 'Healthy SSD NVMe / Warning HDD'); actual = $r } }
T 'Aucun composant .NET utilisé « par chance » (panne des fiches Word)' '0' { $o = @(& $exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'Tests/Verifier-Types.ps1') 6>&1 | ForEach-Object { [string]$_ } | Where-Object { $_ -match '^TYPE ' -and $_ -notmatch '^TYPE (ordered|(System\.)?Windows\.(Automation|Forms|UI)\.|System\.Drawing\.|Microsoft\.VisualBasic\.)' }); @{ ok = ($o.Count -eq 0); actual = "$($o.Count) $($o[0])" } }
T 'Interface : carte et 4 traductions' 'présent' { $n = ([regex]::Matches($ui, [regex]::Escape('"Faire de la place":'))).Count; @{ ok = ($ui.Contains('id="place-card"') -and $n -ge 4); actual = "traductions=$n" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1270.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
