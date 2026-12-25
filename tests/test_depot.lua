-- Tests du menage au depot : regroupement des piles, plafonds, batons brules.
-- Lancer depuis la racine du depot : lua tests/test_depot.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function compte(inv, nom)
  local n = 0
  for _, it in pairs(inv) do if it.name == nom then n = n + it.count end end
  return n
end
local function cases(inv) local n = 0 for _ in pairs(inv) do n = n + 1 end return n end
local function tout(S, nom)
  local n = compte(S.t.inv, nom)
  for _, b in pairs(S.blocs) do if b and b.inv then n = n + compte(b.inv, nom) end end
  return n
end
local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 },
  { "minecraft:sand", 64 }, { "minecraft:sand", 64 }, { "minecraft:oak_log", 32 },
}
local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end
local function base(fuel)
  local S = sim.nouveau({ fuel = fuel or 3000, monde = prairie })
  S.depot = S.coffre(0, 0, -1); S.depot.taille = 54
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  for _, it in ipairs(KIT) do S.ajouter(it[1], it[2]) end
  S.reglages = { RAYON_SABLE = 6, PURGES = false }
  return S
end

print("1. piles regroupees, rien de perdu, graines Ender Tendril intactes")
do
  local S = base()
  local d = S.depot.inv
  d[1] = { name = "minecraft:diamond", count = 7 }
  d[2] = { name = "minecraft:quartz", count = 20 }
  d[3] = { name = "minecraft:diamond", count = 30 }
  d[4] = { name = "minecraft:blaze_powder", count = 3 }
  d[5] = { name = "minecraft:quartz", count = 50 }
  d[6] = { name = "minecraft:diamond", count = 40 }
  d[7] = { name = "minecraft:blaze_powder", count = 60 }
  d[8] = { name = "minecraft:blaze_powder", count = 9 }
  d[9] = { name = "endertendril:ender_tendril_seed", count = 3 }
  d[10] = { name = "endertendril:ender_tendril_seed", count = 2 }
  local avant = { diamond = 77, quartz = 70, blaze = 72, graines = 5 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(compte(d, "minecraft:diamond") == avant.diamond, "diamants intacts (" .. compte(d, "minecraft:diamond") .. ")")
  verifier(compte(d, "minecraft:quartz") == avant.quartz, "quartz intact")
  verifier(compte(d, "minecraft:blaze_powder") == avant.blaze, "poudre de blaze intacte")
  verifier(compte(d, "endertendril:ender_tendril_seed") == 5, "graines Ender Tendril intactes")
  local n = 0
  for _, it in pairs(d) do if it.name == "minecraft:diamond" then n = n + 1 end end
  verifier(n == 2, "diamants en 2 cases (64 + 13) : " .. n)
  n = 0
  for _, it in pairs(d) do if it.name == "minecraft:blaze_powder" then n = n + 1 end end
  verifier(n == 2, "poudre de blaze en 2 cases : " .. n)
  n = 0
  for _, it in pairs(d) do if it.name == "minecraft:quartz" then n = n + 1 end end
  verifier(n == 2, "quartz en 2 cases (64 + 6) : " .. n)
  verifier(not S.casse, "rien de casse")
end

print("2. purges suspendues : terre, lapis, batons restent ; pommes et graines de ble partent")
do
  local S = base(1000)
  local d = S.depot.inv
  d[1] = { name = "minecraft:dirt", count = 64 }
  d[2] = { name = "minecraft:dirt", count = 64 }
  d[3] = { name = "minecraft:dirt", count = 30 }
  d[4] = { name = "minecraft:lapis_lazuli", count = 64 }
  d[5] = { name = "minecraft:lapis_lazuli", count = 40 }
  d[6] = { name = "minecraft:apple", count = 12 }
  d[7] = { name = "minecraft:wheat_seeds", count = 8 }
  d[8] = { name = "minecraft:stick", count = 64 }
  d[9] = { name = "minecraft:stick", count = 47 }
  d[10] = { name = "endertendril:ender_tendril_seed", count = 4 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(compte(d, "minecraft:dirt") == 158, "terre gardee (" .. compte(d, "minecraft:dirt") .. ")")
  verifier(compte(d, "minecraft:lapis_lazuli") == 104, "lapis garde")
  verifier(compte(d, "minecraft:stick") == 111, "batons gardes (" .. compte(d, "minecraft:stick") .. ")")
  verifier(tout(S, "minecraft:apple") == 0 and tout(S, "minecraft:wheat_seeds") == 0, "plus de pommes ni de graines de ble")
  verifier(compte(d, "endertendril:ender_tendril_seed") == 4, "graines Ender Tendril intactes")
  verifier(not S.casse, "rien de casse")
end

print("2b. PURGES = true : plafonds et batons brules")
do
  local S = base(1000)
  S.reglages = { RAYON_SABLE = 6, PURGES = true }
  local d = S.depot.inv
  d[1] = { name = "minecraft:dirt", count = 64 }
  d[2] = { name = "minecraft:dirt", count = 94 }
  d[3] = { name = "minecraft:lapis_lazuli", count = 104 }
  d[4] = { name = "minecraft:stick", count = 64 }
  d[5] = { name = "minecraft:stick", count = 47 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(compte(d, "minecraft:dirt") == 64, "terre a 64 (" .. compte(d, "minecraft:dirt") .. ")")
  verifier(compte(d, "minecraft:lapis_lazuli") == 64, "lapis a 64")
  verifier(compte(d, "minecraft:stick") == 8 and tout(S, "minecraft:stick") == 8, "8 batons gardes, le reste brule")
end

print("2c. depot presque plein : les purges reprennent d'office")
do
  local S = base(1000)
  local d = S.depot.inv
  for i = 1, 50 do d[i] = { name = "minecraft:item_" .. i, count = 1 } end
  d[51] = { name = "minecraft:dirt", count = 64 }
  d[52] = { name = "minecraft:dirt", count = 94 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(compte(d, "minecraft:dirt") == 64, "terre ramenee a 64 (" .. compte(d, "minecraft:dirt") .. ")")
end

print("2d. redstone : 512 au plus, meme purges suspendues")
do
  local S = base(1000)
  local d = S.depot.inv
  for i = 1, 33 do d[i] = { name = "minecraft:redstone", count = 64 } end
  d[34] = { name = "minecraft:blaze_powder", count = 64 }
  d[35] = { name = "minecraft:blaze_powder", count = 64 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(tout(S, "minecraft:redstone") == 512, "2112 redstone ramenees a 512 (" .. tout(S, "minecraft:redstone") .. ")")
  verifier(compte(d, "minecraft:blaze_powder") == 128, "poudre de blaze intacte")
  verifier(table.concat(S.sortie, "\n"):find("je laisse son minerai", 1, true) ~= nil, "le dit au journal")
end

print("2e. redstone : pas de plafond tant que les 128 Blaze Powder ne sont pas faites")
do
  local S = base(1000)
  S.depot.inv[34] = { name = "minecraft:blaze_powder", count = 64 }
  for i = 1, 33 do S.depot.inv[i] = { name = "minecraft:redstone", count = 64 } end
  S.arretSi = function() return S.fabrique and S.fabrique["minecraft:redstone_block"] end
  sim.lancer(S, PROG, "atelier")
  verifier(tout(S, "minecraft:redstone") + 9 * tout(S, "minecraft:redstone_block") == 2112, "rien de jete avant la poudre")
  S.arretSi = nil
  local ok, err = sim.lancer(S, PROG, "reprendre")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local p = tout(S, "minecraft:blaze_powder")
  verifier(p > 64 and p < 128 and tout(S, "minecraft:redstone") + 9 * (p - 64 + tout(S, "minecraft:redstone_block")) == 2112,
    ("toute la redstone est la ou en poudre (%d poudres)"):format(p))
end

print("3. reservoir presque plein : on ne brule pas au-dela")
do
  local S = base(19990)
  S.depot.inv[1] = { name = "minecraft:stick", count = 64 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.t.fuel <= 20000, "le reservoir ne deborde pas (" .. S.t.fuel .. ")")
  verifier(tout(S, "minecraft:stick") >= 8, "les batons gardes sont encore la")
end

print("4. osmium garde (plafond 256), autres items Mekanism jetes")
do
  local S = base(1000)
  S.reglages.PURGES = true
  S.depot.inv[1] = { name = "mekanism:ingot_osmium", count = 64 }
  S.depot.inv[2] = { name = "mekanism:ingot_osmium", count = 64 }
  S.depot.inv[3] = { name = "mekanism:ingot_osmium", count = 64 }
  S.ajouter("mekanism:raw_osmium", 64)
  S.ajouter("mekanism:raw_osmium", 64)
  S.ajouter("mekanism:raw_tin", 20)
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local o = tout(S, "mekanism:raw_osmium") + tout(S, "mekanism:ingot_osmium")
  verifier(o == 256, "osmium plafonne a 256 (" .. o .. ")")
  verifier(tout(S, "mekanism:raw_osmium") > 0 or o == 256, "osmium non jete en bloc")
  verifier(tout(S, "mekanism:raw_tin") == 0, "etain jete")
end

print("5. brut d'osmium cuit jusqu'a 128 lingots, le reste attend en brut au depot")
do
  local S = base(1000)
  S.depot.inv[1] = { name = "mekanism:ingot_osmium", count = 100 }
  S.ajouter("mekanism:raw_osmium", 64)
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local aCuire = compte(S.tampon.inv, "mekanism:raw_osmium")
  verifier(aCuire <= 28, "au plus 28 bruts au coffre a cuire (" .. aCuire .. ")")
  verifier(tout(S, "mekanism:raw_osmium") + tout(S, "mekanism:ingot_osmium") >= 164, "rien de perdu")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
