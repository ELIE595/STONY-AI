"""OMEGA 7 : disque vraiment plein (disque virtuel de 120 Mo sur une machine Windows jetable). Rien ne doit être perdu ni caché."""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
D='H-Fiabilité'; open('dp.txt','w').write('create vdisk file="C:\\petit.vhd" maximum=120 type=fixed\nselect vdisk file="C:\\petit.vhd"\nattach vdisk\ncreate partition primary\nformat fs=ntfs quick label=PETIT\nassign letter=Z\n')
print(subprocess.run(['diskpart','/s','dp.txt'],capture_output=True,text=True,errors='replace').stdout[-300:])
base='Z:\\nf'; os.makedirs(base,exist_ok=True); s=Srv(data=base); print('démarré',round(s.start,1)); time.sleep(5)
for i in range(10): s.req('POST','/api/memory',{'text':f'avant {i}'})
n0=len(s.j('GET','/api/memory')['items']); SET={'ollamaUrl':'http://127.0.0.1:59998','model':'llama3.2:1b','numCtx':1536,'numPredict':221,'temperature':0.2,'useContext':True,'autonomy':'approved','autopilot':False}; s.req('POST','/api/settings',SET)
def remplir():
    f=open('Z:\\gros.bin','ab',buffering=0)
    for t in (1<<20,65536,4096,512):
        try:
            while True: f.write(b'0'*t)
        except OSError: pass
    try: f.close()
    except OSError: pass
remplir(); print('libre',shutil.disk_usage('Z:\\').free)
r=[s.req('POST','/api/memory',{'text':'pendant le disque plein '+'x'*250}) for _ in range(6)]; n1=len(s.j('GET','/api/memory').get('items',[])); acc=sum(x[0]==200 for x in r)
print([(x[0],x[1][:160]) for x in r][:3]); ck('CHA-030a',D,'Disque plein : les anciens souvenirs sont toujours là',n1>=n0,f'>= {n0}',n1,'P1'); ck('CHA-030b',D,'Disque plein : un refus est dit clairement (jamais « enregistré » à tort)',n1==n0+acc and any('disque' in x[1].lower() or 'espace' in x[1].lower() for x in r if x[0]!=200) or acc==6,'phrase qui parle du disque',f'acceptés {acc}, gardés {n1-n0}, réponses {[x[1][:120] for x in r if x[0]!=200][:2]}','P2')
x=s.req('POST','/api/settings',dict(SET,numPredict=300)); g=s.j('GET','/api/settings'); v=(g.get('settings') or g).get('numPredict'); ck('CHA-030c',D,'Disque plein : les réglages restent lisibles',v in(221,300),'221 ou 300',f'{x[0]} {x[1][:120]} -> {v}','P1')
y=s.req('POST','/api/panic/now',{}); s.req('POST','/api/panic',{'on':False}); ck('CHA-030d',D,"Disque plein : l'arrêt d'urgence répond",y[0]==200,'200',y[0],'P1')
s.kill(); s=Srv(data=base,wait=90); ck('CHA-030e',D,'Disque plein : STONY AI démarre quand même',s.port is not None and s.alive(),'démarre',f'{s.start:.1f} s','P2'); 
if s.alive(): print('souvenirs après redémarrage',len(s.j('GET','/api/memory').get('items',[])))
os.remove('Z:\\gros.bin'); time.sleep(1)
if not s.alive(): s=Srv(data=base)
q=s.req('POST','/api/memory',{'text':'après la place libérée'}); n2=len(s.j('GET','/api/memory')['items']); ck('CHA-030f',D,'Place libérée : tout remarche, rien de perdu',q[0]==200 and n2>=n0+1,f'>= {n0+1}',f'{q[0]} {n2}','P1')
print('restes .tmp',[f for f in os.listdir(s.sd) if f.endswith('.tmp')]); print(open(s.t+'/sortie.txt',errors='replace').read()[-600:]); s.kill()
