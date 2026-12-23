"""Vrai LM Studio : interface de programmation, JSON, modèles qui réfléchissent, puis STONY AI tel quel."""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
import urllib.request,urllib.error
L='http://127.0.0.1:1234'
def h(m,p,b=None,to=300):
    r=urllib.request.Request(L+p,method=m,data=None if b is None else json.dumps(b).encode(),headers={'Content-Type':'application/json'})
    t=time.time()
    try:
        with urllib.request.urlopen(r,timeout=to) as x: c,d=x.status,x.read()
    except urllib.error.HTTPError as e: c,d=e.code,e.read()
    except Exception as e: c,d=0,str(e).encode()
    try: d=json.loads(d)
    except Exception: d=d.decode('utf8','replace')
    return c,d,time.time()-t
def dl(m):
    c,d,_=h('POST','/api/v1/models/download',{'model':m}); print('LM dl',m,c,str(d)[:300]); t=time.time(); j=isinstance(d,dict) and d.get('job_id')
    while j and time.time()-t<900:
        c,d,_=h('GET','/api/v1/models/download/status/'+j)
        if not isinstance(d,dict) or d.get('status')!='downloading': break
        time.sleep(3)
    print('LM dl fin',c,str(d)[:300],'%.0fs'%(time.time()-t))
print('LM v1/models',h('GET','/v1/models')[:2]); print('LM api/v1/models',str(h('GET','/api/v1/models')[:2])[:600])
for m in ('google/gemma-3-1b','google/gemma-3-4b','meta/llama-3.2-1b','llama-3.2-1b-instruct','qwen/qwen3-1.7b','google/gemma-3-12b','nvidia/nemotron-3-nano-4b'):
    if m in ('google/gemma-3-1b','qwen/qwen3-1.7b'): dl(m)
    else:
        c,d,_=h('POST','/api/v1/models/download',{'model':m}); print('LM existe ?',m,c,str(d)[:260])
print('LM v1/models',h('GET','/v1/models')[:2]); c,d,_=h('GET','/api/v1/models'); print('LM liste',json.dumps(d)[:3000])
q=[{'role':'system','content':'Réponds en JSON.'},{'role':'user','content':'Donne {"ville":"..."} pour la capitale de la France.'}]
ids=[x['id'] for x in (h('GET','/v1/models')[1].get('data') or [])]
for m in [i for i in ids if 'embed' not in i][:3]:
    for rf in ({'type':'json_object'},{'type':'json_schema','json_schema':{'name':'r','schema':{'type':'object'}}},{'type':'text'}):
        print('LM json',m,rf['type'],str(h('POST','/v1/chat/completions',{'model':m,'messages':q,'max_tokens':120,'response_format':rf}))[:500])
    u=[{'role':'user','content':'Pourquoi mon PC est lent ? Deux phrases.'}]
    for x in ({},{'reasoning_effort':'none'},{'chat_template_kwargs':{'enable_thinking':False}}): print('LM réflexion',m,x,str(h('POST','/v1/chat/completions',{'model':m,'messages':u,'max_tokens':200,**x}))[:900])
    print('LM long',m,str(h('POST','/v1/chat/completions',{'model':m,'messages':[{'role':'user','content':'Le PC est lent. '*1600+' Résume.'}],'max_tokens':60}))[:500])
c,d,_=h('GET','/api/v1/models'); print('LM chargés',[(x['key'],x.get('loaded_instances')) for x in d.get('models',[])])
print('LM absent',h('POST','/v1/chat/completions',{'model':'nexiste/pas','messages':q}))
