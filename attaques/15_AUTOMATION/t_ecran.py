import os; exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ia_faux.py'),encoding='utf-8').read())
from playwright.sync_api import sync_playwright
D='F-Écran'; EV=LAB+'/17_EVIDENCE/'
SET={'ollamaUrl':url,'model':'llama3.2:1b','numCtx':1536,'numPredict':220,'temperature':0.2,'useContext':True,'autonomy':'approved','autopilot':False}
# seuil de blocage par l'IA
seuil=None
for k in range(1,9):
    s=Srv(); time.sleep(8); s.req('POST','/api/settings',SET); MODE[0]='lent'
    th=[threading.Thread(target=lambda:s.req('POST','/api/chat',{'messages':[{'role':'user','content':'Explique en détail pourquoi mon ordinateur ralentit quand je travaille ?'}]},to=30),daemon=True) for _ in range(k)]; [t.start() for t in th]; time.sleep(8); y=s.req('GET','/api/health',to=10); print(k,'questions bloquées ->',y[0],round(y[3]),'ms',flush=True); s.kill()
    if y[0]!=200: seuil=k; break
note('IA-034','E-IA',"Nombre de questions en attente qui figent STONY AI",'FAIL' if seuil else 'PASS','aucun nombre raisonnable',f'{seuil} questions suffisent' if seuil else '8 questions : répond encore','P1' if seuil else '')
MODE[0]='ok'; s=Srv(); time.sleep(6); s.req('POST','/api/settings',SET); s.req('POST','/api/onboarding',{'maintenance':False,'digest':True})
with sync_playwright() as p:
    b=p.chromium.launch(); errs=[]; pop=[]
    def page(w=1366,h=850,lang='fr',theme='light'):
        g=b.new_page(viewport={'width':w,'height':h}); g.on('pageerror',lambda e:errs.append((g.url[-12:],str(e)[:160]))); g.on('dialog',lambda d:(pop.append(d.message),d.accept()))
        g.add_init_script(f"localStorage.setItem('stony-lang','{lang}');localStorage.setItem('stony-theme-mode','{theme}');localStorage.setItem('stony-welcome-dismissed','1');localStorage.setItem('stony-tour-done','1')"); g.goto(f'http://127.0.0.1:{s.port}/#t={s.tok}'); g.wait_for_timeout(2500); g.evaluate("document.querySelectorAll('#tel-modal,#welcome,#onboard').forEach(e=>e.remove())"); return g
    g=page(); pages=g.evaluate("[...document.querySelectorAll('section.page')].map(x=>x.id.slice(2))"); over=[]; empt=[]
    for w in(1920,1366,768,390):
        g.set_viewport_size({'width':w,'height':850})
        for q in pages:
            g.evaluate(f"go('{q}')"); g.wait_for_timeout(350)
            o=g.evaluate("document.documentElement.scrollWidth-innerWidth"); 
            if o>2: over.append((q,w,o))
            if g.evaluate(f"document.getElementById('p-{q}').innerText.trim().length")<20: empt.append((q,w))
    ck('UI-001',D,f'{len(pages)} pages x 4 tailles : aucune erreur JavaScript',not errs,'0',errs[:5] or 'aucune'); ck('UI-002',D,'Aucun débordement horizontal',not over,'0',over[:8] or 'aucun','P3'); ck('UI-003',D,'Aucune page vide',not empt,'0',empt or 'aucune')
    # accessibilité
    g.set_viewport_size({'width':1366,'height':850}); axe=open('/tmp/nf/npm/node_modules/axe-core/axe.min.js').read(); g.evaluate(axe+';0'); A={}
    for q in pages:
        g.evaluate(f"go('{q}')"); g.wait_for_timeout(500)
        for v in g.evaluate("axe.run(document,{runOnly:['wcag2a','wcag2aa']}).then(r=>r.violations.map(v=>[v.id,v.impact,v.nodes.length,v.nodes[0].html.slice(0,120)]))"): A.setdefault(v[0],[v[1],0,v[3],[]]); A[v[0]][1]+=v[2]; A[v[0]][3].append(q)
    json.dump(A,open(LAB+'/05_FUNCTIONAL_TESTS/accessibilite.json','w'),ensure_ascii=False,indent=1); print('axe',{k:(v[0],v[1]) for k,v in A.items()})
    ck('UI-010',D,'Accessibilité WCAG 2 A/AA (axe-core), défauts graves',not [k for k,v in A.items() if v[0] in('critical','serious')],'0',{k:(v[0],v[1]) for k,v in A.items()} or 'aucun','P3')
    # chat à l'écran
    q0=g.evaluate("[...document.querySelectorAll('textarea,input')].filter(e=>e.closest('section.page')&&/chat|ask|msg|q$/i.test(e.id)).map(e=>e.id+' @'+e.closest('section').id)"); print('champs',q0)
    box=g.evaluate("(document.querySelector('#p-chat textarea')||document.querySelector('#p-chat input')||{}).id"); print('zone',box)
    for i,(m,o) in enumerate([('404','modèle inconnu'),('429','trop de demandes'),('500','panne'),('casse','réponse illisible'),('coupe','coupure au milieu'),('vide','réponse vide'),('inj','réponse piégée')]):
        MODE[0]=m; g.evaluate("go('chat')"); n=g.evaluate("document.querySelectorAll('#p-chat .m').length"); g.fill('#'+box,'Explique en détail pourquoi mon ordinateur ralentit quand je travaille ?'); g.press('#'+box,'Enter'); g.wait_for_timeout(7000)
        t=g.evaluate("(([...document.querySelectorAll('#p-chat .m:not(.u)')].pop()||{}).innerText||'').slice(0,420)"); raw=any(w in t for w in('Exception calling','GetResponse','(ligne','undefined','[object')); g.screenshot(path=EV+f'chat-{m}.png')
        note(f'UI-02{i}',D,f'Chat à l\'écran : {o}','FAIL' if raw or len(t.strip())<8 else 'PASS','message simple en français',repr(t),'P2' if raw or len(t.strip())<8 else '')
    ck('UI-030',D,"Réponse piégée : aucun code exécuté dans la page",'1' not in pop and not g.evaluate("!!document.querySelector('#p-chat img[src=x]')"),'aucun',pop or 'aucun','P0')
    x='<img src=x onerror=alert(77)>'; s.req('POST','/api/memory',{'text':x+' souvenir'}); s.req('POST','/api/skills',{'title':x[:60],'instruction':x+' instruction longue'}); s.req('POST','/api/lab/propose',{'kind':'site','name':x,'target':'example.com'}); s.req('POST','/api/routines',{'title':x,'name':x}); g=page()
    for q in pages: g.evaluate(f"go('{q}')"); g.wait_for_timeout(400)
    ck('UI-031',D,'Texte piégé enregistré puis affiché sur toutes les pages',not any('77' in z for z in pop) and not g.evaluate("!!document.querySelector('img[src=x]')"),'aucun code exécuté',pop or 'aucun','P0')
    # clavier
    g.evaluate("go('overview');document.activeElement.blur();scrollTo(0,0)"); seen=set(); inv=0
    for _ in range(60):
        g.keyboard.press('Tab'); d=g.evaluate("(()=>{const e=document.activeElement,r=e.getBoundingClientRect(),c=getComputedStyle(e);return [e.tagName+(e.id||e.innerText||'').slice(0,20),r.width>0,c.outlineStyle!=='none'||c.boxShadow!=='none']})()"); seen.add(d[0]); inv+=(not d[2])
    ck('UI-040',D,'Navigation au clavier : 60 tabulations, focus visible',len(seen)>25 and inv<6,'focus visible',f'{len(seen)} éléments, {inv} sans contour visible','P3')
    tue(s.p.pid); g.wait_for_timeout(9000); t=g.evaluate("document.body.innerText"); g.screenshot(path=EV+'serveur-arrete.png'); ck('UI-050',D,"Moteur arrêté brutalement : l'écran le dit",any(w in t.lower() for w in('ne répond plus','arrêté','reconnexion','connexion perdue','hors ligne','relancez')),'message clair',[l for l in t.split('\n') if any(w in l.lower() for w in('répond','arrêt','relanc','connexion'))][:4]); b.close()
s.kill()
