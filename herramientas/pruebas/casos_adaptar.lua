-- QuestieDB cambia y las rutas se adaptan solas: se le cambian datos a la base y se mira qué hace el addon.
local ns,Q=LH,LH.BD().Quest
local fallos=0
local function debe(cond,que) if not cond then fallos=fallos+1 end print((cond and "  [OK] " or "  [FALLO] ")..que) end
print("\n== rutas que se adaptan a QuestieDB")
ns.RUTAS=TODAS; FACCION="Alliance"; LOG={}; HECHAS={}; NIVEL=60; INSTANCIA={"","none",0,"",0,0,false,1}
CLASE,RAZA={"Druida","DRUID",11},{"Elfo de la noche","NightElf",4}
local function vaciar(f,vistas) for i=1,60 do local n,v=debug.getupvalue(f,i); if not n then break end
  if n=="porZona" or n=="adaptadas" then debug.setupvalue(f,i,nil) elseif n=="automaticas" then for k in pairs(v) do v[k]=nil end
  elseif type(v)=="function" and not vistas[v] then vistas[v]=true; vaciar(v,vistas) end end end
local function otraVez() local vistas={} vaciar(ns.Rutas,vistas); vaciar(ns.MisionesPorZona,vistas); vaciar(ns.VistaDeLore,vistas) end
-- Cambia campos de la base mientras dura `hacer`: cambios[campo]={[misión]=valor}. `ids`: misiones que se añaden.
local function con(cambios,hacer,ids)
  local antes={}
  for campo,valores in pairs(cambios) do local f=Q[campo]; antes[campo]=f
    Q[campo]=function(q,...) local v=valores[q]; if v~=nil then return v or nil end return f(q,...) end end
  local todos=Q.GetAllIds
  if ids then Q.GetAllIds=function() local t={} for _,q in ipairs(todos()) do t[#t+1]=q end for _,q in ipairs(ids) do t[#t+1]=q end return t end end
  otraVez(); local bien,e=pcall(hacer)
  for campo,f in pairs(antes) do Q[campo]=f end Q.GetAllIds=todos; otraVez()
  if not bien then debe(false,"error: "..tostring(e)) end
end
local function buscar(area,q) for i,c in ipairs(ns.VistaDeLore(area,{}).capitulos) do for j,f in ipairs(c.filas) do if f.id==q then return f,c,i,j end end end end
local function cap(area,id) for i,c in ipairs(ns.VistaDeLore(area,{}).capitulos) do if c.id==id then return c,i end end end
local function total(area) return ns.VistaDeLore(area,{}).total end
otraVez()

-- Con la base con la que se escribieron, nada se mueve.
local mal={}
for i,r in ipairs(ns.Rutas()) do local o=TODAS[i]
  if #r.capitulos~=#o.capitulos then mal[#mal+1]=r.id end
  for j,c in ipairs(o.capitulos) do local n=r.capitulos[j]
    if not n or n.id~=c.id or #n~=#c then mal[#mal+1]=c.id else for k,l in ipairs(c) do if n[k][1]~=l[1] or n[k][2]~=l[2] or n[k].sinConfirmar~=l.sinConfirmar then mal[#mal+1]=l[1] end end end end end
debe(#mal==0,"sin cambios en la base, las rutas quedan como están escritas "..table.concat(mal," "))

-- Un bloque entero cambia de zona (lo que pasó con el Bastión Fauces de Madera en la 1.1.18, al revés).
local azs,fro=total(16),total(361)
local bloque={} for _,q in ipairs(Q.GetAllIds()) do if Q.zoneOrSort(q)==1769 then bloque[q]=16 end end
con({zoneOrSort=bloque},function()
  local c=cap(16,"frondavil-bastion")
  debe(c and not cap(361,"frondavil-bastion") and c.conResumen,"un capítulo que cambia de zona se muda entero, con su resumen")
  local v,w=ns.VistaDeLore(16,{}),ns.VistaDeLore(361,{})
  debe(v.total==azs+5 and w.total==fro-5,"y cuenta en la zona nueva y no en la antigua: "..v.total.."/"..w.total)
  debe(buscar(361,8461).enlace and not buscar(361,8461).cuenta and buscar(16,8461).cuenta,"la que solo era un paso de otro capítulo queda allí como enlace")
  local vistas,rep={},0 for _,x in ipairs(v.capitulos) do for _,f in ipairs(x.filas) do if vistas[f.id] then rep=rep+1 end vistas[f.id]=true end end
  debe(rep==0,"sin repetir ninguna")
  for q in pairs(vistas) do HECHAS[q]=true end
  local r=cap(16,"frondavil-bastion"); debe(r.resumen and ns.VistaDeLore(16,{}).hechas==azs+5,"al hacerlo todo, se completa la zona y sale el resumen"); HECHAS={}
end)
debe(total(16)==azs and total(361)==fro,"y si la base vuelve atrás, las rutas también")

-- Una sola misión cambia de zona.
con({zoneOrSort={[5157]=16}},function()
  local f,c=buscar(16,5157); debe(f and f.cuenta and f.peso=="principal" and c.id=="azshara-llegadas" and c.titulo==ns.L.LORE_MOVED and not c.aparte,"una misión suelta que cambia de zona cuenta en la nueva, con su etiqueta")
  debe(total(16)==azs+1 and total(361)==fro-1 and buscar(361,5157).enlace,"y en la antigua queda como enlace")
end)
con({zoneOrSort={[86797]=361}},function() local f,c=buscar(361,86797); debe(f.cuenta and c.id=="frondavil-bastion" and c.filas[1].id==86797 and c.filas[2].id==86798,"si tiene otra de su cadena en la zona nueva, va a su lado y en orden") end)

-- Misiones nuevas, las que desaparecen y las excluidas a propósito.
local N=990001
local nombre,nueva={[N]="Nueva",[N+1]="De después"},{}
con({name=nombre,zoneOrSort={[N]=361,[N+1]=361},preQuestSingle={[N+1]={5242}},requiredRaces={[N]=0,[N+1]=0}},function()
  local siguientes=ns.Siguientes(); siguientes[5242]=siguientes[5242] or {}; siguientes[5242][N+1]=true
  otraVez()
  local f,c=buscar(361,N); debe(f and c.aparte and c.titulo==ns.L.LORE_LOOSE and not f.cuenta,"una misión nueva sale en su zona, aparte")
  local g,d,_,j=buscar(361,N+1); debe(g and d.id=="frondavil-jaedenar" and d.filas[j-1].id==5242 and not g.cuenta,"si continúa una cadena, detrás de la anterior")
  debe(total(361)==fro,"y no se exige para el logro"); siguientes[5242][N+1]=nil
end,{N,N+1})
con({name={[5157]=false}},function() debe(not buscar(361,5157) and total(361)==fro-1,"una que desaparece de la base deja de salir y de exigirse") end)
debe(not buscar(33,614),"las excluidas a propósito no vuelven a entrar")

-- Etiquetas que dependen de la base.
con({requiredClasses={[5157]=1024,[8147]=0}},function()
  local f=buscar(361,5157); debe(f.peso=="clase" and not f.cuenta,"si pasa a ser de clase, su etiqueta cambia y no se exige")
end)
con({specialFlags={[5157]=1,[8466]=0}},function()
  debe(buscar(361,5157).peso=="repetible" and total(361)==fro-1,"si pasa a ser repetible, igual")
  debe(buscar(361,8466).peso=="opcional" and not buscar(361,8466).cuenta,"si deja de serlo, sale como opcional, sin exigirse")
end)
-- Una mazmorra: lo nuevo, en su capítulo. Y a otra zona sin ruta, solo como enlace.
con({zoneOrSort={[5157]=16554}},function() local f,c=buscar(16,5157); debe(f and c.id=="azshara-bastion-faucenegra" and f.cuenta,"si pasa a una mazmorra, va al capítulo de la mazmorra") end)
con({zoneOrSort={[5157]=-22}},function() debe(buscar(361,5157).enlace and total(361)==fro-1,"si pasa a una categoría sin zona, queda como enlace") end)
FACCION="Horde"; RAZA={"Tauren","Tauren",6}; debe(ns.VistaDeLore(361,{}).automatica,"la Horda sigue con el orden automático"); FACCION="Alliance"
local t0=debugprofilestop(); otraVez(); ns.Rutas(); print("ms en adaptar",math.floor(debugprofilestop()-t0))
print("FALLOS:",fallos); FALLOS=fallos>0
