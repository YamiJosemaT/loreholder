-- Botones: tres iconos en la cabecera del rastreador de objetivos.
--
-- El marco es propio (hijo de UIParent) y solo se ancla al rastreador: no se modifica nada de
-- Blizzard ni de Questie. Hay tres situaciones:
--   «blizzard»  el rastreador del juego está a la vista: iconos en su cabecera, junto al botón de
--               minimizar.
--   «questie»   está a la vista el panel de Questie: barra propia encima de él.
--   «suelto»    no hay ninguno (el del juego se esconde si no sigues nada): barra propia en el
--               último sitio donde estuvo la cabecera, para poder volver a elegir.
local _, ns = ...
local L = ns.L

local LADO, HUECO = 20, 4
local ANCHO_BARRA, ALTO_BARRA = 260, 32 -- como la cabecera de Blizzard
local ALTO_MENU = 400

local barra, estado

-- ---------------------------------------------------------------------------
-- Menús
-- ---------------------------------------------------------------------------

local function ConNumero(nombre, cantidad)
    return ("%s |cff999999(%d)|r"):format(nombre, cantidad)
end

local function Vacio(raiz)
    raiz:CreateButton(L["NONE"]):SetEnabled(false)
end

local function MenuRegistro(_, raiz)
    raiz:SetScrollMode(ALTO_MENU)
    raiz:CreateTitle(L["MENU_LOG"])
    local grupos = ns.ReglaRegistro((ns.LeerRegistro()))
    for _, grupo in ipairs(grupos) do
        raiz:CreateButton(ConNumero(grupo.nombre, #grupo.misiones), function()
            ns.SeguirCategoria(grupo.nombre)
        end)
    end
    if #grupos == 0 then
        Vacio(raiz)
    end
end

local function MenuMazmorra(_, raiz)
    raiz:SetScrollMode(ALTO_MENU)
    raiz:CreateTitle(L["MENU_DUNGEON"])
    local grupos = ns.ReglaMazmorras((ns.LeerRegistro()))
    for _, grupo in ipairs(grupos) do
        raiz:CreateButton(ConNumero(grupo.nombre, #grupo.fichas), function()
            ns.SeguirMazmorra(grupo.area)
        end)
    end
    if #grupos == 0 then
        Vacio(raiz)
    end
end

-- Título y tres opciones: automático, preguntar o nada.
local function ElegirModo(raiz, titulo, clave)
    raiz:CreateTitle(titulo)
    for _, modo in ipairs(ns.MODOS) do
        raiz:CreateRadio(L["MODE_" .. modo], function()
            return LoreHolderDB[clave] == modo
        end, function()
            LoreHolderDB[clave] = modo
        end)
    end
end

local function MenuOpciones(_, raiz)
    raiz:CreateTitle("LoreHolder")
    raiz:CreateButton(L["MENU_PREVIOUS"], ns.SeguirAnterior):SetEnabled(LoreHolderCharDB.anterior ~= nil)
    raiz:CreateDivider()
    ElegirModo(raiz, L["ON_ZONE"], "modoZona")
    ElegirModo(raiz, L["ON_DUNGEON"], "modoMazmorra")
    raiz:CreateTitle(L["ORDER"])
    for _, orden in ipairs(ns.ORDENES) do
        raiz:CreateRadio(L["ORDER_" .. orden], function()
            return LoreHolderDB.orden == orden
        end, function()
            ns.CambiarOrden(orden)
        end)
    end
    raiz:CreateDivider()
    raiz:CreateCheckbox(L["MENU_ENTRANCES"], function()
        return LoreHolderDB.mazmorrasEnZona
    end, function()
        LoreHolderDB.mazmorrasEnZona = not LoreHolderDB.mazmorrasEnZona
    end)
    raiz:CreateButton(L["MENU_OPTIONS"], ns.AbrirOpciones)
end

local function AbrirMenu(boton, menu)
    GameTooltip:Hide()
    if ns.Preparado() then
        MenuUtil.CreateContextMenu(boton, menu)
    end
end

-- ---------------------------------------------------------------------------
-- Marcos
-- ---------------------------------------------------------------------------

-- Cuadrados, con borde dorado y que llenen todo el cuadro.
local BOTONES = {
    { clave = "ZONE", icono = "Interface\\Icons\\INV_Misc_Map_01", Pulsar = function()
        ns.SeguirZonaActual()
    end },
    { clave = "LOG", icono = "Interface\\Icons\\Achievement_Zone_Mulgore_01", Pulsar = function(boton)
        AbrirMenu(boton, MenuRegistro)
    end },
    { clave = "DUNGEON", icono = "Interface\\Icons\\INV_Misc_Head_Dragon_01", Pulsar = function(boton)
        AbrirMenu(boton, MenuMazmorra)
    end },
}

local function CrearBoton(datos)
    local boton = CreateFrame("Button", nil, barra)
    boton:SetSize(LADO, LADO)
    boton:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local icono = boton:CreateTexture(nil, "ARTWORK")
    icono:SetAllPoints()
    icono:SetTexture(datos.icono)
    icono:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- Borde dorado, como el de los objetos en las ventanas del juego.
    local borde = boton:CreateTexture(nil, "OVERLAY")
    borde:SetPoint("TOPLEFT", -1, 1)
    borde:SetPoint("BOTTOMRIGHT", 1, -1)
    borde:SetTexture("Interface\\Common\\WhiteIconFrame")
    borde:SetVertexColor(0.85, 0.65, 0.25)

    boton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    boton:SetScript("OnMouseDown", function()
        icono:SetVertexColor(0.6, 0.6, 0.6)
    end)
    boton:SetScript("OnMouseUp", function()
        icono:SetVertexColor(1, 1, 1)
    end)
    boton:SetScript("OnClick", function(self, raton)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if raton == "RightButton" then
            AbrirMenu(self, MenuOpciones)
        else
            datos.Pulsar(self)
        end
    end)
    boton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["BUTTON_" .. datos.clave], 1, 1, 1)
        GameTooltip:AddLine(L["BUTTON_" .. datos.clave .. "_TIP"], nil, nil, nil, true)
        GameTooltip:AddLine(L["BUTTON_RIGHT"], 0.5, 0.5, 0.5, true)
        GameTooltip:Show()
    end)
    boton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return boton
end

-- ---------------------------------------------------------------------------
-- Colocación
-- ---------------------------------------------------------------------------

local function Cabecera()
    return ObjectiveTrackerFrame and ObjectiveTrackerFrame.Header
end

local function Situacion()
    local cabecera = Cabecera()
    if cabecera and cabecera:IsVisible() and ObjectiveTrackerFrame:GetAlpha() > 0 then
        return "blizzard"
    end
    local panel = _G.Questie_BaseFrame
    if panel and panel:IsVisible() then
        return "questie"
    end
    return "suelto"
end

-- Recuerda dónde está la cabecera del juego (en unidades de UIParent, desde abajo a la izquierda).
local function RecordarSitio()
    local cabecera = Cabecera()
    local derecha, arriba = cabecera:GetRight(), cabecera:GetTop()
    if derecha and arriba then
        local escala = cabecera:GetEffectiveScale() / UIParent:GetEffectiveScale()
        LoreHolderCharDB.sitio = { derecha * escala, arriba * escala }
    end
end

-- La pregunta de Cambios.lua cubre la cabecera (o la barra propia) justo en su sitio.
function ns.AnclarAviso(aviso)
    local encima = estado == "blizzard" and Cabecera() or barra
    aviso:ClearAllPoints()
    aviso:SetScale(encima:GetEffectiveScale() / UIParent:GetEffectiveScale())
    aviso:SetFrameStrata(encima:GetFrameStrata())
    aviso:SetFrameLevel(encima:GetFrameLevel() + 30)
    aviso:SetPoint("RIGHT", encima, "RIGHT", 0, 0)
end

function ns.ColocarBotones()
    if not barra then
        return
    end
    local nuevo = Situacion()
    if nuevo == "blizzard" then
        RecordarSitio()
    end
    local filtro = nuevo == "blizzard" and Cabecera().FilterButton
    local conFiltro = filtro and filtro:IsShown() or false
    if nuevo == estado and conFiltro == barra.conFiltro then
        return
    end
    estado, barra.conFiltro = nuevo, conFiltro

    barra:ClearAllPoints()
    local enCabecera = nuevo == "blizzard"
    barra.fondo:SetShown(not enCabecera)
    barra.titulo:SetShown(not enCabecera)
    if enCabecera then
        local cabecera = Cabecera()
        barra:SetSize(#BOTONES * (LADO + HUECO), LADO)
        barra:SetScale(cabecera:GetEffectiveScale() / UIParent:GetEffectiveScale())
        barra:SetFrameStrata(cabecera:GetFrameStrata())
        barra:SetFrameLevel(cabecera:GetFrameLevel() + 10)
        barra:SetPoint("RIGHT", conFiltro and filtro or cabecera.MinimizeButton or cabecera, "LEFT", -4, 0)
    else
        barra:SetSize(ANCHO_BARRA, ALTO_BARRA)
        barra:SetScale(1)
        barra:SetFrameStrata("LOW")
        local sitio = LoreHolderCharDB.sitio
        if nuevo == "questie" then
            barra:SetPoint("BOTTOMLEFT", _G.Questie_BaseFrame, "TOPLEFT", 0, 2)
        elseif sitio then
            barra:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", sitio[1], sitio[2])
        else
            barra:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -260)
        end
    end
    ns.RecolocarAviso()
end

function ns.CrearBotones()
    if barra then
        return
    end
    barra = CreateFrame("Frame", "LoreHolderBarra", UIParent)
    barra:SetClampedToScreen(true)

    barra.fondo = barra:CreateTexture(nil, "BACKGROUND")
    barra.fondo:SetPoint("CENTER")
    barra.fondo:SetAtlas("ui-questtracker-primary-objective-header", true)
    barra.titulo = barra:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerHeaderFont")
    barra.titulo:SetPoint("LEFT", 7, 0)
    barra.titulo:SetText("LoreHolder")

    -- De derecha a izquierda, para que queden pegados al botón de minimizar.
    local anterior
    for indice = #BOTONES, 1, -1 do
        local boton = CrearBoton(BOTONES[indice])
        if anterior then
            boton:SetPoint("RIGHT", anterior, "LEFT", -HUECO, 0)
        else
            boton:SetPoint("RIGHT", 0, 0)
        end
        anterior = boton
    end

    -- El rastreador aparece y desaparece por muchos caminos (misiones, Questie, modo edición):
    -- mirar dos veces por segundo es más seguro que engancharse a todos. Si nada cambia, no hace
    -- nada más.
    C_Timer.NewTicker(0.5, ns.ColocarBotones)
    ns.ColocarBotones()
end
