from nf import *; import threading,shutil
D='H-Fiabilité'
# 1. lecture pendant écriture : réglage lu faux ?
s=Srv(); time.sleep(3); s.req('POST','/api/maintenance',{'enabled':False,'hoursFrom':3,'hoursTo':9}); stop=[0]; wrong=[]; n=[0]
def rd():
    while not stop[0]:
        v=s.j('GET','/api/maintenance'); n[0]+=1
        if v.get('hoursFrom')!=3: wrong.append(v.get('hoursFrom',v.get('_code')))
T=[threading.Thread(target=rd) for _ in range(4)]; [t.start() for t in T]
for i in range(150): s.req('POST','/api/maintenance',{'enabled':False,'hoursFrom':3,'hoursTo':9})
stop[0]=1; [t.join() for t in T]; ck('CHA-001',D,"Lire un réglage pendant qu'il est enregistré",not wrong,'toujours la bonne valeur',f'{len(wrong)} lectures fausses sur {n[0]} : {wrong[:5]}','P1')
# remplir toutes les données
for i in range(5): s.req('POST','/api/memory',{'text':f'souvenir {i}'})
s.req('POST','/api/skills',{'title':'Test','instruction':'Lire les notes et résumer.'}); s.req('POST','/api/onboarding',{'maintenance':False,'digest':True}); s.req('POST','/api/settings',{'ollamaUrl':'http://127.0.0.1:11434','model':'llama3.2:1b','numCtx':1536,'numPredict':220,'temperature':0.2,'useContext':True,'autonomy':'approved','autopilot':False})
for r in [r['route'] for r in json.load(open(LAB+'/01_ARCHITECTURE/routes.json',encoding='utf-8-sig'))]:
    if r not in('/api/quit',): s.req('GET',r,to=40)
# 2. arrêt brutal pendant des écritures
def wr():
    for i in range(400):
        if s.req('POST','/api/memory',{'text':f'pendant arret {i}'},to=5)[0]<0: break
t=threading.Thread(target=wr); t.start(); time.sleep(1.0); tue(s.p.pid); s.p.wait(); t.join()
base=s.t; bad=[]
for f in glob.glob(s.sd+'/*.json'):
    try: json.load(open(f,encoding='utf-8-sig'))
    except Exception as x: bad.append(os.path.basename(f)+': '+str(x)[:40])
ck('CHA-002',D,'Arrêt brutal pendant une écriture : aucun fichier abîmé',not bad,'0',bad or f"{len(glob.glob(s.sd+'/*.json'))} fichiers JSON valides",'P1')
t0=time.time(); s2=Srv(data=base); ck('CHA-003',D,'Redémarrage après arrêt brutal',s2.alive(),'redémarre',f"{s2.start:.1f} s, souvenirs={len(s2.j('GET','/api/memory').get('items',[]))}",'P1'); 
o=subprocess.run(['pgrep','-fa',base],capture_output=True,text=True).stdout; s2.kill(True); time.sleep(1)
ck('CHA-004',D,"Fermeture propre : aucun processus ni jeton laissé",s2.p.poll() is not None and not os.path.exists(s2.sd+'/session.token'),'rien',f"jeton présent={os.path.exists(s2.sd+'/session.token')}",'P2')
# 3. chaque fichier de données abîmé, un par un
files=[f for f in glob.glob(base+'/STONY AI/**',recursive=True) if os.path.isfile(f) and f.endswith(('.json','.jsonl')) ]
print(len(files),'fichiers de données'); res=[]
for f in sorted(files):
    rel=os.path.relpath(f,base+'/STONY AI')
    if '/' in rel: continue
    for kind,data in(('coupé',b'{"a":[1,'),('vide',b''),('zéros',b'\0'*200),('mauvais type',b'[1,"x",null]')):
        if kind!='coupé' and rel not in('settings.json','maintenance.json','notif.json','autofix.json','memory.json'): continue
        d=tempfile.mkdtemp(prefix='nf-c-'); shutil.rmtree(d); shutil.copytree(base,d,ignore=shutil.ignore_patterns('Tmp','sortie.txt')); open(d+'/STONY AI/'+rel,'wb').write(data)
        z=Srv(data=d,wait=40); ok=z.p.poll() is None and z.tok is not None
        c={r:z.req('GET',r,to=30)[0] for r in('/api/health','/api/settings','/api/maintenance','/api/alerts','/api/activity','/api/memory','/api/skills','/api/routines','/api/checks')} if ok else {}
        e=[k for k,v in c.items() if v>=500 or v<0]; res.append(dict(fichier=rel,cas=kind,demarre=ok,erreurs=e)); 
        if not ok or e: print('  !!',rel,kind,'démarre' if ok else 'NE DÉMARRE PAS',e,flush=True)
        z.kill(); shutil.rmtree(d,ignore_errors=True)
json.dump(res,open(LAB+'/09_STRESS_TESTS/fichiers-abimes.json','w'),ensure_ascii=False,indent=1)
b=[r for r in res if not r['demarre'] or r['erreurs']]; ck('CHA-010',D,f'{len(res)} démarrages avec un fichier de données abîmé',not b,'démarre et répond',f'{len(b)} problème(s) : {[(x["fichier"],x["cas"],x["erreurs"]) for x in b][:8]}','P1')
# 4. réglages abîmés : prévient-il l'utilisateur ?
d=base; open(d+'/STONY AI/settings.json','wb').write(b'{"a":'); [os.remove(x) for x in glob.glob(d+'/STONY AI/settings.json.bak')]
z=Srv(data=d); r=z.req('GET','/api/settings'); er=open(z.sd+'/errors.log').read() if os.path.exists(z.sd+'/errors.log') else ''; w='settings' in er.lower() or 'réglages' in er.lower() or 'illisible' in r[1]; ck('CHA-011',D,'Réglages illisibles et sans copie : perte signalée',w,'message ou journal','signalé' if w else 'retour silencieux aux valeurs par défaut','P3'); z.kill(True)
# 5. port occupé
k=[]; 
for p in range(47800,47806):
    q=socket.socket(); q.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
    try: q.bind(('127.0.0.1',p)); q.listen(1); k.append(q)
    except Exception: pass
z=Srv(); ck('CHA-020',D,f'{len(k)} ports déjà pris',z.alive(),'choisit un autre port',f'port {z.port}','P1'); z.kill(True); [q.close() for q in k]
# 6. disque plein simulé : dossier de données en lecture seule impossible en root -> petit système de fichiers
note('CHA-030',D,'Disque plein pendant une écriture','NOT TESTED','message clair, aucune perte','le bac à sable ne permet pas de monter un petit disque ; à faire dans une machine virtuelle Windows')
note('CHA-031',D,'Coupure de courant réelle pendant une écriture','NOT TESTED','aucune perte','demande une machine virtuelle')
