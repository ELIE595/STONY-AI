import sys,os,re; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
import nf
src=open(APP+'/StonyAI.ps1',encoding='utf-8-sig').read()
M="$__p=[Diagnostics.Process]::GetCurrentProcess();$__p.Refresh();[IO.File]::AppendAllText($env:STONY_MEMLOG,('%s prive='+[int]($__p.PrivateMemorySize64/1MB)+' gere='+[int]([GC]::GetTotalMemory($true)/1MB)+' gere_apres='+[int](&{$__p.Refresh();$__p.PrivateMemorySize64/1MB})+\"`n\"));"
def pose(s,pts):
    for a,n in pts:
        assert s.count(a)>=1,a; s=s.replace(a,M%n+a,1)
    return s
P=[("$AppVersion = '","1-programme lu"),("$S.MaintLock = [object]::new()","2-reglages"),("$issH = $iss.Clone()","3-avant partage"),("$pool = [runspacefactory]","4-apres partage"),("$handlerBoot = 'param","5-fils ouverts"),("$slow = [System.Collections.ArrayList]","6-boucle")]
def var(nom,f):
    d=APP+'_'+nom; shutil.copytree(APP,d,ignore=shutil.ignore_patterns('.git','attaques','Tests')); open(d+'/StonyAI.ps1','w',encoding='utf-8-sig',newline='').write(f(src)); return d
def essai(nom,f,routes,wait=6):
    log=tempfile.mktemp(); nf.APP=var(nom,f); s=Srv(env={'STONY_MEMLOG':log}); time.sleep(wait)
    print('MEM ==',nom); [print('MEM  ',l) for l in open(log).read().splitlines()]
    def pr(t): print('MEM  ',t,subprocess.run(['powershell','-NoProfile','-Command','$p=Get-Process -Id %d;"prive=$([int]($p.PrivateMemorySize64/1MB)) ws=$([int]($p.WorkingSet64/1MB)) fils=$($p.Threads.Count) modules=$([int](($p.Modules|measure ModuleMemorySize -Sum).Sum/1MB))"'%s.p.pid],capture_output=True,text=True).stdout.strip())
    pr('prêt')
    for r in routes:
        for _ in range(3): s.req('GET',r,to=90)
        pr(r)
    time.sleep(15); pr('15 s après'); s.kill(True)
sans=lambda s:pose(s,P).replace("while (-not $S.Stop) {\n        if ([int]$maintTicks","while ($false) {\n        if ([int]$maintTicks").replace("$warmWait = $(if ($S.TestMode) { 2 } else { 60 })","$S.Stop0=1; Start-Sleep 9999; $warmWait = $(if ($S.TestMode) { 2 } else { 60 })")
essai('sans taches',sans,['/api/ping','/api/health','/api/settings','/api/kb/stats','/api/assist/tools','/api/checks','/api/device','/api/assistant/profile','/','/api/repairs','/api/autofix'])
sansg=lambda s:sans(s).replace("[void]$gd.BeginInvoke()","").replace("[void]$sp.BeginInvoke()","")
essai('sans taches ni mesures',sansg,['/api/health'])
