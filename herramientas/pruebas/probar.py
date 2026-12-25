"""Prueba el addon fuera del juego, con los datos reales del QuestieDB instalado.

Imita lo justo de la API de WoW (api.lua), carga QuestieDB y LoreHolder con Lua 5.1 y ejecuta
casos.lua y casos_lore.lua (rutas de lore). No sustituye a probarlo en el juego: el registro y los mapas son inventados.

Uso (una vez: py -m venv .venv ; .venv\\Scripts\\python -m pip install lupa cbor2):
  .venv\\Scripts\\python herramientas\\pruebas\\probar.py [enUS]
"""
import sys
from pathlib import Path
AQUI=Path(__file__).resolve().parent
sys.path.insert(0,str(AQUI.parent))
from questiedb import G, lua, cargar
ADD=AQUI.parents[1]/"LoreHolder"
toc=[l.strip().replace("\\","/") for l in open(ADD/"LoreHolder.toc",encoding="utf-8") if l.strip() and not l.startswith("#")]
G.LH=cargar(ADD,toc,"LoreHolder")
mal=False
for casos in ("casos.lua","casos_lore.lua"):
    lua.execute((AQUI/casos).read_text(encoding="utf-8").encode().decode("latin-1"))
    mal=mal or G.FALLOS
sys.exit(1 if mal else 0)
