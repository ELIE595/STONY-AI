# STONY AI — signature de code des fichiers publiés (1.5.0)
#
# À quoi ça sert : Windows (et Smart App Control) fait davantage confiance à un script signé par un éditeur identifié.
# Sans certificat, ce script ne fait rien et le dit : STONY AI fonctionne quand même.
#
# Utilisation (sur un PC Windows) :
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\Outils\Signer-STONY-AI.ps1 -PfxPath C:\chemin\certificat.pfx
#   (le mot de passe du certificat est demandé, jamais écrit dans un fichier)
# ou, avec un certificat déjà installé dans Windows :
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\Outils\Signer-STONY-AI.ps1 -Thumbprint <empreinte>
# Sur GitHub, la chaîne automatique passe le certificat par des secrets (SIGN_PFX_BASE64, SIGN_PFX_PASSWORD).
param(
    [string]$PfxPath,
    [securestring]$PfxPassword,
    [string]$Thumbprint,
    [string]$Root = (Split-Path $PSScriptRoot -Parent),
    [string]$TimestampServer = 'http://timestamp.digicert.com'
)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { Write-Host 'La signature de code se fait sous Windows.'; exit 0 }

$cert = $null
if ($Thumbprint) {
    $cert = Get-ChildItem -Path Cert:\CurrentUser\My, Cert:\LocalMachine\My -CodeSigningCert -ErrorAction SilentlyContinue | Where-Object { $_.Thumbprint -eq $Thumbprint } | Select-Object -First 1
} elseif ($PfxPath) {
    if (-not (Test-Path -LiteralPath $PfxPath)) { throw "Certificat introuvable : $PfxPath" }
    if (-not $PfxPassword) { $PfxPassword = Read-Host 'Mot de passe du certificat' -AsSecureString }
    $cert = [Security.Cryptography.X509Certificates.X509Certificate2]::new((Resolve-Path -LiteralPath $PfxPath).Path, $PfxPassword, [Security.Cryptography.X509Certificates.X509KeyStorageFlags]::Exportable)
}
if (-not $cert) { Write-Host 'Aucun certificat de signature fourni : rien n''est signé. STONY AI fonctionne quand même ; Smart App Control peut le bloquer.' -ForegroundColor Yellow; exit 0 }
if (-not $cert.HasPrivateKey) { throw 'Ce certificat n''a pas de clé privée : il ne peut pas signer.' }

# Liste fermée des fichiers à signer : les scripts exécutés par STONY AI et son installateur.
$files = @('StonyAI.ps1', 'StonyRepair.ps1', 'Install-STONY-AI.ps1', 'Uninstall-STONY-AI.ps1', 'Ouvrir-STONY-AI.vbs', 'Lancer-STONY-AI-silencieux.vbs') | ForEach-Object { Join-Path $Root $_ } | Where-Object { Test-Path -LiteralPath $_ }
$bad = 0
foreach ($f in $files) {
    $r = Set-AuthenticodeSignature -FilePath $f -Certificate $cert -TimestampServer $TimestampServer -HashAlgorithm SHA256
    $v = Get-AuthenticodeSignature -FilePath $f
    if ($v.Status -eq 'Valid') { Write-Host ("Signé et vérifié : " + (Split-Path $f -Leaf)) -ForegroundColor Green }
    else { $bad++; Write-Host ("Échec : " + (Split-Path $f -Leaf) + ' — ' + $v.StatusMessage) -ForegroundColor Red }
}
if ($bad) { throw "$bad fichier(s) non signé(s)." }
Write-Host "Tous les fichiers sont signés par : $($cert.Subject)" -ForegroundColor Green
