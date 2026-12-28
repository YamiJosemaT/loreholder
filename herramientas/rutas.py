"""Las rutas de lore: de rutas/zonas/*.yaml al addon, en un solo paso («Generar rutas.bat»).

1. Valida cada ruta contra QuestieDB. Falla si una misión no existe, está repetida, va antes de otra que
   el juego exige, es de la otra facción, no tiene etiqueta o falta en la ruta, o si falta un texto en un idioma.
2. Pone los nombres al final de cada línea del YAML y crea las páginas de revisión en Doc, con un índice.
3. Genera LoreHolder/RutasGeneradas.lua (no se edita nunca) y pasa las pruebas en los dos idiomas.
   Si algo falla, deja el archivo anterior.
   Antes pone al día la biblioteca de textos (herramientas/textos.py), y genera también los resúmenes de zona
   (herramientas/logros.py).
4. Enseña qué ha cambiado desde la vez anterior, en las rutas y en QuestieDB (rutas/ultima_vez.json).

Uso (una vez: .venv\\Scripts\\python -m pip install pyyaml):
  .venv\\Scripts\\python herramientas\\rutas.py              todo
  .venv\\Scripts\\python herramientas\\rutas.py --validar [archivos]   solo valida y enseña el recuento
"""
import json, re, subprocess, sys
from pathlib import Path

import yaml

RAIZ = Path(__file__).resolve().parents[1]
PESOS = ("principal", "secundaria", "opcional", "relleno", "repetible", "clase")
INSTANCIAS = ("mazmorra", "banda")  # la banda lleva su propia cuenta y no hace falta para el logro de la zona
CAMPOS = {"peso", "nota", "paso", "sin_confirmar", "banda"}  # banda: la misión no existe hasta que abra esa banda
BANDAS = {n: b["abierta"] in (True, "si") for n, b in yaml.safe_load((RAIZ / "rutas" / "bandas.yaml").read_text(encoding="utf-8")).items()}
# Razas de cada facción en QuestieDB (bits 0-10 clásicos; Forever añade otros por encima, que se ignoran).
GENERADO = RAIZ / "LoreHolder" / "RutasGeneradas.lua"
ULTIMA = RAIZ / "rutas" / "ultima_vez.json"
RAZAS = {"alianza": 1 | 4 | 8 | 64, "horda": 2 | 16 | 32 | 128}


def leer_base():
    """Devuelve {número: ficha} con lo que hace falta de cada misión de QuestieDB."""
    from questiedb import G, lua, cargar
    # Las cuentas de sitios (qué subzona es de qué zona) las hace el propio addon: así coinciden siempre.
    G.LORE_DATOS = cargar(RAIZ / "LoreHolder", ["Locales/enUS.lua", "Datos.lua"], "LoreHolder")
    lua.execute(r'''
    local bd=assert(LORE_DATOS.BD()); local Q=bd.Quest
    local campos={"name","zoneOrSort","requiredLevel","questLevel","requiredRaces","requiredClasses","preQuestSingle",
      "preQuestGroup","nextQuestInChain","exclusiveTo","breadcrumbForQuestId","specialFlags"}
    function LEER(f) for _,q in ipairs(Q.GetAllIds()) do for i,c in ipairs(campos) do
      local v=Q[c](q)
      if type(v)=="table" then local t={} for _,x in pairs(v) do t[#t+1]=tostring(x) end v="{"..table.concat(t,",") end
      if v~=nil then f(q,c,tostring(v)) end end
      local s=Q.startedBy(q) or {}; local n,o=(s[1] or {})[1],(s[2] or {})[1]
      f(q,"dador",n and bd.Npc.name(n) or o and bd.Object.name(o) or s[3] and "objeto que se encuentra" or "")
      local z=Q.zoneOrSort(q) or 0; f(q,"area",tostring(z>0 and LORE_DATOS.AreaPropia(z) or z)) end end''')
    base = {}

    def poner(q, campo, v):
        if v.startswith("{"):
            v = [int(x) for x in v[1:].split(",") if x]
        elif campo in ("name", "dador"):
            v = v.encode("latin-1").decode("utf-8", "replace")
        else:
            v = int(float(v))
        base.setdefault(int(q), {})[campo] = v
    G.LEER(poner)
    return base


def es_de(ficha, faccion):
    r = ficha.get("requiredRaces", 0) & 0x7FF
    return ficha.get("requiredRaces", 0) == 0 or bool(r & RAZAS[faccion])


def suya(ficha):
    """La zona o mazmorra de una misión, con las subzonas ya en la suya."""
    return ficha.get("area")


def lineas(misiones):
    """Cada línea «número: etiqueta» o «número: {ficha}», como (número, ficha)."""
    for m in misiones or []:
        (q, v), = m.items()
        yield q, (dict(v) if isinstance(v, dict) else {"peso": v})


def zonas_de(ruta):
    return {ruta["zona"], *(ruta.get("subzonas") or {})} | {c["mazmorra"] for c in ruta["capitulos"] if c.get("tipo") in INSTANCIAS}


def validar(ruta, base):
    err, avisos = [], []
    zonas = zonas_de(ruta)
    faccion = ruta["faccion"]

    def textos(d, donde):
        for i in ("es", "en"):
            if not (isinstance(d, dict) and str(d.get(i) or "").strip()):
                err.append(f"{donde}: falta el texto en «{i}»")

    textos(ruta.get("titulo"), "ruta")
    vistas, orden, ids = {}, [], set()
    for grupo, es_cap in [(c, True) for c in ruta["capitulos"]] + [(a, False) for a in ruta.get("apartados") or []]:
        gid = grupo.get("id")
        if not gid or gid in ids:
            err.append(f"id de capítulo vacío o repetido: {gid}")
        ids.add(gid)
        textos(grupo.get("titulo"), f"{gid}, título")
        if grupo.get("tipo") in INSTANCIAS:
            niv = grupo.get("nivel")
            if not (isinstance(niv, list) and len(niv) == 2 and all(isinstance(x, int) for x in niv) and niv[0] <= niv[1]):
                err.append(f"{gid}: falta el nivel recomendado de la mazmorra (nivel: [de, a])")
        if grupo.get("tipo") == "banda" and grupo.get("mazmorra") not in BANDAS:
            err.append(f"{gid}: falta en rutas/bandas.yaml")
        if es_cap:
            textos(grupo.get("resumen"), f"{gid}, resumen")
            if grupo.get("confianza") not in ("alta", "media", "baja"):
                err.append(f"{gid}: falta la confianza")
            if not grupo.get("fuentes"):
                err.append(f"{gid}: faltan las fuentes")
            if "eleccion" in grupo and set(grupo["eleccion"] or {}) != {"grupo", "opcion"}:
                err.append(f"{gid}: «eleccion» lleva grupo y opcion")
            por = (grupo.get("orden") or {}).get("por")
            if por not in ("historia", "cadena", "nivel", "criterio"):
                err.append(f"{gid}: falta decir por qué va en ese orden")
            if por in ("historia", "criterio") and not grupo["orden"].get("nota"):
                err.append(f"{gid}: el orden es criterio nuestro y no está anotado")
        for q, m in lineas(grupo.get("misiones")):
            f = base.get(q)
            if q in vistas:
                err.append(f"{q}: repetida en {vistas[q]} y {gid}")
                continue
            vistas[q] = gid
            if not f:
                err.append(f"{q}: no existe en QuestieDB")
                continue
            n = f"{q} «{f['name']}»"
            if m.get("peso") not in PESOS:
                err.append(f"{n}: etiqueta no válida ({m.get('peso')})")
            if set(m) - CAMPOS:
                err.append(f"{n}: campos desconocidos {sorted(set(m) - CAMPOS)}")
            if m.get("paso") not in (None, "entra", "sale"):
                err.append(f"{n}: «paso» debe ser entra o sale")
            if "banda" in m and m["banda"] not in BANDAS:
                err.append(f"{n}: la banda {m['banda']} no está en rutas/bandas.yaml")
            if not es_de(f, faccion):
                err.append(f"{n}: es de la otra facción")
            if es_cap and m.get("peso") != "clase" and (m.get("peso") == "repetible") != bool(f.get("specialFlags", 0) & 1):
                err.append(f"{n}: la etiqueta «repetible» no coincide con QuestieDB")
            if es_cap and (m.get("peso") == "clase") != bool(f.get("requiredClasses", 0)):
                err.append(f"{n}: la etiqueta «clase» no coincide con QuestieDB")
            if es_cap and suya(f) not in zonas and m.get("peso") != "clase" and not m.get("nota"):
                err.append(f"{n}: es de otra zona y no tiene nota")
            if es_cap:
                orden.append(q)

    # El orden de las cadenas: ninguna misión antes de otra que el juego exige.
    pos = {q: i for i, q in enumerate(orden)}
    for q in orden:
        f = base.get(q)
        if not f:
            continue
        for campo in ("preQuestSingle", "preQuestGroup"):
            for p in f.get(campo) or []:
                p = abs(p)
                if p in pos and pos[p] > pos[q]:
                    err.append(f"{q} «{f['name']}» va antes de {p}, que el juego exige")
                elif p not in pos:
                    avisos.append(f"{q} «{f['name']}» exige {p} «{base.get(p, {}).get('name')}», que está fuera de la ruta")
        for campo in ("nextQuestInChain", "breadcrumbForQuestId"):
            s = f.get(campo)
            if s and s in pos and pos[s] < pos[q]:
                err.append(f"{q} «{f['name']}» va después de {s}, que es su continuación")

    # El recuento: no puede faltar ninguna de la zona ni de la mazmorra.
    fuera = {next(iter(x)) if isinstance(x, dict) else x for x in ruta.get("excluidas") or []}
    for x in ruta.get("excluidas") or []:
        if not (isinstance(x, dict) and next(iter(x.values()))):
            err.append(f"excluida sin motivo: {x}")
    for q in sorted(fuera & set(vistas)):
        err.append(f"{q}: está en la ruta ({vistas[q]}) y también en excluidas")
    cuenta = {}
    for z in sorted(zonas):
        todas = [q for q, f in base.items() if (f.get("zoneOrSort") if z in (ruta.get("subzonas") or {}) else
                                                f.get("area") if f.get("zoneOrSort") not in (ruta.get("subzonas") or {}) else None) == z]
        nuestras = [q for q in todas if es_de(base[q], faccion)]
        faltan = [q for q in nuestras if q not in vistas and q not in fuera]
        for q in faltan:
            err.append(f"{q} «{base[q]['name']}» es de la zona {z} y no está en la ruta")
        cuenta[z] = {"base": len(todas), "otra": len(todas) - len(nuestras), "nuestras": len(nuestras),
                     "ruta": sum(q in vistas for q in nuestras), "excluidas": sum(q in fuera for q in nuestras)}
    return err, avisos, cuenta, zonas


def poner_nombres(archivo, base):
    """Escribe el nombre de cada misión como comentario al final de su línea. No toca nada más."""
    crudo = archivo.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in crudo else "\n"
    sal = []
    for l in crudo.split(nl):
        m = re.match(r"^(  - (\d+): (?:\w+|\{.*\}))\s*(?:#.*)?$", l)
        if m and int(m[2]) in base:
            f = base[int(m[2])]
            l = f"{m[1]}  # {f['name']} ({f.get('questLevel')})"
        sal.append(l)
    nuevo = nl.join(sal)
    if yaml.safe_load(nuevo) != yaml.safe_load(crudo):
        raise SystemExit("poner_nombres cambiaría el contenido: no se escribe nada")
    if nuevo != crudo:
        archivo.write_bytes(nuevo.encode("utf-8"))


def recuento(ruta, base, zonas):
    """Lo que cuenta en el progreso: total de la ruta y por personaje."""
    filas = [(q, m) for c in ruta["capitulos"] for q, m in lineas(c["misiones"])]
    grupos = {}  # de los capítulos a elegir cuenta uno; el addon empieza contando el primero
    for c in ruta["capitulos"]:
        if c.get("eleccion"):
            grupos.setdefault(c["eleccion"]["grupo"], c["eleccion"]["opcion"])
    cuentan = [(q, m) for c in ruta["capitulos"] if c.get("tipo") != "banda"
               and (not c.get("eleccion") or grupos[c["eleccion"]["grupo"]] == c["eleccion"]["opcion"]) for q, m in lineas(c["misiones"])
               if suya(base[q]) in zonas and m["peso"] not in ("relleno", "repetible", "clase") and not m.get("sin_confirmar")
               and BANDAS.get(m.get("banda"), True)]

    def personaje(raza):
        hechas, n, p = set(), 0, 0
        for q, m in cuentan:
            r = base[q].get("requiredRaces", 0) & 0x7FF
            if r and not r & raza:
                continue
            if any(x in hechas for x in base[q].get("exclusiveTo") or []):
                continue
            hechas.add(q)
            n += 1
            p += m["peso"] == "principal"
        return {"total": n, "principal": p}
    pesos = {p: sum(m["peso"] == p for q, m in filas
                    if p == "clase" or suya(base[q]) in zonas) for p in PESOS}
    return {"pesos": pesos, "elfo": personaje(8), "humano": personaje(1),
            "enlaces": sum(suya(base[q]) not in zonas and m["peso"] != "clase" for q, m in filas)}


def lua_texto(t):
    return '"' + " ".join(str(t).split()).replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_idiomas(d):
    return "{ es = " + lua_texto(d["es"]) + ", en = " + lua_texto(d["en"]) + " }"


def generar_lua(rutas, cuentas, base):
    """El Lua que lee el addon: solo números, etiquetas y nuestros textos. Las notas se quedan en el YAML.
    «fuera» marca las que ya son de otra zona: así Adaptar.lua sabe qué ha movido QuestieDB después.
    Los comentarios PRUEBA llevan los totales (elfo druida y humano brujo), para comprobar que el addon cuenta igual."""
    sal = ["-- GENERADO por herramientas/rutas.py a partir de rutas/zonas/*.yaml. No editar: se sobrescribe.",
           "local _, ns = ...", "", "-- Las bandas, y si ya están abiertas en Forever (rutas/bandas.yaml).",
           "ns.BANDAS = { " + ", ".join(f"[{n}] = {str(a).lower()}" for n, a in BANDAS.items()) + " }", "", "ns.RUTAS = {"]

    def misiones(ms, zonas):
        for q, m in lineas(ms):
            extra = "".join([f', paso = "{m["paso"]}"' if m.get("paso") else "",
                             ", fuera = true" if suya(base[q]) not in zonas else "",
                             ", sinConfirmar = true" if m.get("sin_confirmar") else "",
                             f", banda = {m['banda']}" if m.get("banda") else ""])
            sal.append(f'        {{ {q}, "{m["peso"]}"{extra} }},')

    for r in rutas:
        c = cuentas[r["id"]]
        sal.append(f'  -- PRUEBA {r["id"]} {c["elfo"]["total"]} {c["elfo"]["principal"]} {c["humano"]["total"]} {c["humano"]["principal"]}')
        sal.append(f'  {{ id = "{r["id"]}", zona = {r["zona"]}, faccion = "{r["faccion"]}", titulo = {lua_idiomas(r["titulo"])},')
        if r.get("subzonas"):
            sal.append(f'    subzonas = {{ {", ".join(str(z) for z in r["subzonas"])} }},')
        if r.get("excluidas"):
            sal.append(f'    excluidas = {{ {", ".join(str(next(iter(x))) for x in r["excluidas"])} }},')
        sal.append("    capitulos = {")
        zonas = zonas_de(r)
        for c in r["capitulos"]:
            maz = f', mazmorra = {c["mazmorra"]}, nivel = {{ {c["nivel"][0]}, {c["nivel"][1]} }}' if c.get("tipo") in INSTANCIAS else ""
            maz += ", banda = true" if c.get("tipo") == "banda" else ""
            maz += f', grupo = "{c["eleccion"]["grupo"]}", opcion = "{c["eleccion"]["opcion"]}"' if c.get("eleccion") else ""
            sal.append(f'      {{ id = "{c["id"]}"{maz}, titulo = {lua_idiomas(c["titulo"])},')
            sal.append(f'        resumen = {lua_idiomas(c["resumen"])},')
            misiones(c["misiones"], zonas)
            sal.append("      },")
        for a in r.get("apartados") or []:
            sal.append(f'      {{ id = "{a["id"]}", apartado = true, titulo = {lua_idiomas(a["titulo"])},')
            misiones(a["misiones"], zonas)
            sal.append("      },")
        sal += ["    },", "  },"]
    sal += ["}", ""]
    return "\n".join(sal)


def foto(rutas, base):
    """Lo que se compara de una vez para otra."""
    r = {}
    for ruta in rutas:
        grupos = ruta["capitulos"] + (ruta.get("apartados") or [])
        r[ruta["id"]] = {"capitulos": {g["id"]: [g["titulo"], g.get("resumen"), g.get("nivel")] for g in grupos},
                         "misiones": [[q, g["id"], m["peso"], m.get("paso")] for g in grupos for q, m in lineas(g["misiones"])]}
    return {"rutas": r, "questiedb": sorted(base)}


def cambios(antes, ahora, base):
    """Lista de frases con lo que ha cambiado."""
    def n(q):
        return f"{q} «{base.get(q, {}).get('name', '?')}»"

    sal = []
    for rid, r in ahora["rutas"].items():
        v = antes["rutas"].get(rid)
        if not v:
            sal.append(f"{rid}: ruta nueva, {len(r['misiones'])} misiones")
            continue
        vm, am = {x[0]: x for x in v["misiones"]}, {x[0]: x for x in r["misiones"]}
        sal += [f"{rid}: entra {n(q)} en {am[q][1]}" for q in am if q not in vm]
        sal += [f"{rid}: sale {n(q)}, que estaba en {vm[q][1]}" for q in vm if q not in am]
        comunes_v, comunes_a = [q for q in vm if q in am], [q for q in am if q in vm]
        for q in comunes_a:
            if am[q][1] != vm[q][1]:
                sal.append(f"{rid}: {n(q)} pasa de {vm[q][1]} a {am[q][1]}")
            if am[q][2:] != vm[q][2:]:
                sal.append(f"{rid}: {n(q)} pasa de {vm[q][2]} a {am[q][2]}"
                           + (f" (paso: {vm[q][3] or 'no'} → {am[q][3] or 'no'})" if am[q][3] != vm[q][3] else ""))
        # Movidas dentro de su capítulo: las que hay que quitar para que el resto quede igual ordenado.
        from difflib import SequenceMatcher
        iguales = {comunes_v[b.a + i] for b in SequenceMatcher(None, comunes_v, comunes_a, False).get_matching_blocks()
                   for i in range(b.size)}
        sal += [f"{rid}: {n(q)} cambia de sitio en {am[q][1]}" for q in comunes_a if q not in iguales and am[q][1] == vm[q][1]]
        vc, ac = v["capitulos"], r["capitulos"]
        sal += [f"{rid}: capítulo nuevo, {c}" for c in ac if c not in vc] + [f"{rid}: capítulo quitado, {c}" for c in vc if c not in ac]
        if [c for c in vc if c in ac] != [c for c in ac if c in vc]:
            sal.append(f"{rid}: los capítulos cambian de orden")
        for c in ac:
            if c in vc:
                sal += [f"{rid}: cambia {que} de {c}" for que, x, y in zip(("el título", "el resumen", "el nivel"), vc[c], ac[c]) if x != y]
    sal += [f"{rid}: ruta quitada" for rid in antes["rutas"] if rid not in ahora["rutas"]]
    va, aa = set(antes["questiedb"]), set(ahora["questiedb"])
    for que, qs in (("aparecen", sorted(aa - va)), ("desaparecen", sorted(va - aa))):
        if qs:
            sal.append(f"QuestieDB: {que} {len(qs)} misiones: " + ", ".join(n(q) for q in qs[:20]) + (" …" if len(qs) > 20 else ""))
    return sal


def pruebas():
    """Pasa probar.py en los dos idiomas a la vez. Devuelve las salidas de los que fallan."""
    ps = [(i, subprocess.Popen([sys.executable, str(RAIZ / "herramientas" / "pruebas" / "probar.py"), i], stdin=subprocess.DEVNULL,
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT)) for i in ("esES", "enUS")]
    mal = []
    for i, p in ps:
        sal = p.communicate()[0].decode("utf-8", "replace")
        print(f"  pruebas en {i}:", "bien" if p.returncode == 0 else "FALLAN")
        if p.returncode:
            mal.append("\n".join([x for x in sal.splitlines() if "[FALLO]" in x or "ERROR" in x] or sal.splitlines()[-12:]))
    return mal


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    solo = "--validar" in sys.argv
    base, mal, buenas = leer_base(), 0, []
    sueltos = [Path(a) for a in sys.argv[1:] if a.endswith(".yaml")] if solo else []
    ids = {}
    for archivo in sueltos or sorted((RAIZ / "rutas" / "zonas").glob("*.yaml")):
        ruta = yaml.safe_load(archivo.read_text(encoding="utf-8"))
        err, avisos, cuenta, zonas = validar(ruta, base)
        for g in ruta["capitulos"] + (ruta.get("apartados") or []):
            # El addon recuerda por su id qué capítulos ha abierto el jugador: no puede repetirse entre zonas.
            if g.get("id") in ids and g in ruta["capitulos"]:
                err.append(f"{g['id']}: ese id ya lo usa {ids[g['id']]}")
            ids[g.get("id")] = archivo.name
        print(f"== {archivo.name}")
        for z, c in cuenta.items():
            print(f"  zona {z}: {c['base']} en QuestieDB, {c['otra']} de la otra facción, {c['nuestras']} nuestras; "
                  f"{c['ruta']} en la ruta, {c['excluidas']} excluidas")
        for a in avisos:
            print("  aviso:", a)
        for e in err:
            print("  ERROR:", e)
        if err:
            mal += len(err)
            continue
        r = recuento(ruta, base, zonas)
        print("  etiquetas:", ", ".join(f"{k} {v}" for k, v in r["pesos"].items()), "· enlaces a otras zonas", r["enlaces"])
        print("  progreso: elfo de la noche", r["elfo"], "· humano", r["humano"])
        buenas.append((archivo, ruta, cuenta, r, zonas))
    if mal or solo:
        print("ERRORES:", mal, "" if not mal else "· no se ha generado nada")
        return bool(mal)

    import logros
    import textos
    errores, lua_logros = logros.preparar()
    if errores:
        print("\n".join("  ERROR: " + e for e in errores))
        print("ERRORES:", len(errores), "· no se ha generado nada")
        return True
    anteriores = {a: a.read_bytes() for a in (GENERADO, logros.GENERADO) if a.exists()}
    textos.actualizar()
    print("== addon")
    # Por el nivel de su misión mediana: el orden «por lore» del rastreador recorre las zonas así.
    por_nivel = sorted(buenas, key=lambda x: (sorted(base[q].get("questLevel", 0) for c in x[1]["capitulos"] if not c.get("tipo")
                                                     for q, m in lineas(c["misiones"])) or [99])[sum(len(c["misiones"]) for c in x[1]["capitulos"] if not c.get("tipo")) // 2])
    GENERADO.write_text(generar_lua([x[1] for x in por_nivel], {x[1]["id"]: x[3] for x in buenas}, base), encoding="utf-8", newline="\n")
    logros.GENERADO.write_text(lua_logros, encoding="utf-8", newline="\n")
    fallos = pruebas()
    if fallos:
        print("\n".join(fallos))
        for archivo, contenido in anteriores.items():
            archivo.write_bytes(contenido)
        print("Las pruebas fallan: el addon se queda como estaba.")
        return True

    from pagina_ruta import crear, indice
    for archivo, ruta, cuenta, r, zonas in buenas:
        poner_nombres(archivo, base)
        crear(RAIZ, ruta, base, cuenta, r, zonas)
    print(f"  {len(buenas)} páginas en Doc/Rutas por zona, y {indice(RAIZ, por_nivel, base).name}")
    ahora = foto([x[1] for x in buenas], base)
    print("== cambios desde la vez anterior")
    lista = cambios(json.loads(ULTIMA.read_text(encoding="utf-8")), ahora, base) if ULTIMA.exists() else ["es la primera vez"]
    print("\n".join("  " + x for x in lista or ["ninguno"]))
    ULTIMA.write_text(json.dumps(ahora, ensure_ascii=False), encoding="utf-8")
    print("Hecho. En el juego, escribe /reload.")
    return False


if __name__ == "__main__":
    sys.exit(main())
