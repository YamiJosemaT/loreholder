EVENTO("ADDON_LOADED","OtroAddon"); EVENTO("ADDON_LOADED","LoreHolder"); EVENTO("PLAYER_LOGIN")
local ns,Q=LH,QuestDB; assert(ns.BD())
local function cab(t) return {isHeader=true,title=t} end
local function mis(q,hechos,completa) -- hechos: lista de true/false por linea
  local o={} for i,h in ipairs(hechos or {}) do o[i]=type(h)=="table" and h or {type="item",finished=h} end
  return {questID=q,title=Q.name(q) or "Desconocida",obj=o,completa=completa}
end
AREAS={[17]="Los Baldíos",[718]="Cuevas de los Lamentos",[1581]="Las Minas de la Muerte"}
MAPAS[1413]={mapID=1413,name="Los Baldíos",mapType=3,parentMapID=1414}
MAPAS[1440]={mapID=1440,name="Vallefresno",mapType=3,parentMapID=1414}
MAPAS[9001]={mapID=9001,name="Cueva",mapType=5,parentMapID=1413}
local function orden(t) print("\n>>> /loreholder "..t); CHAT={}; SlashCmdList.LOREHOLDER((t:match("^zona") or t:match("^registro") or t:match("^mazmorra") or t:match("^dungeon")) and "informe "..t or t); return table.concat(CHAT,"\n") end
local fallos=0
local function debe(cond,que) print((cond and "  [OK] " or "  [FALLO] ")..que); if not cond then fallos=fallos+1 end end
-- parte elegida / descartada
local L=ns.L
local function pos(s,clave) return s:find(L[clave]:match("^[^%%]+"),1,true) end -- hasta el primer %d o %s
local function partes(s) local i=pos(s,"LEFT_OUT") return i and s:sub(1,i-1) or "",i and s:sub(i) or "" end
local function hay(s,q) return s:find("["..q.."]",1,true)~=nil end
-- mision de otra zona que se entrega en Baldios
local ajena
for _,q in ipairs(Q.GetAllIds()) do
  local z=Q.zoneOrSort(q)
  if z and z>0 and z~=17 and not ns.MazmorraDeArea(z) and #(Q.objectives(q) and Q.objectives(q)[1] or {})==1 then
    local f=Q.finishedBy(q)[1]
    if f and f[1] and NpcDB.friendlyToFaction(f[1])=="H" and (NpcDB.spawns(f[1]) or {})[17] and Q.name(q) then ajena=q break end
  end
end
print("misión ajena entregada en Baldíos:",ajena,Q.name(ajena),Q.zoneOrSort(ajena))
LOG={cab("Los Baldíos"),mis(865,{false}),mis(870,{false}),mis(6382,{},false),cab("Cuevas de los Lamentos"),mis(914,{true,true,false,false}),mis(1487,{{type="monster",finished=false},{type="monster",finished=true},{type="monster",finished=true},{type="monster",finished=true}}),cab("Vallefresno"),mis(1007,{false}),cab("Otra"),mis(ajena,{{type="monster",finished=true}},true),mis(999999,{false})}
SUPER=1007
local s=orden("zona"); local a,b=partes(s)
debe(hay(a,865),"865 cuernos de raptor: objetivo en Baldíos")
debe(hay(a,870),"870 Charcas: evento en Baldíos")
debe(hay(a,ajena),"misión de otra zona lista para entregar en Baldíos")
debe(hay(a,914),"914 de las Cuevas: sale por la entrada")
debe(hay(b,1007) and b:find("[1007] "..L.R_ACTIVE,1,true),"1007 de Vallefresno: fuera, y marcada como activa")
debe(hay(b,999999) and pos(b,"R_NOT_IN_DB"),"misión desconocida: fuera, con aviso")
orden("entradas")
a,b=partes(orden("zona")); debe(hay(b,1487) and pos(b,"R_DUNGEON_OFF") and hay(a,865) and hay(a,870),"entradas desactivadas: 1487 fuera, el resto igual")
local guardada=LOG[7]; LOG[7]=mis(1487,{true,true,true,true},true)
debe(ns.Estado(1487).entrega.mapas[1413]~=nil and hay((partes(orden("zona"))),1487),"entradas desactivadas: 1487 lista para entregar en Baldíos sí sale"); LOG[7]=guardada
debe(hay(orden("mazmorra"),1487),"1487 sigue saliendo al seguir la mazmorra")
orden("entradas"); debe(hay((partes(orden("zona"))),1487),"entradas activadas otra vez")
LOG[11]=mis(ajena,{{type="monster",finished=false}},false)
a,b=partes(orden("zona")); debe(hay(b,ajena) or hay(a,ajena),"la misma sin terminar: clasificada")
ENMAPA[1413]={{questID=999999,mapID=1413}}; MAPA_JUGADOR=9001
a,b=partes(orden("zona")); debe(hay(a,999999) and pos(a,"R_ONLY_GAME") and hay(a,865),"desde una cueva, y misión que solo conoce el juego")
MAPA_JUGADOR=1414; TEXTO_ZONA="Los Baldíos"
a,b=partes(orden("zona")); debe(hay(a,865),"el juego solo da el continente: zona por nombre")
MAPA_JUGADOR=nil; TEXTO_ZONA="Nada"; debe(pos(orden("zona"),"NO_MAP"),"sin mapa: aviso")
s=orden("mazmorra"); debe(hay(s,865) and s:find("[865] ("..L.R_CHAIN:format(1,Q.name(1491)),1,true),"865 lleva a las Cuevas (1 paso)"); debe(hay(s,914),"914 en la mazmorra"); debe(hay(s,870),"870 lleva a las Cuevas por la cadena de los oasis"); debe(not hay(s,1007),"1007 no es de mazmorra")
HECHAS[1491]=true; s=orden("mazmorra lamentos"); debe(not hay(s,865),"destino ya completado: 865 no sale"); HECHAS={}
INSTANCIA={"Cuevas de los Lamentos","party",1,"",5,0,false,43}
s=orden("zona"); debe(hay(s,914) and hay(s,865) and not hay(s,1007),"dentro de la instancia: regla de mazmorra")
INSTANCIA={"","none",0,"",0,0,false,1}
s=orden("registro baldios"); debe(hay(s,865) and hay(s,870) and not hay(s,914),"registro sin acento")
s=orden("registro VALLEFRESNO"); debe(hay(s,1007),"registro en mayúsculas"); orden("registro"); debe(pos(orden("registro xyz"),"NOT_FOUND"),"sin coincidencia")
orden("")
LOG={cab("Páramos de Poniente"),mis(65,{}),mis(142,{false})}; FACCION="Alliance"
s=orden("dungeon"); debe(s:find("[65] ("..L.R_CHAIN:format(6,Q.name(166)),1,true),"Defias 65: 6 pasos hasta las Minas"); debe(s:find("[142] ("..L.R_CHAIN:format(2,Q.name(166)),1,true),"Defias 142: 2 pasos")
debe(#LoreHolderDB.informes>5 and not LoreHolderDB.informes[1].lineas[1]:find("|c"),"informes guardados sin colores")
-- Caso de referencia: misión de Sierra Espolón que se entrega en Los Baldíos, estando en Los Baldíos
FACCION="Horde"; MAPA_JUGADOR=1413; ENMAPA={}; SUPER=0
for _,lista in ipairs{true,false} do
  LOG={cab("Los Baldíos"),mis(870,{false}),cab("Sierra Espolón"),mis(1062,{{type="monster",finished=lista}},lista)}
  local caso=lista and "terminada" or "sin terminar"
  debe(hay((partes(orden("zona"))),1062)==lista,caso..": zona actual (Baldíos) "..(lista and "sí" or "no"))
  debe(hay(orden("registro espolon"),1062),caso..": sale en Sierra Espolón")
  debe(not hay(orden("registro baldios"),1062),caso..": no sale en Los Baldíos")
end
-- Seguimiento de verdad
print("\n== seguimiento")
debe(CAMBIOS==0,"los informes no han tocado el seguimiento")
local function cmd(t) print("\n>>> "..t); CHAT={}; SlashCmdList.LOREHOLDER(t); return table.concat(CHAT,"\n") end
local function son(...) local t={...}; if #t~=#SEGUIDAS then return false end for i,q in ipairs(t) do if SEGUIDAS[i]~=q then return false end end return true end
LOG={cab("Los Baldíos"),mis(865,{false}),mis(870,{false}),cab("Cuevas de los Lamentos"),mis(1487,{{type="monster",finished=false},{type="monster",finished=true},{type="monster",finished=true},{type="monster",finished=true}}),cab("Vallefresno"),mis(1007,{false}),cab("Sierra Espolón"),mis(1062,{{type="monster",finished=false}})}
SEGUIDAS={1062,1007,865}; SUPER=1007
cmd("zona"); debe(son(1007,865,870,1487) and SUPER==1007,"zona: sustituye, y la activa (de otra zona) la primera y con su flecha")
local n0=CAMBIOS; cmd("zona"); debe(CAMBIOS==n0,"repetir la misma selección no cambia nada")
DIFERIDO=true; cmd("registro espolon"); REPARTIR(); debe(son(1007,1062) and SUPER==1007,"registro: sustituye a la anterior; flecha devuelta aunque el juego avise tarde"); DIFERIDO=false
SEGUIDAS={1062,1007}; local ant=LoreHolderCharDB.anterior; cmd("registro espolon"); debe(son(1007,1062) and SUPER==1007 and LoreHolderCharDB.anterior==ant,"misma selección con la activa al fondo: solo la sube")
cmd("anterior"); debe(son(1007,865,870,1487),"anterior: vuelve"); cmd("anterior"); debe(son(1007,1062),"anterior otra vez: deshace")
cmd("mazmorra lamentos"); debe(son(1007,865,870,1487),"mazmorra con pasos previos")
cmd("registro xyz"); debe(son(1007,865,870,1487),"nombre desconocido: no toca nada")
LOG[3]=nil; LOG={cab("Vallefresno"),mis(1007,{false})}; SEGUIDAS={1007}; SUPER=0; MAPA_JUGADOR=1413
cmd("zona"); debe(son(1007),"zona sin misiones: no vacía el rastreador")
LOG={cab("Los Baldíos"),mis(865,{false}),mis(870,{false})}; SEGUIDAS={865}; COMBATE=true
cmd("zona"); debe(son(865),"en combate espera"); COMBATE=false; EVENTO("PLAYER_REGEN_ENABLED"); debe(son(865,870),"al salir de combate, se aplica")
EVENTO("PLAYER_REGEN_ENABLED"); debe(son(865,870),"y solo una vez")
LOG={cab("Muchas")}; SEGUIDAS={}; for i=1,30 do LOG[#LOG+1]=mis(700000+i,{false}) end; SUPER=700030
cmd("registro muchas"); debe(#SEGUIDAS==25 and SEGUIDAS[1]==700030,"más de 25: se respeta el límite, con la activa dentro")
-- Con el panel de Questie: su lista manda y las funciones del juego la mantienen al día
LOG={cab("Los Baldíos"),mis(865,{false}),cab("Vallefresno"),mis(1007,{false}),mis(6382,{})}; SEGUIDAS={}; SUPER=0
Questie={db={profile={trackerEnabled=true,autoTrackQuests=true},char={AutoUntrackedQuests={},TrackerFocus=1007}}}
local aA,aR=C_QuestLog.AddQuestWatch,C_QuestLog.RemoveQuestWatch
C_QuestLog.AddQuestWatch=function(q) aA(q); Questie.db.char.AutoUntrackedQuests[q]=nil end
C_QuestLog.RemoveQuestWatch=function(q) aR(q); Questie.db.char.AutoUntrackedQuests[q]=true end
cmd("zona"); local nu=Questie.db.char.AutoUntrackedQuests
debe(nu[6382] and not nu[865] and not nu[1007],"Questie: quita la que solo seguía él y respeta su misión enfocada")
C_QuestLog.AddQuestWatch,C_QuestLog.RemoveQuestWatch=aA,aR; Questie=nil

print("\n== botones")
local botones={} for _,f in ipairs(MARCOS) do if f.tipo=="Button" and f.padre==LoreHolderBarra then table.insert(botones,1,f) end end
debe(#botones==3,"tres botones")
local function pulsar(i,raton) MENU=nil; botones[i].s.OnEnter(botones[i]); botones[i].s.OnMouseDown(botones[i]); botones[i].s.OnMouseUp(botones[i]); botones[i].s.OnClick(botones[i],raton or "LeftButton") end
local function entrada(t) for _,e in ipairs(MENU) do if e.texto and e.texto:find(t,1,true) then return e end end end
LOG={cab("Los Baldíos"),mis(865,{false}),mis(870,{false}),cab("Sierra Espolón"),mis(1062,{{type="monster",finished=false}})}; SEGUIDAS={}; SUPER=0
pulsar(1); debe(son(865,870) and not MENU,"botón de zona")
pulsar(2); entrada("Sierra Espolón").a(); debe(son(1062),"desplegable de zonas")
pulsar(3); entrada("Cuevas de los Lamentos").a(); debe(son(865,870),"desplegable de mazmorras")
pulsar(2,"RightButton"); entrada(L.MENU_PREVIOUS).a(); debe(son(1062),"clic derecho: selección anterior")
local c=entrada(L.MENU_ENTRANCES); local v=c.a(); c.b(); debe(c.a()~=v,"clic derecho: casilla de mazmorras"); c.b()
LOG={}; pulsar(2); debe(MENU[2].texto==L.NONE and MENU[2].activo==false,"registro vacío: lo dice")
local B=LoreHolderBarra
RELOJ(); debe(B.puntos[1][2]==ObjectiveTrackerFrame.Header.MinimizeButton and not B.fondo:IsShown(),"en la cabecera de Blizzard")
ObjectiveTrackerFrame.Header.FilterButton:Show(); RELOJ(); debe(B.puntos[1][2]==ObjectiveTrackerFrame.Header.FilterButton,"deja sitio al botón de filtro"); ObjectiveTrackerFrame.Header.FilterButton:Hide()
ObjectiveTrackerFrame:Hide(); RELOJ(); debe(B.puntos[1][2]==UIParent and B.puntos[1][4]==1900 and B.puntos[1][5]==800 and B.fondo:IsShown(),"rastreador escondido: barra propia en el mismo sitio")
Questie_BaseFrame=NuevoMarco(UIParent); RELOJ(); debe(B.puntos[1][2]==Questie_BaseFrame,"panel de Questie: encima de él")
Questie_BaseFrame:Hide(); ObjectiveTrackerFrame:Show(); RELOJ(); debe(B.puntos[1][2]==ObjectiveTrackerFrame.Header.MinimizeButton,"vuelve a la cabecera")
print("\n== cambios de zona y opciones")
debe(REGISTRADA and AJUSTES.LOREHOLDER_MODOZONA.lee()=="auto" and AJUSTES.LOREHOLDER_MODOMAZMORRA.lee()=="auto" and #AJUSTES.LOREHOLDER_MODOZONA.op==3,"opciones registradas, automático de serie")
local claves=true for _,k in ipairs{"ASK","ON_ZONE","ON_DUNGEON","MODE_auto","MODE_preguntar","MODE_nada","MENU_OPTIONS"} do claves=claves and rawget(L,k)~=nil end; debe(claves,"textos nuevos presentes")
local function pasar(s) local v=ESPERAS; ESPERAS={}; for _,e in ipairs(v) do if e[1]<=s then e[2]() else ESPERAS[#ESPERAS+1]=e end end end
local function ir(m,n) MAPA_JUGADOR=m; EVENTO("ZONE_CHANGED_NEW_AREA"); if not n then pasar(3) end end
local BAL,ESP
LOG={cab("Los Baldíos"),mis(865,{false}),mis(870,{false}),cab("Vallefresno"),mis(1007,{false})}; SUPER=0; pasar(99); pasar(99); LoreHolderCharDB.lugar=nil
MAPAS[1500]={mapID=1500,name="Vacía",mapType=3,parentMapID=1414}
SEGUIDAS={1007}; ir(1413); debe(son(1007),"la primera vez solo apunta el sitio")
SEGUIDAS={865,870}; SUPER=870; ir(1500); ir(1413); debe(son(870,865) and SUPER==870,"cambio de zona sin misiones nuevas: sube la activa"); pasar(1); SEGUIDAS={1007}; SUPER=0
ir(1500); debe(son(1007),"automático, zona sin misiones: no toca nada")
ir(1413); debe(son(865,870),"automático: sigue las de la zona nueva")
SEGUIDAS={1007}; EVENTO("PLAYER_ENTERING_WORLD"); pasar(3); debe(son(1007),"recargar en el mismo sitio respeta la elección")
ir(1500,true); ir(1413); debe(son(1007),"cruzar la frontera y volver no hace nada")
ir(1500); COMBATE=true; ir(1413); debe(son(1007),"en combate espera"); COMBATE=false; VOLANDO=true; pasar(3); debe(son(1007),"en vuelo espera"); VOLANDO=false; pasar(3); debe(son(865,870),"y luego lo aplica")
ir(1500); ir(1413,true); cmd("registro vallefresno"); pasar(3); debe(son(1007),"si eliges a mano durante la espera, mandas tú")
AJUSTES.LOREHOLDER_MODOZONA.pon("nada"); ir(1500); ir(1413); debe(son(1007),"desactivado: nada")
INSTANCIA={"Cuevas de los Lamentos","party",1,"",5,0,false,43}; EVENTO("PLAYER_ENTERING_WORLD"); pasar(3); debe(son(865,870),"mazmorra automática con las zonas desactivadas")
INSTANCIA={"Garganta","pvp",1,"",5,0,false,489}; SEGUIDAS={1007}; EVENTO("PLAYER_ENTERING_WORLD"); pasar(3); debe(son(1007) and LoreHolderCharDB.lugar:find("^mazmorra"),"campo de batalla: nada")
INSTANCIA={"","none",0,"",0,0,false,1}
pulsar(1,"RightButton"); local radios={} for _,e in ipairs(MENU) do if e.tipo=="radio" then radios[#radios+1]=e end end
radios[2].b(); debe(#radios==10 and radios[2].a() and not radios[3].a() and radios[4].a() and AJUSTES.LOREHOLDER_MODOZONA.lee()=="preguntar","clic derecho: cambia la zona y no la mazmorra, y las opciones lo ven")
entrada(L.MENU_OPTIONS).a(); debe(ABIERTA==77,"clic derecho: abre las opciones"); ABIERTA=nil; COMBATE=true; cmd("opciones"); debe(not ABIERTA,"en combate no las abre"); COMBATE=false; cmd("options"); debe(ABIERTA==77,"comando de opciones")
ir(1500); ir(1413); local A=LoreHolderPregunta
debe(A and A:IsShown() and son(1007) and A.texto.dicho==L.ASK:format("Los Baldíos",2),"preguntar: sale el recuadro y no cambia nada")
debe(A.puntos[1][2]==ObjectiveTrackerFrame.Header,"en la cabecera del rastreador")
ObjectiveTrackerFrame:Hide(); RELOJ(); debe(A.puntos[1][2]==LoreHolderBarra,"si el rastreador se esconde, va con la barra"); ObjectiveTrackerFrame:Show(); RELOJ()
A.no.s.OnClick(A.no); debe(not A:IsShown() and son(1007),"no: se cierra")
ir(1500); ir(1413); A.si.s.OnClick(A.si); debe(not A:IsShown() and son(865,870),"sí: las sigue")
ir(1500); ir(1413); debe(not A:IsShown(),"si ya las sigues, no pregunta")
pasar(99); pasar(99); SEGUIDAS={1007}; ir(1500); ir(1413); debe(A:IsShown(),"pregunta otra vez"); pasar(15); debe(not A:IsShown() and son(1007),"se va sola")
ir(1500); ir(1413); ir(1500,true); debe(not A:IsShown(),"al irte de la zona se cierra")
print("\n== orden por nivel")
AJUSTES.LOREHOLDER_MODOZONA.pon("nada"); pasar(20)
LOG={cab("Los Baldíos"),mis(865,{false}),mis(870,{false}),mis(1007,{false}),cab("Sierra Espolón"),mis(1062,{false}),mis(6382,{false})}
NIVELES={[865]=20,[870]=12,[1007]=30,[1062]=12,[6382]=-1} -- 6382 sin nivel: el del jugador, 25
SEGUIDAS={6382,1062,1007,870,865}; SUPER=865
pulsar(1,"RightButton"); entrada(L.ORDER_ascendente).b(); debe(son(865,870,1062,6382,1007) and SUPER==865,"ascendente al momento, con la activa la primera")
entrada(L.ORDER_descendente).b(); debe(son(865,1007,6382,870,1062) and entrada(L.ORDER_descendente).a(),"descendente")
pasar(1); pasar(1); local n1=CAMBIOS; EVENTO("ZONE_CHANGED"); pasar(1); pasar(1); debe(CAMBIOS==n1 and #ESPERAS==0,"si ya está en orden no toca nada ni se repite")
SEGUIDAS={870,1062,6382,865,1007}; EVENTO("ZONE_CHANGED"); pasar(1); debe(son(865,1007,6382,870,1062),"el juego la desordena al cambiar de mapa: se rehace"); pasar(1); pasar(1)
C_SuperTrack.SetSuperTrackedQuestID(870); pasar(1); debe(son(870,1007,6382,865,1062) and SUPER==870,"al marcar otra activa, sube"); pasar(1); pasar(1)
C_QuestLog.RemoveQuestWatch(865); C_QuestLog.AddQuestWatch(865); debe(SEGUIDAS[1]==865,"misión nueva: el juego la pone arriba"); pasar(1); debe(son(870,1007,6382,865,1062) and SUPER==870,"y se coloca por nivel, con la activa la primera"); pasar(1); pasar(1)
SEGUIDAS={1062,870}; COMBATE=true; EVENTO("ZONE_CHANGED"); pasar(1); debe(son(1062,870),"en combate no ordena"); COMBATE=false; pasar(1); debe(son(870,1062),"al salir de combate, sí"); pasar(1); pasar(1)
SUPER=0; SEGUIDAS={}; cmd("registro baldios"); debe(son(1007,865,870),"una selección nueva sale ya ordenada"); pasar(1); pasar(1)
AJUSTES.LOREHOLDER_ORDEN.pon("registro"); debe(son(865,870,1007),"opciones: como en el registro"); pasar(1); pasar(1); debe(#ESPERAS==0,"sin temporizadores pendientes"); NIVELES={}
print("\n== textos de las misiones")
local T=LoreHolderDB.textos; for k in pairs(T) do T[k]=nil end
local function ficha(q) return (T[IDIOMA] or {})[q] end
DIALOGO={id=870,titulo="Los oasis",texto="Ana, la ventana de Anabel. «Ana» y Anaé.",objetivos="Ve al oasis.",guid="Creature-0-1-1-1-3338-0001"}
EVENTO("QUEST_DETAIL"); local f=ficha(870)
debe(f.descripcion=="$N, la ventana de Anabel. «$N» y Anaé.","el nombre del personaje pasa a $N, solo como palabra entera")
debe(f.objetivos=="Ve al oasis." and f.da=="Creature:3338" and f.quien.descripcion=="DRUID:Tauren:2" and not f.quien.da,"objetivos, quién la da y clase")
DIALOGO={id=870,titulo="Los oasis",progreso="¿Ya?"}; EVENTO("QUEST_PROGRESS")
DIALOGO={id=870,titulo="Los oasis",final="Bien hecho.",guid="GameObject-0-1-1-1-99-0001"}; EVENTO("QUEST_COMPLETE")
debe(f.progreso=="¿Ya?" and f.final=="Bien hecho." and f.recibe=="GameObject:99" and f.descripcion and f.da,"progreso y entrega se suman a lo anterior")
DIALOGO={id=870}; EVENTO("QUEST_DETAIL"); debe(f.descripcion~="" and f.titulo=="Los oasis","un texto vacío no borra lo guardado")
DIALOGO={}; EVENTO("QUEST_DETAIL"); debe(ficha(0)==nil,"sin número de misión no guarda")
LOG={cab("Los Baldíos"),mis(865,{false}),mis(1007,{false})}; LOG[2].texto="Hola, Ana."
EVENTO("QUEST_ACCEPTED"); EVENTO("QUEST_ACCEPTED"); debe(#ESPERAS==1,"dos seguidas: una sola lectura"); pasar(3)
debe(ficha(865).descripcion=="Hola, $N." and not ficha(1007) and #ESPERAS==1,"lee el registro y repite si falta un texto")
LOG[3].texto="Tarde."; pasar(3); debe(ficha(1007).descripcion=="Tarde." and #ESPERAS==0,"cuando llega el texto, para")
LOG[3].texto=nil; EVENTO("QUEST_ACCEPTED"); for _=1,5 do pasar(3) end debe(#ESPERAS==0,"si nunca llega, deja de intentarlo")
AJUSTES.LOREHOLDER_GUARDARTEXTOS.pon(false); DIALOGO={id=914,titulo="X",texto="Y"}; EVENTO("QUEST_DETAIL"); EVENTO("QUEST_ACCEPTED")
debe(not ficha(914) and #ESPERAS==0,"desactivado: no guarda nada"); CHAT={}; SlashCmdList.LOREHOLDER("textos"); debe(#CHAT==2,"el comando los cuenta y avisa de que está desactivado")
AJUSTES.LOREHOLDER_GUARDARTEXTOS.pon(true); pasar(3); for _=1,5 do pasar(3) end
-- barrido
print("\n== barrido de toda la base")
local n,sin,cruz,t0=0,0,0,debugprofilestop()
local peor,pq=0
for _,q in ipairs(Q.GetAllIds()) do
  for _,est in ipairs{false,true} do
    local m=mis(q,{{type="monster",finished=est}},est); LOG={m}
    local t=debugprofilestop(); local ok,e=pcall(ns.Estado,q); t=debugprofilestop()-t
    if t>peor then peor,pq=t,q end
    if not ok then print("ERROR",q,e) fallos=fallos+1 end
    if ok and not next((e.pendientes[1] or {mapas={}}).mapas) and est then sin=sin+1 end
  end
  local ok,e=pcall(ns.MazmorrasDeMision,q); if not ok then print("ERROR maz",q,e) fallos=fallos+1 end
  local c=0 for _ in pairs(ok and e or {}) do c=c+1 end if c>=3 then cruz=cruz+1 end
  n=n+1
end
print("misiones",n,"entrega sin ubicación",sin,"llevan a 3 o más mazmorras",cruz,"ms totales",debugprofilestop()-t0,"peor",peor,pq)
print("\nFALLOS:",fallos)
FALLOS=fallos>0
