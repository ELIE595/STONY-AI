"""Vrai Windows : processeur saturé, programme bloqué, mémoire. Le Secours agit-il seul, sur les bons processus, et remet-il tout ?"""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','attaques','15_AUTOMATION'))
from nf import *
import shutil
def ps(c): return subprocess.run(['powershell','-NoProfile','-Command',c],capture_output=True,text=True).stdout.strip()
exe=os.path.join(tempfile.mkdtemp(),'GrosCalcul.exe'); base=os.path.dirname(sys.executable); d=os.path.dirname(exe)
for f in os.listdir(base):
    if f.lower().endswith('.dll'): shutil.copy(os.path.join(base,f),d)
shutil.copy(sys.executable,exe); E2=dict(os.environ,PYTHONHOME=base)
s=Srv(env={'STONY_GUARD':'1'}); ps('(Get-Process -Id %d).PriorityClass="Normal"'%s.p.pid); print('SEC démarré',s.start); time.sleep(12)
st=lambda:s.j('GET','/api/relief'); print('SEC au calme',{k:st().get(k) for k in('on','watching','active','lowered','log')})
u0=ps("(Get-Process -Id %d).CPU"%s.p.pid); time.sleep(30); u1=ps("(Get-Process -Id %d).CPU"%s.p.pid); print('SEC coût de la garde et du serveur au repos (s de processeur en 30 s)',u0,u1)
# 1.28.0 : gros programme ouvert, puis mémoire qui monte vite : le Secours agit-il AVANT 90 % ?
import ctypes as CT
class MS(CT.Structure): _fields_=[('l',CT.c_ulong),('load',CT.c_ulong)]+[(f'a{i}',CT.c_ulonglong) for i in range(7)]
def ram():
    m=MS(); m.l=CT.sizeof(m); CT.windll.kernel32.GlobalMemoryStatusEx(CT.byref(m)); return m.load,m.a0/2**30
bx=os.path.join(d,'blender.exe'); shutil.copy(sys.executable,bx); bl=subprocess.Popen([bx,'-c','import time;time.sleep(300)'],env=E2); t=time.time(); w=None
while time.time()-t<60 and not w: time.sleep(2); w=st().get('work')
print('SEC gros travail vu',round(time.time()-t),'s',w)
r0,tot=ram(); step=int(tot*2**30*0.03); hold=subprocess.Popen([exe,'-c',f"""import time
L=[]
for i in range({int((86-r0)/3)}): L.append(bytearray(b'x')*{step}); time.sleep(4)
time.sleep(200)"""],env=E2); t=time.time(); mx=0; hit=None
while time.time()-t<170:
    x=st(); r,_=ram(); mx=max(mx,r)
    if x.get('active'): hit=(round(time.time()-t),r,x.get('lowered'),x['log'][0]['text'] if x.get('log') else ''); break
    time.sleep(1)
print('SEC mémoire',round(tot),'Go départ',r0,'max',mx,'action précoce',hit); hold.kill(); bl.kill(); t=time.time()
while time.time()-t<240 and st().get('active'): time.sleep(2)
print('SEC mémoire rendue, remis en',round(time.time()-t),'s'); s.j('GET','/api/why?fresh=1'); w=s.req('GET','/api/why?fresh=1'); print('SEC pourquoi ms',round(w[3]))
n=os.cpu_count(); hogs=[subprocess.Popen([exe,'-c','while 1: pass'],env=E2,creationflags=0x20) for _ in range(n)]; t=time.time(); a=None
while time.time()-t<150:
    x=st(); er=x.get('_code')
    if er: print('SEC réponse en échec',er)
    if x.get('active') and x.get('lowered'): a=time.time()-t; break
    time.sleep(1)
print('SEC saturé -> action en',a,'s',x.get('lowered'),[l['text'] for l in x.get('log',[])][:2]); q="(Get-Process GrosCalcul -EA 0|%{$_.PriorityClass}) -join ','"
print('SEC priorités',ps(q)); lat=[s.req('GET','/api/ping')[3] for _ in range(10)]; print('SEC réponse pendant la charge ms',[round(v) for v in lat])
[h.kill() for h in hogs[1:]]; t=time.time(); r=None
while time.time()-t<240:
    x=st()
    if not x.get('active'): r=time.time()-t; break
    time.sleep(2)
print('SEC calme -> remis en',r,'s',ps(q),[l['text'] for l in x.get('log',[])][:3]); hogs[0].kill()
gel=subprocess.Popen(['powershell','-NoProfile','-Command','Add-Type -AssemblyName System.Windows.Forms;$f=New-Object Windows.Forms.Form;$f.Text="Fenetre bloquee";$f.Show();1..60|%{[Windows.Forms.Application]::DoEvents();Start-Sleep -m 100};[Threading.Thread]::Sleep(45000);1..30|%{[Windows.Forms.Application]::DoEvents();Start-Sleep -m 100};$f.Close()'])
t=time.time(); vu=None
import ctypes; from ctypes import wintypes as W
u=ctypes.WinDLL('user32'); u.GetTopWindow.restype=u.GetWindow.restype=W.HWND; u.GetWindow.argtypes=[W.HWND,W.UINT]; u.GetTopWindow.argtypes=[W.HWND]
def fen():
    o=[];h=u.GetTopWindow(None)
    while h:
        if u.IsWindowVisible(W.HWND(h)):
            b=ctypes.create_unicode_buffer(80);c=ctypes.create_unicode_buffer(80);u.GetWindowTextW(W.HWND(h),b,80);u.GetClassNameW(W.HWND(h),c,80);p=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),ctypes.byref(p));o.append((b.value,c.value,p.value,bool(u.IsHungAppWindow(W.HWND(h)))))
        h=u.GetWindow(h,2)
    return o
nf=0
while time.time()-t<75:
    x=st()
    if time.time()-t>20*(nf+1): nf+=1; print('SEC fenêtres',gel.pid,fen()[:12],{k:x.get(k) for k in('hung','watching','_code')})
    if x.get('hung') and vu is None: vu=(time.time()-t,x['hung'])
    time.sleep(1)
print('SEC programme bloqué vu',vu); print('SEC journal',[ (l['kind'],l['text']) for l in st().get('log',[])][:8])
nt=ctypes.WinDLL('ntdll'); k=ctypes.WinDLL('kernel32'); k.OpenProcess.restype=W.HANDLE; hp=W.HANDLE(k.OpenProcess(0x0800,False,s.p.pid)); nt.NtSuspendProcess(hp); time.sleep(15); nt.NtResumeProcess(hp); time.sleep(12)
print('SEC gel de 15 s noté',[l['text'] for l in st().get('log',[]) if l['kind']=='gel'])
gel.kill(); print('SEC vivant',s.alive()); 
for f in ('errors.log','soft-errors.log'):
    p=s.sd+'/'+f
    if os.path.exists(p): print('SEC',f,open(p,encoding='utf-8-sig',errors='replace').read()[-1500:])
print('SEC alertes',open(s.sd+'/alerts.jsonl',encoding='utf-8-sig').read()[-1500:] if os.path.exists(s.sd+'/alerts.jsonl') else 'aucune'); s.kill(True)
# Wed Dec 23 12:15:01 EAT 2026
# 1.27.0
# 1.28.0 finale
