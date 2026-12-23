# Tests 1.24.0 : erreurs ignorées visibles, règles d'entreprise (verrouillage, plage, dossier de rapports), Mode Priorité.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-1240.ps1
param([int]$Port = 47800)
$StonyVer = [regex]::Match([IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value   # version lue dans StonyAI.ps1 (3.1.1)
# Compatibilité Windows PowerShell 5.1 (3.0.1)
function ConvertFrom-Json { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true, Position = 0)][AllowEmptyString()][AllowNull()][string]$InputObject, [int]$Depth = 1024) begin { $sbJ = [Text.StringBuilder]::new() } process { [void]$sbJ.AppendLine($InputObject) } end { $tJ = $sbJ.ToString(); if (-not $tJ.Trim()) { return }; $oJ = Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $tJ; if ($oJ -is [array]) { foreach ($xJ in $oJ) { , $xJ } } else { $oJ } } }
if ($null -eq $PSDefaultParameterValues) { $PSDefaultParameterValues = @{} }; $PSDefaultParameterValues['Get-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Add-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Set-Content:Encoding'] = 'UTF8'; $PSDefaultParameterValues['Select-String:Encoding'] = 'UTF8'
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-1240-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path $tmp | Out-Null
$env:STONY_FAKE_REMOVABLE = (Join-Path $tmp 'Usb1'); New-Item -ItemType Directory -Path $env:STONY_FAKE_REMOVABLE -Force | Out-Null
$env:STONY_LOCALAPPDATA = (Join-Path $tmp 'Local'); $env:STONY_RECYCLE_DIR = (Join-Path $tmp 'Bin'); $env:STONY_DOWNLOADS_DIR = (Join-Path $tmp 'Dl'); $env:STONY_USER_DIRS = (Join-Path $tmp 'Dl'); $env:TEMP = (Join-Path $tmp 'Temp'); $env:TMPDIR = $env:TEMP; New-Item -ItemType Directory -Path $env:TEMP, (Join-Path $tmp 'Dl') -Force | Out-Null
$env:APPDATA = $tmp; if (-not $env:USERPROFILE) { $env:USERPROFILE = $tmp }
$exe = (Get-Process -Id $PID).Path
$sp = @{ FilePath = $exe; ArgumentList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $root 'StonyAI.ps1') + '"'), '-NoBrowser', '-TestMode'); PassThru = $true }
if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) { $sp.WindowStyle = 'Hidden' }

$sd = Join-Path $tmp 'STONY AI'; New-Item -ItemType Directory -Path $sd -Force | Out-Null
$rd = Join-Path $tmp 'Rapports'; New-Item -ItemType Directory -Path $rd -Force | Out-Null; $env:STONY_REPORTS_DIR = $rd

# --- 1.23.0 : faux PC pour « Accélérer mon PC » (avant le démarrage du serveur de test) ---
$env:STONY_DESKTOP_DIR = (Join-Path $tmp 'Bureau'); New-Item -ItemType Directory -Path $env:STONY_DESKTOP_DIR -Force | Out-Null
New-Item -ItemType Directory -Path $env:STONY_DOWNLOADS_DIR -Force | Out-Null; New-Item -ItemType Directory -Path $env:STONY_RECYCLE_DIR -Force | Out-Null
$env:STONY_FAKE_APPS = '[{"id":424242,"name":"GrosEditeur","title":"Projet - GrosEditeur","responding":true,"mb":1300,"cpu":3},{"id":434343,"name":"explorer","title":"Explorateur","responding":true,"mb":900,"cpu":1},{"id":444444,"name":"PetitOutil","title":"Petit","responding":true,"mb":120,"cpu":0}]'
$env:STONY_FAKE_BOOSTRAM = '88.5'; $env:STONY_FAKE_NETQUICK = '"ok"'; $env:STONY_FAKE_UPTIMEDAYS = '5'; $env:STONY_FAKE_HOUR = '10'
$env:STONY_FAKE_ERRSCREEN = '[{"title":"Installateur","text":"","ocr":"Erreur 0x80070643 pendant l installation"},{"title":"Erreur de mise à jour","text":"Il y a eu des problèmes. Code d\u0027erreur : 0x80070005"},{"title":"Bloc-notes","text":"Voulez-vous enregistrer ?"}]'
# --- 1.24.0 : règles d'entreprise simulées (comme HKLM\SOFTWARE\Policies\STONY AI) ---
$share = Join-Path $tmp 'Partage'; New-Item -ItemType Directory -Path $share -Force | Out-Null
$env:STONY_FAKE_POLICY = (@{ MaintenanceLocked = 1; MaintenanceHoursFrom = 12; MaintenanceHoursTo = 14; ReportFolder = $share; OrganizationName = 'Société Test' } | ConvertTo-Json -Compress)
[IO.File]::WriteAllText((Join-Path $sd 'maintenance.json'), '{"enabled":false,"hoursFrom":-1,"hoursTo":-1}')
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

# --- Erreurs ignorées ---
T 'Code : plus aucun « catch » vide dans StonyAI.ps1 (analyse de la syntaxe)' '0' { $tk = $null; $pe = $null; $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$tk, [ref]$pe); $em = @($ast.FindAll({ $args[0] -is [System.Management.Automation.Language.CatchClauseAst] -and $args[0].Body.Statements.Count -eq 0 }, $true)); @{ ok = ($pe.Count -eq 0 -and $em.Count -eq 0); actual = "vides=$($em.Count) erreursSyntaxe=$($pe.Count)" } }
T 'Erreurs ignorées : fonction écrite une seule fois et donnée à tous les fils' '1 définition, 2 usages de $iss' { $n = ([regex]::Matches($srvTxt, '(?m)^\s*function StonySoft\(')).Count; $ok = ($n -eq 1 -and $srvTxt.Contains('CreateRunspacePool($issH)') -and $srvTxt.Contains('$issH = $iss.Clone()') -and $srvTxt.Contains('CreateRunspace($iss)')); @{ ok = $ok; actual = "définitions=$n" } }
# Erreur provoquée exprès : un fichier de souvenirs abîmé doit être ignoré ET compté (avant, le test dépendait du matériel).
$mfT = Join-Path $sd 'memory.json'; [IO.File]::WriteAllText($mfT, '{abime'); $null = Api 'GET' '/api/memory' $null; Remove-Item -LiteralPath $mfT -Force
$er = (Api 'GET' '/api/errors/recent' $null).json
T 'Erreurs ignorées : comptées et visibles dans /api/errors/recent (mémoire seulement)' 'ignored.total' { @{ ok = ([int]$er.ignored.total -ge 1 -and @($er.ignored.top).Count -ge 1); actual = "total=$($er.ignored.total) gardées=$($er.ignored.kept)" } }
T 'Erreurs ignorées : rien d''écrit sur le disque pour elles' 'aucun fichier soft' { $f = @(Get-ChildItem -LiteralPath $sd -Recurse -File | Where-Object { $_.Name -match 'soft' }); @{ ok = ($f.Count -eq 0); actual = "fichiers=$($f.Count)" } }
T 'Entretien : un échec d''une tâche (rappels, réparations, réseau…) est noté dans errors.log, plus caché' '13 Oops' { $n = ([regex]::Matches($srvTxt, "catch \{ Oops 'Tick/")).Count; @{ ok = ($n -eq 13); actual = "notés=$n" } }

# --- Règles d'entreprise ---
$pol = (Api 'GET' '/api/policy' $null).json.policy
T 'Entreprise : règles lues (verrou, plage 12-14, dossier, nom)' 'managed' { @{ ok = ($pol.managed -and $pol.lockMaintenance -and $pol.hoursFrom -eq 12 -and $pol.hoursTo -eq 14 -and $pol.reportFolder -eq $share -and $pol.org -eq 'Société Test'); actual = "managed=$($pol.managed) lock=$($pol.lockMaintenance) plage=$($pol.hoursFrom)-$($pol.hoursTo) org=$($pol.org)" } }
$ms = (Api 'GET' '/api/maintenance' $null).json
T 'Entreprise : entretien allumé et plage imposée même si le fichier de l''employé dit « désactivé »' 'enabled, 12-14' { @{ ok = ($ms.enabled -and $ms.managed -and $ms.lockMaintenance -and $ms.lockHours -and $ms.hoursFrom -eq 12 -and $ms.hoursTo -eq 14 -and $ms.org -eq 'Société Test'); actual = "enabled=$($ms.enabled) lockHours=$($ms.lockHours) plage=$($ms.hoursFrom)-$($ms.hoursTo)" } }
$off = Api 'POST' '/api/maintenance' @{ enabled = $false }
T 'Entreprise : l''employé ne peut pas couper l''entretien' 'refusé, toujours allumé' { @{ ok = ($off.json.ok -eq $false -and $off.json.managed -and $off.json.error -match 'géré par votre entreprise \(Société Test\)' -and $off.json.status.enabled); actual = "$($off.json.error) | enabled=$($off.json.status.enabled)" } }
$hr = Api 'POST' '/api/maintenance' @{ hoursFrom = 8; hoursTo = 17 }
T 'Entreprise : l''employé ne peut pas changer la plage' 'refusé, 12-14' { $st = (Api 'GET' '/api/maintenance' $null).json; @{ ok = ($hr.json.ok -eq $false -and $st.hoursFrom -eq 12 -and $st.hoursTo -eq 14); actual = "ok=$($hr.json.ok) plage=$($st.hoursFrom)-$($st.hoursTo)" } }
$dl = Api 'POST' '/api/maintenance' @{ enabled = $true; downloads = $true; hoursFrom = 12; hoursTo = 14 }
T 'Entreprise : les autres choix restent libres (rangement des Téléchargements)' 'ok' { @{ ok = ($dl.json.ok -and $dl.json.status.downloads); actual = "ok=$($dl.json.ok) downloads=$($dl.json.status.downloads)" } }
T 'Entreprise : refus noté dans le journal' 'Refusé' { $a = Get-Content -LiteralPath (Join-Path $sd 'audit.jsonl') -Raw; @{ ok = ($a -match '"action":"Entretien automatique","status":"Refusé"'); actual = $(if ($a -match 'Refusé') { 'présent' } else { 'absent' }) } }
# (Sous Linux, l'enregistrement chiffré des projets échoue après l'arrêt d'urgence : DPAPI n'existe que sous Windows. On vérifie donc l'effet réel.)
[void](Api 'POST' '/api/panic' @{ on = $true }); $pg = (Api 'GET' '/api/panic' $null).json; $tk1 = (Api 'POST' '/api/maintenance/tick' @{ force = $true }).json; [void](Api 'POST' '/api/panic' @{ on = $false }); $pg2 = (Api 'GET' '/api/panic' $null).json
T 'Entreprise : l''arrêt d''urgence reste possible pour l''employé' 'panic' { @{ ok = ($pg.panic -and $tk1.reason -eq 'panic' -and -not $pg2.panic); actual = "panic=$($pg.panic) tick=$($tk1.reason) levé=$(-not $pg2.panic)" } }
T 'Entreprise : copie du rapport refusée en GET' '405' { $r = Api 'GET' '/api/policy/report' $null; @{ ok = ($r.code -eq 405); actual = "code=$($r.code)" } }
$cp = (Api 'POST' '/api/policy/report' '{}').json
T 'Entreprise : rapport du mois copié dans le dossier partagé (HTML + résumé JSON)' '2 fichiers' { $mk = (Get-Date).AddMonths(-1).ToString('yyyy-MM'); $h = @(Get-ChildItem -LiteralPath $share -Filter "*-$mk.html"); $j = @(Get-ChildItem -LiteralPath $share -Filter "*-$mk.json"); @{ ok = ($cp.ok -and $h.Count -eq 1 -and $j.Count -eq 1); actual = "ok=$($cp.ok) html=$($h.Count) json=$($j.Count) $($cp.error)" } }
T 'Entreprise : résumé JSON sans nom d''utilisateur ni chemin personnel' 'champs autorisés' { $j = Get-ChildItem -LiteralPath $share -Filter '*.json' | Select-Object -First 1; $tx = [IO.File]::ReadAllText($j.FullName); $o = $tx | ConvertFrom-Json; $keys = @($o.PSObject.Properties.Name | Sort-Object) -join ','; $user = [Environment]::UserName; @{ ok = ($keys -eq 'at,cuts7d,freedMb30d,freezes7d,health,maintenance,month,pc,saturatedPct7d,saturatedPctBefore,version' -and (-not $user -or $tx -notmatch [regex]::Escape($user)) -and $tx -notmatch [regex]::Escape($tmp)); actual = $keys } }
T 'Entreprise : rapport HTML sans nom d''utilisateur' 'masqué' { $h = Get-ChildItem -LiteralPath $share -Filter '*.html' | Select-Object -First 1; $tx = [IO.File]::ReadAllText($h.FullName); $user = [Environment]::UserName; @{ ok = ($tx.Length -gt 500 -and (-not $user -or $user.Length -lt 3 -or $tx -notmatch ('\b' + [regex]::Escape($user) + '\b'))); actual = "taille=$($tx.Length)" } }
Remove-Item -LiteralPath $share -Recurse -Force
$cp2 = (Api 'POST' '/api/policy/report' '{}').json; $st2 = (Api 'GET' '/api/maintenance' $null).json
T 'Entreprise : dossier injoignable → erreur claire, notée, sans planter' 'injoignable' { @{ ok = ($cp2.ok -eq $false -and $cp2.error -match 'injoignable' -and $st2.reportLast.ok -eq $false); actual = [string]$cp2.error } }
New-Item -ItemType Directory -Path $share -Force | Out-Null
T 'Entreprise : installateur (-Verrouiller, -DossierRapports, -NomEntreprise) sans demander les droits administrateur' 'paramètres' { $tx = [IO.File]::ReadAllText((Join-Path $root 'Install-STONY-AI.ps1')); $ok = ($tx.Contains('[switch]$Verrouiller') -and $tx.Contains('[string]$DossierRapports') -and $tx.Contains('[string]$NomEntreprise') -and $tx.Contains('if ($ReglesSeulement) { Set-StonyPolicy; Stop-StonyLog; exit') -and $tx.Contains("HKLM:\SOFTWARE\Policies\STONY AI") -and $tx.Contains('IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)') -and $tx -notmatch 'Start-Process[^\n]*-Verb\s+RunAs'); @{ ok = $ok; actual = $(if ($ok) { 'présent, pas d''élévation' } else { 'manquant' }) } }
T 'Entreprise : modèles de stratégie de groupe (ADMX + ADML fr/en) valides et cohérents' 'XML + 5 valeurs' { $ad = Join-Path $root 'Entreprise'; $x = [xml][IO.File]::ReadAllText((Join-Path $ad 'STONYAI.admx')); $f = [xml][IO.File]::ReadAllText((Join-Path $ad 'fr-FR\STONYAI.adml')); $e = [xml][IO.File]::ReadAllText((Join-Path $ad 'en-US\STONYAI.adml')); $vals = @('MaintenanceLocked', 'MaintenanceHoursFrom', 'MaintenanceHoursTo', 'ReportFolder', 'OrganizationName'); $admx = [IO.File]::ReadAllText((Join-Path $ad 'STONYAI.admx')); $miss = @($vals | Where-Object { -not $admx.Contains("valueName=`"$_`"") -or -not $srvTxt.Contains($_) }); @{ ok = ($x -and $f -and $e -and $miss.Count -eq 0 -and $admx.Contains('SOFTWARE\Policies\STONY AI')); actual = "manquants=$($miss -join ',')" } }
T 'Entreprise : dossier Entreprise hors du paquet Store' 'exclu' { $b = [IO.File]::ReadAllText((Join-Path $root 'Store\Build-MSIX.ps1')); $line = ($b -split "`n" | Where-Object { $_ -match "foreach \(\`$item in 'StonyAI.ps1'" }) -join ''; @{ ok = ($line -and $line -notmatch 'Entreprise'); actual = $(if ($line -notmatch 'Entreprise') { 'exclu' } else { 'inclus' }) } }
T 'Interface : réglages gérés affichés et bloqués, bouton de copie du rapport' 'présent' { $ok = ($ui.Contains('id="maint-managed"') -and $ui.Contains('function policyReport') -and $ui.Contains("d.lockMaintenance") -and $ui.Contains("if(d.ok===false){renderMaint(d.status)")); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Traductions : nouveaux textes entreprise en anglais, espagnol, arabe, swahili' '4 langues' { $keys = "Géré par votre entreprise.", "Envoyer le rapport du mois au dossier de l’entreprise", "Le rapport du mois est copié dans le dossier de l’entreprise, sans votre nom d’utilisateur."; $miss = @(); foreach ($k in $keys) { $n = ([regex]::Matches($ui, [regex]::Escape('"' + $k + '":'))).Count; if ($n -lt 4) { $miss += "$k ($n)" } }; @{ ok = ($miss.Count -eq 0); actual = $(if ($miss.Count) { $miss -join ' ; ' } else { 'complet' }) } }
T 'Compatibilité PowerShell 5.1 (pas de ?? ?. && ||) et lignes de moins de 1000 caractères' 'ok' { $tk = $null; $pe = $null; [void][System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'StonyAI.ps1'), [ref]$tk, [ref]$pe); $bad = @($tk | Where-Object { $_.Kind -in 'QuestionQuestion', 'QuestionDot', 'AndAnd', 'OrOr', 'QuestionQuestionEquals', 'QuestionLBracket' }).Count; $long = @($srvTxt -split "`n" | Where-Object { $_.Length -gt 1000 }).Count; @{ ok = ($bad -eq 0 -and $long -eq 0); actual = "jetons=$bad longues=$long" } }
# --- Lecture d'écran : repli par reconnaissance de texte ---
$es = (Api 'GET' '/api/error/screen' $null).json
T 'Écran : fenêtre dessinée en image → texte reconnu, puis expliqué' 'ocr + 0x80070643' { $w = @($es.windows | Where-Object { $_.title -eq 'Installateur' })[0]; @{ ok = ($es.ok -and $w.ocr -and $w.text -match '0x80070643' -and @($w.found | Where-Object { $_.code -match '80070643' }).Count -ge 1); actual = "ocr=$($w.ocr) trouvés=$(@($w.found).Count)" } }
T 'Écran : reconnaissance limitée à la petite fenêtre, image jamais enregistrée, Windows PowerShell 5.1 seulement' 'code sûr' { $i = $srvTxt.IndexOf('function ErrScreenOcr'); $j = $srvTxt.IndexOf('function ErrScreenRead'); $c = $srvTxt.Substring($i, $j - $i); $ok = ($c.Contains('$rect.Width -gt 1200') -and $c.Contains('PSVersion.Major -gt 5') -and $c.Contains('$bmp.Dispose()') -and $c -notmatch '\.Save\(\s*\$?[A-Za-z]*(Path|File)|WriteAllBytes|Invoke-WebRequest|Invoke-RestMethod'); @{ ok = $ok; actual = $(if ($ok) { 'sûr' } else { 'à revoir' }) } }
# --- Mode Priorité ---
$pr0 = (Api 'GET' '/api/priority' $null).json
T 'Mode Priorité : liste sans les éléments de Windows, programmes lourds repérés' 'explorer exclu' { $names = @($pr0.candidates | ForEach-Object { $_.name }); $g = @($pr0.candidates | Where-Object { $_.name -eq 'GrosEditeur' })[0]; @{ ok = (-not $pr0.active -and $names -notcontains 'explorer' -and $names -contains 'PetitOutil' -and $g.heavy); actual = ($names -join ',') } }
$nc = (Api 'POST' '/api/priority/start' @{ pid = 444444; lower = @(424242) }).json
T 'Mode Priorité : rien sans confirmation' 'refusé' { @{ ok = ($nc.ok -eq $false -and $nc.error -match 'Confirmation manquante'); actual = [string]$nc.error } }
$pt = (Api 'POST' '/api/priority/start' @{ pid = 434343; lower = @(); confirm = $true }).json
T 'Mode Priorité : un élément de Windows ne peut pas être choisi' 'refusé' { @{ ok = ($pt.ok -eq $false -and $pt.error -match 'Refusé'); actual = [string]$pt.error } }
T 'Mode Priorité : refusé en GET' '405' { $r = Api 'GET' '/api/priority/start' $null; @{ ok = ($r.code -eq 405); actual = "code=$($r.code)" } }
$ps = (Api 'POST' '/api/priority/start' @{ pid = 444444; lower = @(424242, 434343); hours = 9; confirm = $true }).json
T 'Mode Priorité : activé, programme lourd ralenti, élément de Windows jamais touché, durée plafonnée' '1 ralenti, ≤ 4 h' { $h = ([datetime]$ps.status.until - [datetime]$ps.status.since).TotalHours; @{ ok = ($ps.ok -and $ps.status.active -and $ps.status.target.name -eq 'PetitOutil' -and @($ps.status.lowered).Count -eq 1 -and $ps.status.lowered[0].name -eq 'GrosEditeur' -and [math]::Round($h) -eq 2); actual = "$($ps.message) | durée=$([math]::Round($h,1)) h" } }
T 'Mode Priorité : état gardé pour être remis comme avant même après un plantage' 'priority.json' { $f = Join-Path $sd 'priority.json'; $j = $(if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } else { $null }); @{ ok = ($j -and $j.active -and @($j.target.procs).Count -eq 1 -and @($j.lowered[0].procs).Count -eq 1); actual = $(if ($j) { "cible=$($j.target.name) processus=$(@($j.target.procs).Count)" } else { 'absent' }) } }
$sp1 = (Api 'POST' '/api/priority/stop' '{}').json; $pr1 = (Api 'GET' '/api/priority' $null).json
T 'Mode Priorité : arrêt → les 2 programmes remis comme avant' 'restored=2' { @{ ok = ($sp1.ok -and $sp1.restored -eq 2 -and -not $pr1.active -and -not (Test-Path (Join-Path $sd 'priority.json'))); actual = [string]$sp1.message } }
[void](Api 'POST' '/api/priority/start' @{ pid = 444444; lower = @(424242); confirm = $true }); [void](Api 'POST' '/api/panic' @{ on = $true }); $pr2 = (Api 'GET' '/api/priority' $null).json; [void](Api 'POST' '/api/panic' @{ on = $false })
T 'Mode Priorité : l''arrêt d''urgence remet tout comme avant' 'inactif' { @{ ok = (-not $pr2.active); actual = "actif=$($pr2.active)" } }
T 'Mode Priorité : jamais « Haute » ni « Temps réel », jamais de fermeture' 'code sûr' { $i = $srvTxt.IndexOf('function PrioGet'); $j = $srvTxt.IndexOf('function PrioTick'); $k = $srvTxt.IndexOf("`n    }", $j); $code = $srvTxt.Substring($i, $k - $i); $ok = ($code -notmatch "'High'|RealTime|Stop-Process|\.Kill\(|CloseMainWindow|Suspend"); @{ ok = $ok; actual = $(if ($ok) { 'sûr' } else { 'interdit trouvé' }) } }
T 'Mode Priorité : vérifié chaque minute (durée, programme fermé, redémarrage de STONY AI)' 'PrioTick' { $ok = ($srvTxt.Contains("try { `$pt = PrioTick;") -and $srvTxt.Contains("PrioStop 'durée écoulée'") -and $srvTxt.Contains("PrioStop 'programme choisi fermé'") -and $srvTxt.Contains("PrioStop 'STONY AI a redémarré'")); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
# Essai sur de VRAIS processus (pas la simulation) : deux programmes « sleep » dont un déjà réglé par quelqu'un d'autre.
T 'Mode Priorité : vrais processus — tout le programme ralenti, réglage étranger respecté, remis comme avant' 'BelowNormal puis Normal' {
    $i = $srvTxt.IndexOf('    function PrioProcs('); $j = $srvTxt.IndexOf('    function PrioLoad')
    $ps = @(1..3 | ForEach-Object { if ($env:OS -eq 'Windows_NT') { Start-Process ping -ArgumentList '-n', '60', '127.0.0.1' -PassThru -WindowStyle Hidden } else { Start-Process sleep -ArgumentList '60' -PassThru } }); Start-Sleep -Milliseconds 300
    try {
        $nm = $ps[0].ProcessName; foreach ($q in $ps) { $q.PriorityClass = 'Normal' }; $ps[2].PriorityClass = 'Idle'
        $code = 'function FixFake($n) { $null }; function StonySoft($k, $e) { }; function AppsStonyPids { @($PID) }; ' + $srvTxt.Substring($i, $j - $i)
        $out = & ([scriptblock]::Create($code + '; param()'.Substring(0, 0) + '; $d = @(PrioApply $args[0] "BelowNormal"); $m = @($args[1] | ForEach-Object { [string](Get-Process -Id $_).PriorityClass }); $json = ($d | ConvertTo-Json -Depth 4) | ConvertFrom-Json; $b = @($json | Where-Object { PrioSwap $_ "BelowNormal" "Normal" }).Count; $f = @($args[1] | ForEach-Object { [string](Get-Process -Id $_).PriorityClass }); ($m -join ",") + " | " + $b + " | " + ($f -join ",")')) $nm @($ps | ForEach-Object { $_.Id })
        @{ ok = ($out -match '^BelowNormal,BelowNormal,Idle \| \d+ \| Normal,Normal,Idle$'); actual = [string]$out }
    } finally { $ps | ForEach-Object { try { $_.Kill() } catch { Write-Verbose $_.Exception.Message } } } }
T 'Interface : carte « Mode Priorité » et confirmation' 'présent' { $ok = ($ui.Contains('id="prio-card"') -and $ui.Contains('function prioStart') -and $ui.Contains("confirm(tS('Donner la priorité à ce programme :')")); @{ ok = $ok; actual = $(if ($ok) { 'présent' } else { 'manquant' }) } }
T 'Traductions : Mode Priorité en 4 langues' 'complet' { $keys = 'Mode Priorité', 'Activer le Mode Priorité', 'Arrêter le Mode Priorité', 'Je travaille sur :'; $miss = @(); foreach ($k in $keys) { $n = ([regex]::Matches($ui, [regex]::Escape('"' + $k + '":'))).Count; if ($n -lt 4) { $miss += "$k ($n)" } }; @{ ok = ($miss.Count -eq 0); actual = $(if ($miss.Count) { $miss -join ' ; ' } else { 'complet' }) } }
T 'Rapport : créé même si le matériel est illisible ; la partie manquante est nommée' 'fichier + unreadable' { $r = Api 'POST' '/api/report' '{}'; $f = @(Get-ChildItem (Join-Path $sd 'reports') -Filter *.json -ErrorAction SilentlyContinue).Count; $dv = Api 'GET' '/api/device' $null; $mi = @($r.json.unreadable) -contains 'matériel'; @{ ok = ($r.code -eq 200 -and $f -ge 1 -and @($r.json.checks).Count -gt 0 -and $mi -eq ($dv.code -ne 200)); actual = "code=$($r.code) fichier=$f matérielIllisible=$mi" } }
T ('Version ' + $StonyVer) 'version>=1.24.0' { $r = (Api 'GET' '/api/health' $null).json; @{ ok = ([version]$r.version -ge [version]'1.24.0'); actual = "version=$($r.version)" } }

Api 'GET' '/api/quit' $null | Out-Null; Start-Sleep -Seconds 1; try { $srv.Kill() } catch {}
$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-1240.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
