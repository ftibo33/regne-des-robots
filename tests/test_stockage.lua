-- Tests du stockage Functional Storage (Controller + Drawers).
io.stdout:setvbuf("no")
-- Lancer depuis la racine du depot : lua tests/test_stockage.lua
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
local function base(coffre)
  local S = sim.nouveau({ fuel = 3000, monde = prairie })
  S.depot = S.coffre(0, 0, -1)
  if coffre then
    S.depot.taille = 54
  else
    S.poser(0, 0, -1, { name = "functionalstorage:storage_controller", inv = {}, taille = 0 })
    S.depot = S.bloc(0, 0, -1)
  end
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:crafting_table", 1 } }) do
    S.ajouter(it[1], it[2])
  end
  S.reglages = { PURGES = false }
  return S
end
-- nouveau lancement du programme (la tortue du simulateur redemarre tournee
-- vers le nord : on efface l'etat, calibrer() retrouve l'orientation)
local function relancer(S)
  os.remove(S.dossier .. "/etat_pionniere")
  return sim.lancer(S, PROG, "stockage")
end
local function drawers(S)
  local n = 0
  for _, b in pairs(S.blocs) do
    if b and b.name and b.name:match("^functionalstorage:oak_[124]$") then n = n + 1 end
  end
  return n
end

print("1. depot en coffre : rien ne change")
do
  local S = base(true)
  S.ajouter("functionalstorage:oak_1", 2)
  local ok, err = sim.lancer(S, PROG, "stockage")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(drawers(S) == 0, "aucun Drawer pose")
end

print("2. kit : 3 Drawers 1x1 + outil, poses et relies au premier passage")
do
  local S = base(false)
  S.ajouter("functionalstorage:oak_1", 3)
  S.ajouter("functionalstorage:linking_tool", 1)
  local ok, err = sim.lancer(S, PROG, "stockage")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(drawers(S) == 3, "3 Drawers poses (" .. drawers(S) .. ")")
  for i, x in ipairs({ -2, -3, -4 }) do
    local b = S.bloc(x, 0, -1)
    verifier(b and b.name == "functionalstorage:oak_1" and b.lie, "Drawer " .. i .. " en x=" .. x .. " relie")
  end
  verifier(S.depot.taille == 3, "le Controller voit 3 cases (" .. S.depot.taille .. ")")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "retour a la base")
  verifier(not S.casse, "rien de casse")
  -- 2e passage : rien de plus (assez de cases libres)
  ok, err = relancer(S)
  verifier(ok and drawers(S) == 3, "2e passage : rien de plus")
end

print("3. cases libres basses + buches : fabrique 4 Drawers 2x2 et les pose")
do
  local S = base(false)
  S.ajouter("functionalstorage:oak_1", 2)
  S.ajouter("functionalstorage:linking_tool", 1)
  sim.lancer(S, PROG, "stockage")
  -- la case 1 est occupee par du stock : le retrait passe par le coffre du haut
  S.depot.inv = {}
  S.depot.inv[1] = { name = "minecraft:cobblestone", count = 64 }
  S.depot.inv[2] = { name = "minecraft:oak_log", count = 40 }
  S.depot.inv[3] = { name = "minecraft:stone", count = 64 }
  S.depot.taille = 3
  local ok, err = relancer(S)
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(drawers(S) == 6, "2 + 4 Drawers (" .. drawers(S) .. ")")
  verifier(tout(S, "minecraft:oak_log") == 30, "10 buches utilisees (" .. tout(S, "minecraft:oak_log") .. ")")
  local b = S.bloc(-4, 0, -1)
  verifier(b and b.name == "functionalstorage:oak_4" and b.lie, "un 2x2 relie en x=-4")
  verifier(S.depot.taille == 3 + 16, "Controller : 19 cases (" .. S.depot.taille .. ")")
  verifier(not S.casse, "rien de casse")
  verifier(compte(S.carbu.inv, "minecraft:coal") == 64 and compte(S.carbu.inv, "minecraft:oak_log") == 0,
    "coffre du haut : charbon intact, aucune buche oubliee")
end

print("4. buches insuffisantes : rien fabrique, raison au journal")
do
  local S = base(false)
  S.ajouter("functionalstorage:linking_tool", 1)
  S.depot.inv = { [1] = { name = "minecraft:oak_log", count = 12 } }
  S.depot.taille = 2
  local ok = sim.lancer(S, PROG, "stockage")
  verifier(ok and drawers(S) == 0, "aucun Drawer fabrique")
  verifier(tout(S, "minecraft:oak_log") == 12, "buches intactes")
end

print("2b. Linking Tool et Drawers du kit au Controller : repris et poses")
do
  local S = base(false)
  S.poser(0, 0, -1, { name = "functionalstorage:storage_controller", inv = {
    [2] = { name = "functionalstorage:linking_tool", count = 1 },
    [3] = { name = "functionalstorage:oak_1", count = 2 } }, taille = 3 })
  S.depot = S.bloc(0, 0, -1)
  local ok, err = sim.lancer(S, PROG, "stockage")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(drawers(S) == 2, "2 Drawers du depot poses (" .. drawers(S) .. ")")
  verifier(S.depot.taille == 3 + 2, "relies : Controller " .. S.depot.taille .. " cases")
end

print("5. liaison refusee : Drawers poses, repris au passage suivant")
do
  local S = base(false)
  S.ajouter("functionalstorage:oak_1", 2)
  S.ajouter("functionalstorage:linking_tool", 1)
  S.refuserLiaison = true
  sim.lancer(S, PROG, "stockage")
  verifier(drawers(S) == 2 and S.depot.taille == 0, "2 poses, 0 reliees")
  S.refuserLiaison = false
  -- l'etat sur disque est conserve : le simulateur doit reprendre la meme orientation
  local f = io.open(S.dossier .. "/etat_pionniere"); local e = load("return " .. f:read("a"))(); f:close()
  S.tortue.dir = e.dir
  local ok, err = sim.lancer(S, PROG, "stockage")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(drawers(S) == 2 and S.depot.taille == 2, "liaison refaite (" .. S.depot.taille .. " cases)")
end

local function controleurOrdre(inv, taille)
  return { name = "functionalstorage:storage_controller", inv = inv, taille = taille, tiroirs = true, ordre = true }
end
local function pop(inv, nom)
  local l = {}
  for s, it in pairs(inv) do if it.name == nom then l[#l + 1] = s .. ":" .. it.count end end
  table.sort(l)
  return table.concat(l, " ")
end

print("9. doublons deja dans le Controller : regroupes, coffre du haut intact")
do
  local S = base(false)
  S.poser(0, 0, -1, controleurOrdre({
    [1] = { name = "minecraft:cobblestone", count = 10 },
    [2] = { name = "minecraft:redstone", count = 204 },
    [3] = { name = "minecraft:glass", count = 3 },
    [4] = { name = "minecraft:redstone", count = 2 },
    [5] = { name = "minecraft:glass", count = 242 } }, 8))
  S.depot = S.bloc(0, 0, -1)
  local ok, err = sim.lancer(S, PROG, "stockage")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(pop(S.depot.inv, "minecraft:redstone") == "2:206", "redstone : une seule case (" .. pop(S.depot.inv, "minecraft:redstone") .. ")")
  verifier(pop(S.depot.inv, "minecraft:glass") == "3:245", "verre : une seule case, la plus proche du debut (" .. pop(S.depot.inv, "minecraft:glass") .. ")")
  verifier(S.depot.inv[1].count == 10, "cobblestone intacte")
  local n = 0
  for _ in pairs(S.carbu.inv) do n = n + 1 end
  verifier(n == 1 and S.carbu.inv[1].count == 64, "coffre du haut : charbon seul, tampon vide")
end

print("10. depot en case vide plus tot : le doublon est regroupe aussitot")
do
  local S = base(false)
  S.poser(0, 0, -1, controleurOrdre({ [3] = { name = "minecraft:redstone", count = 200 } }, 4))
  S.depot = S.bloc(0, 0, -1)
  S.ajouter("functionalstorage:oak_1", 1)
  S.ajouter("functionalstorage:linking_tool", 1)
  S.ajouter("minecraft:redstone", 5)
  local ok, err = sim.lancer(S, PROG, "stockage")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(pop(S.depot.inv, "minecraft:redstone") == "1:205", "redstone : une seule case (" .. pop(S.depot.inv, "minecraft:redstone") .. ")")
end

if echecs > 0 then print(echecs .. " ECHEC(S)") os.exit(1) end
print("TOUT EST BON")
