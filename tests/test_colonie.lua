-- Tests du kit de colonie : la gardienne garde au depot un Bucket et un
-- Storage Controller de rechange, sans entamer les reserves de la base.
-- Lancer depuis la racine du depot : lua tests/test_colonie.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local ORIGINAL = "tortues/pionniere.lua"
-- Le meme programme, toujours « gardienne, scanner fait » (l'arrivee a cet
-- etat est couverte par test_releve et test_geo).
local PROG = os.tmpname() .. "_pionniere.lua"
do
  local f = assert(io.open(ORIGINAL, "r")); local t = f:read("a"); f:close()
  local n, m
  t, n = t:gsub("if not %(K%.COLONIE and etat%.gardienne%) then", "if not K.COLONIE then")
  t, m = t:gsub("if K%.GEO_FABRIQUER and not etat%.scannerFait then return end", "")
  local k      -- les Solar Generators du kit ont leur propre test (5)
  t, k = t:gsub("K%.COLONIE_SOLAIRES = 3", "K.COLONIE_SOLAIRES = 0")
  assert(n == 1 and m == 1 and k == 1, "conditions de K.kitColonie introuvables")
  f = assert(io.open(PROG, "w")); f:write(t); f:close()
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
local CTL, SEAU = "functionalstorage:storage_controller", "minecraft:bucket"
-- controleur : le depot est un Storage Controller, et non un coffre
local function base(depot, controleur, charbon)
  local S = sim.nouveau({ fuel = 3000, monde = prairie })
  if controleur then
    S.poser(0, 0, -1, { name = CTL, inv = {}, taille = 54 })
    S.depot = S.bloc(0, 0, -1)
  else
    S.depot = S.coffre(0, 0, -1); S.depot.taille = 54
  end
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, charbon or 8 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:crafting_table", 1 },
      { SEAU, 1 } }) do S.ajouter(it[1], it[2]) end
  for i = 1, 4 do S.poser(-1 - i, 0, 0, { name = "minecraft:furnace", inv = {}, taille = 3 }) end
  for s, it in ipairs(depot) do S.depot.inv[s] = { name = it[1], count = it[2] } end
  -- assez de verre et de sable : pas de sortie
  S.depot.inv[50] = { name = "minecraft:glass", count = 64 }
  S.depot.inv[51] = { name = "minecraft:glass", count = 64 }
  S.depot.inv[52] = { name = "minecraft:sand", count = 64 }
  S.depot.inv[53] = { name = "minecraft:sand", count = 64 }
  S.reglages = { RAYON_SABLE = 6, PURGES = false, CENTRAL = false }
  return S
end
-- Des passages a la base en boucle (`atelier veille`, etat garde sur disque),
-- arretes apres `actions` actions ; les suivants reprennent comme en jeu.
local function passage(S, prog, actions)
  S.limiteActions = S.actions + (actions or 2500)
  local ok, err
  if S.lance then ok, err = sim.lancer(S, prog or PROG, "reprendre")
  else ok, err = sim.lancer(S, prog or PROG, "atelier", "veille") end
  S.lance = true
  if not ok and err ~= "REDEMARRAGE_SIMULE" then verifier(false, "erreur : " .. tostring(err)) end
end
local function journal(S)
  local f = io.open(S.dossier .. "/journal", "r")
  if not f then return "" end
  local t = f:read("a"); f:close()
  return t
end
local function plein(fer, buches, quartz, stone, redstone)
  return { { "minecraft:iron_ingot", fer }, { "minecraft:oak_log", buches }, { "minecraft:quartz", quartz },
    { "minecraft:stone", stone }, { "minecraft:redstone", redstone } }
end

print("1. tout est la : un exemplaire de chacun, cout exact, pas un de plus au passage suivant")
do
  local S = base(plein(80, 64, 40, 60, 60))
  passage(S)
  verifier(compte(S.depot.inv, SEAU) == 1 and compte(S.t.inv, SEAU) == 1, "un Bucket au depot, le sien sur elle")
  verifier(compte(S.depot.inv, CTL) == 1, "un Storage Controller au depot")
  verifier(tout(S, "minecraft:iron_ingot") == 77, "3 fers (" .. tout(S, "minecraft:iron_ingot") .. " restent)")
  verifier(tout(S, "minecraft:quartz") == 31, "9 quartz (" .. tout(S, "minecraft:quartz") .. " restent)")
  verifier(tout(S, "minecraft:oak_log") == 55, "9 buches (" .. tout(S, "minecraft:oak_log") .. " restent)")
  verifier(tout(S, "minecraft:redstone") == 57, "3 redstones (" .. tout(S, "minecraft:redstone") .. " restent)")
  verifier(tout(S, "functionalstorage:oak_1") == 0 and tout(S, "minecraft:comparator") == 0
    and tout(S, "minecraft:quartz_block") == 0 and tout(S, "minecraft:chest") == 0, "aucun intermediaire en trop")
  verifier(journal(S):find("Kit de colonie : complet", 1, true) ~= nil, "journal : complet")
  passage(S)
  verifier(tout(S, SEAU) == 2 and tout(S, CTL) == 1, "rien de refabrique")
end

print("2. reserves de la base : juste en dessous, rien n'est pris")
do
  local S = base(plein(34, 24, 12, 22, 18))
  passage(S)
  verifier(tout(S, SEAU) == 1 and tout(S, CTL) == 0, "rien de fabrique")
  verifier(tout(S, "minecraft:iron_ingot") == 34 and tout(S, "minecraft:quartz") == 12, "fer et quartz intacts")
  local j = journal(S)
  verifier(j:find("lingots de fer 34/35", 1, true) and j:find("quartz 12/13", 1, true)
    and j:find("redstone 18/19", 1, true), "journal : ce qui manque")
  passage(S)
  local _, k = journal(S):gsub("Kit de colonie", "")
  verifier(k == 1, "dit une seule fois (" .. k .. ")")
end

print("3. pas encore gardienne : rien")
do
  local S = base(plein(40, 40, 20, 32, 60))
  passage(S, ORIGINAL)
  verifier(tout(S, SEAU) == 1 and tout(S, CTL) == 0, "rien de fabrique")
end

print("4. il ne manque que le bois : les buches s'accumulent au lieu d'etre cuites, puis fabrication")
do
  local S = base(plein(40, 16, 20, 32, 60), false, 2)     -- 128 charbons : elle cuit ses buches
  passage(S)
  verifier(tout(S, CTL) == 0 and compte(S.depot.inv, "minecraft:oak_log") == 16, "pas assez de bois")
  S.depot.inv[20] = { name = "minecraft:oak_log", count = 5 }
  passage(S)
  verifier(tout(S, CTL) == 0 and tout(S, "minecraft:oak_log") == 21, "les 5 buches livrees restent au depot")
  S.depot.inv[21] = { name = "minecraft:oak_log", count = 10 }
  passage(S)
  verifier(tout(S, CTL) == 1, "Storage Controller fabrique")
  passage(S)
  verifier(compte(S.depot.inv, "minecraft:oak_log") == 16, "ensuite, 16 buches gardees comme avant ("
    .. compte(S.depot.inv, "minecraft:oak_log") .. ")")
end

print("5. charbon bas : aucune buche mise de cote")
do
  local S = base(plein(40, 16, 20, 32, 60), false, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 30 }
  passage(S)
  S.depot.inv[20] = { name = "minecraft:oak_log", count = 5 }
  passage(S)
  verifier(compte(S.depot.inv, "minecraft:oak_log") <= 16, "les 5 buches partent a la cuisson ("
    .. compte(S.depot.inv, "minecraft:oak_log") .. ")")
end

print("6. depot = Storage Controller : les 10 buches des Drawers restent en plus")
do
  local S = base(plein(40, 34, 20, 32, 60), true)
  passage(S)
  verifier(tout(S, CTL) == 0, "34 buches : pas encore")
  S.depot.inv[2].count = 35
  passage(S)
  verifier(tout(S, CTL) == 1, "35 buches : fabrique")
end

print("7. coupure n'importe ou : un seul exemplaire a la fin, rien de paye deux fois")
do
  local mauvais = 0
  for coupe = 5, 400, 13 do
    local S = base(plein(40, 60, 30, 32, 60))
    passage(S, PROG, coupe)
    for _ = 1, 3 do passage(S) end
    local q, f = tout(S, "minecraft:quartz"), tout(S, "minecraft:iron_ingot")
    if tout(S, SEAU) ~= 2 or tout(S, CTL) ~= 1 or q ~= 21 or f ~= 37 then
      mauvais = mauvais + 1
      print(("    coupe a %d : seaux %d, controleurs %d, quartz %d, fer %d"):format(coupe, tout(S, SEAU), tout(S, CTL), q, f))
    end
  end
  verifier(mauvais == 0, "toutes les coupures (" .. mauvais .. " en defaut)")
end

os.remove(PROG)
print("8. trois Solar Generators, leurs cables puis le Crusher, une fois la base au solaire et le GPS fini")
do
  local function monde(fer, orLingots)
    local S = base({ { "minecraft:iron_ingot", fer }, { "minecraft:copper_ingot", 40 }, { "minecraft:redstone", 64 },
      { "minecraft:redstone", 64 }, { "mekanism:ingot_osmium", 40 }, { "minecraft:gold_ingot", orLingots },
      { SEAU, 1 }, { CTL, 1 } })
    S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
    passage(S, ORIGINAL, 60)
    local function lire(nom) local f = assert(io.open(S.dossier .. "/" .. nom, "r")); local t = f:read("a"); f:close(); return S.textutils.unserialize(t) end
    local e = lire("etat_pionniere")
    e.gardienne, e.scannerFait, e.fours = true, true, 4
    e.machines = { generateur = true, infuseur = true, poches = true, lave = 3,
      u2 = { chambre = true, sansLave = true, cable = true, solaire = true, solaireVu = true } }
    local f = assert(io.open(S.dossier .. "/etat_pionniere", "w")); f:write(S.textutils.serialize(e)); f:close()
    -- le Porcelain Crucible et le moule sont la, l'Obsidian d'avance aussi
    S.poser(-3, -1, 1, { name = "minecraft:torch" })
    S.poser(-3, 0, 1, { name = "exdeorum:porcelain_crucible", solides = 0, lave = 0 })
    f = assert(io.open(S.dossier .. "/creuset", "w")); f:write(S.textutils.serialize({ creuset = true, moule = true })); f:close()
    S.depot.inv[49] = { name = "minecraft:obsidian", count = 8 }
    S.depot.inv[48] = { name = "minecraft:cobblestone", count = 64 }
    S.depot.inv[47] = { name = "minecraft:blaze_powder", count = 64 }    -- pas de redstone a moudre
    S.depot.inv[46] = { name = "minecraft:blaze_powder", count = 64 }
    return S
  end
  local function gps(S)
    local f = assert(io.open(S.dossier .. "/base_gps", "w")); f:write(S.textutils.serialize({ fini = true })); f:close()
  end
  local SOLAR, CABLE = "mekanismgenerators:solar_generator", "mekanism:basic_universal_cable"
  local S = monde(80, 20)
  for _ = 1, 4 do passage(S, ORIGINAL) end
  verifier(tout(S, SOLAR) == 0 and tout(S, "minecraft:gold_ingot") == 20, "8a rien avant la fin du GPS")
  gps(S)
  for _ = 1, 60 do
    passage(S, ORIGINAL)
    if tout(S, "mekanism:crusher") > 0 then break end
  end
  for _ = 1, 3 do passage(S, ORIGINAL) end
  verifier(compte(S.depot.inv, SOLAR) == 3, "8b trois Solar Generators au depot (" .. compte(S.depot.inv, SOLAR) .. ")")
  verifier(compte(S.depot.inv, CABLE) == 8, "8b un seul lot de cables (" .. compte(S.depot.inv, CABLE) .. ")")
  verifier(compte(S.depot.inv, "mekanism:crusher") == 1, "8b un Crusher au depot")
  verifier(tout(S, "minecraft:lava_bucket") == 0 and tout(S, SEAU) == 2, "8b les 2 seaux sont rendus ("
    .. tout(S, SEAU) .. " vides, " .. tout(S, "minecraft:lava_bucket") .. " de lave)")
  print("  or " .. tout(S, "minecraft:gold_ingot") .. ", cuivre " .. tout(S, "minecraft:copper_ingot")
    .. ", osmium " .. tout(S, "mekanism:ingot_osmium") .. ", fer " .. tout(S, "minecraft:iron_ingot"))
  verifier(tout(S, "mekanism:alloy_infused") + tout(S, "mekanism:ingot_steel") + tout(S, "mekanism:dust_steel")
    + tout(S, "mekanismgenerators:solar_panel") + tout(S, "mekanism:energy_tablet") + tout(S, "mekanism:steel_casing")
    + tout(S, "mekanism:basic_control_circuit") == 0, "8b aucun intermediaire en trop")
  verifier(journal(S):find("Kit de colonie : complet", 1, true) ~= nil, "8b journal : complet")
  verifier(not journal(S):find("refusee", 1, true), "8b Crusher fabrique du premier coup")
  verifier(not S.casse, "8b rien de casse")
  S = monde(30, 20); gps(S)       -- fer sous la reserve de la base
  for _ = 1, 8 do passage(S, ORIGINAL) end
  verifier(tout(S, SOLAR) == 0, "8c fer sous la reserve : pas de Solar Generator")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
