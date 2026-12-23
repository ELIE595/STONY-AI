import sys,os,re,threading; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
PS=['powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-Command']
def mem(pid):
    q="$p=Get-Process -Id %d;$n=(Get-Counter '\\.NET CLR Memory(*)\\Process ID' -EA SilentlyContinue).CounterSamples|?{$_.CookedValue -eq %d}|select -First 1;$i=if($n){$n.InstanceName}else{''};$o=@{prive=[math]::Round($p.PrivateMemorySize64/1MB);ws=[math]::Round($p.WorkingSet64/1MB);fils=$p.Threads.Count};if($i){foreach($c in '# Bytes in all Heaps','# Total committed Bytes','Gen 2 heap size','Large Object Heap size','# Gen 2 Collections'){$o[$c]=[math]::Round((Get-Counter ('\\.NET CLR Memory('+$i+')\\'+$c)).CounterSamples[0].CookedValue/$(if($c -like '*Coll*'){1}else{1MB}))}};$o|ConvertTo-Json -Compress"%(pid,pid)
    return subprocess.run(PS+[q],capture_output=True,text=True).stdout.strip()
# références : PowerShell seul, puis PowerShell qui a seulement lu le programme
for nom,cmd in (('vide','Start-Sleep 25'),('analyse seule',"$t=[IO.File]::ReadAllText('%s/StonyAI.ps1');$a=[Management.Automation.Language.Parser]::ParseInput($t,[ref]$null,[ref]$null);$t=$null;[GC]::Collect();Start-Sleep 25"%APP),('bloc créé',"$t=[scriptblock]::Create([IO.File]::ReadAllText('%s/StonyAI.ps1'));[GC]::Collect();Start-Sleep 25"%APP)):
    p=subprocess.Popen(PS+[cmd]); time.sleep(12); print('MEM référence',nom,mem(p.pid),flush=True); p.kill()
src=open(APP+'/StonyAI.ps1',encoding='utf-8-sig').read()
def var(nom,f):
    d=APP+'_'+nom; shutil.copytree(APP,d,ignore=shutil.ignore_patterns('.git','attaques','Tests')); open(d+'/StonyAI.ps1','w',encoding='utf-8-sig',newline='').write(f(src)); return d
def r1(a,b,n=1):
    def f(s): assert s.count(a)>=1,a; return s.replace(a,b)
    return f
V=[('base',lambda s:s),('cd2',r1('InitialSessionState]::CreateDefault()','InitialSessionState]::CreateDefault2()')),('quatre',r1('SetMaxRunspaces(6)','SetMaxRunspaces(4)')),('base2',lambda s:s)]
R=['/api/metrics','/api/checks','/api/alerts','/api/settings','/api/maintenance','/api/device','/api/security/score','/api/repairs','/api/repairtask','/api/advice','/api/ping']
import nf
for nom,f in V:
    nf.APP=var(nom,f); s=Srv(); time.sleep(25); print('MEM',nom,'repos 25s',mem(s.p.pid),'démarrage %.1f'%s.start,flush=True)
    for p in R: s.req('GET',p,to=60)
    print('MEM',nom,'1 page, à la suite',mem(s.p.pid),flush=True)
    t0=time.time(); lat=[]
    def go():
        while time.time()-t0<60:
            for p in R: x=s.req('GET',p,to=60); lat.append(x[3])
            time.sleep(1)
    T=[threading.Thread(target=go) for _ in range(6)]; [t.start() for t in T]; [t.join() for t in T]; lat.sort()
    print('MEM',nom,'6 à la fois 60s',mem(s.p.pid),'médiane %.0f p95 %.0f ms n=%d'%(lat[len(lat)//2],lat[int(len(lat)*.95)],len(lat)),flush=True)
    time.sleep(60); print('MEM',nom,'repos 60s après',mem(s.p.pid),flush=True); s.kill(True)
