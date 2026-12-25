"""Carga el QuestieDB instalado con Lua 5.1, fuera del juego. Lo usan pruebas/probar.py y rutas.py.

Solo lee. El idioma es el primer argumento del programa si es un código (enUS); de serie, esES.
"""
import sys, base64, zlib, time, cbor2
from pathlib import Path
import lupa.lua51 as lupa
sys.stdout.reconfigure(encoding="utf-8")
AQUI=Path(__file__).resolve().parent
from enlazar_addon import buscar_wow, CARPETA_CLIENTE
QDB=buscar_wow()/CARPETA_CLIENTE/"Interface"/"AddOns"/"QuestieDB"
lua=lupa.LuaRuntime(register_eval=False,encoding="latin-1",unpack_returned_tuples=True)
G=lua.globals()
meta={}; files=[]
for l in open(QDB/"QuestieDB_Forever.toc",encoding="utf-8"):
    l=l.rstrip("\r\n")
    if l.startswith("## "):
        k,_,v=l[3:].partition(":"); meta[k.strip()]=v.strip().encode().decode("latin-1")
    elif l and not l.startswith("#"): files.append(l.replace("\\","/"))
def conv(o):
    if isinstance(o,str): return o.encode().decode("latin-1")
    if isinstance(o,bytes): return o.decode("latin-1")
    if isinstance(o,(list,tuple)):
        t=lua.table()
        for i,x in enumerate(o,1): t[i]=conv(x)
        return t
    if isinstance(o,dict):
        t=lua.table()
        for k,x in o.items(): t[conv(k)]=conv(x)
        return t
    return o
def b64(s): return base64.b64decode(s).decode("latin-1")
def decomp(s,m=None):
    b=s.encode("latin-1")
    for w in (15,-15,31):
        try: return zlib.decompress(b,w).decode("latin-1")
        except zlib.error: pass
    raise ValueError
G.py_meta=lambda a,k:(meta.get(k) if a=="QuestieDB" else "pruebas")
G.py_b64=b64; G.py_dec=decomp; G.py_cbor=lambda s:conv(cbor2.loads(s.encode("latin-1")))
G.py_now=lambda:time.perf_counter()*1000
G.IDIOMA=sys.argv[1] if len(sys.argv)>1 and sys.argv[1] in ("enUS","esES") else "esES"
lua.execute((AQUI/"pruebas"/"api.lua").read_text(encoding="utf-8").encode().decode("latin-1"))
def cargar(base,lista,nombre):
    ns=lua.table()
    for f in lista:
        src=(base/f).read_bytes().decode("latin-1").removeprefix("\xef\xbb\xbf")
        fn=G.loadstring(src,"@"+nombre+"/"+f)
        if isinstance(fn,tuple): raise SystemExit(fn[1])
        fn(nombre,ns)
    return ns
cargar(QDB,files,"QuestieDB")
