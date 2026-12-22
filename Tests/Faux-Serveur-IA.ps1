# Fausse IA pour les tests (jamais utilisée par STONY AI) : répond comme Ollama, avec des pannes choisies par /__mode/<panne>.
param([Parameter(Mandatory = $true)][int]$Port)
$l = [Net.HttpListener]::new(); $l.Prefixes.Add("http://127.0.0.1:$Port/"); $l.Start(); $mode = 'ok'; $held = [Collections.ArrayList]::new()
function Out-Raw($x, [int]$code, [string]$txt) { try { $b = [Text.Encoding]::UTF8.GetBytes($txt); $x.Response.StatusCode = $code; $x.Response.ContentType = 'application/json'; $x.Response.ContentLength64 = $b.Length; $x.Response.OutputStream.Write($b, 0, $b.Length); $x.Response.Close() } catch { Write-Verbose $_.Exception.Message } }
while ($true) {
    $x = $l.GetContext(); $p = $x.Request.Url.AbsolutePath
    if ($p -like '/__mode/*') { $mode = $p.Substring(8); Out-Raw $x 200 '{}'; continue }
    if ($p -eq '/__stop') { Out-Raw $x 200 '{}'; break }
    if ($p -ne '/api/chat') { Out-Raw $x 200 '{"models":[{"name":"faux:1b","model":"faux:1b","size":1}]}'; continue }
    switch ($mode) {
        'lent' { [void]$held.Add($x) }
        '404' { Out-Raw $x 404 '{"error":"model not found"}' }
        '429' { Out-Raw $x 429 '{"error":"rate limit"}' }
        '500' { Out-Raw $x 500 '{"error":"boom"}' }
        'memoire' { Out-Raw $x 500 '{"error":"model requires more system memory than is available"}' }
        'casse' { Out-Raw $x 200 '<html>panne</html>' }
        'vide' { Out-Raw $x 200 '{"message":{"content":""},"done":true}' }
        'coupe' { Out-Raw $x 200 ('{"message":{"content":"Debut"},"done":false}' + "`n") }
        default { Out-Raw $x 200 ('{"message":{"content":"Tout va bien."},"done":false}' + "`n" + '{"message":{"content":""},"done":true}' + "`n") }
    }
}
$l.Stop()
