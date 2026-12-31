-- =====================================================================
--  chercheuse.lua : trouve seule de nouvelles especes d'abeilles
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1,
--  Forestry Community Edition 3.1.0, regne-recettes 1.4.0)
--
--  Elle installe sa station, recolte les ruches au Scoop, puis croise les
--  especes generation apres generation, sans fin. Elle ne connait AUCUN
--  croisement : elle lit les genes de chaque princesse et tient un carnet.
--  Regle du labo : seules les abeilles passees par l'Analyzer livrent leurs
--  genes. Sans miel, elle continue en deduisant (« parents probables »).
--
--    chercheuse               installe la station et commence (ou reprend)
--    chercheuse reprendre     apres un redemarrage (automatique)
--    chercheuse carnet [espece]   especes et couples, ou une fiche complete
--    chercheuse maison        tortue reposee chez elle, face a l'Apiary
--    chercheuse abandon       oublie tout (le carnet reste sur le disque)
--
--  Reperes : la tortue est en (0,0,0), x vers sa droite, y vers le haut,
--  z devant elle au premier lancement.
--    Apiary (0,0,1) ; coffre double des abeilles (-1,0,0) et (-1,0,-1) ;
--    coffre du reste (1,0,0) ; Item Trash Can (0,-1,0) ;
--    Analyzer (0,0,-1), Block Reader dessus (0,1,-1), lu depuis (0,1,0) ;
--    Basic Universal Cable (1,0,-1), Solar Generator dessus (1,1,-1) ;
--    second Apiary (2,0,1), pour les Honey Combs, servi depuis (2,0,0) ;
--    fleurs devant l'Apiary ; Chunk Loader facultatif en (3,0,1) ;
--    vitrine derriere : cadres et panneaux en z=-3, mur en z=-4.
-- =====================================================================

local K = {}
K.ETAT = "etat_chercheuse"
K.CARNET = "carnet"
K.PIOCHE = "minecraft:diamond_pickaxe"
K.SCOOP = "forestry:scoop"
K.APIARY = "forestry:apiary"
K.COFFRE = "minecraft:chest"
K.CADRE = "minecraft:item_frame"
K.MUR = "minecraft:cobblestone"
K.CHARGEUR = "chickenchunks:chunk_loader"
K.ANALYZER = "forestry:analyzer"
K.LECTEUR = "advancedperipherals:block_reader"
K.CABLE = "mekanism:basic_universal_cable"
K.SOLAIRE = "mekanismgenerators:solar_generator"
K.PRINCESSE = "forestry:princess_bee"
K.DRONE = "forestry:drone_bee"
K.REINE = "forestry:queen_bee"
K.VOL = 2                    -- hauteur de deplacement, au-dessus de tout
K.CARBURANT = 600            -- le plein ; refait sous K.PLEIN
K.PLEIN = 200
-- x des cadres : la vitrine s'allonge d'une colonne par espece
K.CADRES = { -2, -1, 0, 1, 2, -3, 3, -4, 4, -5, 5, -6, 6, -7, 7, -8 }
K.MIEL = 100                 -- mB par analyse
K.CASES_ESPECE = 6           -- cases du coffre par espece de drone, au plus
K.ATTENTE = 30               -- secondes entre deux regards dans l'Apiary
K.JOURS_REINE = 3            -- au-dela, quelque chose empeche la reine de travailler
K.FLEURS = { { -2, 3 }, { -1, 3 }, { 0, 3 }, { 1, 3 }, { 1, 2 }, { 0, 2 }, { -1, 2 }, { -2, 2 } }

local args = { ... }
local etat, carnet, radio

-- 0 devant, 1 droite, 2 derriere, 3 gauche
local V = { [0] = { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }

-- ---------------------------------------------------------------------
-- Fichiers
-- ---------------------------------------------------------------------
local function journal(msg)
  print(msg)
  local ancien = ""
  if fs.exists("journal") then
    local f = fs.open("journal", "r"); ancien = f.readAll(); f.close()
  end
  if #ancien > 40000 then ancien = ancien:sub(-20000) end
  local f = fs.open("journal", "w")
  f.write(ancien .. ("j%d %s\n"):format(os.day(), msg))
  f.close()
end

local function jalon(texte, detail)
  if radio and radio.jalon then radio.jalon(texte, detail) end
end

local function ecrire(nom, t)
  -- avant d'ouvrir le fichier : serialize refuse une table presente deux fois
  local texte = textutils.serialize(t)
  local f = fs.open(nom .. ".tmp", "w")
  f.write(texte)
  f.close()
  if fs.exists(nom) then fs.delete(nom) end
  fs.move(nom .. ".tmp", nom)
end

local function lire(base)
  for _, nom in ipairs({ base, base .. ".tmp" }) do
    if fs.exists(nom) then
      local f = fs.open(nom, "r")
      local t = textutils.unserialize(f.readAll())
      f.close()
      if type(t) == "table" then return t end
    end
  end
end

local function sauver() ecrire(K.ETAT, etat) end

local function aujourdhui()
  local ok, d = pcall(os.date, "%d/%m/%Y")
  return ok and d or "?"
end

-- ---------------------------------------------------------------------
-- Inventaire et outils
-- ---------------------------------------------------------------------
local function slot(test)
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and (d.name == test or (type(test) == "function" and test(d.name))) then return s, d.count end
  end
end

local function compte(test)
  local n = 0
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and (d.name == test or (type(test) == "function" and test(d.name))) then n = n + d.count end
  end
  return n
end

local function estCharbon(n) return n == "minecraft:coal" or n == "minecraft:charcoal" end
local function estRuche(n) return n:find("^forestry:.*_hive$") ~= nil end
local function estPanneau(n) return n:find("_sign$") ~= nil and not n:find("hanging", 1, true) end
local function estPoubelle(n) return n:find("trash_can", 1, true) ~= nil end
local function estCan(n) return n == "forestry:can" or n:find("^forestry:.*_capsule$") ~= nil end
local function estFleur(n) return n == "minecraft:dandelion" or n == "minecraft:poppy" end

local function equipe(cote)
  local d = (cote == "left" and turtle.getEquippedLeft or turtle.getEquippedRight)()
  return d and d.name
end

local function cotePioche() return equipe("left") == K.PIOCHE and "left" or "right" end
local function coteScoop() return cotePioche() == "left" and "right" or "left" end

local function equiperScoop()
  if equipe(coteScoop()) == K.SCOOP then return true end
  local s = slot(K.SCOOP)
  if not s then return false, "il me manque un Scoop" end
  turtle.select(s)
  local ok, err = (coteScoop() == "left" and turtle.equipLeft or turtle.equipRight)()
  turtle.select(1)
  if ok and equipe(coteScoop()) == K.SCOOP then return true end
  return false, "Scoop refuse (" .. tostring(err) .. ") : il me faut un Scoop neuf et regne-recettes 1.4.0"
end

local function illimite() return turtle.getFuelLevel() == "unlimited" end

local function faireLePlein(voulu)
  if illimite() then return true end
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    local manque = math.ceil((voulu - turtle.getFuelLevel()) / 80)
    if manque <= 0 then break end
    if d and estCharbon(d.name) then
      turtle.select(s)
      turtle.refuel(math.min(manque, d.count))
    end
  end
  turtle.select(1)
  return turtle.getFuelLevel() >= voulu
end

-- ---------------------------------------------------------------------
-- Deplacements : chaque geste est note avant d'etre fait. Une avancee
-- coupee se voit au carburant ; un quart de tour coupe se voit a l'Apiary
-- quand elle est chez elle (voir orienter).
-- ---------------------------------------------------------------------
local function tourner(vers)
  while etat.cap ~= vers do
    local gauche = (vers - etat.cap) % 4 == 3
    etat.tourne = true
    sauver()
    if gauche then turtle.turnLeft() else turtle.turnRight() end
    etat.cap = (etat.cap + (gauche and 3 or 1)) % 4
    etat.tourne = nil
    sauver()
  end
end

local PLANTES = { "short_grass", "tall_grass", "fern", "flower", "sapling", "mushroom", "bush",
  "dandelion", "poppy", "tulip", "daisy", "orchid", "allium", "bluet", "lilac", "peony", "petals" }
local function estPlante(nom)
  for _, m in ipairs(PLANTES) do if nom:find(m, 1, true) then return true end end
  return nom == "minecraft:snow"
end

-- Terrain a degager : jamais un bloc pose par Frank ou par elle.
local NATURELS = { "dirt", "grass_block", "podzol", "_leaves", "_log", "vine", "gravel", "snow" }
local function estNaturel(nom)
  for _, m in ipairs(NATURELS) do if nom:find(m, 1, true) then return true end end
  return nom == "minecraft:sand" or nom == "minecraft:stone"
end

local GESTES = {
  avant = { "forward", "inspect", "dig" },
  haut = { "up", "inspectUp", "digUp" },
  bas = { "down", "inspectDown", "digDown" },
}

-- Enleve une plante ou du terrain. Renvoie vrai si la case est libre, sinon le nom du bloc.
local function libre(sens)
  local g = GESTES[sens]
  local vu, b = turtle[g[2]]()
  if not vu then return true end
  if (estPlante(b.name) or estNaturel(b.name)) and turtle[g[3]](cotePioche()) then return true end
  return false, b.name
end

local function pas(sens)
  local dx, dy, dz = 0, sens == "haut" and 1 or sens == "bas" and -1 or 0, 0
  if sens == "avant" then dx, dz = V[etat.cap][1], V[etat.cap][2] end
  local g = GESTES[sens]
  for _ = 1, 5 do
    etat.mouv = { dx, dy, dz, fuel = turtle.getFuelLevel() }
    sauver()
    local ok = turtle[g[1]]()
    if ok then etat.x, etat.y, etat.z = etat.x + dx, etat.y + dy, etat.z + dz end
    etat.mouv = nil
    sauver()
    if ok then return true end
    local vide, nom = libre(sens)
    if not vide then error({ raison = "un bloc me barre la route : " .. nom }, 0) end
    sleep(0.5)                       -- une bete ou Frank dans le passage
  end
  error({ raison = turtle.getFuelLevel() == 0 and "plus de carburant" or "le passage est bloque" }, 0)
end

-- Monte a K.VOL, traverse, puis descend : rien ne depasse de la station.
local function aller(x, y, z)
  -- sous le Block Reader, on ne peut pas monter
  if etat.x == 0 and etat.y == 0 and etat.z == -1 and z ~= -1 then tourner(0); pas("avant") end
  if etat.x ~= x or etat.z ~= z then
    while etat.y < K.VOL do pas("haut") end
    -- le long du mur, les panneaux du haut barrent la rangee z = -3
    if etat.x ~= x then while etat.z < -2 do tourner(0); pas("avant") end end
    while etat.x ~= x do tourner(etat.x < x and 1 or 3); pas("avant") end
    while etat.z ~= z do tourner(etat.z < z and 0 or 2); pas("avant") end
  end
  while etat.y < y do pas("haut") end
  while etat.y > y do pas("bas") end
end

local function rentrer()
  aller(0, 0, 0)
  tourner(0)
end

local function chezElle() return etat.x == 0 and etat.y == 0 and etat.z == 0 end

-- L'Apiary donne le nord. Renvoie faux si elle ne sait plus ou elle regarde.
local function orienter()
  if not etat.apiary then etat.tourne = nil; return true end
  if not chezElle() then return not etat.tourne end
  for _ = 1, 4 do
    local vu, b = turtle.inspect()
    if vu and b.name == K.APIARY then
      etat.cap, etat.tourne = 0, nil
      sauver()
      return true
    end
    turtle.turnRight()
  end
  return false
end

-- Pose un bloc (test : nom ou fonction) devant ou dessous, sauf s'il y est deja.
local function poser(test, sens, texte)
  local vu, b = turtle[GESTES[sens][2]]()
  if vu and (b.name == test or (type(test) == "function" and test(b.name))) then return true end
  local vide, nom = libre(sens)
  if not vide then return false, "la case est prise par " .. nom end
  local s = slot(test)
  if not s then return false, "il m'en manque" end
  turtle.select(s)
  local ok, err = (sens == "bas" and turtle.placeDown or sens == "haut" and turtle.placeUp or turtle.place)(texte)
  turtle.select(1)
  return ok, err
end

local ETAPES
local function exiger(ok, err)
  if ok then return end
  local e = ETAPES[etat.etape]
  error({ raison = (e and e[1] or "Station") .. " : " .. tostring(err) }, 0)
end

-- ---------------------------------------------------------------------
-- Abeilles : l'espece se lit dans le nom affiche (« Forest Drone »).
-- ---------------------------------------------------------------------
local TITRES = { "Princess", "Drone", "Queen", "Princesse", "Faux%-bourdon", "Reine" }
local function espece(nom)
  if not nom then return "?" end
  for _, t in ipairs(TITRES) do
    local e = nom:match("^(.+) " .. t .. "$") or nom:match("^" .. t .. " (.+)$")
    if e then return e end
  end
  return nom
end

local function abeilles()
  local l = {}
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and (d.name == K.PRINCESSE or d.name == K.DRONE) then
      local dd = turtle.getItemDetail(s, true) or d
      l[#l + 1] = { slot = s, nom = d.name, n = d.count, espece = espece(dd.displayName), nbt = d.nbt or "?" }
    end
  end
  return l
end

-- Contenu de l'Apiary, vu de la case de la tortue ; nil si elle n'est pas lisible.
local function lireApiary()
  tourner(0)
  local p = peripheral.wrap("front")
  if not (p and p.list and p.getItemDetail) then return nil end
  local ok, l = pcall(p.list)
  if not ok then return nil end
  local r = {}
  for s, it in pairs(l) do
    local quoi = it.name == K.REINE and "reine" or it.name == K.PRINCESSE and "princesse"
      or it.name == K.DRONE and "drone"
    -- un enfant attend dans les cases de produits : seules les deux premieres
    -- cases sont celles du couple
    if quoi and s <= 2 then
      local ok2, d = pcall(p.getItemDetail, s)
      r[quoi] = espece(ok2 and d and d.displayName)
    end
  end
  return r
end

local function viderApiary()
  tourner(0)
  turtle.select(1)
  while turtle.suck() do end
end

-- Une remarque au journal, une seule fois tant qu'elle ne change pas.
local function prevenir(cle, msg)
  if etat.dit[cle] == msg then return end
  etat.dit[cle] = msg
  sauver()
  if msg then journal(msg) end
end

local function banque()
  tourner(3)
  local p = peripheral.wrap("front")
  if not (p and p.list) then error({ raison = "je ne vois plus le coffre des abeilles a ma gauche" }, 0) end
  local l, cases = {}, 0
  for s, it in pairs(p.list()) do
    cases = cases + 1
    if it.name == K.PRINCESSE or it.name == K.DRONE then
      local d = p.getItemDetail(s) or it
      l[#l + 1] = { slot = s, nom = it.name, n = it.count, espece = espece(d.displayName), nbt = it.nbt or "?" }
    end
  end
  table.sort(l, function(a, b) return a.slot < b.slot end)
  return l, cases, p
end

-- Prend n abeilles d'une case du coffre : suck sert la premiere case
-- occupee, donc on amene d'abord la bonne pile en case 1.
local function prendre(p, case, n)
  if case ~= 1 then
    local l = p.list()
    if l[1] then
      -- case d'arrivee nommee : sinon la pile revient sur elle-meme en case 1
      local vide = 2
      while l[vide] do vide = vide + 1 end
      if vide > p.size() then return false end
      p.pushItems("front", 1, 64, vide)
    end
    p.pushItems("front", case, 64, 1)
  end
  for s = 1, 16 do
    if turtle.getItemCount(s) == 0 then
      turtle.select(s)
      local ok = turtle.suck(n)
      turtle.select(1)
      return ok and s
    end
  end
  return false
end

-- ---------------------------------------------------------------------
-- Rangement : les abeilles a gauche, le reste a droite, le trop-plein a la
-- poubelle. Elle garde une princesse sur elle (la fille), son charbon, son
-- miel, de quoi agrandir la vitrine et ses ruches.
-- ---------------------------------------------------------------------
local GARDES = { [K.CADRE] = true, [K.SCOOP] = true, [K.MUR] = true, [K.PRINCESSE] = true, [K.DRONE] = true }
local function ranger(sansPrincesse)
  local l = abeilles()
  local gardee = sansPrincesse
  local aRanger = {}
  for _, a in ipairs(l) do
    if a.nom == K.PRINCESSE and not gardee then gardee = true
    else aRanger[#aRanger + 1] = a end
  end
  if #aRanger > 0 then
    local b, cases, p = banque()
    local parEspece, nb = {}, 0
    for _, a in ipairs(b) do
      if a.nom == K.DRONE then
        if not parEspece[a.espece] then nb = nb + 1 end
        parEspece[a.espece] = (parEspece[a.espece] or 0) + 1
      end
    end
    local taille = p.size()
    local plafond = math.max(2, math.min(K.CASES_ESPECE, math.floor((taille - 8) / math.max(nb, 1))))
    for _, a in ipairs(aRanger) do
      local deja = parEspece[a.espece] or 0
      turtle.select(a.slot)
      if a.nom == K.DRONE and deja > 0 and (deja >= plafond or cases >= taille - 4) then
        turtle.dropDown()                          -- assez de cette espece
      else
        turtle.drop()
        cases = cases + 1
        if a.nom == K.DRONE then parEspece[a.espece] = deja + 1 end
      end
    end
  end
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not (GARDES[d.name] or estCharbon(d.name) or estPanneau(d.name) or estRuche(d.name) or estCan(d.name)) then
      turtle.select(s)
      if estPlante(d.name) or estNaturel(d.name) and not d.name:find("_log", 1, true) or d.name:find("seeds", 1, true) then
        turtle.dropDown()
      else
        tourner(1)
        if turtle.drop() then
          if d.name:find("_comb", 1, true) then etat.combs = etat.combs + d.count; sauver() end
        else turtle.dropDown() end                 -- coffre plein
      end
    end
  end
  turtle.select(1)
end

-- ---------------------------------------------------------------------
-- Analyzer et Block Reader. L'Analyzer est derriere elle ; le Block Reader,
-- pose dessus, se lit une case plus haut : il montre les genes, le miel et
-- le courant. Une seule pile a la fois passe a l'analyse.
-- ---------------------------------------------------------------------
-- Forestry : l'identifiant de l'espece est son nom, sauf pour ces quatre-la.
local NOMS = { ended = "Ender", kleptoplastic = "Kleptoplast", autotrophic = "Autotroph", vanilla = "Bumble" }
local function nomEspece(id)
  local n = tostring(id):gsub("^.*:", "")
  return NOMS[n] or (n:gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end))
end

local function court(id) return (tostring(id):gsub("^.*:", ""):gsub("^flower_type_", ""):gsub("^activity_", ""):gsub("^bee_effect_", "")) end

local function lireGenes(objet)
  local c = objet.components
  local g = c and c["forestry:genome"] and c["forestry:genome"].genome
  if not g then return nil end
  local function v(nom, cote)
    local x = g["forestry:" .. nom]
    x = x and x[cote or "active"]
    return x and x.value
  end
  if not v("bee_species") then return nil end
  local lu = { genes = { nomEspece(v("bee_species")) }, drone = objet.id == K.DRONE }
  local cache = nomEspece(v("bee_species", "inactive") or v("bee_species"))
  if cache ~= lu.genes[1] then lu.genes[2] = cache end
  lu.traits = { vie = v("lifespan"), vitesse = v("speed"), fertilite = v("fertility"),
    temperature = v("temperature_tolerance"), humidite = v("humidity_tolerance"),
    fleurs = court(v("flower_type")), activite = court(v("activity")), effet = court(v("bee_effect")),
    pluie = v("tolerates_rain") == 1 or v("tolerates_rain") == true,
    grotte = v("cave_dwelling") == 1 or v("cave_dwelling") == true, pollinisation = v("pollination") }
  return lu
end

-- Va lire l'Analyzer : miel (mB), cans en attente, abeille en cours ou sortie.
local function lireAnalyzer()
  aller(0, 1, 0)
  tourner(2)
  local p = peripheral.wrap("front")
  if not (p and p.getBlockData) then return nil end
  local ok, d = pcall(p.getBlockData)
  if not ok or type(d) ~= "table" or type(d.Items) ~= "table" then return nil end
  local r = { miel = 0, cans = 0, courant = d.Energy or 0 }
  for _, t in pairs(d.tanks or {}) do
    local f = type(t) == "table" and (t.Fluid or t)
    r.miel = r.miel + (f and tonumber(f.amount) or 0)
  end
  for _, it in pairs(d.Items) do             -- cases : 0 analyse, 1 miel, 2-7 entree, 8-11 sortie
    if it.Slot == 1 then r.cans = it.count or 1
    elseif it.Slot >= 8 then r.sortie = r.sortie or it
    else r.attente = true end
  end
  return r
end

-- Verse les Honey Can de l'inventaire. Renvoie vrai s'il y a de quoi analyser.
local function pretAnalyser()
  local v = lireAnalyzer()
  rentrer()
  if not v then
    prevenir("lecteur", "Le Block Reader ne me montre pas l'Analyzer : je continue sans lire les genes")
    return false
  end
  prevenir("lecteur", nil)
  local s, n = slot(estCan)
  if s then
    tourner(2)
    turtle.select(s)
    turtle.drop()
    turtle.select(1)
    v.cans = v.cans + n - turtle.getItemCount(s)
  end
  local reste = math.floor((v.miel + 1000 * v.cans) / K.MIEL)
  if reste == 0 then
    prevenir("miel", "Plus de miel : je continue sans lire les genes. Mets des Honey Can dans mon inventaire")
  elseif reste <= 5 then
    prevenir("miel", "Bientot plus de miel : mets des Honey Can dans mon inventaire")
  else prevenir("miel", nil) end
  return reste > 0
end

local function nouvelleFiche(e, origine)
  carnet.especes[e] = { origine = origine, date = aujourdhui(), generation = etat.generation, lieu = etat.lieu }
  return carnet.especes[e]
end

-- Fait analyser la pile de la case s, la reprend et note ce qu'elle a lu.
-- Coupee en route, elle se termine par un appel sans case. Renvoie la case.
local function analyser(s)
  if not etat.analyse then
    if not pretAnalyser() then return nil end
    tourner(2)
    etat.analyse = { jour = os.day() }
    sauver()
    turtle.select(s)
    local ok = turtle.drop()
    turtle.select(1)
    if not ok then
      etat.analyse = nil
      sauver()
      prevenir("analyzer", "L'Analyzer refuse l'abeille : regarde ses cases")
      return nil
    end
  end
  local v
  while true do
    v = lireAnalyzer()
    if v and v.sortie then break end
    if v and not v.attente then            -- coupee avant le depot, ou deja reprise
      etat.analyse = nil
      sauver()
      rentrer()
      return nil
    end
    if v and v.miel < K.MIEL and v.cans == 0 and slot(estCan) then pretAnalyser() end
    if os.day() - etat.analyse.jour > 2 then
      prevenir("analyzer", "L'Analyzer n'avance pas : il lui faut du miel, et du soleil sur le Solar Generator")
    end
    sleep(10)
  end
  local lu = lireGenes(v.sortie)
  rentrer()
  tourner(2)
  local libreCase
  for i = 1, 16 do if turtle.getItemCount(i) == 0 then libreCase = i; break end end
  if not libreCase then error({ raison = "mon inventaire est plein, une abeille attend dans l'Analyzer" }, 0) end
  turtle.select(libreCase)
  turtle.suck()
  turtle.select(1)
  local d = turtle.getItemDetail(libreCase)
  if lu and d then
    jalon("Premiers genes lus")
    if d.name == K.PRINCESSE then etat.lues[d.nbt or "?"] = lu.genes
    elseif d.name == K.DRONE then
      local f = carnet.especes[lu.genes[1]]
      if f and not f.traits then f.traits = lu.traits; ecrire(K.CARNET, carnet) end
    end
  end
  etat.analyse = nil
  etat.dit.analyzer = nil
  sauver()
  return libreCase
end

-- Une fiche par espece : un seul drone passe a l'analyse.
local function completerFiches()
  while true do
    local l, _, p = banque()
    local choix
    for _, a in ipairs(l) do
      local f = a.nom == K.DRONE and carnet.especes[a.espece]
      if f and not f.traits then choix = a; break end
    end
    if not choix then return end
    local s = prendre(p, choix.slot, 1)
    local ok = s and analyser(s)
    rentrer()
    ranger(true)
    if not ok or not carnet.especes[choix.espece].traits then return end
    journal("Fiche complete : " .. choix.espece)
  end
end

-- ---------------------------------------------------------------------
-- Carnet : couples essayes et fiches des especes
-- ---------------------------------------------------------------------
local function cleCouple(a, b)
  if b < a then a, b = b, a end
  return a .. " x " .. b
end

-- Generations ou cette paire de genes a vraiment pu se rencontrer.
local function essais(a, b) return carnet.essais[cleCouple(a, b)] or 0 end

local function copier(l)
  local t = {}
  for i, x in ipairs(l) do t[i] = x end
  return t
end

local function decrire(enfants)
  local l = {}
  for e, n in pairs(enfants) do l[#l + 1] = n .. " " .. e end
  table.sort(l)
  return #l > 0 and table.concat(l, ", ") or "aucun"
end

-- Un drone n'a que l'espece de sa mere ; une princesse en porte deux et n'en
-- montre qu'une. « genes » : especes que la mere peut porter, deduites de ses
-- parents, ou lues si la mere est passee a l'Analyzer (couple.sur). Une espece
-- nouvelle vient d'un de ces genes et de celle du pere,
-- sauf si une autre espece inconnue s'est cachee entre les deux : d'ou
-- « parents probables ».
local function dans(l, e)
  for _, x in ipairs(l) do if x == e then return true end end
  return false
end

local function parents(genes, pere)
  local l = {}
  for _, g in ipairs(genes) do if g ~= pere and not dans(l, g) then l[#l + 1] = g end end
  table.sort(l)
  if #l == 0 then return cleCouple(pere, pere), false end
  if #l == 1 then return cleCouple(l[1], pere), true end
  return "(" .. table.concat(l, " ou ") .. ") x " .. pere, false
end

local function genesFille(e, couple)
  local l = { e }
  if e ~= couple.pere then l[2] = couple.pere end
  if e == couple.pere or not dans(couple.genes, e) then
    for _, g in ipairs(couple.genes) do if not dans(l, g) then l[#l + 1] = g end end
  end
  return l
end

-- « introduite » : une abeille du coffre qui n'est nee ni ici ni d'une ruche.
-- Elle n'est pas une decouverte, et son climat peut ne pas convenir : une reine
-- bloquee ne sort plus de l'Apiary. Ces especes sont exposees, jamais mariees ;
-- de meme celles dont une reine n'a pas pu travailler (bloquee).
local function apte(e)
  local f = carnet.especes[e]
  return not f or not f.bloquee and f.origine ~= "introduite"
end

local function introduire(e)
  nouvelleFiche(e, "introduite")
  ecrire(K.CARNET, carnet)
  journal(e .. " est au coffre sans etre nee ici : introduite, exposee mais pas croisee")
end

-- Une espece vue chez les enfants, ou lue dans les genes de la fille.
local function noterEspece(e, chezUnFils, couple)
  local f = carnet.especes[e]
  if not couple then
    if not f then nouvelleFiche(e, "ruche") end
    return
  end
  if not f and (e == couple.pere or couple.sur and dans(couple.genes, e)) then return introduire(e) end
  local origine, seule = parents(couple.genes, couple.pere)
  -- certain : les deux genes de la mere sont lus, aucun n'est deja cette espece,
  -- et une seule paire a pu la donner
  local sur = couple.sur and seule and e ~= couple.pere and not dans(couple.genes, e) or nil
  if not f then
    -- vue chez un fils : la mere la portait deja, elle vient de ses parents a elle
    if chezUnFils and not couple.sur and couple.origine then origine = couple.origine end
    nouvelleFiche(e, origine).sur = sur
    local texte = (couple.sur and "parents " or "parents probables ") .. origine
    journal("NOUVELLE ESPECE : " .. e .. ", " .. texte)
    jalon("Nouvelle espece : " .. e, texte .. ", generation " .. etat.generation)
  elseif sur and not f.sur and f.origine ~= "ruche" then
    f.origine, f.sur = origine, true
    journal("Parents confirmes : " .. e .. " = " .. origine)
    jalon("Parents confirmes : " .. e, origine)
  end
end

-- Note les abeilles qu'elle vient de sortir, une seule fois.
local function enregistrer()
  local couple = etat.couple and etat.couple.pose and etat.couple
  if not (couple or etat.recolte) then return end
  local l = abeilles()
  local enfants, fils, fille = {}, {}, nil
  for _, a in ipairs(l) do
    enfants[a.espece] = (enfants[a.espece] or 0) + a.n
    if a.nom == K.DRONE then fils[a.espece] = true
    else fille = a; a.genes = etat.lues[a.nbt] end
  end
  if couple then
    local cle = cleCouple(couple.mere, couple.pere)
    local c = carnet.couples[cle] or { generations = 0, enfants = {}, premier = aujourdhui(),
      lieu = etat.lieu }
    carnet.couples[cle] = c
    if carnet.especes[couple.mere] then carnet.especes[couple.mere].bloquee = nil end   -- sa reine a fini
    c.generations, c.dernier = c.generations + 1, aujourdhui()
    for e, n in pairs(enfants) do c.enfants[e] = (c.enfants[e] or 0) + n end
    for _, g in ipairs(couple.genes) do
      local k = cleCouple(g, couple.pere)
      carnet.essais[k] = (carnet.essais[k] or 0) + 1 / #couple.genes
    end
    etat.generation = etat.generation + 1
    journal(("Generation %d, %s x %s : %s"):format(etat.generation, couple.mere, couple.pere, decrire(enfants)))
    jalon("Premiere generation")
    if fille and fille.genes then journal("Genes de la fille : " .. table.concat(fille.genes, " / ")) end
  else
    journal("Ruche : " .. decrire(enfants))
  end
  for e in pairs(enfants) do noterEspece(e, fils[e], couple) end
  if couple then
    for _, e in ipairs(fille and fille.genes or {}) do noterEspece(e, false, couple) end
    etat.fille = fille and { espece = fille.espece, sur = fille.genes ~= nil,
      genes = copier(fille.genes or genesFille(fille.espece, couple)),
      origine = parents(couple.genes, couple.pere) } or nil
  end
  ecrire(K.CARNET, carnet)
  etat.couple, etat.recolte = nil, nil
  sauver()
end

-- ---------------------------------------------------------------------
-- Vitrine : une colonne par espece. Un drone dans le cadre, dessous son nom,
-- ses parents et la date, au-dessus ses traits. Le mur s'allonge tout seul.
-- ---------------------------------------------------------------------
local function poserMur() exiger(poser(K.MUR, "avant")) end

local function murHaut(i)
  if etat.hauts[i] then return end
  local x = K.CADRES[i]
  aller(x, 2, -2)
  aller(x, 2, -3)
  tourner(2)
  poserMur()
  etat.hauts[i] = true
  sauver()
  aller(x, 2, -2)
end

local function colonne(i)
  if etat.cadres[i] then return end
  local x = K.CADRES[i]
  aller(x, 2, -2)
  aller(x, 0, -3)
  tourner(2)
  poserMur()
  pas("haut")
  poserMur()
  pas("haut")
  murHaut(i)
  aller(x, 2, -2)
  aller(x, 1, -2)
  tourner(2)
  libre("avant")
  local s = slot(K.CADRE)
  turtle.select(s or 1)
  exiger(s and turtle.place(), "Item Frame refuse par le mur")
  turtle.select(1)
  etat.cadres[i] = true
  sauver()
end

-- Un panneau : 4 lignes de 15 caracteres.
local function panneau(lignes)
  for i, l in ipairs(lignes) do lignes[i] = l:sub(1, 15) end
  return table.concat(lignes, "\n")
end

local function tolerance(t)
  t = tostring(t or "?")
  if t == "NONE" then return "0" end
  local sens, n = t:match("^(%a+)_(%d)$")
  return sens and (({ BOTH = "+-", UP = "+", DOWN = "-" })[sens] or "") .. n or t
end

local function textes(e)
  local f = carnet.especes[e]
  if not f then return e end
  local date = f.date:gsub("/20(%d%d)$", "/%1")
  local bas
  local a, b = f.origine:match("^(.-) x (.+)$")
  if a then
    a = a:gsub("[()]", ""):gsub(" ou ", "/")
    if #a > 15 then                           -- deux noms longs : on abrege les deux
      a = a:gsub("[^/]+", function(m) return #m > 7 and m:sub(1, 6) .. "." or m end)
    end
    bas = { e, a, "x " .. b .. (f.sur and "" or " ?"), ("g%d %s"):format(f.generation, date) }
  else
    bas = { e, f.origine == "ruche" and "ruche sauvage" or f.origine, date, "generation " .. f.generation }
  end
  local t = f.traits
  return panneau(bas), t and panneau({ ("vie %d vit %.1f"):format(math.min(t.vie or 0, 999), t.vitesse or 0),
    "fertilite " .. (t.fertilite or "?"), "T " .. tolerance(t.temperature) .. " H " .. tolerance(t.humidite),
    "fleurs " .. t.fleurs })
end

-- Pose ou remplace les panneaux dont le texte a change.
local function tenirPanneaux()
  for i, e in ipairs(etat.vitrine) do
    local ecrits = etat.textes[i] or {}
    etat.textes[i] = ecrits
    local bas, haut = textes(e)
    for _, q in ipairs({ { "bas", bas, 0 }, { "haut", haut, 2 } }) do
      local quoi, voulu, y = q[1], q[2], q[3]
      if voulu and ecrits[quoi] ~= voulu then
        if quoi == "haut" and not etat.hauts[i] then
          if not slot(K.MUR) then prevenir("panneaux", "Vitrine : il me manque du Cobblestone"); return end
          murHaut(i)
        end
        aller(K.CADRES[i], y, -2)
        tourner(2)
        local vu, b = turtle.inspect()
        if vu and estPanneau(b.name) then turtle.dig(cotePioche()) end
        if not slot(estPanneau) then prevenir("panneaux", "Vitrine : il me manque des Oak Sign"); return end
        local ok, err = poser(estPanneau, "avant", voulu)
        if not ok then prevenir("panneaux", "Panneau non pose : " .. tostring(err)); return end
        ecrits[quoi] = voulu
        etat.dit.panneaux = nil
        sauver()
      end
    end
  end
end

-- ---------------------------------------------------------------------
-- Installation : chaque etape part de la maison et y revient ; coupee en
-- route, elle se refait sans rien poser deux fois.
-- ---------------------------------------------------------------------
ETAPES = {
  { "Apiary", function()
    exiger(poser(K.APIARY, "avant"))
    etat.apiary = true
    sauver()
  end },
  { "Coffres", function()
    tourner(3); exiger(poser(K.COFFRE, "avant"))
    tourner(1); exiger(poser(K.COFFRE, "avant"))
  end },
  { "Chunk Loader", function()
    if not slot(K.CHARGEUR) then return end
    aller(3, 1, 1)
    exiger(poser(K.CHARGEUR, "bas"))
  end },
  { "Fleurs", function()
    local n = 0
    for _, f in ipairs(K.FLEURS) do
      aller(f[1], 1, f[2])
      if poser(estFleur, "bas") then n = n + 1 end
    end
    if n == 0 then error({ raison = "aucune fleur n'a pris : il faut de l'herbe devant l'Apiary" }, 0) end
    journal(n .. " fleurs plantees")
  end },
  { "Vitrine", function() colonne(1) end },
  { "Item Trash Can", function() exiger(poser(estPoubelle, "bas")) end },
  { "Analyzer", function()
    -- L'avant du Block Reader est a l'oppose du regard de la tortue. Dans le
    -- vide, elle s'appuie sur elle-meme et regarde donc a l'envers : pose d'en
    -- dessus, sans rien dessous, il regarde vers le bas. L'Analyzer vient apres.
    local function monter()
      pas("avant")
      tourner(3)
      exiger(poser(K.COFFRE, "avant"))
      tourner(2)
      local vu, b = turtle.inspectUp()
      if vu and b.name == K.LECTEUR then turtle.digUp(cotePioche()) end   -- sens inconnu
      exiger(slot(K.LECTEUR), "il me manque un Block Reader")
      pas("haut")
      pas("haut")
      exiger(poser(K.LECTEUR, "bas"))
      rentrer()
      tourner(2)
      exiger(poser(K.ANALYZER, "avant"))
    end
    tourner(2)
    local vu, b = turtle.inspect()
    if not (vu and b.name == K.ANALYZER) then monter() end
    aller(1, 2, -1)
    vu, b = turtle.inspectDown()
    if not (vu and b.name == K.SOLAIRE) then
      aller(1, 1, -1)
      exiger(poser(K.CABLE, "bas"))
      aller(1, 2, -1)
      exiger(poser(K.SOLAIRE, "bas"))
    end
    -- elle ne le demonte pas elle-meme : a la pioche, l'Analyzer (mineable/axe,
    -- outil correct exige) est detruit sans rien rendre
    exiger(lireAnalyzer(), "le Block Reader ne voit pas l'Analyzer. Casse-les (Analyzer a la hache), "
      .. "remets-les dans mon inventaire, puis chercheuse reprendre")
    jalon("Analyzer et Block Reader en place")
  end },
  { "Second Apiary", function()
    aller(2, 0, 0)
    tourner(0)
    exiger(poser(K.APIARY, "avant"))
  end },
}

local function installer()
  while ETAPES[etat.etape] do
    rentrer()
    ETAPES[etat.etape][2]()
    rentrer()
    journal("Installe : " .. ETAPES[etat.etape][1])
    etat.etape = etat.etape + 1
    sauver()
  end
end

-- Recolte au Scoop, une ruche a la fois : meme geste que devant une ruche
-- sauvage. La pioche la detruirait sans rien donner.
local function recolter()
  while slot(estRuche) or etat.ruche do
    exiger(equiperScoop())
    rentrer()
    enregistrer()
    ranger(true)
    aller(3, 0, -1)
    tourner(1)
    if not etat.ruche then
      exiger(poser(estRuche, "avant"))
      etat.ruche = true
      sauver()
    end
    etat.recolte = true
    sauver()
    local vu, b = turtle.inspect()
    if vu and estRuche(b.name) then
      local ok, err = turtle.dig(coteScoop())
      if not ok then exiger(false, "le Scoop ne prend pas la ruche (" .. tostring(err) .. ")") end
      jalon("Premiere ruche recoltee au Scoop")
    end
    turtle.suck()
    if #abeilles() == 0 then journal("Cette ruche n'a rien donne") end
    enregistrer()
    etat.recolte, etat.ruche = nil, nil
    sauver()
    rentrer()
    ranger(true)
  end
end

-- Expose une espece des que le coffre a de quoi s'en passer.
local function exposer()
  local dedans, stock = {}, {}
  for _, e in ipairs(etat.vitrine) do dedans[e] = true end
  local l = banque()
  for _, a in ipairs(l) do if a.nom == K.DRONE then stock[a.espece] = (stock[a.espece] or 0) + a.n end end
  for _, a in ipairs(l) do
    local e, fiche = a.espece, carnet.especes[a.espece]
    if a.nom == K.DRONE and fiche and not dedans[e] and stock[e] >= (fiche.origine == "ruche" and 3 or apte(e) and 2 or 1) then
      local i = #etat.vitrine + 1
      if i > #K.CADRES then
        prevenir("vitrine", "Vitrine pleine : " .. #K.CADRES .. " especes. La recherche continue")
        return
      end
      local manque = {}
      if not etat.cadres[i] then
        if not slot(K.CADRE) then manque[1] = "1 Item Frame" end
        if compte(K.MUR) < 3 then manque[#manque + 1] = (3 - compte(K.MUR)) .. " Cobblestone" end
      end
      if #manque > 0 then
        prevenir("vitrine", "Vitrine : il me manque " .. table.concat(manque, " et ") .. " pour " .. e)
        return
      end
      colonne(i)
      rentrer()
      local l2, _, p = banque()
      local s
      for _, a2 in ipairs(l2) do
        if a2.nom == K.DRONE and a2.espece == e then s = prendre(p, a2.slot, 1); break end
      end
      if not s then return end
      aller(K.CADRES[i], 1, -2)
      tourner(2)
      turtle.select(s)
      turtle.place()
      if turtle.getItemCount(s) > 0 then      -- coupee juste apres l'avoir rempli : on reprend ce drone
        turtle.attack(cotePioche())
        turtle.suck()
        local n = turtle.getItemCount(s)
        turtle.select(s)
        turtle.place()
        if turtle.getItemCount(s) >= n then
          prevenir("vitrine", "Le cadre " .. i .. " refuse le drone")
          turtle.select(1)
          rentrer()
          ranger()
          return
        end
      end
      turtle.select(1)
      etat.vitrine[i] = e
      etat.dit.vitrine = nil
      sauver()
      journal("Vitrine, cadre " .. i .. " : " .. e)
      jalon("Vitrine : " .. e)
      rentrer()
      ranger()
      return exposer()                        -- les cases du coffre ont bouge
    end
  end
end

-- ---------------------------------------------------------------------
-- Croisement : sans rien savoir des resultats possibles, elle marie deux
-- especes differentes, en commencant par le couple le moins essaye.
-- ---------------------------------------------------------------------
-- Vrai si la paire est une des origines encore possibles d'une espece.
local function aConfirmer(a, b)
  for _, f in pairs(carnet.especes) do
    local x, y = f.origine:match("^(.-) x (.+)$")
    if x and not f.sur and (y == a or y == b) then
      for m in (x:gsub("[()]", "") .. " ou "):gmatch("(.-) ou ") do
        if cleCouple(m, y) == cleCouple(a, b) then return true end
      end
    end
  end
  return false
end

-- Les genes lus evitent de compter comme essai une paire qui n'a pas eu lieu.
local function choisir(meres, drones)
  local mieux
  for _, m in ipairs(meres) do
    for _, d in ipairs(drones) do
      local genes, note, memes = m.genes or { m.espece }, 0, 0
      for _, g in ipairs(genes) do
        if g == d.espece then memes = memes + 1 else note = note + essais(g, d.espece) end
      end
      -- {A, B} x B ne peut donner une nouveaute que par A x B : deux fois moins
      -- de chances, mais des parents certains. S'il reste un doute, ce couple
      -- passe plus souvent (au simulateur : deux fois plus de parents certains,
      -- autant d'especes trouvees).
      local autre = genes[1] == d.espece and genes[2] or genes[1]
      if m.sur and memes == 1 and #genes == 2 and aConfirmer(autre, d.espece) then note, memes = 0.6 * note, 0 end
      note = note / #genes + (memes == #genes and 1e6 or 1e3 * memes) + (m.reserve and 1e4 or 0)
      if not mieux or note < mieux.note then mieux = { note = note, mere = m, drone = d } end
    end
  end
  return mieux
end

-- Renvoie nil si le couple est en place, sinon ce qui manque.
local accoupler
function accoupler(dedans, sansReserve)
  local l, _, p = banque()
  for _, a in ipairs(l) do if not carnet.especes[a.espece] then introduire(a.espece) end end
  for _, a in ipairs(abeilles()) do
    if a.nom == K.PRINCESSE and not apte(a.espece) then
      journal("Princesse " .. a.espece .. " mise de cote : ce climat pourrait la bloquer")
      turtle.select(a.slot)
      turtle.drop()
      turtle.select(1)
      etat.fille = nil
      l, _, p = banque()
    end
  end
  for i = #l, 1, -1 do if not apte(l[i].espece) then table.remove(l, i) end end
  local meres, drones = {}, {}
  for _, a in ipairs(l) do
    if a.nom == K.DRONE then drones[#drones + 1] = a
    else a.reserve = true; meres[#meres + 1] = a end
  end
  local f = etat.fille
  local function connaitre(m)
    local lus = m.nbt and etat.lues[m.nbt]
    if lus then m.genes, m.sur = lus, true
    elseif f and f.espece == m.espece then m.genes, m.sur = f.genes, f.sur end
    return m
  end
  if dedans and dedans.princesse then meres = { connaitre({ espece = dedans.princesse, posee = true }) }
  else
    for _, a in ipairs(abeilles()) do if a.nom == K.PRINCESSE then table.insert(meres, 1, connaitre(a)) end end
  end
  if sansReserve and #meres > 0 and not meres[1].reserve then
    for i = #meres, 2, -1 do if meres[i].reserve then table.remove(meres, i) end end
  end
  if #meres == 0 then return "plus de princesse : mets un Hive dans mon inventaire" end
  if dedans and dedans.drone then drones = { { espece = dedans.drone, pose = true } } end
  if #drones == 0 then return "plus de drone : mets un Hive dans mon inventaire" end
  local c = choisir(meres, drones)

  if c.mere.reserve then
    -- elle sort du coffre et passe a l'analyse, puis on choisit avec ses genes
    local s = prendre(p, c.mere.slot, 1)
    if not s then return "je ne peux pas prendre dans le coffre des abeilles : fais-y de la place" end
    etat.fille = nil
    sauver()
    if not etat.lues[c.mere.nbt] then analyser(s) end
    rentrer()
    if not slot(K.PRINCESSE) then return "la princesse de reserve a disparu" end
    -- la fille precedente, s'il y en a une, prend sa place au coffre
    for _, a in ipairs(abeilles()) do
      if a.nom == K.PRINCESSE and a.nbt == (meres[1].nbt or "") and not meres[1].reserve then
        tourner(3); turtle.select(a.slot); turtle.drop(); turtle.select(1); break
      end
    end
    return accoupler(dedans, true)
  end
  local slotDrone, slotMere
  if not c.drone.pose then
    slotDrone = prendre(p, c.drone.slot, 1)
    if not slotDrone then return "je ne peux pas prendre dans le coffre des abeilles : fais-y de la place" end
  end
  if not c.mere.posee then slotMere = c.mere.slot end

  -- copie : la meme table a deux endroits de l'etat arreterait sauver()
  etat.couple = { mere = c.mere.espece, pere = c.drone.espece, jour = os.day(),
    genes = copier(c.mere.genes or { c.mere.espece }), sur = c.mere.sur,
    origine = f and f.espece == c.mere.espece and f.origine or nil }
  if c.mere.nbt then etat.lues[c.mere.nbt] = nil end
  sauver()
  tourner(0)
  if slotMere then
    turtle.select(slotMere)
    if not turtle.drop(1) then etat.couple = nil; sauver(); turtle.select(1); return "l'Apiary refuse la princesse : regarde ses cases" end
  end
  -- un seul drone : les suivants resteraient coinces dans l'Apiary
  if slotDrone then
    turtle.select(slotDrone)
    if not turtle.drop(1) then etat.couple = nil; sauver(); turtle.select(1); return "l'Apiary refuse le drone : regarde ses cases" end
  end
  turtle.select(1)
  etat.couple.pose = true
  etat.attente = 0
  sauver()
  journal(("Couple : %s x %s"):format(c.mere.espece, c.drone.espece))
end

-- ---------------------------------------------------------------------
-- Second Apiary : une princesse de reserve et les drones en trop de son
-- espece y font des Honey Combs, au lieu de partir a la poubelle. Une
-- visite par generation, pendant que la reine principale travaille.
-- ---------------------------------------------------------------------
local function produire()
  local l, _, p = banque()
  local n, reserves = {}, {}
  for _, a in ipairs(l) do
    if a.nom == K.DRONE then n[a.espece] = (n[a.espece] or 0) + a.n
    elseif apte(a.espece) then reserves[#reserves + 1] = a end
  end
  local e, neuve = etat.prod and etat.prod.espece, nil
  if not e then
    if #reserves < 2 then return end             -- la derniere reste a la recherche
    for _, a in ipairs(reserves) do
      if (n[a.espece] or 0) >= 3 and (not neuve or n[a.espece] > n[neuve.espece]) then neuve = a end
    end
    if not neuve then return end
    e = neuve.espece
    if not prendre(p, neuve.slot, 1) then return end
  end
  local drone
  if (n[e] or 0) >= 3 then
    for _, a in ipairs((banque())) do
      if a.nom == K.DRONE and a.espece == e then drone = prendre(p, a.slot, 1); break end
    end
  end
  aller(2, 0, 0)
  local vu = lireApiary()
  viderApiary()
  if vu and vu.reine then etat.prod = etat.prod or { espece = vu.reine, vide = 0 }
  elseif vu and not (vu.princesse and vu.drone) then
    local mere = vu.princesse
    if not mere then
      for _, a in ipairs(abeilles()) do
        if a.nom == K.PRINCESSE and apte(a.espece) then
          turtle.select(a.slot)
          if turtle.drop(1) then mere = a.espece end
          break
        end
      end
    end
    if mere then
      etat.prod = { espece = mere, vide = 0 }
      if drone then
        turtle.select(drone)
        turtle.drop(1)
        etat.prod.pere = e
        jalon("Second Apiary : premiere reine")
      end
    elseif etat.prod then                        -- lignee eteinte : une autre princesse
      etat.prod.vide = etat.prod.vide + 1
      if etat.prod.vide >= 3 then etat.prod = nil end
    end
    turtle.select(1)
  end
  sauver()
  rentrer()
  for _, a in ipairs(abeilles()) do              -- une surprise de ce cote : elle compte aussi
    if not carnet.especes[a.espece] then
      nouvelleFiche(a.espece, "second Apiary")
      ecrire(K.CARNET, carnet)
      journal("NOUVELLE ESPECE au second Apiary : " .. a.espece .. ", parents inconnus")
    end
  end
  ranger(true)
end

local function fiche(e)
  local f = carnet.especes[e]
  if not f then print("Espece inconnue : " .. e); return end
  print(e)
  print("  " .. (f.sur and "parents : " or f.origine:find(" x ", 1, true) and "parents probables : " or "origine : ") .. f.origine)
  print(("  trouvee le %s, generation %d"):format(f.date, f.generation))
  local t = f.traits
  if not t then print("  traits pas encore lus"); return end
  print(("  vie %s, vitesse %.1f, fertilite %s"):format(t.vie, t.vitesse or 0, t.fertilite))
  print(("  tolerance : temperature %s, humidite %s"):format(tolerance(t.temperature), tolerance(t.humidite)))
  print(("  fleurs %s, activite %s, effet %s"):format(t.fleurs, t.activite, t.effet))
  print(("  pluie %s, sous terre %s, pollinisation %s"):format(t.pluie and "oui" or "non", t.grotte and "oui" or "non", t.pollinisation))
end

local function bilan()
  local nc, ne = 0, 0
  print("Especes connues :")
  local l = {}
  for e, f in pairs(carnet.especes) do
    l[#l + 1] = ("  %s : %s%s, %s"):format(e, f.origine, f.sur and " (certain)" or "", f.date)
    ne = ne + 1
  end
  table.sort(l)
  for _, t in ipairs(l) do print(t) end
  print("Couples essayes :")
  l = {}
  for cle, c in pairs(carnet.couples) do
    l[#l + 1] = ("  %s : %d generations ; %s"):format(cle, c.generations, decrire(c.enfants)); nc = nc + 1
  end
  table.sort(l)
  for _, t in ipairs(l) do print(t) end
  print(("%d especes, %d couples, %d Honey Combs"):format(ne, nc, etat and etat.combs or 0))
end

-- Regarde l'Apiary. Renvoie vrai tant que la reine travaille.
local function occupee(r)
  if r == nil then                   -- Apiary illisible : une princesse ressort quand c'est fini
    return etat.couple ~= nil and not slot(K.PRINCESSE)
  end
  if r.reine then jalon("Premiere reine") end
  return r.reine ~= nil or (r.princesse ~= nil and r.drone ~= nil)
end

local function chercher()
  while true do
    if turtle.getFuelLevel() ~= "unlimited" and turtle.getFuelLevel() < K.PLEIN and not faireLePlein(K.CARBURANT)
        and turtle.getFuelLevel() < 100 then
      error({ raison = "il me faut du Coal dans mon inventaire, puis chercheuse reprendre" }, 0)
    end
    local r = lireApiary()
    viderApiary()
    if etat.couple and not etat.couple.pose then     -- coupee en plein mariage
      if r and (r.reine or r.princesse and r.drone) then etat.couple.pose = true else etat.couple = nil end
      sauver()
    end
    if occupee(r) then
      -- reste d'une visite coupee au second Apiary
      if r and #abeilles() > 0 then ranger(true) end
      if not etat.couple then                        -- reine mise a la main
        local mere = r.reine or r.princesse
        etat.couple = { mere = mere, pere = r.drone or "?", jour = os.day(), pose = true, genes = { mere } }
        sauver()
      end
      if os.day() - etat.couple.jour > K.JOURS_REINE and not etat.couple.alerte then
        etat.couple.alerte = true
        sauver()
        local f = carnet.especes[etat.couple.mere]
        if f and f.origine ~= "ruche" then f.bloquee = true; ecrire(K.CARNET, carnet) end
        journal(("%s x %s : toujours rien apres %d jours. Pluie, fleurs, ciel couvert ou climat ? Si l'Apiary affiche une erreur de climat, retire la reine")
          :format(etat.couple.mere, etat.couple.pere, K.JOURS_REINE))
      end
      sleep(K.ATTENTE)
    elseif etat.couple and not (r and r.princesse) and not slot(K.PRINCESSE) and etat.attente < 6 then
      etat.attente = etat.attente + 1       -- les enfants sortent un par un
      sleep(10)
    else
      if etat.couple then
        sleep(5)
        viderApiary()
        for _, a in ipairs(abeilles()) do        -- lire la fille avant de noter la generation
          if a.nom == K.PRINCESSE and not etat.lues[a.nbt] then analyser(a.slot); break end
        end
        rentrer()
      end
      enregistrer()
      ranger()
      -- premieres ruches, ou ruche ajoutee pour relancer une lignee eteinte
      if slot(estRuche) or etat.ruche then recolter(); r = lireApiary() end
      local manque = accoupler(r)
      if manque then
        ranger()
        tourner(0)
        error({ raison = manque .. ", puis chercheuse reprendre" }, 0)
      end
      -- la reine travaille : le reste se fait pendant ce temps
      completerFiches()
      exposer()
      tenirPanneaux()
      rentrer()
      produire()
    end
  end
end

-- ---------------------------------------------------------------------
-- Lancement
-- ---------------------------------------------------------------------
local function verifierKit(neuve)
  local manque = {}
  local function besoin(test, n, nom)
    local k = compte(test)
    if k < n then manque[#manque + 1] = ("%d %s"):format(n - k, nom) end
  end
  if equipe("left") ~= K.PIOCHE and equipe("right") ~= K.PIOCHE then
    manque[#manque + 1] = "une Diamond Pickaxe equipee"
  end
  if equipe(coteScoop()) ~= K.SCOOP then besoin(K.SCOOP, 1, "Scoop") end
  besoin(K.APIARY, neuve and 2 or 1, "Apiary")
  besoin(K.COFFRE, neuve and 3 or 1, "Chest")
  besoin(K.ANALYZER, 1, "Analyzer")
  besoin(K.LECTEUR, 1, "Block Reader")
  besoin(K.SOLAIRE, 1, "Solar Generator")
  besoin(K.CABLE, 1, "Basic Universal Cable")
  besoin(estPoubelle, 1, "Item Trash Can")
  besoin(estCan, 1, "Honey Can")
  -- station deja la : 4 panneaux et 4 blocs de plus au-dessus des cadres
  besoin(K.CADRE, neuve and 4 or 0, "Item Frame")
  besoin(estPanneau, neuve and 8 or 4, "Oak Sign")
  besoin(K.MUR, neuve and 12 or 4, "Cobblestone")
  if not illimite() then
    local charbon = math.ceil((K.CARBURANT - turtle.getFuelLevel()) / 80)
    if charbon > 0 then besoin(estCharbon, charbon, "Coal") end
  end
  if not neuve then return manque end
  besoin(estFleur, #K.FLEURS, "Dandelion ou Poppy")
  besoin(estRuche, 2, "Hive")
  local sortes = {}
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and estRuche(d.name) then sortes[d.name] = true end
  end
  if next(sortes) and next(sortes, (next(sortes))) == nil then
    manque[#manque + 1] = "un Hive d'une autre espece"
  end
  return manque
end

local function kitComplet(neuve)
  local manque = verifierKit(neuve)
  if #manque == 0 then return true end
  print(neuve and "Je ne commence pas, il me manque :" or "Pour la suite, il me manque :")
  for _, m in ipairs(manque) do print("  " .. m) end
  return false
end

local function installerStartup()
  if fs.exists("startup.lua") then return end
  local f = fs.open("startup.lua", "w")
  f.write('if fs.exists("/etat_chercheuse") then shell.run("/chercheuse.lua", "reprendre") end\n')
  f.close()
end

local function preparer(cmd)
  if etat then
    if not etat.science then          -- station du premier essai : tout est garde, on ajoute
      if not kitComplet(false) then return false end
      etat.phase, etat.science, etat.panneau = "cours", true, nil
      etat.lues, etat.dit, etat.textes, etat.hauts, etat.combs = {}, {}, {}, {}, 0
      sauver()
      journal("Deuxieme essai : l'Analyzer, sans limite d'especes")
    end
    if cmd == "maison" then
      etat.x, etat.y, etat.z, etat.cap, etat.tourne, etat.mouv = 0, 0, 0, 0, nil, nil
    end
    local m = etat.mouv
    if m and not illimite() and turtle.getFuelLevel() == m.fuel - 1 then
      etat.x, etat.y, etat.z = etat.x + m[1], etat.y + m[2], etat.z + m[3]
    end
    etat.mouv = nil
    if not orienter() then
      journal("Je ne sais plus ou je regarde. Repose-moi a ma place, face a l'Apiary, puis chercheuse maison")
      return false
    end
    sauver()
    return true
  end
  if cmd then print("Rien a reprendre."); return false end
  if not kitComplet(true) then return false end
  local ok, err = equiperScoop()
  if not ok then print("Je ne commence pas : " .. err); return false end
  etat = { x = 0, y = 0, z = 0, cap = 0, etape = 1, cadres = {}, vitrine = {}, generation = 0, attente = 0,
    phase = "cours", lieu = "labo", science = true, lues = {}, dit = {}, textes = {}, hauts = {}, combs = 0 }
  sauver()
  installerStartup()
  journal("Debut de la recherche sur les abeilles")
  return true
end

local function principal()
  if not turtle then print("A lancer sur une tortue."); return end
  if fs.exists("radio.lua") then radio = dofile("/radio.lua") end
  etat = lire(K.ETAT)
  carnet = lire(K.CARNET) or { couples = {}, especes = {} }
  if not carnet.essais then
    carnet.essais = {}
    for cle, c in pairs(carnet.couples) do carnet.essais[cle] = c.generations end
  end
  -- fiches ecrites avant cette regle : une espece ne peut pas etre son propre parent
  for e, f in pairs(carnet.especes) do
    local a, b = f.origine:match("^(.-) x (.+)$")
    if a and (b == e or a == e) then f.origine, f.sur = "introduite", nil end
  end
  local cmd = args[1]
  if cmd == "carnet" then return args[2] and fiche(args[2]) or not args[2] and bilan() or nil end
  if cmd == "abandon" then
    for _, f in ipairs({ K.ETAT, K.ETAT .. ".tmp" }) do if fs.exists(f) then fs.delete(f) end end
    print("Essai oublie. Le carnet est garde.")
    return
  end
  if cmd and cmd ~= "reprendre" and cmd ~= "maison" then
    print("Usage : chercheuse [reprendre | carnet [espece] | maison | abandon]")
    return
  end
  if not preparer(cmd) then return end
  local ok, err = pcall(function()
    faireLePlein(K.CARBURANT)
    installer()
    rentrer()
    if etat.analyse then analyser(); rentrer() end
    -- une generation sortie mais pas encore notee attend enregistrer()
    if not (etat.recolte or etat.couple and etat.couple.pose) then ranger() end
    chercher()
  end)
  sauver()
  if not ok then
    if type(err) ~= "table" then error(err, 0) end
    journal("Arret : " .. err.raison)
  end
end

principal()
