-- Tests du Porcelain Crucible (Ex Deorum) : argile, Bone Meal, lave, Obsidian.
-- Lancer depuis la racine du depot : lua tests/test_creuset.lua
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
-- prairie, riviere a l'ouest ; le sol du moule est creux en (-5, -2, 2)
local function monde(x, y, z)
  if y <= -41 then return { name = "minecraft:bedrock" } end
  if x <= -14 and x >= -21 then
    if y >= -2 then return nil end
    if y >= -4 then return { name = "minecraft:water", tags = { ["minecraft:replaceable"] = true } } end
    return { name = "minecraft:sand" }
  end
  if y >= 0 then return nil end
  if x == -5 and z == 2 and y == -2 then return nil end
  if x == -7 and z == 2 and y == -1 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  return { name = "minecraft:stone" }
end
local OBS, CRU = "minecraft:obsidian", "exdeorum:porcelain_crucible"
local KIT = { { "minecraft:dirt", 24 }, { "minecraft:oak_sapling", 64 }, { "minecraft:oak_sapling", 64 },
  { "minecraft:oak_sapling", 64 }, { "minecraft:oak_log", 20 }, { "minecraft:cobblestone", 64 },
  { "minecraft:cobblestone", 32 }, { "minecraft:iron_ingot", 6 }, { "minecraft:sugar_cane", 12 } }
local function base(kit)
  local S = sim.nouveau({ fuel = 1500, monde = monde })
  S.depot = S.coffre(0, 0, -1, 54)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 4 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  S.poser(0, -1, 0, { name = "trashcans:item_trash_can" })
  S.ajouter("minecraft:crafting_table", 1)
  for i, it in ipairs(kit) do S.depot.inv[i] = { name = it[1], count = it[2] } end
  S.casses = {}
  S.creuse = function(x, y, z, b)
    if b.name == CRU or b.name == "minecraft:torch" then S.casses[#S.casses + 1] = b.name end
  end
  return S
end
-- garde-fou : un essai qui tourne en rond s'arrete au bout de 12 h de jeu
local function borner(S)
  local fin = S.temps + 12 * 3600
  S.surTemps = function() if S.temps > fin then S.surTemps = nil; error("TROP LONG", 0) end end
end
local function total(S, nom) return compte(S.depot.inv, nom) + compte(S.t.inv, nom) end
local function sortie(S) return table.concat(S.sortie, "\n") end
-- graine : coupures toutes les 40 a 540 actions, tirees de cette graine
local function lancer(S, graine)
  local n = 0
  borner(S)
  local function suivante() graine = (graine * 7919 + 13) % 10007; return S.actions + 40 + graine % 501 end
  if graine then S.limiteActions = suivante() end
  local ok, err = sim.lancer(S, PROG, "creuset")
  while not ok and err == "REDEMARRAGE_SIMULE" and n < 400 do
    n = n + 1
    S.limiteActions = suivante()
    ok, err = sim.lancer(S, PROG, "reprendre")
  end
  if not ok then print("     " .. tostring(err)) end
  return ok, n
end
local function bloc(S, x, y, z) local b = S.bloc(x, y, z); return b and b.name end
local function installe(S)
  verifier(bloc(S, -3, 0, 1) == CRU and bloc(S, -3, -1, 1) == "minecraft:torch", "Crucible pose au-dessus de sa Torch")
  verifier(bloc(S, -6, -1, 2) == "minecraft:water", "l'eau reste dans le moule")
  local etanche = true
  for _, c in ipairs({ { -5, 1 }, { -5, 3 }, { -4, 2 }, { -6, 1 }, { -6, 3 }, { -7, 2 } }) do
    local b = S.bloc(c[1], -1, c[2]); if not b or S.liquide(b) then etanche = false end
  end
  for _, x in ipairs({ -5, -6 }) do local b = S.bloc(x, -2, 2); if not b or S.liquide(b) then etanche = false end end
  verifier(etanche, "murs et sol du moule pleins, trous bouches")
  verifier(#S.casses == 0, "ni Crucible ni Torch casses " .. table.concat(S.casses, " "))
  verifier(not S.casse, "aucun bloc protege casse")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "rentree a la base")
end

print("1. tout depuis Dirt et pousses, jusqu'a la 1re Obsidian")
do
  local S = base(KIT)
  local ok = lancer(S)
  verifier(ok, "termine sans erreur")
  verifier(total(S, OBS) == 1, "1 Obsidian (" .. total(S, OBS) .. ")")
  installe(S)
  verifier(total(S, "minecraft:oak_sapling") >= 16, "16 pousses laissees")
  verifier(total(S, "minecraft:sugar_cane") == 12, "Sugar Cane intactes")
  verifier(S.eauVersee == 1, "une seule eau versee")
  local t0, eau, os_ = S.temps, S.eauVersee, S.composte
  verifier(lancer(S) and total(S, OBS) == 2, "2e essai : une Obsidian de plus")
  verifier(S.eauVersee == eau and S.composte == os_, "sans nouvelle eau ni compost")
  print(("     2e Obsidian en %.0f s"):format(S.temps - t0))
end

print("1b. pas une Cobblestone au depot (gardienne) : elle en mine pour le moule, puis pour la lave")
for _, graine in ipairs({ 0, 3, 8 }) do
  local kit = {}
  for _, it in ipairs(KIT) do if it[1] ~= "minecraft:cobblestone" then kit[#kit + 1] = it end end
  local S = base(kit)
  -- atelier et Crucible deja faits, moule en attente : la partie de Frank
  S.poser(-3, -1, 1, { name = "minecraft:torch" })
  S.poser(-3, 0, 1, { name = CRU, solides = 0, lave = 0 })
  local f = io.open(S.dossier .. "/creuset", "w")
  f:write(S.textutils.serialize({ creuset = true, raison = "il me faut 8 Cobblestone pour le moule a Obsidian" })); f:close()
  local ok = lancer(S, graine > 0 and graine or nil)
  verifier(ok and total(S, OBS) >= 1, "Obsidian faite, graine " .. graine)
  installe(S)
end

print("2. redemarrages en plein travail")
for graine = 1, 25 do
  local S = base(KIT)
  local ok, n = lancer(S, graine)
  verifier(ok and total(S, OBS) >= 1, ("graine %d, %d coupures : %d Obsidian"):format(graine, n, total(S, OBS)))
  installe(S)
end

print("3. materiel donne a la main au labo : 7 Clay Ball, 7 Bone Meal, 1 Water Bucket")
do
  local S = base({ { "minecraft:clay_ball", 7 }, { "minecraft:bone_meal", 7 }, { "minecraft:water_bucket", 1 },
    { "minecraft:bucket", 1 }, { "minecraft:oak_log", 20 }, { "minecraft:cobblestone", 64 } })
  verifier(lancer(S) and total(S, OBS) == 1, "1 Obsidian")
  verifier(not S.composte, "pas de Composter")
  installe(S)
end

print("4. sans Ex Deorum : arret propre, avec la raison")
do
  local S = base({ { "minecraft:clay_ball", 7 }, { "minecraft:bone_meal", 7 }, { "minecraft:cobblestone", 64 } })
  S.sansMod = "exdeorum"
  verifier(lancer(S), "termine")
  verifier(sortie(S):find("Ex Deorum est-il installe", 1, true) ~= nil, "elle dit que le mod manque")
  verifier(total(S, "minecraft:clay_ball") == 7 and total(S, "minecraft:bone_meal") == 7, "rien de perdu")
end

print("5. Crucible repris a la main : elle s'en rend compte")
do
  local S = base(KIT)
  lancer(S)
  S.poser(-3, 0, 1, nil)
  S.depot.inv[40] = { name = CRU, count = 1 }
  S.creuse = nil                         -- elle reprend la Torch et la repose
  verifier(lancer(S) and total(S, OBS) == 2, "repose et servi : 2 Obsidian")
  installe(S)
end

print("6. eau du moule disparue : lave reprise, moule refait")
do
  local S = base(KIT)
  lancer(S)
  S.poser(-6, -1, 2, nil)
  verifier(lancer(S) and total(S, OBS) == 2, "2 Obsidian")
  verifier(S.eauVersee == 2 and bloc(S, -5, -1, 2) ~= "minecraft:lava", "eau reversee, pas de lave oubliee")
  installe(S)
end

print("7. aucune Dirt au depot : elle va en creuser, meme avec des redemarrages")
for _, graine in ipairs({ false, 41, 977 }) do
  local kit = {}
  for i = 2, #KIT do kit[#kit + 1] = KIT[i] end
  local S = base(kit)
  verifier(lancer(S, graine or nil) and total(S, OBS) >= 1, "Obsidian sans Dirt fournie (coupee juste a la fin, elle en refait une), graine " .. tostring(graine))
  installe(S)
end

print("8. Shears pour la bucheronne, une seule fois, et les feuilles avant les pousses")
do
  local FEUILLES, SHEARS = "minecraft:oak_leaves", "minecraft:shears"
  local function essai(nee)
    local S = base({ { "minecraft:dirt", 24 }, { "minecraft:oak_sapling", 64 }, { FEUILLES, 64 }, { FEUILLES, 64 },
      { FEUILLES, 64 }, { FEUILLES, 64 }, { "minecraft:oak_log", 20 }, { "minecraft:cobblestone", 64 },
      { "minecraft:cobblestone", 32 }, { "minecraft:iron_ingot", 12 }, { "minecraft:sugar_cane", 12 } })
    if nee then
      local f = S.fs.open("usine", "w")
      f.write('{ roles = { bucheronne = 5 } }')
      f.close()
    end
    verifier(lancer(S) and total(S, OBS) == 1, "1 Obsidian")
    verifier(total(S, "minecraft:oak_sapling") == 64, "aucune pousse au Composter")
    return S
  end
  local S = essai(true)
  verifier(total(S, SHEARS) == 1, "1 Shears au depot : " .. total(S, SHEARS))
  verifier(total(essai(false), SHEARS) == 0, "pas de Shears sans bucheronne")
end

print("9. Controller sans case pour les Shears : elle les garde, le dit, puis les depose")
do
  local SHEARS = "minecraft:shears"
  local S = base({ { "minecraft:dirt", 24 }, { "minecraft:oak_sapling", 64 }, { "minecraft:oak_sapling", 64 },
    { "minecraft:oak_log", 20 }, { "minecraft:cobblestone", 64 }, { "minecraft:iron_ingot", 12 } })
  S.bloc(0, 0, -1).name = "functionalstorage:storage_controller"
  S.bloc(0, 0, -1).tiroirs = true
  local f = S.fs.open("usine", "w")
  f.write('{ roles = { bucheronne = 5 } }')
  f.close()
  S.refuserObjet = SHEARS
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "creuset")
  verifier(compte(S.t.inv, SHEARS) == 1 and compte(S.depot.inv, SHEARS) == 0, "une paire, gardee sur elle")
  verifier(sortie(S):find("Shears refusees par le depot", 1, true) ~= nil, "le journal le dit")
  verifier(not sortie(S):find("Shears au depot pour", 1, true), "et ne pretend pas les avoir deposees")
  S.refuserObjet = nil
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  verifier(sortie(S):find("Shears au depot pour", 1, true) ~= nil and total(S, SHEARS) == 1, "deposees au passage suivant")
end

print("9b. partie ou la tonte a use la paire : la gardienne en depose une neuve")
do
  local SHEARS = "minecraft:shears"
  local S = base({ { "minecraft:dirt", 24 }, { "minecraft:oak_sapling", 64 }, { "minecraft:oak_sapling", 64 },
    { "minecraft:oak_log", 20 }, { "minecraft:cobblestone", 64 }, { "minecraft:iron_ingot", 12 }, { "minecraft:clay_ball", 7 } })
  local f = S.fs.open("usine", "w")
  f.write('{ roles = { bucheronne = 5 } }')
  f.close()
  f = S.fs.open("creuset", "w")
  f.write('{ shears = true }')
  f.close()
  S.ajouter(SHEARS, 1)
  for s = 1, 16 do if S.t.inv[s] and S.t.inv[s].name == SHEARS then S.t.inv[s].damage = 3 end end
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "creuset")
  local neuves = 0
  for _, it in pairs(S.depot.inv) do
    if it.name == SHEARS and (it.damage or 0) == 0 then neuves = neuves + 1 end
  end
  verifier(neuves >= 1, "une paire au depot pour la bucheronne : " .. neuves)
end

print("10. l'Obsidian est deja la (lave des galeries) : le Crucible et le moule se montent quand meme")
do
  local S = base(KIT)
  S.limiteActions = S.actions + 40
  sim.lancer(S, PROG, "creuset")
  local f = S.fs.open("etat_pionniere", "r")
  local etat, n = f.readAll():gsub('("creusetVoulu"%] = )1', "%10")
  f.close()
  verifier(n == 1, "essai prepare : aucune Obsidian voulue")
  f = S.fs.open("etat_pionniere", "w")
  f.write(etat)
  f.close()
  S.limiteActions = nil
  borner(S)
  local ok, err = sim.lancer(S, PROG, "reprendre")
  verifier(ok, "tourne sans erreur " .. tostring(err))
  installe(S)
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
