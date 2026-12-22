# Tests 1.17.0 : sécurité en profondeur (vérifier un lien sans Internet, « J'ai peut-être été piégé », ce qui a changé côté sécurité).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1170.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1170-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

$fsec = Join-Path $tmp 'sec.json'
$sec1 = '{"av":{"name":"Microsoft Defender","enabled":true,"rtp":true,"sigAge":1,"scanAge":2},"fw":[true,true,true],"bitlocker":1,"uac":{"lua":1,"consent":5},"rdp":1,"smb1":false,"guest":false,"admin":false,"hotfixDays":20,"secureboot":1}'
$sec2 = '{"av":{"name":"Microsoft Defender","enabled":true,"rtp":false,"sigAge":1,"scanAge":2},"fw":[true,true,true],"bitlocker":1,"uac":{"lua":1,"consent":5},"rdp":0,"smb1":false,"guest":false,"admin":false,"hotfixDays":20,"secureboot":1}'
[IO.File]::WriteAllText($fsec, $sec1); $env:STONY_FAKE_SEC = $fsec
$frt = Join-Path $tmp 'remote.json'; '{"running":["AnyDesk"],"recent":["AnyDesk"]}' | Set-Content -LiteralPath $frt -Encoding UTF8; $env:STONY_FAKE_REMOTEFILE = $frt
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
$html = (Invoke-WebRequest -UseBasicParsing -Uri "$U/" -TimeoutSec 20).Content
function Lk($lnk) { (Api "POST" "/api/security/link" @{ url = $lnk }) }
$traps = @('http://paypa1-secure-login.xyz/verify', 'paypal.com.account-update.top', 'https://micros0ft-support.com', 'https://arnazon-refund.com', 'https://impots.gouv.fr.remboursement.cfd/', 'https://faceb00k.com', 'https://safaricorn.co.ke/mpesa', 'https://paypal.com@evil.example', 'http://192.168.1.20/login', 'https://booking-confirm-payment.com')
$safe = @('https://www.paypal.com/signin', 'https://www.amazon.fr/dp/123', 'https://s3.amazonaws.com/x', 'https://www.wikipedia.org', 'https://www.lemonde.fr/article', 'https://www.bbc.co.uk/news', 'https://www.google.fr/search?q=x', 'https://github.com/login', 'https://www.leboncoin.fr/compte', 'https://update.microsoft.com', 'https://steamcommunity.com/login', 'https://www.ameli.fr/assure/compte', 'https://apple-pie-recipes.com/', 'https://www.ebay.fr', 'https://mail.yahoo.com')
$tr = @(foreach ($lu in $traps) { $d = (Lk $lu).json; [pscustomobject]@{ u = $lu; lv = [string]$d.level } })
$sf = @(foreach ($lu in $safe) { $d = (Lk $lu).json; [pscustomobject]@{ u = $lu; lv = [string]$d.level } })
T "Lien : les $($traps.Count) liens piégés typiques sont jugés « très probablement piégés »" 'tous high' { $bad = @($tr | Where-Object { $_.lv -ne 'high' }); @{ ok = ($bad.Count -eq 0); actual = "$($tr.Count - $bad.Count) / $($tr.Count) ; ratés : $(($bad | ForEach-Object { $_.u + ' → ' + $_.lv }) -join ' ; ')" } }
T "Lien : les $($safe.Count) vrais sites ne sont pas accusés" 'aucun high ni medium' { $bad = @($sf | Where-Object { $_.lv -ne 'low' }); @{ ok = ($bad.Count -eq 0); actual = "$($bad.Count) : $(($bad | ForEach-Object { $_.u + ' → ' + $_.lv }) -join ' ; ')" } }
T 'Lien : le vrai site derrière le lien est affiché' 'account-update.top' { $d = (Lk 'paypal.com.account-update.top/login').json; @{ ok = ($d.domain -eq 'account-update.top' -and @($d.reasons | Where-Object id -eq 'brand').Count -eq 1); actual = "$($d.domain) ; $(@($d.reasons | ForEach-Object id) -join ',')" } }
T 'Lien : un site officiel connu est reconnu (avec le conseil de taper l''adresse)' 'PayPal' { $d = (Lk 'https://www.paypal.com/').json; @{ ok = ($d.official -eq 'PayPal' -and $d.level -eq 'low'); actual = "$($d.official) $($d.level)" } }
T 'Lien : lien raccourci → prudence (destination inconnue)' 'medium' { $d = (Lk 'https://bit.ly/3abc').json; @{ ok = ($d.level -eq 'medium' -and @($d.reasons | Where-Object id -eq 'short').Count -eq 1); actual = $d.level } }
T 'Lien : lettres déguisées (punycode) détectées' 'puny' { $d = (Lk 'https://xn--pple-43d.com').json; @{ ok = (@($d.reasons | Where-Object id -eq 'puny').Count -eq 1 -and $d.level -ne 'low'); actual = "$($d.level)" } }
T 'Lien : chaque raison est en français et en anglais' 'fr + en' { $d = (Lk 'http://paypa1-secure-login.xyz/verify').json; $bad = @($d.reasons | Where-Object { -not $_.fr -or -not $_.en }); @{ ok = (@($d.reasons).Count -ge 3 -and $bad.Count -eq 0); actual = "$(@($d.reasons).Count) raisons" } }
T 'Lien : texte qui n''est pas un lien → refusé poliment (400)' '400' { $a = Lk 'bonjour tout le monde'; $b = Lk ''; $c = Lk 'javascript:alert(1)'; @{ ok = ($a.code -eq 400 -and $b.code -eq 400 -and $c.code -eq 400); actual = "$($a.code) $($b.code) $($c.code)" } }
T 'Lien : rien n''est enregistré ni ouvert (aucune trace dans les fichiers de STONY AI)' 'aucune trace' { $hit = @(Get-ChildItem -LiteralPath $sd -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -lt 5MB } | Where-Object { [IO.File]::ReadAllText($_.FullName) -match 'paypa1-secure-login' }); @{ ok = ($hit.Count -eq 0); actual = "$($hit.Count) fichier(s)" } }
T 'Lien : le code ne fait aucune requête réseau pour vérifier' 'hors ligne' { $i = $srvTxt.IndexOf('function LinkCheck'); $j = $srvTxt.IndexOf('function ScammedPlan'); $blk = $srvTxt.Substring($i, $j - $i); @{ ok = ($blk -notmatch 'Invoke-WebRequest|Invoke-RestMethod|WebClient|HttpClient|Resolve-DnsName|Test-Connection'); actual = 'ok' } }

$sp1 = (Api 'GET' '/api/security/scammed' $null).json
T 'Piégé : 7 étapes, dans l''ordre (couper Internet d''abord)' '7, cut en premier' { $ids = @($sp1.steps | ForEach-Object id); @{ ok = ($ids.Count -eq 7 -and $ids[0] -eq 'cut' -and $ids[1] -eq 'remote' -and $ids[2] -eq 'bank'); actual = ($ids -join ',') } }
T 'Piégé : le logiciel de prise en main ouvert est signalé' 'AnyDesk' { @{ ok = (@($sp1.remote.running) -contains 'AnyDesk'); actual = (@($sp1.remote.running) -join ',') } }
T 'Piégé : les boutons ouvrent seulement des réglages ou des outils connus' 'outils connus' { $ids = @((Api 'GET' '/api/assist/tools' $null).json.items | ForEach-Object id); $tl = @($sp1.steps | Where-Object { $_.tool } | ForEach-Object tool); $miss = @($tl | Where-Object { $ids -notcontains $_ }); @{ ok = ($tl.Count -ge 3 -and $miss.Count -eq 0); actual = "$($tl -join ',') ; inconnus : $($miss -join ',')" } }
T 'Piégé : textes en français et en anglais, et rien n''est fait seul' 'fr+en, note' { $bad = @($sp1.steps | Where-Object { -not $_.fr -or -not $_.en }); @{ ok = ($bad.Count -eq 0 -and [string]$sp1.note -match 'Rien n''est fait sans vous'); actual = "$($bad.Count)" } }

$c0 = (Api 'GET' '/api/security/changes' $null).json
$s1 = (Api 'GET' '/api/security/score' $null).json; $s1b = (Api 'GET' '/api/security/score' $null).json
[IO.File]::WriteAllText($fsec, $sec2)
$s2 = (Api 'GET' '/api/security/score' $null).json
$c1 = (Api 'GET' '/api/security/changes' $null).json
T 'Changements : journal vide avant la première vérification' '0' { @{ ok = (@($c0.items).Count -eq 0 -and $c0.snapshots -eq 0); actual = "$(@($c0.items).Count) / $($c0.snapshots)" } }
T 'Changements : une vérification identique n''ajoute rien' '2 instantanés' { @{ ok = ($c1.snapshots -eq 2); actual = "$($c1.snapshots)" } }
T 'Changements : antivirus coupé → noté, et marqué « à regarder »' 'antivirus ok→crit' { $x = @($c1.items | Where-Object id -eq 'antivirus')[0]; @{ ok = ($x -and $x.from -eq 'ok' -and $x.to -eq 'crit' -and $x.worse -and $x.label -eq 'Antivirus'); actual = "$($x.from)→$($x.to) worse=$($x.worse)" } }
T 'Changements : bureau à distance activé → noté' 'rdp ok→warn' { $x = @($c1.items | Where-Object id -eq 'rdp')[0]; @{ ok = ($x -and $x.from -eq 'ok' -and $x.to -eq 'warn'); actual = "$($x.from)→$($x.to)" } }
T 'Changements : seuls les statuts sont gardés (pas de nom, pas de texte)' 'statuts' { $t = [IO.File]::ReadAllText((Join-Path $sd 'sec-history.jsonl')); @{ ok = ($t -match '"antivirus":"crit"' -and $t -notmatch 'Defender|activ'); actual = "$($t.Length) caractères" } }

T 'Interface : vérification de lien, « piégé » et journal présents' 'cartes' { @{ ok = ($html -match 'id="link-url"' -and $html -match 'id="scammed-card"' -and $html -match 'id="secchg-card"' -and $html -match 'async function linkCheck' -and $html -match 'scamLinks\(t,o\)' -and $html -match 'setTimeout\(loadSecChanges'); actual = 'ok' } }
T 'Interface : nouveaux textes traduits (es, ar, sw)' 'traduits' { $miss = @(foreach ($k in 'Lien très probablement piégé', 'Ce lien mène en réalité à :', 'Vérifier le lien', 'Voir quoi faire maintenant', 'Ce qui a changé côté sécurité', 'Lancez une analyse antivirus de Windows.') { foreach ($n in 'I18N_ES', 'I18N_AR', 'I18N_SW') { $i = $html.IndexOf("const $n={"); $j = $html.IndexOf('"' + $k + '":', $i); if ($j -lt 0 -or $j -gt $html.IndexOf('};', $i)) { "$n/$k" } } }); @{ ok = ($miss.Count -eq 0); actual = "manquants : $($miss -join ', ')" } }
T 'Code : aucune ligne de plus de 1000 caractères, aucune fonction en double' '0' { $n = @(($srvTxt -split "`n") | Where-Object { $_.Length -gt 1000 }).Count; $dup = @([regex]::Matches($srvTxt, '(?m)^\s*function (?:global:)?([A-Za-z0-9_-]+)') | ForEach-Object { $_.Groups[1].Value } | Group-Object | Where-Object { $_.Count -gt 1 -and $_.Name -notin 'ConvertFrom-Json', 'StonyAuditLine', 'Ev' }); @{ ok = ($n -eq 0 -and $dup.Count -eq 0); actual = "$n / $(@($dup | ForEach-Object Name) -join ',')" } }
T ('Version ' + $StonyVer) 'version>=1.17.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.17.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1170.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
