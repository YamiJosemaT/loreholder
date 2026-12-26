"""La biblioteca de textos: de lo guardado al jugar a textos/<idioma>.yaml. Es material para escribir los
resúmenes de las rutas: los textos son de Blizzard y no van en el addon ni en el repositorio.

1. Lee los textos guardados por el juego en este equipo y los archivos LoreHolder.lua de amigos que haya en
   textos/recibidos/ (con cualquier nombre: textos/recibidos/marta.lua), y añade los que faltan. Nunca borra ni cambia lo que ya está.
2. Cambia la clase y la raza de quien los leyó por variables, solo cuando el texto se dirige al jugador
   («Gracias, druida.»). Si salen en otro sitio («un elfo de la noche muy especial»), deja el texto como
   está y apunta el campo en «revisar»: se corrige a mano en el YAML y se borra esa línea.
3. Si un texto ya incluido no coincide con lo que ha leído un personaje, lo dice: o le falta una variable
   (sexo, clase, raza), o el juego lo ha cambiado. Para tomar el nuevo, borra ese campo del YAML y repite.

Variables, las del propio juego: $N nombre · $C $c clase · $R $r raza (en minúscula, el nombre en
minúscula) · $G masculino:femenino; según el sexo del personaje.

Uso: .venv\\Scripts\\python herramientas\\textos.py   (también lo hace «Generar rutas.bat»)
"""
import re
import sys
from pathlib import Path

import yaml

from enlazar_addon import CARPETA_CLIENTE, buscar_wow
from leer_textos import CAMPOS, leer

RAIZ = Path(__file__).resolve().parents[1]
FUENTE = RAIZ / "textos"
RECIBIDOS = FUENTE / "recibidos"

# Nombre masculino y femenino, como los da el juego. Una clase o raza que no esté aquí se avisa.
NOMBRES = {
    "es": {
        "WARRIOR": ("Guerrero", "Guerrera"), "PALADIN": ("Paladín", "Paladín"), "HUNTER": ("Cazador", "Cazadora"),
        "ROGUE": ("Pícaro", "Pícara"), "PRIEST": ("Sacerdote", "Sacerdotisa"), "SHAMAN": ("Chamán", "Chamán"),
        "MAGE": ("Mago", "Maga"), "WARLOCK": ("Brujo", "Bruja"), "DRUID": ("Druida", "Druida"),
        "Human": ("Humano", "Humana"), "Dwarf": ("Enano", "Enana"), "Gnome": ("Gnomo", "Gnoma"),
        "NightElf": ("Elfo de la noche", "Elfa de la noche"), "Orc": ("Orco", "Orco"), "Troll": ("Trol", "Trol"),
        "Tauren": ("Tauren", "Tauren"), "Scourge": ("No-muerto", "No-muerta"),
    },
    "en": {
        "WARRIOR": ("Warrior",) * 2, "PALADIN": ("Paladin",) * 2, "HUNTER": ("Hunter",) * 2, "ROGUE": ("Rogue",) * 2,
        "PRIEST": ("Priest",) * 2, "SHAMAN": ("Shaman",) * 2, "MAGE": ("Mage",) * 2, "WARLOCK": ("Warlock",) * 2,
        "DRUID": ("Druid",) * 2, "Human": ("Human",) * 2, "Dwarf": ("Dwarf",) * 2, "Gnome": ("Gnome",) * 2,
        "NightElf": ("Night Elf",) * 2, "Orc": ("Orc",) * 2, "Troll": ("Troll",) * 2, "Tauren": ("Tauren",) * 2,
        "Scourge": ("Undead",) * 2,
    },
}


def limpio(texto):
    """Un salto de línea es \\n y las líneas no acaban en espacios."""
    # Hay textos con la variable de sexo rota, y el juego la enseña tal cual: «aventurero:aventurera;» (97074).
    texto = re.sub(r"(?<![$\w:])(?<!\$[Gg] )([^\W\d]+:[^\W\d]+;)", r"$G \1", texto)
    return "\n".join(x.rstrip() for x in texto.replace("\r\n", "\n").split("\n")).strip()


def lector(ficha, campo):
    """(clase, raza, sexo) de quien leyó ese texto. Antes de la 0.7.0 solo se guardaba uno por misión, sin sexo."""
    quien = ficha.get("quien")
    if quien and quien[campo]:
        clase, raza, sexo = quien[campo].split(":")
        return clase, raza, int(sexo)
    return ficha.get("clase"), ficha.get("raza"), None


def formas(idioma, clave):
    return NOMBRES.get(idioma[:2], {}).get(clave)


def con_variables(texto, idioma, clase, raza):
    """Devuelve el texto con variables, los cambios hechos y si queda alguna mención dudosa."""
    cambios, duda = [], False
    for clave, letra in ((raza, "r"), (clase, "c")):
        nombres = formas(idioma, clave)
        if not nombres:
            duda = True
            continue
        palabra = "(?:" + "|".join(sorted({re.escape(n) for n in nombres}, key=len, reverse=True)) + ")"
        # Al jugador se le habla entre comas o signos: «Te pido, druida, que…», «¡Druida!», «Druida, ven».
        patron = rf"(?im)(?P<antes>, |[¡¿«\"]|^|[.!?…] ){palabra}(?P<tras>[,.!?;:…»\"])"

        def poner(m):
            escrito = m.group(0)[len(m["antes"]):-1]
            if m["antes"] not in (", ", "¡", "¿") and m["tras"] not in ",!?":
                return m.group(0)
            cambios.append(m.group(0).strip())
            return m["antes"] + "$" + (letra.upper() if escrito[0].isupper() else letra) + m["tras"]
        texto = re.sub(patron, poner, texto)
        duda = duda or bool(re.search(rf"(?i)(?<!\w){palabra}(?!\w)", texto))
    return texto, cambios, duda


def para(texto, idioma, clase, raza, sexo):
    """El texto como lo vería ese personaje ($N se queda, porque así se guarda). Igual que ns.PonerVariables."""
    texto = re.sub(r"\$[Gg]\s*([^:;]*):([^:;]*);", lambda m: m[2 if sexo == 3 else 1], texto)
    for clave, letra in ((clase, "c"), (raza, "r")):
        nombres = formas(idioma, clave)
        if nombres:
            nombre = nombres[1 if sexo == 3 else 0]
            texto = texto.replace("$" + letra.upper(), nombre).replace("$" + letra, nombre.lower())
    return texto


class Volcado(yaml.SafeDumper):
    pass


Volcado.add_representer(str, lambda d, t: d.represent_scalar("tag:yaml.org,2002:str", t, style="|" if "\n" in t else None))


def fusionar(biblioteca, idioma, mision, ficha):
    """Añade a la biblioteca lo que falte de esa misión. Devuelve frases con lo que hay que saber."""
    avisos = []
    nueva = dict(biblioteca.get(mision, {}))
    if ficha.get("titulo"):
        nueva.setdefault("titulo", ficha["titulo"])
    donde = f"[{mision}] {ficha.get('titulo', '?')}"
    for campo in CAMPOS:
        if not ficha.get(campo):
            continue
        leido = limpio(ficha[campo])
        clase, raza, sexo = lector(ficha, campo)
        if campo in nueva:
            if not any(para(nueva[campo], idioma, clase, raza, s) == para(leido, idioma, clase, raza, s)
                       for s in ([sexo] if sexo else [2, 3])):
                avisos.append(f"DISTINTO {donde}, {campo}: lo leído por {clase} {raza} no coincide con la biblioteca")
            continue
        nueva[campo], cambios, duda = con_variables(leido, idioma, clase, raza)
        avisos.append(f"nuevo {donde}, {campo}" + (f"; variable en: {' | '.join(cambios)}" if cambios else ""))
        if duda:
            nueva["revisar"] = sorted({*nueva.get("revisar", []), campo})
    if any(c in nueva for c in CAMPOS):
        biblioteca[mision] = {c: nueva[c] for c in ("titulo", *CAMPOS, "revisar") if c in nueva}
    return avisos


def actualizar():
    """Todo el proceso. Devuelve las bibliotecas por idioma."""
    FUENTE.mkdir(exist_ok=True)
    bibliotecas = {a.stem: yaml.safe_load(a.read_text(encoding="utf-8")) or {} for a in sorted(FUENTE.glob("*.yaml"))}
    avisos = []
    cuentas = buscar_wow() / CARPETA_CLIENTE / "WTF" / "Account"
    for ruta in [*sorted(cuentas.glob("*/SavedVariables/LoreHolder.lua")), *sorted(RECIBIDOS.glob("*.lua"))]:
        for idioma, mision, ficha in sorted(leer(ruta), key=lambda f: (f[0], f[1])):
            avisos += fusionar(bibliotecas.setdefault(idioma, {}), idioma, mision, ficha)
    for idioma, misiones in bibliotecas.items():
        archivo = FUENTE / f"{idioma}.yaml"
        texto = (f"# Textos de las misiones ({idioma}). Los añade herramientas/textos.py; se pueden corregir a mano.\n"
                 "# Variables: $N nombre, $C/$c clase, $R/$r raza, $G masculino:femenino;\n"
                 + yaml.dump(dict(sorted(misiones.items())), Dumper=Volcado, allow_unicode=True, sort_keys=False, width=10**6))
        if not archivo.exists() or archivo.read_text(encoding="utf-8") != texto:
            archivo.write_text(texto, encoding="utf-8", newline="\n")

    print("== textos")
    for a in avisos:
        print("  " + a)
    for idioma, misiones in bibliotecas.items():
        for mision, ficha in misiones.items():
            if ficha.get("revisar"):
                print(f"  REVISAR [{mision}] {ficha.get('titulo', '?')}: {', '.join(ficha['revisar'])} (textos/{idioma}.yaml)")
        print(f"  {idioma}: {len(misiones)} misiones, {sum('final' in f for f in misiones.values())} con el texto de entrega")
    return bibliotecas


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    actualizar()
