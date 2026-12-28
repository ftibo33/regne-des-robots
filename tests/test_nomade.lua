-- Tests de la mineuse nomade : coffre Ender (Ender Storage), plus de retour a
-- la base, nouveaux troncs (hubs). Lancer depuis la racine du depot :
--   lua tests/test_nomade.lua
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

-- Petit reseau : bras de 9, branches de 2 (espace entre hubs : 2 x 11 + 3 = 25)
local PROG = os.tmpname() .. "_pionniere.lua"
do
  local t = lireFichier("tortues/pionniere.lua")
  local function sub(a, b)
    local n
    t, n = t:gsub(a, b)
    assert(n == 1, "reglage introuvable : " .. a)
  end
  sub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = 2")
  sub("K%.NOUVEAU_DEPART = true", "K.NOUVEAU_DEPART = false")   -- base deja lancee : voir test_nouveau_depart
  sub("K%.LIMITE_BRAS = 120", "K.LIMITE_BRAS = 9")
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

local function monde(x, y, z)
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
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua" }) do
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
local function chercherCoffreEnder(S)
  for _, b in pairs(S.blocs) do
    if b and b.name == "enderstorage:ender_chest" then return true end
  end
  return false
end

-- Amene la mineuse au minage des galeries (fin du puits), puis arrete le programme.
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

-- Reprend (sim.lancer "reprendre") par tranches jusqu'a ce que cond(etat) soit vraie.
local function jusqua(S, cond, tranches, taille)
  local e
  for _ = 1, tranches do
    S.limiteActions = S.actions + (taille or 2000)
    sim.lancer(S, PROG, "reprendre")
    e = etat(S)
    if e and cond(e) then return e, true end
  end
  return e, false
end

local function nb(inv, nom)
  local n = 0
  for _, it in pairs(inv or {}) do if it and it.name == nom then n = n + it.count end end
  return n
end

print("1. `pionniere nomade` sans coffre Ender : refuse")
do
  local S = auMinage()
  -- elle rend ses coffres Ender au depot
  for s = 1, 16 do
    local d = S.tortue.inv[s]
    if d and d.name == "enderstorage:ender_chest" then S.tortue.inv[s] = nil end
  end
  S.limiteActions = S.actions + 500
  sim.lancer(S, PROG, "nomade")
  local e = etat(S)
  verifier(not e.nomade, "pas de mode nomade sans coffre")
  verifier(table.concat(S.sortie, "\n"):find("coffre Ender", 1, true) ~= nil, "message clair")
end

print("2. inventaire plein : echange sur place, aucun retour a la base")
do
  local S = auMinage()
  local e0 = etat(S)
  verifier(nbItems(S.tortue.inv, "enderstorage:ender_chest") == 0
    and nbItems(S.depot.inv, "enderstorage:ender_chest") == 2, "ses 2 coffres Ender sont au depot (reprise a la naissance de la mineuse)")
  -- inventaire presque plein de minerais utiles, un peu de carburant en moins
  local noms = { "minecraft:emerald", "minecraft:lapis_lazuli", "minecraft:gold_ingot",
    "minecraft:raw_gold", "minecraft:iron_ingot", "minecraft:quartz",
    "minecraft:glowstone_dust", "minecraft:flint", "minecraft:clay_ball", "minecraft:feather",
    "minecraft:bone", "minecraft:string", "minecraft:slime_ball" }
  S.tortue.inv = { [1] = S.tortue.inv[1] }   -- pioche equipee, reste : coffre, seau...
  for s = 1, 16 do S.tortue.inv[s] = nil end
  S.ajouter("enderstorage:ender_chest", 2)
  S.ajouter("minecraft:bucket", 1)
  for _, nom in ipairs(noms) do S.ajouter(nom, 40) end
  local maxY, passe = -999, 0
  local yDepart = e0.y
  S.surveiller = function(T) if T.y > maxY then maxY = T.y end end
  local ok = false
  S.limiteActions = S.actions + 1500
  sim.lancer(S, PROG, "nomade")
  local e = etat(S)
  verifier(e.nomade == true, "mode nomade actif")
  local journal = lireFichier(S.dossier .. "/journal") or ""
  S.limiteActions = S.actions + 1500
  sim.lancer(S, PROG, "reprendre")
  journal = lireFichier(S.dossier .. "/journal") or ""
  verifier(journal:find("Echange avec le coffre Ender", 1, true) ~= nil, "echange fait")
  verifier(nbItems(S.ender or {}, "minecraft:emerald") == 40, "le stock est dans le coffre partage")
  verifier(nbItems(S.tortue.inv, "minecraft:emerald") == 0, "plus d'emeraudes sur elle")
  verifier(nbItems(S.tortue.inv, "enderstorage:ender_chest") == 2, "elle a repris son coffre Ender")
  verifier(not chercherCoffreEnder(S), "aucun coffre Ender laisse dans le monde")
  verifier(not (S.casse and S.casse > 0), "rien de protege n'a ete casse")
  -- arretee dans le puits, elle peut etre un peu sous le niveau des galeries
  verifier(maxY <= math.max(yDepart, e0.niveau) + 3, "elle n'est jamais remontee a la base (y max " .. maxY .. ")")
  local e2 = etat(S)
  verifier(e2.echange == nil, "l'echange est termine")
  verifier(e2.mode == "minage", "elle mine (mode " .. tostring(e2.mode) .. ")")
end

print("3. carburant bas : elle prend du charbon dans le coffre et le brule")
do
  local S = auMinage()
  S.ajouter("enderstorage:ender_chest", 2)   -- la pionniere les a laisses au depot : on les lui redonne
  S.limiteActions = S.actions + 800
  sim.lancer(S, PROG, "nomade")
  S.ender = S.ender or {}
  S.ender[1] = { name = "minecraft:coal", count = 20 }
  S.tortue.fuel = 3
  local j0 = lireFichier(S.dossier .. "/journal") or ""
  S.limiteActions = S.actions + 1500
  sim.lancer(S, PROG, "reprendre")
  local j = lireFichier(S.dossier .. "/journal") or ""
  verifier(j:find("carburant bas", 1, true) ~= nil, "raison : carburant bas")
  verifier(S.tortue.fuel > 500, "carburant remonte (" .. S.tortue.fuel .. ")")
  verifier(nbItems(S.ender, "minecraft:coal") < 20, "du charbon est sorti du coffre")
  verifier(nbItems(S.tortue.inv, "enderstorage:ender_chest") == 2, "coffre repris")
end

print("4. sans charbon : elle attend et previent, puis repart quand il en arrive")
do
  local S = auMinage()
  S.ajouter("enderstorage:ender_chest", 2)   -- la pionniere les a laisses au depot : on les lui redonne
  S.tortue.gauche = "computercraft:wireless_modem_normal"
  S.limiteActions = S.actions + 800
  sim.lancer(S, PROG, "nomade")
  S.ender = {}
  S.tortue.fuel = 3
  S.limiteActions = S.actions + 400
  sim.lancer(S, PROG, "reprendre")
  local e = etat(S)
  verifier(e.echange == "attente", "elle attend (" .. tostring(e.echange) .. ")")
  local j = lireFichier(S.dossier .. "/journal") or ""
  verifier(j:find("J'attends du charbon", 1, true) ~= nil, "message d'attente au journal")
  local vu = false
  for _, r in ipairs(S.radio or {}) do
    if r.msg.mode and r.msg.mode:find("attente", 1, true) then vu = true end
  end
  verifier(vu, "le central voit qu'elle attend")
  local x0 = e.x
  S.ender[1] = { name = "minecraft:coal", count = 30 }
  local e2 = jusqua(S, function(x) return x.echange == nil and x.etape > e.etape end, 6, 1200)
  verifier(e2.echange == nil and e2.etape > e.etape, "avec du charbon, elle repart miner")
  verifier(nbItems(S.tortue.inv, "enderstorage:ender_chest") == 2, "coffre repris")
end

print("5. redemarrage a n'importe quel moment de l'echange : coffre jamais perdu")
do
  local perdus = 0
  for coupe = 3, 90, 6 do
    local S = auMinage()
    S.ajouter("enderstorage:ender_chest", 2)   -- la pionniere les a laisses au depot : on les lui redonne
    S.limiteActions = S.actions + 800
    sim.lancer(S, PROG, "nomade")
    for _, nom in ipairs({ "minecraft:diamond", "minecraft:emerald", "minecraft:lapis_lazuli",
        "minecraft:gold_ingot", "minecraft:raw_gold", "minecraft:iron_ingot", "minecraft:quartz",
        "minecraft:flint", "minecraft:glowstone_dust", "minecraft:clay_ball" }) do S.ajouter(nom, 20) end
    S.ender = { [1] = { name = "minecraft:coal", count = 10 } }
    S.tortue.fuel = 30
    S.limiteActions = S.actions + coupe
    sim.lancer(S, PROG, "reprendre")           -- coupee net en pleine action
    S.limiteActions = S.actions + 250          -- assez pour finir l'echange, pas pour un 2e
    sim.lancer(S, PROG, "reprendre")
    for _ = 1, 4 do                            -- arretee dans la reprise du coffre : elle la finit
      if not etat(S).echange then break end
      S.limiteActions = S.actions + 30
      sim.lancer(S, PROG, "reprendre")
    end
    local portee = nbItems(S.tortue.inv, "enderstorage:ender_chest")
    local pose = chercherCoffreEnder(S)
    local e = etat(S)
    if portee ~= 2 or pose or e.echange then
      perdus = perdus + 1
      print(("    coupe a %d actions : porte=%d pose=%s echange=%s"):format(coupe, portee, tostring(pose), tostring(e.echange)))
    end
  end
  verifier(perdus == 0, "coffre toujours repris, echange termine, quel que soit le moment de l'arret")
end

print("6. quatre bras finis : elle creuse vers le hub suivant et recommence")
do
  local S = auMinage()
  S.ajouter("enderstorage:ender_chest", 2)   -- la pionniere les a laisses au depot : on les lui redonne
  S.limiteActions = S.actions + 800
  sim.lancer(S, PROG, "nomade")
  S.ender = { [1] = { name = "minecraft:coal", count = 60 } }
  local e, ok = jusqua(S, function(x) return (x.hub or 0) >= 1 and x.etape >= 3 end, 80, 3000)
  verifier(ok, "elle atteint le hub 1")
  if ok then
    local n = e.niveau
    verifier(e.hx == 25 and e.hz == 1, "hub 1 en (25, 1) : " .. tostring(e.hx) .. "," .. tostring(e.hz))
    local tout = true
    for x = 10, 25 do if not libre(S, x, n, 1) then tout = false end end
    verifier(tout, "la liaison entre les deux hubs est creusee")
    verifier(libre(S, 25, n, 3), "le bras avant du hub 1 est entame")
    verifier(e.tour == 1, "tour 1 au nouveau hub")
    -- les bras du hub 1 ne touchent pas ceux du hub 0
    verifier(not libre(S, 13, n, 4), "rien de creuse entre les hubs hors de la liaison")
  end
  -- n'est jamais rentree a la base
  verifier(etat(S).mode ~= "retour", "jamais en retour")
end

print("7. voeu de la gardienne (une cobblestone dans le coffre) : niveau haut, puis retour au fond")
do
  local S = auMinage()
  S.ajouter("enderstorage:ender_chest", 2)   -- la pionniere les a laisses au depot : on les lui redonne
  S.limiteActions = S.actions + 800
  sim.lancer(S, PROG, "nomade")
  local profond = etat(S).niveau
  S.ender = { [1] = { name = "minecraft:coal", count = 60 }, [2] = { name = "minecraft:cobblestone", count = 1 } }
  local e, ok = jusqua(S, function(x) return x.reseau == "haut" and x.etape >= 2 end, 80, 3000)
  verifier(ok, "elle passe au reseau haut a la fin du tronc")
  if ok then
    verifier(e.niveau == profond + 10, "niveau haut = fond + ecart (" .. tostring(e.niveau) .. ")")
    verifier(e.ranges and e.ranges.profond and e.ranges.profond.niveau == profond, "le reseau profond garde sa progression")
    verifier(e.ranges and e.ranges.profond and e.ranges.profond.bras == 4, "le tronc profond reste fini (bras 4)")
    local puits = true
    for y = profond, e.niveau do if not libre(S, 0, y, 1) then puits = false end end
    verifier(puits, "puits creuse entre les deux niveaux")
    verifier(e.hx == 0 and e.hz == 1 and e.hub == 0, "premier hub du reseau haut au puits")
    -- plus de voeu : retour au fond
    S.ender = { [1] = { name = "minecraft:coal", count = 60 } }
    local e2, ok2 = jusqua(S, function(x) return (x.reseau or "profond") == "profond" and x.etape >= 0 and (x.hub or 0) >= 1 end, 80, 3000)
    verifier(ok2, "sans voeu, retour au fond puis hub suivant (hub " .. tostring(e2 and e2.hub) .. ")")
    verifier(e2 and e2.ranges and e2.ranges.haut and e2.ranges.haut.niveau == e.niveau, "le reseau haut garde sa progression")
  end
  verifier(etat(S).mode ~= "retour", "jamais rentree a la base")
end

print("7b. trois cobblestones : elle reste au fond et laisse le minerai de redstone")
do
  local S = auMinage()
  S.ajouter("enderstorage:ender_chest", 2)
  S.limiteActions = S.actions + 800
  sim.lancer(S, PROG, "nomade")
  S.ender = { [1] = { name = "minecraft:coal", count = 60 }, [2] = { name = "minecraft:cobblestone", count = 3 } }
  local e, ok = jusqua(S, function(x) return x.redstonePleine == true end, 80, 3000)
  verifier(ok and e.voeuNiveau == "profond", "redstonePleine, voeu profond (" .. tostring(e and e.voeuNiveau) .. ")")
  S.ender = { [1] = { name = "minecraft:coal", count = 60 } }
  local _, ok2 = jusqua(S, function(x) return x.redstonePleine == nil end, 80, 3000)
  verifier(ok2, "signe retire : elle creuse de nouveau la redstone")
end

print("8. voeu de l'or (deux cobblestones) : niveau de l'or, puis niveau haut, chaque reseau garde sa progression")
do
  local S = auMinage()
  S.ajouter("enderstorage:ender_chest", 2)   -- la pionniere les a laisses au depot : on les lui redonne
  S.limiteActions = S.actions + 800
  sim.lancer(S, PROG, "nomade")
  local profond = etat(S).niveau
  S.ender = { [1] = { name = "minecraft:coal", count = 60 }, [2] = { name = "minecraft:cobblestone", count = 2 } }
  local e, ok = jusqua(S, function(x) return x.reseau == "or" and x.etape >= 2 end, 80, 3000)
  verifier(ok, "elle passe au reseau de l'or a la fin du tronc")
  if ok then
    verifier(e.niveau == profond + 5, "niveau or = fond + ecart (" .. tostring(e.niveau) .. ")")
    verifier(e.ranges.profond.bras == 4, "le tronc profond est fini avant le changement (bras " .. tostring(e.ranges.profond.bras) .. ")")
    verifier(e.ranges and e.ranges.profond and e.ranges.profond.niveau == profond, "le reseau profond garde sa progression")
    -- le voeu change : une cobblestone = niveau haut
    S.ender = { [1] = { name = "minecraft:coal", count = 60 }, [2] = { name = "minecraft:cobblestone", count = 1 } }
    local e2, ok2 = jusqua(S, function(x) return x.reseau == "haut" and x.etape >= 2 end, 80, 3000)
    verifier(ok2, "puis au niveau haut")
    if ok2 then
      verifier(e2.niveau == profond + 10, "niveau haut = fond + 10 (" .. tostring(e2.niveau) .. ")")
      verifier(e2.ranges.or_ == nil and e2.ranges["or"] and e2.ranges["or"].niveau == profond + 5, "le reseau de l'or est range")
      verifier(e2.ranges.profond and e2.ranges.profond.niveau == profond, "le reseau profond reste range")
    end
  end
  verifier(etat(S).mode ~= "retour", "jamais rentree a la base")
end

os.remove(PROG)
if echecs > 0 then print(echecs .. " echec(s)") os.exit(1) end
print("Tous les tests passent.")
