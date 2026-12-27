-- Logros: el progreso de misiones de cada zona y mazmorra, y del mundo entero. Una zona se completa al hacer todas
-- las misiones que cuentan en ella; entonces se abre el resumen de su historia. También, los tesoros y secretos.
-- Los textos vienen de LogrosGenerados.lua; la ventana está en VentanaLogros.lua, y el aviso, en Aviso.lua.
local _, ns = ...
local L = ns.L

local BANDOS = { Alliance = "alianza", Horde = "horda" }

local progresos = {} -- [área] = { hechas, total, misiones = { [misión] = hecha } }

local function Bando()
    return BANDOS[UnitFactionGroup("player")]
end

-- ---------------------------------------------------------------------------
-- Zonas
-- ---------------------------------------------------------------------------

-- El resumen general de una zona o mazmorra: lo común y, si la historia cambia, lo del bando del jugador.
function ns.ResumenDeZona(area)
    local ficha = ns.RESUMENES[area]
    if not ficha then
        return nil
    end
    local texto, propio = ns.EnIdioma(ficha.comun), ficha[Bando()]
    if propio then
        texto = texto .. "\n\n" .. ns.EnIdioma(propio)
    end
    if ficha.conBanda and not ns.BandaCerrada(ficha.banda) then
        texto = texto .. "\n\n" .. ns.EnIdioma(ficha.conBanda)
    end
    return texto
end

-- Se vuelve a contar todo: ha cambiado alguna misión.
function ns.OlvidarProgreso()
    progresos = {}
end

-- ¿Está ya contada? Contar una zona tarda; la ventana las reparte en varios fotogramas.
function ns.ProgresoContado(area)
    return progresos[area] ~= nil
end

function ns.ProgresoDeZona(area)
    local progreso = progresos[area]
    if not progreso then
        local vista = ns.VistaDeLore(area, {})
        progreso = { hechas = vista.hechas, total = vista.total, misiones = {} }
        for _, capitulo in ipairs(vista.capitulos) do
            for _, fila in ipairs(capitulo.filas) do
                if fila.cuenta then
                    progreso.misiones[fila.id] = fila.estado.tipo == "hecha"
                end
            end
        end
        progresos[area] = progreso
        -- Una zona que ya estaba completa antes de instalar el addon: se apunta sin fecha.
        if progreso.total > 0 and progreso.hechas == progreso.total then
            LoreHolderCharDB.logros[area] = LoreHolderCharDB.logros[area] or true
        end
    end
    return progreso
end

-- Un logro conseguido no se pierde, aunque después el juego añada misiones a la zona. Segundo valor: la fecha.
function ns.LogroDeZona(area)
    local logro = LoreHolderCharDB.logros[area]
    return logro ~= nil, type(logro) == "string" and logro or nil
end

function ns.NombreDeLogro(area)
    return ns.MazmorraDeArea(area) and ns.NombreDeMazmorra(area) or C_Map.GetAreaInfo(area) or "?"
end

-- La categoría de la ventana en la que sale una zona. Si está en los dos continentes, la primera.
function ns.CategoriaDeZona(area)
    if ns.MazmorraDeArea(area) then
        return "mazmorras"
    end
    return ns.ContinenteDeZona(area) == "este" and "este" or "kalimdor"
end

-- Las zonas de una categoría: «kalimdor», «este» o «mazmorras».
function ns.ZonasDeCategoria(cual)
    if cual == "mazmorras" then
        return ns.MazmorrasDeLore()
    end
    local lista = {}
    for _, zona in ipairs(ns.ZonasDeLore()) do
        if ns.EnContinente(zona, cual) then
            lista[#lista + 1] = zona
        end
    end
    return lista
end

-- Suma de varias zonas. Una misión que cuenta en dos (la de una mazmorra incluida en una ruta) se suma una vez.
function ns.ProgresoTotal(zonas)
    local suma, vistas = { hechas = 0, total = 0, logros = 0, zonas = #zonas }, {}
    for _, zona in ipairs(zonas) do
        for mision, hecha in pairs(ns.ProgresoDeZona(zona.area).misiones) do
            if not vistas[mision] then
                vistas[mision] = true
                suma.total = suma.total + 1
                suma.hechas = suma.hechas + (hecha and 1 or 0)
            end
        end
        if ns.LogroDeZona(zona.area) then
            suma.logros = suma.logros + 1
        end
    end
    return suma
end

-- Al entregar una misión: ¿completa alguna zona?
function ns.RevisarLogros(mision)
    ns.OlvidarProgreso()
    for area in pairs(ns.AreasDeMision(mision)) do
        if not ns.LogroDeZona(area) then
            local progreso = ns.ProgresoDeZona(area)
            -- Tiene que contar en ella: una repetible no completa nada.
            if progreso.misiones[mision] ~= nil and ns.LogroDeZona(area) then
                LoreHolderCharDB.logros[area] = date("%Y-%m-%d")
                ns.Imprimir(L["LOGROS_DONE"]:format(ns.NombreDeLogro(area)) .. " " .. L["LOGROS_DONE_HINT"])
                ns.AvisarLogro(area)
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Tesoros y secretos
-- ---------------------------------------------------------------------------

ns.TIPOS_DE_TESORO = { "mascota", "montura", "juguete", "curiosidad", "secreto" }

-- La misión del tesoro que puede hacer este personaje; nil si no hay ninguna.
local function MisionDe(tesoro)
    for _, mision in ipairs(tesoro.misiones or {}) do
        if ns.BD().Quest.name(mision) and ns.EsMia(mision) then
            return mision
        end
    end
end

-- Los de un tipo que puede conseguir el personaje: { tesoro, mision, hecho }.
function ns.TesorosDeTipo(tipo)
    local lista = {}
    local clase, raza = select(2, UnitClass("player")), select(2, UnitRace("player"))
    for _, tesoro in ipairs(ns.TESOROS) do
        if tesoro.tipo == tipo and (not tesoro.faccion or tesoro.faccion == Bando())
            and (not tesoro.clase or tesoro.clase[clase]) and (not tesoro.raza or tesoro.raza[raza]) then
            local mision = MisionDe(tesoro)
            if mision or not tesoro.misiones then
                local hecho = false
                -- noBasta: la misión no da el objeto por sí sola (premio a elegir, reputación…)
                for _, una in ipairs(not tesoro.noBasta and tesoro.misiones or {}) do
                    hecho = hecho or ns.MisionHecha(una)
                end
                if not hecho and tesoro.objeto then
                    hecho = C_Item.GetItemCount(tesoro.objeto, true) > 0
                        or PlayerHasToy ~= nil and PlayerHasToy(tesoro.objeto)
                end
                lista[#lista + 1] = { tesoro = tesoro, mision = mision, hecho = hecho or false }
            end
        end
    end
    return lista
end

function ns.NombreDeTesoro(tesoro)
    return tesoro.objeto and C_Item.GetItemNameByID(tesoro.objeto) or ns.EnIdioma(tesoro.nombre)
end

-- Marca en el mapa por dónde seguir: quien da la misión que toca de su cadena o, si no hay, el sitio exacto.
function ns.MarcarTesoro(ficha)
    local tesoro, marcado = ficha.tesoro, false
    if ficha.mision and not ficha.hecho then
        local mision, estado = ns.PasoHacia(ficha.mision)
        if mision then
            marcado = ns.MarcarMision(mision, tesoro.zona, estado.lista and "finishedBy" or "startedBy")
        end
    end
    if not marcado and tesoro.punto then
        marcado = ns.MarcarPunto(ns.MapaExacto(tesoro.punto[1]), tesoro.punto[2], tesoro.punto[3])
    end
    if not marcado then
        ns.Imprimir(L["TREASURE_NO_PLACE"])
    end
end
