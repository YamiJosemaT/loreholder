-- Datos: acceso a QuestieDB (solo lectura) y geografía (zonas, mapas y mazmorras).
--
-- QuestieDB habla de «áreas» (AreaTable) y el juego de «mapas» (UiMap). Aquí se traduce todo a
-- mapas de zona, para poder comparar con el mapa en el que está el jugador.
local nombreAddon, ns = ...

-- Versión del contrato de QuestieDB para la que está escrito este addon.
local CONTRATO = 7

local bd                -- la biblioteca de QuestieDB
local areaAMapa         -- [área] = mapa
local areaAMadre        -- [subzona] = zona
local mazmorras         -- [área] = { nombre, alias, zona, entradas } (de QuestieDB)
local areaAMazmorra     -- [área o alias] = área principal de la mazmorra
local instanciaAArea    -- [id. de instancia] = área
local siguientes        -- [misión] = { misiones que vienen después }

-- Las tablas de zonas vienen como texto Lua («return { … }»).
local function Tabla(valor)
    if type(valor) == "string" then
        return assert(loadstring(valor))()
    end
    return valor or {}
end

local function Fundir(base, cambios)
    for clave, valor in pairs(cambios) do
        base[clave] = valor
    end
    return base
end

local function CargarGeografia()
    local zonas = bd.Support.Get("ZoneDB")
    local privado = zonas.private

    areaAMapa = Fundir(Tabla(privado.areaIdToUiMapId), Tabla(privado.areaIdToUiMapIdOverride))
    areaAMadre = Fundir(Tabla(privado.subZoneToParentZone), Tabla(privado.subZoneToParentZoneOverride))
    instanciaAArea = zonas.instanceIdToAreaId or {}
    mazmorras = privado.dungeons or {}

    -- Algunas mazmorras están repartidas en varias entradas con el mismo nombre (las alas de
    -- La Masacre, por ejemplo): cuentan como una sola, la de número más bajo.
    local principal = {}
    for area, datos in pairs(mazmorras) do
        local nombre = datos[1]
        if not principal[nombre] or area < principal[nombre] then
            principal[nombre] = area
        end
    end
    areaAMazmorra = {}
    for _, datos in pairs(mazmorras) do
        for _, alias in ipairs(datos[2] or {}) do
            areaAMazmorra[alias] = principal[datos[1]]
        end
    end
    for area, datos in pairs(mazmorras) do
        areaAMazmorra[area] = principal[datos[1]]
    end
end

-- Devuelve la biblioteca, o nil y el motivo.
function ns.BD()
    if bd then
        return bd
    end
    if not GetLibQuestieDB then
        return nil, "GetLibQuestieDB"
    end
    local biblioteca, motivo = GetLibQuestieDB(CONTRATO, nombreAddon)
    if not biblioteca then
        return nil, motivo
    end
    bd = biblioteca
    CargarGeografia()
    return bd
end

-- ---------------------------------------------------------------------------
-- Mapas
-- ---------------------------------------------------------------------------

-- Sube de una cueva o un submapa a su zona. Los continentes se quedan como están.
function ns.NormalizarMapa(mapa)
    local info = mapa and C_Map.GetMapInfo(mapa)
    while info and info.mapType > Enum.UIMapType.Zone do
        local madre = C_Map.GetMapInfo(info.parentMapID or 0)
        if not madre or madre.mapType < Enum.UIMapType.Zone then
            break
        end
        info = madre
    end
    return info and info.mapID or mapa
end

function ns.NombreDeMapa(mapa)
    local info = C_Map.GetMapInfo(mapa)
    return info and info.name or ("#" .. tostring(mapa))
end

local function MapaDeArea(area)
    local mapa = areaAMapa[area]
    if mapa and mapa ~= 0 then
        return ns.NormalizarMapa(mapa)
    end
end

-- Mapa de la zona en la que está el jugador.
function ns.MapaActual()
    local mapa = C_Map.GetBestMapForUnit("player")
    local info = mapa and C_Map.GetMapInfo(mapa)
    if info and info.mapType >= Enum.UIMapType.Zone then
        return ns.NormalizarMapa(mapa)
    end
    -- En algunas cuevas el juego solo da el continente: se busca la zona por su nombre.
    local nombre, elegida = GetRealZoneText(), nil
    for area in pairs(areaAMapa) do
        if C_Map.GetAreaInfo(area) == nombre and (not elegida or area < elegida) then
            elegida = area
        end
    end
    return elegida and MapaDeArea(elegida)
end

-- ---------------------------------------------------------------------------
-- Mazmorras
-- ---------------------------------------------------------------------------

function ns.MazmorraDeArea(area)
    if not area or area <= 0 then
        return nil
    end
    return areaAMazmorra[area] or areaAMazmorra[areaAMadre[area] or 0]
end

-- La zona o mazmorra a la que pertenece un área. El juego da categoría propia a algunos sitios (Villanorte, el
-- Bastión Plumaluna…), pero son parte de su zona.
function ns.AreaPropia(area)
    local mazmorra = ns.MazmorraDeArea(area)
    if mazmorra then
        return mazmorra
    end
    for _ = 1, 5 do
        local madre = areaAMadre[area]
        if not madre or madre == 0 or madre == area then
            break
        end
        area = madre
    end
    return area
end

-- Los campos de batalla y el Tranvía Subterráneo están en la misma tabla que las mazmorras.
local NO_SON_MAZMORRAS = { [2597] = true, [3277] = true, [3358] = true, [2257] = true }

-- ¿Se puede entrar hoy? Las bandas que Forever aún no ha abierto no se enseñan en ningún sitio.
function ns.BandaCerrada(area)
    return ns.BANDAS[area] == false
end

function ns.EsMazmorraAbierta(area)
    return ns.MazmorraDeArea(area) ~= nil and not NO_SON_MAZMORRAS[area] and not ns.BandaCerrada(area)
end

function ns.NombreDeMazmorra(area)
    return C_Map.GetAreaInfo(area) or mazmorras[area][1]
end

-- Mazmorra en la que está el jugador, o nil si está fuera.
function ns.MazmorraActual()
    local nombre, tipo, _, _, _, _, _, instancia = GetInstanceInfo()
    if tipo ~= "party" and tipo ~= "raid" then
        return nil
    end
    local mazmorra = ns.MazmorraDeArea(instanciaAArea[instancia])
    if mazmorra then
        return mazmorra
    end
    -- Mazmorra nueva de Forever que aún no está en la tabla de instancias: por el nombre.
    for area in pairs(mazmorras) do
        if C_Map.GetAreaInfo(area) == nombre then
            return areaAMazmorra[area]
        end
    end
end

-- ---------------------------------------------------------------------------
-- Ubicaciones
-- ---------------------------------------------------------------------------

-- Un «lugar» reúne dónde ocurre algo:
--   mapas[mapa] = "punto" (está ahí) o "entrada" (ahí está la entrada de su mazmorra)
--   mazmorras[área] = true
function ns.NuevoLugar()
    return { mapas = {}, mazmorras = {} }
end

function ns.AnadirApariciones(lugar, apariciones)
    for area, puntos in pairs(apariciones or {}) do
        local sinPunto, conPunto = false, false
        for _, punto in pairs(puntos) do
            if punto[1] == -1 or punto[2] == -1 then
                sinPunto = true -- dentro de una mazmorra, sin posición exacta
            else
                conPunto = true
            end
        end

        local mazmorra = areaAMazmorra[area]
        if mazmorra then
            lugar.mazmorras[mazmorra] = true
            if sinPunto then
                -- Questie dibuja estos objetivos en la entrada, en el mapa exterior.
                local datos = mazmorras[area] or mazmorras[mazmorra]
                for _, entrada in pairs(datos[4] or {}) do
                    local mapa = MapaDeArea(entrada[1])
                    if mapa and not lugar.mapas[mapa] then
                        lugar.mapas[mapa] = "entrada"
                    end
                end
            end
        elseif conPunto then
            local mapa = MapaDeArea(area)
            if mapa then
                lugar.mapas[mapa] = "punto"
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Cadenas de misiones
-- ---------------------------------------------------------------------------

-- Índice de «qué misión viene después». Recorre toda la base una vez por sesión, la primera vez
-- que hace falta. Devuelve también los milisegundos que ha tardado (0 si ya estaba hecho).
function ns.Siguientes()
    if siguientes then
        return siguientes, 0
    end
    local inicio = debugprofilestop()
    siguientes = {}

    local function Enlazar(antes, despues)
        if type(antes) ~= "number" or type(despues) ~= "number" or antes == 0 or despues == 0 then
            return
        end
        antes = math.abs(antes)
        siguientes[antes] = siguientes[antes] or {}
        siguientes[antes][math.abs(despues)] = true
    end

    local Quest = bd.Quest
    for _, mision in ipairs(Quest.GetAllIds()) do
        Enlazar(mision, Quest.nextQuestInChain(mision))
        Enlazar(mision, Quest.breadcrumbForQuestId(mision))
        for _, previa in pairs(Quest.preQuestSingle(mision) or {}) do
            Enlazar(previa, mision)
        end
        for _, previa in pairs(Quest.preQuestGroup(mision) or {}) do
            Enlazar(previa, mision)
        end
    end
    return siguientes, debugprofilestop() - inicio
end

-- ---------------------------------------------------------------------------
-- Zonas y puntos exactos, para las rutas de lore
-- ---------------------------------------------------------------------------

-- Mapa de una zona o, si es una mazmorra, el de su entrada.
function ns.MapaDeZona(area)
    local mazmorra = areaAMazmorra[area]
    if not mazmorra then
        return MapaDeArea(area)
    end
    for _, entrada in pairs((mazmorras[area] or mazmorras[mazmorra])[4] or {}) do
        return MapaDeArea(entrada[1])
    end
end

-- «kalimdor», «este» o «ambos». Lo dice el resumen de la zona; si no tiene, el mapa del que cuelga.
local CONTINENTES = { [1414] = "kalimdor", [1415] = "este" }

function ns.ContinenteDeZona(area)
    local ficha = ns.RESUMENES[area]
    if ficha and ficha.continente then
        return ficha.continente
    end
    local info = C_Map.GetMapInfo(MapaDeArea(area) or 0)
    while info and info.mapType > Enum.UIMapType.Continent do
        info = C_Map.GetMapInfo(info.parentMapID or 0)
    end
    return info and CONTINENTES[info.mapID] or "este"
end

function ns.EnContinente(zona, cual)
    return zona.continente == cual or zona.continente == "ambos"
end

-- El mapa exacto de un área, sin subir a su zona: para las marcas.
function ns.MapaExacto(area)
    local mapa = areaAMapa[area]
    return mapa ~= 0 and mapa or nil
end

-- Entrada de una mazmorra: mapa, x, y (de 0 a 100). Nil si no se sabe.
function ns.EntradaDeMazmorra(area)
    for _, entrada in pairs((mazmorras[area] or {})[4] or {}) do
        local mapa = areaAMapa[entrada[1]]
        if mapa and mapa ~= 0 then
            return mapa, entrada[2], entrada[3]
        end
    end
end

-- Zonas (no subzonas ni mazmorras) de un mapa. Casi siempre es una sola.
function ns.AreasDeMapa(mapa)
    local areas = {}
    for area in pairs(areaAMapa) do
        if not areaAMazmorra[area] and MapaDeArea(area) == mapa then
            areas[#areas + 1] = area
        end
    end
    table.sort(areas)
    return areas
end

-- Un punto de una lista de apariciones: mapa, x, y (de 0 a 100). Prefiere el que esté en la zona
-- `preferida`; lo que está dentro de una mazmorra se sitúa en su entrada.
function ns.PuntoDe(apariciones, preferida)
    local areas = {}
    for area in pairs(apariciones or {}) do
        areas[#areas + 1] = area
    end
    table.sort(areas, function(a, b)
        if (a == preferida) ~= (b == preferida) then
            return a == preferida
        end
        return a < b
    end)
    for _, area in ipairs(areas) do
        local punto = apariciones[area][1]
        if punto and punto[1] ~= -1 and punto[2] ~= -1 and not areaAMazmorra[area] then
            local mapa = areaAMapa[area]
            if mapa and mapa ~= 0 then
                return mapa, punto[1], punto[2]
            end
        elseif areaAMazmorra[area] then
            local datos = mazmorras[area] or mazmorras[areaAMazmorra[area]]
            for _, entrada in pairs(datos[4] or {}) do
                local mapa = areaAMapa[entrada[1]]
                if mapa and mapa ~= 0 then
                    return mapa, entrada[2], entrada[3]
                end
            end
        end
    end
end
