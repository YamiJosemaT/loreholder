-- Logros: qué cuenta en cada zona, cuándo se consigue, la ventana, los resúmenes y los tesoros.
local ns,Q=LH,QuestDB
local L=ns.L
local fallos=0
local function debe(cond,que) print((cond and "  [OK] " or "  [FALLO] ")..que); if not cond then fallos=fallos+1 end end
print("\n== logros")
FACCION="Alliance"; CLASE={"Druida","DRUID",11}; RAZA={"Elfo de la noche","NightElf",4}; NIVEL=60; COMBATE=false
MAPAS[1439]={mapID=1439,name="Costa Oscura",mapType=3,parentMapID=1414}; MAPA_JUGADOR=1439; INSTANCIA={"","none",0,"",0,0,false,1}
LOG={}; HECHAS={}; SEGUIDAS={}; SUPER=0; BOLSAS={}; CHAT={}; ERRORES={}; LoreHolderCharDB.logros={}
local function limpiar() ns.OlvidarProgreso() end
local AREA=40 -- Páramos de Poniente: zona sin ruta
local function completar(area,menos) for _,c in ipairs(ns.VistaDeLore(area,{}).capitulos) do for _,f in ipairs(c.filas) do if f.cuenta and f.id~=menos then HECHAS[f.id]=true end end end end

limpiar(); local p=ns.ProgresoDeZona(AREA); debe(p.total>10 and p.hechas==0 and not ns.LogroDeZona(AREA),"zona sin empezar: 0 de "..p.total)
local malas=0 for q in pairs(p.misiones) do if (Q.requiredClasses(q) or 0)~=0 or (Q.specialFlags(q) or 0)%2==1 or Q.requiredSkill(q) then malas=malas+1 end end
debe(malas==0,"no exige misiones de clase, repetibles ni de profesión")
do local v=ns.VistaDeLore(AREA,{}); local s=v.capitulos[#v.capitulos]; local dentro=0 for _,f in ipairs(s.filas) do if p.misiones[f.id]~=nil then dentro=dentro+1 end end
debe(s.aparte and s.total>0 and dentro==0,"las sueltas no cuentan para el logro, pero llevan su cuenta ("..s.total..")")
local vacias=0 for _,cual in ipairs({"kalimdor","este","mazmorras"}) do for _,z in ipairs(ns.ZonasDeCategoria(cual)) do local w=ns.VistaDeLore(z.area,{}); local k=w.capitulos[#w.capitulos]; 
if w.total==0 then vacias=vacias+1 end if cual=="mazmorras" and k and k.aparte then vacias=vacias+1 end end end debe(vacias==0,"ninguna zona sin nada que contar, y en las mazmorras cuentan todas") end
local una=next(p.misiones)
QuestieLoader={ImportModule=function() return {hiddenQuests={[una]=true}} end}; limpiar(); debe(ns.ProgresoDeZona(AREA).total==p.total-1,"ni las que Questie sabe que no se pueden hacer")
QuestieLoader={ImportModule=function() return {hiddenQuests={[una]="HIDE_ON_MAP"}} end}; limpiar(); debe(ns.ProgresoDeZona(AREA).total==p.total,"las que solo oculta en el mapa, sí"); QuestieLoader=nil

-- Conseguirlo jugando: la última que falta
limpiar(); local ultima; for q in pairs(p.misiones) do if not next(Q.exclusiveTo(q) or {}) then ultima=q end end
completar(AREA,ultima); completar(AREA,ultima); limpiar(); p=ns.ProgresoDeZona(AREA); debe(p.hechas==p.total-1 and not ns.LogroDeZona(AREA),"falta una")
SONIDOS={}; EVENTO("QUEST_TURNED_IN",ultima); local si,fecha=ns.LogroDeZona(AREA)
debe(si and fecha and fecha:match("^%d%d%d%d%-%d%d%-%d%d$") and LoreHolderAviso:IsShown() and #SONIDOS==1 and SONIDOS[1]==12891 and #CHAT==1 and #ERRORES==0,"al entregarla: logro con fecha, un solo aviso y su sonido: "..tostring(LoreHolderAviso.nombre.dicho))
EVENTO("QUEST_TURNED_IN",ultima); debe(#SONIDOS==1,"no se repite"); LoreHolderAviso.salida.s.OnFinished(); debe(not LoreHolderAviso:IsShown(),"y se va solo")
HECHAS={}; limpiar(); debe(ns.LogroDeZona(AREA),"no se pierde si luego hay más misiones")
LoreHolderCharDB.logros={}; completar(38); completar(38); limpiar(); ns.ProgresoDeZona(38); si,fecha=ns.LogroDeZona(38); debe(si and not fecha and #SONIDOS==1,"completa desde antes: logro sin fecha y sin aviso")
-- El aviso: por turnos, encima de los del juego, y con los dos clics
do SONIDOS={}; SlashCmdList.LOREHOLDER("aviso"); local v=LoreHolderAviso
debe(v:IsShown() and #SONIDOS==1 and v.categoria=="kalimdor" and v.icono.textura:find("Kalimdor") and next(LoreHolderCharDB.logros)==38,"aviso de prueba, con su icono y sin apuntar logros")
debe(v.puntos[1][2]==AlertFrame and v.puntos[1][3]=="BOTTOM","sin otros avisos, en el sitio del juego")
local otro=NuevoMarco(UIParent); AlertFrame.alertFrameSubSystems={{alertFramePool={EnumerateActive=function() return pairs{[otro]=true} end}}}
CUADRO(); debe(#v.puntos==1 and v.puntos[1][2]==otro and v.puntos[1][3]=="TOP","si sale uno del juego, encima de él")
otro:Hide(); CUADRO(); debe(v.puntos[1][2]==AlertFrame,"y al irse, baja"); AlertFrame.alertFrameSubSystems={}
v:Pulsar("RightButton"); debe(v:IsShown() and v.categoria=="mazmorras" and #SONIDOS==2,"clic derecho: se cierra y sale el siguiente")
COMBATE=true; v:Pulsar(); debe(not v:IsShown() and LoreHolderLogros:IsShown(),"clic: abre la ventana, también en combate"); COMBATE=false; ns.AbrirLogros("mundo"); LoreHolderLogros:Hide() end
-- Una zona con ruta: la misión de su mazmorra cuenta en las dos, y en la suma una sola vez
HECHAS={}; LoreHolderCharDB.logros={}; limpiar(); local a=ns.AreasDeMision(971); debe(a[148] and a[719],"la de Brazanegra cuenta en la mazmorra y en Costa Oscura")
local s=ns.ProgresoTotal{{area=148},{area=719}}; debe(s.total<ns.ProgresoDeZona(148).total+ns.ProgresoDeZona(719).total,"en la suma, una vez: "..s.total)

-- Resúmenes
print("\n== resúmenes")
local faltan,cuantos={},0
for _,cual in ipairs{"kalimdor","este","mazmorras"} do for _,bando in ipairs{"Alliance","Horde"} do FACCION=bando; RAZA=bando=="Horde" and {"Tauren","Tauren",6} or {"Elfo de la noche","NightElf",4}
  for _,z in ipairs(ns.ZonasDeCategoria(cual)) do local t=ns.ResumenDeZona(z.area); if t then cuantos=cuantos+1; if #t<40 or t:find("%$") then faltan[#faltan+1]=z.area.." raro" end else faltan[#faltan+1]=z.nombre.." ["..z.area.."]" end end end end
FACCION="Alliance"; RAZA={"Elfo de la noche","NightElf",4}; print("    con resumen",cuantos,"sin él",table.concat(faltan,", "))
debe(next(ns.RESUMENES)==nil or cuantos>0,"los resúmenes se leen")
local antes=ns.RESUMENES[AREA]; ns.RESUMENES[AREA]={comun={es="Común.",en="Common."},alianza={es="Bando A.",en="Side A."},horda={es="Bando H.",en="Side H."}}
debe(ns.ResumenDeZona(AREA)==(IDIOMA=="esES" and "Común.\n\nBando A." or "Common.\n\nSide A."),"lo común y lo de tu bando, en tu idioma")

-- La ventana
print("\n== ventana de logros")
local function CUADROS(n) for _=1,n or 200 do CUADRO() end end
local function tarjetas() local t={} for _,f in ipairs(MARCOS) do if f.datos and f:IsVisible() then t[#t+1]=f end end return t end
local function tarjeta(clave) for _,f in ipairs(tarjetas()) do if f.datos.clave==clave then return f end end end
QuestMapFrame:Hide(); HECHAS={}; LoreHolderCharDB.logros={}; SlashCmdList.LOREHOLDER("logros"); debe(LoreHolderLogros and LoreHolderLogros:IsShown(),"/loreholder logros la abre")
local t0=debugprofilestop(); CUADROS(); debe(#tarjetas()==3 and tarjeta("kalimdor") and tarjeta("mazmorras"),"todo el mundo: Kalimdor, Reinos del Este y mazmorras (ms "..math.floor(debugprofilestop()-t0)..")")
debe(tContains(UISpecialFrames,"LoreHolderLogros"),"se cierra con Escape")
do local b=LoreHolderLogros.categorias.este; local antes=b.brillo:IsShown(); b.s.OnEnter(b); local dentro=b.brillo:IsShown() and b.texto:IsShown(); b.s.OnLeave(b)
debe(not antes and dentro and not b.brillo:IsShown(),"el brillo de las categorías, solo con el ratón encima") end
do local function hay(cual) for _,z in ipairs(ns.ZonasDeCategoria(cual)) do if z.area==16593 then return true end end end
local n=0 for _,z in ipairs(LoreHolderLogros.zonas) do if z.area==16593 then n=n+1 end end
debe(hay("kalimdor") and hay("este") and not hay("mazmorras") and n==1,"Isla de Zephras: en los dos continentes, y una sola vez en el total") end
tarjeta("este"):Pulsar(); CUADROS(3); local w=tarjeta(AREA); debe(w and #tarjetas()>15 and not w.datos.hecho and w.barra:IsShown() and not w.datos.largo,"clic en un continente: sus zonas; sin completar no se lee el resumen ("..#tarjetas()..")")
COMBATE=true; CHAT={}; w:Pulsar(); debe(#CHAT==1,"en combate no abre el mapa, y lo dice"); COMBATE=false
ABIERTO=nil; QuestMapFrame:Show(); w:Pulsar(); CUADROS(3); debe(ABIERTO==1436 and LoreHolderPanel:IsVisible() and LoreHolderPanel.area==AREA,"clic en una zona: sus misiones en el registro")
completar(AREA); completar(AREA); LoreHolderLogros:Hide(); LoreHolderLogros:Show(); CUADROS(); w=tarjeta(AREA); debe(w.datos.hecho and w.marca:IsShown() and w.datos.largo and not w.texto.dicho:find("Bando A",1,true) and not w.texto.dicho:find("Side A",1,true),"completa: marcada, plegada")
w:Pulsar(); CUADROS(3); w=tarjeta(AREA); debe(w.texto.dicho==ns.ResumenDeZona(AREA) and w.arriba:IsShown() and not w.fondo:IsShown(),"clic: se lee el resumen"); w.s.OnEnter(w); w:Pulsar(); CUADROS(3); debe(tarjeta(AREA).fondo:IsShown(),"otro clic: se pliega")
ns.RESUMENES[AREA]=antes
for _,tipo in ipairs(ns.TIPOS_DE_TESORO) do ns.AbrirLogros(tipo); CUADROS(3); debe(#tarjetas()>0,"tesoros, "..tipo..": "..#tarjetas()); for _,x in ipairs(tarjetas()) do x.s.OnEnter(x); if x.datos.largo then x:Pulsar(); CUADROS(3) end end end
ns.AlternarLogros(); debe(not LoreHolderLogros:IsShown(),"se cierra"); LoreHolder_AlPulsarCompartimento(nil,"LeftButton"); debe(LoreHolderLogros:IsShown(),"y se abre desde el menú de addons"); LoreHolderLogros:Hide()

-- Tesoros
print("\n== tesoros")
local reales=ns.TESOROS; HECHAS={}; BOLSAS={}
ns.TESOROS={{id="a",tipo="mascota",nombre={es="Huevo",en="Egg"},objeto=11474,zona=357,misiones={4298},nota={es="x",en="x"}},{id="b",tipo="mascota",faccion="horda",nombre={es="y",en="y"},nota={es="y",en="y"}},
 {id="c",tipo="secreto",nombre={es="z",en="z"},punto={148,40,50},nota={es="z",en="z"}}}
local l=ns.TesorosDeTipo("mascota"); debe(#l==1 and l[1].mision==4298 and not l[1].hecho,"solo los de tu facción")
local paso=ns.PasoHacia(4298); debe(paso and paso~=4298,"la cadena: ahora toca "..tostring(paso and Q.name(paso))); MARCA=nil; ns.MarcarTesoro(l[1]); debe(MARCA,"y se marca quién la da")
HECHAS[4298]=true; debe(ns.TesorosDeTipo("mascota")[1].hecho and ns.PasoHacia(4298)==nil,"hecha: conseguido"); HECHAS={}; BOLSAS[11474]=1; debe(ns.TesorosDeTipo("mascota")[1].hecho,"o si lo llevas encima"); BOLSAS={}
MARCA=nil; ns.MarcarTesoro(ns.TesorosDeTipo("secreto")[1]); debe(MARCA and MARCA.uiMapID==1439 and MARCA.position.x==0.4,"un secreto con sitio exacto se marca en él")
ns.TESOROS=reales
local sin={} for _,t in ipairs(reales) do for _,q in ipairs(t.misiones or {}) do local ok=pcall(ns.PasoHacia,q); if not ok then sin[#sin+1]=t.id end end end debe(#sin==0,"todos los tesoros: su cadena se sigue sin errores "..table.concat(sin,", "))
-- Icono del minimapa
debe(AJUSTES.LOREHOLDER_ICONOMINIMAPA.lee()==true,"icono del minimapa: activado de serie"); AJUSTES.LOREHOLDER_ICONOMINIMAPA.pon(false); AJUSTES.LOREHOLDER_ICONOMINIMAPA.pon(true)
print("\nFALLOS:",fallos)
FALLOS=fallos>0
