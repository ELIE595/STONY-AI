import sys,os,re,threading; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
PS=['powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-Command']
def mem(pid):
    q="$p=Get-Process -Id %d;$n=(Get-Counter '\\.NET CLR Memory(*)\\Process ID' -EA SilentlyContinue).CounterSamples|?{$_.CookedValue -eq %d}|select -First 1;$i=if($n){$n.InstanceName}else{''};$o=@{prive=[math]::Round($p.PrivateMemorySize64/1MB);ws=[math]::Round($p.WorkingSet64/1MB);fils=$p.Threads.Count};if($i){foreach($c in '# Bytes in all Heaps','# Total committed Bytes','Gen 2 heap size','Large Object Heap size','# Gen 2 Collections'){$o[$c]=[math]::Round((Get-Counter ('\\.NET CLR Memory('+$i+')\\'+$c)).CounterSamples[0].CookedValue/$(if($c -like '*Coll*'){1}else{1MB}))}};$o|ConvertTo-Json -Compress"%(pid,pid)
    return subprocess.run(PS+[q],capture_output=True,text=True).stdout.strip()
old=APP+'_126'; shutil.copytree(APP,old,ignore=shutil.ignore_patterns('.git','attaques','Tests')); open(old+'/StonyAI.ps1','wb').write(subprocess.run(['git','show','96764b5:StonyAI.ps1'],cwd=APP,capture_output=True,check=True).stdout)
V=[('1.26.0',old),('1.27.0',APP),('1.26.0b',old),('1.27.0b',APP)]
R=['/api/metrics','/api/checks','/api/alerts','/api/settings','/api/maintenance','/api/device','/api/security/score','/api/repairs','/api/repairtask','/api/advice','/api/ping']
import nf
for nom,f in V:
    nf.APP=f; s=Srv(); print('MEM',nom,'fonctions partagées',s.j('GET','/api/health').get('sharedCode')); time.sleep(25); print('MEM',nom,'repos 25s',mem(s.p.pid),'démarrage %.1f'%s.start,flush=True)
    for p in R: s.req('GET',p,to=60)
    print('MEM',nom,'1 page, à la suite',mem(s.p.pid),flush=True)
    t0=time.time(); lat=[]
    def go():
        while time.time()-t0<60:
            for p in R: x=s.req('GET',p,to=60); lat.append(x[3])
            time.sleep(1)
    T=[threading.Thread(target=go) for _ in range(6)]; [t.start() for t in T]; [t.join() for t in T]; lat.sort()
    print('MEM',nom,'6 à la fois 60s',mem(s.p.pid),'médiane %.0f p95 %.0f ms n=%d'%(lat[len(lat)//2],lat[int(len(lat)*.95)],len(lat)),flush=True)
    time.sleep(60); print('MEM',nom,'repos 60s après',mem(s.p.pid),flush=True); print('MEM',nom,'erreurs',str(s.j('GET','/api/errors/recent'))[:500]); s.kill(True)
