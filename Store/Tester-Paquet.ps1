# STONY AI — tester le paquet Store sur VOTRE PC, avant (ou pendant) la vérification de Microsoft.
#
# Ce que fait ce script, dans l'ordre :
#   1. prend le paquet .msix fabriqué par Build-MSIX.ps1 (dossier STONY-AI-Store du Bureau) ;
#   2. en fait une COPIE signée avec un certificat de test créé sur votre PC (le vrai paquet envoyé au Store n'est pas modifié) ;
#   3. si vous ajoutez -Wack : lance le test officiel de Microsoft (Windows App Certification Kit) sur cette copie ;
#   4. installe la copie comme le ferait le Store, lance STONY AI et vérifie qu'il répond.
#
# À lancer dans PowerShell OUVERT EN ADMINISTRATEUR (clic droit sur PowerShell > Exécuter en tant qu'administrateur) :
#   powershell -ExecutionPolicy Bypass -File .\Tester-Paquet.ps1            (installer et lancer)
#   powershell -ExecutionPolicy Bypass -File .\Tester-Paquet.ps1 -Wack      (+ test officiel de Microsoft)
#   powershell -ExecutionPolicy Bypass -File .\Tester-Paquet.ps1 -Remove    (tout enlever après le test)
#
# Rien n'est envoyé sur Internet, sauf si l'outil signtool doit être téléchargé (paquet officiel Microsoft sur nuget.org,
# déjà présent si Build-MSIX.ps1 l'a téléchargé). Le certificat de test sert uniquement sur ce PC et est supprimé par -Remove.
param(
    [string]$Msix,
    [switch]$Wack,
    [switch]$Remove,
    [string]$BuildToolsVersion = '10.0.26100.7175'
)
$ErrorActionPreference = 'Stop'
$CertName = 'STONY AI test local'
function Step([string]$t) { Write-Host ''; Write-Host "==> $t" -ForegroundColor Cyan }
function Ok([string]$t) { Write-Host "    OK  $t" -ForegroundColor Green }
function Warn([string]$t) { Write-Host "    !!  $t" -ForegroundColor Yellow }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { throw 'Ouvrez PowerShell en administrateur (clic droit > Exécuter en tant qu''administrateur), puis relancez ce script.' }

$outDir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'STONY-AI-Store'

# --- Nettoyage après le test ---------------------------------------------------------------------------------------
if ($Remove) {
    Step 'Suppression de la version de test'
    foreach ($p in @(Get-AppxPackage -Name 'ELIESTONE.STONYAI' -ErrorAction SilentlyContinue)) {
        if ([string]$p.SignatureKind -eq 'Store') { Warn 'La version installée vient du Microsoft Store : elle n''est pas touchée.'; continue }
        Remove-AppxPackage -Package $p.PackageFullName; Ok "Version de test désinstallée ($($p.Version))."
    }
    foreach ($store in 'Cert:\LocalMachine\TrustedPeople', 'Cert:\CurrentUser\My') {
        foreach ($c in @(Get-ChildItem -Path $store | Where-Object { $_.FriendlyName -eq $CertName })) { Remove-Item -LiteralPath $c.PSPath; Ok "Certificat de test retiré de $store." }
    }
    Get-ChildItem -LiteralPath $outDir -Filter '*_TEST-LOCAL.msix' -ErrorAction SilentlyContinue | Remove-Item -Force
    Write-Host ''; Write-Host 'Nettoyage terminé. Vos réglages STONY AI (dossier AppData\Roaming\STONY AI) sont conservés.' -ForegroundColor Green
    return
}

# --- 1. Le paquet ---------------------------------------------------------------------------------------------------
Step 'Paquet à tester'
if (-not $Msix) {
    $Msix = Get-ChildItem -LiteralPath $outDir -Filter 'STONY-AI_*.msix' -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '_TEST-LOCAL' } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $Msix -or -not (Test-Path -LiteralPath $Msix)) { throw "Aucun paquet .msix trouvé dans $outDir : lancez d'abord Build-MSIX.ps1." }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($Msix)
try { $entry = $zip.GetEntry('AppxManifest.xml'); $sr = [IO.StreamReader]::new($entry.Open()); [xml]$man = $sr.ReadToEnd(); $sr.Close() } finally { $zip.Dispose() }
$pub = [string]$man.Package.Identity.Publisher; $idName = [string]$man.Package.Identity.Name; $ver = [string]$man.Package.Identity.Version
Ok "$([IO.Path]::GetFileName($Msix)) : $idName $ver"

# --- 2. Outil de signature (signtool, officiel Microsoft) ------------------------------------------------------------
Step 'Outil de signature'
$st = $null
$kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
if (Test-Path -LiteralPath $kits) { $st = Get-ChildItem -LiteralPath $kits -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match '\\x64\\' } | Sort-Object FullName -Descending | Select-Object -First 1 }
if (-not $st) {
    $cache = Join-Path $env:LOCALAPPDATA "STONY-AI-BuildTools\$BuildToolsVersion"
    $st = Get-ChildItem -LiteralPath $cache -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match '\\x64\\' } | Select-Object -First 1
    if (-not $st) {
        Write-Host "    Téléchargement de Microsoft.Windows.SDK.BuildTools $BuildToolsVersion (officiel Microsoft, une seule fois)…"
        New-Item -ItemType Directory -Path $cache -Force | Out-Null
        $nup = Join-Path $cache 'buildtools.zip'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing -Uri "https://www.nuget.org/api/v2/package/Microsoft.Windows.SDK.BuildTools/$BuildToolsVersion" -OutFile $nup
        Expand-Archive -LiteralPath $nup -DestinationPath $cache -Force
        $st = Get-ChildItem -LiteralPath $cache -Recurse -Filter signtool.exe | Where-Object { $_.FullName -match '\\x64\\' } | Select-Object -First 1
    }
}
if (-not $st) { throw 'signtool.exe introuvable.' }
$sig = Get-AuthenticodeSignature -FilePath $st.FullName
if ($sig.Status -ne 'Valid' -or [string]$sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { throw 'signtool.exe n''est pas signé par Microsoft : arrêt par sécurité.' }
Ok $st.FullName

# --- 3. Certificat de test (au même nom d'éditeur que le paquet) ------------------------------------------------------
Step 'Certificat de test'
$cert = Get-ChildItem -Path 'Cert:\CurrentUser\My' | Where-Object { $_.FriendlyName -eq $CertName -and $_.Subject -eq $pub -and $_.NotAfter -gt (Get-Date).AddDays(1) } | Select-Object -First 1
if (-not $cert) {
    $cert = New-SelfSignedCertificate -Type Custom -Subject $pub -KeyUsage DigitalSignature -FriendlyName $CertName -CertStoreLocation 'Cert:\CurrentUser\My' `
        -NotAfter (Get-Date).AddMonths(3) -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
}
$cer = Join-Path $env:TEMP 'stony-test.cer'; Export-Certificate -Cert $cert -FilePath $cer | Out-Null
if (-not (Get-ChildItem -Path 'Cert:\LocalMachine\TrustedPeople' | Where-Object { $_.Thumbprint -eq $cert.Thumbprint })) {
    Import-Certificate -FilePath $cer -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople' | Out-Null
}
Remove-Item -LiteralPath $cer -Force
Ok "Certificat « $CertName » prêt (valable 3 mois, uniquement sur ce PC)."

# --- 4. Copie signée ----------------------------------------------------------------------------------------------
Step 'Copie signée du paquet'
$test = Join-Path ([IO.Path]::GetDirectoryName($Msix)) ([IO.Path]::GetFileNameWithoutExtension($Msix) + '_TEST-LOCAL.msix')
Copy-Item -LiteralPath $Msix -Destination $test -Force
& $st.FullName sign /fd SHA256 /sha1 $cert.Thumbprint /s My $test | Out-Host
if ($LASTEXITCODE) { throw 'La signature de test a échoué : lisez les messages ci-dessus.' }
Ok ([IO.Path]::GetFileName($test))

# Une ancienne version de test doit être enlevée avant ; la version du Store n'est jamais touchée.
foreach ($p in @(Get-AppxPackage -Name $idName -ErrorAction SilentlyContinue)) {
    if ([string]$p.SignatureKind -eq 'Store') { throw 'STONY AI est déjà installé depuis le Microsoft Store : rien à tester ici (désinstallez-le d''abord si vous voulez tester ce paquet).' }
    Remove-AppxPackage -Package $p.PackageFullName
}

# --- 5. Test officiel de Microsoft (facultatif) -----------------------------------------------------------------------
if ($Wack) {
    Step 'Test officiel de Microsoft (Windows App Certification Kit)'
    $appcert = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\App Certification Kit\appcert.exe'
    if (-not (Test-Path -LiteralPath $appcert)) {
        Warn 'Le Windows App Certification Kit n''est pas installé sur ce PC.'
        Write-Host '    1. Ouvrez https://developer.microsoft.com/windows/downloads/windows-sdk/ et téléchargez l''installateur (« Download the installer »).'
        Write-Host '    2. Pendant l''installation, décochez tout SAUF « Windows App Certification Kit ».'
        Write-Host '    3. Relancez ce script avec -Wack.'
    } else {
        $report = Join-Path $outDir ('WACK-rapport-' + (Get-Date -Format 'yyyyMMdd-HHmm') + '.xml')
        & $appcert reset | Out-Null
        Write-Host '    Test en cours (5 à 15 minutes ; des fenêtres peuvent s''ouvrir et se fermer seules)…'
        & $appcert test -appxpackagepath $test -reportoutputpath $report | Out-Host
        if (Test-Path -LiteralPath $report) {
            [xml]$x = Get-Content -LiteralPath $report -Raw
            $overall = [string]$x.REPORT.OVERALL_RESULT
            Write-Host ''
            if ($overall -eq 'PASS') { Write-Host "    RÉSULTAT GLOBAL : RÉUSSI" -ForegroundColor Green }
            else { Write-Host "    RÉSULTAT GLOBAL : $overall" -ForegroundColor Yellow }
            foreach ($t in @($x.SelectNodes('//TEST'))) {
                $res = ([string]$t.RESULT).Trim(); if (-not $res) { $res = [string]$t.GetAttribute('RESULT') }
                if ($res -and $res -notmatch '^(PASS|NOT ?RUN)$') { Write-Host ("    - " + $t.GetAttribute('NAME') + " : " + $res) -ForegroundColor Yellow }
            }
            Write-Host "    Rapport complet : $report"
        } else { Warn 'Le test n''a pas produit de rapport.' }
    }
}

# --- 6. Installation et lancement ---------------------------------------------------------------------------------
Step 'Installation de la copie de test'
foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'StonyAI\.ps1' })) {
    Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue   # seulement les copies de STONY AI déjà ouvertes
}
Add-AppxPackage -Path $test
$pkg = Get-AppxPackage -Name $idName | Select-Object -First 1
Ok "Installé : $($pkg.PackageFullName)"

Step 'Lancement de STONY AI (version Store de test)'
Remove-Item -LiteralPath (Join-Path $env:APPDATA 'STONY AI\active.port') -ErrorAction SilentlyContinue
Start-Process ("shell:AppsFolder\" + $pkg.PackageFamilyName + '!StonyAI')
$health = $null
for ($i = 0; $i -lt 60 -and -not $health; $i++) {
    Start-Sleep -Seconds 2
    try {
        $port = [int](Get-Content -LiteralPath (Join-Path $env:APPDATA 'STONY AI\active.port') -Raw -ErrorAction Stop)
        $page = [string](Invoke-WebRequest -UseBasicParsing -Uri "http://127.0.0.1:$port/" -TimeoutSec 3).Content
        $tok = ''; try { $tok = ([IO.File]::ReadAllText((Join-Path $env:APPDATA 'STONY AI\session.token'))).Trim() } catch { Write-Verbose ('Tester-Paquet 1 : ' + $_.Exception.Message) }   # 1.5.0 : plus de jeton dans la page
        if (-not $tok) { $tok = [regex]::Match($page, 'const TOKEN="([a-f0-9]+)"').Groups[1].Value }
        $health = Invoke-RestMethod -Uri "http://127.0.0.1:$port/api/health" -Headers @{ 'X-Stony-Token' = $tok } -TimeoutSec 5
    } catch { Write-Verbose ('Tester-Paquet 2 : ' + $_.Exception.Message) }
}
Write-Host ''
if ($health) {
    Ok "STONY AI répond : version $($health.version), édition Store = $($health.packaged)."
    if ($health.packaged -ne $true) { Warn 'L''app ne se reconnaît pas comme édition Store : vérifiez qu''une ancienne copie classique n''a pas répondu à sa place.' }
    Write-Host ''
    Write-Host 'À vérifier maintenant dans la fenêtre STONY AI :' -ForegroundColor Cyan
    Write-Host '  1. Paramètres > Contrôle complet > Lancer : le bloc Installation doit dire « Édition Microsoft Store ».'
    Write-Host '  2. Une réparation avec accord Windows (ex. Réparer la connexion Internet ou Vider le cache DNS) : la fenêtre UAC apparaît, puis le résultat s''affiche.'
    Write-Host '  3. Paramètres Windows > Applications > Démarrage : STONY AI est présent (désactivé par défaut).'
    Write-Host ''
    Write-Host 'Quand c''est fini : relancez ce script avec -Remove pour tout enlever.' -ForegroundColor Cyan
} else {
    Warn 'STONY AI n''a pas répondu en 2 minutes.'
    $log = Join-Path $env:APPDATA 'STONY AI\startup-error.log'
    if (Test-Path -LiteralPath $log) { Write-Host '    Dernières lignes du journal de démarrage :'; Get-Content -LiteralPath $log -Tail 5 | ForEach-Object { Write-Host "      $_" } }
    Write-Host '    Envoyez une capture de cette fenêtre : c''est exactement ce que le testeur de Microsoft verrait.'
}
