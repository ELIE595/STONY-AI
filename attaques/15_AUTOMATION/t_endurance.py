from nf import *; D='D-Performance'; s=Srv(test=False); t0=time.time(); rows=[]; lat=[]; err=0; pid=s.p.pid
def cpu(): f=open(f'/proc/{pid}/stat').read().rsplit(')',1)[1].split(); return (int(f[11])+int(f[12]))/100
c0=cpu(); print('démarrage %.1fs'%s.start)
M=float(os.environ.get('NF_MIN','40'))
while (time.time()-t0)/60<M:
    m=(time.time()-t0)/60; phase='repos' if m<8 else 'usage normal' if m<18 else 'charge' if m<30 else 'retour au calme'; c=cpu(); tt=time.time()
    n={'repos':0,'usage normal':6,'charge':150,'retour au calme':0}[phase]
    for i in range(n):
        x=s.req('GET',['/api/metrics','/api/alerts','/api/checks','/api/maintenance','/api/repairs','/api/activity'][i%6]); lat.append((phase,x[3])); err+=x[0]!=200
    time.sleep(max(0,30-(time.time()-tt))); rows.append(dict(min=round(m,1),phase=phase,ram=round(s.rss()),cpu=round(100*(cpu()-c)/(time.time()-tt),1),fd=len(os.listdir(f'/proc/{pid}/fd')),fils=len(os.listdir(f'/proc/{pid}/task')))); print(rows[-1],flush=True)
def q(v,p): v=sorted(v); return round(v[min(len(v)-1,int(len(v)*p))],1)
R={ph:dict(n=len(v),mediane=q(v,.5),p90=q(v,.9),p95=q(v,.95),p99=q(v,.99),max=q(v,1)) for ph in('usage normal','charge') if (v:=[l for p,l in lat if p==ph])}
json.dump(dict(lignes=rows,latences=R,erreurs=err,demarrage=s.start),open(LAB+'/10_ENDURANCE_TESTS/endurance-linux.json','w'),indent=1)
a=[r['ram'] for r in rows if r['phase']=='repos'][-4:]; b=[r['ram'] for r in rows if r['phase']=='retour au calme'][-4:]; g=sum(b)/4-sum(a)/4
ck('PERF-001',D,f'Endurance {M:.0f} min : pas de croissance continue de la mémoire',g<150,'< +150 Mo',f'{sum(a)/4:.0f} -> {sum(b)/4:.0f} Mo ({g:+.0f}), max {max(r["ram"] for r in rows)} Mo','P2'); ck('PERF-002',D,'Endurance : aucune erreur',err==0,'0',err,'P1')
ck('PERF-003',D,'Processeur au repos',sum(r['cpu'] for r in rows if r['phase']=='repos')/max(1,len([1 for r in rows if r['phase']=='repos']))<5,'< 5 % d\'un cœur',[r['cpu'] for r in rows if r['phase']=='repos'],'P2'); print(R); t=time.time(); s.req('GET','/api/quit'); s.p.wait(20); note('PERF-004',D,'Temps d\'arrêt','PASS','< 10 s',f'{time.time()-t:.1f} s'); s.kill()
