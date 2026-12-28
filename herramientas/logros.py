"""Los resúmenes de zona: de rutas/resumenes/*.yaml al addon.

Genera LoreHolder/LogrosGenerados.lua (no se edita nunca). Lo usa rutas.py («Generar rutas.bat»), que después pasa
las pruebas. Al addon solo van nuestros textos y números; las fuentes, las dudas y la confianza se quedan aquí.

resumenes/*.yaml   área: {nombre, continente, comun: {es, en}, alianza y horda: {es, en},
                   con_banda: {banda, es, en} (solo se enseña cuando abra esa banda), confianza, fuentes, dudas}
"""
from pathlib import Path

import yaml

RAIZ = Path(__file__).resolve().parents[1]
GENERADO = RAIZ / "LoreHolder" / "LogrosGenerados.lua"


def lua_parrafos(texto):
    """Un texto en Lua: cada párrafo en una línea, separados por una en blanco."""
    parrafos = [" ".join(p.split()) for p in str(texto).split("\n\n") if p.strip()]
    return '"' + "\\n\\n".join(p.replace("\\", "\\\\").replace('"', '\\"') for p in parrafos) + '"'


def lua_idiomas(d):
    return "{ es = " + lua_parrafos(d["es"]) + ", en = " + lua_parrafos(d["en"]) + " }"


def leer_resumenes():
    fichas, errores = {}, []
    for archivo in sorted((RAIZ / "rutas" / "resumenes").glob("*.yaml")):
        for area, ficha in (yaml.safe_load(archivo.read_text(encoding="utf-8")) or {}).items():
            donde = f"{archivo.name}, {area}"
            if area in fichas:
                errores.append(f"{donde}: repetida")
            for parte in ("comun", "alianza", "horda", "con_banda"):
                d = ficha.get(parte)
                if (d or parte == "comun") and not (isinstance(d, dict) and all(str(d.get(i) or "").strip() for i in ("es", "en"))):
                    errores.append(f"{donde}: «{parte}» necesita el texto en los dos idiomas")
            if ficha.get("continente") not in (None, "kalimdor", "este", "ambos"):
                errores.append(f"{donde}: continente no válido")
            if ficha.get("confianza") not in ("alta", "media", "baja") or not ficha.get("fuentes"):
                errores.append(f"{donde}: falta la confianza o las fuentes")
            fichas[area] = ficha
    return fichas, errores


def preparar():
    """(errores, el Lua)."""
    resumenes, errores = leer_resumenes()
    sal = ["-- GENERADO por herramientas/logros.py a partir de rutas/resumenes. No editar: se sobrescribe.",
           "local _, ns = ...", "", "ns.RESUMENES = {"]
    if not errores:
        for area, f in sorted(resumenes.items()):
            partes = [f'continente = "{f["continente"]}"'] if f.get("continente") else []
            partes += [f"{p} = {lua_idiomas(f[p])}" for p in ("comun", "alianza", "horda") if f.get(p)]
            if f.get("con_banda"):
                partes += [f"banda = {f['con_banda']['banda']}", f"conBanda = {lua_idiomas(f['con_banda'])}"]
            sal.append(f"  [{area}] = {{ -- {f.get('nombre', '')}\n    " + ",\n    ".join(partes) + " },")
        sal += ["}", ""]
    print(f"== logros\n  {len(resumenes)} resúmenes")
    return errores, "\n".join(sal)
