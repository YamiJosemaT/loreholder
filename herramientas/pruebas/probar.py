"""Prueba el addon fuera del juego, con los datos reales del QuestieDB instalado.

Imita lo justo de la API de WoW (api.lua), carga QuestieDB y LoreHolder con Lua 5.1 y ejecuta
casos.lua, casos_lore.lua (rutas de lore), casos_logros.lua (logros), casos_adaptar.lua (cambios en QuestieDB) y casos_rutas.lua (todas las
rutas; las demás pruebas solo ven las dos primeras, para no depender de las que se vayan añadiendo). No sustituye a probarlo en el juego: el registro y los mapas son inventados.

Uso (una vez: py -m venv .venv ; .venv\\Scripts\\python -m pip install lupa cbor2):
  .venv\\Scripts\\python herramientas\\pruebas\\probar.py [enUS]
"""
import re, sys
from pathlib import Path
AQUI=Path(__file__).resolve().parent
sys.path.insert(0,str(AQUI.parent))
from questiedb import G, lua, cargar
ADD=AQUI.parents[1]/"LoreHolder"
toc=[l.strip().replace("\\","/") for l in open(ADD/"LoreHolder.toc",encoding="utf-8") if l.strip() and not l.startswith("#")]
toc=[f for f in toc if not f.startswith("Libs/")] # las librerías del icono del minimapa necesitan el juego
G.LH=cargar(ADD,toc,"LoreHolder")
lua.execute('''TODAS=LH.RUTAS; LH.RUTAS={}
for _,id in ipairs{"costa-oscura","feralas"} do for _,r in ipairs(TODAS) do if r.id==id then table.insert(LH.RUTAS,r) end end end''')
ESPERADO=re.findall(r"-- PRUEBA (\S+) (\d+) (\d+) (\d+) (\d+)",(ADD/"RutasGeneradas.lua").read_text(encoding="utf-8"))
G.ESPERADO=lua.table_from({i:lua.table_from([int(x) for x in n]) for i,*n in ESPERADO})
mal=False
for casos in ("casos.lua","casos_lore.lua","casos_logros.lua","casos_rutas.lua","casos_adaptar.lua"):
    lua.execute((AQUI/casos).read_text(encoding="utf-8").encode().decode("latin-1"))
    mal=mal or G.FALLOS
sys.exit(1 if mal else 0)
