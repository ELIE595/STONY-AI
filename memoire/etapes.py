"""Mémoire UTILE (après nettoyage complet) à chaque étape, sous Windows."""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
import nf,threading
d=APP+'_e'; shutil.copytree(APP,d,ignore=shutil.ignore_patterns('.git','attaques','Tests')); src=open(d+'/StonyAI.ps1',encoding='utf-8-sig').read()
a="$S.GuardAt = Get-Date; $n++;"
src=src.replace(a,a+" if (Test-Path $env:STONY_MEMASK) { [GC]::Collect();[GC]::WaitForPendingFinalizers();[GC]::Collect(); [IO.File]::WriteAllText($env:STONY_MEMLOG, [string][math]::Round([GC]::GetTotalMemory($true)/1MB,1)); Remove-Item $env:STONY_MEMASK };")
src=src.replace("while (-not $S.Stop) {\n        # 1.27.0 (mesuré","while ($false) {\n        # 1.27.0 (mesuré").replace("$warmWait = $(if ($S.TestMode) { 2 }","Start-Sleep 9999; $warmWait = $(if ($S.TestMode) { 2 }")
open(d+'/StonyAI.ps1','w',encoding='utf-8-sig',newline='').write(src)
ask=tempfile.mktemp(); log=tempfile.mktemp(); nf.APP=d; s=Srv(env={'STONY_MEMASK':ask,'STONY_MEMLOG':log}); time.sleep(6)
def m(t):
    if os.path.exists(log): os.remove(log)
    open(ask,'w').close(); t0=time.time()
    while not os.path.exists(log) and time.time()-t0<40: time.sleep(.3)
    time.sleep(.4); print('ETAPE %-45s utile=%s Mo'%(t,open(log).read() if os.path.exists(log) else '?'),flush=True)
m('démarré, 1 fil (health)'); 
for r in ['/api/settings','/api/kb/stats','/api/assist/tools','/api/device','/api/checks','/api/assistant/profile','/','/api/metrics','/api/projects','/api/computer/jobs','/api/alerts','/api/anomalies','/api/relief','/api/maintenance','/api/autofix','/api/repairs','/api/pilot','/api/health/weekly','/api/security/score','/api/large-files','/api/space','/api/place']:
    x=s.req('GET',r,to=90); m('%s (%s)'%(r,x[0]))
def lot(rs,n):
    T=[threading.Thread(target=lambda r=r:s.req('GET',r,to=90)) for r in rs for _ in range(n)]; [t.start() for t in T]; [t.join() for t in T]
lot(['/api/repairs','/api/device'],6); m('4 fils réveillés'); 
for k in range(4):
    for _ in range(25): s.req('GET','/api/projects'); s.req('GET','/api/computer/jobs'); s.req('GET','/api/alerts'); s.req('GET','/api/anomalies')
    m('+100 demandes de fenêtre (%d)'%(k+1))
time.sleep(100); m('100 s sans demande'); s.kill(True)
