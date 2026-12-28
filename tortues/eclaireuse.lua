-- =====================================================================
--  eclaireuse.lua : cherche seule le site d'une nouvelle colonie
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Elle vole vers une direction et cherche d'abord de l'EAU, en spirale avec
--  un Geo Scanner (les arbres et le terrain plat ne manquent pas, l'eau si).
--  De l'eau trouvee, elle longe le rivage sans partir au large, et examine
--  la terre ferme a cote (16 scans) jusqu'a trouver un site. Elle garde les
--  3 meilleurs, puis revient a son point de depart.
--
--    eclaireuse [nord|est|sud|ouest] [distance]   (est, 2500 par defaut)
--    eclaireuse reprendre     apres un redemarrage (automatique)
--    eclaireuse retour        arrete la recherche et rentre
--    eclaireuse abandon       oublie la recherche sans bouger (tortue deplacee)
--    eclaireuse bilan         affiche les sites trouves
--
--  A mettre sur la tortue : Mining Turtle avec un Chunk Controller (equipe
--  ou dans l'inventaire), un Geo Scanner, 1 Cobblestone, du charbon, un
--  Furnace pour se ravitailler avec des arbres, et un Wireless Modem si le
--  central doit la suivre.
--
--  Reperes : les positions sont comptees depuis le depart, dans les axes du
--  MONDE (X vers l'est, Z vers le sud, Y vers le haut). Aux coordonnees F3
--  du depart, il suffit d'ajouter celles d'un site.
-- =====================================================================

local K = {}
K.RAYON = 8                  -- rayon gratuit du Geo Scanner
K.DISTANCE = 2500            -- du depart au centre de la recherche
K.PAS = 24                   -- blocs entre deux points de la spirale
K.POINTS_MAX = 250           -- points de la spirale au plus
K.APRES_PREMIER = 4          -- examens encore faits apres le premier site accepte
K.ALTITUDE = 5               -- au-dessus du sol pour scanner
K.DEPART = 10                -- montee au depart, au-dessus de la base
K.RESERVE = 200              -- carburant garde en plus du trajet de retour
K.EXAMEN = { -24, -8, 8, 24 }
K.TERRES = 16                -- blocs entre la rive et le centre de l'examen
K.EAU_MIN = 12               -- colonnes d'eau dans un scan pour suivre un rivage
K.RIVE_PAS = 80              -- pas de rivage au plus dans un sens (8 blocs environ)
K.RIVE_PRES = 24             -- une eau a moins de ca d'un rivage deja suivi est ignoree
K.MESSAGE_S = 120            -- secondes entre deux nouvelles au central
K.ETAT = "etat_eclaireuse"
K.CONTROLEUR = "advancedperipherals:chunk_controller"
K.SCANNER = "advancedperipherals:geo_scanner"
K.PIOCHE = "minecraft:diamond_pickaxe"
K.MODEM = "computercraft:wireless_modem_normal"
K.COBBLE = "minecraft:cobblestone"
K.FOUR = "minecraft:furnace"
K.SEUIL_BOIS = 2500          -- reserve au-dela du retour en dessous de laquelle elle coupe
K.BUCHES = 48                -- buches coupees au plus avant de les cuire

-- 0 nord, 1 est, 2 sud, 3 ouest
local V = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
local NOMS = { nord = 0, est = 1, sud = 2, ouest = 3 }

local args = { ... }
local etat
local cap          -- ou regarde la tortue (0..3), retrouve par calibrage
local radio

-- ---------------------------------------------------------------------
-- Fichiers
-- ---------------------------------------------------------------------
local function journal(msg)
  print(msg)
  local ancien = ""
  if fs.exists("journal") then
    local f = fs.open("journal", "r"); ancien = f.readAll(); f.close()
  end
  if #ancien > 20000 then ancien = ancien:sub(-10000) end
  local f = fs.open("journal", "w")
  f.write(ancien .. ("j%d %s\n"):format(os.day(), msg))
  f.close()
end

local function sauver()
  local f = fs.open(K.ETAT .. ".tmp", "w")
  f.write(textutils.serialize(etat))
  f.close()
  if fs.exists(K.ETAT) then fs.delete(K.ETAT) end
  fs.move(K.ETAT .. ".tmp", K.ETAT)
end

local function charger()
  for _, nom in ipairs({ K.ETAT, K.ETAT .. ".tmp" }) do
    if fs.exists(nom) then
      local f = fs.open(nom, "r")
      local t = textutils.unserialize(f.readAll())
      f.close()
      if type(t) == "table" then return t end
    end
  end
end

-- ---------------------------------------------------------------------
-- Inventaire et outils : le controleur de chunks reste toujours equipe,
-- l'autre cote recoit le scanner, la pioche ou le modem.
-- ---------------------------------------------------------------------
local function slot(nom)
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and d.name == nom then return s end
  end
end

local function equipe(cote)
  local f = cote == "left" and turtle.getEquippedLeft or turtle.getEquippedRight
  local d = f()
  return d and d.name
end

local function equiperSur(cote, s)
  turtle.select(s)
  local ok, err = (cote == "left" and turtle.equipLeft or turtle.equipRight)()
  turtle.select(1)
  return ok, err
end

local function coteControleur()
  if equipe("left") == K.CONTROLEUR then return "left" end
  if equipe("right") == K.CONTROLEUR then return "right" end
end

local function installerControleur()
  if coteControleur() then return true end
  local s = slot(K.CONTROLEUR)
  if not s then return false end
  return equiperSur(equipe("left") == nil and "left" or "right", s)
end

local function coteOutil()
  local c = coteControleur()
  if c then return c == "left" and "right" or "left" end
  return equipe("right") == K.PIOCHE and "right" or "left"
end

local function outil(nom)
  local cote = coteOutil()
  if equipe(cote) == nom then return true end
  local s = slot(nom)
  if not s then return false end
  return equiperSur(cote, s)
end

local function possede(nom)
  return slot(nom) ~= nil or equipe("left") == nom or equipe("right") == nom
end

local function compte(test)
  local n = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and test(d.name) then n = n + d.count end
  end
  return n
end

local function estCharbon(n) return n == "minecraft:coal" or n == "minecraft:charcoal" end

-- ---------------------------------------------------------------------
-- Carburant
-- ---------------------------------------------------------------------
local function illimite() return turtle.getFuelLevel() == "unlimited" end

local function retourCout()
  return math.abs(etat.x) + math.abs(etat.z) + math.abs(etat.y) + K.RESERVE
end

local function faireLePlein(voulu)
  if illimite() then return end
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and estCharbon(d.name) then
      local manque = math.ceil((voulu - turtle.getFuelLevel()) / 80)
      if manque <= 0 then break end
      turtle.select(s)
      turtle.refuel(math.min(manque, d.count))
    end
  end
  turtle.select(1)
end

local function assezPourContinuer()
  if illimite() then return true end
  return turtle.getFuelLevel() + 80 * compte(estCharbon) > retourCout() + 300
end

-- ---------------------------------------------------------------------
-- Deplacements
-- ---------------------------------------------------------------------
local function tourner(vers)
  while cap ~= vers do
    if (vers - cap) % 4 == 3 then turtle.turnLeft(); cap = (cap + 3) % 4
    else turtle.turnRight(); cap = (cap + 1) % 4 end
  end
end

-- Un pas, note avant d'etre fait : apres une coupure, le carburant dit
-- s'il a eu lieu.
local function pas(faire, dx, dy, dz)
  if not illimite() and turtle.getFuelLevel() < 1 then faireLePlein(200) end
  etat.mouv = { dx, dy, dz, fuel = turtle.getFuelLevel() }
  sauver()
  local ok = faire()
  if ok then etat.x, etat.y, etat.z = etat.x + dx, etat.y + dy, etat.z + dz end
  etat.mouv = nil
  sauver()
  return ok
end

local NATUREL = { "dirt", "grass_block", "stone", "sand", "gravel", "_leaves", "_log", "clay",
  "andesite", "diorite", "granite", "snow", "ice", "podzol" }
local function naturel(nom)
  if not nom:match("^minecraft:") then return false end
  for _, m in ipairs(NATUREL) do if nom:find(m, 1, true) then return true end end
  return false
end

-- Creuse seulement du terrain naturel : jamais un coffre ni une machine.
local function degager(inspecter, creuser)
  local vu, b = inspecter()
  if not (vu and naturel(b.name) and outil(K.PIOCHE)) then return false end
  return creuser()
end

local function monter()
  if pas(turtle.up, 0, 1, 0) then return true end
  return degager(turtle.inspectUp, turtle.digUp) and pas(turtle.up, 0, 1, 0)
end

-- En descendant, elle creuse le feuillage et les troncs qui la retiennent.
local function descendre()
  if pas(turtle.down, 0, -1, 0) then return true end
  local vu, b = turtle.inspectDown()
  if not (vu and (b.name:find("_leaves$") or b.name:find("_log$")) and outil(K.PIOCHE)
      and turtle.digDown()) then return false end
  return pas(turtle.down, 0, -1, 0)
end

-- Un pas vers le cap donne : par-dessus les obstacles, en creusant le
-- terrain naturel seulement si le ciel est bouche.
local function unPas(d)
  tourner(d)
  for _ = 1, 200 do
    if pas(turtle.forward, V[d][1], 0, V[d][2]) then return true end
    if not monter() then
      if degager(turtle.inspect, turtle.dig) then
        if pas(turtle.forward, V[d][1], 0, V[d][2]) then return true end
      end
      sleep(2)
    end
  end
  return false
end

local function allerXZ(X, Z)
  while etat.x ~= X do
    if not unPas(X > etat.x and 1 or 3) then return false end
  end
  while etat.z ~= Z do
    if not unPas(Z > etat.z and 2 or 0) then return false end
  end
  return true
end

local function allerY(Y)
  while etat.y < Y do if not monter() then return false end end
  while etat.y > Y do if not descendre() then return false end end
  return true
end

-- ---------------------------------------------------------------------
-- Geo Scanner
-- ---------------------------------------------------------------------
local function scan(rayon)
  if not outil(K.SCANNER) then return nil, "pas de Geo Scanner" end
  local sc
  for _ = 1, 20 do
    sc = peripheral.find("geo_scanner")
    if sc then break end
    sleep(0.1)
  end
  if not sc then return nil, "le scanner ne repond pas" end
  local msg
  for _ = 1, 10 do
    local ok, l, e = pcall(sc.scan, rayon)
    if ok and type(l) == "table" then return l end
    msg = tostring(ok and e or l)
    if not msg:find("cooldown", 1, true) then break end
    sleep(0.6)
  end
  return nil, msg
end

-- Retrouve le cap : pose une cobblestone devant et regarde ou le scanner la
-- voit.
local function calibrer()
  cap = 0
  if not slot(K.COBBLE) then return false, "il me faut 1 Cobblestone pour m'orienter" end
  local libre
  for _ = 1, 4 do
    if not turtle.inspect() then libre = true break end
    turtle.turnRight()
  end
  if not libre then
    if not monter() then return false, "aucune case libre pour m'orienter" end
  end
  local function cobbles()
    local l, e = scan(1)
    if not l then return nil, e end
    local t = {}
    for _, b in ipairs(l) do
      if b.name == K.COBBLE and b.y == 0 and math.abs(b.x) + math.abs(b.z) == 1 then
        t[b.x .. "," .. b.z] = { b.x, b.z }
      end
    end
    return t
  end
  local avant, e = cobbles()
  if not avant then return false, e end
  turtle.select(slot(K.COBBLE))
  local pose = turtle.place()
  turtle.select(1)
  if not pose then return false, "pose de la Cobblestone refusee" end
  local apres, e2 = cobbles()
  if not outil(K.PIOCHE) then return false, "pas de pioche" end
  turtle.dig()
  if not apres then return false, e2 end
  for k, v in pairs(apres) do
    if not avant[k] then
      for d = 0, 3 do
        if V[d][1] == v[1] and V[d][2] == v[2] then cap = d; return true end
      end
    end
  end
  return false, "le scanner ne voit pas ma Cobblestone"
end

-- ---------------------------------------------------------------------
-- Carte d'un endroit : sol de chaque colonne et pieds des troncs
-- ---------------------------------------------------------------------
local function cle(x, z) return (x + 100000) * 200003 + (z + 100000) end

local PLANTES = { "short_grass", "tall_grass", "fern", "flower", "sapling", "vine", "mushroom",
  "sugar_cane", "bush", "lily", "seagrass", "kelp", "dandelion", "poppy", "tulip", "daisy",
  "orchid", "allium", "bluet", "cornflower", "lilac", "peony", "petals", "snow" }
local function estPlante(nom)
  if nom == "minecraft:snow_block" or nom:find("grass_block", 1, true) then return false end
  for _, m in ipairs(PLANTES) do if nom:find(m, 1, true) then return true end end
  return false
end

local function nature(nom)
  if nom == "minecraft:grass_block" then return "herbe" end
  if nom == "minecraft:water" then return "eau" end
  if nom == "minecraft:sand" then return "sable" end
  if nom == "minecraft:lava" then return "lave" end
  if nom == "minecraft:dirt" or nom == "minecraft:coarse_dirt" or nom == "minecraft:podzol" then return "terre" end
  return "autre"
end

local function ajouterScan(carte, liste)
  for _, b in ipairs(liste) do
    local x, y, z = etat.x + b.x, etat.y + b.y, etat.z + b.z
    local k = cle(x, z)
    if b.name:find("_log$") then
      local t = carte.troncs[k]
      if not t or y < t.y then carte.troncs[k] = { x = x, z = z, y = y, nom = b.name } end
    elseif not (b.name:find("_leaves$") or estPlante(b.name) or b.name:find("^computercraft:")) then
      local c = carte.sol[k]
      if not c or y > c.y then carte.sol[k] = { x = x, z = z, y = y, t = nature(b.name) } end
    end
  end
end

local function nouvelleCarte() return { sol = {}, troncs = {} } end

local function fondre(carte, autre)
  for k, c in pairs(autre.sol) do
    local d = carte.sol[k]
    if not d or c.y > d.y then carte.sol[k] = c end
  end
  for k, c in pairs(autre.troncs) do
    local d = carte.troncs[k]
    if not d or c.y < d.y then carte.troncs[k] = c end
  end
end

-- Hauteur mediane du sol dans un scan, ou nil.
local function hauteurSol(liste)
  local carte = nouvelleCarte()
  ajouterScan(carte, liste)
  local h = {}
  for _, c in pairs(carte.sol) do h[#h + 1] = c.y end
  if #h == 0 then return nil end
  table.sort(h)
  return h[math.ceil(#h / 2)], carte
end

-- Se place a K.ALTITUDE au-dessus du sol et renvoie la carte du scan.
local function scanAuDessus()
  for _ = 1, 40 do
    local l, e = scan(K.RAYON)
    if not l then return nil, e end
    local h, carte = hauteurSol(l)
    if h then
      local vise = h + K.ALTITUDE
      if math.abs(vise - etat.y) <= 3 then return carte end
      local avant = etat.y
      allerY(vise)
      if etat.y == avant then return carte end
    else
      for _ = 1, K.RAYON do if not descendre() then break end end
    end
  end
  return nil, "je ne trouve pas le sol"
end

-- ---------------------------------------------------------------------
-- Ravitaillement : des troncs vus au scan, un four emporte, et elle attend
-- posee au-dessus (meme chunk que lui : il cuit sans joueur).
-- ---------------------------------------------------------------------
local function estBuche(n) return n:find("_log$") ~= nil end

local function reserve() return turtle.getFuelLevel() + 80 * compte(estCharbon) end

local function besoinBois()
  return not illimite() and possede(K.FOUR) and reserve() < retourCout() + K.SEUIL_BOIS
end

local function jeterRamassis()
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and (d.name:find("sapling") or d.name == "minecraft:stick" or d.name == "minecraft:apple") then
      turtle.select(s)
      turtle.drop()
    end
  end
  turtle.select(1)
end

-- Descend dans le tronc par le haut et coupe la colonne jusqu'en bas.
local function couper(t)
  if not allerY(math.max(etat.y, t.y + 10)) then return false end
  if not allerXZ(t.x, t.z) then return false end
  while etat.y > t.y do
    if not descendre() then
      local vu, b = turtle.inspectDown()
      if not (vu and (estBuche(b.name) or b.name:find("_leaves$")) and outil(K.PIOCHE) and turtle.digDown()) then
        break
      end
    end
  end
  return true
end

local function recupererFour()
  local f = etat.four
  if not f then return end
  if etat.x ~= f[1] or etat.z ~= f[3] or etat.y ~= f[2] + 1 then
    if not (allerY(math.max(etat.y, f[2] + 1)) and allerXZ(f[1], f[3]) and allerY(f[2] + 1)) then return end
  end
  local vu, b = turtle.inspectDown()
  if vu and b.name == K.FOUR and outil(K.PIOCHE) then turtle.digDown() end
  etat.four = nil
  sauver()
end

local function cuire()
  local buches = compte(estBuche)
  if buches < 2 or not slot(K.FOUR) then return end
  for _ = 1, 8 do
    if not turtle.inspect() then break end
    if not monter() then return end
  end
  turtle.select(slot(K.FOUR))
  if not turtle.place() then turtle.select(1); return end
  etat.four = { etat.x + V[cap][1], etat.y, etat.z + V[cap][2] }
  sauver()
  -- combustible, par le cote : du charbon, sinon des buches (1,5 cuisson chacune)
  local aCuire = buches
  local besoin = math.ceil(buches / 8)
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if besoin > 0 and d and estCharbon(d.name) then
      local k = math.min(besoin, d.count)
      turtle.select(s)
      turtle.drop(k)
      besoin = besoin - k
    end
  end
  if besoin > 0 then
    local bois = math.ceil(besoin * 8 / 2.5)
    for s = 1, 16 do
      local d = turtle.getItemDetail(s)
      if bois > 0 and d and estBuche(d.name) then
        local k = math.min(bois, d.count)
        turtle.select(s)
        turtle.drop(k)
        bois, aCuire = bois - k, aCuire - k
      end
    end
  end
  if monter() then
    if pas(turtle.forward, V[cap][1], 0, V[cap][2]) then
      -- une seule sorte de buche a la fois dans le four
      local mis, sorte = 0, nil
      for s = 1, 16 do
        local d = turtle.getItemDetail(s)
        if d and estBuche(d.name) and (sorte == nil or d.name == sorte) then
          sorte = d.name
          turtle.select(s)
          if turtle.dropDown() then mis = mis + d.count end
        end
      end
      turtle.select(1)
      sleep(10 * math.min(mis, aCuire) + 5)
    end
  end
  turtle.select(1)
  recupererFour()
end

local function prochedUnSite(t)
  for _, s in ipairs(etat.sites) do
    if math.max(math.abs(t.x - s.x), math.abs(t.z - s.z)) <= 24 then return true end
  end
  return false
end

-- Coupe et cuit les arbres de ce scan. Renvoie true si elle en a coupe.
local function ravitailler(carte)
  local troncs = {}
  for _, t in pairs(carte.troncs) do
    if not prochedUnSite(t) then troncs[#troncs + 1] = t end
  end
  if #troncs == 0 then return false end
  table.sort(troncs, function(a, b)
    return math.abs(a.x - etat.x) + math.abs(a.z - etat.z) < math.abs(b.x - etat.x) + math.abs(b.z - etat.z)
  end)
  local hauteur = etat.y
  for _, t in ipairs(troncs) do
    if compte(estBuche) >= K.BUCHES then break end
    faireLePlein(retourCout() + 100)
    if not couper(t) then break end
    jeterRamassis()
    allerY(hauteur)
  end
  local n = compte(estBuche)
  cuire()
  faireLePlein(retourCout() + 400)
  journal(("Ravitaillement : %d buches, reserve %d"):format(n, reserve()))
  return n > 0
end

-- ---------------------------------------------------------------------
-- Note d'un site (criteres de docs/installation.md)
-- ---------------------------------------------------------------------
local function ceder()
  sleep(0)                   -- sinon CC:Tweaked coupe un calcul trop long
end

-- Pieds d'arbres : un tronc pose sur la terre ; les troncs colles (2 x 2)
-- comptent pour un seul.
local function arbres(carte)
  local liste, pris = {}, {}
  for k, t in pairs(carte.troncs) do
    local c = carte.sol[k]
    if not pris[k] and c and t.y == c.y + 1 and (c.t == "herbe" or c.t == "terre") then
      for dx = -1, 1 do for dz = -1, 1 do pris[cle(t.x + dx, t.z + dz)] = true end end
      liste[#liste + 1] = t
    end
  end
  return liste
end

-- Rectangle r = { x1, x2, z1, z2 } du repere de la base (x droite, z devant),
-- pose en (bx, bz) face au cap `face`.
-- Les colonnes du rectangle r (repere de la base, voir plus haut) passent-
-- elles `test` ? Quelques colonnes jamais vues sont tolerees. Renvoie true,
-- ou false et la premiere cause de refus.
local function zone(carte, bx, bz, face, r, test)
  local F, R = V[face], V[(face + 1) % 4]
  local nonVues = math.floor((r[2] - r[1] + 1) * (r[4] - r[3] + 1) * 0.03)
  for a = r[1], r[2] do
    for b = r[3], r[4] do
      local k = cle(bx + R[1] * a + F[1] * b, bz + R[2] * a + F[2] * b)
      local c = carte.sol[k]
      if not c then
        nonVues = nonVues - 1
        if nonVues < 0 then return false, "sol non vu" end
      else
        local cause = test(c, k)
        if cause then return false, cause end
      end
    end
  end
  return true
end

local BASE = { -9, 2, -5, 5 }
local BOIS = { 6, 22, -20, -8 }
local FERME = { 0, 2, -13, -5 }
K.TRONCS_BASE = 12           -- colonnes de tronc que la fondatrice aura a couper

local function mouille(c) return c.t == "eau" or c.t == "lave" end

-- Meilleur emplacement de la tortue pres de (cx, cz), ou nil et les raisons.
local function evaluer(carte, cx, cz)
  local tous = arbres(carte)
  local refus, essais = {}, 0
  local function refuser(cause) refus[cause] = (refus[cause] or 0) + 1 end
  local mieux
  for i = -16, 16, 2 do
    ceder()
    for j = -16, 16, 2 do
      local bx, bz = cx + i, cz + j
      local c0 = carte.sol[cle(bx, bz)]
      local stats
      for face = 0, 3 do
        essais = essais + 1
        local h = c0 and c0.y
        -- la base : la tortue creuse les bosses (2 blocs au plus) et coupe
        -- quelques troncs ; ses blocs poses n'ont pas besoin de support
        local gene, troncs = 0, 0
        local function plat(c, k)
          if mouille(c) then return "eau sur la base" end
          if c.y > h + 2 or c.y < h - 3 then return "relief de la base" end
          if c.y ~= h then gene = gene + 1 end
          if carte.troncs[k] then
            troncs = troncs + 1
            if troncs > K.TRONCS_BASE then return "trop d'arbres sur la base" end
          end
        end
        local function bois(c)
          if mouille(c) then return "eau sur le bois ou la ferme" end
          if c.y > h + 3 or c.y < h - 6 then return "relief du bois ou de la ferme" end
        end
        local ok, cause
        if not h then ok, cause = false, "sol non vu"
        else
          ok, cause = zone(carte, bx, bz, face, BASE, plat)
          if ok then ok, cause = zone(carte, bx, bz, face, BOIS, bois) end
          if ok then ok, cause = zone(carte, bx, bz, face, FERME, bois) end
        end
        if not ok then
          refuser(cause)
        else
          if not stats then
            stats = { arbres = 0, eau = 99, sable = 0, terre = 0, vus = 0 }
            for _, t in ipairs(tous) do
              if math.max(math.abs(t.x - bx), math.abs(t.z - bz)) <= 24 then stats.arbres = stats.arbres + 1 end
            end
            for _, c in pairs(carte.sol) do
              local d = math.max(math.abs(c.x - bx), math.abs(c.z - bz))
              if d <= 24 then
                if c.t == "eau" then
                  if d < stats.eau then stats.eau = d end
                else                             -- la part de terre : hors de l'eau
                  stats.vus = stats.vus + 1
                  if c.t == "herbe" or c.t == "terre" then stats.terre = stats.terre + 1
                  elseif c.t == "sable" then stats.sable = stats.sable + 1 end
                end
              end
            end
            stats.terre = stats.terre / math.max(1, stats.vus)
          end
          if stats.arbres < 5 then refuser("moins de 5 arbres")
          elseif stats.eau > 20 then refuser("eau trop loin")
          elseif stats.sable < 40 then refuser("pas assez de sable")
          elseif stats.terre < 0.6 then refuser("sol pas assez en terre")
          else
            local score = math.min(stats.arbres, 15) * 10 + math.floor(stats.terre * 50) - stats.eau
              - math.floor(gene / 4) - 2 * troncs
            if not mieux or score > mieux.score then
              mieux = { x = bx, y = h + 1, z = bz, face = face, score = score,
                arbres = stats.arbres, eau = stats.eau, terre = math.floor(stats.terre * 100),
                tresBon = stats.arbres >= 8 and stats.terre >= 0.8 }
            end
          end
        end
      end
    end
  end
  if mieux then return mieux end
  local l = {}
  for cause, n in pairs(refus) do l[#l + 1] = { cause, n } end
  table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  local textes = {}
  for i = 1, math.min(3, #l) do
    textes[i] = ("%s %d%%"):format(l[i][1], math.floor(100 * l[i][2] / essais + 0.5))
  end
  return nil, table.concat(textes, ", ")
end

-- ---------------------------------------------------------------------
-- Recherche
-- ---------------------------------------------------------------------
-- n-ieme point (1, 2, ...) d'une spirale carree, en pas autour de (0, 0).
local function spirale(n)
  local x, z, dx, dz, cote, fait, tournants = 0, 0, 1, 0, 1, 0, 0
  for _ = 2, n do
    x, z, fait = x + dx, z + dz, fait + 1
    if fait == cote then
      fait, dx, dz, tournants = 0, -dz, dx, tournants + 1
      if tournants % 2 == 0 then cote = cote + 1 end
    end
  end
  return x, z
end

local dernieres

local function nouvelles(mode, force)
  if not force and dernieres and os.clock() - dernieres < K.MESSAGE_S then return end
  if not (radio and possede(K.MODEM) and outil(K.MODEM)) then return end
  dernieres = os.clock()
  pcall(radio.etat, { role = "eclaireuse", x = etat.x, y = etat.y, z = etat.z, mode = mode }, force)
  if radio.redemarrerSiMaj then radio.redemarrerSiMaj() end
end

local function ligne(s)
  return ("X %+d  Y %+d  Z %+d, face %s : %d arbres, eau a %d, %d%% de terre (note %d)")
    :format(s.x, s.y, s.z, ({ [0] = "nord", "est", "sud", "ouest" })[s.face], s.arbres, s.eau, s.terre, s.score)
end

local function garder(site)
  local l = etat.sites
  l[#l + 1] = site
  table.sort(l, function(a, b) return a.score > b.score end)
  while #l > 3 do table.remove(l) end
end

local function dejaExamine(X, Z)
  for _, p in ipairs(etat.examines) do
    if math.max(math.abs(p[1] - X), math.abs(p[2] - Z)) < K.PAS then return true end
  end
  return false
end

-- 16 scans autour de (X, Z), puis la note. Renvoie false s'il faut rentrer.
local function examiner(X, Z)
  local carte = nouvelleCarte()
  for i, a in ipairs(K.EXAMEN) do
    for j = 1, #K.EXAMEN do
      local b = K.EXAMEN[i % 2 == 1 and j or #K.EXAMEN + 1 - j]
      faireLePlein(retourCout() + 300)
      if not assezPourContinuer() then return false end
      if not allerXZ(X + a, Z + b) then return false end
      local vue = scanAuDessus()          -- reprend sa hauteur apres un obstacle
      if vue then fondre(carte, vue) end
    end
  end
  etat.examines[#etat.examines + 1] = { X, Z }
  etat.examens = etat.examens + 1
  local site, raison = evaluer(carte, X, Z)
  if site then
    garder(site)
    etat.premier = etat.premier or etat.examens
    journal("Site accepte : " .. ligne(site))
  else
    journal(("Ecarte vers X %+d Z %+d : %s"):format(X, Z, raison))
  end
  sauver()
  if besoinBois() then ravitailler(carte) end
  return true
end

local function assezDeSites()
  local meilleur = etat.sites[1]
  return meilleur ~= nil and (meilleur.tresBon or etat.examens >= etat.premier + K.APRES_PREMIER)
end

local function compteEau(carte)
  local n = 0
  for _, c in pairs(carte.sol) do if c.t == "eau" then n = n + 1 end end
  return n
end

local function rivageConnu(x, z)
  for _, p in ipairs(etat.rives) do
    if math.max(math.abs(p[1] - x), math.abs(p[2] - z)) <= K.RIVE_PRES then return true end
  end
  return false
end

-- Cases de terre ferme au bord de l'eau, et la direction eau -> terre.
local function bordDeLEau(carte)
  local bord, ex, ez, ne, tx, tz, nt = {}, 0, 0, 0, 0, 0, 0
  for _, c in pairs(carte.sol) do
    if c.t == "eau" then ex, ez, ne = ex + c.x, ez + c.z, ne + 1
    elseif c.t ~= "lave" then
      tx, tz, nt = tx + c.x, tz + c.z, nt + 1
      for d = 0, 3 do
        local v = carte.sol[cle(c.x + V[d][1], c.z + V[d][2])]
        if v and v.t == "eau" then bord[#bord + 1] = c break end
      end
    end
  end
  table.sort(bord, function(a, b) if a.x ~= b.x then return a.x < b.x end return a.z < b.z end)
  local dx, dz = 0, 0
  if ne > 0 and nt > 0 then dx, dz = tx / nt - ex / ne, tz / nt - ez / ne end
  local n = math.sqrt(dx * dx + dz * dz)
  if n > 0 then dx, dz = dx / n, dz / n end
  return bord, dx, dz
end

-- La case de rive la plus loin dans le sens (hx, hz), ou nil.
local function prochaineRive(bord, hx, hz)
  local mieux, score
  for _, c in ipairs(bord) do
    local ax, az = c.x - etat.x, c.z - etat.z
    local avance = ax * hx + az * hz
    if avance >= 3 and (not score or avance > score) then mieux, score = c, avance end
  end
  return mieux
end

-- Examine la terre a cote de la rive ou elle se trouve, si elle s'y prete.
local function examinerIci(carte, dx, dz)
  local X = math.floor(etat.x + K.TERRES * dx + 0.5)
  local Z = math.floor(etat.z + K.TERRES * dz + 0.5)
  if dejaExamine(X, Z) then return true end
  local herbe = 0
  for _, c in pairs(carte.sol) do if c.t == "herbe" then herbe = herbe + 1 end end
  if not (herbe >= 40 or (herbe >= 10 and next(carte.troncs))) then return true end
  local x, z = etat.x, etat.z
  if not examiner(X, Z) then return false end
  return allerXZ(x, z)
end

-- Longe le rivage (etat.suivi), dans un sens puis dans l'autre, sans jamais
-- viser autre chose qu'une case de terre au bord de l'eau. Renvoie une
-- raison s'il faut rentrer.
local function longer()
  local s = etat.suivi
  while s do
    if assezDeSites() then break end
    faireLePlein(retourCout() + 400)
    if not assezPourContinuer() then return "plus assez de charbon" end
    local carte = scanAuDessus()
    local suite
    if carte then
      local bord, dx, dz = bordDeLEau(carte)
      if not s.hx then
        -- premier pas : le long de l'eau, donc en travers de la direction eau -> terre
        s.hx, s.hz = -dz, dx
        s.h0 = { s.hx, s.hz }
      end
      if dx ~= 0 or dz ~= 0 then
        if not examinerIci(carte, dx, dz) then return "plus assez de charbon" end
      end
      if besoinBois() then ravitailler(carte) end
      suite = prochaineRive(bord, s.hx, s.hz)
      if not suite then
        -- la rive tourne : a droite ou a gauche du sens suivi
        for _, v in ipairs({ { -s.hz, s.hx }, { s.hz, -s.hx } }) do
          suite = prochaineRive(bord, v[1], v[2])
          if suite then break end
        end
      end
    end
    s.pas = s.pas + 1
    -- revenue sur ses pas : le tour d'un lac est fait
    if suite then
      for i = 1, #s.chemin - 3 do
        local p = s.chemin[i]
        if math.max(math.abs(p[1] - suite.x), math.abs(p[2] - suite.z)) < 4 then suite = nil break end
      end
    end
    if suite and s.pas <= K.RIVE_PAS then
      local ax, az = suite.x - etat.x, suite.z - etat.z
      local n = math.sqrt(ax * ax + az * az)
      s.hx, s.hz = (s.hx + ax / n) / 2, (s.hz + az / n) / 2
      local m = math.sqrt(s.hx * s.hx + s.hz * s.hz)
      if m < 0.2 then s.hx, s.hz = ax / n, az / n else s.hx, s.hz = s.hx / m, s.hz / m end
      s.chemin[#s.chemin + 1] = { etat.x, etat.z }
      etat.rives[#etat.rives + 1] = { etat.x, etat.z }
      sauver()
      if not allerXZ(suite.x, suite.z) then return "bloquee" end
      nouvelles("rivage")
    elseif not s.retour and s.h0 then
      -- l'autre sens, depuis le debut
      if not allerXZ(s.x, s.z) then return "bloquee" end
      s.retour, s.pas, s.chemin = true, 0, {}
      s.hx, s.hz = -s.h0[1], -s.h0[2]
      sauver()
    else
      break
    end
  end
  etat.suivi = nil
  sauver()
end

local function chercher()
  local d = V[etat.direction]
  local cx, cz = d[1] * etat.distance, d[2] * etat.distance
  if etat.phase == "aller" then
    if not allerY(math.max(etat.y, K.DEPART)) then return "je ne peux pas monter" end
    if not allerXZ(cx, cz) then return "bloquee en route" end
    etat.phase, etat.point = "chercher", 1
    sauver()
    journal("Arrivee dans la zone de recherche : je cherche de l'eau")
  end
  while etat.point <= K.POINTS_MAX do
    if etat.suivi then
      local raison = longer()
      if raison then return raison end
      if etat.sites[1] then return end
    end
    faireLePlein(retourCout() + 400)
    if not assezPourContinuer() then return "plus assez de charbon" end
    local i, j = spirale(etat.point)
    local X, Z = cx + i * K.PAS, cz + j * K.PAS
    if not rivageConnu(X, Z) then
      if not allerXZ(X, Z) then return "bloquee" end
      local carte, err = scanAuDessus()
      if not carte then
        journal("Scan impossible : " .. tostring(err))
      else
        if compteEau(carte) >= K.EAU_MIN then
          -- va d'abord au bord : le rivage commence la
          local bord = bordDeLEau(carte)
          local c = bord[math.ceil(#bord / 2)]
          if c then
            if not allerXZ(c.x, c.z) then return "bloquee" end
            journal(("Eau trouvee vers X %+d Z %+d : je longe le rivage"):format(c.x, c.z))
            etat.suivi = { x = c.x, z = c.z, pas = 0, chemin = {} }
            sauver()
          end
        end
        if besoinBois() then ravitailler(carte) end
      end
    end
    etat.point = etat.point + 1
    sauver()
    nouvelles("cherche")
  end
  if etat.suivi then return longer() end
end

local function bilan()
  if not etat or #etat.sites == 0 then print("Aucun site accepte."); return end
  print("Sites, depuis le depart (X est, Z sud) :")
  for i, s in ipairs(etat.sites) do print(i .. ". " .. ligne(s)) end
end

local function rentrer()
  outil(K.PIOCHE)
  faireLePlein(retourCout() + 100)
  if not allerY(math.max(etat.y, K.DEPART)) then return false end
  if not allerXZ(0, 0) then return false end
  while etat.y > 0 do if not descendre() then break end end
  return true
end

local function installerStartup()
  if fs.exists("startup.lua") then return end
  local f = fs.open("startup.lua", "w")
  f.write('if fs.exists("/etat_eclaireuse") then shell.run("/eclaireuse.lua", "reprendre") end\n')
  f.close()
end

local function verifier(distance)
  if not turtle then return "a lancer sur une tortue" end
  if not installerControleur() and distance > 48 then return "il me manque un Chunk Controller" end
  for _, o in ipairs({ { K.SCANNER, "un Geo Scanner" }, { K.PIOCHE, "une pioche" } }) do
    if not possede(o[1]) then return "il me manque " .. o[2] end
  end
  if not illimite() then
    local total = turtle.getFuelLevel() + 80 * compte(estCharbon)
    -- avec un four, le retour se paie en bois coupe sur place
    local mini = possede(K.FOUR) and distance + 1500 or 2 * distance + 1200
    if total < mini then
      return ("pas assez de carburant : %d, il m'en faut %d (%d charbons)"):format(total, mini, math.ceil(mini / 80))
    end
  end
end

local function principal()
  if fs.exists("radio.lua") then radio = dofile("/radio.lua") end
  etat = charger()
  local cmd = args[1]
  if cmd == "bilan" then return bilan() end
  if cmd == "abandon" then
    for _, f in ipairs({ K.ETAT, K.ETAT .. ".tmp" }) do
      if fs.exists(f) then fs.delete(f) end
    end
    print("Recherche oubliee. Tu peux en lancer une autre.")
    return
  end

  if cmd == "reprendre" or cmd == "retour" then
    if not etat or etat.phase == "fini" then print("Rien a reprendre."); return end
    local m = etat.mouv
    if m and not illimite() and turtle.getFuelLevel() == m.fuel - 1 then
      etat.x, etat.y, etat.z = etat.x + m[1], etat.y + m[2], etat.z + m[3]
    end
    etat.mouv = nil
    etat.rives, etat.examens = etat.rives or {}, etat.examens or 0
    installerControleur()
    -- avant de poser la Cobblestone : sans pioche elle resterait dehors
    for _, o in ipairs({ { K.SCANNER, "un Geo Scanner" }, { K.PIOCHE, "une pioche" } }) do
      if not possede(o[1]) then
        print("Je ne reprends pas : il me manque " .. o[2])
        return
      end
    end
    if cmd == "retour" then etat.phase = "retour" end
  else
    local direction, distance = 1, K.DISTANCE
    for _, a in ipairs(args) do
      if NOMS[a] then direction = NOMS[a]
      elseif tonumber(a) then distance = math.floor(tonumber(a))
      else print("Usage : eclaireuse [nord|est|sud|ouest] [distance] | reprendre | retour | abandon | bilan"); return end
    end
    if etat and etat.phase ~= "fini" then
      print("Une recherche est en cours : eclaireuse reprendre, retour ou abandon.")
      return
    end
    local raison = verifier(distance)
    if raison then print("Je ne pars pas : " .. raison); return end
    etat = { x = 0, y = 0, z = 0, phase = "aller", point = 1, direction = direction,
      distance = distance, sites = {}, examines = {}, rives = {}, examens = 0 }
    installerStartup()
    journal(("Depart en reconnaissance : %d blocs"):format(distance))
  end
  sauver()

  faireLePlein(1000)
  local ok, err = calibrer()
  if not ok then journal("Orientation impossible : " .. tostring(err)); return end
  nouvelles("depart", true)
  recupererFour()           -- arretee pendant une cuisson

  if etat.phase ~= "retour" then
    local raison = chercher()
    if raison then journal("Recherche arretee : " .. raison) end
    etat.phase = "retour"
    sauver()
  end
  journal("Retour au depart")
  if not rentrer() then journal("Retour impossible : eclaireuse retour pour reessayer"); return end
  etat.phase = "fini"
  sauver()
  if etat.sites[1] then journal("Meilleur site : " .. ligne(etat.sites[1]))
  else journal("Aucun site accepte") end
  nouvelles("de retour", true)
  outil(K.PIOCHE)
  bilan()
end

principal()
