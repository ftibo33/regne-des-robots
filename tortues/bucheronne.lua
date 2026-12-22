-- =====================================================================
--  bucheronne.lua : tortue bucheronne (ferme de chenes, charbon de bois)
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Fabriquee par la pionniere (`pionniere tortue bucheronne`) et posee
--  dans le berceau, derriere le lecteur de disquette du central. La
--  disquette lui a installe ce programme, son role et son nom ; la
--  pionniere lui a donne du charbon et les pousses de chene du depot.
--
--  But : ne jamais manquer de charbon. Elle cultive un petit bois de
--  chenes ; elle rapporte les buches au coffre de depot, et la pionniere
--  les cuit en charbon de bois a l'atelier (1 buche = 1 charbon de bois,
--  et 1 charbon fait cuire 8 buches : la boucle est tres rentable).
--
--  Le bois est en surface, derriere la base (vue de dessus, x : droite,
--  z : avant, coordonnees de la base) :
--
--      z = -4   [berceau] (0,0,-4)     parking (2,0,-4)
--      z = -9   .   .   .   .   .      couloir d'acces du rang 1
--      z = -10  .   .  [A] [A] [A] [A] arbres en x = 8, 12, 16, 20
--      z = -13  .   .   .   .   .      couloir d'acces du rang 2
--      z = -14  .   .  [A] [A] [A] [A]
--      ...
--  Un arbre tous les 4 blocs (les cimes se touchent a peine). Elle ne
--  marche que dans les couloirs (z = rang + 1) et dans la voie x = 3 ;
--  la ferme des perles (puits x = 1, salle x 0..2, z -5..-12) lui est
--  interdite : elle n'y creuse jamais.
--
--  Cycle (toutes les ATTENTE s, 15 min) : elle passe au depot (compte les buches,
--  y laisse ce qu'elle porte), puis regarde les arbres plantes depuis
--  assez longtemps. Un arbre adulte (buche devant elle) est coupe :
--  tronc, puis les feuilles autour du sommet (elles donnent les pousses,
--  ramassees directement) ; elle replante aussitot. Elle ne coupe plus
--  quand le depot a LIMITE_BUCHES buches : les arbres adultes restent
--  debout, c'est une reserve qui ne coute rien. Elle ne coupe qu'un
--  nombre limite d'arbres par tournee (COUPES_PAR_TOUR).
--
--  Usage :
--      bucheronne          lance (ou reprend) la ferme ; startup.lua le
--                          fait a chaque demarrage
--      bucheronne etat     ce qu'elle sait de ses arbres
--      bucheronne journal [n]   les n dernieres lignes du journal (fichier « journal »)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Reglages
-- ---------------------------------------------------------------------
local COLONNES = 4          -- arbres par rang
local RANGS = 3             -- nombre de rangs : 12 arbres
local ECART = 4             -- blocs entre deux arbres
local X0, Z0 = 8, -10       -- premier arbre (loin de la ferme des perles : x 0..2, z -5..-12)
local X_VOIE = 3            -- voie qui relie le bois a la base (a cote de la ferme, jamais dessus)
local ATTENTE = 900         -- s (reelles) entre deux tournees (15 min)
local POUSSE_MIN = 900      -- s avant de regarder un plant (15 min)
local COUPES_PAR_TOUR = 4   -- arbres coupes au plus par tournee
local LIMITE_BUCHES = 192   -- au depot : au-dela, elle ne coupe plus
local POUSSES_GARDEES = 16  -- pousses de chene gardees (le surplus va au depot)
local CARBURANT_MIN = 700   -- sous ce niveau, elle va au coffre carburant (une tournee de 4 coupes en prend ~500)
local CARBURANT_VISE = 1500
local POUSSE = "minecraft:oak_sapling"
-- Terre gardee sur elle : si le sol d'un emplacement n'est pas de la
-- terre ou de l'herbe (pierre, sable, trou, eau), elle le remplace.
local TERRE = "minecraft:dirt"
local TERRE_GARDEE = 8
local SOLS = { "dirt", "grass_block", "podzol", "mycelium", "moss_block", "mud", "farmland" }
-- Items jetes sur place (dechets des collines creusees en chemin)
local JETER = { "cobblestone", "gravel", "granite", "diorite", "andesite",
  "tuff", "short_grass", "tall_grass", "fern", "flower", "seeds" }

local FICHIER_ETAT = "etat_bucheronne"
local FICHIER_BOIS = "bois"
local PARKING_X, PARKING_Z = 2, -4

local DX = { [0] = 0, 1, 0, -1 }
local DZ = { [0] = 1, 0, -1, 0 }

local etat

-- Arbres : x = X0 + 4k, z = Z0 - 4j ; on les regarde depuis (x, 0, z + 1)
-- en face de -z (direction 2).
local ARBRES = {}
local RANGEES = {}          -- z des arbres (jamais traverses)
local COULOIRS = {}         -- z des couloirs d'acces
for j = 1, RANGS do
  local z = Z0 - ECART * (j - 1)
  RANGEES[z] = true
  COULOIRS[z + 1] = true
  for k = 1, COLONNES do
    local x = X0 + ECART * (k - 1)
    ARBRES[#ARBRES + 1] = { x = x, z = z, cle = x .. "," .. z }
  end
end

-- ---------------------------------------------------------------------
-- Fichiers
-- ---------------------------------------------------------------------
local function lireTable(nom)
  local chemin = nom
  if not fs.exists(chemin) and fs.exists(nom .. ".tmp") then chemin = nom .. ".tmp" end
  if not fs.exists(chemin) then return nil end
  local f = fs.open(chemin, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return type(t) == "table" and t or nil
end

local function ecrireTable(nom, t)
  local f = fs.open(nom .. ".tmp", "w")
  f.write(textutils.serialize(t))
  f.close()
  if fs.exists(nom) then fs.delete(nom) end
  fs.move(nom .. ".tmp", nom)
end

local function sauver() ecrireTable(FICHIER_ETAT, etat) end
local function lireBois() return lireTable(FICHIER_BOIS) or { arbres = {}, coupes = 0, buches = 0 } end
local function ecrireBois(b) ecrireTable(FICHIER_BOIS, b) end

-- Heure reelle en secondes. Pas le temps de jeu : il s'arrete quand le cycle
-- jour/nuit est coupe (doDaylightCycle false) et l'age des arbres ne
-- montait plus. Regarder un arbre trop tot ne coute qu'un peu de carburant.
local function maintenant() return math.floor(os.epoch("utc") / 1000) end

-- ---------------------------------------------------------------------
-- Radio (registre du central), facultative
-- ---------------------------------------------------------------------
local radio
if fs.exists("/radio.lua") then
  local ok, r = pcall(dofile, "/radio.lua")
  if ok and type(r) == "table" then radio = r end
end

local function signaler(message, force)
  if not radio then return end
  pcall(radio.etat, { role = "bucheronne", x = etat and etat.x, y = etat and etat.y,
    z = etat and etat.z, dir = etat and etat.dir, mode = etat and etat.mode,
    message = message }, force)
end

local function journal(msg)
  local pos = ("[%d,%d,%d]"):format(etat and etat.x or 0, etat and etat.y or 0,
    etat and etat.z or 0)
  print(pos .. " " .. msg)
  if radio and radio.journal then pcall(radio.journal, pos, msg) end   -- fichier « journal »
  signaler(msg)
end

-- ---------------------------------------------------------------------
-- Inventaire
-- ---------------------------------------------------------------------
local function estBuche(nom) return nom:match("_log$") ~= nil or nom:match("_wood$") ~= nil end
local function estFeuille(nom) return nom:find("leaves", 1, true) ~= nil end
local function estPousse(nom) return nom:find("sapling", 1, true) ~= nil end
local function estCharbon(nom) return nom:find("coal") ~= nil and not nom:find("ore") end
local function estHerbe(nom)
  if nom:find("grass_block") then return false end
  for _, m in ipairs({ "short_grass", "tall_grass", "fern", "flower", "tulip", "poppy",
      "dandelion", "orchid", "allium", "bluet", "daisy", "lily_of", "bush", "vine", "snow" }) do
    if nom:find(m, 1, true) then return true end
  end
  return false
end

local function compter(test)
  local n = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and test(d.name) then n = n + d.count end
  end
  return n
end

local function trouver(test)
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and test(d.name) then return s end
  end
  return nil
end

local function estLaPousse(nom) return nom == POUSSE end
local function estTerre(nom) return nom == TERRE end
local function solValide(nom)
  for _, m in ipairs(SOLS) do
    if nom:find(m, 1, true) then return true end
  end
  return false
end

local function bruler(cible)
  for s = 1, 16 do
    if turtle.getFuelLevel() == "unlimited" or turtle.getFuelLevel() >= cible then break end
    local d = turtle.getItemDetail(s)
    if d and estCharbon(d.name) then
      turtle.select(s)
      while turtle.getFuelLevel() < cible and turtle.getItemCount(s) > 0 do
        if not turtle.refuel(1) then break end
      end
    end
  end
  turtle.select(1)
end

-- Panne seche loin de la base : brule ce qui brule (buches coupees...),
-- sauf les pousses et la terre.
local function urgence()
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not estLaPousse(d.name) and not estTerre(d.name) then
      turtle.select(s)
      if turtle.refuel(1) then turtle.select(1); return true end
    end
  end
  turtle.select(1)
  return false
end

local function carburant()
  local f = turtle.getFuelLevel()
  if f == "unlimited" then return math.huge end
  return f
end

-- ---------------------------------------------------------------------
-- Deplacements (coordonnees de la base, comptees pas a pas)
-- ---------------------------------------------------------------------
-- Pres de la base (coffres, fours, central, berceau), elle ne creuse que
-- ce qui est NATUREL (terre, herbe, sable, pierre, bois, feuilles...), jamais
-- ce que la pionniere y a pose (coffres, fours, poubelle, etabli, blocs
-- CC:Tweaked...). Sur un terrain accidente ou boise, elle peut ainsi se
-- degager du berceau sans rien abimer. Ailleurs : tout sauf les blocs
-- CC:Tweaked, le soubassement et les pousses (sauf mode « doux » :
-- seulement feuilles, buches et herbes, pour balayer une cime).
local function presDeLaBase(x, y, z)
  return y >= -1 and y <= 1 and x >= -7 and x <= 2 and z >= -4 and z <= 1
end
local NATUREL = { ["minecraft:dirt"] = true, ["minecraft:coarse_dirt"] = true,
  ["minecraft:rooted_dirt"] = true, ["minecraft:podzol"] = true, ["minecraft:mycelium"] = true,
  ["minecraft:mud"] = true, ["minecraft:dirt_path"] = true, ["minecraft:farmland"] = true,
  ["minecraft:sand"] = true, ["minecraft:red_sand"] = true, ["minecraft:gravel"] = true,
  ["minecraft:clay"] = true, ["minecraft:stone"] = true, ["minecraft:granite"] = true,
  ["minecraft:diorite"] = true, ["minecraft:andesite"] = true, ["minecraft:tuff"] = true,
  ["minecraft:snow_block"] = true, ["minecraft:moss_block"] = true }
local function estNaturel(nom)
  return NATUREL[nom] or estFeuille(nom) or estBuche(nom) or estHerbe(nom)
    or nom:find("grass_block", 1, true) ~= nil or nom:find("sapling", 1, true) ~= nil
end
local doux = false
local function peutCreuser(x, y, z, nom)
  -- ferme des perles (puits en x = 1, salle sous x 0..2, z -5..-12) : jamais
  if x >= 0 and x <= 2 and z >= -13 and z <= -5 then return false end
  if nom:find("^computercraft:") or nom == "minecraft:bedrock" then return false end
  if presDeLaBase(x, y, z) then return estNaturel(nom) end
  if estPousse(nom) then return false end
  if doux then return estFeuille(nom) or estBuche(nom) or estHerbe(nom) end
  return true
end

local BOUGER = { avant = turtle.forward, haut = turtle.up, bas = turtle.down }
local INSPECTER = { avant = turtle.inspect, haut = turtle.inspectUp, bas = turtle.inspectDown }
local CREUSER = { avant = turtle.dig, haut = turtle.digUp, bas = turtle.digDown }

-- Un quart de tour a la fois, sauve apres chacun (reprise apres arret).
local function tourner(d)
  while etat.dir ~= d do
    if (d - etat.dir) % 4 == 3 then
      turtle.turnLeft(); etat.dir = (etat.dir + 3) % 4
    else
      turtle.turnRight(); etat.dir = (etat.dir + 1) % 4
    end
    sauver()
  end
end

local function pas(sens, dx, dy, dz)
  local nx, ny, nz = etat.x + dx, etat.y + dy, etat.z + dz
  for _ = 1, 40 do
    if carburant() == 0 then
      bruler(1)
      if carburant() == 0 then urgence() end
      if carburant() == 0 then return false, "panne de carburant" end
    end
    etat.mouvement = { fuel = turtle.getFuelLevel(), x = nx, y = ny, z = nz }
    sauver()
    if BOUGER[sens]() then
      etat.x, etat.y, etat.z, etat.mouvement = nx, ny, nz, nil
      sauver()
      return true
    end
    etat.mouvement = nil
    local vu, bloc = INSPECTER[sens]()
    if vu then
      if bloc.name:find("^computercraft:") then
        sleep(2)                 -- une tortue : elle va passer
      elseif peutCreuser(nx, ny, nz, bloc.name) then
        CREUSER[sens]()
        sleep(0.2)               -- sable, gravier qui tombent
      else
        return false, ("bloc interdit en %d,%d,%d : %s"):format(nx, ny, nz, bloc.name)
      end
    else
      sleep(0.5)                 -- une creature, un item...
    end
  end
  return false, ("bloque en allant en %d,%d,%d"):format(nx, ny, nz)
end

local function axe(a, cible)
  while true do
    local v = etat[a]
    if v == cible then return true end
    local ok, err
    if a == "y" then
      if cible > v then ok, err = pas("haut", 0, 1, 0) else ok, err = pas("bas", 0, -1, 0) end
    else
      local d
      if a == "x" then d = cible > v and 1 or 3 else d = cible > v and 0 or 2 end
      tourner(d)
      ok, err = pas("avant", DX[d], 0, DZ[d])
    end
    if not ok then return false, err end
  end
end

-- Chemins en surface (y = 0) : on ne marche que dans la voie x = 3 et
-- dans les couloirs d'acces, jamais sur une case d'arbre.
local function allerA(x, z)
  -- au-dessus du coffre a cuire (plein) : reculer d'abord en z = -1, puis
  -- redescendre en x = 2 (la case (1, 0, -1) peut etre prise par un coffre)
  if etat.y >= 1 and etat.z > -1 then
    local ok, err = axe("z", -1)
    if ok then ok, err = axe("x", 2) end
    if not ok then return false, err end
  end
  local ok, err = axe("y", 0)
  if not ok then return false, err end
  if etat.x == x and etat.z == z then return true end
  -- en rang d'arbres (reprise apres arret) : d'abord au couloir d'acces
  if RANGEES[etat.z] then
    ok, err = axe("z", etat.z + 1)
    if not ok then return false, err end
  end
  if etat.z ~= z then
    ok, err = axe("x", X_VOIE)
    if ok then ok, err = axe("z", z) end
    if not ok then return false, err end
  end
  return axe("x", x)
end

-- Un pas interrompu par un arret : le carburant a baisse de 1 ?
local function verifierMouvement()
  local m = etat.mouvement
  if not m then return end
  if turtle.getFuelLevel() == m.fuel - 1 then
    etat.x, etat.y, etat.z = m.x, m.y, m.z
  end
  etat.mouvement = nil
  sauver()
end

-- Au berceau : le lecteur de disquette est devant (+z). Elle tourne
-- jusqu'a le voir et en deduit son orientation.
local function calibrerBerceau()
  for k = 0, 3 do
    if peripheral.getType("front") == "drive" then
      etat.dir = 0
      sauver()
      return true
    end
    if k < 3 then turtle.turnRight() end
  end
  return false
end

-- ---------------------------------------------------------------------
-- Les arbres
-- ---------------------------------------------------------------------
-- Va a la case voisine de l'arbre (cote +z) et lui fait face.
local function versArbre(a)
  local ok, err = allerA(a.x, a.z + 1)
  if not ok then return false, err end
  tourner(2)
  return true
end

-- Creuse sous elle (en descendant de quelques blocs) pour avoir de la
-- terre ; revient a y = 0. Le trou reste dans le couloir : elle vole.
local function chercherTerre(n)
  local bas = 0
  while compter(estTerre) < n and bas < 4 do
    local vu, b = turtle.inspectDown()
    if vu and (b.name:find("dirt", 1, true) or b.name:find("grass_block", 1, true)) then
      turtle.digDown()
    end
    if not axe("y", etat.y - 1) then break end
    bas = bas + 1
  end
  axe("y", 0)
  tourner(2)
end

-- Entre dans la case de l'arbre et verifie le sol (y = -1) : terre ou
-- herbe, sinon il est remplace par un bloc de terre. Ressort ensuite.
local function preparerSol(a)
  local ok, err = axe("z", a.z)
  if not ok then return false, err end
  local vu, bloc = turtle.inspectDown()
  local bon = vu and solValide(bloc.name)
  if not bon then
    if compter(estTerre) == 0 then
      axe("z", a.z + 1); tourner(2)
      chercherTerre(4)
      ok, err = axe("z", a.z)
      if not ok then return false, err end
    end
    vu, bloc = turtle.inspectDown()
    if vu and not solValide(bloc.name) and not bloc.name:find("water", 1, true)
        and not bloc.name:find("lava", 1, true) then
      turtle.digDown()
    end
    local slot = trouver(estTerre)
    if slot then
      turtle.select(slot)
      bon = turtle.placeDown()
      turtle.select(1)
      if bon then journal("Sol refait en " .. a.cle) end
    end
  end
  ok, err = axe("z", a.z + 1)
  tourner(2)
  if not bon then return false, "pas de sol pour la pousse" end
  return ok, err
end

local function planter(a, s)
  local slot = trouver(estLaPousse)
  if not slot then return false, "plus de pousse de chene" end
  local vu, bloc = turtle.inspect()
  if vu and not estPousse(bloc.name) then
    if estBuche(bloc.name) then return false, "un arbre est la" end
    if not peutCreuser(a.x, 0, a.z, bloc.name) then
      return false, "case occupee : " .. bloc.name
    end
    turtle.dig()
    sleep(0.2)
  end
  local sol, errSol = preparerSol(a)
  if not sol then
    s.echecs = (s.echecs or 0) + 1
    return false, errSol
  end
  slot = trouver(estLaPousse)
  if not slot then return false, "plus de pousse de chene" end
  turtle.select(slot)
  local pose = turtle.place()
  turtle.select(1)
  if pose then
    s.plante = maintenant()
    s.echecs = nil
    journal("Pousse plantee en " .. a.cle)
    return true
  end
  s.echecs = (s.echecs or 0) + 1
  return false, "la pousse ne prend pas"
end

-- Va a la case (x, z) a la hauteur actuelle, en creusant feuilles et
-- buches ; une case infranchissable est simplement sautee.
local function versCase(x, z)
  if etat.x ~= x then axe("x", x) end
  if etat.z ~= z then axe("z", z) end
end

-- Balaie en serpentin le carre de rayon r autour du tronc, a la hauteur
-- actuelle : chaque feuille cassee peut donner une pousse, des batons
-- ou une pomme, qui tombent directement dans la tortue.
local function balayer(cx, cz, r)
  for i = -r, r do
    local dz = i
    local de, a, pas_ = -r, r, 1
    if (i + r) % 2 == 1 then de, a, pas_ = r, -r, -1 end
    for dx = de, a, pas_ do versCase(cx + dx, cz + dz) end
  end
  versCase(cx, cz)
end

-- Coupe l'arbre devant elle (tronc, puis feuilles du sommet), revient au
-- couloir d'acces. Les feuilles hautes sont balayees en descendant.
local function couper(a)
  local vu, bloc = turtle.inspect()
  if not (vu and estBuche(bloc.name)) then return false end
  turtle.dig()
  local ok, err = pas("avant", DX[2], 0, DZ[2])
  if not ok then return false, err end
  -- tronc
  while true do
    local vuH, bH = turtle.inspectUp()
    if not (vuH and estBuche(bH.name)) then break end
    turtle.digUp()
    ok, err = pas("haut", 0, 1, 0)
    if not ok then break end
  end
  local haut = etat.y
  -- cime : 2 couches de rayon 1 au-dessus, 2 de rayon 2 dessous
  doux = true
  for _, c in ipairs({ { 1, 1 }, { 0, 1 }, { -1, 2 }, { -2, 2 } }) do
    local y = haut + c[1]
    if y >= 1 then
      axe("y", y)
      balayer(a.x, a.z, c[2])
    end
  end
  doux = false
  ok, err = axe("y", 0)
  if ok then ok, err = axe("x", a.x) end
  if ok then ok, err = axe("z", a.z + 1) end
  if not ok then return false, err end
  tourner(2)
  local b = lireBois()
  b.coupes = (b.coupes or 0) + 1
  ecrireBois(b)
  return true
end

-- Ce qui se jette sur place : gravats des collines creusees en chemin.
local function jeterGravats()
  local terre = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and estTerre(d.name) then
      local trop = math.max(0, terre + d.count - TERRE_GARDEE)
      terre = terre + d.count - trop
      if trop > 0 then turtle.select(s); turtle.drop(trop) end
    end
  end
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d then
      for _, m in ipairs(JETER) do
        if d.name:find(m, 1, true) then turtle.select(s); turtle.drop(); break end
      end
    end
  end
  turtle.select(1)
end

-- ---------------------------------------------------------------------
-- Depot et carburant
-- ---------------------------------------------------------------------
-- Ce qu'elle porte en trop : tout sauf le charbon et POUSSES_GARDEES pousses.
local function aDeposer()
  local pousses = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not estCharbon(d.name) and not estTerre(d.name) then
      if estLaPousse(d.name) then
        pousses = pousses + d.count
        if pousses > POUSSES_GARDEES then return true end
      else
        return true
      end
    end
  end
  return false
end

-- Depot : par le cote droit du coffre de depot, depuis (1, 0, -1).
-- Renvoie le nombre de buches qu'il contient ensuite (nil si illisible).
-- Si un coffre occupe (1, 0, -1) (grand coffre du depot, ou coffre pose a
-- cote), elle depose dans ce coffre depuis (2, 0, -1).
local function versLeDepot()
  local ok, err = allerA(1, -1)
  if ok then tourner(3); return true end
  if etat.x == 2 and etat.y == 0 and etat.z == -1 then
    tourner(3)
    local okL, contenu = pcall(peripheral.call, "front", "list")
    if okL and type(contenu) == "table" then
      if not etat.coffreCote then
        etat.coffreCote = true
        sauver()
        journal("Un coffre occupe (1,0,-1) : je depose dedans depuis (2,0,-1)")
      end
      return true
    end
  end
  return false, err
end

local function deposer()
  local ok, err = versLeDepot()
  if not ok then return nil, err end
  jeterGravats()
  local pousses = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not estCharbon(d.name) and not estTerre(d.name) then
      local n = d.count
      if estLaPousse(d.name) then
        local garde = math.max(0, math.min(d.count, POUSSES_GARDEES - pousses))
        pousses = pousses + garde
        n = d.count - garde
      end
      if n > 0 then
        turtle.select(s)
        for _ = 1, 20 do
          if turtle.drop(n) or turtle.getItemCount(s) == 0 then break end
          journal("Coffre de depot plein, j'attends...")
          sleep(30)
        end
      end
    end
  end
  turtle.select(1)
  local okL, contenu = pcall(peripheral.call, "front", "list")
  if not okL or type(contenu) ~= "table" then return nil end
  local n = 0
  for _, it in pairs(contenu) do
    if estBuche(it.name) then n = n + it.count end
  end
  return n
end

-- Carburant : coffre du haut de la base (0, 1, 0), depuis (1, 1, 0).
local function refaireLePlein()
  if carburant() >= CARBURANT_MIN then return true end
  bruler(CARBURANT_VISE)
  if carburant() >= CARBURANT_MIN then return true end
  local ok, err = allerA(1, -1)
  if not ok and etat.x == 2 and etat.z == -1 and etat.y == 0 then
    ok, err = true, nil              -- coffre en (1, 0, -1) : on monte en x = 2
  end
  if ok then ok, err = axe("y", 1) end
  if ok then ok, err = axe("z", 0) end
  if ok then ok, err = axe("x", 1) end
  if not ok then return false, err end
  tourner(3)
  local slot
  for s = 1, 16 do if turtle.getItemCount(s) == 0 then slot = s; break end end
  if slot then
    turtle.select(slot)
    local n = math.ceil((CARBURANT_VISE - carburant()) / 80)
    if turtle.suck(math.min(64, n)) then
      local d = turtle.getItemDetail(slot)
      if d and estCharbon(d.name) then bruler(CARBURANT_VISE)
      else turtle.drop() end
      if turtle.getItemCount(slot) > 0 then turtle.drop() end
    end
    turtle.select(1)
  end
  journal("Carburant : " .. tostring(turtle.getFuelLevel()))
  return carburant() >= CARBURANT_MIN
end

-- ---------------------------------------------------------------------
-- Tournee
-- ---------------------------------------------------------------------
-- permis : elle peut couper (le depot n'est pas plein de buches).
local function tournee(permis)
  local b = lireBois()
  b.arbres = b.arbres or {}
  local coupes, vus = 0, 0
  -- Les emplacements plantes depuis le plus longtemps d'abord (sans quoi
  -- le plafond de coupes par tournee la ferait recouper toujours les memes
  -- arbres) ; ceux sans trace de plantation passent en premier.
  local ordre = {}
  for i, a in ipairs(ARBRES) do ordre[i] = { a = a, i = i, p = (b.arbres[a.cle] or {}).plante or -1 } end
  table.sort(ordre, function(u, v)
    if u.p ~= v.p then return u.p < v.p end
    return u.i < v.i
  end)
  for _, o in ipairs(ordre) do
    local a = o.a
    local s = b.arbres[a.cle] or {}
    local t = maintenant()
    local aVoir = not s.plante or (t - s.plante) >= POUSSE_MIN
    if s.echecs and s.echecs >= 3 and (t - (s.essai or 0)) < 24 * 3600 then aVoir = false end
    -- sans pousse sur elle et sans trace de cet emplacement (arbre plante a la
    -- main, fichier perdu) : elle ne le regarde qu'une fois toutes les 6 heures
    if aVoir and not s.plante and compter(estLaPousse) == 0 then
      if t - (s.vuLe or -1e9) < 6 * 3600 then aVoir = false else s.vuLe = t end
    end
    if aVoir and s.plante and not permis then aVoir = false end
    if aVoir and s.plante and coupes >= COUPES_PAR_TOUR then aVoir = false end
    if aVoir then
      vus = vus + 1
      local ok, err = versArbre(a)
      if not ok then return false, err end
      local vu, bloc = turtle.inspect()
      s.devant = vu and bloc.name or "rien"
      if vu and estBuche(bloc.name) then
        if permis and coupes < COUPES_PAR_TOUR then
          local avant = compter(estBuche)
          local c, e = couper(a)
          if not c then return false, e end
          coupes = coupes + 1
          b = lireBois()
          b.buches = (b.buches or 0) + compter(estBuche) - avant
          journal(("Arbre %s coupe : %d buche(s)"):format(a.cle, compter(estBuche) - avant))
          s = { }
          local p, pe = planter(a, s)
          if not p then journal("Pas replante : " .. tostring(pe)) end
        end
      elseif vu and estPousse(bloc.name) then
        s.plante = s.plante or t
      else
        local p, pe = planter(a, s)
        if not p then
          s.essai = t
          if pe ~= "plus de pousse de chene" then journal("Pas plante en " .. a.cle .. " : " .. tostring(pe)) end
        end
      end
      b.arbres[a.cle] = s
      ecrireBois(b)
    end
  end
  return true, coupes, vus
end

local function garer()
  return allerA(PARKING_X, PARKING_Z)
end

local function boucle()
  while true do
    etat.mode = "tournee"
    sauver()
    local buches, err = deposer()
    if buches == nil then journal("Depot : " .. tostring(err or "illisible")) end
    refaireLePlein()
    local permis = buches ~= nil and buches < LIMITE_BUCHES
    do
      local b = lireBois()
      b.depot, b.permis, b.vuLe = buches, permis, maintenant()
      ecrireBois(b)
    end
    if not permis then
      journal(buches and ("Depot : %d buches (plafond %d) : je ne coupe pas"):format(buches, LIMITE_BUCHES)
        or "Depot illisible : je ne coupe pas")
    end
    local ok, res, vus = tournee(permis)
    if not ok then journal("Tournee interrompue : " .. tostring(res))
    else journal(("Tournee : %d emplacement(s) regarde(s), %d arbre(s) coupe(s)"):format(vus or 0, res or 0)) end
    if aDeposer() then
      deposer()
      refaireLePlein()
    end
    garer()
    jeterGravats()          -- terre en trop, cailloux : jetes au parking
    etat.mode = "attente"
    sauver()
    signaler(("%d buche(s) au depot, %d pousse(s) sur moi, prochaine tournee dans %d min")
      :format(buches or -1, compter(estLaPousse), math.floor(ATTENTE / 60)), true)
    -- signe de vie toutes les minutes pendant l'attente (central : muette apres 15 min)
    local info = { role = "bucheronne", x = etat.x, y = etat.y, z = etat.z, dir = etat.dir,
      mode = etat.mode, message = "en attente de la prochaine tournee" }
    if radio and radio.dormir then radio.dormir(ATTENTE, info) else sleep(ATTENTE) end
  end
end

-- ---------------------------------------------------------------------
-- Demarrage
-- ---------------------------------------------------------------------
local args = { ... }

if args[1] == "journal" then
  if radio and radio.afficherJournal then radio.afficherJournal(tonumber(args[2]))
  else print("Journal indisponible (radio.lua absent : tape 'maj').") end
  return
end

if args[1] == "etat" then
  local b = lireBois()
  local t = maintenant()
  print(("Bois : %d arbre(s) coupe(s), %d buche(s) rapportee(s)"):format(b.coupes or 0, b.buches or 0))
  if b.vuLe then
    print(("Depot vu il y a %d min : %s buche(s), plafond %d -> %s"):format(
      math.floor((t - b.vuLe) / 60), tostring(b.depot), LIMITE_BUCHES,
      b.permis and "je coupe" or "je ne coupe pas"))
  end
  for _, a in ipairs(ARBRES) do
    local s = (b.arbres or {})[a.cle] or {}
    local txt = "rien"
    if s.plante then txt = ("plante il y a %d min"):format(math.floor((t - s.plante) / 60)) end
    if s.echecs and s.echecs > 0 then txt = txt .. (" (%d echec(s))"):format(s.echecs) end
    if s.devant then txt = txt .. ", vu : " .. s.devant end
    print(("  %-8s %s"):format(a.cle, txt))
  end
  return
end

-- carburant donne par la pionniere
bruler(CARBURANT_VISE)
print(("Bucheronne #%d (%s), carburant %s"):format(os.getComputerID(),
  os.getComputerLabel() or "sans nom", tostring(turtle.getFuelLevel())))
if radio and (radio.actif() or radio.equiper()) then
  print("Modem sans fil : j'envoie mon etat au central.")
end

etat = lireTable(FICHIER_ETAT)
if etat then
  verifierMouvement()
else
  -- premier demarrage : elle est dans le berceau
  etat = { x = 0, y = 0, z = -4, dir = 0, mode = "depart" }
  if not calibrerBerceau() then
    print("Je ne vois pas le lecteur de disquette : pose-moi dans")
    print("le berceau (derriere le lecteur du central), puis relance.")
    return
  end
  sauver()
  journal(("Depart du berceau avec %d pousse(s) de chene"):format(compter(estLaPousse)))
end
signaler("demarrage", true)
boucle()
