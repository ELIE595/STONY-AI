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
import threading
def git(rev): return subprocess.run(['git','show',rev+':StonyAI.ps1'],cwd=APP,capture_output=True,check=True).stdout.decode('utf-8-sig')
RT=['/api/metrics','/api/checks','/api/alerts','/api/settings','/api/maintenance','/api/device','/api/security/score','/api/repairs','/api/repairtask','/api/advice','/api/kb/stats','/']
def vie(nom,texte):
    d=APP+'_'+nom; shutil.copytree(APP,d,ignore=shutil.ignore_patterns('.git','attaques','Tests')); open(d+'/StonyAI.ps1','w',encoding='utf-8-sig',newline='').write(texte); nf.APP=d; s=Srv()
    def pr(t): print('MEM  ',nom,t,subprocess.run(['powershell','-NoProfile','-Command','$p=Get-Process -Id %d;"prive=$([int]($p.PrivateMemorySize64/1MB)) ws=$([int]($p.WorkingSet64/1MB)) fils=$($p.Threads.Count) cpu=$([math]::Round($p.CPU,1))"'%s.p.pid],capture_output=True,text=True).stdout.strip(),flush=True)
    time.sleep(20); pr('départ'); t0=time.time(); lat=[]
    def go():
        while time.time()-t0<45:
            for r in RT: lat.append(s.req('GET',r,to=60)[3])
    T=[threading.Thread(target=go) for _ in range(6)]; [t.start() for t in T]; [t.join() for t in T]; lat.sort(); pr('après 45 s de forte activité (médiane %.0f ms, p95 %.0f, n=%d)'%(lat[len(lat)//2],lat[int(len(lat)*.95)],len(lat)))
    # comme une fenêtre ouverte : une petite demande toutes les 10 s
    for k in range(1,5):
        for _ in range(6): s.req('GET','/api/metrics'); time.sleep(10)
        pr('%d min après'%k)
    t=time.time(); s.req('GET','/api/repairs'); u=time.time(); [threading.Thread(target=lambda:s.req('GET','/api/repairs')).start() for _ in range(4)]; time.sleep(4); pr('réveil : %.0f ms'%((u-t)*1000)); s.kill(True)
G=src.replace("% 100 -eq 99) { try { [GC]::Collect();","% 20 -eq 19) { try { [Runtime.GCSettings]::LargeObjectHeapCompactionMode = 'CompactOnce'; [GC]::Collect();"); assert G!=src
C=G.replace("[void]$pool.SetMaxRunspaces(4); $pool.Open()","[void]$pool.SetMaxRunspaces(4); $pool.CleanupInterval = [TimeSpan]::FromSeconds(60); $pool.Open()"); assert C!=G
vie('v126',git('96764b5')); vie('partage',src); vie('partage+GC',G); vie('partage+GC+fils',C)
