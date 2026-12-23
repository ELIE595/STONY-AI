"""Vrai parcours NVIDIA par les boutons de STONY AI : conseil, téléchargement, utiliser, test de vitesse, question."""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
M='nemotron-3-nano:4b'; s=Srv(); time.sleep(3)
a=s.j('GET','/api/ai/advisor?lang=fr',to=60); print('NV conseil',a.get('recommended'),a.get('step'),[ (m['name'],m['fits'],m['installed']) for m in a['models'] if m['name']==M])
print('NV télécharger',s.j('POST','/api/ai/pull',{'model':M})); t=time.time()
while time.time()-t<1200:
    p=(s.j('GET','/api/ai/pull') or {}).get('pull') or {}
    if p.get('state')!='running': break
    time.sleep(3)
print('NV téléchargement',p.get('state'),p.get('pct'),p.get('error'),'%.1f Go'%((p.get('total') or 0)/1e9),'%.0f s'%(time.time()-t))
print('NV utiliser',s.j('POST','/api/ai/use',{'model':M})); print('NV modèle réglé',s.j('GET','/api/settings')['settings']['model'])
print('NV vitesse',s.j('POST','/api/ai/bench',{'model':M},to=320))
r=s.req('POST','/api/chat',{'messages':[{'role':'user','content':'Explique-moi en deux phrases ce qu’est un antivirus.'}],'lang':'fr','useContext':False},to=300); txt=''
for l in r[1].splitlines():
    try: txt+=(json.loads(l).get('message') or {}).get('content') or ''
    except Exception: pass
print('NV question',r[0],'%.0f s'%(r[3]/1000),txt[:400].replace('\n',' ')); a=s.j('GET','/api/ai/advisor?lang=fr',to=60); print('NV étape finale',a.get('step'),a.get('current')); s.kill(True)
