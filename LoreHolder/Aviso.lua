-- El aviso de historia completada: imita el de logro conseguido del juego, con sus imágenes, medidas y tiempos
-- (AchievementAlertFrameTemplate). Es un marco propio: los avisos de Blizzard solo se miran, para no taparlos.
local _, ns = ...
local L = ns.L

local SONIDO = 12891         -- el de logro conseguido; no tiene nombre en SOUNDKIT
local ESPERA, DESPEDIDA = 4, 1.5 -- segundos a la vista y segundos en desvanecerse
local SEPARACION = 10        -- sobre otro aviso

local aviso
local cola = {}              -- áreas que esperan su turno

-- ---------------------------------------------------------------------------
-- Animaciones
-- ---------------------------------------------------------------------------

local function Fundido(grupo, orden, desde, hasta, segundos, retraso)
    local animacion = grupo:CreateAnimation("Alpha")
    animacion:SetOrder(orden)
    animacion:SetFromAlpha(desde)
    animacion:SetToAlpha(hasta)
    animacion:SetDuration(segundos)
    animacion:SetStartDelay(retraso or 0)
    return animacion
end

-- Un destello que se enciende y se apaga; el brillo, además, recorre el aviso.
local function CrearDestello(atlas, recorrido)
    local textura = aviso:CreateTexture(nil, "OVERLAY")
    textura:SetAtlas(atlas, true)
    textura:SetBlendMode("ADD")
    textura:Hide()
    local grupo = textura:CreateAnimationGroup()
    Fundido(grupo, 1, 0, 1, 0.2)
    if recorrido then
        local paso = grupo:CreateAnimation("Translation")
        paso:SetOrder(2)
        paso:SetOffset(recorrido, 0)
        paso:SetDuration(0.85)
    end
    Fundido(grupo, 2, 1, 0, 0.5, recorrido and 0.35)
    grupo:SetScript("OnFinished", function()
        textura:Hide()
    end)
    textura.grupo = grupo
    return textura
end

local function Destellar(textura)
    textura.grupo:Stop()
    textura:Show()
    textura.grupo:Play()
end

local function Despedir(segundos)
    aviso.salida:Stop()
    aviso.fundido:SetStartDelay(segundos)
    aviso.salida:Play()
end

-- ---------------------------------------------------------------------------
-- Sitio
-- ---------------------------------------------------------------------------

-- El aviso del juego que está más arriba o, si no hay ninguno, el sitio donde salen. Solo se lee.
local function Apoyo()
    local base = AlertFrame.baseAnchorFrame or AlertFrame
    local apoyo, tope = base, 0
    local function Mirar(marco)
        local alto = marco:IsVisible() and marco:GetTop()
        alto = alto and alto * marco:GetEffectiveScale()
        if alto and alto > tope then
            apoyo, tope = marco, alto
        end
    end
    for _, sistema in ipairs(AlertFrame.alertFrameSubSystems or {}) do
        local ancla = sistema.anchorFrame
        if ancla and (not ancla.IsInDefaultPosition or ancla:IsInDefaultPosition()) then
            Mirar(ancla)
        elseif sistema.alertFramePool then
            for marco in sistema.alertFramePool:EnumerateActive() do
                Mirar(marco)
            end
        end
    end
    return apoyo, apoyo == base
end

-- Se mira en cada fotograma: el juego puede enseñar o quitar un aviso mientras el nuestro está a la vista.
local function Colocar()
    local apoyo, libre = Apoyo()
    if aviso.apoyo ~= apoyo then
        aviso.apoyo = apoyo
        aviso:ClearAllPoints()
        aviso:SetPoint("BOTTOM", apoyo, libre and "BOTTOM" or "TOP", 0, libre and 0 or SEPARACION)
    end
end

-- ---------------------------------------------------------------------------
-- El aviso
-- ---------------------------------------------------------------------------

local function Mostrar(area)
    local cual = ns.CategoriaDeZona(area)
    aviso.categoria = cual
    aviso.nombre:SetText(ns.NombreDeLogro(area))
    aviso.icono:SetTexture(ns.ICONOS_DE_LOGROS[cual])
    aviso.apoyo = nil
    Colocar()
    aviso:Show()
    if not PlaySound(SONIDO) then
        PlaySound(SOUNDKIT.UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST)
    end
end

local function Cerrar()
    aviso.salida:Stop()
    aviso:Hide()
    local siguiente = table.remove(cola, 1)
    if siguiente then
        Mostrar(siguiente)
    end
end

local function CrearAviso()
    aviso = CreateFrame("Button", "LoreHolderAviso", UIParent)
    aviso:Hide()
    aviso:SetSize(300, 101)
    aviso:SetFrameStrata("FULLSCREEN_DIALOG")
    aviso:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local fondo = aviso:CreateTexture(nil, "BACKGROUND")
    fondo:SetAtlas("ui-achievement-alert-background", true)
    fondo:SetPoint("CENTER")

    -- Los textos, donde los pone el juego cuando el logro no enseña puntos.
    local titulo = aviso:CreateFontString(nil, "ARTWORK", "GameFontBlackTiny")
    titulo:SetSize(200, 12)
    titulo:SetPoint("TOP", 27, -23)
    titulo:SetText(L["LOGROS_ALERT"])
    aviso.nombre = aviso:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    aviso.nombre:SetSize(155, 36)
    aviso.nombre:SetMaxLines(2)
    aviso.nombre:SetPoint("TOP", titulo, "BOTTOM")

    aviso.icono = aviso:CreateTexture(nil, "ARTWORK")
    aviso.icono:SetSize(52, 52)
    aviso.icono:SetPoint("CENTER", aviso, "TOPLEFT", 35, -52)
    local marco = aviso:CreateTexture(nil, "OVERLAY")
    marco:SetAtlas("ui-achievement-iconframe", true)
    marco:SetPoint("CENTER", aviso.icono, -1, 1)

    aviso.resplandor = CrearDestello("ui-achievement-glow-glow")
    aviso.resplandor:SetPoint("CENTER")
    aviso.brillo = CrearDestello("ui-achievement-glow-shine", 240)
    aviso.brillo:SetPoint("BOTTOMLEFT", 0, 8)

    aviso.entrada = aviso:CreateAnimationGroup()
    Fundido(aviso.entrada, 1, 0, 1, 0.2)
    aviso.salida = aviso:CreateAnimationGroup()
    aviso.fundido = Fundido(aviso.salida, 1, 1, 0, DESPEDIDA)
    aviso.salida:SetScript("OnFinished", Cerrar)

    -- También al volver la interfaz (Alt+Z, una cinemática): ocultarla para las animaciones.
    aviso:SetScript("OnShow", function(self)
        self.entrada:Play()
        Destellar(self.resplandor)
        Destellar(self.brillo)
        if not self:IsMouseOver() then
            Despedir(ESPERA)
        end
    end)
    aviso:SetScript("OnUpdate", Colocar)
    aviso:SetScript("OnEnter", function(self)
        self.salida:Stop()
    end)
    aviso:SetScript("OnLeave", function()
        Despedir(1)
    end)
    aviso:SetScript("OnClick", function(self, boton)
        local cual = self.categoria
        Cerrar()
        if boton == "LeftButton" then
            ns.AbrirLogros(cual)
        end
    end)
end

-- Si ya hay uno a la vista, espera a que se vaya.
function ns.AvisarLogro(area)
    if not aviso then
        CrearAviso()
    end
    if aviso:IsShown() then
        cola[#cola + 1] = area
    else
        Mostrar(area)
    end
end

-- «/loreholder aviso»: una zona y una mazmorra, para ver también cómo se turnan. No apunta ningún logro.
function ns.ProbarAviso()
    ns.AvisarLogro(148) -- Costa Oscura
    ns.AvisarLogro(719) -- Cavernas de Brazanegra
end
