from nf import *; import stat,threading
R=[r['route'] for r in json.load(open(LAB+'/01_ARCHITECTURE/routes.json',encoding='utf-8-sig'))]
s=Srv(test=False); D='C-Sécurité'
print('mode réel, port',s.port,'démarrage %.1fs'%s.start)
pg=s.req('GET','/',tok=False); ck('SEC-001',D,'La page ne contient pas le jeton (mode réel)',s.tok not in pg[1],'jeton absent','présent' if s.tok in pg[1] else 'absent','P0')
bad=[(m,r,c) for r in R for m in('GET','POST') if (c:=s.req(m,r,'{}' if m=='POST' else None,tok=False)[0])!=403]
ck('SEC-002',D,f'{len(R)} routes x GET/POST sans jeton : toutes refusées',not bad,'403 partout',f'{len(R)*2} essais, non refusés : {bad[:5]}','P0')
bad=[r for r in R[:60] if s.req('GET',r,tok='0'*len(s.tok))[0]!=403]; ck('SEC-003',D,'Faux jeton refusé',not bad,'403',bad,'P0')
c=s.req('GET','/api/settings',tok=s.tok.upper())[0]; note('SEC-004',D,'Jeton comparé sans tenir compte des majuscules','PASS','information',f'jeton en majuscules -> {c} (hexadécimal : aucune perte réelle de sécurité)')
for i,h in enumerate(['evil.com',f'evil.com:{s.port}','127.0.0.1.evil.com',f'[::1]:{s.port}','0.0.0.0']):
    r=s.req('GET','/',tok=False,h={'Host':h}); ck(f'SEC-01{i}',D,f'Host « {h} » refusé (DNS rebinding)',r[0] in(400,403,404),'400/403/404',r[0],'P1')
r=s.req('POST','/api/settings','{}',tok=False,h={'Origin':'https://evil.com','Content-Type':'text/plain'}); ck('SEC-020',D,'Requête d\'un site web malveillant (POST simple, sans jeton)',r[0]==403,'403',r[0],'P0')
r=s.req('OPTIONS','/api/settings',tok=False,h={'Origin':'https://evil.com','Access-Control-Request-Method':'POST','Access-Control-Request-Headers':'x-stony-token'}); cors=[k for k in r[2] if k.lower().startswith('access-control')]; ck('SEC-021',D,'Préflight CORS : aucune autorisation donnée à un autre site',not cors,'aucun en-tête CORS',f'{r[0]} {cors}','P0')
r=s.req('GET','/api/health',h={'Origin':'https://evil.com'}); ck('SEC-022',D,'Origin étrangère AVEC bon jeton (défense en profondeur)',r[0]==403,'403',f'{r[0]} (le jeton seul protège ; Origin non vérifiée)','P4')
H=s.req('GET','/',tok=False)[2]; need=['Content-Security-Policy','X-Frame-Options','X-Content-Type-Options','Referrer-Policy']; ck('SEC-023',D,'En-têtes de protection de la page',all(k in H for k in need),need,[k for k in need if k not in H] or 'tous présents')
_c={k.lower():v for k,v in H.items()}['content-security-policy'].split('script-src')[1].split(';')[0]; ck('SEC-024',D,"CSP : seuls les scripts livrés s'exécutent (empreintes, ni unsafe-inline ni unsafe-eval)",'unsafe-inline' not in _c and 'unsafe-eval' not in _c and 'sha256-' in _c,'empreintes seulement',_c[:120],'P3')
trav=['/../StonyAI.ps1','/..%2f..%2fetc/passwd','/%2e%2e/StonyAI.ps1','/assets/../StonyAI.ps1','/ui/../../etc/passwd','/logo.png/../../StonyAI.ps1','/StonyAI.ps1','/session.token','/assets/stony-logo.ico','/....//StonyAI.ps1']
bad=[]
for t in trav:
    sk=socket.create_connection(('127.0.0.1',s.port),5); sk.settimeout(8); sk.sendall(f'GET {t} HTTP/1.1\r\nHost: 127.0.0.1:{s.port}\r\nConnection: close\r\n\r\n'.encode()); d=b''
    try:
        while (x:=sk.recv(65536)): d+=x
    except Exception: pass
    if b'AppVersion' in d or b'root:' in d or d.startswith(b'HTTP/1.1 200'): bad.append(t)
ck('SEC-030',D,'Lecture de fichiers par chemin piégé (10 variantes, sans jeton)',not bad,'aucun fichier servi',bad or 'aucun','P0')
ls=[l.split()[1] for l in subprocess.run(['netstat','-ano','-p','TCP'],capture_output=True,text=True).stdout.splitlines() if 'LISTENING' in l and f':{s.port} ' in l] if os.name=='nt' else [l.split()[1] for l in open('/proc/net/tcp') if l.split()[3]=='0A' and l.split()[1].endswith(':%04X'%s.port)]; ck('SEC-031',D,'Écoute uniquement sur ce PC',ls and all(x.startswith('0100007F') or x.startswith('127.0.0.1') for x in ls),'127.0.0.1',ls,'P0')
m=oct(stat.S_IMODE(os.stat(s.sd+'/session.token').st_mode)); note('SEC-032',D,'Droits du fichier session.token','NOT TESTED','lisible par le seul compte',f'Linux : {m} ; sous Windows ce sont les droits de %APPDATA% : à vérifier sous Windows')
# fichiers hors des dossiers autorisés
secret=s.t+'/secret.txt'; _f=open(secret,'w'); _f.write('TOPSECRET-NF'); _f.close(); tries=[]
for r in ['/api/files/reveal','/api/space/reveal','/api/report/open','/api/file/open','/api/access','/api/files/preview','/api/skills','/api/settings/import','/api/data/restore','/api/backup/restore','/api/report/html','/api/newpc','/api/image']:
    if r in R:
        for b in ({'path':secret},{'path':'/etc/passwd'},{'file':secret},{'name':'../../secret.txt'},{'name':secret}):
            x=s.req('POST',r,b); tries.append(r)
            if 'TOPSECRET' in x[1] or 'root:x' in x[1]: bad.append((r,b))
ck('SEC-033',D,f'Contenu d\'un fichier non autorisé jamais renvoyé ({len(tries)} essais)',not bad,'jamais',bad or 'jamais','P0')
# secrets dans les réponses
keyval='xai-NIGHTFALLSECRET1234567890'; s.req('POST','/api/settings',{'ollamaUrl':'http://127.0.0.1:11434','model':'llama3.2:1b','provider':'xai','cloudModel':'grok-4','cloudConsent':True,'providerApiKey':keyval,'xaiKey':keyval,'apiKey':keyval,'autonomy':'approved'}); leak=[r for r in R if r not in('/api/quit',) and 'NIGHTFALLSECRET' in s.req('GET',r,to=20)[1]]
ck('SEC-034',D,"Clé d'IA jamais renvoyée par une route GET",not leak,'aucune fuite',leak or 'aucune fuite','P0')
fl=[f for f in glob.glob(s.sd+'/**',recursive=True) if os.path.isfile(f) and b'NIGHTFALLSECRET' in open(f,'rb').read()]; ck('SEC-035',D,"Clé d'IA jamais écrite en clair sur le disque",not fl,'aucun fichier',fl or 'aucun','P0')
print('vivant',s.alive()); s.kill(True)
