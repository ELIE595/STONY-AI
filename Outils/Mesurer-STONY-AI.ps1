# Mesurer-STONY-AI.ps1 (1.22.0) : mesure la vitesse et la consommation de STONY AI sur CE PC.
# - Lecture seule : rien n'est modifié, rien n'est réparé, aucun droit administrateur.
# - Rien n'est envoyé sur Internet : le rapport est écrit dans Documents\STONY AI Rapports.
# - La mesure du démarrage (option -Demarrage) ferme puis relance STONY AI, seulement après votre accord.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\Mesurer-STONY-AI.ps1 [-Secondes 60] [-Demarrage]
param([int]$Secondes = 60, [switch]$Demarrage)
$ErrorActionPreference = 'Continue'
$res = [ordered]@{ date = (Get-Date).ToString('yyyy-MM-dd HH:mm'); version = $null; notes = @() }
function Note([string]$t) { $res.notes += $t; Write-Host $t }
function Med($a) { $s = @($a | Sort-Object); if (-not $s.Count) { return $null }; [math]::Round($s[[int][math]::Floor(($s.Count - 1) / 2)], 0) }
function P95($a) { $s = @($a | Sort-Object); if (-not $s.Count) { return $null }; [math]::Round($s[[int][math]::Floor(($s.Count - 1) * 0.95)], 0) }

Write-Host 'STONY AI : mesure en cours (lecture seule)...' -ForegroundColor Cyan
# 1. Où sont les données de STONY AI (version classique ou version Microsoft Store)
$dirs = @((Join-Path $env:APPDATA 'STONY AI'), (Join-Path $env:LOCALAPPDATA 'Packages\ELIESTONE.STONYAI_0qwmmr9ngwgqg\LocalCache\Roaming\STONY AI'))
$data = $null; foreach ($d in $dirs) { if (Test-Path -LiteralPath (Join-Path $d 'active.port')) { $data = $d; break } }
if (-not $data) { foreach ($d in $dirs) { if (Test-Path -LiteralPath $d) { $data = $d; break } } }
$res.dossierDonnees = $data

# 2. Le PC lui-même (contexte : un PC saturé rend tout lent, STONY AI compris)
try {
    $os = Get-CimInstance Win32_OperatingSystem
    $res.pc = [ordered]@{
        windows = "$($os.Caption) $($os.Version)"; ramTotaleGo = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        ramUtilisee = [math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100, 1)
        allumeDepuisH = [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalHours, 1); coeurs = [Environment]::ProcessorCount
    }
    $c = [IO.DriveInfo]::new($env:SystemDrive); $res.pc.disqueCLibreGo = [math]::Round($c.AvailableFreeSpace / 1GB, 1); $res.pc.disqueCUtilise = [math]::Round((1 - $c.AvailableFreeSpace / $c.TotalSize) * 100, 1)
    $res.pc.top5Ram = @(Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 5 | ForEach-Object { "$($_.ProcessName) $([math]::Round($_.WorkingSet64 / 1MB)) Mo" })
} catch { Note "PC : mesure impossible ($($_.Exception.Message))." }

# 3. Le processus STONY AI
$proc = $null
try { $w = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" | Where-Object { [string]$_.CommandLine -match 'StonyAI\.ps1' -and [string]$_.CommandLine -notmatch 'TestMode' }); if ($w.Count) { $proc = Get-Process -Id $w[0].ProcessId -ErrorAction Stop } } catch { Write-Verbose ('Mesurer-STONY-AI 1 : ' + $_.Exception.Message) }
if (-not $proc) { Note 'STONY AI ne tourne pas : ouvrez-le, attendez 1 minute, puis relancez cette mesure.' }
else {
    $res.processus = [ordered]@{ pid = $proc.Id; ramMo = [math]::Round($proc.WorkingSet64 / 1MB); memoirePriveeMo = [math]::Round($proc.PrivateMemorySize64 / 1MB); handles = $proc.HandleCount; threads = $proc.Threads.Count; actifDepuisMin = [math]::Round(((Get-Date) - $proc.StartTime).TotalMinutes) }
    Write-Host "Mesure du processeur pendant $Secondes s (laissez le PC tranquille)..."
    $c0 = $proc.TotalProcessorTime.TotalSeconds; $t0 = Get-Date; $ramMax = 0
    for ($i = 0; $i -lt $Secondes; $i += 5) { Start-Sleep -Seconds 5; try { $proc.Refresh(); if ($proc.WorkingSet64 -gt $ramMax) { $ramMax = $proc.WorkingSet64 } } catch { break } }
    try { $proc.Refresh(); $cpu = ($proc.TotalProcessorTime.TotalSeconds - $c0) / ((Get-Date) - $t0).TotalSeconds / [Environment]::ProcessorCount * 100; $res.processus.cpuRepos = [math]::Round($cpu, 2); $res.processus.ramMaxMo = [math]::Round($ramMax / 1MB) } catch { Note 'STONY AI s''est arrêté pendant la mesure.' }
}

# 4. Rapidité des réponses (appels locaux 127.0.0.1 seulement ; le jeton n'est jamais affiché)
if ($data -and (Test-Path -LiteralPath (Join-Path $data 'session.token'))) {
    try {
        $port = [int](Get-Content -LiteralPath (Join-Path $data 'active.port') -Raw); $tok = (Get-Content -LiteralPath (Join-Path $data 'session.token') -Raw).Trim(); $H = @{ 'X-Stony-Token' = $tok }
        try { $res.version = (Invoke-RestMethod -Uri "http://127.0.0.1:$port/api/health" -Headers $H -TimeoutSec 20).version } catch { Write-Verbose ('Mesurer-STONY-AI 2 : ' + $_.Exception.Message) }
        $pages = [ordered]@{}
        foreach ($r in '/', '/api/health', '/api/metrics', '/api/alerts', '/api/checks') {
            $l = @(); $err = 0
            # 1.22.0 : WebClient et non Invoke-WebRequest : sous Windows PowerShell 5.1, Invoke-WebRequest analyse toute la page reçue
            # (2,5 Mo pour « / ») et mesurait surtout sa propre lenteur (plus de 10 s), pas celle de STONY AI.
            foreach ($n in 1..10) { $wc = New-Object Net.WebClient; $wc.Headers.Add('X-Stony-Token', $tok); $wc.Encoding = [Text.Encoding]::UTF8; $sw = [Diagnostics.Stopwatch]::StartNew(); try { $null = $wc.DownloadData("http://127.0.0.1:$port$r") } catch { $err++ } finally { $wc.Dispose() }; $l += $sw.Elapsed.TotalMilliseconds }
            $pages[$r] = "médiane $(Med $l) ms, pire 5 % $(P95 $l) ms, $err échec(s) sur 10"
        }
        $res.reponses = $pages
    } catch { Note "Réponses : mesure impossible ($($_.Exception.Message))." }
}

# 5. Journaux de STONY AI : erreurs des 7 derniers jours, par endroit
if ($data) {
    $since = (Get-Date).AddDays(-7); $cnt = @{}
    foreach ($l in @(Get-Content -LiteralPath (Join-Path $data 'errors.log') -ErrorAction SilentlyContinue)) { try { $j = $l | ConvertFrom-Json; if ([datetime]$j.at -ge $since) { $k = [string]$j.where; $cnt[$k] = 1 + [int]$cnt[$k] } } catch { Write-Verbose ('Mesurer-STONY-AI 3 : ' + $_.Exception.Message) } }
    $res.erreurs7j = $cnt
    $api = @(Get-Content -LiteralPath (Join-Path $data 'api-errors.log') -ErrorAction SilentlyContinue | Where-Object { $ok2 = $false; if ($_ -match '^(\S+)') { try { $ok2 = ([datetime]$Matches[1] -ge $since) } catch { Write-Verbose ('Mesurer-STONY-AI 4 : ' + $_.Exception.Message) } }; $ok2 })
    $res.erreursApi7j = $api.Count
    try { $res.alertes7j = @(Get-Content -LiteralPath (Join-Path $data 'alerts.jsonl') -ErrorAction SilentlyContinue | Where-Object { $_ -match '"at":"([^"]+)"' -and [datetime]$Matches[1] -ge $since }).Count } catch { Write-Verbose ('Mesurer-STONY-AI 5 : ' + $_.Exception.Message) }
}

# 6. Plantages vus par Windows (journal Application, lisible sans droits administrateur)
try {
    $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1002; StartTime = (Get-Date).AddDays(-7) } -ErrorAction Stop)
    $res.plantagesWindows7j = [ordered]@{ total = $ev.Count; stonyOuPowershell = @($ev | Where-Object { $_.Message -match 'powershell|StonyLauncher|StonyStartup' }).Count; edge = @($ev | Where-Object { $_.Message -match 'msedge' }).Count
        top = @($ev | ForEach-Object { $nm = ''; try { $nm = [string]$_.Properties[0].Value } catch { Write-Verbose ('Mesurer-STONY-AI 6 : ' + $_.Exception.Message) }; if (-not $nm) { $nm = 'inconnu' }; "$nm (" + $(if ($_.Id -eq 1002) { 'bloqué' } else { 'fermé' }) + ')' } | Group-Object | Sort-Object Count -Descending | Select-Object -First 8 | ForEach-Object { "$($_.Name) x$($_.Count)" }) }
} catch { if ($_.Exception.Message -match 'No events') { $res.plantagesWindows7j = @{ total = 0 } } else { Note "Journal Windows illisible ($($_.Exception.Message))." } }

# 7. Démarrage à froid (optionnel, avec accord)
if ($Demarrage) {
    $ok = Read-Host 'La mesure du démarrage va FERMER puis RELANCER STONY AI. Tapez OUI pour continuer'
    if ($ok -ne 'OUI') { Note 'Mesure du démarrage annulée (pas d''accord).' }
    else {
        $vbs = Join-Path $env:LOCALAPPDATA 'Programs\STONY AI\Ouvrir-STONY-AI.vbs'
        if (-not (Test-Path -LiteralPath $vbs)) { Note 'Lanceur introuvable : mesure du démarrage impossible (version Store : ouvrez STONY AI depuis le menu Démarrer et chronométrez).' }
        else {
            if ($proc) { try { Stop-Process -Id $proc.Id -ErrorAction Stop; Start-Sleep -Seconds 3 } catch { Write-Verbose ('Mesurer-STONY-AI 7 : ' + $_.Exception.Message) } }
            $pf = Join-Path $data 'active.port'; $sw = [Diagnostics.Stopwatch]::StartNew(); Start-Process wscript.exe -ArgumentList ('"' + $vbs + '"'); $ready = $null
            for ($i = 0; $i -lt 120; $i++) { Start-Sleep -Milliseconds 500; try { $p2 = [int](Get-Content -LiteralPath $pf -Raw -ErrorAction Stop); $null = Invoke-WebRequest -UseBasicParsing -Uri "http://127.0.0.1:$p2/" -TimeoutSec 5; $ready = $sw.Elapsed.TotalSeconds; break } catch { Write-Verbose ('Mesurer-STONY-AI 8 : ' + $_.Exception.Message) } }
            $res.demarrageSecondes = $(if ($ready) { [math]::Round($ready, 1) } else { 'plus de 60 s' })
        }
    }
}

# 8. Rapport
$out = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'STONY AI Rapports'; if (-not (Test-Path -LiteralPath $out)) { New-Item -ItemType Directory -Path $out | Out-Null }
$f = Join-Path $out ('mesure-' + (Get-Date).ToString('yyyy-MM-dd-HHmm') + '.json')
[IO.File]::WriteAllText($f, ($res | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
Write-Host ''; Write-Host ($res | ConvertTo-Json -Depth 6)
Write-Host ''; Write-Host "Rapport écrit ici : $f" -ForegroundColor Green
Write-Host 'Rien n''a été envoyé sur Internet. Vous pouvez envoyer ce fichier vous-même si vous le souhaitez.'
