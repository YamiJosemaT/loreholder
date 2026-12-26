-- Textos: guarda la narración de las misiones que el jugador va leyendo. El juego deja de darla
-- al entregar la misión y QuestieDB no la tiene. Solo se escribe en LoreHolderDB.textos (en este
-- equipo): textos[idioma][misión] = { titulo, descripcion, objetivos, progreso, final, … }.
-- Vale para todos los personajes de la cuenta. El addon no trae ningún texto de las misiones: son de Blizzard.
local _, ns = ...
local L = ns.L

local ESPERA = 3        -- segundos hasta leer el registro: al entrar, el juego aún lo está cargando
local INTENTOS = 5      -- veces que se repite si a alguna misión le falta el texto

-- Los que cambian según quién los lee.
local NARRACION = { descripcion = true, objetivos = true, progreso = true, final = true }

local pendiente = false

local function EsLetra(texto, posicion)
    local letra = texto:byte(posicion)
    if not letra then
        return false
    end
    -- Las vocales con acento y la ñ ocupan dos bytes, y el primero es 195.
    return (letra >= 65 and letra <= 90) or (letra >= 97 and letra <= 122) or letra == 195
        or (letra >= 128 and letra < 192 and posicion > 1 and texto:byte(posicion - 1) == 195)
end

-- El juego escribe el nombre del personaje en la narración: se cambia por $N, como en el original.
local function SinNombre(texto)
    local nombre = UnitName("player")
    if not nombre or nombre == "" then
        return texto
    end
    local partes, desde, buscar = {}, 1, 1
    while true do
        local inicio, fin = texto:find(nombre, buscar, true)
        if not inicio then
            break
        end
        if not EsLetra(texto, inicio - 1) and not EsLetra(texto, fin + 1) then
            partes[#partes + 1] = texto:sub(desde, inicio - 1) .. "$N"
            desde = fin + 1
        end
        buscar = fin + 1
    end
    return table.concat(partes) .. texto:sub(desde)
end

-- Lo contrario: pone los datos del personaje en las variables, que son las del propio juego. $N, nombre;
-- $C y $R, clase y raza ($c y $r, en minúscula); $G masculino:femenino; según el sexo.
function ns.PonerVariables(texto)
    local clase, raza = UnitClass("player"), UnitRace("player")
    local valores = {
        N = UnitName("player"), n = UnitName("player"),
        C = clase, c = clase:lower(),
        R = raza, r = raza:lower(),
    }
    local mujer = UnitSex("player") == 3
    texto = texto:gsub("%$[Gg]%s*([^:;]*):([^:;]*);", function(masculino, femenino)
        return mujer and femenino or masculino
    end)
    return (texto:gsub("%$([NnCcRr])", valores))
end

-- Un texto de una misión, si está guardado en este equipo.
function ns.TextoGuardado(mision, campo)
    local ficha = (LoreHolderDB.textos[GetLocale()] or {})[mision]
    local texto = ficha and ficha[campo]
    return texto and texto ~= "" and ns.PonerVariables(texto) or nil
end

-- Quién da o recibe la misión: «Creature:3338», «GameObject:…» o «Item:…».
local function Interlocutor()
    local guid = UnitGUID("questnpc") or UnitGUID("npc")
    if not guid or (issecretvalue and issecretvalue(guid)) then
        return nil
    end
    local partes = { strsplit("-", guid) }
    if partes[1] == "Creature" or partes[1] == "GameObject" or partes[1] == "Vehicle" then
        return partes[1] .. ":" .. (partes[6] or "?")
    end
    return partes[1] == "Item" and "Item" or nil
end

-- Apunta los datos que traigan algo. Un texto vacío nunca borra uno guardado.
local function Guardar(mision, datos)
    if not LoreHolderDB.guardarTextos or not mision or mision == 0 then
        return
    end
    local idioma = GetLocale()
    local textos = LoreHolderDB.textos
    textos[idioma] = textos[idioma] or {}
    local ficha = textos[idioma][mision] or { primera = date("%Y-%m-%d %H:%M:%S") }

    -- Quién ha leído cada texto: sirve para saber qué palabras son su clase, su raza o su sexo.
    local clase, raza = select(2, UnitClass("player")), select(2, UnitRace("player"))
    local lector = ("%s:%s:%d"):format(clase, raza, UnitSex("player") or 1)
    ficha.quien = ficha.quien or {}

    for clave, valor in pairs(datos) do
        if type(valor) == "string" then
            valor = SinNombre(strtrim(valor))
        end
        if valor ~= "" then
            ficha[clave] = valor
            if NARRACION[clave] then
                ficha.quien[clave] = lector
            end
        end
    end
    textos[idioma][mision] = ficha
end

-- ---------------------------------------------------------------------------
-- Lo que el jugador tiene delante
-- ---------------------------------------------------------------------------

function ns.AlOfrecerMision()
    Guardar(GetQuestID(), {
        titulo = GetTitleText(),
        descripcion = GetQuestText(),
        objetivos = GetObjectiveText(),
        da = Interlocutor(),
        mapaInicio = C_Map.GetBestMapForUnit("player"),
    })
end

function ns.AlVerProgreso()
    Guardar(GetQuestID(), { titulo = GetTitleText(), progreso = GetProgressText() })
end

function ns.AlCompletarMision()
    Guardar(GetQuestID(), {
        titulo = GetTitleText(),
        final = GetRewardText(),
        recibe = Interlocutor(),
        mapaFinal = C_Map.GetBestMapForUnit("player"),
    })
end

-- ---------------------------------------------------------------------------
-- Las que ya están en el registro
-- ---------------------------------------------------------------------------

-- Lee el registro por posición, sin cambiar la misión seleccionada. Devuelve si falta algún texto.
local function LeerTextosDelRegistro()
    local faltan = false
    for indice = 1, (C_QuestLog.GetNumQuestLogEntries()) do
        local info = C_QuestLog.GetInfo(indice)
        if info and not info.isHeader and info.questID then
            local descripcion, objetivos = GetQuestLogQuestText(indice)
            if descripcion and descripcion ~= "" then
                Guardar(info.questID, {
                    titulo = info.title,
                    nivel = info.level,
                    descripcion = descripcion,
                    objetivos = objetivos,
                })
            else
                faltan = true
            end
        end
    end
    return faltan
end

function ns.PedirTextos(intento)
    if pendiente or not LoreHolderDB.guardarTextos then
        return
    end
    pendiente = true
    C_Timer.After(ESPERA, function()
        pendiente = false
        intento = intento or 1
        if LeerTextosDelRegistro() and intento < INTENTOS then
            ns.PedirTextos(intento + 1)
        end
    end)
end

function ns.CambiarGuardado(activado)
    if activado then
        ns.PedirTextos()
    end
end

-- /loreholder textos: cuántos hay.
function ns.ContarTextos()
    local misiones, finales = 0, 0
    for _, ficha in pairs(LoreHolderDB.textos[GetLocale()] or {}) do
        misiones = misiones + 1
        if ficha.final then
            finales = finales + 1
        end
    end
    ns.Imprimir(L["TEXTS_COUNT"]:format(misiones, finales))
    if not LoreHolderDB.guardarTextos then
        ns.Imprimir(L["TEXTS_OFF"])
    end
end
