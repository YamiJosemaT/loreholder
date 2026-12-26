"""Crea el .zip del addon para publicarlo (CurseForge, Wago…).

Dentro del .zip va solo la carpeta LoreHolder/ (lo que el jugador copia en AddOns) más la
licencia (LICENSE de la raíz, como LoreHolder/LICENSE.txt). Nada de arte/, Doc/,
herramientas/ ni notas. La versión se lee del .toc (## Version).

Los textos de las misiones son de Blizzard y no van en el addon: si aparece un TextosGenerados.lua, se detiene.

Resultado: .release/LoreHolder-<versión>.zip (la carpeta .release/ está en .gitignore).

Uso (no necesita librerías; vale el .venv del proyecto o el Python del sistema):
  .venv\\Scripts\\python herramientas\\empaquetar.py
"""

import re
import sys
import zipfile
from pathlib import Path

PROYECTO = Path(__file__).resolve().parent.parent
ADDON = PROYECTO / "LoreHolder"
TOC = ADDON / "LoreHolder.toc"
LICENCIA = PROYECTO / "LICENSE"
DESTINO = PROYECTO / ".release"

# Archivos que Windows u otros sistemas dejan en las carpetas y no deben publicarse.
IGNORAR = {"thumbs.db", "desktop.ini", ".ds_store"}


TEXTOS = "TextosGenerados.lua"


def leer_version() -> str:
    texto = TOC.read_text(encoding="utf-8")
    encontrado = re.search(r"^## Version:\s*(\S+)", texto, re.MULTILINE)
    if not encontrado:
        sys.exit(f"No encuentro '## Version:' en {TOC.relative_to(PROYECTO)}")
    return encontrado.group(1)


def main() -> None:
    version = leer_version()
    if (ADDON / TEXTOS).exists():
        sys.exit(f"{TEXTOS} no puede publicarse: bórralo de la carpeta del addon.")
    DESTINO.mkdir(exist_ok=True)
    zip_ruta = DESTINO / f"LoreHolder-{version}.zip"

    archivos = sorted(
        p for p in ADDON.rglob("*") if p.is_file() and p.name.lower() not in IGNORAR
    )
    with zipfile.ZipFile(zip_ruta, "w", compression=zipfile.ZIP_DEFLATED) as z:
        for archivo in archivos:
            # Rutas con «/», como manda el formato zip (no «\» de Windows).
            z.write(archivo, archivo.relative_to(PROYECTO).as_posix())
        z.write(LICENCIA, "LoreHolder/LICENSE.txt")

    print(f"Paquete: {zip_ruta.relative_to(PROYECTO)} ({len(archivos) + 1} archivos, versión {version})")


if __name__ == "__main__":
    main()
