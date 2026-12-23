"""Arrêt brutal pendant des enregistrements (proche d'une coupure de courant, sans la remplacer : le cache du disque n'est pas perdu)."""
import sys,os,threading,random; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
random.seed(23); d=tempfile.mkdtemp(prefix='coup-'); perdu=0; mauvais=0; dem=0; N=int(os.environ.get('TOURS','15')); sur=set(); total=0
for tour in range(N):
    s=Srv(data=d)
    if not s.tok: dem+=1; print('COUP démarrage impossible',tour); break
    m=s.j('GET','/api/memory'); lus={x.get('text') for x in (m.get('items') or [])}
    if not sur<=lus: perdu+=len(sur-lus); print('COUP perdu',tour,list(sur-lus)[:3]); sur&=lus
    se=s.j('GET','/api/settings'); 
    if s.j('GET','/api/health').get('settingsLost'): mauvais+=1; print('COUP réglages abîmés',tour)
    [s.j('POST','/api/memory',{'action':'delete','id':x['id']}) for x in (m.get('items') or [])] if len(lus)>30 else None
    if len(lus)>30: total+=len(sur); sur=set()
    stop=[False]
    def ecrit(k):
        i=0
        while not stop[0]:
            t=f'souvenir {tour}-{k}-{i}'; r=s.req('POST','/api/memory',{'action':'add','text':t},to=10)
            if r[0]==200: sur.add(t)
            s.req('POST','/api/settings',{'numCtx':random.choice([1024,1536,2048])},to=10); i+=1
    T=[threading.Thread(target=ecrit,args=(k,)) for k in range(3)]; [t.start() for t in T]; time.sleep(random.uniform(.6,2.2)); tue(s.p.pid); stop[0]=True; [t.join() for t in T]
    try: s.p.wait(10)
    except Exception: pass
s=Srv(data=d); m=s.j('GET','/api/memory'); lus={x.get('text') for x in (m.get('items') or [])}; perdu+=len(sur-lus)
print(f'COUP BILAN : {N} arrêts brutaux, {total+len(sur)} souvenirs confirmés, {perdu} perdus, réglages abîmés {mauvais}, démarrages ratés {dem}, relus {len(lus)}'); print('COUP réponse type',json.dumps(m,ensure_ascii=False)[:200]); s.kill(True)
