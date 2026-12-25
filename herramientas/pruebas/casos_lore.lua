-- Rutas de lore: estados, progreso, siguiente paso, panel y orden del rastreador, con la ruta real.
local ns,Q=LH,QuestDB
local L=ns.L
local fallos=0
local function debe(cond,que) print((cond and "  [OK] " or "  [FALLO] ")..que); if not cond then fallos=fallos+1 end end
local function mis(q,hechos,completa) local o={} for i,h in ipairs(hechos or {}) do o[i]={type="monster",finished=h,text="Objetivo "..i} end return {questID=q,title=Q.name(q),obj=o,completa=completa} end
print("\n== rutas de lore")
FACCION="Alliance"; CLASE={"Druida","DRUID",11}; RAZA={"Elfo de la noche","NightElf",4}; NIVEL=14
MAPAS[1439]={mapID=1439,name="Costa Oscura",mapType=3,parentMapID=1414}
MAPA_JUGADOR=1439; INSTANCIA={"","none",0,"",0,0,false,1}; HECHAS={}; LOG={}; SEGUIDAS={}; SUPER=0; ESPERAS={}
LoreHolderDB.modoZona="nada"
local SIN={}
local ruta=ns.RUTAS[1]
local function V(ocultas) return ns.VistaDeLore(148,ocultas or SIN) end
local function fila(v,q) for _,c in ipairs(v.capitulos) do for _,f in ipairs(c.filas) do if f.id==q then return f,c end end end end
local function hacer(...) for _,q in ipairs{...} do HECHAS[q]=true end end

-- Quién ve qué
local v=V()
debe(v.total==82 and v.totalPrincipales==26 and v.hechas==0 and v.numCapitulos==9,"elfa druida: 82 misiones, 26 principales, 9 capítulos (igual que rutas.py)")
debe(fila(v,6122) and not fila(v,1442) and not fila(v,1684) and not fila(v,6122).cuenta,"de clase: solo las suyas, y no cuentan")
CLASE={"Brujo","WARLOCK",9}; RAZA={"Humano","Human",1}; v=V()
debe(v.total==79 and v.totalPrincipales==26 and not fila(v,6122) and not fila(v,6341),"humano brujo: 79, sin las de druida ni las de elfo")
FACCION="Horde"; RAZA={"Tauren","Tauren",6}; v=V(); debe(v.automatica and not fila(v,954),"Horda: no ve la ruta de la Alianza")
FACCION="Alliance"; CLASE={"Druida","DRUID",11}; RAZA={"Elfo de la noche","NightElf",4}
debe(ns.AreaDeLoreActual()==148,"en Costa Oscura, su ruta"); INSTANCIA={"Brazanegra","party",1,"",5,0,false,48}; debe(ns.AreaDeLoreActual()==148,"dentro de Brazanegra, la ruta que la incluye"); INSTANCIA={"","none",0,"",0,0,false,1}

-- Estados
v=V(); debe(fila(v,954).estado.tipo=="disponible" and fila(v,955).estado.previa==954,"disponible, y la siguiente espera a su previa")
hacer(954); debe(fila(V(),954).estado.tipo=="hecha" and fila(V(),955).estado.tipo=="disponible","al hacerla cambia sin recargar")
HECHAS[954]=nil; EVENTO("QUEST_TURNED_IN",954); debe(fila(V(),954).estado.tipo=="hecha","al entregarla cuenta al momento, aunque el juego tarde")
HECHAS[954]=true
LOG={{isHeader=true,title="Costa Oscura"},mis(955,{false,true}),mis(983,{true},true)}; v=V()
debe(fila(v,955).estado.tipo=="registro" and not fila(v,955).estado.lista and fila(v,983).estado.lista,"en el registro: en curso y lista para entregar")
hacer(986,993); v=V(); debe(fila(v,994).alternativa==995 and fila(v,995).cuenta==false and fila(v,994).cuenta,"dos incompatibles: lo dice y cuenta una")
hacer(995); v=V(); debe(fila(v,994).estado.tipo=="cerrada" and fila(v,994).estado.otra==995 and fila(v,995).cuenta and v.total==82,"elegida una, la otra se cierra y el total no cambia")
hacer(729); debe(fila(V(),730).estado.tipo=="cerrada","la que solo traía hasta aquí deja de hacer falta")
NIVEL=10; v=V(); local alguna; for _,c in ipairs(v.capitulos) do for _,f in ipairs(c.filas) do alguna=alguna or f.estado.nivel end end debe(alguna,"nivel insuficiente: dice desde cuál")
hacer(4722,4723,4725,4727,4728,4730,4731,4732); NIVEL=30; debe(fila(V(),87760).estado.previa==4733,"las que piden varias: dice la que falta"); hacer(4733); debe(fila(V(),87760).estado.tipo=="disponible","y con todas, disponible")

-- Siguiente paso
local function todas(hasta,menos) HECHAS={}; for _,c in ipairs(ruta.capitulos) do if c.id==hasta then break end for _,l in ipairs(c) do if not (menos and menos[l[1]]) then HECHAS[l[1]]=true end end end end
LOG={}; HECHAS={}; NIVEL=14; v=V(); local s0=v.siguiente
debe(v.capituloSiguiente=="auberdine" and v.numeroActual==1,"siguiente paso, en el primer capítulo: "..s0.titulo)
v=V({opcional=true,relleno=true,secundaria=true,clase=true}); debe(v.siguiente.id==955,"con el filtro, la primera principal que falta (954 se entregó antes)")
todas("brazanegra"); NIVEL=22; v=V(); debe(v.capituloSiguiente=="althalaxx" and v.siguiente.id==965,"nivel 22: no manda aún a Brazanegra, sigue con Althalaxx")
NIVEL=24; v=V(); debe(v.capituloSiguiente=="brazanegra","nivel 24: ahora sí, Brazanegra")
todas("brazanegra"); hacer(965,966,967,970,973); NIVEL=18; v=V(); debe(not v.siguiente and v.subir and v.subir>18,"si solo falta nivel, dice cuál: "..tostring(v.subir))
todas("nada"); v=V(); debe(v.hechas==v.total and not v.siguiente and not v.subir,"todo hecho: progreso completo y sin siguiente paso")
local malos=0 for _,c in ipairs(v.capitulos) do if not c.apartado and not c.resumen then malos=malos+1 end end debe(malos==0,"capítulos terminados: su resumen")
HECHAS={}; malos=0 for _,c in ipairs(V().capitulos) do if c.resumen then malos=malos+1 end end debe(malos==0,"sin terminar: ningún resumen")

-- Panel
print("\n== panel de lore")
NIVEL=14; ESPERAS={}; LoreHolderCharDB.lore=nil; ns.PrepararLore()
debe(LoreHolderPanel==nil and LoreHolderCasilla,"de serie, solo la casilla, sin panel")
HECHAS={[954]=true}; LOG={{isHeader=true,title="Costa Oscura"},mis(955,{false}),mis(983,{true},true)}; SEGUIDAS={983}
LoreHolderCasilla:SetChecked(true); LoreHolderCasilla:Pulsar(); CUADRO()
local P=LoreHolderPanel
debe(P and P:IsVisible() and LoreHolderCharDB.lore.activo and not LoreHolderVolver,"al marcarla, sale el panel y se recuerda")
local function lineas() local t={} for _,f in ipairs(MARCOS) do if f.fila and f:IsVisible() then t[#t+1]=f end end return t end
local function linea(q) local x for _,f in ipairs(lineas()) do if f.fila.id==q then x=f end end return x end -- la última: la de su capítulo
local function cab(t) for _,f in ipairs(MARCOS) do if f.CollapseButton and f:IsVisible() and f.dicho==t then return f end end end
local function dicho(t) for _,f in ipairs(P.contenido.hijos or {}) do if f.visto and f.dicho==t then return true end end end
local es=IDIOMA=="esES"
local alt=ruta.capitulos[2].titulo[es and "es" or "en"]
debe(cab(L.LORE_NEXT) and cab(alt) and cab(ruta.capitulos[1].titulo[es and "es" or "en"]),"cabeceras en el idioma del juego")
debe(not linea(955),"los demás capítulos, plegados"); cab(alt).pulsar(); CUADRO()
debe(linea(955) and linea(954),"se despliegan"); debe(linea(954).icono.textura:find("Ready") and linea(955).detalle.dicho:find("Objetivo 1",1,true),"icono de hecha y objetivos de la que tienes")
debe(linea(955).etiqueta.dicho=="("..L.WEIGHT_principal..")" and linea(955).seguir:IsShown() and not linea(954).seguir:IsShown(),"etiqueta, y casilla de seguimiento solo en las que tienes")
linea(955).seguir:Pulsar(); debe(SEGUIDAS[1]==955,"la casilla la pone en seguimiento"); CUADRO(); debe(linea(955).seguir.marca:IsShown(),"y se marca"); linea(955).seguir:Pulsar(); debe(#SEGUIDAS==1,"y la quita"); CUADRO()

-- La ficha del juego, con el botón seguro
local S=LoreHolderFicha
local l=linea(955); RATON=l; l.s.OnEnter(l); l.s.OnLeave(l); CUADRO(); debe(S:IsShown() and S.linea==l and S.puntos[1][2]==UIParent,"al pasar por una que tienes, el botón seguro la cubre sin anclarse al registro")
S:Pulsar(); CUADRO(); debe(QuestMapFrame.DetailsFrame:IsShown() and QuestMapFrame.DetailsFrame.questID==955 and not P:IsShown() and not S:IsShown(),"clic: se abre la ficha del juego y el panel se aparta")
QuestMapFrame_CloseQuestDetails(); CUADRO(); debe(P:IsShown() and linea(955),"«Volver» del juego: vuelve el lore donde estaba")
QuestMapFrame_ShowQuestDetails(983); debe(not P:IsShown(),"si se abre otra ficha, se ve la ficha"); QuestMapFrame_CloseQuestDetails(); debe(P:IsShown(),"«Atrás»: vuelve el lore"); CUADRO()
PLEGADAS[955]=true; l=linea(955); RATON=l; l.s.OnEnter(l); S:Pulsar(); debe(not P:IsShown() and DESPLEGADAS[1]==1 or not P:IsShown(),"cabecera plegada: se deja a la vista la lista del juego"); PLEGADAS={}
QuestMapFrame:Hide(); QuestMapFrame:Show(); debe(P:IsShown(),"al abrir otra vez el registro, vuelve el lore"); CUADRO()
l=linea(955); RATON=l; l.s.OnEnter(l); debe(S:IsShown(),"otra vez encima"); EVENTO("PLAYER_REGEN_DISABLED"); COMBATE=true; debe(not S:IsShown(),"al empezar el combate se retira")
CUADRO(); l.s.OnLeave(l); l.s.OnEnter(l); debe(not S:IsShown(),"en combate no sale"); l:Pulsar(); CUADRO(); debe(not P:IsShown(),"clic en combate: deja ver la lista del juego, sin errores")
QuestMapFrame:Hide(); QuestMapFrame:Show(); EVENTO("QUEST_LOG_UPDATE"); CUADRO(); debe(P:IsShown(),"abrir el registro en combate, sin errores")

-- Las que no tienes
hacer(955); LOG[2]=nil; LOG={{isHeader=true,title="Costa Oscura"}}; ns.RefrescarLore(); CUADRO(); l=linea(956); l:Pulsar(); CUADRO()
debe(MARCA and MARCA.uiMapID==1439 and ABIERTO==nil,"en combate marca quién la da, sin abrir el mapa"); COMBATE=false
l=linea(956); l:Pulsar(); CUADRO(); debe(MARCA==nil,"otro clic quita la marca"); linea(956):Pulsar(); CUADRO()
debe(MARCA and ABIERTO==1439 and linea(956).detalle.dicho:find(L.LORE_MARKED,1,true) and linea(956).detalle.dicho:find("(Costa Oscura ",1,true),"fuera de combate, además abre el mapa: "..linea(956).detalle.dicho:gsub("\n"," / "))
EVENTO("QUEST_ACCEPTED",956); debe(MARCA==nil,"al aceptarla se quita la marca")
MARCA={uiMapID=1,position={x=0,y=0}}; EVENTO("QUEST_ACCEPTED",957); debe(MARCA~=nil,"una marca del jugador no se toca"); MARCA=nil; ESPERAS={}

-- Releer
local T=LoreHolderDB.textos; T[IDIOMA]=T[IDIOMA] or {}; T[IDIOMA][955]={descripcion="Hola, $N.",final="Gracias, $N."}; T[IDIOMA][956]={descripcion="SPOILER"}
local p,hay=ns.TextoDeMision(955); debe(hay and p.descripcion=="Hola, "..NOMBRE.."." and p.final=="Gracias, "..NOMBRE..".","hecha y guardada: se relee con tu nombre")
debe(ns.TextoDeMision(956)==nil,"una sin hacer no enseña su texto, aunque esté guardado")
linea(955):Pulsar(); CUADRO(); debe(#lineas()==0 and P.pergamino:IsShown() and P.atras:IsShown() and not P.zona:IsShown(),"clic en una hecha: su historia"); P.atras:Pulsar(); CUADRO(); debe(linea(955) and P.zona:IsShown(),"«Atrás»: vuelve a la ruta")
linea(954):Pulsar(); CUADRO(); debe(#lineas()==0,"sin texto guardado: lo dice, sin errores"); P.atras:Pulsar(); CUADRO()

-- Selector y filtro
local menu={} local function E(t) return function(_,texto,a,b) local e={tipo=t,texto=texto,a=a,b=b}; menu[#menu+1]=e; e.CreateRadio=function(_,x,c,d) menu[#menu+1]={tipo="sub",texto=x,a=c,b=d} end; e.SetScrollMode=function() end; return e end end
local raiz={CreateTitle=E("titulo"),CreateButton=E("boton"),CreateCheckbox=E("casilla"),CreateRadio=E("radio")}
P.filtro.menu(P.filtro,raiz); debe(#menu==7 and menu[2].a(),"filtro: seis etiquetas, todas visibles"); menu[2].b(); CUADRO(); debe(not linea(955) and not menu[2].a(),"ocultar las principales"); menu[2].b(); CUADRO(); debe(linea(955),"y volver a verlas")
menu={}; P.zona.menu(P.zona,raiz); local sub for _,e in ipairs(menu) do if e.tipo=="sub" and not sub then sub=e end end
debe(menu[1].a() and menu[3].tipo=="radio" and sub,"selector: zona actual, con ruta y sin ruta ("..#menu.." entradas)")
local t0=debugprofilestop(); sub.b(); CUADRO(); debe(sub.a() and #lineas()>0 or P.contenido,"zona sin ruta: lista automática"); menu[1].b(); CUADRO()
-- Mazmorras
local mz=ns.MazmorrasDeLore(); local lista,porArea={},{} for _,m in ipairs(mz) do porArea[m.area]=m; lista[#lista+1]=m.nombre end
debe(porArea[719] and porArea[1581] and porArea[1337] and not porArea[3277] and not porArea[2597] and not porArea[2437],"mazmorras: "..#mz..", sin campos de batalla ni las que son solo de la otra facción"); print("    "..table.concat(lista,", "))
menu={}; P.zona.menu(P.zona,raiz); local function opcion(a) for _,e in ipairs(menu) do if e.tipo=="sub" and e.texto==porArea[a].nombre then return e end end end
ABIERTO=nil; opcion(719).b(); CUADRO(); debe(LoreHolderCharDB.lore.zona==148 and cab(ruta.capitulos[8].titulo[es and "es" or "en"]) and LoreHolderCharDB.lore.abiertos.brazanegra and (P.lista.y or 0)>0 and ABIERTO,"Brazanegra: su capítulo abierto y a la vista, y el mapa en la zona de la entrada: "..tostring(ABIERTO))
ABIERTO=nil; opcion(1581).b(); CUADRO(); debe(LoreHolderCharDB.lore.zona==1581 and ABIERTO==1436 and dicho(L.LORE_AUTO_DUNGEON) and opcion(1581).a(),"Minas de la Muerte: sus misiones y el mapa en los Páramos de Poniente")
COMBATE=true; ABIERTO=nil; opcion(1337).b(); CUADRO(); debe(ABIERTO==nil and ns.VistaDeLore(1337,SIN).total>5,"en combate no abre el mapa; Uldaman ya no sale vacía"); COMBATE=false
local malas=0 for _,m in ipairs(mz) do local vz,pos,k=ns.VistaDeLore(m.area,SIN),{},0; local otras=0; for _,c in ipairs(vz.capitulos) do for _,f in ipairs(c.filas) do k=k+1; pos[f.id]=k; if f.enlace then otras=otras+1 end end end
  for q,i in pairs(pos) do local pr=Q.preQuestSingle(q) or {}; if #pr==1 and pos[pr[1]] and pos[pr[1]]>i then malas=malas+1 end end print("    ",m.nombre,"misiones "..k,"de fuera "..otras,"cuentan "..vz.total) end
debe(malas==0,"mazmorras: ninguna antes de su previa"); LoreHolderCharDB.lore.zona=nil; CUADRO()
-- Resumen arriba y títulos en una línea
do local antes=HECHAS; todas("nada"); LoreHolderCharDB.lore.abiertos={brazanegra=true}; ns.RefrescarLore(); CUADRO(); local r=ruta.capitulos[8].resumen[es and "es" or "en"]; local yr,yl
for _,f in ipairs(P.contenido.hijos or {}) do if f.visto and f.dicho==r then yr=f.puntos[1][3] end end for _,x in ipairs(lineas()) do local y=x.puntos[1][3]; if not yl or y>yl then yl=y end end
debe(yr and yl and yr>yl,"capítulo terminado: el resumen, encima de las misiones"); HECHAS=antes; LoreHolderCharDB.lore.abiertos={}; ns.RefrescarLore(); CUADRO() end
-- Todas las zonas sin ruta se pueden pintar y respetan el orden de las cadenas
local con,sin=ns.ZonasDeLore(); local rotas,n=0,0
for _,z in ipairs(sin) do local vz=ns.VistaDeLore(z.area,SIN); local pos,k={},0; for _,c in ipairs(vz.capitulos) do for _,f in ipairs(c.filas) do k=k+1; n=n+1; pos[f.id]=pos[f.id] and error("repetida "..f.id) or k end end
  for q,i in pairs(pos) do for _,pr in pairs(Q.preQuestSingle(q) or {}) do if #Q.preQuestSingle(q)==1 and pos[pr] and pos[pr]>i then rotas=rotas+1; print("  fuera de orden",z.nombre,q,pr) end end end end
print("zonas sin ruta",#sin,"misiones",n,"cadenas fuera de orden",rotas,"ms",debugprofilestop()-t0); debe(#con==1 and #sin>20 and rotas==0,"orden automático: ninguna antes de su previa")

-- Quitar la casilla
LoreHolderCasilla:SetChecked(false); LoreHolderCasilla:Pulsar(); debe(not P:IsShown() and QuestScrollFrame:IsShown() and not LoreHolderCharDB.lore.activo,"casilla quitada: el registro del juego, tal cual")
QuestMapFrame_ShowQuestDetails(983); QuestMapFrame_CloseQuestDetails(); debe(not P:IsShown(),"y así se queda")

-- Orden del rastreador
print("\n== orden por lore")
ESPERAS={}; LOG={{isHeader=true,title="X"},mis(1140,{false}),mis(870,{false}),mis(4761,{false}),mis(955,{false}),mis(983,{false})}; SEGUIDAS={870,1140,4761,955,983}; SUPER=4761
ns.CambiarOrden("lore"); debe(table.concat(SEGUIDAS," ")=="4761 983 955 1140 870" and SUPER==4761,"la activa, luego la ruta y al final las demás: "..table.concat(SEGUIDAS," "))
ns.CambiarOrden("registro"); debe(table.concat(SEGUIDAS," ")=="4761 1140 870 955 983","y vuelve al del registro")
-- Todas las líneas de la ruta, en todos los estados, sin errores
LoreHolderCasilla:SetChecked(true); LoreHolderCasilla:Pulsar(); for _,c in ipairs(ruta.capitulos) do LoreHolderCharDB.lore.abiertos[c.id]=true end
for _,niv in ipairs{1,14,30,60} do for _,h in ipairs{"auberdine","marea","brazanegra","nada"} do NIVEL=niv; todas(h); ns.RefrescarLore(); CUADRO() end end
NIVEL=30; HECHAS={}; ns.RefrescarLore(); CUADRO(); for _,x in ipairs(lineas()) do x.s.OnEnter(x); if x.fila.estado.tipo=="disponible" and x.fila.alternativa==nil then print("   ",x.titulo.dicho,x.etiqueta.dicho,(x.detalle.dicho:gsub("\n"," / "))) end x.s.OnLeave(x) end
debe(#lineas()>80,"la ruta entera, desplegada: "..#lineas().." líneas")
print("\nFALLOS:",fallos)
FALLOS=fallos>0
