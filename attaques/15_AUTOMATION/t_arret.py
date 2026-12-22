from nf import *; from playwright.sync_api import sync_playwright
s=Srv(); time.sleep(4)
with sync_playwright() as p:
    b=p.chromium.launch(); g=b.new_page(viewport={'width':1366,'height':850}); g.add_init_script("localStorage.setItem('stony-lang','fr');localStorage.setItem('stony-welcome-dismissed','1');localStorage.setItem('stony-tour-done','1')"); g.goto(f'http://127.0.0.1:{s.port}/#t={s.tok}'); g.wait_for_timeout(4000); g.evaluate("document.querySelectorAll('#tel-modal,#welcome,#onboard').forEach(e=>e.remove())"); tue(s.p.pid); vu=None
    for i in range(12):
        g.wait_for_timeout(5000); v=g.evaluate("[...document.querySelectorAll('body *')].filter(e=>e.children.length<3&&e.offsetParent&&/ne répond|arrêté|reconnex|connexion perdue|relancez|rouvrez|déconnect|hors service/i.test(e.innerText||'')).map(e=>e.innerText.slice(0,160)).slice(0,4)")
        if v and vu is None: vu=((i+1)*5,v)
    g.screenshot(path=LAB+'/17_EVIDENCE/moteur-arrete-60s.png'); r=[]
    g.on('dialog',lambda d:d.accept()); g.evaluate("(()=>{const b=[...document.querySelectorAll('button')].find(b=>/^Arrêt d.urgence$/.test(b.innerText.trim()));b&&b.click()})()"); g.wait_for_timeout(2500); t=g.evaluate("(document.getElementById('api-toast')||{}).innerText||''"); g.screenshot(path=LAB+'/17_EVIDENCE/moteur-arrete-urgence.png')
    ck('UI-050','F-Écran',"Moteur arrêté brutalement : l'écran le dit en moins de 60 s",bool(vu),'message clair',vu or 'aucun message après 60 s','P2'); ck('UI-051','F-Écran',"Arrêt d'urgence cliqué alors que le moteur est mort : échec signalé",bool(t),'message',repr(t),'P2'); b.close()
s.kill()
