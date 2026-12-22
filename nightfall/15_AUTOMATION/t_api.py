from nf import *; import threading,concurrent.futures as cf,statistics as st
R=[r['route'] for r in json.load(open(LAB+'/01_ARCHITECTURE/routes.json',encoding='utf-8-sig')) if r['route'] not in('/api/quit','/api/ai/pull','/api/ai/install')]
D='API'; s=Srv(); time.sleep(6)
af=s.sd+'/audit.jsonl'
def alines():
    try: return [json.loads(x) for x in open(af,encoding='utf-8-sig') if x.strip()]
    except Exception: return []
def snap(): return {f:os.path.getmtime(f) for f in glob.glob(s.sd+'/**',recursive=True) if os.path.isfile(f)}
READ=('Consulte','Terminée','Actualisation')
eff={'GET':[],'POST{}':[]}
for lab,m,b in(('GET','GET',None),('POST{}','POST',{})):
    for r in R:
        n=len(alines()); x=s.req(m,r,b,to=40); new=[a for a in alines()[n:] if not str(a.get('status','')).startswith(READ)]
        if new and x[0]<400: eff[lab].append((r,new[0]['action']+' / '+str(new[0]['status'])))
json.dump(eff,open(LAB+'/06_API_TESTS/effets.json','w'),ensure_ascii=False,indent=1)
print('GET avec action :'); [print('  ',e) for e in eff['GET']]; print('POST {} avec action :'); [print('  ',e) for e in eff['POST{}']]
s.req('POST','/api/panic',{'on':True}); a=s.j('GET','/api/panic').get('panic'); s.req('POST','/api/panic',{}); b=s.j('GET','/api/panic').get('panic')
ck('API-001',D,"Arrêt d'urgence : une demande vide ne doit pas le lever",a is True and b is True,'reste actif',f'avant={a} après demande vide={b}','P1',"POST /api/panic {on:true} puis POST /api/panic {}")
s.req('POST','/api/panic',{'on':True}); s.req('POST','/api/panic',{'on':'false'}); b2=s.j('GET','/api/panic').get('panic'); note('API-002',D,"Arrêt d'urgence : on=\"false\" (texte)",'PASS' if b2 else 'FAIL','interprété sans ambiguïté',f'panic={b2} (le texte « false » vaut vrai en PowerShell ; ici le côté sûr)'); s.req('POST','/api/panic',{'on':False})
for i,(n,b,h) in enumerate([('JSON coupé','{"a":',{}),('texte brut','bonjour',{}),('XML','<a/>',{'Content-Type':'text/xml'}),('UTF-8 invalide',b'\xff\xfe\xfa{"a":1}',{}),('imbrication 3000','['*3000+']'*3000,{}),('trop gros 3 Mo','{"a":"'+'x'*3000000+'"}',{})]):
    x=s.req('POST','/api/maintenance',b,h=h); ck(f'API-01{i}',D,f'Corps invalide : {n} → refus 4xx',400<=x[0]<500,'4xx',f'{x[0]} {x[1][:110]}','P3')
x=s.req('GET','/api/nexistepas'); ck('API-020',D,'Route inconnue',x[0]==404,'404',x[0],'P3')
for m in('PUT','DELETE','PATCH','HEAD'): x=s.req(m,'/api/settings'); ck('API-021'+m,D,f'Méthode {m} refusée',x[0]==405,'405',x[0],'P3')
# connexions bloquées (slowloris) par un programme local sans jeton, puis avec jeton
def hold(n,tok):
    L=[]
    for _ in range(n):
        k=socket.create_connection(('127.0.0.1',s.port),5); k.sendall((f'POST /api/maintenance HTTP/1.1\r\nHost: 127.0.0.1:{s.port}\r\n'+(f'X-Stony-Token: {s.tok}\r\n' if tok else '')+'Content-Type: application/json\r\nContent-Length: 500\r\n\r\n{').encode()); L.append(k)
    time.sleep(1.5); t=s.req('GET','/api/health',to=12); [k.close() for k in L]; time.sleep(1); return t
x=hold(30,False); ck('API-030',D,'30 connexions bloquées SANS jeton : STONY AI répond encore',x[0]==200,'200',f'{x[0]} en {x[3]:.0f} ms','P1')
x=hold(12,True); ck('API-031',D,'12 connexions bloquées AVEC jeton (page figée, câble coupé)',x[0]==200,'200',f'{x[0]} en {x[3]:.0f} ms','P2'); y=s.req('GET','/api/health',to=20); ck('API-032',D,'Reprise après libération des connexions',y[0]==200,'200',f'{y[0]} en {y[3]:.0f} ms','P1')
# concurrence
s.req('GET','/api/health'); res={}
for n in(1,5,20,50):
    with cf.ThreadPoolExecutor(n) as ex: v=list(ex.map(lambda i:s.req('GET',['/api/metrics','/api/alerts','/api/settings','/api/maintenance'][i%4],to=60),range(n*8)))
    ms=sorted(q[3] for q in v); res[n]=dict(n=len(ms),err=sum(q[0]!=200 for q in v),med=round(st.median(ms),1),p95=round(ms[int(len(ms)*.95)],1),max=round(ms[-1],1))
json.dump(res,open(LAB+'/09_STRESS_TESTS/concurrence.json','w'),indent=1); ck('STR-001','H-Fiabilité','Appels simultanés 1/5/20/50 : aucune erreur',all(v['err']==0 for v in res.values()),'0 erreur',res,'P1')
# écritures simultanées du même réglage
with cf.ThreadPoolExecutor(20) as ex: v=list(ex.map(lambda i:s.req('POST','/api/maintenance',{'enabled':False,'hoursFrom':i%23,'hoursTo':(i%23)+1}),range(80)))
f=json.load(open(s.sd+'/maintenance.json',encoding='utf-8-sig')); ck('STR-002','H-Fiabilité','80 écritures simultanées : fichier de réglages intact',f['hoursTo']==f['hoursFrom']+1 and all(q[0]==200 for q in v),'cohérent',f"{f['hoursFrom']}-{f['hoursTo']}, erreurs={sum(q[0]!=200 for q in v)}",'P1')
with cf.ThreadPoolExecutor(20) as ex: v=list(ex.map(lambda i:s.req('POST','/api/memory',{'text':f'souvenir {i}'}),range(40)))
n=len(s.j('GET','/api/memory').get('items',[])); ck('STR-003','H-Fiabilité','40 souvenirs ajoutés en même temps : aucun perdu',n>=40,'40',n,'P1')
v=s.j('GET','/api/audit/verify'); ck('STR-004','H-Fiabilité',"Journal chaîné intact après la charge",v.get('ok') is True,'ok',v,'P2')
print('vivant',s.alive()); s.kill(True)
