-- Opciones: apartado de LoreHolder en Opciones > Addons. Las mismas opciones están en el clic
-- derecho de los botones; las dos leen y escriben en LoreHolderDB.
local _, ns = ...
local L = ns.L

local DE_SERIE = {
    modoZona = "auto",
    modoMazmorra = "auto",
    mazmorrasEnZona = true,
    orden = "registro",
    guardarTextos = true,
    iconoMinimapa = true,
}

local categoria

function ns.PrepararOpciones()
    for clave, valor in pairs(DE_SERIE) do
        if LoreHolderDB[clave] == nil then
            LoreHolderDB[clave] = valor
        end
    end
end

function ns.CrearOpciones()
    if categoria then
        return
    end
    categoria = Settings.RegisterVerticalLayoutCategory("LoreHolder")

    local function Ajuste(clave, tipo, nombre, AlCambiar)
        return Settings.RegisterProxySetting(categoria, "LOREHOLDER_" .. clave:upper(), tipo, nombre,
            DE_SERIE[clave], function()
                return LoreHolderDB[clave]
            end, function(valor)
                LoreHolderDB[clave] = valor
                if AlCambiar then
                    AlCambiar(valor)
                end
            end)
    end

    local function Modos()
        local lista = Settings.CreateControlTextContainer()
        for _, modo in ipairs(ns.MODOS) do
            lista:Add(modo, L["MODE_" .. modo], L["MODE_" .. modo .. "_TIP"])
        end
        return lista:GetData()
    end

    Settings.CreateDropdown(categoria, Ajuste("modoZona", Settings.VarType.String, L["ON_ZONE"]),
        Modos, L["ON_ZONE_TIP"])
    Settings.CreateDropdown(categoria, Ajuste("modoMazmorra", Settings.VarType.String, L["ON_DUNGEON"]),
        Modos, L["ON_DUNGEON_TIP"])
    Settings.CreateCheckbox(categoria,
        Ajuste("mazmorrasEnZona", Settings.VarType.Boolean, L["OPT_ENTRANCES"]), L["OPT_ENTRANCES_TIP"])

    Settings.CreateDropdown(categoria,
        Ajuste("orden", Settings.VarType.String, L["ORDER"], ns.CambiarOrden), function()
            local lista = Settings.CreateControlTextContainer()
            for _, orden in ipairs(ns.ORDENES) do
                lista:Add(orden, L["ORDER_" .. orden])
            end
            return lista:GetData()
        end, L["ORDER_TIP"])

    Settings.CreateCheckbox(categoria,
        Ajuste("guardarTextos", Settings.VarType.Boolean, L["OPT_TEXTS"], ns.CambiarGuardado),
        L["OPT_TEXTS_TIP"])

    Settings.CreateCheckbox(categoria,
        Ajuste("iconoMinimapa", Settings.VarType.Boolean, L["OPT_MINIMAP"], ns.MostrarIconoMinimapa),
        L["OPT_MINIMAP_TIP"])

    Settings.RegisterAddOnCategory(categoria)
end

-- El juego no deja abrir sus opciones desde un addon en combate.
function ns.AbrirOpciones()
    if InCombatLockdown() then
        return ns.Imprimir(L["OPTIONS_COMBAT"])
    end
    Settings.OpenToCategory(categoria:GetID())
end
