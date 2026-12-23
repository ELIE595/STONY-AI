"""STONY AI avec le vrai LM Studio éteint au départ : démarrer, télécharger, choisir, discuter, tâche structurée, modèle qui réfléchit, relais automatique."""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
LMS=os.environ['LMS_EXE'].lstrip('\ufeff'); print('LM arrêt',subprocess.run([LMS,'server','stop'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=60).returncode)
s=Srv(env={'STONY_FAKE_LMS':LMS,'USERPROFILE':os.environ['USERPROFILE'],'HOME':os.environ['USERPROFILE'],'LOCALAPPDATA':os.environ['LOCALAPPDATA'],'APPDATA_REEL':os.environ['APPDATA']}); time.sleep(3)
print('LM éteint',s.j('GET','/api/lmstudio/models')); print('LM bouton démarrer',s.j('POST','/api/lmstudio/start',{},to=90)); print('LM allumé',s.j('GET','/api/lmstudio/models'))
def dl(m):
    print('LM télécharger',m,s.j('POST','/api/lmstudio/pull',{'model':m,'confirm':True},to=90)); t=time.time()
    while time.time()-t<600:
        p=s.j('GET','/api/lmstudio/pull')
        if p.get('state')!='downloading': break
        time.sleep(1)
    print('LM téléchargé',p,'%.0f s'%(time.time()-t))
dl('google/gemma-3-1b'); print('LM hors liste',s.j('POST','/api/lmstudio/pull',{'model':'x/y','confirm':True})); print('LM modèles',s.j('GET','/api/lmstudio/models'))
def chat(q,**k):
    r=s.req('POST','/api/chat',dict({'messages':[{'role':'user','content':q}],'lang':'fr','useContext':False},**k),to=300); txt='';err='';pv=''
    for l in r[1].splitlines():
        try: o=json.loads(l); txt+=(o.get('message') or {}).get('content') or ''; err+=str(o.get('error') or o.get('warn') or ''); pv=pv or (o.get('context') or {}).get('provider','')
        except Exception: pass
    return r[0],'%.0f s'%(r[3]/1000),pv,txt[:300].replace('\n',' '),err
Q='Explique en deux phrases ce qu’est un antivirus.'
print('LM relais automatique (Ollama choisi mais absent)',chat(Q)); print('LM état affiché',s.j('GET','/api/models'))
st=s.j('GET','/api/settings')['settings']; st.update(provider='lmstudio',lmModel='google/gemma-3-1b'); print('LM réglage',s.j('POST','/api/settings',st).get('ok')); print('LM discussion',chat(Q))
def plan(): 
    r=s.req('POST','/api/mission/plan',{'task':'Trouver pourquoi mon PC est lent et me proposer quoi faire'},to=300); return r[0],'%.0f s'%(r[3]/1000),r[1][:500]
print('LM plan structuré',plan())
import urllib.request
def h(p,b): return json.loads(urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:1234'+p,json.dumps(b).encode(),{'Content-Type':'application/json'}),timeout=60).read())
j=h('/api/v1/models/download',{'model':'qwen/qwen3-1.7b'}); t=time.time()
while time.time()-t<400 and j.get('job_id'):
    if json.loads(urllib.request.urlopen('http://127.0.0.1:1234/api/v1/models/download/status/'+j['job_id'],timeout=30).read())['status']!='downloading': break
    time.sleep(2)
st.update(lmModel='qwen/qwen3-1.7b'); s.j('POST','/api/settings',st); print('LM modèle qui réfléchit',chat(Q)); print('LM plan structuré (réfléchit)',plan())
print('LM contrôle',[i for i in s.j('GET','/api/selftest',to=60).get('items',[]) if i.get('id')=='ia'])
subprocess.run([LMS,'server','stop'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=60); time.sleep(4); print('LM éteint en route',chat(Q)); print('LM vivant',s.alive()); s.kill(True)
