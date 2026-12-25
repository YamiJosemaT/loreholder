-- Seguimiento: pone en el rastreador la selección de una regla, en lugar de la que hubiera.
--
-- Solo se usan las funciones del juego (AddQuestWatch / RemoveQuestWatch). Questie las escucha y
-- actualiza su panel y sus iconos por su cuenta.
local _, ns = ...
local L = ns.L

local pendiente -- selección que espera a que acabe el combate: { misiones, nombre }

local function MaximoSeguidas()
    return Constants and Constants.QuestWatchConsts and Constants.QuestWatchConsts.MAX_QUEST_WATCHES or 25
end

-- ¿Se sigue la misión? Con el panel de Questie activado manda su lista, que puede no coincidir
-- con la del juego.
local function EstaSeguida(mision)
    local questie = _G.Questie
    local perfil = questie and questie.db and questie.db.profile
    if perfil and perfil.trackerEnabled and questie.db.char then
        if perfil.autoTrackQuests then
            return not (questie.db.char.AutoUntrackedQuests or {})[mision]
        end
        return (questie.db.char.TrackedQuests or {})[mision] ~= nil
    end
    return C_QuestLog.GetQuestWatchType(mision) ~= nil
end

-- Misiones seguidas ahora, en el orden del rastreador (las que solo sigue Questie, al final).
local function Seguidas(misiones)
    local lista, vistas = {}, {}
    for indice = 1, C_QuestLog.GetNumQuestWatches() do
        local mision = C_QuestLog.GetQuestIDForQuestWatchIndex(indice)
        if mision and EstaSeguida(mision) then
            vistas[mision] = true
            lista[#lista + 1] = mision
        end
    end
    for _, mision in ipairs(misiones) do
        if not vistas[mision.id] and EstaSeguida(mision.id) then
            lista[#lista + 1] = mision.id
        end
    end
    return lista
end

-- ¿Son las mismas misiones? Sin mirar el orden: el juego reordena la lista al cambiar de zona.
local function Iguales(a, b)
    if #a ~= #b then
        return false
    end
    local enA = {}
    for _, mision in ipairs(a) do
        enA[mision] = true
    end
    for _, mision in ipairs(b) do
        if not enA[mision] then
            return false
        end
    end
    return true
end

-- ---------------------------------------------------------------------------
-- El orden: la misión activa, la primera; las demás, según la opción LoreHolderDB.orden
-- ---------------------------------------------------------------------------

-- El rastreador muestra las misiones según su posición en la lista de seguimiento, y el juego pone
-- cada misión nueva ARRIBA. Para mover una hay que quitarla y volver a añadirla; si es la activa, la
-- interfaz del juego le apaga la flecha al quitarla, así que después se le devuelve.
ns.ORDENES = { "registro", "ascendente", "descendente", "lore" }

local flecha -- misión a la que hay que devolver la flecha
local ocupado = 0 -- cambios propios recientes: sus avisos no deben provocar otra ordenación
local turnoOrden = 0

local function DevolverFlecha()
    if flecha and C_SuperTrack.GetSuperTrackedQuestID() ~= flecha then
        -- Si el jugador ha elegido otra entretanto, manda él.
        if (C_SuperTrack.GetSuperTrackedQuestID() or 0) == 0 then
            C_SuperTrack.SetSuperTrackedQuestID(flecha)
        end
    end
end

-- Activas del registro, en el orden en que deben verse: la de la flecha del juego, la primera.
local function ActivasEnOrden(registro)
    local delJuego = C_SuperTrack.GetSuperTrackedQuestID()
    local lista = {}
    for _, mision in ipairs(registro) do
        if mision.activa then
            table.insert(lista, mision.id == delJuego and 1 or #lista + 1, mision.id)
        end
    end
    return lista
end

-- El nivel que enseña el rastreador. Las misiones sin nivel propio van con el del jugador.
local function Nivel(mision)
    local nivel = C_QuestLog.GetQuestDifficultyLevel(mision) or 0
    return nivel > 0 and nivel or UnitLevel("player")
end

-- Ordena una lista de ids.: las activas y, detrás, las demás por nivel, por su sitio en las rutas de
-- lore (y al final las que no están en ninguna) o tal como vienen.
local function Ordenar(lista, registro)
    local dentro, ordenada, resto = {}, {}, {}
    for _, mision in ipairs(lista) do
        dentro[mision] = true
    end
    for _, mision in ipairs(ActivasEnOrden(registro)) do
        if dentro[mision] then
            ordenada[#ordenada + 1] = mision
            dentro[mision] = nil
        end
    end
    for posicion, mision in ipairs(lista) do
        if dentro[mision] then
            resto[#resto + 1] = { id = mision, posicion = posicion, nivel = Nivel(mision) }
        end
    end
    local orden = LoreHolderDB.orden
    if orden == "lore" then
        for _, ficha in ipairs(resto) do
            ficha.sitio = ns.SitioEnRutas(ficha.id) or math.huge
        end
        table.sort(resto, function(a, b)
            if a.sitio ~= b.sitio then
                return a.sitio < b.sitio
            end
            return a.posicion < b.posicion
        end)
    elseif orden ~= "registro" then
        table.sort(resto, function(a, b)
            if a.nivel ~= b.nivel then
                if orden == "ascendente" then
                    return a.nivel < b.nivel
                end
                return a.nivel > b.nivel
            end
            return a.posicion < b.posicion
        end)
    end
    for _, ficha in ipairs(resto) do
        ordenada[#ordenada + 1] = ficha.id
    end
    return ordenada
end

local function PanelDeQuestie()
    local questie = _G.Questie
    local perfil = questie and questie.db and questie.db.profile
    return perfil and perfil.trackerEnabled
end

local function ListaDelJuego()
    local lista = {}
    for indice = 1, C_QuestLog.GetNumQuestWatches() do
        lista[#lista + 1] = C_QuestLog.GetQuestIDForQuestWatchIndex(indice)
    end
    return lista
end

local function MarcarOcupado()
    ocupado = ocupado + 1
    C_Timer.After(1, function()
        ocupado = ocupado - 1
    end)
end

-- Deja el rastreador en el orden de `lista`. Solo se puede mover hacia arriba, así que se respeta
-- el tramo final que ya esté bien y se suben las demás, de la última a la primera.
local function Colocar(lista)
    if PanelDeQuestie() then
        return -- el panel de Questie tiene su propio orden
    end
    local actual, falta = ListaDelJuego(), #lista
    for indice = #actual, 1, -1 do
        if actual[indice] == lista[falta] then
            falta = falta - 1
        end
    end
    if falta == 0 then
        return
    end
    MarcarOcupado()
    local delJuego = C_SuperTrack.GetSuperTrackedQuestID()
    for indice = falta, 1, -1 do
        local mision = lista[indice]
        if mision == delJuego then
            flecha = mision
        end
        C_QuestLog.RemoveQuestWatch(mision)
        C_QuestLog.AddQuestWatch(mision)
    end
    if flecha then
        DevolverFlecha()
        C_Timer.After(1, function()
            DevolverFlecha()
            flecha = nil
        end)
    end
end

-- Vuelve a ordenar lo que se sigue, sin cambiar qué se sigue. `desdeRegistro`: con la opción
-- «como en el registro», poner también las no activas en ese orden (si no, se dejan como estén).
function ns.Reordenar(desdeRegistro)
    local registro, lista = ns.LeerRegistro(), ListaDelJuego()
    if desdeRegistro then
        local sitio = {}
        for posicion, mision in ipairs(registro) do
            sitio[mision.id] = posicion
        end
        table.sort(lista, function(a, b)
            local sitioA, sitioB = sitio[a] or math.huge, sitio[b] or math.huge
            if sitioA ~= sitioB then
                return sitioA < sitioB
            end
            return a < b
        end)
    end
    Colocar(Ordenar(lista, registro))
end

-- Pide ordenar dentro de un momento (varios avisos seguidos cuentan como uno); en combate, espera.
function ns.PedirOrden(desdeRegistro)
    turnoOrden = turnoOrden + 1
    local este = turnoOrden
    C_Timer.After(1, function()
        if este ~= turnoOrden then
            return
        end
        if InCombatLockdown() then
            return ns.PedirOrden(desdeRegistro)
        end
        ns.Reordenar(desdeRegistro)
    end)
end

-- Opción cambiada por el jugador: se ordena al momento.
function ns.CambiarOrden(orden)
    LoreHolderDB.orden = orden
    if InCombatLockdown() then
        return ns.PedirOrden(true)
    end
    ns.Reordenar(true)
end

-- El juego avisa de cada misión que se sigue o se deja de seguir, quizá un instante después.
function ns.AlCambiarSeguimiento(mision, anadida)
    if mision == flecha and not anadida then
        DevolverFlecha()
    end
    if anadida and ocupado == 0 then
        ns.PedirOrden()
    end
end

function ns.AlCambiarActiva()
    if ocupado == 0 then
        ns.PedirOrden()
    end
end

-- Cómo quedaría el seguimiento con `elegidas` (lista de ids.), sin tocar nada.
local function Calcular(elegidas)
    local registro = ns.LeerRegistro()
    local antes = Seguidas(registro)
    local maximo = MaximoSeguidas()

    local final, dentro, sobran, conActiva = ActivasEnOrden(registro), {}, 0, false
    local activas, enRegistro = {}, {}
    for _, mision in ipairs(registro) do
        enRegistro[mision.id] = true
        if mision.activa then
            activas[mision.id] = true
            dentro[mision.id] = true
        end
    end
    local pedidas = {}
    for _, mision in ipairs(elegidas) do
        pedidas[mision] = true
        if enRegistro[mision] and not dentro[mision] then
            if #final < maximo then
                dentro[mision] = true
                final[#final + 1] = mision
            else
                sobran = sobran + 1
            end
        end
    end
    for mision in pairs(activas) do
        conActiva = conActiva or not pedidas[mision]
    end

    final = Ordenar(final, registro)
    return { antes = antes, final = final, sobran = sobran, conActiva = conActiva }
end

-- ¿Cambiaría algo seguir esta selección? Vacía, no: nunca se vacía el rastreador.
function ns.Cambiaria(elegidas)
    if #elegidas == 0 then
        return false
    end
    local plan = Calcular(elegidas)
    return not Iguales(plan.antes, plan.final)
end

-- Sustituye el seguimiento por `elegidas` (lista de ids.). La misión activa se queda siempre, y la
-- primera. Las nuevas se añaden de la última a la primera, porque el juego pone cada una arriba.
local function Aplicar(elegidas, nombre)
    local plan = Calcular(elegidas)
    local antes, final = plan.antes, plan.final
    if not Iguales(antes, final) then
        MarcarOcupado()
        LoreHolderCharDB.anterior = antes
        local queda = {}
        for _, mision in ipairs(final) do
            queda[mision] = true
        end
        for _, mision in ipairs(antes) do
            if not queda[mision] then
                C_QuestLog.RemoveQuestWatch(mision)
            end
        end
        for indice = #final, 1, -1 do
            local mision = final[indice]
            if not EstaSeguida(mision) or C_QuestLog.GetQuestWatchType(mision) == nil then
                C_QuestLog.AddQuestWatch(mision)
            end
        end
    end
    Colocar(final)

    local texto = L["TRACKING"]:format(nombre, #final)
    if plan.conActiva then
        texto = texto .. " " .. L["WITH_ACTIVE"]
    end
    ns.Imprimir(texto)
    if plan.sobran > 0 then
        ns.Imprimir(L["OVER_LIMIT"]:format(MaximoSeguidas(), plan.sobran))
    end
end

-- Pide el cambio. Sin misiones no toca nada (no deja el rastreador vacío); en combate, espera.
function ns.Seguir(elegidas, nombre)
    ns.AlElegir()
    if #elegidas == 0 then
        pendiente = nil
        return ns.Imprimir(L["NO_QUESTS"]:format(nombre))
    end
    if InCombatLockdown() then
        pendiente = { elegidas, nombre }
        return ns.Imprimir(L["AFTER_COMBAT"]:format(nombre))
    end
    pendiente = nil
    Aplicar(elegidas, nombre)
end

function ns.AlSalirDeCombate()
    if pendiente then
        local elegidas, nombre = pendiente[1], pendiente[2]
        pendiente = nil
        Aplicar(elegidas, nombre)
    end
end

-- ---------------------------------------------------------------------------
-- Acciones de los botones y los comandos
-- ---------------------------------------------------------------------------

local function Ids(fichas)
    local ids = {}
    for _, ficha in ipairs(fichas) do
        ids[#ids + 1] = (ficha.mision or ficha).id
    end
    return ids
end

-- Comprueba que QuestieDB se puede leer; si no, avisa.
function ns.Preparado()
    local bd, motivo = ns.BD()
    if not bd then
        ns.Imprimir(L["NO_DB"]:format(tostring(motivo)))
    end
    return bd ~= nil
end

local function SeleccionDeMazmorra(area)
    for _, grupo in ipairs(ns.ReglaMazmorras((ns.LeerRegistro()))) do
        if grupo.area == area then
            return Ids(grupo.fichas), grupo.nombre
        end
    end
    return {}, ns.NombreDeMazmorra(area)
end

function ns.SeguirMazmorra(area)
    ns.Seguir(SeleccionDeMazmorra(area))
end

-- Misiones de donde está el jugador y su nombre: la mazmorra, si está en una, o la zona. Nada si
-- el juego no dice en qué mapa está.
function ns.SeleccionActual()
    local mazmorra = ns.MazmorraActual()
    if mazmorra then
        return SeleccionDeMazmorra(mazmorra)
    end
    local mapa = ns.MapaActual()
    if mapa then
        local elegidas = ns.ReglaZona((ns.LeerRegistro()), mapa, LoreHolderDB.mazmorrasEnZona)
        return Ids(elegidas), ns.NombreDeMapa(mapa)
    end
end

function ns.SeguirZonaActual()
    if not ns.Preparado() then
        return
    end
    local elegidas, nombre = ns.SeleccionActual()
    if not elegidas then
        return ns.Imprimir(L["NO_MAP"])
    end
    ns.Seguir(elegidas, nombre)
end

function ns.SeguirCategoria(nombre)
    for _, grupo in ipairs(ns.ReglaRegistro((ns.LeerRegistro()))) do
        if grupo.nombre == nombre then
            return ns.Seguir(Ids(grupo.misiones), nombre)
        end
    end
    ns.Seguir({}, nombre)
end

-- Vuelve a la selección anterior. Al aplicarla se guarda la actual, así que repetirlo la deshace.
function ns.SeguirAnterior()
    local anterior = LoreHolderCharDB.anterior
    if not anterior then
        return ns.Imprimir(L["NO_PREVIOUS"])
    end
    ns.Seguir(anterior, L["PREVIOUS"])
end
