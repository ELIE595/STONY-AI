"""Mesure chaque route de lecture (3 fois) et chaque contrôle de l'auto-vérification : où part le temps ?"""
from nf import *
R=json.load(open(LAB+'/01_ARCHITECTURE/routes.json',encoding='utf-8')); R=[r if isinstance(r,str) else (r.get('route') or r.get('path')) for r in (R if isinstance(R,list) else R.get('routes',R))]
s=Srv(); time.sleep(45); print('mémoire rendue :',s.j('GET','/api/health').get('memBack'),flush=True)
out=[]
for r in R:
    if not r.startswith('/api/') or any(x in r for x in('quit','/stop','test/','undo')): continue
    v=[s.req('GET',r,to=90) for _ in range(3)]; out.append((sorted(q[3] for q in v)[1],v[0][3],v[0][0],r))
for m,f,c,r in sorted(out,reverse=True)[:45]: print(f'LENT {m:8.0f} ms (1re fois {f:7.0f}) {c} {r}',flush=True)
d=s.j('POST','/api/selfcheck',{},to=120)
for i in sorted(d.get('items',[]),key=lambda i:-i['ms'])[:25]: print(f"VERIF {i['ms']:6} ms {i['st']:7} {i['name']} {i.get('err') or ''}"[:200],flush=True)
print('health',json.dumps({k:v for k,v in s.j('GET','/api/health').items() if 'em' in k or 'am' in k})); s.kill(True)
