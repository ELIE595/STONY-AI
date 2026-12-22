# Tests 1.9.0 : centre d'aide public (docs/aide.html), page d'état (docs/etat.html), guide serveur de test et restauration.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Tests\Run-Tests-190.ps1   (Node.js 22 conseillé pour reconstruire l'aide)
$root = Split-Path $PSScriptRoot -Parent
$script:res = @()
function T($name, $expect, [scriptblock]$act) {
    $ok = $false; $actual = ''
    try { $o = & $act; $ok = [bool]$o.ok; $actual = [string]$o.actual } catch { $actual = 'exception : ' + $_.Exception.Message }
    $script:res += [pscustomobject]@{ test = $name; attendu = $expect; reel = $actual; statut = $(if ($ok) { 'reussi' } else { 'echoue' }) }
}
$aide = [IO.File]::ReadAllText((Join-Path $root 'docs\aide.html'))
$etat = [IO.File]::ReadAllText((Join-Path $root 'docs\etat.html'))
$kb = [IO.File]::ReadAllText((Join-Path $root 'kb\windows-kb.json')) | ConvertFrom-Json
$m = [regex]::Match($aide, '(?s)const F=(\[.*?\]);\s*const CATS=')
$F = if ($m.Success) { $m.Groups[1].Value | ConvertFrom-Json } else { @() }

T 'Centre d''aide : toutes les fiches de l''appli sont présentes' "$(@($kb).Count) fiches" { @{ ok = (@($F).Count -eq @($kb).Count -and @($F).Count -ge 150); actual = "$(@($F).Count) / $(@($kb).Count)" } }
T 'Centre d''aide : chaque fiche en français et en anglais, avec des étapes' 'fr + en' { $bad = @($F | Where-Object { -not $_.fr.t -or -not $_.en.t -or @($_.fr.s).Count -lt 1 -or @($_.en.s).Count -lt 1 }).Count; @{ ok = ($bad -eq 0); actual = "$bad fiche(s) incomplète(s)" } }
T 'Centre d''aide : outils de l''appli nommés en clair (aucun identifiant technique visible)' 'libellés' { $txt = ($F | ConvertTo-Json -Depth 6); @{ ok = ($txt -notmatch '"(card|repair|set|action):[a-z]' -and $txt -match 'Faire le bilan vieux PC'); actual = 'contrôle' } }
T 'Centre d''aide : rien n''est chargé de l''extérieur (pas de script, police ni image externe)' 'aucun' { $ext = @([regex]::Matches($aide, '(?i)<(script|link|img|iframe)[^>]+(src|href)="https?://') | Where-Object { $_.Value -notmatch 'rel="canonical"' }).Count; @{ ok = ($ext -eq 0 -and $aide.Contains("default-src 'none'")); actual = "$ext élément(s) externe(s)" } }
T 'Centre d''aide : seuls liens sortants autorisés (Store, GitHub, schema.org, adresse du site)' 'liste' { $l = @([regex]::Matches($aide, 'https?://[^"<> )\\]+') | ForEach-Object { $_.Value } | Sort-Object -Unique); $bad = @($l | Where-Object { $_ -notmatch '^https://(apps\.microsoft\.com/detail/9NMDBJ6BHFFJ|github\.com/elie595/STONY-AI|schema\.org|elie595\.github\.io/STONY-AI/aide\.html)$' }); @{ ok = ($bad.Count -eq 0); actual = ($bad -join ' ') } }
T 'Centre d''aide : lisible sans JavaScript (fiches dans <noscript>), règle [hidden], textes échappés' 'noscript' { @{ ok = ($aide -match '<noscript><h2>' -and $aide.Contains('[hidden]{display:none!important}') -and $aide -notmatch '</script><script>alert'); actual = 'contrôle' } }
$node = Get-Command node -ErrorAction SilentlyContinue
T 'Centre d''aide : la reconstruction donne le même nombre de fiches (Node.js)' 'identique' {
    if (-not $node) { return @{ ok = $true; actual = 'Node.js absent : contrôle sauté' } }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('stony-190-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Path (Join-Path $tmp 'Outils'), (Join-Path $tmp 'kb'), (Join-Path $tmp 'docs') -Force | Out-Null
    Copy-Item (Join-Path $root 'Outils\Construire-Aide.mjs') (Join-Path $tmp 'Outils'); Copy-Item (Join-Path $root 'kb\windows-kb.json'), (Join-Path $root 'kb\outils-libelles.json') (Join-Path $tmp 'kb')
    $null = & $node.Source (Join-Path $tmp 'Outils\Construire-Aide.mjs') 2>&1
    $h2 = [IO.File]::ReadAllText((Join-Path $tmp 'docs\aide.html')); $m2 = [regex]::Match($h2, '(?s)const F=(\[.*?\]);\s*const CATS='); $n2 = @($m2.Groups[1].Value | ConvertFrom-Json | ForEach-Object { $_ }).Count
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    @{ ok = ($n2 -eq @($F).Count); actual = "$n2 fiches" } }
T 'Centre d''aide : chaque outil cité par une fiche a un libellé' '0 manquant' { $lib = [IO.File]::ReadAllText((Join-Path $root 'kb\outils-libelles.json')) | ConvertFrom-Json; $names = @($lib.PSObject.Properties.Name); $miss = @($kb | ForEach-Object { @($_.tools) } | Where-Object { $names -notcontains $_ } | Sort-Object -Unique); @{ ok = ($miss.Count -eq 0); actual = ($miss -join ',') } }
T 'Page d''état : adresse vide dans le fichier livré (affiche « pas encore en ligne »)' "SERVER = ''" { @{ ok = ($etat -match "const SERVER = '';" -and $etat -match 'pas encore en ligne'); actual = 'contrôle' } }
T 'Page d''état : lit seulement /v1/health, en https, sans rien charger d''autre' 'health' { @{ ok = ($etat.Contains("/v1/health") -and $etat.Contains('connect-src https:') -and $etat -notmatch '<script[^>]+src='); actual = 'contrôle' } }
T 'Serveur : /v1/health lisible par la page d''état (CORS), version 1.2.1' 'CORS' { $co = [IO.File]::ReadAllText((Join-Path $root 'serveur\supabase\functions\api\core.ts')); @{ ok = ($co.Contains("|| path === '/v1/health'") -and $co.Contains("SERVER_VERSION = '1.2.1'")); actual = 'contrôle' } }
T 'Guide serveur : serveur de test séparé, essai de restauration, page d''état' '3 sections' { $rd = [IO.File]::ReadAllText((Join-Path $root 'serveur\README.md')); @{ ok = ($rd -match '## Un serveur de test' -and $rd -match '## Essai de restauration' -and $rd -match 'docs/etat.html'); actual = 'contrôle' } }
T 'Version 1.9.0 dans le programme' '1.9.0' { $v = [regex]::Match([IO.File]::ReadAllText((Join-Path $root 'StonyAI.ps1')), "\`$AppVersion = '([^']+)'").Groups[1].Value; @{ ok = ([version]$v -ge [version]'1.9.0'); actual = $v } }

$script:res | Format-Table test, statut, attendu, reel -AutoSize -Wrap | Out-String -Width 220 | Write-Host
$ok = @($script:res | Where-Object { $_.statut -eq 'reussi' }).Count; Write-Host "Resultat : $ok / $($script:res.Count) reussis"
$script:res | ConvertTo-Json | Set-Content (Join-Path $root 'Tests\resultats-190.json') -Encoding UTF8
if ($ok -ne $script:res.Count) { exit 1 }
