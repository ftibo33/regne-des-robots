-- =====================================================================
--  fermiere.lua : tortue fermiere (perles de l'Ender, Ender Tendril)
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Fabriquee par la pionniere (`pionniere tortue`) et posee dans le
--  berceau, derriere le lecteur de disquette du central. La disquette lui
--  a installe ce programme, son role et son nom ; la pionniere lui a
--  donne du charbon et les graines d'Ender Tendril du depot.
--
--  La liane d'Ender Tendril se plante SOUS un bloc et pousse vers le bas
--  (lentement : quelques heures). Une fleur tous les 4 blocs ; chaque
--  fleur mure donne une perle. En cassant un bloc, toute la liane tombe ;
--  le bloc du bas rend toujours sa graine.
--
--  La ferme est en surface, derriere la base (sous terre, l'eau l'a
--  inondee : la liane ne pousse que dans l'air, et l'eau qui coule emporte
--  la graine). La bucheronne n'y creuse jamais, la pionniere la contourne.
--
--    vue de dessus, coordonnees de la base (x : droite, z : avant)
--      z = -4   [berceau] (0,0,-4)
--      z = -5             [entree] (1,0,-5) : elle y attend
--      z = -6   [L]       [allee]  [L]
--      z = -8   [L]       [allee]  [L]      L : lianes en x = 0 et x = 2
--      ...                                   (NB_RANGS rangs)
--    vue de cote : une cobblestone en l'air (y = PLANCHER + HAUTEUR) au-dessus
--    de chaque liane, qui pend jusqu'au sol ; la tortue vole dans l'allee
--    (x = 1). Les cobblestones, elle les creuse sous l'allee (puits rebouche).
--
--  Les fleurs (vrilles) naissent a l'age 0 et murissent tres lentement
--  (age 0..15, ~7 h en moyenne) ; casser la liane fait tomber les perles
--  des seules fleurs MURES. Il ne faut donc casser qu'une fois toutes les
--  fleurs a l'age 15.
--
--  Cycle : tous les ATTENTE secondes, elle passe devant chaque liane au
--  niveau du plancher. Liane arrivee au sol : elle monte dans l'allee lire
--  l'age de chaque fleur (controles espaces selon l'age le plus bas) ;
--  quand toutes sont mures, elle casse la liane, ramasse perles et
--  graines, et replante. Emplacement vide : elle plante si elle a une
--  graine. Apres une recolte, elle monte
--  deposer les perles au coffre de depot (par le cote droit, en
--  (1,0,-1)) et refait le plein au coffre carburant (depuis (1,1,0)).
--
--  Usage :
--      fermiere            lance (ou reprend) la ferme ; startup.lua le
--                          fait a chaque demarrage
--      fermiere etat       ce qu'elle sait de ses lianes
--      fermiere journal [n]     les n dernieres lignes du journal (fichier « journal »)
--      fermiere jalons   les grandes etapes, avec leur date (fichier « jalons »)
--      fermiere recolter   casse tout de suite les lianes au sol (meme pas mures :
--                          perd les perles des fleurs vertes)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Reglages
-- ---------------------------------------------------------------------
local PLANCHER = 0          -- couche ou roule la tortue dans la ferme (y)
local PLANCHER_SALLE = -14  -- ferme deja creusee sous terre par l'ancien programme
local Z_CARRIERE = -7       -- elle creuse ses cobblestones sous l'allee, ici
local PROF_CARRIERE = 20
local VERIF_GRAINE = 3600   -- s de jeu avant le 1er controle d'une graine plantee (eau ?)
local VERIF_GRAINE_SUITE = 14400   -- puis entre deux controles : chaque montee coute
local HAUTEUR = 17          -- longueur des lianes : 4 fleurs, une tous les 4 blocs
local HAUTEUR_AVANT = 9     -- ferme deja construite par l'ancien programme
local NB_RANGS = 4          -- rangs de 2 lianes : 8 lianes
local AGE_MUR = 15          -- age d'une fleur (vrille) mure : 0..15
local PAS_MIN = 600         -- s : borne basse (optimiste) d'un cran d'age ; sert
                            -- a espacer les controles (le vrai : ~28 min, au hasard)
local ATTENTE = 1800        -- s entre deux tournees
local CARBURANT_MIN = 400   -- sous ce niveau, elle va au coffre carburant
local CARBURANT_VISE = 1500
local COBBLE_GARDE = 64     -- pour boucher un plafond creux
-- Ce qu'elle garde en creusant (motifs du nom) : deposes au coffre de
-- depot avec les perles. Le reste des gravats est jete dans la salle.
local UTILES = { "raw_", "_ore", "diamond", "redstone", "lapis", "emerald",
  "quartz", "ingot", "nugget" }

local FICHIER_ETAT = "etat_fermiere"
local FICHIER_FERME = "ferme"
local X_ALLEE = 1
local Z_PUITS = -5
local HAUT_LIANE    -- case de la graine (fixe apres lecture du fichier « ferme »)
local COBBLE = "minecraft:cobblestone"

local DX = { [0] = 0, 1, 0, -1 }
local DZ = { [0] = 1, 0, -1, 0 }

local etat

-- Lianes : x = 0 et x = 2, z = -6, -8, ...
local LIANES = {}
for i = 1, NB_RANGS do
  local z = Z_PUITS - 1 - 2 * (i - 1)
  for _, x in ipairs({ 0, 2 }) do
    LIANES[#LIANES + 1] = { x = x, z = z, cle = x .. "," .. z }
  end
end
local Z_FOND = LIANES[#LIANES].z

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
local function maintenant() return math.floor(os.epoch("ingame") / 72000) end

-- Temps de JEU en secondes « d'horloge » (1 jour du jeu = 20 min = 1200 s) :
-- ne gonfle pas quand le jeu est en pause ou ferme (os.epoch("utc") si).
local function lireFerme()
  local f = lireTable(FICHIER_FERME) or { lianes = {}, perles = 0, recoltes = 0 }
  -- ancien format : dates en temps reel (> 1e9 s). On repart de maintenant.
  for _, s in pairs(f.lianes or {}) do
    if (s.sol or 0) > 1e9 then s.sol = maintenant() end
    if (s.plante or 0) > 1e9 then s.plante = maintenant() end
  end
  return f
end
local function ecrireFerme(f) ecrireTable(FICHIER_FERME, f) end

-- Une ferme deja construite garde sa place (sous terre) et sa hauteur.
do
  local f = lireTable(FICHIER_FERME)
  if f and f.construite then
    if not f.surface then PLANCHER = PLANCHER_SALLE end
    HAUTEUR = f.hauteur or HAUTEUR_AVANT
  end
  HAUT_LIANE = PLANCHER + HAUTEUR - 1
end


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
  pcall(radio.etat, { role = "fermiere", x = etat and etat.x, y = etat and etat.y,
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

-- Grandes etapes, notees une seule fois dans le fichier « jalons » (radio.lua).
local function jalon(texte, detail)
  if radio and radio.jalon then radio.jalon(texte, detail) end
end

-- ---------------------------------------------------------------------
-- Inventaire
-- ---------------------------------------------------------------------
local function estGraine(nom) return nom:find("tendril") ~= nil and nom:find("seed") ~= nil end
local function estLiane(nom) return nom:find("tendril") ~= nil end
local function estCharbon(nom) return nom:find("coal") ~= nil and not nom:find("ore") end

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

local function carburant()
  local f = turtle.getFuelLevel()
  if f == "unlimited" then return math.huge end
  return f
end

-- ---------------------------------------------------------------------
-- Deplacements (coordonnees de la base, comptees pas a pas)
-- ---------------------------------------------------------------------
-- Pres de la base (coffres, fours, central, berceau), elle ne creuse
-- que l'herbe et les fleurs ; ailleurs, tout sauf les blocs CC:Tweaked
-- (tortues, ordinateurs) et les lianes.
local function presDeLaBase(x, y, z)
  return y >= -1 and y <= 1 and x >= -7 and x <= 2 and z >= -4 and z <= 1
end
local function estHerbe(nom)
  if nom:find("grass_block") then return false end
  for _, m in ipairs({ "short_grass", "tall_grass", "fern", "flower", "tulip", "poppy",
      "dandelion", "orchid", "allium", "bluet", "daisy", "lily_of", "bush", "vine", "sapling" }) do
    if nom:find(m, 1, true) then return true end
  end
  return false
end
-- Pres de la base : seulement ce qui est naturel (terre, herbe, sable,
-- pierre, bois, feuilles), jamais ce que la pionniere y a pose.
local NATUREL = { ["minecraft:dirt"] = true, ["minecraft:coarse_dirt"] = true,
  ["minecraft:rooted_dirt"] = true, ["minecraft:podzol"] = true, ["minecraft:mycelium"] = true,
  ["minecraft:mud"] = true, ["minecraft:dirt_path"] = true, ["minecraft:farmland"] = true,
  ["minecraft:sand"] = true, ["minecraft:red_sand"] = true, ["minecraft:gravel"] = true,
  ["minecraft:clay"] = true, ["minecraft:stone"] = true, ["minecraft:granite"] = true,
  ["minecraft:diorite"] = true, ["minecraft:andesite"] = true, ["minecraft:tuff"] = true,
  ["minecraft:snow_block"] = true, ["minecraft:moss_block"] = true }
local function estNaturel(nom)
  return NATUREL[nom] or estHerbe(nom) or nom:find("grass_block", 1, true) ~= nil
    or nom:find("_log$") ~= nil or nom:find("_wood$") ~= nil or nom:find("leaves", 1, true) ~= nil
end
local function peutCreuser(x, y, z, nom)
  if nom:find("^computercraft:") or estLiane(nom) or nom == "minecraft:bedrock" then return false end
  if presDeLaBase(x, y, z) then return estNaturel(nom) end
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

-- Chemins : l'allee x = 1 relie tout. En surface (y >= 0) on roule en
-- y = 0 ; sous terre au plancher ; on passe de l'un a l'autre par le
-- puits (1, y, -5).
local function allerA(x, y, z)
  -- au-dessus du coffre a cuire (plein) : d'abord reculer en z = -2
  -- (la case (1, 0, -1) est la moitie droite du depot, un coffre double)
  if etat.y >= 1 and etat.z > -2 then
    local ok, err = axe("z", -2)
    if not ok then return false, err end
  end
  local ok, err = axe("x", X_ALLEE)
  local ici, la = etat.y < 0, y < 0
  if ok and (ici ~= la or etat.z ~= z) then
    if ici then
      ok, err = axe("y", PLANCHER)
      if ok and la then ok, err = axe("z", z)
      elseif ok then
        ok, err = axe("z", Z_PUITS)
        if ok then ok, err = axe("y", 0) end
        if ok then ok, err = axe("z", z) end
      end
    else
      ok, err = axe("y", 0)
      if ok and not la then ok, err = axe("z", z)
      elseif ok then
        ok, err = axe("z", Z_PUITS)
        if ok then ok, err = axe("y", PLANCHER) end
        if ok then ok, err = axe("z", z) end
      end
    end
  end
  if ok then ok, err = axe("y", y) end
  if ok then ok, err = axe("x", x) end
  return ok, err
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
-- Construction de la salle
-- ---------------------------------------------------------------------
local function creuserTout(sens)
  for _ = 1, 20 do
    local vu, bloc = INSPECTER[sens]()
    if not vu then return true end
    if bloc.name:find("^computercraft:") or estLiane(bloc.name) then return false end
    if not CREUSER[sens]() then return false end
    sleep(0.2)
  end
  return false
end

-- Motifs jetes meme s'ils sont dans UTILES (cuivre : inutile aux tortues)
local INUTILES = { "copper" }

local function estUtile(nom)
  for _, m in ipairs(INUTILES) do
    if nom:find(m, 1, true) then return false end
  end
  for _, m in ipairs(UTILES) do
    if nom:find(m, 1, true) then return true end
  end
  return false
end

-- Jette les blocs creuses (garde COBBLE_GARDE cobblestone, graines,
-- charbon, perles et minerais), par piles, dans l'allee.
local function jeterGravats()
  local cobble = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d then
      local garder = estGraine(d.name) or estCharbon(d.name) or d.name:find("pearl")
        or estUtile(d.name)
      if d.name == COBBLE then
        garder = cobble < COBBLE_GARDE
        cobble = cobble + d.count
      end
      if not garder then turtle.select(s); turtle.drop() end
    end
  end
  turtle.select(1)
end

local function libres()
  local n = 0
  for s = 1, 16 do if turtle.getItemCount(s) == 0 then n = n + 1 end end
  return n
end

-- Blocs qui font un plafond : la cobblestone d'abord.
local PLAFOND = { COBBLE, "minecraft:cobbled_deepslate", "minecraft:stone", "minecraft:andesite",
  "minecraft:diorite", "minecraft:granite", "minecraft:tuff", "minecraft:dirt" }
local function estPlafond(nom)
  if nom == "minecraft:grass_block" then return true end
  for _, n in ipairs(PLAFOND) do if nom == n then return true end end
  return false
end

local function slotPlafond()
  for _, n in ipairs(PLAFOND) do
    local s = trouver(function(x) return x == n end)
    if s then return s end
  end
  return nil
end

-- Creuse sous l'allee jusqu'a avoir n cobblestones, puis remonte en rebouchant
-- avec la terre. S'arrete avant l'eau, la lave ou un vide.
local function chercherPierre(n)
  local function assez() return compter(function(x) return x == COBBLE end) >= n end
  if assez() then return true end
  local ok, err = allerA(X_ALLEE, PLANCHER, Z_CARRIERE)
  if not ok then return false, err end
  journal("Je creuse sous l'allee pour les cobblestones du plafond")
  while not assez() and etat.y > -PROF_CARRIERE do
    local vu, bloc = turtle.inspectDown()
    if not vu or bloc.name:find("water") or bloc.name:find("lava") or bloc.name == "minecraft:bedrock" then break end
    if not pas("bas", 0, -1, 0) then break end
  end
  while etat.y < PLANCHER do
    ok, err = pas("haut", 0, 1, 0)
    if not ok then return false, err end
    -- la terre qu'elle a va en haut du puits
    local s = trouver(function(x) return x == "minecraft:dirt" end)
    if s and etat.y - 1 >= -compter(function(x) return x == "minecraft:dirt" end) then turtle.select(s); turtle.placeDown(); turtle.select(1) end
  end
  return true
end

-- Sous la case de la graine (y = HAUT_LIANE) : une cobblestone au-dessus d'elle
-- (les feuilles, un tronc, le vide ne tiennent pas).
local function poserPlafond()
  local vu, bloc = turtle.inspectUp()
  if vu and estPlafond(bloc.name) then return true end
  if vu and not (bloc.name:find("water") or bloc.name:find("lava")) then
    if not creuserTout("haut") then return false end
  end
  local s = slotPlafond()
  if not s then return false end
  turtle.select(s)
  local pose = turtle.placeUp()
  turtle.select(1)
  return pose
end

local function construire()
  local surface = PLANCHER == 0
  journal(surface and "Je prepare la ferme derriere la base" or "Je creuse la salle de la ferme")
  if surface then
    local ok, err = chercherPierre(#LIANES)
    if not ok then return false, err end
  end
  for z = Z_PUITS, Z_FOND, -1 do
    local ok, err = allerA(X_ALLEE, PLANCHER, z)
    if not ok then return false, err end
    local rang = false
    for _, l in ipairs(LIANES) do if l.z == z then rang = true end end
    if rang then
      for y = PLANCHER, HAUT_LIANE - 1 do
        ok, err = allerA(X_ALLEE, y, z)
        if not ok then return false, err end
        for _, d in ipairs({ 3, 1 }) do
          tourner(d)
          local vu, bloc = turtle.inspect()
          if vu and bloc.name:find("water") then
            journal(("Attention : de l'eau dans la ferme en %d,%d,%d"):format(d == 3 and 0 or 2, y, z))
          else
            creuserTout("avant")
          end
        end
        if libres() < 3 then jeterGravats() end
      end
      for _, x in ipairs({ 0, 2 }) do
        ok, err = allerA(x, HAUT_LIANE, z)
        if not ok then return false, err end
        if not poserPlafond() then return false, ("pas de bloc pour le plafond en %d,%d"):format(x, z) end
      end
      ok, err = allerA(X_ALLEE, PLANCHER, z)
      if not ok then return false, err end
    end
    if libres() < 3 then jeterGravats() end
  end
  jeterGravats()
  local f = lireFerme()
  f.construite = true
  f.surface = surface or nil
  f.hauteur = HAUTEUR
  ecrireFerme(f)
  journal("Ferme prete")
  jalon("Ferme des perles prete")
  return true
end

-- ---------------------------------------------------------------------
-- Lianes
-- ---------------------------------------------------------------------
local function planter(l)
  local s = trouver(estGraine)
  if not s then return false, "plus de graine" end
  local ok, err = allerA(l.x, HAUT_LIANE - 1, l.z)
  if not ok then return false, err end
  local vu, bloc = turtle.inspectUp()
  local pose = vu and estLiane(bloc.name)
  if not pose then
    if vu then creuserTout("haut") end
    turtle.select(s)
    pose = turtle.placeUp()
    turtle.select(1)
  end
  ok, err = allerA(X_ALLEE, PLANCHER, l.z)   -- s'ecarte : la liane pousse ici
  if not pose then return false, "la graine ne prend pas (plafond ?)" end
  journal("Graine plantee en " .. l.cle)
  jalon("Premiere graine plantee")
  return ok, err
end

-- La graine plantee est-elle toujours sous son plafond ? (l'eau l'emporte)
-- Elle monte dans l'allee jusqu'a sa hauteur.
local function graineLa(l)
  local ok, err = allerA(X_ALLEE, HAUT_LIANE, l.z)
  if not ok then return nil, err end
  tourner(l.x < X_ALLEE and 3 or 1)
  local vu, bloc = turtle.inspect()
  local la = vu and estLiane(bloc.name) or false
  ok, err = allerA(X_ALLEE, PLANCHER, l.z)
  if not ok then return nil, err end
  return la
end

-- Ramasse ce qui est tombe devant elle (la liane cassee).
local function ramasser()
  local pris = 0
  for _ = 1, 5 do
    sleep(1)
    while turtle.suck() do pris = pris + 1 end
  end
  return pris
end

local function recolter(l)
  local ok, err = allerA(X_ALLEE, PLANCHER, l.z)
  if not ok then return false, err end
  tourner(l.x < X_ALLEE and 3 or 1)
  local avant = compter(function(n) return not estGraine(n) and not estCharbon(n) and n ~= COBBLE end)
  local vu, bloc = turtle.inspect()
  if vu and estLiane(bloc.name) then turtle.dig() end
  ramasser()
  local apres = compter(function(n) return not estGraine(n) and not estCharbon(n) and n ~= COBBLE end)
  local f = lireFerme()
  f.perles = (f.perles or 0) + (apres - avant)
  f.recoltes = (f.recoltes or 0) + 1
  ecrireFerme(f)
  journal(("Recolte en %s : %d perle(s)"):format(l.cle, apres - avant))
  if apres > avant then jalon("Premiere recolte de perles", (apres - avant) .. " perles") end
  return true
end

-- Ce que la tortue voit de la liane depuis l'allee, au plancher.
local function regarder(l)
  local ok, err = allerA(X_ALLEE, PLANCHER, l.z)
  if not ok then return nil, err end
  tourner(l.x < X_ALLEE and 3 or 1)
  local vu, bloc = turtle.inspect()
  if vu and estLiane(bloc.name) then return bloc end
  if vu and bloc.name:find("water") then
    etat.eau = etat.eau or {}
    if not etat.eau[l.cle] then
      etat.eau[l.cle] = true
      sauver()
      journal("Attention : de l'eau dans la ferme en " .. l.cle)
    end
  end
  return false
end

-- Monte dans l'allee devant un rang (z) et lit l'age des fleurs des deux
-- lianes (x = 0 a gauche, x = 2 a droite). Rend { [cle] = { tete, fleurs,
-- mini } } : tete = la liane touche le sol, mini = age le plus bas. Elle
-- redescend des que chaque liane a montre une fleur verte (les plus jeunes
-- sont en bas) : la recolte attendra, inutile de monter plus haut.
local function examiner(z)
  local res = {}
  for _, l in ipairs(LIANES) do
    if l.z == z then res[l.cle] = { tete = false, fleurs = 0, mini = AGE_MUR, x = l.x } end
  end
  local ok, err = allerA(X_ALLEE, PLANCHER, z)
  if not ok then return nil, err end
  for y = PLANCHER, HAUT_LIANE - 1 do
    local monter = false
    for _, r in pairs(res) do if r.mini >= AGE_MUR then monter = true end end
    if not monter then break end
    ok, err = axe("y", y)
    if not ok then return nil, err end
    for _, d in ipairs({ 3, 1 }) do
      tourner(d)
      local vu, bloc = turtle.inspect()
      local r = res[(d == 3 and 0 or 2) .. "," .. z]
      if vu and r and estLiane(bloc.name) then
        if y == PLANCHER then r.tete = true end
        if bloc.name:find("flowering", 1, true) then
          r.fleurs = r.fleurs + 1
          local age = bloc.state and tonumber(bloc.state.age) or 0
          if age < r.mini then r.mini = age end
        end
      end
    end
  end
  ok, err = allerA(X_ALLEE, PLANCHER, z)
  if not ok then return nil, err end
  return res
end

-- ---------------------------------------------------------------------
-- Depot et carburant
-- ---------------------------------------------------------------------
local function aDeposer()
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not estGraine(d.name) and not estCharbon(d.name) and d.name ~= COBBLE then
      return true
    end
  end
  return compter(estGraine) > #LIANES
end

-- Depot : par le cote droit du coffre de depot, depuis (1, 0, -1).
local function deposer()
  local ok, err = allerA(1, 0, -1)
  if ok then
    tourner(3)
  elseif etat.x == 1 and etat.y == 0 and etat.z == -2 then
    -- un coffre occupe (1, 0, -1) (depot double) : on depose dedans, de face
    tourner(0)
    local okL = pcall(peripheral.call, "front", "list")
    if not okL then return false, err end
  else
    return false, err
  end
  local graines = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d then
      local n = 0
      if estGraine(d.name) then
        local garde = math.max(0, math.min(d.count, #LIANES - graines))
        graines = graines + garde
        n = d.count - garde
      elseif not estCharbon(d.name) and d.name ~= COBBLE then
        n = d.count
      end
      if n > 0 then turtle.select(s); turtle.drop(n) end
    end
  end
  turtle.select(1)
  journal("Perles deposees au coffre de depot")
  return true
end

-- Carburant : coffre du haut de la base (0, 1, 0), depuis (1, 1, 0).
local function refaireLePlein()
  if carburant() >= CARBURANT_MIN then return true end
  bruler(CARBURANT_VISE)
  if carburant() >= CARBURANT_MIN then return true end
  local ok, err = allerA(1, 0, -1)
  if not ok and etat.x == 1 and etat.y == 0 and etat.z == -2 then ok, err = true, nil end
  if ok then ok, err = axe("y", 1) end
  if ok then ok, err = axe("z", 0) end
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
local function tournee(forcer)
  local f = lireFerme()
  f.lianes = f.lianes or {}
  local recolte = false
  local rangs, vus = {}, {}
  for _, l in ipairs(LIANES) do
    if not vus[l.z] then vus[l.z] = true; rangs[#rangs + 1] = l.z end
  end
  for _, z in ipairs(rangs) do
    -- 1. coup d'oeil au sol : liane arrivee ? a controler ?
    local aControler = false
    for _, l in ipairs(LIANES) do
      if l.z == z then
        local s = f.lianes[l.cle] or {}
        local bloc, err = regarder(l)
        if bloc == nil then return false, err end
        local t = maintenant()
        -- l'heure du jeu peut reculer (`/time set`) : ne pas attendre une date
        -- devenue lointaine
        if (s.sol or 0) > t then s.sol = t end
        if (s.plante or 0) > t then s.plante = t end
        if (s.verif or 0) > t + AGE_MUR * PAS_MIN then s.verif = nil end
        if (s.graine or 0) > t + VERIF_GRAINE_SUITE then s.graine = nil end
        if bloc then
          s.vu = { name = bloc.name, state = bloc.state }
          if not s.sol then
            s.sol = t
            s.plante = s.plante or t
            journal("Liane " .. l.cle .. " arrivee au sol")
          end
          if forcer or t >= (s.verif or 0) then aControler = true end
        elseif s.sol then
          s = {}                -- cassee ou recoltee a la main
        elseif s.plante and t >= (s.graine or s.plante + VERIF_GRAINE) then
          local la, errG = graineLa(l)
          if la == nil then return false, errG end
          if la then
            s.graine = t + VERIF_GRAINE_SUITE
          else
            journal("Liane " .. l.cle .. " : la graine n'est plus la (eau ?)")
            s = {}
          end
        end
        f.lianes[l.cle] = s
      end
    end
    ecrireFerme(f)
    -- 2. lecture de l'age des fleurs, recolte seulement si toutes sont mures
    if aControler and not forcer then
      local res, err = examiner(z)
      if not res then return false, err end
      local t = maintenant()
      for _, l in ipairs(LIANES) do
        local r = res[l.cle]
        local s = f.lianes[l.cle]
        if r and s and s.sol then
          if r.tete and r.fleurs > 0 and r.mini >= AGE_MUR then
            s.pret = true
          else
            s.pret = false
            s.fleurs, s.mini = r.fleurs, r.mini
            s.verif = t + math.max(ATTENTE, (AGE_MUR - (r.fleurs > 0 and r.mini or 0)) * PAS_MIN)
            if r.tete then
              journal(("Liane %s : %d fleur(s) lue(s), la plus jeune a %d/%d"):format(l.cle, r.fleurs,
                r.fleurs > 0 and r.mini or 0, AGE_MUR))
            end
          end
        end
      end
      ecrireFerme(f)
    end
    -- 3. recolte et replantage
    for _, l in ipairs(LIANES) do
      if l.z == z then
        local s = f.lianes[l.cle] or {}
        local t = maintenant()
        if s.sol and (forcer or s.pret) then
          ecrireFerme(f)
          recolter(l)
          f = lireFerme()
          s = {}
          recolte = true
        end
        if not s.sol and not s.plante and compter(estGraine) > 0 then
          local ok = planter(l)
          if ok then s.plante = t end
        end
        f.lianes[l.cle] = s
        ecrireFerme(f)
      end
    end
  end
  return true, recolte
end

local function garer()
  return allerA(X_ALLEE, PLANCHER, Z_PUITS)
end

local function boucle(forcer)
  while true do
    etat.mode = "tournee"
    sauver()
    if carburant() < CARBURANT_MIN then
      local ok, err = refaireLePlein()
      if not ok then journal("Carburant : " .. tostring(err or "plus de charbon au coffre du haut")) end
    end
    local f = lireFerme()
    if not f.construite then
      local ok, err = construire()
      if not ok then
        journal("Construction impossible : " .. tostring(err))
        garer()
        return
      end
    end
    local ok, res = tournee(forcer)
    if not ok then journal("Tournee interrompue : " .. tostring(res)) end
    if aDeposer() then
      deposer()
      refaireLePlein()
    end
    garer()
    etat.mode = "attente"
    sauver()
    if forcer then return end
    signaler(("%d graine(s), prochaine tournee dans %d min"):format(compter(estGraine),
      math.floor(ATTENTE / 60)), true)
    -- signe de vie toutes les minutes pendant l'attente (central : muette apres 15 min)
    local info = { role = "fermiere", x = etat.x, y = etat.y, z = etat.z, dir = etat.dir,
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

if args[1] == "jalons" then
  if radio and radio.afficherJalons then radio.afficherJalons()
  else print("Jalons indisponibles (radio.lua absent : tape 'maj').") end
  return
end

if args[1] == "etat" then
  local f = lireFerme()
  local t = maintenant()
  print(("Ferme %s, %d recolte(s), %d perle(s)"):format(f.construite and "construite" or "a construire",
    f.recoltes or 0, f.perles or 0))
  for _, l in ipairs(LIANES) do
    local s = (f.lianes or {})[l.cle] or {}
    local txt = "vide"
    if s.sol then
      txt = ("au sol depuis %d min"):format(math.floor((t - s.sol) / 60))
      if s.fleurs then
        txt = txt .. ((", %d fleur(s) lue(s), la plus jeune a %d/%d"):format(s.fleurs, s.mini or 0, AGE_MUR))
      end
    elseif s.plante then
      txt = ("plantee il y a %d min"):format(math.floor((t - s.plante) / 60))
    end
    print(("  %-6s %s"):format(l.cle, txt))
    if s.vu and s.vu.state then
      local p = {}
      for k, v in pairs(s.vu.state) do p[#p + 1] = k .. "=" .. tostring(v) end
      if #p > 0 then print("         " .. table.concat(p, " ")) end
    end
  end
  return
end

-- carburant donne par la pionniere
bruler(CARBURANT_VISE)
print(("Fermiere #%d (%s), carburant %s"):format(os.getComputerID(),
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
  journal(("Depart du berceau avec %d graine(s)"):format(compter(estGraine)))
end
signaler("demarrage", true)
boucle(args[1] == "recolter")
