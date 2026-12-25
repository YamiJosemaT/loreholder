-- Rutas: la historia de cada zona en orden. Los capítulos vienen de RutasGeneradas.lua; el nombre, el
-- nivel y los requisitos de cada misión, de QuestieDB. Aquí se decide el estado de cada una, el progreso
-- y el siguiente paso; el panel está en PanelLore.lua.
local _, ns = ...
local L = ns.L

ns.PESOS = { "principal", "secundaria", "opcional", "relleno", "repetible", "clase" }

local ROJO = 5 -- niveles por encima del jugador a partir de los que el juego pinta la misión en rojo
local FACCIONES = { Alliance = "alianza", Horde = "horda" }
local RAZAS = { Alliance = { 1, 3, 4, 7 }, Horde = { 2, 5, 6, 8 } }

local automaticas = {} -- [área] = ruta hecha por orden automático (depende del personaje, no cambia)
local porZona          -- [área] = { misiones }, de toda la base; las de mazmorra, en su área principal
local sitios           -- [misión] = sitio en las rutas, para ordenar el rastreador
local entregadas = {}  -- entregadas en esta sesión: el juego puede tardar en darlas por hechas

-- ---------------------------------------------------------------------------
-- Para quién es cada misión
-- ---------------------------------------------------------------------------

-- ¿Está encendido el bit número `n` (desde 1)? Las máscaras de Forever pasan de 32 bits.
local function Bit(mascara, n)
    return n ~= nil and math.floor(mascara / 2 ^ (n - 1)) % 2 == 1
end

local function EsMia(mision)
    local Quest = ns.BD().Quest
    local clases, razas = Quest.requiredClasses(mision) or 0, Quest.requiredRaces(mision) or 0
    if clases ~= 0 and not Bit(clases, (select(3, UnitClass("player")))) then
        return false
    end
    if razas == 0 then
        return true
    end
    local raza = select(3, UnitRace("player"))
    if Bit(razas, raza) then
        return true
    end
    -- Una raza que QuestieDB no conoce puede hacer lo que sea de toda su facción.
    if raza and raza <= 8 then
        return false
    end
    for _, otra in ipairs(RAZAS[UnitFactionGroup("player")] or {}) do
        if not Bit(razas, otra) then
            return false
        end
    end
    return true
end

local function Hecha(mision)
    return entregadas[mision] or C_QuestLog.IsQuestFlaggedCompleted(mision)
end

function ns.AlEntregarMision(mision)
    -- Las repetibles nunca quedan hechas.
    if mision and (ns.BD().Quest.specialFlags(mision) or 0) % 2 == 0 then
        entregadas[mision] = true
    end
end

function ns.NombreDeMision(mision)
    return ns.BD().Quest.name(mision) or ("#" .. mision)
end

-- ---------------------------------------------------------------------------
-- Estado de una misión
-- ---------------------------------------------------------------------------

local function AlgunaHecha(misiones)
    for _, mision in pairs(misiones or {}) do
        if Hecha(math.abs(mision)) then
            return mision
        end
    end
end

-- Misión previa que falta, o nil. De `preQuestSingle` basta una; de `preQuestGroup` hacen falta todas,
-- y vale también la que excluya a otra.
local function PreviaQueFalta(mision)
    local Quest = ns.BD().Quest
    local una = Quest.preQuestSingle(mision)
    if una and next(una) then
        if AlgunaHecha(una) then
            return nil
        end
        for _, previa in pairs(una) do
            if EsMia(math.abs(previa)) then
                return math.abs(previa)
            end
        end
        return math.abs(una[1] or select(2, next(una)))
    end
    for _, previa in pairs(Quest.preQuestGroup(mision) or {}) do
        local id = math.abs(previa)
        if not Hecha(id) and not AlgunaHecha(Quest.exclusiveTo(id)) then
            return id
        end
    end
end

-- Estado de una misión para este personaje: { tipo, … }.
--   hecha
--   registro     la tiene. lista: para entregar; objetivos: líneas del registro
--   disponible
--   espera       aún no. nivel, previa o condicion (profesión o festividad)
--   cerrada      ya no se puede. otra: la que eligió en su lugar, si es por eso
local function Estado(mision, enRegistro, apartado)
    local Quest = ns.BD().Quest
    if Hecha(mision) then
        return { tipo = "hecha" }
    end
    if enRegistro[mision] then
        local objetivos = C_QuestLog.GetQuestObjectives(mision) or {}
        return { tipo = "registro", lista = ns.EstaLista(mision, objetivos), objetivos = objetivos }
    end
    for _, otra in pairs(Quest.exclusiveTo(mision) or {}) do
        if Hecha(otra) or enRegistro[otra] then
            return { tipo = "cerrada", otra = otra }
        end
    end
    -- Las que solo llevan hasta otra dejan de ofrecerse cuando esa ya se tiene o está hecha.
    local destino = Quest.breadcrumbForQuestId(mision) or 0
    if destino ~= 0 and (Hecha(destino) or enRegistro[destino]) then
        return { tipo = "cerrada" }
    end
    local previa = PreviaQueFalta(mision)
    if previa then
        return { tipo = "espera", previa = previa }
    end
    local madre = Quest.parentQuest(mision) or 0
    if madre ~= 0 and not enRegistro[madre] then
        return { tipo = "espera", previa = madre }
    end
    local nivel = Quest.requiredLevel(mision) or 0
    if nivel > UnitLevel("player") then
        return { tipo = "espera", nivel = nivel }
    end
    if apartado then
        return { tipo = "espera", condicion = Quest.requiredSkill(mision) and "NEEDS_SKILL" or "NEEDS_EVENT" }
    end
    return { tipo = "disponible" }
end

-- ---------------------------------------------------------------------------
-- Rutas y zonas
-- ---------------------------------------------------------------------------

local function Texto(textos)
    return GetLocale():sub(1, 2) == "es" and textos.es or textos.en
end

local function RutaRevisada(area)
    for _, ruta in ipairs(ns.RUTAS) do
        if ruta.zona == area and ruta.faccion == FACCIONES[UnitFactionGroup("player")] then
            return ruta
        end
    end
end

local function PorZona()
    if not porZona then
        porZona = {}
        local Quest = ns.BD().Quest
        for _, mision in ipairs(Quest.GetAllIds()) do
            local area = Quest.zoneOrSort(mision)
            if area and area > 0 then
                area = ns.MazmorraDeArea(area) or area
                porZona[area] = porZona[area] or {}
                table.insert(porZona[area], mision)
            end
        end
    end
    return porZona
end

-- Añade a un conjunto de misiones las previas que llevan a ellas, estén en la zona que estén.
local function AnadirPrevias(mias)
    local Quest = ns.BD().Quest
    local anteriores = {}
    for antes, despues in pairs(ns.Siguientes()) do
        for mision in pairs(despues) do
            anteriores[mision] = anteriores[mision] or {}
            table.insert(anteriores[mision], antes)
        end
    end
    local porMirar = {}
    for mision in pairs(mias) do
        porMirar[#porMirar + 1] = mision
    end
    while #porMirar > 0 do
        for _, previa in ipairs(anteriores[table.remove(porMirar)] or {}) do
            if not mias[previa] and Quest.name(previa) and EsMia(previa) then
                mias[previa] = true
                porMirar[#porMirar + 1] = previa
            end
        end
    end
end

-- Zona sin ruta: sus misiones por cadenas y nivel. Las cadenas de tres o más son «capítulos»; el resto
-- van juntas, por nivel. En las mazmorras entran también los pasos previos de fuera.
local function RutaAutomatica(area)
    if automaticas[area] then
        return automaticas[area]
    end
    local Quest = ns.BD().Quest
    local mias, siguientes = {}, ns.Siguientes()
    for _, mision in ipairs(PorZona()[area] or {}) do
        if Quest.name(mision) and EsMia(mision) then
            mias[mision] = true
        end
    end
    if ns.MazmorraDeArea(area) then
        AnadirPrevias(mias)
    end

    -- Vecinas de cada misión dentro de la zona, en los dos sentidos, y cuántas previas tiene.
    local vecinas, previas = {}, {}
    for mision in pairs(mias) do
        vecinas[mision], previas[mision] = vecinas[mision] or {}, previas[mision] or 0
        for otra in pairs(siguientes[mision] or {}) do
            if mias[otra] and otra ~= mision then
                vecinas[otra] = vecinas[otra] or {}
                vecinas[mision][otra], vecinas[otra][mision] = true, true
                previas[otra] = (previas[otra] or 0) + 1
            end
        end
    end
    local function Antes(a, b)
        local nivelA, nivelB = Quest.requiredLevel(a) or 0, Quest.requiredLevel(b) or 0
        if nivelA ~= nivelB then
            return nivelA < nivelB
        end
        return a < b
    end

    local capitulos, sueltas, vistas = {}, {}, {}
    local todas = {}
    for mision in pairs(mias) do
        todas[#todas + 1] = mision
    end
    table.sort(todas, Antes)
    for _, inicio in ipairs(todas) do
        if not vistas[inicio] then
            local cadena = { inicio }
            vistas[inicio] = true
            local indice = 1
            while cadena[indice] do
                for otra in pairs(vecinas[cadena[indice]]) do
                    if not vistas[otra] then
                        vistas[otra] = true
                        cadena[#cadena + 1] = otra
                    end
                end
                indice = indice + 1
            end
            -- En orden: cada vez, la de menor nivel cuyas previas ya han salido.
            local ordenada = {}
            while #cadena > 0 do
                table.sort(cadena, function(a, b)
                    if (previas[a] <= 0) ~= (previas[b] <= 0) then
                        return previas[a] <= 0
                    end
                    return Antes(a, b)
                end)
                local mision = table.remove(cadena, 1)
                ordenada[#ordenada + 1] = { mision }
                for otra in pairs(siguientes[mision] or {}) do
                    if previas[otra] then
                        previas[otra] = previas[otra] - 1
                    end
                end
            end
            if #ordenada >= 3 then
                ordenada.id = "auto-" .. area .. "-" .. ordenada[1][1]
                ordenada.nombre = ns.NombreDeMision(ordenada[1][1])
                capitulos[#capitulos + 1] = ordenada
            else
                for _, linea in ipairs(ordenada) do
                    sueltas[#sueltas + 1] = linea
                end
            end
        end
    end
    if #sueltas > 0 then
        sueltas.id, sueltas.nombre = "auto-" .. area .. "-sueltas", L["LORE_LOOSE"]
        capitulos[#capitulos + 1] = sueltas
    end
    automaticas[area] = { automatica = true, zona = area, capitulos = capitulos }
    return automaticas[area]
end

-- Zonas con misiones de la facción del jugador: con ruta revisada y sin ella, por nombre.
function ns.ZonasDeLore()
    local con, sin = {}, {}
    for area, misiones in pairs(PorZona()) do
        local mapa = not ns.MazmorraDeArea(area) and ns.MapaDeZona(area)
        if mapa then
            local ficha = { area = area, nombre = C_Map.GetAreaInfo(area) or ns.NombreDeMapa(mapa) }
            if RutaRevisada(area) then
                con[#con + 1] = ficha
            else
                for _, mision in ipairs(misiones) do
                    if EsMia(mision) then
                        sin[#sin + 1] = ficha
                        break
                    end
                end
            end
        end
    end
    for _, lista in ipairs({ con, sin }) do
        table.sort(lista, function(a, b)
            return a.nombre < b.nombre
        end)
    end
    return con, sin
end

-- Mazmorras y bandas con misiones para el jugador, por nombre.
function ns.MazmorrasDeLore()
    local lista = {}
    for area, misiones in pairs(PorZona()) do
        if ns.MazmorraDeArea(area) and not ns.EsCampoDeBatalla(area) then
            for _, mision in ipairs(misiones) do
                if EsMia(mision) then
                    lista[#lista + 1] = { area = area, nombre = ns.NombreDeMazmorra(area) }
                    break
                end
            end
        end
    end
    table.sort(lista, function(a, b)
        return a.nombre < b.nombre
    end)
    return lista
end

-- Zona cuya ruta revisada incluye una mazmorra, y su capítulo. Nil si ninguna.
function ns.RutaConMazmorra(mazmorra)
    for _, ruta in ipairs(ns.RUTAS) do
        if RutaRevisada(ruta.zona) == ruta then
            for _, capitulo in ipairs(ruta.capitulos) do
                if capitulo.mazmorra == mazmorra then
                    return ruta.zona, capitulo.id
                end
            end
        end
    end
end

-- Área de la zona en la que está el jugador. En una mazmorra, la de la ruta que la incluye.
function ns.AreaDeLoreActual()
    local mazmorra = ns.MazmorraActual()
    if mazmorra then
        return ns.RutaConMazmorra(mazmorra) or mazmorra
    end
    local mapa = ns.MapaActual()
    local areas = mapa and ns.AreasDeMapa(mapa) or {}
    for _, area in ipairs(areas) do
        if RutaRevisada(area) then
            return area
        end
    end
    local mejor
    for _, area in ipairs(areas) do
        local cuantas = #(PorZona()[area] or {})
        if cuantas > 0 and (not mejor or cuantas > #PorZona()[mejor]) then
            mejor = area
        end
    end
    return mejor or areas[1]
end

-- Sitio de una misión en las rutas, para el orden del rastreador. Nil si no está en ninguna.
function ns.SitioEnRutas(mision)
    if not sitios then
        sitios = {}
        local cuenta = 0
        for _, ruta in ipairs(ns.RUTAS) do
            for _, capitulo in ipairs(ruta.capitulos) do
                for _, linea in ipairs(capitulo) do
                    cuenta = cuenta + 1
                    sitios[linea[1]] = sitios[linea[1]] or cuenta
                end
            end
        end
    end
    return sitios[mision]
end

-- ---------------------------------------------------------------------------
-- La vista de una zona: capítulos, estados, progreso y siguiente paso
-- ---------------------------------------------------------------------------

-- Lo que falta para poder hacer una misión pendiente ahora: nil si se puede; un nivel, si es
-- cuestión de subir; false si hay que esperar a otra cosa.
local function Impedimento(fila, capitulo)
    local tipo, nivel = fila.estado.tipo, UnitLevel("player")
    if tipo == "espera" and fila.estado.nivel then
        return math.max(fila.estado.nivel, capitulo.nivel and capitulo.nivel[1] or 0)
    elseif tipo ~= "registro" and tipo ~= "disponible" then
        return false
    end
    if fila.paso == "entra" and tipo ~= "registro" then
        return false -- hay que ir a cogerla a otra zona
    end
    if capitulo.nivel and nivel < capitulo.nivel[1] then
        return capitulo.nivel[1]
    end
    if fila.nivel >= nivel + ROJO then
        return fila.nivel - ROJO + 1
    end
end

-- Todo lo que enseña el panel. `ocultas` es el filtro: [etiqueta] = true.
function ns.VistaDeLore(area, ocultas)
    local ruta = RutaRevisada(area) or RutaAutomatica(area)
    local Quest = ns.BD().Quest
    local enRegistro = {}
    for _, mision in ipairs((ns.LeerRegistro())) do
        enRegistro[mision.id] = mision
    end
    local propias = { [ruta.zona] = true }
    for _, capitulo in ipairs(ruta.capitulos) do
        if capitulo.mazmorra then
            propias[capitulo.mazmorra] = true
        end
    end

    local vista = {
        area = area,
        automatica = ruta.automatica,
        mazmorra = ns.MazmorraDeArea(area),
        titulo = ruta.titulo and Texto(ruta.titulo)
            or ns.MazmorraDeArea(area) and ns.NombreDeMazmorra(area) or C_Map.GetAreaInfo(area) or "?",
        capitulos = {},
        hechas = 0, total = 0, principales = 0, totalPrincipales = 0, numCapitulos = 0,
    }
    local contadas = {}
    for _, origen in ipairs(ruta.capitulos) do
        local capitulo = {
            id = origen.id,
            titulo = origen.titulo and Texto(origen.titulo) or origen.nombre,
            apartado = origen.apartado,
            nivel = origen.nivel,
            filas = {}, hechas = 0, total = 0,
        }
        for _, linea in ipairs(origen) do
            local mision, peso = linea[1], linea[2]
            if EsMia(mision) then
                local nivel, zona = Quest.questLevel(mision) or 0, Quest.zoneOrSort(mision) or 0
                local fila = {
                    id = mision,
                    peso = peso,
                    paso = linea.paso,
                    titulo = ns.NombreDeMision(mision),
                    nivel = nivel > 0 and nivel or UnitLevel("player"),
                    estado = Estado(mision, enRegistro, origen.apartado),
                    seguida = enRegistro[mision] and enRegistro[mision].seguida,
                    enlace = not origen.apartado and not propias[ns.MazmorraDeArea(zona) or zona]
                        and peso ~= "clase",
                    oculta = peso and ocultas[peso] or false,
                }
                for _, otra in pairs(Quest.exclusiveTo(mision) or {}) do
                    if EsMia(otra) and fila.estado.tipo ~= "hecha" and fila.estado.tipo ~= "cerrada" then
                        fila.alternativa = otra
                    end
                end
                fila.cuenta = not (origen.apartado or fila.enlace or linea.sinConfirmar
                    or peso == "repetible" or peso == "clase" or (Quest.specialFlags(mision) or 0) % 2 == 1
                    or fila.estado.tipo == "cerrada")
                for _, otra in pairs(Quest.exclusiveTo(mision) or {}) do
                    fila.cuenta = fila.cuenta and not contadas[otra] -- de dos incompatibles, cuenta una
                end
                if fila.cuenta then
                    contadas[mision] = true
                    local hecha = fila.estado.tipo == "hecha" and 1 or 0
                    capitulo.total, capitulo.hechas = capitulo.total + 1, capitulo.hechas + hecha
                    vista.total, vista.hechas = vista.total + 1, vista.hechas + hecha
                    if peso == "principal" then
                        vista.totalPrincipales = vista.totalPrincipales + 1
                        vista.principales = vista.principales + hecha
                    end
                end
                capitulo.filas[#capitulo.filas + 1] = fila

                if not origen.apartado and not fila.oculta and peso ~= "repetible" and not vista.siguiente
                    and fila.estado.tipo ~= "hecha" then
                    local impedimento = Impedimento(fila, origen)
                    if impedimento == nil then
                        vista.siguiente, vista.capituloSiguiente = fila, capitulo.id
                    elseif impedimento and (not vista.subir or impedimento < vista.subir) then
                        vista.subir, vista.alSubir = impedimento, fila
                    end
                end
            end
        end
        if #capitulo.filas > 0 then
            if not capitulo.apartado then
                vista.numCapitulos = vista.numCapitulos + 1
                capitulo.numero = vista.numCapitulos
                capitulo.terminado = capitulo.hechas == capitulo.total
                if vista.capituloSiguiente == capitulo.id then
                    vista.numeroActual = capitulo.numero
                elseif not capitulo.terminado then
                    vista.primeroPendiente = vista.primeroPendiente or capitulo.numero
                end
                if capitulo.terminado and origen.resumen then
                    capitulo.resumen = Texto(origen.resumen)
                end
                capitulo.conResumen = origen.resumen ~= nil
            end
            vista.capitulos[#vista.capitulos + 1] = capitulo
        end
    end
    vista.numeroActual = vista.numeroActual or vista.primeroPendiente or vista.numCapitulos
    return vista
end

-- ---------------------------------------------------------------------------
-- Quién da y quién recibe una misión
-- ---------------------------------------------------------------------------

-- `de`: «startedBy» o «finishedBy». Devuelve { nombre, objeto, mapa, x, y }: objeto si empieza con uno
-- que se encuentra; sin mapa si no se sabe dónde está.
function ns.PersonaDeMision(mision, de, preferida)
    local bd = ns.BD()
    local datos = bd.Quest[de](mision) or {}
    local npc, objeto, item = (datos[1] or {})[1], (datos[2] or {})[1], (datos[3] or {})[1]
    local persona = {}
    local apariciones
    if npc then
        persona.nombre, apariciones = bd.Npc.name(npc), bd.Npc.spawns(npc)
    elseif objeto then
        persona.nombre, apariciones = bd.Object.name(objeto), bd.Object.spawns(objeto)
    elseif item then
        persona.nombre, persona.objeto = bd.Item.name(item), true
    end
    if apariciones then
        persona.mapa, persona.x, persona.y = ns.PuntoDe(apariciones, preferida)
    end
    return persona
end

-- La narración guardada de una misión ya hecha, con el nombre del personaje en su sitio. De las que
-- faltan no se da nada: sería un spoiler. Segundo valor: si hay algo que leer.
function ns.TextoDeMision(mision)
    if not Hecha(mision) then
        return nil, false
    end
    local ficha = (LoreHolderDB.textos[GetLocale()] or {})[mision] or {}
    local partes = {}
    for _, campo in ipairs({ "descripcion", "progreso", "final" }) do
        local texto = ficha[campo]
        if texto and texto ~= "" then
            partes[campo] = (texto:gsub("%$N", function()
                return UnitName("player")
            end))
        end
    end
    return partes, next(partes) ~= nil
end
