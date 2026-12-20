-- =====================================================================
--  pionniere.lua : premiere brique de la tortue pionniere
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Creuse une carriere rectangulaire devant la tortue, 3 couches a la fois,
--  revient deposer ses ressources, se ravitaille, jette les blocs inutiles
--  et reprend toute seule apres un redemarrage (fichier d'etat sur disque).
--
--  Installation au point de depart (la « base ») :
--      [coffre de carburant]      <- au-dessus de la tortue (facultatif)
--      [coffre]  [TORTUE] -> la carriere commence devant elle
--         ^ derriere la tortue : coffre de depot
--                [POUBELLE]       <- sous la tortue (mod Trash Cans) ;
--                                    la tortue la pose elle-meme si elle
--                                    en a une dans son inventaire
--  La carriere va de 1 a <longueur> blocs devant, et de 0 a <largeur>-1
--  blocs vers la DROITE de la tortue, sur <profondeur> blocs vers le bas
--  (la couche de la tortue comprise).
--
--  Utilisation :
--      pionniere <largeur> <longueur> <profondeur>   nouveau chantier
--      pionniere reprendre                           reprend le chantier
--      pionniere annuler                             oublie le chantier
-- =====================================================================

-- ---------------------------------------------------------------------
-- Reglages (modifiables)
-- ---------------------------------------------------------------------
local FICHIER_ETAT = "etat_pionniere"
local MARGE_CARBURANT = 50      -- reserve gardee en plus du trajet de retour
local CIBLE_CARBURANT = 5000    -- niveau vise quand on fait le plein a la base
local ESSAIS_MAX = 30           -- essais avant de declarer un bloc infranchissable
local SLOTS_LIBRES_MIN = 3      -- rentre quand il reste moins de cases libres
                                -- (une case creuse jusqu'a 3 blocs)
local SEUIL_JETER = 4           -- jette les inutiles sous ce nombre de cases libres
-- Avec une poubelle a la base : false = la tortue garde ses dechets en
-- chantier et rentre les vider dans la poubelle (aucun item au sol) ;
-- true = elle les jette sur place comme sans poubelle (moins d'allers-retours).
local JETER_EN_CHANTIER = false

-- Items jetes pendant le minage (nom exact)
local JETER = {
  ["minecraft:dirt"] = true, ["minecraft:coarse_dirt"] = true,
  ["minecraft:gravel"] = true, ["minecraft:cobblestone"] = true,
  ["minecraft:cobbled_deepslate"] = true, ["minecraft:tuff"] = true,
  ["minecraft:granite"] = true, ["minecraft:diorite"] = true,
  ["minecraft:andesite"] = true, ["minecraft:calcite"] = true,
  ["minecraft:netherrack"] = true, ["minecraft:dripstone_block"] = true,
  ["minecraft:pointed_dripstone"] = true,
}
-- Mods dont TOUS les items sont jetes (pour l'instant : Mekanism)
local JETER_MODS = { ["mekanism"] = true }

-- Items que la tortue garde sur elle au lieu de les deposer.
-- Le nombre est le maximum garde ; au-dela, le surplus suit la regle normale.
local GARDER = {
  ["minecraft:cobblestone"] = 64,   -- une pile pour construire plus tard
  ["minecraft:bucket"] = 1,         -- pour recolter la lave
  ["minecraft:lava_bucket"] = 16,   -- carburant de secours
}

-- ---------------------------------------------------------------------
-- Etat (position relative a la base, orientation, progression)
--   x : vers la droite, y : vers le haut, z : vers l'avant
--   dir : 0 = avant (+z), 1 = droite (+x), 2 = arriere (-z), 3 = gauche (-x)
-- ---------------------------------------------------------------------
local etat

local function sauver()
  local f = fs.open(FICHIER_ETAT .. ".tmp", "w")
  f.write(textutils.serialize(etat))
  f.close()
  if fs.exists(FICHIER_ETAT) then fs.delete(FICHIER_ETAT) end
  fs.move(FICHIER_ETAT .. ".tmp", FICHIER_ETAT)
end

local function charger()
  local nom = FICHIER_ETAT
  if not fs.exists(nom) and fs.exists(nom .. ".tmp") then nom = nom .. ".tmp" end
  if not fs.exists(nom) then return nil end
  local f = fs.open(nom, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return t
end

local function journal(...)
  local msg = table.concat({ ... }, " ")
  print(("[%d,%d,%d] %s"):format(etat and etat.x or 0, etat and etat.y or 0,
    etat and etat.z or 0, msg))
end

-- ---------------------------------------------------------------------
-- Carburant
-- ---------------------------------------------------------------------
local function carburantIllimite()
  return turtle.getFuelLevel() == "unlimited"
end

local function carburant()
  if carburantIllimite() then return math.huge end
  return turtle.getFuelLevel()
end

local function distanceBase()
  return math.abs(etat.x) + math.abs(etat.y) + math.abs(etat.z)
end

-- Brule des items de l'inventaire jusqu'a atteindre `cible`.
-- Ne brule jamais un seau vide ; le seau de lave rend un seau vide.
local function refaireLePleinInventaire(cible)
  if carburantIllimite() then return true end
  for slot = 1, 16 do
    if turtle.getFuelLevel() >= cible then break end
    local d = turtle.getItemDetail(slot)
    if d and d.name ~= "minecraft:bucket" then
      turtle.select(slot)
      while turtle.getFuelLevel() < cible and turtle.getItemCount(slot) > 0 do
        if not turtle.refuel(1) then break end
      end
    end
  end
  turtle.select(1)
  return turtle.getFuelLevel() >= cible
end

-- ---------------------------------------------------------------------
-- Inventaire
-- ---------------------------------------------------------------------
local function estAJeter(nom)
  if JETER[nom] then return true end
  local mod = nom:match("^([^:]+):")
  return mod ~= nil and JETER_MODS[mod] == true
end

local function slotsLibres()
  local n = 0
  for slot = 1, 16 do
    if turtle.getItemCount(slot) == 0 then n = n + 1 end
  end
  return n
end

-- Jette les items inutiles, en gardant la reserve definie dans GARDER.
-- `jeter` : turtle.dropUp (par defaut, dans le vide creuse au-dessus)
-- ou turtle.drop (a la base, vers la carriere, pas dans le coffre du haut).
local function jeterInutiles(jeter)
  jeter = jeter or turtle.dropUp
  local garde = {}
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and estAJeter(d.name) then
      local max = GARDER[d.name] or 0
      local deja = garde[d.name] or 0
      local aJeter = math.max(0, d.count - math.max(0, max - deja))
      garde[d.name] = deja + (d.count - aJeter)
      if aJeter > 0 then
        turtle.select(slot)
        jeter(aJeter)   -- les items jetes disparaissent apres 5 min
      end
    end
  end
  turtle.select(1)
end

-- Poubelle du mod Trash Cans (SuperMartijn642). On accepte la poubelle a
-- items et la poubelle ultime, pas celles a liquides ou a energie.
local function estPoubelle(nom)
  return nom ~= nil and nom:find("trash_can") ~= nil
    and not nom:find("liquid") and not nom:find("energy")
end

local function poubelleSous()
  local ok, bloc = turtle.inspectDown()
  return ok and estPoubelle(bloc.name)
end

-- A la base : verifie la poubelle sous la tortue, ou la pose si la tortue
-- en porte une. Retient le resultat dans l'etat.
local function installerPoubelle()
  if not poubelleSous() then
    for slot = 1, 16 do
      local d = turtle.getItemDetail(slot)
      if d and estPoubelle(d.name) then
        if turtle.detectDown() then turtle.digDown() end
        turtle.select(slot)
        if turtle.placeDown() then print("Poubelle posee sous la base.") end
        break
      end
    end
    turtle.select(1)
  end
  etat.poubelle = poubelleSous()
  sauver()
  return etat.poubelle
end

-- Regroupe les piles incompletes pour liberer des cases.
local function compacter()
  for i = 1, 15 do
    if turtle.getItemCount(i) > 0 and turtle.getItemSpace(i) > 0 then
      turtle.select(i)
      for j = i + 1, 16 do
        if turtle.getItemSpace(i) == 0 then break end
        if turtle.getItemCount(j) > 0 and turtle.compareTo(j) then
          turtle.select(j)
          turtle.transferTo(i)
          turtle.select(i)
        end
      end
    end
  end
  turtle.select(1)
end

local function trouverItem(nom)
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and d.name == nom then return slot end
  end
  return nil
end

-- ---------------------------------------------------------------------
-- Lave : avec un seau vide, la tortue recolte les sources de lave
-- comme carburant (1000 unites par seau).
-- ---------------------------------------------------------------------
local INSPECTER = { avant = turtle.inspect, haut = turtle.inspectUp, bas = turtle.inspectDown }
local PLACER = { avant = turtle.place, haut = turtle.placeUp, bas = turtle.placeDown }

local function recolterLave(sens)
  local ok, bloc = INSPECTER[sens]()
  if not (ok and bloc.name == "minecraft:lava" and bloc.state and bloc.state.level == 0) then
    return
  end
  local seau = trouverItem("minecraft:bucket")
  if not seau then return end
  turtle.select(seau)
  if PLACER[sens]() then
    journal("Lave recoltee")
    local plein = trouverItem("minecraft:lava_bucket")
    if plein and not carburantIllimite()
       and turtle.getFuelLevel() + 1000 <= turtle.getFuelLimit() then
      turtle.select(plein)
      turtle.refuel(1)          -- rend un seau vide
    end
  end
  turtle.select(1)
end

-- ---------------------------------------------------------------------
-- Creuser (gere le gravier et le sable qui retombent)
-- ---------------------------------------------------------------------
local function estIndestructible(sens)
  local ok, bloc = INSPECTER[sens]()
  return ok and (bloc.name == "minecraft:bedrock" or bloc.name == "minecraft:barrier")
end

-- Creuse dans un sens jusqu'a ce que la place soit libre.
-- Renvoie false et la raison (en clair) si c'est impossible.
local CREUSER = { avant = turtle.dig, haut = turtle.digUp, bas = turtle.digDown }
local DETECTER = { avant = turtle.detect, haut = turtle.detectUp, bas = turtle.detectDown }

local function creuser(sens)
  recolterLave(sens)
  local n = 0
  while DETECTER[sens]() do
    if estIndestructible(sens) then return false, "roche-mere" end
    local ok, raison = CREUSER[sens]()
    if not ok and DETECTER[sens]() then
      -- vraie impossibilite (pas d'outil, zone protegee...) : inutile d'insister
      return false, "creusage refuse : " .. tostring(raison)
    end
    n = n + 1
    if n > ESSAIS_MAX then return false, "le bloc revient sans cesse" end
    if sens ~= "bas" and DETECTER[sens]() then sleep(0.4) end  -- gravier / sable
  end
  return true
end

local function creuserAvant() return creuser("avant") end
local function creuserHaut() return creuser("haut") end
local function creuserBas() return creuser("bas") end

-- ---------------------------------------------------------------------
-- Deplacements avec suivi de position.
-- Avant chaque pas, on note le niveau de carburant : apres un redemarrage,
-- si le carburant a baisse de 1, le pas a bien eu lieu.
-- ---------------------------------------------------------------------
local DX = { [0] = 0, 1, 0, -1 }
local DZ = { [0] = 1, 0, -1, 0 }

local function tournerDroite()
  turtle.turnRight()
  etat.dir = (etat.dir + 1) % 4
  sauver()
end

local function tournerGauche()
  turtle.turnLeft()
  etat.dir = (etat.dir + 3) % 4
  sauver()
end

local function orienter(d)
  if etat.dir == d then return end
  if (etat.dir + 1) % 4 == d then
    tournerDroite()
  elseif (etat.dir + 3) % 4 == d then
    tournerGauche()
  else
    tournerDroite(); tournerDroite()
  end
end

local function pas(sens, dx, dy, dz)
  local bouger = ({ avant = turtle.forward, haut = turtle.up, bas = turtle.down })[sens]
  local attaquer = ({ avant = turtle.attack, haut = turtle.attackUp, bas = turtle.attackDown })[sens]
  local creuser = ({ avant = creuserAvant, haut = creuserHaut, bas = creuserBas })[sens]
  local derniere = "bloque"
  for _ = 1, ESSAIS_MAX do
    if not carburantIllimite() and turtle.getFuelLevel() == 0 then
      refaireLePleinInventaire(1)
      if turtle.getFuelLevel() == 0 then return false, "panne de carburant" end
    end
    etat.mouvement = { fuel = turtle.getFuelLevel(), x = etat.x + dx, y = etat.y + dy, z = etat.z + dz }
    sauver()
    local bouge, raison = bouger()
    if bouge then
      etat.x, etat.y, etat.z = etat.x + dx, etat.y + dy, etat.z + dz
      etat.mouvement = nil
      sauver()
      return true
    end
    etat.mouvement = nil
    derniere = "deplacement refuse : " .. tostring(raison)
    local ok, err = creuser()
    if not ok then return false, err end
    attaquer()
    sleep(0.2)
  end
  return false, derniere
end

local function avancer() return pas("avant", DX[etat.dir], 0, DZ[etat.dir]) end
local function monter() return pas("haut", 0, 1, 0) end
local function descendre() return pas("bas", 0, -1, 0) end

-- Corrige la position si la tortue s'est arretee au milieu d'un pas.
local function verifierMouvementInterrompu()
  local m = etat.mouvement
  if not m then return end
  if not carburantIllimite() and turtle.getFuelLevel() == m.fuel - 1 then
    etat.x, etat.y, etat.z = m.x, m.y, m.z
    print("Reprise : le dernier pas avait eu lieu.")
  end
  etat.mouvement = nil
  sauver()
end

local function allerAxe(axe, cible)
  while etat[axe] ~= cible do
    local ok, err
    if axe == "y" then
      if cible > etat.y then ok, err = monter() else ok, err = descendre() end
    else
      if axe == "x" then orienter(cible > etat.x and 1 or 3)
      else orienter(cible > etat.z and 0 or 2) end
      ok, err = avancer()
    end
    if not ok then return false, err end
  end
  return true
end

-- Va a (x, y, z). En montant : vertical puis x puis z (sortie par l'avant
-- de la base). En descendant : z puis x puis vertical. Ces chemins passent
-- par des zones deja creusees.
local function allerA(x, y, z)
  local ordre
  if y >= etat.y then ordre = { { "y", y }, { "x", x }, { "z", z } }
  else ordre = { { "z", z }, { "x", x }, { "y", y } } end
  for _, e in ipairs(ordre) do
    local ok, err = allerAxe(e[1], e[2])
    if not ok then return false, err end
  end
  return true
end

-- ---------------------------------------------------------------------
-- Plan de la carriere : une suite d'etapes numerotees.
-- Chaque couche est centree sur y = -1, -4, -7... et la tortue y creuse
-- le bloc du dessus et celui du dessous.
-- ---------------------------------------------------------------------
local function nbCouches()
  return math.ceil(etat.profondeur / 3)
end

local function nbEtapes()
  return nbCouches() * etat.largeur * etat.longueur
end

local function etapeVersPosition(i)
  local parCouche = etat.largeur * etat.longueur
  local k = math.floor((i - 1) / parCouche)
  local j = (i - 1) % parCouche
  local rangee = math.floor(j / etat.longueur)
  local col = j % etat.longueur
  local z = (rangee % 2 == 0) and (col + 1) or (etat.longueur - col)
  return rangee, -1 - 3 * k, z
end

-- ---------------------------------------------------------------------
-- Base : depot, plein, attente si besoin
-- ---------------------------------------------------------------------
local function deposer()
  if installerPoubelle() then
    -- dans la poubelle ; si elle refuse (filtre), devant, vers la carriere
    jeterInutiles(function(n)
      if turtle.dropDown(n) then return true end
      orienter(0)
      return turtle.drop(n)
    end)
  end
  orienter(0)     -- face a la carriere : surtout pas dans le coffre du haut
  jeterInutiles(turtle.drop)
  orienter(2)     -- coffre derriere
  local garde = {}
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and not estPoubelle(d.name) then
      local max = GARDER[d.name] or 0
      local deja = garde[d.name] or 0
      local aDeposer = math.max(0, d.count - math.max(0, max - deja))
      garde[d.name] = deja + (d.count - aDeposer)
      if aDeposer > 0 then
        turtle.select(slot)
        while not turtle.drop(aDeposer) do
          journal("Coffre de depot plein ou absent, j'attends...")
          sleep(30)
        end
      end
    end
  end
  turtle.select(1)
  compacter()
end

local function refaireLePleinBase(besoin)
  if carburantIllimite() then return end
  local cible = math.min(math.max(CIBLE_CARBURANT, besoin), turtle.getFuelLimit())
  local slotVide = nil
  for slot = 1, 16 do
    if turtle.getItemCount(slot) == 0 then slotVide = slot; break end
  end
  while turtle.getFuelLevel() < cible and slotVide do
    turtle.select(slotVide)
    if not turtle.suckUp() then
      if turtle.getFuelLevel() >= besoin then break end
      journal(("Carburant %d / %d requis. Mets du charbon dans le coffre du haut.")
        :format(turtle.getFuelLevel(), besoin))
      sleep(30)
    elseif turtle.refuel(0) then
      while turtle.getFuelLevel() < cible and turtle.getItemCount(slotVide) > 0 do
        turtle.refuel(1)
      end
      if turtle.getItemCount(slotVide) > 0 then turtle.dropUp() end
    else
      turtle.dropUp()   -- pas du carburant : on le remet
      if turtle.getFuelLevel() >= besoin then break end
      journal("Le coffre du haut contient autre chose que du carburant.")
      sleep(30)
    end
  end
  turtle.select(1)
end

local function voyageALaBase()
  etat.mode = "retour"
  sauver()
  journal("Retour a la base")
  local ok, err = allerA(0, 0, 0)
  if not ok then return false, err end
  deposer()
  local prochaine = math.min(etat.etape + 1, nbEtapes())
  local x, y, z = etapeVersPosition(prochaine)
  local besoin = 2 * (math.abs(x) + math.abs(y) + math.abs(z)) + MARGE_CARBURANT
  if etat.etape < nbEtapes() then refaireLePleinBase(besoin) end
  etat.mode = "minage"
  sauver()
  return true
end

-- ---------------------------------------------------------------------
-- Boucle principale
-- ---------------------------------------------------------------------
local function doitRentrer(x, y, z)
  -- On ne jette que quand la place manque : les inutiles partent alors en
  -- piles pleines, ce qui cree beaucoup moins d'items au sol (moins de lag).
  if slotsLibres() < SEUIL_JETER then
    compacter()
    -- Avec une poubelle a la base, on garde les dechets jusqu'au retour.
    if not etat.poubelle or JETER_EN_CHANTIER then jeterInutiles() end
  end
  if slotsLibres() < SLOTS_LIBRES_MIN then return true end
  if carburantIllimite() then return false end
  local besoin = math.abs(etat.x - x) + math.abs(etat.y - y) + math.abs(etat.z - z)
    + math.abs(x) + math.abs(y) + math.abs(z) + MARGE_CARBURANT
  if turtle.getFuelLevel() < besoin then
    refaireLePleinInventaire(besoin + 500)
  end
  return turtle.getFuelLevel() < besoin
end

local function creuserCellule()
  -- la couche couvre y+1 a y-1, sans depasser la surface ni la profondeur
  if etat.y + 1 <= 0 then creuserHaut() end
  if etat.y - 1 >= -etat.profondeur then
    if not creuserBas() then journal("Roche-mere sous moi") end
  end
end

local function terminer(message)
  journal(message)
  local ok, err = allerA(0, 0, 0)
  if ok then
    deposer()
    orienter(0)
    fs.delete(FICHIER_ETAT)
    print("Chantier termine. Etat efface.")
  else
    print("Impossible de rentrer : " .. tostring(err))
    print("L'etat est garde ; corrige puis tape « pionniere reprendre ».")
  end
end

local function miner()
  if etat.mode == "retour" then
    local ok, err = voyageALaBase()
    if not ok then return terminer("Retour impossible : " .. err) end
  end
  while etat.etape < nbEtapes() do
    local i = etat.etape + 1
    local x, y, z = etapeVersPosition(i)
    if doitRentrer(x, y, z) then
      local ok, err = voyageALaBase()
      if not ok then
        print("Bloquee en rentrant : " .. err)
        return
      end
    end
    local ok, err = allerA(x, y, z)
    if not ok then
      if err == "roche-mere" then
        return terminer("Roche-mere atteinte : le chantier s'arrete ici.")
      end
      return terminer("Arret du chantier (" .. err .. ")")
    end
    creuserCellule()
    etat.etape = i
    sauver()
    if i % 50 == 0 then
      journal(("Etape %d / %d, carburant %s"):format(i, nbEtapes(), tostring(turtle.getFuelLevel())))
    end
  end
  terminer("Carriere terminee !")
end

-- ---------------------------------------------------------------------
-- Demarrage
-- ---------------------------------------------------------------------
local function installerStartup()
  if fs.exists("startup.lua") then return end
  local f = fs.open("startup.lua", "w")
  f.write([[
-- Reprend le chantier de la tortue pionniere apres un redemarrage
if fs.exists("etat_pionniere") or fs.exists("etat_pionniere.tmp") then
  print("Reprise du chantier dans 3 s (Ctrl+T pour annuler)...")
  sleep(3)
  shell.run("pionniere", "reprendre")
end
]])
  f.close()
end

-- Verifie que la tortue porte une pioche (Mining Turtle).
local function aUnePioche()
  if not turtle.getEquippedLeft then return true end   -- vieille version : on suppose
  for _, f in ipairs({ turtle.getEquippedLeft, turtle.getEquippedRight }) do
    local ok, item = pcall(f)
    if ok and item and item.name and item.name:find("pickaxe") then return true end
  end
  return false
end

local args = { ... }

if args[1] == "annuler" then
  fs.delete(FICHIER_ETAT); fs.delete(FICHIER_ETAT .. ".tmp")
  print("Chantier oublie.")
  return
end

if args[1] == "reprendre" then
  etat = charger()
  if not etat then print("Aucun chantier en cours.") return end
  verifierMouvementInterrompu()
  journal(("Reprise a l'etape %d / %d"):format(etat.etape, nbEtapes()))
  miner()
  return
end

local largeur, longueur, profondeur = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
if not (largeur and longueur and profondeur) or largeur < 1 or longueur < 1 or profondeur < 1 then
  print("Usage : pionniere <largeur> <longueur> <profondeur>")
  print("        pionniere reprendre | annuler")
  return
end
if not aUnePioche() then
  print("Il me faut une pioche ! Utilise une Mining Turtle,")
  print("ou fabrique une tortue avec une pioche en diamant.")
  return
end
if charger() then
  print("Un chantier est deja en cours.")
  print("Tape « pionniere reprendre » ou « pionniere annuler ».")
  return
end

etat = {
  x = 0, y = 0, z = 0, dir = 0,
  largeur = math.floor(largeur), longueur = math.floor(longueur),
  profondeur = math.floor(profondeur),
  etape = 0, mode = "minage",
}
sauver()
installerStartup()
if installerPoubelle() then
  print("Poubelle sous la base : les dechets iront dedans.")
else
  print("Pas de poubelle sous la base : les dechets seront jetes au sol.")
end
journal(("Nouveau chantier %dx%dx%d, %d etapes, carburant %s")
  :format(etat.largeur, etat.longueur, etat.profondeur, nbEtapes(), tostring(turtle.getFuelLevel())))
miner()
