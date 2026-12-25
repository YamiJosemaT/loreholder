# LoreHolder

*[Read in English](README.md)*

Un addon para **World of Warcraft: Forever** que pone en seguimiento solo las misiones que importan
donde estás y te ayuda a seguir la historia de una zona haciendo sus misiones en orden.

Añade tres botones pequeños al rastreador de objetivos del juego: con un clic sigues solo las
misiones de tu zona actual, de una zona del registro o de una mazmorra. También puede hacerlo solo
al cambiar de zona. En el registro de misiones, la casilla *Lore* muestra las misiones de una zona en
el orden de su historia.

> **Descarga:** [LoreHolder en CurseForge](https://www.curseforge.com/wow/addons/loreholder).
> Este repositorio contiene la versión 0.6.1, todavía en pruebas. La de CurseForge puede ser anterior
> y no incluir todo lo que se describe aquí, como las rutas de lore.

## Funciones

### Seguimiento de misiones

- **Zona actual.** Sigue las misiones que puedes hacer o entregar en el mapa donde estás, sean de la
  zona que sean. Dentro de una mazmorra, sigue las de esa mazmorra.
- **Elegir zona.** Sigue las misiones que pertenecen a una zona de tu registro, se hagan donde se
  hagan.
- **Elegir mazmorra.** Sigue las misiones de una mazmorra y los pasos previos de tu registro que
  llevan a ellas.
- **Tu misión activa no se quita nunca** y va la primera en el rastreador del juego. Cada selección
  sustituye a la anterior, y puedes volver a la selección anterior.
- **Al cambiar de zona o entrar en una mazmorra** puede seguir las misiones nuevas automáticamente (de
  serie), preguntarte con un recuadro pequeño en el rastreador o no hacer nada. Zonas y mazmorras se
  configuran por separado. Nunca cambia nada en combate ni en vuelo.
- **Orden de las misiones:** como en el registro, por nivel (ascendente o descendente) o por lore.

### Rutas de lore

- Marca **Lore** en el registro de misiones para ver las de una zona repartidas en capítulos, con tu
  progreso y el **siguiente paso** que puedes dar.
- Cada misión lleva una etiqueta: Principal, Secundaria, Opcional, Relleno, Repetible o Clase. Puedes
  ocultar las que no te interesen.
- Al hacer clic en una misión se abre su ficha si la tienes, se marca en el mapa quién la da si no la
  tienes, o vuelves a leer su historia si ya la has hecho y su texto está guardado.
- Al terminar un capítulo se abre un resumen de su historia.
- La primera ruta revisada es **Costa Oscura y Cavernas de Brazanegra** (Alianza). Las demás zonas y
  mazmorras muestran sus misiones en un orden automático, por cadenas y nivel, con el aviso de que
  está sin revisar.

### Textos de las misiones

- LoreHolder guarda la narración de las misiones que lees, para que puedas volver a leerla. Los textos
  se quedan en tu equipo y no se envían a nadie. Se puede desactivar en las opciones.

El addon está en español y en inglés.

## Instalación

1. Instala [QuestieDB](https://www.curseforge.com/wow/addons/questiedb). Es **obligatorio**: sin él,
   el juego no carga LoreHolder.
2. Descarga el addon y copia la carpeta `LoreHolder` en
   `World of Warcraft\_forever_\Interface\AddOns\`.
3. Entra en el juego (o sal a la pantalla de personajes y vuelve a entrar) y comprueba que
   *LoreHolder* está activado en la lista de AddOns.

## Uso

Usa los tres botones de la cabecera del rastreador de objetivos. Con clic derecho en cualquiera de
ellos salen las opciones y la selección anterior. Todas las opciones están en
Opciones > Addons > LoreHolder.

| Comando | Qué hace |
|---|---|
| `/loreholder` | Lista los comandos. |
| `/loreholder zona` | Sigue las misiones de tu zona actual. |
| `/loreholder registro [nombre]` | Sigue una zona del registro; sin nombre, las lista. |
| `/loreholder mazmorra [nombre]` | Sigue una mazmorra; sin nombre, la mazmorra en la que estás o una lista. |
| `/loreholder anterior` | Vuelve a la selección anterior. |
| `/loreholder entradas` | Incluye o no las misiones de mazmorra en la zona de su entrada. |
| `/loreholder opciones` | Abre las opciones. |
| `/loreholder textos` | Dice cuántos textos de misiones hay guardados. |
| `/loreholder informe zona\|registro\|mazmorra` | Lista qué misiones elige cada regla. Útil para avisar de un problema. |

## Requisitos y compatibilidad

- World of Warcraft: Forever, interfaz 16001 (versión 1.60.1).
- QuestieDB es obligatorio. Questie es opcional: si usas su rastreador, los botones salen encima, pero
  el orden de las misiones es el que pone Questie.
- El juego permite seguir 25 misiones como máximo.
- Las ubicaciones de las misiones vienen de QuestieDB. Si allí falta una misión o está mal situada,
  LoreHolder puede dejarla fuera.

## Seguridad

El addon solo usa la API oficial del juego. Elige qué misiones se siguen, muestra información y pone
marcas en el mapa. No acepta, completa ni abandona misiones, y no automatiza nada del juego.

## Desarrollo

- `LoreHolder/`: el addon (Lua). Es la carpeta que se publica.
- `rutas/zonas/`: fuente de las rutas de lore, un archivo YAML por zona.
- `herramientas/rutas.py` (o `Generar rutas.bat`): comprueba las rutas con QuestieDB, genera
  `LoreHolder/RutasGeneradas.lua` (no se edita a mano) y pasa las pruebas.
- `herramientas/pruebas/probar.py`: ejecuta el addon fuera del juego con el QuestieDB instalado.
- `herramientas/leer_textos.py`: enseña los textos de misiones guardados al jugar.
- `herramientas/enlazar_addon.py` (o `Enlazar addon con WoW.bat`): enlaza la carpeta del addon con la
  carpeta `AddOns` del juego mediante una unión de directorio, para ver los cambios con `/reload`.
- `herramientas/generar_logo.py`: dibuja el logo del proyecto (`arte/logo.png`). Es un dibujo original,
  sin arte de Blizzard.
- `herramientas/empaquetar.py`: crea el `.zip` para publicar (`.release/`), con la carpeta del addon y
  la licencia.

Las herramientas de rutas y las pruebas necesitan Python con `lupa`, `cbor2` y `pyyaml` en un `.venv`,
y QuestieDB instalado en el juego.

## Licencia

[MIT](LICENSE).

## Créditos

- Los datos de las misiones vienen de QuestieDB, que se instala aparte.
- Los iconos y texturas son de World of Warcraft.
- World of Warcraft es una marca de Blizzard Entertainment. Este addon es un proyecto de fan, sin
  relación con Blizzard ni con el equipo de Questie, ni respaldado por ellos.

Autor: [YamiJosemaT](https://github.com/YamiJosemaT).
