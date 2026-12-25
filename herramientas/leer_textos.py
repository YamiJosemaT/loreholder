"""Lee las narraciones de misiones que LoreHolder ha guardado mientras se juega.

Solo lee: los datos están en _forever_/WTF/Account/…/SavedVariables/LoreHolder.lua, que el juego
escribe al salir o con /reload.

Uso:
  .venv\\Scripts\\python herramientas\\leer_textos.py              lista las misiones guardadas
  .venv\\Scripts\\python herramientas\\leer_textos.py 870 913      textos completos de esas misiones
  .venv\\Scripts\\python herramientas\\leer_textos.py --todo       textos completos de todas
"""
import sys

import lupa.lua51 as lupa

from enlazar_addon import CARPETA_CLIENTE, buscar_wow

CAMPOS = ("descripcion", "objetivos", "progreso", "final")


def leer(ruta):
    # Los datos guardados son código Lua que solo asigna tablas: se ejecuta sin acceso a nada más.
    lua = lupa.LuaRuntime(register_eval=False, register_builtins=False, encoding="utf-8")
    entorno = lua.table()
    lua.eval("function(t, e) local f = assert(loadstring(t)); setfenv(f, e); f() end")(
        ruta.read_text(encoding="utf-8-sig"), entorno)
    datos = entorno["LoreHolderDB"]
    textos = datos and datos["textos"]
    for idioma, misiones in (textos.items() if textos else ()):
        for mision, ficha in misiones.items():
            yield idioma, mision, dict(ficha.items())


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    pedidas = {int(a) for a in sys.argv[1:] if a.isdigit()}
    completo = pedidas or "--todo" in sys.argv
    cuentas = buscar_wow() / CARPETA_CLIENTE / "WTF" / "Account"
    fichas = [f for ruta in cuentas.glob("*/SavedVariables/LoreHolder.lua") for f in leer(ruta)]
    for idioma, mision, ficha in sorted(fichas, key=lambda f: (f[0], f[1])):
        if pedidas and mision not in pedidas:
            continue
        tiene = ", ".join(c for c in CAMPOS if c in ficha)
        print(f"[{mision}] {ficha.get('titulo', '?')} ({idioma}; {tiene})")
        if completo:
            for campo in CAMPOS:
                if campo in ficha:
                    print(f"  {campo}: {ficha[campo]}")
            print()
    print(f"Misiones guardadas: {len(fichas)}")


if __name__ == "__main__":
    main()
