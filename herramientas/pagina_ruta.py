"""Crea la página de revisión de una ruta (Doc/Ruta de lore - <zona>.html). La usa rutas.py --pagina."""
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
    from rutas import lineas

    def mision(q, m, cuenta_aqui):
        f, marcas = base[q], []
        if m.get("paso"):
            marcas.append("Misión de paso")
        if cuenta_aqui and f["zoneOrSort"] not in zonas and m["peso"] != "clase":
            marcas.append("Enlace: no cuenta")
        if m.get("sin_confirmar"):
            marcas.append("Sin confirmar")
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

    caps = []
    for i, c in enumerate(ruta["capitulos"], 1):
        ms = list(lineas(c["misiones"]))
        dentro = [(q, m) for q, m in ms if base[q]["zoneOrSort"] in zonas]
        niv = [base[q]["questLevel"] for q, m in dentro if m["peso"] != "repetible"]
        por = c["orden"]
        tit = c["titulo"]["es"]
        caps.append(
            f'<section id="{c["id"]}"><h2>{i}. {e(tit)}</h2>'
            f'<p class="sua">{f"Mazmorra de nivel {c['nivel'][0]} a {c['nivel'][1]}: antes, «Siguiente paso» no manda aquí · " if c.get("tipo") == "mazmorra" else ""}{len(dentro)} misiones, '
            f'{sum(m["peso"] == "principal" for _, m in dentro)} principales · misiones de nivel {min(niv)} a {max(niv)}</p>'
            f'<div class="res"><h3>Resumen (en el addon, solo al terminar el capítulo)</h3><p>{e(c["resumen"]["es"])}</p>'
            f'<details><summary>En inglés: {e(c["titulo"]["en"])}</summary><p lang="en">{e(c["resumen"]["en"])}</p></details></div>'
            f'<p class="sua">Orden: {POR[por["por"]]}. {e(por.get("nota", ""))}<br>Confianza en la historia: {c["confianza"]}. '
            f'Fuentes: {"; ".join(fuente(x) for x in c["fuentes"])}.</p>'
            + lista(c["misiones"], True) + nota(c["id"], f"Capítulo {i}, {tit}", "Notas sobre este capítulo") + "</section>")

    dudas = "".join(f'<div class="duda"><h3>{e(d["pregunta"])}</h3><p>{e(d["detalle"])}</p>'
                    + nota(f"duda-{i}", "Duda: " + d["pregunta"], "Tu respuesta") + "</div>"
                    for i, d in enumerate(ruta.get("dudas") or [], 1))
    nombres = {ruta["zona"]: ruta["titulo"]["es"]}
    nombres.update({c["mazmorra"]: c["titulo"]["es"] for c in ruta["capitulos"] if c.get("tipo") == "mazmorra"})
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
<header><div><h1>Ruta de lore: {e(titulo)}</h1><p>La que está en el addon. Contiene toda la historia de la zona: los resúmenes están a la vista.</p></div></header>
<nav><div><span id="n" role="status"></span><button id="copiar">Copiar mis cambios</button></div></nav>
<main>
<p>Lee los capítulos y piensa si cuentan la historia como la recuerdas. Si una etiqueta no te convence, cámbiala en su lista; si algo no encaja, escríbelo en las notas. Se guarda en este navegador. Al acabar, pulsa «Copiar mis cambios» y pégamelo en el chat.</p>

{"<h2>Lo que necesito que decidas</h2>" + dudas if dudas else ""}

<h2>El recuento</h2>
<div class="tab"><table><tr><th></th><th>En QuestieDB</th><th>De la otra facción</th><th>Tuyas</th><th>En la ruta</th></tr>{filas}</table></div>
<div class="tab"><table><tr><th>Etiqueta</th><th>Misiones</th></tr>{pesos}</table></div>
<p>El progreso será sobre <b>{el['total']}</b> misiones con tu elfo de la noche y <b>{hu['total']}</b> con tu humano, con <b>{el['principal']}</b> principales. No cuentan las repetibles, las de clase ni una de las dos fugas de Volcor, porque se excluyen. Las tres de Nessa y Laird son solo para elfos de la noche.</p>

{''.join(caps)}

<section id="apartados"><h2>Aparte: profesiones y festividades</h2>
<p>Salen en apartados propios y no cuentan en el progreso.</p>{aparte}
<h3>Pasan por aquí, pero son de otra historia</h3><ul>{otras}</ul>
<h3>Fuera de la ruta</h3><ul>{excluidas}</ul></section>

<h2>Qué se ha comprobado y qué no</h2>
<ul>
<li>El orden de las cadenas, los niveles y las facciones salen de QuestieDB y se comprueban solos cada vez que se genera esta página.</li>
<li>He leído la narración de las misiones originales en Wowhead (juego Classic, en inglés). La de las nuevas y de parte de las antiguas, en Bind on Forever, que la toma del cliente de Forever. Solo una de la zona estaba guardada por tu addon.</li>
<li>Forever puede haber retocado textos antiguos. He visto un caso: Kerlonian (5321) ahora pide también que le ayudes a encontrar sus cosas.</li>
<li>Warcraft Wiki no permite la lectura automática. La he contrastado solo por los fragmentos que muestra el buscador.</li>
<li>No sé qué dicen las dos tablillas de Ameth'Aran (953): la narración de la misión no lo cuenta, así que el resumen tampoco.</li>
</ul>
</main><script>{JS}</script></body></html>
"""
    destino = raiz / "Doc" / f"Ruta de lore - {titulo}.html"
    destino.write_text(html, encoding="utf-8")
    return destino
