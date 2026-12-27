-- Core: arranque, comandos e informes. Los informes (/loreholder informe …) solo listan qué
-- misiones elige cada regla y por qué: salen en el chat y se guardan en LoreHolderDB.informes.
local nombreAddon, ns = ...
local L = ns.L

local MAX_INFORMES = 30

local AZUL, DORADO, GRIS, VERDE = "|cff66ccff", "|cffffd100", "|cff999999", "|cff66ff66"

local version = C_AddOns.GetAddOnMetadata(nombreAddon, "Version") or "?"

function ns.Imprimir(texto)
    DEFAULT_CHAT_FRAME:AddMessage(AZUL .. "LoreHolder|r " .. texto)
end

-- ---------------------------------------------------------------------------
-- Informe
-- ---------------------------------------------------------------------------

local function NuevoInforme(titulo)
    local informe = { lineas = {} }

    function informe:Linea(texto)
        self.lineas[#self.lineas + 1] = texto
    end

    -- Una misión: título, número y, entre paréntesis, los motivos.
    function informe:Mision(mision, motivos, color)
        local texto = "  - " .. mision.titulo .. " [" .. mision.id .. "]"
        if mision.activa then
            texto = texto .. " " .. VERDE .. L["R_ACTIVE"] .. "|r"
        end
        if #motivos > 0 then
            texto = texto .. " " .. (color or GRIS) .. "(" .. table.concat(motivos, "; ") .. ")|r"
        end
        self:Linea(texto)
    end

    function informe:Terminar()
        local limpio = {}
        for indice, linea in ipairs(self.lineas) do
            DEFAULT_CHAT_FRAME:AddMessage(linea)
            limpio[indice] = linea:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        end
        local informes = LoreHolderDB.informes
        informes[#informes + 1] = {
            fecha = date("%Y-%m-%d %H:%M:%S"),
            version = version,
            questieDB = C_AddOns.GetAddOnMetadata("QuestieDB", "Version"),
            lineas = limpio,
        }
        while #informes > MAX_INFORMES do
            table.remove(informes, 1)
        end
        ns.Imprimir(L["SAVED"])
    end

    informe:Linea(AZUL .. "LoreHolder|r " .. DORADO .. titulo .. "|r")
    return informe
end

local function LeerRegistro(informe)
    local misiones, total = ns.LeerRegistro()
    if total ~= #misiones then
        informe:Linea(L["LOG_MISMATCH"]:format(total, #misiones))
    end
    return misiones
end

-- Para comparar nombres sin distinguir mayúsculas ni acentos.
local SIN_ACENTO = {
    ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n",
}

local function Simplificar(texto)
    return (texto:gsub("[\195][\128-\191]", SIN_ACENTO):lower())
end

local function Coincide(nombre, buscado)
    return Simplificar(nombre):find(Simplificar(buscado), 1, true) ~= nil
end

-- ---------------------------------------------------------------------------
-- Mazmorra
-- ---------------------------------------------------------------------------

local function MotivoDeMazmorra(enlace)
    if enlace.tipo == "propia" then
        return L["R_DUNGEON"]
    elseif enlace.tipo == "objetivo" then
        return L["R_DUNGEON_OBJECTIVE"]
    end
    local destino = ns.BD().Quest.name(enlace.destino) or ("#" .. enlace.destino)
    return L["R_CHAIN"]:format(enlace.pasos, destino)
end

local function InformeMazmorra(buscado, dentro)
    local titulo = L["TITLE_DUNGEON_ALL"]
    if dentro then
        titulo = L["TITLE_DUNGEON"]:format(ns.NombreDeMazmorra(dentro))
    elseif buscado then
        titulo = L["TITLE_DUNGEON"]:format(buscado)
    end
    local informe = NuevoInforme(titulo)
    local misiones = LeerRegistro(informe)

    local _, milisegundos = ns.Siguientes()
    if milisegundos > 0 then
        informe:Linea(GRIS .. L["CHAIN_INDEX"]:format(milisegundos) .. "|r")
    end

    local alguno = false
    for _, grupo in ipairs(ns.ReglaMazmorras(misiones)) do
        local vale = true
        if dentro then
            vale = grupo.area == dentro
        elseif buscado then
            vale = Coincide(grupo.nombre, buscado)
        end
        if vale then
            alguno = true
            informe:Linea(DORADO .. grupo.nombre .. "|r (" .. #grupo.fichas .. ")")
            for _, ficha in ipairs(grupo.fichas) do
                informe:Mision(ficha.mision, { MotivoDeMazmorra(ficha.enlace) })
            end
        end
    end
    if not alguno then
        informe:Linea(buscado and not dentro and L["NOT_FOUND"]:format(buscado) or L["NONE"])
    end
    informe:Terminar()
end

-- ---------------------------------------------------------------------------
-- Zona actual
-- ---------------------------------------------------------------------------

local function MotivosDeZona(ficha)
    local textos, motivos = {}, ficha.motivos
    if motivos.objetivo then
        textos[#textos + 1] = L["R_OBJECTIVE"]
    end
    if motivos.entrega then
        textos[#textos + 1] = L["R_TURNIN"]
    end
    if motivos.entrada then
        textos[#textos + 1] = L["R_ENTRANCE"]
    end
    if motivos.juego then
        textos[#textos + 1] = #textos > 0 and L["R_GAME"] or L["R_ONLY_GAME"]
    end
    if ficha.estado.aproximado then
        textos[#textos + 1] = L["R_APPROX"]
    end
    return textos
end

local function MotivosDeDescarte(ficha)
    if not ficha.estado.conocida then
        return { L["R_NOT_IN_DB"] }
    end
    if ficha.mazmorra then
        return { L["R_DUNGEON_OFF"] }
    end
    local textos, nombres = {}, {}
    if ficha.luego then
        textos[1] = L["R_LATER"]
    end
    for mapa in pairs(ficha.mapas) do
        nombres[#nombres + 1] = ns.NombreDeMapa(mapa)
    end
    table.sort(nombres)
    if #nombres > 0 then
        textos[#textos + 1] = L["R_ELSEWHERE"]:format(table.concat(nombres, ", "))
    else
        textos[#textos + 1] = L["R_UNKNOWN"]
    end
    return textos
end

local function InformeZona()
    local mazmorra = ns.MazmorraActual()
    if mazmorra then
        ns.Imprimir(L["IN_DUNGEON"])
        return InformeMazmorra(nil, mazmorra)
    end
    local mapa = ns.MapaActual()
    if not mapa then
        return ns.Imprimir(L["NO_MAP"])
    end

    local informe = NuevoInforme(L["TITLE_ZONE"]:format(ns.NombreDeMapa(mapa)) .. " [" .. mapa .. "]")
    local elegidas, descartadas = ns.ReglaZona(LeerRegistro(informe), mapa, LoreHolderDB.mazmorrasEnZona)
    informe:Linea(DORADO .. L["SELECTED"]:format(#elegidas) .. "|r")
    for _, ficha in ipairs(elegidas) do
        informe:Mision(ficha.mision, MotivosDeZona(ficha))
    end
    informe:Linea(DORADO .. L["LEFT_OUT"]:format(#descartadas) .. "|r")
    for _, ficha in ipairs(descartadas) do
        informe:Mision(ficha.mision, MotivosDeDescarte(ficha))
    end
    informe:Terminar()
end

-- ---------------------------------------------------------------------------
-- Registro
-- ---------------------------------------------------------------------------

local function InformeRegistro(buscado)
    local informe = NuevoInforme(buscado and L["TITLE_LOG"]:format(buscado) or L["TITLE_LOG_ALL"])
    local alguno = false
    for _, grupo in ipairs(ns.ReglaRegistro(LeerRegistro(informe))) do
        if not buscado or Coincide(grupo.nombre, buscado) then
            alguno = true
            informe:Linea(DORADO .. grupo.nombre .. "|r (" .. #grupo.misiones .. ")")
            for _, mision in ipairs(grupo.misiones) do
                informe:Mision(mision, {})
            end
        end
    end
    if not alguno then
        informe:Linea(buscado and L["NOT_FOUND"]:format(buscado) or L["NONE"])
    end
    informe:Terminar()
end

-- ---------------------------------------------------------------------------
-- Comandos
-- ---------------------------------------------------------------------------

-- Opción: ¿salen las misiones de mazmorra en la zona donde está su entrada?
local function AlternarEntradas()
    LoreHolderDB.mazmorrasEnZona = not LoreHolderDB.mazmorrasEnZona
    ns.Imprimir(L[LoreHolderDB.mazmorrasEnZona and "ENTRANCES_ON" or "ENTRANCES_OFF"])
end

local function Ayuda()
    ns.Imprimir(L["HELP_TITLE"])
    for _, clave in ipairs({
        "HELP_ZONE", "HELP_LOG", "HELP_DUNGEON", "HELP_PREVIOUS", "HELP_ENTRANCES", "HELP_OPTIONS",
        "HELP_ACHIEVEMENTS", "HELP_ALERT", "HELP_TEXTS", "HELP_REPORT",
    }) do
        DEFAULT_CHAT_FRAME:AddMessage("  " .. L[clave])
    end
end

-- Primer grupo cuyo nombre coincide: el exacto si lo hay y, si no, el que lo contiene.
local function BuscarGrupo(grupos, buscado)
    local parecido
    for _, grupo in ipairs(grupos) do
        if Simplificar(grupo.nombre) == Simplificar(buscado) then
            return grupo
        elseif not parecido and Coincide(grupo.nombre, buscado) then
            parecido = grupo
        end
    end
    if not parecido then
        ns.Imprimir(L["NOT_FOUND"]:format(buscado))
    end
    return parecido
end

local INFORMES = {
    zona = InformeZona,
    registro = InformeRegistro,
    mazmorra = function(buscado)
        InformeMazmorra(buscado, not buscado and ns.MazmorraActual() or nil)
    end,
}
INFORMES.zone, INFORMES.log, INFORMES.dungeon = INFORMES.zona, INFORMES.registro, INFORMES.mazmorra

local function Separar(texto)
    local orden, resto = strtrim(texto or ""):match("^(%S*)%s*(.-)$")
    return orden:lower(), resto ~= "" and resto or nil
end

local ORDENES = {
    zona = function()
        ns.SeguirZonaActual()
    end,
    registro = function(buscado)
        if not buscado then
            return InformeRegistro()
        end
        local grupo = BuscarGrupo(ns.ReglaRegistro((ns.LeerRegistro())), buscado)
        if grupo then
            ns.SeguirCategoria(grupo.nombre)
        end
    end,
    mazmorra = function(buscado)
        local dentro = ns.MazmorraActual()
        if not buscado then
            if dentro then
                return ns.SeguirMazmorra(dentro)
            end
            return InformeMazmorra()
        end
        local grupo = BuscarGrupo(ns.ReglaMazmorras((ns.LeerRegistro())), buscado)
        if grupo then
            ns.SeguirMazmorra(grupo.area)
        end
    end,
    anterior = function()
        ns.SeguirAnterior()
    end,
    entradas = AlternarEntradas,
    opciones = function()
        ns.AbrirOpciones()
    end,
    logros = function()
        ns.AlternarLogros()
    end,
    aviso = function()
        ns.ProbarAviso()
    end,
    textos = function()
        ns.ContarTextos()
    end,
    informe = function(texto)
        local cual, resto = Separar(texto)
        local Informar = INFORMES[cual] or Ayuda
        Informar(resto)
    end,
}
ORDENES.zone, ORDENES.log, ORDENES.dungeon = ORDENES.zona, ORDENES.registro, ORDENES.mazmorra
ORDENES.previous, ORDENES.entrances, ORDENES.report = ORDENES.anterior, ORDENES.entradas, ORDENES.informe
ORDENES.options, ORDENES.texts, ORDENES.achievements = ORDENES.opciones, ORDENES.textos, ORDENES.logros
ORDENES.alert = ORDENES.aviso

SLASH_LOREHOLDER1 = "/loreholder"
SlashCmdList["LOREHOLDER"] = function(texto)
    local orden, resto = Separar(texto)
    local Ejecutar = ORDENES[orden]
    if not Ejecutar then
        return Ayuda()
    end
    if ns.Preparado() then
        Ejecutar(resto)
    end
end

-- ---------------------------------------------------------------------------
-- Arranque
-- ---------------------------------------------------------------------------

local EVENTOS = {}

function EVENTOS.ADDON_LOADED(marco, cargado)
    if cargado ~= nombreAddon then
        return
    end
    marco:UnregisterEvent("ADDON_LOADED")
    LoreHolderDB = LoreHolderDB or {}
    LoreHolderDB.informes = LoreHolderDB.informes or {}
    LoreHolderDB.textos = LoreHolderDB.textos or {}
    ns.PrepararOpciones()
    LoreHolderCharDB = LoreHolderCharDB or {}
    LoreHolderCharDB.logros = LoreHolderCharDB.logros or {} -- [área] = fecha, o true si no se sabe
    ns.PrepararLore()
    ns.Imprimir(L["LOADED"]:format(version))
end

function EVENTOS.PLAYER_LOGIN()
    ns.CrearBotones()
    ns.CrearLore()
    ns.CrearOpciones()
    ns.CrearIconoMinimapa()
    ns.PedirTextos()
end

-- Narración de las misiones: al ofrecerla, al volver sin terminarla, al entregarla y al aceptarla.
function EVENTOS.QUEST_DETAIL()
    ns.AlOfrecerMision()
end

function EVENTOS.QUEST_PROGRESS()
    ns.AlVerProgreso()
end

function EVENTOS.QUEST_COMPLETE()
    ns.AlCompletarMision()
end

function EVENTOS.QUEST_ACCEPTED(_, mision)
    ns.PedirTextos()
    ns.AlAceptarMision(mision)
    ns.RefrescarLore()
end

function EVENTOS.QUEST_TURNED_IN(_, mision)
    if ns.BD() then
        ns.AlEntregarMision(mision)
        if mision then
            ns.RevisarLogros(mision)
        end
    end
    ns.RefrescarLore()
    ns.RefrescarLogros()
end

-- Avanza un objetivo, se abandona una misión, se despliega una cabecera…
function EVENTOS.QUEST_LOG_UPDATE()
    ns.RefrescarLore()
end

function EVENTOS.PLAYER_LEVEL_UP()
    ns.RefrescarLore()
end

function EVENTOS.QUEST_WATCH_LIST_CHANGED(_, mision, anadida)
    ns.AlCambiarSeguimiento(mision, anadida)
    ns.RefrescarLore()
end

-- El jugador marca otra misión como activa.
function EVENTOS.SUPER_TRACKING_CHANGED()
    ns.AlCambiarActiva()
end

-- El juego reordena el rastreador al cambiar de mapa (cuevas, pueblos…) y de zona.
function EVENTOS.ZONE_CHANGED()
    ns.PedirOrden()
end

function EVENTOS.ZONE_CHANGED_NEW_AREA()
    ns.PedirOrden()
    ns.AlCambiarDeSitio()
    ns.RefrescarLore()
end

-- Al entrar en el juego, tras un /reload y en cada pantalla de carga (mazmorras).
function EVENTOS.PLAYER_ENTERING_WORLD()
    ns.PedirOrden()
    ns.AlCambiarDeSitio()
end

function EVENTOS.PLAYER_REGEN_DISABLED()
    ns.AlEntrarEnCombate()
end

function EVENTOS.PLAYER_REGEN_ENABLED()
    ns.AlSalirDeCombate()
end

local marco = CreateFrame("Frame")
for evento in pairs(EVENTOS) do
    marco:RegisterEvent(evento)
end
marco:SetScript("OnEvent", function(self, evento, ...)
    EVENTOS[evento](self, ...)
end)
