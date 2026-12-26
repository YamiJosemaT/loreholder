"""Crea la página de revisión de una ruta (Doc/Rutas por zona/<zona>.html) y el índice de todas. Las usa rutas.py."""
from html import escape as e
from urllib.parse import quote

ETIQ = {"principal": "Principal", "secundaria": "Secundaria", "opcional": "Opcional",
        "relleno": "Relleno", "repetible": "Repetible", "clase": "Clase"}
POR = {"historia": "por la historia", "cadena": "el de su cadena", "nivel": "por nivel", "criterio": "criterio nuestro"}

CSS = """
:root{color-scheme:light dark;--bg:light-dark(#fff,#15121f);--ink:light-dark(#1d1830,#e9e5f3);--sua:light-dark(#5b5470,#aaa3bf);--raya:light-dark(#d9d4e6,#39324f);--caja:light-dark(#f5f2fb,#1f1a2e);--ac:light-dark(#5a35a8,#c0a4ff);--oro:light-dark(#8a5a00,#ffd100)}
*{box-sizing:border-box;min-width:0}html{scroll-padding-top:64px}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 "Segoe UI",system-ui,sans-serif}
main,header>div{max-width:920px;margin-inline:auto;padding-inline:16px}
header{background:linear-gradient(#2a2150,#17303a);color:#efeafc;padding:32px 0 26px}header p{color:#d5cdea;margin:0}
h1{font-size:2rem;line-height:1.15;margin:0 0 8px}h2{font-size:1.4rem;line-height:1.25;margin:44px 0 8px}h3{font-size:1.02rem;margin:0}
p{max-width:75ch;margin:8px 0}a{color:var(--ac)}.sua{color:var(--sua);font-size:.93rem}
nav{position:sticky;top:0;z-index:2;background:var(--bg);border-bottom:1px solid var(--raya)}
nav div{max-width:920px;margin:auto;padding:8px 16px;display:flex;gap:10px;align-items:center;justify-content:space-between;flex-wrap:wrap}
button,select,textarea{font:inherit;color:inherit;background:var(--caja);border:1px solid var(--raya);border-radius:6px}
button{min-height:40px;padding:0 14px;cursor:pointer;border-color:var(--ac);color:var(--ac)}
select{min-height:34px;padding:2px 6px}textarea{width:100%;min-height:44px;padding:8px 10px;margin-top:8px;resize:vertical}
:focus-visible{outline:2px solid var(--ac);outline-offset:2px}
.tab{overflow-x:auto}table{border-collapse:collapse;margin:8px 0}td,th{text-align:left;padding:7px 18px 7px 0;border-bottom:1px solid var(--raya);vertical-align:top}td.n{font-variant-numeric:tabular-nums}
.duda{border-top:1px solid var(--raya);padding:14px 0}
.res{background:var(--caja);border:1px solid var(--raya);border-radius:6px;padding:10px 14px;margin:10px 0}.res p{margin:4px 0}
ol.mis{list-style:none;margin:12px 0;padding:0}
.mi{display:grid;grid-template-columns:1fr auto;gap:2px 14px;padding:9px 0;border-top:1px solid var(--raya);align-items:start}
.mi .n{font-weight:600}.mi.principal .n{color:var(--oro)}.mi.enlace .n{font-weight:400}.mi small{display:block;color:var(--sua);font-size:.88rem}
.mi select.cambio{border-color:var(--ac);color:var(--ac)}
.mar{font-size:.82rem;font-weight:400;border:1px solid var(--raya);border-radius:4px;padding:0 6px;margin-left:6px;color:var(--ink);white-space:nowrap}
details{margin:10px 0}summary{cursor:pointer;color:var(--ac)}
@media(max-width:520px){.mi{grid-template-columns:1fr}h1{font-size:1.6rem}}
"""

JS = """
const K='loreholder-revision-'+document.body.dataset.ruta,D=JSON.parse(localStorage.getItem(K)||'{}');
const campos=[...document.querySelectorAll('[data-id]')];
function ver(){let n=0;for(const c of campos){const d=c.dataset.serie||'',y=c.value.trim()!==d;c.classList.toggle('cambio',y);n+=y}
 document.getElementById('n').textContent=n?n+(n===1?' cambio o nota':' cambios o notas'):'Sin cambios todavía'}
for(const c of campos){if(c.dataset.id in D)c.value=D[c.dataset.id];
 c.addEventListener('input',()=>{if(c.value.trim()===(c.dataset.serie||''))delete D[c.dataset.id];else D[c.dataset.id]=c.value;localStorage.setItem(K,JSON.stringify(D));ver()})}
ver();
document.getElementById('copiar').onclick=async ev=>{
 const l=campos.filter(c=>c.value.trim()!==(c.dataset.serie||'')).map(c=>c.dataset.serie?`- ${c.dataset.nombre}: ${c.dataset.serie} → ${c.value}`:`- ${c.dataset.nombre}: ${c.value.trim()}`);
 const t='Revisión de la ruta '+document.body.dataset.titulo+'\\n'+(l.length?l.join('\\n'):'Sin cambios.');
 let ok=true;try{await navigator.clipboard.writeText(t)}catch(x){const a=document.createElement('textarea');a.value=t;document.body.append(a);a.select();ok=document.execCommand('copy');a.remove()}
 ev.target.textContent=ok?'Copiado':'No se pudo copiar';setTimeout(()=>ev.target.textContent='Copiar mis cambios',1800)};
"""


def ficha_url(q):
    return f"https://bindonforever.com/quest/{q}" if q >= 78000 else f"https://www.wowhead.com/classic/quest={q}"


def fuente(f):
    tipo, _, v = f.partition(":")
    if tipo == "narracion":
        return "narración de cada misión (enlace en su número)"
    if tipo == "wiki":
        return f'<a href="https://warcraft.wiki.gg/wiki/{quote(v.replace(" ", "_"))}">Warcraft Wiki: {e(v)}</a>'
    if tipo == "forever":
        return f'<a href="{ficha_url(int(v))}">misión {v} en Bind on Forever</a>'
    if tipo == "web":
        return e(v)
    if tipo == "guardado":
        return f"texto de la misión {v} guardado por el addon"
    return e(f)


def crear(raiz, ruta, base, cuenta, r, zonas):
    from rutas import BANDAS, lineas

    def mision(q, m, cuenta_aqui):
        f, marcas = base[q], []
        if m.get("paso"):
            marcas.append("Misión de paso")
        if cuenta_aqui and f["area"] not in zonas and m["peso"] != "clase":
            marcas.append("Enlace: no cuenta")
        if m.get("sin_confirmar"):
            marcas.append("Sin confirmar")
        if not BANDAS.get(m.get("banda"), True):
            marcas.append("Aún no está en Forever")
        op = "".join(f'<option value="{k}"{" selected" if k == m["peso"] else ""}>{v}</option>' for k, v in ETIQ.items())
        n = e(f["name"])
        pie = f'<a href="{ficha_url(q)}">{q}</a> · nivel {f.get("questLevel", "?")}, desde el {f.get("requiredLevel", "?")}'
        if f.get("dador"):
            pie += f' · {e(f["dador"])}'
        nota = f"<small>{e(m['nota'])}</small>" if m.get("nota") else ""
        enlace = " enlace" if "Enlace: no cuenta" in marcas else ""
        return (f'<li class="mi {m["peso"]}{enlace}"><div><span class="n">{n}</span>'
                + "".join(f'<span class="mar">{x}</span>' for x in marcas) + f"<small>{pie}</small>{nota}</div>"
                f'<select data-id="{q}" data-serie="{m["peso"]}" data-nombre="{q} {n}" aria-label="Etiqueta de {n}">{op}</select></li>')

    def lista(ms, cap):
        return '<ol class="mis">' + "".join(mision(q, m, cap) for q, m in lineas(ms)) + "</ol>"

    def nota(gid, tit, texto):
        return (f'<textarea rows="1" data-id="nota-{gid}" data-nombre="{e(tit)}" placeholder="{e(texto)}" '
                f'aria-label="{e(texto)} ({e(tit)})"></textarea>')

    # Una zona sin jugar: los resúmenes, plegados.
    sin_jugar = ruta.get("sin_jugar")
    entrada = ("Aún no has jugado esta zona, así que los resúmenes están plegados: ábrelos al acabar cada capítulo, o antes si no te importa saberlo. "
               "Los títulos y las notas no cuentan nada de lo que pasa." if sin_jugar else
               "Lee los capítulos y piensa si cuentan la historia como la recuerdas.")
    cabecera = ("La que está en el addon. Los resúmenes están plegados para no destripar la historia." if sin_jugar else
                "La que está en el addon. Contiene toda la historia de la zona: los resúmenes están a la vista.")
    comprobado = "".join(f"\n<li>{e(x)}</li>" for x in ruta.get("comprobado") or [])
    caps = []
    for i, c in enumerate(ruta["capitulos"], 1):
        ms = list(lineas(c["misiones"]))
        dentro = [(q, m) for q, m in ms if base[q]["area"] in zonas]
        niv = [base[q]["questLevel"] for q, m in dentro if m["peso"] != "repetible"] or [base[q]["questLevel"] for q, m in ms] or [0]
        por = c["orden"]
        tit = c["titulo"]["es"]
        caps.append(
            f'<section id="{c["id"]}"><h2>{i}. {e(tit)}</h2>'
            f'<p class="sua">{f"Mazmorra de nivel {c['nivel'][0]} a {c['nivel'][1]}: antes, «Siguiente paso» no manda aquí · " if c.get("tipo") == "mazmorra" else "Banda que Forever aún no ha abierto: no sale en el addon · " if c.get("tipo") == "banda" and not BANDAS[c["mazmorra"]] else "Banda: lleva su propia cuenta y no hace falta para el logro de la zona · " if c.get("tipo") == "banda" else "A elegir: basta con completar uno de los dos bandos · " if c.get("eleccion") else ""}{len(dentro)} misiones, '
            f'{sum(m["peso"] == "principal" for _, m in dentro)} principales · misiones de nivel {min(niv)} a {max(niv)}</p>'
            f'<div class="res"><h3>Resumen (en el addon, solo al terminar el capítulo)</h3>'
            + ('<details><summary>Enseñar el resumen (destripa el capítulo)</summary>' if sin_jugar else "")
            + f'<p>{e(c["resumen"]["es"])}</p>'
            f'<details><summary>En inglés: {e(c["titulo"]["en"])}</summary><p lang="en">{e(c["resumen"]["en"])}</p></details>'
            + ("</details>" if sin_jugar else "") + "</div>"
            f''
            f'<p class="sua">Orden: {POR[por["por"]]}. {e(por.get("nota", ""))}<br>Confianza en la historia: {c["confianza"]}. '
            f'Fuentes: {"; ".join(fuente(x) for x in c["fuentes"])}.</p>'
            + lista(c["misiones"], True) + nota(c["id"], f"Capítulo {i}, {tit}", "Notas sobre este capítulo") + "</section>")

    dudas = "".join(f'<div class="duda"><h3>{e(d["pregunta"])}</h3><p>{e(d["detalle"])}</p>'
                    + nota(f"duda-{i}", "Duda: " + d["pregunta"], "Tu respuesta") + "</div>"
                    for i, d in enumerate(ruta.get("dudas") or [], 1))
    nombres = {ruta["zona"]: ruta["titulo"]["es"], **(ruta.get("subzonas") or {})}
    nombres.update({c["mazmorra"]: c["titulo"]["es"] for c in ruta["capitulos"] if c.get("tipo") in ("mazmorra", "banda")})
    filas = "".join(f'<tr><td>{e(nombres[z])}</td><td class="n">{c["base"]}</td><td class="n">{c["otra"]}</td>'
                    f'<td class="n">{c["nuestras"]}</td><td class="n">{c["ruta"]}</td></tr>' for z, c in cuenta.items())
    pesos = "".join(f'<tr><td>{ETIQ[k]}</td><td class="n">{v}</td></tr>' for k, v in r["pesos"].items())
    aparte = "".join(f'<h3>{e(a["titulo"]["es"])}</h3>' + lista(a["misiones"], False) for a in ruta.get("apartados") or [])
    otras = "".join(f"<li>{q} {e(base[q]['name'])}: {e(t)}</li>" for x in ruta.get("de_otra_zona") or [] for q, t in x.items())
    excluidas = "".join(f"<li>{q} {e(base[q]['name'])}: {e(t)}</li>" for x in ruta.get("excluidas") or [] for q, t in x.items())
    titulo = ruta["titulo"]["es"]
    el, hu = r["elfo"], r["humano"]
    html = f"""<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Ruta de lore: {e(titulo)}</title><style>{CSS}</style></head>
<body data-ruta="{ruta['id']}" data-titulo="{e(titulo)}">
<header><div><h1>Ruta de lore: {e(titulo)}</h1><p>{cabecera}</p></div></header>
<nav><div><span id="n" role="status"></span><button id="copiar">Copiar mis cambios</button></div></nav>
<main>
<p>{entrada} Si una etiqueta no te convence, cámbiala en su lista; si algo no encaja, escríbelo en las notas. Se guarda en este navegador. Al acabar, pulsa «Copiar mis cambios» y pégamelo en el chat.</p>

{"<h2>Lo que necesito que decidas</h2>" + dudas if dudas else ""}

<h2>El recuento</h2>
<div class="tab"><table><tr><th></th><th>En QuestieDB</th><th>De la otra facción</th><th>Tuyas</th><th>En la ruta</th></tr>{filas}</table></div>
<div class="tab"><table><tr><th>Etiqueta</th><th>Misiones</th></tr>{pesos}</table></div>
<p>El progreso será sobre <b>{el['total']}</b> misiones con tu elfo de la noche y <b>{hu['total']}</b> con tu humano, con <b>{el['principal']}</b> principales. {e(ruta.get('nota_progreso') or '')}</p>

{''.join(caps)}

<section id="apartados"><h2>Aparte: profesiones y festividades</h2>
<p>Salen en apartados propios y no cuentan en el progreso.</p>{aparte}
<h3>Pasan por aquí, pero son de otra historia</h3><ul>{otras}</ul>
<h3>Fuera de la ruta</h3><ul>{excluidas}</ul></section>

<h2>Qué se ha comprobado y qué no</h2>
<ul>
<li>El orden de las cadenas, los niveles y las facciones salen de QuestieDB y se comprueban solos cada vez que se genera esta página.</li>{comprobado}
<li>Warcraft Wiki no permite la lectura automática. La he contrastado solo por los fragmentos que muestra el buscador.</li>
</ul>
</main><script>{JS}</script></body></html>
"""
    destino = raiz / "Doc" / "Rutas por zona" / f"{titulo}.html"
    destino.parent.mkdir(parents=True, exist_ok=True)
    destino.write_text(html, encoding="utf-8")
    return destino


def indice(raiz, buenas, base):
    """Doc/Rutas de lore - Índice.html: todas las zonas por nivel, con su fiabilidad y lo que falta por comprobar."""
    from rutas import lineas
    filas, dudas, total, sin_confirmar = [], [], 0, 0
    for _, ruta, _, r, _ in buenas:  # vienen ordenadas por nivel
        titulo, caps = ruta["titulo"]["es"], ruta["capitulos"]
        zona = [c for c in caps if not c.get("tipo")]
        niveles = sorted(base[q].get("questLevel", 0) for c in zona for q, _ in lineas(c["misiones"]) if base[q].get("questLevel", 0) > 0)
        n = len(niveles) // 10  # sin los extremos, que suelen ser encargos para volver más tarde
        flojos = [c for c in caps if c["confianza"] != "alta"]
        fiable = "alta" if not flojos else f"alta, salvo {len(flojos)} de {len(caps)} capítulos"
        dentro = ", ".join(e(c["titulo"]["es"]) for c in caps if c.get("tipo"))
        total += r["elfo"]["total"]
        sin_confirmar += sum(bool(m.get("sin_confirmar")) for c in caps for _, m in lineas(c["misiones"]))
        filas.append(f'<tr><td><a href="Rutas%20por%20zona/{quote(titulo)}.html">{e(titulo)}</a>{"<br><small>Con " + dentro + "</small>" if dentro else ""}</td>'
                     f'<td class="n">{niveles[n]}-{niveles[-1 - n]}</td><td class="n">{len(caps)}</td><td class="n">{r["elfo"]["total"]}</td>'
                     f'<td class="n">{r["elfo"]["principal"]}</td><td>{fiable}</td></tr>')
        if ruta.get("dudas"):
            dudas.append(f'<details><summary>{e(titulo)} ({len(ruta["dudas"])})</summary>' + "".join(
                f'<div class="duda"><h3>{e(d["pregunta"])}</h3><p>{e(d.get("detalle") or "")}</p></div>' for d in ruta["dudas"]) + "</details>")
    html = f"""<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Rutas de lore: índice</title><style>{CSS}td small{{color:var(--sua)}}</style></head><body>
<header><div><h1>Rutas de lore: índice</h1><p>{len(buenas)} zonas de la Alianza, {total} misiones que cuentan. Nada de esta página destripa la historia.</p></div></header>
<main>
<h2>Las zonas, por nivel</h2>
<p>Abre una zona para ver sus capítulos y cambiar etiquetas. En las que no has jugado, los resúmenes están plegados.</p>
<div class="tab"><table><tr><th>Zona</th><th>Niveles</th><th>Capítulos</th><th>Misiones</th><th>Principales</th><th>Fiabilidad</th></tr>{"".join(filas)}</table></div>
<p class="sua">Misiones: las que cuentan con tu elfo de la noche. Las bandas llevan su propia cuenta. Fiabilidad alta: he leído los textos que sostienen el resumen.</p>
<h2>Lo que falta por comprobar en el juego</h2>
<p>Al leer una misión en el juego, LoreHolder guarda su texto: no hace falta copiarlo. {sin_confirmar} misiones no cuentan hasta saber si existen en Forever.</p>
{"".join(dudas)}
</main></body></html>
"""
    destino = raiz / "Doc" / "Rutas de lore - Índice.html"
    destino.write_text(html, encoding="utf-8")
    return destino
