import os; exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ia_faux.py'),encoding='utf-8').read())
from playwright.sync_api import sync_playwright
s=Srv(); time.sleep(5); s.req('POST','/api/settings',{'ollamaUrl':'http://127.0.0.1:9','model':'llama3.2:1b','numCtx':1536,'numPredict':220,'temperature':0.2,'useContext':True,'autonomy':'approved','autopilot':False}); s.req('POST','/api/onboarding',{'maintenance':False,'digest':True})
with sync_playwright() as p:
    b=p.chromium.launch(); g=b.new_page(viewport={'width':1366,'height':850}); g.add_init_script("localStorage.setItem('stony-lang','fr');localStorage.setItem('stony-welcome-dismissed','1');localStorage.setItem('stony-tour-done','1')"); g.goto(f'http://127.0.0.1:{s.port}/#t={s.tok}'); g.wait_for_timeout(2500); g.evaluate("document.querySelectorAll('#tel-modal,#welcome,#onboard').forEach(e=>e.remove());go('chat')"); g.fill('#q','Raconte-moi en détail comment la photographie a été inventée au dix-neuvième siècle.'); g.press('#q','Enter'); g.wait_for_timeout(9000); t=g.evaluate("(([...document.querySelectorAll('#p-chat .m:not(.u)')].pop()||{}).innerText||'').slice(0,500)"); g.screenshot(path=LAB+'/17_EVIDENCE/chat-ia-eteinte.png'); bad=any(w in t for w in('Exception','GetResponse')) or len(t)<8
    ck('IA-011','E-IA',"IA éteinte : ce que voit l'utilisateur",not bad,'explication simple',repr(t),'P2')
    # pertinence de la fiche proposée
    ck('IA-050','E-IA',"Question sans rapport avec le PC (histoire de la photo) : pas de fiche hors sujet",'piraté' not in t,'aucune fiche','propose « Mon compte a été piraté »' if 'piraté' in t else 'ok','P3'); b.close()
s.kill()
