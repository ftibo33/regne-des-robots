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
local function base(depot)
  local S = sim.nouveau({ fuel = 3000, monde = prairie })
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
  local g, i = S.bloc(-8, 0, 0), S.bloc(-7, 0, 0)
  verifier(g and g.name == "mekanismgenerators:heat_generator", "generateur en (-8,0,0)")
  verifier(i and i.name == "mekanism:metallurgic_infuser", "infuseur en (-7,0,0), contre le generateur")
  verifier(tout(S, "minecraft:iron_ingot") == 2, "7 fers utilises (" .. tout(S, "minecraft:iron_ingot") .. " restent)")
  verifier(tout(S, "mekanism:ingot_osmium") == 1, "2 osmiums utilises")
  verifier(tout(S, "minecraft:copper_ingot") == 2, "2 cuivres utilises")
  verifier(tout(S, "minecraft:redstone") == 18, "2 redstones utilisees")
  verifier(tout(S, "minecraft:furnace") == 0, "aucun four en trop")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
  verifier(not S.casse, "rien de casse")
  -- deuxieme passage : rien de plus
  ok, err = sim.lancer(S, PROG, "machines")
  verifier(ok, "2e passage sans erreur " .. tostring(err))
  verifier(tout(S, "minecraft:iron_ingot") == 2, "rien de refabrique")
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
