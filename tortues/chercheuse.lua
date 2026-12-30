-- =====================================================================
--  chercheuse.lua : trouve seule de nouvelles especes d'abeilles
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1,
--  Forestry Community Edition 3.1.0, regne-recettes 1.4.0)
--
--  Essai au labo. Elle installe sa station, recolte les ruches au Scoop,
--  puis croise les especes generation apres generation. Elle ne connait
--  AUCUN croisement : elle lit le nom de chaque enfant et tient un carnet.
--
--    chercheuse               installe la station et commence (ou reprend)
--    chercheuse reprendre     apres un redemarrage (automatique)
--    chercheuse carnet        les couples essayes et les especes connues
--    chercheuse maison        tortue reposee chez elle, face a l'Apiary
--    chercheuse abandon       oublie tout (le carnet reste sur le disque)
--
--  Reperes : la tortue est en (0,0,0), x vers sa droite, y vers le haut,
--  z devant elle au premier lancement.
--    Apiary (0,0,1) ; coffre des abeilles (-1,0,0) ; coffre du reste (1,0,0)
--    fleurs devant l'Apiary ; vitrine (cadres et panneaux) derriere, en z=-3,
--    sur un mur en z=-4 ; Chunk Loader facultatif en (3,0,1).
--  Une fois installee, elle travaille sans se deplacer : elle tourne.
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
K.PRINCESSE = "forestry:princess_bee"
K.DRONE = "forestry:drone_bee"
K.REINE = "forestry:queen_bee"
K.VOL = 2                    -- hauteur de deplacement, au-dessus de tout
K.CARBURANT = 600            -- pour installer, recolter et remplir la vitrine
K.CADRES = { -2, -1, 0, 1 }  -- x des cadres
K.FONDATEURS = 2             -- cadres pour les especes venues des ruches
K.NOUVELLES = 2              -- nouvelles especes a exposer avant de s'arreter
K.CASES_ESPECE = 6           -- cases du coffre par espece de drone, au plus
K.CASES_COFFRE = 24          -- cases occupees au plus : il en faut pour trier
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

local GESTES = {
  avant = { "forward", "inspect", "dig" },
  haut = { "up", "inspectUp", "digUp" },
  bas = { "down", "inspectDown", "digDown" },
}

-- Enleve une plante. Renvoie vrai si la case est libre, sinon le nom du bloc.
local function libre(sens)
  local g = GESTES[sens]
  local vu, b = turtle[g[2]]()
  if not vu then return true end
  if estPlante(b.name) and turtle[g[3]](cotePioche()) then return true end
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
  if etat.x ~= x or etat.z ~= z then
    while etat.y < K.VOL do pas("haut") end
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
  local ok, err = (sens == "bas" and turtle.placeDown or turtle.place)(texte)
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
      l[#l + 1] = { slot = s, nom = d.name, n = d.count, espece = espece(dd.displayName) }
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

local function banque()
  tourner(3)
  local p = peripheral.wrap("front")
  if not (p and p.list) then error({ raison = "je ne vois plus le coffre des abeilles a ma gauche" }, 0) end
  local l, cases = {}, 0
  for s, it in pairs(p.list()) do
    cases = cases + 1
    if it.name == K.PRINCESSE or it.name == K.DRONE then
      local d = p.getItemDetail(s) or it
      l[#l + 1] = { slot = s, nom = it.name, n = it.count, espece = espece(d.displayName) }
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
-- Carnet : couples essayes et fiches des especes
-- ---------------------------------------------------------------------
local function cleCouple(a, b)
  if b < a then a, b = b, a end
  return a .. " x " .. b
end

local function essais(a, b)
  local c = carnet.couples[cleCouple(a, b)]
  return c and c.generations or 0
end

local function decrire(enfants)
  local l = {}
  for e, n in pairs(enfants) do l[#l + 1] = n .. " " .. e end
  table.sort(l)
  return #l > 0 and table.concat(l, ", ") or "aucun"
end

-- Un drone n'a que l'espece de sa mere ; une princesse en porte deux et n'en
-- montre qu'une. « genes » : especes que la mere peut porter, deduites de ses
-- parents. Une espece nouvelle vient d'un de ces genes et de celle du pere,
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
  if #l == 0 then return cleCouple(pere, pere) end
  if #l == 1 then return cleCouple(l[1], pere) end
  return "(" .. table.concat(l, " ou ") .. ") x " .. pere
end

local function genesFille(e, couple)
  local l = { e }
  if e ~= couple.pere then l[2] = couple.pere end
  if e == couple.pere or not dans(couple.genes, e) then
    for _, g in ipairs(couple.genes) do if not dans(l, g) then l[#l + 1] = g end end
  end
  return l
end

-- Note les abeilles qu'elle vient de sortir, une seule fois.
local function enregistrer()
  local couple = etat.couple and etat.couple.pose and etat.couple
  if not (couple or etat.recolte) then return end
  local l = abeilles()
  local enfants, fils, c, cle = {}, {}, nil, nil
  for _, a in ipairs(l) do
    enfants[a.espece] = (enfants[a.espece] or 0) + a.n
    if a.nom == K.DRONE then fils[a.espece] = true end
  end
  if couple then
    cle = cleCouple(couple.mere, couple.pere)
    c = carnet.couples[cle] or { generations = 0, enfants = {}, premier = aujourdhui(),
      lieu = etat.lieu }
    carnet.couples[cle] = c
    c.generations, c.dernier = c.generations + 1, aujourdhui()
    for e, n in pairs(enfants) do c.enfants[e] = (c.enfants[e] or 0) + n end
    etat.generation = etat.generation + 1
    journal(("Generation %d, %s x %s : %s"):format(etat.generation, couple.mere, couple.pere, decrire(enfants)))
    jalon("Premiere generation")
  else
    journal("Ruche : " .. decrire(enfants))
  end
  for e in pairs(enfants) do
    if not carnet.especes[e] then
      -- vue chez un fils : la mere la portait deja, elle vient de ses parents a elle
      local origine = couple and (fils[e] and couple.origine or parents(couple.genes, couple.pere)) or "ruche"
      carnet.especes[e] = { origine = origine, date = aujourdhui(), generation = etat.generation, lieu = etat.lieu }
      if c then
        journal("NOUVELLE ESPECE : " .. e .. ", parents probables " .. origine)
        jalon("Nouvelle espece : " .. e, "parents probables " .. origine .. ", generation " .. etat.generation)
      end
    end
  end
  if couple then
    etat.fille = nil
    for _, a in ipairs(l) do
      if a.nom == K.PRINCESSE then
        etat.fille = { espece = a.espece, genes = genesFille(a.espece, couple), origine = parents(couple.genes, couple.pere) }
      end
    end
  end
  ecrire(K.CARNET, carnet)
  etat.couple, etat.recolte = nil, nil
  sauver()
end

-- ---------------------------------------------------------------------
-- Rangement : les abeilles a gauche, le reste a droite. Elle garde une
-- princesse sur elle (la fille), son charbon, ses panneaux et ses ruches.
-- ---------------------------------------------------------------------
local function ranger(sansPrincesse)
  local l = abeilles()
  local gardee = sansPrincesse
  local aRanger = {}
  for _, a in ipairs(l) do
    if a.nom == K.PRINCESSE and not gardee then gardee = true
    else aRanger[#aRanger + 1] = a end
  end
  if #aRanger > 0 then
    local b, cases = banque()
    local parEspece = {}
    for _, a in ipairs(b) do
      if a.nom == K.DRONE then parEspece[a.espece] = (parEspece[a.espece] or 0) + 1 end
    end
    for _, a in ipairs(aRanger) do
      turtle.select(a.slot)
      if a.nom == K.DRONE and ((parEspece[a.espece] or 0) >= K.CASES_ESPECE or cases >= K.CASES_COFFRE) then
        tourner(2); turtle.drop(); tourner(3)       -- assez de cette espece : au sol
      else
        turtle.drop()
        cases = cases + 1
        if a.nom == K.DRONE then parEspece[a.espece] = (parEspece[a.espece] or 0) + 1 end
      end
    end
  end
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and not (d.name == K.PRINCESSE or d.name == K.DRONE or estCharbon(d.name) or estPanneau(d.name)
        or estRuche(d.name) or d.name == K.CADRE or d.name == K.SCOOP) then
      tourner(1)
      turtle.select(s)
      if not turtle.drop() then tourner(2); turtle.drop() end      -- coffre plein
    end
  end
  turtle.select(1)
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
  { "Vitrine", function()
    for _, x in ipairs(K.CADRES) do
      aller(x, 2, -4)
      local vu, b = turtle.inspectDown()
      if not (vu and b.name == K.MUR) then
        aller(x, 1, -4)
        exiger(poser(K.MUR, "bas"))
        aller(x, 2, -4)
        exiger(poser(K.MUR, "bas"))
      end
    end
    for i, x in ipairs(K.CADRES) do
      if not etat.cadres[i] then
        aller(x, 1, -2)
        tourner(2)
        turtle.select(slot(K.CADRE) or 1)
        exiger(slot(K.CADRE) and turtle.place(), "Item Frame refuse par le mur")
        turtle.select(1)
        etat.cadres[i] = true
        sauver()
      end
    end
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

-- ---------------------------------------------------------------------
-- Vitrine : un drone par cadre, un panneau dessous
-- ---------------------------------------------------------------------
local function ecrirePanneau()
  local p = etat.panneau
  if not p then return end
  aller(K.CADRES[p.i], 0, -2)
  tourner(2)
  local ok, err = poser(estPanneau, "avant", p.texte)
  if not ok then journal("Panneau non pose : " .. tostring(err)) end
  etat.panneau = nil
  sauver()
end

local function exposer()
  local fondateurs, nouvelles, dedans = 0, 0, {}
  for _, e in ipairs(etat.vitrine) do
    dedans[e] = true
    if carnet.especes[e] and carnet.especes[e].origine ~= "ruche" then nouvelles = nouvelles + 1
    else fondateurs = fondateurs + 1 end
  end
  local l, _, p = banque()
  local stock = {}
  for _, a in ipairs(l) do if a.nom == K.DRONE then stock[a.espece] = (stock[a.espece] or 0) + a.n end end
  for _, a in ipairs(l) do
    local fiche = carnet.especes[a.espece]
    local ruche = not fiche or fiche.origine == "ruche"
    local place = #etat.vitrine < #K.CADRES
      and (ruche and fondateurs < K.FONDATEURS or not ruche and nouvelles < K.NOUVELLES)
    if a.nom == K.DRONE and not dedans[a.espece] and place and stock[a.espece] >= (ruche and 3 or 1) then
      local s = prendre(p, a.slot, 1)
      if not s then return nouvelles end
      local i = #etat.vitrine + 1
      aller(K.CADRES[i], 1, -2)
      tourner(2)
      turtle.select(s)
      turtle.place()
      if turtle.getItemCount(s) > 0 then
        journal("Le cadre " .. i .. " refuse le drone")
        turtle.select(1)
        rentrer()
        ranger()
        return nouvelles
      end
      if i == 1 then                 -- une fois : le drone d'un cadre se reprend-il ?
        turtle.attack(cotePioche())
        if turtle.getItemCount(s) == 0 then turtle.suck() end
        if turtle.getItemCount(s) > 0 then
          journal("Drone repris dans le cadre, puis remis")
          turtle.place()
        else
          journal("Le drone ne revient pas du cadre")
        end
      end
      turtle.select(1)
      etat.vitrine[i] = a.espece
      etat.panneau = { i = i, texte = table.concat({ a.espece,
        ruche and "ruche sauvage" or (fiche.origine:gsub(" x ", "/")), aujourdhui(),
        "generation " .. (fiche and fiche.generation or 0) }, "\n") }
      sauver()
      ecrirePanneau()
      journal("Vitrine, cadre " .. i .. " : " .. a.espece)
      jalon("Vitrine : " .. a.espece)
      rentrer()
      return exposer()               -- les cases du coffre ont bouge
    end
  end
  return nouvelles
end

-- ---------------------------------------------------------------------
-- Croisement : sans rien savoir des resultats possibles, elle marie deux
-- especes differentes, en commencant par le couple le moins essaye.
-- ---------------------------------------------------------------------
local function choisir(meres, drones)
  local mieux
  for _, m in ipairs(meres) do
    for _, d in ipairs(drones) do
      local note = (m.espece == d.espece and 1e6 or 0) + (m.reserve and 1e4 or 0) + essais(m.espece, d.espece)
      if not mieux or note < mieux.note then mieux = { note = note, mere = m, drone = d } end
    end
  end
  return mieux
end

-- Renvoie nil si le couple est en place, sinon ce qui manque.
local function accoupler(dedans)
  local l, _, p = banque()
  local meres, drones = {}, {}
  for _, a in ipairs(l) do
    if a.nom == K.DRONE then drones[#drones + 1] = a
    else a.reserve = true; meres[#meres + 1] = a end
  end
  if dedans and dedans.princesse then meres = { { espece = dedans.princesse, posee = true } }
  else
    for _, a in ipairs(abeilles()) do if a.nom == K.PRINCESSE then table.insert(meres, 1, a) end end
  end
  if #meres == 0 then return "plus de princesse : mets un Hive dans mon inventaire" end
  if dedans and dedans.drone then drones = { { espece = dedans.drone, pose = true } } end
  if #drones == 0 then return "plus de drone : mets un Hive dans mon inventaire" end
  local c = choisir(meres, drones)

  local slotDrone, slotMere
  if not c.drone.pose then
    slotDrone = prendre(p, c.drone.slot, 1)
    if not slotDrone then return "je ne peux pas prendre dans le coffre des abeilles : fais-y de la place" end
  end
  if c.mere.reserve then
    -- les cases ont pu bouger : la retrouver par son espece
    for _, a in ipairs((banque())) do
      if a.nom == K.PRINCESSE and a.espece == c.mere.espece then slotMere = prendre(p, a.slot, 1); break end
    end
    if not slotMere then return "je ne peux pas prendre dans le coffre des abeilles : fais-y de la place" end
  elseif not c.mere.posee then slotMere = c.mere.slot end

  local f = etat.fille
  if c.mere.reserve or not f or f.espece ~= c.mere.espece then f = { genes = { c.mere.espece } } end
  -- copie : la meme table dans etat.fille et etat.couple arreterait sauver()
  local genes = {}
  for i, g in ipairs(f.genes) do genes[i] = g end
  etat.couple = { mere = c.mere.espece, pere = c.drone.espece, jour = os.day(), genes = genes, origine = f.origine }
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

local function bilan()
  local nc, ne = 0, 0
  print("Especes connues :")
  local l = {}
  for e, f in pairs(carnet.especes) do l[#l + 1] = ("  %s : %s, %s"):format(e, f.origine, f.date); ne = ne + 1 end
  table.sort(l)
  for _, t in ipairs(l) do print(t) end
  print("Couples essayes :")
  l = {}
  for cle, c in pairs(carnet.couples) do
    l[#l + 1] = ("  %s : %d generations ; %s"):format(cle, c.generations, decrire(c.enfants)); nc = nc + 1
  end
  table.sort(l)
  for _, t in ipairs(l) do print(t) end
  print(("%d especes, %d couples"):format(ne, nc))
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
    local r = lireApiary()
    viderApiary()
    if etat.couple and not etat.couple.pose then     -- coupee en plein mariage
      if r and (r.reine or r.princesse and r.drone) then etat.couple.pose = true else etat.couple = nil end
      sauver()
    end
    if occupee(r) then
      if not etat.couple then                        -- reine mise a la main
        local mere = r.reine or r.princesse
        etat.couple = { mere = mere, pere = r.drone or "?", jour = os.day(), pose = true, genes = { mere } }
        sauver()
      end
      if os.day() - etat.couple.jour > K.JOURS_REINE and not etat.couple.alerte then
        etat.couple.alerte = true
        sauver()
        journal(("%s x %s : toujours rien apres %d jours. Pluie, fleurs, ciel couvert ou climat ?")
          :format(etat.couple.mere, etat.couple.pere, K.JOURS_REINE))
      end
      sleep(K.ATTENTE)
    elseif etat.couple and not (r and r.princesse) and not slot(K.PRINCESSE) and etat.attente < 6 then
      etat.attente = etat.attente + 1       -- les enfants sortent un par un
      sleep(10)
    else
      if etat.couple then sleep(5); viderApiary() end
      enregistrer()
      ranger()
      -- premieres ruches, ou ruche ajoutee pour relancer une lignee eteinte
      if slot(estRuche) or etat.ruche then recolter() end
      if exposer() >= K.NOUVELLES then
        ranger(true)
        etat.phase = "fini"
        rentrer()
        journal(("Essai reussi : %d nouvelles especes en %d generations"):format(K.NOUVELLES, etat.generation))
        jalon("Essai des abeilles reussi")
        return
      end
      local manque = accoupler(r)
      if manque then
        ranger()
        tourner(0)
        error({ raison = manque .. ", puis chercheuse reprendre" }, 0)
      end
    end
  end
end

-- ---------------------------------------------------------------------
-- Lancement
-- ---------------------------------------------------------------------
local function verifierKit()
  local manque = {}
  local function besoin(test, n, nom)
    local k = compte(test)
    if k < n then manque[#manque + 1] = ("%d %s"):format(n - k, nom) end
  end
  if equipe("left") ~= K.PIOCHE and equipe("right") ~= K.PIOCHE then
    manque[#manque + 1] = "une Diamond Pickaxe equipee"
  end
  besoin(K.APIARY, 1, "Apiary")
  if equipe(coteScoop()) ~= K.SCOOP then besoin(K.SCOOP, 1, "Scoop") end
  besoin(K.COFFRE, 2, "Chest")
  besoin(K.CADRE, #K.CADRES, "Item Frame")
  besoin(estPanneau, #K.CADRES, "Oak Sign")
  besoin(K.MUR, 2 * #K.CADRES, "Cobblestone")
  besoin(estFleur, #K.FLEURS, "Dandelion ou Poppy")
  besoin(estRuche, 2, "Hive")
  if not illimite() then
    local charbon = math.ceil((K.CARBURANT - turtle.getFuelLevel()) / 80)
    if charbon > 0 then besoin(estCharbon, charbon, "Coal") end
  end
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

local function installerStartup()
  if fs.exists("startup.lua") then return end
  local f = fs.open("startup.lua", "w")
  f.write('if fs.exists("/etat_chercheuse") then shell.run("/chercheuse.lua", "reprendre") end\n')
  f.close()
end

local function preparer(cmd)
  if etat then
    if etat.phase == "fini" then
      print("Essai termine : chercheuse carnet")
      return false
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
  local manque = verifierKit()
  if #manque > 0 then
    print("Je ne commence pas, il me manque :")
    for _, m in ipairs(manque) do print("  " .. m) end
    return false
  end
  local ok, err = equiperScoop()
  if not ok then print("Je ne commence pas : " .. err); return false end
  etat = { x = 0, y = 0, z = 0, cap = 0, etape = 1, cadres = {}, vitrine = {}, generation = 0, attente = 0,
    phase = "cours", lieu = "labo" }
  sauver()
  installerStartup()
  journal("Debut de l'essai des abeilles")
  return true
end

local function principal()
  if not turtle then print("A lancer sur une tortue."); return end
  if fs.exists("radio.lua") then radio = dofile("/radio.lua") end
  etat = lire(K.ETAT)
  carnet = lire(K.CARNET) or { couples = {}, especes = {} }
  local cmd = args[1]
  if cmd == "carnet" then return bilan() end
  if cmd == "abandon" then
    for _, f in ipairs({ K.ETAT, K.ETAT .. ".tmp" }) do if fs.exists(f) then fs.delete(f) end end
    print("Essai oublie. Le carnet est garde.")
    return
  end
  if cmd and cmd ~= "reprendre" and cmd ~= "maison" then
    print("Usage : chercheuse [reprendre | carnet | maison | abandon]")
    return
  end
  if not preparer(cmd) then return end
  local ok, err = pcall(function()
    faireLePlein(K.CARBURANT)
    ecrirePanneau()
    installer()
    rentrer()
    ranger()
    chercher()
  end)
  sauver()
  if not ok then
    if type(err) ~= "table" then error(err, 0) end
    journal("Arret : " .. err.raison)
  end
end

principal()
