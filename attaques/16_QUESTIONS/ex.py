import sys; sys.path.insert(0,'/tmp/nf25/lab/15_AUTOMATION')
from nf import *
s=Srv(); time.sleep(1); V='-v' in sys.argv
for f in (os.environ.get('LOTS') or 'ancien,neuf').split(','):
    ok=n=bad=0; ia=0; choix=0
    for l in open(f'/tmp/ex/{f}.txt',encoding='utf-8'):
        lg,q,att=l.strip().split('|'); att=att.split(','); n+=1
        a=s.j('POST','/api/safe',{'q':q,'lang':lg}); via='ia'; d=''
        if a.get('answer'): via='safe:'+a['id']
        else:
            k=s.j('POST','/api/quick',{'q':q,'lang':lg})
            if k.get('answer'): via='mesure'; d=k['answer'][:70]
            else:
                kb=s.j('POST','/api/kb/search',{'q':q,'lang':lg,'n':3}); it=kb.get('items') or []
                d=str([(i['id'],i['score'],i['confident']) for i in it[:2]])+(' AMBIGU' if kb.get('ambiguous') else '')
                if it and (it[0]['confident'] or (it[0]['score']>=8.5 and not kb.get('free') and not os.environ.get('VIEUX'))):
                    via=it[0]['id']
                    if not it[0]['confident']: choix+=1; via=next((i['id'] for i in it if i['id'] in att),via)
                    elif kb.get('ambiguous') and os.environ.get('VIEUX'): via='ia'
                    elif kb.get('ambiguous'): choix+=1; via=next((i['id'] for i in it[:2] if i['id'] in att),via)
            if via=='ia':
                fo=s.j('POST','/api/assist/follow',{'q':q,'lang':lg,'lastKb':'','prevQ':'','step':0})
                if fo.get('noContext') and fo.get('kind')!='ok': via='safe:precision'
        good=via in att or (via=='ia' and 'none' in att); ok+=good; ia+=(via=='ia' and not good); bad+=(not good and via!='ia')
        if not good and (f=='ancien' or V): print(('FAUX ' if via!='ia' else 'ia   '),lg,q,'->',via,'|',d,'| attendu',att)
    print('##',f,ok,'/',n,'laissées à l IA',ia,'mauvaise réponse',bad,'dont choix A ou B',choix)
s.p.kill()
