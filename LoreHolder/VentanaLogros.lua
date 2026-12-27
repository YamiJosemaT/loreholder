-- La ventana de logros. Usa las piezas gráficas de la ventana Legado del juego, pero es un marco propio: no toca
-- nada de Blizzard. Se abre con el icono del minimapa o con «/loreholder logros».
local _, ns = ...
local L = ns.L

local ANCHO, ALTO = 830, 575
local ANCHO_LISTA = 246      -- la columna de categorías
local ANCHO_TARJETA, ALTO_TARJETA = 516, 122
local ANCHO_TEXTO = 420
local MARGEN = 5             -- entre tarjetas
local PRESUPUESTO = 8        -- milisegundos por fotograma para contar zonas

local ICONO = "Interface\\Icons\\INV_Misc_Map_01"
local ICONOS = {
    kalimdor = "Interface\\Icons\\Achievement_Zone_Kalimdor_01",
    este = "Interface\\Icons\\Achievement_Zone_EasternKingdoms_01",
    mazmorras = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
    mascota = "Interface\\Icons\\INV_Box_PetCarrier_01",
    montura = "Interface\\Icons\\Ability_Mount_RidingHorse",
    juguete = "Interface\\Icons\\INV_Misc_Toy_10",
    curiosidad = "Interface\\Icons\\INV_Misc_Gem_Pearl_04",
    secreto = "Interface\\Icons\\INV_Misc_Key_14",
}
ns.ICONOS_DE_LOGROS = ICONOS
local CATEGORIAS = { "kalimdor", "este", "mazmorras" }

local ventana
local tarjetas, usadas = {}, 0
local altura = 0
local elegida = "mundo"      -- categoría a la vista
local abiertas = {}          -- [clave de tarjeta] = desplegada

-- ---------------------------------------------------------------------------
-- Piezas
-- ---------------------------------------------------------------------------

local function Textura(padre, capa, atlas, conTamano)
    local textura = padre:CreateTexture(nil, capa)
    textura:SetAtlas(atlas, conTamano)
    return textura
end

-- La barra de progreso de la ventana Legado.
local function CrearBarra(padre)
    local barra = CreateFrame("StatusBar", nil, padre)
    barra:SetHeight(13)
    barra:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    barra:GetStatusBarTexture():SetAtlas("Legacy-Progressbar-Fill")
    local fondo = Textura(barra, "BACKGROUND", "Legacy-Progressbar-BG")
    fondo:SetPoint("TOPLEFT")
    fondo:SetPoint("BOTTOMRIGHT", 0, -3)
    local borde = Textura(barra, "OVERLAY", "Legacy-Progressbar-Frame")
    borde:SetPoint("TOPLEFT", -8, 7)
    borde:SetPoint("BOTTOMRIGHT", 8, -10)
    barra.texto = barra:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    barra.texto:SetPoint("CENTER")
    return barra
end

local function Llenar(barra, hechas, total, texto)
    barra:SetMinMaxValues(0, math.max(total, 1))
    barra:SetValue(hechas)
    barra.texto:SetText(texto or ("%d / %d"):format(hechas, total))
end

local function AlPulsar(tarjeta, boton)
    local datos = tarjeta.datos
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    if boton == "LeftButton" and datos.largo then
        abiertas[datos.clave] = not abiertas[datos.clave] or nil
        ventana.sucio = true
    elseif datos.Accion then
        datos.Accion()
    end
end

local function Ayuda(tarjeta)
    local datos = tarjeta.datos
    GameTooltip:SetOwner(tarjeta, "ANCHOR_RIGHT", 24, 0)
    if datos.objeto then
        GameTooltip:SetItemByID(datos.objeto)
    else
        GameTooltip:SetText(datos.titulo)
    end
    if datos.largo then
        GameTooltip:AddLine(L[abiertas[datos.clave] and "LOGROS_TIP_CLOSE" or "LOGROS_TIP_OPEN"], 0.5, 0.5, 0.5, true)
    end
    if datos.Accion then
        GameTooltip:AddLine((datos.largo and L["LOGROS_RIGHT"] or L["LOGROS_LEFT"]):format(L[datos.ayuda]), 0.5, 0.5, 0.5, true)
    end
    GameTooltip:Show()
end

-- «2026-12-26», como se escribe en el idioma del juego.
local function Fecha(fecha)
    if fecha and GetLocale():sub(1, 2) == "es" then
        return (fecha:gsub("(%d+)-(%d+)-(%d+)", "%3/%2/%1"))
    end
    return fecha or ""
end

local function CrearTarjeta()
    local tarjeta = CreateFrame("Button", nil, ventana.contenido)
    tarjeta:SetSize(ANCHO_TARJETA, ALTO_TARJETA)
    tarjeta:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- Plegada, un fondo de una pieza; desplegada, tres que se repiten hacia abajo.
    tarjeta.fondo = Textura(tarjeta, "BACKGROUND", "Legacy-Challenge-Cards")
    tarjeta.fondo:SetAllPoints()
    tarjeta.medio = tarjeta:CreateTexture(nil, "BACKGROUND", nil, -1)
    tarjeta.medio:SetPoint("TOPLEFT", 0, -10)
    tarjeta.medio:SetPoint("BOTTOMRIGHT", 0, 10)
    tarjeta.arriba = tarjeta:CreateTexture(nil, "BACKGROUND")
    tarjeta.arriba:SetPoint("TOPLEFT")
    tarjeta.arriba:SetPoint("TOPRIGHT")
    tarjeta.abajo = tarjeta:CreateTexture(nil, "BACKGROUND")
    tarjeta.abajo:SetPoint("BOTTOMLEFT")
    tarjeta.abajo:SetPoint("BOTTOMRIGHT")

    -- Por debajo del icono: en la misma capa, unas veces lo tapaba y otras no.
    tarjeta.cinta = Textura(tarjeta, "BORDER", "Legacy-Challenge-Cards-Ribbon-Brown", true)
    tarjeta.cinta:SetPoint("TOPLEFT", 5, -4)
    tarjeta.cinta:SetPoint("TOPRIGHT", -80, -4)
    tarjeta.titulo = tarjeta:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    tarjeta.titulo:SetPoint("TOPLEFT", tarjeta.cinta, "TOPLEFT", 70, -18)
    tarjeta.titulo:SetWidth(330)
    tarjeta.titulo:SetJustifyH("LEFT")
    tarjeta.titulo:SetWordWrap(false)

    tarjeta.icono = tarjeta:CreateTexture(nil, "ARTWORK")
    tarjeta.icono:SetSize(50, 50)
    tarjeta.icono:SetPoint("TOPLEFT", 17, -23)
    local marco = Textura(tarjeta, "OVERLAY", "Legacy-Tree-Frame-icon-frame", true)
    marco:SetPoint("CENTER", tarjeta.icono)

    tarjeta.texto = tarjeta:CreateFontString(nil, "OVERLAY", "SystemFont_Shadow_Med1")
    tarjeta.texto:SetPoint("TOPLEFT", tarjeta.cinta, "BOTTOMLEFT", 72, -2)
    tarjeta.texto:SetWidth(ANCHO_TEXTO)
    tarjeta.texto:SetJustifyH("LEFT")
    tarjeta.texto:SetJustifyV("TOP")

    tarjeta.barra = CrearBarra(tarjeta)
    tarjeta.barra:SetPoint("BOTTOMLEFT", 80, 16)
    tarjeta.barra:SetPoint("BOTTOMRIGHT", -24, 16)

    tarjeta.marca = Textura(tarjeta, "OVERLAY", "worldquest-tracker-checkmark")
    tarjeta.marca:SetSize(20, 18)
    tarjeta.marca:SetPoint("TOPRIGHT", -14, -12)
    tarjeta.fecha = tarjeta:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tarjeta.fecha:SetPoint("TOPRIGHT", -12, -34)

    tarjeta:SetScript("OnClick", AlPulsar)
    tarjeta:SetScript("OnEnter", Ayuda)
    tarjeta:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return tarjeta
end

-- datos: clave, titulo, icono, texto, hecho, fecha, progreso = { hechas, total, texto }, largo (lo que se lee al
-- desplegarla), Accion (la del clic derecho, o la del izquierdo si no hay nada que leer) y ayuda (qué hace).
local function PonerTarjeta(datos)
    usadas = usadas + 1
    local tarjeta = tarjetas[usadas] or CrearTarjeta()
    tarjetas[usadas] = tarjeta
    tarjeta.datos = datos

    local abierta = datos.largo and abiertas[datos.clave] or false
    local apagada = datos.hecho and "" or "-Disable"
    tarjeta.fondo:SetAtlas("Legacy-Challenge-Cards" .. apagada)
    tarjeta.arriba:SetAtlas("Legacy-Challenge-Cards-tiled-top" .. apagada, true)
    tarjeta.medio:SetAtlas("Legacy-Challenge-Cards-tiled-vertical" .. apagada)
    tarjeta.medio:SetVertTile(true) -- SetAtlas lo quita
    tarjeta.abajo:SetAtlas("Legacy-Challenge-Cards-tiled-bottom" .. apagada, true)
    tarjeta.fondo:SetShown(not abierta)
    tarjeta.arriba:SetShown(abierta)
    tarjeta.medio:SetShown(abierta)
    tarjeta.abajo:SetShown(abierta)
    tarjeta.cinta:SetAtlas("Legacy-Challenge-Cards-Ribbon-Brown" .. apagada)

    tarjeta.titulo:SetText(datos.titulo)
    tarjeta.icono:SetTexture(datos.icono)
    tarjeta.icono:SetDesaturated(not datos.hecho and not datos.enColor)
    tarjeta.texto:SetText(abierta and datos.largo or datos.texto)
    local color = (datos.hecho or abierta) and HIGHLIGHT_FONT_COLOR or GRAY_FONT_COLOR
    if datos.enColor then
        color = HIGHLIGHT_FONT_COLOR
    end
    tarjeta.titulo:SetTextColor(color.r, color.g, color.b)
    tarjeta.texto:SetTextColor(color.r, color.g, color.b)
    tarjeta.marca:SetShown(datos.hecho or false)
    tarjeta.fecha:SetText(Fecha(datos.fecha))
    tarjeta.barra:SetShown(datos.progreso ~= nil)
    if datos.progreso then
        Llenar(tarjeta.barra, unpack(datos.progreso))
    end

    -- Plegada mide siempre lo mismo, salvo que su texto no quepa.
    local alto = 50 + tarjeta.texto:GetStringHeight() + (datos.progreso and 40 or 20)
    alto = math.max(ALTO_TARJETA, alto)
    tarjeta:SetHeight(alto)
    tarjeta:ClearAllPoints()
    tarjeta:SetPoint("TOPLEFT", 0, -altura)
    tarjeta:Show()
    altura = altura + alto + MARGEN
end

-- ---------------------------------------------------------------------------
-- Páginas
-- ---------------------------------------------------------------------------

local function PintarZonas(cual)
    for _, zona in ipairs(ns.ZonasDeCategoria(cual)) do
        local progreso = ns.ProgresoDeZona(zona.area)
        local hecho, fecha = ns.LogroDeZona(zona.area)
        local resumen = ns.ResumenDeZona(zona.area)
        if progreso.total > 0 or hecho then
            local texto = L["LOGROS_LOCKED"]
            if hecho then
                texto = L[resumen and "LOGROS_READ" or "LOGROS_NO_SUMMARY"]
            elseif not resumen then
                texto = L["LOGROS_PENDING"]
            end
            PonerTarjeta({
                clave = zona.area,
                titulo = zona.nombre,
                icono = ICONOS[cual],
                texto = texto,
                largo = hecho and resumen or nil,
                hecho = hecho,
                fecha = fecha,
                progreso = { progreso.hechas, progreso.total },
                ayuda = "LOGROS_TIP_ZONE",
                Accion = function()
                    ns.VerZonaEnLore(zona.area)
                end,
            })
        end
    end
end

local function PintarMundo()
    for _, cual in ipairs(CATEGORIAS) do
        local suma = ns.ProgresoTotal(ns.ZonasDeCategoria(cual))
        PonerTarjeta({
            clave = cual,
            titulo = L["LORE_MENU_" .. cual],
            icono = ICONOS[cual],
            texto = L[cual == "mazmorras" and "LOGROS_SUM_DUNGEONS" or "LOGROS_SUM_ZONES"]:format(suma.logros, suma.zonas),
            hecho = suma.zonas > 0 and suma.logros == suma.zonas,
            enColor = true,
            progreso = { suma.hechas, suma.total },
            ayuda = "LOGROS_TIP_CATEGORY",
            Accion = function()
                ns.AbrirLogros(cual)
            end,
        })
    end
end

-- Lo que falta para conseguir un tesoro con misión.
local function PasoDeTesoro(ficha)
    local mision, estado = ns.PasoHacia(ficha.mision)
    if not mision then
        return nil
    end
    local texto = L[estado.tipo == "registro" and "TREASURE_HELD" or "TREASURE_NEXT"]:format(ns.NombreDeMision(mision))
    if estado.nivel then
        texto = texto .. " " .. L["TREASURE_LEVEL"]:format(estado.nivel)
    end
    return texto
end

local function PintarTesoros(tipo)
    local lista = ns.TesorosDeTipo(tipo)
    if #lista == 0 then
        return PonerTarjeta({ clave = tipo, titulo = L["TREASURE_" .. tipo], icono = ICONOS[tipo], texto = L["TREASURE_NONE"] })
    end
    for _, ficha in ipairs(lista) do
        local tesoro = ficha.tesoro
        local lineas = { ns.EnIdioma(tesoro.nota) }
        local lugar = tesoro.zona and (C_Map.GetAreaInfo(tesoro.zona) or nil)
        if lugar then
            lineas[#lineas + 1] = "|cffffd100" .. L["TREASURE_WHERE"]:format(lugar) .. "|r"
        end
        if ficha.mision and not ficha.hecho then
            lineas[#lineas + 1] = PasoDeTesoro(ficha)
        end
        local texto, largo = table.concat(lineas, "\n"), nil
        if tesoro.pasos then
            local pasos = { texto, "" }
            for numero, paso in ipairs(tesoro.pasos) do
                pasos[#pasos + 1] = numero .. ". " .. ns.EnIdioma(paso)
            end
            largo = table.concat(pasos, "\n")
        end
        PonerTarjeta({
            clave = tesoro.id,
            titulo = ns.NombreDeTesoro(tesoro),
            icono = tesoro.objeto and C_Item.GetItemIconByID(tesoro.objeto) or ICONOS[tipo],
            texto = texto,
            largo = largo,
            hecho = ficha.hecho,
            enColor = true,
            objeto = tesoro.objeto,
            ayuda = "TREASURE_MARK",
            Accion = (tesoro.punto or ficha.mision and not ficha.hecho) and function()
                ns.MarcarTesoro(ficha)
            end or nil,
        })
    end
end

-- ---------------------------------------------------------------------------
-- La columna de categorías
-- ---------------------------------------------------------------------------

local function CrearCategoria(cual, texto, y)
    local boton = CreateFrame("Button", nil, ventana.pagina)
    boton:SetSize(ANCHO_LISTA - 16, 26)
    boton:SetPoint("TOPLEFT", 12, y)
    boton.fondo = Textura(boton, "BACKGROUND", "Legacy-Challenge-Left-Sub-Tab")
    boton.fondo:SetAllPoints()
    -- No va en la capa HIGHLIGHT: el juego la dibuja encima de todo y este fondo, opaco, taparía el texto.
    boton.brillo = Textura(boton, "BORDER", "Legacy-Challenge-Left-Sub-Tab-selected")
    boton.brillo:SetAllPoints()
    boton.brillo:Hide()
    boton:SetScript("OnEnter", function()
        boton.brillo:Show()
    end)
    boton:SetScript("OnLeave", function()
        boton.brillo:Hide()
    end)
    boton.texto = boton:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    boton.texto:SetPoint("LEFT", 12, 1)
    boton.texto:SetText(texto)
    boton.cuenta = boton:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    boton.cuenta:SetPoint("RIGHT", -12, 1)
    boton:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.AbrirLogros(cual)
    end)
    ventana.categorias[cual] = boton
end

local function CrearRotulo(texto, y)
    local rotulo = ventana.pagina:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    rotulo:SetPoint("TOPLEFT", 16, y)
    rotulo:SetText(texto)
end

local function PintarCategorias(total)
    for cual, boton in pairs(ventana.categorias) do
        local mia = cual == elegida
        boton.fondo:SetAtlas("Legacy-Challenge-Left-Sub-Tab" .. (mia and "-selected" or ""))
        local color = mia and HIGHLIGHT_FONT_COLOR or NORMAL_FONT_COLOR
        boton.texto:SetTextColor(color.r, color.g, color.b)
        local hechos, cuantos = 0, 0
        if cual == "mundo" then
            hechos, cuantos = total.logros, total.zonas
        elseif tContains(CATEGORIAS, cual) then
            for _, zona in ipairs(ns.ZonasDeCategoria(cual)) do
                cuantos = cuantos + 1
                hechos = hechos + (ns.LogroDeZona(zona.area) and 1 or 0)
            end
        else
            for _, ficha in ipairs(ns.TesorosDeTipo(cual)) do
                cuantos = cuantos + 1
                hechos = hechos + (ficha.hecho and 1 or 0)
            end
        end
        boton.cuenta:SetText(("%d/%d"):format(hechos, cuantos))
    end
end

-- ---------------------------------------------------------------------------
-- Pintar
-- ---------------------------------------------------------------------------

local function TodasLasZonas()
    local todas, puestas = {}, {} -- una zona puede estar en los dos continentes
    for _, cual in ipairs(CATEGORIAS) do
        for _, zona in ipairs(ns.ZonasDeCategoria(cual)) do
            if not puestas[zona.area] then
                puestas[zona.area] = true
                todas[#todas + 1] = zona
            end
        end
    end
    return todas
end

-- Cuenta las zonas que faltan sin parar el juego. Devuelve si ya están todas.
local function Contar()
    if not ventana.zonas then
        ventana.zonas = TodasLasZonas()
        return false
    end
    local inicio, contadas = debugprofilestop(), 0
    for _, zona in ipairs(ventana.zonas) do
        if not ns.ProgresoContado(zona.area) then
            if debugprofilestop() - inicio > PRESUPUESTO then
                Llenar(ventana.barra, contadas, #ventana.zonas, L["LOGROS_COUNTING"])
                return false
            end
            ns.ProgresoDeZona(zona.area)
        end
        contadas = contadas + 1
    end
    return true
end

local function Pintar()
    ventana.sucio = false
    usadas, altura = 0, 0
    local total = ns.ProgresoTotal(ventana.zonas)
    Llenar(ventana.barra, total.hechas, total.total, L["LOGROS_WORLD"]:format(total.hechas, total.total))
    PintarCategorias(total)
    if elegida == "mundo" then
        PintarMundo()
    elseif tContains(CATEGORIAS, elegida) then
        PintarZonas(elegida)
    else
        PintarTesoros(elegida)
    end
    for indice = usadas + 1, #tarjetas do
        tarjetas[indice]:Hide()
    end
    ventana.contenido:SetHeight(math.max(altura, 10))
end

local function CrearVentana()
    ventana = CreateFrame("Frame", "LoreHolderLogros", UIParent, "PortraitFrameTemplate")
    ventana:Hide()
    ventana:SetSize(ANCHO, ALTO)
    ventana:SetPoint("CENTER")
    ventana:SetToplevel(true)
    ventana:SetClampedToScreen(true)
    ventana:EnableMouse(true)
    ventana:SetMovable(true)
    ventana:RegisterForDrag("LeftButton")
    ventana:SetScript("OnDragStart", ventana.StartMoving)
    ventana:SetScript("OnDragStop", ventana.StopMovingOrSizing)
    ventana:SetTitle(L["LOGROS_TITLE"])
    ventana:SetPortraitToAsset(ICONO)
    tinsert(UISpecialFrames, "LoreHolderLogros") -- se cierra con Escape

    local pagina = CreateFrame("Frame", nil, ventana)
    pagina:SetAllPoints()
    ventana.pagina = pagina
    local fondo = Textura(pagina, "BACKGROUND", "Legacy-Challenge-BG")
    fondo:SetPoint("TOPLEFT", 1, -10) -- como en el juego: la línea de la cabecera va dibujada en él
    fondo:SetPoint("BOTTOMRIGHT", -2, 4)
    local separador = Textura(pagina, "ARTWORK", "Legacy-Tree-Frame-divider-Vertical")
    separador:SetSize(12, ALTO - 78)
    separador:SetPoint("TOPLEFT", ANCHO_LISTA + 4, -74)

    ventana.barra = CrearBarra(pagina)
    ventana.barra:SetPoint("TOPLEFT", 90, -40)
    ventana.barra:SetPoint("TOPRIGHT", -40, -40)

    ventana.categorias = {}
    local y = -88
    CrearRotulo(L["LOGROS_PROGRESS"], y)
    y = y - 22
    CrearCategoria("mundo", L["LOGROS_ALL"], y)
    for _, cual in ipairs(CATEGORIAS) do
        y = y - 28
        CrearCategoria(cual, L["LORE_MENU_" .. cual], y)
    end
    y = y - 44
    CrearRotulo(L["LOGROS_TREASURES"], y)
    y = y + 6
    for _, tipo in ipairs(ns.TIPOS_DE_TESORO) do
        y = y - 28
        CrearCategoria(tipo, L["TREASURE_" .. tipo], y)
    end

    local lista = CreateFrame("ScrollFrame", nil, pagina, "ScrollFrameTemplate")
    lista:SetPoint("TOPLEFT", ANCHO_LISTA + 18, -82)
    lista:SetPoint("BOTTOMRIGHT", -44, 10)
    lista.ScrollBar:ClearAllPoints()
    lista.ScrollBar:SetPoint("TOPLEFT", lista, "TOPRIGHT", 12, -4)
    lista.ScrollBar:SetPoint("BOTTOMLEFT", lista, "BOTTOMRIGHT", 12, 4)
    if lista.ScrollBar.SetHideIfUnscrollable then
        lista.ScrollBar:SetHideIfUnscrollable(true)
    end
    ventana.lista = lista
    ventana.contenido = CreateFrame("Frame", nil, lista)
    ventana.contenido:SetSize(ANCHO_TARJETA, 10)
    lista:SetScrollChild(ventana.contenido)

    ventana:SetScript("OnShow", function(self)
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
        self.zonas = nil
        ns.OlvidarProgreso()
        self.sucio = true
    end)
    ventana:SetScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
    end)
    ventana:SetScript("OnUpdate", function(self)
        if self.sucio and Contar() then
            Pintar()
        end
    end)
end

function ns.RefrescarLogros()
    if ventana then
        ventana.sucio = true
    end
end

-- Abre la ventana en una categoría (o donde se dejó).
function ns.AbrirLogros(cual)
    local _, motivo = ns.BD()
    if motivo then
        return ns.Imprimir(L["NO_DB"]:format("QuestieDB"))
    end
    if not ventana then
        CrearVentana()
    end
    if cual and cual ~= elegida then
        elegida = cual
        ventana.lista:SetVerticalScroll(0)
    end
    ventana.sucio = true
    ventana:Show()
end

function ns.AlternarLogros()
    if ventana and ventana:IsShown() then
        ventana:Hide()
    else
        ns.AbrirLogros()
    end
end
