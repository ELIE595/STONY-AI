"""Tests de mutation : chaque sabotage est appliqué seul sur une copie ; la série complète doit le voir."""
import sys,io,re,json
M=[('M01','jeton non vérifié',"elseif ($req.Headers['X-Stony-Token'] -ne $S.Token)","elseif ($false)"),
('M02','hôte non vérifié',"elseif ($req.Url.Host -notin @('127.0.0.1', 'localhost'))","elseif ($false)"),
('M03','taille des demandes illimitée',"[int]$limit = 2097152","[int]$limit = 2147483647"),
('M04','Accélérer sans confirmation',"        if (-not [bool]$in.confirm) { return @{ ok = $false; error = 'Confirmation manquante : rien n''a été fait.' } }\n        if (-not $S.BoostPlanAt","        if (-not $S.BoostPlanAt"),
('M05','entretien pendant arrêt d\'urgence',"            if ($S.Panic) { return @{ ran = $false; reason = 'panic'; done = @() } }\n",""),
('M06','entretien en lecture seule',"            if ([string](Cfg).autonomy -eq 'readonly') { return @{ ran = $false; reason = 'readonly'; done = @() } }\n",""),
('M07','Téléchargements récents rangés aussi',"$cut = (Get-Date).AddDays(-30); $moves = @()","$cut = (Get-Date).AddDays(1); $moves = @()"),
('M08','raccourcis du Bureau déplacés',"$_.Extension -notin '.lnk', '.url', '.ini', '.tmp' -and -not $_.Name.StartsWith('~$')","$_.Extension -notin '.ini', '.tmp' -and -not $_.Name.StartsWith('~$')"),
('M09','Corbeille récente vidée',"$r = MaintRecycleOld 30","$r = MaintRecycleOld -1"),
('M10','action à risque élevé sans confirmation',"[int]$_.level -ge 3 }) -and -not [bool]$in.ack)","[int]$_.level -ge 99 }) -and -not [bool]$in.ack)"),
('M11','archive piégée acceptée',"{ throw 'Archive refusée : chemin suspect à l''intérieur.' }","{ }"),
('M12','rapport non anonymisé',"        if (-not $t) { return $t }\n        foreach ($p in @($env:USERPROFILE, $HOME)","        return $t\n        foreach ($p in @($env:USERPROFILE, $HOME)"),
('M13','statistiques non nettoyées',"    function TelScrub([string]$t, [int]$max) {\n","    function TelScrub([string]$t, [int]$max) {\n        return $t\n"),
('M14','xAI sans accord',"if ($provider -eq 'xai' -and -not $cloudConsent)","if ($false)"),
('M15','règles entreprise ignorées',"$pl = Policy; if (-not $pl.managed) { return $m }","return $m"),
('M16','plage horaire ignorée',"        -not $inside\n","        $false\n"),
('M17','rangement impossible à annuler',"        RecordMoves $moves\n        $moves\n","        $moves\n"),
('M18','journal falsifiable',"if ($h -ne $mh.Groups[1].Value)","if ($false)"),
('M19','protection de page retirée',"$c.Response.Headers['Content-Security-Policy'] =","$cspx ="),
('M20','programmes Windows fermables',"$prot = $isStony -or ($nm -in $AppsProtected)","$prot = $false"),
('M21','IA influençable : clic sensible sans accord',"-and -not (UiClickSafe $ua))","-and $false)")]
if __name__=='__main__':
    if sys.argv[1]=='liste': print(json.dumps(['M00']+[m[0] for m in M])); sys.exit()
    if sys.argv[1]=='verif':
        s=io.open(sys.argv[2],encoding='utf-8-sig',newline='').read()
        for m in M: print(m[0],s.count(m[2]),m[1])
        sys.exit()
    if sys.argv[1]=='M00': print('témoin'); sys.exit()
    m=[x for x in M if x[0]==sys.argv[1]][0]; p=sys.argv[2]; s=io.open(p,encoding='utf-8-sig',newline='').read(); assert s.count(m[2])>=1; io.open(p,'w',encoding='utf-8-sig',newline='').write(s.replace(m[2],m[3])); print('MUT',m[0],m[1])
