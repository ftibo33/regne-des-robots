-- Tests des machines Mekanism (infuseur + generateur a chaleur) et du cuivre.
-- Lancer depuis la racine du depot : lua tests/test_machines.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
-- Avec K.CUIVRE_GEN = false : Heat Generator et lave, l'ancienne facon (tests 1 et 2)
local PROG_LAVE = os.tmpname() .. "_pionniere.lua"
do
  local f = assert(io.open(PROG, "r")); local t = f:read("a"); f:close()
  local n
  t, n = t:gsub("K%.CUIVRE_GEN = true", "K.CUIVRE_GEN = false")
  assert(n == 1, "K.CUIVRE_GEN introuvable")
  f = assert(io.open(PROG_LAVE, "w")); f:write(t); f:close()
end
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function compte(inv, nom)
  local n = 0
  for _, it in pairs(inv or {}) do if it.name == nom then n = n + it.count end end
  return n
end
local function tout(S, nom)
  local n = compte(S.t.inv, nom)
  for _, b in pairs(S.blocs) do if b and b.inv then n = n + compte(b.inv, nom) end end
  return n
end
local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end
local function base(depot, monde)
  local S = sim.nouveau({ fuel = 3000, monde = monde or prairie })
  S.depot = S.coffre(0, 0, -1); S.depot.taille = 54
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:crafting_table", 1 },
      { "minecraft:cobblestone", 64 }, { "minecraft:oak_log", 20 } }) do S.ajouter(it[1], it[2]) end
  local s = 30
  for _, it in ipairs(depot) do S.depot.inv[s] = { name = it[1], count = it[2] }; s = s + 1 end
  S.reglages = { RAYON_SABLE = 6, PURGES = false }
  return S
end

print("1. il manque des ressources : rien fabrique, raison au journal")
do
  local S = base({ { "minecraft:iron_ingot", 3 } })
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(tout(S, "mekanism:metallurgic_infuser") == 0, "pas d'infuseur")
  verifier(tout(S, "minecraft:iron_ingot") == 3, "fer intact")
end

print("2. tout est la : fabriques et poses a l'extremite de l'atelier")
do
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 } })
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local g, i = S.bloc(-8, -1, 0), S.bloc(-7, -1, 0)
  verifier(g and g.name == "mekanismgenerators:heat_generator", "Heat Generator en (-8,-1,0), enfonce")
  verifier(i and i.name == "mekanism:metallurgic_infuser", "Metallurgic Infuser en (-7,-1,0), contre le generateur")
  verifier(S.bloc(-9, -1, 0) == nil and S.bloc(-8, -1, 1) == nil and S.bloc(-8, -1, -1) == nil,
    "trois cavites vides creusees (derriere, gauche, droite)")
  verifier(S.bloc(-8, 0, 0) == nil, "le dessus du generateur reste libre")
  verifier(not S.casse, "rien de casse")
  verifier(tout(S, "minecraft:iron_ingot") == 2, "7 fers utilises (" .. tout(S, "minecraft:iron_ingot") .. " restent)")
  verifier(tout(S, "mekanism:ingot_osmium") == 1, "2 osmiums utilises")
  verifier(tout(S, "minecraft:copper_ingot") == 2, "2 cuivres utilises")
  verifier(tout(S, "minecraft:redstone") == 18, "2 redstones utilisees")
  verifier(tout(S, "minecraft:furnace") == 0, "aucun four en trop")
  local lave = 0
  for _, b in pairs(S.blocs) do if b and b.name == "minecraft:lava" then lave = lave + 1 end end
  verifier(lave == 0, "pas de lave tant qu'il n'y a pas de seau")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
  verifier(not S.casse, "rien de casse")
  -- deuxieme passage : rien de plus
  ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "2e passage sans erreur " .. tostring(err))
  verifier(tout(S, "minecraft:iron_ingot") == 2, "rien de refabrique")
end

print("2a. il ne manque que la cobblestone : elle la mine devant la base, puis fabrique")
do
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 } })
  for i, it in pairs(S.t.inv) do if it.name == "minecraft:cobblestone" then S.t.inv[i] = nil end end
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local tout_ = table.concat(S.sortie, " | ")
  local g = S.bloc(-8, -1, 0)
  verifier(g and g.name == "mekanismgenerators:heat_generator", "machines finalement posees (cobblestone minee)")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
  verifier(not S.casse, "rien de casse")
end

print("2a2. puits de cobblestone deja vide : galerie horizontale, 40 cobblestone en une sortie")
do
  -- les parois du puits (0, y, 1) ont deja ete minees
  local function monde(x, y, z)
    if y < 0 and ((x == 0 and (z == 0 or z == 1 or z == 2)) or (z == 1 and (x == 1 or x == -1))) then return nil end
    return prairie(x, y, z)
  end
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 } }, monde)
  for i, it in pairs(S.t.inv) do if it.name == "minecraft:cobblestone" then S.t.inv[i] = nil end end
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local tout_ = table.concat(S.sortie, " | ")
  verifier(tout_:find("Puits de cobblestone epuise", 1, true) ~= nil, "constate que le puits est epuise")
  local g = S.bloc(-8, -1, 0)
  verifier(g and g.name == "mekanismgenerators:heat_generator", "machines posees grace a la galerie")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
  verifier(not S.casse, "rien de casse")
end

print("2b. avec 3 seaux de lave au depot : lave dans les cavites, dessus couvert")
do
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 }, { "minecraft:lava_bucket", 3 } })
  S.depot.inv[40] = { name = "minecraft:lava_bucket", count = 1 }  -- piles de 1
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "machines sans erreur " .. tostring(err))
  S.fin = nil
  ok, err = sim.lancer(S, PROG_LAVE, "machines")
  local function nom(x, y, z) local b = S.bloc(x, y, z) return b and b.name end
  verifier(nom(-9, -1, 0) == "minecraft:lava" and nom(-8, -1, 1) == "minecraft:lava"
    and nom(-8, -1, -1) == "minecraft:lava", "les trois cavites pleines de lave")
  verifier(nom(-9, 0, 0) == "minecraft:cobblestone" and nom(-8, 0, 1) == "minecraft:cobblestone"
    and nom(-8, 0, -1) == "minecraft:cobblestone", "le dessus de chaque cavite est couvert de cobblestone")
  verifier(nom(-8, 0, 0) == nil, "rien sur le generateur")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
end

print("2d. Basic Fluid Tank de 6 seaux au depot : pose, puisage, 6 cavites remplies")
do
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 },
    { "mekanism:basic_fluid_tank", 1 }, { "minecraft:bucket", 1 } })
  S.seauxDuTank = 6
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "machines sans erreur " .. tostring(err))
  S.fin = nil
  ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "2e passage sans erreur " .. tostring(err))
  local function nom(x, y, z) local b = S.bloc(x, y, z) return b and b.name end
  verifier(nom(-10, 1, 0) == "mekanism:basic_fluid_tank", "tank pose en (-10, 1, 0)")
  verifier(nom(-9, -1, 0) == "minecraft:lava" and nom(-8, -1, 1) == "minecraft:lava"
    and nom(-8, -1, -1) == "minecraft:lava", "les trois cavites pleines de lave")
  verifier(S.bloc(-10, 1, 0).seaux == 3, "3 seaux restent dans le tank (" .. tostring(S.bloc(-10, 1, 0).seaux) .. ")")
  verifier(tout(S, "minecraft:bucket") == 1 and tout(S, "minecraft:lava_bucket") == 0, "le seau vide est revenu")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
end

print("2e. Basic Fluid Tank vide : elle attend sans casser ni boucler")
do
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 },
    { "mekanism:basic_fluid_tank", 1 }, { "minecraft:bucket", 1 } })
  S.seauxDuTank = 0
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "machines sans erreur " .. tostring(err))
  S.fin = nil
  ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "2e passage sans erreur " .. tostring(err))
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
  verifier(not S.casse, "rien de casse")
end

print("2c. machines de la PR 74 (y = 0) : reprises et reposees plus bas")
do
  local S = base({ { "minecraft:iron_ingot", 9 } })
  S.poser(-8, 0, 0, { name = "mekanismgenerators:heat_generator" })
  S.poser(-7, 0, 0, { name = "mekanism:metallurgic_infuser" })
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
    machines = { generateur = true, infuseur = true } })); f:close()
  local ok, err = sim.lancer(S, PROG_LAVE, "machines")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local g, i = S.bloc(-8, -1, 0), S.bloc(-7, -1, 0)
  verifier(g and g.name == "mekanismgenerators:heat_generator", "Heat Generator reposé en y=-1")
  verifier(i and i.name == "mekanism:metallurgic_infuser", "Metallurgic Infuser repose en y=-1")
  verifier(S.bloc(-8, 0, 0) == nil and S.bloc(-7, 0, 0) == nil, "anciennes cases y=0 vides")
end

print("4. Metallurgic Infuser : alliages, circuits, fer enrichi puis poudre d'acier")
do
  local S = base({ { "minecraft:copper_ingot", 5 }, { "minecraft:redstone", 40 },
    { "mekanism:ingot_osmium", 3 }, { "minecraft:iron_ingot", 6 }, { "mekanism:raw_tin", 4 } })
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 20 }
  S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
    machines = { generateur = true, infuseur = true, poches = true, lave = 3 } })); f:close()
  local ok, err
  for tour = 1, 20 do
    ok, err = sim.lancer(S, PROG, "machines")
    if not ok then break end
  end
  verifier(ok, "passages sans erreur " .. tostring(err))
  verifier(tout(S, "mekanism:alloy_infused") == 0, "plus d'alliages : la chambre prend de la redstone")
  verifier(tout(S, "mekanism:basic_control_circuit") == 2, "2 circuits (" .. tout(S, "mekanism:basic_control_circuit") .. ")")
  verifier(tout(S, "mekanism:dust_steel") == 4, "4 poudres d'acier (" .. tout(S, "mekanism:dust_steel") .. ")")
  verifier(tout(S, "mekanism:enriched_iron") == 0, "plus de fer enrichi en route")
  verifier(tout(S, "minecraft:iron_ingot") == 2, "4 fers utilises")
  verifier(tout(S, "minecraft:redstone") == 40 - 4, "4 poudres de redstone utilisees (circuits) (" .. tout(S, "minecraft:redstone") .. ")")
  verifier(tout(S, "minecraft:charcoal") == 12, "8 charbons de bois utilises (" .. tout(S, "minecraft:charcoal") .. ")")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
  verifier(not S.casse, "rien de casse")
end

print("5. Enrichment Chamber : Steel Casing, chambre, 2e Heat Generator, 3 cavites, lave")
do
  local function etatU1(S)
    S.poser(-8, -1, 0, { name = "mekanismgenerators:heat_generator" })
    S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
    local f = io.open(S.dossier .. "/etat_pionniere", "w")
    f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
      machines = { generateur = true, infuseur = true, poches = true, lave = 3 } })); f:close()
  end
  -- 5a. il manque l'acier : rien fabrique
  local S = base({ { "minecraft:redstone", 40 }, { "mekanism:basic_control_circuit", 2 },
    { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 }, { "minecraft:copper_ingot", 4 },
    { "minecraft:glass", 8 } })
  etatU1(S)
  local ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "5a sans erreur " .. tostring(err))
  verifier(tout(S, "mekanism:enrichment_chamber") == 0 and (S.bloc(-7, -1, 4) or {}).name ~= "mekanism:enrichment_chamber", "5a pas de chambre sans acier")
  verifier(tout(S, "minecraft:redstone") == 40, "5a redstone intacte")
  -- 5b. tout est la
  S = base({ { "minecraft:redstone", 40 }, { "mekanism:basic_control_circuit", 2 },
    { "mekanism:ingot_steel", 4 }, { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:glass", 8 }, { "minecraft:lava_bucket", 3 } })
  S.depot.inv[40] = { name = "minecraft:lava_bucket", count = 1 }
  etatU1(S)
  do     -- ancienne facon (chantier commence avant le solaire) : Heat Generator et lave
    local f = io.open(S.dossier .. "/etat_pionniere", "w")
    f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
      machines = { generateur = true, infuseur = true, poches = true, lave = 3, u2 = { sansLave = false } } })); f:close()
  end
  for tour = 1, 3 do
    ok, err = sim.lancer(S, PROG, "machines")
    S.fin = nil
    if not ok then break end
  end
  verifier(ok, "5b sans erreur " .. tostring(err))
  local function nom(x, y, z) local b = S.bloc(x, y, z) return b and b.name end
  verifier(nom(-8, -1, 4) == "mekanismgenerators:heat_generator", "5b Heat Generator en (-8,-1,4)")
  verifier(nom(-7, -1, 4) == "mekanism:enrichment_chamber", "5b Enrichment Chamber en (-7,-1,4)")
  verifier(nom(-9, -1, 4) == "minecraft:lava" and nom(-8, -1, 5) == "minecraft:lava"
    and nom(-8, -1, 3) == "minecraft:lava", "5b trois cavites de lave")
  verifier(nom(-8, 0, 5) == "minecraft:cobblestone" and nom(-8, 0, 3) == "minecraft:cobblestone", "5b dessus couvert")
  verifier(nom(-8, -1, 0) == "mekanismgenerators:heat_generator" and nom(-7, -1, 0) == "mekanism:metallurgic_infuser",
    "5b unite 1 intacte")
  verifier(S.fabrique["mekanism:steel_casing"] == 1 and tout(S, "mekanism:ingot_steel") == 0, "5b 4 acier consommes")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "5b retour a la base")
  verifier(not S.casse, "5b rien de casse")
end

print("6. Enrichment Chamber en service : 3 bruts -> 4 poudres, cuites ensuite")
do
  local S = base({ { "minecraft:raw_iron", 10 }, { "mekanism:raw_osmium", 7 } })
  S.poser(-8, -1, 4, { name = "mekanismgenerators:heat_generator" })
  S.poser(-7, -1, 4, { name = "mekanism:enrichment_chamber", mek = { mode = "NONE", quantite = 0, chambre = true } })
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
    machines = { generateur = true, infuseur = true, poches = true, lave = 3,
      u2 = { generateur = true, chambre = true, poches = true, lave = 3 } } })); f:close()
  local ok, err
  for tour = 1, 12 do
    ok, err = sim.lancer(S, PROG, "machines")
    S.fin = nil
    if not ok then break end
  end
  verifier(ok, "6 sans erreur " .. tostring(err))
  local poudres = tout(S, "mekanism:dust_osmium") + tout(S, "mekanism:dust_iron")
  local lingots = tout(S, "mekanism:ingot_osmium") + tout(S, "minecraft:iron_ingot")
  verifier(tout(S, "mekanism:raw_osmium") + tout(S, "minecraft:raw_iron") == 1 + 1, "6 bruts restants : 1 + 1 (reste de 3) : "
    .. tout(S, "mekanism:raw_osmium") .. "/" .. tout(S, "minecraft:raw_iron"))
  verifier(poudres + lingots == 8 + 12, "8 poudres d'osmium + 12 de fer, brutes ou cuites : " .. (poudres + lingots))
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "6 retour a la base")
  verifier(not S.casse, "6 rien de casse")
end

print("5c. Steel Casing deja fabrique (partie en cours) : la chambre se fait sans refaire d'acier, et avec des Infused Alloy elle est refusee")
do
  local function etatU1(S)
    S.poser(-8, -1, 0, { name = "mekanismgenerators:heat_generator" })
    S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
    local f = io.open(S.dossier .. "/etat_pionniere", "w")
    f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
      machines = { generateur = true, infuseur = true, poches = true, lave = 3 } })); f:close()
  end
  -- des alliages ne suffisent pas (le tag alloys/basic ne contient que la redstone)
  local S = base({ { "mekanism:alloy_infused", 4 }, { "mekanism:basic_control_circuit", 2 }, { "mekanism:steel_casing", 1 },
    { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 }, { "minecraft:copper_ingot", 4 } })
  etatU1(S)
  local ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "5c sans erreur " .. tostring(err))
  verifier(tout(S, "mekanism:enrichment_chamber") == 0 and tout(S, "mekanism:steel_casing") == 1, "5c pas de chambre avec des alliages")
  -- avec de la redstone : fabriquee, pas de nouvel acier demande
  S = base({ { "minecraft:redstone", 40 }, { "mekanism:basic_control_circuit", 2 }, { "mekanism:steel_casing", 1 },
    { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 }, { "minecraft:copper_ingot", 4 } })
  etatU1(S)
  ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "5c' sans erreur " .. tostring(err))
  verifier(S.fabrique and S.fabrique["mekanism:enrichment_chamber"] == 1, "5c' Enrichment Chamber fabriquee avec le boitier existant")
  verifier(not (S.fabrique and S.fabrique["mekanism:steel_casing"]), "5c' pas de second Steel Casing")
  -- l'Infuser ne refait pas d'acier quand le boitier existe
  S = base({ { "minecraft:copper_ingot", 5 }, { "minecraft:redstone", 40 }, { "mekanism:steel_casing", 1 },
    { "mekanism:ingot_osmium", 3 }, { "minecraft:iron_ingot", 6 } })
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 20 }
  etatU1(S)
  for tour = 1, 6 do ok, err = sim.lancer(S, PROG, "machines"); if not ok then break end end
  verifier(tout(S, "mekanism:enriched_iron") + tout(S, "mekanism:dust_steel") <= 2 and not S.fabrique["mekanism:steel_casing"],
    "5c'' pas d'acier en plus du boitier, sauf 2 pour le cable du solaire")
  verifier(S.fabrique and S.fabrique["mekanism:enrichment_chamber"] == 1, "5c'' circuits faits par l'Infuser, puis chambre fabriquee")
end

print("7. Solar Generator : chambre sans lave, tout fabrique par l'Infuser et l'etabli")
local function etatMachines(S, machines)
  S.poser(-8, -1, 0, { name = "mekanismgenerators:heat_generator" })
  S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
    acierFait = machines.u2 and 8 or nil, machines = machines })); f:close()
end
local function passages(S, n)
  local ok, err
  for _ = 1, n do
    S.fin = nil
    ok, err = sim.lancer(S, PROG, "machines")
    if not ok then break end
    -- `pionniere machines` ne sert pas les fours : la poudre d'acier est
    -- "cuite" ici, et les lingots mis au depot
    local n = tout(S, "mekanism:dust_steel")
    if n > 0 then
      local invs = { S.t.inv }
      for _, b in pairs(S.blocs) do if b and b.inv then invs[#invs + 1] = b.inv end end
      for _, inv in ipairs(invs) do
        for s, it in pairs(inv) do if it.name == "mekanism:dust_steel" then inv[s] = nil end end
      end
      for s = 1, S.depot.taille do
        if not S.depot.inv[s] then S.depot.inv[s] = { name = "mekanism:ingot_steel", count = n }; break end
      end
    end
  end
  return ok, err
end
local function nomEn(S, x, y, z) local b = S.bloc(x, y, z) return b and b.name end
local MATIERES = { { "minecraft:copper_ingot", 10 }, { "minecraft:redstone", 60 }, { "mekanism:ingot_osmium", 20 },
  { "minecraft:iron_ingot", 20 }, { "minecraft:gold_ingot", 5 }, { "minecraft:glass", 12 } }
do
  local S = base(MATIERES)
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 40 }
  etatMachines(S, { generateur = true, infuseur = true, poches = true, lave = 3 })
  local ok, err = passages(S, 40)
  verifier(ok, "7a sans erreur " .. tostring(err))
  verifier(nomEn(S, -7, -1, 4) == "mekanism:enrichment_chamber", "7a chambre en (-7,-1,4)")
  verifier(nomEn(S, -6, -1, 4) == "mekanism:basic_universal_cable", "7a cable en (-6,-1,4), contre la chambre")
  verifier(nomEn(S, -6, 0, 4) == "mekanismgenerators:solar_generator", "7a Solar Generator en (-6,0,4), sur le cable")
  verifier(S.fabrique["mekanismgenerators:heat_generator"] == nil, "7a pas de second Heat Generator")
  verifier(nomEn(S, -8, -1, 4) == "minecraft:grass_block" and nomEn(S, -9, -1, 4) == "minecraft:grass_block", "7a aucune cavite creusee")
  verifier(S.fabrique["mekanismgenerators:solar_generator"] == 1 and S.fabrique["mekanism:enrichment_chamber"] == 1, "7a un seul de chaque")
  verifier(tout(S, "mekanism:alloy_infused") == 0 and tout(S, "minecraft:copper_ingot") == 3, "7a 7 alliages faits et utilises")
  verifier(tout(S, "minecraft:gold_ingot") == 2, "7a 3 ors utilises")
  verifier(tout(S, "mekanism:basic_universal_cable") == 7, "7a 7 cables de reste")
  verifier(tout(S, "mekanism:dust_steel") + tout(S, "mekanism:ingot_steel") == 0, "7a pas d'acier en trop")
  verifier(table.concat(S.sortie, "|"):find("il voit le soleil", 1, true) ~= nil, "7a soleil vu, dit au journal")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "7a retour a la base")
  verifier(not S.casse, "7a rien de casse")
  -- la chambre travaille sans lave
  S.depot.inv[50] = { name = "minecraft:raw_iron", count = 9 }
  ok, err = passages(S, 4)
  verifier(ok, "7a' sans erreur " .. tostring(err))
  verifier(tout(S, "minecraft:raw_iron") == 0, "7a' le brut est enrichi, sans lave")
end
do
  -- partie en cours : chambre deja la, sur son Heat Generator ; acierFait a 8
  local S = base(MATIERES)
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 40 }
  etatMachines(S, { generateur = true, infuseur = true, poches = true, lave = 3,
    u2 = { generateur = true, chambre = true, poches = true, lave = 3 } })
  S.poser(-8, -1, 4, { name = "mekanismgenerators:heat_generator" })
  S.poser(-7, -1, 4, { name = "mekanism:enrichment_chamber", mek = { mode = "NONE", quantite = 0, chambre = true } })
  for h = 5, 7 do S.poser(-6, h, 4, { name = "minecraft:oak_leaves" }) end      -- feuillage au-dessus
  local ok, err = passages(S, 25)
  verifier(ok, "7b sans erreur " .. tostring(err))
  verifier(nomEn(S, -6, 0, 4) == "mekanismgenerators:solar_generator" and nomEn(S, -6, -1, 4) == "mekanism:basic_universal_cable",
    "7b Solar Generator ajoute a l'unite existante")
  verifier(nomEn(S, -8, -1, 4) == "mekanismgenerators:heat_generator" and nomEn(S, -7, -1, 4) == "mekanism:enrichment_chamber",
    "7b Heat Generator et chambre intacts")
  verifier(nomEn(S, -6, 5, 4) == nil and nomEn(S, -6, 7, 4) == nil, "7b feuillage retire au-dessus du panneau")
  verifier(S.fabrique["mekanism:enrichment_chamber"] == nil, "7b pas de seconde chambre")
  S.depot.inv[50] = { name = "minecraft:raw_iron", count = 9 }
  ok, err = passages(S, 4)
  verifier(ok and table.concat(S.sortie, "|"):find("il voit le soleil", 1, true) ~= nil, "7b soleil vu ensuite " .. tostring(err))
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0 and not S.casse, "7b retour a la base, rien de casse")
end
do
  -- pose de nuit, puis pas d'or
  local S = base(MATIERES)
  S.heure = 22
  for s, it in pairs(S.depot.inv) do if it.name == "minecraft:gold_ingot" then S.depot.inv[s] = nil end end
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 40 }
  S.depot.inv[45] = { name = "mekanism:ingot_osmium", count = 20 }
  etatMachines(S, { generateur = true, infuseur = true, poches = true, lave = 3 })
  local ok, err = passages(S, 25)
  verifier(ok, "7c sans erreur " .. tostring(err))
  verifier(tout(S, "mekanismgenerators:solar_panel") == 0 and nomEn(S, -6, 0, 4) == nil, "7c sans or : rien d'entame")
  verifier(S.fabrique["mekanism:enrichment_chamber"] == 1, "7c une seule chambre, meme sans energie")
  S.depot.inv[46] = { name = "minecraft:gold_ingot", count = 3 }
  ok, err = passages(S, 3)
  verifier(ok and nomEn(S, -6, 0, 4) == "mekanismgenerators:solar_generator", "7c pose de nuit des que l'or arrive " .. tostring(err))
  verifier(not table.concat(S.sortie, "|"):find("ne voit pas", 1, true), "7c la nuit, aucun degagement du ciel")
end

print("8. kit avec 2 Solar Generators et 2 cables : Infuser et chambre sans une goutte de lave")
do
  local kit = { { "mekanismgenerators:solar_generator", 2 }, { "mekanism:basic_universal_cable", 2 } }
  for _, it in ipairs(MATIERES) do kit[#kit + 1] = it end
  local S = base(kit)
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 40 }
  local ok, err = passages(S, 20)
  verifier(ok, "8a sans erreur " .. tostring(err))
  verifier(nomEn(S, -7, -1, 0) == "mekanism:metallurgic_infuser", "8a Infuser en (-7,-1,0)")
  verifier(nomEn(S, -6, -1, 0) == "mekanism:basic_universal_cable" and nomEn(S, -6, 0, 0) == "mekanismgenerators:solar_generator",
    "8a cable et Solar Generator a sa droite")
  verifier(nomEn(S, -7, -1, 4) == "mekanism:enrichment_chamber" and nomEn(S, -6, -1, 4) == "mekanism:basic_universal_cable"
    and nomEn(S, -6, 0, 4) == "mekanismgenerators:solar_generator", "8a chambre sur le second")
  verifier(S.fabrique["mekanismgenerators:heat_generator"] == nil and S.fabrique["mekanismgenerators:solar_generator"] == nil,
    "8a aucun generateur fabrique")
  verifier(nomEn(S, -8, -1, 0) == "minecraft:grass_block", "8a pas de cavite")
  verifier(tout(S, "minecraft:gold_ingot") == 5 and tout(S, "minecraft:copper_ingot") == 10, "8a ni or ni cuivre depense")
  verifier(S.fabrique["mekanism:metallurgic_infuser"] == 1 and S.fabrique["mekanism:enrichment_chamber"] == 1, "8a une seule machine de chaque")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0 and not S.casse, "8a retour a la base, rien de casse")
end
do
  -- arret entre la pose de l'Infuser et celle du solaire
  local kit = { { "mekanismgenerators:solar_generator", 1 }, { "mekanism:basic_universal_cable", 1 } }
  for _, it in ipairs(MATIERES) do kit[#kit + 1] = it end
  local S = base(kit)
  S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
    machines = { sansLave = true, infuseur = true } })); f:close()
  local ok, err = passages(S, 2)
  verifier(ok and nomEn(S, -6, 0, 0) == "mekanismgenerators:solar_generator", "8b reprise : solaire pose " .. tostring(err))
  verifier(not (S.fabrique and S.fabrique["mekanism:metallurgic_infuser"]), "8b pas de second Infuser")
end

print("8c. colonie : le meme kit pendant `pionniere base`, la mineuse pas encore nee")
do
  local kit = { { "mekanismgenerators:solar_generator", 2 }, { "mekanism:basic_universal_cable", 2 } }
  for _, it in ipairs(MATIERES) do kit[#kit + 1] = it end
  local S = base(kit)
  S.passageCoffres = true
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 40 }
  for i = 3, 8 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  local function ecrire(nom, t) local f = io.open(S.dossier .. "/" .. nom, "w"); f:write(S.textutils.serialize(t)); f:close() end
  local s = 12
  for _, it in ipairs({ { "minecraft:cobblestone", 64 }, { "minecraft:sand", 64 }, { "computercraft:computer_normal", 1 },
      { "computercraft:disk_drive", 1 }, { "computercraft:disk", 1 }, { "computercraft:wireless_modem_normal", 2 } }) do
    S.depot.inv[s] = { name = it[1], count = it[2] }; s = s + 1
  end
  local surface = { colonie = true, fini = true, arbres = true, cannes = true, sansPoubelle = true, patience = { machines = 12 },
    broyeur = { broyeur = true, cable = true, solaire = true } }
  ecrire("depart", surface)
  ecrire("usine", { nees = 2, roles = { bucheronne = 12, fermiere = 13 } })
  ecrire("etat_pionniere", { x = 0, y = 0, z = 0, dir = 0, type = "base", mode = "base", base = true, surface = surface,
    cuivreManque = true })
  S.etiquette = "pionniere2"
  S.reglages = { RAYON_SABLE = 6, PURGES = false, PAROIS = false }
  local err
  for t = 1, 40 do
    S.limiteActions = S.actions + 3000
    local ok, e = sim.lancer(S, PROG, "reprendre")
    err = e
    if os.getenv("DBG") then print(t, ok, e, S.t.x, S.t.y, S.t.z) end
    if nomEn(S, -6, 0, 4) then break end
  end
  if os.getenv("DBG") then os.execute("tail -60 " .. S.dossier .. "/journal; cat " .. S.dossier .. "/jalons") end
  verifier(nomEn(S, -7, -1, 0) == "mekanism:metallurgic_infuser" and nomEn(S, -6, 0, 0) == "mekanismgenerators:solar_generator",
    "8c Infuser et son Solar Generator poses avant la mineuse " .. tostring(err))
  verifier(nomEn(S, -7, -1, 4) == "mekanism:enrichment_chamber" and nomEn(S, -6, 0, 4) == "mekanismgenerators:solar_generator",
    "8c Enrichment Chamber sur le second")
  verifier((S.fabrique or {})["mekanismgenerators:solar_generator"] == nil and not S.casse, "8c aucun panneau fabrique, rien de casse")
end

print("9. Copper Generator : Infuser sans lave, charbon compte, puis relais au solaire")
do
  local function monde(cuivre)
    local S = base({ { "minecraft:copper_ingot", cuivre }, { "minecraft:redstone", 64 }, { "minecraft:redstone", 40 },
      { "mekanism:ingot_osmium", 40 }, { "minecraft:iron_ingot", 30 }, { "minecraft:gold_ingot", 10 },
      { "minecraft:glass", 20 } })
    S.carbu.inv[2] = { name = "minecraft:charcoal", count = 40 }
    S.energie = true
    return S
  end
  local S = monde(6)
  local ok, err = passages(S, 2)
  verifier(ok and tout(S, "minecraft:copper_ingot") == 6 and not S.fabrique, "9a 6 cuivres : rien d'entame " .. tostring(err))
  S = monde(30)
  ok, err = passages(S, 3)
  verifier(ok, "9b sans erreur " .. tostring(err))
  verifier(nomEn(S, -7, -1, 0) == "mekanism:metallurgic_infuser" and nomEn(S, -8, -1, 0) == "generatorgalore:copper_generator",
    "9b Copper Generator en (-8,-1,0), contre l'Infuser")
  verifier(S.fabrique["mekanismgenerators:heat_generator"] == nil and nomEn(S, -9, -1, 0) == "minecraft:grass_block",
    "9b ni Heat Generator ni cavite")
  verifier(tout(S, "minecraft:copper_ingot") == 23, "9b 7 cuivres")
  verifier(not S.casse, "9b rien de casse")
  ok, err = passages(S, 60)
  verifier(ok, "9c sans erreur " .. tostring(err))
  verifier(nomEn(S, -7, -1, 4) == "mekanism:enrichment_chamber" and nomEn(S, -6, 0, 4) == "mekanismgenerators:solar_generator",
    "9c chambre et son Solar Generator, courant du charbon seulement")
  verifier(nomEn(S, -6, 0, 0) == "mekanismgenerators:solar_generator" and nomEn(S, -6, -1, 0) == "mekanism:basic_universal_cable",
    "9c l'Infuser passe a son tour au solaire")
  verifier(nomEn(S, -8, -1, 0) == "generatorgalore:copper_generator", "9c Copper Generator laisse en place")
  verifier(S.fabrique["mekanismgenerators:solar_generator"] == 2 and S.fabrique["mekanism:basic_universal_cable"] == 1, "9c deux solaires, un lot de cables")
  local donne = (S.charbonBrule or 0) + compte((S.bloc(-8, -1, 0) or {}).inv, "minecraft:charcoal")
  print("       charbons donnes au Copper Generator : " .. donne .. " (28 operations)")
  verifier(donne >= 8 and donne <= 10, "9c charbon au plus juste (" .. donne .. ")")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0 and not S.casse, "9c retour a la base, rien de casse")
end
do
  -- arret entre l'Infuser et le Copper Generator
  local S = base({ { "generatorgalore:copper_generator", 1 }, { "minecraft:copper_ingot", 10 } })
  S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "machines", mode = "base",
    machines = { parCuivre = true, infuseur = true } })); f:close()
  local ok, err = passages(S, 1)
  verifier(ok and nomEn(S, -8, -1, 0) == "generatorgalore:copper_generator" and not S.fabrique, "9d reprise : rien de refabrique " .. tostring(err))
end
do
  -- labo : `pionniere cuivre` sur une base au Heat Generator
  local S = base({ { "minecraft:copper_ingot", 10 }, { "minecraft:redstone", 40 } })
  etatMachines(S, { generateur = true, infuseur = true, poches = true, lave = 3 })
  local ok, err = sim.lancer(S, PROG, "cuivre")
  verifier(ok, "9e sans erreur " .. tostring(err))
  verifier(nomEn(S, -6, -1, 0) == "generatorgalore:copper_generator", "9e pose a droite de l'Infuser")
  verifier(nomEn(S, -8, -1, 0) == "mekanismgenerators:heat_generator" and nomEn(S, -7, -1, 0) == "mekanism:metallurgic_infuser",
    "9e machines existantes intactes")
  local sortie = table.concat(S.sortie, "|")
  verifier(sortie:find("charbon accepte", 1, true) and sortie:find("energie de l'Infuser", 1, true), "9e mesures au journal")
  S.fin = nil
  ok, err = passages(S, 3)
  verifier(ok and compte(S.bloc(-6, -1, 0).inv, "minecraft:coal") + compte(S.bloc(-6, -1, 0).inv, "minecraft:charcoal") == 1,
    "9e la base ne le nourrit pas ensuite " .. tostring(err))
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0 and not S.casse, "9e retour a la base, rien de casse")
end

print("3. brut de cuivre garde, plafonne ; minerai creuse seulement s'il manque")
do
  local S = base({})
  S.ajouter("minecraft:raw_copper", 10)
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(tout(S, "minecraft:raw_copper") + tout(S, "minecraft:copper_ingot") == 10, "cuivre garde (plus jete)")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
