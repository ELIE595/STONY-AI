"""Usage réel : STONY AI lancé normalement, vraie fenêtre Edge ouverte, sans rien toucher. Une variante par machine."""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
import nf
v=sys.argv[1]; git=lambda f:subprocess.run(['git','show','96764b5:'+f],cwd=APP,capture_output=True,check=True).stdout
d=APP+'_v'; shutil.copytree(APP,d,ignore=shutil.ignore_patterns('.git','attaques','Tests'))
if v=='A126': open(d+'/ui/index.html','wb').write(git('ui/index.html')); src=git('StonyAI.ps1').decode('utf-8-sig')
else: src=open(d+'/StonyAI.ps1',encoding='utf-8-sig').read()
if v in 'CH' and v!='H': 
    a="-gt 40MB) { try {"; assert a in src; src=src.replace(a,"-gt %s) { try {"%({"H":"100MB"}.get(v,"40000MB")))
if v=='S': x=' $pool.CleanupInterval = [TimeSpan]::FromSeconds(60);'; assert x in src; src=src.replace(x,'')
a="$S.GuardAt = Get-Date; $n++;"; assert src.count(a)==1
src=src.replace(a,a+" if ($n % 20 -eq 1) { [IO.File]::AppendAllText($env:STONY_MEMLOG, ('h=' + [Diagnostics.Process]::GetCurrentProcess().HandleCount + ' ' + 'gere=' + [int]([GC]::GetTotalMemory($false)/1MB) + ' gc=' + [GC]::CollectionCount(0) + '/' + [GC]::CollectionCount(1) + '/' + [GC]::CollectionCount(2) + ' ')) };")
open(d+'/StonyAI.ps1','w',encoding='utf-8-sig',newline='').write(src)
env={'STONY_MEMLOG':tempfile.mktemp()}
if v in 'DEF': env['COMPlus_GCgen0size']='2000000'
if v in 'EF': env['COMPlus_gcConcurrent']='0'
if v=='F': env['COMPlus_GCConserveMemory']='7'
if v=='G': env['COMPlus_GCConserveMemory']='7'
nf.APP=d; s=Srv(test=False,env=env,wait=120)
edge=r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
e=subprocess.Popen([edge,'--app=http://127.0.0.1:%d/#t=%s'%(s.port,s.tok),'--user-data-dir='+tempfile.mkdtemp(),'--no-first-run','--window-size=1360,860'])
for k in range(int(sys.argv[2]) if len(sys.argv)>2 else 13):
    time.sleep(60); print('REEL',v,'%2d min'%(k+1),subprocess.run(['powershell','-NoProfile','-Command','$p=Get-Process -Id %d;"prive=$([int]($p.PrivateMemorySize64/1MB)) occupe=$([int]($p.WorkingSet64/1MB)) fils=$($p.Threads.Count) handles=$($p.HandleCount) cpu=$([math]::Round($p.CPU,1))"'%s.p.pid],capture_output=True,text=True).stdout.strip(),flush=True)
t=time.time(); s.req('GET','/api/repairs'); print('REEL',v,'réveil %.0f ms'%((time.time()-t)*1000)); print('REEL',v,'journal',open(env['STONY_MEMLOG']).read()); s.kill(True)
# 1.28.0
