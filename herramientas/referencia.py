"""Reúne en textos/referencia/ la narración en inglés de las misiones, para escribir rutas y resúmenes.

Es material de trabajo: son textos de Blizzard, no van al addon ni a git (textos/ está en .gitignore).
  clasicas.json   de la base abierta de CMaNGOS (github.com/cmangos/classic-db), de una sola descarga
  forever.json    las nuevas de Forever, de loreforeverwow.com: una página por misión, despacio, y solo las que faltan
                  (solo el texto del juego; su apartado «The story» no se guarda, que lo redactan ellos)

Uso:
  .venv\\Scripts\\python herramientas\\referencia.py             descarga lo que falte (se puede cortar y repetir)
  .venv\\Scripts\\python herramientas\\referencia.py --zona 40 1581 [--horda]
                                                   dossier de una zona y sus mazmorras: por cadenas, la ficha de cada
                                                   misión con sus textos (O objetivo, D al ofrecerla, P progreso, F entrega)
"""
import gzip, html, json, re, sys, time, urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
CARPETA = RAIZ / "textos" / "referencia"
CLASICAS, FOREVER = CARPETA / "clasicas.json", CARPETA / "forever.json"
SQL = "https://raw.githubusercontent.com/cmangos/classic-db/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz"
WEB = "https://loreforeverwow.com"
CAMPOS = ("titulo", "descripcion", "objetivo", "progreso", "final")


def bajar(url):
    peticion = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(peticion, timeout=60) as r:
        return r.read()


def leer(archivo):
    return {int(q): f for q, f in json.loads(archivo.read_text(encoding="utf-8")).items()} if archivo.exists() else {}


def guardar(archivo, datos):
    archivo.parent.mkdir(parents=True, exist_ok=True)
    archivo.write_text(json.dumps(datos, ensure_ascii=False, indent=0), encoding="utf-8")


def limpio(t):
    return re.sub(r"[ \t]+", " ", re.sub(r"(\$B)+", "\n", t, flags=re.I)).strip()


def filas_sql(texto, tabla):
    """Cada fila de los INSERT de una tabla, como {columna: valor}."""
    crea = re.search(r"CREATE TABLE `%s` \((.*?)\n\)" % tabla, texto, re.S)[1]
    columnas = re.findall(r"^\s*`(\w+)`", crea, re.M)
    valor = re.compile(r"'((?:[^'\\]|\\.|'')*)'|([^,()']+)", re.S)
    for ins in re.finditer(r"INSERT INTO `%s`[^V]*VALUES\s*(.*?);\n" % tabla, texto, re.S):
        i, crudo = 0, ins[1]
        while (i := crudo.find("(", i)) >= 0:
            i, fila = i + 1, []
            while True:
                m = valor.match(crudo, i)
                v = m[1] if m[1] is not None else m[2].strip()
                if m[1] is not None:
                    v = re.sub(r"\\(.)", lambda x: {"n": "\n", "r": "", "0": ""}.get(x[1], x[1]), v.replace("''", "'"))
                fila.append(v)
                i = m.end()
                if crudo[i] == ")":
                    break
                i += 1
            i += 1
            yield dict(zip(columnas, fila))


def clasicas():
    if CLASICAS.exists():
        return
    texto = gzip.decompress(bajar(SQL)).decode("utf-8", "replace")
    datos = {}
    for f in filas_sql(texto, "quest_template"):
        ficha = dict(zip(CAMPOS, (limpio(f[c]) for c in ("Title", "Details", "Objectives", "RequestItemsText", "OfferRewardText"))))
        datos[int(f["entry"])] = {c: v for c, v in ficha.items() if v and v != "NULL"}
    guardar(CLASICAS, datos)
    print("clásicas:", len(datos))


def pagina(crudo):
    t = re.sub(r"(?s)<(script|style|svg)[^>]*>.*?</\1>", "", crudo)
    t = html.unescape(re.sub(r"<[^>]+>", "\n", t))
    renglones = [x.strip() for x in t.split("\n") if x.strip()]
    ficha, campo = {}, None
    titulos = {"Quest text": "descripcion", "Progress": "progreso", "Completion": "final"}
    ruido = re.compile(r"^(▶|(Fem|M)ale narrator.*|Quest giver.*|\d+:\d\d|Show the words|Report a problem.*|Listen.*)$")
    for r in renglones:
        if r in titulos:
            campo = titulos[r]
        elif r in ("The story", "On the same road", "Hear it in game", "Look it up", "Hear it as you play") or r.startswith("Where "):
            campo = None
        elif campo and not ruido.match(r):
            ficha[campo] = (ficha.get(campo, "") + "\n" + r).strip()
    return ficha


def forever(base, faccion="alianza"):
    from rutas import es_de
    datos = leer(FOREVER)
    enlaces = {int(m[1]): m[0] for m in re.finditer(r"/lore/quest/(\d+)-[^<]*", bajar(WEB + "/lore/sitemap.xml").decode())}
    faltan = [q for q in sorted(enlaces) if q > 70000 and q in base and q not in datos and es_de(base[q], faccion)]
    print("nuevas por leer:", len(faltan), flush=True)
    from concurrent.futures import ThreadPoolExecutor

    def una(q):
        for espera in (0.3, 10):
            time.sleep(espera)
            try:
                return pagina(bajar(WEB + enlaces[q]).decode("utf-8", "replace"))
            except Exception as e:
                error = e
        print(q, error, flush=True)

    with ThreadPoolExecutor(4) as varias:  # cuatro a la vez: ni lento ni una carga para la web
        for i in range(0, len(faltan), 40):
            tanda = faltan[i:i + 40]
            leidas = {q: f for q, f in zip(tanda, varias.map(una, tanda)) if f is not None}
            datos.update(leidas)
            guardar(FOREVER, datos)
            print(i + len(tanda), "de", len(faltan), flush=True)
            if not leidas:
                print("la web rechaza las lecturas: se deja aquí")
                break
    guardar(FOREVER, datos)
    print("nuevas:", len(datos), "con texto:", sum(bool(f) for f in datos.values()))


CLASES = {1: "guerrero", 2: "paladín", 4: "cazador", 8: "pícaro", 16: "sacerdote", 64: "chamán", 128: "mago", 256: "brujo", 1024: "druida"}
RAZAS = {1: "humano", 2: "orco", 4: "enano", 8: "elfo de la noche", 16: "no-muerto", 32: "tauren", 64: "gnomo", 128: "trol"}


def fichas(base):
    """Lo que falta en leer_base para el dossier: objetivo, quién la recibe y profesión."""
    from questiedb import G, lua
    lua.execute(r'''
    local bd=LORE_DATOS.BD(); local Q=bd.Quest
    function EXTRA(f) for _,q in ipairs(Q.GetAllIds()) do
      local t=Q.objectivesText(q); if type(t)=="table" then t=table.concat(t," ") end
      local e=Q.finishedBy(q) or {}; local n,o=(e[1] or {})[1],(e[2] or {})[1]
      f(q,t or "",n and bd.Npc.name(n) or o and bd.Object.name(o) or "",Q.requiredSkill(q) and 1 or 0) end end''')

    def poner(q, objetivo, recibe, oficio):
        t = [x.encode("latin-1").decode("utf-8", "replace") for x in (objetivo, recibe)]
        base[int(q)].update(objetivo=t[0], recibe=t[1], oficio=bool(oficio))
    G.EXTRA(poner)


def dossier(areas, faccion):
    from rutas import es_de
    base = leer_base()
    fichas(base)
    textos = {**leer(CLASICAS), **leer(FOREVER)}
    leidos = yaml_leido()
    suyas = {q for q, f in base.items() if f.get("area") in areas and es_de(f, faccion)}
    vecinas = {q: set() for q in suyas}
    for q in suyas:
        f = base[q]
        for p in [abs(x) for c in ("preQuestSingle", "preQuestGroup") for x in f.get(c) or []] + [f.get("nextQuestInChain"), f.get("breadcrumbForQuestId")]:
            if p in suyas:
                vecinas[q].add(p)
                vecinas[p].add(q)
    grupos, vistas = [], set()
    for q in sorted(suyas, key=lambda q: (base[q].get("questLevel", 0), q)):
        if q in vistas:
            continue
        cola, grupo = [q], []
        vistas.add(q)
        while cola:
            a = cola.pop(0)
            grupo.append(a)
            for b in sorted(vecinas[a] - vistas):
                vistas.add(b)
                cola.append(b)
        grupos.append(sorted(grupo, key=lambda a: (base[a].get("questLevel", 0), a)))

    def otra(q):
        f = base.get(q)
        return f"{q}" if q in suyas else f"{q} «{f['name']}» (de fuera, área {f['area']}, nivel {f.get('questLevel')})" if f else f"{q} (no existe)"

    sin = [q for q in sorted(suyas) if not (textos.get(q) or {}).get("descripcion")]
    print(f"# {len(suyas)} misiones ({faccion}), {len(grupos)} grupos. Sin narración: {', '.join(map(str, sin)) or 'ninguna'}")
    for grupo in grupos:
        print("\n---- " + ("cadena" if len(grupo) > 1 else "suelta"))
        for q in grupo:
            f, t = base[q], textos.get(q) or {}
            marcas = [f"CLASE {'/'.join(n for b, n in CLASES.items() if f['requiredClasses'] & b)}"] if f.get("requiredClasses") else []
            marcas += ["REPETIBLE"] if f.get("specialFlags", 0) & 1 else []
            marcas += ["PROFESIÓN"] if f["oficio"] else []
            r = f.get("requiredRaces", 0) & 0xFF
            nuestras = r & {"alianza": 1 | 4 | 8 | 64, "horda": 2 | 16 | 32 | 128}[faccion]
            if r and nuestras not in (77, 178):
                marcas.append("solo " + "/".join(n for b, n in RAZAS.items() if nuestras & b))
            rel = [f"{nombre}: {', '.join(otra(abs(x)) for x in v)}" for nombre, v in (
                ("exige una de", f.get("preQuestSingle")), ("exige todas", f.get("preQuestGroup")), ("excluye", f.get("exclusiveTo")),
                ("sigue", [f["nextQuestInChain"]] if f.get("nextQuestInChain") else None),
                ("solo lleva a", [f["breadcrumbForQuestId"]] if f.get("breadcrumbForQuestId") else None)) if v]
            print(f"\n[{q}] {f['name']} / {t.get('titulo', '-')} · área {f['area']} · nivel {f.get('questLevel')} (desde {f.get('requiredLevel')})"
                  f" · da: {f.get('dador') or '¿?'} · recibe: {f['recibe'] or '¿?'}" + "".join(f" · {m}" for m in marcas + rel))
            print("O:", " ".join(f["objetivo"].split()))
            for letra, campo in (("D", "descripcion"), ("P", "progreso"), ("F", "final")):
                v = (leidos.get(q) or {}).get(campo)
                if v or t.get(campo):
                    print(f"{letra}{' (juego)' if v else ''}:", " ".join((v or t[campo]).split()))


def yaml_leido():
    """Los textos reales en español que ha ido leyendo el usuario: mandan sobre los de las webs."""
    import yaml
    archivo = RAIZ / "textos" / "esES.yaml"
    d = yaml.safe_load(archivo.read_text(encoding="utf-8")) if archivo.exists() else {}
    return d.get("misiones", d)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    args, sys.argv = sys.argv[1:], sys.argv[:1]
    from rutas import leer_base
    if "--zona" in args:
        dossier({int(a) for a in args if a.isdigit()}, "horda" if "--horda" in args else "alianza")
    else:
        clasicas()
        forever(leer_base())
