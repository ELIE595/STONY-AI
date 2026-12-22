"""NIGHTFALL : outils communs. Démarre une copie isolée de STONY AI, envoie des requêtes, note chaque test avec sa preuve."""
import os,sys
if hasattr(sys.stdout,'reconfigure'): sys.stdout.reconfigure(encoding='utf-8',errors='replace')
import json,time,subprocess,tempfile,socket,shutil,http.client,datetime,signal,glob
APP=os.environ.get('NF_APP','/tmp/nf/app'); LAB=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
[os.makedirs(os.path.join(LAB,d),exist_ok=True) for d in('02_TEST_STRATEGY','05_FUNCTIONAL_TESTS','06_API_TESTS','09_STRESS_TESTS','10_ENDURANCE_TESTS','13_FUZZ_TESTS','17_EVIDENCE')]
REG=os.path.join(LAB,'02_TEST_STRATEGY','registre.jsonl')
def note(id,dep,obj,status,attendu,obtenu,sev='',repro='',ev=''):
    r=dict(id=id,departement=dep,objectif=obj,statut=status,attendu=attendu,obtenu=str(obtenu)[:900],severite=sev,reproduction=repro,preuve=ev,version='1.24.1',env='Windows PowerShell 5.1' if os.name=='nt' else 'Linux PowerShell 7.4',date=datetime.datetime.now().isoformat(timespec='seconds'))
    open(REG,'a',encoding='utf-8').write(json.dumps(r,ensure_ascii=False)+'\n'); print(f"NF {status:10} {id:9} {obj} -> {str(obtenu)[:230]}",flush=True)
def ck(id,dep,obj,ok,attendu,obtenu,sev='P2',repro='',ev=''): note(id,dep,obj,'PASS' if ok else 'FAIL',attendu,obtenu,'' if ok else sev,repro,ev); return ok
def tue(pid):
    try:
        if os.name=='nt': subprocess.run(['taskkill','/F','/T','/PID',str(pid)],capture_output=True)
        else: os.killpg(pid,signal.SIGKILL)
    except Exception: pass
class Srv:
    def __init__(s,test=True,env=None,data=None,seed=None,wait=60):
        s.t=data or tempfile.mkdtemp(prefix='nf-'); s.sd=s.t+'/STONY AI'
        for d in ('STONY AI','B','D','Tmp','Bin','Rap','Doc'): os.makedirs(f'{s.t}/{d}',exist_ok=True)
        if seed: seed(s.sd)
        e=dict(os.environ,APPDATA=s.t,HOME=s.t,USERPROFILE=s.t,TEMP=s.t+'/Tmp',TMPDIR=s.t+'/Tmp',STONY_LOCALAPPDATA=s.t+'/Local',LOCALAPPDATA=s.t+'/Local',STONY_DESKTOP_DIR=s.t+'/B',STONY_DOWNLOADS_DIR=s.t+'/D',STONY_RECYCLE_DIR=s.t+'/Bin',STONY_REPORTS_DIR=s.t+'/Rap',STONY_USER_DIRS=s.t+'/Doc',POWERSHELL_TELEMETRY_OPTOUT='1',NO_PROXY='*',no_proxy='*')
        e.update(env or {}); s.out=open(s.t+'/sortie.txt','ab'); t0=time.time()
        s.p=subprocess.Popen((['powershell.exe','-NoProfile','-ExecutionPolicy','Bypass'] if os.name=='nt' else ['pwsh','-NoProfile'])+['-File',APP+'/StonyAI.ps1','-NoBrowser']+(['-TestMode'] if test else []),env=e,stdout=s.out,stderr=s.out,stdin=subprocess.DEVNULL,**({} if os.name=='nt' else {'preexec_fn':os.setsid}))
        s.port=s.tok=None
        while time.time()-t0<wait and s.p.poll() is None:
            try:
                s.port=int(open(s.sd+'/active.port',encoding='utf-8-sig').read().strip()); s.tok=open(s.sd+'/session.token',encoding='utf-8-sig').read().strip()
                if s.req('GET','/api/health')[0]==200: break
            except Exception: pass
            time.sleep(.15)
        s.start=time.time()-t0
    def req(s,m,p,body=None,h=None,to=30,tok=True,raw=False):
        c=http.client.HTTPConnection('127.0.0.1',s.port,timeout=to); H={'Content-Type':'application/json; charset=utf-8'}
        if tok: H['X-Stony-Token']=s.tok if tok is True else tok
        H.update(h or {}); b=body if isinstance(body,(bytes,type(None))) else (body.encode() if isinstance(body,str) else json.dumps(body).encode())
        t=time.time()
        try: c.request(m,p,b,H); r=c.getresponse(); d=r.read(); return (r.status,d if raw else d.decode('utf-8','replace'),dict(r.getheaders()),(time.time()-t)*1000)
        except socket.timeout: return (-1,'délai dépassé',{},(time.time()-t)*1000)
        except Exception as x: return (-2,repr(x),{},(time.time()-t)*1000)
        finally: c.close()
    def j(s,m,p,b=None,**k):
        r=s.req(m,p,b,**k)
        try: return json.loads(r[1])
        except Exception: return {'_code':r[0],'_txt':r[1][:200]}
    def alive(s): return s.p.poll() is None and s.req('GET','/api/health',to=20)[0]==200
    def rss(s): return int(open(f'/proc/{s.p.pid}/statm').read().split()[1])*4096/1048576
    def kill(s,clean=False):
        if clean and s.p.poll() is None:
            s.req('GET','/api/quit',to=5)
            try: s.p.wait(15)
            except Exception: pass
        tue(s.p.pid)
        s.p.wait(); s.out.close()
