-- Icono del minimapa (LibDBIcon, el que usan Questie y casi todos los addons) y entrada en el menú de addons del
-- minimapa de Blizzard. Clic izquierdo: la ventana de logros. Clic derecho: las opciones.
local _, ns = ...
local L = ns.L

local NOMBRE = "LoreHolder"
local iconos -- LibDBIcon-1.0, si se ha cargado

local function RellenarAyuda(ayuda)
    ayuda:AddLine("LoreHolder")
    ayuda:AddLine(L["MINIMAP_LEFT"], 1, 1, 1)
    ayuda:AddLine(L["MINIMAP_RIGHT"], 1, 1, 1)
end

local function Pulsar(boton)
    if boton == "RightButton" then
        ns.AbrirOpciones()
    else
        ns.AlternarLogros()
    end
end

function ns.CrearIconoMinimapa()
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    iconos = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (LDB and iconos) then
        return
    end
    local objeto = LDB:NewDataObject(NOMBRE, {
        type = "launcher",
        text = "LoreHolder",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        OnClick = function(_, boton)
            Pulsar(boton)
        end,
        OnTooltipShow = RellenarAyuda,
    })
    -- LibDBIcon guarda aquí la posición alrededor del minimapa y si está oculto.
    LoreHolderDB.minimapa = LoreHolderDB.minimapa or {}
    LoreHolderDB.minimapa.hide = not LoreHolderDB.iconoMinimapa
    iconos:Register(NOMBRE, objeto, LoreHolderDB.minimapa)
end

function ns.MostrarIconoMinimapa(mostrar)
    if iconos then
        LoreHolderDB.minimapa.hide = not mostrar
        iconos[mostrar and "Show" or "Hide"](iconos, NOMBRE)
    end
end

-- Funciones globales que nombra el .toc (## AddonCompartmentFunc…).
function LoreHolder_AlPulsarCompartimento(_, boton)
    Pulsar(boton)
end

function LoreHolder_AlEntrarCompartimento(_, boton)
    GameTooltip:SetOwner(boton, "ANCHOR_LEFT")
    RellenarAyuda(GameTooltip)
    GameTooltip:Show()
end

function LoreHolder_AlSalirCompartimento()
    GameTooltip:Hide()
end
