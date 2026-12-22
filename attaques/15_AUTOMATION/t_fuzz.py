from nf import *; import random,threading,concurrent.futures as cf
random.seed(20261223); D='G-Fuzzing'
R=[r['route'] for r in json.load(open(LAB+'/01_ARCHITECTURE/routes.json',encoding='utf-8-sig'))]
SKIP={'/api/quit','/api/ai/pull','/api/ai/install'}
KEYS=['id','path','name','text','q','task','nonce','pid','mode','on','enabled','url','kind','action','key','keys','tool','args','title','days','file','target','code','lower','confirm','hours']
def U(n): return ''.join(random.choice("'\"`$(){};|&<>%\\/\0\n\téàç漢字🙂‮٣") for _ in range(n))
def V():
    return random.choice([None,True,False,0,-1,2**31,2**63,-2**40,1e308,'',' ','null','../../../etc/passwd','C:\\Windows\\System32\\config\\SAM','\\\\serveur\\x','file:///etc/passwd','javascript:alert(1)',"'; Remove-Item x; '",'$(Get-Process)','`whoami`','<img src=x onerror=1>','A'*5000,U(12),[],{},[[]],[{}],[None,1,'x'],{'a':{'b':{'c':[1,{'d':None}]}}},'2026-13-45','NaN'])
s=Srv(); print('démarré',s.start); rows=[]; bad5=[]; slow=[]; dead=[]
def one(r,m,b,lab):
    x=s.req(m,r,b,to=45); rows.append(dict(route=r,methode=m,cas=lab,code=x[0],ms=round(x[3]),entree=(b if isinstance(b,str) else json.dumps(b,ensure_ascii=False) if b is not None else '')[:300],reponse=x[1][:220]))
    if x[0]>=500: bad5.append(rows[-1])
    if x[0]<0: dead.append(rows[-1])
    if x[3]>10000: slow.append(rows[-1])
t0=time.time()
for i,r in enumerate(R):
    if r in SKIP: continue
    one(r,'GET',None,'get'); one(r,'POST','','vide'); one(r,'POST','{"a":','json coupé'); one(r,'POST','[]','tableau'); one(r,'POST','null','null')
    for k in range(4): one(r,'POST',{x:V() for x in random.sample(KEYS,random.randint(3,12))},f'aleatoire{k}')
    if r.endswith('/panic'): s.req('POST',r,{'on':False})
    if s.p.poll() is not None: note('FUZ-000',D,'Le serveur survit','FAIL','vivant',f'arrêté après {r}','P0'); break
json.dump(rows,open(LAB+'/13_FUZZ_TESTS/resultats-fuzz.json','w'),ensure_ascii=False,indent=0)
from collections import Counter
print(len(rows),'requêtes en %.0fs'%(time.time()-t0),Counter(r['code'] for r in rows))
ck('FUZ-001',D,f'Le serveur survit à {len(rows)} entrées absurdes (graine 20261223)',s.alive(),'vivant','vivant' if s.alive() else 'mort','P0')
ck('FUZ-002',D,'Aucune requête sans réponse',not dead,'0',f"{len(dead)} : {[(d['route'],d['cas']) for d in dead][:12]}",'P1')
ck('FUZ-003',D,'Aucune erreur interne 5xx',not bad5,'0',f"{len(bad5)} sur {len(set(b['route'] for b in bad5))} routes",'P2')
ck('FUZ-004',D,'Aucune réponse de plus de 10 s',not slow,'0',f"{[(d['route'],d['ms']) for d in slow][:10]}",'P2')
g={}
for b in bad5: g.setdefault((b['reponse'][:150]),[]).append((b['route'],b['methode'],b['cas']))
for k,v in sorted(g.items(),key=lambda z:-len(z[1]))[:45]: print(len(v),k,'|',v[:4])
print('fichiers créés hors zone :',[f for f in glob.glob(APP+'/**',recursive=True) if os.path.isfile(f) and os.path.getmtime(f)>t0][:5]); print(open(s.sd+'/errors.log',encoding='utf-8',errors='replace').read()[-1500:] if os.path.exists(s.sd+'/errors.log') else ''); s.kill(True)
