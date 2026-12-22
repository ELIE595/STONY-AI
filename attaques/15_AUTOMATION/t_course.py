from nf import *; import concurrent.futures as cf
D='H-Fiabilité'; s=Srv(); time.sleep(4)
def cnt(r,k): v=s.j('GET',r); return len(v.get(k,[])) if isinstance(v.get(k),list) else -1
for i in range(40): s.req('POST','/api/memory',{'text':f'seq {i}'})
a=cnt('/api/memory','items'); note('STR-003a',D,'Témoin : 40 souvenirs ajoutés un par un','PASS' if a>=40 else 'FAIL','40',a)
for run in range(3):
    s2=cnt('/api/memory','items')
    with cf.ThreadPoolExecutor(5) as ex: list(ex.map(lambda i:s.req('POST','/api/memory',{'text':f'par{run}-{i}'}),range(20)))
    g=cnt('/api/memory','items')-s2; ck(f'STR-003{"bcd"[run]}',D,'20 souvenirs ajoutés par 5 fils : aucun perdu',g==20,'20',g,'P1')
b=cnt('/api/skills','items')
with cf.ThreadPoolExecutor(8) as ex: v=list(ex.map(lambda i:s.req('POST','/api/skills',{'title':f'Compétence {i}','instruction':f'Lire les notes {i} et produire un résumé vérifié.'}),range(24)))
print('skills codes',{q[0] for q in v}); c=cnt('/api/skills','items')-b; k=sum(q[0]==200 for q in v); lim=[q[1] for q in v if q[0]!=200]; ck('STR-005',D,'24 compétences ajoutées par 8 fils : chaque ajout accepté est gardé (limite 20)',c==k and k==20 and all('Limite de 20' in x for x in lim),'20 acceptées, 20 gardées',f'{k} acceptées, {c} gardées, {len(lim)} refusées pour la limite','P2'); s.kill(True)
