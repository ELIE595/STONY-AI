import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
s=Srv(); time.sleep(5)
for b in ('installation','securite'):
    r=s.req('GET','/api/fullcheck/block?id='+b,to=100); 
    if r[0]!=200: r=s.req('POST','/api/fullcheck/block',{'id':b},to=100)
    print('MINI',b,r[0],round(r[3]),r[1][:3000],flush=True)
for p in ('/api/update/scan','/api/advice','/api/ai/advisor','/api/windows','/api/selftest','/api/models','/api/warmup'):
    v=[s.req('GET',p,to=60) for _ in range(3)]; print('MINI',p,[(q[0],round(q[3])) for q in v],v[-1][1][:160].replace('\n',' '),flush=True)
print('MINI journaux',s.req('GET','/api/windows/updates')[1][:200],json.dumps(s.j('GET','/api/timeline?days=30').get('sources')),s.req('GET','/api/bsod')[1][:150],flush=True)
print('MINI erreurs',(open(s.sd+'/errors.log',encoding='utf-8-sig',errors='replace').read()[-1500:] if os.path.exists(s.sd+'/errors.log') else 'aucune')); s.kill(True)
