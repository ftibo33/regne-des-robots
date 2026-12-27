-- =====================================================================
--  eclaireuse.lua : cherche seule le site d'une nouvelle colonie
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Elle vole vers une direction, puis cherche en spirale avec un Geo
--  Scanner : un scan tous les 24 blocs, et un examen complet (25 scans)
--  la ou il y a des arbres, de l'herbe et de l'eau ou du sable. Elle garde
--  les 3 meilleurs sites, puis revient a son point de depart.
--
--    eclaireuse [nord|est|sud|ouest] [distance]   (est, 2500 par defaut)
--    eclaireuse reprendre     apres un redemarrage (automatique)
--    eclaireuse retour        abandonne la recherche et rentre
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
K.PAS = 24                    -- blocs entre deux points de la spirale
K.POINTS_MAX = 250           -- points de la spirale au plus
K.APRES_PREMIER = 20         -- points encore vus apres le premier site accepte
K.ALTITUDE = 5               -- au-dessus du sol pour scanner
K.DEPART = 10                -- montee au depart, au-dessus de la base
K.RESERVE = 200              -- carburant garde en plus du trajet de retour
K.EXAMEN = { -32, -16, 0, 16, 32 }
K.ETAT = "etat_eclaireuse"
K.CONTROLEUR = "advancedperipherals:chunk_controller"
K.SCANNER = "advancedperipherals:geo_scanner"
K.PIOCHE = "minecraft:diamond_pickaxe"
K.MODEM = "computercraft:wireless_modem_normal"
K.COBBLE = "minecraft:cobblestone"
K.FOUR = "minecraft:furnace"
K.SEUIL_BOIS = 1500          -- reserve au-dela du retour en dessous de laquelle elle coupe
K.BUCHES = 32                -- buches coupees au plus avant de les cuire
K.MESSAGE_TOUS = 8           -- points entre deux nouvelles au central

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

local function descendre() return pas(turtle.down, 0, -1, 0) end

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

-- Des arbres sur de l'herbe : de quoi faire un examen complet. L'eau et le
-- sable peuvent etre a 20 blocs de la, hors de ce scan.
local function prometteur(carte)
  local herbe = 0
  for _, c in pairs(carte.sol) do if c.t == "herbe" then herbe = herbe + 1 end end
  return next(carte.troncs) ~= nil and herbe >= 40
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

-- Rectangle { x1, x2, z1, z2 } du repere de la base (x droite, z devant),
-- pose en (bx, bz) face au cap `face` : toutes les colonnes passent-elles ?
local function zone(carte, bx, bz, face, r, test)
  local F, R = V[face], V[(face + 1) % 4]
  for a = r[1], r[2] do
    for b = r[3], r[4] do
      local k = cle(bx + R[1] * a + F[1] * b, bz + R[2] * a + F[2] * b)
      local c = carte.sol[k]
      if not c or not test(c, k) then return false end
    end
  end
  return true
end

local BASE = { -9, 2, -5, 5 }
local BOIS = { 6, 22, -20, -8 }
local FERME = { 0, 2, -13, -5 }

-- Meilleur emplacement de la tortue pres de (cx, cz), ou nil et la raison.
local function evaluer(carte, cx, cz)
  local tous = arbres(carte)
  local refus = { plat = 0, arbres = 0, eau = 0, sable = 0, terre = 0 }
  local mieux
  for i = -24, 24, 2 do
    ceder()
    for j = -24, 24, 2 do
      local bx, bz = cx + i, cz + j
      local c0 = carte.sol[cle(bx, bz)]
      local stats
      for face = 0, 3 do
        local h = c0 and c0.y
        -- la base : a un bloc pres (la fondatrice nivellera), chaque bosse
        -- ou creux coutant un peu dans la note
        local bosses = 0
        local function plat(c, k)
          if c.y ~= h then bosses = bosses + 1 end
          return math.abs(c.y - h) <= 1 and c.t ~= "eau" and c.t ~= "lave" and not carte.troncs[k]
        end
        local function sec(c) return c.t ~= "eau" and c.t ~= "lave" and math.abs(c.y - h) <= 3 end
        if not (h and zone(carte, bx, bz, face, BASE, plat)
            and zone(carte, bx, bz, face, BOIS, sec)
            and zone(carte, bx, bz, face, FERME, sec)) then
          refus.plat = refus.plat + 1
        else
          if not stats then
            stats = { arbres = 0, eau = 99, sable = 0, terre = 0, vus = 0 }
            for _, t in ipairs(tous) do
              if math.max(math.abs(t.x - bx), math.abs(t.z - bz)) <= 24 then stats.arbres = stats.arbres + 1 end
            end
            for _, c in pairs(carte.sol) do
              local d = math.max(math.abs(c.x - bx), math.abs(c.z - bz))
              if d <= 24 then
                stats.vus = stats.vus + 1
                if c.t == "herbe" or c.t == "terre" then stats.terre = stats.terre + 1
                elseif c.t == "sable" then stats.sable = stats.sable + 1
                elseif c.t == "eau" and d < stats.eau then stats.eau = d end
              end
            end
            stats.terre = stats.terre / math.max(1, stats.vus)
          end
          if stats.arbres < 5 then refus.arbres = refus.arbres + 1
          elseif stats.eau > 20 then refus.eau = refus.eau + 1
          elseif stats.sable < 40 then refus.sable = refus.sable + 1
          elseif stats.terre < 0.6 then refus.terre = refus.terre + 1
          else
            local score = math.min(stats.arbres, 15) * 10 + math.floor(stats.terre * 50) - stats.eau
              - math.floor(bosses / 4)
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
  local raison, n = "terrain", 0
  for r, k in pairs(refus) do if k > n then raison, n = r, k end end
  local textes = { plat = "pas assez plat et sec", arbres = "moins de 5 arbres", eau = "eau trop loin",
    sable = "pas assez de sable", terre = "sol pas assez en terre" }
  return nil, textes[raison] or raison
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

local function nouvelles(mode, force)
  if not (radio and possede(K.MODEM) and outil(K.MODEM)) then return end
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

-- 25 scans autour de (X, Z), puis la note.
local function examiner(X, Z)
  local carte = nouvelleCarte()
  for i, a in ipairs(K.EXAMEN) do
    for j = 1, #K.EXAMEN do
      local b = K.EXAMEN[i % 2 == 1 and j or #K.EXAMEN + 1 - j]
      faireLePlein(retourCout() + 300)
      if not assezPourContinuer() then return false end
      if not allerXZ(X + a, Z + b) then return false end
      local l = scan(K.RAYON)
      if l then ajouterScan(carte, l) end
    end
  end
  etat.examines[#etat.examines + 1] = { X, Z }
  local site, raison = evaluer(carte, X, Z)
  if site then
    garder(site)
    etat.premier = etat.premier or etat.point
    journal("Site accepte : " .. ligne(site))
  else
    journal(("Endroit ecarte vers X %+d Z %+d : %s"):format(X, Z, raison))
  end
  sauver()
  return true
end

local function chercher()
  local d = V[etat.direction]
  local cx, cz = d[1] * etat.distance, d[2] * etat.distance
  if etat.phase == "aller" then
    if not allerY(math.max(etat.y, K.DEPART)) then return "je ne peux pas monter" end
    if not allerXZ(cx, cz) then return "bloquee en route" end
    etat.phase, etat.point = "chercher", 1
    sauver()
    journal("Arrivee dans la zone de recherche")
  end
  while etat.point <= K.POINTS_MAX do
    local meilleur = etat.sites[1]
    if meilleur and (meilleur.tresBon or etat.point > etat.premier + K.APRES_PREMIER) then return end
    faireLePlein(retourCout() + 400)
    if not assezPourContinuer() then return "plus assez de charbon" end
    local i, j = spirale(etat.point)
    local X, Z = cx + i * K.PAS, cz + j * K.PAS
    if not dejaExamine(X, Z) then
      if not allerXZ(X, Z) then return "bloquee" end
      local carte, err = scanAuDessus()
      if not carte then
        journal("Scan impossible : " .. tostring(err))
      else
        if prometteur(carte) then
          if not examiner(X, Z) then return "plus assez de charbon" end
        end
        if besoinBois() then ravitailler(carte) end
      end
    end
    etat.point = etat.point + 1
    sauver()
    if etat.point % K.MESSAGE_TOUS == 0 then nouvelles("cherche") end
  end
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

  if cmd == "reprendre" or cmd == "retour" then
    if not etat or etat.phase == "fini" then print("Rien a reprendre."); return end
    local m = etat.mouv
    if m and not illimite() and turtle.getFuelLevel() == m.fuel - 1 then
      etat.x, etat.y, etat.z = etat.x + m[1], etat.y + m[2], etat.z + m[3]
    end
    etat.mouv = nil
    installerControleur()
    if cmd == "retour" then etat.phase = "retour" end
  else
    local direction, distance = 1, K.DISTANCE
    for _, a in ipairs(args) do
      if NOMS[a] then direction = NOMS[a]
      elseif tonumber(a) then distance = math.floor(tonumber(a))
      else print("Usage : eclaireuse [nord|est|sud|ouest] [distance] | reprendre | retour | bilan"); return end
    end
    if etat and etat.phase ~= "fini" then
      print("Une recherche est en cours : eclaireuse reprendre (ou retour).")
      return
    end
    local raison = verifier(distance)
    if raison then print("Je ne pars pas : " .. raison); return end
    etat = { x = 0, y = 0, z = 0, phase = "aller", point = 1, direction = direction,
      distance = distance, sites = {}, examines = {} }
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
