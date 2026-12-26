-- Panel de lore: la casilla «Lore» del registro de misiones y la ruta de la zona, encima de la lista.
--
-- Es un panel propio que se muestra u oculta: no se modifica ni se esconde nada de Blizzard. Para abrir
-- la ficha de una misión no se puede llamar a sus funciones desde un addon (deja el mapa «contaminado» y
-- falla en combate): un botón seguro, puesto encima de la línea, pulsa la misión en la lista del juego.
local _, ns = ...
local L = ns.L

local ANCHO = 290          -- el de las misiones en el registro del juego
local HUECO_CASILLA = 22   -- a la derecha de la línea, donde va la casilla de seguimiento
local NIVEL_PANEL = 300    -- por encima de la lista del juego (100) y por debajo de la barra de título (510)

local ICONOS = {
    hecha = "Interface\\RaidFrame\\ReadyCheck-Ready",
    lista = "Interface\\GossipFrame\\ActiveQuestIcon",
    curso = "Interface\\GossipFrame\\IncompleteQuestIcon",
    disponible = "Interface\\GossipFrame\\AvailableQuestIcon",
}

local panel, casilla, seguro
local filas, cabeceras, textos = {}, {}, {} -- piezas que se reutilizan
local usadas = { filas = 0, cabeceras = 0, textos = 0 }
local altura = 0

local aparte = false  -- el jugador va a la lista del juego: el panel se quita hasta que vuelva
local encima = false  -- casilla recién marcada con una ficha abierta: el panel la tapa
local leyendo         -- misión hecha cuya historia se está releyendo
local elegida         -- misión pendiente pulsada: enseña quién la da
local buscada         -- misión hasta la que hay que bajar al pintar
local capituloBuscado -- lo mismo, con un capítulo
local senalada        -- misión de la ficha que se acaba de cerrar: sale con el brillo del juego
local visita          -- zona elegida o la de la misión señalada: solo mientras el mapa siga abierto
local enFicha         -- misión de la ficha abierta
local delLore         -- misión cuya ficha se ha abierto desde el panel
local marca           -- marca del mapa puesta por nosotros: { mision, mapa, x, y }

-- Los tres desplegables de zonas, con su ancho: juntos ocupan el de la lista.
local SELECTORES = { { "kalimdor", 88 }, { "este", 122 }, { "mazmorras", 98 } }

local function Lore()
    return LoreHolderCharDB.lore
end

function ns.PrepararLore()
    LoreHolderCharDB.lore = LoreHolderCharDB.lore or {}
    local lore = Lore()
    lore.zona = nil                     -- hasta la 0.7.2 se guardaba la zona elegida
    lore.ocultas = lore.ocultas or {}   -- etiquetas que no se quieren ver
    lore.abiertos = lore.abiertos or {} -- [id de capítulo] = desplegado o no, si lo ha tocado
end

local function Ficha()
    return QuestMapFrame.DetailsFrame
end

-- ---------------------------------------------------------------------------
-- Piezas: cabeceras, líneas de misión y textos
-- ---------------------------------------------------------------------------

local function Color(fila)
    if fila.estado.tipo == "hecha" or fila.estado.tipo == "cerrada" then
        return GRAY_FONT_COLOR
    end
    local dificultad = C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer
    if dificultad and GetDifficultyColor and fila.estado.tipo == "registro" then
        return GetDifficultyColor(dificultad(fila.id))
    end
    return GetQuestDifficultyColor(fila.nivel)
end

local function Pieza(tipo, Crear)
    local lista = tipo == "filas" and filas or tipo == "cabeceras" and cabeceras or textos
    usadas[tipo] = usadas[tipo] + 1
    local pieza = lista[usadas[tipo]]
    if not pieza then
        pieza = Crear()
        lista[usadas[tipo]] = pieza
    end
    pieza:ClearAllPoints()
    pieza:Show()
    return pieza
end

local function CrearTexto()
    return panel.contenido:CreateFontString(nil, "ARTWORK", "ObjectiveFont")
end

local function PonerTexto(texto, letra, margen, centrado)
    local pieza = Pieza("textos", CrearTexto)
    pieza:SetFontObject(letra or "ObjectiveFont")
    pieza:SetWidth(304 - 2 * (margen or 14))
    pieza:SetJustifyH(centrado and "CENTER" or "LEFT")
    pieza:SetText(texto)
    pieza:SetPoint("TOPLEFT", margen or 14, -altura - 6)
    altura = altura + pieza:GetStringHeight() + 12
end

local function CrearCabecera()
    local cabecera = CreateFrame("Button", nil, panel.contenido, "ListHeaderVisualTemplate, ListHeaderCodeTemplate")
    cabecera:SetSize(289, 22)
    -- La plantilla lo ata también por la derecha, y ahí va la cuenta: se le da ancho a mano.
    cabecera.ButtonText:ClearAllPoints()
    cabecera.ButtonText:SetPoint("LEFT", 8, 0)
    cabecera.ButtonText:SetWordWrap(false) -- un título largo se corta con «…», en vez de salirse
    cabecera.cuenta = cabecera:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    cabecera.cuenta:SetPoint("RIGHT", cabecera.CollapseButton, "LEFT", -4, 0)
    return cabecera
end

-- `Pulsar` a nil: cabecera fija, sin plegar.
local function PonerCabecera(titulo, cuenta, plegada, Pulsar)
    local cabecera = Pieza("cabeceras", CrearCabecera)
    cabecera:SetPoint("TOPLEFT", 9, -altura - 4)
    cabecera.cuenta:SetText(cuenta or "")
    cabecera.ButtonText:SetWidth(289 - 8 - 34 - cabecera.cuenta:GetStringWidth())
    cabecera:SetHeaderText(titulo)
    cabecera.CollapseButton:SetShown(Pulsar ~= nil)
    cabecera:UpdateCollapsedState(plegada)
    cabecera:SetClickHandler(Pulsar)
    cabecera:EnableMouse(Pulsar ~= nil)
    altura = altura + 28
end

-- «Terenthis (Costa Oscura 39, 43)»
local function Donde(persona)
    if persona.objeto then
        return L["LORE_ITEM"]:format(persona.nombre or "?")
    elseif not persona.nombre then
        return L["LORE_UNKNOWN"]
    elseif persona.mapa then
        return ("%s (%s %d, %d)"):format(persona.nombre, ns.NombreDeMapa(persona.mapa), persona.x, persona.y)
    end
    return persona.nombre
end

local MAX_NOMBRES = 3

-- «Lo sueltan: Discípula Crepuscular, Matón Crepuscular (Costa Oscura, hacia 38, 87)»
local function DondeBuscar(origen)
    if not origen then
        return L["LORE_ITEM_UNKNOWN"]
    end
    local texto = table.concat(origen.nombres, ", ", 1, math.min(#origen.nombres, MAX_NOMBRES))
    if #origen.nombres > MAX_NOMBRES then
        texto = L["LORE_ITEM_MORE"]:format(texto)
    end
    texto = L["LORE_ITEM_" .. origen.como]:format(texto)
    if origen.mazmorra then
        texto = texto .. " (" .. ns.NombreDeMazmorra(origen.mazmorra) .. ")"
    elseif origen.mapa then
        texto = texto .. " (" .. L["LORE_AROUND"]:format(ns.NombreDeMapa(origen.mapa), origen.x, origen.y) .. ")"
    end
    return texto
end

local function Detalle(fila)
    local lineas, estado = {}, fila.estado
    local function Linea(texto)
        lineas[#lineas + 1] = "- " .. texto
    end
    if estado.tipo == "registro" then
        if estado.lista then
            Linea(L["LORE_TURNIN"]:format(Donde(ns.PersonaDeMision(fila.id, "finishedBy", panel.area))))
        else
            for _, objetivo in ipairs(estado.objetivos) do
                if not objetivo.finished and objetivo.text and objetivo.text ~= "" then
                    Linea(objetivo.text)
                end
            end
        end
    elseif estado.tipo == "cerrada" then
        Linea(estado.otra and L["LORE_CHOSEN"]:format(ns.NombreDeMision(estado.otra)) or L["LORE_NOT_NEEDED"])
    elseif estado.tipo == "espera" then
        if estado.previa then
            Linea(L["LORE_BEFORE"]:format(ns.NombreDeMision(estado.previa)))
        elseif estado.nivel then
            Linea(L["LORE_LEVEL"]:format(estado.nivel))
        else
            Linea(L[estado.condicion])
        end
    end
    if estado.tipo == "disponible" or (estado.tipo == "espera" and (elegida == fila.id or estado.condicion)) then
        local persona = ns.PersonaDeMision(fila.id, "startedBy", panel.area)
        Linea(Donde(persona))
        if persona.objeto then
            Linea(DondeBuscar(persona.origen))
        end
    end
    if fila.alternativa and estado.tipo ~= "registro" then
        Linea(L["LORE_CHOOSE"]:format(ns.NombreDeMision(fila.alternativa)))
    end
    if fila.paso and estado.tipo ~= "hecha" then
        local sale = fila.paso == "sale"
        local otra = ns.PersonaDeMision(fila.id, sale and "finishedBy" or "startedBy")
        if otra.mapa then
            Linea(L[sale and "LORE_PASS_OUT" or "LORE_PASS_IN"]:format(ns.NombreDeMapa(ns.NormalizarMapa(otra.mapa))))
        end
    end
    if marca and marca.mision == fila.id and estado.tipo ~= "hecha" and estado.tipo ~= "registro" then
        Linea(L["LORE_MARKED"])
    end
    return table.concat(lineas, "\n")
end

-- ---------------------------------------------------------------------------
-- Pulsar una misión
-- ---------------------------------------------------------------------------

local Ajustar -- decide qué se ve; está más abajo

local function QuitarMarca()
    local punto = marca and C_Map.GetUserWaypoint()
    if punto and punto.uiMapID == marca.mapa and math.abs(punto.position.x * 100 - marca.x) < 0.1
        and math.abs(punto.position.y * 100 - marca.y) < 0.1 then
        C_Map.ClearUserWaypoint()
    end
    marca = nil
end

-- Pone la marca del mapa y, fuera de combate, lo abre. `mision`: la que la quita al aceptarla, si es de una.
function ns.MarcarPunto(mapa, x, y, mision)
    QuitarMarca()
    if not mapa then
        return false
    end
    if C_Map.CanSetUserWaypointOnMap(mapa) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapa, x / 100, y / 100))
        marca = { mision = mision, mapa = mapa, x = x, y = y }
    end
    if not InCombatLockdown() then
        C_Map.OpenWorldMap(mapa)
    end
    return true
end

-- Marca quién da una misión (o quién la recibe, con de = «finishedBy»). Devuelve si se sabe dónde está.
function ns.MarcarMision(mision, area, de)
    local persona = ns.PersonaDeMision(mision, de or "startedBy", area)
    return ns.MarcarPunto(persona.mapa, persona.x, persona.y, mision)
end

function ns.AlAceptarMision(mision)
    if marca and marca.mision == mision then
        QuitarMarca()
    end
end

local function Pulsar(linea)
    local fila = linea.fila
    senalada = nil
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    if fila.estado.tipo == "hecha" then -- solo si la ha hecho este personaje, aunque otro guardara su texto
        leyendo = fila.id
        panel.lista:SetVerticalScroll(0)
    elseif fila.estado.tipo == "registro" then
        -- Aquí solo se llega si el botón seguro no se puede usar: en combate. Se deja a la vista la lista
        -- del juego, donde un clic más abre la ficha.
        aparte = true
        return Ajustar()
    elseif elegida == fila.id then
        elegida = nil
        QuitarMarca()
    else
        elegida = fila.id
        if fila.estado.tipo ~= "cerrada" then
            ns.MarcarMision(fila.id, panel.area)
        end
    end
    panel.sucio = true
end

-- El título de una misión en la lista del juego, o nil si no está a la vista (cabecera plegada,
-- búsqueda escrita).
local function TituloDelJuego(mision)
    return QuestLogQuests_GetQuestButton and QuestLogQuests_GetQuestButton(mision)
end

-- Despliega en la lista del juego la cabecera de una misión.
local function DesplegarCabecera(mision)
    local cabecera
    for indice = 1, (C_QuestLog.GetNumQuestLogEntries()) do
        local info = C_QuestLog.GetInfo(indice)
        if info and info.isHeader then
            cabecera = info.isCollapsed and indice or nil
        elseif info and info.questID == mision then
            if cabecera and ExpandQuestHeader then
                ExpandQuestHeader(cabecera)
            end
            return
        end
    end
end

local function Resaltar(linea, encendida)
    local color = encendida and HIGHLIGHT_FONT_COLOR or Color(linea.fila)
    linea.titulo:SetTextColor(color.r, color.g, color.b)
    linea.etiqueta:SetTextColor(color.r, color.g, color.b)
end

local function Ayuda(linea)
    local fila = linea.fila
    GameTooltip:SetOwner(linea, "ANCHOR_RIGHT", 24, 0)
    GameTooltip:SetText(fila.titulo)
    if fila.peso then
        GameTooltip:AddLine(L["WEIGHT_" .. fila.peso] .. ": " .. L["WEIGHT_" .. fila.peso .. "_TIP"], 1, 1, 1, true)
    end
    if fila.enlace then
        GameTooltip:AddLine(L["LORE_LINK"], 1, 1, 1, true)
    end
    local tipo = fila.estado.tipo
    if tipo ~= "cerrada" then
        GameTooltip:AddLine(L[tipo == "registro" and "LORE_TIP_HELD" or tipo == "hecha" and "LORE_TIP_DONE"
            or "LORE_TIP_PENDING"], 0.5, 0.5, 0.5, true)
    end
    GameTooltip:Show()
end

-- Botón seguro -------------------------------------------------------------
-- Es hijo de UIParent y se coloca por coordenadas: si colgara del registro o se anclara a él, el
-- registro quedaría protegido en combate. Solo existe fuera de combate, bajo el ratón.

local function RetirarSeguro()
    local linea = seguro.linea
    if not linea then
        return
    end
    seguro.linea = nil
    seguro:Hide()
    GameTooltip:Hide()
    Resaltar(linea, false)
end

local function PonerSeguro(linea)
    local escala = linea:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local lista = panel.lista
    local izquierda, abajo = linea:GetLeft(), linea:GetBottom()
    local arriba = math.min(linea:GetTop() or 0, lista:GetTop() or 0)
    if not izquierda or not abajo then
        return
    end
    seguro.linea, seguro.abajo = linea, abajo
    abajo = math.max(abajo, lista:GetBottom())
    if arriba - abajo < 2 then
        seguro.linea = nil
        return
    end
    seguro:ClearAllPoints()
    seguro:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", izquierda * escala, abajo * escala)
    seguro:SetSize((ANCHO - HUECO_CASILLA) * escala, (arriba - abajo) * escala)
    seguro:SetFrameStrata(linea:GetFrameStrata())
    seguro:SetFrameLevel(linea:GetFrameLevel() + 20)
    seguro:Show()
end

local function CrearSeguro()
    seguro = CreateFrame("Button", "LoreHolderFicha", UIParent, "SecureActionButtonTemplate")
    seguro:Hide()
    seguro:RegisterForClicks("LeftButtonUp")
    seguro:SetAttribute("useOnKeyDown", false)
    seguro:SetScript("PreClick", function(self)
        if InCombatLockdown() then
            return
        end
        self:SetAttribute("type", nil)
        self:SetAttribute("clickbutton", nil)
        local mision = self.linea and self.linea.fila.id
        local titulo = mision and TituloDelJuego(mision)
        if titulo then
            delLore = mision
            self:SetAttribute("clickbutton", titulo)
            self:SetAttribute("type", "click")
        elseif mision then
            DesplegarCabecera(mision)
            aparte = true
            Ajustar()
        end
    end)
    seguro:SetScript("OnUpdate", function(self)
        local linea = self.linea
        if InCombatLockdown() then
            return
        end
        if not linea or not linea:IsVisible() or not linea:IsMouseOver() or linea:GetBottom() ~= self.abajo then
            RetirarSeguro()
        end
    end)
end

-- Justo antes de que el juego bloquee los botones seguros.
function ns.AlEntrarEnCombate()
    if seguro then
        RetirarSeguro()
    end
end

local function CrearFila()
    local linea = CreateFrame("Button", nil, panel.contenido)
    linea:SetWidth(ANCHO)
    linea:RegisterForClicks("LeftButtonUp")
    -- El brillo con el que el juego señala una misión en su lista.
    linea.brillo = linea:CreateTexture(nil, "BORDER")
    linea.brillo:SetAtlas("questlog-quest-glow-yellow", true)
    linea.icono = linea:CreateTexture(nil, "ARTWORK")
    linea.icono:SetSize(16, 16)
    linea.icono:SetPoint("TOPLEFT", 10, -6)
    linea.titulo = linea:CreateFontString(nil, "ARTWORK", "GameFontNormalLeft")
    linea.titulo:SetPoint("TOPLEFT", 31, -8)
    linea.etiqueta = linea:CreateFontString(nil, "ARTWORK", "GameFontNormalLeft")
    linea.etiqueta:SetPoint("TOPRIGHT", -HUECO_CASILLA, -8)
    linea.detalle = linea:CreateFontString(nil, "ARTWORK", "ObjectiveFont")
    linea.detalle:SetJustifyH("LEFT")
    linea.detalle:SetPoint("TOPLEFT", linea.titulo, "BOTTOMLEFT", 0, -3)
    linea.detalle:SetWidth(ANCHO - 31 - HUECO_CASILLA)
    linea.brillo:SetPoint("TOP", linea.titulo, "TOP", 0, 4)
    linea.brillo:SetPoint("BOTTOM", linea.titulo, "BOTTOM", 0, -4)

    -- La casilla de seguimiento, con las texturas de la del registro.
    linea.seguir = CreateFrame("Button", nil, linea)
    linea.seguir:SetSize(14, 14)
    linea.seguir:SetPoint("TOPRIGHT", 0, -8)
    linea.seguir:SetHitRectInsets(-4, -8, -8, -8)
    local cuadro = linea.seguir:CreateTexture(nil, "BACKGROUND")
    cuadro:SetAtlas("questlog-icon-ticksquare", true)
    cuadro:SetPoint("CENTER")
    linea.seguir.marca = linea.seguir:CreateTexture(nil, "ARTWORK")
    linea.seguir.marca:SetAtlas("questlog-icon-checkmark-yellow", true)
    linea.seguir.marca:SetPoint("CENTER", 1, 1)
    linea.seguir:SetScript("OnClick", function()
        if InCombatLockdown() then
            return
        end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        if linea.fila.seguida then
            C_QuestLog.RemoveQuestWatch(linea.fila.id)
        else
            C_QuestLog.AddQuestWatch(linea.fila.id)
        end
        panel.sucio = true
    end)

    linea:SetScript("OnClick", Pulsar)
    linea:SetScript("OnEnter", function(self)
        if seguro.linea == self then
            return
        end
        Resaltar(self, true)
        Ayuda(self)
        if self.fila.estado.tipo == "registro" and not InCombatLockdown() then
            RetirarSeguro()
            Resaltar(self, true)
            Ayuda(self)
            PonerSeguro(self)
        end
    end)
    linea:SetScript("OnLeave", function(self)
        if seguro.linea ~= self then
            Resaltar(self, false)
            GameTooltip:Hide()
        end
    end)
    return linea
end

local function PonerFila(fila)
    local linea = Pieza("filas", CrearFila)
    local tipo = fila.estado.tipo
    linea.fila = fila
    linea:SetPoint("TOPLEFT", 2, -altura)

    linea.icono:SetTexture(tipo == "registro" and ICONOS[fila.estado.lista and "lista" or "curso"]
        or ICONOS[tipo] or ICONOS.disponible)
    linea.icono:SetDesaturated(tipo == "espera" or tipo == "cerrada")
    linea.icono:SetAlpha((tipo == "espera" or tipo == "cerrada") and 0.6 or 1)

    linea.etiqueta:SetText(fila.peso and "(" .. L["WEIGHT_" .. fila.peso] .. ")" or "")
    linea.titulo:SetWidth(ANCHO - 31 - HUECO_CASILLA - 4 - linea.etiqueta:GetStringWidth())
    linea.titulo:SetText(("[%d] %s"):format(fila.nivel, fila.titulo))
    Resaltar(linea, false)

    local detalle = Detalle(fila)
    linea.detalle:SetText(detalle)
    linea.detalle:SetShown(detalle ~= "")
    linea.brillo:SetShown(senalada == fila.id)
    linea.seguir:SetShown(tipo == "registro")
    linea.seguir.marca:SetShown(fila.seguida)

    local alto = 8 + linea.titulo:GetStringHeight() + 6
    if detalle ~= "" then
        alto = alto + 3 + linea.detalle:GetStringHeight()
    end
    linea:SetHeight(alto)
    if buscada == fila.id then
        buscada = nil
        panel.irA = altura
    end
    altura = altura + alto
end

-- ---------------------------------------------------------------------------
-- Pintar
-- ---------------------------------------------------------------------------

local function PintarRuta()
    local lore = Lore()
    local area = visita or ns.AreaDeLoreActual()
    panel.area = area
    if not area then
        return PonerTexto(L["NO_MAP"], nil, 20, true)
    end
    local vista = ns.VistaDeLore(area, lore.ocultas)
    PonerTexto(vista.titulo, "GameFontNormalLarge", 8, true)
    if vista.automatica then
        altura = altura - 8 -- la cuenta, pegada al nombre
        PonerTexto(L["LORE_TOTAL"]:format(vista.hechas, vista.total), "GameFontHighlightSmall", 8, true)
        PonerTexto(L[vista.mazmorra and "LORE_AUTO_DUNGEON" or "LORE_AUTO"], nil, 14, true)
        local mapa, x, y = ns.EntradaDeMazmorra(vista.mazmorra)
        if mapa then
            PonerTexto(L["LORE_ENTRANCE"]:format(ns.NombreDeMapa(mapa), x, y), nil, 14, true)
        end
    else
        altura = altura - 8
        PonerTexto(L["LORE_PROGRESS"]:format(vista.numeroActual, vista.numCapitulos, vista.principales,
            vista.totalPrincipales, vista.hechas, vista.total), "GameFontHighlightSmall", 8, true)
    end
    if #vista.capitulos == 0 then
        return PonerTexto(L["LORE_EMPTY"], nil, 20, true)
    end

    PonerCabecera(L["LORE_NEXT"])
    if vista.siguiente then
        local buscando = buscada -- la línea que se busca es la de su capítulo, no esta copia
        buscada = nil
        PonerFila(vista.siguiente)
        buscada = buscando
    elseif vista.subir then
        PonerTexto(L["LORE_LEVEL_UP"]:format(vista.subir, vista.alSubir.titulo))
    elseif vista.hechas == vista.total then
        PonerTexto(L["LORE_FINISHED"])
        local resumen = ns.ResumenDeZona(area)
        if resumen then
            PonerTexto(resumen)
        end
    else
        PonerTexto(L["LORE_NO_NEXT"])
    end

    for _, capitulo in ipairs(vista.capitulos) do
        local id = capitulo.id
        local abierto = lore.abiertos[id]
        if abierto == nil then
            abierto = id == vista.capituloSiguiente
        end
        if capituloBuscado == id then
            panel.irA = altura
        end
        PonerCabecera(capitulo.titulo, not capitulo.apartado and capitulo.hechas .. "/" .. capitulo.total or "", not abierto,
            function()
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                lore.abiertos[id] = not abierto
                panel.sucio = true
            end)
        if abierto then
            if capitulo.otroBando then
                PonerTexto(L["LORE_CHOICE_NOTE"]:format(capitulo.otroBando))
            elseif capitulo.aparte then
                PonerTexto(L[capitulo.banda and "LORE_RAID_NOTE" or "LORE_LOOSE_NOTE"])
            end
            if capitulo.nivel then
                PonerTexto(L["LORE_DUNGEON_LEVEL"]:format(capitulo.nivel[1], capitulo.nivel[2]))
            end
            if capitulo.resumen then
                PonerTexto(capitulo.resumen)
            end
            local alguna = false
            for _, fila in ipairs(capitulo.filas) do
                if not fila.oculta or senalada == fila.id then
                    alguna = true
                    PonerFila(fila)
                end
            end
            if not alguna then
                PonerTexto(L["LORE_ALL_HIDDEN"])
            end
            if capitulo.conResumen and not capitulo.resumen then
                PonerTexto(L[capitulo.incompleto and "LORE_SUMMARY_RAID" or "LORE_SUMMARY_LATER"])
            end
        end
    end
end

-- La historia de una misión ya hecha, sobre el pergamino de las fichas del juego.
local function PintarLectura()
    PonerTexto(ns.NombreDeMision(leyendo), "QuestTitleFont", 16)
    local partes, hay = ns.TextoDeMision(leyendo)
    if not hay then
        return PonerTexto(L["LORE_NO_TEXT"], "QuestFont", 16)
    end
    for _, parte in ipairs({ { "descripcion" }, { "progreso", "LORE_READ_PROGRESS" }, { "final", "LORE_READ_END" } }) do
        if partes[parte[1]] then
            if parte[2] then
                PonerTexto(L[parte[2]], "QuestTitleFont", 16)
            end
            PonerTexto(partes[parte[1]], "QuestFont", 16)
        end
    end
end

local function Pintar()
    panel.sucio = false
    RetirarSeguro()
    altura = 4
    for tipo in pairs(usadas) do
        usadas[tipo] = 0
    end
    for _, selector in ipairs(SELECTORES) do
        panel[selector[1]]:SetShown(not leyendo)
    end
    panel.filtro:SetShown(not leyendo)
    panel.fondo:SetShown(not leyendo)
    panel.pergamino:SetShown(leyendo ~= nil)
    panel.atras:SetShown(leyendo ~= nil)

    if not ns.BD() then
        PonerTexto(L["NO_DB"]:format("QuestieDB"), nil, 20, true)
    elseif leyendo then
        PintarLectura()
    else
        PintarRuta()
    end

    for tipo, lista in pairs({ filas = filas, cabeceras = cabeceras, textos = textos }) do
        for indice = usadas[tipo] + 1, #lista do
            lista[indice]:Hide()
        end
    end
    panel.contenido:SetHeight(altura + 10)
    buscada, capituloBuscado = nil, nil
    if panel.irA then
        panel.lista:SetVerticalScroll(math.max(0, math.min(panel.irA - 60, altura + 10 - panel.lista:GetHeight())))
        panel.irA = nil
    end
end

-- Algo ha cambiado: se repinta en el siguiente fotograma, y solo si el panel está a la vista.
function ns.RefrescarLore()
    if panel then
        panel.sucio = true
    end
end

-- ---------------------------------------------------------------------------
-- Crear el panel
-- ---------------------------------------------------------------------------

-- Enseña una zona o mazmorra (nil: la actual) hasta que se cierre el mapa. Una mazmorra que está en una ruta
-- abre allí su capítulo.
local function Ensenar(area)
    local zona, capitulo
    if area then
        zona, capitulo = ns.RutaConMazmorra(area)
    end
    visita, senalada, elegida, leyendo = zona or area, nil, nil, nil
    panel.lista:SetVerticalScroll(0)
    if capitulo then
        Lore().abiertos[capitulo] = true
        capituloBuscado = capitulo
    end
    panel.sucio = true
end

-- De una mazmorra se abre además el mapa, en la zona de su entrada.
local function IrAMazmorra(area)
    local mapa = ns.EntradaDeMazmorra(area)
    if mapa and not InCombatLockdown() then
        C_Map.OpenWorldMap(mapa)
    end
    Ensenar(area)
end

-- Desde la ventana de logros: abre el mapa con las misiones de una zona o mazmorra. En combate no se puede.
function ns.VerZonaEnLore(area)
    local mapa = ns.EntradaDeMazmorra(area) or ns.MapaDeZona(area)
    if not casilla or not mapa then
        return
    elseif InCombatLockdown() then
        return ns.Imprimir(L["LOGROS_COMBAT"])
    end
    C_Map.OpenWorldMap(mapa)
    Lore().activo = true
    aparte, encima = false, true
    Ajustar()
    Ensenar(area)
end

-- Las zonas con ruta revisada van en dorado, el resto en blanco.
local function MenuDe(cual)
    return function(_, raiz)
        if not ns.BD() then
            return
        end
        raiz:SetScrollMode(440)
        raiz:CreateRadio(L["LORE_CURRENT_ZONE"], function()
            return visita == nil
        end, function()
            Ensenar(nil)
        end)
        local mazmorras = cual == "mazmorras"
        if not mazmorras then
            raiz:CreateTitle(L["LORE_GOLD_ROUTE"])
        end
        local grupo
        for _, zona in ipairs(mazmorras and ns.MazmorrasDeLore() or ns.ZonasDeLore()) do
            if mazmorras and grupo ~= zona.banda then
                grupo = zona.banda
                raiz:CreateDivider()
                raiz:CreateTitle(L[grupo and "LORE_RAIDS" or "MENU_DUNGEON"])
            end
            if mazmorras or ns.EnContinente(zona, cual) then
                raiz:CreateRadio(zona.ruta and "|cffffd100" .. zona.nombre .. "|r" or zona.nombre, function()
                    return visita == zona.area
                end, function()
                    (mazmorras and IrAMazmorra or Ensenar)(zona.area)
                end)
            end
        end
    end
end

local function MenuDeFiltro(_, raiz)
    local ocultas = Lore().ocultas
    raiz:CreateTitle(L["LORE_SHOW"])
    for _, peso in ipairs(ns.PESOS) do
        raiz:CreateCheckbox(L["WEIGHT_" .. peso], function()
            return not ocultas[peso]
        end, function()
            ocultas[peso] = not ocultas[peso] or nil
            panel.sucio = true
        end)
    end
end

-- El dibujo del fondo es más alto que el registro en algunas ventanas: se recorta por abajo para que no sobresalga.
local function RecortarFondo()
    local alto = panel.lista:GetHeight()
    if alto <= 0 then
        return
    end
    local visible = math.min(alto, panel.altoFondo)
    panel.fondo:SetHeight(visible)
    panel.fondo:SetTexCoord(0, 1, 0, visible / panel.altoFondo)
end

local function CrearPanel()
    -- Hijo del marco de la pestaña de misiones: así desaparece solo con las otras pestañas.
    panel = CreateFrame("Frame", "LoreHolderPanel", QuestScrollFrame:GetParent())
    panel:Hide()
    panel:SetFrameLevel(NIVEL_PANEL)
    panel:SetPoint("TOPLEFT", QuestScrollFrame, "TOPLEFT", -3, 29)
    panel:SetPoint("BOTTOMRIGHT", QuestScrollFrame, "BOTTOMRIGHT", 22, 0)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function() end) -- que la rueda no mueva la lista de debajo

    local roca = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
    roca:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    roca:SetHorizTile(true)
    roca:SetVertTile(true)
    roca:SetAllPoints()

    local lista = CreateFrame("ScrollFrame", nil, panel, "ScrollFrameTemplate")
    panel.lista = lista
    lista:SetPoint("TOPLEFT", QuestScrollFrame, "TOPLEFT")
    lista:SetPoint("BOTTOMRIGHT", QuestScrollFrame, "BOTTOMRIGHT")
    lista.ScrollBar:ClearAllPoints()
    lista.ScrollBar:SetPoint("TOPLEFT", lista, "TOPRIGHT", 8, 2)
    lista.ScrollBar:SetPoint("BOTTOMLEFT", lista, "BOTTOMRIGHT", 8, -4)
    panel.contenido = CreateFrame("Frame", nil, lista)
    panel.contenido:SetSize(304, 10)
    lista:SetScrollChild(panel.contenido)

    panel.fondo = lista:CreateTexture(nil, "BACKGROUND")
    panel.fondo:SetAtlas("QuestLog-main-background", true)
    panel.fondo:SetPoint("TOPLEFT")
    panel.altoFondo = panel.fondo:GetHeight()
    lista:HookScript("OnSizeChanged", RecortarFondo)
    RecortarFondo()
    panel.pergamino = lista:CreateTexture(nil, "BACKGROUND")
    panel.pergamino:SetAtlas("QuestDetailsBackgrounds")
    panel.pergamino:SetAllPoints()

    local borde = CreateFrame("Frame", nil, lista, "QuestLogBorderFrameTemplate")
    borde:SetFrameLevel(NIVEL_PANEL + 40)

    local x = 0
    for _, selector in ipairs(SELECTORES) do
        local cual, ancho = selector[1], selector[2]
        local boton = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
        boton:SetWidth(ancho - 2)
        boton:SetPoint("BOTTOMLEFT", lista, "TOPLEFT", x, 5)
        if boton.Text then
            boton.Text:SetFontObject("GameFontHighlightSmall") -- «Reinos del Este» no cabe con la letra normal
        end
        boton:OverrideText(L["LORE_MENU_" .. cual]) -- siempre el mismo texto, se elija lo que se elija
        boton:SetupMenu(MenuDe(cual))
        panel[cual] = boton
        x = x + ancho
    end
    panel.filtro = CreateFrame("DropdownButton", nil, panel, "UIPanelIconDropdownButtonTemplate")
    panel.filtro:SetPoint("TOPRIGHT", lista, "TOPRIGHT", 19, 25)
    panel.filtro:SetupMenu(MenuDeFiltro)

    panel.atras = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.atras:SetSize(90, 22)
    panel.atras:SetPoint("BOTTOMLEFT", lista, "TOPLEFT", 8, 5)
    panel.atras:SetText(BACK)
    panel.atras:SetScript("OnClick", function()
        buscada, leyendo = leyendo, nil
        panel.sucio = true
    end)

    panel:SetScript("OnShow", function(self)
        RecortarFondo()
        self.sucio = true
    end)
    panel:SetScript("OnUpdate", function(self)
        if self.sucio then
            Pintar()
        end
    end)
end

-- Qué se ve: nuestro panel o lo del juego.
function Ajustar()
    local activo = Lore().activo or false
    casilla:SetChecked(activo)
    if activo and not panel then
        CrearPanel()
    end
    if panel then
        panel:SetShown(activo and not aparte and (encima or not Ficha():IsShown()))
    end
end

-- Se ha cerrado la ficha de una misión: se busca en la ruta, se despliega su capítulo y se señala. Si no
-- sale en la zona a la vista, se enseña la suya hasta que se cierre el mapa.
local function Senalar(mision)
    local desdeElPanel = delLore == mision
    senalada, delLore = nil, nil
    if not mision or not Lore().activo or not ns.BD() then
        return
    end
    senalada = mision
    if desdeElPanel then
        return -- la lista sigue donde estaba, con la misión a la vista
    end
    local vista = visita or ns.AreaDeLoreActual()
    local area, capitulo = ns.DondeSale(mision, vista)
    if area then
        if area ~= vista then
            visita = area
        end
        Lore().abiertos[capitulo] = true
        buscada = mision
    end
end

-- La casilla y los avisos del registro. El panel no se crea hasta que se activa por primera vez.
function ns.CrearLore()
    if casilla or not (QuestMapFrame and QuestScrollFrame and QuestMapFrame.DetailsFrame) then
        return
    end
    CrearSeguro()

    casilla = CreateFrame("CheckButton", "LoreHolderCasilla", QuestMapFrame, "UICheckButtonTemplate")
    casilla:SetSize(22, 22)
    casilla:SetPoint("BOTTOMLEFT", QuestMapFrame, "TOPLEFT", 4, 1)
    casilla:SetFrameLevel(520)
    casilla:SetHitRectInsets(0, -32, 0, 0)
    local texto = casilla:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    texto:SetPoint("LEFT", casilla, "RIGHT", 0, 1)
    texto:SetText(L["LORE_CHECK"])
    casilla:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Lore().activo = self:GetChecked() and true or false
        aparte, encima, leyendo = false, Lore().activo, nil
        Ajustar()
    end)
    casilla:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["LORE_CHECK_TITLE"])
        GameTooltip:AddLine(L["LORE_CHECK_TIP"], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    casilla:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Al abrir una ficha, se ve la ficha; al cerrarla con el «Volver» del juego, vuelve el lore.
    local function AlCambiarFicha()
        encima, aparte = false, false
        if Ficha():IsShown() then
            enFicha = Ficha().questID or enFicha
        elseif enFicha then
            local mision = enFicha
            enFicha = nil
            -- Al cerrar el mapa también se cierra la ficha: entonces no hay nada que señalar.
            if QuestMapFrame:IsVisible() then
                Senalar(mision)
            end
        end
        Ajustar()
        ns.RefrescarLore()
    end
    Ficha():HookScript("OnShow", AlCambiarFicha)
    Ficha():HookScript("OnHide", AlCambiarFicha)
    if QuestMapFrame_ShowQuestDetails then
        hooksecurefunc("QuestMapFrame_ShowQuestDetails", AlCambiarFicha)
    end
    QuestMapFrame:HookScript("OnHide", function()
        encima, aparte, leyendo = false, false, nil
        senalada, visita, enFicha, delLore, buscada = nil, nil, nil, nil, nil
        Ajustar()
        ns.RefrescarLore()
    end)
    Ajustar()
end
