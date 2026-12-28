-- Adaptar: pone las rutas al día con el QuestieDB instalado, que es quien manda. Las rutas de RutasGeneradas.lua se
-- escribieron con una versión de su base; si después cambia misiones de zona, añade o quita alguna, aquí se
-- reorganizan solas, sin tener que publicar otra versión del addon:
--   una misión que cambia de zona   cuenta en la nueva y queda como enlace en la antigua
--   casi todo un capítulo           se muda entero, con su resumen
--   una misión nueva                sale en su zona, sin exigirse para el logro: nadie la ha revisado
--   una que desaparece              deja de salir
--   de clase o repetible            lo que diga la base
-- `fuera` marca las que ya eran de otra zona al escribir la ruta (enlaces puestos a propósito): esas no se mueven.
local _, ns = ...
local L = ns.L

local FACCIONES = { Alliance = "alianza", Horde = "horda" }

local adaptadas -- { origen = ns.RUTAS, faccion, rutas }: se hace una vez por sesión

local function Area(mision)
    local zona = ns.BD().Quest.zoneOrSort(mision) or 0
    return zona > 0 and ns.AreaPropia(zona) or zona, zona
end

local function Copiar(tabla)
    local copia = {}
    for clave, valor in pairs(tabla) do
        copia[clave] = valor
    end
    return copia
end

-- Zonas que abarca una ruta: la suya, sus subzonas y sus mazmorras.
local function Zonas(ruta)
    local zonas = { [ruta.zona] = true }
    for _, subzona in ipairs(ruta.subzonas or {}) do
        zonas[subzona] = true
    end
    for _, capitulo in ipairs(ruta.capitulos) do
        if capitulo.mazmorra then
            zonas[capitulo.mazmorra] = true
        end
    end
    return zonas
end

-- La línea con su etiqueta al día. Si la base dice ahora que cualquiera puede hacerla, no se sabe qué importancia
-- tiene: opcional y sin exigirse.
local function PonerAlDia(linea, apartado)
    linea = Copiar(linea)
    if apartado then
        return linea
    end
    local Quest = ns.BD().Quest
    local peso, base = linea[2], nil
    if (Quest.requiredClasses(linea[1]) or 0) ~= 0 then
        base = "clase"
    elseif (Quest.specialFlags(linea[1]) or 0) % 2 == 1 then
        base = "repetible"
    end
    if base then
        linea[2] = base
    elseif peso == "clase" or peso == "repetible" then
        linea[2], linea.sinConfirmar = "opcional", true
    end
    return linea
end

-- ¿Van seguidas en alguna cadena? 1: `otra` va antes que `mision`; 2: va después.
local function Relacion(mision, otra)
    local siguientes = ns.Siguientes()
    if siguientes[otra] and siguientes[otra][mision] then
        return 1
    elseif siguientes[mision] and siguientes[mision][otra] then
        return 2
    end
end

local function DeLaHistoria(capitulo)
    return not (capitulo.apartado or capitulo.banda or capitulo.sueltas)
end

-- Mete un capítulo mudado tras el que más tiene que ver con él; si ninguno, al final de la historia.
local function MeterCapitulo(ruta, capitulo, repetidas)
    local sitio, mejor
    for i, otro in ipairs(ruta.capitulos) do
        if DeLaHistoria(otro) then
            local comunes = 0
            for _, linea in ipairs(otro) do
                comunes = comunes + (repetidas[linea[1]] and 1 or 0)
                for _, mia in ipairs(capitulo) do
                    comunes = comunes + (Relacion(mia[1], linea[1]) and 1 or 0)
                end
            end
            if not mejor or comunes >= mejor and (comunes > 0 or mejor == 0) then
                sitio, mejor = i, comunes
            end
        end
    end
    table.insert(ruta.capitulos, (sitio or 0) + 1, capitulo)
end

local function CapituloExtra(ruta, cual, nombre, sueltas)
    local id = ruta.id .. cual
    for _, capitulo in ipairs(ruta.capitulos) do
        if capitulo.id == id then
            return capitulo
        end
    end
    local capitulo = { id = id, nombre = L[nombre], sueltas = sueltas }
    local sitio = #ruta.capitulos + 1
    while sitio > 1 and (ruta.capitulos[sitio - 1].apartado or not sueltas and ruta.capitulos[sitio - 1].sueltas) do
        sitio = sitio - 1
    end
    table.insert(ruta.capitulos, sitio, capitulo)
    return capitulo
end

-- Mete una misión en su ruta: en el capítulo de su mazmorra, junto a la que va antes o después o, si no hay, aparte.
local function MeterMision(ruta, linea, area)
    local capituloElegido, sitio
    for _, capitulo in ipairs(ruta.capitulos) do
        if capitulo.mazmorra == area then
            capituloElegido, sitio = capitulo, #capitulo + 1
        end
    end
    for _, capitulo in ipairs(ruta.capitulos) do
        if DeLaHistoria(capitulo) and (not capituloElegido or capitulo == capituloElegido) and not linea.deApartado then
            local antes, despues
            for i, otra in ipairs(capitulo) do
                local relacion = Relacion(linea[1], otra[1])
                antes = relacion == 1 and i or antes
                despues = despues or relacion == 2 and i or nil
            end
            if antes or despues then
                capituloElegido, sitio = capitulo, antes and antes + 1 or despues
                break
            end
        end
    end
    if capituloElegido then
        linea.sinConfirmar = linea.sinConfirmar or linea.nueva
        return table.insert(capituloElegido, sitio, linea)
    end
    local aparte = linea.nueva or linea.deApartado
    local capitulo = CapituloExtra(ruta, aparte and "-nuevas" or "-llegadas", aparte and "LORE_LOOSE" or "LORE_MOVED", aparte)
    capitulo[#capitulo + 1] = linea
end

local function Adaptar(faccion)
    local Quest = ns.BD().Quest
    local rutas, mias, casa, reglas = {}, {}, {}, {}
    for _, original in ipairs(ns.RUTAS) do
        local ruta = original
        if original.faccion == faccion then
            ruta = Copiar(original)
            ruta.capitulos = {}
            for i, capitulo in ipairs(original.capitulos) do
                local copia = {}
                for clave, valor in pairs(capitulo) do
                    if type(clave) ~= "number" then
                        copia[clave] = valor
                    end
                end
                for _, linea in ipairs(capitulo) do
                    if Quest.name(linea[1]) then
                        copia[#copia + 1] = PonerAlDia(linea, capitulo.apartado)
                    end
                end
                ruta.capitulos[i] = copia
            end
            mias[#mias + 1] = ruta
            local zonas = Zonas(ruta)
            for zona in pairs(zonas) do
                casa[zona] = casa[zona] or ruta
            end
            reglas[ruta] = zonas
        end
        rutas[#rutas + 1] = ruta
    end

    -- La ficha de cada misión en la ruta que la revisó, para conservar su etiqueta si se muda.
    local revisadas = {}
    for _, ruta in ipairs(mias) do
        for _, capitulo in ipairs(ruta.capitulos) do
            for _, linea in ipairs(capitulo) do
                if not linea.fuera or not revisadas[linea[1]] then
                    revisadas[linea[1]] = { linea = linea, apartado = capitulo.apartado }
                end
            end
        end
    end

    -- Capítulos que se mudan enteros: más de la mitad de lo que era de esta zona es ahora de otra con ruta.
    local mudanzas = {}
    for _, ruta in ipairs(mias) do
        for i = #ruta.capitulos, 1, -1 do
            local capitulo = ruta.capitulos[i]
            if DeLaHistoria(capitulo) and not capitulo.mazmorra and not capitulo.grupo then
                local suyas, idas = 0, {}
                for _, linea in ipairs(capitulo) do
                    if not linea.fuera then
                        suyas = suyas + 1
                        local area, zona = Area(linea[1])
                        local destino = not reglas[ruta][area] and not reglas[ruta][zona] and casa[area]
                        if destino then
                            idas[destino] = (idas[destino] or 0) + 1
                        end
                    end
                end
                for destino, cuantas in pairs(idas) do
                    if cuantas * 2 > suyas then
                        table.remove(ruta.capitulos, i)
                        table.insert(mudanzas, 1, { destino, capitulo })
                    end
                end
            end
        end
    end
    for _, mudanza in ipairs(mudanzas) do
        local ruta, capitulo = mudanza[1], mudanza[2]
        local estan, repetidas = {}, {}
        for _, otro in ipairs(ruta.capitulos) do
            for _, linea in ipairs(otro) do
                estan[linea[1]] = true
            end
        end
        for i = #capitulo, 1, -1 do
            if estan[capitulo[i][1]] then
                repetidas[capitulo[i][1]] = true
                table.remove(capitulo, i)
            end
        end
        if #capitulo > 0 then
            MeterCapitulo(ruta, capitulo, repetidas)
        end
    end

    -- Las que faltan en la ruta de su zona: han cambiado de zona o son nuevas.
    local estan = {}
    for _, ruta in ipairs(mias) do
        estan[ruta] = {}
        for _, mision in ipairs(ruta.excluidas or {}) do
            estan[ruta][mision] = true
        end
        for _, capitulo in ipairs(ruta.capitulos) do
            for _, linea in ipairs(capitulo) do
                estan[ruta][linea[1]] = true
            end
        end
    end
    local faltan = {}
    for area, misiones in pairs(ns.MisionesPorZona()) do
        local ruta = casa[area]
        for _, mision in ipairs(ruta and misiones or {}) do
            if not estan[ruta][mision] and Area(mision) == area and Quest.name(mision) and ns.EsDeFaccion(mision) then
                estan[ruta][mision] = true
                faltan[#faltan + 1] = { ruta = ruta, area = area, mision = mision, nivel = Quest.requiredLevel(mision) or 0 }
            end
        end
    end
    table.sort(faltan, function(a, b)
        if a.nivel ~= b.nivel then
            return a.nivel < b.nivel
        end
        return a.mision < b.mision
    end)
    for _, falta in ipairs(faltan) do
        local antes = revisadas[falta.mision]
        local linea
        if antes then
            linea = PonerAlDia(antes.linea, false)
            linea.paso, linea.fuera, linea.deApartado = nil, nil, antes.apartado
        else
            linea = PonerAlDia({ falta.mision, "opcional", nueva = true })
        end
        MeterMision(falta.ruta, linea, falta.area)
    end
    return rutas
end

-- Las rutas, al día. Las de la otra facción, como están escritas.
function ns.Rutas()
    local faccion = FACCIONES[UnitFactionGroup("player")]
    if not adaptadas or adaptadas.origen ~= ns.RUTAS or adaptadas.faccion ~= faccion then
        adaptadas = { origen = ns.RUTAS, faccion = faccion, rutas = Adaptar(faccion) }
    end
    return adaptadas.rutas
end
