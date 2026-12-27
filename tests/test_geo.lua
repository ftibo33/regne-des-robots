-- Tests du Geo Scanner : calibrage, detours cibles vers les minerais, plus de
-- branches a l'aveugle, livraison par le coffre Ender, fabrication.
-- Lancer depuis la racine du depot : lua tests/test_geo.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function lireFichier(chemin)
  local f = io.open(chemin, "r")
  if not f then return nil end
  local t = f:read("a")
  f:close()
  return t
end

-- Reseau de test : bras de 40, branches de 2
local PROG = os.tmpname() .. "_pionniere.lua"
do
  local t = lireFichier("tortues/pionniere.lua")
  local function sub(a, b)
    local n
    t, n = t:gsub(a, b)
    assert(n == 1, "reglage introuvable : " .. a)
  end
  sub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = 2")
  sub("K%.LIMITE_BRAS = 120", "K.LIMITE_BRAS = 40")
  sub("K%.RALLONGE_BRAS = 60", "K.RALLONGE_BRAS = 3")
  sub("K%.NIVEAU_MAX_ARRIERE = %-16", "K.NIVEAU_MAX_ARRIERE = -2")
  sub("K%.ECART_HAUT = 81", "K.ECART_HAUT = 10")
  sub("K%.ECART_OR = 41", "K.ECART_OR = 5")
  sub("K%.ECART_HAUT_NOMADE = 69", "K.ECART_HAUT_NOMADE = 10")
  sub("K%.ECART_OR_NOMADE = 37", "K.ECART_OR_NOMADE = 5")
  sub("K%.ETAPES_ALTERNE = 600", "K.ETAPES_ALTERNE = 100000")
  sub("K%.ETAPES_MIN = 150", "K.ETAPES_MIN = 3")
  local f = assert(io.open(PROG, "w")); f:write(t); f:close()
end

local SPECIAL = {}     -- blocs a mettre dans le monde : "x,y,z" -> bloc
local function monde(x, y, z)
  local sp = SPECIAL[x .. "," .. y .. "," .. z]
  if sp then return sp end
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:sand", 128 },
  { "minecraft:oak_log", 32 }, { "minecraft:redstone", 5 },
  { "computercraft:disk", 1 }, { "minecraft:ender_pearl", 4 },
  { "endertendril:ender_tendril_seed", 4 }, { "minecraft:oak_sapling", 16 },
  { "enderstorage:ender_chest", 2 },
}

local function base()
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs(KIT) do S.ajouter(it[1], it[2]) end
  S.ajouter("minecraft:diamond", 3)
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
  return S
end

local function etat(S)
  return S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
end
local function libre(S, x, y, z)
  local b = S.bloc(x, y, z)
  return b == nil or b == false
end
local function nbItems(inv, nom)
  local n = 0
  for _, it in pairs(inv) do if it and it.name == nom then n = n + it.count end end
  return n
end

local function auMinage()
  local S = base()
  local e, tours = nil, 0
  repeat
    tours = tours + 1
    S.limiteActions = S.actions + 3000
    -- s'arrete des l'arrivee au minage : le test place ses minerais devant la
    -- tortue et ne doit pas dependre du nombre d'actions du depart
    S.arretSi = function()
      local x = etat(S)
      return x and x.plan == "galeries" and x.niveau and x.mode == "minage" and x.y <= x.niveau
    end
    if tours == 1 then sim.lancer(S, PROG, "base") else sim.lancer(S, PROG, "reprendre") end
    e = etat(S)
  until (e and e.plan == "galeries" and e.niveau and e.mode == "minage" and e.y <= e.niveau) or tours > 80
  assert(e and e.mode == "minage", "pas arrivee au minage")
  return S, e
end

local function jusqua(S, cond, tranches, taille)
  local e
  for _ = 1, tranches do
    S.limiteActions = S.actions + (taille or 2000)
    sim.lancer(S, PROG, "reprendre")
    e = etat(S)
    if e and cond(e, S) then return e, true end
  end
  return e, false
end

local function poser(x, y, z, nom) SPECIAL[x .. "," .. y .. "," .. z] = { name = nom } end

-- Mineuse nomade au niveau n, avec (ou sans) scanner, monde tourne de f0
local function nomade(avecScanner, f0, peupler, preparer)
  local S, e = auMinage()
  local n = e.niveau
  if peupler then peupler(n) end
  S.geoF0 = f0 or 0
  S.ajouter("enderstorage:ender_chest", 2)
  if avecScanner then S.ajouter("advancedperipherals:geo_scanner", 1) end
  S.tortue.gauche = "advancedperipherals:chunk_controller"
  S.ender = { [1] = { name = "minecraft:coal", count = 60 } }
  if preparer then preparer(S) end
  S.limiteActions = S.actions + 800
  sim.lancer(S, PROG, "nomade")
  return S, n
end

print("1. scanner : calibrage, detours cibles, plus de branches a l'aveugle")
do
  SPECIAL = {}
  local n
  local S = nomade(true, 1, function(niveau)
    n = niveau
    -- minerais de part et d'autre du tronc (x = 0, bras avant, a = z - 1)
    poser(4, n, 6, "minecraft:iron_ore"); poser(4, n, 7, "minecraft:iron_ore")   -- filon voisin
    poser(-3, n + 3, 8, "minecraft:diamond_ore")
    poser(2, n - 2, 12, "minecraft:gold_ore")
    poser(6, n, 14, "minecraft:iron_ore"); poser(3, n, 14, "minecraft:lava")     -- lave sur le trajet
    poser(9, n + 8, 10, "minecraft:diamond_ore")                                 -- trop loin (17 > 14)
  end)
  S.geoRefroidit = 2                  -- le scanner « refroidit » : il faut reessayer
  local e, ok = jusqua(S, function(x, s) return s.tortue.z >= 20 end, 400, 40)
  verifier(ok, "elle avance le long du tronc (z " .. tostring(S.tortue.z) .. ")")
  -- laisse finir ce qui est en cours (detour, swap du scanner)
  jusqua(S, function(x, s) return not x.filon and s.tortue.gauche == "advancedperipherals:chunk_controller" and s.tortue.x == 0 end, 60, 5)
  e = etat(S)
  verifier(e.geoF0 == 1, "orientation du monde calibree (f0 = " .. tostring(e.geoF0) .. ")")
  local cobs = 0
  for _, b in pairs(S.blocs) do if b and b.name == "minecraft:cobblestone" then cobs = cobs + 1 end end
  verifier(cobs == 0, "aucune cobblestone du calibrage laissee dans le monde")
  verifier(libre(S, 4, n, 6) and libre(S, 4, n, 7), "le minerai voisin et son filon sont creuses")
  verifier(libre(S, -3, n + 3, 8), "diamant en haut a gauche creuse")
  verifier(libre(S, 2, n - 2, 12), "or en bas a droite creuse")
  verifier(not libre(S, 6, n, 14), "minerai derriere la lave : laisse")
  verifier(S.bloc(3, n, 14).name == "minecraft:lava", "la lave n'a pas ete touchee")
  verifier(not libre(S, 9, n + 8, 10), "minerai trop loin : laisse")
  verifier(not libre(S, 1, n, 4) and not libre(S, -1, n, 4), "les branches du 1er noeud ne sont pas creusees")
  verifier(libre(S, 0, n, 15), "le tronc continue")
  verifier(not e.filon, "plus de detour en cours")
  verifier(S.tortue.x == 0 and S.tortue.y == n, "elle est revenue sur le tronc")
  verifier(S.tortue.gauche == "advancedperipherals:chunk_controller", "le controleur de chunks est remis")
  verifier(S.tortue.droite == "minecraft:diamond_pickaxe", "la pioche n'a pas bouge")
  verifier(nbItems(S.tortue.inv, "advancedperipherals:geo_scanner") == 1, "le scanner est range dans l'inventaire")
  verifier((S.scans or 0) >= 3, "plusieurs scans (" .. tostring(S.scans) .. ")")
  local j = lireFichier(S.dossier .. "/journal") or ""
  verifier(j:find("Scanner calibre", 1, true) ~= nil, "calibrage au journal")
  verifier(j:find("Detour vers", 1, true) ~= nil, "detours au journal")
end

print("2. l'orientation du monde est retrouvee, quelle qu'elle soit")
for f0 = 0, 3 do
  SPECIAL = {}
  local n
  local S = nomade(true, f0, function(niveau)
    n = niveau
    poser(-4, n, 7, "minecraft:coal_ore")
    poser(3, n + 2, 9, "minecraft:iron_ore")
  end)
  local _, ok = jusqua(S, function(x, s) return s.tortue.z >= 12 end, 400, 40)
  local e = etat(S)
  verifier(ok and e.geoF0 == f0, ("monde tourne de %d : f0 = %s"):format(f0, tostring(e.geoF0)))
  verifier(libre(S, -4, n, 7) and libre(S, 3, n + 2, 9), ("monde tourne de %d : minerais creuses"):format(f0))
end

print("3. sans scanner : les branches, comme avant")
do
  SPECIAL = {}
  local S, n = nomade(false, 0)
  local _, ok = jusqua(S, function(x, s) return s.tortue.z >= 12 end, 400, 40)
  verifier(ok, "elle mine")
  verifier(libre(S, 1, n, 4) or libre(S, -1, n, 4), "une branche du 1er noeud est creusee")
  verifier((S.scans or 0) == 0, "aucun scan")
end

print("3b. le controleur de chunks arrive par le coffre Ender, a l'echange, et s'equipe")
do
  SPECIAL = {}
  local S = nomade(false, 2)
  S.ender = { [1] = { name = "minecraft:coal", count = 20 }, [2] = { name = "minecraft:flint", count = 3 },
    [3] = { name = "advancedperipherals:chunk_controller", count = 1 } }
  S.tortue.fuel = 3
  S.limiteActions = S.actions + 1500
  sim.lancer(S, PROG, "reprendre")
  local porte = S.tortue.gauche == "advancedperipherals:chunk_controller" or S.tortue.droite == "advancedperipherals:chunk_controller"
  verifier(porte or nbItems(S.tortue.inv, "advancedperipherals:chunk_controller") == 1, "la mineuse porte le controleur")
  verifier(nbItems(S.ender, "advancedperipherals:chunk_controller") == 0, "il n'est plus dans le coffre")
end

print("3c. sans controleur de chunks, la mineuse le demande (une cobbled deepslate dans le coffre)")
do
  SPECIAL = {}
  local S = nomade(false, 2)
  -- la mineuse n'a plus de controleur (equipe ou dans le sac)
  for i = 1, 16 do
    local it = S.tortue.inv[i]
    if it and it.name == "advancedperipherals:chunk_controller" then S.tortue.inv[i] = nil end
  end
  if S.tortue.gauche == "advancedperipherals:chunk_controller" then S.tortue.gauche = nil end
  if S.tortue.droite == "advancedperipherals:chunk_controller" then S.tortue.droite = nil end
  S.ajouter("minecraft:cobbled_deepslate", 1)
  S.ender = { [1] = { name = "minecraft:coal", count = 20 } }
  S.tortue.fuel = 3
  S.limiteActions = S.actions + 1500
  sim.lancer(S, PROG, "reprendre")
  verifier(nbItems(S.ender, "minecraft:cobbled_deepslate") == 1, "la demande est dans le coffre")
  verifier(nbItems(S.tortue.inv, "minecraft:cobbled_deepslate") == 0, "elle n'en garde plus")
end

print("4. le scanner arrive par le coffre Ender, a l'echange")
do
  SPECIAL = {}
  local S, n = nomade(false, 2)
  -- plus de charbon : echange immediat. Le scanner est en 3e case du coffre.
  S.ender = { [1] = { name = "minecraft:coal", count = 20 }, [2] = { name = "minecraft:flint", count = 3 },
    [3] = { name = "advancedperipherals:geo_scanner", count = 1 } }
  S.tortue.fuel = 3
  S.limiteActions = S.actions + 1500
  sim.lancer(S, PROG, "reprendre")
  verifier(nbItems(S.tortue.inv, "advancedperipherals:geo_scanner") == 1, "la mineuse porte le scanner")
  verifier(nbItems(S.ender, "advancedperipherals:geo_scanner") == 0, "il n'est plus dans le coffre")
  verifier(nbItems(S.tortue.inv, "enderstorage:ender_chest") == 2, "ses coffres Ender sont repris")
  -- elle ne le redepose pas a l'echange suivant
  S.tortue.fuel = 3
  S.ender[1] = { name = "minecraft:coal", count = 20 }
  S.limiteActions = S.actions + 1500
  sim.lancer(S, PROG, "reprendre")
  verifier(nbItems(S.tortue.inv, "advancedperipherals:geo_scanner") == 1, "il reste sur elle (GARDER)")
  local _, ok = jusqua(S, function(x, s) return s.tortue.z >= 12 and etat(s).geoF0 ~= nil end, 400, 40)
  verifier(ok, "avec lui, elle se calibre et mine en mode guide")
end

print("5. redemarrage a n'importe quel moment : scanner rendu, controleur remis, rien de perdu")
do
  local mauvais, total = 0, 0
  for coupe = 7, 140, 9 do
    SPECIAL = {}
    local n
    local S = nomade(true, 3, function(niveau)
      n = niveau
      poser(4, n, 5, "minecraft:iron_ore")
      poser(-3, n + 2, 9, "minecraft:diamond_ore")
    end)
    S.limiteActions = S.actions + coupe
    sim.lancer(S, PROG, "reprendre")           -- coupee net en pleine action
    for _ = 1, 400 do
      S.limiteActions = S.actions + 40
      sim.lancer(S, PROG, "reprendre")
      if S.tortue.z >= 14 then break end
    end
    -- laisse finir ce qui est en cours
    jusqua(S, function(x, s) return not x.filon and s.tortue.x == 0 end, 40, 5)
    total = total + 1
    local e = etat(S)
    local cobs = 0
    for _, b in pairs(S.blocs) do if b and b.name == "minecraft:cobblestone" then cobs = cobs + 1 end end
    local bon = S.tortue.gauche == "advancedperipherals:chunk_controller"
      and S.tortue.droite == "minecraft:diamond_pickaxe"
      and nbItems(S.tortue.inv, "advancedperipherals:geo_scanner") == 1
      and cobs == 0 and libre(S, 4, n, 5) and libre(S, -3, n + 2, 9) and not e.filon
    if not bon then
      mauvais = mauvais + 1
      print(("    coupe a %d : gauche=%s droite=%s scanner=%d cobble=%d filon=%s"):format(coupe,
        tostring(S.tortue.gauche), tostring(S.tortue.droite),
        nbItems(S.tortue.inv, "advancedperipherals:geo_scanner"), cobs, tostring(e.filon ~= nil)))
    end
  end
  verifier(mauvais == 0, ("tout est en ordre apres %d redemarrages en pleine action"):format(total))
end

print("6. arret en plein scan (scanner equipe, controleur dans l'inventaire) : le controleur revient")
do
  SPECIAL = {}
  local S = nomade(true, 0)
  -- etat laisse par un arret pendant le scan : le scanner a la place du controleur
  S.tortue.gauche = "advancedperipherals:geo_scanner"
  S.ajouter("advancedperipherals:chunk_controller", 1)
  for s = 1, 16 do
    local d = S.tortue.inv[s]
    if d and d.name == "advancedperipherals:geo_scanner" then S.tortue.inv[s] = nil end
  end
  S.limiteActions = S.actions + 300
  sim.lancer(S, PROG, "reprendre")
  verifier(S.tortue.gauche == "advancedperipherals:chunk_controller", "le controleur de chunks est reequipe (" .. tostring(S.tortue.gauche) .. ")")
  verifier(nbItems(S.tortue.inv, "advancedperipherals:geo_scanner") == 1, "le scanner est range")
end

print("7. la gardienne fabrique le scanner et le livre par le coffre jumeau")
do
  SPECIAL = {}
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
      { "minecraft:crafting_table", 1 }, { "minecraft:sand", 128 }, { "minecraft:oak_log", 32 },
      { "minecraft:redstone", 5 }, { "computercraft:disk", 1 }, { "minecraft:ender_pearl", 4 },
      { "endertendril:ender_tendril_seed", 4 }, { "minecraft:oak_sapling", 16 },
      { "enderstorage:ender_chest", 1 } }) do S.ajouter(it[1], it[2]) end
  S.ajouter("minecraft:diamond", 3)
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
  local f = io.open(S.dossier .. "/usine", "w")
  f:write(S.textutils.serialize({ roles = { bucheronne = 1, fermiere = 2, mineuse = 3 }, nees = 3 })); f:close()
  for i = 4, 26 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  S.ender = { [1] = { name = "minecraft:raw_iron", count = 9 } }
  -- de quoi faire le scanner (mais pas de quartz au debut)
  S.depot.inv[20] = { name = "minecraft:diamond", count = 8 }
  S.depot.inv[21] = { name = "minecraft:iron_ingot", count = 17 }
  S.depot.inv[22] = { name = "minecraft:stone", count = 40 }
  local e
  for tour = 1, 120 do
    S.limiteActions = S.actions + 3000
    if tour == 1 then sim.lancer(S, PROG, "base") else sim.lancer(S, PROG, "reprendre") end
    e = etat(S)
    if e and e.gardienne and e.jumeau then break end
  end
  verifier(e and e.gardienne, "elle est gardienne")
  S.depot.inv[23] = { name = "minecraft:redstone", count = 60 }   -- apres la relève : elle est gardee
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  e = etat(S)
  local j = lireFichier(S.dossier .. "/journal") or ""
  verifier(not e.scannerFait and j:find("Geo Scanner : il me manque", 1, true) ~= nil,
    "sans quartz, elle dit ce qui manque")
  S.depot.inv[24] = { name = "minecraft:quartz", count = 2 }
  for _ = 1, 40 do
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
    e = etat(S)
    -- ne pas s'arreter au milieu de la livraison (la coupure depend du nombre d'actions)
    if e.scannerPose and nbItems(S.ender, "advancedperipherals:geo_scanner") == 1 then break end
  end
  if not e.scannerFait then
    local jj = lireFichier(S.dossier .. "/journal") or ""
    for l in jj:gmatch("[^\n]*Geo Scanner[^\n]*") do print("    " .. l) end
    for l in jj:gmatch("[^\n]*Fabrique[^\n]*") do print("    " .. l) end
  end
  verifier(e.scannerFait, "le scanner est fabrique")
  verifier((S.fabrique or {})["advancedperipherals:geo_scanner"] == 1, "une seule fabrication du scanner")
  verifier((S.fabrique or {})["minecraft:observer"] == 1 and (S.fabrique or {})["advancedperipherals:peripheral_casing"] == 1
    and (S.fabrique or {})["computercraft:wired_modem_full"] == 1, "observateur, boitier et modem filaire fabriques")
  verifier(e.scannerPose and nbItems(S.ender, "advancedperipherals:geo_scanner") == 1, "il est pose dans le coffre jumeau")
  verifier(nbItems(S.ender, "advancedperipherals:geo_scanner") == 1 and S.ender[1] and S.ender[1].name == "advancedperipherals:geo_scanner",
    "en premiere case du coffre")
  -- la mineuse ne vient pas le chercher : il reste, sans etre refabrique
  for _ = 1, 3 do
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
  end
  e = etat(S)
  verifier(not e.scannerLivre and nbItems(S.ender, "advancedperipherals:geo_scanner") + nbItems(S.tortue.inv, "advancedperipherals:geo_scanner") == 1,
    "tant qu'elle ne l'a pas pris, il reste dans le coffre (un seul exemplaire)")
  verifier((S.fabrique or {})["advancedperipherals:geo_scanner"] == 1, "toujours une seule fabrication")
  -- la mineuse le prend
  for s, it in pairs(S.ender) do
    if it.name == "advancedperipherals:geo_scanner" then S.ender[s] = nil end
  end
  for _ = 1, 20 do
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
    e = etat(S)
    if e.scannerLivre then break end
  end
  verifier(e.scannerLivre, "livraison constatee")
  for _ = 1, 3 do
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
  end
  verifier(nbItems(S.ender, "advancedperipherals:geo_scanner") == 0, "plus de scanner dans le coffre apres livraison")
  verifier(nbItems(S.depot.inv, "minecraft:diamond") + nbItems(S.tortue.inv, "minecraft:diamond") >= 4, "il reste des diamants")
end

print("8. niveau haut trop haut : le premier hub neuf se creuse au bon niveau, le tronc en cours est fini")
do
  SPECIAL = {}
  local S = nomade(false, 0)
  local profond = etat(S).niveau
  S.ender = { [1] = { name = "minecraft:coal", count = 60 }, [2] = { name = "minecraft:cobblestone", count = 1 } }
  local e, ok = jusqua(S, function(x) return x.reseau == "haut" and x.etape >= 2 end, 80, 3000)
  verifier(ok and e.niveau == profond + 10, "reseau haut a l'ancien niveau (" .. tostring(e and e.niveau) .. ")")
  -- le programme corrige : le niveau haut de la mineuse est 4 plus bas
  local PROG0 = PROG
  PROG = os.tmpname() .. "_pionniere2.lua"
  local t = lireFichier(PROG0)
  local n
  t, n = t:gsub("K%.ECART_HAUT_NOMADE = 10", "K.ECART_HAUT_NOMADE = 6")
  assert(n == 1)
  local f = assert(io.open(PROG, "w")); f:write(t); f:close()
  S.ender = { [1] = { name = "minecraft:coal", count = 60 }, [2] = { name = "minecraft:cobblestone", count = 1 } }
  local e1, ok1 = jusqua(S, function(x) return x.reseau == "haut" and (x.hub or 0) >= 1 and x.etape >= 1 end, 120, 3000)
  verifier(ok1 and e1.niveau == profond + 6, "au hub neuf : niveau corrige (" .. tostring(e1 and e1.niveau) .. ")")
  verifier(ok1 and e1.ranges.profond.niveau == profond, "le reseau profond est intact")
  local puits = true
  for y = profond + 6, profond + 10 do if not libre(S, e1.hx, y, e1.hz) then puits = false end end
  verifier(puits, "puits creuse entre l'ancien et le nouveau niveau")
  os.remove(PROG)
  PROG = PROG0
end

print("9. detours malgre un carburant bas ou un inventaire plein : charbon de l'inventaire, sinon echange, la cible n'est pas perdue")
for _, cas in ipairs({ "charbon dans l'inventaire", "charbon dans le coffre", "inventaire plein" }) do
  SPECIAL = {}
  local n
  local S = nomade(true, 1, function(niveau)
    n = niveau
    poser(4, n, 6, "minecraft:iron_ore")
    poser(-3, n + 2, 9, "minecraft:diamond_ore")
  end, function(S)
    S.ender = { [1] = { name = "minecraft:coal", count = 64 }, [2] = { name = "minecraft:coal", count = 64 } }
    for sl = 1, 16 do
      local d = S.tortue.inv[sl]
      if d and (d.name:find("coal", 1, true) or d.name:find("_log", 1, true) or d.name:find("plank", 1, true)
          or d.name:find("stick", 1, true)) then S.tortue.inv[sl] = nil end
    end
    if cas == "charbon dans l'inventaire" then
      S.tortue.fuel = 70
      S.ajouter("minecraft:coal", 6)
    elseif cas == "charbon dans le coffre" then
      S.tortue.fuel = 70
    else
      local noms = { "minecraft:emerald", "minecraft:lapis_lazuli", "minecraft:gold_ingot",
        "minecraft:raw_gold", "minecraft:iron_ingot", "minecraft:quartz", "minecraft:glowstone_dust",
        "minecraft:flint", "minecraft:clay_ball", "minecraft:feather", "minecraft:bone",
        "minecraft:string", "minecraft:slime_ball" }
      for _, nom in ipairs(noms) do S.ajouter(nom, 3) end
    end
  end)
  local _, ok = jusqua(S, function(x, s) return s.tortue.z >= 14 end, 600, 40)
  jusqua(S, function(x, s) return not x.filon and s.tortue.x == 0 end, 60, 5)
  verifier(ok and libre(S, 4, n, 6) and libre(S, -3, n + 2, 9), cas .. " : les deux minerais sont creuses")
  if cas ~= "charbon dans l'inventaire" then
    local j = lireFichier(S.dossier .. "/journal") or ""
    verifier(j:find("Echange avec le coffre Ender", 1, true) ~= nil, cas .. " : echange avec le coffre Ender")
  end
end

print("10. les quatre bras visent les bonnes cases")
do
  SPECIAL = {}
  local n
  local S = nomade(true, 2, function(niveau)
    n = niveau
    -- bras 1 (+z), 2 (+x), 3 (-z), 4 (-x) : un minerai a 12 le long, 4 de cote
    poser(4, n, 13, "minecraft:iron_ore")
    poser(13, n, -3, "minecraft:iron_ore")
    poser(-4, n + 2, -11, "minecraft:diamond_ore")
    poser(-12, n, 5, "minecraft:gold_ore")
  end)
  S.ender = {}
  for i = 1, 10 do S.ender[i] = { name = "minecraft:coal", count = 64 } end
  local fait = function(s)
    return libre(s, 4, n, 13) and libre(s, 13, n, -3) and libre(s, -4, n + 2, -11) and libre(s, -12, n, 5)
  end
  local e, ok = jusqua(S, function(x, s) return fait(s) end, 400, 250)
  verifier(ok, "minerais des quatre bras creuses (bras " .. tostring(e and e.bras) .. ", hub " .. tostring(e and e.hub) .. ")")
  verifier(libre(S, 4, n, 13), "bras 1 (avant)")
  verifier(libre(S, 13, n, -3), "bras 2 (droite)")
  verifier(libre(S, -4, n + 2, -11), "bras 3 (arriere)")
  verifier(libre(S, -12, n, 5), "bras 4 (gauche)")
end

os.remove(PROG)
if echecs > 0 then print(echecs .. " echec(s)") os.exit(1) end
print("Tous les tests passent.")
