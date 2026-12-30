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
--      bucheronne vers     rapporter 8 String de plus (arbre a vers)
--      bucheronne journal [n]   les n dernieres lignes du journal (fichier « journal »)
--      bucheronne jalons   les grandes etapes, avec leur date (fichier « jalons »)
--      bucheronne cimes    survoler le bois : buches restees en l'air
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
local COUPES_PAR_TOUR = 12  -- arbres coupes au plus par tournee (tous : le carburant et le plafond du depot limitent)
local LIMITE_BUCHES = 192   -- au depot : au-dela, elle ne coupe plus
local POUSSES_GARDEES = 16  -- pousses de chene gardees (le surplus va au depot)
local CARBURANT_MIN = 500   -- sous ce niveau, elle va au coffre carburant
local CARBURANT_VISE = 900
local SEC = 40              -- sous ce niveau, elle ne bouge plus : elle attend du charbon
local RESERVE = 60          -- carburant jamais depense en tournee (de quoi rentrer et se depanner)
local DEPANNAGE = 150       -- sous ce niveau, sans charbon au coffre, elle brule des buches de sa recolte
local POUSSES_MIN = 1       -- sans pousse du tout au moment de couper, elle balaie les feuilles (dernier recours : ~90 de carburant pour ~2 pousses)
local POUSSES_CIBLE = 4     -- sous ce stock, elle ramasse au sol les pousses tombees des feuilles qui se decomposent
local POUSSES_DEPOT = 64    -- sans Shears : tant que le depot en a moins, elle ramasse au sol tout ce qu'elle peut (Bone Meal du Crucible)
local poussesDepot = nil    -- pousses de chene vues au depot a son dernier passage
local aRamasser = {}        -- ramassages au sol en attente (voir tournee)
local DELAI_RAMASSAGE = 150 -- s apres la coupe : ~90 % des feuilles sont tombees, les pousses restent 5 min au sol
local RAYON_BRANCHES = 4    -- les branches d'un gros chene (a branches) se suivent jusqu'a 4 cases du tronc
local H_RATISSAGE = 12      -- hauteur explore au-dessus d'un emplacement pour retrouver des branches laissees
local DEPENSE_BRANCHES = 250 -- carburant au plus depense a suivre les branches d'un arbre
local H_ANNEAU = 7          -- hauteur degagee en 3x3 autour de la pousse (un chene a besoin de 4 a 7 blocs libres)
local H_COLONNE = 14        -- gros chene : colonne libre jusque-la
local COLONNES_LIBRES = { 6, 10, 14, 18, 22 }   -- entre les arbres : jamais une pousse, on peut y passer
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

local TRONCS = {}           -- colonnes des troncs de nos arbres
for _, t in ipairs(ARBRES) do TRONCS[t.x .. "," .. t.z] = true end

-- Arbre a vers : un chene a part, devant la base, loin du bois (l'infestation
-- gagne les feuilles voisines). Il n'est pas dans ARBRES : la tournee ne le
-- coupe pas.
local VERS = {
  arbre = { x = 8, z = 6, cle = "8,6" },
  MODEM = "computercraft:wireless_modem_normal",
  CROOK = "exdeorum:crook", VER = "exdeorum:silkworm", FIL = "minecraft:string",
  VOULUS = 8,               -- String a rapporter (2 Wool), puis elle s'arrete
  ATTENTE = 240,            -- s pour que le ver gagne tout le feuillage
  HAUT = 8,                 -- couches de feuilles regardees
  CARBURANT = 700,          -- pour une recolte
}
TRONCS[VERS.arbre.cle] = true
RANGEES[VERS.arbre.z] = true
function VERS.garde(nom)
  return nom == VERS.CROOK or nom == VERS.VER or nom == VERS.MODEM      -- modem : jamais rendu au depot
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

-- Grandes etapes, notees une seule fois dans le fichier « jalons » (radio.lua).
local function jalon(texte, detail)
  if radio and radio.jalon then radio.jalon(texte, detail) end
end

-- Les String mises au depot : a VERS.VOULUS, elle ne retourne plus a l'arbre.
function VERS.compter(n)
  local v = lireTable("vers")
  if not v then return end
  v.livres = (v.livres or 0) + n
  ecrireTable("vers", v)
  jalon("Premieres String au depot", n .. " String")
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

local function libres()
  local n = 0
  for s = 1, 16 do if turtle.getItemCount(s) == 0 then n = n + 1 end end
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
local brulees = 0            -- buches brulees comme carburant (pour ne pas les compter en negatif)
local function urgence()
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not estLaPousse(d.name) and not estTerre(d.name) then
      turtle.select(s)
      if turtle.refuel(1) then
        if estBuche(d.name) then brulees = brulees + 1 end
        turtle.select(1); return true
      end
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
-- Shears : des feuilles entieres pour le Composter de la base (Bone Meal du
-- Porcelain Crucible). Le mod regne-recettes (1.1.0 ou plus) en fait un outil de
-- tortue. Elles prennent la place du modem le temps d'une coupe, et ne cassent
-- que les feuilles vues en chemin : pas de carburant en plus. Neuves seulement
-- (CC:Tweaked refuse un outil use) ; elles ne s'usent pas sur la tortue.
-- Elle les trouve au depot, et s'arrete a CIS.VOULUES feuilles au depot.
-- ---------------------------------------------------------------------
local CIS = {
  NOM = "minecraft:shears",
  VOULUES = 64,             -- feuilles au depot (0 : ne cueille jamais)
  depot = nil,              -- feuilles vues au depot a son dernier passage
  cote = nil,               -- "left" ou "right" quand elles sont equipees
  refus = false,            -- la tortue ne peut pas les porter (mod absent) : jusqu'au prochain demarrage
}
function CIS.est(nom) return nom == CIS.NOM end
function CIS.estModem(nom) return nom:find("^computercraft:wireless_modem") ~= nil end

-- Cote d'un outil equipe dont le nom verifie test.
function CIS.coteDe(test)
  for cote, lire in pairs({ left = turtle.getEquippedLeft, right = turtle.getEquippedRight }) do
    local it = lire()
    if it and test(it.name) then return cote end
  end
end

function CIS.changer(cote, slot)
  turtle.select(slot)
  local ok = (cote == "left" and turtle.equipLeft or turtle.equipRight)()
  turtle.select(1)
  return ok
end

-- En a-t-elle, et peuvent-elles servir ?
function CIS.pretes()
  return not CIS.refus and (CIS.cote ~= nil or trouver(CIS.est) ~= nil)
end

-- Faut-il cueillir sur cet arbre ? Les pousses pour replanter d'abord : les
-- feuilles cueillies n'en donnent pas.
function CIS.utile()
  return CIS.pretes() and CIS.depot ~= nil and compter(estLaPousse) >= POUSSES_CIBLE
    and CIS.depot + compter(estFeuille) < CIS.VOULUES
end

-- Shears a la place du modem, jamais de la pioche.
function CIS.equiper()
  local pioche = CIS.coteDe(function(nom) return nom:find("pickaxe", 1, true) ~= nil end)
  local slot = trouver(CIS.est)
  if not (pioche and slot) then return false end
  local cote = pioche == "left" and "right" or "left"
  if CIS.changer(cote, slot) then CIS.cote = cote; return true end
  CIS.refus = true
  journal("Shears refusees comme outil (mod regne-recettes 1.1.0 absent, ou Shears usees) : je les rends au depot")
  return false
end

-- Remet le modem (ou libere le cote). Aussi au demarrage : elle a pu etre
-- arretee en pleine coupe.
function CIS.ranger()
  local cote = CIS.coteDe(CIS.est)
  CIS.cote = nil
  if not cote then return end
  local slot = trouver(CIS.estModem)
  if not slot then
    for s = 1, 16 do if turtle.getItemCount(s) == 0 then slot = s; break end end
  end
  if not slot then CIS.cote = cote; return end      -- inventaire plein : au prochain arbre
  CIS.changer(cote, slot)
  if radio and radio.ouvrir then pcall(radio.ouvrir) end
end

-- Casse la feuille qu'elle regarde, si les Shears sont en place.
function CIS.cueillir()
  if CIS.cote and libres() >= 2 then turtle.dig(CIS.cote) end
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
-- Buches d'arbres naturels (la base est dans une sparse_jungle, pleine de gros chenes a lianes) :
-- quand elle creuse un tronc en passant, ou en voit un au-dessus d'elle dans un couloir,
-- l'arbre reste en l'air (les buches ne tombent pas). Elle note l'endroit ; traiterBouts
-- recupere ensuite ces buches, a portee de ses emplacements seulement.
local bouts, enSuivi = {}, false
local CIMES                 -- buches restees en l'air dans un bois herite (plus bas)
local function noterBout(x, y, z)
  if enSuivi or #bouts >= 12 then return end
  for _, g in ipairs(bouts) do if g[1] == x and g[2] == y and g[3] == z then return end end
  bouts[#bouts + 1] = { x, y, z }
end
local function DIR_VECTEUR(d) return { DX[d], DZ[d] } end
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
      -- au sol, dans un couloir : une buche au-dessus (arbre naturel, tronc coupe plus bas) ?
      if ny == 0 and not TRONCS[nx .. "," .. nz] and not enSuivi then
        local vuH, bH = turtle.inspectUp()
        if vuH and estBuche(bH.name) then noterBout(nx, 1, nz) end
      end
      return true
    end
    etat.mouvement = nil
    local vu, bloc = INSPECTER[sens]()
    if vu then
      if bloc.name:find("^computercraft:") then
        sleep(2)                 -- une tortue : elle va passer
      elseif peutCreuser(nx, ny, nz, bloc.name) then
        if estBuche(bloc.name) and not TRONCS[nx .. "," .. nz] then noterBout(nx, ny, nz) end
        CREUSER[sens](CIS.cote and estFeuille(bloc.name) and CIS.cote or nil)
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
local function colonneLibre(x1, x2)
  local meilleure, cout = nil, math.huge
  for _, c in ipairs(COLONNES_LIBRES) do
    local d = math.abs(x1 - c) + math.abs(c - x2)
    if d < cout then meilleure, cout = c, d end
  end
  return meilleure
end

local function allerA(x, z)
  -- dans l'air au-dessus d'une pousse (arret en plein degagement) : sortir
  -- d'abord par le couloir, jamais redescendre sur la pousse
  if etat.y > 0 and RANGEES[etat.z] then
    local ok, err = axe("z", etat.z + 1)
    if not ok then return false, err end
  end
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
    -- d'un couloir a l'autre : par une colonne libre entre les arbres (bien
    -- plus court que la voie x = 3) ; sinon par la voie
    local xc = X_VOIE
    if etat.z <= -8 and z <= -8 and etat.x >= COLONNES_LIBRES[1] and x >= COLONNES_LIBRES[1] then
      xc = colonneLibre(etat.x, x)
    end
    ok, err = axe("x", xc)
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
    jalon("Premiere pousse plantee")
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

-- Casse (sans bouger) le bloc devant elle s'il gene : jamais une pousse, ni
-- ce que peutCreuser interdit (base, ferme des perles, blocs CC:Tweaked).
local function degagerDevant()
  for _ = 1, 6 do
    local vu, bloc = turtle.inspect()
    if not vu then return end
    local d = DIR_VECTEUR(etat.dir)
    if estPousse(bloc.name) or not peutCreuser(etat.x + d[1], etat.y, etat.z + d[2], bloc.name) then return end
    turtle.dig()
    sleep(0.2)          -- sable, gravier qui tombent
  end
end

-- Un chene ne pousse que si une colonne libre l'attend : un tronc de 4 a 7
-- blocs et, au-dessus du premier, un carre de 3 x 3 (les feuilles, elles,
-- remplacent seulement l'air, les feuilles et l'herbe). Un bloc de terre
-- sur la pousse (colline) l'empeche de grandir a jamais. Elle degage donc le
-- 3 x 3 jusqu'a H_ANNEAU de haut, puis la colonne tant qu'un bloc la ferme
-- (gros chene, jusqu'a H_COLONNE). Elle ne descend jamais sur la pousse : elle
-- travaille depuis le dessus (y >= 1). Depuis le couloir, face a l'arbre.
local function degager(a)
  local function sortir()
    if etat.y > 0 then axe("z", a.z + 1) end     -- par le haut, jamais sur la pousse
    axe("y", 0)
    tourner(2)
  end
  local ok, err = axe("y", 1)
  if ok then ok, err = axe("z", a.z) end
  if not ok then sortir(); return false, err end
  for y = 1, H_ANNEAU do
    ok, err = axe("y", y)
    if not ok then break end
    -- les 4 cases en croix : les deux voisines en z par un pas, les deux autres de la case centrale
    for _, dz in ipairs({ 1, -1 }) do
      ok, err = axe("z", a.z + dz)
      if not ok then break end
      tourner(1); degagerDevant()      -- diagonales
      tourner(3); degagerDevant()
      ok, err = axe("z", a.z)
      if not ok then break end
    end
    if not ok then break end
    tourner(1); degagerDevant()
    tourner(3); degagerDevant()
  end
  -- colonne : tant qu'un bloc ferme le haut (gros chene)
  while ok and etat.y < H_COLONNE do
    local vu = turtle.inspectUp()
    if not vu then break end
    ok, err = axe("y", etat.y + 1)
  end
  sortir()
  return ok, err
end

-- Un gros chene (10 % des pousses) n'a pas qu'un tronc droit : de grosses
-- branches de buches partent en diagonale vers les touffes de feuilles. Si on
-- ne les coupe pas, elles restent en l'air, gardent leurs feuilles en vie
-- (aucune pousse ne tombe) et les buches sont perdues. En montant, elle
-- regarde donc les 4 cotes de chaque case du tronc (tourner ne coute rien) ;
-- une buche vue est une graine : elle suit les buches de proche en proche
-- comme un filon (diagonales comprises), dans un rayon et avec un carburant
-- bornes, le retour toujours garanti.
local function distance(x1, z1, x2, z2) return math.abs(x1 - x2) + math.abs(z1 - z2) + 3 end


-- Contenu de la case voisine : d = 0..3 (horizontal), 4 (dessus), 5 (dessous).
local function inspecter(d)
  local vu, b
  if d == 4 then vu, b = turtle.inspectUp()
  elseif d == 5 then vu, b = turtle.inspectDown()
  else tourner(d); vu, b = turtle.inspect() end
  return vu and b.name or nil
end
local function posVoisin(d)
  if d == 4 then return etat.x, etat.y + 1, etat.z end
  if d == 5 then return etat.x, etat.y - 1, etat.z end
  return etat.x + DX[d], etat.y, etat.z + DZ[d]
end

-- Les 4 cotes de la case : les buches vues deviennent des graines.
local function regarderCotes_(graines)
  for d = 0, 3 do
    local nom = inspecter(d)
    if nom and estBuche(nom) then graines[#graines + 1] = { posVoisin(d) }
    elseif nom and estFeuille(nom) then CIS.cueillir() end
  end
end

-- Peut-elle encore s'eloigner ? (retour au couloir en dessous de l'arbre garanti)
local function peutContinuer(a, urgence)
  local f = carburant()
  if f == math.huge then return true end
  local retour = math.abs(etat.x - a.x) + math.abs(etat.z - (a.z + 1)) + etat.y
    + distance(a.x, a.z + 1, PARKING_X, PARKING_Z) + 4
  return f - retour >= (urgence and 10 or RESERVE)
end

-- Dans la zone d'un arbre (rayon RAYON_BRANCHES autour d'un de nos troncs) ? Les
-- cimes de deux voisins se melent : une buche coupee par le suivi de l'un ne
-- doit pas laisser l'autre bout de la branche hors de portee de l'autre.
local function dansUneZone(x, z)
  for _, t in ipairs(ARBRES) do
    if math.abs(x - t.x) <= RAYON_BRANCHES and math.abs(z - t.z) <= RAYON_BRANCHES then return true end
  end
  return false
end

local function allerCase(x, y, z)
  local ok = axe("y", y)
  if ok then ok = axe("x", x) end
  if ok then ok = axe("z", z) end
  return ok
end

-- partout : regarde les diagonales des 4 cotes (bois herite : on ne sait plus d'ou
-- partait la branche).
local function suivreBranches(a, graines, urgence, partout)
  enSuivi = true
  local f0 = carburant()
  local pile, fait, vus = {}, {}, {}
  local function ajouter(x, y, z)
    local k = x .. "," .. y .. "," .. z
    if fait[k] or vus[k] then return end
    if not dansUneZone(x, z) then return end
    if TRONCS[x .. "," .. z] and not (x == a.x and z == a.z) then return end   -- jamais le tronc d'un voisin
    vus[k] = true
    pile[#pile + 1] = { x = x, y = y, z = z, k = k }
    return true
  end
  for _, g in ipairs(graines) do ajouter(g[1], g[2], g[3]) end
  local cases, incomplet = 0, false
  while #pile > 0 do
    local c = table.remove(pile)
    if not fait[c.k] then
      fait[c.k] = true
      if f0 ~= math.huge and f0 - carburant() >= DEPENSE_BRANCHES then incomplet = true; break end
      if not peutContinuer(a, urgence) then incomplet = true; break end
      if allerCase(c.x, c.y, c.z) then
        cases = cases + 1
        -- les 6 faces : une buche vue est a suivre
        for d = 0, 5 do
          local nom = inspecter(d)
          if nom and estBuche(nom) then ajouter(posVoisin(d)) end
        end
        -- les diagonales : une branche peut sauter d'une arete ou d'un coin.
        -- On entre dans la case voisine vers l'exterieur, puis dans celle
        -- au-dessus (les branches partent du tronc vers le haut et le dehors),
        -- et on regarde les 6 faces de chacune ; idem au-dessus de la case.
        local function sonder6()
          for e = 0, 5 do
            local n2 = inspecter(e)
            if n2 and estBuche(n2) then ajouter(posVoisin(e)) end
          end
        end
        local function entrer(d, doublement)
          local nom = inspecter(d)
          local nx, ny, nz = posVoisin(d)
          local ici = (nom == nil or estFeuille(nom))
            and dansUneZone(nx, nz)
          if ici and not peutContinuer(a, urgence) then incomplet = true end
          if ici and peutContinuer(a, urgence) then
            local x0, y0, z0 = etat.x, etat.y, etat.z
            if allerCase(nx, ny, nz) then
              sonder6()
              if doublement and peutContinuer(a, urgence) and allerCase(nx, ny + 1, nz) then sonder6() end
            end
            allerCase(x0, y0, z0)
          end
        end
        -- « dehors » = loin du tronc le plus proche (les cimes de deux arbres voisins se melent)
        local proche, dmin = a, math.huge
        for _, t in ipairs(ARBRES) do
          local dd = math.abs(etat.x - t.x) + math.abs(etat.z - t.z)
          if dd < dmin then proche, dmin = t, dd end
        end
        local ox, oz = etat.x - proche.x, etat.z - proche.z
        local sorties = {}
        if partout or (ox == 0 and oz == 0) then sorties = { 0, 1, 2, 3 }
        else
          if ox > 0 then sorties[#sorties + 1] = 1 elseif ox < 0 then sorties[#sorties + 1] = 3 end
          if oz > 0 then sorties[#sorties + 1] = 0 elseif oz < 0 then sorties[#sorties + 1] = 2 end
        end
        for _, d in ipairs(sorties) do entrer(d, true) end
        entrer(4, false)
      end
    end
  end
  enSuivi = false
  return cases, (#pile == 0 and not incomplet)
end

-- Coupe l'arbre devant elle, revient au couloir d'acces. Le tronc se coupe
-- toujours ; les feuilles du sommet ne se balaient que si elle manque de
-- pousses (elles en donnent) : le balayage coute l'essentiel du carburant
-- d'une coupe (~70 cases par arbre). Les branches d'un gros chene se suivent
-- (suivreBranches), sans balayer.
local function couper(a, peutBalayer, urgence, aussiRatisser)
  local vu, bloc = turtle.inspect()
  if not (vu and estBuche(bloc.name)) then return false end
  turtle.dig()
  local ok, err = pas("avant", DX[2], 0, DZ[2])
  if not ok then return false, err end
  doux = true
  local feuillesAvant = compter(estFeuille)
  -- a court de pousses : les feuilles a portee du tronc sont cassees au Crook
  -- (Ex Deorum : un deuxieme tirage de leur butin, sans carburant)
  if CIS.utile() then CIS.equiper()
  elseif not urgence and not CIS.assez() then VERS.equiper() end
  local graines = {}
  local function regarderCotes() regarderCotes_(graines) end
  -- tronc : en montant, elle regarde les 4 cotes
  while true do
    if etat.y >= 1 then regarderCotes() end
    local vuH, bH = turtle.inspectUp()
    if not (vuH and estBuche(bH.name)) then break end
    turtle.digUp()
    ok, err = pas("haut", 0, 1, 0)
    if not ok then break end
  end
  local haut = etat.y
  -- une case au-dessus du tronc : les branches y commencent souvent
  do
    local nom = inspecter(4)
    if (nom == nil or estFeuille(nom)) and peutContinuer(a, urgence) then
      if axe("y", haut + 1) then regarderCotes() end
    end
  end
  -- monde d'avant le suivi des branches : l'ancien arbre de cet emplacement a pu
  -- laisser des branches au-dessus du tronc ; on regarde plus haut, une fois
  if aussiRatisser then
    local y = etat.y
    while y < H_RATISSAGE and peutContinuer(a, urgence) do
      y = y + 1
      if not axe("y", y) then break end
      regarderCotes()
    end
  end
  local fini = true
  if #graines > 0 then
    local avant = compter(estBuche)
    local cases, f = suivreBranches(a, graines, urgence)
    fini = f
    journal(("Branches suivies en %s : %d case(s), %d buche(s) en plus%s"):format(a.cle, cases,
      compter(estBuche) - avant, f and "" or " (pas fini : carburant ou limite)"))
  end
  -- ecrit ici, en haut de l'arbre : meme si le retour echoue
  local cueillies = compter(estFeuille) - feuillesAvant
  if cueillies > 0 then
    journal(("Feuilles : %d cueillie(s) aux Shears en %s, %d sur moi"):format(cueillies, a.cle, feuillesAvant + cueillies))
    jalon("Premieres feuilles cueillies", cueillies .. " feuilles")
  end
  CIS.ranger()                    -- balayer cherche des pousses, pas des feuilles
  -- retour dans la colonne du tronc, puis en bas
  allerCase(a.x, etat.y, a.z)
  -- avec un Crook le balayage rend environ deux fois plus : il se fait plus tot
  local seuil = VERS.aCrook() and POUSSES_CIBLE or POUSSES_MIN
  local balayer_ = compter(estLaPousse) < seuil
  if balayer_ and not peutBalayer() then balayer_ = false end
  if balayer_ then
    VERS.equiper()
    -- cime : 2 couches de rayon 1 au-dessus, 2 de rayon 2 dessous
    for _, c in ipairs({ { 1, 1 }, { 0, 1 }, { -1, 2 }, { -2, 2 } }) do
      local y = haut + c[1]
      if y >= 1 then
        axe("y", y)
        balayer(a.x, a.z, c[2])
      end
    end
  end
  VERS.ranger()
  doux = false
  ok, err = axe("y", 0)
  if ok then ok, err = axe("x", a.x) end
  if ok then ok, err = axe("z", a.z + 1) end
  if not ok then return false, err end
  tourner(2)
  local b = lireBois()
  b.coupes = (b.coupes or 0) + 1
  ecrireBois(b)
  return true, balayer_, fini
end

-- Detecteur de branches oubliees. Depuis le tronc, elle ne voit que les buches
-- collees aux 4 faces de la colonne : une branche qui part en diagonale (a la fois
-- en x et en z) n'est jamais vue, et reste en l'air. Mais les feuilles qui
-- l'entourent ne se decomposent pas : ~2 minutes apres la coupe, une feuille
-- encore la, a cote de la colonne, trahit une branche. Elle monte donc dans
-- la colonne du tronc (jamais sur la pousse), regarde les 4 cotes de chaque niveau
-- (feuille ou buche) et, aux niveaux ou il en reste, fait le tour de l'anneau de
-- rayon 1 (les buches de l'anneau sont coupees, celles qui touchent l'anneau sont
-- des graines) avant de suivre les branches. A faire apres le delai de
-- decomposition (DELAI_RAMASSAGE) ; aussi une fois par emplacement pour les arbres
-- coupes avant ce suivi.
local ANNEAU = { { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 }, { 1, 0 } }
local function ratisser(a, urgence)
  local ok = axe("y", 1)
  if ok then ok = axe("z", a.z) end
  local graines, niveaux = {}, {}
  local complet = ok
  doux = true
  enSuivi = true                  -- les buches creusees ici ne sont pas des « bouts » d'arbre naturel
  local f0, avant = carburant(), compter(estBuche)
  if ok then
    for y = 2, H_RATISSAGE do
      if not axe("y", y) then break end
      local signe = false
      for d = 0, 3 do
        local nom = inspecter(d)
        if nom and estBuche(nom) then graines[#graines + 1] = { posVoisin(d) }; signe = true
        elseif nom and estFeuille(nom) then signe = true end
      end
      if signe then niveaux[#niveaux + 1] = y end
      if not peutContinuer(a, urgence) then complet = false; break end
    end
    table.sort(niveaux, function(u, v) return u > v end)
    for i = 1, math.min(#niveaux, 3) do
      local y = niveaux[i]
      if not peutContinuer(a, urgence) then complet = false; break end
      allerCase(a.x, etat.y, a.z)
      axe("y", y)
      for _, c in ipairs(ANNEAU) do
        local n0 = compter(estBuche)
        if allerCase(a.x + c[1], y, a.z + c[2]) then
          if compter(estBuche) > n0 then graines[#graines + 1] = { etat.x, etat.y, etat.z } end
          for d = 0, 3 do
            local nom = inspecter(d)
            if nom and estBuche(nom) then graines[#graines + 1] = { posVoisin(d) } end
          end
        end
      end
      allerCase(a.x, y, a.z)
    end
    if #graines > 0 then
      local cases, fini = suivreBranches(a, graines, urgence)
      complet = complet and fini
    end
    if #niveaux > 0 or compter(estBuche) > avant then
      journal(("Restes de cime en %s (feuilles ou buches aux niveaux %s) : %d buche(s) recuperees, %s de carburant%s"):format(
        a.cle, table.concat(niveaux, ","), compter(estBuche) - avant,
        tostring(f0 ~= math.huge and f0 - carburant() or "?"), complet and "" or " (pas fini : carburant ou limite)"))
    end
  end
  enSuivi = false
  allerCase(a.x, etat.y, a.z)
  doux = false
  if etat.y > 0 then axe("z", a.z + 1) end
  axe("y", 0)
  tourner(2)
  return ok and complet
end

-- Pousses tombees au sol : apres la coupe, les feuilles se decomposent toutes seules
-- (en une ou deux minutes) et lachent des pousses, des batons, des pommes, qui restent
-- 5 minutes par terre. Elle passe en vol (y = 1) au-dessus des cases du sol sous la
-- cime et ramasse ce qu'il y a dessous (suckDown) : ~25 cases pour environ 2 pousses,
-- contre ~70 cases et ~90 de carburant pour balayer les feuilles une a une. Elle
-- ne descend jamais sur la pousse qu'elle vient de planter.
--
-- Le terrain du bois peut etre plus haut que la base (y = 0) : les pousses tombent
-- alors sur les terrasses qui restent autour des couloirs. Elle suit donc le relief :
-- avant chaque pas, elle ramasse devant elle (sol a sa hauteur), monte si un talus
-- barre la route, redescend apres lui, et ramasse dessous.
local H_TALUS = 5
local function suivreSol(x, z)
  local function videSous(prendre) for _ = 1, 4 do if not prendre() then break end end end
  while etat.x ~= x or etat.z ~= z do
    local d
    if etat.x ~= x then d = x > etat.x and 1 or 3 else d = z > etat.z and 0 or 2 end
    tourner(d)
    while true do
      local vu, bl = turtle.inspect()
      if not vu or estFeuille(bl.name) or estBuche(bl.name) or estHerbe(bl.name) then break end
      if etat.y >= H_TALUS or not axe("y", etat.y + 1) then return false end
    end
    videSous(turtle.suck)
    if not pas("avant", DX[d], 0, DZ[d]) then return false end
    while true do
      videSous(turtle.suckDown)
      if etat.y <= 1 then break end
      local vu, bl = turtle.inspectDown()
      if (vu and not estHerbe(bl.name)) or not axe("y", etat.y - 1) then break end
    end
  end
  return true
end

local function ramasserPousses(a)
  local avant = compter(estLaPousse)
  doux = true
  local ok = axe("y", 1)
  if ok then
    local sens = 1
    for dz = 2, -2, -1 do
      local largeur = (math.abs(dz) == 2) and 1 or 2      -- sans les coins de la cime
      local de, fin, pa = -largeur, largeur, 1
      if sens < 0 then de, fin, pa = largeur, -largeur, -1 end
      for dx = de, fin, pa do suivreSol(a.x + dx, a.z + dz) end
      sens = -sens
    end
  end
  if not suivreSol(a.x, a.z + 1) then allerCase(a.x, etat.y, a.z + 1) end
  doux = false
  axe("y", 0)
  tourner(2)
  return compter(estLaPousse) - avant
end

-- Ce qui se jette sur place : gravats des collines creusees en chemin.
-- Dechets : cailloux, herbes, graines de ble, pommes... jamais une graine d'Ender Tendril.
local function estDechet(nom)
  if nom:find("tendril", 1, true) then return false end
  if nom == "minecraft:apple" then return true end
  for _, m in ipairs(JETER) do
    if nom:find(m, 1, true) then return true end
  end
  return false
end

-- A ne jamais faire face a un coffre : les dechets iraient dedans. Au parking
-- ou dans la foret, ils tombent par terre.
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
    if d and estDechet(d.name) then turtle.select(s); turtle.drop() end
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
    if d and not estCharbon(d.name) and not estTerre(d.name) and not estDechet(d.name) then
      if estLaPousse(d.name) then
        pousses = pousses + d.count
        if pousses > POUSSES_GARDEES then return true end
      elseif not VERS.garde(d.name) and (not CIS.est(d.name) or CIS.refus) then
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

-- Des Shears vues au depot mais pas prises : dit pourquoi, une fois par raison
-- (vu en jeu le 27 dec. : elles sont restees au depot sans une ligne au journal).
function CIS.echec(raison)
  CIS.dits = CIS.dits or {}
  if CIS.dits[raison] then return end
  CIS.dits[raison] = true
  journal("Shears au depot mais pas prises : " .. raison)
end

-- Prend au depot (devant elle) une paire de Shears neuves. turtle.suck ne prend
-- que la premiere case : elles y sont d'abord amenees. Un Storage Controller ne
-- sait pas le faire : il les pousse dans le coffre a cuire (1, 0, 0). Un modem
-- equipe cache le bloc de son cote : l'echange passe par le cote de la pioche.
-- Sort du depot (devant elle) un outil neuf verifiant `est`. Renvoie true s'il
-- est dans son inventaire ; `echec` recoit ce qui l'en empeche.
function CIS.sortir(est, echec, n)
  n = n or 1
  local function lire(cote)
    local ok, c = pcall(peripheral.call, cote, "list")
    return ok and type(c) == "table" and c or {}
  end
  local function chercher(cote)
    for s, it in pairs(lire(cote)) do
      if est(it.name) then
        local ok, d = pcall(peripheral.call, cote, "getItemDetail", s)
        if not (ok and type(d) == "table" and (d.damage or 0) > 0) then return s end
      end
    end
  end
  local dir0 = etat.dir
  if tostring(peripheral.getType("front")):find("functionalstorage", 1, true) then
    if etat.x ~= 1 or etat.z ~= -1 then
      if chercher("front") then echec("je ne suis pas en (1,0,-1), sans coffre a cuire a cote") end
      return
    end
    tourner(0)                                       -- face au coffre a cuire
    if not chercher("front") then                    -- sinon : laissees la par un arret
      local de, vers = "left", "front"
      if CIS.coteDe(function(nom) return nom:find("pickaxe", 1, true) ~= nil end) == "right" then
        tourner(dir0)
        de, vers = "front", "right"
      end
      local s = chercher(de)
      if s then
        local ok, pousse = pcall(peripheral.call, de, "pushItems", vers, s, n)
        if not ok or pousse == 0 then
          echec("le Controller ne les pousse pas dans le coffre a cuire (" .. tostring(pousse) .. ")")
        end
      end
      tourner(0)
    end
  end
  local k = chercher("front")
  if k then
    local contenu, place = lire("front"), true
    if k ~= 1 then
      if contenu[1] then
        local ok, taille = pcall(peripheral.call, "front", "size")
        local libre
        for s = 2, (ok and taille or 27) do if not contenu[s] then libre = s; break end end
        if libre then pcall(peripheral.call, "front", "pushItems", "front", 1, 64, libre) else place = false end
      end
      if place then pcall(peripheral.call, "front", "pushItems", "front", k, n, 1) end
    end
    if place then
      local vide
      for s = 1, 16 do if turtle.getItemCount(s) == 0 then vide = s; break end end
      turtle.select(vide)
      turtle.suck(n)
      local d = turtle.getItemDetail(vide)
      if d and not est(d.name) then turtle.drop() end    -- le coffre a change entre-temps
      turtle.select(1)
    end
    if not trouver(est) then echec("je n'arrive pas a les sortir du coffre") end
  end
  tourner(dir0)
  return trouver(est) ~= nil
end

-- A court de pousses, elle en reprend au depot (vu en jeu le 29 dec. : sans
-- elles, plus rien a planter alors que le depot peut en avoir).
function CIS.reprendrePousses()
  local avant = compter(estLaPousse)
  if avant >= POUSSES_CIBLE or libres() < 3 then return end
  CIS.sortir(estLaPousse, function(r) journal("Pousses au depot mais pas prises : " .. r) end,
    POUSSES_GARDEES - avant)
  local pris = compter(estLaPousse) - avant
  if pris > 0 then journal(("%d pousse(s) reprise(s) au depot"):format(pris)) end
end

function CIS.prendre()
  if CIS.refus or CIS.pretes() or CIS.VOULUES <= 0 or CIS.depot >= CIS.VOULUES or libres() < 3 then return end
  if CIS.sortir(CIS.est, CIS.echec) then
    journal("Shears prises au depot : je cueille des feuilles en coupant, pour le Composter")
    jalon("Shears prises au depot")
  end
end

-- Nee sans modem (ou il est reste dans son inventaire) : le central ne la voit
-- pas. Elle prend celui du depot s'il y en a un.
function CIS.reprendreModem()
  if not radio or radio.actif() then return end
  local function est(nom) return nom == VERS.MODEM end
  if not trouver(est) and (libres() < 3
      or not CIS.sortir(est, function(r) journal("Modem pas pris : " .. r) end)) then return end
  if radio.equiper() then journal("Modem pris : le central me voit") end
end

-- Le Crook, pose au depot par la pionniere quand il faut de la laine.
function VERS.prendre()
  if trouver(function(n) return n == VERS.CROOK end) or libres() < 4 then return end
  if CIS.sortir(function(n) return n == VERS.CROOK end, function(r) journal("Crook pas pris : " .. r) end) then
    ecrireTable("vers", { livres = 0 })
    journal("Crook pris au depot : j'irai chercher des String")
  end
end

local function deposer()
  local ok, err = versLeDepot()
  if not ok then return nil, err end
  local feuilles = compter(estFeuille)
  local pousses = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not estCharbon(d.name) and not estTerre(d.name) and not estDechet(d.name) then
      local n = d.count
      if estLaPousse(d.name) then
        local garde = math.max(0, math.min(d.count, POUSSES_GARDEES - pousses))
        pousses = pousses + garde
        n = d.count - garde
      elseif CIS.est(d.name) and not CIS.refus then
        n = d.count - 1
      elseif VERS.garde(d.name) then
        n = d.count - 1
      end
      if n > 0 then
        turtle.select(s)
        for _ = 1, 20 do
          if turtle.drop(n) or turtle.getItemCount(s) == 0 then break end
          journal("Coffre de depot plein, j'attends...")
          sleep(30)
        end
        if d.name == VERS.FIL then VERS.compter(n) end
      end
    end
  end
  turtle.select(1)
  local okL, contenu = pcall(peripheral.call, "front", "list")
  if not okL or type(contenu) ~= "table" then
    return nil, "rien de lisible devant moi (" .. tostring(peripheral.getType("front")) .. ")"
  end
  local n = 0
  poussesDepot, CIS.depot = 0, 0
  for _, it in pairs(contenu) do
    if estBuche(it.name) then n = n + it.count end
    if estLaPousse(it.name) then poussesDepot = poussesDepot + it.count end
    if estFeuille(it.name) then CIS.depot = CIS.depot + it.count end
  end
  if feuilles > 0 then
    journal(("Feuilles : %d deposee(s), %d au depot (j'arrete a %d)"):format(feuilles, CIS.depot, CIS.VOULUES))
  end
  CIS.reprendrePousses()
  CIS.reprendreModem()
  CIS.prendre()
  VERS.prendre()
  return n
end

-- Carburant : coffre du haut de la base (0, 1, 0), depuis (1, 1, 0).
local function refaireLePlein()
  if carburant() >= CARBURANT_MIN then return true end
  bruler(CARBURANT_VISE)
  if carburant() >= CARBURANT_MIN then return true end
  -- le coffre etait vide il y a moins de 30 min, ou plus assez de carburant
  -- pour l'aller-retour : inutile de s'user en trajets a vide
  if etat.videLe and maintenant() - etat.videLe < 1800 then return false end
  if carburant() < SEC then return false end
  local ok, err = allerA(1, -1)
  if not ok and etat.x == 2 and etat.z == -1 and etat.y == 0 then
    ok, err = true, nil              -- coffre en (1, 0, -1) : on monte en x = 2
  end
  if ok then ok, err = axe("y", 1) end
  if ok then ok, err = axe("z", 0) end
  if ok then ok, err = axe("x", 1) end
  if not ok then return false, err end
  tourner(3)
  -- plusieurs piles s'il le faut : suck ne prend que la premiere pile du coffre
  local vide = false
  for _ = 1, 8 do
    if carburant() >= CARBURANT_VISE then break end
    local slot
    for sl = 1, 16 do if turtle.getItemCount(sl) == 0 then slot = sl; break end end
    if not slot then break end
    turtle.select(slot)
    local n = math.ceil((CARBURANT_VISE - carburant()) / 80)
    if not turtle.suck(math.min(64, n)) then vide = true; break end
    local d = turtle.getItemDetail(slot)
    if d and estCharbon(d.name) then
      bruler(CARBURANT_VISE)
      turtle.select(slot)    -- bruler() a reselectionne la case 1
      if turtle.getItemCount(slot) > 0 then turtle.drop() end   -- le reste retourne au coffre
    end
    -- objet etranger : on l'emporte (le remettre bloquerait la pile suivante) ;
    -- le tri et le depot s'en chargent plus tard
  end
  turtle.select(1)
  journal("Carburant : " .. tostring(turtle.getFuelLevel()))
  etat.videLe = (vide and carburant() < CARBURANT_MIN) and maintenant() or nil   -- note seulement si le coffre est vraiment vide
  sauver()
  return carburant() >= CARBURANT_MIN
end

local function depanner()
  if carburant() >= DEPANNAGE then return end
  local brule = 0
  for sl = 1, 16 do
    local d = turtle.getItemDetail(sl)
    if d and estBuche(d.name) then
      turtle.select(sl)
      while carburant() < DEPANNAGE and turtle.getItemCount(sl) > 0 do
        if not turtle.refuel(1) then break end
        brule = brule + 1
      end
    end
  end
  turtle.select(1)
  if brule > 0 then journal(("Depannage : %d buche(s) de ma recolte brulee(s), carburant %s")
    :format(brule, tostring(turtle.getFuelLevel()))) end
end

-- ---------------------------------------------------------------------
-- Tournee
-- ---------------------------------------------------------------------

-- Le carburant permet-il ce travail (aller, cout, retour au parking) en
-- gardant RESERVE ? Elle ne depense jamais la reserve : c'est ce qui la
-- sauvait avant (panne a 3 de carburant en pleine coupe).
-- urgence : tournee de depannage (voir boucle) : reserve ramenee a 10, parce
-- que chaque arbre coupe rapporte ~5 buches, soit ~75 de carburant une fois
-- brulees, pour une dizaine de depense.
local function peutPayer(a, cout, urgence)
  local f = carburant()
  if f == math.huge then return true end
  local ax, az = a.x, a.z + 1
  return f - distance(etat.x, etat.z, ax, az) - cout - distance(ax, az, PARKING_X, PARKING_Z)
    >= (urgence and 10 or RESERVE)
end

local function siteProche(x, z)
  local meilleur, dmin = ARBRES[1], math.huge
  for _, t in ipairs(ARBRES) do
    local d = math.abs(x - t.x) + math.abs(z - t.z)
    if d < dmin then meilleur, dmin = t, d end
  end
  return meilleur
end

-- Buches d'arbres naturels notees en passant (voir noterBout) : elle les recupere,
-- avec le meme suivi que les branches, a portee de ses emplacements seulement.
local function traiterBouts()
  if #bouts == 0 then return end
  local graines = {}
  for _, g in ipairs(bouts) do
    if dansUneZone(g[1], g[3]) then graines[#graines + 1] = g end
  end
  if #graines == 0 then bouts = {}; return end
  local a = siteProche(graines[1][1], graines[1][3])
  if not peutPayer(a, 150) then return end            -- trop juste : on garde la note pour plus tard
  bouts = {}
  local x0, y0, z0 = etat.x, etat.y, etat.z
  local avant, f0 = compter(estBuche), carburant()
  doux = true
  local cases, fini = suivreBranches(a, graines, false)
  axe("x", x0); axe("z", z0); axe("y", y0)           -- retour par le haut, jamais sur une pousse
  doux = false
  tourner(2)
  journal(("Arbre naturel a portee : %d case(s), %d buche(s) recuperees, %s de carburant%s"):format(
    cases, compter(estBuche) - avant, tostring(f0 ~= math.huge and f0 - carburant() or "?"),
    fini and "" or " (pas fini : carburant ou limite)"))
end

-- Bois plante et coupe avant elle (la pionniere d'une colonie ne coupe que les
-- troncs) : des branches et des cimes d'arbres naturels restent en l'air,
-- parfois sans rien qui touche la colonne d'un emplacement, donc invisibles pour
-- ratisser(). Elle survole une fois tout le bois, par allees d'est en ouest, un
-- z sur deux (jamais celui des troncs) et un y sur deux, regarde a cote, dessus
-- et dessous, et suit chaque buche vue. Une partie par tournee, selon le
-- carburant ; b.cimes = { i = allee suivante, n = buches }, fini = true a la fin.
CIMES = { Z = { -21, -19, -17, -15, -13, -11, -9, -7 }, Y = { 3, 5, 7, 9, 11, 13, 15 },
  X1 = 4, X2 = 24, HERITES = 3, BUDGET = 400, ALLEE = 60 }

-- Premier regard sur un emplacement : une pousse, ou plusieurs troncs a leur
-- place exacte, c'est le bois d'une autre.
function CIMES.heritage(b, nom)
  if not nom or b.cimes then return end
  if estPousse(nom) then b.herites = CIMES.HERITES
  elseif estBuche(nom) then b.herites = (b.herites or 0) + 1 end
  if (b.herites or 0) >= CIMES.HERITES then
    b.cimes = { i = 1, n = 0 }
    journal("Ce bois a ete plante avant moi : je chercherai les buches restees en l'air")
  end
end

-- En l'air, vers (x, y, z) d'une allee, par une colonne sans tronc.
function CIMES.vers(x, y, z)
  local c = math.max(CIMES.X1, math.min(CIMES.X2, math.floor((etat.x - 2) / 4 + 0.5) * 4 + 2))
  if c == 2 or etat.x <= 4 then c = 4 elseif etat.x >= 24 then c = 24 end
  if etat.z ~= z then
    if not axe("x", c) then return false end
    if not (axe("y", y) and axe("z", z)) then return false end
  end
  return axe("y", y) and axe("x", x)
end

function CIMES.reste()
  local c = lireBois().cimes
  return c ~= nil and not c.fini
end

function CIMES.passer()
  local b = lireBois()
  local c = b.cimes
  if not c or c.fini then return end
  local depart = siteProche(4, -7)
  if libres() < 4 or not peutPayer(depart, 200) or not versArbre(depart) then return end
  local f0, avant = carburant(), compter(estBuche)
  local total = #CIMES.Z * #CIMES.Y
  doux, enSuivi = true, true         -- feuilles, buches et herbes seulement
  local function arret()
    return libres() < 4 or (f0 ~= math.huge and f0 - carburant() >= CIMES.BUDGET)
      or not peutContinuer(depart, false)
  end
  local stop = false
  while c.i <= total and not stop do
    local y = CIMES.Y[math.floor((c.i - 1) / #CIMES.Z) + 1]
    local k = (c.i - 1) % #CIMES.Z + 1
    local z = CIMES.Z[k]
    local de, fin = CIMES.X1, CIMES.X2
    if etat.x > 14 then de, fin = fin, de end
    -- de quoi finir l'allee et rentrer du bout du bois
    local f = carburant()
    if f ~= math.huge and f - CIMES.ALLEE - distance(CIMES.X2, z, PARKING_X, PARKING_Z) - y < RESERVE then break end
    if CIMES.vers(de, y, z) then
      local devant = de < fin and 1 or 3
      for x = de, fin, de < fin and 1 or -1 do
        if not axe("x", x) then break end          -- colline : cette allee s'arrete la
        local graines = {}
        for _, d in ipairs({ 0, 4, 5, devant }) do
          local nom = inspecter(d)
          if nom and estBuche(nom) then
            local gx, gy, gz = posVoisin(d)
            if not TRONCS[gx .. "," .. gz] then graines[#graines + 1] = { gx, gy, gz } end
          end
        end
        if #graines > 0 then
          -- vu du couloir : aucun tronc debout n'est touche
          local a = siteProche(x, z)
          suivreBranches({ x = a.x, z = a.z + 1 }, graines, false, true)
          enSuivi = true
          if arret() or not CIMES.vers(x, y, z) then stop = true; break end
        end
      end
    end
    if not stop then
      c.i = c.i + 1
      b = lireBois(); b.cimes = c; ecrireBois(b)      -- un arret n'oblige pas a tout refaire
    end
    if arret() then stop = true end
  end
  c.essais = (c.essais or 0) + 1
  local n = compter(estBuche) - avant
  c.n = c.n + math.max(0, n)
  if c.i > total or c.essais >= 40 then c.fini = true end
  b = lireBois()
  b.cimes = c
  ecrireBois(b)
  -- retour au couloir d'un emplacement, jamais sur une pousse
  local a = siteProche(etat.x, etat.z)
  local ok = CIMES.vers(a.x, etat.y, a.z + 1) and axe("y", 0)
  doux, enSuivi = false, false
  if ok then tourner(2) end
  journal(("Buches en l'air : %d recuperee(s), allee %d / %d, %s de carburant"):format(n,
    math.min(c.i - 1, total), total, tostring(f0 ~= math.huge and f0 - carburant() or "?")))
  if c.fini then jalon("Bois nettoye", c.n .. " buches en l'air") end
end

-- Les rangs tournent d'une tournee a l'autre et se parcourent en serpentin :
-- peu de marche, et aucun rang n'est toujours le dernier servi.
local function ordreArbres(b)
  b.tour = (b.tour or 0) + 1
  local ordre = {}
  for jj = 0, RANGS - 1 do
    local j = (b.tour + jj) % RANGS + 1
    local z = Z0 - ECART * (j - 1)
    local rang = {}
    for _, a in ipairs(ARBRES) do if a.z == z then rang[#rang + 1] = a end end
    if jj % 2 == 1 then
      for k = #rang, 1, -1 do ordre[#ordre + 1] = rang[k] end
    else
      for k = 1, #rang do ordre[#ordre + 1] = rang[k] end
    end
  end
  return ordre
end

-- Moyenne mobile du cout reel (carburant) d'un travail.
local function mesurer(cout, cle, depense)
  if depense and depense > 0 and depense < 2000 then
    cout[cle] = math.floor(0.6 * cout[cle] + 0.4 * depense + 0.5)
  end
end

-- Assez de pousses sur elle ? Le depot en veut d'abord POUSSES_DEPOT : le
-- Composter de la base en fait le Bone Meal du Porcelain Crucible. Avec des
-- Shears, les feuilles suffisent : pas de carburant depense pour ces pousses.
local function assezDePousses()
  local cible = POUSSES_CIBLE
  -- (avec des Shears mais assez de feuilles au depot, elle ne cueille plus)
  local cueille = CIS.pretes() and (CIS.depot or 0) < CIS.VOULUES
  if poussesDepot and poussesDepot < POUSSES_DEPOT and not cueille then cible = POUSSES_GARDEES + POUSSES_DEPOT - poussesDepot end
  return compter(estLaPousse) >= cible
end

CIS.assez = assezDePousses      -- pour couper(), defini plus haut

-- permis : elle peut couper (le depot n'est pas plein de buches).
-- buches : buches au depot (pour s'arreter au plafond en cours de tournee).
local function tournee(permis, buches, urgence)
  local b = lireBois()
  b.arbres = b.arbres or {}
  b.cout = b.cout or {}
  local cout = { sobre = b.cout.sobre or 20, balai = b.cout.balai or 110, degage = b.cout.degage or 60,
    ratisse = b.cout.ratisse or 40, ramasse = b.cout.ramasse or 30 }
  -- monde de la version precedente (des arbres ont ete coupes sans suivre leurs branches) : un ratissage
  -- unique par emplacement ; monde neuf : inutile
  if b.v == nil then
    b.v = next(b.arbres) and 1 or 2
    b.neuf = b.v == 2 or nil           -- sa toute premiere tournee (voir CIMES)
  end
  local coupes, vus, recolte, manque = 0, 0, 0, false
  local ordre = ordreArbres(b)
  b.cout = cout
  ecrireBois(b)
  -- passages de ramassage au sol en attente : { a = emplacement, t = heure de la coupe }
  aRamasser = {}
  local function servirRamassages(attendre)
    local i = 1
    while i <= #aRamasser do
      local r = aRamasser[i]
      local du = r.t + DELAI_RAMASSAGE
      if maintenant() > r.t + 280 or assezDePousses() or urgence then
        table.remove(aRamasser, i)       -- trop tard (les objets ont disparu) ou stock suffisant
      elseif maintenant() >= du or attendre then
        if maintenant() < du then
          local info = { role = "bucheronne", x = etat.x, y = etat.y, z = etat.z, dir = etat.dir,
            mode = "attente", message = "j'attends la chute des feuilles de " .. r.a.cle }
          if radio and radio.dormir then radio.dormir(du - maintenant(), info) else sleep(du - maintenant()) end
        end
        table.remove(aRamasser, i)
        if peutPayer(r.a, cout.ramasse) then
          local fp = carburant()
          local n = ramasserPousses(r.a)
          mesurer(cout, "ramasse", fp ~= math.huge and (fp - carburant()) or nil)
          journal(("Pousses ramassees au sol autour de %s : %d (stock %d), %s de carburant"):format(
            r.a.cle, n, compter(estLaPousse), tostring(fp ~= math.huge and (fp - carburant()) or "?")))
        end
      else
        i = i + 1
      end
    end
  end
  for _, a in ipairs(ordre) do
    servirRamassages(false)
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
    if aVoir and s.plante and (coupes >= COUPES_PAR_TOUR or (buches or 0) + recolte >= LIMITE_BUCHES) then aVoir = false end
    -- place a degager (jamais fait, ou plus de 2 echecs aujourd'hui)
    local aDeg = not urgence and not s.degage and not ((s.degEchecs or 0) >= 2 and (t - (s.degEssai or 0)) < 24 * 3600)
    local aRat = not urgence and s.degage and ((b.v == 1 and not s.ratisse) or s.reste)
    if aVoir or aDeg or aRat then
      local prix = 0
      if aDeg then prix = prix + cout.degage end
      if aRat then prix = prix + cout.ratisse + 100 end   -- + de quoi suivre une branche
      if aVoir then prix = prix + (compter(estLaPousse) < POUSSES_MIN and cout.balai or cout.sobre) end
      if not peutPayer(a, urgence and prix or math.floor(prix * 1.3), urgence) then
        manque = true
        aVoir, aDeg, aRat = false, false, false
      end
    end
    if aVoir or aDeg or aRat then
      -- jamais de buche perdue : inventaire presque plein = elle vide d'abord
      if libres() < 4 then jeterGravats() end
      if libres() < 4 then
        local n = deposer()
        if n == nil then manque = true; break end
        if not peutPayer(a, cout.sobre, urgence) then manque = true; break end
      end
      vus = vus + 1
      local ok, err = versArbre(a)
      if not ok then return false, err end
      if not urgence then traiterBouts() end
      local vu, bloc = turtle.inspect()
      if b.neuf and s.devant == nil then CIMES.heritage(b, vu and bloc.name) end
      s.devant = vu and bloc.name or "rien"
      if vu and estBuche(bloc.name) then
        local veutRat = b.v == 1 and not s.ratisse
        s.degage, s.ratisse = true, true -- un arbre a pousse ici : la place est libre (ses branches se suivent a la coupe)
        if permis and coupes < COUPES_PAR_TOUR and (buches or 0) + recolte < LIMITE_BUCHES then
          local avant, f0, br0 = compter(estBuche), carburant(), brulees
          local c, balaye, fini = couper(a, function() return not urgence and peutPayer(a, cout.balai) end, urgence, veutRat)
          VERS.ranger()
          if not c then return false, balaye end
          coupes = coupes + 1
          local gain = compter(estBuche) - avant + (brulees - br0)
          local depense = f0 ~= math.huge and (f0 - carburant()) or nil
          mesurer(cout, balaye and "balai" or "sobre", depense)
          recolte = recolte + gain
          local neuf, herites, cimes = b.neuf, b.herites, b.cimes
          b = lireBois()
          b.neuf, b.herites, b.cimes = neuf, herites, cimes
          b.buches = (b.buches or 0) + gain
          journal(("Arbre %s coupe : %d buche(s), %s carburant%s"):format(a.cle, gain,
            tostring(depense), balaye and ", feuilles balayees" or ""))
          jalon("Premier arbre coupe", gain .. " buches")
          s = { degage = true, ratisse = true, reste = (fini == false) or nil }   -- reste : a finir depuis le haut du site
          local tCoupe = maintenant()
          local p, pe = planter(a, s)
          if not p then journal("Pas replante : " .. tostring(pe)) end
          -- pousses tombees au sol, seulement si le stock est bas : le passage est
          -- remis a plus tard (apres la chute des feuilles) pendant qu'elle coupe
          -- les arbres suivants, au lieu d'attendre sur place (sinon la tournee
          -- s'allonge et les arbres murs attendent)
          if not urgence and not balaye and not assezDePousses() then
            table.insert(aRamasser, { a = a, t = tCoupe })
          end
        end
      else
        if aDeg then
          local f0 = carburant()
          local d, de = degager(a)
          if d then
            s.degage, s.degEchecs = true, nil
            mesurer(cout, "degage", f0 ~= math.huge and (f0 - carburant()) or nil)
            journal("Place degagee autour de " .. a.cle)
          else
            s.degEchecs, s.degEssai = (s.degEchecs or 0) + 1, t
            journal("Degagement impossible en " .. a.cle .. " : " .. tostring(de))
          end
          vu, bloc = turtle.inspect()
          if b.v == 2 then s.ratisse = true end
        end
        if aRat then
          local f0 = carburant()
          if ratisser(a, urgence) then s.ratisse, s.reste = true, nil end
          mesurer(cout, "ratisse", f0 ~= math.huge and (f0 - carburant()) or nil)
          vu, bloc = turtle.inspect()
        end
        if vu and estPousse(bloc.name) then
          s.plante = s.plante or t
        elseif aVoir then
          local p, pe = planter(a, s)
          if not p then
            s.essai = t
            if pe ~= "plus de pousse de chene" then journal("Pas plante en " .. a.cle .. " : " .. tostring(pe)) end
          end
        end
      end
      b.arbres[a.cle] = s
      b.cout = cout
      ecrireBois(b)
    end
  end
  servirRamassages(true)
  if not urgence then traiterBouts() end
  if b.neuf then b.neuf = nil; ecrireBois(b) end
  return true, coupes, vus, manque
end

-- L'outil a feuilles (le Crook) prend la place du modem, comme les Shears.
function VERS.aCrook()
  local function crook(nom) return nom == VERS.CROOK end
  return trouver(crook) ~= nil or CIS.coteDe(crook) ~= nil
end

function VERS.equiper()
  local deja = CIS.coteDe(function(nom) return nom == VERS.CROOK end)
  if deja then CIS.cote = deja; return true end
  local pioche = CIS.coteDe(function(nom) return nom:find("pickaxe", 1, true) ~= nil end)
  local slot = trouver(function(n) return n == VERS.CROOK end)
  if not (pioche and slot) then return false end
  local cote = pioche == "left" and "right" or "left"
  if not CIS.changer(cote, slot) then return false end
  CIS.cote = cote
  return true
end

function VERS.ranger()
  local cote = CIS.coteDe(function(nom) return nom == VERS.CROOK end)
  CIS.cote = nil
  if not cote then return end
  local slot = trouver(CIS.estModem)
  if not slot then
    for s = 1, 16 do if turtle.getItemCount(s) == 0 then slot = s; break end end
  end
  if not slot then return end
  CIS.changer(cote, slot)
  if radio and radio.ouvrir then pcall(radio.ouvrir) end
end

-- Passe au-dessus de chaque case du feuillage, couche apres couche en partant
-- du haut, et appelle `voir` sur chaque feuille dessous (true : elle s'arrete).
function VERS.balayer(voir)
  local a = VERS.arbre
  if not axe("y", VERS.HAUT + 1) then return end
  for y = VERS.HAUT, 2, -1 do
    for i = -2, 2 do
      for j = -2, 2 do
        versCase(a.x + (i % 2 == 0 and j or -j), a.z + i)
        if etat.y ~= y + 1 then axe("y", y + 1) end
        local vu, b = turtle.inspectDown()
        if vu and estFeuille(b.name) and voir() then return true end
      end
    end
  end
end

-- Un ver d'abord, pose sur une feuille aussitot trouve ; une fois le feuillage
-- infeste, tout est casse au Crook pour les String. L'arbre reste debout.
function VERS.recolter()
  local function ver() return trouver(function(n) return n == VERS.VER end) end
  local function fils() return compter(function(n) return n == VERS.FIL end) end
  local function casser() turtle.digDown(CIS.cote); return false end
  local pose = false
  VERS.balayer(function()
    local s = ver()
    if s then
      turtle.select(s)
      pose = turtle.placeDown()
      turtle.select(1)
      if pose then return true end
    end
    return casser()
  end)
  if not pose then
    journal("Vers : pas trouve de quoi infester cet arbre, je le coupe")
    return
  end
  journal("Vers : un Silkworm pose, j'attends qu'il gagne le feuillage")
  axe("y", VERS.HAUT + 1)
  local avant = fils()
  local info = { role = "bucheronne", x = etat.x, y = etat.y, z = etat.z, dir = etat.dir,
    mode = "attente", message = "l'arbre a vers s'infeste" }
  if radio and radio.dormir then radio.dormir(VERS.ATTENTE, info) else sleep(VERS.ATTENTE) end
  VERS.balayer(casser)
  journal(("Vers : %d String"):format(fils() - avant))
  return fils() - avant
end

-- Un passage a l'arbre a vers, avant la tournee : planter, attendre, ou
-- recolter puis couper et replanter.
function VERS.visiter()
  local v = lireTable("vers")
  if not v or (v.livres or 0) >= VERS.VOULUS then return end
  if not trouver(function(n) return n == VERS.CROOK end) then return end
  local a = VERS.arbre
  if libres() < 4 or not peutPayer(a, VERS.CARBURANT) then return end
  local ok, err = versArbre(a)
  if not ok then journal("Vers : " .. tostring(err)); return end
  local vu, bloc = turtle.inspect()
  if vu and estPousse(bloc.name) then return end
  if vu and estBuche(bloc.name) then
    doux = true
    if not VERS.equiper() then
      doux = false
      journal("Vers : Crook refuse comme outil (mod regne-recettes 1.3.0 absent ?)")
      return
    end
    local n = VERS.recolter()
    VERS.ranger()
    versCase(a.x, a.z + 1)
    doux = false
    axe("y", 0)
    tourner(2)
    if n and n > 0 then
      deposer()                       -- les String au depot sans attendre
      v = lireTable("vers") or v
      if not versArbre(a) then return end
    end
    if not couper(a, function() return false end) then return end
  else
    degager(a)
  end
  if (v.livres or 0) < VERS.VOULUS then
    local p, pe = planter(a, {})
    if not p then journal("Vers : pas plante : " .. tostring(pe)) end
  end
end

local function garer()
  return allerA(PARKING_X, PARKING_Z)
end

local function boucle()
  while true do
    local debutTournee = maintenant()
    etat.mode = "tournee"
    sauver()
    -- plein d'abord (elle porte encore ses buches : en panne seche, sans
    -- charbon au coffre du haut, elle en brule juste assez pour se depanner)
    refaireLePlein()
    depanner()
    local buches, err
    local urgence = false
    if carburant() < SEC then
      journal(("A sec (carburant %s) : j'attends du charbon (coffre du haut) ou des buches dans mon inventaire")
        :format(tostring(turtle.getFuelLevel())))
      bruler(CARBURANT_VISE)
    else
      -- entre SEC et DEPANNAGE, sans charbon ni buche sur elle : elle ne va pas
      -- au depot pour rien ; elle coupe un ou deux arbres, brule ses buches,
      -- puis tout redevient normal (tournee de depannage)
      urgence = carburant() < DEPANNAGE and not aDeposer()
      if urgence then
        journal(("Carburant bas (%s), coffre du haut vide : tournee de depannage, je coupe sans balayer"):format(tostring(turtle.getFuelLevel())))
      else
        buches, err = deposer()
        if buches == nil then journal("Depot illisible : " .. tostring(err or "?")) end
      end
    end
    local permis = urgence or (buches ~= nil and buches < LIMITE_BUCHES)
    do
      local b = lireBois()
      b.depot, b.permis, b.vuLe = buches, permis, maintenant()
      ecrireBois(b)
    end
    if not permis and not urgence and carburant() >= SEC then
      journal(buches and ("Depot : %d buches (plafond %d) : je ne coupe pas"):format(buches, LIMITE_BUCHES)
        or "Depot illisible : je ne coupe pas")
    end
    -- l'arbre a vers d'abord : ses pousses sont encore sur elle
    if not urgence and carburant() >= SEC then VERS.visiter() end
    local ok, res, vus, manque
    if carburant() < SEC then ok, res, vus, manque = true, 0, 0, true
    else ok, res, vus, manque = tournee(permis, buches, urgence) end
    if urgence then depanner() end
    -- un bois herite : une partie du nettoyage par tournee, une fois videe
    if ok and buches and buches < 2 * LIMITE_BUCHES and not urgence and carburant() >= SEC and CIMES.reste() then
      if aDeposer() then deposer() end
      refaireLePlein()
      CIMES.passer()
    end
    if not ok then journal("Tournee interrompue : " .. tostring(res))
    else
      journal(("Tournee : %d emplacement(s) regarde(s), %d arbre(s) coupe(s), carburant %s%s")
        :format(vus or 0, res or 0, tostring(turtle.getFuelLevel()),
          manque and " (travail laisse faute de carburant)" or ""))
    end
    if aDeposer() and carburant() >= SEC then
      deposer()
      refaireLePlein()
    end
    if carburant() >= SEC then garer() end
    jeterGravats()          -- terre en trop, cailloux : jetes au parking
    etat.mode = "attente"
    sauver()
    signaler(("%d buche(s) au depot, %d pousse(s) sur moi, prochaine tournee dans %d min")
      :format(buches or -1, compter(estLaPousse), math.floor(ATTENTE / 60)), true)
    -- signe de vie toutes les minutes pendant l'attente (central : muette apres 15 min)
    local info = { role = "bucheronne", x = etat.x, y = etat.y, z = etat.z, dir = etat.dir,
      mode = etat.mode, message = "en attente de la prochaine tournee" }
    -- la tournee est longue (attentes de decomposition) : on en deduit la duree de l'attente
    local attente = math.max(120, ATTENTE - (maintenant() - debutTournee))
    if radio and radio.dormir then radio.dormir(attente, info) else sleep(attente) end
  end
end

-- ---------------------------------------------------------------------
-- Demarrage
-- ---------------------------------------------------------------------
local args = { ... }

-- `bucheronne cimes` : survoler tout le bois a la recherche de buches en l'air.
if args[1] == "cimes" then
  local b = lireBois()
  b.cimes = { i = 1, n = 0 }
  ecrireBois(b)
  print("Je chercherai les buches en l'air apres la prochaine tournee.")
  print("Tape 'bucheronne' pour me relancer.")
  return
end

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

-- `bucheronne vers` : rapporter 8 String de plus (Crook deja pris ou au depot).
if args[1] == "vers" then
  ecrireTable("vers", { livres = 0 })
  print("Je retournerai a l'arbre a vers apres la prochaine tournee.")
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
CIS.ranger()                -- arretee en pleine coupe : le modem d'abord
VERS.ranger()
print(("Bucheronne (%s), carburant %s"):format(os.getComputerLabel() or "sans nom", tostring(turtle.getFuelLevel())))
if radio and (radio.actif() or radio.equiper()) then
  print("Modem sans fil : j'envoie mon etat au central.")
else
  journal("Pas de modem : le central ne me voit pas. J'en prendrai un au depot s'il y en a")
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
