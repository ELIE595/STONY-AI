# STONY AI — fabrique le paquet MSIX à envoyer au Microsoft Store (édition Store).
# À lancer sur votre PC Windows, depuis le dossier Store du paquet STONY AI :
#   powershell -ExecutionPolicy Bypass -File .\Build-MSIX.ps1 -IdentityName "12345Elie.STONYAI" -Publisher "CN=XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX" -PublisherDisplayName "Elie Stone"
# Les 3 valeurs se copient dans Partner Center > votre app > Identité du produit (Product identity).
# Résultat : un fichier STONY-AI_<version>_x64.msix sur votre Bureau, dossier STONY-AI-Store. Il n'a pas besoin d'être signé :
# le Microsoft Store le signe lui-même après validation.
param(
    [Parameter(Mandatory = $true)][string]$IdentityName,
    [Parameter(Mandatory = $true)][string]$Publisher,
    [Parameter(Mandatory = $true)][string]$PublisherDisplayName,
    [ValidateSet('x64', 'x86', 'arm64', 'neutral')][string]$Architecture = 'x64',   # 1.23.0 : x86 pour les vieux PC fixes en Windows 32 bits (paquet à ajouter à côté du x64)
    [string]$OutDir = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'STONY-AI-Store'),
    [string]$BuildToolsVersion = '10.0.26100.7175'
)
$ErrorActionPreference = 'Stop'
function Step([string]$t) { Write-Host ''; Write-Host "==> $t" -ForegroundColor Cyan }

# 1. Vérifications
Step 'Vérification des informations Partner Center'
if ($IdentityName -notmatch '^[A-Za-z0-9][A-Za-z0-9.\-]{2,49}$') { throw "IdentityName invalide : copiez exactement « Package/Identity/Name » depuis Partner Center." }
if ($Publisher -notmatch '^CN=') { throw "Publisher invalide : il commence par CN= (copiez « Package/Identity/Publisher » depuis Partner Center)." }
if (-not $PublisherDisplayName.Trim()) { throw 'PublisherDisplayName vide.' }
$here = $PSScriptRoot; $root = Split-Path $here -Parent
$srv = Join-Path $root 'StonyAI.ps1'
if (-not (Test-Path -LiteralPath $srv)) { throw "StonyAI.ps1 introuvable à côté du dossier Store ($root)." }
$ver = [regex]::Match([IO.File]::ReadAllText($srv), "\`$AppVersion = '(\d+\.\d+\.\d+)'").Groups[1].Value
if (-not $ver) { throw 'Version de STONY AI illisible.' }
$pkgVer = "$ver.0"   # le Store exige une 4e partie à 0
$e1 = $null; [void][Management.Automation.Language.Parser]::ParseFile($srv, [ref]$null, [ref]$e1)
if ($e1.Count) { throw "StonyAI.ps1 contient $($e1.Count) erreur(s) de syntaxe : paquet non fabriqué." }
$rep = Join-Path $root 'StonyRepair.ps1'; if (-not (Test-Path -LiteralPath $rep)) { throw "StonyRepair.ps1 introuvable à côté du dossier Store ($root)." }
$e2 = $null; [void][Management.Automation.Language.Parser]::ParseFile($rep, [ref]$null, [ref]$e2)
if ($e2.Count) { throw "StonyRepair.ps1 contient $($e2.Count) erreur(s) de syntaxe : paquet non fabriqué." }
Write-Host "STONY AI $ver -> paquet $pkgVer ($Architecture)"

# 2. Dossier du paquet : uniquement ce qui sert à l'app (pas d'installateur, pas de tests)
Step 'Préparation des fichiers'
$stage = Join-Path $OutDir 'paquet'
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Path $stage -Force | Out-Null
foreach ($item in 'StonyAI.ps1', 'StonyRepair.ps1', 'ui', 'assets', 'kb', 'Catalog') { $src = Join-Path $root $item; if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination $stage -Recurse -Force } }
# 1.23.0 : le paquet ne garde que ce que l'application utilise. La documentation (README, docs : FAQ, liste de publication, audits…),
# le générateur du catalogue, les notes LISEZ-MOI et le jeu d'évaluation de l'IA ne servent pas à l'application et contenaient du texte
# (« powershell », « cmd », « reg »…) signalé par le kit de certification (« Blocked executables »). Ils restent dans le zip.
foreach ($drop in 'Catalog\Generate-BackgroundTaskCatalog.ps1', 'Catalog\LISEZ-MOI.md', 'kb\LISEZ-MOI.md', 'kb\ai-eval.json') { $dp = Join-Path $stage $drop; if (Test-Path -LiteralPath $dp) { Remove-Item -LiteralPath $dp -Force } }
New-Item -ItemType Directory -Path (Join-Path $stage 'Assets') -Force | Out-Null
Copy-Item -Path (Join-Path $here 'Assets\*') -Destination (Join-Path $stage 'Assets') -Force
Get-ChildItem -LiteralPath $stage -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

# 3. Lanceurs .exe, compilés avec le compilateur C# fourni avec Windows (.NET Framework 4)
Step 'Compilation des lanceurs'
$csc = @((Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'), (Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe')) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $csc) { throw 'Compilateur csc.exe de .NET Framework 4 introuvable (normalement présent sur Windows 10 et 11).' }
$ico = Join-Path $root 'assets\stony-logo.ico'; $cs = Join-Path $here 'Launcher\StonyLauncher.cs'
# 1.22.0 : manifeste propre (identité STONY AI, écran haute résolution PerMonitorV2, sans droits administrateur) et fiche du fichier
# (nom, éditeur, version = celle de StonyAI.ps1) au lieu des valeurs par défaut du compilateur (« MyApplication.app 1.0.0.0 »).
$man = Join-Path $here 'Launcher\StonyLauncher.manifest'; $info = Join-Path ([IO.Path]::GetTempPath()) ('StonyAssemblyInfo-' + [guid]::NewGuid().ToString('N') + '.cs')
[IO.File]::WriteAllText($info, ("using System.Reflection;`n[assembly: AssemblyTitle(`"STONY AI`")]`n[assembly: AssemblyProduct(`"STONY AI`")]`n[assembly: AssemblyCompany(`"Elie Stone`")]`n[assembly: AssemblyCopyright(`"Elie Stone`")]`n[assembly: AssemblyVersion(`"$ver.0`")]`n[assembly: AssemblyFileVersion(`"$ver.0`")]`n"), [Text.UTF8Encoding]::new($false))
& $csc /nologo /target:winexe /optimize+ /platform:anycpu /r:System.Windows.Forms.dll /r:System.Core.dll "/win32icon:$ico" "/win32manifest:$man" "/out:$(Join-Path $stage 'StonyLauncher.exe')" $cs $info
if ($LASTEXITCODE) { throw 'Compilation de StonyLauncher.exe impossible.' }
& $csc /nologo /target:winexe /optimize+ /platform:anycpu /r:System.Windows.Forms.dll /r:System.Core.dll /define:SILENT "/win32icon:$ico" "/win32manifest:$man" "/out:$(Join-Path $stage 'StonyStartup.exe')" $cs $info
if ($LASTEXITCODE) { throw 'Compilation de StonyStartup.exe impossible.' }
Remove-Item -LiteralPath $info -Force -ErrorAction SilentlyContinue

# 4. Manifeste
Step 'Manifeste du paquet'
$x = [Security.SecurityElement]
$m = [IO.File]::ReadAllText((Join-Path $here 'AppxManifest.template.xml'))
$m = $m.Replace('{IDENTITY_NAME}', $x::Escape($IdentityName)).Replace('{PUBLISHER}', $x::Escape($Publisher)).Replace('{PUBLISHER_DISPLAY_NAME}', $x::Escape($PublisherDisplayName)).Replace('{VERSION}', $pkgVer)
$m = $m.Replace('ProcessorArchitecture="neutral"', "ProcessorArchitecture=`"$Architecture`"")
[IO.File]::WriteAllText((Join-Path $stage 'AppxManifest.xml'), $m, [Text.UTF8Encoding]::new($false))
[void]([xml]$m)   # vérifie que le XML est bien formé

# 5. MakeAppx : celui du SDK Windows s'il est installé, sinon le paquet officiel Microsoft.Windows.SDK.BuildTools (NuGet)
Step 'Recherche de MakeAppx'
$mk = $null
$kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
if (Test-Path -LiteralPath $kits) { $mk = Get-ChildItem -LiteralPath $kits -Recurse -Filter makeappx.exe -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match '\\x64\\' } | Sort-Object FullName -Descending | Select-Object -First 1 }
if (-not $mk) {
    $cache = Join-Path $env:LOCALAPPDATA "STONY-AI-BuildTools\$BuildToolsVersion"
    $mk = Get-ChildItem -LiteralPath $cache -Recurse -Filter makeappx.exe -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match '\\x64\\' } | Select-Object -First 1
    if (-not $mk) {
        Write-Host "Téléchargement de Microsoft.Windows.SDK.BuildTools $BuildToolsVersion (outil officiel Microsoft, une seule fois)…"
        New-Item -ItemType Directory -Path $cache -Force | Out-Null
        $nup = Join-Path $cache 'buildtools.zip'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing -Uri "https://www.nuget.org/api/v2/package/Microsoft.Windows.SDK.BuildTools/$BuildToolsVersion" -OutFile $nup
        Expand-Archive -LiteralPath $nup -DestinationPath $cache -Force
        $mk = Get-ChildItem -LiteralPath $cache -Recurse -Filter makeappx.exe | Where-Object { $_.FullName -match '\\x64\\' } | Select-Object -First 1
        if ($mk) { $s2 = Get-AuthenticodeSignature -FilePath $mk.FullName; if ($s2.Status -ne 'Valid' -or [string]$s2.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { throw "makeappx.exe téléchargé n'est pas signé par Microsoft : arrêt par sécurité." } }
    }
}
if (-not $mk) { throw 'MakeAppx introuvable. Installez le « SDK Windows » (gratuit) puis relancez.' }
Write-Host "MakeAppx : $($mk.FullName)"

# 6. Paquet
Step 'Fabrication du paquet MSIX'
$out = Join-Path $OutDir "STONY-AI_$($pkgVer)_$Architecture.msix"
& $mk.FullName pack /o /h SHA256 /d $stage /p $out
if ($LASTEXITCODE -or -not (Test-Path -LiteralPath $out)) { throw 'MakeAppx a échoué : lisez les messages ci-dessus.' }
$mb = [math]::Round((Get-Item -LiteralPath $out).Length / 1MB, 1)
Write-Host ''
Write-Host "Paquet prêt : $out ($mb Mo)" -ForegroundColor Green
Write-Host 'Étape suivante : Partner Center > votre app > Soumission > Paquets > déposez ce fichier .msix.'
Write-Host 'Le Store le signe lui-même après validation : aucun certificat n''est nécessaire.'
