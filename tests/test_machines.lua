-- Tests des machines Mekanism (infuseur + generateur a chaleur) et du cuivre.
-- Lancer depuis la racine du depot : lua tests/test_machines.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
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
  local ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(tout(S, "mekanism:metallurgic_infuser") == 0, "pas d'infuseur")
  verifier(tout(S, "minecraft:iron_ingot") == 3, "fer intact")
end

print("2. tout est la : fabriques et poses a l'extremite de l'atelier")
do
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 } })
  local ok, err = sim.lancer(S, PROG, "machines")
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
  ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "2e passage sans erreur " .. tostring(err))
  verifier(tout(S, "minecraft:iron_ingot") == 2, "rien de refabrique")
end

print("2a. il ne manque que la cobblestone : elle la mine devant la base, puis fabrique")
do
  local S = base({ { "minecraft:iron_ingot", 9 }, { "mekanism:ingot_osmium", 3 },
    { "minecraft:copper_ingot", 4 }, { "minecraft:redstone", 20 } })
  for i, it in pairs(S.t.inv) do if it.name == "minecraft:cobblestone" then S.t.inv[i] = nil end end
  local ok, err = sim.lancer(S, PROG, "machines")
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
  local ok, err = sim.lancer(S, PROG, "machines")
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
  local ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "machines sans erreur " .. tostring(err))
  S.fin = nil
  ok, err = sim.lancer(S, PROG, "machines")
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
  local ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "machines sans erreur " .. tostring(err))
  S.fin = nil
  ok, err = sim.lancer(S, PROG, "machines")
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
  local ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "machines sans erreur " .. tostring(err))
  S.fin = nil
  ok, err = sim.lancer(S, PROG, "machines")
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
  local ok, err = sim.lancer(S, PROG, "machines")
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
  verifier(tout(S, "minecraft:redstone") == 36 and tout(S, "mekanism:ingot_steel") == 0, "5b 4 redstone et 4 acier consommes")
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
  verifier(tout(S, "mekanism:enriched_iron") + tout(S, "mekanism:dust_steel") == 0, "5c'' pas d'acier en plus du boitier")
  verifier(S.fabrique and S.fabrique["mekanism:enrichment_chamber"] == 1, "5c'' circuits faits par l'Infuser, puis chambre fabriquee")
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
