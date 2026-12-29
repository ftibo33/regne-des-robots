-- =====================================================================
--  pionniere.lua : tortue pionniere (carriere, atelier, sabliere)
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Creuse une carriere rectangulaire devant la tortue, 3 couches a la fois,
--  revient deposer ses ressources, se ravitaille, jette les blocs inutiles
--  et reprend toute seule apres un redemarrage (fichier d'etat sur disque).
--  Brique 2 : avec un coffre « a cuire » a DROITE de la base, elle fabrique
--  des fours avec sa cobblestone, les pose a GAUCHE de la base et y cuit
--  minerais, sable et buches a chaque passage a la base.
--
--  Installation au point de depart (la « base ») :
--      [coffre de carburant]      <- au-dessus de la tortue (facultatif)
--      [coffre]  [TORTUE] -> la carriere commence devant elle
--         ^ derriere la tortue : coffre de depot
--      [F][F][F][F] [ ] [TORTUE] [coffre a cuire]   (vue de dessus,
--       fours        passage       a droite)          meme couche)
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
--      pionniere journal [n]                         dernieres lignes du journal
--      pionniere jalons                              grandes etapes datees
--      pionniere atelier                             fours + cuisson seule
--      pionniere sable [oublier]                     recolte de sable seule
--                     (oublier : revisite aussi les colonnes deja vides)
--      pionniere colonie                             comme base, sur n'importe
--                                                    quel terrain (voir « Colonie »)
--      pionniere cannes                              sortie Sugar Cane seule
--      pionniere cuivre                              essai du Copper Generator
--      pionniere creuset                             Porcelain Crucible et
--                                                    une Obsidian de plus
--      pionniere central                             fabrique et pose
--                                                    l'ordinateur central
--      pionniere tortue [role]                       fabrique une Mining
--                                                    Turtle (role fermiere
--                                                    par defaut) et la pose
--                                                    derriere le lecteur
--  Brique 3 : quand le stock de sable baisse, elle va en recolter a la
--  surface autour de la base (voir « Sabliere »).
--  Brique 4 : elle fabrique l'ordinateur central, le pose derriere le
--  coffre de depot et lui donne ses programmes (voir « Central »).
--  Brique 5 : usine a tortues (voir « Usine a tortues »).
-- =====================================================================

-- Constantes internes (noms d'items, recettes, fichiers...) regroupees dans
-- une table : CC:Tweaked refuse un programme de plus de 200 variables
-- locales au niveau principal. Les reglages restent des locales ci-dessous.
local K = {}

-- ---------------------------------------------------------------------
-- Reglages (modifiables)
-- ---------------------------------------------------------------------
local FICHIER_ETAT = "etat_pionniere"
local MARGE_CARBURANT = 50      -- reserve gardee en plus du trajet de retour
local CIBLE_CARBURANT = 2000    -- niveau vise quand on fait le plein a la base
                                -- (25 charbons : le reste va aux fours ; un
                                -- trajet plus long prend toujours ce qu'il faut)
-- Charbon laisse aux fours dans le coffre du haut : au-dela de ce qu'il lui
-- faut vraiment pour son trajet, la tortue n'y touche pas (32 charbons =
-- 256 items cuits, de quoi refaire du charbon de bois avec ses buches).
local RESERVE_FOURS = 32
local PAROIS = true             -- regarde aussi les parois du haut et du bas des galeries
                                -- (4 pas de carburant de plus par case ; voir K.parois)
-- Purges du depot (terre et lapis au-dela de 64, batons brules, surplus de
-- sable et de quartz jetes) : suspendues le 23 dec. (decision de Frank).
-- true : les purges reprennent. Voir K.purgesActives.
local PURGES = false            -- true : les purges reprennent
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
  -- cuivre : jete jusqu'au 23 dec. (decision de Frank, 20 dec.) ; garde pour
  -- Mekanism (alliages, generateur). Le minerai n'est suivi que s'il manque
  -- (K.estMinerai) ; le brut est garde et cuit (K.estCuivre, K.LIMITES).
  -- vegetation ramassee en surface (recolte de sable). Les pousses
  -- d'arbre (saplings) sont gardees. Pommes et graines de ble sont jetees
  -- (decision de Frank, 22 dec.) ; jamais les graines Ender Tendril, dont le
  -- nom est different.
  ["minecraft:apple"] = true, ["minecraft:wheat_seeds"] = true,
  ["minecraft:dandelion"] = true, ["minecraft:poppy"] = true,
  ["minecraft:blue_orchid"] = true, ["minecraft:allium"] = true,
  ["minecraft:azure_bluet"] = true, ["minecraft:red_tulip"] = true,
  ["minecraft:orange_tulip"] = true, ["minecraft:white_tulip"] = true,
  ["minecraft:pink_tulip"] = true, ["minecraft:oxeye_daisy"] = true,
  ["minecraft:cornflower"] = true, ["minecraft:lily_of_the_valley"] = true,
  ["minecraft:sunflower"] = true, ["minecraft:lilac"] = true,
  ["minecraft:rose_bush"] = true, ["minecraft:peony"] = true,
  ["minecraft:short_grass"] = true, ["minecraft:tall_grass"] = true,
  ["minecraft:fern"] = true, ["minecraft:large_fern"] = true,
  ["minecraft:dead_bush"] = true,
  -- blocs souterrains inutiles aux tortues (decision de Frank, 21 dec.)
  ["minecraft:basalt"] = true, ["minecraft:smooth_basalt"] = true,
  ["minecraft:amethyst_block"] = true, ["minecraft:budding_amethyst"] = true,
  ["minecraft:amethyst_cluster"] = true, ["minecraft:amethyst_shard"] = true,
  ["minecraft:small_amethyst_bud"] = true, ["minecraft:medium_amethyst_bud"] = true,
  ["minecraft:large_amethyst_bud"] = true, ["minecraft:tinted_glass"] = true,
  ["minecraft:moss_block"] = true, ["minecraft:moss_carpet"] = true,
  ["minecraft:glow_lichen"] = true, ["minecraft:hanging_roots"] = true,
  ["minecraft:rooted_dirt"] = true, ["minecraft:cobweb"] = true,
}
-- Plafond d'osmium (minerai brut, lingots, blocs : en items) au depot ;
-- au-dela, le surplus va a la poubelle.
K.LIMITE_OSMIUM = 256
K.LIMITE_CUIVRE = 128           -- cuivre (brut + lingots) au depot
K.CUIVRE_VOULU = 32             -- sous ce stock, la tortue creuse aussi le minerai de cuivre
K.CUIVRE_ARRET = 64
-- Lingots d'osmium voulus : au-dela, le brut n'est plus cuit (il reste au
-- depot en brut) pour ne pas brûler du charbon pour rien.
K.LIMITE_LINGOTS = 128
K.LINGOT_OSMIUM = "mekanism:ingot_osmium"
K.BRUT_OSMIUM = "mekanism:raw_osmium"
K.LINGOT_DU_BRUT = { [K.BRUT_OSMIUM] = K.LINGOT_OSMIUM,
  ["minecraft:raw_copper"] = "minecraft:copper_ingot",
  ["mekanism:dust_steel"] = "mekanism:ingot_steel",
  ["mekanism:dust_osmium"] = K.LINGOT_OSMIUM,
  ["mekanism:dust_copper"] = "minecraft:copper_ingot" }
-- Mods dont TOUS les items sont jetes (pour l'instant : Mekanism, osmium
-- excepte : voir K.estOsmium)
local JETER_MODS = { ["mekanism"] = true }

-- ---------------------------------------------------------------------
-- Atelier (brique 2). Il s'active tout seul s'il y a un coffre « a cuire »
-- a DROITE de la base. Les fours sont poses a GAUCHE, sur la couche de la
-- tortue : x = -2, -3, ... (x = -1 reste libre comme passage).
-- ---------------------------------------------------------------------
local NB_FOURS = 4              -- 8 cobblestone par four (max 8 fours)
local ATTENTE_ATELIER = 30      -- secondes entre deux passages (pionniere atelier)
-- Ce qui est cuit (nom exact -> true). Les buches sont gerees a part.
local CUIRE = {
  ["minecraft:raw_iron"] = true, ["minecraft:raw_gold"] = true,
  ["minecraft:sand"] = true, ["minecraft:red_sand"] = true,
  ["minecraft:redstone_block"] = true,   -- -> poudre de blaze (mod Enriching Blaze Powder)
  ["mekanism:raw_osmium"] = true,        -- -> lingot d'osmium (plafond : K.LIMITE_LINGOTS)
  ["minecraft:raw_copper"] = true,       -- -> lingot de cuivre (plafond : K.LIMITE_LINGOTS)
  ["mekanism:dust_steel"] = true,        -- -> lingot d'acier (plafond : K.LIMITE_LINGOTS)
  -- poudres de l'Enrichment Chamber (3 bruts -> 4 poudres) -> lingots
  ["mekanism:dust_iron"] = true, ["mekanism:dust_gold"] = true,
  ["mekanism:dust_osmium"] = true, ["mekanism:dust_copper"] = true,
  ["exdeorum:unfired_porcelain_crucible"] = true,   -- -> Porcelain Crucible (voir K.creuset)
}
-- Bruts que l'Enrichment Chamber enrichit (une fois posee, ils ne vont plus
-- aux fours en brut : 3 bruts donnent 4 poudres, cuites comme le brut).
K.BRUTS_CHAMBRE = { "mekanism:raw_osmium", "minecraft:raw_copper", "minecraft:raw_iron", "minecraft:raw_gold" }
K.POUDRE_DU_BRUT = { ["mekanism:raw_osmium"] = "mekanism:dust_osmium", ["minecraft:raw_copper"] = "mekanism:dust_copper",
  ["minecraft:raw_iron"] = "mekanism:dust_iron", ["minecraft:raw_gold"] = "mekanism:dust_gold" }
-- Plafond de sable stocke (coffre de depot + coffre a cuire). Au-dela,
-- le sable trouve va a la poubelle : une base sur une plage en trouve
-- beaucoup trop.
local LIMITE_SABLE = 256
-- Plafond de verre au depot : au-dela, le sable n'est plus cuit et reste
-- en sable au depot (sable du coffre a cuire compris dans le calcul).
local LIMITE_VERRE = 128
local CUIRE_BUCHES = true       -- buches -> charbon de bois
local BUCHES_A_GARDER = 16      -- buches laissees dans le coffre de depot
                                -- (planches, coffres, etablis plus tard)
-- Combustibles des fours, avec le nombre d'items cuits par unite.
-- En plus de cette liste, tout item dont le nom contient « coal » ou
-- « charcoal » compte (blocs de charbon de bois de Mekanism, etc.) :
-- 80 items par bloc (nom avec « block »), 8 sinon.
-- Le charbon trouve (et le charbon de bois produit) va dans le coffre
-- carburant au-dessus de la base : tortue et fours s'y servent.
local COMBUSTIBLE = {
  ["minecraft:coal"] = 8, ["minecraft:charcoal"] = 8,
  ["minecraft:coal_block"] = 80,
}

-- Items cuits par unite de ce combustible, ou nil si ce n'en est pas un.
local function valeurFour(nom)
  if COMBUSTIBLE[nom] then return COMBUSTIBLE[nom] end
  local court = nom:match(":(.+)$") or nom
  if court:find("ore") then return nil end           -- minerai de charbon
  if court:find("coal") then                         -- coal, charcoal...
    return court:find("block") and 80 or 8
  end
  return nil
end
local function estCombustible(nom) return valeurFour(nom) ~= nil end

-- ---------------------------------------------------------------------
-- Sabliere (brique 3) : recolte du sable de surface autour de la base,
-- quand le stock baisse. Detail plus bas, section « Sabliere ».
-- ---------------------------------------------------------------------
local RECOLTE_SABLE = true      -- false : jamais de recolte automatique
local SABLE_MIN = 192           -- sort recolter sous ce stock (sable + verre)
                                -- et remplit jusqu'a LIMITE_SABLE
local RAYON_SABLE = 24          -- distance max a la base (en blocs, carre)
local PROFONDEUR_SABLE = 3      -- blocs de sable creuses par colonne, au plus
local DESCENTE_MAX = 3          -- blocs d'air (ou d'herbe) descendus pour
                                -- trouver le sol, depuis la couche y = 1
local SABLE_SOUS_EAU = false    -- true : creuse aussi le sable sous l'eau
local CARBURANT_SABLE = 1000    -- carburant vise avant chaque sortie

-- ---------------------------------------------------------------------
-- Ordinateur central (brique 4). Detail plus bas, section « Central ».
-- ---------------------------------------------------------------------
local CENTRAL = true            -- false : ne fabrique pas l'ordinateur central
local CENTRAL_MODEM = true      -- false : pas de modem sans fil sur le central
local CENTRAL_ENDER = true      -- false : le central garde son modem normal (pas de
                                -- modem Ender : 8 lingots d'or + 1 oeil de l'Ender)
local PIERRE_VOULUE = 32        -- stone gardee au depot (cobblestone cuite) :
                                -- ordinateurs, lecteurs, modems...
local PUITS_MAX = 48            -- sans cobblestone, elle en mine dans un puits
                                -- devant la base, jusqu'a cette profondeur

-- Items que la tortue garde sur elle au lieu de les deposer.
-- Le nombre est le maximum garde ; au-dela, le surplus suit la regle normale.
local GARDER = {
  ["minecraft:cobblestone"] = 64,   -- une pile pour construire plus tard
  ["minecraft:shears"] = 1,         -- sa paire pour la tonte (K.prendreShears)
  ["minecraft:bucket"] = 1,         -- pour recolter la lave
  ["minecraft:cobbled_deepslate"] = 1, -- mineuse : sa demande de controleur de chunks (K.MARQUEUR_CONTROLEUR)
  ["minecraft:lava_bucket"] = 16,   -- carburant de secours
  ["minecraft:furnace"] = NB_FOURS, -- fours fabriques, pas encore poses
  ["minecraft:crafting_table"] = 1, -- etabli, s'il n'est pas encore equipe
  ["computercraft:computer_normal"] = 1, -- ordinateur central, pas encore pose
  ["computercraft:disk_drive"] = 1, -- son lecteur de disquette
  ["computercraft:disk"] = 1,       -- disquette d'installation du central
  ["computercraft:wireless_modem_normal"] = 1, -- modem du central, pas encore pose
  ["minecraft:ender_pearl"] = 1,    -- pour le modem du central
  ["advancedperipherals:chunk_controller"] = 1, -- Chunky Turtle, pendant l'etabli
  ["advancedperipherals:geo_scanner"] = 1,      -- Geo Scanner de la mineuse (voir K.SCANNER)
  ["chickenchunks:chunk_loader"] = 1,           -- Chunk Loader de la base, pas encore pose
  ["mekanism:metallurgic_infuser"] = 1,         -- machines Mekanism, pas encore posees
  ["mekanismgenerators:heat_generator"] = 1,
  ["mekanism:basic_fluid_tank"] = 1,            -- reserve de lave, pas encore posee
  -- (les coffres Ender ne sont plus gardes : la pionniere les depose au depot,
  -- et les y reprend a la naissance de la mineuse ; voir K.sortirCoffreEnder)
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
  -- Point sur pour une mise a jour a distance (ordre « maj » du central) :
  -- l'etat vient d'etre ecrit, comme apres n'importe quel redemarrage.
  if K.majSiPrete then K.majSiPrete() end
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

-- Liaison avec le central (radio.lua, installe par maj). Sans le fichier,
-- ou sans modem, tout continue sans rien envoyer.
local function chargerRadio()
  local vide = { etat = function() return false end, equiper = function() return false end,
    ouvrir = function() return false end, actif = function() return false end }
  if not fs.exists("/radio.lua") then return vide end
  local f = fs.open("/radio.lua", "r")
  local texte = f.readAll()
  f.close()
  local fn = load(texte, "@radio.lua", "t", _ENV)
  if not fn then return vide end
  local ok, r = pcall(fn)
  if ok and type(r) == "table" then return r end
  return vide
end
local radio = chargerRadio()
function K.majSiPrete()
  if radio.redemarrerSiMaj then radio.redemarrerSiMaj() end
end
-- La tortue equipe son modem (a la place de l'etabli) seulement quand le
-- central a le sien : avant, un modem porte est pour le central.
local radioPermise = false
local function remettreModem()
  if radio.restaurer then radio.restaurer() end   -- Chunky Turtle : d'abord
  if radioPermise then radio.equiper() end
end

-- Etat envoye au central (au plus toutes les 30 s, sauf force).
local function signaler(message, force)
  if not etat then return end
  local mode = etat.mode or etat.type
  -- galeries : le reseau (haut ou profond) s'affiche avec le mode au central
  if etat.plan == "galeries" and etat.niveau then
    mode = tostring(mode) .. " " .. (etat.reseau or "profond")
  end
  -- mineuse nomade : le central voit ou elle est (hub = nombre de troncs finis)
  -- et ce qu'elle fait (echange avec le coffre Ender, attente de charbon...)
  if etat.nomade then
    mode = "nomade" .. ((etat.hub or 0) > 0 and (" h" .. etat.hub) or "")
      .. " " .. (etat.reseau or "profond")
    if etat.echange then mode = mode .. " coffre:" .. tostring(etat.echange) end
    if etat.transit then mode = mode .. " transit" end
  end
  radio.etat({ role = etat.role or "pionniere", x = etat.x, y = etat.y, z = etat.z, dir = etat.dir,
    mode = mode, message = message }, force)
end

-- Journal sur disque (fichier « journal », a lire avec `pionniere journal`).
-- Une ligne par message, avec l'heure reelle et le jour du jeu. Borne en
-- taille : au-dela de JOURNAL_MAX octets, le fichier devient « journal.old »
-- (l'ancien .old est ecrase) : au plus ~2 x JOURNAL_MAX sur le disque. Un
-- message repete identique n'est ecrit que a sa 1re, 2e, 10e, 100e... fois
-- (« repete N fois »), pour qu'une boucle ne remplisse pas le disque.
K.JOURNAL_FICHIER = "journal"
K.JOURNAL_MAX = 24000
K.journalDernier, K.journalRepetes = nil, 0

function K.journalEcrire(ligne)
  pcall(function()
    if fs.exists(K.JOURNAL_FICHIER) and fs.getSize(K.JOURNAL_FICHIER) > K.JOURNAL_MAX then
      if fs.exists(K.JOURNAL_FICHIER .. ".old") then fs.delete(K.JOURNAL_FICHIER .. ".old") end
      fs.move(K.JOURNAL_FICHIER, K.JOURNAL_FICHIER .. ".old")
    end
    local f = fs.open(K.JOURNAL_FICHIER, "a")
    if f then f.writeLine(ligne); f.close() end
  end)
end

local function journal(...)
  local msg = table.concat({ ... }, " ")
  local pos = ("[%d,%d,%d]"):format(etat and etat.x or 0, etat and etat.y or 0,
    etat and etat.z or 0)
  print(pos .. " " .. msg)
  signaler(msg)
  if msg == K.journalDernier then
    K.journalRepetes = K.journalRepetes + 1
    local n = K.journalRepetes
    -- puissances de 10 seulement
    local p = 1
    while p < n do p = p * 10 end
    if p ~= n then return end
    msg = ("(repete %d fois) %s"):format(n + 1, msg)
  else
    K.journalDernier, K.journalRepetes = msg, 0
  end
  local ok, heure = pcall(os.date, "%d/%m %H:%M:%S")
  K.journalEcrire(("%s j%d %s %s"):format(ok and heure or "?", os.day(), pos, msg))
end

-- Jalons : les grandes etapes, une ligne datee la premiere fois seulement,
-- dans un fichier que la rotation du journal n'efface pas (radio.lua, R.jalon).
function K.jalon(texte, detail)
  if radio.jalon then radio.jalon(texte, detail) end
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
-- Ne brule QUE le charbon (et assimiles) et les seaux de lave : un etabli,
-- des buches, des planches ou des coffres brulent aussi dans une tortue,
-- et l'etabli du kit a ete perdu ainsi (20 dec.).
local function refaireLePleinInventaire(cible)
  if carburantIllimite() then return true end
  for slot = 1, 16 do
    if turtle.getFuelLevel() >= cible then break end
    local d = turtle.getItemDetail(slot)
    if d and (estCombustible(d.name) or d.name == "minecraft:lava_bucket") then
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
-- Osmium de Mekanism (minerai, brut, lingot, bloc...) : garde, c'est la base
-- des machines du tier 1. Les autres items Mekanism restent jetes.
function K.estOsmium(nom)
  return nom:match("^mekanism:") ~= nil and nom:find("osmium", 1, true) ~= nil
end

-- Produits Mekanism du tier 1 que la base fabrique et garde (alliage, circuit,
-- fer enrichi, acier, boitier, machines, cables) ; le reste de Mekanism est jete.
K.MEK_GARDES = {
  ["mekanism:alloy_infused"] = true, ["mekanism:basic_control_circuit"] = true,
  ["mekanism:enriched_iron"] = true, ["mekanism:dust_steel"] = true,
  ["mekanism:ingot_steel"] = true, ["mekanism:steel_casing"] = true,
  ["mekanism:dust_iron"] = true, ["mekanism:dust_gold"] = true, ["mekanism:dust_copper"] = true,
  ["mekanism:metallurgic_infuser"] = true, ["mekanism:enrichment_chamber"] = true,
  ["mekanismgenerators:heat_generator"] = true, ["mekanism:basic_universal_cable"] = true,
  ["generatorgalore:copper_generator"] = true,
  ["mekanismgenerators:solar_generator"] = true, ["mekanismgenerators:solar_panel"] = true,
  ["mekanism:energy_tablet"] = true,
}

-- Cuivre (brut et lingot) : garde pour les alliages et le generateur a chaleur.
function K.estCuivre(nom)
  return nom == "minecraft:raw_copper" or nom == "minecraft:copper_ingot"
end

local function estAJeter(nom)
  if JETER[nom] then return true end
  if estCombustible(nom) then return false end   -- jamais le charbon
  if K.estOsmium(nom) or K.estCuivre(nom) or K.MEK_GARDES[nom] then return false end   -- ni l'osmium, le cuivre, ni le tier 1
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
K.INSPECTER = { avant = turtle.inspect, haut = turtle.inspectUp, bas = turtle.inspectDown }
K.PLACER = { avant = turtle.place, haut = turtle.placeUp, bas = turtle.placeDown }

local function recolterLave(sens)
  local ok, bloc = K.INSPECTER[sens]()
  if not (ok and bloc.name == "minecraft:lava" and bloc.state and bloc.state.level == 0) then
    return
  end
  local seau = trouverItem("minecraft:bucket")
  if not seau then return end
  turtle.select(seau)
  if K.PLACER[sens]() then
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
  local ok, bloc = K.INSPECTER[sens]()
  return ok and (bloc.name == "minecraft:bedrock" or bloc.name == "minecraft:barrier")
end

-- Creuse dans un sens jusqu'a ce que la place soit libre.
-- Renvoie false et la raison (en clair) si c'est impossible.
K.CREUSER = { avant = turtle.dig, haut = turtle.digUp, bas = turtle.digDown }
K.DETECTER = { avant = turtle.detect, haut = turtle.detectUp, bas = turtle.detectDown }

local function creuser(sens)
  -- jamais une autre tortue (ni une machine CC:Tweaked) : elle passera
  local vu, bloc = K.INSPECTER[sens]()
  if vu and bloc.name:find("^computercraft:") then sleep(1) return true end
  recolterLave(sens)
  -- minerai sous la pioche : la galerie n'est pas sterile (voir K.ETAPES_STERILE)
  if vu and K.estMinerai and K.estMinerai(bloc.name) then etat.sansMinerai = 0 end
  local n = 0
  while K.DETECTER[sens]() do
    if sens == "avant" and n == 0 then
      etat.creuses = (etat.creuses or 0) + 1       -- sauve : survit a un redemarrage
      sauver()
    end
    if estIndestructible(sens) then return false, "roche-mere" end
    local ok, raison = K.CREUSER[sens]()
    if not ok and K.DETECTER[sens]() then
      -- vraie impossibilite (pas d'outil, zone protegee...) : inutile d'insister
      return false, "creusage refuse : " .. tostring(raison)
    end
    n = n + 1
    if n > ESSAIS_MAX then return false, "le bloc revient sans cesse" end
    if sens ~= "bas" and K.DETECTER[sens]() then sleep(0.4) end  -- gravier / sable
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
K.DX = { [0] = 0, 1, 0, -1 }
K.DZ = { [0] = 1, 0, -1, 0 }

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

-- Ferme des perles de la fermiere, derriere la base (lianes en x = 0 et 2,
-- z = -6 a -12, sous des cobblestones en y = 17). `etat.fermeSurface` est pose
-- a la naissance de la fermiere : avant, rien n'y est a proteger.
K.FERME = { x1 = 0, x2 = 2, z1 = -12, z2 = -6, haut = 17 }   -- haut : HAUTEUR de fermiere.lua

-- Bande jamais visee par les sorties (une case de marge, et tout ce qui est
-- derriere : on n'y va pas en traversant la ferme).
function K.dansFerme(x, z)
  return x >= K.FERME.x1 - 1 and x <= K.FERME.x2 + 1 and z <= K.FERME.z2 + 1
end

K.CHARGEUR = "chickenchunks:chunk_loader"
K.CHARGEUR_X, K.CHARGEUR_Z = 6, -7

-- Cases de la base que la tortue ne doit jamais creuser en se deplacant :
-- coffres, poubelle, emplacements des fours, ordinateur central et lecteur.
local function estProtege(x, y, z)
  if etat.sansBase then return false end                       -- mineuse nomade : pas de base
  if x == 0 and y == 0 and (z == 1 or z == 2) and etat.surface then
    -- coffres de passage devant la base (K.passerAuxDrawers)
    local p = etat.surface.drawers
    return p == "vider" or p == "echange" or p == "moitie" or p == "relier" or p == "remplir"
  end
  if x == 0 and y == 0 and z <= -1 and z >= -5 then return true end  -- depot, central, berceau, jumeau
  if etat.chargeur and x == K.CHARGEUR_X and y == -1 and z == K.CHARGEUR_Z then return true end
  if x == -1 and y == 0 and z == -2 then return true end      -- modem du central
  local st = etat.stock
  if st and (st.n or 0) > 0 and z == K.STOCK_Z and y >= 0 and x <= -2 and x >= K.STOCK_X[#K.STOCK_X]
      and y * #K.STOCK_X + (-x - 2) < st.n then
    return true                                               -- Drawers deja poses
  end
  if K.caseMachine(x, y, z) then return true end                 -- machines Mekanism
  if K.caseEnclos(x, y, z) then return true end                  -- enclos du mouton
  if K.caseCreuset(x, y, z) then return true end                 -- Porcelain Crucible et Composter
  if etat.fermeSurface and y >= 0 and y <= K.FERME.haut and x >= K.FERME.x1 and x <= K.FERME.x2
      and z >= K.FERME.z1 and z <= K.FERME.z2 then
    return true                                               -- ferme des perles
  end
  if z ~= 0 then return false end
  if x == 0 and (y == 1 or y == -1) then return true end      -- carburant, poubelle
  if x == 1 and y == 0 then return true end                   -- coffre a cuire
  return y == 0 and x <= -2 and x >= -1 - NB_FOURS            -- fours
end

local function pas(sens, dx, dy, dz)
  if estProtege(etat.x + dx, etat.y + dy, etat.z + dz) then
    return false, "case protegee de la base"
  end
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
      signaler()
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

local function avancer() return pas("avant", K.DX[etat.dir], 0, K.DZ[etat.dir]) end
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
  local retour                          -- hauteur a reprendre apres l'enclos du mouton
  while etat[axe] ~= cible do
    local ok, err = true, nil
    if axe == "y" then
      if cible > etat.y then ok, err = monter() else ok, err = descendre() end
    else
      if axe == "x" then orienter(cible > etat.x and 1 or 3)
      else orienter(cible > etat.z and 0 or 2) end
      while ok and K.caseEnclos(etat.x + K.DX[etat.dir], etat.y, etat.z + K.DZ[etat.dir]) do
        retour = retour or etat.y       -- passe par-dessus
        ok, err = monter()
      end
      if ok then ok, err = avancer() end
      if ok and retour and not K.surEnclos(etat.x, etat.z) then
        ok, err = allerAxe("y", retour)
        retour = nil
      end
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

-- Galeries (voir « Galeries » plus bas) : une etape = une case du tunnel
-- principal ou d'une branche. Par noeud (tous les 3 blocs de tunnel) :
-- 3 cases de tunnel, puis la branche de droite, puis celle de gauche.
local function etapesParNoeud() return 3 + 2 * etat.branche end

-- Les galeries partent du meme puits dans QUATRE directions (« bras ») :
-- 1 = avant (+z), 2 = droite (+x), 3 = arriere (-z), 4 = gauche (-x). Les
-- bras 2 a 4 commencent par un tronc nu de K.decalage cases (sans branches),
-- pour que leurs branches ne croisent jamais celles des bras voisins.
-- etat.bras = bras actif, etat.tour = numero du tour (voir K.prochainBras).
local function nbEtapes()
  if etat.plan == "galeries" then
    return K.etapesBras(etat.bras or 1, etat.tunnel)
  end
  return nbCouches() * etat.largeur * etat.longueur
end

-- Cases de tunnel nu avant les premieres branches (0 pour le bras 1).
function K.decalage(bras)
  if (bras or 1) == 1 then return 0 end
  return 3 * math.ceil(((etat.branche or 0) + 3) / 3)
end

-- Nombre d'etapes d'un bras dont le tunnel fait L blocs.
function K.etapesBras(bras, L)
  local dec = K.decalage(bras)
  if L <= dec then return math.max(L, 0) end
  return dec + math.ceil((L - dec) / 3) * etapesParNoeud()
end

-- Case du monde : a = distance au puits le long du bras, l = decalage lateral
-- (branches). Le puits est en (0, *, 1).
function K.caseBras(bras, a, l)
  if bras == 2 then return a, 1 + l end
  if bras == 3 then return l, 1 - a end
  if bras == 4 then return -a, 1 + l end
  return l, 1 + a
end

-- Position de l'etape i, et sa nature : "tunnel", "noeud" (derniere case
-- du tunnel avant les branches) ou "branche" (j = rang dans le noeud).
-- Centre du hub (le puits, ou le croisement des quatre bras) : (0, 1) a la
-- base, ailleurs pour les troncs suivants de la mineuse nomade (K.centreHubN).
function K.centreHub() return etat.hx or 0, etat.hz or 1 end

function K.etapeGalerie(i)
  local bras = etat.bras or 1
  local dec = K.decalage(bras)
  local ox, oz = etat.hx or 0, (etat.hz or 1) - 1
  if i <= dec then
    local x, z = K.caseBras(bras, i, 0)
    return x + ox, etat.niveau, z + oz, "tunnel", 0
  end
  local par = etapesParNoeud()
  local n = math.floor((i - dec - 1) / par)
  local j = (i - dec - 1) % par
  local a = dec + 3 * n + 3
  local x, z
  if j < 3 then
    x, z = K.caseBras(bras, a - 2 + j, 0)
    return x + ox, etat.niveau, z + oz, j == 2 and "noeud" or "tunnel", j
  end
  local l = (j < 3 + etat.branche) and (j - 2) or -(j - 2 - etat.branche)
  x, z = K.caseBras(bras, a, l)
  return x + ox, etat.niveau, z + oz, "branche", j
end

local function etapeVersPosition(i)
  if etat.plan == "galeries" then return K.etapeGalerie(i) end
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

-- Y a-t-il un inventaire (coffre, tonneau...) devant ou au-dessus ?
-- On ne regarde que devant/dessus/dessous : a gauche et a droite, une
-- amelioration equipee (etabli) cache le bloc voisin.
local function inventaire(cote)
  if peripheral.hasType then return peripheral.hasType(cote, "inventory") == true end
  return peripheral.getType(cote) ~= nil
end

-- A la base (0,0,0) : retrouve l'orientation grace aux coffres, sans GPS.
-- Le coffre de depot (derriere la base, dir 2) est le seul inventaire
-- autour de la tortue dont le voisin, en tournant a droite, n'en est pas
-- un : a sa droite se trouve le passage des fours (vide), alors que le
-- coffre a cuire (dir 1) a le depot pour voisin. La tortue fait un tour
-- complet sur elle-meme, revient face a son sens de depart et corrige
-- etat.dir. Renvoie false si la base n'est pas reconnue.
K.FICHIER_BASE = "base"
local function calibrer()
  if etat.x ~= 0 or etat.y ~= 0 or etat.z ~= 0 then return true end
  if etat.surface and etat.surface.drawers == "echange" then return true end   -- plus de depot derriere, un instant
  local vu = {}
  for k = 0, 3 do
    vu[k] = inventaire("front")
    turtle.turnRight()
  end
  local trouve, n = nil, 0
  for k = 0, 3 do
    if vu[k] then n = n + 1 end
    if vu[k] and not vu[(k + 1) % 4] then
      if trouve then return false end      -- deux candidats : on ne touche a rien
      trouve = k
    end
  end
  if not trouve then return false end
  -- Une base qui a eu un coffre a cuire doit en montrer deux : avec un seul
  -- coffre visible, impossible de savoir lequel manque (fichier « base »).
  local avecCuire = vu[(trouve + 3) % 4]
  if avecCuire and not fs.exists(K.FICHIER_BASE) then
    local f = fs.open(K.FICHIER_BASE, "w")
    f.write("coffre a cuire")
    f.close()
  end
  if n == 1 and fs.exists(K.FICHIER_BASE) then return false end
  local dir = (2 - trouve) % 4
  if dir ~= etat.dir then
    journal(("Orientation corrigee (%d -> %d)"):format(etat.dir, dir))
    etat.dir = dir
    sauver()
  end
  return true
end

local function estBuche(nom)
  return nom:match("^minecraft:.+_log$") ~= nil or nom:match("^minecraft:.+_wood$") ~= nil
end

local function estNom(nom) return function(n) return n == nom end end

local function estSable(nom)
  return nom == "minecraft:sand" or nom == "minecraft:red_sand"
end

-- Quartz de l'Overworld (mod Sky's Overworld Quartz 1.2 : le minerai donne
-- des fragments, `overworldquartzore:quartz_fragment`, et la recette est
-- 4 fragments = 1 quartz, sans forme). Verifie dans le jar du mod. Par
-- prudence (autre version du mod), on reconnait aussi tout item hors
-- Minecraft dont le nom contient « quartz » et « fragment ». Sans le mod,
-- rien de tout cela ne se declenche. Plafond du stock au depot :
-- K.LIMITE_QUARTZ quartz (fragments comptes pour un quart).
K.QUARTZ = "minecraft:quartz"
K.LIMITE_QUARTZ = 64
function K.estFragment(nom)
  return nom:find("quartz", 1, true) ~= nil and nom:find("fragment", 1, true) ~= nil
    and nom:match("^minecraft:") == nil
end

local function estACuire(nom)
  if K.POUDRE_DU_BRUT[nom] and K.chambreFaite() then return false end   -- au depot : la chambre les enrichit
  return CUIRE[nom] == true or (CUIRE_BUCHES and estBuche(nom))
end

-- Nombre d'un item dans l'inventaire d'un peripherique (nil si illisible)
local function compterDans(cote, test)
  local ok, contenu = pcall(peripheral.call, cote, "list")
  if not ok or type(contenu) ~= "table" then return nil end
  local n = 0
  for _, it in pairs(contenu) do
    if test(it.name) then n = n + it.count end
  end
  return n
end

local function deposer()
  local purge = K.purgesActives()   -- surplus de sable et de quartz jetes ?
  K.deposerTerre()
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

  -- Charbon trouve ou produit : dans le coffre carburant (tortue et fours)
  if inventaire("top") then
    for slot = 1, 16 do
      local d = turtle.getItemDetail(slot)
      if d and estCombustible(d.name) then
        turtle.select(slot)
        turtle.dropUp()   -- si le coffre est plein, il ira au depot
      end
    end
  end

  -- A cuire : dans le coffre a cuire (a droite), s'il existe. Les buches
  -- vont d'abord au depot tant qu'il en a moins de BUCHES_A_GARDER.
  orienter(2)
  local buches = compterDans("front", estBuche) or BUCHES_A_GARDER
  buches = buches - K.buchesNouveau()       -- nouvelle base : elle en garde plus
  local sable = compterDans("front", estSable) or 0
  local verre = compterDans("front", estNom("minecraft:glass")) or LIMITE_VERRE
  orienter(1)
  local aTampon = inventaire("front")
  if aTampon then
    local enAttente = compterDans("front", estSable) or 0
    if enAttente > 0 and verre + enAttente > LIMITE_VERRE then
      -- trop de sable attend la cuisson (plafond de verre atteint) : on
      -- reprend tout le coffre a cuire ; le sable en trop ira au depot
      -- plus bas, le reste retournera dans le coffre a cuire.
      turtle.select(1)
      while slotsLibres() > 1 and turtle.suck() do end
      enAttente = compterDans("front", estSable) or 0
    end
    sable = sable + enAttente
    verre = verre + enAttente     -- deviendra du verre
  end

  -- Sable au-dela du plafond : a la poubelle (ou devant, sans poubelle)
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and estSable(d.name) then
      local garde = math.min(d.count, math.max(0, LIMITE_SABLE - sable))
      if not purge then garde = d.count end   -- purges suspendues : tout au depot
      sable = sable + garde
      if d.count > garde then
        turtle.select(slot)
        if not (etat.poubelle and turtle.dropDown(d.count - garde)) then
          orienter(0); turtle.drop(d.count - garde); orienter(1)
        end
      end
    end
  end
  turtle.select(1)

  if aTampon then
    local lingots = {}
    for slot = 1, 16 do
      local d = turtle.getItemDetail(slot)
      if d and estACuire(d.name) then
        local n = d.count
        if estBuche(d.name) then
          local manque = math.max(0, BUCHES_A_GARDER - buches)
          n = math.max(0, d.count - manque)
          buches = buches + (d.count - n)
        elseif estSable(d.name) then
          n = math.min(d.count, math.max(0, LIMITE_VERRE - verre))
          verre = verre + n             -- le reste du sable va au depot
        elseif K.LINGOT_DU_BRUT[d.name] then
          -- brut d'osmium ou de cuivre : cuit jusqu'a K.LIMITE_LINGOTS lingots
          -- (depot lu seulement si la tortue porte du brut)
          local lingot = K.LINGOT_DU_BRUT[d.name]
          if not lingots[lingot] then
            orienter(2)
            local l = compterDans("front", estNom(lingot)) or 0
            orienter(1)       -- + le brut deja au coffre a cuire
            lingots[lingot] = l + (compterDans("front", estNom(d.name)) or 0)
          end
          n = math.min(d.count, math.max(0, K.LIMITE_LINGOTS - lingots[lingot]))
          lingots[lingot] = lingots[lingot] + n   -- le reste du brut va au depot
        end
        if n > 0 then
          turtle.select(slot)
          turtle.drop(n)    -- coffre plein : le reste va au depot
        end
      end
    end
  end

  -- Osmium et cuivre au-dela du plafond : a la poubelle (ou devant). Le depot
  -- n'est lu que si la tortue porte l'un des deux.
  for _, m in ipairs({ { K.estOsmium, K.LIMITE_OSMIUM }, { K.estCuivre, K.LIMITE_CUIVRE } }) do
    local test, limite = m[1], m[2]
    local stockM
    for slot = 1, 16 do
      local d = turtle.getItemDetail(slot)
      if d and test(d.name) then
        if not stockM then
          orienter(2)
          stockM = compterDans("front", test) or 0
        end
        local garde = math.min(d.count, math.max(0, limite - stockM))
        if not purge then garde = d.count end   -- purges suspendues : tout au depot
        stockM = stockM + garde
        if test == K.estCuivre then K.cuivreSuffit(stockM) end
        if d.count > garde then
          turtle.select(slot)
          if not (etat.poubelle and turtle.dropDown(d.count - garde)) then
            orienter(0); turtle.drop(d.count - garde); orienter(2)
          end
        end
      end
    end
  end
  turtle.select(1)

  -- Quartz et fragments au-dela du plafond : a la poubelle (ou devant).
  -- Le depot n'est lu que si la tortue porte du quartz ou des fragments.
  local stockQ
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and (d.name == K.QUARTZ or K.estFragment(d.name)) then
      if not stockQ then
        orienter(2)
        stockQ = 4 * (compterDans("front", estNom(K.QUARTZ)) or 0)
          + (compterDans("front", K.estFragment) or 0)
      end
      local poids = d.name == K.QUARTZ and 4 or 1
      local garde = math.min(d.count, math.max(0, math.floor((4 * K.LIMITE_QUARTZ - stockQ) / poids)))
      if not purge then garde = d.count end   -- purges suspendues : tout au depot
      stockQ = stockQ + garde * poids
      if d.count > garde then
        turtle.select(slot)
        if not (etat.poubelle and turtle.dropDown(d.count - garde)) then
          orienter(0); turtle.drop(d.count - garde); orienter(2)
        end
      end
    end
  end
  turtle.select(1)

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
        local refus = false
        while not turtle.drop(aDeposer) do
          if K.depotControleur() then
            -- Storage Controller : plus une case (un type d'objet) de libre. Ne
            -- jamais attendre ici : elle garde l'objet sur elle et K.stockage
            -- agrandira le massif des qu'il y a des buches (cases libres <= 4).
            refus = true
            break
          end
          if K.deborder(slot) then break end       -- coffre double plein, avant les Drawers
          journal("Coffre de depot plein ou absent, j'attends...")
          sleep(30)
        end
        if refus and turtle.getItemCount(slot) > 0 then
          etat.refuses = etat.refuses or {}
          if not etat.refuses[d.name] then
            etat.refuses[d.name] = true
            sauver()
            journal(("Depot : le Controller n'a plus de case pour %s, je le garde sur moi (Drawers a agrandir)")
              :format(d.name))
          end
        elseif etat.refuses and etat.refuses[d.name] then
          etat.refuses[d.name] = nil
          sauver()
        end
      end
    end
  end
  turtle.select(1)
  compacter()
  K.plafonnerDepot()
  K.regrouperDepot()
end

local function refaireLePleinBase(besoin, cibleMax, sansAttendre)
  if carburantIllimite() then return end
  local cible = math.min(math.max(cibleMax or CIBLE_CARBURANT, besoin), turtle.getFuelLimit())
  while turtle.getFuelLevel() < cible do
    local slotVide = nil
    for slot = 1, 16 do
      if turtle.getItemCount(slot) == 0 then slotVide = slot; break end
    end
    if not slotVide then break end
    turtle.select(slotVide)
    -- au-dela du strict besoin, elle laisse RESERVE_FOURS charbons aux fours
    local n
    if turtle.getFuelLevel() < besoin then
      -- d'abord juste ce qu'il faut pour le trajet (a 80 par charbon)
      n = math.min(64, math.max(1, math.ceil((besoin - turtle.getFuelLevel()) / 80)))
    else
      n = math.min(64, math.ceil((cible - turtle.getFuelLevel()) / 80))
      local dispo = compterDans("top", estCombustible) or 0
      n = math.min(n, dispo - RESERVE_FOURS)
      if n <= 0 then break end
    end
    if not turtle.suckUp(math.min(64, n)) then
      if turtle.getFuelLevel() >= besoin then break end
      -- coffre du haut vide : les buches du depot (bucheronne) amorcent un
      -- four, qui cuit le reste en charbon de bois. Sans buches : on attend.
      if not K.amorcer() and not sansAttendre then
        if K.raisonAmorce then
          journal(("Carburant %d / %d requis, plus de charbon : %s. Mets du charbon dans le coffre du haut (ou des buches en plus au depot).")
            :format(turtle.getFuelLevel(), besoin, K.raisonAmorce))
        else
          journal(("Carburant %d / %d requis. Mets du charbon dans le coffre du haut.")
            :format(turtle.getFuelLevel(), besoin))
        end
      end
      if sansAttendre then break end   -- l'appelant decide de l'attente
      sleep(30)
    elseif turtle.refuel(0) then
      while turtle.getFuelLevel() < cible and turtle.getItemCount(slotVide) > 0 do
        turtle.refuel(1)
      end
      if turtle.getItemCount(slotVide) > 0 then turtle.dropUp() end
    else
      -- pas du carburant : on l'emporte (le remettre bloquerait la pile
      -- suivante) ; le tri et le depot s'en chargent plus tard
      journal("Le coffre du haut contient autre chose que du carburant : je le prends.")
    end
  end
  turtle.select(1)
end

-- ---------------------------------------------------------------------
-- Atelier (brique 2) : fabrication, pose et service des fours.
--
--   vue de dessus, couche de la base (y = 0) :
--        x = -5  -4  -3  -2  -1    0     1
--            [F] [F] [F] [F] [ ] [TORTUE] [coffre a cuire]
--   Un four se remplit PAR LE HAUT (entree) et se sert PAR LE BAS :
--   combustible pousse vers le haut, produits tires vers le haut.
--   La tortue passe donc en y = 1 au-dessus des fours, puis dans un
--   petit tunnel en y = -1 sous les fours. x = -1 sert de passage.
-- ---------------------------------------------------------------------
K.FOUR = "minecraft:furnace"
K.COBBLE = "minecraft:cobblestone"
K.COBBLE_MACHINES = 40   -- reserve pour les machines Mekanism (fours + cavites)
K.GRILLE_FOUR = { 1, 2, 3, 5, 7, 9, 10, 11 }   -- tout sauf le centre (6)

local function compterInventaire(test)
  local n = 0
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and test(d.name) then n = n + d.count end
  end
  return n
end


-- Atelier actif s'il y a un coffre a cuire a droite de la base.
local function atelierActif()
  orienter(1)
  return inventaire("front")
end

-- Va de la base (0,0,0) au couloir de l'atelier (-1, y, 0).
local function allerAtelier(y)
  local ok, err = allerAxe("x", -1)
  if ok then ok, err = allerAxe("y", y) end
  return ok, err
end

-- Rentre a la base depuis n'importe quelle case de l'atelier.
local function rentrerAtelier()
  if etat.x == 0 and etat.y == 0 and etat.z == 0 then return true end
  local ok, err = true, nil
  if etat.z ~= 0 then        -- depuis l'ordinateur central, derriere la base
    ok, err = allerAxe("y", 1)
    -- depuis l'est, derriere la ferme : d'abord revenir en avant d'elle
    if ok and etat.x >= K.FERME.x1 and etat.z <= K.FERME.z2 then ok, err = allerAxe("z", K.Z_BERCEAU or -4) end
    if ok then ok, err = allerAxe("x", -1) end
    if ok then ok, err = allerAxe("z", 0) end
    if not ok then return false, err end
  elseif etat.x < -1 and etat.y == 0 then      -- au-dessus d'une machine : les fours barrent la route
    ok, err = allerAxe("y", 1)
    if not ok then return false, err end
  end
  ok, err = allerAxe("x", -1)
  if ok then ok, err = allerAxe("y", 0) end
  if ok then ok, err = allerAxe("x", 0) end
  return ok, err
end

-- Commence / termine une sortie dans l'atelier (pour la reprise).
local function sortieAtelier()
  etat.modeAvantAtelier = etat.mode
  etat.mode = "atelier"
  sauver()
end

local function finSortie(ok, err)
  if not ok then journal("Atelier : " .. tostring(err)) end
  local ok2, err2 = rentrerAtelier()
  if not ok2 then
    journal("Atelier : retour impossible (" .. tostring(err2) .. ")")
    return false, false
  end
  etat.mode = etat.modeAvantAtelier or "minage"
  etat.modeAvantAtelier = nil
  sauver()
  -- 2e valeur : le retour a reussi (false = c'est lui qui a echoue ; sinon
  -- un `false` seul ne dit pas si l'aller ou le retour est en cause)
  return ok, true
end

-- Etabli : equipe celui de l'inventaire sur le cote libre si besoin.
local function coteEtabli()
  for _, c in ipairs({ "left", "right" }) do
    local t
    if peripheral.hasType then t = peripheral.hasType(c, "workbench")
    else t = peripheral.getType(c) == "workbench" end
    if t then return c end
  end
  return nil
end

local function assurerEtabli()
  local c = coteEtabli()
  if c then return c end
  local slot = trouverItem("minecraft:crafting_table")
  if not slot then return nil, "il me faut un etabli (crafting table)" end
  turtle.select(slot)
  -- modem, ou controleur de chunks (Chunky Turtle) : remplacables le temps
  -- de fabriquer ; remettreModem() les remet ensuite
  local function estModem(it)
    return it and (it.name:find("wireless_modem") ~= nil or it.name:find("chunk", 1, true) ~= nil)
  end
  local g = turtle.getEquippedLeft and turtle.getEquippedLeft()
  local d = turtle.getEquippedRight and turtle.getEquippedRight()
  if g == nil then
    turtle.equipLeft()
  elseif d == nil then
    turtle.equipRight()
  elseif estModem(g) then
    turtle.equipLeft()          -- le modem attend dans l'inventaire
  elseif estModem(d) then
    turtle.equipRight()
  else
    turtle.select(1)
    return nil, "aucun cote libre pour equiper l'etabli"
  end
  turtle.select(1)
  for _ = 1, 10 do
    c = coteEtabli()
    if c then return c end
    sleep(0.1)
  end
  return nil, "l'etabli ne repond pas"
end

-- Reprend ce qu'il y a dans le coffre a cuire (devant), sans remplir
-- les `reserve` dernieres cases libres.
local function viderTampon(reserve)
  orienter(1)
  turtle.select(1)
  while slotsLibres() > (reserve or 0) and turtle.suck() do end
end

-- Fabrique nb fois une recette avec l'etabli. grille : { [case] = nom },
-- cases 1-3, 5-7 et 9-11 de l'inventaire (la grille 3x3 de l'etabli).
-- Pour fabriquer, l'inventaire ne doit contenir QUE la recette : tout le
-- reste attend dans le coffre a cuire (a droite), puis revient.
-- nb x (cases d'un meme ingredient) doit tenir en une pile (64).
K.RANGEMENT = { 16, 15, 14, 13, 12 }   -- hors grille : un ingredient par case
local function fabriquer(grille, nb, quoi)
  local besoin, ordre = {}, {}
  for _, nom in pairs(grille) do
    if not besoin[nom] then ordre[#ordre + 1] = nom end
    besoin[nom] = (besoin[nom] or 0) + nb
  end
  for nom, n in pairs(besoin) do
    if compterInventaire(estNom(nom)) < n then
      return false, ("il manque %s pour %s"):format(nom, quoi)
    end
  end
  local cote, err = assurerEtabli()
  if not cote then return false, err end
  orienter(1)
  local reste = {}
  for nom, n in pairs(besoin) do reste[nom] = n end
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d then
      local garder = math.min(reste[d.name] or 0, d.count)
      if reste[d.name] then reste[d.name] = reste[d.name] - garder end
      if d.count > garder then
        turtle.select(slot)
        turtle.drop(d.count - garder)
        if turtle.getItemCount(slot) > garder then
          viderTampon(0); remettreModem()
          return false, "coffre a cuire plein, fabrication remise"
        end
      end
    end
  end
  -- un ingredient par case de rangement, puis nb dans chaque case de la grille
  local case = {}
  for i, nom in ipairs(ordre) do case[nom] = K.RANGEMENT[i] end
  for _, r in ipairs(K.RANGEMENT) do
    local d = turtle.getItemDetail(r)
    if d and case[d.name] ~= r then
      for libre = 1, 12 do
        if turtle.getItemCount(libre) == 0 then
          turtle.select(r); turtle.transferTo(libre); break
        end
      end
    end
  end
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and case[d.name] ~= slot then turtle.select(slot); turtle.transferTo(case[d.name]) end
  end
  for g, nom in pairs(grille) do
    turtle.select(case[nom]); turtle.transferTo(g, nb)
  end
  turtle.select(1)
  local ok, raison = peripheral.call(cote, "craft", nb)
  turtle.select(1)
  viderTampon(0); remettreModem()
  if not ok then return false, ("fabrication de %s refusee (%s)"):format(quoi, tostring(raison)) end
  journal(("Fabrique : %d %s"):format(nb, quoi))
  return true
end

-- Fabrique m fours (8 cobblestone autour du centre).
local function fabriquerFours(m)
  local grille = {}
  for _, g in ipairs(K.GRILLE_FOUR) do grille[g] = K.COBBLE end
  local ok, err = fabriquer(grille, m, "four(s)")
  if not ok then journal("Atelier : " .. err) end
  return ok
end

-- Passe au-dessus des emplacements, compte les fours deja poses et pose
-- ceux qui manquent. Met a jour etat.fours (fours contigus depuis x=-2).
local function placerFours()
  sortieAtelier()
  local ok, err = allerAtelier(1)
  local n = 0
  if ok then
    for i = 1, NB_FOURS do
      ok, err = allerAxe("x", -1 - i)
      if not ok then break end
      local vu, bloc = turtle.inspectDown()
      if not (vu and bloc.name == K.FOUR) then
        local slot = trouverItem(K.FOUR)
        if not slot then break end
        if turtle.detectDown() then turtle.digDown() end
        turtle.select(slot)
        local pose = turtle.placeDown()
        turtle.select(1)
        if not pose then break end
        journal(("Four %d pose"):format(i))
      end
      n = i
    end
  end
  etat.fours = n
  if n >= NB_FOURS then K.jalon("Atelier pret", n .. " fours") end
  return finSortie(ok, err)
end

-- Fabrique et pose les fours qui manquent, si la cobblestone suffit.
local function construireAtelier()
  if etat.fours == nil then placerFours() end   -- recensement
  if etat.fours >= NB_FOURS then return end
  local manque = NB_FOURS - etat.fours - compterInventaire(estNom(K.FOUR))
  local m = math.min(manque, math.floor(compterInventaire(estNom(K.COBBLE)) / 8), 8)
  if m > 0 then fabriquerFours(m) end
  if compterInventaire(estNom(K.FOUR)) > 0 then placerFours() end
end

-- Pose dans le four du dessous ce qui se cuit, en suivant ce qu'il cuit deja.
-- `part` : au plus ce nombre dans ce four. Renvoie le nombre pose.
local function remplirFour(part)
  local ok, contenu = pcall(peripheral.call, "bottom", "list")
  local entree = ok and type(contenu) == "table" and contenu[1] or nil
  local place = math.min(64 - (entree and entree.count or 0), part)
  local nom = entree and entree.name
  local total = 0
  for slot = 1, 16 do
    if place <= 0 then break end
    local d = turtle.getItemDetail(slot)
    if d and estACuire(d.name) and (nom == nil or d.name == nom) then
      turtle.select(slot)
      local avant = d.count
      turtle.dropDown(math.min(place, avant))
      local pose = avant - turtle.getItemCount(slot)
      if pose > 0 then place = place - pose; nom = d.name; total = total + pose end
    end
  end
  turtle.select(1)
  return total
end

-- Sous le four : recupere les produits, complete le combustible.
-- Renvoie (encore a cuire ?, manque de combustible ?)
local function servirFour()
  while turtle.suckUp() do end
  local ok, contenu = pcall(peripheral.call, "top", "list")
  if not ok or type(contenu) ~= "table" then return false, false end
  local entree, comb = contenu[1], contenu[2]
  local aCuire = entree and entree.count or 0
  local couvert = comb and comb.count * (valeurFour(comb.name) or 8) or 0
  local manque = aCuire - couvert
  for slot = 1, 16 do
    if manque <= 0 then break end
    local d = turtle.getItemDetail(slot)
    if d and estCombustible(d.name) and (comb == nil or comb.name == d.name) then
      local unites = math.min(d.count, math.ceil(manque / valeurFour(d.name)))
      turtle.select(slot)
      turtle.dropUp(unites)
      local pose = d.count - turtle.getItemCount(slot)
      manque = manque - pose * valeurFour(d.name)
      if pose > 0 then comb = comb or { name = d.name } end
    end
  end
  -- amorcage (plus de charbon nulle part) : quelques buches servent de
  -- combustible (1 buche = 1,5 item cuit) ; le charbon de bois produit
  -- prend ensuite la releve.
  if etat.amorce and manque > 0 and (comb == nil or estBuche(comb.name)) then
    for slot = 1, 16 do
      if manque <= 0 then break end
      local d = turtle.getItemDetail(slot)
      if d and estBuche(d.name) and (comb == nil or comb.name == d.name) then
        local unites = math.min(d.count, math.ceil(manque / 1.5))
        turtle.select(slot)
        turtle.dropUp(unites)
        local pose = d.count - turtle.getItemCount(slot)
        manque = manque - pose * 1.5
        if pose > 0 then comb = comb or { name = d.name } end
      end
    end
  end
  turtle.select(1)
  return aCuire > 0, manque > 0
end

-- Stone : la cobblestone portee par la tortue est cuite tant que le depot
-- a moins de PIERRE_VOULUE stone. Elle ne va que dans un four libre (ou
-- qui cuit deja de la cobblestone), apres le reste.
K.PIERRE = "minecraft:stone"

-- Cobblestone a garder pour les fours qui restent a fabriquer.
local function reserveCobble()
  local manque = NB_FOURS - (etat.fours or 0) - compterInventaire(estNom(K.FOUR))
  local r = 8 * math.max(0, manque)
  -- Machines Mekanism pas encore faites : leurs fours et le scellement des
  -- cavites demandent 40 cobblestone, qu'on ne cuit pas en stone. Le GPS
  -- passe avant (ses ordinateurs demandent de la stone) : tant qu'il n'est
  -- pas fini, pas de reserve pour les machines.
  if K.MACHINES and not K.machinesFaites() and K.gpsFini() then
    r = r + K.COBBLE_MACHINES
  end
  return r
end

-- Stone qui manque au depot (la tortue doit etre a la base).
local function pierreManquante()
  orienter(2)
  local d = compterDans("front", estNom(K.PIERRE))
  if d == nil then return 0 end
  return math.max(0, PIERRE_VOULUE - d - compterInventaire(estNom(K.PIERRE)))
end

-- Au-dessus d'un four : compte la stone deja en route et ajoute de la
-- cobblestone si le four est libre. Renvoie ce qui manque encore.
local function cuirePierre(manque, reserve)
  local ok, contenu = pcall(peripheral.call, "bottom", "list")
  if not ok or type(contenu) ~= "table" then return manque end
  local entree, sortie = contenu[1], contenu[3]
  if entree and entree.name == K.COBBLE then manque = manque - entree.count end
  if sortie and sortie.name == K.PIERRE then manque = manque - sortie.count end
  if manque <= 0 or (entree and entree.name ~= K.COBBLE) then return manque end
  local place = 64 - (entree and entree.count or 0)
  for slot = 1, 16 do
    local n = math.min(manque, place, compterInventaire(estNom(K.COBBLE)) - reserve)
    if n <= 0 then break end
    local d = turtle.getItemDetail(slot)
    if d and d.name == K.COBBLE then
      turtle.select(slot)
      turtle.dropDown(math.min(n, d.count))
      local pose = d.count - turtle.getItemCount(slot)
      manque, place = manque - pose, place - pose
    end
  end
  turtle.select(1)
  return manque
end

-- Une tournee des fours : prend la file du coffre a cuire et du
-- combustible, remplit les fours par le haut, les sert par le bas.
-- Renvoie true si la tortue est sortie (elle rapporte alors des produits).
local function tournee()
  local n = etat.fours or 0
  if n == 0 then return false end
  -- une tournee coute une vingtaine de pas : jamais au risque de tomber en panne
  -- sous un four, ou rien ne pourrait la ravitailler
  if not carburantIllimite() and turtle.getFuelLevel() < 4 * n + 8 then return false end
  viderTampon(n + 2)            -- garde de la place pour les produits
  local aCuire = compterInventaire(estACuire)
  if etat.amorce then aCuire = math.max(0, aCuire - K.AMORCE_RESERVE) end
  local reserve = reserveCobble()
  local pierre = pierreManquante()
  local pierrePrevue = math.min(pierre,
    math.max(0, compterInventaire(estNom(K.COBBLE)) - reserve))
  if aCuire == 0 and pierrePrevue == 0 and not etat.cuisson then return false end

  -- combustible pour ce qu'on apporte (plus un par four, pour ce qui est
  -- deja dedans), pris dans le coffre carburant. Le reste y retourne.
  local besoin = math.ceil((aCuire + pierrePrevue) / 8) + n
    - compterInventaire(estCombustible)
  if besoin > 0 and inventaire("top") then
    for slot = 1, 16 do
      if turtle.getItemCount(slot) == 0 then
        turtle.select(slot)
        -- plusieurs piles s'il le faut : un objet etranger en tete est emporte
        for _ = 1, 4 do
          if besoin <= 0 or not turtle.suckUp(math.min(besoin, 64)) then break end
          local d = turtle.getItemDetail(slot)
          if d and estCombustible(d.name) then besoin = besoin - d.count end
          slot = nil
          for s2 = 1, 16 do if turtle.getItemCount(s2) == 0 then slot = s2; break end end
          if not slot then break end
          turtle.select(slot)
        end
        break
      end
    end
    turtle.select(1)
  end

  -- si un arret survient apres le remplissage, la reprise doit servir les
  -- fours (sinon leur contenu y resterait)
  etat.cuisson = true
  sauver()
  sortieAtelier()
  local encore, sansCombustible = false, false
  local restant = aCuire
  local ok, err = allerAtelier(1)
  if ok then
    for i = 1, n do                     -- au-dessus : entrees
      ok, err = allerAxe("x", -1 - i)
      if not ok then break end
      local vu, bloc = turtle.inspectDown()
      if not (vu and bloc.name == K.FOUR) then
        journal(("Four %d disparu, il sera refait"):format(i))
        etat.fours = i - 1; n = i - 1
        break
      end
      -- par paquets de 8 (1 charbon cuit 8 items) : 6 minerais vont dans
      -- un seul four, pas 2 dans chacun de 3 fours (2 charbons gaspilles)
      if restant > 0 then
        restant = restant - remplirFour(math.min(restant, math.ceil(aCuire / n / 8) * 8))
      end
      pierre = cuirePierre(pierre, reserve)
    end
  end
  if ok then ok, err = allerAxe("x", -1) end
  if ok then ok, err = allerAxe("y", -1) end    -- creuse le tunnel au besoin
  if ok then
    for i = 1, n do                     -- en dessous : produits et combustible
      ok, err = allerAxe("x", -1 - i)
      if not ok then break end
      local reste, manque = servirFour()
      encore = encore or reste
      sansCombustible = sansCombustible or manque
    end
  end
  finSortie(ok, err)
  -- vraiment a court seulement si le coffre du haut n'a plus de charbon
  if sansCombustible and (compterDans("top", estCombustible) or 0) > 0 then
    sansCombustible = false
  end
  etat.cuisson = encore
  etat.sansCombustible = sansCombustible
  sauver()
  if sansCombustible then journal("Fours : plus de charbon dans le coffre du haut") end
  return true
end

-- ---------------------------------------------------------------------
-- Sabliere (brique 3) : recolte du sable de surface autour de la base.
--
-- Quand le stock (sable + verre, coffre de depot + coffre a cuire) passe
-- sous SABLE_MIN, la tortue part chercher du sable jusqu'a LIMITE_SABLE.
-- Elle sort par l'avant de la base, monte d'un cran (couche de voyage
-- y = 1, au-dessus des coffres et des fours) et visite les colonnes
-- autour de la base en spirale, anneau par anneau, jusqu'a RAYON_SABLE.
-- Dans chaque colonne, elle descend dans l'air (herbe, fleurs...) jusqu'au
-- sol ; si le sol est du sable, elle en creuse au plus PROFONDEUR_SABLE.
-- Jamais dans la zone de la base (coffres, poubelle, fours, passage),
-- et par defaut jamais sous l'eau (pas de trou dans la riviere).
-- Elle compte ses pas depuis la base (pas de GPS) et, en rentrant, verifie
-- que le coffre de depot est bien la ; sinon elle s'arrete.
-- ---------------------------------------------------------------------
K.HAUT = 1                  -- couche de voyage (y = 1)
K.FICHIER_SABLIERE = "sabliere"

local function lireSabliere()
  local s
  if fs.exists(K.FICHIER_SABLIERE) then
    local f = fs.open(K.FICHIER_SABLIERE, "r")
    s = textutils.unserialize(f.readAll())
    f.close()
  end
  if type(s) ~= "table" then s = {} end
  s.vides = s.vides or {}       -- colonnes sans sable (« x,z » -> true)
  return s
end

local function ecrireSabliere(s)
  local f = fs.open(K.FICHIER_SABLIERE, "w")
  f.write(textutils.serialize(s))
  f.close()
end

-- Zone de la base, jamais creusee : fours (x = -2..-1-NB_FOURS), passage,
-- tortue, coffres, ordinateur central et son lecteur (z = -2, -3), avec
-- une case de marge tout autour.
local function dansBase(x, z)
  if K.presDuMoule(x, z) or K.presDuBassin(x, z) then return true end     -- eau du moule a Obsidian, bassin
  if K.dansFerme(x, z) then return true end                     -- ferme des perles
  return x >= -2 - NB_FOURS and x <= 2 and z >= -6 and z <= 1   -- avec l'entree de la ferme
end

-- Colonnes a visiter : anneaux carres de rayon 1, 2, ... RAYON_SABLE,
-- chaque anneau parcouru case voisine apres case voisine.
local function colonnesSable()
  local l = {}
  local function ajouter(x, z)
    -- jamais la colonne du Chunk Loader
    if not dansBase(x, z) and not (x == K.CHARGEUR_X and z == K.CHARGEUR_Z) then l[#l + 1] = { x, z } end
  end
  for r = 1, RAYON_SABLE do
    for z = -r, r do ajouter(r, z) end
    for x = r - 1, -r, -1 do ajouter(x, r) end
    for z = r - 1, -r, -1 do ajouter(-r, z) end
    for x = -r + 1, r - 1 do ajouter(x, -r) end
  end
  return l
end

-- Sable et verre dans les coffres : { sable, verre, texte } (nil si le
-- coffre de depot est illisible). Le texte detaille par coffre.
local function stockSable()
  orienter(2)
  local sd = compterDans("front", estSable)
  local vd = compterDans("front", estNom("minecraft:glass"))
  if sd == nil or vd == nil then return nil end
  orienter(1)
  local sc, vc = 0, 0
  if inventaire("front") then
    sc = compterDans("front", estSable) or 0
    vc = compterDans("front", estNom("minecraft:glass")) or 0
  end
  return { sable = sd + sc, verre = vd + vc,
    texte = ("depot %d sable %d verre, a cuire %d sable %d verre"):format(sd, vd, sc, vc) }
end

local function estLiquide(nom)
  return nom == "minecraft:water" or nom == "minecraft:flowing_water"
end

-- Ce que la tortue traverse en descendant vers le sol d'une colonne.
K.PLANTES = {
  ["minecraft:short_grass"] = true, ["minecraft:grass"] = true,
  ["minecraft:tall_grass"] = true, ["minecraft:fern"] = true,
  ["minecraft:large_fern"] = true, ["minecraft:dead_bush"] = true,
  ["minecraft:snow"] = true, ["minecraft:sugar_cane"] = true,
}
local function estPlante(bloc)
  if K.PLANTES[bloc.name] then return true end
  local t = bloc.tags or {}
  return t["minecraft:flowers"] == true or t["minecraft:small_flowers"] == true
    or t["minecraft:replaceable"] == true
end

-- Deplacement sur la couche de voyage. La seule case protegee a cette
-- hauteur est le coffre carburant (0, 1, 0) : on choisit l'ordre des axes
-- pour ne jamais passer par la, avec un petit detour si besoin.
local function voyager(cx, cz)
  local function ferme(z) return etat.fermeSurface and z >= K.FERME.z1 and z <= K.FERME.z2 end
  local function bloqueX(z, x1, x2)
    return (z == 0 and math.min(x1, x2) <= 0 and math.max(x1, x2) >= 0)
      or (ferme(z) and math.min(x1, x2) <= K.FERME.x2 and math.max(x1, x2) >= K.FERME.x1)
  end
  local function bloqueZ(x, z1, z2)
    return x == 0 and math.min(z1, z2) <= 0 and math.max(z1, z2) >= 0
  end
  for _ = 1, 3 do
    local ordre
    if etat.x == cx and etat.z == cz then return true end
    if not bloqueX(etat.z, etat.x, cx) and not bloqueZ(cx, etat.z, cz) then
      ordre = { { "x", cx }, { "z", cz } }
    elseif not bloqueZ(etat.x, etat.z, cz) and not bloqueX(cz, etat.x, cx) then
      ordre = { { "z", cz }, { "x", cx } }
    elseif ferme(etat.z) then
      ordre = { { "z", -4 } }         -- on passe entre la ferme et la base
    elseif etat.z ~= 0 then
      ordre = { { "x", 1 } }          -- detour, puis on recommence
    else
      ordre = { { "z", 1 } }
    end
    for _, e in ipairs(ordre) do
      local ok, err = allerAxe(e[1], e[2])
      if not ok then return false, err end
    end
  end
  if etat.x == cx and etat.z == cz then return true end
  return false, "chemin introuvable"
end

-- Doit-on rentrer avant d'aller a la colonne (cx, cz) ?
local function sableDoitRentrer(cx, cz)
  if slotsLibres() < SEUIL_JETER then
    compacter()
    if not etat.poubelle or JETER_EN_CHANTIER then jeterInutiles() end
  end
  if slotsLibres() < SLOTS_LIBRES_MIN then return true end
  if carburantIllimite() then return false end
  -- aller a la colonne, y descendre et remonter, puis rentrer
  local besoin = math.abs(etat.x - cx) + math.abs(etat.z - cz)
    + 2 * (DESCENTE_MAX + PROFONDEUR_SABLE)
    + math.abs(cx) + math.abs(cz - 1) + K.HAUT + 2 + MARGE_CARBURANT
  if turtle.getFuelLevel() < besoin then refaireLePleinInventaire(besoin + 200) end
  return turtle.getFuelLevel() < besoin
end

-- Y a-t-il de l'eau a cote de la tortue (4 cotes) ? Elle fait un tour
-- complet sur elle-meme et revient dans le meme sens.
local function eauAutour()
  local eau = false
  for _ = 1, 4 do
    local vu, bloc = turtle.inspect()
    if vu and estLiquide(bloc.name) then eau = true end
    tournerDroite()
  end
  return eau
end

-- Rebouche le trou sous la tortue (sable repris, sinon cobblestone, terre)
local function reboucherDessous()
  for _, test in ipairs({ estSable, estNom(K.COBBLE), estNom("minecraft:dirt") }) do
    for slot = 1, 16 do
      local d = turtle.getItemDetail(slot)
      if d and test(d.name) then
        turtle.select(slot)
        local pose = turtle.placeDown()
        turtle.select(1)
        if pose then return true end
      end
    end
  end
  return false
end

-- Dans la colonne courante (sur la couche de voyage) : descend jusqu'au
-- sol, creuse le sable, remonte. Apres chaque bloc creuse, elle descend
-- dans le trou (l'eau ne peut pas y entrer tant qu'elle y est) et regarde
-- autour : s'il y a de l'eau a cote, elle remonte et rebouche aussitot,
-- pour ne pas ouvrir un passage a la riviere.
-- Renvoie le nombre de sables, ok, err, et true si l'eau etait voisine.
local function creuserColonne()
  local avant = compterInventaire(estSable)
  local ok, err = true, nil
  local sec, voisine = true, false
  while etat.y > K.HAUT - DESCENTE_MAX do
    local vu, bloc = turtle.inspectDown()
    if vu and estLiquide(bloc.name) then
      sec = false
      if not SABLE_SOUS_EAU then break end
    elseif vu and not estPlante(bloc) then
      break                              -- le sol
    end
    ok, err = descendre()
    if not ok then break end
  end
  if ok and (sec or SABLE_SOUS_EAU) then
    for _ = 1, PROFONDEUR_SABLE do
      local vu, bloc = turtle.inspectDown()
      if not (vu and estSable(bloc.name)) then break end
      ok, err = creuserBas()
      if not ok then break end
      ok, err = descendre()
      if not ok then break end
      if not SABLE_SOUS_EAU and eauAutour() then
        voisine = true
        ok, err = monter()
        if ok and not reboucherDessous() then
          journal("Sable : eau voisine, rien pour reboucher")
        end
        break
      end
    end
  end
  -- Colonne finie pour de bon ? Oui si le fond n'est plus du sable, ou
  -- s'il est trop bas pour qu'une prochaine visite l'atteigne (elle ne
  -- descend que jusqu'a HAUT - DESCENTE_MAX et regarde le bloc dessous).
  -- Sinon, il reste du sable a portee : elle reviendra.
  local finie = voisine
  if ok and not finie then
    local vu, bloc = turtle.inspectDown()
    finie = not (vu and estSable(bloc.name)) or etat.y - 1 < K.HAUT - DESCENTE_MAX - 1
  end
  local ok2, err2 = allerAxe("y", K.HAUT)
  if not ok2 then ok, err = false, err2 end
  return compterInventaire(estSable) - avant, ok, err, finie
end

-- Rentre a la base depuis n'importe quelle case de la recolte, puis
-- verifie qu'elle est bien a la base (coffre de depot derriere).
local function rentrerSable()
  if etat.canneVol then              -- sortie Sugar Cane : elle vole plus haut
    local ok, err = K.canneRetour()
    if not ok then return false, err end
  end
  if not (etat.x == 0 and etat.y == 0 and etat.z == 0) then
    local ok, err = K.quitterEnclos()
    if not ok then return false, err end
    if not (etat.x == 0 and etat.y == 0 and etat.z == 1) then
      ok, err = allerAxe("y", K.HAUT)
      if ok then ok, err = voyager(0, 1) end
      if ok then ok, err = allerAxe("y", 0) end
    end
    if ok then ok, err = allerAxe("z", 0) end
    if not ok then return false, err end
  end
  calibrer()
  orienter(2)
  if not inventaire("front") then
    return false, "pas de coffre de depot derriere moi : je suis perdue"
  end
  return true
end

-- Fin d'une sortie : retour, depot, mode d'avant. Si la tortue ne
-- retrouve pas la base, le programme s'arrete (rien n'est creuse au hasard).
local function finSable(ok, err)
  if etat.laine then K.rentrerLaine() end     -- sortie de tonte (K.chercherLaine)
  if not ok then journal("Sable : " .. tostring(err)) end
  local ok2, err2 = rentrerSable()
  if not ok2 then
    print("Sable : retour impossible (" .. tostring(err2) .. ").")
    print("Ramene-moi a la base, face a la carriere, puis")
    print("tape 'pionniere reprendre'.")
    error("tortue hors de la base", 0)
  end
  etat.mode = etat.modeAvantSable or "base"
  etat.modeAvantSable = nil
  etat.laine, etat.arbres = nil, nil
  sauver()
  deposer()
end

-- Recolte le sable si le stock est bas. La tortue doit etre a la base.
-- En automatique, le stock compte sable + verre (sinon toute la plage
-- finirait en verre). Avec force = true (commande « pionniere sable »),
-- seul le sable compte et elle remplit jusqu'au plafond.
-- Renvoie true si elle est sortie, sinon false et la raison.
-- Les colonnes sans sable sont notees dans le fichier « sabliere » et
-- sautees ensuite ; oublier = true les revisite toutes.
local function recolterSable(force, oublier)
  if not RECOLTE_SABLE and not force then return false, "RECOLTE_SABLE = false" end
  if etat.x ~= 0 or etat.y ~= 0 or etat.z ~= 0 then return false, "pas a la base" end
  if not force and K.broyeurVoulu() then return false, "le Crusher fait le sable" end
  local s = stockSable()
  if not s then return false, "coffre de depot illisible derriere moi" end
  local stock = force and s.sable or (s.sable + s.verre)
  local limite = force and LIMITE_SABLE or K.sableMax()
  if not force and stock >= K.sableMin() then return false, "stock suffisant" end
  if stock >= limite then
    return false, ("stock au plafond : %d / %d (%s)"):format(stock, limite, s.texte)
  end
  local sab = lireSabliere()
  if oublier then sab.vides = {}; ecrireSabliere(sab) end
  local cols = {}
  -- la fosse de la carriere (en cours ou passee) : rien a y chercher
  local cl, cL = (sab.carriere or {})[1] or 0, (sab.carriere or {})[2] or 0
  if etat.largeur then cl, cL = math.max(cl, etat.largeur), math.max(cL, etat.longueur) end
  local cannes = K.lireCannes()
  for _, c in ipairs(colonnesSable()) do
    local fosse = c[1] >= 0 and c[1] < cl and c[2] >= 1 and c[2] <= cL
    if not fosse and not sab.vides[c[1] .. "," .. c[2]] and not K.presDesCannes(cannes, c[1], c[2])
        and not K.surEnclos(c[1], c[2]) then cols[#cols + 1] = c end
  end
  if #cols == 0 then
    return false, ("plus de sable connu dans un rayon de %d"):format(RAYON_SABLE)
  end
  -- complete sans attendre jusqu'a CARBURANT_SABLE (le charbon du coffre
  -- du haut sert aussi aux fours : on n'en prend pas plus)
  refaireLePleinBase(0, CARBURANT_SABLE)
  local besoin = 4 * RAYON_SABLE + 2 * (DESCENTE_MAX + PROFONDEUR_SABLE) + MARGE_CARBURANT
  if not carburantIllimite() and turtle.getFuelLevel() < besoin then
    local r = ("carburant trop bas : %d, il faut %d (charbon dans le coffre du haut)")
      :format(turtle.getFuelLevel(), besoin)
    journal("Sable : " .. r)
    return false, r
  end

  etat.modeAvantSable = etat.mode
  etat.mode = "sable"
  sauver()
  journal(("Recolte de sable : stock %d / %d (%s)"):format(stock, limite, s.texte))
  local ok, err = allerAxe("z", 1)       -- sortie par l'avant
  if ok then ok, err = allerAxe("y", K.HAUT) end
  -- les colonnes les plus proches d'abord, en spirale
  local trouve, i = 0, 1
  while ok and i <= #cols
      and stock + compterInventaire(estSable) < limite do
    local c = cols[i]
    if sableDoitRentrer(c[1], c[2]) then break end
    ok, err = voyager(c[1], c[2])
    if not ok then break end
    local n, finie
    n, ok, err, finie = creuserColonne()
    trouve = trouve + n
    if ok and (n == 0 or finie) then
      sab.vides[c[1] .. "," .. c[2]] = true
      ecrireSabliere(sab)
    end
    i = i + 1
  end
  if i > #cols then
    journal(("Sable : la zone est epuisee (rayon %d)"):format(RAYON_SABLE))
  end
  journal(("Sable : %d recolte(s), retour a la base"):format(trouve))
  finSable(ok, err)
  -- rentree pour le carburant ou la place, apres avoir avance : on
  -- vide, on refait le plein et on repart (les colonnes vides sont notees)
  if ok and i > 1 and i <= #cols then recolterSable(force) end
  return true
end

-- ---------------------------------------------------------------------
-- Ordinateur central (brique 4) : la tortue le fabrique, le pose derriere
-- le coffre de depot avec un lecteur de disquette, lui ecrit ses
-- programmes sur la disquette et l'allume.
--
--   vue de cote, colonne x = 0 :
--     y = 1    .         .      .       (la tortue passe ici, en venant
--     y = 0  [lecteur] [ORDI] [depot] [TORTUE] -> carriere   du couloir
--     z =      -3        -2     -1       0                    x = -1)
--
-- Il faut : 14 stone (cobblestone cuite dans les fours), 1 vitre (6 verres
-- donnent 16 vitres), 3 redstone et 1 disquette, dans la tortue ou dans le
-- coffre de depot. Elle les fabrique a son passage a la base, quand tout
-- est la. Au demarrage, l'ordinateur lit la disquette : il copie
-- central.lua (porte par la tortue, voir manifeste.lua), se nomme
-- « central » et le lance a chaque demarrage.
-- ---------------------------------------------------------------------
K.ORDI = "computercraft:computer_normal"
K.LECTEUR = "computercraft:disk_drive"
K.DISQUETTE = "computercraft:disk"
K.VITRE = "minecraft:glass_pane"
K.VERRE = "minecraft:glass"
K.REDSTONE = "minecraft:redstone"
K.FICHIER_CENTRAL = "base_central"   -- ce qui est deja pose
K.Z_ORDI = -2; K.Z_LECTEUR = -3

K.GRILLE_VITRE = { [1] = K.VERRE, [2] = K.VERRE, [3] = K.VERRE,
                       [5] = K.VERRE, [6] = K.VERRE, [7] = K.VERRE }
K.GRILLE_LECTEUR = { [1] = K.PIERRE, [2] = K.PIERRE, [3] = K.PIERRE,
                         [5] = K.PIERRE, [6] = K.REDSTONE, [7] = K.PIERRE,
                         [9] = K.PIERRE, [10] = K.REDSTONE, [11] = K.PIERRE }
K.GRILLE_ORDI = { [1] = K.PIERRE, [2] = K.PIERRE, [3] = K.PIERRE,
                      [5] = K.PIERRE, [6] = K.REDSTONE, [7] = K.PIERRE,
                      [9] = K.PIERRE, [10] = K.VITRE, [11] = K.PIERRE }

-- Programme de demarrage ecrit sur la disquette. Une disquette passe avant
-- le startup.lua de l'ordinateur : elle se lance a chaque demarrage.
K.STARTUP_DISQUETTE = [==[
-- Disquette de la base, ecrite par la tortue pionniere.
-- Ordinateur central : copie les programmes manquants, puis lance le
-- central. Tortue neuve (posee a cote du lecteur) : recoit son role
-- (fichier role_tortue), son programme, son nom, brule le charbon donne
-- par la pionniere, puis demarre. Une tortue qui a deja son role lance
-- simplement son startup.lua (la pionniere qui redemarre au-dessus du
-- lecteur reprend son chantier).
-- Mise a jour plus tard : tape 'maj' sur l'ordinateur ou la tortue.
local d = fs.getDir(shell.getRunningProgram())
local function lire(c)
  if not fs.exists(c) then return nil end
  local f = fs.open(c, "r"); local t = f.readAll(); f.close(); return t
end
local function ecrire(c, t) local f = fs.open(c, "w"); f.write(t); f.close() end
local function copier(n)
  local t = lire(fs.combine(d, n))
  if t and not fs.exists("/" .. n) then ecrire("/" .. n, t) end
end
if turtle then
  if not fs.exists("/role") then
    local role = (lire(fs.combine(d, "role_tortue")) or ""):match("%S+")
    if role and fs.exists(fs.combine(d, role .. ".lua")) then
      copier(role .. ".lua")
      copier("maj.lua")
      copier("radio.lua")
      ecrire("/role", role .. "\n")
      if not fs.exists("/startup.lua") then
        ecrire("/startup.lua", 'shell.run("/' .. role .. '.lua")\n')
      end
      if not os.getComputerLabel() then
        os.setComputerLabel(role .. "-" .. os.getComputerID())
      end
      for s = 1, 16 do
        local it = turtle.getItemDetail(s)
        if it and it.name:find("coal") then turtle.select(s); turtle.refuel() end
      end
      turtle.select(1)
      print(("Nouvelle tortue : %s, role %s, carburant %s")
        :format(os.getComputerLabel(), role, tostring(turtle.getFuelLevel())))
    end
  end
  if fs.exists("/startup.lua") then shell.run("/startup.lua") end
  return
end
-- Ordinateur hote GPS : deja programme (nom gps-N), ou neuf et sans nom
-- pendant que la pionniere a mis gps_hote (« x y z numero ») sur la disquette.
local etiquette = os.getComputerLabel()
if etiquette and etiquette:find("^gps%-") and fs.exists("/startup.lua") then
  shell.run("/startup.lua")
  return
end
local pos = lire(fs.combine(d, "gps_hote"))
if pos and not etiquette then
  local x, y, z, n = pos:match("(%-?%d+) (%-?%d+) (%-?%d+) (%d+)")
  if x then
    ecrire("/startup.lua", "while true do\n"
      .. "  local m = peripheral.find(\"modem\", function(_, p) return p.isWireless() end)\n"
      .. "  if m then shell.run(\"gps\", \"host\", \"" .. x .. "\", \"" .. y .. "\", \"" .. z .. "\") end\n"
      .. "  sleep(10)\nend\n")
    os.setComputerLabel("gps-" .. n)
    shell.run("/startup.lua")
    return
  end
end
if not os.getComputerLabel() then os.setComputerLabel("central") end
if not fs.exists("/role") then ecrire("/role", "central\n") end
copier("central.lua")
copier("maj.lua")
copier("radio.lua")
if not fs.exists("/startup.lua") then ecrire("/startup.lua", 'shell.run("/central.lua")\n') end
shell.run("/central.lua")
]==]

local function lireCentral()
  if not fs.exists(K.FICHIER_CENTRAL) then return {} end
  local f = fs.open(K.FICHIER_CENTRAL, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return type(t) == "table" and t or {}
end

local function ecrireCentral(c)
  local f = fs.open(K.FICHIER_CENTRAL, "w")
  f.write(textutils.serialize(c))
  f.close()
end

local function centralPose() return lireCentral().ordi == true end

-- Tout le central est en place : ordinateur, et modem s'il est prevu.
local function centralFini()
  local c = lireCentral()
  return c.ordi == true and (c.modem == true or not CENTRAL_MODEM)
end

-- Prend n items `nom` dans le coffre de depot (derriere). turtle.suck prend
-- toujours la premiere case du coffre : on y amene d'abord l'item voulu
-- (pushItems du coffre vers lui-meme). Renvoie le nombre pris.
local function prendreDuDepot(nom, n, cote, aspirer)
  cote = cote or "front"
  aspirer = aspirer or turtle.suck
  if cote == "front" then
    orienter(2)
    if K.depotControleur() then return K.retirerDuControleur(nom, n) end
  end
  local pris = 0
  for _ = 1, 30 do
    if pris >= n then break end
    local ok, contenu = pcall(peripheral.call, cote, "list")
    if not ok or type(contenu) ~= "table" then break end
    local k
    for s, it in pairs(contenu) do
      if it.name == nom and (not k or s < k) then k = s end
    end
    if not k then break end
    if k ~= 1 then
      if contenu[1] then
        local ok2, taille = pcall(peripheral.call, cote, "size")
        local libre
        for s = 2, (ok2 and taille or 27) do
          if not contenu[s] then libre = s; break end
        end
        if not libre then break end
        local ok3, m = pcall(peripheral.call, cote, "pushItems", cote, 1, 64, libre)
        if not ok3 or m == 0 then break end
      end
      local ok4, m = pcall(peripheral.call, cote, "pushItems", cote, k, 64, 1)
      if not ok4 or m == 0 then break end
    end
    local avant = compterInventaire(estNom(nom))
    turtle.select(1)
    if not aspirer(math.min(64, n - pris)) then break end
    local apres = compterInventaire(estNom(nom))
    if apres <= avant then break end
    pris = pris + apres - avant
  end
  turtle.select(1)
  return pris
end

-- Plafonds du depot (decision de Frank, 23 dec.) : au-dela, l'item part a
-- la poubelle (ou devant, vers la carriere, sans poubelle). Les piles deja
-- au depot sont reprises pour etre ramenees au plafond. Les graines Ender
-- Tendril ne sont JAMAIS concernees (noms exacts seulement). Terre : une pile
-- suffit (dotation de la bucheronne). Pommes et graines de ble : aucune.
K.PLAFOND_DEPOT = {
  ["minecraft:dirt"] = 64,
  ["minecraft:lapis_lazuli"] = 64,
}
-- Toujours jetes, purges suspendues ou non (decision de Frank, 22 dec.)
K.PLAFOND_TOUJOURS = {
  ["minecraft:apple"] = 0,
  ["minecraft:wheat_seeds"] = 0,
  -- demande de Frank, 25 dec. : 512 = une case de Drawer 2x2. Le plus gros besoin
  -- d'un coup est de 216 (24 Blaze Powder pour deux Ender Chests), et 256 restent
  -- a cote des 128 poudres de K.LIMITE_POUDRE. Seulement une fois ces 128 poudres
  -- faites (Frank) : avant, la redstone s'accumule pour les faire.
  [K.REDSTONE] = 512,
}
-- Au plafond, le minerai de redstone n'est plus creuse expres (K.estMinerai) ;
-- il l'est de nouveau sous K.REDSTONE_REPRISE.
K.REDSTONE_REPRISE = 384
function K.redstoneSuffit(stock, poudre)
  local pleine = poudre >= K.LIMITE_POUDRE and stock >= (etat.redstonePleine and K.REDSTONE_REPRISE or K.PLAFOND_TOUJOURS[K.REDSTONE])
  if pleine == (etat.redstonePleine == true) then return end
  etat.redstonePleine = pleine or nil
  sauver()
  journal(pleine and ("Redstone : %d au depot, je laisse son minerai"):format(stock)
    or ("Redstone : %d au depot, je creuse de nouveau son minerai"):format(stock))
end
-- PURGES SUSPENDUES (decision de Frank, 23 dec., le temps de son nouveau plan) :
-- terre, lapis, batons, surplus de sable et de quartz restent au depot. Le
-- regroupement des piles continue, et les plafonds de sable (recolte) et de
-- verre (cuisson) restent des limites de production. `PURGES = true`
-- (reglage `PURGES` en haut du fichier) rend les purges. Garde-fou : un depot qui n'a plus que
-- K.DEPOT_CASES_MIN cases libres les reprend d'office (un depot plein
-- bloque toutes les tortues).
K.DEPOT_CASES_MIN = 4
function K.purgesActives()
  if PURGES then return true end
  orienter(2)
  local okT, taille = pcall(peripheral.call, "front", "size")
  local okL, contenu = pcall(peripheral.call, "front", "list")
  if not (okT and okL and type(taille) == "number" and type(contenu) == "table") then return false end
  local utilisees = 0
  for _ in pairs(contenu) do utilisees = utilisees + 1 end
  local plein = taille - utilisees <= K.DEPOT_CASES_MIN
  -- Storage Controller : une case = un type d'objet, et jeter le surplus d'un
  -- type ne libere pas sa case. Tant que le massif peut s'agrandir (decision de
  -- Frank : ne rien purger), pas de purge ; plein, c'est le dernier recours
  -- (les piles au-dela d'une case de Drawer occupent plusieurs cases).
  if plein and K.depotControleur() and not (etat.stock and etat.stock.plein) then plein = false end
  if plein ~= (etat.depotPlein == true) then
    etat.depotPlein = plein or nil
    sauver()
    if plein then
      journal(("Depot presque plein (%d cases libres sur %d) : les purges reprennent"):format(taille - utilisees, taille))
    else
      journal("Depot desengorge : purges de nouveau suspendues")
    end
  end
  return plein
end
K.BATON_GARDES = 8        -- batons gardes au depot (2 par pioche de tortue neuve)
K.CARBURANT_BATON = 5     -- carburant par baton, verifie apres coup (mesure reelle)

-- Jette n items du slot choisi : poubelle, sinon devant (vers la carriere).
function K.jeterDuBase(slot, n)
  turtle.select(slot)
  if not (etat.poubelle and turtle.dropDown(n)) then
    orienter(0); turtle.drop(n); orienter(2)
  end
  turtle.select(1)
end

function K.plafonnerDepot()
  local tous = {}
  for nom, p in pairs(K.PLAFOND_TOUJOURS) do tous[nom] = p end
  if K.purgesActives() then
    for nom, p in pairs(K.PLAFOND_DEPOT) do tous[nom] = p end
  end
  for nom, plafond in pairs(tous) do
    orienter(2)
    local stock = compterDans("front", estNom(nom))
    if stock and nom == K.REDSTONE then
      local poudre = compterDans("front", estNom(K.POUDRE)) or 0
      K.redstoneSuffit(stock, poudre)
      if poudre < K.LIMITE_POUDRE then plafond = math.huge end
    end
    local excedent = stock and stock - plafond or 0
    local essais = 0
    while excedent > 0 and slotsLibres() > 3 and essais < 20 do
      essais = essais + 1
      local pris = prendreDuDepot(nom, math.min(64, excedent))
      if pris == 0 then break end
      -- ce qui vient d'etre pris (et rien d'autre) : tout ce nom sur la tortue
      for slot = 1, 16 do
        local d = turtle.getItemDetail(slot)
        if d and d.name == nom then K.jeterDuBase(slot, d.count) end
      end
      excedent = excedent - pris
      orienter(2)
    end
    if essais > 0 then journal(("Depot : %s ramene a %d au plus"):format(nom, plafond)) end
  end
end

-- Batons du depot au-dela de K.BATON_GARDES : brules comme carburant de la
-- tortue (1 baton = 100 ticks de four = 5 de carburant). Seulement s'il reste
-- de la place dans son reservoir ; un item qui n'est pas un carburant reste
-- sur elle et deposer() le remet au depot.
function K.bruleBatons()
  if carburantIllimite() or not K.purgesActives() then return end
  orienter(2)
  local stock = compterDans("front", estNom(K.BATON))
  if not stock or stock <= K.BATON_GARDES then return end
  local place = math.floor((turtle.getFuelLimit() - turtle.getFuelLevel()) / K.CARBURANT_BATON)
  local a = math.min(stock - K.BATON_GARDES, place)
  local total = 0
  while a >= 8 and slotsLibres() > 3 do
    local pris = prendreDuDepot(K.BATON, math.min(64, a))
    if pris == 0 then break end
    local ok = false
    for slot = 1, 16 do
      local d = turtle.getItemDetail(slot)
      if d and d.name == K.BATON then
        turtle.select(slot)
        ok = turtle.refuel(d.count)
        if not ok then break end
      end
    end
    turtle.select(1)
    if not ok then break end
    total, a = total + pris, a - pris
  end
  if total > 0 then journal(("%d baton(s) du depot brules comme carburant"):format(total)) end
end

-- Regroupe au depot les piles incompletes du meme item, sans rien perdre :
-- tout se passe DANS le coffre (pushItems du coffre vers lui-meme, comme
-- prendreDuDepot), un redemarrage au milieu ne laisse rien en route.
function K.regrouperDepot()
  orienter(2)
  if K.depotControleur() then return K.regrouperControleur() end
  local ok, contenu = pcall(peripheral.call, "front", "list")
  if not ok or type(contenu) ~= "table" then return 0 end
  local parNom = {}
  for slot, it in pairs(contenu) do
    local l = parNom[it.name] or {}
    parNom[it.name] = l
    l[#l + 1] = { slot = slot, n = it.count }
  end
  local liberees = 0
  for _, piles in pairs(parNom) do
    if #piles > 1 then
      table.sort(piles, function(a, b) return a.slot < b.slot end)
      local okD, det = pcall(peripheral.call, "front", "getItemDetail", piles[1].slot)
      local max = (okD and type(det) == "table" and det.maxCount) or 64
      local i, j, garde = 1, #piles, 0
      while i < j and garde < 200 do
        garde = garde + 1
        if piles[i].n >= max then
          i = i + 1
        else
          local okP, m = pcall(peripheral.call, "front", "pushItems", "front",
            piles[j].slot, piles[j].n, piles[i].slot)
          if not okP or type(m) ~= "number" or m <= 0 then break end
          piles[i].n = piles[i].n + m
          piles[j].n = piles[j].n - m
          if piles[j].n <= 0 then j = j - 1; liberees = liberees + 1 end
        end
      end
    end
  end
  if liberees > 0 then journal(("Depot : %d case(s) liberee(s) en regroupant les piles"):format(liberees)) end
  return liberees
end

-- Buches du depot au-dela de BUCHES_A_GARDER (apportees par la bucheronne) :
-- reprises pour la cuisson, tant que le coffre du haut a moins de
-- CHARBON_VOULU charbons (1 buche = 1 charbon de bois). Au-dela, elles
-- restent au depot : c'est une reserve qui ne coute rien.
local CHARBON_VOULU = 512
local CASES_LIBRES_BUCHES = 4
local function buchesDuDepot()
  if not (CUIRE_BUCHES and atelierActif()) then return end
  local charbon = compterDans("top", estCombustible)
  if charbon == nil then return end
  local voulu = CHARBON_VOULU - charbon - compterInventaire(estBuche)
  if voulu <= 0 then return end
  orienter(2)
  local ok, contenu = pcall(peripheral.call, "front", "list")
  if not ok or type(contenu) ~= "table" then return end
  local compte = {}
  for _, it in pairs(contenu) do
    if estBuche(it.name) then compte[it.name] = (compte[it.name] or 0) + it.count end
  end
  local total, reste = 0, 0
  for _, n in pairs(compte) do reste = reste + n end
  reste = reste - BUCHES_A_GARDER           -- le depot en garde toujours
  -- Storage Controller : de quoi fabriquer 4 Drawers 2x2 en plus (K.STOCK_BUCHES),
  -- tant que le massif n'est pas plein : le kit n'a que 16 cases au depart
  reste = reste - K.buchesPourDrawers()
  reste = reste - (etat.colonieBuches or 0)  -- mises de cote pour le kit de colonie
  for nom, n in pairs(compte) do
    local a = math.min(n, reste, voulu - total)
    while a > 0 and slotsLibres() > CASES_LIBRES_BUCHES do
      local pris = prendreDuDepot(nom, math.min(a, 64))
      if pris == 0 then break end
      a, reste, total = a - pris, reste - pris, total + pris
    end
  end
  if total > 0 then journal(("%d buche(s) reprise(s) au depot pour le charbon de bois"):format(total)) end
end

-- Minerais bruts poses au depot (par une autre tortue, ou a la main) :
-- la tortue les reprend pour que deposer() les mette au coffre a cuire.
-- Elle garde MINERAI_CASES_LIBRES cases libres pour la suite.
local MINERAI_CASES_LIBRES = 4
local function minerauxDuDepot()
  if not atelierActif() then return end
  orienter(2)
  local ok, contenu = pcall(peripheral.call, "front", "list")
  if not ok or type(contenu) ~= "table" then return end
  local compte = {}
  for _, it in pairs(contenu) do
    if CUIRE[it.name] and it.name:find(":raw_") and not (K.POUDRE_DU_BRUT[it.name] and K.chambreFaite()) then
      compte[it.name] = (compte[it.name] or 0) + it.count
    end
  end
  local total = 0
  for nom, n in pairs(compte) do
    while n > 0 and slotsLibres() > MINERAI_CASES_LIBRES do
      local pris = prendreDuDepot(nom, math.min(n, 64))
      if pris == 0 then break end
      n = n - pris
      total = total + pris
    end
  end
  if total > 0 then journal(("%d minerai(s) brut(s) repris au depot pour cuisson"):format(total)) end
end

-- Amorcage du charbon de bois. Plus de charbon dans le coffre du haut, de
-- la tortue ni des fours, mais des buches au depot (bucheronne) : elle en
-- brule juste assez pour atteindre AMORCE_CARBURANT (le trajet dans
-- l'atelier), garde AMORCE_RESERVE buches comme combustible du four, et
-- cuit le reste en charbon de bois (qui va au coffre du haut et prend la
-- releve). Bruler toutes les buches serait bien moins econome : 1 buche
-- donne 15 de carburant, une fois cuite en charbon de bois 80.
-- Renvoie true si elle a pu agir (il y avait des buches).
K.AMORCE_CARBURANT = 60
K.AMORCE_RESERVE = 2
K.AMORCE_BUCHES = 8          -- buches prises au depot, au plus, par passage
K.BUCHES_PAR_TORTUE = 3      -- 8 planches (coffre) + 2 (batons) = 10 planches = 3 buches
                             -- d'une MEME sorte par tortue de base a fabriquer

-- Raison du dernier refus de K.amorcer (pour le journal de refaireLePleinBase).
  K.raisonAmorce = nil

function K.amorcer()
  K.raisonAmorce = nil
  if carburantIllimite() or not atelierActif() then return false end
  if etat.fours == nil then placerFours() end   -- recensement des fours (apres un redemarrage)
  if (etat.fours or 0) == 0 then return false end
  -- buches du depot, SAUF la reserve des tortues a fabriquer : 3 buches
  -- d'une meme sorte par tortue (coffre + batons de la pioche), prises sur la
  -- sorte la plus abondante. Sans cela, le bois du coffre et de la pioche de
  -- la bucheronne partirait en carburant.
  orienter(2)
  local ok, contenu = pcall(peripheral.call, "front", "list")
  local compte, nom, gardees = {}, nil, 0
  if ok and type(contenu) == "table" then
    for _, it in pairs(contenu) do
      if estBuche(it.name) then compte[it.name] = (compte[it.name] or 0) + it.count end
    end
    for n, k in pairs(compte) do
      if not nom or k > compte[nom] then nom = n end
    end
  end
  local disponible = nom and (compte[nom] - K.BUCHES_PAR_TORTUE * K.rolesRestants()) or 0
  if nom then gardees = compte[nom] - math.max(0, disponible) end
  local voulu = math.min(K.AMORCE_BUCHES - compterInventaire(estBuche), disponible)
  if nom and voulu > 0 and slotsLibres() > CASES_LIBRES_BUCHES then
    prendreDuDepot(nom, voulu)
  end
  viderTampon(CASES_LIBRES_BUCHES)       -- les buches deja en attente a cuire
  local surMoi = compterInventaire(estBuche)
  if surMoi <= K.AMORCE_RESERVE then
    -- pas assez de buches pour en tirer du charbon de bois (les
    -- AMORCE_RESERVE premieres restent combustible du four) : si des fours
    -- cuisent encore, on les releve (le charbon de bois produit va au coffre
    -- du haut) ; sinon on le dit, sans rien faire (sinon boucle sans fin :
    -- les buches repartent au coffre, reviennent, etc.)
    if not etat.cuisson or turtle.getFuelLevel() < 20 then
      if surMoi > 0 or gardees > 0 then
        K.raisonAmorce = ("trop peu de buches pour faire du charbon de bois (%d sur moi, %d gardees pour fabriquer la bucheronne et la fermiere)")
          :format(surMoi, gardees)
      end
      return false
    end
    etat.amorce = true
    sauver()
    tournee()
    etat.amorce = nil
    sauver()
    deposer()
    return true
  end
  -- juste assez de carburant pour le trajet : le reste des buches va cuire
  for slot = 1, 16 do
    if turtle.getFuelLevel() >= K.AMORCE_CARBURANT then break end
    local d = turtle.getItemDetail(slot)
    if d and estBuche(d.name) then
      turtle.select(slot)
      while turtle.getFuelLevel() < K.AMORCE_CARBURANT
          and compterInventaire(estBuche) > K.AMORCE_RESERVE
          and turtle.getItemCount(slot) > 0 do
        if not turtle.refuel(1) then break end
      end
    end
  end
  turtle.select(1)
  if turtle.getFuelLevel() < 20 then return false end
  journal(("Amorcage : carburant %d, %d buche(s) vont cuire en charbon de bois")
    :format(turtle.getFuelLevel(), compterInventaire(estBuche)))
  etat.amorce = true
  sauver()
  tournee()
  etat.amorce = nil
  sauver()
  deposer()
  return true
end

-- A au moins n `nom` sur elle, en completant depuis le depot.
local function avoir(nom, n)
  local manque = n - compterInventaire(estNom(nom))
  if manque > 0 then prendreDuDepot(nom, manque) end
  return compterInventaire(estNom(nom)) >= n
end

-- Poudre de blaze (mod Enriching Blaze Powder : un bloc de redstone cuit
-- donne 1 poudre). La redstone du depot au-dela de RESERVE_REDSTONE est
-- mise en blocs a l'etabli (9 -> 1) ; les blocs vont aux fours comme le
-- reste (CUIRE) et la poudre revient au depot. On vise LIMITE_POUDRE
-- poudres (poudre + blocs en route comptes). Les yeux de l'Ender (modem
-- Ender, plus tard les hotes GPS) puisent dans cette poudre des la
-- premiere. RESERVE_REDSTONE : redstone gardee pour les ordinateurs et
-- lecteurs (1 a 2 chacun) ; au-dela, tout devient poudre.
K.BLOC_REDSTONE = "minecraft:redstone_block"
K.POUDRE = "minecraft:blaze_powder"
K.RESERVE_REDSTONE = 16
K.LIMITE_POUDRE = 128
K.GRILLE_BLOC = { 1, 2, 3, 5, 6, 7, 9, 10, 11 }

-- Redstone gardee au depot : la reserve des ordinateurs, plus (tant que la
-- gardienne attend de fabriquer le Geo Scanner) de quoi le faire : sans cela,
-- tout ce qui depasse la reserve devient poudre de blaze.
K.RATIO_REDSTONE = 2        -- redstone restante >= 2 x la poudre (decision de Frank, 23 dec.)
K.PLANCHER_REDSTONE = 64    -- et jamais sous 64 apres conversion
K.REDSTONE_SCANNER = 30     -- 3 blocs (27) + modem filaire (1) + observateur (2)
function K.reserveRedstone()
  if K.scannerVoulu() then
    return K.RESERVE_REDSTONE + K.REDSTONE_SCANNER
  end
  return K.RESERVE_REDSTONE
end

local function poudreDeBlaze()
  if not atelierActif() or etat.cuisson then return end
  for _ = 1, 4 do
    if slotsLibres() < 3 then return end
    orienter(2)
    local redstone = compterDans("front", estNom(K.REDSTONE))
    if redstone == nil then return end
    local enRoute = (compterDans("front", estNom(K.POUDRE)) or 0)
      + (compterDans("front", estNom(K.BLOC_REDSTONE)) or 0)
      + compterInventaire(estNom(K.POUDRE)) + compterInventaire(estNom(K.BLOC_REDSTONE))
    orienter(1)
    enRoute = enRoute + (compterDans("front", estNom(K.BLOC_REDSTONE)) or 0)
    -- 7 blocs au plus par fabrication : 9 x 7 redstone tiennent en une pile
    -- la redstone revient bien plus souvent que la poudre dans les recettes :
    -- apres conversion, il en reste au moins RATIO fois la poudre (blocs en
    -- route compris), et au moins le plancher
    local plancher = math.max(K.reserveRedstone(), K.PLANCHER_REDSTONE)
    local nb = math.min(7, math.floor((redstone - plancher) / 9),
      math.floor((redstone - K.RATIO_REDSTONE * enRoute) / (9 + K.RATIO_REDSTONE)),
      K.LIMITE_POUDRE - enRoute)
    if nb <= 0 then return end
    if not avoir(K.REDSTONE, 9 * nb) then return end
    local grille = {}
    for _, g in ipairs(K.GRILLE_BLOC) do grille[g] = K.REDSTONE end
    local ok, err = fabriquer(grille, nb, "bloc(s) de redstone")
    if not ok then journal("Atelier : " .. tostring(err)); return end
  end
end

-- Quartz de l'Overworld : 4 fragments (mod Sky's Overworld Quartz) -> 1
-- quartz a l'etabli, tant que le depot a moins de K.LIMITE_QUARTZ quartz.
-- Recette posee en 2x2 (cases 1, 2, 5, 6), valable en forme ou sans forme.
-- Nom des fragments lu dans le depot ; rien a faire sans le mod.
local function quartzDeFragments()
  if not atelierActif() or etat.cuisson then return end
  for _ = 1, 4 do
    if slotsLibres() < 3 then return end
    orienter(2)
    local ok, contenu = pcall(peripheral.call, "front", "list")
    if not ok or type(contenu) ~= "table" then return end
    local nom, fragments, quartz = nil, 0, 0
    for _, it in pairs(contenu) do
      if K.estFragment(it.name) then nom = it.name; fragments = fragments + it.count end
      if it.name == K.QUARTZ then quartz = quartz + it.count end
    end
    if not nom then return end
    -- 16 fabrications au plus : 4 fragments par fabrication tiennent en une pile
    local nb = math.min(16, math.floor(fragments / 4), K.LIMITE_QUARTZ - quartz)
    if nb <= 0 then return end
    if not avoir(nom, 4 * nb) then return end
    local ok2, err = fabriquer({ [1] = nom, [2] = nom, [5] = nom, [6] = nom }, nb, "quartz")
    if not ok2 then journal("Atelier : " .. tostring(err)); return end
  end
end

-- Pose le bloc `nom` sous la tortue (creuse ce qui est la : terre, sable).
local function poserDessous(nom)
  local vu, bloc = turtle.inspectDown()
  if vu and bloc.name == nom then return true end
  local slot = trouverItem(nom)
  if not slot then return false, "plus de " .. nom .. " sur moi" end
  if vu and not estLiquide(bloc.name) and not turtle.digDown() then
    return false, "impossible de creuser sous l'emplacement (" .. bloc.name .. ")"
  end
  turtle.select(slot)
  local pose, raison = turtle.placeDown()
  turtle.select(1)
  if not pose then return false, "pose refusee : " .. tostring(raison) end
  journal("Pose : " .. nom)
  return true
end

-- Au-dessus du lecteur : met la disquette et y ecrit les programmes.
-- role : role des tortues neuves a installer (son programme <role>.lua,
-- porte par la pionniere, est copie sur la disquette).
local function ecrireDisquette(role)
  local ok, present = pcall(peripheral.call, "bottom", "isDiskPresent")
  if not (ok and present) then
    local slot = trouverItem(K.DISQUETTE)
    if not slot then return false, "plus de disquette sur moi" end
    turtle.select(slot)
    turtle.dropDown(1)
    turtle.select(1)
  end
  local chemin
  for _ = 1, 20 do
    local ok2, c = pcall(peripheral.call, "bottom", "getMountPath")
    if ok2 and c then chemin = c; break end
    sleep(0.1)
  end
  if not chemin then return false, "la disquette ne se monte pas" end
  local function ecrire(nom, texte)
    local f = fs.open(chemin .. "/" .. nom, "w")
    if not f then return false end
    f.write(texte)
    f.close()
    return true
  end
  local function copier(nom)
    if not fs.exists("/" .. nom) then return false end
    local f = fs.open("/" .. nom, "r")
    local t = f.readAll()
    f.close()
    return ecrire(nom, t)
  end
  -- La disquette (125 000 octets) ne peut pas porter tous les programmes de
  -- role a la fois : on retire ceux des autres roles (la tortue neuve n'en
  -- installe qu'un) avant d'ecrire, ce qui libere aussi une disquette
  -- deja pleine.
  for _, autre in ipairs({"pionniere", "bucheronne", "fermiere", "mineuse"}) do
    if autre ~= role and fs.exists(chemin .. "/" .. autre .. ".lua") then
      fs.delete(chemin .. "/" .. autre .. ".lua")
    end
  end
  if not role and fs.exists(chemin .. "/role_tortue") then
    fs.delete(chemin .. "/role_tortue")
  end
  if not copier("central.lua") then return false, "ecriture de central.lua impossible" end
  copier("maj.lua")
  copier("radio.lua")
  if role then
    if not copier(role .. ".lua") then
      return false, "il me manque le programme " .. role .. ".lua : tape 'maj'"
    end
    if not ecrire("role_tortue", role .. "\n") then
      return false, "ecriture du role sur la disquette impossible"
    end
  end
  if not ecrire("startup.lua", K.STARTUP_DISQUETTE) then
    return false, "ecriture du startup de la disquette impossible"
  end
  pcall(peripheral.call, "bottom", "setDiskLabel", "central")
  journal("Disquette du central ecrite")
  return true
end

-- Galerie de secours, quand le puits est epuise : un tunnel horizontal part
-- du puits (0, y, 1) vers l'avant (+z), a K.GALERIE_COBBLE_Y, et la tortue
-- mine en passant la stone de gauche, de droite et de devant (3 cobblestone
-- par case). La longueur creusee est gardee (etat.cobbleGalerie) : d'une
-- sortie a l'autre elle repart du bout. Quand un niveau est fini (K.GALERIE_
-- COBBLE_LONG cases, pour rester dans la zone chargee) ou bloque, elle passe
-- au niveau suivant (K.GALERIE_COBBLE_ECART plus bas). z >= 1 : jamais sous
-- la base ni la ferme (z <= 0) ; x = 0 + les cotes : loin des cavites (y = -1).
K.GALERIE_COBBLE_Y = -8
K.GALERIE_COBBLE_LONG = 20
K.GALERIE_COBBLE_ECART = 4
K.GALERIE_COBBLE_NIVEAUX = 4
function K.galerieCobble()
  local g = etat.cobbleGalerie or { k = 0, n = 0 }
  etat.cobbleGalerie = g
  local function plein()
    return compterInventaire(estNom(K.COBBLE)) >= 64 or slotsLibres() < 2
  end
  local function carburantOk()
    return carburantIllimite()
      or turtle.getFuelLevel() > (-etat.y) + etat.z + MARGE_CARBURANT
  end
  while g.k < K.GALERIE_COBBLE_NIVEAUX and not plein() and carburantOk() do
    local y = K.GALERIE_COBBLE_Y - K.GALERIE_COBBLE_ECART * g.k
    local atteint = allerAxe("y", y)
    if atteint then atteint = allerAxe("z", 1 + g.n) end
    local bloque = not atteint     -- niveau inaccessible : on passe au suivant
    while atteint and not bloque and g.n < K.GALERIE_COBBLE_LONG and not plein() and carburantOk() do
      local okP, errP = allerAxe("z", etat.z + 1)
      if not okP then
        bloque = true       -- niveau abandonne, pas la sortie
      else
        g.n = g.n + 1
        sauver()
        for _, d in ipairs({ 1, 3 }) do
          orienter(d)
          local x, z = etat.x + K.DX[etat.dir], etat.z + K.DZ[etat.dir]
          local vu, bloc = turtle.inspect()
          if vu and bloc.name == K.PIERRE and not estProtege(x, etat.y, z) then turtle.dig() end
        end
        orienter(0)
        local vu, bloc = turtle.inspect()
        if vu and bloc.name == K.PIERRE then turtle.dig() end
      end
    end
    if bloque or g.n >= K.GALERIE_COBBLE_LONG then
      g.k, g.n = g.k + 1, 0
      sauver()
    end
    -- retour au puits par le tunnel (deja creuse), jamais par un nouveau trou
    if etat.z ~= 1 and not allerAxe("z", 1) then break end
  end
  return true
end

-- Sans cobblestone : creuse un puits juste devant la base (0, y, 1), dans
-- l'emprise de la carriere, et mine la stone autour de lui (les 4 cotes,
-- stone seulement : rien qui s'effondre) jusqu'a une pile de cobblestone,
-- PUITS_MAX blocs de profondeur, la roche-mere ou un inventaire plein.
-- Le puits reste ouvert : il sert de nouveau a la sortie suivante. Quand
-- ses parois sont toutes minees (etat.puitsVide), elle continue par une
-- galerie horizontale (K.galerieCobble).
local function minerCobble()
  local besoin = 2 * PUITS_MAX + MARGE_CARBURANT + 50
  refaireLePleinBase(besoin, CARBURANT_SABLE)
  if not carburantIllimite() and turtle.getFuelLevel() < besoin then
    return false, ("carburant trop bas pour miner (%d / %d)"):format(turtle.getFuelLevel(), besoin)
  end
  journal("Pas de cobblestone : je vais en miner devant la base")
  local n0 = compterInventaire(estNom(K.COBBLE))
  sortieAtelier()
  local ok, err = allerAxe("z", 1)
  local fini = etat.puitsVide == true
  local auFond = false
  while ok and not fini do
    if etat.y <= -2 then
      for _ = 1, 4 do
        local x, z = etat.x + K.DX[etat.dir], etat.z + K.DZ[etat.dir]
        local vu, bloc = turtle.inspect()
        if vu and bloc.name == K.PIERRE and not estProtege(x, etat.y, z) then turtle.dig() end
        tournerDroite()
      end
    end
    fini = compterInventaire(estNom(K.COBBLE)) >= 64 or slotsLibres() < 2
      or etat.y <= -PUITS_MAX
    auFond = etat.y <= -PUITS_MAX
    if not fini then
      ok, err = allerAxe("y", etat.y - 1)
      if not ok and err == "roche-mere" then ok, err, fini, auFond = true, nil, true, true end
    end
  end
  -- le puits est descendu jusqu'au bout et n'a presque rien donne : epuise
  if ok and not etat.puitsVide and auFond
      and compterInventaire(estNom(K.COBBLE)) - n0 < 8 then
    etat.puitsVide = true
    sauver()
    journal("Puits de cobblestone epuise : galerie horizontale")
  end
  if ok and etat.puitsVide and compterInventaire(estNom(K.COBBLE)) < 64 and slotsLibres() >= 2 then
    ok, err = K.galerieCobble()
  end
  local n = compterInventaire(estNom(K.COBBLE))
  journal(("Cobblestone : %d (+%d), retour a la base"):format(n, n - n0))
  if not finSortie(ok, err) then return false, "retour du puits impossible" end
  if n - n0 <= 0 then return false, "pas de stone dans le puits (" .. tostring(err or "rien") .. ")" end
  return true
end

-- Stone pour fabriquer : en a-t-elle assez (p, au depot et sur elle) ?
-- Sinon : attendre la cuisson, ou miner de la cobblestone.
-- Renvoie true, ou false, la raison et attendre.
local function assurerPierre(pierre, p)
  if p >= pierre then return true end
  -- en attente si les fours tournent ou si elle a de la cobblestone a
  -- cuire (elle passe apres le reste, dans un four libre)
  if etat.cuisson or compterInventaire(estNom(K.COBBLE)) > reserveCobble() then
    return false, ("stone en cuisson : %d / %d"):format(p, pierre), true
  end
  local okM, errM = minerCobble()
  if okM then
    deposer()
    return false, ("cobblestone minee, stone a cuire : %d / %d"):format(p, pierre), true
  end
  return false, ("pas assez de stone : %d / %d, et %s"):format(p, pierre, errM), false
end

-- Modem sans fil (8 stone + 1 perle de l'Ender), pose contre le cote
-- gauche de l'ordinateur, en (-1, 0, -2) : pas sur le dessus, la couche
-- y = 1 sert de passage. La tortue se met en (-2, 0, -2), tournee vers
-- l'ordinateur, et pose le modem devant elle : il s'accroche a l'ordinateur,
-- qui le detecte tout seul (registre des tortues actif).
K.MODEM = "computercraft:wireless_modem_normal"
K.PERLE = "minecraft:ender_pearl"
-- Perle a utiliser : une vraie perle de l'Ender d'abord, sinon une perle
-- de liane (Ender Tendril, recoltee par la fermiere ; la recette du modem
-- accepte toute perle du tag ender_pearls). Devant : le coffre de depot.
function K.chercherPerle()
  local function tendril(nom) return nom:find("tendril") and nom:find("pearl") end
  if compterInventaire(estNom(K.PERLE)) + (compterDans("front", estNom(K.PERLE)) or 0) > 0 then
    return K.PERLE
  end
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and tendril(d.name) then return d.name end
  end
  local ok, contenu = pcall(peripheral.call, "front", "list")
  if ok and type(contenu) == "table" then
    for _, it in pairs(contenu) do
      if tendril(it.name) then return it.name end
    end
  end
  return K.PERLE
end
K.GRILLE_MODEM = { [1] = K.PIERRE, [2] = K.PIERRE, [3] = K.PIERRE,
                       [5] = K.PIERRE, [6] = K.PERLE, [7] = K.PIERRE,
                       [9] = K.PIERRE, [10] = K.PIERRE, [11] = K.PIERRE }

-- Numero de l'ordinateur pose dessous : il ne l'a qu'une fois demarre.
function K.numeroDessous()
  for _ = 1, 20 do
    local ok, n = pcall(peripheral.call, "bottom", "getID")
    if ok and type(n) == "number" and n >= 0 then return n end
    sleep(0.25)
  end
  return nil
end

local function installerModem(c)
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  -- avec une perle, elle en fabrique un neuf : un modem deja porte peut
  -- etre le sien (liaison avec le central)
  local perle = K.chercherPerle()
  local aModem = stock(K.MODEM) > 0 and stock(perle) == 0
  if not aModem then
    if stock(perle) == 0 then
      return false, "il me manque 1 perle de l'Ender (Ender Pearl) pour le modem", false
    end
    local okP, raisonP, attendreP = assurerPierre(8, stock(K.PIERRE))
    if not okP then return false, raisonP, attendreP end
    if not (avoir(perle, 1) and avoir(K.PIERRE, 8)) then
      return false, "je n'arrive pas a prendre la perle et la stone au depot", false
    end
    local grille = {}
    for c, n in pairs(K.GRILLE_MODEM) do grille[c] = (n == K.PERLE) and perle or n end
    local ok, err = fabriquer(grille, 1, "modem sans fil")
    if not ok then return false, err, false end
  elseif not avoir(K.MODEM, 1) then
    return false, "je n'arrive pas a prendre le modem au depot", false
  end

  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.Z_ORDI) end
  if ok then ok, err = allerAxe("x", -2) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    orienter(1)
    local vu, bloc = turtle.inspect()
    if not (vu and bloc.name == K.MODEM) then
      if vu and not estLiquide(bloc.name) then turtle.dig() end
      local slot = trouverItem(K.MODEM)
      if not slot then
        ok, err = false, "plus de modem sur moi"
      else
        turtle.select(slot)
        local pose, raison = turtle.place()
        turtle.select(1)
        if not pose then ok, err = false, "pose du modem refusee : " .. tostring(raison) end
      end
    end
  end
  if ok then
    c.modem = true
    ecrireCentral(c)
    journal("Modem sans fil pose contre l'ordinateur central")
    K.jalon("Modem du central pose")
    radioPermise = true
  end
  if not finSortie(ok, err) then return false, "retour du modem impossible", false end
  if not ok then return false, err, false end
  if radio.equiper() then signaler("modem equipe, je parle au central", true) end
  return true
end

-- Fabrique (si besoin) et pose l'ordinateur central. La tortue doit etre
-- a la base, atelier en place (etabli et coffre a cuire).
-- Renvoie true si le central est pose, sinon false, la raison, et
-- attendre = true s'il suffit d'attendre la cuisson (stone, verre).
local function installerCentral()
  if not CENTRAL then return false, "CENTRAL = false", false end
  local c = lireCentral()
  if c.ordi then
    if c.modem or not CENTRAL_MODEM then return true end
    return installerModem(c)
  end
  if not fs.exists("/central.lua") then
    return false, "il me manque le programme central.lua : tape 'maj'", false
  end
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  local ordis = stock(K.ORDI) > 0 and 0 or 1
  local lecteurs = (c.lecteur or stock(K.LECTEUR) > 0) and 0 or 1
  local pierre, redstone = 7 * (ordis + lecteurs), ordis + 2 * lecteurs
  -- sans disquette, elle la fabrique (papier du kit de Sugar Cane)
  local disquette = not c.disquette and not c.lecteur and stock(K.DISQUETTE) == 0
  local papier = stock(K.PAPIER) > 0 or stock(K.CANNE) >= 3
  if disquette and papier then redstone = redstone + 1 end
  local manque = {}
  if stock(K.REDSTONE) < redstone then
    manque[#manque + 1] = ("%d redstone"):format(redstone - stock(K.REDSTONE))
  end
  -- lecteur deja pose : la disquette peut y etre deja (coupure juste
  -- apres l'avoir inseree) ; ecrireDisquette le verifie sur place
  if disquette and not papier then
    manque[#manque + 1] = "1 disquette (Floppy Disk, ou 3 Sugar Cane)"
  end
  if #manque > 0 then
    return false, "il me manque " .. table.concat(manque, " et ")
      .. " (dans le coffre de depot)", false
  end
  local vitres = ordis > 0 and stock(K.VITRE) == 0
  if vitres and stock(K.VERRE) < 6 then
    return false, ("pas assez de verre : %d / 6"):format(stock(K.VERRE)), etat.cuisson == true
  end
  local okP, raisonP, attendreP = assurerPierre(pierre, stock(K.PIERRE))
  if not okP then return false, raisonP, attendreP end
  if disquette then
    local okD, errD = K.fabriquerDisquette()
    if not okD then return false, tostring(errD), false end
    redstone = redstone - 1
  end

  -- tout est la : on prend au depot ce qui manque sur la tortue
  local liste = {}
  if ordis == 0 then liste[#liste + 1] = { K.ORDI, 1 } end
  if lecteurs == 0 and not c.lecteur then liste[#liste + 1] = { K.LECTEUR, 1 } end
  if not c.disquette and stock(K.DISQUETTE) > 0 then liste[#liste + 1] = { K.DISQUETTE, 1 } end
  if pierre > 0 then liste[#liste + 1] = { K.PIERRE, pierre } end
  if redstone > 0 then liste[#liste + 1] = { K.REDSTONE, redstone } end
  if vitres then liste[#liste + 1] = { K.VERRE, 6 }
  elseif ordis > 0 then liste[#liste + 1] = { K.VITRE, 1 } end
  for _, l in ipairs(liste) do
    if not avoir(l[1], l[2]) then
      return false, ("je n'arrive pas a prendre %d %s au depot"):format(l[2], l[1]), false
    end
  end

  local ok, err = true, nil
  if vitres then ok, err = fabriquer(K.GRILLE_VITRE, 1, "vitres") end
  if ok and lecteurs > 0 then ok, err = fabriquer(K.GRILLE_LECTEUR, 1, "lecteur de disquette") end
  if ok and ordis > 0 then ok, err = fabriquer(K.GRILLE_ORDI, 1, "ordinateur") end
  if not ok then return false, err, false end

  -- pose : par le couloir des fours, puis derriere la base en y = 1
  sortieAtelier()
  ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.Z_LECTEUR) end
  if ok then ok, err = allerAxe("x", 0) end
  if ok and not c.lecteur then
    ok, err = poserDessous(K.LECTEUR)
    if ok then c.lecteur = true; ecrireCentral(c) end
  end
  if ok and not c.disquette then
    ok, err = ecrireDisquette()
    if ok then c.disquette = true; ecrireCentral(c) end
  end
  if ok then ok, err = allerAxe("z", K.Z_ORDI) end
  if ok then ok, err = poserDessous(K.ORDI) end
  if ok then
    pcall(peripheral.call, "bottom", "turnOn")
    c.id = K.numeroDessous()
    c.ordi = true
    ecrireCentral(c)
    journal(("Ordinateur central pose et allume (#%s)"):format(tostring(c.id)))
    K.jalon("Ordinateur central pose", "#" .. tostring(c.id))
  end
  if not finSortie(ok, err) then return false, "retour de l'ordinateur central impossible", false end
  if not ok then return false, err, false end
  if CENTRAL_MODEM then return installerModem(c) end
  return true
end

-- ---------------------------------------------------------------------
-- Modem Ender du central. Dans CC:Tweaked, un message passe a toute
-- distance (meme dimension) des que l'EMETTEUR OU le RECEPTEUR est un modem
-- Ender : un seul, sur le central, suffit pour entendre la pionniere au
-- fond avec son modem normal (WirelessNetwork.tryTransmit : receiver.
-- isInterdimensional()). Recette : 8 lingots d'or + 1 oeil de l'Ender
-- (poudre de blaze + perle). Elle remplace le modem normal du central.
-- Ce qui manque (or, oeil) n'arrete rien : le central parle deja avec le
-- modem normal, l'Ender viendra plus tard.
-- ---------------------------------------------------------------------
K.MODEM_ENDER = "computercraft:wireless_modem_advanced"
K.OR = "minecraft:gold_ingot"
K.OEIL = "minecraft:ender_eye"
K.OR_MODEM_ENDER = 8
K.GRILLE_MODEM_ENDER = { [1] = K.OR, [2] = K.OR, [3] = K.OR,
                             [5] = K.OR, [6] = K.OEIL, [7] = K.OR,
                             [9] = K.OR, [10] = K.OR, [11] = K.OR }

-- Met un modem Ender sur la tortue : celui du depot, sinon il le fabrique
-- (8 or + 1 oeil, l'oeil lui-meme fait d'une perle et d'une poudre de
-- blaze). Renvoie true, ou false et la raison de ce qui manque.
-- Un modem Ender equipe par erreur (ancien comportement de radio.equiper) :
-- le reprend dans l'inventaire (case vide selectionnee = retire l'amelioration),
-- puis remet le modem ordinaire.
function K.reprendreModemEnder()
  if not (turtle.getEquippedLeft and turtle.getEquippedRight) then return end
  for _, cote in ipairs({ "Left", "Right" }) do
    local it = turtle["getEquipped" .. cote]()
    if it and it.name == K.MODEM_ENDER then
      for s = 16, 1, -1 do
        if turtle.getItemCount(s) == 0 then
          turtle.select(s)
          local ok = turtle["equip" .. cote]()
          turtle.select(1)
          if ok then journal("Modem Ender equipe par erreur : repris dans l'inventaire") end
          break
        end
      end
    end
  end
  if radioPermise then radio.equiper() end
end

function K.avoirModemEnder()
  K.reprendreModemEnder()
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  if stock(K.MODEM_ENDER) > 0 then
    if not avoir(K.MODEM_ENDER, 1) then return false, "je n'arrive pas a prendre le modem Ender au depot" end
    return true
  end
  local perle
  if stock(K.OR) < K.OR_MODEM_ENDER then
    return false, ("il me manque de l'or (%d / %d lingots)"):format(stock(K.OR), K.OR_MODEM_ENDER)
  end
  if stock(K.OEIL) == 0 then
    perle = K.chercherPerle()
    if stock(perle) == 0 then return false, "il me manque 1 perle de l'Ender pour l'oeil" end
    if stock(K.POUDRE) == 0 then
      local rs = stock(K.REDSTONE)
      return false, ("il me manque 1 poudre de blaze pour l'oeil (redstone %d : il en faut plus de %d pour un premier bloc, cuit ensuite au four)")
        :format(rs, math.max(K.RESERVE_REDSTONE, K.PLANCHER_REDSTONE) + 9 - 1)
    end
  end
  if perle then
    if not (avoir(perle, 1) and avoir(K.POUDRE, 1)) then return false, "poudre ou perle introuvable au depot" end
    local ok, err = fabriquer({ [1] = perle, [2] = K.POUDRE }, 1, "oeil de l'Ender")
    if not ok then return false, tostring(err) end
  end
  if not (avoir(K.OR, K.OR_MODEM_ENDER) and avoir(K.OEIL, 1)) then
    return false, "or ou oeil introuvable au depot"
  end
  local ok, err = fabriquer(K.GRILLE_MODEM_ENDER, 1, "modem Ender")
  if not ok then return false, tostring(err) end
  return true
end

-- Oeil de l'Ender sur la tortue (au depot, sinon fabrique : perle + poudre de
-- blaze). Renvoie true, ou false et la raison.
function K.avoirOeil()
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  if stock(K.OEIL) > 0 then
    if avoir(K.OEIL, 1) then return true end
    return false, "je n'arrive pas a prendre l'oeil de l'Ender au depot"
  end
  local perle = K.chercherPerle()
  if not perle or stock(perle) == 0 then return false, "il me manque 1 perle de l'Ender pour l'oeil" end
  if stock(K.POUDRE) == 0 then return false, "il me manque 1 poudre de blaze pour l'oeil" end
  if not (avoir(perle, 1) and avoir(K.POUDRE, 1)) then return false, "poudre ou perle introuvable au depot" end
  local ok, err = fabriquer({ [1] = perle, [2] = K.POUDRE }, 1, "oeil de l'Ender")
  if not ok then return false, tostring(err) end
  return true
end

-- Controleur de chunks (Advanced Peripherals) : 4 lingots de fer, 4 redstone
-- et 1 oeil de l'Ender. La disposition exacte n'est pas verifiee en jeu : fer
-- aux coins puis, si l'etabli la refuse, fer sur les cotes.
function K.grillesControleur()
  local F, R, E = K.FER, K.REDSTONE, K.OEIL
  return {
    { [1] = F, [2] = R, [3] = F, [5] = R, [6] = E, [7] = R, [9] = F, [10] = R, [11] = F },
    { [1] = R, [2] = F, [3] = R, [5] = F, [6] = E, [7] = F, [9] = R, [10] = F, [11] = R },
  }
end
function K.fabriquerControleur()
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  if trouverItem(K.CONTROLEUR) then return true end
  if stock(K.CONTROLEUR) > 0 then
    if avoir(K.CONTROLEUR, 1) then return true end
    return false, "je n'arrive pas a prendre le controleur de chunks au depot"
  end
  if stock(K.FER) < 4 then
    return false, ("il me manque du fer pour le controleur de chunks (%d / 4 lingots)"):format(stock(K.FER))
  end
  if stock(K.REDSTONE) < 4 then
    return false, ("il me manque de la redstone pour le controleur de chunks (%d / 4)"):format(stock(K.REDSTONE))
  end
  local ok, raison = K.avoirOeil()
  if not ok then return false, raison end
  local derniere
  for _, grille in ipairs(K.grillesControleur()) do
    if not (avoir(K.FER, 4) and avoir(K.REDSTONE, 4) and avoir(K.OEIL, 1)) then
      return false, "fer, redstone ou oeil introuvables au depot"
    end
    local okF, err = fabriquer(grille, 1, "controleur de chunks")
    if okF and trouverItem(K.CONTROLEUR) then return true end
    derniere = err
  end
  return false, tostring(derniere or "fabrication du controleur de chunks refusee")
end

function K.modemEnder()
  local c = lireCentral()
  if not (CENTRAL_ENDER and c.ordi and c.modem) or c.ender then return end
  if not atelierActif() then return end
  local function manque(raison)
    if raison ~= etat.raisonEnder then
      etat.raisonEnder = raison
      sauver()
      journal("Modem Ender du central : " .. raison)
    end
  end
  local ok0, raison0 = K.avoirModemEnder()
  if not ok0 then return manque(raison0) end
  etat.raisonEnder = nil
  sauver()

  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.Z_ORDI) end
  if ok then ok, err = allerAxe("x", -2) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    orienter(1)
    local vu, bloc = turtle.inspect()
    if vu and bloc.name == K.MODEM_ENDER then
      journal("Le modem du central est deja un modem Ender")
    elseif vu and bloc.name ~= K.MODEM then
      ok, err = false, "bloc inattendu a la place du modem : " .. bloc.name
    else
      -- le modem normal est repris (il reste sur elle) et remplace
      if vu and not turtle.dig() then
        ok, err = false, "impossible de reprendre le modem normal"
      else
        local slot = trouverItem(K.MODEM_ENDER)
        if not slot then
          ok, err = false, "plus de modem Ender sur moi"
        else
          turtle.select(slot)
          local pose, raison = turtle.place()
          turtle.select(1)
          if not pose then ok, err = false, "pose du modem Ender refusee : " .. tostring(raison) end
        end
      end
    end
  end
  if ok then
    c.ender = true
    ecrireCentral(c)
    journal("Modem Ender pose sur le central : portee illimitee")
    K.jalon("Modem Ender pose sur le central")
  end
  if not finSortie(ok, err) then return false end
  if not ok then manque(tostring(err)) end
  -- le modem normal repris (et l'oeil en trop) retournent au depot
  deposer()
end

-- ---------------------------------------------------------------------
-- Geo Scanner : fabrication par la gardienne (atelier de la base)
--
-- Recette (Advanced Peripherals 0.7.62b, verifiee dans le jar) :
--   scanner  = 4 diamants + 1 modem filaire (bloc) + 1 boitier de peripherique
--              + 1 observateur + 2 blocs de redstone
--   boitier  = 4 lingots de fer + 4 barreaux de fer + 1 bloc de redstone
--   barreaux = 6 lingots de fer -> 16
--   modem filaire = 8 stone + 1 redstone, puis en bloc (sans forme)
--   observateur   = 6 cobblestone + 2 redstone + 1 quartz
-- Tout vient du depot ; ce qui est deja fabrique (un boitier, des barreaux...)
-- est utilise tel quel. Fer : 10 lingots (K.FER_SCANNER) ; une fois fabrique,
-- le scanner passe par le coffre jumeau (voir K.jumeauService).
-- ---------------------------------------------------------------------
K.GEO_FABRIQUER = true
K.FER_SCANNER = 10
K.GEO_NOMS = {
  filaire = "computercraft:wired_modem", filairePlein = "computercraft:wired_modem_full",
  barres = "minecraft:iron_bars", boitier = "advancedperipherals:peripheral_casing",
  observateur = "minecraft:observer", bloc = "minecraft:redstone_block",
}

-- Met un scanner sur la tortue (inventaire) : le sien, celui du depot, sinon
-- le fabrique. Renvoie true, ou false et la raison de ce qui manque.
function K.avoirScanner()
  local N = K.GEO_NOMS
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  if compterInventaire(estNom(K.SCANNER)) > 0 then return true end
  if stock(K.SCANNER) > 0 then
    if avoir(K.SCANNER, 1) then return true end
    return false, "je n'arrive pas a prendre le scanner au depot"
  end
  -- ce qu'il reste a fabriquer, et les matieres premieres qu'il faut pour cela
  local filaire = stock(N.filairePlein) == 0
  local faireFilaire = filaire and stock(N.filaire) == 0
  local boitier = stock(N.boitier) == 0
  local barres = boitier and stock(N.barres) < 4
  local observateur = stock(N.observateur) == 0
  local blocs = 2 + (boitier and 1 or 0)
  local aFaire = math.max(0, blocs - stock(N.bloc))
  local besoin = {
    { K.DIAMANT, 4, "diamants" },
    { K.FER, (boitier and 4 or 0) + (barres and 6 or 0), "lingots de fer" },
    { K.PIERRE, faireFilaire and 8 or 0, "stone" },
    { K.REDSTONE, 9 * aFaire + (faireFilaire and 1 or 0) + (observateur and 2 or 0)
        + K.RESERVE_REDSTONE, "redstone (reserve de " .. K.RESERVE_REDSTONE .. " comprise)" },
    { K.COBBLE, observateur and 6 or 0, "cobblestone" },
    { K.QUARTZ, observateur and 1 or 0, "quartz" },
  }
  local manque = {}
  for _, b in ipairs(besoin) do
    if b[2] > 0 and stock(b[1]) < b[2] then
      manque[#manque + 1] = ("%d %s (%d)"):format(b[2], b[3], stock(b[1]))
    end
  end
  if #manque > 0 then return false, "il me manque " .. table.concat(manque, ", ") end

  local function faire(grille, nb, quoi)
    local need = {}
    for _, nom in pairs(grille) do need[nom] = (need[nom] or 0) + nb end
    for nom, n in pairs(need) do
      if not avoir(nom, n) then return false, "introuvable au depot : " .. nom end
    end
    return fabriquer(grille, nb, quoi)
  end
  local ok, err
  local P, R, C = K.PIERRE, K.REDSTONE, K.COBBLE
  if faireFilaire then
    ok, err = faire({ [1] = P, [2] = P, [3] = P, [5] = P, [6] = R, [7] = P,
      [9] = P, [10] = P, [11] = P }, 1, "modem filaire")
    if not ok then return false, err end
  end
  if filaire then
    ok, err = faire({ [1] = N.filaire }, 1, "modem filaire (bloc)")
    if not ok then return false, err end
  end
  if aFaire > 0 then
    local g = {}
    for _, c in ipairs(K.GRILLE_BLOC) do g[c] = R end
    ok, err = faire(g, aFaire, "bloc(s) de redstone")
    if not ok then return false, err end
  end
  if barres then
    local F = K.FER
    ok, err = faire({ [1] = F, [2] = F, [3] = F, [5] = F, [6] = F, [7] = F }, 1, "barreaux de fer")
    if not ok then return false, err end
  end
  if boitier then
    local F, B = K.FER, N.barres
    ok, err = faire({ [1] = F, [2] = B, [3] = F, [5] = B, [6] = N.bloc, [7] = B,
      [9] = F, [10] = B, [11] = F }, 1, "boitier de peripherique")
    if not ok then return false, err end
  end
  if observateur then
    ok, err = faire({ [1] = C, [2] = C, [3] = C, [5] = R, [6] = R, [7] = K.QUARTZ,
      [9] = C, [10] = C, [11] = C }, 1, "observateur")
    if not ok then return false, err end
  end
  local D = K.DIAMANT
  ok, err = faire({ [1] = D, [2] = N.filairePlein, [3] = D, [5] = D, [6] = N.boitier, [7] = D,
    [9] = N.bloc, [10] = N.observateur, [11] = N.bloc }, 1, "Geo Scanner")
  if not ok then return false, err end
  return true
end

function K.scannerGeo()
  if not K.scannerVoulu() or not atelierActif() then return end
  local ok, raison = K.avoirScanner()
  if not ok then
    if raison ~= etat.raisonScanner then
      etat.raisonScanner = raison
      sauver()
      journal("Geo Scanner : " .. tostring(raison))
    end
    return
  end
  etat.raisonScanner = nil
  etat.scannerFait = true
  sauver()
  journal("Geo Scanner pret : il partira par le coffre Ender jumeau")
  K.jalon("Geo Scanner fabrique")
end

-- ---------------------------------------------------------------------
-- Usine a tortues (brique 5) : `pionniere tortue [role]`
--
-- Fabrique une Mining Turtle (tortue + pioche en diamant) et la pose dans
-- le « berceau », en (0, 0, -4), juste derriere le lecteur de disquette du
-- central. Elle lui donne CHARBON_TORTUE charbons et l'allume : la
-- disquette du lecteur voisin lui installe son programme (<role>.lua),
-- son role et son nom (ex. fermiere-12).
--
--   vue de dessus (y = 0) :   z = 0   [TORTUE]   la base
--                             z = -1  [depot]
--                             z = -2  [central] [modem a gauche]
--                             z = -3  [lecteur]
--                             z = -4  [berceau]  la tortue neuve
--
-- Recettes (tout vient du depot, ou de l'inventaire) :
--   tortue    = 7 lingots de fer + 1 ordinateur + 1 coffre
--   ordinateur = 7 stone + 1 redstone + 1 vitre (comme le central)
--   coffre    = 8 planches (2 buches)
--   pioche    = 3 diamants + 2 batons (1 buche)
-- Un coffre, une pioche en diamant, un ordinateur ou des planches deja
-- au depot sont utilises tels quels.
-- ---------------------------------------------------------------------
K.ROLE_TORTUE = "fermiere"     -- role par defaut des tortues fabriquees
K.VEILLE_ATTENTE = 600         -- s entre deux passages de `pionniere atelier veille`
K.CHARBON_TORTUE = 16          -- charbons donnes a la tortue neuve
-- Dotation par role : items du depot donnes a la tortue neuve (motif du nom)
K.DOTATION = {
  fermiere = { "tendril_seed" },   -- graines d'Ender Tendril, toutes
  bucheronne = { "minecraft:oak_sapling", "minecraft:dirt" },   -- pousses de chene et terre (sol des arbres)
}
K.Z_BERCEAU = -4
K.TORTUE = "computercraft:turtle_normal"
K.FER = "minecraft:iron_ingot"
K.COFFRE = "minecraft:chest"
K.PIOCHE = "minecraft:diamond_pickaxe"
K.DIAMANT = "minecraft:diamond"
K.BATON = "minecraft:stick"
K.FICHIER_USINE = "usine"      -- progression de l'usine

K.GRILLE_PIOCHE = { [1] = K.DIAMANT, [2] = K.DIAMANT, [3] = K.DIAMANT,
                        [6] = K.BATON, [10] = K.BATON }
K.GRILLE_TORTUE = { [1] = K.FER, [2] = K.FER, [3] = K.FER,
                        [5] = K.FER, [6] = K.ORDI, [7] = K.FER,
                        [9] = K.FER, [10] = K.COFFRE, [11] = K.FER }
-- tortue a gauche, pioche a droite : la pioche est montee sur la tortue
K.GRILLE_MINEUSE = { [1] = K.TORTUE, [2] = K.PIOCHE }

local function lireUsine()
  if not fs.exists(K.FICHIER_USINE) then return {} end
  local f = fs.open(K.FICHIER_USINE, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return type(t) == "table" and t or {}
end

local function ecrireUsine(u)
  local f = fs.open(K.FICHIER_USINE, "w")
  f.write(textutils.serialize(u))
  f.close()
end

-- Nombre de tortues de base pas encore fabriquees (K.ROLES_BASE).
function K.rolesRestants()
  local u = lireUsine()
  local n = 0
  for _, r in ipairs(K.ROLES_BASE) do
    if not (u.roles and u.roles[r]) then n = n + 1 end
  end
  return n
end

-- Planches d'une buche : minecraft:<bois>_log -> minecraft:<bois>_planks
local function planchesDe(buche)
  local bois = buche:match("^minecraft:stripped_(.+)_log$") or buche:match("^minecraft:(.+)_log$")
  return bois and ("minecraft:" .. bois .. "_planks") or nil
end

-- Contenu du depot (derriere) : { nom = nombre }
local function contenuDepot()
  orienter(2)
  local r = {}
  local ok, contenu = pcall(peripheral.call, "front", "list")
  if ok and type(contenu) == "table" then
    for _, it in pairs(contenu) do r[it.name] = (r[it.name] or 0) + it.count end
  end
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d then r[d.name] = (r[d.name] or 0) + d.count end
  end
  return r
end

-- ---------------------------------------------------------------------
-- Kit de la prochaine colonie : un Bucket, un Storage Controller et 2 Solar
-- Generators avec leurs cables (K.colonieSolaire, plus bas)
--
-- La gardienne en garde un exemplaire de chacun au depot. Elle ne prend que
-- ce qui depasse les reserves de la base, apres le Geo Scanner. S'il ne
-- manque que du bois, buchesDuDepot met de cote les buches qu'il faut.
--
-- Recettes (Storage Controller et Drawer : jar Functional Storage 1.5.7) :
--   Bucket             = 3 lingots de fer
--   Storage Controller = 2 Drawers 1x1 + 2 blocs de quartz + 1 comparateur
--                        + 4 stone
--   Drawer 1x1         = 8 planches + 1 coffre
--   comparateur        = 3 torches de redstone + 1 quartz + 3 stone
-- soit 9 buches, 9 quartz, 7 stone et 3 redstone. Ce qui est deja fabrique
-- (fabrication interrompue) est utilise tel quel.
-- ---------------------------------------------------------------------
K.COLONIE = true              -- false : ne prepare pas le kit de colonie
K.STORAGE_CONTROLLER = "functionalstorage:storage_controller"
K.COLONIE_QUARTZ_GARDE = 4    -- quartz laisse au depot
K.COLONIE_STONE_GARDEE = 16   -- stone laissee au depot (plafond : PIERRE_VOULUE)

-- Buches que buchesDuDepot laisse au depot pour les Drawers du massif.
function K.buchesPourDrawers()
  local b = K.buchesNouveau()
  if b > 0 then return b end
  if K.depotControleur() and not (etat.stock and etat.stock.plein) then return K.STOCK_BUCHES end
  return 0
end

-- Fabrique grille x nb en prenant les ingredients au depot.
function K.fabriquerDuDepot(grille, nb, quoi)
  local besoin = {}
  for _, nom in pairs(grille) do besoin[nom] = (besoin[nom] or 0) + nb end
  for nom, k in pairs(besoin) do
    if not avoir(nom, k) then return false, "introuvable au depot : " .. nom end
  end
  return fabriquer(grille, nb, quoi)
end

-- Le seau de rechange. Renvoie true, ou false et la raison.
function K.colonieSeau(n)
  -- un sur la tortue + un pour la colonie (plein de lave, il compte aussi)
  if n("minecraft:bucket") + n("minecraft:lava_bucket") >= 2 then return true end
  local F = K.FER
  if n(F) < K.FER_RESERVE + 3 then
    return false, ("Bucket : il manque lingots de fer %d/%d"):format(n(F), K.FER_RESERVE + 3)
  end
  return K.fabriquerDuDepot({ [1] = F, [3] = F, [6] = F }, 1, "Bucket")
end

-- Le Storage Controller. Renvoie true, ou false et la raison.
function K.colonieControleur(n, stock)
  if n(K.STORAGE_CONTROLLER) >= 1 then return true end
  local Q, P, R, C = K.QUARTZ, K.PIERRE, K.REDSTONE, K.COFFRE
  local BLOC, COMP, TORCHE = "minecraft:quartz_block", "minecraft:comparator", "minecraft:redstone_torch"
  -- l'essence la mieux fournie (buches + planches)
  local bois, mieux = "oak", -1
  for b in pairs(K.BOIS_DRAWER) do
    local k = 4 * n("minecraft:" .. b .. "_log") + n("minecraft:" .. b .. "_planks")
    if k > mieux then bois, mieux = b, k end
  end
  local buche, W = "minecraft:" .. bois .. "_log", "minecraft:" .. bois .. "_planks"
  local drawer = "functionalstorage:" .. bois .. "_1"

  -- ce qu'il reste a fabriquer
  local comp = n(COMP) < 1
  local drawers = math.max(0, 2 - n(drawer))
  local coffres = math.max(0, drawers - n(C))
  local blocs = math.max(0, 2 - n(BLOC))
  local torches = comp and math.max(0, 3 - n(TORCHE)) or 0
  local batons = n(K.BATON) < torches and 1 or 0
  local planches = 8 * drawers + 8 * coffres + 2 * batons
  local buches = math.ceil(math.max(0, planches - n(W)) / 4)

  local manque = {}
  local function exiger(quoi, a, besoin, garde)
    if besoin > 0 and a < besoin + garde then
      manque[#manque + 1] = ("%s %d/%d"):format(quoi, a, besoin + garde)
    end
  end
  exiger("quartz", n(Q), 4 * blocs + (comp and 1 or 0), K.COLONIE_QUARTZ_GARDE)
  exiger("stone", n(P), 4 + (comp and 3 or 0), K.COLONIE_STONE_GARDEE)
  exiger("redstone", n(R), torches, K.reserveRedstone())
  local boisSeul = #manque == 0
  local total = 0
  for nom, k in pairs(stock) do if estBuche(nom) then total = total + k end end
  exiger("buches", total, buches, BUCHES_A_GARDER + K.buchesPourDrawers())
  exiger("buches de " .. bois, n(buche), buches, 0)
  if #manque > 0 then
    -- le charbon passe avant : rien de cote tant qu'il est bas
    etat.colonieBuches = boisSeul and (compterDans("top", estCombustible) or 0) >= K.CHARBON_BAS
      and buches or nil
    return false, "Storage Controller : il manque " .. table.concat(manque, ", ")
  end

  local anneau = function(centre)
    return { [1] = W, [2] = W, [3] = W, [5] = W, [6] = centre, [7] = W, [9] = W, [10] = W, [11] = W }
  end
  for _, e in ipairs({
    { buches, { [1] = buche }, "planches" },
    { coffres, anneau(nil), "coffre(s)" },
    { drawers, anneau(C), "Drawer(s) 1x1" },
    { batons, { [1] = W, [5] = W }, "batons" },
    { torches, { [1] = R, [5] = K.BATON }, "torche(s) de redstone" },
    { blocs, { [1] = Q, [2] = Q, [5] = Q, [6] = Q }, "bloc(s) de quartz" },
    { comp and 1 or 0, { [2] = TORCHE, [5] = TORCHE, [6] = Q, [7] = TORCHE,
      [9] = P, [10] = P, [11] = P }, "comparateur" },
    { 1, { [1] = P, [2] = BLOC, [3] = P, [5] = drawer, [6] = COMP, [7] = drawer,
      [9] = P, [10] = BLOC, [11] = P }, "Storage Controller" },
  }) do
    if e[1] > 0 then
      local ok, err = K.fabriquerDuDepot(e[2], e[1], e[3])
      if not ok then return false, "Storage Controller : " .. tostring(err) end
    end
  end
  return true
end

function K.kitColonie()
  if not (K.COLONIE and etat.gardienne) then return end
  if K.GEO_FABRIQUER and not etat.scannerFait then return end
  if not atelierActif() then return end      -- en dernier : elle se tourne
  etat.colonieBuches = nil
  local stock = contenuDepot()
  local function n(nom) return stock[nom] or 0 end
  local raisons = {}
  for _, f in ipairs({ K.colonieSeau, K.colonieControleur, K.colonieSolaire }) do
    local ok, raison = f(n, stock)
    if not ok then raisons[#raisons + 1] = raison end
  end
  local raison = #raisons > 0 and table.concat(raisons, " ; ") or "complet"
  -- au journal quand ce qui manque change, pas a chaque lingot
  local cle = raison:gsub("%d+/", ""):gsub("%(%d+%)", "")
  if cle ~= etat.raisonColonie then
    etat.raisonColonie = cle
    journal("Kit de colonie : " .. raison)
    if raison == "complet" then K.jalon("Kit de colonie complet") end
  end
  sauver()
  deposer()
end

-- Choisit le bois pour n planches : des planches deja la, sinon une sorte
-- de buche dont il y a assez. Renvoie planches, buche (ou nil), nb buches.
local function choisirBois(stock, n)
  for nom, k in pairs(stock) do
    if nom:match("^minecraft:.+_planks$") and k >= n then return nom, nil, 0 end
  end
  local buches = math.ceil(n / 4)
  for nom, k in pairs(stock) do
    local p = planchesDe(nom)
    if p and k >= buches then return p, nom, buches end
  end
  return nil
end

-- Prend n charbons dans le coffre du haut (pour la tortue neuve).
function K.estDotation(role, nom)
  for _, motif in ipairs(K.DOTATION[role] or {}) do
    if nom:find(motif, 1, true) then return true end
  end
  return false
end

-- Prend la dotation du role au depot (toutes les piles).
function K.prendreDotation(role)
  if not K.DOTATION[role] then return end
  for nom, n in pairs(contenuDepot()) do
    if K.estDotation(role, nom) then
      if nom == "minecraft:dirt" and K.nouveau() then n = math.min(n, K.TERRE_DOTATION) end
      local manque = n - compterInventaire(estNom(nom))
      if manque > 0 then prendreDuDepot(nom, manque) end
    end
  end
end

local function prendreCharbon(n)
  for _ = 1, 8 do
    local a = compterInventaire(estCombustible)
    if a >= n then break end
    local slot
    for s = 1, 16 do if turtle.getItemCount(s) == 0 then slot = s; break end end
    if not slot then break end
    turtle.select(slot)
    if not turtle.suckUp(math.min(64, n - a)) then break end
    -- objet etranger : emporte, on passe a la pile suivante
  end
  turtle.select(1)
  return math.min(compterInventaire(estCombustible), n)
end

-- Fabrique la Mining Turtle, etape par etape (chaque produit deja la est
-- garde). Renvoie true, ou false, la raison et attendre (cuisson).
local function fabriquerMineuse()
  local u = lireUsine()
  -- Apres un redemarrage au milieu d'une fabrication, des ingredients ou
  -- un produit (la pioche, par exemple) attendent encore dans le coffre a
  -- cuire : on les reprend d'abord (en gardant des cases libres) et on
  -- compte aussi ce que la tortue porte.
  viderTampon(8)
  local stock = contenuDepot()
  local function a(nom) return (stock[nom] or 0) + compterInventaire(estNom(nom)) end
  local tortue = a(K.TORTUE) > 0
  if tortue and u.equipee then return true end
  -- Redemarrage pendant l'assemblage de la Mining Turtle : la pioche a ete
  -- consommee, mais « equipee » n'a pas eu le temps d'etre ecrit.
  if tortue and u.mineuseEnCours and a(K.PIOCHE) == 0 then
    u.equipee, u.mineuseEnCours = true, nil
    ecrireUsine(u)
    return true
  end

  local ordi = not tortue and a(K.ORDI) == 0
  local coffre = not tortue and a(K.COFFRE) == 0
  local pioche = a(K.PIOCHE) == 0
  local batons = pioche and a(K.BATON) < 2
  local planches = (coffre and 8 or 0) + (batons and 2 or 0)
  local bois, buche, nbBuches
  if planches > 0 then bois, buche, nbBuches = choisirBois(stock, planches) end

  local manque = {}
  if not tortue and a(K.FER) < 7 then
    manque[#manque + 1] = ("%d lingots de fer"):format(7 - a(K.FER))
  end
  if ordi and a(K.REDSTONE) < 1 then manque[#manque + 1] = "1 redstone" end
  if pioche and a(K.DIAMANT) < 3 then
    manque[#manque + 1] = ("%d diamants (ou une pioche en diamant)"):format(3 - a(K.DIAMANT))
  end
  if planches > 0 and not bois then
    manque[#manque + 1] = ("%d buches d'une meme sorte"):format(math.ceil(planches / 4))
  end
  if #manque > 0 then
    return false, "il me manque " .. table.concat(manque, ", ") .. " (coffre de depot)", false
  end
  local vitres = ordi and a(K.VITRE) == 0
  if vitres and a(K.VERRE) < 6 then
    return false, ("pas assez de verre : %d / 6"):format(a(K.VERRE)), etat.cuisson == true
  end
  if ordi then
    local okP, raisonP, attendreP = assurerPierre(7, a(K.PIERRE))
    if not okP then return false, raisonP, attendreP end
  end

  -- tout est la : on prend d'un coup ce qui manque sur la tortue (apres
  -- une fabrication, elle reprend tout le coffre a cuire), puis on
  -- fabrique une recette apres l'autre
  local liste = {}
  if vitres then liste[#liste + 1] = { K.VERRE, 6 }
  elseif ordi then liste[#liste + 1] = { K.VITRE, 1 } end
  if ordi then
    liste[#liste + 1] = { K.PIERRE, 7 }
    liste[#liste + 1] = { K.REDSTONE, 1 }
  end
  if buche then liste[#liste + 1] = { buche, nbBuches }
  elseif planches > 0 then liste[#liste + 1] = { bois, planches } end
  if pioche then
    liste[#liste + 1] = { K.DIAMANT, 3 }
    if not batons then liste[#liste + 1] = { K.BATON, 2 } end
  else liste[#liste + 1] = { K.PIOCHE, 1 } end
  if tortue then liste[#liste + 1] = { K.TORTUE, 1 }
  else
    liste[#liste + 1] = { K.FER, 7 }
    if not ordi then liste[#liste + 1] = { K.ORDI, 1 } end
    if not coffre then liste[#liste + 1] = { K.COFFRE, 1 } end
  end
  for _, l in ipairs(liste) do
    if not avoir(l[1], l[2]) then
      return false, ("je n'arrive pas a prendre %d %s au depot"):format(l[2], l[1]), false
    end
  end
  local ok, err = true, nil
  if ordi then
    if vitres then ok, err = fabriquer(K.GRILLE_VITRE, 1, "vitres") end
    if ok then ok, err = fabriquer(K.GRILLE_ORDI, 1, "ordinateur") end
  end
  if ok and buche then
    ok, err = fabriquer({ [1] = buche }, nbBuches, "planches")
  end
  if ok and coffre then
    local g = {}
    for _, c in ipairs(K.GRILLE_FOUR) do g[c] = bois end
    ok, err = fabriquer(g, 1, "coffre")
  end
  if ok and batons then
    ok, err = fabriquer({ [1] = bois, [5] = bois }, 1, "batons")
  end
  if ok and pioche then
    ok, err = fabriquer(K.GRILLE_PIOCHE, 1, "pioche en diamant")
  end
  if ok and not tortue then
    ok, err = fabriquer(K.GRILLE_TORTUE, 1, "tortue")
    if ok then u.equipee, u.mineuseEnCours = false, nil; ecrireUsine(u) end
  end
  if ok then
    u.mineuseEnCours = true; ecrireUsine(u)
    ok, err = fabriquer(K.GRILLE_MINEUSE, 1, "Mining Turtle")
    if ok then u.equipee, u.mineuseEnCours = true, nil; ecrireUsine(u) end
  end
  if not ok then return false, err, false end
  return true
end

-- Modem sans fil pour la tortue neuve, pour que le central la suive. Au
-- mieux : un modem deja au depot (celui qu'un modem Ender a remplace) est
-- repris, sinon elle en fabrique un (8 stone + 1 perle, sans rien attendre
-- ni miner). Sans modem, sans perle ou sans stone, la tortue naitra quand
-- meme (elle fonctionne sans). Renvoie true si elle porte un modem de plus
-- qu'avant (le sien, equipe ou en reserve, n'est jamais donne).
-- Nouvelle base : le kit n'a plus de modem. Elle attend d'avoir la stone du
-- modem en plus de celle de l'ordinateur, sinon la tortue naitrait muette.
function K.pierrePourModem()
  if not K.nouveau() or lireUsine().enPose then return true end
  local stock = contenuDepot()
  if (stock[K.MODEM] or 0) > 0 or (stock[K.chercherPerle()] or 0) == 0 then return true end
  local ordi = (stock[K.TORTUE] or 0) + (stock[K.ORDI] or 0) == 0
  if (stock[K.FER] or 0) < 7 and ordi then return true end      -- la vraie raison d'abord
  return assurerPierre(8 + (ordi and 7 or 0), stock[K.PIERRE] or 0)
end

function K.modemPourTortue(pourMoi)
  local avant = compterInventaire(estNom(K.MODEM))
  local ok, raison = pcall(function()
    orienter(2)
    if (compterDans("front", estNom(K.MODEM)) or 0) > 0 then
      prendreDuDepot(K.MODEM, 1)
      return
    end
    local perle = K.chercherPerle()
    local function stock(nom)
      return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
    end
    if stock(perle) == 0 then error("pas de perle de l'Ender", 0) end
    if stock(K.PIERRE) < 8 then error("pas assez de stone (" .. stock(K.PIERRE) .. " / 8)", 0) end
    if not (avoir(perle, 1) and avoir(K.PIERRE, 8)) then
      error("perle ou stone introuvables au depot", 0)
    end
    local grille = {}
    for c, n in pairs(K.GRILLE_MODEM) do grille[c] = (n == K.PERLE) and perle or n end
    local fait, err = fabriquer(grille, 1, "modem sans fil")
    if not fait then error(tostring(err), 0) end
  end)
  if compterInventaire(estNom(K.MODEM)) > avant then return true end
  raison = tostring(ok and "rien fabrique" or raison)
  if not pourMoi then
    journal("Pas de modem pour la tortue neuve (elle marchera sans, mais le central ne la verra pas) : " .. raison)
  elseif raison ~= etat.raisonModem then       -- une fois par raison
    etat.raisonModem = raison
    sauver()
    journal("Pas encore de modem pour moi : " .. raison)
  end
  return false
end

-- Une fois le modem du central pose, il lui en faut un aussi (le kit n'en
-- contient plus) : pris au depot, sinon fabrique (8 stone, 1 Ender Pearl).
function K.modemPionniere()
  if not radioPermise or radio.actif() then return end
  if compterInventaire(estNom(K.MODEM)) == 0 then
    orienter(2)
    if (compterDans("front", estNom(K.MODEM)) or 0) > 0 then
      if not avoir(K.MODEM, 1) then return end
    elseif not etat.base or not K.modemPourTortue(true) then   -- fabrique : `pionniere base`
      return
    end
  end
  if radio.equiper() then signaler("modem pris, je parle au central", true) end
end

-- Fabrique une tortue et la pose dans le berceau. La tortue doit etre a
-- la base, atelier et central en place. Renvoie true et l'id de la
-- tortue, ou false, la raison et attendre.
local function fabriquerTortue(role)
  local c = lireCentral()
  if not (c.ordi and c.lecteur and c.disquette) then
    return false, "il faut d'abord l'ordinateur central et son lecteur (pionniere central)", false
  end
  if not fs.exists("/" .. role .. ".lua") then
    return false, "il me manque le programme " .. role .. ".lua : tape 'maj'", false
  end
  local u = lireUsine()
  if not u.enPose then
    local ok, raison, attendre = fabriquerMineuse()
    if not ok then return false, raison, attendre end
    if not avoir(K.TORTUE, 1) then
      return false, "je n'arrive pas a prendre la tortue au depot", false
    end
  end
  -- Etat incoherent : tortue marquee « posee » mais ni sur moi ni au berceau
  -- (la pose a echoue, puis deposer() l'a rangee au depot) : on la reprend,
  -- sinon « plus de tortue sur moi » reviendrait a chaque passage.
  if u.enPose and compterInventaire(estNom(K.TORTUE)) == 0
      and (contenuDepot()[K.TORTUE] or 0) > 0 then
    avoir(K.TORTUE, 1)
  end
  -- sans charbon, la tortue neuve resterait au berceau (et le bloquerait)
  local charbon = prendreCharbon(K.CHARBON_TORTUE)
  K.charbonAttendu = role == "mineuse" and charbon < K.CHARBON_TORTUE
  if charbon < K.CHARBON_TORTUE then
    return false, ("pas assez de charbon pour la tortue neuve (%d sur %d) : mets du charbon dans le coffre du haut"):format(charbon, K.CHARBON_TORTUE), false
  end
  K.prendreDotation(role)
  if role == "mineuse" then K.sortirCoffreEnder(2) end   -- un pour elle, un jumeau
  local avecModem = K.modemPourTortue()

  -- par le couloir des fours, au-dessus du lecteur, puis du berceau
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.Z_LECTEUR) end
  if ok then ok, err = allerAxe("x", 0) end
  if ok then
    local okD, present = pcall(peripheral.call, "bottom", "isDiskPresent")
    if not (okD and present) then
      ok, err = false, "pas de disquette dans le lecteur du central"
    else
      ok, err = ecrireDisquette(role)
    end
  end
  if ok then ok, err = allerAxe("z", K.Z_BERCEAU) end
  local id
  if ok then
    local vu, bloc = turtle.inspectDown()
    local occupe = vu and bloc.name:find("turtle") ~= nil
    if occupe and not u.enPose then
      ok, err = false, "berceau occupe : une tortue y est deja (0, 0, -4)"
    elseif not occupe then
      if not trouverItem(K.TORTUE) then
        ok, err = false, "plus de tortue sur moi"
      else
        u.enPose = true
        ecrireUsine(u)
        ok, err = poserDessous(K.TORTUE)
      end
    end
  end
  if ok then
    -- charbon (sur plusieurs cases s'il le faut), puis la dotation du role
    local reste = K.CHARBON_TORTUE
    for s = 1, 16 do
      local d = turtle.getItemDetail(s)
      if reste > 0 and d and estCombustible(d.name) then
        turtle.select(s)
        local k = math.min(reste, d.count)
        if turtle.dropDown(k) then reste = reste - k end
      end
    end
    for s = 1, 16 do
      local d = turtle.getItemDetail(s)
      if d and K.estDotation(role, d.name) then turtle.select(s); turtle.dropDown() end
    end
    if avecModem then
      local m = trouverItem(K.MODEM)
      if m then turtle.select(m); turtle.dropDown(1) end
    end
    if role == "mineuse" then K.dotationMineuse() end
    turtle.select(1)
    pcall(peripheral.call, "bottom", "turnOn")
    id = K.numeroDessous()
    u.enPose = nil
    u.equipee = nil
    u.nees = (u.nees or 0) + 1
    u.derniere = id
    u.roles = u.roles or {}
    u.roles[role] = id or true       -- `pionniere base` saute les roles faits
    ecrireUsine(u)
    if role == "fermiere" and etat then etat.fermeSurface = true; sauver() end
    journal(("Tortue %s #%s posee dans le berceau et allumee"):format(role, tostring(id)))
    K.jalon("Naissance : " .. role, "#" .. tostring(id))
  end
  local _, retourOk = finSortie(ok, err)
  if not retourOk then
    return false, "retour du berceau impossible" .. (ok and "" or " (apres : " .. tostring(err) .. ")"), false
  end
  if not ok then return false, tostring(err), false end
  return true, id
end

-- `pionniere base` : tortues a fabriquer, dans l'ordre. Une seule par
-- passage a la base ; ce qui manque (fer, diamants...) se trouve en minant,
-- on reessaie au passage suivant. Le berceau doit etre libre (la tortue
-- precedente est partie), sinon fabriquerTortue refuse et on reessaie.
-- Bucheronne d'abord : le charbon de bois renouvelable passe avant les perles.
K.ROLES_BASE = { "bucheronne", "fermiere", "mineuse" }
function K.usineBase()
  if not etat.base or not centralFini() or (etat.fours or 0) == 0 then return end
  local u = lireUsine()
  local role
  for _, r in ipairs(K.ROLES_BASE) do
    if not (u.roles and u.roles[r]) then role = r; break end
  end
  if not role then return end
  -- la mineuse a besoin de 2 Ender Chests : ceux du kit, sinon faits ici
  -- (nouvelle base : en dernier, apres les machines, les Drawers, le GPS et le scanner)
  if role == "mineuse" and (K.attendreTour("mineuse") or not K.coffresEnder()) then return end
  local ok, raison = K.pierrePourModem()
  if ok then ok, raison = fabriquerTortue(role) end
  if ok then
    etat.raisonUsine = nil
    sauver()
    deposer()
    signaler(("tortue %s posee"):format(role), true)
  elseif raison ~= etat.raisonUsine then
    etat.raisonUsine = raison
    sauver()
    journal(("Usine (%s) : %s"):format(role, tostring(raison)))
  end
end

-- ---------------------------------------------------------------------
-- Laine et Ender Chests : la base se passe des 2 Ender Chests du kit
--
-- Recette (Ender Storage 1.21.1, lue dans le depot du mod), par coffre :
--   4 Blaze Rod (3 poudres de blaze chacune), 2 Obsidian, 1 Wool,
--   1 coffre en bois, 1 perle.
-- La couleur de la laine donne la couleur du coffre : il faut donc 2 laines
-- de la MEME couleur, sinon les 2 coffres ne partagent pas leur contenu.
--
-- Pas d'elevage : 2 laines suffisent, et une tortue ne peut ni attirer ni
-- tenir en laisse un mouton. Elle va le tondre la ou il est : avec des
-- Shears (2 fers) choisies dans l'inventaire, turtle.placeDown() tond le
-- mouton qui est dessous (prevu et teste par CC:Tweaked), 1 a 3 laines. Le
-- mouton reste vivant et sa laine repousse.
-- Une tortue ne voit pas les animaux : elle parcourt la surface en anneaux
-- de plus en plus grands et essaie de tondre sous chaque case. Elle suit le
-- relief a 2 blocs du sol, ne creuse que des feuilles et des herbes, et
-- contourne la base et le bois de la bucheronne.
-- Rien de tout cela ne sert si les 2 coffres du kit sont la.
-- ---------------------------------------------------------------------
K.LAINE = true                 -- false : pas de recherche de laine ni d'Ender Chest fait maison
K.LAINE_RAYON = 64             -- distance max avec le controleur de chunks
K.LAINE_RAYON_BASE = 22        -- sans lui : on reste dans le /forceload de la base
K.LAINE_CARBURANT = 2000       -- carburant vise au depart d'une sortie
K.LAINE_DEPART_MIN = 1200      -- en dessous, pas de sortie (trop courte pour valoir le trajet)
K.LAINE_REPOS = 7200           -- s avant de recommencer quand toute la zone a ete vue
K.LAINE_SONDE = 4              -- cases entre deux mesures de la hauteur du sol
K.LAINE_CLIMB = 14             -- blocs montes au plus devant un obstacle
K.FICHIER_LAINE = "laine"      -- ou en est le parcours
K.SHEARS = "minecraft:shears"
K.OBSIDIENNE = "minecraft:obsidian"
K.SEAU = "minecraft:bucket"
K.SEAU_EAU = "minecraft:water_bucket"
K.BLAZE_ROD = "minecraft:blaze_rod"
-- rectangles jamais survoles : { x1, x2, z1, z2 }
K.LAINE_INTERDIT = {
  { -13, 3, -8, 1 },           -- base, Drawers, machines
  { 2, 24, -23, -4 },          -- bois et voie de la bucheronne
  { -7, -4, 1, 3 },            -- eau du moule a Obsidian (K.creuset)
}

function K.estLaine(nom) return nom:match("^minecraft:.+_wool$") ~= nil end

function K.zoneInterdite(x, z)
  -- tournee des arbres du depart : le bois de la bucheronne n'existe pas encore
  for _, r in ipairs(etat.arbres and { K.LAINE_INTERDIT[1] } or K.LAINE_INTERDIT) do
    if x >= r[1] and x <= r[2] and z >= r[3] and z <= r[4] then return true end
  end
  if K.presDuBassin(x, z) then return true end                 -- bassin d'une colonie
  return etat.fermeSurface == true and x >= K.FERME.x1 - 1 and x <= K.FERME.x2 + 1
    and z >= K.FERME.z1 - 1 and z <= K.FERME.z2 + 1
end

-- Sorte de laine dont il y a au moins n dans ce stock ({ nom = nombre }),
-- la blanche d'abord. `blanche` : elle seule convient (le coffre deja la vient
-- du kit, il est blanc).
function K.laineSuffisante(stock, n, blanche)
  if (stock["minecraft:white_wool"] or 0) >= n then return "minecraft:white_wool" end
  if blanche then return nil end
  for nom, k in pairs(stock) do
    if K.estLaine(nom) and k >= n then return nom end
  end
end

-- Un pas sans creuser : seulement les feuilles et les herbes. Meme suivi de
-- position que pas(). Renvoie true, ou false et la raison.
function K.pasDoux(sens, dx, dy, dz)
  if estProtege(etat.x + dx, etat.y + dy, etat.z + dz) then return false, "case protegee" end
  local bouger = ({ avant = turtle.forward, haut = turtle.up, bas = turtle.down })[sens]
  local derniere
  for _ = 1, 4 do
    if not carburantIllimite() and turtle.getFuelLevel() == 0 then
      refaireLePleinInventaire(1)
      if turtle.getFuelLevel() == 0 then return false, "panne de carburant" end
    end
    etat.mouvement = { fuel = turtle.getFuelLevel(), x = etat.x + dx, y = etat.y + dy, z = etat.z + dz }
    sauver()
    local bouge, raison = bouger()
    etat.mouvement = nil
    if bouge then
      etat.x, etat.y, etat.z = etat.x + dx, etat.y + dy, etat.z + dz
      sauver()
      signaler()
      return true
    end
    sauver()
    derniere = tostring(raison)
    local vu, bloc = K.INSPECTER[sens]()
    if vu then
      local mou = bloc.name ~= "minecraft:sugar_cane"
        and (bloc.name:find("leaves", 1, true) or estPlante(bloc))
      if not mou or not K.CREUSER[sens]() then return false, derniere end
    elseif derniere:find("loaded", 1, true) then
      return false, derniere                  -- bord des chunks charges
    else
      sleep(0.5)                              -- un animal : il va bouger
    end
  end
  return false, derniere
end

-- Le sol (ou l'eau) est-il juste sous la tortue ?
function K.solDessous()
  local vu, bloc = turtle.inspectDown()
  if not vu then return false end
  -- l'eau et la lave ont aussi le tag « replaceable » : a tester avant les plantes
  if estLiquide(bloc.name) or bloc.name == "minecraft:lava" then return true end
  return not estPlante(bloc)
end

-- Passe a la case voisine (x, z) en suivant le relief. `mesurer` : redescend
-- jusqu'au sol puis remonte d'un bloc, pour rester a 2 blocs du sol.
function K.pasSurface(x, z, mesurer)
  local dx, dz = x - etat.x, z - etat.z
  orienter(dx > 0 and 1 or dx < 0 and 3 or dz > 0 and 0 or 2)
  local ok, err
  for i = 0, K.LAINE_CLIMB do
    ok, err = K.pasDoux("avant", dx, 0, dz)
    if ok then break end
    if err:find("loaded", 1, true) or err:find("panne", 1, true) or i == K.LAINE_CLIMB then return false, err end
    if not K.pasDoux("haut", 0, 1, 0) then return false, err end
  end
  if mesurer then
    for _ = 1, 8 do
      if etat.y <= -12 or K.solDessous() then break end
      if not K.pasDoux("bas", 0, -1, 0) then break end
    end
  end
  if K.solDessous() then
    K.prendreEau()
    K.pasDoux("haut", 0, 1, 0)
    if etat.arbres then K.pasDoux("haut", 0, 1, 0) end   -- au ras des feuillages
  end
  return true
end

-- Pendant une sortie qui cherche de l'eau : remplit un seau a la source qui est
-- juste dessous.
function K.prendreEau()
  if not K.eauVoulue or trouverItem(K.SEAU_EAU) then return end
  local vu, bloc = turtle.inspectDown()
  if not (vu and bloc.name == "minecraft:water" and bloc.state and bloc.state.level == 0) then return end
  local s = trouverItem(K.SEAU)
  if not s then return end
  turtle.select(s)
  turtle.placeDown()
  turtle.select(1)
  if trouverItem(K.SEAU_EAU) then journal("Obsidian : seau d'eau rempli a la riviere") end
end

-- Plus court chemin en surface jusqu'a (cx, cz), sans zone interdite ni case
-- bloquee. Liste de cases { x, z }, ou nil.
function K.routeSurface(cx, cz, bloques)
  local R = math.max(math.abs(cx), math.abs(cz), math.abs(etat.x), math.abs(etat.z), 26) + 4
  local L = 2 * R + 1
  local function id(x, z) return (x + R) * L + z + R end
  local depart, but = id(etat.x, etat.z), id(cx, cz)
  local parent, file, tete = { [depart] = depart }, { depart }, 1
  while file[tete] and not parent[but] do
    local c = file[tete]
    tete = tete + 1
    local x, z = math.floor(c / L) - R, c % L - R
    for d = 0, 3 do
      local nx, nz = x + K.DX[d], z + K.DZ[d]
      if math.abs(nx) <= R and math.abs(nz) <= R then
        local n = id(nx, nz)
        if not parent[n] and not bloques[nx .. "," .. nz] and not K.zoneInterdite(nx, nz) then
          parent[n] = c
          file[#file + 1] = n
        end
      end
    end
  end
  if not parent[but] then return nil end
  local chemin, c = {}, but
  while c ~= depart do
    table.insert(chemin, 1, { math.floor(c / L) - R, c % L - R })
    c = parent[c]
  end
  return chemin
end

-- Va a (cx, cz) en surface ; une case infranchissable est contournee.
-- `aChaquePas` est appelee sur chaque case.
function K.allerSurface(cx, cz, bloques, aChaquePas)
  for _ = 1, 40 do
    if etat.x == cx and etat.z == cz then return true end
    local chemin
    if math.abs(etat.x - cx) + math.abs(etat.z - cz) == 1 then chemin = { { cx, cz } }
    else chemin = K.routeSurface(cx, cz, bloques) end
    if not chemin then return false, "pas de chemin en surface" end
    for _, c in ipairs(chemin) do
      K.pasLaine = (K.pasLaine or 0) + 1
      local ok, err = K.pasSurface(c[1], c[2], K.pasLaine % K.LAINE_SONDE == 0)
      if not ok then
        if err:find("panne", 1, true) then return false, err end
        bloques[c[1] .. "," .. c[2]] = true
        if c[1] == cx and c[2] == cz then return false, err end
        break
      end
      if aChaquePas and aChaquePas() then return true end
    end
  end
  return false, "trop d'obstacles"
end

-- Cases a visiter : anneaux carres, un sur deux, du plus proche au plus loin.
-- `impair` : les anneaux sautes au parcours precedent.
function K.casesLaine(rayon, impair)
  local l = {}
  local function ajouter(x, z)
    if not K.zoneInterdite(x, z) then l[#l + 1] = { x, z } end
  end
  for r = impair and 5 or 4, rayon, 2 do
    for z = -r, r do ajouter(r, z) end
    for x = r - 1, -r, -1 do ajouter(x, r) end
    for z = r - 1, -r, -1 do ajouter(-r, z) end
    for x = -r + 1, r - 1 do ajouter(x, -r) end
  end
  return l
end

function K.lireLaine()
  if not fs.exists(K.FICHIER_LAINE) then return { i = 1 } end
  local f = fs.open(K.FICHIER_LAINE, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return type(t) == "table" and t.i and t or { i = 1 }
end
function K.ecrireLaine(l)
  local f = fs.open(K.FICHIER_LAINE, "w")
  f.write(textutils.serialize(l))
  f.close()
end

-- Laines sur la tortue : { nom = nombre }
function K.lainesPortees()
  local r = {}
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and K.estLaine(d.name) then r[d.name] = (r[d.name] or 0) + d.count end
  end
  return r
end

-- Essaie de tondre un mouton sous la tortue. Renvoie le nombre de laines.
function K.tondre()
  local s = trouverItem(K.SHEARS)
  if not s then return 0 end
  local avant = compterInventaire(K.estLaine)
  turtle.select(s)
  turtle.placeDown()
  turtle.select(1)
  return compterInventaire(K.estLaine) - avant
end

-- Ses propres Shears, qu'elle fabrique et garde sur elle (GARDER). Jamais
-- celles du depot : la paire neuve y attend la bucheronne, et CC:Tweaked
-- refuse comme outil des Shears qui ont tondu (vu en jeu le 27 dec.).
function K.prendreShears(stock)
  if compterInventaire(estNom(K.SHEARS)) > 0 then return true end
  if (stock[K.FER] or 0) < 2 then return false, "il me manque 2 lingots de fer pour les Shears" end
  return K.faire({ [2] = K.FER, [5] = K.FER }, 1, "Shears")
end

-- Fin d'une sortie (appelee par finSable, aussi apres un redemarrage) : rentre
-- par la surface jusque devant la base, puis comme la recolte de sable.
function K.rentrerLaine()
  if etat.x == 0 and etat.z >= 0 and etat.z <= 1 then return end   -- deja au seuil
  local ok, err = K.allerSurface(0, 2, {})
  if not ok then journal("Laine : retour en surface impossible (" .. tostring(err) .. "), je rentre en ligne droite") end
end

-- Sort chercher de la laine : n de la meme couleur (0 : pas besoin), `stock` =
-- celle du depot ; et un seau d'eau si `eau`. La tortue doit etre a la base.
-- Renvoie true si elle est sortie.
function K.chercherLaine(n, stock, blanche, eau)
  local l = K.lireLaine()
  local heure = math.floor(os.epoch("ingame") / 72000)
  if l.fini then
    if heure - l.fini >= 0 and heure - l.fini < K.LAINE_REPOS then
      return false, (n > 0 and "aucun mouton trouve" or "pas d'eau trouvee") .. " autour de la base, je recommencerai plus tard"
    end
    l = { i = 1, impair = not l.impair or nil }
  end
  if n > 0 then
    local ok, err = K.prendreShears(stock)
    if not ok then return false, err end
  end
  if slotsLibres() < 4 then return false, "inventaire trop plein pour sortir" end
  refaireLePleinBase(0, K.LAINE_CARBURANT)
  if not carburantIllimite() and turtle.getFuelLevel() < K.LAINE_DEPART_MIN then
    return false, ("carburant trop bas pour chercher de la laine (%d / %d)")
      :format(turtle.getFuelLevel(), K.LAINE_DEPART_MIN)
  end
  -- le controleur de chunks permet d'aller plus loin que le /forceload
  local chunky = trouverItem(K.CONTROLEUR) ~= nil
  for _, f in ipairs({ turtle.getEquippedLeft, turtle.getEquippedRight }) do
    local ok, it = pcall(f)
    if ok and it and it.name == K.CONTROLEUR then chunky = true end
  end
  local cases = K.casesLaine(chunky and K.LAINE_RAYON or K.LAINE_RAYON_BASE, l.impair)

  local function assez()
    if eau and not trouverItem(K.SEAU_EAU) then return false end
    if n == 0 then return true end
    local total = K.lainesPortees()
    for nom, k in pairs(stock) do
      if K.estLaine(nom) then total[nom] = (total[nom] or 0) + k end
    end
    return K.laineSuffisante(total, n, blanche) ~= nil
  end
  local function doitRentrer()
    if carburantIllimite() then return false end
    return turtle.getFuelLevel() < 2 * (math.abs(etat.x) + math.abs(etat.z)) + 150 + MARGE_CARBURANT
  end

  etat.modeAvantSable = etat.mode
  etat.mode = "sable"            -- meme reprise que la recolte de sable
  etat.laine = true
  sauver()
  K.eauVoulue = eau
  journal(("Laine : je cherche %s (case %d / %d)"):format(
    n == 0 and "de l'eau" or eau and "des moutons et de l'eau" or "des moutons", l.i, #cases))
  local bloques, troupeau = {}, nil
  local function surCase()
    local k = K.tondre()
    if k > 0 then
      journal(("Laine : mouton tondu, %d laine(s)"):format(k))
      K.jalon("Premiere laine tondue")
      troupeau = troupeau or { etat.x, etat.z }
    end
    return assez() or doitRentrer()
  end
  local ok, err = allerAxe("z", 1)
  if ok then ok, err = allerAxe("y", K.HAUT) end
  if ok then ok, err = allerAxe("z", 2) end
  while ok and l.i <= #cases and not assez() and not doitRentrer() and slotsLibres() >= 2 do
    local c = cases[l.i]
    if not bloques[c[1] .. "," .. c[2]] then K.allerSurface(c[1], c[2], bloques, surCase) end
    if troupeau and not assez() then
      -- les moutons vivent en troupeau : elle fouille tout autour du premier
      local tx, tz = troupeau[1], troupeau[2]
      for r = 1, 4 do
        for x = -r, r do
          for z = -r, r do
            if math.max(math.abs(x), math.abs(z)) == r and not assez() and not doitRentrer()
                and not K.zoneInterdite(tx + x, tz + z) and not bloques[(tx + x) .. "," .. (tz + z)] then
              K.allerSurface(tx + x, tz + z, bloques, surCase)
            end
          end
        end
      end
      troupeau = nil
    end
    if not doitRentrer() then l.i = l.i + 1 end
    if l.i % 8 == 0 then K.ecrireLaine(l) end
  end
  K.eauVoulue = nil
  if l.i > #cases then l = { i = 1, fini = heure, impair = l.impair } end
  K.ecrireLaine(l)
  journal(("Laine : %d laine(s), retour a la base"):format(compterInventaire(K.estLaine)))
  finSable(ok, err)
  return true
end

-- ---------------------------------------------------------------------
-- Enclos : un mouton a la base, ne d'un Sheep Spawn Egg du kit
--
-- L'oeuf reste au depot jusqu'a ce que la base ait 2 fers (Shears) et 24
-- cobblestones. La tortue cherche alors, pres de la base, 3 x 3 blocs d'herbe a
-- plat, monte autour un mur de 2 blocs (les 4 coins restent vides, un mouton
-- n'y passe pas), pose l'oeuf au milieu et tond par-dessus, a 3 blocs du sol.
-- L'oeuf se pose de 2 blocs au-dessus de l'herbe : plus bas, le mouton
-- naitrait dans la case de la tortue.
--
-- Un meme mouton donne toujours la meme couleur. La premiere tonte donne 1 a 3
-- laines ; s'il en manque, elle attend sur place : il mange l'herbe sous lui
-- (environ une minute) et sa laine repousse, meme sans joueur. Mais loin de tout
-- joueur il ne se promene plus, et l'herbe mangee ne repousse que pres d'un
-- joueur ou dans un chunk tenu par un Chunk Controller : l'enclos donne donc
-- surement les laines des 2 Ender Chests, pas un debit regulier sans joueur.
--
-- Fichier « enclos » : x, z = milieu, y = blocs d'herbe ; murs, mouton = fait ;
-- couleur = sa laine ; i = prochain emplacement a essayer ; refus, perdu =
-- abandon (elle retourne tondre dans la nature, K.chercherLaine).
-- ---------------------------------------------------------------------
K.ENCLOS = true                -- false : l'oeuf n'est jamais utilise
K.OEUF = "minecraft:sheep_spawn_egg"
K.FICHIER_ENCLOS = "enclos"
K.ENCLOS_RAYON = 20            -- milieu de l'enclos : dans le /forceload de la base
K.ENCLOS_MURS = 24             -- cobblestones
K.ENCLOS_Y_MIN = -8            -- hauteur de l'herbe : les murs restent sous le
K.ENCLOS_Y_MAX = 1             -- vol des Sugar Cane (y = 5)
K.ENCLOS_TOURS = 8             -- tours de l'enclos par visite,
K.ENCLOS_PAUSE = 45            -- et secondes entre deux tours
K.ENCLOS_REPOS = 1200          -- s avant de revenir si la laine manque encore
K.ENCLOS_VIDES = 3             -- visites sans aucune laine : mouton perdu
K.ENCLOS_CARBURANT = 600       -- carburant pour sortir

function K.lireEnclos()
  if K.enclosLu then return K.enclosLu end
  local t
  if fs.exists(K.FICHIER_ENCLOS) then
    local f = fs.open(K.FICHIER_ENCLOS, "r")
    t = textutils.unserialize(f.readAll())
    f.close()
  end
  K.enclosLu = type(t) == "table" and t or { i = 1 }
  return K.enclosLu
end

function K.ecrireEnclos()
  local f = fs.open(K.FICHIER_ENCLOS, "w")
  f.write(textutils.serialize(K.enclosLu))
  f.close()
end

-- Colonne de l'enclos, murs compris ?
function K.surEnclos(x, z)
  local l = K.lireEnclos()
  return l.murs and math.abs(x - l.x) <= 2 and math.abs(z - l.z) <= 2 or false
end

-- Case de l'enclos (herbe, murs, mouton) : jamais creusee (estProtege)
function K.caseEnclos(x, y, z)
  if K.enclosOuvert then return false end        -- elle y pose l'oeuf
  return K.surEnclos(x, z) and y >= K.lireEnclos().y and y <= K.lireEnclos().y + 2
end

-- Au-dessus de l'enclos (apres un redemarrage) : en sort avant de redescendre.
function K.quitterEnclos()
  local l = K.lireEnclos()
  if not K.surEnclos(etat.x, etat.z) or etat.y < l.y then return true end
  while etat.y < l.y + 3 do
    local ok, err = K.pasDoux("haut", 0, 1, 0)
    if not ok then return false, err end
  end
  return allerAxe("x", l.x + (l.x > 0 and -3 or 3))
end

-- Va en (x, y, z) sans rien creuser que des plantes : hauteur d'abord en
-- montant, en dernier en descendant.
function K.allerDoux(x, y, z)
  local function hauteur()
    while etat.y ~= y do
      local s = y > etat.y and 1 or -1
      local ok, err = K.pasDoux(s > 0 and "haut" or "bas", 0, s, 0)
      if not ok then return false, err end
    end
    return true
  end
  if y > etat.y then
    local ok, err = hauteur()
    if not ok then return false, err end
  end
  while etat.x ~= x or etat.z ~= z do
    local dx = etat.x < x and 1 or etat.x > x and -1 or 0
    local dz = dx ~= 0 and 0 or (etat.z < z and 1 or -1)
    orienter(dx > 0 and 1 or dx < 0 and 3 or dz > 0 and 0 or 2)
    local ok, err = K.pasDoux("avant", dx, 0, dz)
    if not ok then return false, err end
  end
  return hauteur()
end

-- Milieux possibles, du plus proche au plus loin : hors de la base, du bois,
-- du chemin de la mineuse et des Sugar Cane plantees.
function K.sitesEnclos()
  local cannes, l = K.lireCannes(), {}
  local function libre(x, z)
    if math.abs(x) <= 5 and z < 0 then return false end
    for i = -2, 2 do
      for j = -2, 2 do
        if K.canneInterdit(x + i, z + j) or K.zoneInterdite(x + i, z + j)
            or K.presDesCannes(cannes, x + i, z + j) then return false end
      end
    end
    return true
  end
  for r = 8, K.ENCLOS_RAYON, 3 do
    local function ajouter(x, z) if libre(x, z) then l[#l + 1] = { x, z } end end
    for z = -r, r, 3 do ajouter(r, z) end
    for x = r - 3, -r, -3 do ajouter(x, r) end
    for z = r - 3, -r, -3 do ajouter(-r, z) end
  end
  return l
end

K.ENCLOS_DEDANS = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 } }
K.ENCLOS_TOUR = { { 2, -2 }, { 2, -1 }, { 2, 0 }, { 2, 1 }, { 2, 2 }, { 1, 2 }, { 0, 2 }, { -1, 2 }, { -2, 2 },
  { -2, 1 }, { -2, 0 }, { -2, -1 }, { -2, -2 }, { -1, -2 }, { 0, -2 }, { 1, -2 } }

-- La tortue est au-dessus du milieu : 3 x 3 blocs d'herbe a la meme hauteur, et
-- rien de plus haut que les murs autour ? Renvoie la hauteur de l'herbe, ou nil.
function K.jugerSite(cx, cz)
  for _ = 1, 12 do
    if K.solDessous() then break end
    if not K.pasDoux("bas", 0, -1, 0) then return nil end
  end
  local y = etat.y - 1
  if y < K.ENCLOS_Y_MIN or y > K.ENCLOS_Y_MAX then return nil end
  for _, c in ipairs(K.ENCLOS_DEDANS) do
    if not K.allerDoux(cx + c[1], y + 1, cz + c[2]) then return nil end
    local vu, bloc = turtle.inspectDown()
    if not (vu and bloc.name == "minecraft:grass_block") then return nil end
  end
  for _, c in ipairs(K.ENCLOS_TOUR) do
    if not K.allerDoux(cx + c[1], y + 3, cz + c[2]) then return nil end
  end
  return y
end

-- Pose une cobblestone dessous, sauf si un vrai bloc y est deja.
function K.poserMur()
  local vu, bloc = turtle.inspectDown()
  if vu and not estLiquide(bloc.name) then
    if not estPlante(bloc) and not bloc.name:find("leaves", 1, true) then return true end
    turtle.digDown()
  end
  local s = trouverItem(K.COBBLE)
  if not s then return false, "plus de cobblestone" end
  turtle.select(s)
  local ok, err = turtle.placeDown()
  turtle.select(1)
  return ok, err
end

function K.batirEnclos(l)
  for _, c in ipairs(K.ENCLOS_TOUR) do
    local x, z = l.x + c[1], l.z + c[2]
    local ok, err = K.allerDoux(x, l.y + 3, z)
    if ok and (math.abs(c[1]) < 2 or math.abs(c[2]) < 2) then
      local vu, bloc = turtle.inspectDown()
      if not vu or estPlante(bloc) or bloc.name:find("leaves", 1, true) then
        ok, err = K.allerDoux(x, l.y + 2, z)
        if ok then ok, err = K.poserMur() end
        if ok then ok, err = K.allerDoux(x, l.y + 3, z) end
        if ok then ok, err = K.poserMur() end
      end
    end
    if not ok then return false, "mur de l'enclos : " .. tostring(err) end
  end
  l.murs = true
  K.ecrireEnclos()
  journal(("Enclos : murs finis en x=%d y=%d z=%d"):format(l.x, l.y, l.z))
  return true
end

function K.poserOeuf(l)
  local ok, err = K.allerDoux(l.x, l.y + 3, l.z)
  if not ok then return false, err end
  local s = trouverItem(K.OEUF)
  if not s then
    if l.mouton == "essai" then l.mouton = true; K.ecrireEnclos(); return true end
    return false, "pas de Sheep Spawn Egg"
  end
  K.enclosOuvert = true
  ok, err = K.allerDoux(l.x, l.y + 2, l.z)
  if ok then
    local avant = compterInventaire(estNom(K.OEUF))
    l.mouton = "essai"                 -- coupure juste apres la pose : l'oeuf manquera
    K.ecrireEnclos()
    turtle.select(s)
    ok, err = turtle.placeDown()
    turtle.select(1)
    ok = compterInventaire(estNom(K.OEUF)) < avant
    l.mouton = ok or nil
    K.ecrireEnclos()
  end
  K.allerDoux(l.x, l.y + 3, l.z)
  K.enclosOuvert = nil
  if not ok then return false, "Sheep Spawn Egg refuse : " .. tostring(err) end
  journal("Enclos : mouton pose")
  return true
end

-- L'enclos peut-il donner cette laine ? (sinon : moutons sauvages)
function K.enclosPossible(stock, blanche)
  local l = K.lireEnclos()
  if not K.ENCLOS or l.refus or l.perdu then return false end
  if blanche and l.couleur and l.couleur ~= "minecraft:white_wool" then return false end
  return l.mouton ~= nil or (stock[K.OEUF] or 0) > 0
end

-- Va a l'enclos chercher n laines de la meme couleur, `stock` = celui du depot.
-- Le batit et y pose l'oeuf s'il le faut. La tortue doit etre a la base.
-- Renvoie true si le depot a maintenant de quoi, sinon false et la raison.
function K.laineEnclos(n, stock, blanche)
  local l = K.lireEnclos()
  local heure = math.floor(os.epoch("ingame") / 72000)
  if l.repos and heure - l.repos >= 0 and heure - l.repos < K.ENCLOS_REPOS then
    return false, "la laine du mouton repousse"
  end
  if not l.murs and (stock[K.COBBLE] or 0) < K.ENCLOS_MURS then
    return false, ("il me manque de la cobblestone pour l'enclos (%d / %d)"):format(stock[K.COBBLE] or 0, K.ENCLOS_MURS)
  end
  local ok, err = K.prendreShears(stock)
  if not ok then return false, err end
  if not l.murs and not avoir(K.COBBLE, K.ENCLOS_MURS) then return false, "cobblestone introuvable au depot" end
  if l.mouton ~= true then avoir(K.OEUF, 1) end
  if slotsLibres() < 3 then return false, "inventaire trop plein pour sortir" end
  refaireLePleinBase(0, 2 * K.ENCLOS_CARBURANT)
  if not carburantIllimite() and turtle.getFuelLevel() < K.ENCLOS_CARBURANT then
    return false, ("carburant trop bas pour aller a l'enclos (%d / %d)"):format(turtle.getFuelLevel(), K.ENCLOS_CARBURANT)
  end

  local function assez()
    local total = K.lainesPortees()
    for nom, k in pairs(stock) do
      if K.estLaine(nom) then total[nom] = (total[nom] or 0) + k end
    end
    return K.laineSuffisante(total, n, blanche) ~= nil
  end
  local function doitRentrer()
    return not carburantIllimite()
      and turtle.getFuelLevel() < 2 * (math.abs(etat.x) + math.abs(etat.z)) + 100 + MARGE_CARBURANT
  end

  etat.modeAvantSable = etat.mode
  etat.mode = "sable"                  -- meme reprise que la recolte de sable
  etat.laine = true
  sauver()
  journal(l.mouton and "Enclos : je vais tondre le mouton" or "Enclos : je vais installer le mouton")
  local bloques, raison = {}, nil
  ok, err = allerAxe("z", 1)
  if ok then ok, err = allerAxe("y", K.HAUT) end
  if ok then ok, err = allerAxe("z", 2) end
  local sites = not l.y and K.sitesEnclos() or {}
  while ok and not l.y and not doitRentrer() do
    local c = sites[l.i]
    if not c then
      l.refus = true
      raison = "pas de place a plat pour l'enclos"
      journal("Enclos : aucun carre d'herbe de 3 x 3 a plat autour de la base, je le laisse tomber")
      break
    end
    if K.allerSurface(c[1], c[2], bloques) then
      local y = K.jugerSite(c[1], c[2])
      if y then l.x, l.y, l.z = c[1], y, c[2] end
    end
    if not doitRentrer() then l.i = l.i + 1 end
    K.ecrireEnclos()
  end
  if l.refus then K.ecrireEnclos() end
  if ok and l.y then
    local la
    la, raison = K.allerSurface(l.x, l.z, bloques)
    if la and not l.murs then la, raison = K.batirEnclos(l) end
    if la and l.mouton ~= true then la, raison = K.poserOeuf(l) end
    if la then
      local total, tour = 0, 0
      while not assez() and not doitRentrer() and tour < K.ENCLOS_TOURS do
        tour = tour + 1
        if tour > 1 then sleep(K.ENCLOS_PAUSE) end
        for _, c in ipairs(K.ENCLOS_DEDANS) do
          la, raison = K.allerDoux(l.x + c[1], l.y + 3, l.z + c[2])
          if not la then break end
          local k = K.tondre()
          if k > 0 then
            total = total + k
            for nom in pairs(K.lainesPortees()) do l.couleur = nom end
            journal(("Enclos : mouton tondu, %d laine(s)"):format(k))
            break
          end
        end
        if not la then break end
      end
      if la then
        l.vides = total == 0 and not assez() and (l.vides or 0) + 1 or nil
        if (l.vides or 0) >= K.ENCLOS_VIDES then
          l.perdu = true
          journal("Enclos : plus de mouton, je chercherai la laine dans la nature")
        end
      end
      if not assez() then l.repos = heure; raison = raison or "la laine du mouton repousse" end
      K.ecrireEnclos()
    end
  end
  local fini = assez()
  finSable(ok, err)
  return fini, raison or err or "carburant trop bas pour finir l'enclos"
end

-- Etape « mouton » : renvoie true quand le depot a 2 laines de la meme couleur
-- (ou qu'il n'y a pas d'oeuf), sinon false et la raison.
function K.enclosMouton()
  if not etat.base or etat.nomade or not atelierActif() then return false, "il faut l'atelier" end
  local stock = contenuDepot()
  if K.laineSuffisante(stock, 2) or not K.enclosPossible(stock) then return true end
  return K.laineEnclos(2, stock)
end

-- `pionniere enclos` : installe le mouton et le tond au prochain passage, meme
-- s'il y a deja de la laine au depot.
function K.essaiEnclos()
  local stock = contenuDepot()
  local ok, raison
  if not K.enclosPossible(stock) then ok, raison = false, "pas de Sheep Spawn Egg au depot, ou enclos abandonne"
  else
    for nom in pairs(stock) do if K.estLaine(nom) then stock[nom] = nil end end
    ok, raison = K.laineEnclos(2, stock)
  end
  if ok then
    etat.enclosEssai, etat.raisonEnclos = nil, nil
    journal("Enclos : essai reussi, 2 laines de la meme couleur rapportees")
  elseif raison ~= etat.raisonEnclos then
    etat.raisonEnclos = raison
    journal("Enclos : " .. tostring(raison))
  end
  sauver()
end

function K.commandeEnclos(arret)
  etat = charger()
  if not etat then print("Aucun chantier en cours.") return end
  if not etat.base then print("Seulement avec 'pionniere base'.") return end
  etat.enclosEssai, etat.raisonEnclos = not arret or nil, nil
  sauver()
  local l = K.lireEnclos()
  if not arret then
    -- un enclos deja la sert encore ; un abandon est oublie
    l.refus, l.perdu, l.vides, l.repos = nil, nil, nil, nil
    if not l.y then l.i = 1 end
    K.ecrireEnclos()
  end
  print(arret and "Essai de l'enclos annule." or "Essai : enclos, mouton et tonte au prochain passage.")
  print("Relance : pionniere reprendre")
end

-- Obsidienne : la tortue verse son seau d'eau sur la lave du fond
--
-- En galerie, une source de lave juste sous la tortue (case T) suffit. Elle
-- recule d'une case, verse l'eau dans T : la lave dessous (et a cote) devient de
-- l'obsidienne aussitot. Elle reprend l'eau, revient en T et creuse. L'eau est
-- enfermee dans une seule case : la roche devant (sinon une cobblestone posee
-- expres), la tortue derriere. Elle ne reste jamais : etat.eau est ecrit avant
-- de la verser, K.finirEau la reprend, meme apres un redemarrage, et bouche la
-- case avec une cobblestone si le seau echoue.
K.OBSIDIENNE_FAIRE = true      -- false : seulement l'obsidienne trouvee en minant

function K.manqueObsidienne()
  local v = etat.obsidienneVoulue
  if not v then return 0 end
  if v == true then v = 4 end
  return math.max(0, v - compterInventaire(estNom(K.OBSIDIENNE)))
end

function K.sourceDevant(nom)
  local vu, bloc = turtle.inspect()
  return vu and bloc.name == nom and bloc.state and bloc.state.level == 0 or false
end

function K.finirEau()
  local e = etat.eau
  if not e then return end
  if etat.x ~= e.x or etat.z ~= e.z then
    orienter(e.dir)
    for _ = 1, 5 do
      if not K.sourceDevant("minecraft:water") then break end
      local s = trouverItem(K.SEAU)
      if not s then break end
      turtle.select(s)
      turtle.place()
      turtle.select(1)
      if K.sourceDevant("minecraft:water") then sleep(0.5) end
    end
    if K.sourceDevant("minecraft:water") then
      local s = trouverItem(K.COBBLE) or trouverItem("minecraft:cobbled_deepslate")
      if s then turtle.select(s); turtle.place(); turtle.select(1) end
      journal("Obsidian : eau non reprise, case bouchee avec de la cobblestone")
    end
    local ok, err = avancer()
    if not ok then journal("Obsidian : " .. tostring(err)) end
  end
  etat.eau = nil
  sauver()
end

-- Appelee en galerie avant de creuser le bas de la case. Renvoie true si elle a
-- verse l'eau.
function K.obsidienne()
  if not K.OBSIDIENNE_FAIRE or etat.nomade or etat.plan ~= "galeries" or etat.filon or etat.y > -8 then return false end
  if K.manqueObsidienne() == 0 or not trouverItem(K.SEAU_EAU) then return false end
  local vu, bloc = turtle.inspectDown()
  if not (vu and bloc.name == "minecraft:lava" and bloc.state and bloc.state.level == 0) then return false end
  if not turtle.detect() then            -- rien pour retenir l'eau devant
    local s = trouverItem(K.COBBLE)
    if not s then return false end
    turtle.select(s)
    turtle.place()
    turtle.select(1)
    if not turtle.detect() then return false end
  end
  local d = etat.dir
  etat.eau = { x = etat.x, z = etat.z, dir = d }
  sauver()
  orienter((d + 2) % 4)
  local ok = avancer()
  orienter(d)
  local verse = false
  if ok then
    turtle.select(trouverItem(K.SEAU_EAU))
    verse = turtle.place()
    turtle.select(1)
    sleep(0.2)
  end
  K.finirEau()
  return verse
end

-- A chaque passage a la base, une fois la bucheronne et la fermiere nees : s'il
-- manque des Ender Chests pour la mineuse, reunit de quoi les fabriquer.
-- Renvoie true si les 2 coffres sont la (la mineuse peut naitre).
-- `essai` (`pionniere laine`) : en fabrique 2 de plus, sans compter ceux du depot.
function K.coffresEnder(essai)
  if not K.LAINE or not etat.base or etat.nomade then return true end
  local stock = contenuDepot()
  local coffres = 0
  if not essai then
    for nom, k in pairs(stock) do if K.estCoffreEnder(nom) then coffres = coffres + k end end
  end
  local n = 2 - coffres
  if n <= 0 then
    etat.raisonCoffres, etat.obsidienneVoulue = nil, nil
    return true
  end
  local function attendre(raison)
    if raison ~= etat.raisonCoffres then
      etat.raisonCoffres = raison
      sauver()
      journal("Ender Chests : " .. tostring(raison))
    end
    return false
  end
  local obsidienne = 2 * n - (stock[K.OBSIDIENNE] or 0)
  etat.obsidienneVoulue = obsidienne > 0 and obsidienne or nil
  GARDER[K.SEAU_EAU] = obsidienne > 0 and 1 or nil
  if not atelierActif() then return attendre("il faut l'atelier") end
  local blanche = coffres > 0
  local laine = K.laineSuffisante(stock, n, blanche)
  -- le seau d'eau pour l'obsidienne (K.obsidienne) ; un 2e seau, si le fer le
  -- permet, pour qu'elle recolte encore la lave comme carburant
  local eau = false
  if obsidienne > 0 and K.OBSIDIENNE_FAIRE and not K.lireCreuset().creuset then
    if (stock[K.SEAU_EAU] or 0) > 0 then avoir(K.SEAU_EAU, 1)
    else
      if (stock[K.SEAU] or 0) < 2 and (stock[K.FER] or 0) >= 5 then
        local F = K.FER
        if K.faire({ [1] = F, [3] = F, [6] = F }, 1, "Bucket") then
          stock[F], stock[K.SEAU] = stock[F] - 3, (stock[K.SEAU] or 0) + 1
        end
      end
      eau = avoir(K.SEAU, 1)
    end
  end
  if not laine and K.enclosPossible(stock, blanche) then
    local ok, raison = K.laineEnclos(n, stock, blanche)
    if not ok and K.enclosPossible(contenuDepot(), blanche) then return attendre(raison) end
    stock = contenuDepot()
    laine = K.laineSuffisante(stock, n, blanche)
    if eau then eau = avoir(K.SEAU, 1) end        -- range au depot au retour
  end
  if not laine or eau then
    local sorti, raison = K.chercherLaine(laine and 0 or n, stock, blanche, eau)
    if not sorti and not laine then return attendre(raison) end
    if sorti and obsidienne > 0 then avoir(K.SEAU_EAU, 1) end
    stock = contenuDepot()
    laine = K.laineSuffisante(stock, n, blanche)
    if not laine then return attendre("il me manque de la laine (" .. n .. " de la meme couleur), je repartirai en chercher") end
  end
  -- Blaze Rods : sans prendre la poudre des yeux des hotes GPS
  local rods = 4 * n - (stock[K.BLAZE_ROD] or 0)
  if rods > 0 then
    local poudre = 3 * rods + (K.GPS and not K.gpsFini() and 4 or 0)
    if (stock[K.POUDRE] or 0) < poudre then
      return attendre(("laine prete ; poudre de blaze %d / %d"):format(stock[K.POUDRE] or 0, poudre))
    end
    local ok, err = K.faire({ [1] = K.POUDRE, [5] = K.POUDRE, [9] = K.POUDRE }, rods, "Blaze Rod")
    if not ok then return attendre(err) end
  end
  if (stock[K.OBSIDIENNE] or 0) < 2 * n then
    return attendre(("laine et Blaze Rods prets ; Obsidian %d / %d"):format(stock[K.OBSIDIENNE] or 0, 2 * n))
  end
  orienter(2)
  local perle = K.chercherPerle()
  if (stock[perle] or 0) < n then return attendre("il me manque des perles") end
  local bois = n - (stock[K.COFFRE] or 0)
  if bois > 0 then
    local planches, buche, nb = choisirBois(stock, 8 * bois)
    if not planches then return attendre("il me manque des buches pour les coffres en bois") end
    local ok, err = true, nil
    if buche then ok, err = K.faire({ [1] = buche }, nb, "lot(s) de planches") end
    if ok then
      local g = {}
      for _, c in ipairs(K.GRILLE_FOUR) do g[c] = planches end
      ok, err = K.faire(g, bois, "coffre(s)")
    end
    if not ok then return attendre(err) end
  end
  local B, O = K.BLAZE_ROD, K.OBSIDIENNE
  local ok, err = K.faire({ [1] = B, [2] = laine, [3] = B, [5] = O, [6] = K.COFFRE, [7] = O,
    [9] = B, [10] = perle, [11] = B }, n, "Ender Chest")
  if not ok then return attendre(err) end
  etat.raisonCoffres, etat.obsidienneVoulue, etat.laineEssai = nil, nil, nil
  sauver()
  journal("Ender Chests fabriques par la base")
  K.jalon("Ender Chests fabriques")
  deposer()
  return true
end

-- ---------------------------------------------------------------------
-- Constellation GPS : 4 ordinateurs hotes en l'air au-dessus de la base,
-- chacun avec un modem Ender (portee illimitee). Les tortues peuvent alors
-- connaitre leur position (gps.locate), par exemple pour retrouver leur
-- orientation ou leur place apres un arret.
--
-- Les coordonnees sont celles de la BASE (x droite, y haut, z devant, base
-- en 0, 0, 0) : les memes que celles que les tortues comptent deja. Rien a
-- saisir, et ca marche meme si Frank deplace la base. (Pas de coordonnees
-- Minecraft reelles : CC:Tweaked n'a aucun moyen de les connaitre ; les
-- distances, elles, sont exactes dans ce repere.) Si on veut un jour les
-- vraies, on peut changer le repere des hotes a la main.
--
-- Chaque hote est programme dans le berceau, a cote du lecteur de
-- disquette : la tortue ecrit « x y z numero » sur la disquette (fichier
-- gps_hote) ; l'ordinateur neuf, sans nom, s'ecrit un startup.lua qui
-- lance `gps host`, prend le nom gps-<numero> et tourne. La tortue le
-- reprend (il garde son numero et ses fichiers), le pose a sa place, et
-- pose le modem Ender a cote. Les positions donnees ci-dessous sont celles
-- des MODEMS ; l'ordinateur est un bloc plus loin en x. Elles sont en
-- l'air, bien au-dessus de tout ce qui bouge, et pas dans un meme plan.
--
-- Rien ne bloque : sans or, sans oeil, sans stone, elle attend le
-- passage suivant, et tout le reste continue comme avant.
-- ---------------------------------------------------------------------
K.GPS = true                  -- false : pas de constellation GPS
K.GPS_HOTES = { { -5, 4, -6 }, { 5, 4, -6 }, { 0, 4, 5 }, { 0, 10, -1 } }
K.FICHIER_GPS = "base_gps"
K.GPS_CARBURANT = 300         -- carburant minimal pour partir poser un hote

local function lireGps()
  local t
  if fs.exists(K.FICHIER_GPS) then
    local f = fs.open(K.FICHIER_GPS, "r")
    t = textutils.unserialize(f.readAll())
    f.close()
  end
  if type(t) ~= "table" then t = {} end
  t.hotes = t.hotes or {}
  t.ordi = t.ordi or {}
  return t
end

local function ecrireGps(g)
  local f = fs.open(K.FICHIER_GPS, "w")
  f.write(textutils.serialize(g))
  f.close()
end

function K.gpsFini() return lireGps().fini == true end

-- Ecrit (ou, avec texte = nil, efface) un fichier sur la disquette du
-- lecteur, en dessous de la tortue.
function K.fichierDisquette(nom, texte)
  local chemin
  for _ = 1, 20 do
    local ok, c = pcall(peripheral.call, "bottom", "getMountPath")
    if ok and c then chemin = c; break end
    sleep(0.1)
  end
  if not chemin then return false end
  if texte == nil then
    if fs.exists(chemin .. "/" .. nom) then fs.delete(chemin .. "/" .. nom) end
    return true
  end
  local f = fs.open(chemin .. "/" .. nom, "w")
  if not f then return false end
  f.write(texte)
  f.close()
  return true
end

-- Un ordinateur sur la tortue : celui du depot, sinon fabrique (7 stone,
-- 1 redstone, 1 vitre). Renvoie true, ou false, la raison et attendre.
function K.avoirOrdinateur()
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  if compterInventaire(estNom(K.ORDI)) > 0 then return true end
  if stock(K.ORDI) > 0 then
    if avoir(K.ORDI, 1) then return true end
    return false, "je n'arrive pas a prendre l'ordinateur au depot", false
  end
  if stock(K.REDSTONE) < 1 then return false, "il me manque 1 redstone pour l'ordinateur", false end
  local vitres = stock(K.VITRE) == 0
  if vitres and stock(K.VERRE) < 6 then
    return false, ("pas assez de verre : %d / 6"):format(stock(K.VERRE)), etat.cuisson == true
  end
  local okP, raisonP, attendreP = assurerPierre(7, stock(K.PIERRE))
  if not okP then return false, raisonP, attendreP end
  local liste = { { K.PIERRE, 7 }, { K.REDSTONE, 1 } }
  if vitres then liste[#liste + 1] = { K.VERRE, 6 } else liste[#liste + 1] = { K.VITRE, 1 } end
  for _, l in ipairs(liste) do
    if not avoir(l[1], l[2]) then
      return false, ("je n'arrive pas a prendre %d %s au depot"):format(l[2], l[1]), false
    end
  end
  local ok, err = true, nil
  if vitres then ok, err = fabriquer(K.GRILLE_VITRE, 1, "vitres") end
  if ok then ok, err = fabriquer(K.GRILLE_ORDI, 1, "ordinateur") end
  if not ok then return false, tostring(err), false end
  return true
end

-- Fabrique, programme et pose l'hote n. La tortue est a la base.
-- Renvoie true, ou false, la raison et attendre.
function K.poserHoteGps(n, g)
  local m = K.GPS_HOTES[n]
  local mx, my, mz = m[1], m[2], m[3]
  -- Un modem de bloc se declare a la position du bloc auquel il est colle (ici
  -- l'ordinateur, a mx + 1), pas a la sienne : `gps host` doit recevoir celle
  -- de l'ordinateur. Les hotes poses avant ce correctif (regle "modem") ont
  -- ete programmes avec mx : toute la constellation est decalee de 1 en x, et
  -- les hotes suivants gardent la meme regle pour qu'elle reste coherente.
  if not g.regle then
    g.regle = (next(g.hotes) or next(g.ordi) or g.porte) and "modem" or "ordi"
  end
  local decl = g.regle == "ordi" and mx + 1 or mx
  -- 1. ce qu'il faut, avant de partir (rien ne bouge si ca manque)
  local ok, raison, attendre = K.avoirModemEnder()
  if not ok then return false, raison, false end
  if g.porte ~= n and g.ordi[n] == nil then
    ok, raison, attendre = K.avoirOrdinateur()
    if not ok then return false, raison, attendre end
  end
  if not carburantIllimite() and turtle.getFuelLevel() < K.GPS_CARBURANT then
    refaireLePleinBase(K.GPS_CARBURANT)
    if turtle.getFuelLevel() < K.GPS_CARBURANT then
      return false, ("carburant trop bas pour poser un hote GPS (%d / %d)")
        :format(turtle.getFuelLevel(), K.GPS_CARBURANT), false
    end
  end

  sortieAtelier()
  ok, raison = allerAtelier(1)
  if ok then ok, raison = allerAxe("z", K.Z_LECTEUR) end
  if ok then ok, raison = allerAxe("x", 0) end
  -- 2. programmation dans le berceau (sauf si l'ordinateur est deja pret)
  if ok and g.porte ~= n and g.ordi[n] == nil then
    local okD, present = pcall(peripheral.call, "bottom", "isDiskPresent")
    if not (okD and present) then
      ok, raison = false, "pas de disquette dans le lecteur du central"
    else
      ok, raison = ecrireDisquette()        -- startup de la disquette a jour
      if ok then
        ok = K.fichierDisquette("gps_hote", ("%d %d %d %d"):format(decl, my, mz, n))
        if not ok then raison = "ecriture de gps_hote sur la disquette impossible" end
      end
    end
    if ok then ok, raison = allerAxe("z", K.Z_BERCEAU) end
    if ok then
      local vu, bloc = turtle.inspectDown()
      if vu and (bloc.name:find("turtle") or bloc.name:find("computer")) then
        ok, raison = false, "berceau occupe (0, 0, -4)", false
      else
        ok, raison = poserDessous(K.ORDI)
      end
    end
    if ok then
      pcall(peripheral.call, "bottom", "turnOn")
      local pret = false
      for _ = 1, 40 do
        local okL, nom = pcall(peripheral.call, "bottom", "getLabel")
        if okL and nom == "gps-" .. n then pret = true; break end
        sleep(0.5)
      end
      if not pret then
        ok, raison = false, "l'ordinateur ne s'est pas programme (disquette ?)"
      elseif not turtle.digDown() then
        ok, raison = false, "impossible de reprendre l'ordinateur"
      else
        g.porte = n
        ecrireGps(g)
      end
    end
  end
  -- 3. vers sa place, toujours par l'ouest (cote modem) et par-dessus :
  -- un ordinateur deja pose (reprise) ne barre jamais la route. S = case
  -- a l'ouest du modem ; modem en M, ordinateur en C, un bloc a l'est.
  if ok then
    ok, raison = allerAxe("y", my + 1)
    -- hotes de derriere : d'abord de cote, pour ne pas traverser la ferme
    if mz <= K.FERME.z2 then
      if ok then ok, raison = allerAxe("x", mx - 1) end
      if ok then ok, raison = allerAxe("z", mz) end
    else
      if ok then ok, raison = allerAxe("z", mz) end
      if ok then ok, raison = allerAxe("x", mx - 1) end
    end
    if ok then ok, raison = allerAxe("y", my) end
  end
  local modemPose = false
  if ok then
    orienter(1)
    local vu, bloc = turtle.inspect()
    modemPose = vu and bloc.name == K.MODEM_ENDER
  end
  if ok and not modemPose then
    -- entre dans la case du modem pour voir et poser l'ordinateur
    local vu, bloc = turtle.inspect()
    if vu and bloc.name == K.ORDI then
      ok, raison = false, "un ordinateur occupe la place du modem de l'hote " .. n
    elseif vu and not estLiquide(bloc.name) and not turtle.dig() then
      ok, raison = false, "impossible de degager la place du modem de l'hote " .. n
    end
    if ok then ok, raison = allerAxe("x", mx) end
    if ok then
      orienter(1)
      local vu2, bloc2 = turtle.inspect()
      if not (vu2 and bloc2.name == K.ORDI) then
        if vu2 and not estLiquide(bloc2.name) and not turtle.dig() then
          ok, raison = false, "impossible de degager la place de l'hote " .. n
        else
          local slot = trouverItem(K.ORDI)
          if not slot then
            ok, raison = false, "plus d'ordinateur sur moi pour l'hote " .. n
          else
            turtle.select(slot)
            local pose, r = turtle.place()
            turtle.select(1)
            if not pose then ok, raison = false, "pose de l'hote refusee : " .. tostring(r) end
          end
        end
      end
      if ok then
        pcall(peripheral.call, "front", "turnOn")
        g.porte = nil
        g.ordi[n] = true
        ecrireGps(g)
      end
    end
    if ok then ok, raison = allerAxe("x", mx - 1) end
    if ok then
      orienter(1)
      local slot = trouverItem(K.MODEM_ENDER)
      if not slot then
        ok, raison = false, "plus de modem Ender sur moi pour l'hote " .. n
      else
        turtle.select(slot)
        local pose, r = turtle.place()
        turtle.select(1)
        if not pose then ok, raison = false, "pose du modem Ender refusee : " .. tostring(r) end
      end
    end
  end
  if ok then
    g.hotes[n] = { mx, my, mz }
    ecrireGps(g)
    journal(("Hote GPS %d pose : modem en (%d, %d, %d)"):format(n, mx, my, mz))
  end
  local _, retourOk = finSortie(ok, raison)
  if not retourOk then return false, "retour de la pose GPS impossible", false end
  if not ok then return false, tostring(raison), false end
  deposer()
  return true
end

-- Un passage a la base : un hote a la fois, au plus tous les 4.
function K.gps()
  etat.gpsAttendre = nil
  if not K.GPS or not etat.base and etat.type ~= "gps" then return end
  local c = lireCentral()
  if not (c.ordi and c.lecteur and c.disquette and c.modem) then return end
  if CENTRAL_ENDER and not c.ender then return end   -- l'or va d'abord au central
  if not atelierActif() then return end
  local g = lireGps()
  if g.fini then return end
  if lireUsine().enPose then return end               -- le berceau sert a la tortue
  for n = 1, #K.GPS_HOTES do
    if not g.hotes[n] then
      local ok, raison, attendre = K.poserHoteGps(n, g)
      if not ok then
        etat.gpsAttendre = attendre
        if raison ~= etat.raisonGps then
          etat.raisonGps = raison
          sauver()
          journal(("GPS (hote %d) : %s"):format(n, tostring(raison)))
        end
        return
      end
    end
  end
  etat.raisonGps = nil
  g.fini = true
  ecrireGps(g)
  -- la disquette n'a plus besoin du fichier : un ordinateur neuf posé
  -- plus tard ne se prendrait pas pour un hote
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.Z_LECTEUR) end
  if ok then ok, err = allerAxe("x", 0) end
  if ok then K.fichierDisquette("gps_hote", nil) end
  finSortie(ok, err)
  journal("Constellation GPS en place : 4 hotes")
  K.jalon("GPS en place", "4 hotes")
  K.gpsVerifier()
end

-- A la base (0, 0, 0) : la tortue doit se lire en (0, 0, 0). Au plus
-- quelques essais, jamais bloquant ; sans modem sur elle, rien a faire.
function K.gpsVerifier()
  local g = lireGps()
  if g.fini and not g.verifie and not g.reessai then g.reessai = true; g.essais = 0; ecrireGps(g) end
  if not g.fini or g.verifie or (g.essais or 0) >= 5 then return end   -- pas d'hotes : rien a lire
  if etat.x ~= 0 or etat.y ~= 0 or etat.z ~= 0 then return end
  if not (radio.localiser and radio.actif()) then return end
  g.essais = (g.essais or 0) + 1
  local x, y, z = radio.localiser(3)
  if not x then
    ecrireGps(g)
    journal("GPS : pas de reponse des hotes (essai " .. g.essais .. ")")
    return
  end
  x = x + (g.regle == "ordi" and 0 or 1)   -- constellation ancienne : decalee de 1 en x
  if x == 0 and y == 0 and z == 0 then
    g.verifie = true
    journal("GPS verifie : la base se lit en (0, 0, 0)")
    K.jalon("GPS verifie")
  else
    journal(("GPS : lu (%d, %d, %d) au lieu de (0, 0, 0) (essai %d)"):format(x, y, z, g.essais))
  end
  ecrireGps(g)
end

-- ---------------------------------------------------------------------
-- Stockage Functional Storage (Drawers) : voir /stockage.md du projet
--
-- Si le depot (derriere la base) est un Storage Controller et non un coffre,
-- le stock vit dans des Drawers relies a lui. Sans Controller, rien de tout
-- cela ne se declenche (K.STOCK = false coupe aussi la pose).
--
-- Kit : le Controller (pose a la place du coffre de depot), le Linking Tool
-- et quelques Drawers dans la tortue. Au passage a la base elle les pose dans
-- un massif derriere les fours, de bas en haut, et relie chacun avec
-- le Linking Tool :
--   colonnes x = -2 .. -7, rangee z = -1, couches y = 0 .. 3 (portee 8)
-- puis, quand il reste peu de cases libres, elle fabrique 4 Drawers 2x2
-- (10 buches) et les pose de meme. L'outil est lie au Controller une seule
-- fois (place() face a lui). La tortue passe AU-DESSUS du massif (y = couche+1).
-- ---------------------------------------------------------------------
K.STOCK = true
K.LINKING_TOOL = "functionalstorage:linking_tool"
K.STOCK_X = { -2, -3, -4, -5, -6, -7 }
K.STOCK_Z = -1
K.STOCK_COUCHES = 4
K.STOCK_LIBRES_MIN = 4       -- sous ce nombre de cases libres : un nouveau lot de Drawers
K.STOCK_BUCHES = 10          -- buches pour 4 Drawers 2x2 (37 planches), en plus de la reserve
K.BOIS_DRAWER = { oak = true, spruce = true, birch = true, jungle = true,
  acacia = true, dark_oak = true, cherry = true, mangrove = true }

-- Le depot est-il un Storage Controller ?
function K.depotControleur()
  orienter(2)
  local t = peripheral.getType and peripheral.getType("front")
  if type(t) ~= "string" then return false end
  return t:find("functionalstorage", 1, true) ~= nil and t:find("controller", 1, true) ~= nil
end

function K.estDrawer(nom)
  return nom:match("^functionalstorage:[%l_]+_[124]$") ~= nil
    and not nom:find("fluid", 1, true) and not nom:find("framed", 1, true)
end

-- La tortue garde sur elle le Linking Tool et les Drawers a poser.
setmetatable(GARDER, { __index = function(_, nom)
  if nom == K.LINKING_TOOL then return 1 end
  if K.estDrawer(nom) then return 64 end
end })

-- Cases (d'objets) du Controller : libres, total. nil si illisible.
function K.libresDepot()
  orienter(2)
  local okT, taille = pcall(peripheral.call, "front", "size")
  local okL, liste = pcall(peripheral.call, "front", "list")
  if not (okT and okL and type(taille) == "number" and type(liste) == "table") then return nil end
  local n = 0
  for _ in pairs(liste) do n = n + 1 end
  return taille - n, taille
end

-- Retire n `nom` du Controller vers la tortue : SEUL point d'extraction.
-- Essai en jeu (23 dec., Frank) : turtle.suck prend bien la premiere case, mais
-- pushItems du Controller vers lui-meme (case 1) echoue ; en revanche
-- pushItems du Controller vers un coffre colle a une autre face de la tortue
-- marche. Le guichet est donc le COFFRE DU HAUT (carburant, au-dessus de la
-- base) : l'objet y est pousse, amene en case 1 (pushItems du coffre vers lui-
-- meme, comme prendreDuDepot sur un coffre), puis aspire par suckUp. Ce qui
-- n'a pas pu etre pris retourne au Controller.
function K.retirerDuControleur(nom, n)
  orienter(2)
  local pris = 0
  if not (peripheral.hasType and peripheral.hasType("top", "inventory")) then
    if not etat.stockGuichet then
      etat.stockGuichet = true
      journal("Depot : il me faut un coffre au-dessus de la base (guichet du Controller)")
    end
    return 0
  end
  for _ = 1, 30 do
    if pris >= n then break end
    local ok, contenu = pcall(peripheral.call, "front", "list")
    if not ok or type(contenu) ~= "table" then break end
    local k
    for s, it in pairs(contenu) do
      if it.name == nom and (not k or s < k) then k = s end
    end
    if not k then break end
    local veut = math.min(64, n - pris, contenu[k].count)
    local okP, m = pcall(peripheral.call, "front", "pushItems", "top", k, veut)
    if not okP or type(m) ~= "number" or m == 0 then
      if not etat.stockGuichet then
        etat.stockGuichet = true
        journal("Depot : le coffre du haut refuse " .. nom .. " (plein ?)")
      end
      break
    end
    -- l'amener en case 1 du coffre du haut
    local okT, haut = pcall(peripheral.call, "top", "list")
    haut = okT and type(haut) == "table" and haut or {}
    local j
    for s, it in pairs(haut) do
      if it.name == nom and (not j or s < j) then j = s end
    end
    if j and j ~= 1 then
      local libre
      if haut[1] then
        local okS, taille = pcall(peripheral.call, "top", "size")
        for s = 2, (okS and taille or 27) do
          if not haut[s] then libre = s; break end
        end
        if libre then pcall(peripheral.call, "top", "pushItems", "top", 1, 64, libre) end
      end
      if haut[1] and not libre then
        pcall(peripheral.call, "top", "pushItems", "front", j, m)   -- pas de place : on rend
        break
      end
      pcall(peripheral.call, "top", "pushItems", "top", j, 64, 1)
    end
    local avant = compterInventaire(estNom(nom))
    turtle.select(1)
    turtle.suckUp(m)
    local recu = compterInventaire(estNom(nom)) - avant
    if recu < m then pcall(peripheral.call, "top", "pushItems", "front", 1, m - math.max(recu, 0)) end
    if recu <= 0 then break end
    pris = pris + recu
  end
  turtle.select(1)
  return pris
end

-- Un meme objet dans plusieurs cases du Controller : turtle.drop (CC:Tweaked,
-- ForgeItemContainer.move) insere dans la PREMIERE case qui accepte, dans l'ordre
-- de liaison des Drawers, sans chercher avant la case qui contient deja cet
-- objet. Une case videe plus tot (un stock tombe a 0) recoit donc le depot suivant.
-- On regroupe : chaque doublon passe par un tampon du coffre du haut
-- (pushItems du Controller vers le coffre, puis pullItems vers la case voulue
-- du Controller), dans la case la plus proche du debut. Rend le nombre de cases liberees.
function K.regrouperControleur()
  orienter(2)
  if not (peripheral.hasType and peripheral.hasType("top", "inventory")) then return 0 end
  local ok, contenu = pcall(peripheral.call, "front", "list")
  if not ok or type(contenu) ~= "table" then return 0 end
  local parNom = {}
  for slot, it in pairs(contenu) do
    local l = parNom[it.name] or {}
    parNom[it.name] = l
    l[#l + 1] = { slot = slot, n = it.count }
  end
  local doublons = false
  for _, piles in pairs(parNom) do if #piles > 1 then doublons = true end end
  if not doublons then return 0 end
  -- une case libre du coffre du haut sert de tampon
  local okS, taille = pcall(peripheral.call, "top", "size")
  local okH, haut = pcall(peripheral.call, "top", "list")
  if not (okS and okH and type(taille) == "number" and type(haut) == "table") then return 0 end
  local tampon
  for s = taille, 1, -1 do
    if not haut[s] then tampon = s; break end
  end
  if not tampon then return 0 end
  local function appel(cote, methode, ...)
    local okA, r = pcall(peripheral.call, cote, methode, ...)
    return okA and type(r) == "number" and r or 0
  end
  local liberees, deplaces = 0, 0
  for nom, piles in pairs(parNom) do
    if #piles > 1 then
      table.sort(piles, function(a, b) return a.slot < b.slot end)
      local okD, det = pcall(peripheral.call, "front", "getItemDetail", piles[1].slot)
      local max = (okD and type(det) == "table" and det.maxCount) or 64
      if max > 1 then
        local cible = piles[1].slot
        for k = 2, #piles do
          local reste, bloque = piles[k].n, false
          for _ = 1, 40 do
            if reste <= 0 or bloque then break end
            local m = appel("front", "pushItems", "top", piles[k].slot, math.min(max, reste), tampon)
            if m <= 0 then break end
            local r = appel("front", "pullItems", "top", tampon, m, cible)
            if r < m then
              -- case cible pleine ou objet different : le reste retourne d'ou il vient
              bloque = true
              local rend = m - r
              rend = rend - appel("front", "pullItems", "top", tampon, rend, piles[k].slot)
              if rend > 0 then appel("front", "pullItems", "top", tampon, rend) end
            end
            reste = reste - r
            deplaces = deplaces + r
          end
          if reste <= 0 then liberees = liberees + 1 end
          if bloque then break end
        end
      end
    end
  end
  if liberees > 0 then
    journal(("Depot : %d case(s) du Controller liberee(s) en regroupant les doublons (%d objets deplaces)"):format(liberees, deplaces))
  end
  return liberees
end

-- Un Drawer porte par la tortue : case, nom, nombre de cases d'objets.
function K.drawerSurMoi()
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and K.estDrawer(d.name) then return slot, d.name, tonumber(d.name:match("_(%d)$")) end
  end
  return nil
end

-- Cellule i (0, 1, 2...) du massif : x, y, z. Couche par couche.
function K.celluleStock(i)
  local n = #K.STOCK_X
  return K.STOCK_X[i % n + 1], math.floor(i / n), K.STOCK_Z
end

-- Drawers deja fabriques qui attendent au Controller (kit) : jusqu'a 4 sur la tortue.
function K.drawersDuDepot(n)
  orienter(2)
  local ok, contenu = pcall(peripheral.call, "front", "list")
  if not ok or type(contenu) ~= "table" then return end
  for _, it in pairs(contenu) do
    if K.estDrawer(it.name) then
      prendreDuDepot(it.name, math.min(n or 4, it.count))
      return
    end
  end
end

-- Fabrique 4 Drawers 2x2 (buches -> planches -> 4 coffres -> 2x2).
function K.fabriquerDrawers()
  local stock = contenuDepot()
  local buche, bois
  for nom, k in pairs(stock) do
    local b = nom:match("^minecraft:(%l[%l_]*)_log$")
    if b and K.BOIS_DRAWER[b] and k >= BUCHES_A_GARDER + K.STOCK_BUCHES then buche, bois = nom, b; break end
  end
  if not buche then
    return false, ("il faut %d buches d'une meme essence en plus des %d gardees"):format(K.STOCK_BUCHES, BUCHES_A_GARDER)
  end
  local W, C = "minecraft:" .. bois .. "_planks", "minecraft:chest"
  local function faire(grille, nb, quoi)
    local besoin = {}
    for _, nom in pairs(grille) do besoin[nom] = (besoin[nom] or 0) + nb end
    for nom, k in pairs(besoin) do
      if not avoir(nom, k) then return false, "introuvable au depot : " .. nom end
    end
    return fabriquer(grille, nb, quoi)
  end
  local ok, err = faire({ [1] = buche }, K.STOCK_BUCHES, "planches")
  if not ok then return false, err end
  ok, err = faire({ [1] = W, [2] = W, [3] = W, [5] = W, [7] = W, [9] = W, [10] = W, [11] = W }, 4, "coffres")
  if not ok then return false, err end
  return faire({ [1] = C, [2] = W, [3] = C, [5] = W, [6] = W, [7] = W, [9] = C, [10] = W, [11] = C },
    1, "4 Drawers 2x2 (" .. bois .. ")")
end

-- Lie le Linking Tool au Controller (place() face a lui), une seule fois.
function K.lierOutil()
  local s = etat.stock
  if s.outilLie then return true end
  local slot = trouverItem(K.LINKING_TOOL)
  if not slot then return false, "pas de Linking Tool sur moi" end
  orienter(2)
  turtle.select(slot)
  local ok, raison = turtle.place()
  turtle.select(1)
  if not ok then return false, "le Linking Tool refuse le Controller : " .. tostring(raison) end
  s.outilLie = true
  sauver()
  journal("Linking Tool lie au Storage Controller")
  K.jalon("Linking Tool lie au Storage Controller")
  return true
end

-- Se place au-dessus de la cellule i (par-dessus le massif).
function K.versCellule(i)
  local x, c = K.celluleStock(i)
  local ok, err = allerAxe("y", math.max(etat.y, c + 1))
  if ok then ok, err = allerAxe("x", x) end
  if ok then ok, err = allerAxe("y", c + 1) end
  return ok, err
end

-- Relie la cellule i (le Drawer est dessous) avec le Linking Tool.
function K.relierCellule(i)
  local slot = trouverItem(K.LINKING_TOOL)
  if not slot then return false, "pas de Linking Tool sur moi" end
  turtle.select(slot)
  local ok, raison = turtle.placeDown()
  turtle.select(1)
  if not ok then return false, "liaison refusee : " .. tostring(raison) end
  return true
end

-- Passage a la base : pose et relie les Drawers, en fabrique si les cases
-- manquent. Un Drawer pose mais pas relie est repris au passage suivant.
function K.stockage()
  if not K.STOCK or not K.depotControleur() then return end
  etat.stock = etat.stock or { n = 0 }
  local s = etat.stock
  local cap = #K.STOCK_X * K.STOCK_COUCHES
  local libres, taille = K.libresDepot()
  if not libres then return end
  if K.regrouperControleur() > 0 then libres, taille = K.libresDepot() end
  local aRelier = s.aRelier or {}
  local besoin = taille == 0 or libres <= K.STOCK_LIBRES_MIN
  if #aRelier == 0 then
    if not besoin then return end
    if s.n >= cap then
      if not s.plein then s.plein = true; sauver(); journal("Massif de Drawers plein : agrandis-le a la main") end
      return
    end
    if not K.drawerSurMoi() then
      K.drawersDuDepot()
    end
    if not K.drawerSurMoi() then
      if not atelierActif() then return end
      local ok, raison = K.fabriquerDrawers()
      if not ok then
        if raison ~= etat.raisonStock then
          etat.raisonStock = raison
          sauver()
          journal("Drawers : " .. tostring(raison))
        end
        return
      end
      etat.raisonStock = nil
      if not K.drawerSurMoi() then return end
    end
  end
  -- le Linking Tool (et des Drawers) peuvent attendre au Controller : on les prend
  if not trouverItem(K.LINKING_TOOL) then avoir(K.LINKING_TOOL, 1) end
  local ok, raison = K.lierOutil()
  if not ok then
    if raison ~= etat.raisonStock then etat.raisonStock = raison; sauver(); journal("Drawers : " .. raison) end
    return
  end

  sortieAtelier()
  local fait = {}
  local ok2, err = allerAtelier(1)
  if ok2 then ok2, err = allerAxe("z", K.STOCK_Z) end
  -- d'abord les liaisons en retard
  while ok2 and #aRelier > 0 do
    local i = aRelier[1]
    ok2, err = K.versCellule(i)
    if ok2 then
      local vu, b = turtle.inspectDown()
      if vu and K.estDrawer(b.name) then
        local okL, rL = K.relierCellule(i)
        if not okL then ok2, err = false, rL end
      end
    end
    if ok2 then table.remove(aRelier, 1) end
  end
  s.aRelier = aRelier
  -- puis les nouveaux Drawers, tant qu'il y en a sur la tortue
  while ok2 and s.n < cap do
    local slot, nom, cases = K.drawerSurMoi()
    if not slot then break end
    local i = s.n
    ok2, err = K.versCellule(i)
    if not ok2 then break end
    local vu, b = turtle.inspectDown()
    if not (vu and K.estDrawer(b.name)) then
      if vu and not estLiquide(b.name) then turtle.digDown() end
      turtle.select(slot)
      local pose, rp = turtle.placeDown()
      turtle.select(1)
      if not pose then ok2, err = false, "pose du Drawer refusee : " .. tostring(rp); break end
    else
      cases = tonumber(b.name:match("_(%d)$")) or cases
    end
    s.n = s.n + 1
    s.attendu = (s.attendu or 0) + cases
    fait[#fait + 1] = i
    sauver()
    local okL, rL = K.relierCellule(i)
    if not okL then
      aRelier[#aRelier + 1] = i
      s.aRelier = aRelier
      journal("Drawer " .. i .. " pose mais " .. rL)
      sauver()
    end
  end
  -- retour : par-dessus le massif, puis le couloir
  if etat.z ~= 0 then
    local okR = allerAxe("x", -1)
    if okR then okR = allerAxe("y", 1) end
    if not okR and ok2 then ok2, err = false, "retour au couloir impossible" end
  end
  if not finSortie(ok2, err) then return end
  if #fait > 0 then
    local _, apres = K.libresDepot()
    journal(("Drawers : %d pose(s), Controller %s -> %s cases"):format(#fait, tostring(taille), tostring(apres)))
    if apres and taille and apres > taille then K.jalon("Premiers Drawers poses et relies") end
    if apres and apres == taille then
      -- rien de relie : on reessaiera
      for _, i in ipairs(fait) do
        local deja = false
        for _, a in ipairs(s.aRelier) do if a == i then deja = true end end
        if not deja then s.aRelier[#s.aRelier + 1] = i end
      end
      journal("Drawers : le Controller ne voit aucune case de plus, nouvelle liaison au prochain passage")
      sauver()
    end
  end
  deposer()
end

-- Passage a la base : depot, sable si le stock est bas, puis atelier
-- s'il existe.
-- ---------------------------------------------------------------------
-- Mekanism, tier 1 : infuseur metallurgique + generateur a chaleur.
-- Fabriques et poses a l'extremite de l'atelier, sur la couche des fours :
-- le generateur en x = K.X_GENERATEUR, l'infuseur en x = K.X_INFUSEUR.
-- L'energie sort du generateur par sa FACE AVANT seulement : posee de face
-- (la tortue regarde l'ouest depuis la case de l'infuseur), elle regarde vers
-- l'infuseur. Le journal note l'orientation lue (a verifier en jeu).
-- ---------------------------------------------------------------------
K.MACHINES = true               -- false : jamais de machines Mekanism
K.INFUSEUR = "mekanism:metallurgic_infuser"
K.GENERATEUR = "mekanismgenerators:heat_generator"
K.LINGOT_CUIVRE = "minecraft:copper_ingot"
K.X_INFUSEUR, K.X_GENERATEUR = -7, -8

-- Cuivre : le minerai n'est creuse (et suivi) que tant que le stock est sous
-- K.CUIVRE_ARRET (inconnu au depart = on ne creuse pas). Mis a jour quand la tortue
-- depose du cuivre (stock lu au depot) et quand les machines comptent leurs
-- ingredients ; redescend sous K.CUIVRE_VOULU = on creuse de nouveau.
function K.cuivreSuffit(stock)
  local actuel = etat.cuivreManque == true
  local manque = stock < (actuel and K.CUIVRE_ARRET or K.CUIVRE_VOULU)
  if manque ~= actuel then
    etat.cuivreManque = manque
    sauver()
    journal(manque and ("Cuivre : %d, je creuse aussi le minerai de cuivre"):format(stock)
      or ("Cuivre : %d, j'ai ce qu'il faut"):format(stock))
  end
end
function K.machinesFaites()
  local m = etat.machines or {}
  return m.infuseur and ((m.generateur and m.poches) or m.solaire or m.cuivre) and true or false
end

-- Ressources, fabrication (infuseur d'abord) ; renvoie ok ou false, raison.
function K.avoirMachines()
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  local m0 = etat.machines or {}
  local solaire = m0.sansLave            -- Solar Generator du kit : pas de Heat Generator
  local aInfuseur = stock(K.INFUSEUR) > 0 or (solaire and m0.infuseur) or false
  local aGenerateur = solaire or stock(K.GENERATEUR) > 0
  -- une buche d'une espece du depot (pour les 2 planches du generateur)
  local buche
  if not aGenerateur then
    local ok, contenu = pcall(peripheral.call, "front", "list")
    if ok and type(contenu) == "table" then
      for _, it in pairs(contenu) do
        if estBuche(it.name) and (not buche or it.count > buche.count) then buche = it end
      end
    end
    if not buche then
      for slot = 1, 16 do
        local d = turtle.getItemDetail(slot)
        if d and estBuche(d.name) then buche = d; break end
      end
    end
  end
  local planche = buche and buche.name:gsub("_log$", "_planks"):gsub("_stem$", "_planks") or nil
  local F, O, C, R = K.FER, K.LINGOT_OSMIUM, K.LINGOT_CUIVRE, K.REDSTONE
  K.cuivreSuffit(stock(C) + stock("minecraft:raw_copper"))
  local fours = (aInfuseur and 0 or 2) + (aGenerateur and 0 or 1)
  local besoin = {
    { F, (aInfuseur and 0 or 4) + (aGenerateur and 0 or 3), "lingots de fer" },
    { O, (aInfuseur and 0 or 1) + (aGenerateur and 0 or 1), "lingots d'osmium" },
    { C, aGenerateur and 0 or 2, "lingots de cuivre" },
    { R, aInfuseur and 0 or 2 + K.RESERVE_REDSTONE, "redstone (reserve de " .. K.RESERVE_REDSTONE .. " comprise)" },
    { K.COBBLE, 8 * fours + ((m0.poches or solaire) and 0 or 16), "cobblestone (fours + scellement des cavites)" },
  }
  local manque = {}
  for _, b in ipairs(besoin) do
    if b[2] > 0 and stock(b[1]) < b[2] then
      manque[#manque + 1] = ("%d %s (%d)"):format(b[2], b[3], stock(b[1]))
    end
  end
  if not aGenerateur and not buche then manque[#manque + 1] = "1 buche" end
  if #manque > 0 then
    return false, "il me manque " .. table.concat(manque, ", "),
      #manque == 1 and manque[1]:find("cobblestone", 1, true) ~= nil
  end

  local function faire(grille, nb, quoi)
    local need = {}
    for _, nom in pairs(grille) do need[nom] = (need[nom] or 0) + nb end
    for nom, n in pairs(need) do
      if not avoir(nom, n) then return false, "introuvable au depot : " .. nom end
    end
    return fabriquer(grille, nb, quoi)
  end
  local function four(nb)
    local g = {}
    for _, c in ipairs(K.GRILLE_FOUR) do g[c] = K.COBBLE end
    return faire(g, nb, "four(s)")
  end
  local ok, err
  if not aInfuseur then
    ok, err = four(2)
    if not ok then return false, err end
    local U = K.FOUR
    ok, err = faire({ [1] = F, [2] = U, [3] = F, [5] = R, [6] = O, [7] = R,
      [9] = F, [10] = U, [11] = F }, 1, "infuseur metallurgique")
    if not ok then return false, err end
  end
  if not aGenerateur then
    ok, err = faire({ [1] = buche.name }, 1, "planches")
    if not ok then return false, err end
    ok, err = four(1)
    if not ok then return false, err end
    local W = planche
    ok, err = faire({ [1] = F, [2] = F, [3] = F, [5] = W, [6] = O, [7] = W,
      [9] = C, [10] = K.FOUR, [11] = C }, 1, "generateur a chaleur")
    if not ok then return false, err end
  end
  return true
end

-- Il ne manque plus que de la cobblestone (fours + scellement des cavites) :
-- personne d'autre n'en apporte (la mineuse n'en depose jamais), donc elle
-- va la miner devant la base. Pause apres chaque sortie (5 min, 30 min si le
-- puits ne donne plus rien) : pas de boucle de sorties inutiles.
K.PAUSE_COBBLE = 5 * 60 * 1000
K.PAUSE_COBBLE_VAIN = 30 * 60 * 1000
function K.chercherCobble()
  local maintenant = os.epoch("utc")
  if etat.cobblePause and maintenant < etat.cobblePause then return end
  local ok, err = minerCobble()
  if ok then
    deposer()
    etat.cobblePause = maintenant + K.PAUSE_COBBLE
  else
    etat.cobblePause = maintenant + K.PAUSE_COBBLE_VAIN
    journal("Cobblestone pour les machines : " .. tostring(err))
  end
  sauver()
end

function K.machines1(force)
  if not K.MACHINES or K.machinesFaites() then return end
  if not atelierActif() then return end
  if not force then
    if not etat.base or not centralFini() then return end
    local u = lireUsine()
    for _, r in ipairs(K.ROLES_BASE) do
      if not (u.roles and u.roles[r]) then return end   -- les tortues d'abord
    end
    -- Plus d'attente du GPS (decision de Frank, 23 dec.) : il ne consomme que de
    -- l'or ; les machines, du fer, de l'osmium, du cuivre et de la redstone.
  end
  etat.machines = etat.machines or {}
  local m = etat.machines
  -- agencement de la PR 74 (machines a y = 0, sans cavites de lave) : on les
  -- reprend et on les repose enfoncees, plus bas
  local ancien = m.generateur and not m.poches
  if not (m.generateur or m.poches or m.infuseur) then
    -- un Solar Generator et son cable dans le kit : pas de lave a verser
    orienter(2)
    local function aDans(nom) return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0) > 0 end
    m.sansLave = K.SOLAIRE and aDans(K.SOLAR) and aDans(K.CABLE) or nil
  end
  local ok0, raison0, cobbleSeule = true, nil, false
  if not ancien then ok0, raison0, cobbleSeule = K.avoirMachines() end
  if not ok0 then
    if raison0 ~= etat.raisonMachines then
      etat.raisonMachines = raison0
      sauver()
      journal("Machines Mekanism : " .. tostring(raison0))
    end
    if cobbleSeule then K.chercherCobble() end
    return
  end
  etat.raisonMachines = nil
  sauver()

  if m.sansLave then
    if not m.solaire then avoir(K.SOLAR, 1) end
    if not m.cable then avoir(K.CABLE, 1) end
    if not m.infuseur then avoir(K.INFUSEUR, 1) end
  elseif not m.poches then avoir(K.COBBLE, 16) end     -- scellement des cavites
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok and ancien then ok, err = K.retirerAncien(m) end
  if ok and m.sansLave then ok, err = K.poserInfuseurSolaire(m)
  elseif ok and not m.generateur then ok, err = K.poserMachines(m) end
  if not finSortie(ok, err) then return false end
  if not ok then
    local raison = tostring(err)
    if raison ~= etat.raisonMachines then
      etat.raisonMachines = raison
      sauver()
      journal("Machines Mekanism : " .. raison)
    end
    return
  end
  if K.machinesFaites() then
    journal("Machines Mekanism en place : Metallurgic Infuser et "
      .. (m.solaire and "Solar Generator" or "Heat Generator"))
  end
  deposer()
end

-- ---------------------------------------------------------------------
-- Enrichment Chamber : seconde unite, a z = K.Z_CHAMBRE, machine en x=-7,
-- avec SA source d'energie : un Solar Generator (voir K.solaire), donc sans
-- lave (u.sansLave). Les parties commencees avant le solaire ont a la place un
-- Heat Generator en x=-8 et trois cavites de lave : on n'y touche pas.
-- Fabriquee quand les circuits et lingots d'acier de l'infuseur (et 4
-- redstone) sont au depot.
-- ---------------------------------------------------------------------
K.Z_CHAMBRE = 4
K.CASING = "mekanism:steel_casing"
K.CHAMBRE = "mekanism:enrichment_chamber"
K.CIRCUIT, K.ACIER = "mekanism:basic_control_circuit", "mekanism:ingot_steel"

function K.chambreFaite()
  local u = etat and etat.machines and etat.machines.u2
  return u and u.chambre and ((u.generateur and u.poches) or u.solaire) and true or false
end

function K.faire(grille, nb, quoi)
  local need = {}
  for _, nom in pairs(grille) do need[nom] = (need[nom] or 0) + nb end
  for nom, n in pairs(need) do
    if not avoir(nom, n) then return false, "introuvable au depot : " .. nom end
  end
  return fabriquer(grille, nb, quoi)
end

function K.four(nb)
  local g = {}
  for _, c in ipairs(K.GRILLE_FOUR) do g[c] = K.COBBLE end
  return K.faire(g, nb, "four(s)")
end

-- Ressources et fabrication : Steel Casing, Enrichment Chamber, 2e Heat Generator.
function K.avoirChambre(u)
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  local aChambre, aCasing = stock(K.CHAMBRE) > 0, stock(K.CASING) > 0
  local aGen = u.sansLave or stock(K.GENERATEUR) > 0      -- sansLave : pas de Heat Generator
  local buche
  if not aGen then
    local ok, contenu = pcall(peripheral.call, "front", "list")
    if ok and type(contenu) == "table" then
      for _, it in pairs(contenu) do
        if estBuche(it.name) and (not buche or it.count > buche.count) then buche = it end
      end
    end
    if not buche then
      for slot = 1, 16 do
        local d = turtle.getItemDetail(slot)
        if d and estBuche(d.name) then buche = d; break end
      end
    end
  end
  local planche = buche and buche.name:gsub("_log$", "_planks"):gsub("_stem$", "_planks") or nil
  local F, O, C, A, Ci, S, G, X = K.FER, K.LINGOT_OSMIUM, K.LINGOT_CUIVRE, K.REDSTONE, K.CIRCUIT, K.ACIER, K.VERRE, K.CASING
  local faitCasing = aChambre or aCasing
  local besoin = {
    { A, aChambre and 0 or 4 + K.reserveRedstone(), "redstone (reserve de " .. K.reserveRedstone() .. " comprise)" },
    { Ci, aChambre and 0 or 2, "Basic Control Circuit" },
    { S, faitCasing and 0 or 4, "Steel Ingot" },
    { G, faitCasing and 0 or 4, "verre" },
    { F, (aChambre and 0 or 2) + (aGen and 0 or 3), "lingots de fer" },
    { O, (faitCasing and 0 or 1) + (aGen and 0 or 1), "lingots d'osmium" },
    { C, aGen and 0 or 2, "lingots de cuivre" },
    { K.COBBLE, (aGen and 0 or 8) + ((u.poches or u.sansLave) and 0 or 16), "cobblestone (four + scellement des cavites)" },
  }
  local manque = {}
  for _, b in ipairs(besoin) do
    if b[2] > 0 and stock(b[1]) < b[2] then
      manque[#manque + 1] = ("%d %s (%d)"):format(b[2], b[3], stock(b[1]))
    end
  end
  if not aGen and not buche then manque[#manque + 1] = "1 buche" end
  if #manque > 0 then
    return false, "il me manque " .. table.concat(manque, ", "),
      #manque == 1 and manque[1]:find("cobblestone", 1, true) ~= nil
  end
  local ok, err
  if not aChambre then
    if not aCasing then
      ok, err = K.faire({ [1] = S, [2] = G, [3] = S, [5] = G, [6] = O, [7] = G,
        [9] = S, [10] = G, [11] = S }, 1, "Steel Casing")
      if not ok then return false, err end
    end
    ok, err = K.faire({ [1] = A, [2] = Ci, [3] = A, [5] = F, [6] = X, [7] = F,
      [9] = A, [10] = Ci, [11] = A }, 1, "Enrichment Chamber")
    if not ok then return false, err end
  end
  if not aGen then
    ok, err = K.faire({ [1] = buche.name }, 1, "planches")
    if not ok then return false, err end
    ok, err = K.four(1)
    if not ok then return false, err end
    ok, err = K.faire({ [1] = F, [2] = F, [3] = F, [5] = planche, [6] = O, [7] = planche,
      [9] = C, [10] = K.FOUR, [11] = C }, 1, "Heat Generator")
    if not ok then return false, err end
  end
  return true
end

-- Depuis le couloir (y = 1) : meme geste que poserMachines, decale de K.Z_CHAMBRE.
function K.poserChambre(u)
  local ok, err = allerAxe("x", u.sansLave and K.X_INFUSEUR or K.X_GENERATEUR)
  if ok then ok, err = allerAxe("z", K.Z_CHAMBRE) end
  if ok and not u.sansLave then ok, err = allerAxe("y", K.Y_MACHINES) end
  if ok and not (u.poches or u.sansLave) then
    for _, p in ipairs(K.POCHES) do
      ok, err = K.preparerPoche(p)
      if not ok then break end
    end
    if ok then u.poches = true; sauver() end
  end
  if ok then ok, err = allerAxe("y", 0) end
  local function poser(nom, champ, libelle)
    local slot = trouverItem(nom)
    if not slot then return false, "plus de " .. libelle .. " sur moi" end
    turtle.select(slot)
    local pose, raison = turtle.placeDown()
    turtle.select(1)
    if not pose then return false, "pose de " .. libelle .. " refusee : " .. tostring(raison) end
    u[champ] = true
    sauver()
    return true
  end
  if ok and not (u.generateur or u.sansLave) then
    orienter(3)
    ok, err = poser(K.GENERATEUR, "generateur", "Heat Generator")
    if ok then
      journal("Heat Generator de l'Enrichment Chamber pose en x=" .. K.X_GENERATEUR .. " z=" .. K.Z_CHAMBRE)
      K.jalon("Heat Generator de l'Enrichment Chamber pose")
    end
  end
  if ok then ok, err = allerAxe("x", K.X_INFUSEUR) end
  if ok and not u.chambre then
    if turtle.detectDown() then turtle.digDown() end
    ok, err = poser(K.CHAMBRE, "chambre", "Enrichment Chamber")
    if ok then
      journal("Enrichment Chamber posee en x=" .. K.X_INFUSEUR .. " z=" .. K.Z_CHAMBRE
        .. (u.sansLave and ", elle attend son Solar Generator" or " contre son Heat Generator"))
      K.jalon("Enrichment Chamber posee")
    end
  end
  if ok then ok, err = allerAxe("y", 1) end
  if ok then ok, err = allerAxe("z", 0) end
  return ok, err
end

function K.chambre()
  if not (K.MACHINES and K.machinesFaites() and not K.chambreFaite() and atelierActif()) then return end
  local m = etat.machines
  if (m.lave or 0) < K.LAVE_VOULUE and not (m.solaire or m.cuivre) then return end     -- l'infuseur d'abord
  m.u2 = m.u2 or {}
  local u = m.u2
  if u.sansLave == nil and not (u.generateur or u.poches) then u.sansLave = K.SOLAIRE end
  if u.sansLave and u.chambre then return end          -- posee : au tour de K.solaire
  local function dire(raison)
    if raison ~= etat.raisonChambre then
      etat.raisonChambre = raison
      sauver()
      journal("Enrichment Chamber : " .. tostring(raison))
    end
  end
  local ok0, raison0, cobbleSeule = K.avoirChambre(u)
  if not ok0 then
    dire(raison0)
    if cobbleSeule then K.chercherCobble() end
    return
  end
  etat.raisonChambre = nil
  sauver()
  if not (u.poches or u.sansLave) then avoir(K.COBBLE, 16) end
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = K.poserChambre(u) end
  if not finSortie(ok, err) then return false end
  if not ok then return dire(tostring(err)) end
  if K.chambreFaite() then journal("Enrichment Chamber en place, avec son propre Heat Generator") end
  deposer()
end

function K.machines(force)
  if K.MACHINES and not K.machinesFaites() then
    if K.cuivreDabord() then return K.machinesCuivre(force) end
    return K.machines1(force)
  end
  return K.chambre()
end

-- ---------------------------------------------------------------------
-- Copper Generator (mod Generator Galore) : le premier courant de l'Infuser,
-- sans Heat Generator ni lave. Lu dans le jar 1.21.1-1.3.4 :
--   recette : 7 Copper Ingot, 1 Furnace au centre, 1 Redstone Block en bas ;
--   8 FE/t ; un Coal ou Charcoal brule 1600 x 1,2 = 1920 ticks, soit 15 360 FE
--   = 38 400 J (1 FE = 2,5 J dans Mekanism). Une operation d'Infuser = 10 000 J :
--   presque 4 operations par charbon, 25 s chacune.
--   Il donne son courant par toutes ses faces, sans cable, et accepte le charbon
--   par toutes ses faces. Il brule son charbon meme si la machine est au repos
--   (tampon de 5000 FE) : on ne lui donne donc que ce qu'il faut pour le lot.
-- Pose en x = K.X_GENERATEUR (la case de l'ancien Heat Generator), y = -1,
-- contre l'Infuser ; la tortue y laisse tomber le charbon depuis y = 0.
-- Le solaire prend le relais (K.uniteSolaire) : plus aucun charbon ensuite.
-- ---------------------------------------------------------------------
K.CUIVRE_GEN = true             -- false : Heat Generator et lave, comme avant
K.SOLAIRE_INFUSEUR = true       -- false : l'Infuser reste sur son Copper Generator
K.COPPER_GENERATOR = "generatorgalore:copper_generator"
K.J_PAR_CHARBON = 38400
K.J_PAR_OPERATION = 10000
K.J_PAR_FE = 2.5
K.ROLES_AVANT_CUIVRE = { "bucheronne", "fermiere" }

-- Copper Generator, sauf si la base a deja commence autrement (Heat Generator,
-- ou Solar Generator du kit).
function K.cuivreDabord()
  if not K.CUIVRE_GEN then return false end
  local m = etat.machines or {}
  if m.parCuivre then return true end
  if m.generateur or m.poches or m.infuseur or m.sansLave then return false end
  orienter(2)
  local function a(nom) return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0) > 0 end
  return not (K.SOLAIRE and a(K.SOLAR) and a(K.CABLE))
end

-- Fabrique ce qui manque : l'Infuser (sauf s'il est deja pose) et le Copper
-- Generator. Renvoie true, ou false, la raison, et si seule la cobblestone manque.
function K.avoirCuivre(infuseurPose)
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  local F, O, C, R, U = K.FER, K.LINGOT_OSMIUM, K.LINGOT_CUIVRE, K.REDSTONE, K.FOUR
  local infuseur = not infuseurPose and stock(K.INFUSEUR) == 0
  local gen = stock(K.COPPER_GENERATOR) == 0
  local bloc = gen and stock(K.BLOC_REDSTONE) == 0
  local fours = math.max(0, (infuseur and 2 or 0) + (gen and 1 or 0) - stock(U))
  local redstone = (infuseur and 2 or 0) + (bloc and 9 or 0)
  K.cuivreSuffit(stock(C) + stock("minecraft:raw_copper"))
  local manque = {}
  for _, b in ipairs({
    { F, infuseur and 4 or 0, "lingots de fer" },
    { O, infuseur and 1 or 0, "lingot d'osmium" },
    { C, gen and 7 or 0, "lingots de cuivre" },
    { R, redstone > 0 and redstone + K.reserveRedstone() or 0,
      "redstone (reserve de " .. K.reserveRedstone() .. " comprise)" },
    { K.COBBLE, 8 * fours, "cobblestone" },
  }) do
    if stock(b[1]) < b[2] then manque[#manque + 1] = ("%d %s (%d)"):format(b[2], b[3], stock(b[1])) end
  end
  if #manque > 0 then
    return false, "il me manque " .. table.concat(manque, ", "),
      #manque == 1 and manque[1]:find("cobblestone", 1, true) ~= nil
  end
  local ok, err = true, nil
  if fours > 0 then ok, err = K.four(fours) end
  if ok and infuseur then
    ok, err = K.faire({ [1] = F, [2] = U, [3] = F, [5] = R, [6] = O, [7] = R,
      [9] = F, [10] = U, [11] = F }, 1, "Metallurgic Infuser")
  end
  if ok and bloc then
    local g = {}
    for _, c in ipairs(K.GRILLE_BLOC) do g[c] = R end
    ok, err = K.faire(g, 1, "bloc de redstone")
  end
  if ok and gen then
    ok, err = K.faire({ [1] = C, [2] = C, [3] = C, [5] = C, [6] = U, [7] = C,
      [9] = C, [10] = K.BLOC_REDSTONE, [11] = C }, 1, "Copper Generator")
    if not ok then err = tostring(err) .. " ; le mod Generator Galore est-il installe ?" end
  end
  return ok, err
end

-- Depuis le couloir (y = 1) : pose le Copper Generator en (x, -1, 0), revient en y = 1.
function K.poserCuivre(m, x)
  local ok, err = allerAxe("x", x)
  if ok then ok, err = allerAxe("y", 0) end
  if not ok then return false, err end
  local vu, bloc = turtle.inspectDown()
  if not (vu and bloc.name == K.COPPER_GENERATOR) then     -- deja la : arret juste apres la pose
    local slot = trouverItem(K.COPPER_GENERATOR)
    if not slot then return false, "plus de Copper Generator sur moi" end
    if vu then turtle.digDown() end
    turtle.select(slot)
    local pose, raison = turtle.placeDown()
    turtle.select(1)
    if not pose then return false, "pose du Copper Generator refusee : " .. tostring(raison) end
  end
  m.cuivreX = x
  sauver()
  journal("Copper Generator pose en x=" .. x .. " y=" .. K.Y_MACHINES .. ", contre l'Infuser")
  return allerAxe("y", 1)
end

-- Etape « Copper Generator + Infuser » de la base : attend les matieres,
-- fabrique, pose. Une tentative par passage ; `force` : sans attendre les tortues.
function K.machinesCuivre(force)
  if not K.MACHINES or K.machinesFaites() or not atelierActif() then return end
  if not force then
    if not etat.base or not centralFini() then return end
    local u = lireUsine()
    for _, r in ipairs(K.ROLES_AVANT_CUIVRE) do
      if not (u.roles and u.roles[r]) then return end
    end
  end
  etat.machines = etat.machines or {}
  local m = etat.machines
  m.parCuivre = true
  local function dire(raison)
    if raison ~= etat.raisonMachines then
      etat.raisonMachines = raison
      sauver()
      journal("Machines Mekanism : " .. tostring(raison))
    end
  end
  local ok, err, cobbleSeule = K.avoirCuivre(m.infuseur)
  if not ok then
    dire(err)
    if cobbleSeule then K.chercherCobble() end
    return
  end
  if not (m.infuseur or avoir(K.INFUSEUR, 1)) or not avoir(K.COPPER_GENERATOR, 1) then
    return dire("fabriques, mais introuvables au depot")
  end
  etat.raisonMachines = nil
  sauver()
  sortieAtelier()
  ok, err = allerAtelier(1)
  if ok then ok, err = K.poserInfuseurSolaire(m) end       -- l'Infuser d'abord
  if ok then ok, err = K.poserCuivre(m, K.X_GENERATEUR) end
  if ok then m.cuivre = true; sauver() end
  if not finSortie(ok, err) then return false end
  if not ok then return dire(tostring(err)) end
  journal("Machines Mekanism en place : Metallurgic Infuser et Copper Generator")
  deposer()
end

-- L'Infuser tourne-t-il au charbon (Copper Generator, pas encore de solaire) ?
function K.auCharbon(m) return m.cuivre and not m.solaire and true or false end

-- A la base, avant le service : de quoi alimenter `n` operations, en plus du
-- charbon deja pris comme carbone. Le surplus revient au coffre du haut.
function K.charbonPourCuivre(m, n)
  if not K.auCharbon(m) then return end
  local reste = math.ceil(n * K.J_PAR_OPERATION / K.J_PAR_CHARBON)
  for _, nom in ipairs(K.CARBONES) do
    if reste > 0 then reste = reste - prendreDuDepot(nom, reste, "top", turtle.suckUp) end
    if reste > 0 then orienter(2); reste = reste - prendreDuDepot(nom, reste) end
  end
end

-- Tortue au-dessus de l'Infuser (y = 0) : complete le charbon du Copper
-- Generator selon les operations en cours et l'energie deja la (Infuser, tampon,
-- charbon en attente). Revient au-dessus de l'Infuser.
function K.nourrirCuivre(m)
  if not K.auCharbon(m) then return true end
  local _, entree = pcall(peripheral.call, "bottom", "getInput")
  local n = K.compteMek(entree)
  if n == 0 then return true end
  local function nombre(methode)
    local ok, v = pcall(peripheral.call, "bottom", methode)
    return ok and tonumber(v) or 0
  end
  local energie = nombre("getEnergy")
  local ok, err = allerAxe("x", m.cuivreX)
  if not ok then return false, err end
  energie = energie + nombre("getEnergy") * K.J_PAR_FE
  local okl, liste = pcall(peripheral.call, "bottom", "list")
  if okl and type(liste) == "table" then
    for _, it in pairs(liste) do energie = energie + it.count * K.J_PAR_CHARBON end
  end
  local vu, bloc = turtle.inspectDown()
  if vu and bloc.state and bloc.state.lit then energie = energie + K.J_PAR_CHARBON / 2 end   -- un charbon entame
  local voulu = math.ceil((n * K.J_PAR_OPERATION - energie) / K.J_PAR_CHARBON)
  local mis = 0
  for _, nom in ipairs(K.CARBONES) do
    while mis < voulu do
      local slot = trouverItem(nom)
      if not slot then break end
      turtle.select(slot)
      local avant = turtle.getItemCount(slot)
      turtle.dropDown(math.min(voulu - mis, avant))
      local k = avant - turtle.getItemCount(slot)
      if k == 0 then break end
      mis = mis + k
    end
  end
  turtle.select(1)
  if mis > 0 then
    m.charbonBrule = (m.charbonBrule or 0) + mis
    sauver()
    journal(("Copper Generator : %d charbon(s) pour %d operation(s) (%d en tout)"):format(mis, n, m.charbonBrule))
  elseif voulu > 0 then
    journal("Copper Generator : il lui manque " .. voulu .. " charbon(s), je n'en ai pas")
  end
  return allerAxe("x", K.X_INFUSEUR)
end

-- `pionniere cuivre` : essai au labo, sur une base qui a deja ses machines.
-- Fabrique un Copper Generator, le pose contre l'Infuser (a droite si la gauche
-- est prise), y met 1 charbon et lit le courant. Ne touche a rien d'autre.
function K.essaiCuivre()
  local m = etat.machines
  if not (m and m.infuseur) then return print("Il faut un Metallurgic Infuser deja pose.") end
  local x = m.cuivreX or (not (m.generateur or m.poches) and K.X_GENERATEUR) or nil
  if not x and not (m.cable or m.solaire) then x = K.X_SOLAIRE end
  if not x then return print("Pas de place libre contre l'Infuser.") end
  if not m.cuivreX then
    local ok, err = K.avoirCuivre(true)
    if not ok then return print("Copper Generator : " .. tostring(err)) end
    if not avoir(K.COPPER_GENERATOR, 1) then return print("Copper Generator introuvable au depot.") end
  end
  local charbon
  for _, nom in ipairs(K.CARBONES) do
    if not charbon and (compterInventaire(estNom(nom)) > 0 or prendreDuDepot(nom, 1, "top", turtle.suckUp) > 0) then
      charbon = nom
    end
  end
  if not charbon then return print("Il me faut 1 charbon dans le coffre du haut.") end
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok and not m.cuivreX then ok, err = K.poserCuivre(m, x) end
  if ok then ok, err = allerAxe("x", x) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    local function lire()
      local okl, v = pcall(peripheral.call, "bottom", "getEnergy")
      return okl and tonumber(v) or nil
    end
    local avant = lire()
    turtle.select(trouverItem(charbon))
    local mis = turtle.dropDown(1)
    turtle.select(1)
    sleep(10)
    local vu, bloc = turtle.inspectDown()
    journal(("Copper Generator (essai) : charbon %s, allume %s, tampon %s -> %s FE en 10 s"):format(
      mis and "accepte" or "refuse", tostring(vu and bloc.state and bloc.state.lit),
      tostring(avant), tostring(lire())))
    ok, err = allerAxe("x", K.X_INFUSEUR)
    local oki, e = pcall(peripheral.call, "bottom", "getEnergy")
    journal("Copper Generator (essai) : energie de l'Infuser " .. (oki and tostring(e) .. " J" or "illisible"))
    if ok then ok, err = allerAxe("y", 1) end
  end
  finSortie(ok, err)
  if not ok then print("Essai interrompu : " .. tostring(err)) end
  deposer()
end

-- ---------------------------------------------------------------------
-- Solar Generator de l'Enrichment Chamber (recettes et energie lues dans le
-- code de Mekanism 10.7.20). Il ne donne son energie que par le DESSOUS, et le
-- dessus de la machine sert a la tortue (entrees et sorties) : il est donc
-- pose A COTE, en x = K.X_SOLAIRE, y = 0, sur un Basic Universal Cable enfonce
-- en y = -1 contre la machine. Rien au-dessus : il lui faut le ciel.
-- 50 J/t en plein soleil, autant que la machine consomme ; rien la nuit.
-- Cout : 7 Infused Alloy, 11 osmium, 10 redstone, 3 or, 1 fer, 9 Glass Pane,
-- plus 2 Steel Ingot et 1 redstone pour 8 cables. L'Infuser fait les alliages et
-- l'acier (K.choisirRecette), sur son propre generateur.
-- ---------------------------------------------------------------------
K.SOLAIRE = true                -- false : Heat Generator et lave, comme avant
K.X_SOLAIRE = -6
K.SOLAR = "mekanismgenerators:solar_generator"
K.PANNEAU = "mekanismgenerators:solar_panel"
K.TABLETTE = "mekanism:energy_tablet"
K.CABLE = "mekanism:basic_universal_cable"
K.ALLIAGE = "mekanism:alloy_infused"
K.CIEL_MONTEE = 24              -- hauteur degagee au plus au-dessus du panneau
K.CIEL_ESSAIS = 3

-- L'unite qui attend son Solar Generator, et son z : l'Enrichment Chamber, puis
-- l'Infuser s'il brule encore du charbon dans un Copper Generator.
function K.uniteSolaire()
  local m = etat and etat.machines
  if not (K.MACHINES and K.SOLAIRE and m) then return nil end
  if m.u2 and m.u2.chambre and not m.u2.solaire then return m.u2, K.Z_CHAMBRE end
  if K.SOLAIRE_INFUSEUR and m.cuivre and not m.solaire and K.chambreFaite() then return m, 0 end
end
function K.solaireVoulu() return K.uniteSolaire() ~= nil end

-- Ce que l'Infuser doit fournir, d'apres `stock(nom)` : alliages, aciers.
-- `voulus` Solar Generators (fabriques un par un) et `cables` au depot.
function K.ciblesSolaire(stock, voulus, cables)
  local alliage = 0
  if stock(K.SOLAR) < voulus then
    alliage = 2 + math.max(0, 3 - stock(K.PANNEAU)) + (stock(K.TABLETTE) > 0 and 0 or 2)
  end
  return { alliage = alliage, circuit = 0, acier = stock(K.CABLE) >= cables and 0 or 2 }
end

-- Kit de la prochaine colonie : un Solar Generator et un cable par machine. La
-- colonie demarre alors son Infuser et sa chambre sans lave. Apres les machines
-- de la base et le GPS (l'or des hotes passe d'abord).
K.COLONIE_SOLAIRES = 2          -- 0 : pas de Solar Generator dans le kit de colonie
function K.colonieSolaireVoulu()
  local m = etat.machines
  return K.COLONIE and K.SOLAIRE and K.COLONIE_SOLAIRES > 0 and etat.gardienne and etat.scannerFait
    and K.machinesFaites() and m.u2 and m.u2.solaire and not K.solaireVoulu() and K.gpsFini()
    and true or false
end

-- Le prochain Solar Generator du kit. Renvoie true, ou false et la raison.
function K.colonieSolaire(n)
  if K.COLONIE_SOLAIRES <= 0 then return true end
  local a, voulus = n(K.SOLAR), K.COLONIE_SOLAIRES
  if a >= voulus and n(K.CABLE) >= voulus then return true end
  if not K.colonieSolaireVoulu() then return false, "Solar Generator : apres ceux de la base et le GPS" end
  if not etat.colonieSolaire then
    etat.colonieSolaire = true
    etat.acierFait = 0
    sauver()
  end
  local ok, raison = K.avoirSolaire(math.min(a + 1, voulus), voulus, K.FER_RESERVE)
  if ok and math.min(a + 1, voulus) >= voulus then return true end
  return false, ("Solar Generator %d/%d : %s"):format(ok and a + 1 or a, voulus, raison or "le suivant au prochain passage")
end

-- Ressources et fabrication ; true, ou false et la raison. `ferGarde` : fer que
-- la base garde pour elle.
function K.avoirSolaire(voulus, cables, ferGarde)
  orienter(2)
  local function stock(nom)
    return compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
  end
  local C = K.ciblesSolaire(stock, voulus, cables)
  local aSolaire, aTablette = stock(K.SOLAR) >= voulus, stock(K.TABLETTE) > 0
  local panneaux = aSolaire and 0 or math.max(0, 3 - stock(K.PANNEAU))
  local tablette = (aSolaire or aTablette) and 0 or 1
  local cable = C.acier > 0 and 1 or 0
  local vitres = panneaux * 3
  local aVitrer = stock(K.VITRE) < vitres
  local R, A, O, V = K.REDSTONE, K.ALLIAGE, K.LINGOT_OSMIUM, K.VITRE
  K.cuivreSuffit(stock(K.LINGOT_CUIVRE) + stock("minecraft:raw_copper"))
  local redstone = 2 * panneaux + 4 * tablette + cable
  local besoin = {
    { A, C.alliage, "Infused Alloy" },
    { K.ACIER, 2 * cable, "Steel Ingot" },
    { O, 3 * panneaux + (aSolaire and 0 or 2), "lingots d'osmium" },
    { K.OR, 3 * tablette, "lingots d'or" },
    { K.FER, aSolaire and 0 or 1 + (ferGarde or 0), "lingot(s) de fer" },
    { R, redstone > 0 and redstone + K.reserveRedstone() or 0,
      "redstone (reserve de " .. K.reserveRedstone() .. " comprise)" },
    { K.VERRE, aVitrer and 6 or 0, "verre" },
  }
  local manque = {}
  for _, b in ipairs(besoin) do
    if stock(b[1]) < b[2] then
      manque[#manque + 1] = ("%d %s (%d)"):format(b[2], b[3], stock(b[1]))
    end
  end
  if #manque > 0 then return false, "il me manque " .. table.concat(manque, ", ") end
  local ok, err = true, nil
  if aVitrer then ok, err = K.faire(K.GRILLE_VITRE, 1, "Glass Pane") end
  if ok and panneaux > 0 then
    ok, err = K.faire({ [1] = V, [2] = V, [3] = V, [5] = R, [6] = A, [7] = R,
      [9] = O, [10] = O, [11] = O }, panneaux, "Solar Panel")
  end
  if ok and tablette > 0 then
    ok, err = K.faire({ [1] = R, [2] = K.OR, [3] = R, [5] = A, [6] = K.OR, [7] = A,
      [9] = R, [10] = K.OR, [11] = R }, 1, "Energy Tablet")
  end
  if ok and cable > 0 then
    ok, err = K.faire({ [1] = K.ACIER, [2] = R, [3] = K.ACIER }, 1, "lot de 8 Basic Universal Cable")
    if ok then etat.acierFait = 0; sauver() end       -- cet acier-la est utilise
  end
  if ok and not aSolaire then
    local P = K.PANNEAU
    ok, err = K.faire({ [1] = P, [2] = P, [3] = P, [5] = A, [6] = K.FER, [7] = A,
      [9] = O, [10] = K.TABLETTE, [11] = O }, 1, "Solar Generator")
  end
  return ok, err
end

-- Depuis le couloir (y = 1) : le cable contre la machine, puis le Solar
-- Generator par-dessus, pose depuis le couloir.
function K.poserSolaire(u, dz)
  local xs = u.xs or K.X_SOLAIRE           -- u.xs : celui du Crusher (K.broyeur)
  local ok, err = allerAxe("x", xs)
  if ok then ok, err = allerAxe("z", dz) end
  local function poser(nom, champ, libelle)
    local vu, bloc = turtle.inspectDown()
    if not (vu and bloc.name == nom) then       -- deja la : arret juste apres la pose
      local slot = trouverItem(nom)
      if not slot then return false, "plus de " .. libelle .. " sur moi" end
      if turtle.detectDown() then turtle.digDown() end
      turtle.select(slot)
      local pose, raison = turtle.placeDown()
      turtle.select(1)
      if not pose then return false, "pose du " .. libelle .. " refusee : " .. tostring(raison) end
    end
    u[champ] = true
    sauver()
    return true
  end
  if ok and not u.cable then
    ok, err = allerAxe("y", 0)
    if ok then ok, err = poser(K.CABLE, "cable", "Basic Universal Cable") end
    if ok then ok, err = allerAxe("y", 1) end
  end
  if ok then ok, err = poser(K.SOLAR, "solaire", "Solar Generator") end
  if ok then journal("Solar Generator pose en x=" .. xs .. " y=0 z=" .. dz .. ", sur son Basic Universal Cable") end
  return ok, err
end

-- Tortue au-dessus de la machine (x = K.X_INFUSEUR, y = 0) : lit le Solar
-- Generator, juste a sa droite. Renvoie true s'il faut degager le ciel : en
-- plein jour (9 h a 15 h) il devrait voir le soleil. Une ligne au journal a la
-- premiere production.
function K.verifierSolaire(u)
  if not u.solaire or u.solaireVu then return false end
  orienter(1)
  local ok, soleil = pcall(peripheral.call, "front", "canSeeSun")
  if not ok then
    if not u.solaireMuet then
      u.solaireMuet = true
      sauver()
      journal("Solar Generator : lecture impossible (" .. tostring(soleil) .. ")")
    end
    return false
  end
  if soleil then
    local _, taux = pcall(peripheral.call, "front", "getProductionRate")
    u.solaireVu = true
    sauver()
    journal("Solar Generator : il voit le soleil, production lue " .. tostring(taux) .. " J/t")
    K.jalon("Solar Generator en production", tostring(taux) .. " J/t")
    return false
  end
  local heure = os.time()
  return heure >= 9 and heure <= 15 and (u.cielEssais or 0) < K.CIEL_ESSAIS
end

-- Feuillages et troncs au-dessus du panneau : elle monte en les creusant (rien
-- d'autre), puis redescend dans le couloir.
function K.degagerCiel(u, dz)
  if not carburantIllimite() and turtle.getFuelLevel() < 2 * K.CIEL_MONTEE + 60 then return true end
  u.cielEssais = (u.cielEssais or 0) + 1
  sauver()
  local ok, err = allerAxe("y", 1)
  if ok then ok, err = allerAxe("x", u.xs or K.X_SOLAIRE) end
  local creuses, obstacle = 0, nil
  while ok and etat.y < 1 + K.CIEL_MONTEE do
    local vu, bloc = turtle.inspectUp()
    if vu then
      local nom = bloc.name
      if not (nom:find("leaves", 1, true) or nom:find("_log", 1, true) or nom:find("vine", 1, true)) then
        obstacle = nom
        break
      end
      creuses = creuses + 1
    end
    ok, err = monter()
  end
  if ok then ok, err = allerAxe("y", 1) end
  if obstacle then
    journal(("Solar Generator : %s lui cache le ciel au-dessus de x=%d z=%d, a retirer a la main"):format(obstacle, u.xs or K.X_SOLAIRE, dz))
  else
    journal(("Solar Generator : il ne voit pas le soleil, %d bloc(s) d'arbre retire(s) au-dessus%s"):format(creuses,
      creuses == 0 and " (orage ?)" or ""))
  end
  return ok, err
end

-- Une etape par passage a la base : attend les matieres, fabrique, pose.
function K.solaire()
  if not (K.solaireVoulu() and K.machinesFaites() and atelierActif()) then return end
  local u, dz = K.uniteSolaire()
  if not u.solaireDebut then
    -- l'acier compte jusqu'ici est parti dans le Steel Casing : on repart de zero
    u.solaireDebut = true
    etat.acierFait = 0
    sauver()
  end
  local function dire(raison)
    if raison ~= etat.raisonSolaire then
      etat.raisonSolaire = raison
      sauver()
      journal("Solar Generator : " .. tostring(raison))
    end
  end
  local ok, err = K.avoirSolaire(1, u.cable and 0 or 1)
  if not ok then return dire(err) end
  if not (avoir(K.SOLAR, 1) and (u.cable or avoir(K.CABLE, 1))) then
    return dire("fabrique, mais introuvable au depot")
  end
  etat.raisonSolaire = nil
  sortieAtelier()
  ok, err = allerAtelier(1)
  if ok then ok, err = K.poserSolaire(u, dz) end
  if ok then ok, err = allerAxe("x", K.X_INFUSEUR) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    sleep(1)              -- le panneau se met a jour une fois la tortue partie du dessus
    if K.verifierSolaire(u) then ok, err = K.degagerCiel(u, dz) end
  end
  if ok then ok, err = allerAxe("y", 1) end
  if ok then ok, err = allerAxe("z", 0) end
  if not finSortie(ok, err) then return false end
  if not ok then dire(tostring(err)) end
  deposer()
end

-- Cavites de lave autour du Heat Generator (case G = x K.X_GENERATEUR, y -1) :
-- derriere (ouest), a gauche (+z) et a droite (-z). L'avant touche l'infuseur,
-- le dessus reste libre (couloir, cables). `face` : direction de G vers la
-- cavite (0 = +z, 1 = +x, 2 = -z, 3 = -x). La lave voisine d'un Heat Generator
-- lui donne 30 de chaleur par tick et par cote, sans etre consommee.
K.Y_MACHINES = -1
K.POCHES = { { face = 3, dx = -1, dz = 0 }, { face = 0, dx = 0, dz = 1 }, { face = 2, dx = 0, dz = -1 } }
K.LAVE_BUCKET = "minecraft:lava_bucket"

-- Cases des machines et des cavites (pour estProtege)
function K.caseMachine(x, y, z)
  if y ~= K.Y_MACHINES and y ~= 0 then return false end
  local br = etat.surface and etat.surface.broyeur
  if br and z == K.BROYEUR_Z then                -- Crusher d'une colonie, son cable et son panneau
    if x == K.BROYEUR_X and y == K.Y_MACHINES then return br.broyeur == true end
    if x == K.BROYEUR_X + 1 then return (y == 0 and br.solaire or y ~= 0 and br.cable) == true end
  end
  local m = etat.machines
  if not m then return false end
  local us = x == K.X_SOLAIRE and ((z == 0 and m) or (z == K.Z_CHAMBRE and m.u2))
  if us then                                    -- Solar Generator et son cable
    if y == 0 then return us.solaire == true end
    return us.cable == true
  end
  if y ~= K.Y_MACHINES then return false end
  if z == 0 and x == m.cuivreX then return true end          -- Copper Generator
  local function unite(u, dz)
    if u.chambre and z == dz and x == K.X_INFUSEUR then return true end
    if not u.generateur then return false end
    if z == dz and x == K.X_GENERATEUR then return true end
    for _, p in ipairs(K.POCHES) do
      if x == K.X_GENERATEUR + p.dx and z == dz + p.dz then return true end
    end
    return false
  end
  if m.u2 and unite(m.u2, K.Z_CHAMBRE) then return true end
  return unite({ chambre = m.infuseur, generateur = m.generateur }, 0)
end

-- Pose un bloc de cobblestone dans la direction `sens` ("avant" ou "bas").
function K.sceller(sens)
  local slot = trouverItem(K.COBBLE)
  if not slot then return false, "plus de cobblestone pour sceller une cavite" end
  turtle.select(slot)
  local pose = (sens == "bas") and turtle.placeDown() or turtle.place()
  turtle.select(1)
  if not pose then return false, "scellement de la cavite refuse" end
  return true
end

-- Depuis G : creuse la cavite, y entre, verifie murs et sol (sinon les scelle
-- de cobblestone), revient en G. La lave n'est posee que plus tard.
function K.preparerPoche(p)
  orienter(p.face)
  if turtle.detect() then
    local ok, err = creuserAvant()
    if not ok then return false, err end
  end
  local ok, err = avancer()
  if not ok then return false, err end
  local retour = (p.face + 2) % 4
  for d = 0, 3 do
    if d ~= retour then
      orienter(d)
      if not turtle.detect() then
        local o, e = K.sceller("avant")
        if not o then return false, e end
      end
    end
  end
  if not turtle.detectDown() then
    local o, e = K.sceller("bas")
    if not o then return false, e end
  end
  orienter(retour)
  return avancer()
end

-- Reprend les machines posees a y = 0 par la PR 74 (Heat Generator en
-- x = K.X_GENERATEUR, Metallurgic Infuser en x = K.X_INFUSEUR) : elles
-- reviennent dans l'inventaire, puis poserMachines les repose enfoncees.
function K.retirerAncien(m)
  local ok, err = allerAxe("x", K.X_INFUSEUR)
  if ok then
    local vu, bloc = turtle.inspectDown()
    if vu and bloc.name == K.INFUSEUR then turtle.digDown() end
    ok, err = allerAxe("x", K.X_GENERATEUR)
  end
  if ok then
    local vu, bloc = turtle.inspectDown()
    if vu and bloc.name == K.GENERATEUR then turtle.digDown() end
  end
  if not ok then return false, err end
  if compterInventaire(estNom(K.INFUSEUR)) < 1 or compterInventaire(estNom(K.GENERATEUR)) < 1 then
    return false, "machines de la PR 74 introuvables ou impossibles a reprendre : retire-les a la main"
  end
  m.generateur, m.infuseur = nil, nil
  sauver()
  journal("Machines de la PR 74 reprises (y = 0) : je les repose plus bas, avec la lave")
  return true
end

-- Depuis le couloir (y = 1) : creuse G, prepare les trois cavites, pose le
-- generateur (face avant vers l'est, donc vers l'infuseur) puis l'infuseur.
function K.poserMachines(m)
  local ok, err = allerAxe("x", K.X_GENERATEUR)
  if ok then ok, err = allerAxe("y", K.Y_MACHINES) end        -- creuse G
  if ok then
    if m.poches == nil then
      for _, p in ipairs(K.POCHES) do
        ok, err = K.preparerPoche(p)
        if not ok then break end
      end
      if ok then m.poches = true; sauver() end
    end
  end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    orienter(3)         -- la tortue regarde l'ouest : la face avant se tourne vers l'est
    local slot = trouverItem(K.GENERATEUR)
    if not slot then
      ok, err = false, "plus de Heat Generator sur moi"
    else
      turtle.select(slot)
      local pose, raison = turtle.placeDown()
      turtle.select(1)
      if not pose then
        ok, err = false, "pose du Heat Generator refusee : " .. tostring(raison)
      else
        m.generateur = true
        sauver()
        local _, bloc = turtle.inspectDown()
        journal("Heat Generator pose en x=" .. K.X_GENERATEUR .. " y=" .. K.Y_MACHINES
          .. ", orientation lue : " .. tostring(bloc and bloc.state and bloc.state.facing)
          .. " (attendu : face a l'est)")
          K.jalon("Heat Generator pose")
      end
    end
  end
  if ok then ok, err = allerAxe("x", K.X_INFUSEUR) end
  if ok then
    if turtle.detectDown() then turtle.digDown() end
    local slot = trouverItem(K.INFUSEUR)
    if not slot then
      ok, err = false, "plus de Metallurgic Infuser sur moi"
    else
      turtle.select(slot)
      local pose, raison = turtle.placeDown()
      turtle.select(1)
      if not pose then
        ok, err = false, "pose du Metallurgic Infuser refusee : " .. tostring(raison)
      else
        m.infuseur = true
        sauver()
        journal("Metallurgic Infuser pose en x=" .. K.X_INFUSEUR .. " contre le Heat Generator")
        K.jalon("Metallurgic Infuser pose")
      end
    end
  end
  if ok then ok, err = allerAxe("y", 1) end
  return ok, err
end

-- Kit avec un Solar Generator : le Metallurgic Infuser a sa place habituelle,
-- puis le cable et le Solar Generator a sa droite. Reprend ou elle en etait.
function K.poserInfuseurSolaire(m)
  local ok, err = allerAxe("x", K.X_INFUSEUR)
  if ok and not m.infuseur then
    ok, err = allerAxe("y", 0)
    local vu, bloc = turtle.inspectDown()
    if ok and not (vu and bloc.name == K.INFUSEUR) then
      local slot = trouverItem(K.INFUSEUR)
      if not slot then return false, "plus de Metallurgic Infuser sur moi" end
      if turtle.detectDown() then turtle.digDown() end
      turtle.select(slot)
      local pose, raison = turtle.placeDown()
      turtle.select(1)
      if not pose then return false, "pose du Metallurgic Infuser refusee : " .. tostring(raison) end
    end
    if ok then
      m.infuseur = true
      sauver()
      journal("Metallurgic Infuser pose en x=" .. K.X_INFUSEUR .. ", sans Heat Generator")
      K.jalon("Metallurgic Infuser pose")
      ok, err = allerAxe("y", 1)
    end
  end
  if ok and m.parCuivre then return ok, err end      -- la suite : K.machinesCuivre
  if ok and not m.solaire then ok, err = K.poserSolaire(m, 0) end
  return ok, err
end

-- Lave dans les cavites : un seau par cavite, pose de dessus (les cavites sont
-- sous les cases x -9 / (-8, +1) / (-8, -1) de la couche y = 0). Une fois, et
-- seulement quand le generateur est en place et les murs verifies.
K.LAVE_VOULUE = 3
-- Reserve de lave (decision de Frank, 23 dec.) : un Basic Fluid Tank rempli de 3
-- seaux (6 avant que l'Enrichment Chamber passe au solaire) par Frank a l'installation, dans le kit. La tortue le pose en
-- (K.X_TANK, 1, 0), face a l'ouest depuis la case voisine du couloir, et puise
-- un seau a la fois : `turtle.place()` face au tank avec un seau vide donne un
-- Lava Bucket (valide en jeu).
K.TANK = "mekanism:basic_fluid_tank"
K.X_TANK = K.X_GENERATEUR - 2

-- Va au tank (le pose s'il est sur elle) et y remplit un seau vide. Depuis le
-- couloir (y = 1). Renvoie true, ou false et la raison.
function K.puiserLave()
  local M = etat.machines
  local ok, err = allerAxe("y", 1)
  if ok then ok, err = allerAxe("z", 0) end
  if ok then ok, err = allerAxe("x", K.X_TANK + 1) end
  if not ok then return false, err end
  orienter(3)
  if not M.reservoir then
    local slot = trouverItem(K.TANK)
    if not slot then return false, "pas de Basic Fluid Tank sur moi" end
    if turtle.detect() then creuser("avant") end
    turtle.select(slot)
    local pose, raison = turtle.place()
    turtle.select(1)
    if not pose then return false, "pose du Basic Fluid Tank refusee : " .. tostring(raison) end
    M.reservoir = true
    sauver()
    journal("Basic Fluid Tank de lave pose en x=" .. K.X_TANK)
    K.jalon("Basic Fluid Tank pose")
  end
  local seau = trouverItem("minecraft:bucket")
  if not seau then return false, "pas de seau vide pour puiser la lave" end
  turtle.select(seau)
  local plein, raison = turtle.place()
  turtle.select(1)
  if not plein then return false, "le Basic Fluid Tank ne donne rien (vide ?) : " .. tostring(raison) end
  return true
end

function K.laveGenerateur(u2)
  local m = etat.machines
  local dz = 0
  if u2 then m, dz = m and m.u2, K.Z_CHAMBRE end
  if not (K.MACHINES and m and m.generateur and m.poches) then return end
  if u2 and not (etat.machines.lave and etat.machines.lave >= K.LAVE_VOULUE) then return end
  m.lave = m.lave or 0
  if m.lave >= K.LAVE_VOULUE or not atelierActif() then return end
  orienter(2)
  local function stock()
    return compterInventaire(estNom(K.LAVE_BUCKET)) + (compterDans("front", estNom(K.LAVE_BUCKET)) or 0)
  end
  local manque = K.LAVE_VOULUE - m.lave
  local aTank = etat.machines.reservoir
    or compterInventaire(estNom(K.TANK)) + (compterDans("front", estNom(K.TANK)) or 0) > 0
  if stock() < 1 and not aTank then
    local raison = ("il me faut %d seau(x) de lave au depot, ou un Basic Fluid Tank rempli, pour le Heat Generator"):format(manque)
    if raison ~= etat.raisonLave then etat.raisonLave = raison; sauver(); journal("Lave : " .. raison) end
    return
  end
  etat.raisonLave = nil
  avoir(K.LAVE_BUCKET, math.min(manque, stock()))
  if not etat.machines.reservoir then avoir(K.TANK, 1) end
  -- un seau vide pour puiser (celui de la lave versee revient de lui-meme)
  if aTank and not trouverItem("minecraft:bucket") then avoir("minecraft:bucket", 1) end
  avoir(K.COBBLE, 4)     -- un bloc sur chaque cavite
  sortieAtelier()
  local ok, err = allerAtelier(1)
  -- Tout se fait depuis le couloir (y = 1) : on descend sur la case qui
  -- recouvre la cavite, on verse le seau, on remonte et on couvre la case de
  -- cobblestone (la lave allume ce qui est inflammable au-dessus d'elle).
  while ok and m.lave < K.LAVE_VOULUE
      and (compterInventaire(estNom(K.LAVE_BUCKET)) > 0 or aTank) do
    local p = K.POCHES[m.lave + 1]
    if trouverItem(K.COBBLE) == nil then
      ok, err = false, "il me faut de la cobblestone pour couvrir la lave"
      break
    end
    if not trouverItem(K.LAVE_BUCKET) then
      ok, err = K.puiserLave()
      if not ok then break end
    end
    ok, err = allerAxe("x", K.X_GENERATEUR + p.dx)
    if ok then ok, err = allerAxe("z", dz + p.dz) end
    if ok then ok, err = allerAxe("y", 0) end
    if ok then
      local slot = trouverItem(K.LAVE_BUCKET)
      turtle.select(slot)
      local pose, raison = turtle.placeDown()
      turtle.select(1)
      if not pose then
        ok, err = false, "pose de la lave refusee : " .. tostring(raison)
      else
        m.lave = m.lave + 1
        sauver()
        journal(("Lave posee dans la cavite %d / %d du Heat Generator%s"):format(m.lave,
          K.LAVE_VOULUE, u2 and " de l'Enrichment Chamber" or ""))
        ok, err = allerAxe("y", 1)
        if ok then
          local o, e = K.sceller("bas")      -- couvre la case au-dessus de la lave
          if not o then journal("Lave : " .. tostring(e)) end
        end
      end
    end
  end
  if ok then ok, err = allerAxe("z", 0) end
  if ok then ok, err = allerAxe("y", 1) end
  if not finSortie(ok, err) then return false end
  if not ok then journal("Lave : " .. tostring(err)) end
  deposer()
end

-- ---------------------------------------------------------------------
-- Metallurgic Infuser : alliages, circuits, acier (fer enrichi -> poudre).
-- Service non bloquant, a chaque passage a la base. 1er passage : elle
-- charge la machine (matieres prises au depot ou au coffre du haut) et s'en
-- va ; passage suivant : elle reprend ce qui est fini. La face du dessus de la
-- machine sert d'entree et de sortie : sa configuration se change par
-- ordinateur (setMode ITEM TOP : EXTRA = case d'infusion, INPUT = entree,
-- OUTPUT = sortie). 1 poudre de redstone = 10 d'infusion, 1 charbon (ou
-- charbon de bois) = 10 de carbone ; l'alliage coute 10, le circuit 20,
-- le fer enrichi 10 et la poudre d'acier 10 (ticks : 200 par operation).
-- ---------------------------------------------------------------------
K.INFUSEUR_PRODUIT = true
K.RECETTES_INFUSEUR = {
  alliage = { entree = "minecraft:copper_ingot", dose = 1, genre = "redstone",
    sortie = "mekanism:alloy_infused" },
  circuit = { entree = K.LINGOT_OSMIUM, dose = 2, genre = "redstone",
    sortie = "mekanism:basic_control_circuit" },
  fer_enrichi = { entree = "minecraft:iron_ingot", dose = 1, genre = "carbone",
    sortie = "mekanism:enriched_iron" },
  acier = { entree = "mekanism:enriched_iron", dose = 1, genre = "carbone",
    sortie = "mekanism:dust_steel" },
}
-- Stock voulu (depot + inventaire) pour une Enrichment Chamber :
-- 2 circuits, 4 aciers (pour le boitier) ; plus d'acier des que le Steel Casing existe.
-- (la chambre demande de la REDSTONE, pas des alliages : le tag
-- mekanism:alloys/basic ne contient que la poudre de redstone ; l'Infused
-- Alloy est dans alloys/infused. Cible d'alliages donc a 0.)
K.CIBLES_MEK = { alliage = 0, circuit = 2, acier = 4 }
K.CIBLES_APRES = { alliage = 0, circuit = 0, acier = 0 }   -- Enrichment Chamber posee
K.LOT_INFUSEUR = 16             -- au plus ce nombre d'operations d'un coup
K.CARBONES = { "minecraft:charcoal", "minecraft:coal" }   -- charbon de bois d'abord

-- Quelle recette lancer et combien de fois, d'apres `stock(nom)` (exemplaires
-- disponibles) ; nil si rien a faire.
function K.choisirRecette(stock)
  local R, C = K.RECETTES_INFUSEUR, K.CIBLES_MEK
  if K.solaireVoulu() then
    C = K.ciblesSolaire(stock, 1, K.uniteSolaire().cable and 0 or 1)
  elseif etat.colonieSolaire and K.colonieSolaireVoulu() then
    C = K.ciblesSolaire(stock, K.COLONIE_SOLAIRES, K.COLONIE_SOLAIRES)
  elseif K.chambreFaite() or stock(K.CHAMBRE) > 0 then
    C = K.CIBLES_APRES
  elseif stock(K.CASING) > 0 then
    C = { alliage = 0, circuit = C.circuit, acier = 0 }   -- le boitier est fait : plus d'acier, mais les circuits
  end
  local function carbones()
    local n = 0
    for _, nom in ipairs(K.CARBONES) do n = n + stock(nom) end
    return n
  end
  local function lot(nom, manque)
    local r = R[nom]
    local n = math.min(manque, K.LOT_INFUSEUR, stock(r.entree), math.floor(64 / r.dose))
    if r.genre == "redstone" then
      n = math.min(n, math.floor((stock(K.REDSTONE) - K.reserveRedstone()) / r.dose))
    else
      n = math.min(n, math.floor(carbones() / r.dose))
    end
    return math.max(0, n)
  end
  local manque = C.alliage - stock(R.alliage.sortie)
  if manque > 0 then
    local n = lot("alliage", manque)
    if n > 0 then return "alliage", n end
  end
  manque = C.circuit - stock(R.circuit.sortie)
  if manque > 0 then
    local n = lot("circuit", manque)
    if n > 0 then return "circuit", n end
  end
  -- acier : fer enrichi -> poudre -> (four) lingot
  local enrichi, poudre, lingot = stock(R.fer_enrichi.sortie), stock(R.acier.sortie), stock("mekanism:ingot_steel")
  -- ce qui cuit au four n'est lu nulle part : etat.acierFait compte les poudres deja reprises
  local fait = math.max(lingot + poudre, (etat and etat.acierFait) or 0)
  manque = C.acier - fait
  if manque > 0 then
    local n = lot("acier", math.min(manque, enrichi))
    if n > 0 then return "acier", n end
  end
  manque = C.acier - fait - enrichi
  if manque > 0 then
    local n = lot("fer_enrichi", manque)
    if n > 0 then return "fer_enrichi", n end
  end
end

-- Compte d'un item dans une table renvoyee par getInput/getOutput.
function K.compteMek(t) return type(t) == "table" and (t.count or 0) or 0 end

function K.infuseurService()
  local m = etat.machines
  if not (K.MACHINES and K.INFUSEUR_PRODUIT and m and m.infuseur and (m.poches or m.solaire or m.cuivre)) then return end
  if ((m.lave or 0) < 1 and not (m.solaire or m.cuivre)) or not atelierActif() then return end
  local function dire(raison)
    if raison ~= etat.raisonInfuseur then
      etat.raisonInfuseur = raison
      sauver()
      journal("Metallurgic Infuser : " .. raison)
    end
  end
  local function stock(nom)
    orienter(2)
    local n = compterInventaire(estNom(nom)) + (compterDans("front", estNom(nom)) or 0)
    if nom == "minecraft:charcoal" or nom == "minecraft:coal" then
      n = n + (compterDans("top", estNom(nom)) or 0)
    elseif nom == "mekanism:dust_steel" then
      orienter(1)             -- et celle qui attend la cuisson dans le coffre a cuire
      n = n + (compterDans("front", estNom(nom)) or 0)
    end
    return n
  end
  local en = etat.infuseur
  local plan
  if not en then
    local nomR, n = K.choisirRecette(stock)
    if not nomR then return dire("rien a fabriquer pour l'instant") end
    local r = K.RECETTES_INFUSEUR[nomR]
    local infuse = K.REDSTONE
    if r.genre == "carbone" then
      infuse = nil
      for _, nom in ipairs(K.CARBONES) do
        if stock(nom) >= n * r.dose then infuse = nom; break end
      end
      if not infuse then return dire("pas assez de charbon pour " .. nomR) end
    end
    local function avoirIci(nom, q)
      local manque = q - compterInventaire(estNom(nom))
      if manque > 0 then prendreDuDepot(nom, manque) end
      manque = q - compterInventaire(estNom(nom))
      if manque > 0 and r.genre == "carbone" and nom == infuse then
        prendreDuDepot(nom, manque, "top", turtle.suckUp)
      end
      return compterInventaire(estNom(nom)) >= q
    end
    if not (avoirIci(r.entree, n) and avoirIci(infuse, n * r.dose)) then
      return dire("je n'arrive pas a prendre les matieres pour " .. nomR)
    end
    plan = { recette = nomR, n = n, infuse = infuse }
  end
  etat.raisonInfuseur = nil
  K.charbonPourCuivre(m, (plan or en).n)

  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("x", K.X_INFUSEUR) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    local function appel(...) return pcall(peripheral.call, "bottom", ...) end
    local okp, entree = appel("getInput")
    if not okp then
      ok, err = false, "pas de peripherique sous moi : " .. tostring(entree)
    else
      local _, sortie = appel("getOutput")
      -- ce qui est fini est toujours repris
      if K.compteMek(sortie) > 0 then
        local o1, e1 = appel("setMode", "ITEM", "TOP", "OUTPUT")
        if not o1 then
          ok, err = false, "setMode refuse : " .. tostring(e1)
        else
          local avant = compterInventaire(estNom(sortie.name))
          local n = 0
          while turtle.suckDown() and n < 8 do n = n + 1 end
          local recu = compterInventaire(estNom(sortie.name)) - avant
          if sortie.name == K.RECETTES_INFUSEUR.acier.sortie and recu > 0 then
            etat.acierFait = (etat.acierFait or 0) + recu
            sauver()
            K.jalon("Premier Steel Dust")
          end
          journal(("Infuser : %d %s repris"):format(recu, sortie.name))
        end
      end
      local _, entree2 = appel("getInput")
      local _, sortie2 = appel("getOutput")
      local libre = K.compteMek(entree2) == 0 and K.compteMek(sortie2) == 0
      if ok and en and libre then
        etat.infuseur = nil          -- le lot est fini et repris
        sauver()
        journal("Infuser : lot de " .. en.recette .. " termine")
      end
      if ok and plan and libre then
        -- au repos : si le reservoir contient un autre genre d'infusion, on le vide
        local _, type1 = appel("getInfuseType")
        local nomType = type(type1) == "table" and tostring(type1.name or "") or ""
        local voulu = K.RECETTES_INFUSEUR[plan.recette].genre == "redstone" and "redstone" or "carbon"
        if type(type1) == "table" and (type1.amount or 0) > 0 and not nomType:find(voulu, 1, true) then
          appel("dumpInfuseType")
        end
        local o2, e2 = appel("setMode", "ITEM", "TOP", "EXTRA")
        if not o2 then ok, err = false, "setMode refuse : " .. tostring(e2) end
        if ok then
          local slot = trouverItem(plan.infuse)
          turtle.select(slot)
          turtle.dropDown(plan.n * K.RECETTES_INFUSEUR[plan.recette].dose)
          turtle.select(1)
          local o3, e3 = appel("setMode", "ITEM", "TOP", "INPUT")
          if not o3 then ok, err = false, "setMode refuse : " .. tostring(e3) end
        end
        if ok then
          local r = K.RECETTES_INFUSEUR[plan.recette]
          local slot = trouverItem(r.entree)
          turtle.select(slot)
          turtle.dropDown(plan.n)
          turtle.select(1)
          etat.infuseur = plan
          sauver()
          journal(("Infuser : %d x %s lance (%s)"):format(plan.n, plan.recette, r.sortie))
        end
      end
      if ok and K.verifierSolaire(m) then ok, err = K.degagerCiel(m, 0) end
      if ok then ok, err = K.nourrirCuivre(m) end
    end
  end
  if ok then ok, err = allerAxe("y", 1) end
  if not finSortie(ok, err) then return false end
  if not ok then dire(tostring(err)) end
  deposer()
end

-- ---------------------------------------------------------------------
-- Enrichment Chamber : service non bloquant, comme l'Infuser. Elle prend du
-- minerai brut au depot (par lots de 48, multiple de 3 : 3 bruts -> 4
-- poudres, recette Mekanism 1.21.x), le met dans la machine, et au passage
-- suivant reprend les poudres, que les fours cuisent en lingots.
-- Osmium et cuivre seulement tant que leurs lingots sont sous K.LIMITE_LINGOTS.
-- ---------------------------------------------------------------------
K.LOT_CHAMBRE = 48
function K.chambreService()
  local m = etat.machines
  local u = m and m.u2
  if not (K.MACHINES and K.chambreFaite() and ((u.lave or 0) >= 1 or u.solaire) and atelierActif()) then return end
  local function dire(raison)
    if raison ~= etat.raisonService then
      etat.raisonService = raison
      sauver()
      journal("Enrichment Chamber : " .. raison)
    end
  end
  local en = etat.enrichissement
  local plan
  if not en then
    orienter(2)
    local ok, contenu = pcall(peripheral.call, "front", "list")
    if not ok or type(contenu) ~= "table" then return end
    local compte = {}
    for _, it in pairs(contenu) do compte[it.name] = (compte[it.name] or 0) + it.count end
    for _, brut in ipairs(K.BRUTS_CHAMBRE) do
      local n = math.min(compte[brut] or 0, K.LOT_CHAMBRE)
      n = n - n % 3
      local lingot = K.LINGOT_DU_BRUT[brut]
      if n >= 3 and lingot and (compte[lingot] or 0) >= K.LIMITE_LINGOTS then n = 0 end
      if n >= 3 then
        local pris = 0
        while pris < n do
          local k = prendreDuDepot(brut, n - pris)
          if k == 0 then break end
          pris = pris + k
        end
        if pris >= 3 then plan = { brut = brut, n = pris - pris % 3 }; break end
      end
    end
    if not plan then return end        -- rien a enrichir : on ne bouge pas
  end
  etat.raisonService = nil
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("x", K.X_INFUSEUR) end
  if ok then ok, err = allerAxe("z", K.Z_CHAMBRE) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    local function appel(...) return pcall(peripheral.call, "bottom", ...) end
    local okp, entree = appel("getInput")
    if not okp then
      ok, err = false, "pas de peripherique sous moi : " .. tostring(entree)
    else
      local _, sortie = appel("getOutput")
      if K.compteMek(sortie) > 0 then
        local o1, e1 = appel("setMode", "ITEM", "TOP", "OUTPUT")
        if not o1 then
          ok, err = false, "setMode refuse : " .. tostring(e1)
        else
          local avant = compterInventaire(estNom(sortie.name))
          local n = 0
          while turtle.suckDown() and n < 8 do n = n + 1 end
          journal(("Enrichment Chamber : %d %s repris"):format(
            compterInventaire(estNom(sortie.name)) - avant, sortie.name))
        end
      end
      local _, entree2 = appel("getInput")
      local _, sortie2 = appel("getOutput")
      local libre = K.compteMek(entree2) == 0 and K.compteMek(sortie2) == 0
      if ok and en and libre then
        etat.enrichissement = nil
        sauver()
        journal("Enrichment Chamber : lot de " .. en.brut .. " termine")
        K.jalon("Premier lot de l'Enrichment Chamber")
      end
      if ok and plan and libre then
        local o3, e3 = appel("setMode", "ITEM", "TOP", "INPUT")
        if not o3 then
          ok, err = false, "setMode refuse : " .. tostring(e3)
        else
          turtle.select(trouverItem(plan.brut))
          turtle.dropDown(plan.n)
          turtle.select(1)
          etat.enrichissement = plan
          sauver()
          journal(("Enrichment Chamber : %d x %s lances (%d poudres attendues)"):format(
            plan.n, plan.brut, math.floor(plan.n / 3) * 4))
        end
      end
      if ok and K.verifierSolaire(u) then ok, err = K.degagerCiel(u, K.Z_CHAMBRE) end
    end
  end
  if ok then ok, err = allerAxe("y", 1) end
  if ok then ok, err = allerAxe("z", 0) end
  if not finSortie(ok, err) then return false end
  if not ok then dire(tostring(err)) end
  deposer()
end

-- ---------------------------------------------------------------------
-- Sugar Cane -> papier -> Linking Tool (Functional Storage)
--
-- La gardienne plante quelques pieds de Sugar Cane au bord de l'eau
-- naturelle la plus proche (ni seau, ni terre, ni bassin a creuser), puis
-- les coupe de temps en temps en laissant toujours le pied. Objectif : un
-- Linking Tool de rechange au depot (le kit d'une colonie) et
-- K.CANNE_RESERVE cannes pour replanter ailleurs. Objectif atteint : plus
-- aucune sortie.
--
--   3 cannes -> 3 papier ;  Linking Tool = 5 papier + 2 lingots d'or
--   + 1 diamant + 1 Drawer vide (recette lue dans le jar 1.5.7)
--
-- Premiere canne : au depot (kit, ou ramassee pendant la recolte de sable),
-- sinon cherchee sur la rive. Elle vole a y = K.CANNE_VOL, au-dessus du
-- massif de Drawers (y 3) et des hotes GPS (y 4), et ne descend que hors de
-- la base et de la plantation de la bucheronne.
-- Fichier « cannes » : pieds = { {x, y, z} } (y du pied), eau = colonne d'eau
-- trouvee, ligne = prochaine ligne de rive a essayer, vues = sondages faits.
-- ---------------------------------------------------------------------
K.CANNES = true
K.CANNE = "minecraft:sugar_cane"
K.PAPIER = "minecraft:paper"
K.CANNE_PIEDS = 3            -- pieds plantes (6 avec les 12 cannes du kit : K.cannePieds)
K.CANNE_RESERVE = 4          -- cannes gardees au depot
K.CANNE_VOL = 5              -- altitude de vol
K.CANNE_RAYON = 24           -- comme le /forceload autour de la base
K.CANNE_PAS = 6              -- un sondage du sol toutes les 6 cases
K.CANNE_FOND = -12           -- ne descend jamais plus bas
K.CANNE_LIGNES = 16          -- lignes de rive essayees autour d'un point d'eau
K.CANNE_LARGEUR = 14         -- cases d'eau suivies vers la base, au plus
K.CANNE_BUDGET = 3000        -- carburant total pour trouver l'eau et planter
K.CANNE_CHARBON = 64         -- charbons au coffre du haut exiges avant de sortir
K.CANNE_PERIODE = 7200       -- s entre deux coupes (doublee si rien n'a pousse)
K.CANNE_PERIODE_MAX = 86400
K.CANNE_OR = 8               -- or et diamants laisses au depot apres l'outil
K.CANNE_DIAMANTS = 4

function K.cannePieds() return K.nouveau() and 2 * K.CANNE_PIEDS or K.CANNE_PIEDS end

function K.lireCannes()
  local d
  if fs.exists("cannes") then
    local f = fs.open("cannes", "r")
    d = textutils.unserialize(f.readAll())
    f.close()
  end
  if type(d) ~= "table" then d = {} end
  d.pieds, d.vues, d.depense = d.pieds or {}, d.vues or {}, d.depense or 0
  return d
end

function K.ecrireCannes(d)
  if d.sansFichier then return end       -- recherche d'eau du Crucible (K.creusetEau)
  local f = fs.open("cannes", "w")
  f.write(textutils.serialize(d))
  f.close()
end

-- Colonne ou elle ne descend jamais : base, machines, hotes GPS, puits,
-- entree de la ferme, plantation de la bucheronne.
function K.canneInterdit(x, z)
  if K.surEnclos(x, z) then return true end
  if math.max(math.abs(x), math.abs(z)) > K.CANNE_RAYON then return true end
  if x >= -12 and x <= 6 and z >= -8 and z <= 7 then return true end
  if K.dansFerme(x, z) then return true end
  return x >= 3 and z <= -6
end

-- Une colonne de sable touchant un de nos pieds : la recolte de sable l'evite.
function K.presDesCannes(d, x, z)
  for _, p in ipairs(d.pieds) do
    if math.abs(p.x - x) <= 1 and math.abs(p.z - z) <= 1 then return true end
  end
  return false
end

-- Vole jusqu'au-dessus de (x, z). Le trajet direct est evite s'il longe la
-- plantation (x >= 3, z <= -6) : elle repasse alors par z = 1.
function K.canneVers(x, z)
  local ok, err = allerAxe("y", K.CANNE_VOL)
  if ok and math.max(etat.x, x) >= 3 and math.min(etat.z, z) <= -6 then
    ok, err = allerAxe("z", 1)
  end
  if ok then ok, err = allerAxe("x", x) end
  if ok then ok, err = allerAxe("z", z) end
  return ok, err
end

-- Retour a l'entree de la base, en (0, 0, 1) ; rentrerSable finit.
function K.canneRetour()
  local ok, err
  for _ = 1, 20 do                 -- une autre tortue sur le chemin : elle va passer
    ok, err = K.canneRentrer()
    if ok then return true end
    sleep(15)
  end
  return false, err
end

function K.canneRentrer()
  local ok, err = true, nil
  if not (etat.x == 0 and etat.z == 1) then
    if etat.x == 0 and etat.z == 0 and etat.y == 0 then etat.canneVol = nil; sauver(); return true end
    ok, err = allerAxe("y", K.CANNE_VOL)
    if ok then ok, err = allerAxe("z", 1) end
    if ok then ok, err = allerAxe("x", 0) end
  end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then etat.canneVol = nil; sauver() end
  return ok, err
end

-- Assez de carburant pour encore `n` pas, puis rentrer ?
function K.canneCarburant(n)
  if carburantIllimite() then return true end
  return turtle.getFuelLevel() >= n + math.abs(etat.x) + math.abs(etat.z)
    + 2 * K.CANNE_VOL + math.abs(etat.y) + MARGE_CARBURANT
end

-- Descend jusqu'au sol de la colonne : nom du bloc dessous (nil si trop bas).
function K.canneSol()
  while etat.y > K.CANNE_FOND do
    local vu, b = turtle.inspectDown()
    -- l'eau et la lave ont aussi le tag « replaceable » : a tester d'abord
    if vu and (estLiquide(b.name) or b.name:find("lava", 1, true)) then return b.name end
    if vu and not estPlante(b) and not b.name:find("leaves", 1, true)
        and not b.name:find("vine", 1, true) and not b.name:find("lily_pad", 1, true) then
      return b.name
    end
    local ok = descendre()
    if not ok then return nil end
  end
  return nil
end

-- Sonde le sol, du plus pres au plus loin, jusqu'a trouver de l'eau.
function K.chercherEau(d)
  local cols = {}
  local r = K.CANNE_RAYON - K.CANNE_RAYON % K.CANNE_PAS
  -- second passage, entre les premiers points : une riviere etroite leur echappe
  local e = d.entre and K.CANNE_PAS / 2 or 0
  for x = -r + e, r, K.CANNE_PAS do
    for z = -r + e, r, K.CANNE_PAS do
      if not K.canneInterdit(x, z) and not d.vues[x .. "," .. z] then cols[#cols + 1] = { x, z } end
    end
  end
  while #cols > 0 do
    -- la plus proche d'elle, a egalite de detour avec la base
    local k, mieux
    for i, c in ipairs(cols) do
      local cout = math.abs(c[1] - etat.x) + math.abs(c[2] - etat.z) + math.abs(c[1]) + math.abs(c[2])
      if not mieux or cout < mieux then k, mieux = i, cout end
    end
    local c = table.remove(cols, k)
    if not K.canneCarburant(120) then return false, "carburant" end
    local ok, err = K.canneVers(c[1], c[2])
    if not ok then return false, err end
    local nom = K.canneSol()
    d.vues[c[1] .. "," .. c[2]] = true
    if nom and estLiquide(nom) then
      d.eau = { x = c[1], y = etat.y - 1, z = c[2] }
      d.ligne = 0
      K.ecrireCannes(d)
      return true
    end
    K.ecrireCannes(d)
  end
  if not d.entre then
    d.entre = true
    return K.chercherEau(d)
  end
  d.epuise = true
  K.ecrireCannes(d)
  return false, "pas d'eau dans un rayon de " .. K.CANNE_RAYON
end

-- Suit la ligne k depuis le point d'eau vers la base, au ras de l'eau ;
-- sur la premiere case de rive, plante une canne (depuis le dessus). Une
-- canne sauvage au bout de la ligne est cueillie puis replantee.
function K.canneLigne(d, k)
  local e = d.eau
  local decale = (k % 2 == 0) and -(k / 2) or (k + 1) / 2     -- 0, 1, -1, 2, -2...
  local dx, dz = 0, 0
  if math.abs(e.x) >= math.abs(e.z) then dx = e.x > 0 and -1 or 1 else dz = e.z > 0 and -1 or 1 end
  local x, z = e.x + (dx == 0 and decale or 0), e.z + (dz == 0 and decale or 0)
  if K.canneInterdit(x, z) then return true end
  local ok, err = K.canneVers(x, z)
  if not ok then return false, err end
  local nom = K.canneSol()
  if not (nom and estLiquide(nom)) or etat.y ~= e.y + 1 then return true end
  for _ = 1, K.CANNE_LARGEUR do
    local nx, nz = etat.x + dx, etat.z + dz
    if K.canneInterdit(nx, nz) or K.presDesCannes(d, nx, nz) then return true end
    orienter(dx == 1 and 1 or dx == -1 and 3 or dz == 1 and 0 or 2)
    local vu, b = turtle.inspect()
    local sauvage = vu and b.name == K.CANNE
    -- sans canne a planter, inutile d'entamer la rive
    if vu and not sauvage and not estPlante(b) and not trouverItem(K.CANNE) then return true end
    ok, err = avancer()
    if not ok then return false, err end
    local vuB, bas = turtle.inspectDown()
    if vuB and not estLiquide(bas.name) and not estPlante(bas) then
      local slot = trouverItem(K.CANNE)
      if not slot then return true end
      ok, err = monter()
      if not ok then return false, err end
      turtle.select(slot)
      local pose = turtle.placeDown()
      turtle.select(1)
      if pose then
        d.pieds[#d.pieds + 1] = { x = etat.x, y = etat.y - 1, z = etat.z }
        K.ecrireCannes(d)
        journal(("Sugar Cane %s en x=%d z=%d"):format(sauvage and "sauvage trouvee, replantee" or "plantee",
          etat.x, etat.z))
        K.jalon("Premiere Sugar Cane plantee")
      end
      return true
    elseif not vuB then
      return true                       -- un trou : ni eau ni rive
    end
  end
  return true
end

-- Coupe chaque pied en laissant sa case du bas ; replante un pied disparu.
function K.couperCannes(d)
  local i = 1
  while i <= #d.pieds do
    local p = d.pieds[i]
    if not K.canneCarburant(120) then return true end
    local ok, err = K.canneVers(p.x, p.z)
    if ok then ok, err = allerAxe("y", p.y + 1) end
    if not ok then return false, err end
    local vu, b = turtle.inspectDown()
    local la = vu and b.name == K.CANNE
    if not la then
      local slot = trouverItem(K.CANNE)
      if slot then
        turtle.select(slot)
        la = turtle.placeDown()
        turtle.select(1)
        if not la then
          -- l'emplacement ne va plus (rive modifiee) : elle en cherchera un autre
          journal(("Sugar Cane perdue en x=%d z=%d"):format(p.x, p.z))
          table.remove(d.pieds, i)
          K.ecrireCannes(d)
          i = i - 1
        end
      end
    end
    i = i + 1
  end
  return true
end

-- Fabrique le Linking Tool de rechange. true, ou false et ce qui manque.
function K.fabriquerLinkingTool(gardeOr, gardeDiamants)
  gardeOr, gardeDiamants = gardeOr or K.CANNE_OR, gardeDiamants or K.CANNE_DIAMANTS
  local stock = contenuDepot()
  local function n(nom) return stock[nom] or 0 end      -- inventaire compris
  local OR, DI = "minecraft:gold_ingot", "minecraft:diamond"
  local aPapier = n(K.PAPIER)
  if aPapier < 5 then
    local lots = math.ceil((5 - aPapier) / 3)
    if n(K.CANNE) < 3 * lots then
      return false, "pas encore assez de cannes pour le papier du Linking Tool"
    end
    if not avoir(K.CANNE, 3 * lots) then return false, "je n'arrive pas a prendre les cannes" end
    local ok, err = fabriquer({ [1] = K.CANNE, [2] = K.CANNE, [3] = K.CANNE }, lots, "x 3 papier")
    if not ok then return false, err end
  end
  if n(OR) < 2 + gardeOr or n(DI) < 1 + gardeDiamants then
    return false, ("papier pret ; le Linking Tool attend %d lingots d'or et %d diamants au depot (reserve comprise)"):format(
      2 + gardeOr, 1 + gardeDiamants)
  end
  if not K.drawerSurMoi() then K.drawersDuDepot() end
  if not K.drawerSurMoi() then
    local ok, err = K.fabriquerDrawers()
    if not ok then return false, err end
  end
  local _, D = K.drawerSurMoi()
  if not D then return false, "pas de Drawer" end
  if not (avoir(K.PAPIER, 5) and avoir(OR, 2) and avoir(DI, 1)) then
    return false, "je n'arrive pas a prendre les ingredients au depot"
  end
  local P = K.PAPIER
  local ok, err = fabriquer({ [1] = P, [2] = P, [3] = OR, [5] = P, [6] = D, [7] = OR,
    [9] = P, [10] = DI, [11] = P }, 1, "Linking Tool")
  if not ok then return false, err end
  -- deux outils identiques en main : on ne sait plus lequel est lie au
  -- Controller. Elle refera la liaison (gratuite) avant le prochain Drawer.
  if etat.stock then etat.stock.outilLie = nil end
  sauver()
  return true
end

-- Sortie : coupe les pieds, puis plante ce qui manque.
function K.sortieCannes(d)
  local avant, fuel = compterInventaire(estNom(K.CANNE)), turtle.getFuelLevel()
  etat.modeAvantSable = etat.mode
  etat.mode, etat.canneVol = "sable", true      -- reprise apres un arret : finSable
  sauver()
  local ok, err = allerAxe("z", 1)
  if ok and #d.pieds > 0 then ok, err = K.couperCannes(d) end
  local coupe = compterInventaire(estNom(K.CANNE)) - avant
  if not carburantIllimite() then fuel = turtle.getFuelLevel() end
  local surface = K.colonie() and etat.surface or {}
  if ok and not surface.bassin and (surface.bassinEssai or trouverItem(K.SEAU_EAU)) then ok, err = K.creuserBassin() end
  if ok and surface.bassin then ok, err = K.cannesBassin(d) end
  while ok and not surface.bassin and #d.pieds < K.cannePieds() and not d.epuise and K.canneCarburant(120)
      and (carburantIllimite() or d.depense + fuel - turtle.getFuelLevel() < K.CANNE_BUDGET) do
    if not d.eau then
      local trouve, raison = K.chercherEau(d)
      if not trouve then
        if raison ~= "carburant" and not d.epuise then ok, err = false, raison end
        break
      end
    end
    -- rive en vue, au moins un pied plante, plus de canne : la suite apres la pousse
    if #d.pieds > 0 and not trouverItem(K.CANNE) then break end
    local k = d.ligne or 0
    if k >= K.CANNE_LIGNES then
      d.eau, d.ligne = nil, nil         -- rive epuisee : un autre point d'eau
    else
      d.ligne = k + 1
      K.ecrireCannes(d)
      ok, err = K.canneLigne(d, k)
    end
  end
  if not carburantIllimite() then d.depense = d.depense + math.max(0, fuel - turtle.getFuelLevel()) end
  K.ecrireCannes(d)
  if not ok then journal("Sugar Cane : " .. tostring(err)) end
  finSable(true)
  return coupe
end

-- Service de la gardienne, a chaque passage a la base. Les fours peuvent
-- tourner pendant la sortie : une cuisson en cours ne l'empeche pas.
-- Renvoie toujours ce qui s'est passe, en une phrase (`pionniere cannes`
-- l'affiche). force = commande manuelle : ni delai entre deux coupes, ni
-- charbon exige si elle a deja de quoi voler.
function K.cannes(force)
  if not K.CANNES then return "K.CANNES = false" end
  -- nouvelle base : les cannes du kit sont plantees des le depart, et coupees
  -- avant la releve seulement si le papier du Linking Tool manque
  local debut = K.nouveau()
  if not (etat.gardienne or force or debut) then return "pas encore gardienne" end
  if not atelierActif() then return "pas de coffre a cuire a droite de la base" end
  local stock = contenuDepot()
  local function n(nom) return stock[nom] or 0 end      -- inventaire compris
  if debut and not (etat.gardienne or force) then
    local pieds = #K.lireCannes().pieds
    if pieds == 0 and n(K.CANNE) <= (K.colonie() and 0 or math.max(0, 6 - n(K.PAPIER))) then
      if not etat.surface.cannesEssai then etat.surface.cannesEssai = true; sauver() end
      return "pas de Sugar Cane a planter"
    end
    if pieds > 0 and (etat.surface.drawers or n(K.CANNE) + n(K.PAPIER) >= 5) then return "les cannes poussent" end
  end
  -- au journal quand la raison change, pas a chaque passage
  local function dire(raison)
    if raison ~= etat.raisonCannes then
      etat.raisonCannes = raison
      sauver()
      if raison then journal("Sugar Cane : " .. raison) end
    end
    return raison
  end
  local controleur = K.depotControleur()
  local rechange = n(K.LINKING_TOOL) >= 2 or not controleur
  local bilan = ""
  if not rechange and n(K.CANNE) + n(K.PAPIER) >= 5 then
    local ok, raison = K.fabriquerLinkingTool()
    if ok then
      journal("Linking Tool de rechange pret, au depot")
      K.jalon("Linking Tool de rechange fabrique")
      rechange = true
    else
      bilan = "Linking Tool : " .. tostring(raison) .. ". "
      if raison ~= etat.raisonOutil then
        etat.raisonOutil = raison
        journal("Linking Tool de rechange : " .. tostring(raison))
      end
    end
    deposer()
    stock = contenuDepot()
  end
  local voulues = K.CANNE_RESERVE + (rechange and 0 or math.max(0, 6 - n(K.PAPIER)))
  local d = K.lireCannes()
  if n(K.CANNE) >= voulues and #d.pieds > 0 then
    return bilan .. ("rien a faire : %d cannes en stock, %d voulues"):format(n(K.CANNE), voulues)
  end
  local maintenant = math.floor(os.epoch("utc") / 1000)
  if maintenant < (d.prochaine or 0) and not force then return bilan .. "les cannes poussent" end
  if #d.pieds == 0 then
    if n(K.CANNE) > 0 and d.sansCanne then
      -- une canne est arrivee au depot depuis l'abandon : on recommence
      d = { pieds = {}, vues = {}, depense = 0 }
    elseif d.epuise or d.depense >= K.CANNE_BUDGET then
      d.sansCanne = n(K.CANNE) == 0
      K.ecrireCannes(d)
      return bilan .. dire(d.sansCanne and "aucune trouvee sur la rive. Mets-en une au depot et je la plante"
        or "aucune rive ou planter dans un rayon de " .. K.CANNE_RAYON)
    end
  end
  if slotsLibres() < 2 then
    return bilan .. dire("inventaire trop plein pour sortir (il me faut 2 cases libres)")
  end
  if not carburantIllimite() and not (force and turtle.getFuelLevel() >= 1500) then
    orienter(2)
    local charbon = compterDans("top", estCombustible) or 0
    if charbon < K.CANNE_CHARBON then           -- le charbon va d'abord a la base
      return bilan .. dire(("j'attends %d charbons dans le coffre du haut pour sortir"):format(K.CANNE_CHARBON))
    end
    refaireLePleinBase(0, #d.pieds > 0 and 600 or 1500)
    if turtle.getFuelLevel() < 500 then
      return bilan .. dire("carburant trop bas pour sortir (il me faut 500)")
    end
  end
  -- nouvelle base : 6 cannes restent pour le papier (Floppy Disk, Linking Tool)
  local garde = K.nouveau() and not etat.gardienne and math.max(0, 6 - n(K.PAPIER)) or 0
  -- colonie partie avec quelques cannes : toutes plantees, le papier attendra la coupe
  if K.colonie() and n(K.CANNE) <= garde then garde = 0 end
  local aPlanter = math.min(K.cannePieds() - #d.pieds, n(K.CANNE) - garde)
  if K.nouveau() and #d.pieds == 0 then etat.surface.cannesEssai = true; sauver() end
  if aPlanter > 0 and not avoir(K.CANNE, aPlanter) then
    deposer()
    return bilan .. dire("je n'arrive pas a prendre les cannes au depot")
  end
  if K.colonie() and not etat.surface.bassin then avoir(K.SEAU_EAU, 2); avoir(K.TERRE, 16) end
  dire(nil)
  local avaitPieds = #d.pieds > 0
  local coupe = K.sortieCannes(d)
  d.periode = K.CANNE_PERIODE
  if avaitPieds then
    journal(("Sugar Cane : %d coupee(s)"):format(coupe))
    if coupe > 0 then K.jalon("Premiere coupe de Sugar Cane", coupe .. " cannes") end
    if coupe <= 0 then d.periode = math.min(K.CANNE_PERIODE_MAX, 2 * (d.dernierePeriode or K.CANNE_PERIODE)) end
  end
  d.dernierePeriode = d.periode
  d.prochaine = math.floor(os.epoch("utc") / 1000) + (#d.pieds > 0 and d.periode or 0)
  K.ecrireCannes(d)
  if #d.pieds == 0 then return bilan .. "sortie faite, rien de plante pour l'instant" end
  return bilan .. "sortie faite"
end

-- Une sortie tout de suite, avec son bilan a l'ecran (`pionniere cannes`).
function K.essaiCannes()
  local bilan = K.cannes(true)
  orienter(0)
  print(("Sugar Cane : %d pied(s) plante(s)."):format(#K.lireCannes().pieds))
  print("Bilan : " .. bilan .. ".")
end

-- ---------------------------------------------------------------------
-- Porcelain Crucible (mod Ex Deorum) : lave et Obsidian sans descendre au fond
--
-- La lave : 4 Cobblestone fondues au-dessus d'une Torch donnent 1 seau (500 s,
-- le Crucible en garde 4). Fabrication, une seule fois :
--   8 Clay Ball      = 8 Dirt + 1 Water Bucket (mod regne-recettes, mods/)
--   7 Bone Meal      = Composter, environ 21 pousses ou feuilles chacun
--   7 Porcelain Clay Ball = 1 Clay Ball + 1 Bone Meal
--   Unfired Porcelain Crucible = 7 Porcelain Clay Ball, puis un four
-- L'Obsidian : une source d'eau reste dans le « moule », deux cases creusees
-- sous le niveau de la base. La lave versee a cote d'elle durcit aussitot, la
-- tortue la creuse. L'eau n'est versee qu'une fois.
--
--   vue de dessus (la tortue travaille depuis y = 1) :
--     z = 2   [eau -6][lave -5]                         y = -1
--     z = 1                     [Crucible -3][Composter -2]   y = 0
--     z = 0       fours                                 (Torch en -3, -1, 1)
--
-- Lu dans le code : le Crucible accepte la Cobblestone de turtle.drop() une par
-- une, et turtle.place() avec un Bucket y puise des qu'il a 1 seau. Le Composter
-- ne rend le Bone Meal que par dessous : elle le casse plein (il se rend avec
-- son Bone Meal) et le repose.
--
-- L'avancement est dans le fichier « creuset » : il survit a un changement de
-- chantier, comme les blocs poses.
-- ---------------------------------------------------------------------
K.CREUSET = true               -- false : pas de Crucible
K.CREUSET_OBSIDIENNE = 4       -- Obsidian gardees au depot (une paire d'Ender Chests)
K.CREUSET_X, K.COMPOSTEUR_X, K.CREUSET_Z = -3, -2, 1
K.MOULE_X, K.MOULE_Z = -5, 2   -- case de la lave ; l'eau est en MOULE_X - 1
K.CREUSET_SEAU = 510           -- s pour fondre un seau avec une Torch
K.CREUSET_PAUSE = 6 * 3600     -- s d'attente si une recette de mod est refusee
K.COMPOST_MIN = 16             -- pas de trajet au Composter pour moins d'objets
K.COMPOST_POUSSES = 16         -- Oak Sapling laissees au depot
K.COMPOST_CANNES = 16          -- Sugar Cane laissees au depot
K.PORCELAIN_CRUCIBLE = "exdeorum:porcelain_crucible"
K.CREUSET_CRU = "exdeorum:unfired_porcelain_crucible"
K.PORCELAINE = "exdeorum:porcelain_clay_ball"
K.ARGILE = "minecraft:clay_ball"
K.OS = "minecraft:bone_meal"
K.TERRE = "minecraft:dirt"
K.COMPOSTEUR = "minecraft:composter"
K.TORCHE = "minecraft:torch"
K.FICHIER_CREUSET = "creuset"

function K.lireCreuset()
  if K.creusetLu then return K.creusetLu end
  local c
  if fs.exists(K.FICHIER_CREUSET) then
    local f = fs.open(K.FICHIER_CREUSET, "r")
    c = textutils.unserialize(f.readAll())
    f.close()
  end
  K.creusetLu = type(c) == "table" and c or {}
  return K.creusetLu
end

function K.ecrireCreuset()
  local f = fs.open(K.FICHIER_CREUSET, "w")
  f.write(textutils.serialize(K.lireCreuset()))
  f.close()
end

-- Cases a ne jamais creuser en passant (pour estProtege)
function K.caseCreuset(x, y, z)
  if z ~= K.CREUSET_Z then return false end
  local c = K.lireCreuset()
  if x == K.CREUSET_X and (y == 0 or y == -1) then return c.creuset == true end
  return x == K.COMPOSTEUR_X and y == 0 and c.composteur == true
end

-- Colonnes du moule et de ses murs : la recolte de sable les evite.
function K.presDuMoule(x, z)
  return K.lireCreuset().moule == true and x >= K.MOULE_X - 2 and x <= K.MOULE_X + 1
    and math.abs(z - K.MOULE_Z) <= 1
end

function K.secondes() return math.floor(os.epoch("utc") / 1000) end

-- Depuis la base ou le moule, par le couloir (y = 1), au-dessus de (x, z).
function K.versCreuset(x, z)
  local ok, err = true, nil
  if etat.x == 0 and etat.z == 0 then ok, err = allerAtelier(1) end
  if ok then ok, err = allerAxe("y", 1) end
  if ok then ok, err = allerAxe("z", z) end
  if ok then ok, err = allerAxe("x", x) end
  return ok, err
end

-- Un Water Bucket au depot ou sur elle ; sinon elle va le remplir a la riviere.
function K.creusetEau()
  if avoir(K.SEAU_EAU, 1) then return true end
  if not avoir(K.SEAU, 1) then
    local F = K.FER
    local ok = K.faire({ [1] = F, [3] = F, [6] = F }, 1, "Bucket")
    if not ok then return false, "il me faut un Bucket (3 lingots de fer)" end
  end
  local c = K.lireCreuset()
  if K.secondes() < (c.eauPause or 0) then return false, "pas d'eau trouvee autour de la base, je recommencerai plus tard" end
  if slotsLibres() < 2 then return false, "inventaire trop plein pour aller chercher de l'eau" end
  refaireLePleinBase(0, 1000)
  if not carburantIllimite() and turtle.getFuelLevel() < 400 then
    return false, "carburant trop bas pour aller chercher de l'eau"
  end
  etat.modeAvantSable = etat.mode
  etat.mode, etat.canneVol = "sable", true      -- reprise apres un arret : finSable
  sauver()
  local ok, err = allerAxe("z", 1)
  local e = c.eau or K.lireCannes().eau
  if ok and e then
    ok, err = K.canneVers(e.x, e.z)
    local nom = ok and K.canneSol()
    if not (nom and estLiquide(nom)) then e, c.eau = nil, nil end
  end
  if ok and not e then
    local d = { pieds = {}, vues = {}, depense = 0, sansFichier = true }
    local trouve, raison = K.chercherEau(d)
    if trouve then c.eau = { x = d.eau.x, z = d.eau.z }
    else
      err = raison
      if d.epuise then c.eauPause = K.secondes() + K.CREUSET_PAUSE end
    end
  end
  K.eauVoulue = true
  K.prendreEau()
  K.eauVoulue = nil
  K.ecrireCreuset()
  if err then journal("Crucible, eau : " .. tostring(err)) end
  finSable(true)
  if avoir(K.SEAU_EAU, 1) then return true end
  return false, "pas de Water Bucket (" .. tostring(err or "le seau ne s'est pas rempli") .. ")"
end

-- Ce qui va au Composter, et combien en laisser au depot (nil : jamais).
function K.compostGarde(nom)
  if nom == "minecraft:oak_sapling" then return K.COMPOST_POUSSES end
  if nom == K.CANNE then return K.COMPOST_CANNES end
  if nom:match("^minecraft:.+_sapling$") or nom:match("^minecraft:.+_leaves$") then return 0 end
end

-- Une paire de Shears NEUVES au depot pour la bucheronne, une seule fois : elle
-- en cueille des feuilles sur les arbres qu'elle coupe (mod regne-recettes
-- 1.1.0). 3 fers restent pour le Bucket. (c.paire : un nouveau nom, pour que les
-- parties ou la paire a servi a la tonte en refassent une.)
function K.creusetShears(stock)
  local c = K.lireCreuset()
  local u = lireUsine()
  if c.paire or not (u.roles and u.roles.bucheronne) then return end
  local function neuves()
    for s = 1, 16 do
      local d = turtle.getItemDetail(s, true)
      if d and d.name == K.SHEARS and (d.damage or 0) == 0 then return s end
    end
  end
  if not neuves() then
    if (stock[K.FER] or 0) < 5 then return end
    if not K.faire({ [2] = K.FER, [5] = K.FER }, 1, "Shears") then return end
  end
  local slot = neuves()
  if not slot then return end
  orienter(2)
  turtle.select(slot)
  local pose = turtle.drop()      -- pas deposer() : elle garde sa paire a elle
  turtle.select(1)
  if not pose then
    -- un Storage Controller sans case libre les refuse : elle reessaiera
    if not c.shearsAttente then journal("Shears refusees par le depot (plus de case libre ?) : je reessaierai") end
    c.shearsAttente = true
    K.ecrireCreuset()
    return
  end
  c.paire, c.shears, c.shearsAttente = true, nil, nil
  K.ecrireCreuset()
  journal("Shears au depot pour la bucheronne : des feuilles pour le Bone Meal")
  K.jalon("Shears au depot pour la bucheronne")
end

-- Composter : une fois pose, elle y met une pile ou deux de pousses par
-- passage, jusqu'a `voulus` Bone Meal. true si elle a pu travailler.
function K.creusetCompost(voulus)
  local c = K.lireCreuset()
  local stock = contenuDepot()
  local lots, total = {}, 0
  for nom, k in pairs(stock) do
    local garde = K.compostGarde(nom)
    if garde and k > garde then
      lots[#lots + 1] = { nom = nom, n = k - garde }
      total = total + k - garde
    end
  end
  -- assez de feuilles : pas de pousses, elles servent a replanter
  local feuilles, nf = {}, 0
  for _, l in ipairs(lots) do
    if l.nom:find("_leaves$") then feuilles[#feuilles + 1] = l; nf = nf + l.n end
  end
  if nf >= K.COMPOST_MIN then lots, total = feuilles, nf end
  if total < K.COMPOST_MIN then
    return false, ("il me manque %d Bone Meal : j'attends des feuilles ou des pousses en trop au depot"):format(voulus)
  end
  if not c.composteur and (stock[K.COMPOSTEUR] or 0) == 0 then
    local planches, buche, nb = choisirBois(stock, 6)
    if not planches then return false, "il me faut 2 buches pour le Composter" end
    local ok, err = true, nil
    if buche then ok, err = K.faire({ [1] = buche }, nb, "lot(s) de planches") end
    local dalle = planches:gsub("_planks$", "_slab")
    if ok then ok, err = K.faire({ [1] = planches, [2] = planches, [3] = planches }, 2, "lot(s) de Slabs") end
    if ok then
      local g = {}
      for _, i in ipairs({ 1, 3, 5, 7, 9, 10, 11 }) do g[i] = dalle end
      ok, err = K.faire(g, 1, "Composter")
    end
    if not ok then return false, err end
    deposer()
  end
  if not c.composteur and not avoir(K.COMPOSTEUR, 1) then return false, "Composter introuvable au depot" end
  local portes = {}
  for _, l in ipairs(lots) do
    if #portes < 2 and slotsLibres() >= 5 then
      -- le compte vise porte sur ce qu'elle a deja en main
      avoir(l.nom, math.min(64, l.n))
      portes[#portes + 1] = { nom = l.nom, n = math.min(64, l.n, compterInventaire(estNom(l.nom))) }
    end
  end
  sortieAtelier()
  local faits = 0
  local ok, err = K.versCreuset(K.COMPOSTEUR_X, K.CREUSET_Z)
  local function poser()
    local pose, raison = poserDessous(K.COMPOSTEUR)
    if (c.composteur == true) ~= pose then c.composteur = pose or nil; K.ecrireCreuset() end
    return pose, raison
  end
  -- une case plus bas que la couche de voyage : elle se pose au sol
  if ok then ok, err = poser() end
  for _, p in ipairs(portes) do
    while ok and faits < voulus do
      local _, bloc = turtle.inspectDown()
      local niveau = type(bloc) == "table" and bloc.state and bloc.state.level or 0
      if niveau >= 8 then
        local avant = compterInventaire(estNom(K.OS))
        turtle.digDown()
        faits = faits + math.max(0, compterInventaire(estNom(K.OS)) - avant)
        ok, err = poser()
      elseif niveau == 7 then
        sleep(1.2)                       -- le Bone Meal se forme en 1 s
      else
        local slot = trouverItem(p.nom)
        if p.n <= 0 or not slot then break end
        turtle.select(slot)
        local pris, raison = turtle.placeDown()
        turtle.select(1)
        if pris then p.n = p.n - 1
        else ok, err = false, "le Composter refuse " .. p.nom .. " : " .. tostring(raison) end
      end
    end
  end
  finSortie(ok, err)
  if faits > 0 then journal(("Composter : %d Bone Meal"):format(faits)) end
  deposer()
  if not ok then return false, err end
  return true
end

-- Fabrique l'Unfired Porcelain Crucible, une etape par passage au plus long.
-- true si le Porcelain Crucible est pret a poser, sinon false et la raison.
function K.creusetFabriquer()
  local c = K.lireCreuset()
  local stock = contenuDepot()
  local function n(nom) return stock[nom] or 0 end
  if n(K.PORCELAIN_CRUCIBLE) > 0 then c.cuisson = nil; return true end
  if c.cuisson then                      -- au coffre a cuire ou dans un four ; perdu au bout de 6 h
    orienter(1)
    if (compterDans("front", estNom(K.CREUSET_CRU)) or 0) > 0 or K.secondes() - c.cuisson < 6 * 3600 then
      return false, "le Porcelain Crucible cuit"
    end
  end
  -- recette refusee : le mod manque, inutile de reessayer a chaque passage
  local function mod(err, quoi)
    if tostring(err):find("refusee", 1, true) then
      c.pause = K.secondes() + K.CREUSET_PAUSE
      K.ecrireCreuset()
      return tostring(err) .. ", le mod " .. quoi .. " est-il installe ?"
    end
    return err
  end
  if n(K.CREUSET_CRU) == 0 then
    local manque = 7 - n(K.PORCELAINE)
    if manque > 0 then
      local raison
      if n(K.ARGILE) < manque then
        GARDER[K.TERRE] = 8              -- la Dirt qu'elle creuse n'est plus jetee
        if n(K.TERRE) < 8 and K.chercherTerre(8) then stock = contenuDepot() end
        if n(K.TERRE) < 8 then raison = "il me faut 8 Dirt pour les Clay Ball"
        else
          local ok, err = K.creusetEau()
          if ok then
            local g = { [6] = K.SEAU_EAU }
            for _, i in ipairs(K.GRILLE_FOUR) do g[i] = K.TERRE end
            ok, err = K.faire(g, 1, "x 8 Clay Ball")
            deposer()
          end
          if not ok then raison = mod(err, "regne-recettes") end
        end
      end
      if not c.pause and n(K.OS) < manque then
        K.creusetShears(stock)
        local ok, err = K.creusetCompost(manque - n(K.OS))
        if not ok then raison = raison or err end
      end
      stock = contenuDepot()
      if n(K.ARGILE) < manque or n(K.OS) < manque then
        return false, raison or ("Bone Meal : %d / %d"):format(n(K.OS), manque)
      end
      local ok, err = K.faire({ [1] = K.ARGILE, [2] = K.OS }, manque, "Porcelain Clay Ball")
      if not ok then return false, mod(err, "Ex Deorum") end
    end
    GARDER[K.TERRE] = nil
    local g = {}
    for _, i in ipairs({ 1, 3, 5, 7, 9, 10, 11 }) do g[i] = K.PORCELAINE end
    local ok, err = K.faire(g, 1, "Unfired Porcelain Crucible")
    if not ok then return false, mod(err, "Ex Deorum") end
  end
  if not avoir(K.CREUSET_CRU, 1) then return false, "Unfired Porcelain Crucible introuvable au depot" end
  c.cuisson = K.secondes()
  K.ecrireCreuset()
  deposer()                              -- au coffre a cuire (CUIRE), puis au four
  return false, "le Porcelain Crucible cuit"
end

-- Pose la Torch (sur un sol plein) et le Porcelain Crucible au-dessus.
function K.creusetPoser()
  local c = K.lireCreuset()
  if not avoir(K.TORCHE, 1) then
    local stock = contenuDepot()
    if (stock[K.BATON] or 0) == 0 then
      local planches, buche, nb = choisirBois(stock, 2)
      if not planches then return false, "il me faut une buche pour la Torch" end
      local ok, err = true, nil
      if buche then ok, err = K.faire({ [1] = buche }, nb, "lot(s) de planches") end
      if ok then ok, err = K.faire({ [1] = planches, [5] = planches }, 1, "lot de batons") end
      if not ok then return false, err end
    end
    if prendreCharbon(1) < 1 then return false, "il me faut un charbon pour la Torch" end
    local charbon = trouverItem("minecraft:charcoal") and "minecraft:charcoal" or "minecraft:coal"
    local ok, err = K.faire({ [1] = charbon, [5] = K.BATON }, 1, "lot de Torches")
    if not ok then return false, err end
  end
  if not (avoir(K.TORCHE, 1) and avoir(K.PORCELAIN_CRUCIBLE, 1)) then
    return false, "Torch ou Porcelain Crucible introuvable au depot"
  end
  avoir(K.COBBLE, 1)
  sortieAtelier()
  local ok, err = K.versCreuset(K.CREUSET_X, K.CREUSET_Z)
  local _, dessous = turtle.inspectDown()
  if ok and not (type(dessous) == "table" and dessous.name == K.PORCELAIN_CRUCIBLE) then
    ok, err = allerAxe("y", -1)
    if ok and not turtle.detectDown() then ok, err = K.sceller("bas") end
    if ok then ok, err = allerAxe("y", 0) end
    if ok then ok, err = poserDessous(K.TORCHE) end
    if ok then ok, err = allerAxe("y", 1) end
    if ok then ok, err = poserDessous(K.PORCELAIN_CRUCIBLE) end
  end
  if ok then c.creuset = true; K.ecrireCreuset() end
  finSortie(ok, err)
  deposer()
  return ok, err
end

-- Creuse les deux cases du moule, bouche les trous des murs et du sol avec de la
-- cobblestone, et verse l'eau.
function K.creusetMoule()
  local c = K.lireCreuset()
  if not avoir(K.COBBLE, 8) then return false, "il me faut 8 Cobblestone pour le moule a Obsidian" end
  local ok, err = K.creusetEau()
  if not ok then return false, err end
  avoir(K.COBBLE, 8)                     -- deposees si elle est allee a la riviere
  sortieAtelier()
  local function murs(faces)
    for _, d in ipairs(faces) do
      orienter(d)
      if not turtle.detect() then
        local o, e = K.sceller("avant")
        if not o then return false, e end
      end
    end
    if not turtle.detectDown() then return K.sceller("bas") end
    return true
  end
  ok, err = K.versCreuset(K.MOULE_X, K.MOULE_Z)
  if ok then ok, err = allerAxe("y", -1) end
  if ok then ok, err = murs({ 0, 1, 2 }) end
  if ok then ok, err = allerAxe("x", K.MOULE_X - 1) end
  if ok then ok, err = murs({ 0, 3, 2 }) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then
    turtle.select(trouverItem(K.SEAU_EAU) or 1)
    local verse, raison = turtle.placeDown()
    turtle.select(1)
    if verse then
      c.moule = true
      K.ecrireCreuset()
      journal("Moule a Obsidian pret : l'eau y reste")
    else ok, err = false, "eau du moule refusee : " .. tostring(raison) end
  end
  finSortie(ok, err)
  deposer()
  return ok, err
end

-- Au-dessus du moule avec un Lava Bucket : verse, creuse l'Obsidian. L'appelant
-- a deja verifie qu'elle a une case libre. true si elle a l'Obsidian.
function K.coulerObsidian()
  local c = K.lireCreuset()
  local ok, err = K.versCreuset(K.MOULE_X, K.MOULE_Z)
  if ok then ok, err = allerAxe("y", 0) end
  if not ok then return false, err end
  local avant = compterInventaire(estNom(K.OBSIDIENNE))
  -- Obsidian d'une coulee interrompue, ou bloc tombe dans le moule
  if turtle.detectDown() then turtle.digDown() end
  if compterInventaire(estNom(K.OBSIDIENNE)) > avant then return allerAxe("y", 1) end
  turtle.select(trouverItem(K.LAVE_BUCKET))
  local verse, raison = turtle.placeDown()
  turtle.select(1)
  if not verse then return false, "lave refusee par le moule : " .. tostring(raison) end
  sleep(0.5)
  local _, bloc = turtle.inspectDown()
  local nom = type(bloc) == "table" and bloc.name or "rien"
  if nom == K.OBSIDIENNE then turtle.digDown() end
  if compterInventaire(estNom(K.OBSIDIENNE)) <= avant then
    -- plus d'eau a cote : elle reprend la lave, et refera le moule
    if nom == "minecraft:lava" then
      turtle.select(trouverItem(K.SEAU) or 1)
      turtle.placeDown()
      turtle.select(1)
    end
    c.moule = nil
    K.ecrireCreuset()
    return false, "pas d'Obsidian dans le moule (" .. nom .. "), je le referai"
  end
  return allerAxe("y", 1)
end

-- Puise la lave prete, en fait de l'Obsidian, puis remet de la Cobblestone.
function K.creusetServir(manque)
  local c = K.lireCreuset()
  if not avoir(K.SEAU, 1) then
    local F = K.FER
    if not K.faire({ [1] = F, [3] = F, [6] = F }, 1, "Bucket") then return false, "il me faut un Bucket (3 lingots de fer)" end
  end
  avoir(K.COBBLE, 16)
  if slotsLibres() < 2 then return false, "inventaire trop plein pour servir le Crucible" end
  sortieAtelier()
  local faits, mis = 0, 0
  local ok, err = K.versCreuset(K.CREUSET_X, K.CREUSET_Z)
  if ok then
    local _, bloc = turtle.inspectDown()
    if not (type(bloc) == "table" and bloc.name == K.PORCELAIN_CRUCIBLE) then
      c.creuset = nil                    -- repris par Frank : elle le refera
      ok, err = false, "le Porcelain Crucible n'est plus la"
    end
  end
  while ok and faits < manque do
    if not trouverItem(K.LAVE_BUCKET) then
      local seau = trouverItem(K.SEAU)
      if not seau then break end
      turtle.select(seau)
      local plein = turtle.placeDown()
      turtle.select(1)
      if not plein then break end        -- moins d'un seau de lave dedans
    end
    ok, err = K.coulerObsidian()
    if ok then
      faits = faits + 1
      ok, err = K.versCreuset(K.CREUSET_X, K.CREUSET_Z)
    end
  end
  while ok and mis < 16 do
    local slot = trouverItem(K.COBBLE)
    if not slot then break end
    turtle.select(slot)
    local pris = turtle.dropDown(1)
    turtle.select(1)
    if not pris then break end           -- 4 Cobblestone attendent deja
    mis = mis + 1
  end
  -- rien a fondre et rien de fondu : elle reviendra des qu'elle aura de quoi
  c.prochaine = K.secondes() + K.CREUSET_SEAU
  K.ecrireCreuset()
  finSortie(ok, err)
  if faits > 0 then
    journal(("Obsidian : %d coulee(s) avec la lave du Crucible"):format(faits))
    if K.jalon then K.jalon("Premiere Obsidian coulee a la base") end
  end
  deposer()
  if not ok then return false, err end
  return true
end

-- Service a appeler a chaque passage a la base, tortue en (0, 0, 0). Renvoie
-- toujours ce qui se passe, en une phrase ; `voulu` : Obsidian voulues au depot
-- (K.CREUSET_OBSIDIENNE par defaut). La 2e valeur est true quand elles y sont.
function K.creuset(voulu)
  if not K.CREUSET or etat.nomade then return "K.CREUSET = false" end
  if not atelierActif() then return "pas de coffre a cuire a droite de la base" end
  local c = K.lireCreuset()
  voulu = voulu or K.CREUSET_OBSIDIENNE
  local function dire(raison)
    if raison ~= c.raison then
      c.raison = raison
      K.ecrireCreuset()
      if raison then journal("Crucible : " .. raison) end
    end
    return raison
  end
  local manque = voulu - (contenuDepot()[K.OBSIDIENNE] or 0)
  -- assez d'Obsidian (lave des galeries) : elle monte quand meme le Crucible et
  -- le moule, une fois
  if manque <= 0 and c.creuset and c.moule then return "assez d'Obsidian au depot", true end
  if c.pause then
    if K.secondes() < c.pause then return c.raison or "en pause" end
    c.pause = nil
  end
  local ok, err = true, nil
  if not c.creuset then
    ok, err = K.creusetFabriquer()
    if ok then ok, err = K.creusetPoser() end
    if ok then journal("Porcelain Crucible pose, une Torch dessous") end
  end
  if ok and not c.moule then
    -- la Cobblestone fond deja pendant qu'elle prepare le moule
    if not c.prochaine then K.creusetServir(0) end
    ok, err = K.creusetMoule()
  end
  if not ok then return dire(tostring(err)) end
  if K.secondes() < (c.prochaine or 0) then return "la Cobblestone fond" end
  ok, err = K.creusetServir(manque)
  if not ok then return dire(tostring(err)) end
  dire(nil)
  local reste = voulu - (contenuDepot()[K.OBSIDIENNE] or 0)
  return ("Obsidian : %d / %d"):format(voulu - reste, voulu), reste <= 0
end

-- `pionniere creuset` : enchaine tout sur place, fours compris, jusqu'a une
-- Obsidian de plus. Ctrl+T l'arrete, elle reprendra ou elle en est.
function K.essaiCreuset()
  local c = K.lireCreuset()
  c.pause, c.eauPause = nil, nil
  local voulu = etat.creusetVoulu
  if not voulu then
    voulu = (contenuDepot()[K.OBSIDIENNE] or 0) + 1
    etat.creusetVoulu = voulu
    sauver()
  end
  local dernier
  while true do
    local bilan, fini = K.creuset(voulu)
    if bilan ~= dernier then dernier = bilan; print("Crucible : " .. bilan) end
    if fini then break end
    if c.pause then print("Arret : corrige puis relance.") break end
    if (etat.fours or 0) < NB_FOURS then avoir(K.COBBLE, 8 * NB_FOURS) end
    construireAtelier()
    if tournee() then deposer() end
    sleep(20)
  end
  etat.creusetVoulu = nil
  sauver()
  orienter(0)
end

-- ---------------------------------------------------------------------
-- Nouveau depart (ordre et kit approuves par Frank, 25 dec.) : la base part
-- d'un coffre double et fabrique elle-meme presque tout son ancien kit.
--   1. surface : buches, pousses, terre, sable, fours, Trash Can, cannes
--   2. premiere descente : redstone, diamants, fer, cuivre
--   3. modem, Floppy Disk, central, bucheronne, fermiere
--   4. Copper Generator, Infuser, puis solaire
--   5. Drawers, GPS, Geo Scanner, mouton, Ender Chests, mineuse
--   6. kit de colonie (gardienne)
-- etat.surface existe seulement pour une base commencee ainsi : les parties
-- deja lancees gardent l'ancien deroulement. Copie dans le fichier « depart »
-- (K.noterSurface), pour survivre a `pionniere annuler`.
--   arbres = tournee des arbres finie, iArbre = prochaine case du parcours
--   drawers = etape du passage aux Drawers (K.passerAuxDrawers)
--   patience[etape] = passages deja attendus (K.attendreTour)
-- ---------------------------------------------------------------------
K.NOUVEAU_DEPART = true      -- false : ancien deroulement (kit complet fourni a la main)
K.FICHIER_DEPART = "depart"
K.ARBRES_ANNEAUX = { 6, 11, 16, 21 }   -- le feuillage fait 5 de large : aucun arbre entre deux
K.ARBRES_BUCHES = 24         -- buches visees (Trash Can 2, coffres 2 + 2, reserve 16)
K.ARBRES_POUSSES = 12        -- pousses de chene visees pour la bucheronne
K.TERRE_VOULUE = 32          -- dirt garde au depot : sol des arbres, argile du Crucible
K.TERRE_DOTATION = 16        -- dirt donne a la bucheronne, au plus
K.ARBRES_CARBURANT = 2000
K.ARBRES_DEPART_MIN = 700
K.SABLE_DEPART_MIN = 24      -- sable + verre, tant que la base n'est pas finie :
K.SABLE_DEPART_MAX = 64      -- de quoi faire les ordinateurs et les panneaux
K.ETAPES_CARBURANT = 300     -- en dessous, ni pose ni fabrication : le charbon d'abord
K.EPARGNE_TOURS = 360       -- minutes a la base, au plus, a attendre le charbon de la mineuse
K.PATIENCE = 12              -- passages ou une etape en retard retient les suivantes
K.SURFACE_TOURS = 40         -- passages au plus avant la premiere descente
K.DRAWERS_MARGE = 8          -- cases libres voulues dans les premiers Drawers

function K.nouveau() return etat ~= nil and etat.surface ~= nil and etat.base == true and not etat.nomade end

function K.noterSurface()
  sauver()
  local f = fs.open(K.FICHIER_DEPART, "w")
  f.write(textutils.serialize(etat.surface))
  f.close()
end

function K.lireSurface()
  if not fs.exists(K.FICHIER_DEPART) then return nil end
  local f = fs.open(K.FICHIER_DEPART, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return type(t) == "table" and t or nil
end

-- Journal d'une etape : seulement quand la raison change.
function K.direSurface(etape, raison)
  local s = etat.surface
  s.raisons = s.raisons or {}
  if s.raisons[etape] ~= raison then
    s.raisons[etape] = raison
    sauver()
    if raison then journal(etape .. " : " .. tostring(raison)) end
  end
end

-- Stock d'un objet : depot + inventaire.
function K.stockDe(test)
  local n = 0
  for nom, k in pairs(contenuDepot()) do if test(nom) then n = n + k end end
  return n
end

-- ------------------------- arbres du site -----------------------------
function K.estFeuille(b)
  return b.name:find("leaves", 1, true) ~= nil and not (b.state and b.state.persistent == true)
end

-- Case de surface voisine de (r) sur le parcours : un point tous les 5 blocs de
-- chaque anneau, sans la base.
function K.pointsArbres()
  local l = {}
  local function ajouter(x, z) if not K.zoneInterdite(x, z) then l[#l + 1] = { x, z } end end
  for _, r in ipairs(K.ARBRES_ANNEAUX) do
    for z = -r, r - 1, 5 do ajouter(r, z) end
    for x = r, -r + 1, -5 do ajouter(x, r) end
    for z = r, -r + 1, -5 do ajouter(-r, z) end
    for x = -r, r - 1, 5 do ajouter(x, -r) end
  end
  return l
end

-- Une buche ou une feuille naturelle touche-t-elle la tortue (devant, haut, bas) ?
function K.arbreVisible()
  for _, sens in ipairs({ "avant", "haut", "bas" }) do
    local vu, b = K.INSPECTER[sens]()
    if vu and (estBuche(b.name) or K.estFeuille(b)) then return true end
  end
  return false
end

function K.pasDevant()
  return K.pasDoux("avant", K.DX[etat.dir], 0, K.DZ[etat.dir])
end

-- Suit les feuilles jusqu'au tronc : chaque feuille donne sa distance au bois
-- le plus proche (etat `distance`). Finit dans la colonne du tronc, ou false.
function K.versTronc()
  local dernier = 8
  for _ = 1, 9 do
    local mieux
    local function voir(sens)
      local vu, b = K.INSPECTER[sens]()
      if not vu then return end
      local d
      if estBuche(b.name) then d = 0
      elseif K.estFeuille(b) then d = b.state and tonumber(b.state.distance) or 7 end
      if d and d < dernier and not (mieux and mieux.d <= d) then mieux = { d = d, sens = sens, dir = etat.dir } end
    end
    voir("haut")
    voir("bas")
    for _ = 1, 4 do
      if mieux and mieux.d == 0 then break end
      voir("avant")
      tournerDroite()
    end
    if not mieux then return false end
    if mieux.sens == "avant" then
      orienter(mieux.dir)
      if K.zoneInterdite(etat.x + K.DX[etat.dir], etat.z + K.DZ[etat.dir]) then return false end
    end
    if mieux.d == 0 and mieux.sens ~= "avant" then return true end     -- dans la colonne
    if mieux.d == 0 then turtle.dig() end
    local ok
    if mieux.sens == "avant" then ok = K.pasDevant()
    elseif mieux.sens == "haut" then ok = K.pasDoux("haut", 0, 1, 0)
    else ok = K.pasDoux("bas", 0, -1, 0) end
    if not ok then return false end
    if mieux.d == 0 then return true end
    dernier = mieux.d
  end
  return false
end

-- Au pied d'un arbre coupe : creuse la terre sous la souche (3 blocs au plus) et
-- autour, puis remonte.
function K.prendreTerre(assez)
  local function terre(b) return b.name == "minecraft:dirt" or b.name == "minecraft:grass_block" end
  local pas = 0
  while pas < 3 and not assez() and slotsLibres() >= 2 do
    local vu, b = turtle.inspectDown()
    if not (vu and terre(b)) or not turtle.digDown() or not K.pasDoux("bas", 0, -1, 0) then break end
    pas = pas + 1
    for _ = 1, 4 do
      local v, c = turtle.inspect()
      if v and terre(c) and not assez() then turtle.dig() end
      tournerDroite()
    end
  end
  for _ = 1, pas do K.pasDoux("haut", 0, 1, 0) end
end

-- Cueille tout le feuillage autour du sommet (5 x 5 sur 3 couches) : 1 feuille de
-- chene sur 20 donne une pousse.
function K.cueillirFeuilles(assez)
  local function haut_bas()
    for _, sens in ipairs({ "haut", "bas" }) do
      local vu, b = K.INSPECTER[sens]()
      if vu and (K.estFeuille(b) or estBuche(b.name)) then K.CREUSER[sens]() end
    end
  end
  haut_bas()
  -- spirale : 1 pas, 1 pas, 2, 2, 3, 3, 4, 4, 4
  for i, n in ipairs({ 1, 1, 2, 2, 3, 3, 4, 4, 4 }) do
    orienter((i - 1) % 4)
    for _ = 1, n do
      if assez() or slotsLibres() < 2 then return end
      if K.zoneInterdite(etat.x + K.DX[etat.dir], etat.z + K.DZ[etat.dir]) then return end
      local vu, b = turtle.inspect()
      if vu and estBuche(b.name) then turtle.dig() end
      if not K.pasDevant() then return end
      haut_bas()
    end
  end
end

-- Abat l'arbre touche par la tortue. Renvoie le nombre de buches prises.
function K.abattre(voulu)
  local avant = compterInventaire(estBuche)
  if not K.versTronc() then return 0 end
  local yHaut = etat.y
  local function tronc(sens)
    local vu, b = K.INSPECTER[sens]()
    return vu and estBuche(b.name)
  end
  while tronc("bas") and turtle.digDown() do
    if not K.pasDoux("bas", 0, -1, 0) then break end
  end
  if not voulu.terre() then K.prendreTerre(voulu.terre) end
  while etat.y < yHaut or tronc("haut") do
    if tronc("haut") then turtle.digUp() end
    if not K.pasDoux("haut", 0, 1, 0) then break end
  end
  if not voulu.pousses() then
    K.pasDoux("bas", 0, -1, 0)          -- couche du milieu du feuillage
    K.cueillirFeuilles(voulu.pousses)
  end
  return compterInventaire(estBuche) - avant
end

-- Tournee des arbres autour de la base : buches, pousses de chene, dirt. En
-- plusieurs sorties s'il le faut. Le bois de la future bucheronne est fouille aussi.
function K.recolterArbres()
  local s = etat.surface
  if s.arbres then return end
  if K.colonie() and K.arbresColonie() then return end
  local stock = contenuDepot()
  local function reste(test, voulu)          -- ce qu'il faut sur la tortue
    local n = 0
    for nom, k in pairs(stock) do if test(nom) then n = n + k end end
    return voulu - (n - compterInventaire(test))
  end
  local estPousse, estTerre = estNom("minecraft:oak_sapling"), estNom("minecraft:dirt")
  local rB, rP, rT = reste(estBuche, K.ARBRES_BUCHES), reste(estPousse, K.ARBRES_POUSSES), reste(estTerre, K.TERRE_VOULUE)
  local voulu = {
    buches = function() return compterInventaire(estBuche) >= rB end,
    pousses = function() return compterInventaire(estPousse) >= rP end,
    terre = function() return compterInventaire(estTerre) >= rT end,
  }
  local function bilan()
    return ("%d buches, %d pousses de chene, %d dirt"):format(K.stockDe(estBuche), K.stockDe(estPousse), K.stockDe(estTerre))
  end
  -- 16 buches et 4 pousses deja la (ancien kit) : la bucheronne fera le reste
  if K.stockDe(estBuche) >= 16 and K.stockDe(estPousse) >= 4 then
    s.arbres = true
    K.noterSurface()
    return
  end
  if slotsLibres() < 5 then return K.direSurface("Arbres", "inventaire trop plein pour sortir") end
  refaireLePleinBase(0, K.ARBRES_CARBURANT)
  if not carburantIllimite() and turtle.getFuelLevel() < K.ARBRES_DEPART_MIN then
    return K.direSurface("Arbres", ("carburant trop bas pour sortir (%d / %d)"):format(turtle.getFuelLevel(), K.ARBRES_DEPART_MIN))
  end
  etat.modeAvantSable = etat.mode
  etat.mode, etat.laine, etat.arbres = "sable", true, true      -- reprise : finSable
  sauver()
  local points = K.pointsArbres()
  s.iArbre = s.iArbre or 1
  journal(("Arbres : je fais le tour du site (point %d / %d)"):format(s.iArbre, #points))
  local function rentrer()
    if slotsLibres() < 3 then return true end
    return not carburantIllimite()
      and turtle.getFuelLevel() < 2 * (math.abs(etat.x) + math.abs(etat.z)) + 150 + MARGE_CARBURANT
  end
  local function assez() return voulu.buches() and voulu.pousses() and voulu.terre() end
  local bloques, ignorer = {}, 0
  local ok, err = allerAxe("z", 1)
  if ok then ok, err = allerAxe("y", K.HAUT) end
  if ok then ok, err = allerAxe("z", 2) end
  while ok and s.iArbre <= #points and not assez() and not rentrer() do
    local c = points[s.iArbre]
    local vu = false
    K.allerSurface(c[1], c[2], bloques, function()
      if ignorer > 0 then ignorer = ignorer - 1
      elseif K.arbreVisible() then vu = true end
      return vu or rentrer()
    end)
    if vu then
      local n = K.abattre(voulu)
      if n > 0 then
        s.abattus = (s.abattus or 0) + 1
        journal(("Arbres : %d buches coupees en x=%d z=%d"):format(n, etat.x, etat.z))
        K.jalon("Premier arbre coupe")
      end
      ignorer = n > 0 and 1 or 5       -- feuillage sans tronc : elle passe son chemin
    elseif not rentrer() then
      s.iArbre = s.iArbre + 1
    end
  end
  local fini = assez() or s.iArbre > #points
  if not ok then journal("Arbres : " .. tostring(err)) end
  finSable(true)
  stock = contenuDepot()
  if fini then
    s.tournees = (s.tournees or 0) + 1
    s.iArbre = nil
    s.arbres = true
    journal(("Arbres : tour fini, %d arbre(s) coupe(s) ; %s"):format(s.abattus or 0, bilan()))
    -- pas une pousse : un second tour, les feuilles restantes en donneront peut-etre
    if K.stockDe(estPousse) == 0 then
      if s.tournees < 2 then s.arbres = nil
      else journal("ALERTE : aucune pousse de chene. Mets-en au depot, sinon la bucheronne n'aura rien a planter") end
    end
    if s.arbres then K.jalon("Arbres du site recoltes", bilan()) end
  end
  K.noterSurface()
end

-- Coffre double plein avant l'arrivee des Drawers : attendre bloquerait la base
-- pour toujours. Dernier recours : jeter ce qu'elle porte d'un objet dont le depot
-- a deja 4 piles. Vrai si la case est videe.
K.DEBORDE_MIN = 256
function K.deborder(slot)
  local d = turtle.getItemDetail(slot)
  if not (K.nouveau() and etat.poubelle and d) or K.depotControleur() then return false end
  if (compterDans("front", estNom(d.name)) or 0) < K.DEBORDE_MIN or estBuche(d.name) then
    -- objet rare : une pile de l'objet le plus abondant lui laisse sa place
    local ok, contenu = pcall(peripheral.call, "front", "list")
    if not ok or type(contenu) ~= "table" then return false end
    local total, mieux = {}, nil
    for _, it in pairs(contenu) do
      total[it.name] = (total[it.name] or 0) + it.count
      if not mieux or total[it.name] > total[mieux] then mieux = it.name end
    end
    if not mieux or total[mieux] < K.DEBORDE_MIN then return false end
    local vide
    for s = 1, 16 do if turtle.getItemCount(s) == 0 then vide = s; break end end
    if not vide or prendreDuDepot(mieux, 64) == 0 then return false end
    for s = 1, 16 do
      local e = turtle.getItemDetail(s)
      if e and e.name == mieux then turtle.select(s); turtle.dropDown() end
    end
    journal(("Depot plein : une pile de %s jetee pour ranger %s"):format(mieux, d.name))
    orienter(2)
    turtle.select(slot)
    turtle.drop()
    return true
  end
  turtle.select(slot)
  journal(("Depot plein : %d %s jetes, il en a deja %d piles"):format(d.count, d.name, K.DEBORDE_MIN / 64))
  return turtle.dropDown()
end

-- Le Crucible demande 8 Dirt : s'il en manque, elle sort en creuser sur le site
-- (a partir de 11 blocs, hors des zones de la base). Une sortie par passage.
function K.chercherTerre(voulue)
  local estTerre = estNom("minecraft:dirt")
  if K.stockDe(estTerre) >= voulue then return true end
  if slotsLibres() < 3 then return false end
  refaireLePleinBase(0, K.ARBRES_CARBURANT)
  if not carburantIllimite() and turtle.getFuelLevel() < K.ARBRES_DEPART_MIN then return false end
  local vise = compterInventaire(estTerre) + voulue - K.stockDe(estTerre)
  local function assez() return compterInventaire(estTerre) >= vise end
  journal(("Dirt : il m'en faut %d, je vais en creuser"):format(voulue))
  etat.modeAvantSable = etat.mode
  etat.mode, etat.laine, etat.arbres = "sable", true, true      -- reprise : finSable
  sauver()
  local bloques = {}
  local ok, err = allerAxe("z", 1)
  if ok then ok, err = allerAxe("y", K.HAUT) end
  if ok then ok, err = allerAxe("z", 2) end
  for _, c in ipairs(ok and K.pointsArbres() or {}) do
    if assez() or slotsLibres() < 2 then break end
    if not carburantIllimite()
      and turtle.getFuelLevel() < 2 * (math.abs(etat.x) + math.abs(etat.z)) + 100 + MARGE_CARBURANT then break end
    local b = K.LAINE_INTERDIT[2]               -- jamais dans le bois : le sol des arbres
    local bois = c[1] >= b[1] and c[1] <= b[2] and c[2] >= b[3] and c[2] <= b[4]
    if not bois and math.max(math.abs(c[1]), math.abs(c[2])) >= 11 and K.allerSurface(c[1], c[2], bloques) then
      local pas = 0
      while pas < 6 and not turtle.detectDown() and K.pasDoux("bas", 0, -1, 0) do pas = pas + 1 end
      K.prendreTerre(assez)
      for _ = 1, pas do K.pasDoux("haut", 0, 1, 0) end
    end
  end
  finSable(ok, err)
  return K.stockDe(estTerre) >= voulue
end

-- Dirt : `deposer` le jette. Une base qui n'en a pas recu en garde K.TERRE_VOULUE.
function K.deposerTerre()
  if not K.nouveau() or compterInventaire(estNom("minecraft:dirt")) == 0 then return end
  orienter(2)
  local manque = K.TERRE_VOULUE - (compterDans("front", estNom("minecraft:dirt")) or K.TERRE_VOULUE)
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if manque > 0 and d and d.name == "minecraft:dirt" then
      local n = math.min(manque, d.count)
      turtle.select(slot)
      if not turtle.drop(n) then break end
      manque = manque - n
    end
  end
  turtle.select(1)
end

-- Sable : peu au depart (ordinateurs, panneaux), les plafonds normaux ensuite.
function K.sableMin()
  return K.nouveau() and not etat.gardienne and math.min(SABLE_MIN, K.SABLE_DEPART_MIN) or SABLE_MIN
end
function K.sableMax()
  return K.nouveau() and not etat.gardienne and math.min(LIMITE_SABLE, K.SABLE_DEPART_MAX) or LIMITE_SABLE
end

-- ------------------------- Trash Can, Bucket ---------------------------
-- Item Trash Can (mod Trash Cans) : 3 Stone, 5 Cobblestone, 1 Chest.
K.POUBELLE = "trashcans:item_trash_can"
function K.fabriquerPoubelle()
  local s = etat.surface
  if not K.nouveau() or s.sansPoubelle or etat.poubelle or (etat.fours or 0) == 0 then return end
  if not atelierActif() then return end
  local stock = contenuDepot()
  local function n(nom) return stock[nom] or 0 end
  if n(K.POUBELLE) == 0 then
    local planches, buche, nb
    if n(K.COFFRE) == 0 then
      planches, buche, nb = choisirBois(stock, 8)
      if not planches then return K.direSurface("Trash Can", "il me manque 2 buches pour son coffre") end
    end
    local ok, raison = assurerPierre(3, n(K.PIERRE))
    if not ok then return K.direSurface("Trash Can", (tostring(raison):gsub(" : %d+ / %d+", ""))) end
    if n(K.COBBLE) < 5 then
      minerCobble()
      deposer()
      if K.stockDe(estNom(K.COBBLE)) < 5 then return K.direSurface("Trash Can", "il me manque 5 cobblestone") end
    end
    local err
    ok = true
    if planches then
      if buche then ok, err = K.faire({ [1] = buche }, nb, "lot(s) de planches") end
      if ok then
        local g = {}
        for _, c in ipairs(K.GRILLE_FOUR) do g[c] = planches end
        ok, err = K.faire(g, 1, "coffre")
      end
    end
    local P, C = K.PIERRE, K.COBBLE
    if ok then
      ok, err = K.faire({ [1] = P, [2] = P, [3] = P, [5] = C, [6] = K.COFFRE, [7] = C,
        [9] = C, [10] = C, [11] = C }, 1, "Item Trash Can")
      -- recette refusee : le mod manque sans doute, elle s'en passe
      if not ok and tostring(err):find("refusee", 1, true) then
        s.sansPoubelle = true
        K.noterSurface()
      end
    end
    if not ok then return K.direSurface("Trash Can", err) end
  elseif not avoir(K.POUBELLE, 1) then return end
  if installerPoubelle() then
    K.direSurface("Trash Can", nil)
    K.jalon("Trash Can fabriquee et posee")
  end
  deposer()
end

-- Un Bucket (lave trouvee en minant, eau, Crucible) des que le fer des deux
-- premieres tortues n'en souffre pas.
function K.fabriquerSeau()
  if not K.nouveau() or not atelierActif() then return end
  local stock = contenuDepot()
  local seaux = (stock[K.SEAU] or 0) + (stock[K.SEAU_EAU] or 0) + (stock["minecraft:lava_bucket"] or 0)
  if seaux > 0 then return end
  local u, garde = lireUsine(), 0
  for _, r in ipairs({ "bucheronne", "fermiere" }) do
    if not (u.roles and u.roles[r]) then garde = garde + K.FER_PAR_TORTUE end
  end
  if (stock[K.FER] or 0) < 3 + garde then return end
  local F = K.FER
  if K.faire({ [1] = F, [3] = F, [6] = F }, 1, "Bucket") then K.jalon("Bucket fabrique") end
  deposer()
end

-- Floppy Disk : 1 Paper + 1 Redstone (la teinture est facultative, lu dans
-- CC:Tweaked 1.122.0). Paper : 3 Sugar Cane -> 3 Paper.
function K.fabriquerDisquette()
  if not avoir(K.PAPIER, 1) then
    local ok, err = K.faire({ [1] = K.CANNE, [2] = K.CANNE, [3] = K.CANNE }, 1, "x 3 papier")
    if not ok then return false, err end
  end
  local ok, err = K.faire({ [1] = K.PAPIER, [2] = K.REDSTONE }, 1, "Floppy Disk")
  if ok then K.jalon("Floppy Disk fabrique") end
  return ok, err
end

-- ------------------------- ordre des etapes ----------------------------
K.ETAPES = {
  { "machines", function() return not K.MACHINES or (K.machinesFaites() and K.chambreFaite() and not K.solaireVoulu()) end },
  { "Drawers", function() return not K.STOCK or etat.surface.drawers == "fini" end },
  { "GPS", function() return not K.GPS or K.gpsFini() end },
  { "Geo Scanner", function() return not K.GEO_FABRIQUER or etat.scannerFait == true end },
}

-- Vrai si `nom` doit attendre une etape precedente. Une etape en retard retient
-- les suivantes pendant K.PATIENCE passages, pas plus : une matiere introuvable
-- ne bloque jamais la base.
function K.attendreTour(nom)
  if not K.nouveau() or etat.gardienne then return false end
  local u = lireUsine()
  if not (u.roles and u.roles.bucheronne and u.roles.fermiere) then return true end
  local p = etat.surface.patience or {}
  for _, e in ipairs(K.ETAPES) do
    if e[1] == nom then return false end
    if not e[2]() and (p[e[1]] or 0) < K.PATIENCE then return true, e[1] end
  end
  return false
end

-- Un passage de plus pour l'etape en cours (la premiere qui retient les autres).
function K.compterPatience()
  if not K.nouveau() or etat.gardienne then return end
  local attend, etape = K.attendreTour("fin")
  if not (attend and etape) then return end
  local s = etat.surface
  s.patience = s.patience or {}
  s.patience[etape] = (s.patience[etape] or 0) + 1
  if s.patience[etape] == 1 then journal("Etape en cours : " .. etape) end
  if s.patience[etape] == K.PATIENCE then
    journal(("Etape « %s » toujours pas finie : je commence la suivante en attendant"):format(etape))
  end
  sauver()
end

-- Le Geo Scanner est-il a faire maintenant ? (sa redstone est alors reservee)
function K.scannerVoulu()
  if not K.GEO_FABRIQUER or etat.scannerFait then return false end
  if etat.gardienne then return true end
  return K.nouveau() and not K.attendreTour("Geo Scanner")
end

-- Le Crucible sert a l'Obsidian des Ender Chests : juste avant la mineuse. Il
-- fond pendant qu'elle fait autre chose, et ne retient rien.
-- La gardienne le termine aussi (demande de Frank, 27 dec.) : l'installation a
-- lave doit exister, et de l'Obsidian d'avance attend les colonies.
function K.creusetVoulu()
  return K.nouveau() and not K.attendreTour("mineuse")
end

-- Premiere matiere qui manque pour les etapes 2 a 4, dans l'ordre. Renvoie le
-- reseau ou la chercher et son nom, ou nil. `n` compte le depot et l'inventaire.
function K.premierBesoin(n, cuire)
  if not K.nouveau() or etat.gardienne then return nil end
  local u = lireUsine()
  local function ne(r) return u.roles and u.roles[r] and true or false end
  local function un(...)
    local t = 0
    for _, nom in ipairs({ ... }) do t = t + n(estNom(nom)) end
    return t
  end
  local a = {
    redstone = un(K.REDSTONE) + 9 * un(K.BLOC_REDSTONE),
    diamants = un(K.DIAMANT) + 3 * un(K.PIOCHE),
    fer = un(K.FER, "minecraft:raw_iron", "mekanism:dust_iron") + cuire("minecraft:raw_iron"),
    cuivre = un(K.LINGOT_CUIVRE, "minecraft:raw_copper", "mekanism:dust_copper") + cuire("minecraft:raw_copper"),
    osmium = un(K.LINGOT_OSMIUM, "mekanism:raw_osmium", "mekanism:dust_osmium") + cuire("mekanism:raw_osmium"),
  }
  local fond, haut = "profond", "haut"
  local plan = {
    { centralFini(), { "redstone", 4, fond } },
    { ne("bucheronne"), { "redstone", 1, fond }, { "diamants", 3, fond }, { "fer", K.FER_PAR_TORTUE, haut } },
    { ne("fermiere"), { "redstone", 1, fond }, { "diamants", 3, fond }, { "fer", K.FER_PAR_TORTUE, haut } },
    { not (K.MACHINES and K.CUIVRE_GEN) or K.machinesFaites(), { "redstone", 11 + K.RESERVE_REDSTONE, fond },
      { "fer", 4, haut }, { "cuivre", 7, haut }, { "osmium", 1, haut } },
  }
  local cumul = {}
  for _, e in ipairs(plan) do
    if not e[1] then
      for i = 2, #e do
        local nom, k, reseau = e[i][1], e[i][2], e[i][3]
        cumul[nom] = (cumul[nom] or 0) + k
        if a[nom] < cumul[nom] then return reseau, nom end
      end
    end
  end
  return nil
end

-- La surface est-elle finie ? Sinon elle attend a la base (cuisson, cannes).
function K.surfaceFaite()
  local s = etat.surface
  if s.fini then return true end
  local pieds = #K.lireCannes().pieds
  local fait = s.arbres and (etat.fours or 0) > 0 and (etat.poubelle or s.sansPoubelle)
    and not etat.cuisson and (pieds > 0 or s.cannesEssai or not K.CANNES)
  -- colonie : le temps que les arbres poussent et que le Crusher fasse le premier sable
  if fait and K.broyeurVoulu() then
    local st = stockSable()
    fait = st ~= nil and st.sable + st.verre >= K.sableMin()
  end
  if not fait and (s.tours or 0) < (K.colonie() and K.COLONIE_TOURS or K.SURFACE_TOURS) then return false end
  s.fini = true
  K.noterSurface()
  K.jalon("Surface terminee, premiere descente")
  return true
end

-- ------------------------- coffre double -> Drawers ---------------------
-- Le depot du depart est un coffre double. Une fois les machines en marche, elle
-- fabrique un Storage Controller, un Linking Tool et assez de Drawers 2x2, puis :
--   « tampon » : deux coffres de bois devant la base, en (0,0,1) et (0,0,2)
--   « vider »  : tout le depot passe dans ces coffres
--   « echange »: le coffre vide est casse, le Controller prend sa place
--   « moitie » : l'autre moitie du coffre double est retiree
--   « relier » : Drawers poses et relies (K.stockage)
--   « remplir »: tout revient dans le Controller ; « demonter » : coffres repris
-- Chaque etape est notee : un arret reprend la ou elle en etait, et a tout moment
-- chaque objet est dans un coffre ou sur la tortue.
K.DRAWERS_GARDES = { ["minecraft:crafting_table"] = true, ["computercraft:wireless_modem_normal"] = true,
  ["computercraft:wireless_modem_advanced"] = true, ["advancedperipherals:chunk_controller"] = true }

function K.drawersEnCours()
  local p = etat.surface and etat.surface.drawers
  return p ~= nil and p ~= "fini" and p or nil
end

function K.phaseDrawers(p)
  etat.surface.drawers = p
  K.noterSurface()
end

-- Buches a garder pour cette etape, en plus de la reserve (K.buchesPourDrawers).
-- Avant la bucheronne, toutes : les 5 arbres du site ne repoussent pas, et le
-- charbon du kit suffit.
function K.buchesNouveau()
  if not K.nouveau() or etat.gardienne or not K.STOCK or etat.surface.drawers then return 0 end
  local u = lireUsine()
  if not (u.roles and u.roles.bucheronne) then return 48 end
  return etat.surface.buches or K.STOCK_BUCHES
end

-- Fabrique ce qu'il faut. true, ou false et la raison.
function K.preparerDrawers()
  local s = etat.surface
  local stock = contenuDepot()
  local cases, drawers = 0, 0
  for nom, k in pairs(stock) do
    cases = cases + math.ceil(k / 512)
    if K.estDrawer(nom) and nom:match("_4$") then drawers = drawers + k end
  end
  local outil = (stock[K.LINKING_TOOL] or 0) > 0
  local voulus = math.min(#K.STOCK_X * K.STOCK_COUCHES, math.ceil((cases + K.DRAWERS_MARGE) / 4))
  s.buches = K.STOCK_BUCHES
  if drawers < voulus + (outil and 0 or 1) then
    local ok, raison = K.fabriquerDrawers()
    deposer()
    if not ok then return false, raison end
    return false, ("%d Drawers faits, il en faut %d"):format(drawers + 4, voulus)
  end
  if not outil then
    local ok, raison = K.fabriquerLinkingTool(0, 0)
    deposer()
    if not ok then return false, raison end
    stock = contenuDepot()
  end
  if (stock[K.STORAGE_CONTROLLER] or 0) == 0 then
    s.buches = 0
    local ok, raison = K.colonieControleur(function(nom) return stock[nom] or 0 end, stock)
    deposer()
    if not ok then return false, raison end
    stock = contenuDepot()
  end
  local bois = 2 - (stock[K.COFFRE] or 0)
  if bois > 0 then
    s.buches = 4
    local planches, buche, nb = choisirBois(stock, 8 * bois)
    if not planches then return false, "il me manque des buches pour les deux coffres du passage" end
    local ok, err = true, nil
    if buche then ok, err = K.faire({ [1] = buche }, nb, "lot(s) de planches") end
    if ok then
      local g = {}
      for _, c in ipairs(K.GRILLE_FOUR) do g[c] = planches end
      ok, err = K.faire(g, bois, "coffre(s)")
    end
    deposer()
    if not ok then return false, err end
  end
  etat.colonieBuches = nil
  return true
end

-- Vide le coffre du cote `de` dans celui du cote `vers` (directions 0 a 3), sans
-- bouger ; elle garde ses outils et ce qui servira a la pose. true si `de` est vide.
function K.transvaser(de, vers)
  local function vide()
    orienter(de)
    local ok, l = pcall(peripheral.call, "front", "list")
    return ok and type(l) == "table" and next(l) == nil
  end
  local function garde(nom)
    return K.DRAWERS_GARDES[nom] or nom == K.STORAGE_CONTROLLER or nom == K.LINKING_TOOL or K.estDrawer(nom)
  end
  for _ = 1, 60 do
    local fini = vide()
    if not fini then
      while slotsLibres() > 0 and turtle.suck() do end
    end
    orienter(vers)
    local bouge = false
    for slot = 1, 16 do
      local d = turtle.getItemDetail(slot)
      if d and not garde(d.name) then
        turtle.select(slot)
        if turtle.drop() then bouge = true end
      end
    end
    turtle.select(1)
    if fini then return true end
    if not bouge then return vide() end
  end
  return vide()
end

function K.passerAuxDrawers()
  if not (K.nouveau() and K.STOCK) then return end
  local s = etat.surface
  if s.drawers == "fini" then return end
  if not s.drawers then
    if K.depotControleur() then return K.phaseDrawers("fini") end     -- deja un Controller
    if not atelierActif() or etat.cuisson and etat.mode ~= "retour" then return end
    local libres = K.libresDepot()
    if not libres or (K.attendreTour("Drawers") and libres > 6) then return end
    local u = lireUsine()
    if not (u.roles and u.roles.bucheronne) then return end
    local ok, raison = K.preparerDrawers()
    if not ok then return K.direSurface("Drawers", raison) end
    K.direSurface("Drawers", nil)
    if not (avoir(K.STORAGE_CONTROLLER, 1) and avoir(K.LINKING_TOOL, 1) and avoir(K.COFFRE, 2)) then return end
    K.drawersDuDepot(64)
    if not K.drawerSurMoi() then return end
    journal("Drawers : le coffre double laisse sa place au Storage Controller")
    K.phaseDrawers("tampon")
  end

  if s.drawers == "tampon" then
    sortieAtelier()
    local ok, err = allerAxe("x", -1)
    for _, z in ipairs({ 1, 2 }) do
      if ok then ok, err = allerAxe("z", z) end
      if ok then
        orienter(1)
        local vu, b = turtle.inspect()
        if not (vu and b.name == K.COFFRE) then
          if vu and not estLiquide(b.name) then turtle.dig() end
          local slot = trouverItem(K.COFFRE)
          if slot then turtle.select(slot) end
          ok = slot ~= nil and turtle.place()
          turtle.select(1)
          if not ok then err = "pose du coffre de passage refusee" end
        end
      end
    end
    if not finSortie(ok, err) then return end
    K.phaseDrawers("vider")
  end

  if s.drawers == "vider" then
    for _ = 1, 20 do
      if K.transvaser(2, 0) then break end
      K.direSurface("Drawers", "les coffres de passage sont pleins, je recommence")
      sleep(60)
    end
    orienter(2)
    local ok, l = pcall(peripheral.call, "front", "list")
    if not (ok and next(l) == nil) then
      -- jamais vu (54 cases de chaque cote) : on remet tout, elle reessaiera
      journal("Drawers : le depot ne tient pas dans les coffres de passage, je remets tout en place")
      K.transvaser(0, 2)
      K.phaseDrawers("demonter")
      s.recommencer = true
    else
      K.phaseDrawers("echange")
    end
  end

  if s.drawers == "echange" then
    orienter(2)
    while not K.depotControleur() do
      local vu, b = turtle.inspect()
      if vu and not estLiquide(b.name) then turtle.dig() end
      local slot = trouverItem(K.STORAGE_CONTROLLER)
      if slot then
        turtle.select(slot)
        turtle.place()
        turtle.select(1)
      end
      if not K.depotControleur() then
        journal("Drawers : le Storage Controller ne se pose pas derriere moi, je reessaie")
        sleep(30)
      end
    end
    etat.stock = { n = 0 }
    K.jalon("Storage Controller pose au depot")
    K.phaseDrawers("moitie")
  end

  if s.drawers == "moitie" then
    sortieAtelier()
    local ok, err = allerAtelier(1)
    if ok then ok, err = allerAxe("z", -1) end
    for _, x in ipairs({ -1, 1 }) do
      if ok then ok, err = allerAxe("x", x) end
      local vu, b = turtle.inspectDown()
      if ok and vu and b.name == K.COFFRE then turtle.digDown() end
    end
    if not finSortie(ok, err) then return end
    K.phaseDrawers("relier")
  end

  if s.drawers == "relier" then
    for i = 1, 10 do
      K.stockage()
      local _, taille = K.libresDepot()
      if (taille or 0) > 0 then break end
      if i > 1 then sleep(60) end
    end
    K.phaseDrawers("remplir")
  end

  if s.drawers == "remplir" then
    local tours = 0
    while true do
      orienter(0)
      local pris = false
      while slotsLibres() > 3 and turtle.suck() do pris = true end
      deposer()
      orienter(0)
      local ok, l = pcall(peripheral.call, "front", "list")
      if ok and type(l) == "table" and next(l) == nil or not inventaire("front") then break end
      if not pris or slotsLibres() <= 3 then
        -- plus de case : d'autres Drawers (les buches sont deja revenues)
        tours = tours + 1
        if tours == 1 then journal("Drawers : pas assez de cases, il me faut d'autres Drawers") end
        K.stockage()
        deposer()
        if slotsLibres() <= 3 then sleep(math.min(600, 60 * tours)) end
      end
    end
    K.phaseDrawers("demonter")
  end

  if s.drawers == "demonter" then
    sortieAtelier()
    orienter(0)
    local function retirer()
      local vu, b = turtle.inspect()
      if vu and b.name == K.COFFRE then turtle.dig() end
    end
    retirer()
    local ok, err = allerAxe("z", 1)
    if ok then orienter(0); retirer() end
    if not finSortie(ok, err) then return end
    if s.recommencer then
      s.recommencer = nil
      K.phaseDrawers(nil)
    else
      K.phaseDrawers("fini")
      journal("Drawers en place : le depot est un Storage Controller")
      K.jalon("Depot passe aux Drawers")
    end
    deposer()
  end
end

-- ---------------------------------------------------------------------
-- Chunk Loader (mod ChickenChunks) : remplace le /forceload de la base.
-- Pose par la tortue, il charge aussitot 3 x 3 chunks, donc au moins 16
-- blocs de chaque cote : en (6, -1, -7), sous terre, il couvre la base
-- (x >= -9, z <= 5) et le bois de la bucheronne (x <= 22, z >= -20).
-- ---------------------------------------------------------------------
function K.poserChargeur()
  if etat.chargeur or not etat.base or etat.nomade then return end
  if not avoir(K.CHARGEUR, 1) then return end
  sortieAtelier()
  local ok, err = true, nil
  if etat.x == 0 and etat.z == 0 then ok, err = allerAtelier(1) end
  if ok then ok, err = allerAxe("y", 1) end
  -- en passant derriere la base avant de filer a droite (la ferme est plus loin)
  if ok then ok, err = allerAxe("z", K.Z_BERCEAU) end
  if ok then ok, err = allerAxe("x", K.CHARGEUR_X) end
  if ok then ok, err = allerAxe("z", K.CHARGEUR_Z) end
  if ok then ok, err = allerAxe("y", 0) end
  if ok then ok, err = poserDessous(K.CHARGEUR) end
  if ok then
    etat.chargeur = true
    sauver()
    journal(("Chunk Loader pose en x=%d z=%d : la base reste chargee sans toi"):format(K.CHARGEUR_X, K.CHARGEUR_Z))
    K.jalon("Chunk Loader pose")
    ok, err = allerAxe("y", 1)
  end
  finSortie(ok, err)
end

-- ---------------------------------------------------------------------
-- Colonie (`pionniere colonie`) : le depart de `pionniere base`, sur n'importe
-- quel terrain en terre a peu pres plat (plan de Frank, 27 dec.). Le site n'a
-- besoin ni d'arbres, ni de rive, ni de plage, le kit apporte de quoi les faire :
--   64 Oak Sapling  : elle plante les 12 emplacements de la bucheronne, attend et
--                     coupe ses premieres buches (K.arbresColonie)
--   2 Water Bucket  : bassin de 3 cases, source d'eau infinie, les Sugar Cane
--                     autour (K.creuserBassin)
--   1 Crusher, 1 Solar Generator, 1 Basic Universal Cable :
--                     Cobblestone -> Gravel -> Sand (K.broyeur)
--   4 Chests        : elle pose elle-meme les coffres de la base (K.poserBase)
-- Tout est note dans etat.surface (fichier « depart ») :
--   colonie = true ; plants = { {x, z} } ; buches = coupees ; prochainArbres (s)
--   bassinEssai, bassin = { x, y, z } (milieu, y = niveau de l'eau)
--   broyeur = { broyeur, cable, solaire = poses, lot = { nom, n }, prochaine (s) }
--
-- Lu dans le jar Mekanism 10.7.20.86 : 1 Cobblestone -> 1 Gravel -> 1 Sand ; le
-- Crusher a les memes methodes que l'Enrichment Chamber (getInput, getOutput).
-- Une operation = 200 ticks a 50 J/t, ce que donne un Solar Generator en plein jour.
-- ---------------------------------------------------------------------
K.POUSSE = "minecraft:oak_sapling"
K.GRAVIER = "minecraft:gravel"
K.BROYEUR = "mekanism:crusher"
K.BROYEUR_X, K.BROYEUR_Z = -2, 4  -- son Solar Generator est en x + 1, y = 0
K.BROYEUR_LOT = 32
K.PLANTS_X = { 8, 12, 16, 20 }    -- les emplacements de bucheronne.lua (X0, Z0, ECART)
K.PLANTS_Z = { -10, -14, -18 }
K.PLANTS_VOIE = 6                 -- allee libre entre la base et le bois
K.PLANTS_COLLINE = 6              -- hauteur degagee au plus autour d'une pousse
K.PLANTS_ATTENTE = 900            -- s avant la premiere visite, puis entre deux :
K.PLANTS_VISITE = 600             -- une pousse met environ 16 min
K.COLONIE_TOURS = 240             -- passages au plus avant la premiere descente
K.SOLS = { ["minecraft:dirt"] = true, ["minecraft:grass_block"] = true, ["minecraft:podzol"] = true,
  ["minecraft:coarse_dirt"] = true, ["minecraft:rooted_dirt"] = true, ["minecraft:mycelium"] = true }
-- milieux possibles du bassin (5 x 3 cases) : a droite devant la base, sous le
-- Chunk Loader, puis plus loin (x = 6 a 10, z = 4 a 8 : l'arbre a vers de la bucheronne)
K.BASSINS = { { 14, 4 }, { 18, 4 }, { 14, 7 }, { 18, 7 }, { 10, 11 }, { 15, 11 },
  { 3, 11 }, { -4, 11 }, { -10, 11 }, { -16, 6 }, { -16, 1 }, { -16, -5 }, { -10, -13 }, { -5, -13 } }

function K.colonie() return K.nouveau() and etat.surface.colonie == true end

-- Un bloc que la nature a mis la et qui gene (ni air, ni plante, ni feuille, ni tronc).
function K.butte(sens)
  local vu, b = K.INSPECTER[sens]()
  return vu and not estLiquide(b.name) and not estPlante(b) and not b.name:find("leaves", 1, true)
    and not estBuche(b.name)
end

-- Fait du bloc sous la tortue un sol pour une plante : terre, ou Dirt a la place.
function K.faireSol()
  local vu, b = turtle.inspectDown()
  if vu and K.SOLS[b.name] then return true end
  if not trouverItem(K.TERRE) then return false, "plus de Dirt pour le sol" end
  return poserDessous(K.TERRE)
end

-- ------------------------- coffres de la base --------------------------
-- La tortue est au centre de la future base, face a son avant, le kit sur elle :
-- coffre double derriere, coffre a cuire a droite, coffre carburant au-dessus.
-- Reprise possible a tout moment (etat.poseBase).
function K.poserBase()
  local function coffre(sens, poser)
    local vu, b = K.INSPECTER[sens]()
    if vu and b.name == K.COFFRE then return true end
    if vu and not estLiquide(b.name) and not K.CREUSER[sens]() then return false, "impossible de creuser " .. b.name end
    local slot = trouverItem(K.COFFRE)
    if not slot then return false, "il me faut 4 Chests sur moi" end
    turtle.select(slot)
    local pose, raison = poser()
    turtle.select(1)
    if not pose then return false, "Chest refuse : " .. tostring(raison) end
    return true
  end
  etat.sansBase = true              -- rien a proteger encore
  sauver()
  local ok, err = true, nil
  local vu, b
  if etat.x == 0 then orienter(1); vu, b = turtle.inspect() end
  if not (vu and b.name == K.COFFRE) then       -- le coffre a cuire vient en dernier : il barre la route
    ok, err = allerAxe("x", 0)
    if ok then orienter(2); ok, err = coffre("avant", turtle.place) end
    if ok then ok, err = allerAxe("x", 1) end
    if ok then orienter(2); ok, err = coffre("avant", turtle.place) end   -- meme face : coffre double
    if ok then ok, err = allerAxe("x", 0) end
    if ok then orienter(1); ok, err = coffre("avant", turtle.place) end
  end
  if ok then ok, err = coffre("haut", turtle.placeUp) end
  if not ok then
    print("Coffres de la base : " .. tostring(err))
    print("Corrige, puis tape 'pionniere reprendre'.")
    return false
  end
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d then
      turtle.select(slot)
      if estCombustible(d.name) then turtle.dropUp() end
      if turtle.getItemCount(slot) > 0 then orienter(2); turtle.drop() end
    end
  end
  turtle.select(1)
  etat.sansBase, etat.poseBase = nil, nil
  sauver()
  journal("Coffres de la base poses, kit range")
  K.jalon("Coffres de la base poses")
  return true
end

-- ------------------------- premiers arbres -----------------------------
-- Jusqu'a (x, 1, z + 1), par l'allee x = K.PLANTS_VOIE puis entre deux rangs :
-- jamais a travers un arbre plante.
function K.versPlant(x, z)
  local ok, err = allerAxe("y", K.HAUT)
  if ok and etat.z ~= z then
    ok, err = allerAxe("x", K.PLANTS_VOIE)
    if ok then ok, err = allerAxe("z", z) end
  end
  if ok then ok, err = allerAxe("x", x) end
  return ok, err
end

-- En (x, 1, z), dans la colonne d'un arbre : le coupe, revient en y = 1. Monte au
-- moins jusqu'a `mini` (coupe interrompue : le bas du tronc n'est plus la).
function K.couperColonne(mini)
  local function tronc(sens)
    local vu, b = K.INSPECTER[sens]()
    return vu and estBuche(b.name)
  end
  if tronc("bas") then turtle.digDown() end
  local ok, err = true, nil
  while ok and (tronc("haut") or etat.y < (mini or 0)) do ok, err = monter() end
  if ok then ok, err = allerAxe("y", K.HAUT) end
  return ok, err
end

-- En (x, 1, z) : sol, puis pousse en y = 0.
function K.planterIci()
  local vu, b = turtle.inspectDown()
  if vu and b.name == K.POUSSE then return true end
  local ok, err = allerAxe("y", 0)
  if ok then ok, err = K.faireSol() end
  local ok2, err2 = allerAxe("y", K.HAUT)
  if not ok2 then return false, err2 end
  if not ok then return false, err end
  local slot = trouverItem(K.POUSSE)
  if not slot then return false, "plus d'Oak Sapling" end
  turtle.select(slot)
  local pose, raison = turtle.placeDown()
  turtle.select(1)
  return pose, raison
end

-- Emplacement (x, z) neuf : 3 x 3 libre autour de la pousse (une butte est creusee
-- couche par couche), l'arbre naturel qui serait la est coupe.
function K.preparerPlant(x, z)
  local ok, err = K.versPlant(x, z + 1)
  local y = K.HAUT
  while ok and y <= K.PLANTS_COLLINE do
    ok, err = allerAxe("y", y)
    local creuse = false
    for _, c in ipairs({ { 1, 1 }, { 1, 0 }, { 1, -1 }, { 0, -1 }, { -1, -1 }, { -1, 0 }, { -1, 1 }, { 0, 1 }, { 0, 0 } }) do
      for _, axe in ipairs({ "x", "z" }) do
        local cible = axe == "x" and x + c[1] or z + c[2]
        if ok and etat[axe] ~= cible then
          if axe == "x" then orienter(cible > etat.x and 1 or 3) else orienter(cible > etat.z and 0 or 2) end
          if K.butte("avant") then creuse = true end
          ok, err = allerAxe(axe, cible)
        end
      end
      if ok and K.butte("haut") then creuse = true end
    end
    if not creuse then break end
    y = y + 1
  end
  if ok then ok, err = allerAxe("y", K.HAUT) end
  if ok then ok, err = K.couperColonne() end
  if ok then ok, err = K.planterIci() end
  return ok, err
end

-- Premieres buches d'une colonie. Une sortie par appel, espacees : la premiere
-- plante, les suivantes coupent ce qui a pousse et replantent. Renvoie false s'il
-- n'y a rien a planter (elle fera alors le tour des arbres du site).
function K.arbresColonie()
  local s = etat.surface
  local estPousse = estNom(K.POUSSE)
  s.plants = s.plants or {}
  local neuf = not s.plantes
  if neuf and #s.plants == 0 and K.stockDe(estPousse) == 0 then return false end
  if K.secondes() < (s.prochainArbres or 0) then return true end
  if neuf and not s.terre then
    K.chercherTerre(K.TERRE_VOULUE)          -- sol des pousses et du bassin, bucheronne, argile
    s.terre = true
    K.noterSurface()
  end
  if slotsLibres() < 5 then K.direSurface("Arbres", "inventaire trop plein pour sortir"); return true end
  refaireLePleinBase(0, K.ARBRES_CARBURANT)
  if not carburantIllimite() and turtle.getFuelLevel() < K.ARBRES_DEPART_MIN then
    K.direSurface("Arbres", ("carburant trop bas pour sortir (%d / %d)"):format(turtle.getFuelLevel(), K.ARBRES_DEPART_MIN))
    return true
  end
  avoir(K.POUSSE, #K.PLANTS_X * #K.PLANTS_Z)
  avoir(K.TERRE, 16)
  K.direSurface("Arbres", nil)
  etat.modeAvantSable = etat.mode
  etat.mode = "sable"                          -- reprise apres un arret : finSable
  sauver()
  local function rentrer()
    return slotsLibres() < 2 or not carburantIllimite()
      and turtle.getFuelLevel() < math.abs(etat.x) + math.abs(etat.z) + 150 + MARGE_CARBURANT
  end
  local ok, err = allerAxe("z", 1)
  if ok then ok, err = allerAxe("y", K.HAUT) end
  local coupes, buches, complet = 0, 0, true
  if neuf then
    local faits = {}
    for _, p in ipairs(s.plants) do faits[p.x .. "," .. p.z] = true end
    for j, z in ipairs(K.PLANTS_Z) do
      for i = 1, #K.PLANTS_X do
        local x = K.PLANTS_X[j % 2 == 1 and i or #K.PLANTS_X + 1 - i]
        if ok and rentrer() then complet = false; break end
        if ok and not faits[x .. "," .. z] and trouverItem(K.POUSSE) then
          local pose, raison = K.preparerPlant(x, z)
          if pose then
            s.plants[#s.plants + 1] = { x = x, z = z }
            K.noterSurface()
            K.jalon("Premiere Oak Sapling plantee")
          else
            journal(("Oak Sapling pas plantee en x=%d z=%d : %s"):format(x, z, tostring(raison)))
          end
          ok, err = K.versPlant(x, z + 1)
        end
      end
      if not complet then break end
    end
  else
    for _, p in ipairs(s.plants) do
      if not ok or rentrer() or (s.buches or 0) + buches >= K.ARBRES_BUCHES then break end
      ok, err = K.versPlant(p.x, p.z + 1)
      if ok then
        orienter(2)
        local vu, b = turtle.inspect()
        if p.coupe or vu and estBuche(b.name) then
          local avant, mini = compterInventaire(estBuche), p.coupe and 6 or nil
          p.coupe = true
          K.noterSurface()
          ok, err = allerAxe("z", p.z)
          if ok then ok, err = K.couperColonne(mini) end
          if ok then
            local pose, raison = K.planterIci()
            if not pose then journal("Oak Sapling pas replantee : " .. tostring(raison)) end
            p.coupe = nil
            coupes, buches = coupes + 1, buches + compterInventaire(estBuche) - avant
            K.jalon("Premier arbre coupe")
          end
        end
      end
    end
  end
  local rangee = false
  for _, z in ipairs(K.PLANTS_Z) do if etat.z == z then rangee = true end end
  if not rangee then                           -- par l'allee, sans abimer les arbres
    local ok2 = allerAxe("y", K.HAUT) and allerAxe("x", K.PLANTS_VOIE)
    if ok2 then allerAxe("z", 1) end
  end
  s.buches = (s.buches or 0) + buches
  if neuf then
    s.plantes = complet and #s.plants > 0 or nil
    journal(("Oak Sapling : %d plantee(s) dans le futur bois"):format(#s.plants))
    s.prochainArbres = K.secondes() + (s.plantes and K.PLANTS_ATTENTE or complet and K.PLANTS_VISITE or 0)
  else
    journal(("Arbres plantes : %d coupe(s), %d buches (%d / %d)"):format(coupes, buches, s.buches, K.ARBRES_BUCHES))
    s.prochainArbres = K.secondes() + K.PLANTS_VISITE
  end
  K.noterSurface()
  finSable(ok, err)
  -- le stock compte aussi : buches rapportees par une sortie interrompue
  s.buches = math.max(s.buches, K.stockDe(estBuche))
  if s.buches >= K.ARBRES_BUCHES then
    s.arbres = true
    K.jalon("Premieres buches de la colonie", s.buches .. " buches")
  end
  K.noterSurface()
  return true
end

-- ------------------------- bassin et Sugar Cane ------------------------
-- Trois cases d'eau en ligne : une source a chaque bout, celle du milieu se
-- refait toute seule. Les cannes sont sur les 8 cases qui les touchent.
function K.presDuBassin(x, z)
  local b = etat.surface and (etat.surface.bassin or etat.surface.bassinEssai)
  return b ~= nil and math.abs(x - b.x) <= 3 and math.abs(z - b.z) <= 2
end

-- Le terrain y est-il plat a un bloc pres ? Renvoie la hauteur du sol, ou nil.
function K.jugerBassin(x, z)
  local h
  for _, c in ipairs({ { 0, 0 }, { -2, -1 }, { 2, -1 }, { 2, 1 }, { -2, 1 } }) do
    if K.surEnclos(x + c[1], z + c[2]) then return nil end
    local ok, err = K.canneVers(x + c[1], z + c[2])
    if not ok then return nil, err end
    local nom = K.canneSol()
    if not nom or estLiquide(nom) or estBuche(nom) or nom:find("lava", 1, true) then return nil end
    h = h or etat.y - 1
    if math.abs(etat.y - 1 - h) > 1 or h < -5 or h > 2 then return nil end
  end
  return h
end

function K.creuserBassin()
  local s = etat.surface
  local e = s.bassinEssai
  if not e then
    s.iBassin = s.iBassin or 1
    while not e do
      local c = K.BASSINS[s.iBassin]
      if not c then s.iBassin = nil; return false, "pas de place a plat pour le bassin" end
      if not K.canneCarburant(200) then return false, "carburant trop bas pour le bassin" end
      local h, err = K.jugerBassin(c[1], c[2])
      if err then return false, err end
      if h then e = { x = c[1], y = h, z = c[2] } else s.iBassin = s.iBassin + 1 end
    end
    s.bassinEssai = e
    K.noterSurface()
  end
  local ok, err = K.canneVers(e.x - 2, e.z - 1)
  if ok then ok, err = allerAxe("y", e.y + 1) end
  -- 5 x 3 cases a plat, en terre
  for dz = -1, 1 do
    for i = -2, 2 do
      if ok then ok, err = allerAxe("z", e.z + dz) end
      if ok then ok, err = allerAxe("x", e.x + (dz == 0 and -i or i)) end
      if ok then
        local vu, b = turtle.inspectDown()
        if not (vu and estLiquide(b.name)) then ok, err = K.faireSol() end
      end
    end
  end
  for _, dx in ipairs({ -1, 1, 0 }) do           -- le milieu en dernier : les deux sources y coulent
    if ok then ok, err = allerAxe("z", e.z) end
    if ok then ok, err = allerAxe("x", e.x + dx) end
    local vu, b = turtle.inspectDown()
    if ok and not (vu and estLiquide(b.name)) then
      ok, err = allerAxe("y", e.y)
      if ok and not turtle.detectDown() then ok, err = poserDessous(K.TERRE) end
      if ok then ok, err = allerAxe("y", e.y + 1) end
      if ok and dx ~= 0 then
        local slot = trouverItem(K.SEAU_EAU)
        if not slot then ok, err = false, "il me manque un Water Bucket"
        else
          turtle.select(slot)
          local verse, raison = turtle.placeDown()
          turtle.select(1)
          if not verse then ok, err = false, "eau refusee : " .. tostring(raison) end
        end
      end
    end
  end
  if not ok then return false, err end
  s.bassin, s.bassinEssai, s.iBassin = e, nil, nil
  K.noterSurface()
  journal(("Bassin d'eau infinie en x=%d z=%d"):format(e.x, e.z))
  K.jalon("Bassin d'eau infinie creuse")
  return true
end

-- Plante les cannes qu'elle porte aux places libres du bassin.
function K.cannesBassin(d)
  local e = etat.surface.bassin
  d.eau = { x = e.x, y = e.y, z = e.z }           -- K.creusetEau y remplit son seau
  K.ecrireCannes(d)
  for _, c in ipairs({ { -1, -1 }, { 0, -1 }, { 1, -1 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { 2, 0 }, { -2, 0 } }) do
    if #d.pieds >= K.cannePieds() or not trouverItem(K.CANNE) then break end
    local x, z, pris = e.x + c[1], e.z + c[2], false
    for _, p in ipairs(d.pieds) do if p.x == x and p.z == z then pris = true end end
    if not pris then
      local ok, err = K.canneVers(x, z)
      if ok then ok, err = allerAxe("y", e.y + 2) end
      if not ok then return false, err end
      turtle.select(trouverItem(K.CANNE))
      local pose, raison = turtle.placeDown()
      turtle.select(1)
      if pose then
        d.pieds[#d.pieds + 1] = { x = x, y = e.y + 1, z = z }
        K.ecrireCannes(d)
        journal(("Sugar Cane plantee en x=%d z=%d"):format(x, z))
        K.jalon("Premiere Sugar Cane plantee")
      else
        journal(("Sugar Cane refusee en x=%d z=%d : %s"):format(x, z, tostring(raison)))
      end
    end
  end
  return true
end

-- ------------------------- Crusher : du sable --------------------------
-- Le Crusher est-il la, avec son courant (pose, ou dans le kit) ? La base ne
-- cherche alors plus de sable autour d'elle.
function K.broyeurVoulu()
  if not K.colonie() then return false end
  local b = etat.surface.broyeur or {}
  if b.broyeur and b.cable and b.solaire then return true end
  local stock = contenuDepot()
  local function a(champ, nom) return b[champ] or (stock[nom] or 0) > 0 end
  return a("broyeur", K.BROYEUR) and a("cable", K.CABLE) and a("solaire", K.SOLAR) and true or false
end

function K.poserBroyeur(b)
  if not ((b.broyeur or avoir(K.BROYEUR, 1)) and (b.cable or avoir(K.CABLE, 1)) and (b.solaire or avoir(K.SOLAR, 1))) then
    return false, "je n'arrive pas a prendre le Crusher et son Solar Generator au depot"
  end
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.BROYEUR_Z) end
  if ok and not b.broyeur then
    ok, err = allerAxe("x", K.BROYEUR_X)
    if ok then ok, err = allerAxe("y", 0) end
    if ok then ok, err = poserDessous(K.BROYEUR) end
    if ok then b.broyeur = true; sauver(); ok, err = allerAxe("y", 1) end
  end
  if ok then ok, err = K.poserSolaire(b, K.BROYEUR_Z) end
  finSortie(ok, err)
  K.noterSurface()
  if ok then K.jalon("Crusher et son Solar Generator poses") end
  deposer()
  return ok, err
end

-- Un passage au Crusher : reprend ce qui est fini, relance. Un lot est fait en
-- deux fois, Cobblestone -> Gravel puis Gravel -> Sand.
function K.broyeur()
  if not K.colonie() or not atelierActif() or not K.broyeurVoulu() then return end
  local s = etat.surface
  s.broyeur = s.broyeur or {}
  local b = s.broyeur
  b.xs = K.BROYEUR_X + 1
  if K.secondes() < (b.prochaine or 0) then return end
  local function dire(raison)
    b.prochaine = K.secondes() + 120
    K.direSurface("Crusher", raison)
  end
  if not (b.broyeur and b.cable and b.solaire) then
    local ok, err = K.poserBroyeur(b)
    if not ok then return dire(tostring(err)) end
  end
  if slotsLibres() < 3 then return end
  local n
  if not b.lot then
    if (etat.fours or 0) == 0 then return end       -- la premiere cobblestone est pour les fours
    local st = stockSable()
    local total = st and st.sable + st.verre
    if not total or total >= K.sableMin() then return end
    n = math.min(K.BROYEUR_LOT, K.sableMax() - total)
    if K.stockDe(estNom(K.COBBLE)) < n + reserveCobble() then K.chercherCobble() end
    n = math.min(n, K.stockDe(estNom(K.COBBLE)) - reserveCobble())
    if n < 8 then return dire("j'attends de la Cobblestone") end
    avoir(K.COBBLE, n)
  end
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.BROYEUR_Z) end
  if ok then ok, err = allerAxe("x", K.BROYEUR_X) end
  if ok then ok, err = allerAxe("y", 0) end
  local function appel(...) return pcall(peripheral.call, "bottom", ...) end
  local function mode(m)
    local o, e = appel("setMode", "ITEM", "TOP", m)
    if not o then ok, err = false, "setMode refuse : " .. tostring(e) end
    return o
  end
  local function lancer(nom, q)
    if not mode("INPUT") then return end
    local avant = compterInventaire(estNom(nom))
    while q > 0 do
      local slot = trouverItem(nom)
      if not slot then break end
      turtle.select(slot)
      local k = math.min(q, turtle.getItemCount(slot))
      if not turtle.dropDown(k) then break end
      q = q - k
    end
    turtle.select(1)
    local mis = avant - compterInventaire(estNom(nom))
    if mis <= 0 then ok, err = false, "le Crusher refuse " .. nom; return end
    b.lot = { nom = nom, n = mis }
    b.prochaine = K.secondes() + 10 * mis + 5
    sauver()
    journal(("Crusher : %d x %s lances"):format(mis, nom))
  end
  if ok then
    local okp, entree = appel("getInput")
    local _, sortie = appel("getOutput")
    if not okp then ok, err = false, "pas de peripherique sous moi : " .. tostring(entree)
    elseif b.lot and K.compteMek(entree) > 0 then
      b.prochaine = K.secondes() + math.max(60, 10 * K.compteMek(entree))      -- la nuit, il s'arrete
    elseif b.lot then
      if K.compteMek(sortie) > 0 and mode("OUTPUT") then
        for _ = 1, 4 do if not turtle.suckDown() then break end end
      end
      if ok then
        local gravier = compterInventaire(estNom(K.GRAVIER))
        local fini = b.lot.nom == K.GRAVIER
        b.lot = nil
        if fini then
          journal(("Crusher : %d Sand"):format(compterInventaire(estSable)))
          K.jalon("Premier Sand du Crusher")
        elseif gravier > 0 then lancer(K.GRAVIER, gravier)
        else journal("Crusher : lot perdu, je recommence") end
      end
    elseif n then lancer(K.COBBLE, n) end
    if ok and K.verifierSolaire(b) then ok, err = K.degagerCiel(b, K.BROYEUR_Z) end
  end
  finSortie(ok, err)
  if ok then K.direSurface("Crusher", nil) else dire(tostring(err)) end
  K.noterSurface()
  deposer()
end

local function passageBase()
  calibrer()
  if K.nouveau() then
    if K.drawersEnCours() then K.passerAuxDrawers() end       -- arretee au milieu
    if not etat.surface.arbres and atelierActif() then K.recolterArbres() end
    K.compterPatience()
  end
  K.stockage()
  deposer()      -- d'abord : elle rentre pleine, et il faut des cases libres
  minerauxDuDepot()
  buchesDuDepot()
  K.bruleBatons()
  deposer()
  -- fours d'abord (ils cuisent pendant qu'elle est partie), sable ensuite
  if not atelierActif() then recolterSable() return end
  if not carburantIllimite() and turtle.getFuelLevel() < 100 then
    refaireLePleinInventaire(100)
    if turtle.getFuelLevel() < 100 then refaireLePleinBase(100) end
  end
  construireAtelier()
  poudreDeBlaze()
  quartzDeFragments()
  if tournee() then deposer() end
  K.fabriquerPoubelle()
  K.poserChargeur()
  K.broyeur()
  if CENTRAL and not centralFini() then
    local ok, raison, attendre = installerCentral()
    etat.centralAttendre = attendre
    if not ok and raison ~= etat.raisonCentral then
      journal("Central : " .. tostring(raison))
    end
    etat.raisonCentral = (not ok) and raison or nil
    sauver()
    if ok then deposer() end    -- vitres en trop, etc.
  end
  K.modemPionniere()
  if K.nouveau() and not carburantIllimite() and turtle.getFuelLevel() < K.ETAPES_CARBURANT then
    refaireLePleinBase(0, 2 * K.ETAPES_CARBURANT)
    -- plus de charbon : elle garde ses pas pour les fours, les etapes attendront
    if turtle.getFuelLevel() < K.ETAPES_CARBURANT then return end
  end
  K.fabriquerSeau()
  -- lave et Obsidian des Ender Chests : avec la mineuse, donc apres le scanner
  if K.creusetVoulu() then
    if atelierActif() then K.creusetShears(contenuDepot()) end
    K.creuset()
  end
  K.usineBase()
  if etat.enclosEssai then K.essaiEnclos() end         -- `pionniere enclos`
  if etat.laineEssai then K.coffresEnder(true) end     -- `pionniere laine`
  K.machines()
  K.solaire()
  K.laveGenerateur()
  K.laveGenerateur(true)
  K.infuseurService()
  K.chambreService()
  K.passerAuxDrawers()
  if not K.attendreTour("GPS") then K.modemEnder() end
  K.scannerGeo()
  K.kitColonie()
  if not K.attendreTour("GPS") then K.gps() end
  K.gpsVerifier()
  K.cannes()
  K.modemPionniere()          -- modem arrive au depot entre-temps
  recolterSable()
end

-- Avant de repartir en galeries : assez de carburant pour l'aller-retour
-- (`trajet` plus la marge) ET une vraie reserve pour miner (besoin =
-- trajet + K.RESERVE_MINAGE). Sinon elle attend a la base, sans rester
-- bloquee dans le plein : a chaque tour d'attente elle sert les fours et
-- l'atelier (passageBase, toutes les 5 attentes), ce qui fait aussi cuire le charbon de bois.
function K.pleinAvantDepart(besoin, trajet)
  if carburantIllimite() then return end
  besoin = math.min(besoin, turtle.getFuelLimit())
  local tours = 0
  while true do
    refaireLePleinBase(besoin, nil, true)
    -- la mineuse n'attend plus que son charbon : repartir le brulerait en trajets.
    -- Elle reste a la base le temps que le bois de la bucheronne cuise.
    local epargne = K.nouveau() and K.charbonAttendu and not etat.gardienne and tours < K.EPARGNE_TOURS
    if turtle.getFuelLevel() >= besoin and not epargne then return end
    tours = tours + 1
    local msg = epargne and "Mineuse : j'attends son charbon a la base, sans repartir" or ("Carburant %d : il m'en faut %d pour repartir (aller-retour %d + reserve de minage %d). J'attends le charbon de bois a la base%s")
      :format(turtle.getFuelLevel(), besoin, trajet, besoin - trajet,
        K.raisonAmorce and (" (" .. K.raisonAmorce .. ")") or "")
    if tours % 10 == 1 then journal(msg) else signaler(msg) end
    -- les fours (charbon de bois) : tous les 5 passages, et sans se mettre
    -- en panne en les servant (chaque tournee coute quelques pas)
    if tours % 5 == 0 and turtle.getFuelLevel() >= 100 then passageBase() end
    sleep(K.ATTENTE_CARBURANT)
  end
end

local function voyageALaBase()
  -- retient ce qu'elle faisait (minage, puits) pour le reprendre au retour
  if etat.mode ~= "retour" then etat.reprise = etat.mode end
  etat.mode = "retour"
  sauver()
  journal("Retour a la base")
  local ok, err = K.retourBase()
  if not ok then return false, err end
  passageBase()
  -- la mineuse nomade est nee : la pionniere reste a la base (gardienne)
  if K.releveFaite() then
    etat.gardienne = true
    etat.mode = "base"
    sauver()
    return true
  end
  if etat.reprise ~= "puits" then K.choisirReseau() end
  local prochaine = math.min(etat.etape + 1, nbEtapes())
  local x, y, z
  if etat.reprise == "puits" then x, y, z = 0, etat.puitsY or 0, 1
  else x, y, z = etapeVersPosition(prochaine) end
  local besoin = 2 * (math.abs(x) + math.abs(y) + math.abs(z)) + MARGE_CARBURANT
  if etat.plan == "galeries" then
    besoin = 2 * K.coutGalerie(0, 0, 0, x, y, z) + MARGE_CARBURANT
    besoin = besoin + K.RESERVE_MINAGE
  end
  if etat.etape < nbEtapes() then
    if etat.plan == "galeries" then
      K.pleinAvantDepart(besoin, besoin - K.RESERVE_MINAGE)
    else
      refaireLePleinBase(besoin)
    end
  end
  etat.mode = etat.reprise or "minage"
  etat.reprise = nil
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
  if etat.plan == "galeries" then
    besoin = K.coutGalerie(etat.x, etat.y, etat.z, x, y, z)
      + K.coutGalerie(x, y, z, 0, 0, 0) + MARGE_CARBURANT
  end
  if turtle.getFuelLevel() < besoin then
    refaireLePleinInventaire(besoin + 500)
  end
  return turtle.getFuelLevel() < besoin
end

local function creuserCellule()
  -- la couche couvre y+1 a y-1, sans depasser la surface ni la profondeur
  if etat.y + 1 <= 0 then creuserHaut() end
  if etat.y - 1 >= -etat.profondeur then
    local eau = K.obsidienne()
    if not creuserBas() then journal("Roche-mere sous moi") end
    if eau then
      journal(("Obsidian : eau versee sur la lave et reprise, il en manque %d"):format(K.manqueObsidienne()))
      K.jalon("Premiere Obsidian")
    end
  end
end

-- Passe a la base toutes les ATTENTE_ATELIER s jusqu'a ce que les fours
-- soient vides et le coffre a cuire aussi : les produits finissent au
-- depot. Sert a 'pionniere atelier' et a la fin d'une carriere.
local function attendreCuisson()
  local dernierMsg
  for _ = 1, 240 do
    passageBase()
    if (etat.fours or 0) == 0 then
      print(("Pas de four. Il me faut un etabli et %d cobblestone par four.")
        :format(8))
      return
    end
    orienter(1)
    local enAttente = compterDans("front", estACuire) or 0
    if not etat.cuisson and enAttente == 0 then
      print("Tout est cuit : produits dans le coffre de depot,")
      print("charbon de bois dans le coffre du haut.")
      return
    end
    if etat.sansCombustible then
      print("Les fours manquent de charbon : mets-en dans le")
      print("coffre du haut, puis relance 'pionniere atelier'.")
      return
    end
    -- n'ecrit la ligne que si elle change (sinon l'ecran en est plein)
    local msg = ("Cuisson en cours (%d en attente), passage toutes les %d s")
      :format(enAttente, ATTENTE_ATELIER)
    if msg ~= dernierMsg then journal(msg); dernierMsg = msg end
    sleep(ATTENTE_ATELIER)
  end
end

local function terminer(message)
  journal(message)
  local ok, err = K.retourBase()
  if ok then
    passageBase()
    -- avec un atelier, on attend la fin de la cuisson pour ranger le
    -- verre et les lingots au depot (sinon ils restent dans les fours)
    if atelierActif() then attendreCuisson() end
    orienter(0)
    fs.delete(FICHIER_ETAT)
    print("Chantier termine. Etat efface.")
  else
    print("Impossible de rentrer : " .. tostring(err))
    print("L'etat est garde ; corrige puis tape 'pionniere reprendre'.")
  end
end

local function miner()
  if etat.plan == "galeries" then return K.minerGaleries() end
  if etat.mode == "sable" then
    -- arret pendant une recolte de sable : on rentre, puis passage complet
    finSable(true)
    etat.mode = "retour"
    sauver()
  end
  if etat.mode == "atelier" then
    -- arret pendant une sortie dans l'atelier : on rentre, puis on refait
    -- un passage complet a la base
    local ok, err = rentrerAtelier()
    if not ok then print("Bloquee dans l'atelier : " .. err) return end
    etat.mode = "retour"
    sauver()
  end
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
-- Galeries : un puits depuis la base, puis un tunnel principal et des
-- branches a un niveau de minage choisi (pres du fond, la ou sont les
-- diamants). Elle ne remonte que si l'inventaire est plein ou le carburant
-- bas, puis reprend a l'etape ou elle en etait (etat sur disque).
--
--   vue de dessus, niveau des galeries      z
--        branche gauche ...  | ... branche droite   ^   (x vers la droite)
--        ======================#======================  noeud (tous les 3 z)
--                              |   2 colonnes de roche entre deux branches
--        ======================#======================  noeud
--                              #  tunnel principal x=0
--                              O  puits (0, *, 1) : devant la base
--
-- Les deplacements ne passent que par des cases deja creusees : tunnel
-- (x=0), branche, puits. Elle ne creuse jamais la surface.
-- ---------------------------------------------------------------------
K.GALERIE_TUNNEL = 60       -- longueur du tunnel principal (`pionniere galeries`)
K.LIMITE_BRAS = 120         -- `pionniere base` : longueur d'un bras au 1er tour,
K.RALLONGE_BRAS = 60        -- puis chaque bras s'allonge de tant a chaque tour
K.NIVEAU_MAX_ARRIERE = -16  -- le bras arriere (-z) passe sous la ferme des perles
                            -- (jusqu'a y = -14) : pas de bras arriere plus haut
K.NOMS_BRAS = { "avant", "droite", "arriere", "gauche" }
K.RESERVE_MINAGE = 300      -- carburant a avoir EN PLUS de l'aller-retour pour
                            -- repartir miner (sinon elle attend a la base)
K.ATTENTE_CARBURANT = 60    -- s entre deux passages a la base pendant l'attente
K.GALERIE_BRANCHE = 24      -- longueur de chaque branche, a droite et a gauche
K.MONTEE_FOND = 5           -- niveau = fond du puits + 5 : au-dessus de la
                            -- roche-mere melee (fond a -64, melee -60)
K.LATERAL = true            -- regarde les minerais sur les flancs

-- Les galeries forment une croix : tronc de +z/-z sur x = 0, tronc de +x/-x
-- sur z = 1, centre = le puits (0, *, 1). Une branche du bras +z/-z est
-- reliee au tronc en (0, z) ; une branche du bras +x/-x en (x, 1).
-- Case du tronc ou se rattache (x, z) (elle-meme si elle est sur un tronc).
function K.attache(x, z)
  if z == 1 then return x, 1 end
  if x == 0 then return 0, z end
  if math.abs(x) > etat.branche then return x, 1 end   -- branche d'un bras x
  return 0, z                                          -- branche d'un bras z
end

-- Deplacements (axe, cible) pour aller de (x1, z1) a (x2, z2) au meme niveau
-- en ne suivant que les troncs, les branches et le centre.
function K.cheminPlat(x1, z1, x2, z2)
  local chemin = {}
  if x1 == x2 and z1 == z2 then return chemin end
  -- les troncs sont calcules autour du puits (0, 1) ; un autre hub est
  -- simplement decale de (ox, oz)
  local ox, oz = etat.hx or 0, (etat.hz or 1) - 1
  x1, z1, x2, z2 = x1 - ox, z1 - oz, x2 - ox, z2 - oz
  local function va(axe, cible)
    chemin[#chemin + 1] = { axe, cible + (axe == "x" and ox or oz) }
  end
  local ax, az = K.attache(x1, z1)
  local bx, bz = K.attache(x2, z2)
  if ax == bx and az == bz then            -- meme branche (ou son tronc)
    if x1 == x2 then va("z", z2) else va("x", x2) end
    return chemin
  end
  if ax ~= x1 or az ~= z1 then             -- de la branche au tronc
    if ax == x1 then va("z", az) else va("x", ax) end
  end
  if az == 1 and bz == 1 then va("x", bx)          -- meme tronc (x)
  elseif ax == 0 and bx == 0 then va("z", bz)      -- meme tronc (z)
  else                                             -- par le centre
    if az == 1 then va("x", 0) else va("z", 1) end
    if bz == 1 then va("x", bx) else va("z", bz) end
  end
  if bx ~= x2 or bz ~= z2 then             -- du tronc a la branche
    if bx == x2 then va("z", z2) else va("x", x2) end
  end
  return chemin
end

local function coutChemin(chemin, x, z)
  local n = 0
  for _, c in ipairs(chemin) do
    if c[1] == "x" then n = n + math.abs(c[2] - x); x = c[2]
    else n = n + math.abs(c[2] - z); z = c[2] end
  end
  return n
end

-- Nombre de pas pour aller d'une case a l'autre par les galeries.
function K.coutGalerie(x1, y1, z1, x2, y2, z2)
  if y1 == y2 then
    return coutChemin(K.cheminPlat(x1, z1, x2, z2), x1, z1)
  end
  local a = math.abs
  local cx, cz = K.centreHub()
  return coutChemin(K.cheminPlat(x1, z1, cx, cz), x1, z1) + a(y1 - y2)
    + coutChemin(K.cheminPlat(cx, cz, x2, z2), cx, cz)
end

-- Va a (x, y, z) en ne suivant que les troncs, les branches et le puits
-- (0, y, 1). Le niveau ne change que dans le puits.
function K.allerGalerie(x, y, z)
  local function aller(axe, cible)
    local ok, err = allerAxe(axe, cible)
    if not ok then return false, err end
    return true
  end
  local function plat(px, pz)
    for _, c in ipairs(K.cheminPlat(etat.x, etat.z, px, pz)) do
      local ok, err = aller(c[1], c[2])
      if not ok then return false, err end
    end
    return true
  end
  if etat.y ~= y then
    local ok, err
    if etat.y >= 0 then
      if etat.x ~= 0 then ok, err = allerA(0, 0, 0) else ok = true end
      if not ok then return false, err end
      if not (etat.z == 1 or (etat.z == 0 and y >= 0)) then
        ok, err = aller("z", 1)
        if not ok then return false, err end
      end
    else
      ok, err = plat(K.centreHub())
      if not ok then return false, err end
    end
    ok, err = aller("y", y)
    if not ok then return false, err end
  end
  if y < 0 then return plat(x, z) end
  -- en surface (base) : x puis z puis x, comme avant
  if etat.x ~= 0 and z ~= etat.z then
    local ok, err = aller("x", 0)
    if not ok then return false, err end
  end
  local ok, err = aller("z", z)
  if not ok then return false, err end
  return aller("x", x)
end

function K.retourBase()
  if etat.plan == "galeries" and etat.y < 0 then return K.allerGalerie(0, 0, 0) end
  return allerA(0, 0, 0)
end

function K.estMinerai(nom)
  if nom:find("copper_ore", 1, true) then return etat.cuivreManque == true end
  if nom:find("redstone_ore", 1, true) then return not etat.redstonePleine end
  if nom == K.OBSIDIENNE then return K.manqueObsidienne() > 0 end   -- Ender Chests (K.coffresEnder)
  return (nom:match("_ore$") ~= nil or nom == "minecraft:ancient_debris")
    and not estAJeter(nom)
end

-- Regarde les flancs (cotes d) : un minerai visible est creuse.
function K.cotesFlancs(genre)
  local axeZ = ((etat.bras or 1) % 2) == 1
  if (genre == "tunnel") == axeZ then return { 1, 3 } end
  return { 0, 2 }
end

-- Regarde les flancs (cotes d) : un minerai visible est creuse, puis le filon
-- est suivi (K.suivreFilon). Renvoie les cases creusees (graines du filon).
function K.flancs(cotes, graines)
  graines = graines or {}
  for _, d in ipairs(cotes) do
    orienter(d)
    local vu, bloc = turtle.inspect()
    if vu and K.estMinerai(bloc.name) then
      if creuserAvant() then
        graines[#graines + 1] = { etat.x + K.DX[d], etat.y, etat.z + K.DZ[d] }
      end
    end
  end
  K.suivreFilon(graines)
end

-- Parois du passage au-dessus et en dessous de la tortue (la cellule fait 3 de
-- haut) : elle monte (puis descend) d'un cran dans la case deja creusee et y
-- regarde flancs, devant, derriere et plafond (ou sol), puis suit les filons.
-- Cout : 4 pas de carburant par case ; PAROIS = false les saute.
-- Seulement quand ca vaut le carburant : au niveau de l'or, et au fond tant
-- que la pionniere cherche des diamants (etat.parois, fixe a la base par
-- K.choisirReseau ; sans decision, oui). Jamais au niveau haut, ni au fond
-- pour la mineuse nomade (diamants du kit deja acquis).
function K.parois()
  if not PAROIS then return false end
  if K.geoGuide() then return false end      -- le scanner voit deja tout
  local r = K.reseauActif()
  if r == "haut" then return false end
  if r == "or" then return true end
  if etat.nomade then return false end
  return etat.parois ~= false
end

function K.sondeParois()
  if not K.parois() then return end
  for _, sens in ipairs({ "haut", "bas" }) do
    if not K.DETECTER[sens]() then K.suivreFilon({}, sens) end
  end
end

-- ---------------------------------------------------------------------
-- Suivi de filon : les minerais viennent en grappes. A partir d'un minerai
-- creuse, on entre dans sa case et on explore ses six voisins, de proche en
-- proche (parcours en profondeur), puis on revient exactement par le chemin
-- aller. Bornes : K.FILON_MAX cases, K.FILON_PROFONDEUR de distance, des cases
-- libres dans l'inventaire, et jamais en dessous du carburant du retour.
-- Le chemin est dans etat.filon : apres un redemarrage en plein detour,
-- K.finirFilon le repasse a l'envers jusqu'a la galerie.
-- ---------------------------------------------------------------------
K.FILON_MAX = 40            -- cases visitees au plus par filon
K.FILON_PROFONDEUR = 10     -- distance maximale (en pas) depuis la galerie
K.VOISINS = {
  { sens = "haut", dx = 0, dy = 1, dz = 0 },
  { sens = "bas", dx = 0, dy = -1, dz = 0 },
  { sens = "avant", dir = 0 }, { sens = "avant", dir = 1 },
  { sens = "avant", dir = 2 }, { sens = "avant", dir = 3 },
}

local function cleCase(x, y, z) return x .. "," .. y .. "," .. z end

-- Carburant suffisant pour continuer ET rentrer (chemin du filon, puis
-- galerie jusqu'a la base, ou la reserve de la nomade) ?
function K.filonCarburant()
  if carburantIllimite() then return true end
  local f = etat.filon
  local retour = #f.pile + 2
  local besoin
  if etat.nomade then
    besoin = retour + K.RESERVE_NOMADE
  else
    besoin = retour + K.coutGalerie(f.entree[1], f.entree[2], f.entree[3], 0, 0, 0)
      + MARGE_CARBURANT
  end
  return turtle.getFuelLevel() >= besoin
end

-- Revient a la galerie par le chemin du filon. true si c'est fait.
function K.finirFilon()
  local f = etat.filon
  if not f then return true end
  local chemin = { f.entree }
  for _, c in ipairs(f.pile) do chemin[#chemin + 1] = c end
  local idx
  for i = #chemin, 1, -1 do
    local c = chemin[i]
    if c[1] == etat.x and c[2] == etat.y and c[3] == etat.z then idx = i; break end
  end
  local ok = true
  if idx then
    for i = idx - 1, 1, -1 do
      local c = chemin[i]
      local bon, err = allerA(c[1], c[2], c[3])
      if not bon then ok = false; break end
    end
  else
    ok = false
  end
  if not ok then
    -- position inattendue : retour direct a la case de la galerie
    local e = f.entree
    local bon = allerA(e[1], e[2], e[3])
    ok = bon
    if not bon then journal("Filon : retour a la galerie impossible") end
  end
  if ok then
    etat.filon = nil
    sauver()
  end
  return ok
end

-- `racine` ("haut" ou "bas") : le detour commence par entrer dans cette case
-- voisine, deja creusee (sonde des parois). `reprise` : un detour interrompu par un redemarrage (etat.filon) : on le
-- continue la ou il en etait, puis on revient.
function K.suivreFilon(graines, racine, reprise)
  local f
  etat.sansMinerai = 0
  if reprise then
    f = etat.filon
    if not f then return end
    -- position hors du chemin connu : on rentre simplement
    local connu = (f.entree[1] == etat.x and f.entree[2] == etat.y and f.entree[3] == etat.z)
    for _, c in ipairs(f.pile) do
      if c[1] == etat.x and c[2] == etat.y and c[3] == etat.z then connu = true end
    end
    if not connu then K.finirFilon() return end
    f.reste = f.reste or {}
  else
    if (not graines or #graines == 0) and not racine then return end
    f = { entree = { etat.x, etat.y, etat.z }, pile = {}, n = 0, reste = {} }
    for _, g in ipairs(graines or {}) do f.reste[cleCase(g[1], g[2], g[3])] = true end
    etat.filon = f
    if racine then
      if slotsLibres() < SLOTS_LIBRES_MIN or not K.filonCarburant() then
        etat.filon = nil
        sauver()
        return
      end
      local dy = (racine == "haut") and 1 or -1
      f.pile[1] = { etat.x, etat.y + dy, etat.z }
      sauver()
      local ok
      if racine == "haut" then ok = monter() else ok = descendre() end
      if not ok then
        etat.filon = nil
        sauver()
        return
      end
      f.n = 1
    end
    sauver()
  end
  local reste = f.reste     -- graines : cases creusees pas encore visitees
  local evites = {}
  local mines = #(graines or {})
  while true do
    local suite
    if #f.pile - (f.base or 0) < K.FILON_PROFONDEUR and f.n < K.FILON_MAX
        and slotsLibres() >= SLOTS_LIBRES_MIN and K.filonCarburant() then
      -- les cases deja connues d'abord, sans tourner
      for _, v in ipairs(K.VOISINS) do
        local dx, dy, dz = v.dx, v.dy, v.dz
        if v.dir then dx, dz, dy = K.DX[v.dir], K.DZ[v.dir], 0 end
        local x, y, z = etat.x + dx, etat.y + dy, etat.z + dz
        local k = cleCase(x, y, z)
        if not evites[k] and not estProtege(x, y, z) then
          if reste[k] then
            suite = { v = v, x = x, y = y, z = z, k = k }
            break
          end
        end
      end
      if not suite then
        for _, v in ipairs(K.VOISINS) do
          local dx, dy, dz = v.dx, v.dy, v.dz
          if v.dir then dx, dz, dy = K.DX[v.dir], K.DZ[v.dir], 0 end
          local x, y, z = etat.x + dx, etat.y + dy, etat.z + dz
          local k = cleCase(x, y, z)
          if not evites[k] and not estProtege(x, y, z) then
            if v.dir then orienter(v.dir) end
            local vu, bloc = K.INSPECTER[v.sens]()
            if vu and K.estMinerai(bloc.name) then
              suite = { v = v, x = x, y = y, z = z, k = k, minerai = true }
              break
            end
          end
        end
      end
    end
    if suite then
      f.pile[#f.pile + 1] = { suite.x, suite.y, suite.z }
      sauver()
      local ok
      if suite.v.sens == "haut" then ok = monter()
      elseif suite.v.sens == "bas" then ok = descendre()
      else orienter(suite.v.dir); ok = avancer() end
      if ok then
        f.n = f.n + 1
        if suite.minerai then mines = mines + 1 end
        reste[suite.k] = nil
        sauver()
      else
        f.pile[#f.pile] = nil
        evites[suite.k] = true
        sauver()
      end
    else
      if #f.pile == 0 then break end
      local c = (#f.pile > 1) and f.pile[#f.pile - 1] or f.entree
      local ok = allerA(c[1], c[2], c[3])
      if not ok then break end
      f.pile[#f.pile] = nil
      sauver()
    end
  end
  K.finirFilon()
  if mines >= 2 then journal(("Filon suivi : %d minerais (%d cases)"):format(mines, f.n)) end
end

-- ---------------------------------------------------------------------
-- Geo Scanner (Advanced Peripherals) : miner sans deviner
--
-- Le scanner (une amelioration de tortue, `advancedperipherals:geo_scanner`)
-- liste tous les blocs dans un cube de 17 (rayon 8, gratuit). La mineuse
-- nomade qui en porte un :
--   * ne creuse plus les branches a l'aveugle : le tronc seul est creuse ;
--   * scanne tous les K.GEO_ESPACE cases de tronc (le cube couvre 8 cases
--     devant elle), puis, en passant devant un minerai, fait un detour droit (de cote, puis en hauteur) jusqu'a lui,
--     suit son filon (K.suivreFilon) et revient exactement par ou elle est
--     venue. Le carburant du detour est verifie avant de partir.
-- Les axes du scanner sont ceux du MONDE, les siens sont ceux de la tortue
-- (x droite, z devant, depuis son depart) : elle se calibre une fois en
-- posant une cobblestone devant elle et en voyant ou le scanner la place
-- (etat.geoF0). Sans scanner, ou sans calibrage possible, elle mine comme
-- avant (branches, flancs). Le scanner est fabrique par la gardienne
-- (K.scannerGeo) et passe par le coffre Ender.
-- ---------------------------------------------------------------------
K.SCANNER = "advancedperipherals:geo_scanner"
K.GEO_RAYON = 8             -- rayon gratuit du scanner (config d'Advanced Peripherals)
K.GEO_ESPACE = 8            -- cases de tronc entre deux scans (= le rayon : chaque scan
                            -- ne sert que pour ce qui est devant elle, de a a a + 8)
K.GEO_DETOUR_MAX = 14       -- detour au plus (cases de cote + de hauteur)
K.GEO_CIBLES_MAX = 40       -- minerais en attente au plus
K.GEO_ESSAIS = 6            -- essais du scan si le scanner « refroidit »
K.GEO_ECHECS_MAX = 3        -- « mauvaise case » de suite : calibrage refait
K.GEO_CALIBRAGES_MAX = 5    -- calibrages rates avant d'abandonner le bras
-- nord, est, sud, ouest : (X, Z) du monde, dans le sens des aiguilles d'une
-- montre, comme dir 0..3 de la tortue (devant, droite, derriere, gauche)
K.VECT_MONDE = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

-- Nom de l'amelioration equipee ("Left" ou "Right"), nil si rien.
function K.nomEquipe(cote)
  local f = turtle["getEquipped" .. cote]
  if not f then return nil end
  local ok, it = pcall(f)
  return ok and it and it.name or nil
end

-- Scanner equipe ou dans l'inventaire ?
function K.aScanner()
  return K.nomEquipe("Left") == K.SCANNER or K.nomEquipe("Right") == K.SCANNER
    or trouverItem(K.SCANNER) ~= nil
end

-- Mineuse nomade avec un scanner, pas encore abandonne.
function K.geoActif()
  return etat.nomade == true and K.aScanner()
end

-- Mode guide : calibre ET scanner present (sinon : les branches, comme avant).
function K.geoGuide()
  return etat.nomade == true and etat.geoF0 ~= nil and K.aScanner()
end

-- Monde (dx, dz relatifs, axes du monde) -> repere de la tortue (x droite,
-- z devant) : x = w . droite, z = w . devant. Le sens des aiguilles d'une
-- montre est le meme des deux cotes.
function K.geoVersTortue(wx, wz)
  local F = K.VECT_MONDE[etat.geoF0]
  local R = K.VECT_MONDE[(etat.geoF0 + 1) % 4]
  return wx * R[1] + wz * R[2], wx * F[1] + wz * F[2]
end

-- Position (a, l) dans le bras actif : a = distance au centre du hub le long
-- du bras, l = decalage lateral (voir K.caseBras).
function K.versBras(x, z)
  local X, Z = x - (etat.hx or 0), z - ((etat.hz or 1) - 1)
  local b = etat.bras or 1
  if b == 2 then return X, Z - 1 end
  if b == 3 then return 1 - Z, X end
  if b == 4 then return -X, Z - 1 end
  return Z - 1, X
end

function K.celluleBras(a, l, y)
  local x, z = K.caseBras(etat.bras or 1, a, l)
  return x + (etat.hx or 0), y, z + ((etat.hz or 1) - 1)
end

-- Cases du detour : du tronc (a, 0) au minerai (a, l, y), d'abord de cote,
-- puis en hauteur. Le minerai est la derniere. (Le tronc n'en fait pas partie.)
function K.geoChemin(a, l, y)
  local c = {}
  local s = l > 0 and 1 or -1
  for k = 1, math.abs(l) do
    local x, yy, z = K.celluleBras(a, s * k, etat.niveau)
    c[#c + 1] = { x, yy, z }
  end
  local dy = y > etat.niveau and 1 or -1
  for k = 1, math.abs(y - etat.niveau) do
    local x, yy, z = K.celluleBras(a, l, etat.niveau + dy * k)
    c[#c + 1] = { x, yy, z }
  end
  return c
end

-- Prete le scanner : le met sur un cote qui ne porte ni la pioche (controleur
-- de chunks, modem, etabli ou rien), appelle f(scanner), puis remet ce qui y
-- etait. Renvoie ce que renvoie f, ou nil et la raison.
function K.avecScanner(f)
  local cote, deplace, mis
  for _, c in ipairs({ "Left", "Right" }) do
    if K.nomEquipe(c) == K.SCANNER then cote = c end
  end
  if not cote then
    local slot = trouverItem(K.SCANNER)
    if not slot then return nil, "pas de scanner" end
    local choix
    for _, c in ipairs({ "Left", "Right" }) do
      if not choix and K.nomEquipe(c) == nil then choix = c end
    end
    for _, c in ipairs({ "Left", "Right" }) do
      local n = K.nomEquipe(c)
      if not choix and n and (n:find("chunk", 1, true) or n:find("wireless_modem", 1, true)
          or n == "minecraft:crafting_table") then
        choix = c
      end
    end
    if not choix then return nil, "aucun cote libre pour le scanner" end
    deplace = K.nomEquipe(choix)
    turtle.select(slot)
    local ok = turtle["equip" .. choix]()
    turtle.select(1)
    if not ok then return nil, "le scanner n'a pas pu etre equipe" end
    cote, mis = choix, true
  end
  local sc
  for _ = 1, 20 do
    local ok, p = pcall(peripheral.find, "geo_scanner")
    if ok and p then sc = p; break end
    sleep(0.1)
  end
  local res = table.pack(pcall(function()
    if not sc then return nil, "le scanner ne repond pas" end
    return f(sc)
  end))
  if mis then
    local slot = deplace and trouverItem(deplace)
    if not slot then
      for s = 16, 1, -1 do
        if turtle.getItemCount(s) == 0 then slot = s; break end
      end
    end
    if slot then
      turtle.select(slot)
      turtle["equip" .. cote]()
      turtle.select(1)
    end
    if K.nomEquipe(cote) == K.SCANNER then
      journal("ALERTE : je n'ai pas pu reprendre le scanner de mon cote " .. cote)
    end
  end
  if not res[1] then
    journal("Scanner : erreur " .. tostring(res[2]))
    return nil, tostring(res[2])
  end
  return table.unpack(res, 2, res.n)
end

-- scan(rayon) avec quelques essais si le scanner refroidit (« on cooldown »).
function K.geoScanSur(sc, rayon)
  for _ = 1, K.GEO_ESSAIS do
    local ok, l, e = pcall(sc.scan, rayon)
    if ok and type(l) == "table" then return l end
    local msg = ok and tostring(e) or tostring(l)
    if not msg:find("cooldown", 1, true) then return nil, msg end
    sleep(0.6)
  end
  return nil, "le scanner refroidit encore"
end

-- Calibrage : pose une cobblestone dans une case libre voisine et regarde ou
-- le scanner la voit (axes du monde). Rotation seule : une tortue ne se
-- retourne jamais en miroir. Renvoie true, ou false et la raison.
function K.geoCalibrer(sc)
  local cob = trouverItem("minecraft:cobblestone")
  if not cob then return false, "pas de cobblestone pour m'orienter" end
  local dir
  for k = 0, 3 do
    local d = (etat.dir + k) % 4
    orienter(d)
    local vu = turtle.inspect()
    if not vu then dir = d; break end
  end
  if not dir then return false, "aucune case libre pour m'orienter" end
  local function cobbles()
    local l, e = K.geoScanSur(sc, 1)
    if not l then return nil, e end
    local t = {}
    for _, b in ipairs(l) do
      if b.name == "minecraft:cobblestone" and b.y == 0 and math.abs(b.x) + math.abs(b.z) == 1 then
        t[b.x .. "," .. b.z] = { b.x, b.z }
      end
    end
    return t
  end
  local avant, e = cobbles()
  if not avant then return false, e end
  turtle.select(cob)
  local pose = turtle.place()
  turtle.select(1)
  if not pose then return false, "pose de la cobblestone refusee" end
  local apres, e2 = cobbles()
  turtle.dig()                       -- la cobblestone revient dans l'inventaire
  if not apres then return false, e2 end
  local nouveau, n = nil, 0
  for k, v in pairs(apres) do
    if not avant[k] then nouveau = v; n = n + 1 end
  end
  if n ~= 1 then return false, "cobblestone introuvable au scan (" .. n .. ")" end
  for k = 0, 3 do
    local v = K.VECT_MONDE[k]
    if v[1] == nouveau[1] and v[2] == nouveau[2] then
      etat.geoF0 = (k - dir) % 4
      etat.geoEchecs = 0
      sauver()
      journal(("Scanner calibre : mon avant (dir 0) regarde vers %s")
        :format(({ [0] = "le nord", "l'est", "le sud", "l'ouest" })[etat.geoF0]))
      return true
    end
  end
  return false, "direction inattendue"
end

-- Etat du guidage pour le bras en cours (reinitialise quand le bras, le hub
-- ou le niveau change : etat.geo.cle).
function K.geoEtat()
  local cle = table.concat({ etat.bras or 1, etat.hx or 0, etat.hz or 1, etat.niveau or 0 }, ":")
  if not etat.geo or etat.geo.cle ~= cle then
    etat.geo = { cle = cle, cibles = {}, calibrages = 0 }
  end
  return etat.geo
end

-- Un scan : cherche les minerais proches, garde ceux dont le detour est
-- raisonnable et sans danger (eau, lave, roche-mere, autre machine sur le trajet).
function K.geoScanner(g, a)
  if etat.geoAb then
    local l = {}
    for k, n in pairs(etat.geoAb) do l[#l + 1] = ("%s %d"):format(k, n) end
    table.sort(l)
    journal("Detours abandonnes depuis le dernier scan : " .. table.concat(l, ", "))
    etat.geoAb = nil
  end
  local liste, err = K.avecScanner(function(sc)
    if not etat.geoF0 then
      local ok, e = K.geoCalibrer(sc)
      if not ok then
        g.calibrages = (g.calibrages or 0) + 1
        return nil, "calibrage : " .. tostring(e)
      end
    end
    return K.geoScanSur(sc, K.GEO_RAYON)
  end)
  if not liste then
    journal("Scanner : " .. tostring(err))
    return false
  end
  local danger, minerais = {}, {}
  for _, b in ipairs(liste) do
    local tx, tz = K.geoVersTortue(b.x, b.z)
    local x, y, z = etat.x + tx, etat.y + b.y, etat.z + tz
    local n = b.name
    if n:find("lava", 1, true) or n:find("water", 1, true) or n == "minecraft:bedrock"
        or n:find("^computercraft:") then
      danger[cleCase(x, y, z)] = true
    elseif K.estMinerai(n) then
      minerais[#minerais + 1] = { x = x, y = y, z = z, n = n }
    end
  end
  local deja = {}
  for _, t in ipairs(g.cibles) do deja[cleCase(t.x, t.y, t.z)] = true end
  local nouveaux = 0
  for _, m in ipairs(minerais) do
    local am, lm = K.versBras(m.x, m.z)
    local cout = math.abs(lm) + math.abs(m.y - etat.niveau)
    if am >= a and am >= 1 and am <= (etat.tunnel or 0) and cout >= 1
        and cout <= K.GEO_DETOUR_MAX and not deja[cleCase(m.x, m.y, m.z)]
        and #g.cibles < K.GEO_CIBLES_MAX then
      local sur = true
      for _, c in ipairs(K.geoChemin(am, lm, m.y)) do
        if danger[cleCase(c[1], c[2], c[3])] then sur = false; break end
      end
      if sur then
        g.cibles[#g.cibles + 1] = { x = m.x, y = m.y, z = m.z, a = am, l = lm, n = m.n, cout = cout }
        nouveaux = nouveaux + 1
      end
    end
  end
  sauver()
  if nouveaux > 0 then
    journal(("Scanner : %d minerai(s) a visiter sur %d vus"):format(nouveaux, #minerais))
  end
  return true
end

-- Avance d'une case du detour (empile avant de bouger : une reprise sait
-- toujours par ou revenir).
function K.geoPas(f, c)
  local dist = math.abs(c[1] - etat.x) + math.abs(c[2] - etat.y) + math.abs(c[3] - etat.z)
  if dist ~= 1 then return false end
  f.pile[#f.pile + 1] = { c[1], c[2], c[3] }
  sauver()
  local ok
  if c[2] > etat.y then ok = monter()
  elseif c[2] < etat.y then ok = descendre()
  else
    local dx, dz = c[1] - etat.x, c[3] - etat.z
    for d = 0, 3 do
      if K.DX[d] == dx and K.DZ[d] == dz then orienter(d) end
    end
    ok = avancer()
  end
  if not ok then f.pile[#f.pile] = nil; sauver() end
  return ok
end

-- Un detour jusqu'au minerai t, puis son filon, puis retour au tronc.
-- Renvoie "ok", "air" (deja creuse), "faux" (une autre roche : calibrage
-- douteux) ou "abandon".
function K.geoDetour(t)
  local chemin = K.geoChemin(t.a, t.l, t.y)
  if #chemin == 0 then return "abandon", "chemin" end
  if slotsLibres() < SLOTS_LIBRES_MIN then
    compacter()
    jeterInutiles()
    if slotsLibres() < SLOTS_LIBRES_MIN then return "abandon", "place" end
  end
  if not carburantIllimite() then
    -- le carburant du detour (aller, retour, filon) : le charbon de
    -- l'inventaire d'abord, sans rien gaspiller de plus
    local besoin = 2 * #chemin + K.FILON_MAX + K.RESERVE_NOMADE + 10
    if turtle.getFuelLevel() < besoin then refaireLePleinInventaire(besoin) end
    if turtle.getFuelLevel() < besoin then
      etat.besoinCarburant = besoin
      return "abandon", "carburant"
    end
  end
  local f = { entree = { etat.x, etat.y, etat.z }, pile = {}, n = 0, reste = {}, base = 0 }
  etat.filon = f
  sauver()
  for k, c in ipairs(chemin) do
    if k == #chemin then
      -- derniere case : le minerai. On le regarde avant d'y entrer.
      local sens
      if c[2] > etat.y then sens = "haut"
      elseif c[2] < etat.y then sens = "bas"
      else
        sens = "avant"
        local dx, dz = c[1] - etat.x, c[3] - etat.z
        for d = 0, 3 do
          if K.DX[d] == dx and K.DZ[d] == dz then orienter(d) end
        end
      end
      local vu, bloc = K.INSPECTER[sens]()
      local verdict
      if not vu then verdict = "air"
      elseif bloc.name:find("lava", 1, true) or bloc.name:find("water", 1, true) then verdict = "abandon"
      elseif not K.estMinerai(bloc.name) then verdict = "faux" end
      if verdict then
        K.finirFilon()
        return verdict, "liquide"
      end
    end
    if not K.geoPas(f, c) then
      K.finirFilon()
      return "abandon", "chemin"
    end
  end
  f.base, f.n = #f.pile, 1
  sauver()
  journal(("Detour vers %s a %d de la galerie"):format(t.n:gsub("^minecraft:", ""), #chemin))
  K.suivreFilon(nil, nil, true)       -- le filon, puis retour a l'entree
  return "ok"
end

-- Apres une case de tronc : scan si c'est le moment, puis detours pour les
-- minerais dont c'est la case du tronc (le tronc avance d'un cran a la fois,
-- ceux de devant attendent leur tour).
function K.geoApres()
  local g = K.geoEtat()
  local a = K.versBras(etat.x, etat.z)
  if not g.stop and (g.dernier == nil or a < g.dernier or a - g.dernier >= K.GEO_ESPACE) then
    g.dernier = a
    if not K.geoScanner(g, a) and (g.calibrages or 0) >= K.GEO_CALIBRAGES_MAX then
      g.stop = true
      journal("Scanner : je renonce pour ce bras (calibrage impossible)")
    end
  end
  local dues, restes = {}, {}
  -- un detour coupe par un redemarrage (K.suivreFilon a ramene la tortue au
  -- tronc) est refait : sa cible n'est effacee qu'une fois le detour fini
  if g.encours and g.encours.a == a then dues[1] = g.encours end
  g.encours = nil
  for _, t in ipairs(g.cibles) do
    if t.a == a then dues[#dues + 1] = t
    elseif t.a > a then restes[#restes + 1] = t end
  end
  if #dues == 0 then return end
  g.cibles = restes
  sauver()
  table.sort(dues, function(p, q) return p.cout < q.cout end)
  for _, t in ipairs(dues) do
    if not etat.geoF0 then break end
    g.encours = t
    sauver()
    local r, raison = K.geoDetour(t)
    if r == "abandon" and (raison == "carburant" or raison == "place") then
      -- pas de quoi partir : echange sur place avec le coffre Ender (charbon,
      -- place), puis on retente une fois. La cible n'est jamais perdue pour ca.
      K.echangeEnder(raison == "carburant" and "carburant bas" or "inventaire plein")
      r, raison = K.geoDetour(t)
    end
    g.encours = nil
    if r == "abandon" then
      etat.geoAb = etat.geoAb or {}
      etat.geoAb[raison or "?"] = (etat.geoAb[raison or "?"] or 0) + 1
    end
    if r == "faux" then
      etat.geoEchecs = (etat.geoEchecs or 0) + 1
      journal(("Detour : %s attendu mais autre roche (%d)"):format(t.n, etat.geoEchecs))
      if etat.geoEchecs >= K.GEO_ECHECS_MAX then
        etat.geoF0 = nil
        etat.geoEchecs = 0
        g.cibles = {}
        journal("Orientation douteuse : je me calibre de nouveau au prochain scan")
        g.dernier = nil
      end
    elseif r == "ok" or r == "air" then
      etat.geoEchecs = 0
    end
    sauver()
    if not etat.geoF0 then break end
  end
end

-- Fin de la branche (derniere etape) de l'etape i, pour sauter le reste
-- d'une branche bloquee.
function K.finBranche(i, j)
  local debut = i - j
  if j < 3 + etat.branche then return debut + 2 + etat.branche end
  return debut + 2 + 2 * etat.branche
end

-- ---------------------------------------------------------------------
-- Deux reseaux de galeries : « profond » (fond du puits + 5, diamants,
-- redstone, or) et « haut » (vers y = 24 : fer abondant, un peu de charbon,
-- jamais de charbon sous y = 0). Les champs etat.niveau / tunnel / etape
-- sont ceux du reseau actif ; les autres sont ranges dans etat.ranges. Le choix
-- se fait a la base (le depot est a portee), selon ce qui manque :
--   fer pour les tortues pas encore fabriquees, ou charbon bas tant que la
--   bucheronne n'existe pas -> haut ; sinon profond. Chaque reseau garde sa
--   progression : on peut changer sans rien perdre. Pour du charbon seul
--   (rare en haut), on alterne par tranches de ETAPES_ALTERNE etapes pour ne
--   pas oublier le fond. Le niveau haut se deduit du niveau profond (le puits
--   est deja creuse jusque-la) : pas de GPS.
-- ---------------------------------------------------------------------
K.ECART_HAUT = 81            -- niveau haut = niveau profond + 81 (y -57 -> 24)
K.ECART_HAUT_NOMADE = 69     -- mineuse nomade : son fond est a fond + 9 (la pionniere : + 5),
                             -- donc 12 de moins : y -53 -> 16 (pic du fer)
K.ECART_OR = 41              -- niveau « or » = niveau profond + 41 (y -57 -> -16,
                             -- pic de l'or) : les 32 lingots des 4 hotes GPS
K.ECART_OR_NOMADE = 37       -- mineuse nomade : 4 de moins (y -53 -> -16)
K.OR_PAR_HOTE = 8            -- lingots d'or par modem Ender (un par hote GPS)
K.ETAPES_MIN = 150           -- etapes minimum dans un reseau avant d'en changer
K.ETAPES_ALTERNE = 600       -- tranche d'alternance quand seul le charbon manque
-- Grottes : une galerie qui avance dans le vide ne trouve rien et coute du
-- carburant (une branche = 2 x 24 pas pour rien). Trois cases de tunnel d'un
-- noeud sans un seul bloc a creuser devant -> on saute les branches du noeud ;
-- une branche qui s'ouvre sur VIDE_BRANCHE cases vides de suite est laissee.
-- Et un reseau haut / or qui n'a rien donne en ETAPES_STERILE etapes cede la
-- place au reseau profond (comme l'alternance, sans attendre ETAPES_ALTERNE).
K.VIDE_NOEUD = 3
K.VIDE_BRANCHE = 5
K.ETAPES_STERILE = 200
K.FER_PAR_TORTUE = 7         -- lingots de fer par tortue fabriquee
K.FER_RESERVE = 32           -- reserve de fer gardee apres les tortues de base :
                             -- sous ce seuil, retour au reseau haut
K.FER_RESERVE_ARRET = 64     -- ... et elle y reste jusqu'a ce seuil
K.CHARBON_BAS = 64           -- charbon (coffre, depot, inventaire) sous lequel
                             -- on cherche du charbon tant que la bucheronne manque

function K.reseauActif() return etat.reseau or "profond" end

-- "haut" ou "profond", et la raison ("fer" ou "charbon") pour "haut".
function K.reseauVoulu(actif)
  actif = actif or K.reseauActif()
  local u = lireUsine()
  local restant = 0
  for _, r in ipairs(K.ROLES_BASE) do
    if not (u.roles and u.roles[r]) then restant = restant + 1 end
  end
  local stock = contenuDepot()          -- depot + inventaire de la tortue
  local function n(test)
    local t = 0
    for nom, k in pairs(stock) do if test(nom) then t = t + k end end
    return t
  end
  local brut = estNom("minecraft:raw_iron")
  orienter(1)
  local cuire = compterDans("front", brut) or 0     -- coffre a cuire
  local fer = n(estNom(K.FER)) + n(brut) + cuire
  -- nouvelle base : ce qui manque aux premieres etapes, dans leur ordre
  local reseau1, besoin1 = K.premierBesoin(n, function(nom) return compterDans("front", estNom(nom)) or 0 end)
  if reseau1 then return reseau1, besoin1 end
  local seuil = K.FER_PAR_TORTUE * restant
  if restant == 0 then
    -- plus de tortue de base a fabriquer : on garde une reserve de fer
    -- (atelière, colonies...). Seuil d'arret plus haut que le seuil de
    -- depart : une fois montee, elle reste en haut jusqu'a FER_RESERVE_ARRET.
    seuil = (actif == "haut") and K.FER_RESERVE_ARRET or K.FER_RESERVE
  end
  -- les tortues de base sont toutes faites : la reserve de fer n'attend rien
  -- de precis, l'or du GPS passe avant elle
  -- Geo Scanner pas encore fait : sa redstone ne se trouve qu'au fond, donc le
  -- fond passe avant l'or (decision de Frank, 23 dec. : pas de redstone au kit)
  if K.redstoneScannerManque(n) then return "profond", "redstone" end
  if restant == 0 and K.orManque(n) then return "or", "or" end
  if fer < seuil then
    -- d'abord les 3 diamants de la pioche (fond), puis aussitot le fer (haut).
    -- Une pioche deja faite compte pour ses 3 diamants.
    local diamants = n(estNom(K.DIAMANT)) + 3 * n(estNom(K.PIOCHE))
    if restant > 0 and diamants < 3 then return "profond", "diamants" end
    return "haut", "fer"
  end
  if not (u.roles and u.roles.bucheronne) then
    local charbon = n(estCombustible) + (compterDans("top", estCombustible) or 0)
    if charbon < K.CHARBON_BAS then return "haut", "charbon" end
  end
  -- fer et diamants des tortues, charbon : acquis. Tant que la constellation
  -- GPS n'est pas complete et que l'or manque, on va au niveau de l'or.
  if K.orManque(n) then return "or", "or" end
  return "profond"
end

-- Vrai si la gardienne attend de la redstone pour fabriquer le Geo Scanner
-- (K.reserveRedstone : 30 + reserve) et que le stock (n : compteur) n'en a pas assez.
function K.redstoneScannerManque(n)
  if not K.scannerVoulu() then return false end
  local rouge = n(estNom(K.REDSTONE)) + 9 * n(estNom(K.BLOC_REDSTONE))
  return rouge < K.reserveRedstone()
end

-- Vrai si le GPS attend de l'or que le stock (n : compteur du stock) n'a pas.
function K.orManque(n)
  local besoin = K.orVoulu()
  if besoin <= 0 then return false end
  local or_ = n(estNom(K.OR)) + n(estNom("minecraft:raw_gold"))
    + (compterDans("front", estNom("minecraft:raw_gold")) or 0)
  return or_ < besoin
end

-- Lingots d'or qu'il faut encore pour finir le GPS : 8 par modem Ender
-- (hotes pas encore poses, plus celui du central s'il manque). 0 : rien.
function K.orVoulu()
  if not K.GPS then return 0 end
  local g = lireGps()
  if g.fini then return 0 end
  local restants = 0
  for i = 1, #K.GPS_HOTES do
    if not g.hotes[i] then restants = restants + 1 end
  end
  local besoin = restants * K.OR_PAR_HOTE
  local c = lireCentral()
  if CENTRAL_ENDER and not c.ender then besoin = besoin + K.OR_MODEM_ENDER end
  return besoin
end

-- Reseaux ranges (tous sauf l'actif), par nom. Un ancien etat n'avait qu'un
-- etat.autre : on le range sous le nom de l'autre reseau.
function K.reseauxRanges()
  if not etat.ranges then
    etat.ranges = {}
    if etat.autre then
      etat.ranges[K.reseauActif() == "haut" and "profond" or "haut"] = etat.autre
    end
    etat.autre = nil
  end
  return etat.ranges
end

-- Niveau d'un reseau (y relatif a la base). Le niveau profond est celui du
-- puits ; les autres s'en deduisent (pas de GPS ici).
function K.niveauReseau(nom)
  local r = K.reseauxRanges()[nom]
  if r then return r.niveau end
  local profond = (K.reseauActif() == "profond") and etat.niveau
    or (K.reseauxRanges().profond or {}).niveau or etat.niveau
  return nom == "profond" and profond or K.niveauCalcule(nom, profond)
end

-- Niveau d'un reseau qui n'est pas le profond, d'apres le niveau profond.
function K.niveauCalcule(nom, profond)
  local ecart
  if etat.nomade then ecart = (nom == "or") and K.ECART_OR_NOMADE or K.ECART_HAUT_NOMADE
  else ecart = (nom == "or") and K.ECART_OR or K.ECART_HAUT end
  return math.min(profond + ecart, -3)
end

-- Le reseau actif (haut ou or) d'une mineuse est-il au bon niveau ? Un reseau
-- commence avant la correction des ecarts (haut a y 28 au lieu de 16) garde son
-- tronc en cours (elle le finit) ; au premier hub NEUF, le puits descend (ou
-- monte) jusqu'au bon niveau, ce qui ne coute que quelques blocs.
function K.ajusterNiveau()
  if not etat.nomade then return end
  local nom = K.reseauActif()
  if nom == "profond" then return end
  local p = (K.reseauxRanges().profond or {}).niveau
  if not p then return end
  local cible = K.niveauCalcule(nom, p)
  if cible == etat.niveau then return end
  local ok, err = allerAxe("y", cible)
  if not ok then
    journal("Reglage du niveau impossible : " .. tostring(err))
    return
  end
  journal(("Niveau du reseau %s corrige : y = %d -> %d"):format(nom, etat.niveau, cible))
  etat.niveau = cible
  etat.pasReseau = 0
  etat.geo = nil
  sauver()
end

function K.changerReseau(nom, raison)
  if nom == K.reseauActif() then return end
  local ranges = K.reseauxRanges()
  local niveauNouveau = K.niveauReseau(nom)
  local actif = { niveau = etat.niveau, tunnel = etat.tunnel, etape = etat.etape,
                  bras = etat.bras, tour = etat.tour, fait = etat.fait,
                  hub = etat.hub, hx = etat.hx, hz = etat.hz, ox = etat.ox, oz = etat.oz }
  local autre = ranges[nom]
  if not autre then
    autre = { niveau = niveauNouveau, tunnel = K.GALERIE_TUNNEL, etape = 0 }
    if etat.nomade then
      -- mineuse nomade : le nouveau reseau a son premier hub ici, au-dessus
      -- ou au-dessous du hub actuel (le puits qu'elle vient de creuser)
      local cx, cz = K.centreHub()
      autre.tunnel = K.limiteBras(1)
      autre.hub, autre.hx, autre.hz, autre.ox, autre.oz = 0, cx, cz, cx, cz
    end
  end
  ranges[K.reseauActif()] = actif
  ranges[nom] = nil
  etat.niveau, etat.tunnel, etat.etape = autre.niveau, autre.tunnel, autre.etape
  etat.bras, etat.tour, etat.fait = autre.bras, autre.tour, autre.fait
  etat.hub, etat.hx, etat.hz, etat.ox, etat.oz = autre.hub, autre.hx, autre.hz, autre.ox, autre.oz
  K.normaliserBras()
  etat.reseau = nom
  etat.pasReseau = 0
  etat.sansMinerai = 0
  etat.vides = 0
  sauver()
  journal(("Reseau %s (niveau y = %d, etape %d / %d) : %s"):format(
    nom, etat.niveau, etat.etape, nbEtapes(), tostring(raison)))
end

-- Longueur d'un bras (tunnel depuis le puits) au tour `tour`.
function K.limiteBras(tour)
  return K.LIMITE_BRAS + K.RALLONGE_BRAS * ((tour or 1) - 1)
end

-- Bras et tour du reseau actif. etat.fait[b] = longueur deja minee du bras b.
-- Un ancien etat (un seul tunnel vers l'avant, parfois deja tres long) devient
-- le bras 1 : ses noeuds finis comptent, et s'il a deja la longueur du tour,
-- on passe au bras suivant.
function K.normaliserBras()
  if etat.plan ~= "galeries" or not etat.infini then return end
  if etat.bras then etat.fait = etat.fait or {} ; return end
  etat.bras, etat.tour, etat.fait = 1, 1, {}
  local fini = 3 * math.floor((etat.etape or 0) / etapesParNoeud())
  if fini >= K.limiteBras(1) then
    etat.fait[1] = fini
    K.prochainBras()
  else
    etat.tunnel = K.limiteBras(1)
    sauver()
  end
end

-- Le bras actif est fini : passe au suivant (avant, droite, arriere, gauche,
-- puis un nouveau tour : chaque bras est rallonge de K.RALLONGE_BRAS, ce qui
-- reprend ses branches la ou elles s'etaient arretees). Un bras deja assez
-- long est saute ; le bras arriere est saute si les galeries passeraient
-- dans la ferme des perles.
function K.prochainBras()
  etat.fait[etat.bras] = math.max(etat.fait[etat.bras] or 0, math.min(etat.tunnel, K.limiteBras(etat.tour)))
  local ancien = etat.bras
  for _ = 1, 40 do
    etat.bras = etat.bras + 1
    if etat.bras > 4 then
      -- mineuse nomade : plus de rallonge, un nouveau tronc plus loin
      if etat.nomade then K.nouveauHub(); return end
      etat.bras = 1; etat.tour = etat.tour + 1
    end
    local L = K.limiteBras(etat.tour)
    local fait = etat.fait[etat.bras] or 0
    -- le bras arriere du hub de la base passe sous la ferme des perles
    local cx, cz = K.centreHub()
    local saute = etat.bras == 3 and etat.niveau > K.NIVEAU_MAX_ARRIERE and cx == 0 and cz == 1
    if fait < L and not saute then
      etat.tunnel = L
      etat.etape = fait > 0 and K.etapesBras(etat.bras, fait) or 0
      sauver()
      journal(("Bras %s termine : je passe au bras %s (tour %d, %d blocs, %d etapes)")
        :format(K.NOMS_BRAS[ancien], K.NOMS_BRAS[etat.bras], etat.tour, L, nbEtapes()))
      return
    end
  end
end

-- A la base : change de reseau si le besoin l'exige.
function K.choisirReseau()
  if not (etat.plan == "galeries" and etat.infini and etat.niveau) then return end
  local voulu, raison = K.reseauVoulu()
  local actif = K.reseauActif()
  etat.parois = (raison == "diamants")     -- sonde des parois : voir K.parois
  sauver()
  local depuis = etat.pasReseau or 0
  if actif == "haut" and voulu == "haut" and raison == "charbon"
      and depuis >= K.ETAPES_ALTERNE then
    voulu, raison = "profond", "alternance (charbon rare en haut)"
  end
  if actif == "or" and voulu == "or" and depuis >= K.ETAPES_ALTERNE then
    voulu, raison = "profond", "alternance (or rare, retour au fond)"
  end
  if actif ~= "profond" and voulu == actif and (etat.sansMinerai or 0) >= K.ETAPES_STERILE then
    voulu, raison = "profond", "rien trouve en " .. (etat.sansMinerai or 0) .. " etapes (grotte ?)"
  end
  -- 3 diamants trouves au fond et fer a chercher : on monte tout de suite
  -- (sans attendre ETAPES_MIN, qui ne sert qu'a eviter les allers-retours)
  local monteAussitot = actif == "profond" and voulu == "haut" and raison == "fer"
  if voulu == actif or (depuis < K.ETAPES_MIN and not monteAussitot) then return end
  if voulu == "haut" and raison == "charbon" and depuis < K.ETAPES_ALTERNE then return end
  K.changerReseau(voulu, raison or "plus rien a chercher en haut")
end

-- Le puits : descend de case en case jusqu'a la roche-mere (ou jusqu'au
-- niveau demande), puis fixe le niveau des galeries.

-- ---------------------------------------------------------------------
-- Mineuse nomade (coffre Ender Storage)
--
-- Au lieu de rentrer a la base quand l'inventaire est plein ou que le
-- carburant baisse, la mineuse porte un coffre Ender (mod Ender Storage) :
-- elle le pose sur place (au-dessus d'elle), y vide son stock, y prend du
-- charbon, puis le casse et le reprend. Le coffre jumeau (meme couleur) est
-- a la base, ou quelqu'un le vide dans le depot et y met du charbon :
-- aucun trajet. Les deux coffres partagent leur contenu.
-- Quand les quatre bras d'un hub (« tronc ») sont finis, elle creuse jusqu'au
-- hub suivant (grille en spirale) et recommence, sans fin.
-- Activation : `pionniere nomade` (elle doit porter un coffre Ender).
-- ---------------------------------------------------------------------
K.COFFRE_ENDER = "enderstorage:ender_chest"
K.MONTEE_FOND_NOMADE = 9   -- mineuse nomade : fond du puits + 9 (la pionniere : + 5)
K.CIBLE_NOMADE = 2000      -- carburant vise a chaque echange (25 charbons)
K.RESERVE_NOMADE = 20      -- carburant gardé en plus du prochain trajet
K.ATTENTE_ECHANGE = 30     -- s entre deux regards au coffre quand il n'y a rien
K.PILES_MAX_ECHANGE = 14   -- piles sorties du coffre au plus par echange

function K.estCoffreEnder(nom)
  return nom == K.COFFRE_ENDER
    or (nom:match("^enderstorage:") ~= nil and nom:find("chest", 1, true) ~= nil)
end

function K.slotCoffreEnder()
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and K.estCoffreEnder(d.name) then return s end
  end
end

-- Fait en sorte d'avoir n coffres Ender sur la tortue, en reprenant au depot
-- ce qui manque (la pionniere les y laisse). Seulement a la base (0, 0, 0).
-- Renvoie le nombre porte.
function K.sortirCoffreEnder(n)
  local function porte() return compterInventaire(K.estCoffreEnder) end
  if porte() >= n then return porte() end
  if not (etat.x == 0 and etat.y == 0 and etat.z == 0) then return porte() end
  for nom, k in pairs(contenuDepot()) do
    if K.estCoffreEnder(nom) and k > 0 and porte() < n then
      prendreDuDepot(nom, n - porte())
    end
  end
  turtle.select(1)
  return porte()
end

function K.coffreEnderDessus()
  local ok, bloc = turtle.inspectUp()
  return ok and bloc and K.estCoffreEnder(bloc.name) or false
end

-- Espace entre deux hubs : les bras (longueur LIMITE_BRAS) et leurs branches
-- (GALERIE_BRANCHE) ne se touchent jamais.
function K.espaceHub()
  return etat.espaceHub or (2 * (K.LIMITE_BRAS + K.GALERIE_BRANCHE) + 3)
end

-- Hub n (0 = le puits de la base) : spirale carree autour du hub 0, chaque
-- hub touche le precedent par un cote. Renvoie le centre (x, z) dans le
-- repere de la base.
function K.centreHubN(n)
  local i, j = 0, 0
  local dirs = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
  local d, long, fait, deux = 1, 1, 0, 0
  for _ = 1, n do
    i, j = i + dirs[d][1], j + dirs[d][2]
    fait = fait + 1
    if fait == long then
      fait = 0
      d = d % 4 + 1
      deux = deux + 1
      if deux == 2 then deux = 0; long = long + 1 end
    end
  end
  local g = K.espaceHub()
  return (etat.ox or 0) + i * g, (etat.oz or 1) + j * g
end


-- Change de reseau (niveau) a la fin d'un tronc : va au centre du hub, creuse
-- le puits jusqu'au niveau de l'autre reseau, echange les etats (K.changerReseau)
-- et rejoint le hub ou elle s'etait arretee dans ce reseau. Renvoie true si fait.
function K.changerNiveauNomade(voulu)
  local cx, cz = K.centreHub()
  local ok, err = K.allerGalerie(cx, etat.y, cz)
  if not ok then journal("Changement de niveau impossible : " .. tostring(err)) return false end
  local cible = K.niveauReseau(voulu)
  journal(("Changement de niveau : reseau %s (y = %d)"):format(voulu, cible))
  ok, err = K.allerGalerie(cx, cible, cz)
  if not ok then
    journal("Puits vers l'autre niveau impossible : " .. tostring(err))
    -- elle reste ou elle est : le reseau actuel reprend (hub suivant)
    return false
  end
  K.changerReseau(voulu, "voeu de la gardienne : " .. voulu)
  -- son hub dans ce reseau n'est pas forcement ici
  local hx, hz = K.centreHub()
  if hx ~= etat.x or hz ~= etat.z then
    etat.transit = { n = etat.hub or 0, x = hx, z = hz, reprise = true }
    sauver()
    return K.allerHub()
  end
  return true
end

-- Le niveau voulu par la gardienne si la mineuse doit en changer maintenant
-- (voeu different du reseau actif, ETAPES_MIN passees, carburant pour le
-- trajet), sinon nil.
function K.voeuMineuse()
  local voulu = etat.voeuNiveau or (etat.voeuHaut and "haut") or "profond"
  if voulu == K.reseauActif() or (etat.pasReseau or 0) < K.ETAPES_MIN then return nil end
  if not carburantIllimite() and turtle.getFuelLevel() < K.CARBURANT_NIVEAU then return nil end
  return voulu
end
K.CARBURANT_NIVEAU = 600      -- carburant minimal pour changer de niveau (puits)

-- Les quatre bras du hub sont finis : prepare le trajet vers le hub suivant.
function K.nouveauHub()
  -- fin de tronc : echange (le coffre jumeau dit s'il faut du fer, voir
  -- K.voeuHaut), puis changement de niveau si le besoin a change
  K.echangeEnder("fin de tronc")
  local voulu = K.voeuMineuse()
  if voulu then
    etat.bras = 4          -- le bras 4 reste « fini » : au retour, hub suivant
    if K.changerNiveauNomade(voulu) then return end
  end
  local n = (etat.hub or 0) + 1
  local x, z = K.centreHubN(n)
  etat.transit = { n = n, x = x, z = z }
  sauver()
  journal(("Tronc termine : je creuse vers le hub %d (x=%d, z=%d)"):format(n, x, z))
  K.allerHub()
end

-- Creuse jusqu'au centre du hub en cours de transit (reprenable). Le hub
-- precedent et le suivant sont voisins dans la grille : une seule ligne droite.
-- Ecrit au journal ce que la tortue porte a chaque redemarrage : une tortue
-- sans controleur de chunks equipe s'arrete des que son chunk est decharge
-- (loin de la base), et repart seulement quand un joueur s'en approche.
function K.journalMateriel()
  local function nom(f)
    local ok, it = pcall(f)
    return (ok and it and it.name or "rien"):gsub("^[%w_]+:", "")
  end
  local g = turtle.getEquippedLeft and nom(turtle.getEquippedLeft) or "?"
  local d = turtle.getEquippedRight and nom(turtle.getEquippedRight) or "?"
  local sac = false
  for i = 1, 16 do
    local it = turtle.getItemDetail(i)
    if it and it.name:find("chunk", 1, true) then sac = true end
  end
  local chunky = (g:find("chunk", 1, true) or d:find("chunk", 1, true)) and true or false
  if etat and etat.nomade and etat.sansBase then
    -- le repere de la mineuse n'est pas celui de la base : origine au berceau
    -- (0, 0, -4 de la base), avant a l'oppose de la base, droite = gauche de la base
    journal(("Repere : le mien (origine au berceau, avant a l'oppose de la base). Repere de la base : x=%d y=%d z=%d"):format(
      -(etat.x or 0), etat.y or 0, -4 - (etat.z or 0)))
  end
  journal(("Demarrage : equipe gauche=%s droite=%s, controleur de chunks %s%s, carburant %d"):format(
    g, d, chunky and "equipe" or (sac and "dans le sac (pas equipe)" or "ABSENT"),
    (not chunky and etat and etat.nomade and (math.abs(etat.x or 0) > 100 or math.abs(etat.z or 0) > 100))
      and " : loin de la base, elle s'arrete des que le chunk est decharge" or "",
    carburantIllimite() and -1 or turtle.getFuelLevel()))
end

function K.allerHub()
  local tr = etat.transit
  if not tr then return true end
  local ancienX, ancienZ = K.centreHub()
  -- d'abord au centre de l'ancien hub (dans ses galeries), sauf si deja sur
  -- la ligne de liaison
  local surLigne = (etat.z == ancienZ and etat.z == tr.z) or (etat.x == ancienX and etat.x == tr.x)
  if not surLigne and not tr.reprise then
    local ok, err = K.allerGalerie(ancienX, etat.y, ancienZ)
    if not ok then return K.echec("Transit impossible (" .. tostring(err) .. ")") end
  end
  local pas = 0
  while etat.x ~= tr.x or etat.z ~= tr.z do
    pas = pas + 1
    if pas % 50 == 1 then
      journal(("Transit vers le hub %d : x=%d z=%d, il reste %d blocs, carburant %d"):format(
        tr.n or 0, etat.x, etat.z, math.abs(tr.x - etat.x) + math.abs(tr.z - etat.z),
        carburantIllimite() and -1 or turtle.getFuelLevel()))
    end
    local axe, cible
    if etat.x ~= tr.x then axe, cible = "x", etat.x + (tr.x > etat.x and 1 or -1)
    else axe, cible = "z", etat.z + (tr.z > etat.z and 1 or -1) end
    local raison = K.raisonEchange(0, etat.y, 0, 1)
    if raison then K.echangeEnder(raison) end
    local ok, err = allerAxe(axe, cible)
    if not ok then
      if not K.echec("Transit : " .. tostring(err)) then return false end
    else
      creuserCellule()
    end
  end
  if tr.reprise then
    -- retour a un reseau deja commence : son hub et sa progression sont gardes
    etat.transit = nil
    sauver()
    journal(("Retour au hub %d du reseau %s (x=%d z=%d, y=%d)"):format(
      etat.hub or 0, K.reseauActif(), etat.x, etat.z, etat.y))
    return true
  end
  etat.hub, etat.hx, etat.hz = tr.n, tr.x, tr.z
  etat.transit = nil
  etat.bras, etat.tour, etat.fait = 1, 1, {}
  etat.tunnel = K.limiteBras(1)
  etat.etape = 0
  sauver()
  K.ajusterNiveau()
  journal(("Nouveau tronc : hub %d en x=%d z=%d, niveau y=%d"):format(etat.hub, etat.hx, etat.hz, etat.niveau))
  return true
end

-- Faut-il echanger avec le coffre ? Renvoie la raison, ou nil. (x, y, z) est
-- la prochaine case a atteindre. Les dechets partent d'abord sur place.
function K.raisonEchange(x, y, z, cout)
  if not etat.nomade then return nil end
  if slotsLibres() < SEUIL_JETER then
    compacter()
    jeterInutiles()
  end
  if slotsLibres() < SLOTS_LIBRES_MIN then return "inventaire plein" end
  if carburantIllimite() then return nil end
  local besoin = (cout or K.coutGalerie(etat.x, etat.y, etat.z, x, y, z)) + K.RESERVE_NOMADE
  if turtle.getFuelLevel() < besoin then
    refaireLePleinInventaire(besoin + 100)       -- le charbon et la lave trouves d'abord
    if turtle.getFuelLevel() < besoin then
      etat.besoinCarburant = besoin
      return "carburant bas"
    end
  end
  return nil
end

-- Vide le stock dans le coffre (au-dessus). Renvoie le nombre d'items qui
-- n'ont pas pu entrer (coffre plein).
function K.deposerDansEnder()
  local garde, reste = {}, 0
  for slot = 1, 16 do
    local d = turtle.getItemDetail(slot)
    if d and not K.estCoffreEnder(d.name) and not estPoubelle(d.name) then
      local max = GARDER[d.name] or 0
      local deja = garde[d.name] or 0
      local aDeposer = math.max(0, d.count - math.max(0, max - deja))
      garde[d.name] = deja + (d.count - aDeposer)
      if aDeposer > 0 then
        turtle.select(slot)
        turtle.dropUp(aDeposer)
        local apres = turtle.getItemDetail(slot)
        if apres and apres.name == d.name then
          reste = reste + math.max(0, apres.count - (d.count - aDeposer))
        end
      end
    end
  end
  turtle.select(1)
  return reste
end

-- Sort du charbon du coffre et le brule jusqu'a `cible`. Le reste (autres
-- piles sorties en passant, charbon en trop) est remis au depot suivant.
function K.prendreDansEnder(cible)
  if carburantIllimite() then return end
  for _ = 1, K.PILES_MAX_ECHANGE do
    if turtle.getFuelLevel() >= cible then break end
    local slot
    for s = 1, 16 do if turtle.getItemCount(s) == 0 then slot = s; break end end
    if not slot then break end
    turtle.select(slot)
    local n = math.min(64, math.ceil((cible - turtle.getFuelLevel()) / 80))
    if not turtle.suckUp(n) then break end
    local d = turtle.getItemDetail(slot)
    if d and (estCombustible(d.name) or d.name == "minecraft:lava_bucket") then
      while turtle.getFuelLevel() < cible and turtle.getItemCount(slot) > 0 do
        if not turtle.refuel(1) then break end
      end
    end
  end
  turtle.select(1)
end

-- Le Geo Scanner que la gardienne a mis dans le coffre jumeau : la mineuse le
-- sort du coffre (au-dessus) a l'echange. turtle.suckUp prend la 1re case :
-- on y amene d'abord le scanner (pushItems du coffre vers lui-meme, comme
-- prendreDuDepot). Sans effet si elle en a deja un. Renvoie true si recu.
function K.prendreObjetEnder(nom, message)
  local ok, liste = pcall(peripheral.call, "top", "list")
  if not ok or type(liste) ~= "table" then return false end
  local k
  for s, it in pairs(liste) do
    if it.name == nom and (not k or s < k) then k = s end
  end
  if not k then return false end
  if k ~= 1 then
    if liste[1] then
      local ok2, taille = pcall(peripheral.call, "top", "size")
      local libre
      for s = 2, (ok2 and taille or 27) do
        if not liste[s] then libre = s; break end
      end
      if not libre then return false end
      if not pcall(peripheral.call, "top", "pushItems", "top", 1, 64, libre) then return false end
    end
    if not pcall(peripheral.call, "top", "pushItems", "top", k, 1, 1) then return false end
  end
  local slot
  for i = 1, 16 do
    if turtle.getItemCount(i) == 0 then slot = i; break end
  end
  if not slot then return false end
  turtle.select(slot)
  local pris = turtle.suckUp(1)
  turtle.select(1)
  if pris then journal(message) end
  return pris
end

function K.prendreScannerEnder()
  if K.aScanner() then return false end
  return K.prendreObjetEnder(K.SCANNER, "Geo Scanner recu par le coffre Ender")
end

-- Controleur de chunks equipe ou dans l'inventaire ?
K.CONTROLEUR = "advancedperipherals:chunk_controller"
-- La mineuse sans controleur le demande a la gardienne : elle depose une
-- cobbled deepslate (qu'elle garde une de cote, GARDER) dans le coffre Ender.
K.MARQUEUR_CONTROLEUR = "minecraft:cobbled_deepslate"
function K.demanderControleur()
  if K.aControleur() then return end
  local ok, liste = pcall(peripheral.call, "top", "list")
  if ok and type(liste) == "table" then
    for _, it in pairs(liste) do
      if it.name == K.MARQUEUR_CONTROLEUR then return end    -- deja demande
    end
  end
  local slot = trouverItem(K.MARQUEUR_CONTROLEUR)
  if not slot then return end
  turtle.select(slot)
  if turtle.dropUp(1) then
    journal("Pas de controleur de chunks : j'en demande un a la gardienne (coffre Ender)")
    signaler("sans controleur de chunks : demande a la gardienne", true)   -- le central le voit
  end
  turtle.select(1)
end
function K.aControleur()
  for _, c in ipairs({ "Left", "Right" }) do
    local n = K.nomEquipe(c)
    if n and n:find("chunk", 1, true) then return true end
  end
  return trouverItem(K.CONTROLEUR) ~= nil
end

-- Mineuse sans controleur de chunks : en prend un dans le coffre Ender (envoye
-- par la gardienne) et l'equipe. Sans lui, elle s'arrete des que son chunk est
-- decharge (loin de la base).
function K.prendreControleurEnder()
  if K.aControleur() then return false end
  if not K.prendreObjetEnder(K.CONTROLEUR, "Controleur de chunks recu par le coffre Ender") then
    return false
  end
  radio.restaurer()
  return true
end

-- Le voeu de la gardienne : des cobblestones dans le coffre. 1 = « il faut du
-- fer, va au niveau haut », 2 = « il faut de l'or, va au niveau de l'or ».
-- La mineuse ne depose jamais de cobblestone (elle en garde 64 et jette le
-- reste), donc c'est sans ambiguite. nil : illisible. 3 de plus = « assez de
-- redstone au depot, laisse son minerai » (2e valeur). Une mineuse d'avant le 25
-- dec. lirait « or » : mettre a jour les deux tortues ensemble.
K.MARQUEUR_HAUT = "minecraft:cobblestone"
K.VOEUX = { [0] = "profond", [1] = "haut", [2] = "or" }
function K.lireVoeu()
  local ok, liste = pcall(peripheral.call, "top", "list")
  if not ok or type(liste) ~= "table" then return nil end
  local n = 0
  for _, it in pairs(liste) do
    if it.name == K.MARQUEUR_HAUT then n = n + (it.count or 1) end
  end
  return K.VOEUX[math.min(n % 3, 2)], n >= 3
end

-- Echange complet avec le coffre Ender, a l'endroit ou elle se trouve. Chaque
-- etape est notee dans etat.echange (reprise apres un redemarrage, meme coffre
-- pose) : pose -> echange -> reprise. Attend (et previent le central) tant qu'il
-- n'y a ni place ni charbon.
function K.echangeEnder(raison)
  etat.echange = etat.echange or "pose"
  etat.raisonEchange = raison or etat.raisonEchange or "?"
  sauver()
  journal("Echange avec le coffre Ender : " .. tostring(etat.raisonEchange))
  if etat.echange == "pose" then
    compacter()
    jeterInutiles()
    refaireLePleinInventaire(K.CIBLE_NOMADE)    -- charbon et lave trouves
    if not K.coffreEnderDessus() then
      local slot = K.slotCoffreEnder()
      while not slot do
        journal("Je n'ai plus de coffre Ender : j'attends qu'on m'en rende un")
        sleep(60)
        slot = K.slotCoffreEnder()
      end
      for essai = 1, 10 do
        if turtle.detectUp() then creuserHaut() end
        turtle.select(slot)
        if turtle.placeUp() then break end
        turtle.attackUp()
        if essai == 10 then
          turtle.select(1)
          journal("Impossible de poser le coffre ici : j'attends")
          sleep(K.ATTENTE_ECHANGE)
        end
        sleep(0.5)
      end
      turtle.select(1)
    end
    etat.echange = "echange"
    sauver()
  end
  if etat.echange == "echange" or etat.echange == "attente" then
    local voeu, redstone = K.lireVoeu()
    if voeu ~= nil then
      etat.voeuNiveau, etat.voeuHaut = voeu, nil
      etat.redstonePleine = redstone or nil
    end
    local tours = 0
    while true do
     K.deposerDansEnder()
      K.prendreScannerEnder()
      K.prendreControleurEnder()
      K.prendreDansEnder(K.CIBLE_NOMADE)
      reste = K.deposerDansEnder()            -- autres piles sorties, charbon en trop
      local libre = slotsLibres() >= SLOTS_LIBRES_MIN + 1
      local carburantOk = carburantIllimite() or turtle.getFuelLevel() >= (etat.besoinCarburant or 0)
      if libre and carburantOk and reste == 0 then
        K.demanderControleur()
        break
      end
      -- rien a faire : le coffre est plein ou sans charbon. Elle attend.
      etat.echange = "attente"
      sauver()
      tours = tours + 1
      local msg
      if not carburantOk then
        msg = ("J'attends du charbon dans le coffre Ender (carburant %d, il m'en faut %d)")
          :format(turtle.getFuelLevel(), etat.besoinCarburant or 0)
      else
        msg = "Le coffre Ender est plein : j'attends qu'on le vide"
      end
      if tours % 10 == 1 then journal(msg) else signaler(msg) end
      sleep(K.ATTENTE_ECHANGE)
    end
    etat.echange = "reprise"
    sauver()
  end
  if etat.echange == "reprise" then
    if K.coffreEnderDessus() then turtle.digUp() end
    if not K.slotCoffreEnder() then turtle.select(1); turtle.suckUp() end
    if not K.slotCoffreEnder() then
      etat.sansCoffre = true
      journal("ALERTE : je n'ai pas repris mon coffre Ender")
    end
  end
  etat.echange, etat.besoinCarburant, etat.raisonEchange = nil, nil, nil
  sauver()
  return true
end


-- ---------------------------------------------------------------------
-- Relève : la pionniere devient gardienne de la base
--
-- Quand l'usine a fabrique la mineuse (K.ROLES_BASE), la pionniere ne mine
-- plus : elle reste a la base (fours, sable, central, usine...) et sert le
-- coffre Ender jumeau, pose derriere le berceau en (0, 0, -5), qu'elle
-- atteint par le couloir du dessus (comme pour fabriquer une tortue). A
-- chaque service elle le vide (son contenu va au depot, aux fours...) puis
-- y remet du charbon EN TETE, pour que la mineuse le trouve d'abord.
-- ---------------------------------------------------------------------
K.Z_JUMEAU = -5
K.CHARBON_JUMEAU = 128     -- charbon laisse au jumeau pour la mineuse
K.PAS_JUMEAU = 300         -- s entre deux services du jumeau

function K.releveFaite()
  if etat.nomade or not etat.base then return false end
  local u = lireUsine()
  return u.roles ~= nil and u.roles.mineuse ~= nil
end

-- Cede un controleur de chunks (celui de la pionniere si equipe) et un
-- coffre Ender a la tortue neuve, posee juste en dessous.
function K.dotationMineuse()
  local s = K.slotCoffreEnder()
  if s and (turtle.getItemCount(s) >= 1) then
    turtle.select(s)
    turtle.dropDown(1)
  else
    journal("Pas de coffre Ender pour la mineuse : elle ne pourra pas echanger")
  end
  local function slotControleur()
    for i = 1, 16 do
      local d = turtle.getItemDetail(i)
      if d and d.name:find("chunk", 1, true) then return i end
    end
  end
  if not slotControleur() then
    -- le controleur de la pionniere est equipe : on le retire
    for _, c in ipairs({ "left", "right" }) do
      local f = (c == "left") and turtle.getEquippedLeft or turtle.getEquippedRight
      local ok, it = pcall(f)
      if ok and it and it.name and it.name:find("chunk", 1, true) then
        local vide
        for i = 1, 16 do if turtle.getItemCount(i) == 0 then vide = i; break end end
        if vide then
          turtle.select(vide)
          if c == "left" then turtle.equipLeft() else turtle.equipRight() end
        end
        break
      end
    end
  end
  if not slotControleur() then avoir(K.CONTROLEUR, 1) end   -- sinon, celui du depot
  local c = slotControleur()
  if c then
    turtle.select(c)
    turtle.dropDown(1)
    journal("Controleur de chunks cede a la mineuse")
  else
    -- la mineuse part sans : la gardienne lui en enverra un par le coffre Ender
    etat.controleurManque = true
    sauver()
    journal("ALERTE : pas de controleur de chunks pour la mineuse (ni sur moi ni au depot) : elle s'arretera loin de la base")
  end
  turtle.select(1)
  radio.equiper()          -- le modem reprend la place libre
end

-- Sort un controleur de chunks (le sien, equipe ou non, sinon celui du depot)
-- pour le coffre jumeau. Renvoie l'emplacement, ou nil.
function K.sortirControleur()
  local function slot()
    for i = 1, 16 do
      local d = turtle.getItemDetail(i)
      if d and d.name:find("chunk", 1, true) then return i end
    end
  end
  -- le controleur equipe (le sien, ou un neuf que l'etabli vient de remettre)
  local function retirer()
    if slot() then return end
    for _, c in ipairs({ "left", "right" }) do
      local f = (c == "left") and turtle.getEquippedLeft or turtle.getEquippedRight
      local ok, it = pcall(f)
      if ok and it and it.name and it.name:find("chunk", 1, true) then
        for i = 1, 16 do
          if turtle.getItemCount(i) == 0 then
            turtle.select(i)
            if c == "left" then turtle.equipLeft() else turtle.equipRight() end
            break
          end
        end
        break
      end
    end
  end
  retirer()
  if not slot() then avoir(K.CONTROLEUR, 1) end
  if not slot() then
    local ok, raison = K.fabriquerControleur()
    if not ok and raison ~= etat.raisonControleur then
      etat.raisonControleur = raison
      sauver()
      journal("Controleur de chunks pour la mineuse : " .. tostring(raison))
    elseif ok then
      etat.raisonControleur = nil
    end
    retirer()
  end
  turtle.select(1)
  return slot()
end

function K.allerJumeau()
  sortieAtelier()
  local ok, err = allerAtelier(1)
  if ok then ok, err = allerAxe("z", K.Z_JUMEAU) end
  if ok then ok, err = allerAxe("x", 0) end
  return ok, err
end

-- Un service du jumeau (pose au premier passage). Renvoie true, ou false et la
-- raison.
-- Depose exactement n cobblestones sous elle (coffre jumeau), en plusieurs
-- piles au besoin : une ancienne cobblestone seule dans une case ne suffit
-- pas pour un voeu de 2. Renvoie le nombre pose.
function K.poserVoeu(n)
  local pose = 0
  for i = 1, 16 do
    local d = turtle.getItemDetail(i)
    if pose < n and d and d.name == K.MARQUEUR_HAUT then
      turtle.select(i)
      local k = math.min(n - pose, d.count)
      if turtle.dropDown(k) then pose = pose + k end
    end
  end
  turtle.select(1)
  return pose
end

function K.jumeauService()
  if not etat.jumeau and not K.slotCoffreEnder() then K.sortirCoffreEnder(1) end
  if not etat.jumeau and not K.slotCoffreEnder() then
    return false, "pas de coffre Ender pour le jumeau (le 2e du kit)"
  end
  -- charbon pour la mineuse, sans affamer les fours
  local dispo = inventaire("top") and (compterDans("top", estCombustible) or 0) or 0
  local n = math.max(0, math.min(K.CHARBON_JUMEAU, dispo - RESERVE_FOURS))
  if n > 0 then prendreCharbon(n) end
  -- de quoi la mineuse a-t-elle besoin ? (le depot est ici, pas chez elle)
  local voulu = K.reseauVoulu(etat.voeuMineuse or "profond")
  if voulu ~= (etat.voeuMineuse or "profond") then
    journal("La mineuse devrait miner au niveau " .. voulu)
  end
  etat.voeuMineuse = voulu
  sauver()
  -- le controleur de chunks pour la mineuse, pris ici (le depot est a portee)
  if etat.controleurManque and not etat.controleurPose then K.sortirControleur() end
  local ok, err = K.allerJumeau()
  local raison
  if ok then
    local vu, bloc = turtle.inspectDown()
    if not (vu and bloc and K.estCoffreEnder(bloc.name)) then
      local s = K.slotCoffreEnder()
      if not s then
        raison = "plus de coffre Ender pour le jumeau"
      else
        if vu then creuserBas() end
        turtle.select(s)
        if turtle.placeDown() then
          etat.jumeau = true
          sauver()
          journal("Coffre Ender jumeau pose derriere le berceau (0, 0, -5)")
          K.jalon("Coffre Ender jumeau pose")
        else
          raison = "impossible de poser le coffre jumeau"
        end
        turtle.select(1)
      end
    end
  end
  if ok and not raison then
    -- le scanner pose au service precedent a-t-il ete pris par la mineuse ?
    if etat.scannerPose then
      -- (sur elle : un service coupe apres l'avoir sorti du coffre ; elle le remet)
      local reste = compterDans("bottom", estNom(K.SCANNER))
      if reste == 0 and not trouverItem(K.SCANNER) then
        etat.scannerLivre, etat.scannerPose = true, nil
        sauver()
        journal("Geo Scanner livre : la mineuse l'a pris dans le coffre Ender")
        K.jalon("Geo Scanner livre a la mineuse")
      end
    end
    -- le controleur de chunks pose au service precedent a-t-il ete pris ?
    if etat.controleurPose then
      local reste = compterDans("bottom", estNom(K.CONTROLEUR))
      if reste == 0 then
        if K.aControleur() then
          -- un service coupe l'a ressorti du coffre (il est sur elle, parfois
          -- re-equipe) : il sera renvoye
          etat.controleurPose = nil
          sauver()
        else
          etat.controleurManque, etat.controleurPose = nil, nil
          sauver()
          journal("Controleur de chunks livre : la mineuse l'a pris dans le coffre Ender")
        end
      end
    end
    local marqueurAvant = compterInventaire(estNom(K.MARQUEUR_CONTROLEUR))
    -- tout sortir (tant qu'il reste de la place)
    while slotsLibres() >= 3 do
      local s
      for i = 1, 16 do if turtle.getItemCount(i) == 0 then s = i; break end end
      turtle.select(s)
      if not turtle.suckDown() then break end
    end
    turtle.select(1)
    -- la mineuse a-t-elle demande un controleur de chunks ?
    local demande = compterInventaire(estNom(K.MARQUEUR_CONTROLEUR)) > marqueurAvant
    if demande and not etat.controleurManque then
      etat.controleurManque = true
      sauver()
      journal("La mineuse n'a pas de controleur de chunks : je lui en envoie un")
    end
    -- vide : le scanner (s'il n'est pas encore parti), puis le charbon
    -- (en tete du coffre)
    if (compterDans("bottom", function() return true end) or 1) == 0 then
      if etat.scannerFait and not etat.scannerLivre then
        local sc = trouverItem(K.SCANNER)
        if sc then
          turtle.select(sc)
          if turtle.dropDown(1) then
            etat.scannerPose = true
            sauver()
            journal("Geo Scanner pose dans le coffre jumeau")
          end
          turtle.select(1)
        end
      end
      if etat.controleurManque then
        local cs = trouverItem(K.CONTROLEUR)
        if cs then
          turtle.select(cs)
          if turtle.dropDown(1) then
            etat.controleurPose = true
            sauver()
            journal("Controleur de chunks pose dans le coffre jumeau pour la mineuse")
          end
          turtle.select(1)
          radio.equiper()
        else
          journal("Controleur de chunks : aucun a envoyer (ni sur moi ni au depot)")
        end
      end
      local reste = K.CHARBON_JUMEAU
      for i = 1, 16 do
        local d = turtle.getItemDetail(i)
        if reste > 0 and d and estCombustible(d.name) then
          turtle.select(i)
          local k = math.min(reste, d.count)
          if turtle.dropDown(k) then reste = reste - k end
        end
      end
      -- le voeu : une cobblestone du coffre veut dire « niveau haut »
      local signe = ({ haut = 1, ["or"] = 2 })[voulu] or 0
      -- jamais un signe a moitie pose : il voudrait dire autre chose
      if etat.redstonePleine and compterInventaire(estNom(K.MARQUEUR_HAUT)) >= signe + 3 then signe = signe + 3 end
      if signe > 0 then
        local pose = K.poserVoeu(signe)
        if pose ~= signe then
          journal(("Voeu : %d cobblestone(s) posee(s) dans le jumeau"):format(pose))
        end
      end
      turtle.select(1)
    end
  end
  local okFin, retourOk = finSortie(ok and not raison, raison or err)
  if not retourOk then return false, "retour du jumeau impossible" end
  if not ok then return false, tostring(err) end
  if raison then return false, raison end
  deposer()
  return true
end

function K.garder()
  etat.gardienne = true
  etat.mode = "base"
  etat.role = "ateliere"
  sauver()
  journal("Gardienne de la base : la mineuse nomade prend le relais")
  local tours = 0
  while true do
    if tours % 3 == 0 then passageBase() end
    local ok, raison = K.jumeauService()
    if not ok and raison ~= etat.raisonJumeau then
      etat.raisonJumeau = raison
      sauver()
      journal("Coffre jumeau : " .. tostring(raison))
    elseif ok then
      etat.raisonJumeau = nil
    end
    tours = tours + 1
    local reste = K.PAS_JUMEAU
    while reste > 0 do
      sleep(math.min(60, reste))
      reste = reste - 60
      signaler()
    end
  end
end

-- Echec en galeries. Hors `pionniere base` : on rentre et le chantier
-- s'arrete (false). Avec : on rentre, on fait le passage a la base (fours,
-- carburant...), on attend VEILLE_ATTENTE s et on reessaie (true) : les
-- ressources manquantes arrivent avec le temps (charbon de bois...).
function K.echec(message)
  if not etat.infini then terminer(message) return false end
  if etat.nomade then
    -- nomade : jamais de retour a la base, elle reessaie sur place
    journal(message .. " : je reessaie dans " .. K.ATTENTE_ECHANGE .. " s")
    sleep(K.ATTENTE_ECHANGE)
    return true
  end
  journal(message .. " : je rentre et je reessaie dans " .. K.VEILLE_ATTENTE .. " s")
  local ok = K.retourBase()
  if ok then
    passageBase()
    if etat.mode == "retour" then
      etat.mode = etat.reprise or "minage"
      etat.reprise = nil
      sauver()
    end
  end
  sleep(K.VEILLE_ATTENTE)
  return true
end

function K.creuserPuits()
  etat.mode = "puits"
  sauver()
  journal("Puits en cours")
  while true do
    if etat.niveau and etat.y <= etat.niveau then break end
    etat.puitsY = etat.y - 1
    local ok, err = true, nil
    local raisonEch = etat.nomade and K.raisonEchange(0, etat.puitsY, 1)
    if raisonEch then
      K.echangeEnder(raisonEch)
    elseif not etat.nomade and doitRentrer(0, etat.puitsY, 1) then
      ok, err = voyageALaBase()
      if ok and etat.gardienne then return false end   -- la relève est faite : elle reste a la base
      if not ok then
        if not etat.infini then print("Bloquee en rentrant : " .. tostring(err)) return false end
        if not K.echec("Retour impossible (" .. tostring(err) .. ")") then return false end
        ok, err = true, nil
      end
    end
    if ok then ok, err = K.allerGalerie(0, etat.y - 1, 1) end
    if not ok then
      if err == "roche-mere" and not etat.niveau then
        -- la mineuse nomade mine 4 blocs plus haut que la pionniere : ses
        -- galeries ne recoupent pas celles du premier reseau
        etat.niveau = etat.y + (etat.nomade and K.MONTEE_FOND_NOMADE or K.MONTEE_FOND)
        break
      end
      if not K.echec("Arret du puits (" .. tostring(err) .. ")") then return false end
    elseif etat.y % 20 == 0 then
      journal(("Puits : y = %d"):format(etat.y))
    end
  end
  etat.niveau = math.min(etat.niveau or etat.y, -3)
  etat.puitsY = nil
  etat.mode = "minage"
  sauver()
  journal(("Puits termine, galeries au niveau y = %d (%d etapes)"):format(etat.niveau, nbEtapes()))
  K.jalon("Premier puits termine", "galeries a y = " .. etat.niveau)
  return true
end

-- Apres l'etape i : la case a-t-elle ete avancee sans creuser (vide) ? Une
-- suite de cases vides = grotte : on saute les branches du noeud, ou le reste
-- de la branche. Les parois, le sol et le plafond restent regardes par
-- K.flancs / K.sondeParois a chaque case.
function K.suiteGrotte(i, genre, j, creuses0)
  local debut = (genre == "tunnel" and j == 0)
    or (genre == "branche" and (j == 3 or j == 3 + etat.branche))
  if debut then etat.vides = 0 end
  if (etat.creuses or 0) ~= creuses0 then
    etat.vides = 0
    etat.grotteDite = nil
    return
  end
  etat.vides = (etat.vides or 0) + 1
  if etat.etape ~= i then return end      -- deja saute (Geo Scanner)
  if genre == "noeud" and etat.vides >= K.VIDE_NOEUD then
    etat.etape = i + 2 * etat.branche
    if not etat.grotteDite then
      journal(("Grotte : branches sautees (x=%d z=%d)"):format(etat.x, etat.z))
      etat.grotteDite = true
    end
  elseif genre == "branche" and etat.vides >= K.VIDE_BRANCHE then
    etat.etape = K.finBranche(i, j)
    journal(("Grotte : branche laissee (x=%d z=%d)"):format(etat.x, etat.z))
  end
end

function K.minerGaleries()
  if etat.mode == "sable" then
    finSable(true)
    etat.mode = "retour"
    sauver()
  end
  if etat.mode == "atelier" then
    local ok, err = rentrerAtelier()
    if not ok then print("Bloquee dans l'atelier : " .. err) return end
    etat.mode = "retour"
    sauver()
  end
  if etat.eau then K.finirEau() end      -- eau versee avant un redemarrage : la reprendre
  if etat.gardienne then return K.garder() end
  if etat.mode == "retour" then
    local ok, err = voyageALaBase()
    if not ok then return terminer("Retour impossible : " .. tostring(err)) end
    if etat.gardienne then return K.garder() end
  end
  if etat.mode == "puits" and not K.creuserPuits() then
    if etat.gardienne then return K.garder() end
    return
  end
  K.normaliserBras()
  if etat.nomade then
    -- reprise apres un redemarrage : echange ou transit interrompu
    if etat.echange then K.echangeEnder() end
    if etat.transit and not K.allerHub() then return end
  end
  while true do
    while etat.etape < nbEtapes() do
      if etat.filon then K.suivreFilon(nil, nil, true) end   -- detour interrompu par un redemarrage
      local i = etat.etape + 1
      local x, y, z, genre, j = K.etapeGalerie(i)
      local pret = true
      local raisonEch = etat.nomade and K.raisonEchange(x, y, z)
      if raisonEch then
        K.echangeEnder(raisonEch)
      elseif not etat.nomade and doitRentrer(x, y, z) then
        local avant = K.reseauActif()
        local ok, err = voyageALaBase()
        if etat.gardienne then return K.garder() end
        if K.reseauActif() ~= avant then pret = false end   -- autre reseau : on recalcule l'etape
        if not ok then
          if not etat.infini then
            print("Bloquee en rentrant : " .. tostring(err))
            return
          end
          K.echec("Retour impossible (" .. tostring(err) .. ")")
        end
      end
      -- repere de l'etape, sauve : une etape reprise apres un redemarrage garde
      -- le sien (la case est deja creusee, ce n'est pas du vide)
      if not (etat.repere and etat.repere[1] == i) then
        etat.repere = { i, etat.creuses or 0 }
        sauver()
      end
      local creuses0 = etat.repere[2]
      if pret then
        local ok, err = K.allerGalerie(x, y, z)
        if not ok then
          if genre == "branche" and err ~= "panne de carburant" then
            journal(("Branche abandonnee (%s) en x=%d z=%d"):format(tostring(err), x, z))
            etat.etape = K.finBranche(i, j)
            sauver()
          elseif not K.echec("Arret du chantier (" .. tostring(err) .. ")") then
            return
          end
        else
          creuserCellule()
          local geo = (genre == "tunnel" or genre == "noeud") and K.geoActif()
          if K.LATERAL then
            if genre ~= "noeud" then K.flancs(K.cotesFlancs(genre))
            elseif geo and etat.geoF0 then K.flancs(K.cotesFlancs("tunnel")) end
            K.sondeParois()
          end
          if geo then K.geoApres() end
          etat.etape = i
          -- guidee par le scanner : plus de branches a l'aveugle, on saute
          -- celles du noeud (le reste du tronc se fait avec des detours cibles)
          if geo and genre == "noeud" and K.geoGuide() then
            etat.etape = i + 2 * etat.branche
          end
          etat.pasReseau = (etat.pasReseau or 0) + 1
          etat.sansMinerai = (etat.sansMinerai or 0) + 1
          K.suiteGrotte(i, genre, j, creuses0)
          sauver()
          if i % 50 == 0 then
            journal(("Etape %d / %d, carburant %s"):format(i, nbEtapes(), tostring(turtle.getFuelLevel())))
          end
        end
      end
    end
    if not etat.infini then break end
    -- bras fini : on passe au suivant, puis, apres les quatre, a un tour de
    -- plus (chaque bras rallonge de K.RALLONGE_BRAS blocs)
    K.prochainBras()
  end
  terminer("Galeries terminees !")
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

-- La mineuse nomade n'a pas de base : son role (fichier /role) suffit.
function K.estMineuse()
  if not fs.exists("/role") then return false end
  local f = fs.open("/role", "r")
  local r = f.readAll()
  f.close()
  return (r or ""):match("%S+") == "mineuse"
end

radioPermise = not CENTRAL or not CENTRAL_MODEM or centralFini() or K.estMineuse()
if radioPermise then radio.equiper() end

local args = { ... }

-- pionniere journal [n] : les n dernieres lignes du journal (20 par defaut).
-- Le fichier complet se lit avec `edit journal` (et `edit journal.old`).
function K.afficherJournal(n)
  local lignes = {}
  for _, nom in ipairs({ K.JOURNAL_FICHIER .. ".old", K.JOURNAL_FICHIER }) do
    if fs.exists(nom) then
      local f = fs.open(nom, "r")
      while true do
        local l = f.readLine()
        if not l then break end
        lignes[#lignes + 1] = l
      end
      f.close()
    end
  end
  if #lignes == 0 then print("Journal vide.") return end
  for i = math.max(1, #lignes - n + 1), #lignes do print(lignes[i]) end
end

if args[1] == "journal" then
  K.afficherJournal(tonumber(args[2]) or 20)
  return
end

-- pionniere jalons : les grandes etapes de la partie, avec leur date.
if args[1] == "jalons" then
  if radio.afficherJalons then radio.afficherJalons()
  else print("Jalons indisponibles (radio.lua absent : tape 'maj').") end
  return
end

if args[1] == "annuler" then
  fs.delete(FICHIER_ETAT); fs.delete(FICHIER_ETAT .. ".tmp")
  print("Chantier oublie.")
  return
end

-- pionniere atelier : fabrique et pose les fours, puis cuit tout ce qui
-- attend dans le coffre a cuire et rentre les produits, jusqu'a la fin.
local function bouclerAtelier()
  if etat.mode == "sable" then finSable(true) end
  if etat.mode == "atelier" then
    local ok, err = rentrerAtelier()
    if not ok then print("Bloquee dans l'atelier : " .. err) return end
    etat.mode = "base"
    sauver()
  end
  attendreCuisson()
  -- veille : elle reste a la base et repasse toutes les VEILLE_ATTENTE s
  -- (buches de la bucheronne a cuire, sable a recolter, etc.)
  while etat.veille do
    sleep(K.VEILLE_ATTENTE)
    attendreCuisson()
  end
  orienter(0)
  fs.delete(FICHIER_ETAT)
end

-- pionniere central : atelier + fabrication et pose de l'ordinateur
-- central, en attendant la cuisson de la stone et du verre si besoin.
local function bouclerCentral()
  if etat.mode == "sable" then finSable(true) end
  if etat.mode == "atelier" then
    local ok, err = rentrerAtelier()
    if not ok then print("Bloquee dans l'atelier : " .. err) return end
    etat.mode = "base"
    sauver()
  end
  for _ = 1, 240 do
    passageBase()
    if centralFini() then
      local c = lireCentral()
      print(("Ordinateur central pose et allume (#%s), derriere"):format(tostring(c.id)))
      print("le coffre de depot. Son lecteur est juste derriere lui.")
      if c.modem then print("Modem sans fil pose sur son cote gauche.") end
      break
    end
    if centralPose() and not etat.centralAttendre then
      print("Ordinateur central pose, mais pas encore son modem :")
      print(tostring(etat.raisonCentral))
      break
    end
    if (etat.fours or 0) == 0 then
      print("Pas de four : il me faut un etabli et 32 cobblestone.")
      break
    end
    if not etat.centralAttendre then
      print("Arret. Raison ci-dessus.")
      break
    end
    if etat.sansCombustible then
      print("Les fours manquent de charbon : mets-en dans le")
      print("coffre du haut, puis relance 'pionniere central'.")
      break
    end
    journal(("Prochain passage dans %d s"):format(ATTENTE_ATELIER))
    sleep(ATTENTE_ATELIER)
  end
  orienter(0)
  fs.delete(FICHIER_ETAT)
end

-- pionniere gps : fabrique et pose les 4 hotes GPS (un par passage), en
-- attendant la cuisson de la stone et du verre si besoin.
local function bouclerGps()
  if etat.mode == "sable" then finSable(true) end
  if etat.mode == "atelier" then
    local ok, err = rentrerAtelier()
    if not ok then print("Bloquee dans l'atelier : " .. err) return end
    etat.mode = "base"
    sauver()
  end
  for _ = 1, 240 do
    passageBase()
    if K.gpsFini() then
      print("Constellation GPS en place : 4 hotes au-dessus de la base.")
      break
    end
    if not etat.gpsAttendre then
      print("Arret : " .. tostring(etat.raisonGps or "voir le journal"))
      break
    end
    journal(("Prochain passage dans %d s"):format(ATTENTE_ATELIER))
    sleep(ATTENTE_ATELIER)
  end
  orienter(0)
  fs.delete(FICHIER_ETAT)
end

-- pionniere tortue [role] : fabrique une Mining Turtle et la pose dans le
-- berceau, en attendant la cuisson de la stone et du verre si besoin.
local function bouclerTortue()
  if etat.mode == "sable" then finSable(true) end
  if etat.mode == "atelier" then
    local ok, err = rentrerAtelier()
    if not ok then print("Bloquee dans l'atelier : " .. err) return end
    etat.mode = "base"
    sauver()
  end
  local derniere
  for _ = 1, 240 do
    passageBase()
    if (etat.fours or 0) == 0 then
      print("Pas de four : il me faut un etabli et 32 cobblestone.")
      break
    end
    local ok, raison, attendre = fabriquerTortue(etat.role or K.ROLE_TORTUE)
    if ok then
      deposer()
      print(("Tortue %s #%s posee derriere le lecteur (0, 0, -4) et allumee.")
        :format(etat.role or K.ROLE_TORTUE, tostring(raison)))
      print("La disquette lui installe son programme au demarrage.")
      break
    end
    if raison ~= derniere then journal("Usine : " .. tostring(raison)); derniere = raison end
    if not attendre then
      deposer()
      print("Arret. Raison ci-dessus.")
      break
    end
    if etat.sansCombustible then
      print("Les fours manquent de charbon : mets-en dans le")
      print("coffre du haut, puis relance 'pionniere tortue'.")
      break
    end
    journal(("Prochain passage dans %d s"):format(ATTENTE_ATELIER))
    sleep(ATTENTE_ATELIER)
  end
  orienter(0)
  fs.delete(FICHIER_ETAT)
end

-- pionniere base : toute la mise en place, puis la production sans fin.
--   1. a chaque passage a la base : atelier (etabli, 4 fours), sable,
--      ordinateur central + modem (cobblestone minee si besoin) ;
--   2. puis minage en galeries SANS FIN (tunnel prolonge quand le reseau est
--      epuise). A chaque retour a la base (inventaire plein, carburant bas),
--      elle fabrique aussi les tortues : bucheronne (charbon renouvelable), puis fermiere, des
--      que le depot a le fer et les diamants (K.usineBase).
-- Tout est repris tel quel apres un redemarrage (etat sur disque, plus
-- `usine` et `base_central` pour ce qui est deja fabrique). Ce qui manque
-- se cherche ou s'attend, jamais un abandon.
function K.commencerGaleries()
  etat.type = nil
  etat.plan = "galeries"
  etat.tunnel = K.limiteBras(1)
  etat.branche = K.GALERIE_BRANCHE
  etat.bras, etat.tour, etat.fait = 1, 1, {}
  etat.niveau = nil
  etat.profondeur = 1000
  etat.etape = 0
  etat.mode = "puits"
  etat.infini = true
  sauver()
  journal(("Base en place : galeries sans fin, tunnel %d, branches %d, carburant %s")
    :format(etat.tunnel, etat.branche, tostring(turtle.getFuelLevel())))
  miner()
end

function K.bouclerBase()
  if etat.mode == "sable" then finSable(true) end
  if etat.mode == "atelier" then
    local ok, err = rentrerAtelier()
    if not ok then print("Bloquee dans l'atelier : " .. err) return end
    etat.mode = "base"
    sauver()
  end
  local derniere
  while not centralFini() do
    passageBase()
    if centralFini() then break end
    -- au tout debut : ni four ni cobblestone, donc pas de verre ni de
    -- stone. Elle mine d'abord de quoi faire les fours.
    local aMiner = (etat.fours or 0) == 0
      and compterInventaire(estNom(K.COBBLE)) < 8 * NB_FOURS
    if aMiner then
      local ok, err = minerCobble()
      if ok then passageBase() else journal("Cobblestone : " .. tostring(err)) end
      if centralFini() then break end
    end
    local msg = tostring(etat.raisonCentral or "cuisson en cours")
    if msg ~= derniere then journal("Central : " .. msg); derniere = msg end
    if K.nouveau() then
      -- la redstone du central est au fond : elle descend des que la surface est
      -- finie, et le central se fait a un retour (passageBase)
      local s = etat.surface
      s.tours = (s.tours or 0) + 1
      sauver()
      if not etat.centralAttendre and K.surfaceFaite() then break end
    end
    sleep((etat.centralAttendre or K.nouveau()) and ATTENTE_ATELIER or K.VEILLE_ATTENTE)
  end
  if K.nouveau() and not etat.surface.fini then
    etat.surface.fini = true
    K.noterSurface()
  end
  if centralFini() then
    journal(("Ordinateur central pose et allume (#%s)"):format(tostring(lireCentral().id)))
  else
    journal("Surface finie : je descends chercher la redstone, les diamants, le fer et le cuivre")
  end
  K.commencerGaleries()
end

-- ---------------------------------------------------------------------
-- Verification du kit au premier depart de `pionniere base`
-- Indispensable : elle attend que ce soit ajoute puis reverifie.
-- Facultatif : simple avertissement. Messages courts, en ASCII (l'ecran
-- de la tortue affiche mal les accents).
-- ---------------------------------------------------------------------
K.ATTENTE_KIT = 10

-- Premier depart = aucune trace d'une base deja avancee (ni central, ni
-- sabliere, ni usine) : plus tard le kit est consomme, rien a verifier.
function K.premierDepart()
  return not (fs.exists(K.FICHIER_CENTRAL) or fs.exists(K.FICHIER_SABLIERE)
    or fs.exists(K.FICHIER_USINE))
end

local function nomEquipe(test)
  for _, f in ipairs({ turtle.getEquippedLeft, turtle.getEquippedRight }) do
    if f then
      local ok, it = pcall(f)
      if ok and it and it.name and test(it.name) then return true end
    end
  end
  return false
end

-- Renvoie deux listes de lignes : manque (indispensable), avert (facultatif).
-- Doit etre appelee a la base, tortue tournee vers le coffre a cuire.
-- Le kit peut etre dans le coffre de depot (demande de Frank, 23 dec.) : trop
-- d'objets pour l'inventaire. Quatre objets doivent etre SUR la tortue : etabli,
-- poubelle, seau, modem sans fil (et le controleur de chunks s'il n'est pas
-- equipe). Tout le reste vient du depot au moment du besoin (avoir()).
-- Prend ce qui manque sur la tortue au depot ; renvoie le nombre d'objets pris.
function K.kitDuDepot()
  local function contient(motif) return function(n) return n:find(motif, 1, true) ~= nil end end
  local sur = {
    { function(n) return n == "minecraft:crafting_table" end,
      function() return coteEtabli() ~= nil or nomEquipe(contient("crafting")) or nomEquipe(contient("workbench")) end },
    { estPoubelle, poubelleSous },
    { estNom("minecraft:bucket"), function() return false end },
    { contient("wireless_modem"), function() return nomEquipe(contient("modem")) end },
    { contient("chunk_controller"), function() return nomEquipe(contient("chunk")) end },
  }
  orienter(2)
  if not inventaire("front") then return 0 end
  local pris = 0
  for _, r in ipairs(sur) do
    if compterInventaire(r[1]) == 0 and not r[2]() then
      local ok, contenu = pcall(peripheral.call, "front", "list")
      local nom
      if ok and type(contenu) == "table" then
        for _, it in pairs(contenu) do if r[1](it.name) then nom = it.name; break end end
      end
      if nom and prendreDuDepot(nom, 1) > 0 then
        pris = pris + 1
        journal("Kit : " .. nom .. " pris au depot")
      end
    end
  end
  -- Sable du kit : une ou deux piles sur la tortue, que deposer() met au coffre
  -- a cuire (comme avant, quand le kit etait dans l'inventaire).
  local sable = compterInventaire(estSable)
  for _, nom in ipairs({ "minecraft:sand", "minecraft:red_sand" }) do
    while sable < 128 and slotsLibres() > 2 do
      local n = prendreDuDepot(nom, math.min(64, 128 - sable))
      if n == 0 then break end
      sable = sable + n
      pris = pris + 1
      journal(("Kit : %d %s pris au depot"):format(n, nom))
    end
  end
  return pris
end

function K.bilanKit()
  local manque, avert = {}, {}
  local function contient(motif) return function(n) return n:find(motif, 1, true) ~= nil end end
  local function exiger(libelle, a, mini, voulu)
    local ligne = ("%s %d/%d"):format(libelle, a, voulu)
    if a < mini then manque[#manque + 1] = ligne
    elseif a < voulu then avert[#avert + 1] = ligne end
  end

  -- coffres de la base (la tortue finit tournee vers le coffre a cuire)
  orienter(2)
  local avecDepot = function(test)       -- sur la tortue + dans le coffre de depot
    return compterInventaire(test) + (compterDans("front", test) or 0)
  end
  if not inventaire("front") then manque[#manque + 1] = "coffre de depot DERRIERE moi" end
  local lot = {                          -- comptes faits tant qu'elle regarde le depot
    perle = avecDepot(contient("ender_pearl")),
    table = avecDepot(estNom("minecraft:crafting_table")),
    chunk = avecDepot(contient("chunk_controller")),
    chargeur = avecDepot(estNom(K.CHARGEUR)),
    tendril = avecDepot(contient("tendril_seed")),
    canne = avecDepot(estNom(K.CANNE)),
    oeuf = avecDepot(estNom("minecraft:sheep_spawn_egg")),
    papier = avecDepot(estNom(K.DISQUETTE)) + avecDepot(estNom(K.PAPIER)),
    outil = avecDepot(estNom(K.LINKING_TOOL)),
    pousse = avecDepot(estNom(K.POUSSE)),
    eau = avecDepot(estNom(K.SEAU_EAU)),
    broyeur = avecDepot(estNom(K.BROYEUR)),
    solaire = avecDepot(estNom(K.SOLAR)),
    cable = avecDepot(estNom(K.CABLE)),
  }
  local controleur = K.depotControleur()
  orienter(1)
  local charbon = compterInventaire(estCombustible)
  if inventaire("top") then
    charbon = charbon + (compterDans("top", estCombustible) or 0)
  else
    manque[#manque + 1] = "coffre de charbon AU-DESSUS"
  end
  exiger("Coal", charbon, 64, 256)
  if lot.table < 1 and not (nomEquipe(contient("crafting")) or nomEquipe(contient("workbench"))
      or nomEquipe(contient("crafty"))) then
    manque[#manque + 1] = "Crafting Table (1)"
  end
  exiger("Ender Pearl", lot.perle, 1, 16)
  -- 3 cannes au moins : le papier du Floppy Disk, donc du central
  local colonie = K.colonie()
  exiger("Sugar Cane", lot.canne, colonie and 1 or lot.papier > 0 and 0 or 3, 12)
  if colonie then                         -- ce que le site n'a peut-etre pas
    exiger("Oak Sapling", lot.pousse, 4, 64)
    exiger("Water Bucket", lot.eau, 2, 2)
    exiger("Crusher", lot.broyeur, 1, 1)
    exiger("Solar Generator", lot.solaire, 1, 3)
    exiger("Basic Universal Cable", lot.cable, 1, 3)
  end
  exiger("Ender Tendril Seed", lot.tendril, 0, 4)
  if lot.chargeur < 1 and not (etat and etat.chargeur) then
    avert[#avert + 1] = "Chunk Loader (1, sinon tape le /forceload de la base)"
  end
  if lot.chunk < 1 and not nomEquipe(contient("chunk")) then
    avert[#avert + 1] = "Chunk Controller (1)"
  end
  if lot.oeuf < 1 then avert[#avert + 1] = "Sheep Spawn Egg (1, sinon je chercherai un mouton)" end
  if controleur and lot.outil < 1 then
    avert[#avert + 1] = "Linking Tool (depot deja en Storage Controller)"
  end
  return manque, avert
end

-- Affiche le bilan ; attend (sauf `tantPis`) que l'indispensable soit la.
function K.verifierKit(tantPis)
  print("Verification du kit de depart...")
  local derniere
  while true do
    K.kitDuDepot()
    local manque, avert = K.bilanKit()
    local resume = table.concat(manque, "|") .. "#" .. table.concat(avert, "|")
    if resume ~= derniere then
      derniere = resume
      if #manque > 0 then
        print("INDISPENSABLE, il manque :")
        for _, l in ipairs(manque) do print(" - " .. l) end
      end
      if #avert > 0 then
        print("Facultatif (je continue sans) :")
        for _, l in ipairs(avert) do print(" - " .. l) end
      end
      if #manque == 0 and #avert == 0 then print("Kit complet.") end
      if #manque > 0 and not tantPis then
        print("Mets-les dans le coffre de depot (ou")
        print("mon inventaire) : je reverifie seule.")
        print("(Ctrl+T pour quitter)")
      end
    end
    if #manque == 0 or tantPis then
      if #manque > 0 then print("Je continue quand meme (tant-pis).") end
      return
    end
    sleep(K.ATTENTE_KIT)
  end
end

-- pionniere nomade [arret] : la mineuse ne rentre plus a la base. Elle echange
-- avec son coffre Ender (voir « Mineuse nomade »). A taper quand elle est en
-- minage (Ctrl+T pour l'arreter d'abord) : elle reprend aussitot.
-- `arret` : retour au mode normal, seulement tant qu'elle est au premier hub.
function K.lancerNomade()
  etat = charger()
  if not (etat and etat.plan == "galeries" and etat.infini) then
    print("Il faut le minage de `pionniere base` en cours (galeries).")
    return
  end
  verifierMouvementInterrompu()
  if args[2] == "arret" then
    if (etat.hub or 0) > 0 then
      print("Trop loin de la base (hub " .. etat.hub .. ") : impossible.")
      return
    end
    etat.nomade = nil
    sauver()
    print("Mode nomade arrete : elle rentrera a la base.")
    return
  end
  if etat.mode ~= "minage" then
    print("Elle n'est pas en minage (mode " .. tostring(etat.mode) .. ") : attends,")
    print("ou ramene-la a la base, puis retape 'pionniere nomade'.")
    return
  end
  if not (K.slotCoffreEnder() or  K.coffreEnderDessus()) then
    print("Il me faut un coffre Ender (Ender Storage) dans mon inventaire.")
    return
  end
  etat.nomade = true
  etat.espaceHub = etat.espaceHub or
    2 * (K.limiteBras(etat.tour or 1) + (etat.branche or K.GALERIE_BRANCHE)) + 3
  sauver()
  journal(("Mode nomade : plus de retour a la base (hub %d, espace %d)")
    :format(etat.hub or 0, etat.espaceHub))
  miner()
  return
end
if args[1] == "nomade" then K.lancerNomade() return end

-- pionniere mineuse : mineuse nomade neuve, posee par l'usine dans le berceau
-- (lancee par mineuse.lua). Son repere a pour origine le berceau ; le
-- lecteur de disquette du central est voisin : elle s'oriente avec lui (elle
-- creuse a l'oppose de la base).
function K.lancerMineuse()
  if charger() then
    print("Un chantier est deja en cours : 'pionniere reprendre'.")
    return
  end
  if not aUnePioche() then print("Il me faut une pioche !") return end
  local dirBase
  for _ = 0, 3 do
    if peripheral.hasType("front", "drive") then dirBase = true; break end
    turtle.turnRight()
  end
  -- face au lecteur (ou, sans lecteur, dans le sens de depart)
  etat = { x = 0, y = 0, z = 0, dir = dirBase and 2 or 0, role = "mineuse",
    sansBase = true, nomade = true }
  if not dirBase then
    print("Pas de lecteur de disquette voisin : je pars dans ce sens.")
  end
  orienter(0)
  sauver()
  installerStartup()
  journal("Mineuse nomade nee : puits, puis galeries sans fin avec le coffre Ender")
  K.jalon("Mineuse au travail")
  K.commencerGaleries()
  return
end
if args[1] == "mineuse" then K.lancerMineuse() return end
if args[1] == "controleur" then
  -- a lancer sur la gardienne (Ctrl+T, puis `pionniere reprendre`) : la
  -- mineuse n'a pas de controleur de chunks, la gardienne lui en envoie un
  etat = charger()
  if not etat then print("Aucun chantier en cours.") return end
  etat.controleurManque, etat.controleurPose = true, nil
  sauver()
  print("Controleur de chunks a envoyer a la mineuse au prochain service du coffre jumeau.")
  print("Relance : pionniere reprendre")
  return
end

if args[1] == "laine" then
  -- essai sans nouvelle partie (Ctrl+T, puis `pionniere reprendre`) : la
  -- gardienne va tondre un mouton et fabrique 2 Ender Chests de plus
  etat = charger()
  if not etat then print("Aucun chantier en cours.") return end
  if not etat.base then print("Seulement avec 'pionniere base'.") return end
  etat.laineEssai = args[2] ~= "arret" or nil
  etat.raisonCoffres = nil
  if not etat.laineEssai then etat.obsidienneVoulue = nil end
  sauver()
  if args[2] ~= "arret" and fs.exists(K.FICHIER_LAINE) then fs.delete(K.FICHIER_LAINE) end
  print(etat.laineEssai and "Essai : laine puis 2 Ender Chests au prochain passage." or "Essai de laine annule.")
  print("Relance : pionniere reprendre")
  return
end

function K.essaiObsidienne()
  -- essai sur place, avec une tortue sans chantier : une source de lave dessous,
  -- la case derriere libre, un Water Bucket et une cobblestone sur elle
  if charger() then print("Un chantier est deja en cours : utilise une autre tortue.") return end
  if not aUnePioche() then print("Il me faut une pioche !") return end
  etat = { x = 0, y = -20, z = 0, dir = 0, plan = "galeries", mode = "minage", sansBase = true,
    profondeur = 1000, obsidienneVoulue = compterInventaire(estNom(K.OBSIDIENNE)) + 1 }
  if K.obsidienne() then creuserBas() end
  local ok = K.manqueObsidienne() == 0
  local eau = trouverItem(K.SEAU_EAU) ~= nil
  fs.delete(FICHIER_ETAT)
  print(ok and "Obsidian : recoltee." or "Obsidian : rien (lave source dessous ? Water Bucket ? cobblestone ?)")
  print(eau and "Seau d'eau : repris." or "Seau d'eau : absent.")
end
if args[1] == "cuivre" then
  etat = charger()
  if not (etat and etat.mode == "base" and not etat.mouvement and etat.x == 0 and etat.y == 0 and etat.z == 0) then
    print("Seulement sur la gardienne au repos a la base")
    print("(Ctrl+T), puis 'pionniere reprendre'.")
    return
  end
  calibrer()
  deposer()
  K.essaiCuivre()
  print("Tape 'pionniere reprendre' pour relancer.")
  return
end
if args[1] == "obsidienne" then K.essaiObsidienne() return end
if args[1] == "enclos" then K.commandeEnclos(args[2] == "arret") return end

if args[1] == "reprendre" then
  etat = charger()
  if not etat then print("Aucun chantier en cours.") return end
  verifierMouvementInterrompu()
  if etat.poseBase and not K.poserBase() then return end      -- arretee en posant ses coffres
  calibrer()                     -- seulement si elle est a la base
  if etat.type == "atelier" then
    journal("Reprise de l'atelier")
    bouclerAtelier()
    return
  end
  if etat.type == "base" then
    if etat.kitAVerifier then
      K.verifierKit(args[2] == "tant-pis")
      etat.kitAVerifier = nil
      K.jalon("Debut de la base")
      sauver()
    end
    journal("Reprise de la mise en place de la base")
    K.bouclerBase()
    return
  end
  if etat.type == "central" then
    journal("Reprise de l'ordinateur central")
    bouclerCentral()
    return
  end
  if etat.type == "gps" then
    journal("Reprise de la pose des hotes GPS")
    bouclerGps()
    return
  end
  if etat.type == "cannes" then
    journal("Reprise de la sortie Sugar Cane")
    if etat.mode == "sable" then finSable(true) end
    fs.delete(FICHIER_ETAT)
    return
  end
  if etat.type == "creuset" then
    journal("Reprise de l'essai du Crucible")
    if etat.mode == "sable" then finSable(true) elseif etat.mode == "atelier" then finSortie(true) end
    K.essaiCreuset()
    fs.delete(FICHIER_ETAT)
    return
  end
  if etat.type == "tortue" then
    journal("Reprise de l'usine a tortues")
    bouclerTortue()
    return
  end
  if etat.type == "sable" then
    journal("Reprise de la recolte de sable")
    if etat.mode == "sable" then finSable(true) end
    recolterSable(true)
    orienter(0)
    fs.delete(FICHIER_ETAT)
    print("Recolte de sable terminee.")
    return
  end
  journal(("Reprise a l'etape %d / %d"):format(etat.etape, nbEtapes()))
  K.journalMateriel()
  miner()
  return
end

if args[1] == "atelier" then
  if charger() then
    print("Un chantier est deja en cours : l'atelier tourne a")
    print("chaque retour a la base. Sinon 'pionniere annuler'.")
    return
  end
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "atelier", mode = "base",
    veille = args[2] == "veille" or nil }
  calibrer()
  sauver()
  installerStartup()
  orienter(1)
  if not inventaire("front") then
    print("Pose un coffre a DROITE de la tortue (le coffre a cuire).")
    fs.delete(FICHIER_ETAT)
    return
  end
  bouclerAtelier()
  return
end

if args[1] == "central" then
  if charger() then
    print("Un chantier est deja en cours : le central sera pose")
    print("a un retour a la base. Sinon 'pionniere annuler'.")
    return
  end
  if centralFini() then
    print("L'ordinateur central est deja pose (fichier " .. K.FICHIER_CENTRAL .. ").")
    print("Pour le refaire : delete " .. K.FICHIER_CENTRAL)
    return
  end
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "central", mode = "base" }
  calibrer()
  orienter(1)
  if not inventaire("front") then
    print("Pose un coffre a DROITE de la tortue (le coffre a cuire).")
    return
  end
  sauver()
  installerStartup()
  installerPoubelle()
  bouclerCentral()
  return
end

if args[1] == "base" or args[1] == "colonie" then
  if charger() then
    print("Un chantier est deja en cours.")
    print("Tape 'pionniere reprendre' ou 'pionniere annuler'.")
    return
  end
  if not aUnePioche() then print("Il me faut une pioche !") return end
  -- kitAVerifier : si on quitte pendant l'attente du kit, `reprendre`
  -- refait la verification (puis le drapeau disparait).
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "base", mode = "base", base = true,
    kitAVerifier = K.premierDepart() or nil }
  etat.surface = K.lireSurface() or (K.NOUVEAU_DEPART and etat.kitAVerifier and {}) or nil
  if args[1] == "colonie" then
    if not etat.kitAVerifier and not (etat.surface and etat.surface.colonie) then
      print("Une base est deja commencee ici :")
      print("'pionniere base', ou 'pionniere annuler' et 'delete depart'.")
      return
    end
    etat.surface = etat.surface or {}
    etat.surface.colonie = true
  end
  if etat.surface then etat.cuivreManque = true end       -- le Copper Generator des la premiere descente
  calibrer()
  orienter(1)
  if args[1] == "colonie" and not inventaire("front") then
    orienter(0)
    etat.poseBase = true
    K.noterSurface()
    installerStartup()
    if not K.poserBase() then return end
    orienter(1)
  end
  if not inventaire("front") then
    print("Pose un coffre a DROITE de la tortue (le coffre a cuire).")
    return
  end
  -- Premier depart seulement : pas de reprise, pas de base avancee
  -- (le kit est alors consomme). `pionniere base tant-pis` : sans attendre.
  if etat.kitAVerifier then
    K.verifierKit(args[2] == "tant-pis")
    etat.kitAVerifier = nil
    K.jalon("Debut de la base")
  end
  sauver()
  installerStartup()
  installerPoubelle()
  K.bouclerBase()
  return
end

if args[1] == "gps" then
  if charger() then
    print("Un chantier est deja en cours : les hotes GPS seront")
    print("poses a un retour a la base. Sinon 'pionniere annuler'.")
    return
  end
  if K.gpsFini() then
    print("Les hotes GPS sont deja poses (fichier " .. K.FICHIER_GPS .. ").")
    print("Pour recommencer : delete " .. K.FICHIER_GPS)
    return
  end
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "gps", mode = "base" }
  calibrer()
  orienter(1)
  if not inventaire("front") then
    print("Pose un coffre a DROITE de la tortue (le coffre a cuire).")
    return
  end
  sauver()
  installerStartup()
  installerPoubelle()
  bouclerGps()
  return
end

if args[1] == "machines" then
  local ancienEtat = charger()
  if ancienEtat and ancienEtat.type ~= "machines" then
    print("Un chantier est deja en cours : les machines seront")
    print("faites a un retour a la base. Sinon 'pionniere annuler'.")
    return
  end
  etat = ancienEtat or { x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base" }
  calibrer()
  orienter(1)
  if not inventaire("front") then
    print("Pose un coffre a DROITE de la tortue (le coffre a cuire).")
    return
  end
  sauver()
  installerStartup()
  installerPoubelle()
  K.machines(true)
  K.laveGenerateur()
  K.machines(true)
  K.laveGenerateur(true)
  K.solaire()
  K.infuseurService()
  K.chambreService()
  if etat.raisonMachines then print("Machines : " .. etat.raisonMachines) end
  if K.machinesFaites() then print("Generateur a chaleur et infuseur en place.") end
  return
end

if args[1] == "stockage" then
  etat = charger()
  if etat then
    if etat.type ~= "stockage" then
      print("Un chantier est deja en cours : les Drawers seront")
      print("poses a un retour a la base. Sinon 'pionniere annuler'.")
      return
    end
  else
    etat = { x = 0, y = 0, z = 0, dir = 0, type = "stockage", mode = "base" }
  end
  calibrer()
  orienter(1)
  if not inventaire("front") then
    print("Pose un coffre a DROITE de la tortue (le coffre a cuire).")
    return
  end
  sauver()
  installerStartup()
  installerPoubelle()
  if not K.depotControleur() then
    print("Le depot n'est pas un Storage Controller : rien a faire.")
    return
  end
  K.stockage()
  if etat.raisonStock then print("Drawers : " .. etat.raisonStock) end
  print(("Controller : %s cases libres sur %s."):format(tostring((K.libresDepot())), tostring(select(2, K.libresDepot()))))
  return
end

if args[1] == "tortue" then
  if charger() then
    print("Un chantier est deja en cours : finis-le ou")
    print("tape 'pionniere annuler'.")
    return
  end
  local role = args[2] or K.ROLE_TORTUE
  if not role:match("^[%w_]+$") then print("Role invalide : " .. role) return end
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "tortue", mode = "base", role = role }
  calibrer()
  orienter(1)
  if not inventaire("front") then
    print("Pose un coffre a DROITE de la tortue (le coffre a cuire).")
    return
  end
  sauver()
  installerStartup()
  installerPoubelle()
  bouclerTortue()
  return
end

-- pionniere cannes : une sortie Sugar Cane tout de suite (la gardienne le fait
-- toute seule a ses passages a la base).
if args[1] == "cannes" then
  etat = charger()
  if etat and etat.gardienne and etat.mode == "base" and not etat.mouvement
      and etat.x == 0 and etat.y == 0 and etat.z == 0 then
    -- la gardienne au repos (Ctrl+T) : la sortie se fait dans son chantier
    calibrer()
    deposer()
    K.essaiCannes()
    print("Tape 'pionniere reprendre' pour relancer la gardienne.")
    return
  elseif etat then
    print("Un chantier est en cours, et la tortue n'est pas une")
    print("gardienne au repos a la base : 'pionniere reprendre'.")
    return
  end
  if not aUnePioche() then print("Il me faut une pioche !") return end
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "cannes", mode = "base" }
  calibrer()
  orienter(2)
  if not inventaire("front") then print("Pas de depot derriere moi.") return end
  sauver()
  installerStartup()
  installerPoubelle()
  deposer()
  K.essaiCannes()
  fs.delete(FICHIER_ETAT)
  return
end

-- pionniere creuset : fabrique le Porcelain Crucible et coule une Obsidian de
-- plus, sans attendre le minage (essai au labo).
function K.lancerCreuset()
  etat = charger()
  if etat and etat.gardienne and etat.mode == "base" and not etat.mouvement
      and etat.x == 0 and etat.y == 0 and etat.z == 0 then
    -- la gardienne au repos (Ctrl+T) : l'essai se fait dans son chantier
    calibrer()
    deposer()
    K.essaiCreuset()
    print("Tape 'pionniere reprendre' pour relancer la gardienne.")
    return
  elseif etat then
    print("Un chantier est en cours, et la tortue n'est pas une")
    print("gardienne au repos a la base : 'pionniere reprendre'.")
    return
  end
  if not aUnePioche() then print("Il me faut une pioche !") return end
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "creuset", mode = "base" }
  calibrer()
  orienter(2)
  if not inventaire("front") then print("Pas de depot derriere moi.") return end
  sauver()
  installerStartup()
  installerPoubelle()
  deposer()
  K.essaiCreuset()
  fs.delete(FICHIER_ETAT)
end
if args[1] == "creuset" then K.lancerCreuset() return end

-- pionniere sable : recolte le sable autour de la base jusqu'au plafond,
-- sans attendre que le stock baisse.
if args[1] == "sable" then
  if charger() then
    print("Un chantier est deja en cours : la recolte se fait")
    print("toute seule quand le stock baisse. Sinon 'pionniere annuler'.")
    return
  end
  if not aUnePioche() then print("Il me faut une pioche !") return end
  etat = { x = 0, y = 0, z = 0, dir = 0, type = "sable", mode = "base" }
  calibrer()
  orienter(2)
  if not inventaire("front") then
    print("Pas de coffre de depot derriere moi : place-moi a la base.")
    return
  end
  sauver()
  installerStartup()
  installerPoubelle()
  deposer()
  local oublier = args[2] == "oublier"
  if oublier then print("Colonnes sans sable oubliees : je revisite tout.") end
  local sorti, raison = recolterSable(true, oublier)
  if not sorti then
    print("Pas de recolte : " .. tostring(raison) .. ".")
  else
    print("Recolte de sable terminee.")
  end
  orienter(0)
  fs.delete(FICHIER_ETAT)
  return
end

-- pionniere galeries [tunnel [branche [niveau]]] : puits + galeries.
-- niveau : y relatif a la base (negatif) ; par defaut, au-dessus de la
-- roche-mere.
if args[1] == "galeries" then
  if charger() then
    print("Un chantier est deja en cours.")
    print("Tape 'pionniere reprendre' ou 'pionniere annuler'.")
    return
  end
  if not aUnePioche() then print("Il me faut une pioche !") return end
  local tunnel = tonumber(args[2]) or K.GALERIE_TUNNEL
  local branche = tonumber(args[3]) or K.GALERIE_BRANCHE
  local niveau = tonumber(args[4])
  if tunnel < 1 or branche < 1 or (niveau and niveau > -3) then
    print("Usage : pionniere galeries [tunnel [branche [niveau]]]")
    print("        niveau : y relatif a la base, -3 ou moins")
    return
  end
  etat = {
    x = 0, y = 0, z = 0, dir = 0, plan = "galeries",
    tunnel = math.floor(tunnel), branche = math.floor(branche),
    niveau = niveau and math.floor(niveau) or nil,
    profondeur = 1000,          -- creuserCellule : pas de limite
    etape = 0, mode = "puits",
  }
  calibrer()
  orienter(0)
  sauver()
  installerStartup()
  if installerPoubelle() then
    print("Poubelle sous la base : les dechets iront dedans.")
  else
    print("Pas de poubelle sous la base : les dechets seront jetes au sol.")
  end
  journal(("Nouveau chantier : galeries, tunnel %d, branches %d, %d etapes, carburant %s")
    :format(etat.tunnel, etat.branche, nbEtapes(), tostring(turtle.getFuelLevel())))
  miner()
  return
end

local largeur, longueur, profondeur = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
if not (largeur and longueur and profondeur) or largeur < 1 or longueur < 1 or profondeur < 1 then
  print("Usage : pionniere <largeur> <longueur> <profondeur>")
  print("        pionniere galeries [tunnel [branche [niveau]]]")
  print("        pionniere base [tant-pis]  (tout, puis minage sans fin)")
  print("        pionniere colonie [tant-pis]  (pareil, n'importe ou, kit sur moi)")
  print("        pionniere reprendre | annuler | atelier [veille] | sable | central")
  print("        pionniere nomade [arret]   (coffre Ender, plus de retour)")
  print("        pionniere tortue [role]")
  return
end
if not aUnePioche() then
  print("Il me faut une pioche ! Utilise une Mining Turtle,")
  print("ou fabrique une tortue avec une pioche en diamant.")
  return
end
if charger() then
  print("Un chantier est deja en cours.")
  print("Tape 'pionniere reprendre' ou 'pionniere annuler'.")
  return
end

etat = {
  x = 0, y = 0, z = 0, dir = 0,
  largeur = math.floor(largeur), longueur = math.floor(longueur),
  profondeur = math.floor(profondeur),
  etape = 0, mode = "minage",
}
-- base deja montee : la carriere part a l'oppose du coffre de depot,
-- quel que soit le sens dans lequel la tortue a ete laissee
calibrer()
orienter(0)
sauver()
do  -- la recolte de sable evitera la fosse, meme apres ce chantier
  local sab = lireSabliere()
  local c = sab.carriere or { 0, 0 }
  sab.carriere = { math.max(c[1], etat.largeur), math.max(c[2], etat.longueur) }
  ecrireSabliere(sab)
end
installerStartup()
if installerPoubelle() then
  print("Poubelle sous la base : les dechets iront dedans.")
else
  print("Pas de poubelle sous la base : les dechets seront jetes au sol.")
end
journal(("Nouveau chantier %dx%dx%d, %d etapes, carburant %s")
  :format(etat.largeur, etat.longueur, etat.profondeur, nbEtapes(), tostring(turtle.getFuelLevel())))
miner()
