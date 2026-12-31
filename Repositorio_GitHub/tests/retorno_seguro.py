"""Portable mock tests of the Windows handshaking layer, not a live Win32 test."""
import logging
import pathlib
import sys
import threading
from types import SimpleNamespace
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "windows"))
import Retorno_seguro as safe

class Win:
    keys=set()
    foreground=100
    sequence=0
    def GetForegroundWindow(self): return self.foreground
    def GetAsyncKeyState(self,k): return 0x8000 if k in self.keys else 0
    def GetClipboardSequenceNumber(self): return self.sequence

class Bridge:
    KINDS=tuple(range(1,11))
    WIDTH,HEIGHT=256,64
    def __init__(self):
        self.user32=Win()
        self.current=None
        self.sent=[]
        self.before_paste=None
        self.Capture=lambda w,h: SimpleNamespace(grab=lambda x,y:self.current)
    def client_origin(self,hwnd): return 0,0
    def decode(self,frame): return frame
    def paste_and_enter(self,hwnd,wanted):
        if self.before_paste: self.before_paste()
        if wanted(): self.sent.append(clipboard[0]); return True
        return False

class Events:
    def __init__(self): self.values=[]
    def put(self,val): self.values.append(val)

class App:
    def __init__(self):
        self.delivery_lock=threading.Lock()
        self.reader=SimpleNamespace(hwnd=100)
        self.root=SimpleNamespace(after=lambda n, fn: callbacks.append(fn))
        self.translator=SimpleNamespace(translate=lambda text,lang:"texto traducido")
        self.events=Events()
        self.jobs=[]
        self.shown=[]
        self.fallback=[]
    def _on_frame(self,frame): self.fallback.append(frame)
    def _submit(self,fn): self.jobs.append(fn)
    def _show(self,*parts): self.shown.append(parts)

bridge=Bridge()
clipboard=["original"]
callbacks=[]
def put(text):
    clipboard[0]=text
    bridge.user32.sequence+=1
    return True
safe.install(dict(App=App,bridge=bridge,translator=SimpleNamespace(LANGUAGE_NAMES={"es":"Spanish","en":"English"}),
                  get_clipboard=lambda:clipboard[0],set_clipboard=put,logging=logging))
app=App()
def frame(k,seq,text): return SimpleNamespace(kind=k,seq=seq,text=text)
p=frame(11,1,"123-1\nes\nGuild\nPlayer\nUnknown English text")
g=frame(12,2,"123-1")
app._on_frame(p)
assert len(app.jobs)==1 and not bridge.sent
app._on_frame(p)
assert len(app.jobs)==1
bridge.current=g
app._on_frame(g)
assert not bridge.sent and clipboard==["original"]
app.jobs.pop()()
assert len(app.events.values)==1
app.events.values.pop()[1]()
assert app.shown[0][1]=="texto traducido"
# Missing or withdrawn grant, movement keys, and wrong foreground never type.
bridge.current=None
app._on_frame(g)
assert not bridge.sent
bridge.current=g
bridge.user32.keys={ord("W")}
app._on_frame(g)
assert not bridge.sent
bridge.user32.keys=set()
bridge.user32.foreground=200
app._on_frame(g)
assert not bridge.sent
bridge.user32.foreground=100
# Revalidation immediately before typing: withdrawal after clipboard preparation.
bridge.before_paste=lambda:setattr(bridge,"current",None)
app._on_frame(g)
assert not bridge.sent
callbacks.pop()()
assert clipboard==["original"]
# Valid live grant returns prepared text, no online request during delivery.
bridge.current=g
bridge.before_paste=None
app._on_frame(g)
assert bridge.sent==["[[TFA:123-1]]texto traducido"]
assert not app.jobs
callbacks.pop()()
assert clipboard==["original"]
# Existing manual/old bridge packets are passed to original handler.
old=frame(5,3,"manual")
app._on_frame(old)
assert app.fallback==[old]
print("PASS: async preparation, deduplication, ready-only return, focus/movement/expired grant checks, clipboard restore, legacy packet forwarding")
