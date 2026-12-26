-- Todas las rutas, con un elfo druida y un humano brujo: cuentan lo mismo que en Python, el siguiente paso
-- nunca es demasiado difícil y, haciendo siempre el siguiente, se llega al final.
local ns,Q=LH,QuestDB
local fallos=0
local function debe(cond,que) if not cond then fallos=fallos+1 end print((cond and "  [OK] " or "  [FALLO] ")..que) end
print("\n== todas las rutas ("..#TODAS..")")
ns.RUTAS=TODAS; FACCION="Alliance"; LOG={}; INSTANCIA={"","none",0,"",0,0,false,1}
-- Aquí cambian las rutas a media sesión, cosa que en el juego no pasa: se vacía lo que Rutas.lua ya tenía calculado.
local function vaciar(f,vistas) for i=1,60 do local n,v=debug.getupvalue(f,i); if not n then break end
  if n=="porZona" then debug.setupvalue(f,i,nil) elseif n=="automaticas" then for k in pairs(v) do v[k]=nil end
  elseif type(v)=="function" and not vistas[v] then vistas[v]=true; vaciar(v,vistas) end end end
vaciar(ns.MazmorrasDeLore,{}); vaciar(ns.VistaDeLore,{})
local t0=debugprofilestop()
local QUIEN={{{"Druida","DRUID",11},{"Elfo de la noche","NightElf",4}},{{"Brujo","WARLOCK",9},{"Humano","Human",1}}}
local vistas=0
for _,ruta in ipairs(TODAS) do
  local mal,n,atascadas={},ESPERADO[ruta.id],{}
  for i,p in ipairs(QUIEN) do
    CLASE,RAZA=p[1],p[2]; HECHAS={}
    for _,nivel in ipairs{8,20,35,50,60} do
      NIVEL=nivel; local v=ns.VistaDeLore(ruta.zona,{}); vistas=vistas+1
      if v.automatica or v.total~=n[i*2-1] or v.totalPrincipales~=n[i*2] then mal[#mal+1]="cuenta "..v.total.."/"..v.totalPrincipales.." y no "..n[i*2-1].."/"..n[i*2] end
      for _,c in ipairs(v.capitulos) do if not c.apartado then
        if c.resumen then mal[#mal+1]="enseña el resumen de "..c.id.." sin hacer nada" end
        if c.total==0 then mal[#mal+1]=c.id.." no cuenta ninguna" end end end
      local s=v.siguiente
      if s and s.nivel>=nivel+5 then mal[#mal+1]="con nivel "..nivel.." manda a "..s.id end
    end
  end
  for _,c in ipairs(ruta.capitulos) do if c.mazmorra and (not ns.MazmorraDeArea(c.mazmorra) or ns.RutaConMazmorra(c.mazmorra)~=ruta.zona) then mal[#mal+1]=c.id.." no se abre desde el menú de mazmorras" end end
  -- Recorrido: de una en una, siempre la siguiente.
  local pasos,v=0
  repeat v=ns.VistaDeLore(ruta.zona,{}); vistas=vistas+1; if v.siguiente then HECHAS[v.siguiente.id]=true; pasos=pasos+1 end until not v.siguiente or pasos>400
  if pasos>400 then mal[#mal+1]="el recorrido no acaba" end
  for _,c in ipairs(v.capitulos) do for _,f in ipairs(c.filas) do if f.cuenta and f.estado.tipo~="hecha" then atascadas[#atascadas+1]=f.id end end end
  debe(#mal==0,ruta.id..": "..n[1].." misiones"..(#mal>0 and " · "..table.concat(mal,"; ") or "")..(#atascadas>0 and " · esperan algo de fuera: "..table.concat(atascadas," ") or ""))
end
-- El mundo entero, zona tras zona, hasta que no se puede avanzar: lo que quede no lo puede hacer nadie así.
-- Bloquearía el logro para siempre. Las repetibles y las
-- de clase de la ruta también se hacen, porque pueden abrir otras.
for i,p in ipairs(QUIEN) do
  CLASE,RAZA=p[1],p[2]; HECHAS={}; NIVEL=60
  local avanza,quedan
  repeat avanza,quedan=false,{}
    for _,ruta in ipairs(TODAS) do local v=ns.VistaDeLore(ruta.zona,{}); vistas=vistas+1
      for _,c in ipairs(v.capitulos) do for _,f in ipairs(c.filas) do local t=f.estado.tipo
        if t=="disponible" then HECHAS[f.id]=true; avanza=true
        elseif t~="hecha" and t~="cerrada" and f.cuenta then quedan[#quedan+1]=f.id end end end end
  until not avanza
  debe(#quedan==0,"con "..p[2][1]..", ninguna misión se queda sin salida "..table.concat(quedan," "))
end
-- A elegir: con un solo bando se completan las dos zonas, y empezar el otro después no quita lo conseguido.
CLASE,RAZA=QUIEN[1][1],QUIEN[1][2]
local function de(opcion) local t={} for _,r in ipairs(TODAS) do for _,c in ipairs(r.capitulos) do if c.opcion==opcion then for _,l in ipairs(c) do t[l[1]]=true end end end end return t end
for _,par in ipairs{{"gelkis","magram"},{"magram","gelkis"}} do
  local mio,otro=de(par[1]),de(par[2]); HECHAS={}
  for _,r in ipairs(TODAS) do for _,c in ipairs(r.capitulos) do for _,l in ipairs(c) do if not otro[l[1]] then HECHAS[l[1]]=true end end end end
  local a,b=ns.VistaDeLore(405,{}),ns.VistaDeLore(16651,{})
  debe(a.hechas==a.total and b.hechas==b.total and a.total>40 and not a.siguiente and not b.siguiente,"solo con los "..par[1]..": Desolace "..a.hechas.."/"..a.total..", Shen'dralas "..b.hechas.."/"..b.total)
  local n=0; for q in pairs(otro) do n=n+1; if n<8 then HECHAS[q]=true end end
  a=ns.VistaDeLore(405,{}); debe(a.hechas==a.total,"empezar luego con los "..par[2].." no quita lo conseguido")
  HECHAS={}; LOG={}; local uno; for _,r in ipairs(TODAS) do for _,c in ipairs(r.capitulos) do if c.opcion==par[1] and not uno then uno=c[1][1] end end end
  HECHAS[uno]=true; local bien=true
  for _,area in ipairs{405,16651} do for _,c in ipairs(ns.VistaDeLore(area,{}).capitulos) do if c.otroBando then bien=bien and (c.aparte==true)==(c.id:find(par[2],1,true)~=nil) end end end
  debe(bien,"con una misión de los "..par[1].." basta para saber el bando, en las dos zonas")
end
HECHAS={}; local s=ns.VistaDeLore(16651,{}).siguiente; debe(not s or not (de("gelkis")[s.id] or de("magram")[s.id]),"sin elegir bando, el siguiente paso no elige por el jugador")
-- Bandas cerradas: ni en el desplegable, ni en su zona, ni las misiones que dependen de ellas; al abrirlas, vuelven.
CLASE,RAZA=QUIEN[1][1],QUIEN[1][2]; HECHAS={}; LOG={}; NIVEL=60
local function enMenu() local t,orden={},true; local antes=false for _,m in ipairs(ns.MazmorrasDeLore()) do t[m.area]=m; if antes and not m.banda then orden=false end antes=m.banda end return t,orden end
local function capitulo(area,id) for _,c in ipairs(ns.VistaDeLore(area,{}).capitulos) do if c.id==id then return c end end end
local menu,orden=enMenu(); local mal={} for area,abierta in pairs(ns.BANDAS) do if (menu[area]~=nil)~=abierta then mal[#mal+1]=area end if menu[area] and ns.VistaDeLore(area,{}).total==0 then mal[#mal+1]=area.." vacía" end end
debe(#mal==0 and orden and not menu[2257],"en el desplegable, solo las bandas abiertas, detrás de las mazmorras y sin el Tranvía "..table.concat(mal," "))
debe(not capitulo(46,"estepas-cumbre").incompleto and capitulo(1377,"silithus-consejo").incompleto,"el resumen solo espera si falta la mayor parte del capítulo")
debe(not capitulo(46,"estepas-nucleo") and not capitulo(1377,"silithus-cetro") and capitulo(1377,"silithus-martillo"),"cerradas: sin su capítulo ni la cadena que depende de ellas")
local onyxia=ns.VistaDeLore(2159,{}); local cap; for _,r in ipairs(TODAS) do for _,c in ipairs(r.capitulos) do if c.mazmorra==2159 then cap=capitulo(r.zona,c.id) end end end
debe(cap and onyxia.total==cap.total and cap.total>0 and ns.AreasDeMision(7495)[2159],"Onyxia: la misma cuenta en su capítulo y en su logro ("..onyxia.total..")")
HECHAS[6804]=true; debe(capitulo(16,"azshara-aguas") and capitulo(16,"azshara-aguas").incompleto and not capitulo(16,"azshara-aguas").resumen,"si el jugador ya hizo una, se ve, pero el resumen espera"); HECHAS={}
local corto=#ns.ResumenDeZona(1377); local antes={} for a,v in pairs(ns.BANDAS) do antes[a]=v; ns.BANDAS[a]=true end
debe(enMenu()[2717] and capitulo(46,"estepas-nucleo") and capitulo(1377,"silithus-cetro") and #ns.ResumenDeZona(1377)>corto,"al abrirlas, todo vuelve"); for a,v in pairs(antes) do ns.BANDAS[a]=v end
-- Misiones que empiezan con un objeto: de dónde sale y un sitio donde buscarlo.
do local p=ns.PersonaDeMision(968,"startedBy",148); local o=p.origen
debe(p.objeto and o and o.como=="DROP" and #o.nombres==2 and p.mapa==1439 and math.abs(p.x-38)<4 and math.abs(p.y-87)<4,"Los Poderes Subyacentes: quién suelta el libro y dónde, en Costa Oscura")
local d=ns.PersonaDeMision(373,"startedBy",1519); debe(d.origen.mazmorra==1581 and d.mapa==1436,"si sale en una mazmorra, su entrada")
local v=ns.PersonaDeMision(2876,"startedBy",440); debe(v.origen.como=="INSIDE" and not v.mapa,"si sale de otro objeto, lo dice y no marca nada")
debe(ns.PersonaDeMision(93609,"startedBy",16651).origen==nil,"si la base no lo sabe, tampoco se inventa") end
print("vistas",vistas,"ms",debugprofilestop()-t0)
print("FALLOS:",fallos); FALLOS=fallos>0
