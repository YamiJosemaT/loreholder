C_AddOns={GetAddOnMetadata=function(a,k) return py_meta(a,k) end}
C_EncodingUtil={DecodeBase64=function(s) return py_b64(s) end,DecompressString=function(s,m) return py_dec(s,m) end,DeserializeCBOR=function(s) return py_cbor(s) end}
ESPERAS={} C_Timer={After=function(s,f) ESPERAS[#ESPERAS+1]={s,f} end}
VOLANDO=false function UnitOnTaxi() return VOLANDO end
FACCION="Horde"
function UnitFactionGroup() return FACCION end
function GetLocale() return IDIOMA end
function debugprofilestop() return py_now() end
function debugstack() return "" end
function geterrorhandler() return error end
function strtrim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
date=os.date
-- Marcos falsos: guardan lo que las pruebas miran; cualquier otro método no hace nada.
local M={}
local mt={__index=function(_,k) return M[k] or (k:match("^[A-Z]") and k~="Header" and k~="FilterButton" and k~="MinimizeButton" and k~="BackButton" and function() end) or nil end}
MARCOS={}
function NuevoMarco(padre) return setmetatable({s={},ev={},padre=padre,visto=true,puntos={}},mt) end
function M:SetScript(e,h) self.s[e]=h end
function M:RegisterEvent(e) self.ev[e]=true end
function M:UnregisterEvent(e) self.ev[e]=nil end
function M:SetText(t) self.dicho=t end
-- Al mostrar u ocultar se avisa, como en el juego: OnShow y OnHide, propios y enganchados.
local function lanzar(f,e,...) if f.s[e] then f.s[e](f,...) end for _,h in ipairs(f.g and f.g[e] or {}) do h(f,...) end end
function M:SetShown(v) v=v and true or false; if v and self.protegido then assert(not COMBATE,"botón seguro en combate") end if v~=self.visto then self.visto=v; lanzar(self,v and "OnShow" or "OnHide") end end
function M:Show() self:SetShown(true) end
function M:Hide() self:SetShown(false) end
function M:HookScript(e,h) self.g=self.g or {}; self.g[e]=self.g[e] or {}; table.insert(self.g[e],h) end
function M:SetAttribute(k,v) assert(not COMBATE,"atributo en combate"); self.at=self.at or {}; self.at[k]=v end
function M:GetStatusBarTexture() self.relleno=self.relleno or NuevoMarco(self); return self.relleno end
function M:GetStringWidth() return #(self.dicho or "")*6 end
function M:GetStringHeight() return 12*(1+select(2,(self.dicho or ""):gsub("\n",""))) end
function M:SetChecked(v) self.marcado=v end
function M:GetChecked() return self.marcado end
function M:GetHeight() return 468 end
function M:GetLeft() return 100 end
function M:GetBottom() return 200 end
function M:IsMouseOver() return RATON==self end
function M:SetTexture(t) self.textura=t end
function M:SetDesaturated(v) self.gris=v end
function M:SetupMenu(f) self.menu=f end
function M:OverrideText(t) self.dicho=t end
function M:SetClickHandler(f) self.pulsar=f end
function M:SetHeaderText(t) self.dicho=t end
function M:SetVerticalScroll(y) self.y=y end
-- Un clic del jugador: el botón seguro ejecuta PreClick y, si lo tiene puesto, pulsa el botón del juego.
function M:Pulsar(b) lanzar(self,"PreClick",b or "LeftButton"); if self.at and self.at.type=="click" and self.at.clickbutton then self.at.clickbutton:Pulsar(b) end lanzar(self,"OnClick",b or "LeftButton") end
function CUADRO() for i=1,#MARCOS do local f=MARCOS[i]; if f.s.OnUpdate and f:IsVisible() then f.s.OnUpdate(f,0.02) end end end
function M:IsShown() return self.visto end
function M:IsVisible() return self.visto and (not self.padre or self.padre:IsVisible()) end
function M:GetAlpha() return self.alfa or 1 end
function M:GetEffectiveScale() return 1 end
function M:GetFrameLevel() return 1 end
function M:GetFrameStrata() return "LOW" end
function M:GetRight() return self:IsVisible() and 1900 or nil end
function M:GetTop() return self:IsVisible() and 800 or nil end
function M:ClearAllPoints() self.puntos={} end
function M:SetPoint(...) self.puntos[#self.puntos+1]={...} end
function M:CreateTexture() return NuevoMarco(self) end
function M:CreateAnimationGroup() return NuevoMarco(self) end
function M:CreateAnimation() return NuevoMarco(self) end
function M:CreateMaskTexture() return NuevoMarco(self) end
function M:CreateFontString() local t=NuevoMarco(self); self.hijos=self.hijos or {}; table.insert(self.hijos,t); return t end
function CreateFrame(tipo,nombre,padre,plantilla) local f=NuevoMarco(padre); f.tipo=tipo; if tipo=="DropdownButton" then f.Text=NuevoMarco(f) end f.protegido=plantilla=="SecureActionButtonTemplate"; if plantilla and plantilla:find("ListHeader") then f.CollapseButton=NuevoMarco(f); f.ButtonText=NuevoMarco(f) elseif plantilla=="ScrollFrameTemplate" then f.ScrollBar=NuevoMarco(f) end if nombre then _G[nombre]=f end MARCOS[#MARCOS+1]=f; return f end
function EVENTO(e,...) for _,f in ipairs(MARCOS) do if f.ev[e] and f.s.OnEvent then f.s.OnEvent(f,e,...) end end end
UIParent=NuevoMarco() GameTooltip=NuevoMarco()
ObjectiveTrackerFrame=NuevoMarco(UIParent)
AlertFrame=NuevoMarco(UIParent); AlertFrame.alertFrameSubSystems={}; AlertFrame.baseAnchorFrame=AlertFrame
ObjectiveTrackerFrame.Header=NuevoMarco(ObjectiveTrackerFrame)
ObjectiveTrackerFrame.Header.MinimizeButton=NuevoMarco(ObjectiveTrackerFrame.Header)
ObjectiveTrackerFrame.Header.FilterButton=NuevoMarco(ObjectiveTrackerFrame.Header); ObjectiveTrackerFrame.Header.FilterButton:Hide()
C_Timer.NewTicker=function(_,f) RELOJ=f end
SOUNDKIT={} SONIDOS={} function PlaySound(s) SONIDOS[#SONIDOS+1]=s or 0; return true end
COMBATE=false function InCombatLockdown() return COMBATE end
-- Menú: apunta las entradas para poder pulsarlas.
MenuUtil={CreateContextMenu=function(dueno,generador)
  MENU={}
  local function E(t) return function(_,texto,a,b) local e={tipo=t,texto=texto,a=a,b=b,activo=true}; e.SetEnabled=function(s,v) s.activo=v end; MENU[#MENU+1]=e; return e end end
  generador(dueno,{CreateTitle=E("titulo"),CreateButton=E("boton"),CreateCheckbox=E("casilla"),CreateRadio=E("radio"),CreateDivider=E("linea"),SetScrollMode=function(_,n) assert(type(n)=="number") end})
end}
SlashCmdList={}
-- Opciones > Addons: apunta los ajustes y comprueba los tipos.
AJUSTES={}
Settings={VarType={String="string",Boolean="boolean"}}
function Settings.RegisterVerticalLayoutCategory(n) return {nombre=n,GetID=function() return 77 end} end
function Settings.RegisterProxySetting(c,var,tipo,nombre,def,lee,pon) assert(c.nombre and type(var)=="string" and type(def)==tipo and type(lee())==tipo and nombre) local a={def=def,lee=lee,pon=pon}; AJUSTES[var]=a; return a end
function Settings.CreateControlTextContainer() local d={} return {Add=function(_,v,l,t) assert(v and l) d[#d+1]={value=v,label=l} end,GetData=function() return d end} end
function Settings.CreateDropdown(_,a,op) a.op=op() end
function Settings.CreateCheckbox(_,a) assert(type(a.def)=="boolean") end
function Settings.RegisterAddOnCategory(c) REGISTRADA=c end
function Settings.OpenToCategory(id) ABIERTA=id end
CHAT={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,t) t=t:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""); CHAT[#CHAT+1]=t; print(t) end}
Enum={UIMapType={Cosmic=0,World=1,Continent=2,Zone=3,Dungeon=4,Micro=5,Orphan=6}}
MAPAS={}
C_Map={}
function C_Map.GetMapInfo(m) if m==0 then return nil end
 if MAPAS[m] then return MAPAS[m] end
 local cont=(m==1414 or m==1415) and 2 or (m==947 and 1)
 return {mapID=m,name="Mapa"..m,mapType=cont or ((m>=1400 and m<2000) and 3 or (m<400 and 4 or 3)),parentMapID=(m<1400 and 0 or (m>=1416 and m<=1437 or m==1453 or m==1455 or m==1458) and 1415 or 1414)} end
MAPA_JUGADOR=1413
function C_Map.GetBestMapForUnit() return MAPA_JUGADOR end
AREAS={}
function C_Map.GetAreaInfo(a) return AREAS[a] end
TEXTO_ZONA=""
function GetRealZoneText() return TEXTO_ZONA end
INSTANCIA={"","none",0,"",0,0,false,1}
function GetInstanceInfo() return unpack(INSTANCIA,1,8) end
LOG={} HECHAS={} ENMAPA={} SUPER=0 BOLSAS={}
C_SuperTrack={GetSuperTrackedQuestID=function() return SUPER end}
C_Item={GetItemCount=function(i) return BOLSAS[i] or 0 end,GetItemNameByID=function() end,GetItemIconByID=function(i) return i end}
UISpecialFrames={} tinsert=table.insert NORMAL_FONT_COLOR={r=1,g=.82,b=0} ERRORES={} UIErrorsFrame={AddMessage=function(_,t) ERRORES[#ERRORES+1]=t end}
function tContains(t,v) for _,x in ipairs(t) do if x==v then return true end end return false end
C_QuestLog={}
local function por(q) for _,e in ipairs(LOG) do if e.questID==q then return e end end end
function C_QuestLog.GetNumQuestLogEntries() local n=0 for _,e in ipairs(LOG) do if not e.isHeader then n=n+1 end end return #LOG,n end
function C_QuestLog.GetInfo(i) return LOG[i] end
SEGUIDAS={} CAMBIOS=0
NIVELES={} function C_QuestLog.GetQuestDifficultyLevel(q) return NIVELES[q] or 0 end
local function pos(q) for i,x in ipairs(SEGUIDAS) do if x==q then return i end end end
function C_QuestLog.GetQuestWatchType(q) return pos(q) and 1 or nil end
function C_QuestLog.GetNumQuestWatches() return #SEGUIDAS end
function C_QuestLog.GetQuestIDForQuestWatchIndex(i) return SEGUIDAS[i] end
function C_QuestLog.IsComplete(q) return por(q).completa or false end
function C_QuestLog.IsFailed() return false end
function C_QuestLog.IsQuestFlaggedCompleted(q) return HECHAS[q] or false end
function C_QuestLog.GetQuestObjectives(q) return por(q).obj end
function C_QuestLog.GetQuestsOnMap(m) return ENMAPA[m] end
function C_QuestLog.AddQuestWatch(q) assert(not COMBATE,"en combate"); CAMBIOS=CAMBIOS+1; if #SEGUIDAS>=25 then return false end if not pos(q) then table.insert(SEGUIDAS,1,q); EVENTO("QUEST_WATCH_LIST_CHANGED",q,true) end return true end
-- Como Blizzard_QuestSuperTracking.lua: al dejar de seguir la activa, se apaga su flecha (al momento o después).
DIFERIDO=false AVISOS={}
local function avisar(q) if q==SUPER then SUPER=0 end EVENTO("QUEST_WATCH_LIST_CHANGED",q,false) end
function REPARTIR() local v=AVISOS; AVISOS={}; for _,q in ipairs(v) do avisar(q) end end
function C_QuestLog.RemoveQuestWatch(q) assert(not COMBATE,"en combate"); CAMBIOS=CAMBIOS+1; local i=pos(q) if i then table.remove(SEGUIDAS,i); if DIFERIDO then AVISOS[#AVISOS+1]=q else avisar(q) end end return i~=nil end
C_SuperTrack.SetSuperTrackedQuestID=function(q) SUPER=q; EVENTO("SUPER_TRACKING_CHANGED") end
-- Narración de las misiones: DIALOGO es la ventana abierta con un personaje.
DIALOGO={} NOMBRE="Ana"
function UnitName() return NOMBRE end
function UnitGUID(u) return u=="questnpc" and DIALOGO.guid or nil end
function strsplit(sep,s) local t={} for x in (s..sep):gmatch("(.-)%"..sep) do t[#t+1]=x end return unpack(t) end
function GetQuestID() return DIALOGO.id or 0 end
function GetTitleText() return DIALOGO.titulo or "" end
function GetQuestText() return DIALOGO.texto or "" end
function GetObjectiveText() return DIALOGO.objetivos or "" end
function GetProgressText() return DIALOGO.progreso or "" end
function GetRewardText() return DIALOGO.final or "" end
function GetQuestLogQuestText(i) local e=LOG[i]; return e.texto or "",e.objetivos or "" end
CLASE={"Druida","DRUID",11} RAZA={"Tauren","Tauren",6} NIVEL=25
function UnitClassBase() return CLASE[2],CLASE[3] end
function UnitClass() return unpack(CLASE) end
function UnitRace() return unpack(RAZA) end
SEXO=2 function UnitSex() return SEXO end
function UnitLevel() return NIVEL end
-- El registro del juego, unido al mapa: lista, ficha y los títulos de las misiones que se ven en ella.
BACK="Atrás" GRAY_FONT_COLOR={r=.5,g=.5,b=.5} HIGHLIGHT_FONT_COLOR={r=1,g=1,b=1}
function GetQuestDifficultyColor() return {r=1,g=1,b=0} end
QuestMapFrame=NuevoMarco(UIParent); QuestMapFrame.QuestsFrame=NuevoMarco(QuestMapFrame)
QuestScrollFrame=NuevoMarco(QuestMapFrame.QuestsFrame)
function QuestScrollFrame:GetParent() return QuestMapFrame.QuestsFrame end
QuestMapFrame.DetailsFrame=NuevoMarco(QuestMapFrame.QuestsFrame); QuestMapFrame.DetailsFrame.visto=false
QuestMapFrame.DetailsFrame.BackFrame=NuevoMarco(QuestMapFrame.DetailsFrame)
function hooksecurefunc(n,h) local v=_G[n]; _G[n]=function(...) v(...); h(...) end end
function QuestMapFrame_ShowQuestDetails(q) QuestMapFrame.DetailsFrame.questID=q; QuestScrollFrame:Hide(); QuestMapFrame.DetailsFrame:Show() end
function QuestMapFrame_CloseQuestDetails() QuestScrollFrame:Show(); QuestMapFrame.DetailsFrame:Hide(); QuestMapFrame.DetailsFrame.questID=nil end
PLEGADAS={} DESPLEGADAS={} function ExpandQuestHeader(i) DESPLEGADAS[#DESPLEGADAS+1]=i end
function QuestLogQuests_GetQuestButton(q) if not por(q) or PLEGADAS[q] then return nil end local b=NuevoMarco(QuestScrollFrame); b.s.OnClick=function() QuestMapFrame_ShowQuestDetails(q) end return b end
MARCA=nil ABIERTO=nil
UiMapPoint={CreateFromCoordinates=function(m,x,y) assert(m and x>=0 and x<=1 and y>=0 and y<=1) return {uiMapID=m,position={x=x,y=y}} end}
function C_Map.CanSetUserWaypointOnMap() return true end
function C_Map.SetUserWaypoint(p) MARCA=p end
function C_Map.GetUserWaypoint() return MARCA end
function C_Map.ClearUserWaypoint() MARCA=nil end
function C_Map.OpenWorldMap(m) assert(not COMBATE,"abrir el mapa en combate"); ABIERTO=m end
