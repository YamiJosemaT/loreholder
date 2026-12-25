-- Misiones: lee el registro y aplica las tres reglas (zona actual, registro y mazmorra).
-- Aquí no se imprime nada ni se toca el seguimiento: solo se decide.
local _, ns = ...

-- Pasos que se siguen, como mucho, desde una misión hasta la mazmorra.
local MAX_PASOS = 15

-- ---------------------------------------------------------------------------
-- Registro de misiones
-- ---------------------------------------------------------------------------

-- Misión activa: la que sigue la flecha del juego y la que está enfocada en Questie (Questie
-- guarda la suya aparte). Devuelve un conjunto, porque pueden ser dos distintas.
function ns.MisionesActivas()
    local activas = {}
    local delJuego = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID()
    if delJuego and delJuego > 0 then
        activas[delJuego] = true
    end
    local questie = _G.Questie
    local foco = questie and questie.db and questie.db.char and questie.db.char.TrackerFocus
    if type(foco) == "number" then
        activas[foco] = true
    end
    return activas
end

-- Devuelve la lista de misiones, en el orden del registro, y cuántas dice el juego que hay.
function ns.LeerRegistro()
    local activas = ns.MisionesActivas()
    local entradas, total = C_QuestLog.GetNumQuestLogEntries()
    local misiones, cabecera = {}, nil
    for indice = 1, entradas do
        local info = C_QuestLog.GetInfo(indice)
        if info and info.isHeader then
            cabecera = info.title
        elseif info and not info.isHidden and info.questID and info.questID > 0 then
            misiones[#misiones + 1] = {
                id = info.questID,
                titulo = info.title,
                cabecera = cabecera or "?",
                activa = activas[info.questID] or false,
                seguida = C_QuestLog.GetQuestWatchType(info.questID) ~= nil,
            }
        end
    end
    return misiones, total
end

-- ---------------------------------------------------------------------------
-- Dónde está cada cosa de una misión
-- ---------------------------------------------------------------------------

local function EsAmistoso(npc)
    local bando = ns.BD().Npc.friendlyToFaction(npc)
    if not bando or bando == "AH" then
        return true
    end
    return bando == (UnitFactionGroup("player") == "Horde" and "H" or "A")
end

local function AnadirNpc(lugar, npc)
    ns.AnadirApariciones(lugar, ns.BD().Npc.spawns(npc))
end

local function AnadirObjeto(lugar, objeto)
    ns.AnadirApariciones(lugar, ns.BD().Object.spawns(objeto))
end

-- Un objeto de inventario: quién lo suelta, dónde se recoge y quién lo vende.
local function AnadirItem(lugar, item)
    local Item = ns.BD().Item
    for _, npc in pairs(Item.npcDrops(item) or {}) do
        AnadirNpc(lugar, npc)
    end
    for _, objeto in pairs(Item.objectDrops(item) or {}) do
        AnadirObjeto(lugar, objeto)
    end
    for _, npc in pairs(Item.vendors(item) or {}) do
        if EsAmistoso(npc) then
            AnadirNpc(lugar, npc)
        end
    end
end

local ANADIR_REFERENCIA = { monster = AnadirNpc, object = AnadirObjeto, item = AnadirItem }

-- Objetivos según QuestieDB, en el mismo orden en que los muestra el registro del juego.
-- Cada uno: { tipo, lugar }. Los «extra» son pistas sin línea propia en el registro
-- (o ligadas a una: `linea`).
local function ObjetivosDeBD(mision)
    local bd = ns.BD()
    local objetivos = bd.Quest.objectives(mision) or {}
    local primero = bd.ObjectiveFirst
    local lista, extras = {}, {}

    local function Nuevo(tipo, delante)
        local objetivo = { tipo = tipo, lugar = ns.NuevoLugar() }
        if delante then
            table.insert(lista, 1, objetivo)
        else
            lista[#lista + 1] = objetivo
        end
        return objetivo.lugar
    end

    for _, dato in ipairs(objetivos[1] or {}) do
        AnadirNpc(Nuevo("monster"), dato[1])
    end
    for _, dato in ipairs(objetivos[2] or {}) do
        AnadirObjeto(Nuevo("object", primero.objectObjectiveFirst[mision]), dato[1])
    end
    local esObjetivo = {}
    for _, dato in ipairs(objetivos[3] or {}) do
        esObjetivo[dato[1]] = true
        AnadirItem(Nuevo("item", primero.itemObjectiveFirst[mision]), dato[1])
    end
    if objetivos[4] then
        Nuevo("reputation")
    end
    for _, dato in ipairs(objetivos[5] or {}) do
        local lugar = Nuevo("monster", primero.killCreditObjectiveFirst[mision])
        for _, npc in ipairs(dato[1] or {}) do
            AnadirNpc(lugar, npc)
        end
    end
    for _ in ipairs(objetivos[6] or {}) do
        Nuevo("spell", primero.spellObjectiveFirst[mision])
    end
    local evento = bd.Quest.triggerEnd(mision)
    if evento then
        ns.AnadirApariciones(Nuevo("event", primero.eventObjectiveFirst[mision]), evento[2])
    end

    for _, dato in ipairs(bd.Quest.extraObjectives(mision) or {}) do
        local extra = { linea = dato[4], lugar = ns.NuevoLugar() }
        ns.AnadirApariciones(extra.lugar, dato[1])
        for _, referencia in ipairs(dato[5] or {}) do
            local Anadir = ANADIR_REFERENCIA[referencia[1]]
            if Anadir then
                Anadir(extra.lugar, referencia[2])
            end
        end
        if extra.linea == #lista + 1 then
            -- La base no tenía esa línea del registro: la describe el extra.
            lista[#lista + 1] = { tipo = "event", lugar = extra.lugar }
        else
            extras[#extras + 1] = extra
        end
    end
    -- Objetos que hacen falta por el camino y que el registro no enumera.
    for _, item in ipairs(bd.Quest.requiredSourceItems(mision) or {}) do
        if not esObjetivo[item] then
            local extra = { item = item, lugar = ns.NuevoLugar() }
            AnadirItem(extra.lugar, item)
            extras[#extras + 1] = extra
        end
    end

    return lista, extras
end

local function LugarDeEntrega(mision)
    local entrega = ns.BD().Quest.finishedBy(mision) or {}
    local lugar = ns.NuevoLugar()
    for _, npc in ipairs(entrega[1] or {}) do
        if EsAmistoso(npc) then
            AnadirNpc(lugar, npc)
        end
    end
    for _, objeto in ipairs(entrega[2] or {}) do
        AnadirObjeto(lugar, objeto)
    end
    return lugar
end

-- ¿Está lista para entregar? Una misión sin objetivos («habla con…») lo está desde el principio.
function ns.EstaLista(mision, lineas)
    if C_QuestLog.IsComplete(mision) then
        return true
    end
    for _, linea in ipairs(lineas) do
        if not linea.finished then
            return false
        end
    end
    return true
end

-- Estado de una misión: qué le falta y dónde.
--   lista       lista para entregar
--   pendientes  lugares de lo que queda por hacer (objetivos sin terminar, o la entrega)
--   entrega     lugar de entrega
--   aproximado  el registro y la base no tienen las mismas líneas y no se sabe cuál es cuál
--   conocida    está en QuestieDB
function ns.Estado(mision)
    local estado = { pendientes = {}, entrega = ns.NuevoLugar(), conocida = ns.BD().Quest.Exists(mision) }
    local lineas = C_QuestLog.GetQuestObjectives(mision) or {}
    estado.lista = ns.EstaLista(mision, lineas)
    if not estado.conocida or C_QuestLog.IsFailed(mision) then
        return estado
    end

    estado.entrega = LugarDeEntrega(mision)
    if estado.lista then
        estado.pendientes[1] = estado.entrega
        return estado
    end

    local objetivos, extras = ObjetivosDeBD(mision)
    if #objetivos == #lineas then
        for indice, objetivo in ipairs(objetivos) do
            if not lineas[indice].finished then
                estado.pendientes[#estado.pendientes + 1] = objetivo.lugar
            end
        end
    else
        -- No casan línea a línea: valen los objetivos del mismo tipo que lo que falta y, si no
        -- hay ninguno, todos.
        estado.aproximado = true
        local faltan = {}
        for _, linea in ipairs(lineas) do
            if not linea.finished then
                faltan[linea.type or ""] = true
            end
        end
        for _, objetivo in ipairs(objetivos) do
            if faltan[objetivo.tipo] then
                estado.pendientes[#estado.pendientes + 1] = objetivo.lugar
            end
        end
        if #estado.pendientes == 0 then
            for _, objetivo in ipairs(objetivos) do
                estado.pendientes[#estado.pendientes + 1] = objetivo.lugar
            end
        end
    end
    for _, extra in ipairs(extras) do
        local linea = extra.linea and lineas[extra.linea]
        local hecho = linea and linea.finished
        if extra.item then
            hecho = C_Item.GetItemCount(extra.item) > 0
        end
        if not hecho then
            estado.pendientes[#estado.pendientes + 1] = extra.lugar
        end
    end
    return estado
end

-- ---------------------------------------------------------------------------
-- Regla 1: zona actual (lo que sale en el mapa)
-- ---------------------------------------------------------------------------

-- Misiones que el propio juego sitúa en ese mapa.
local function MisionesDelMapa(mapa)
    local conjunto = {}
    for _, info in ipairs(C_QuestLog.GetQuestsOnMap(mapa) or {}) do
        if not info.mapID or ns.NormalizarMapa(info.mapID) == mapa then
            conjunto[info.questID] = true
        end
    end
    return conjunto
end

-- Devuelve dos listas de { mision, estado, … }: elegidas y descartadas.
-- En las elegidas, motivos: objetivo, entrega, entrada (de mazmorra), juego.
-- En las descartadas, luego (se entrega aquí, pero aún no está lista), mapas (dónde está) y
-- mazmorra (estaría elegida, pero las misiones de mazmorra están desactivadas en la zona).
--
-- Con `conMazmorras` a false, las misiones de mazmorra solo salen al seguir una mazmorra. Las que
-- ya están listas para entregar sí cuentan: lo que queda por hacer está fuera.
function ns.ReglaZona(misiones, mapa, conMazmorras)
    local delJuego = MisionesDelMapa(mapa)
    local elegidas, descartadas = {}, {}
    for _, mision in ipairs(misiones) do
        local estado = ns.Estado(mision.id)
        local motivos, mapas = {}, {}
        for _, lugar in ipairs(estado.pendientes) do
            local tipo = lugar.mapas[mapa]
            if tipo == "entrada" then
                motivos.entrada = true
            elseif tipo then
                motivos[estado.lista and "entrega" or "objetivo"] = true
            end
            for otro in pairs(lugar.mapas) do
                mapas[otro] = true
            end
        end
        motivos.juego = delJuego[mision.id]

        local ficha = { mision = mision, estado = estado }
        if not conMazmorras and not estado.lista and next(motivos) then
            local propia = estado.conocida and ns.MazmorraDeArea(ns.BD().Quest.zoneOrSort(mision.id))
            ficha.mazmorra = propia ~= nil and propia ~= false
                or (motivos.entrada and not motivos.objetivo) or false
        end
        if next(motivos) and not ficha.mazmorra then
            ficha.motivos = motivos
            elegidas[#elegidas + 1] = ficha
        else
            ficha.luego = not estado.lista and estado.entrega.mapas[mapa] ~= nil
            ficha.mapas = mapas
            descartadas[#descartadas + 1] = ficha
        end
    end
    return elegidas, descartadas
end

-- ---------------------------------------------------------------------------
-- Regla 2: categorías del registro
-- ---------------------------------------------------------------------------

-- Devuelve una lista de { nombre, misiones }, en el orden del registro.
function ns.ReglaRegistro(misiones)
    local grupos, porNombre = {}, {}
    for _, mision in ipairs(misiones) do
        local grupo = porNombre[mision.cabecera]
        if not grupo then
            grupo = { nombre = mision.cabecera, misiones = {} }
            porNombre[mision.cabecera] = grupo
            grupos[#grupos + 1] = grupo
        end
        grupo.misiones[#grupo.misiones + 1] = mision
    end
    return grupos
end

-- ---------------------------------------------------------------------------
-- Regla 3: mazmorras, con los pasos previos de sus cadenas
-- ---------------------------------------------------------------------------

-- Mazmorras a las que lleva una misión: [área] = { tipo, pasos, destino }.
--   tipo «propia»    la misión es de la mazmorra
--   tipo «objetivo»  tiene un objetivo que solo se puede hacer dentro
--   tipo «cadena»    más adelante lleva a una misión de la mazmorra
function ns.MazmorrasDeMision(mision)
    local Quest = ns.BD().Quest
    local resultado = {}
    if not Quest.Exists(mision) then
        return resultado
    end

    local propia = ns.MazmorraDeArea(Quest.zoneOrSort(mision))
    if propia then
        resultado[propia] = { tipo = "propia" }
    end
    for _, objetivo in ipairs((ObjetivosDeBD(mision))) do
        local fuera = false
        for _, tipo in pairs(objetivo.lugar.mapas) do
            fuera = fuera or tipo == "punto"
        end
        if not fuera then
            for mazmorra in pairs(objetivo.lugar.mazmorras) do
                resultado[mazmorra] = resultado[mazmorra] or { tipo = "objetivo" }
            end
        end
    end

    -- Recorrido por niveles: la primera vez que se llega a una mazmorra es por el camino corto.
    local siguientes = ns.Siguientes()
    local vistas, nivel = { [mision] = true }, { mision }
    for paso = 1, MAX_PASOS do
        local proximo = {}
        for _, actual in ipairs(nivel) do
            for siguiente in pairs(siguientes[actual] or {}) do
                if not vistas[siguiente] then
                    vistas[siguiente] = true
                    proximo[#proximo + 1] = siguiente
                end
            end
        end
        table.sort(proximo)
        for _, siguiente in ipairs(proximo) do
            local mazmorra = ns.MazmorraDeArea(Quest.zoneOrSort(siguiente))
            if mazmorra and not resultado[mazmorra] and not C_QuestLog.IsQuestFlaggedCompleted(siguiente) then
                resultado[mazmorra] = { tipo = "cadena", pasos = paso, destino = siguiente }
            end
        end
        if #proximo == 0 then
            break
        end
        nivel = proximo
    end
    return resultado
end

-- Devuelve una lista de { area, nombre, fichas = { { mision, enlace } } }, por nombre.
function ns.ReglaMazmorras(misiones)
    local grupos, porArea = {}, {}
    for _, mision in ipairs(misiones) do
        for area, enlace in pairs(ns.MazmorrasDeMision(mision.id)) do
            local grupo = porArea[area]
            if not grupo then
                grupo = { area = area, nombre = ns.NombreDeMazmorra(area), fichas = {} }
                porArea[area] = grupo
                grupos[#grupos + 1] = grupo
            end
            grupo.fichas[#grupo.fichas + 1] = { mision = mision, enlace = enlace }
        end
    end
    table.sort(grupos, function(a, b)
        return a.nombre < b.nombre
    end)
    return grupos
end
