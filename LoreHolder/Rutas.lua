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
local prestadas = {}   -- [área] = { [misión] = true }: bandas cuyas misiones archiva el juego en otra zona
local sitios           -- [misión] = sitio en las rutas, para ordenar el rastreador
local entregadas = {}  -- entregadas en esta sesión: el juego puede tardar en darlas por hechas

-- ---------------------------------------------------------------------------
-- Para quién es cada misión
-- ---------------------------------------------------------------------------

-- ¿Está encendido el bit número `n` (desde 1)? Las máscaras de Forever pasan de 32 bits.
local function Bit(mascara, n)
    return n ~= nil and math.floor(mascara / 2 ^ (n - 1)) % 2 == 1
end

function ns.EsMia(mision)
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

local EsMia = ns.EsMia

local function Hecha(mision)
    return entregadas[mision] or C_QuestLog.IsQuestFlaggedCompleted(mision)
end

function ns.AlEntregarMision(mision)
    -- Las repetibles nunca quedan hechas.
    if mision and (ns.BD().Quest.specialFlags(mision) or 0) % 2 == 0 then
        entregadas[mision] = true
    end
end

ns.MisionHecha = Hecha

-- Misiones que están en la base pero no se pueden hacer en el juego: lo sabe Questie, si está instalado.
local function Imposible(mision)
    local ocultas = QuestieLoader and QuestieLoader.ImportModule
        and QuestieLoader:ImportModule("QuestieCorrections").hiddenQuests
    return ocultas and ocultas[mision] == true or false
end

-- En una zona sin ruta revisada no hay etiquetas: estas no se exigen para completarla.
local function NoSeExige(mision)
    local Quest = ns.BD().Quest
    local dadores = Quest.startedBy(mision) or {}
    return Quest.requiredSkill(mision) ~= nil or (Quest.requiredSpecialization(mision) or 0) ~= 0
        or not (dadores[1] or dadores[2] or dadores[3]) -- no se sabe quién la da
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

-- A veces la base solo da la previa de otra raza o facción. La nuestra es la que dice que esta va después.
local equivalentes = {}
local function PreviaEquivalente(mision)
    if equivalentes[mision] == nil then
        equivalentes[mision] = false
        for antes, despues in pairs(ns.Siguientes()) do
            if despues[mision] and EsMia(antes) then
                equivalentes[mision] = antes
                break
            end
        end
    end
    return equivalentes[mision] or nil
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
        local nuestra = PreviaEquivalente(mision)
        return nuestra and not Hecha(nuestra) and nuestra or nil
    end
    for _, previa in pairs(Quest.preQuestGroup(mision) or {}) do
        local id = math.abs(previa)
        if not Hecha(id) and not AlgunaHecha(Quest.exclusiveTo(id)) then
            return id
        end
    end
end

local function AlgunaEn(misiones, cual)
    for _, mision in pairs(misiones) do
        if math.abs(mision) == cual then
            return true
        end
    end
end

-- Estado de una misión para este personaje: { tipo, … }.
--   hecha
--   registro     la tiene. lista: para entregar; objetivos: líneas del registro
--   disponible
--   espera       aún no. nivel, previa o condicion (profesión o festividad)
--   cerrada      ya no se puede. otra: la que eligió en su lugar, si es por eso
function ns.EstadoDeMision(mision, enRegistro, apartado)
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
        -- Si ninguna de sus previas se puede hacer ya, esta tampoco.
        local una, abierta = Quest.preQuestSingle(mision) or {}, false
        for _, otra in pairs(una) do
            otra = math.abs(otra)
            abierta = abierta or EsMia(otra) and ns.EstadoDeMision(otra, enRegistro).tipo ~= "cerrada"
        end
        if una[1] and EsMia(previa) and AlgunaEn(una, previa) and not abierta then
            return { tipo = "cerrada" }
        end
        return { tipo = "espera", previa = previa }
    end
    local madre = Quest.parentQuest(mision) or 0
    if madre ~= 0 and not enRegistro[madre] then
        if Hecha(madre) then
            return { tipo = "cerrada" } -- era parte de un encargo ya entregado
        end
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

local Estado = ns.EstadoDeMision

function ns.MisionesDelRegistro()
    local enRegistro = {}
    for _, mision in ipairs((ns.LeerRegistro())) do
        enRegistro[mision.id] = mision
    end
    return enRegistro
end

-- La misión que toca hacer ahora para llegar a otra: ella misma o la previa que falte. Nil si ya está hecha.
-- Segundo valor: su estado.
function ns.PasoHacia(mision)
    local enRegistro = ns.MisionesDelRegistro()
    for _ = 1, 60 do
        local estado = Estado(mision, enRegistro)
        if estado.tipo == "hecha" then
            return nil
        elseif not estado.previa then
            return mision, estado
        end
        mision = estado.previa
    end
end

-- ---------------------------------------------------------------------------
-- Rutas y zonas
-- ---------------------------------------------------------------------------

function ns.EnIdioma(textos)
    return GetLocale():sub(1, 2) == "es" and textos.es or textos.en
end

local Texto = ns.EnIdioma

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
                area = ns.AreaPropia(area)
                porZona[area] = porZona[area] or {}
                table.insert(porZona[area], mision)
            end
        end
        -- El juego archiva en otras zonas parte de las misiones de una banda: se le suman las de su capítulo.
        for _, ruta in ipairs(ns.RUTAS) do
            for _, capitulo in ipairs(ruta.capitulos) do
                if capitulo.banda then
                    local area, suyas = capitulo.mazmorra, {}
                    porZona[area] = porZona[area] or {}
                    for _, linea in ipairs(capitulo) do
                        local zona = Quest.zoneOrSort(linea[1]) or 0
                        if linea[2] ~= "relleno" and not linea.sinConfirmar and (zona <= 0 or ns.AreaPropia(zona) ~= area) then
                            table.insert(porZona[area], linea[1])
                            suyas[linea[1]] = true
                        end
                    end
                    prestadas[area] = suyas
                end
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
        sueltas.id, sueltas.nombre, sueltas.sueltas = "auto-" .. area .. "-sueltas",
            L[ns.MazmorraDeArea(area) and "LORE_LOOSE_DUNGEON" or "LORE_LOOSE"], not ns.MazmorraDeArea(area)
        capitulos[#capitulos + 1] = sueltas
    end
    automaticas[area] = { automatica = true, zona = area, capitulos = capitulos }
    return automaticas[area]
end

-- Zonas con misiones para el jugador, por nombre: { area, nombre, continente, ruta }. ruta: si está revisada.
function ns.ZonasDeLore()
    local zonas = {}
    for area, misiones in pairs(PorZona()) do
        local mapa = not ns.MazmorraDeArea(area) and ns.MapaDeZona(area)
        if mapa then
            for _, mision in ipairs(misiones) do
                if EsMia(mision) then
                    zonas[#zonas + 1] = {
                        area = area,
                        nombre = C_Map.GetAreaInfo(area) or ns.NombreDeMapa(mapa),
                        continente = ns.ContinenteDeZona(area),
                        ruta = RutaRevisada(area) ~= nil,
                    }
                    break
                end
            end
        end
    end
    table.sort(zonas, function(a, b)
        return a.nombre < b.nombre
    end)
    return zonas
end

-- Mazmorras y bandas abiertas con misiones para el jugador: { area, nombre, banda }. Primero las mazmorras y luego
-- las bandas, por nombre.
function ns.MazmorrasDeLore()
    local lista = {}
    for area, misiones in pairs(PorZona()) do
        if ns.EsMazmorraAbierta(area) then
            for _, mision in ipairs(misiones) do
                if EsMia(mision) then
                    lista[#lista + 1] = { area = area, nombre = ns.NombreDeMazmorra(area), banda = ns.BANDAS[area] ~= nil }
                    break
                end
            end
        end
    end
    table.sort(lista, function(a, b)
        if a.banda ~= b.banda then
            return b.banda
        end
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

-- Dónde sale una misión: área y capítulo. Se mira primero en `preferida` (la zona a la vista), luego en las
-- rutas revisadas y al final en su propia zona o mazmorra. Nil si no sale en ninguna (las de clase, por ejemplo).
function ns.DondeSale(mision, preferida)
    if not EsMia(mision) then
        return nil
    end
    local areas = { preferida }
    for _, ruta in ipairs(ns.RUTAS) do
        if RutaRevisada(ruta.zona) == ruta then
            areas[#areas + 1] = ruta.zona
        end
    end
    local zona = ns.BD().Quest.zoneOrSort(mision) or 0
    if zona > 0 then
        areas[#areas + 1] = ns.AreaPropia(zona)
    end
    for _, area in ipairs(areas) do
        for _, capitulo in ipairs((RutaRevisada(area) or RutaAutomatica(area)).capitulos) do
            for _, linea in ipairs(capitulo) do
                if linea[1] == mision and not ns.BandaCerrada(capitulo.mazmorra) then
                    return area, capitulo.id
                end
            end
        end
    end
end

-- Áreas en las que una misión puede contar: la suya y las de las rutas revisadas que la incluyen.
function ns.AreasDeMision(mision)
    local areas = {}
    local zona = ns.BD().Quest.zoneOrSort(mision) or 0
    if zona > 0 then
        areas[ns.AreaPropia(zona)] = true
    end
    for _, ruta in ipairs(ns.RUTAS) do
        if RutaRevisada(ruta.zona) == ruta then
            for _, capitulo in ipairs(ruta.capitulos) do
                for _, linea in ipairs(capitulo) do
                    if linea[1] == mision then
                        areas[ruta.zona] = true
                        if capitulo.banda then
                            areas[capitulo.mazmorra] = true
                        end
                    end
                end
            end
        end
    end
    return areas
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
-- Título del capítulo del otro bando.
local function OtroBando(ruta, origen)
    for _, capitulo in ipairs(ruta.capitulos) do
        if capitulo.grupo == origen.grupo and capitulo.opcion ~= origen.opcion then
            return Texto(capitulo.titulo)
        end
    end
end

-- De los capítulos «a elegir» (dos bandos enfrentados) basta con uno. Devuelve la opción con más parte hecha, sumando
-- todas las zonas, y si el jugador ya ha empezado alguna. Sin empezar, la primera.
local function OpcionElegida(grupo, enRegistro)
    local opciones, orden = {}, {}
    for _, ruta in ipairs(ns.RUTAS) do
        for _, capitulo in ipairs(ruta.capitulos) do
            if capitulo.grupo == grupo then
                local opcion = opciones[capitulo.opcion]
                if not opcion then
                    opcion = { vistas = {}, total = 0, hechas = 0 }
                    opciones[capitulo.opcion] = opcion
                    orden[#orden + 1] = capitulo.opcion
                end
                for _, linea in ipairs(capitulo) do
                    local mision = linea[1]
                    if not opcion.vistas[mision] and EsMia(mision) then
                        opcion.vistas[mision] = true
                        opcion.total = opcion.total + 1
                        opcion.hechas = opcion.hechas + (Hecha(mision) and 1 or enRegistro[mision] and 0.5 or 0)
                    end
                end
            end
        end
    end
    local elegida, mejor = orden[1], 0
    for _, nombre in ipairs(orden) do
        local parte = opciones[nombre].hechas / math.max(opciones[nombre].total, 1)
        if parte > mejor then
            elegida, mejor = nombre, parte
        end
    end
    return elegida, mejor > 0
end

function ns.VistaDeLore(area, ocultas)
    local ruta = RutaRevisada(area) or RutaAutomatica(area)
    local Quest = ns.BD().Quest
    local enRegistro = ns.MisionesDelRegistro()
    local propias = { [ruta.zona] = true }
    for _, subzona in ipairs(ruta.subzonas or {}) do
        propias[subzona] = true -- el juego les da categoría propia, pero son parte de la zona
    end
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
    local contadas, reserva = {}, nil
    for _, origen in ipairs(ruta.capitulos) do
        local elegida, empezada
        if origen.grupo then
            elegida, empezada = OpcionElegida(origen.grupo, enRegistro)
        end
        local capitulo = {
            id = origen.id,
            titulo = origen.titulo and Texto(origen.titulo) or origen.nombre,
            apartado = origen.apartado,
            nivel = origen.nivel,
            -- Las sueltas no son la historia de la zona: llevan su cuenta, pero no suman ni hacen falta para el
            -- logro. Van las últimas; si la zona no tiene otra cosa, entonces sí. En una mazmorra cuentan siempre.
            -- Las bandas, tampoco: tienen su propio logro.
            aparte = origen.banda or origen.sueltas and vista.total > 0 or origen.grupo and origen.opcion ~= elegida,
            banda = origen.banda,
            otroBando = origen.grupo and OtroBando(ruta, origen),
            filas = {}, hechas = 0, total = 0,
        }
        local cerradas = 0
        for _, linea in ipairs(ns.BandaCerrada(origen.mazmorra) and {} or origen) do
            local mision, peso = linea[1], linea[2]
            -- Depende de una banda que aún no está abierta. Si el jugador la tiene, es que ya existe.
            local cerrada = ns.BandaCerrada(linea.banda) and not enRegistro[mision] and not Hecha(mision)
            if cerrada and EsMia(mision) and (peso == "principal" or peso == "secundaria") then
                cerradas = cerradas + 1
            end
            if ruta.automatica then
                peso = (Quest.requiredClasses(mision) or 0) ~= 0 and "clase"
                    or (Quest.specialFlags(mision) or 0) % 2 == 1 and "repetible" or nil
            end
            if EsMia(mision) and not cerrada and not (ruta.automatica and Imposible(mision)
                and not enRegistro[mision] and not Hecha(mision)) then
                local nivel, zona = Quest.questLevel(mision) or 0, Quest.zoneOrSort(mision) or 0
                local fila = {
                    id = mision,
                    peso = peso,
                    paso = linea.paso,
                    titulo = ns.NombreDeMision(mision),
                    nivel = nivel > 0 and nivel or UnitLevel("player"),
                    estado = Estado(mision, enRegistro, origen.apartado),
                    seguida = enRegistro[mision] and enRegistro[mision].seguida,
                    enlace = not (prestadas[area] and prestadas[area][mision]) and not origen.apartado and not propias[zona] and not propias[ns.AreaPropia(zona)]
                        and peso ~= "clase",
                    oculta = peso and ocultas[peso] or false,
                }
                for _, otra in pairs(Quest.exclusiveTo(mision) or {}) do
                    if EsMia(otra) and fila.estado.tipo ~= "hecha" and fila.estado.tipo ~= "cerrada" then
                        fila.alternativa = otra
                    end
                end
                -- Una banda lleva su propia cuenta: ahí valen también las que el juego archiva en otro sitio.
                fila.cuenta = not (origen.apartado or fila.enlace and not origen.banda or linea.sinConfirmar
                    or peso == "relleno" or peso == "repetible" or peso == "clase"
                    or ruta.automatica and NoSeExige(mision) or (Quest.specialFlags(mision) or 0) % 2 == 1
                    or fila.estado.tipo == "cerrada")
                for _, otra in pairs(Quest.exclusiveTo(mision) or {}) do
                    fila.cuenta = fila.cuenta and not contadas[otra] -- de dos incompatibles, cuenta una
                end
                if fila.cuenta then
                    contadas[mision] = true
                    local hecha = fila.estado.tipo == "hecha" and 1 or 0
                    capitulo.total, capitulo.hechas = capitulo.total + 1, capitulo.hechas + hecha
                    if capitulo.aparte then
                        fila.cuenta = false
                    else
                        vista.total, vista.hechas = vista.total + 1, vista.hechas + hecha
                        if peso == "principal" then
                            vista.totalPrincipales = vista.totalPrincipales + 1
                            vista.principales = vista.principales + hecha
                        end
                    end
                end
                capitulo.filas[#capitulo.filas + 1] = fila

                if not origen.apartado and not capitulo.aparte and not fila.oculta and peso ~= "relleno" and peso ~= "repetible"
                    and not vista.siguiente
                    and fila.estado.tipo ~= "hecha" then
                    local impedimento = Impedimento(fila, origen)
                    if impedimento == nil and origen.grupo and not empezada then
                        reserva = reserva or { fila, capitulo.id } -- el bando lo elige el jugador: solo si no queda otra cosa
                    elseif impedimento == nil then
                        vista.siguiente, vista.capituloSiguiente = fila, capitulo.id
                    elseif impedimento and (not vista.subir or impedimento < vista.subir) then
                        vista.subir, vista.alSubir = impedimento, fila
                    end
                end
            end
        end
        -- Si falta por abrir la mayor parte de la historia, el resumen contaría lo que aún no se puede jugar.
        capitulo.incompleto = cerradas > capitulo.total
        if #capitulo.filas > 0 then
            if not capitulo.apartado then
                vista.numCapitulos = vista.numCapitulos + 1
                capitulo.numero = vista.numCapitulos
                capitulo.terminado = capitulo.hechas == capitulo.total
                if vista.capituloSiguiente == capitulo.id then
                    vista.numeroActual = capitulo.numero
                elseif not capitulo.terminado and not capitulo.aparte then
                    vista.primeroPendiente = vista.primeroPendiente or capitulo.numero
                end
                if capitulo.terminado and capitulo.total > 0 and origen.resumen and not capitulo.incompleto then
                    capitulo.resumen = Texto(origen.resumen)
                end
                capitulo.conResumen = origen.resumen ~= nil
            end
            vista.capitulos[#vista.capitulos + 1] = capitulo
        end
    end
    if reserva and not vista.siguiente then
        vista.siguiente, vista.capituloSiguiente = reserva[1], reserva[2]
        for _, capitulo in ipairs(vista.capitulos) do
            if capitulo.id == reserva[2] then
                vista.numeroActual = capitulo.numero
            end
        end
    end
    vista.numeroActual = vista.numeroActual or vista.primeroPendiente or vista.numCapitulos
    return vista
end

-- ---------------------------------------------------------------------------
-- Quién da y quién recibe una misión
-- ---------------------------------------------------------------------------

local CERCA = 6       -- distancia, en centésimas de mapa, a la que dos apariciones son del mismo grupo
local MUESTRA = 200   -- con muchas apariciones basta con mirar unas cuantas
local busquedas = {}  -- [objeto .. ":" .. zona] = dónde buscarlo

-- El punto con más apariciones alrededor: el mejor sitio para empezar a buscar.
local function DondeHayMas(puntos)
    local salto = math.max(1, math.ceil(#puntos / MUESTRA))
    local mejor, mas = puntos[1], 0
    for i = 1, #puntos, salto do
        local cerca = 0
        for j = 1, #puntos, salto do
            local dx, dy = puntos[i][1] - puntos[j][1], puntos[i][2] - puntos[j][2]
            if dx * dx + dy * dy <= CERCA * CERCA then
                cerca = cerca + 1
            end
        end
        if cerca > mas then
            mejor, mas = puntos[i], cerca
        end
    end
    return mejor
end

-- De dónde sale un objeto: { como, nombres, mapa, x, y, mazmorra }. como: «DROP» (lo sueltan enemigos), «FOUND» (está en
-- algún sitio), «SOLD» (lo vende alguien) o «INSIDE» (sale de otro objeto). Nil si la base no lo sabe.
local function OrigenDeObjeto(item, preferida)
    local clave = item .. ":" .. (preferida or 0)
    if busquedas[clave] ~= nil then
        return busquedas[clave] or nil
    end
    local bd = ns.BD()
    local origen, puntos = nil, {}
    for _, fuente in ipairs({ { "DROP", "npcDrops", bd.Npc }, { "FOUND", "objectDrops", bd.Object },
        { "SOLD", "vendors", bd.Npc }, { "INSIDE", "itemDrops", bd.Item } }) do
        local vistos = {}
        for _, id in pairs(bd.Item[fuente[2]](item) or {}) do
            local nombre = fuente[3].name(id)
            if nombre then
                local apariciones = fuente[3].spawns and fuente[3].spawns(id) or {}
                origen = origen or { como = fuente[1], nombres = {} }
                -- Los de la zona a la vista, los primeros.
                if not vistos[nombre] then
                    vistos[nombre] = true
                    table.insert(origen.nombres, apariciones[preferida] and 1 or #origen.nombres + 1, nombre)
                end
                for area, lista in pairs(apariciones) do
                    puntos[area] = puntos[area] or {}
                    for _, punto in ipairs(lista) do
                        table.insert(puntos[area], punto)
                    end
                end
            end
        end
        if origen then
            break
        end
    end
    local area = preferida and puntos[preferida] and preferida
    if not area then
        for otra, lista in pairs(puntos) do
            if not area or #lista > #puntos[area] or #lista == #puntos[area] and otra < area then
                area = otra
            end
        end
    end
    if origen and area and #puntos[area] > 0 then
        origen.mapa, origen.x, origen.y = ns.PuntoDe({ [area] = { DondeHayMas(puntos[area]) } }, area)
        origen.mazmorra = ns.MazmorraDeArea(area)
    end
    busquedas[clave] = origen or false
    return origen
end

-- `de`: «startedBy» o «finishedBy». Devuelve { nombre, objeto, origen, mapa, x, y }: objeto si empieza con uno
-- que se encuentra, y origen, de dónde sale; sin mapa si no se sabe dónde está.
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
        persona.origen = OrigenDeObjeto(item, preferida)
        if persona.origen then
            persona.mapa, persona.x, persona.y = persona.origen.mapa, persona.origen.x, persona.origen.y
        end
    end
    if apariciones then
        persona.mapa, persona.x, persona.y = ns.PuntoDe(apariciones, preferida)
    end
    return persona
end

-- La narración guardada de una misión, con el nombre del personaje en su sitio. La pudo leer otro personaje: quien
-- la enseñe comprueba antes que este la haya hecho. Segundo valor: si hay algo que leer.
function ns.TextoDeMision(mision)
    local partes = {}
    for _, campo in ipairs({ "descripcion", "progreso", "final" }) do
        partes[campo] = ns.TextoGuardado(mision, campo)
    end
    return partes, next(partes) ~= nil
end
