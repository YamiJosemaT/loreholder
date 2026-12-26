"""Los resúmenes de zona y los tesoros: de rutas/resumenes/*.yaml y rutas/tesoros.yaml al addon.

Genera LoreHolder/LogrosGenerados.lua (no se edita nunca). Lo usa rutas.py («Generar rutas.bat»), que después pasa
las pruebas. Al addon solo van nuestros textos y números; las fuentes, las dudas y la confianza se quedan aquí.

resumenes/*.yaml   área: {nombre, continente, comun: {es, en}, alianza y horda: {es, en},
                   con_banda: {banda, es, en} (solo se enseña cuando abra esa banda), confianza, fuentes, dudas}
tesoros.yaml       lista de {id, tipo, nombre, objeto, mision o misiones, zona, faccion, clase, raza, punto, nota, pasos…}
                   no_basta: true   hacer la misión no da el objeto (premio a elegir, reputación…): solo cuenta tenerlo
                   oculto: true     no va al addon (todavía no se puede conseguir)
"""
from pathlib import Path

import yaml

RAIZ = Path(__file__).resolve().parents[1]
GENERADO = RAIZ / "LoreHolder" / "LogrosGenerados.lua"
TIPOS = ("mascota", "montura", "juguete", "curiosidad", "secreto")
CLASES = ("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID")
RAZAS = ("Human", "Dwarf", "NightElf", "Gnome", "Orc", "Scourge", "Tauren", "Troll")


def lista(valor):
    return valor if isinstance(valor, list) else [valor] if valor else []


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


def leer_tesoros(base):
    archivo = RAIZ / "rutas" / "tesoros.yaml"
    tesoros = (yaml.safe_load(archivo.read_text(encoding="utf-8")) or []) if archivo.exists() else []
    tesoros = [t for t in tesoros if not t.get("oculto")]
    errores, ids = [], set()
    for t in tesoros:
        donde = f"tesoros, {t.get('id')}"
        if not t.get("id") or t["id"] in ids:
            errores.append(f"{donde}: id vacío o repetido")
        ids.add(t.get("id"))
        if t.get("tipo") not in TIPOS:
            errores.append(f"{donde}: tipo no válido")
        if t.get("faccion") not in (None, "alianza", "horda") or set(lista(t.get("clase"))) - set(CLASES) \
                or set(lista(t.get("raza"))) - set(RAZAS):
            errores.append(f"{donde}: facción, clase o raza no válida")
        for d in (t.get("nombre"), t.get("nota"), *(t.get("pasos") or [])):
            if not (isinstance(d, dict) and all(str(d.get(i) or "").strip() for i in ("es", "en"))):
                errores.append(f"{donde}: falta un texto en algún idioma")
        t["misiones"] = t.get("misiones") or ([t["mision"]] if t.get("mision") else [])
        errores += [f"{donde}: la misión {q} no existe en QuestieDB" for q in t["misiones"] if q not in base]
        if not (t["misiones"] or t.get("pasos") or t.get("punto")):
            errores.append(f"{donde}: no dice cómo se consigue")
        if not t.get("fuentes"):
            errores.append(f"{donde}: faltan las fuentes")
    return tesoros, errores


def preparar(base):
    """(errores, el Lua). `base`: las misiones de QuestieDB, como las lee rutas.py."""
    resumenes, errores = leer_resumenes()
    tesoros, otros = leer_tesoros(base)
    sal = ["-- GENERADO por herramientas/logros.py a partir de rutas/resumenes y rutas/tesoros.yaml. No editar: se sobrescribe.",
           "local _, ns = ...", "", "ns.RESUMENES = {"]
    if not (errores or otros):
        for area, f in sorted(resumenes.items()):
            partes = [f'continente = "{f["continente"]}"'] if f.get("continente") else []
            partes += [f"{p} = {lua_idiomas(f[p])}" for p in ("comun", "alianza", "horda") if f.get(p)]
            if f.get("con_banda"):
                partes += [f"banda = {f['con_banda']['banda']}", f"conBanda = {lua_idiomas(f['con_banda'])}"]
            sal.append(f"  [{area}] = {{ -- {f.get('nombre', '')}\n    " + ",\n    ".join(partes) + " },")
        sal += ["}", "", "ns.TESOROS = {"]
        for t in tesoros:
            partes = [f'id = "{t["id"]}"', f'tipo = "{t["tipo"]}"', f"nombre = {lua_idiomas(t['nombre'])}"]
            partes += [f"{c} = {int(t[c])}" for c in ("objeto", "zona") if t.get(c)]
            if t.get("faccion"):
                partes.append(f'faccion = "{t["faccion"]}"')
            partes += [f"{c} = {{ {', '.join(f'{x} = true' for x in lista(t[c]))} }}" for c in ("clase", "raza") if t.get(c)]
            if t.get("no_basta"):
                partes.append("noBasta = true")
            if t["misiones"]:
                partes.append(f"misiones = {{ {', '.join(str(q) for q in t['misiones'])} }}")
            if t.get("punto"):
                partes.append("punto = {{ {area}, {x}, {y} }}".format(**t["punto"]))
            partes.append(f"nota = {lua_idiomas(t['nota'])}")
            if t.get("pasos"):
                partes.append("pasos = {\n      " + ",\n      ".join(lua_idiomas(p) for p in t["pasos"]) + " }")
            sal.append("  { " + ",\n    ".join(partes) + " },")
        sal += ["}", ""]
    print(f"== logros\n  {len(resumenes)} resúmenes, {len(tesoros)} tesoros y secretos")
    return errores + otros, "\n".join(sal)
