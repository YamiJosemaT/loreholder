-- Cambios: qué hacer al cambiar de zona o entrar en una mazmorra (automático, preguntar o nada).
--
-- Tras un cambio se espera un poco: así no molesta al cruzar una frontera. En combate o en un
-- vuelo se sigue esperando. El último sitio se guarda por personaje, para que un /reload o volver
-- a entrar en el mismo sitio no deshaga lo que el jugador hubiera elegido.
local _, ns = ...
local L = ns.L

local ESPERA = 3 -- segundos en el sitio nuevo antes de hacer nada
local DURACION = 15 -- segundos que se ve la pregunta
local ANCHO, ALTO = 260, 32 -- como la cabecera del rastreador

ns.MODOS = { "auto", "preguntar", "nada" }

local turno = 0 -- solo vale la última espera programada
local esperando = false
local elegidoAMano = false -- el jugador eligió algo durante la espera: manda él
local aviso, turnoAviso = nil, 0

-- ---------------------------------------------------------------------------
-- La pregunta: un recuadro sobre la cabecera del rastreador, sin tapar ninguna misión
-- ---------------------------------------------------------------------------

local function CrearBotonAviso(textura, AlPulsar)
    local boton = CreateFrame("Button", nil, aviso)
    boton:SetSize(18, 18)
    boton:SetNormalTexture(textura)
    boton:SetHighlightTexture(textura, "ADD")
    boton:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        ns.CerrarAviso()
        if AlPulsar then
            AlPulsar()
        end
    end)
    return boton
end

local function CrearAviso()
    aviso = CreateFrame("Frame", "LoreHolderPregunta", UIParent, "BackdropTemplate")
    aviso:SetSize(ANCHO, ALTO)
    aviso:EnableMouse(true)
    aviso:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    aviso:SetBackdropColor(0.05, 0.04, 0.03, 0.95)
    aviso:SetBackdropBorderColor(0.85, 0.65, 0.25)

    aviso.no = CrearBotonAviso("Interface\\RaidFrame\\ReadyCheck-NotReady")
    aviso.no:SetPoint("RIGHT", -8, 0)
    aviso.si = CrearBotonAviso("Interface\\RaidFrame\\ReadyCheck-Ready", function()
        ns.SeguirZonaActual()
    end)
    aviso.si:SetPoint("RIGHT", aviso.no, "LEFT", -6, 0)

    aviso.texto = aviso:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    aviso.texto:SetPoint("LEFT", 9, 0)
    aviso.texto:SetPoint("RIGHT", aviso.si, "LEFT", -6, 0)
    aviso.texto:SetJustifyH("LEFT")
    aviso.texto:SetWordWrap(false)
end

function ns.CerrarAviso()
    turnoAviso = turnoAviso + 1
    if aviso then
        aviso:Hide()
    end
end

local function Preguntar(nombre, cantidad)
    if not aviso then
        CrearAviso()
    end
    aviso.texto:SetText(L["ASK"]:format(nombre, cantidad))
    ns.AnclarAviso(aviso)
    aviso:Show()
    turnoAviso = turnoAviso + 1
    local este = turnoAviso
    C_Timer.After(DURACION, function()
        if este == turnoAviso then
            ns.CerrarAviso()
        end
    end)
end

function ns.RecolocarAviso()
    if aviso and aviso:IsShown() then
        ns.AnclarAviso(aviso)
    end
end

-- ---------------------------------------------------------------------------
-- Vigilancia
-- ---------------------------------------------------------------------------

-- Dónde está el jugador: una clave para comparar y la opción que manda. Nada en campos de
-- batalla y otras instancias que no son mazmorras.
local function Lugar()
    local mazmorra = ns.MazmorraActual()
    if mazmorra then
        return "mazmorra" .. mazmorra, "modoMazmorra"
    end
    local _, tipo = GetInstanceInfo()
    local mapa = tipo == "none" and ns.MapaActual()
    if mapa then
        return "zona" .. mapa, "modoZona"
    end
end

local Programar

local function Comprobar()
    if InCombatLockdown() or UnitOnTaxi("player") then
        return Programar()
    end
    esperando = false
    if not ns.BD() then
        return
    end
    local lugar, opcion = Lugar()
    if not lugar or lugar == LoreHolderCharDB.lugar then
        return
    end
    local primeraVez = LoreHolderCharDB.lugar == nil
    LoreHolderCharDB.lugar = lugar
    local modo = LoreHolderDB[opcion]
    if primeraVez or elegidoAMano or modo == "nada" then
        return
    end
    local elegidas, nombre = ns.SeleccionActual()
    if not elegidas or #elegidas == 0 then
        return
    end
    if not ns.Cambiaria(elegidas) then
        return ns.Reordenar()
    end
    if modo == "preguntar" then
        Preguntar(nombre, #elegidas)
    else
        ns.Seguir(elegidas, nombre)
    end
end

function Programar()
    turno = turno + 1
    local este = turno
    C_Timer.After(ESPERA, function()
        if este == turno then
            Comprobar()
        end
    end)
end

function ns.AlCambiarDeSitio()
    ns.CerrarAviso()
    esperando, elegidoAMano = true, false
    Programar()
end

-- El jugador (o el propio addon) acaba de elegir qué seguir: la pregunta ya sobra.
function ns.AlElegir()
    ns.CerrarAviso()
    if esperando then
        elegidoAMano = true
    end
end
