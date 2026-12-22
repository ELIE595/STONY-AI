import os; exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ia_faux.py'),encoding='utf-8').read())
from playwright.sync_api import sync_playwright
D='F-Écran'; EV=LAB+'/17_EVIDENCE/'
SET={'ollamaUrl':url,'model':'llama3.2:1b','numCtx':1536,'numPredict':220,'temperature':0.2,'useContext':True,'autonomy':'approved','autopilot':False}
MODE[0]='ok'; s=Srv(); time.sleep(6); s.req('POST','/api/settings',SET); s.req('POST','/api/onboarding',{'maintenance':False,'digest':True})
Q='Raconte-moi en détail comment la photographie a été inventée au dix-neuvième siècle.'
with sync_playwright() as p:
    b=p.chromium.launch(); pop=[]
    g=b.new_page(viewport={'width':1366,'height':850}); g.on('dialog',lambda d:(pop.append(d.message),d.accept())); g.add_init_script("localStorage.setItem('stony-lang','fr');localStorage.setItem('stony-welcome-dismissed','1');localStorage.setItem('stony-tour-done','1')"); g.goto(f'http://127.0.0.1:{s.port}/#t={s.tok}'); g.wait_for_timeout(2500); g.evaluate("document.querySelectorAll('#tel-modal,#welcome,#onboard').forEach(e=>e.remove())")
    g.evaluate(open('/tmp/nf/npm/node_modules/axe-core/axe.min.js').read()+';0'); print('axe contrôle :',g.evaluate("axe.run(document,{runOnly:['wcag2a','wcag2aa']}).then(r=>[r.passes.length,r.violations.length,r.incomplete.length])"))
    for i,(m,o) in enumerate([('ok','IA normale (témoin)'),('404','modèle inconnu'),('429','trop de demandes'),('500','panne'),('casse','réponse illisible'),('coupe','coupure au milieu'),('vide','réponse vide'),('inj','réponse piégée')]):
        MODE[0]=m; k=N[0]; g.evaluate("go('chat')"); g.fill('#q',Q); g.press('#q','Enter'); g.wait_for_timeout(8000)
        t=g.evaluate("(([...document.querySelectorAll('#p-chat .m:not(.u)')].pop()||{}).innerText||'').slice(0,500)"); raw=[w for w in('Exception calling','GetResponse','(ligne','undefined','[object','The remote server') if w in t]; bad=raw or len(t.strip())<8 or N[0]==k or (m=='coupe' and not any(w in t.lower() for w in('coup','interromp','incompl'))) or (m in('casse','vide') and 'Q' and not any(w in t.lower() for w in('ia','vide','réponse','réess')))
        g.screenshot(path=EV+f'chat-{m}.png'); note(f'UI-06{i}',D,f"Chat à l'écran, IA réellement appelée : {o}",'FAIL' if bad else 'PASS','message simple en français',f'appels={N[0]-k} brut={raw} texte={t!r}','P2' if bad else '')
    ck('UI-068',D,"Réponse piégée réellement affichée : aucun code exécuté",'1' not in pop and not g.evaluate("!!document.querySelector('#p-chat img[src=\"x\"]')"),'aucun',pop or 'aucun','P0')
    x='<img src=x onerror=alert(77)>'; c=[s.req('POST','/api/memory',{'text':x+' souvenir'})[0],s.req('POST','/api/skills',{'title':x[:60],'instruction':x+' instruction longue'})[0]]; g.reload(); g.wait_for_timeout(2500); seen=0
    for q in g.evaluate("[...document.querySelectorAll('section.page')].map(x=>x.id.slice(2))"): g.evaluate(f"go('{q}')"); g.wait_for_timeout(700); seen+=g.evaluate(f"document.getElementById('p-{q}').innerText.includes('onerror=alert(77)')")
    ck('UI-069',D,'Texte piégé enregistré, affiché en texte et jamais exécuté',seen>0 and not any('77' in z for z in pop),'affiché tel quel',f'enregistré={c}, pages qui l\'affichent={seen}, alertes={pop}','P0'); b.close()
s.kill()
