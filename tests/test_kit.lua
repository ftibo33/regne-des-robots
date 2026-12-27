-- Tests de la verification du kit au premier depart de `pionniere base`.
-- Lancer depuis la racine du depot : lua tests/test_kit.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function monde(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

-- le kit de docs/installation.md (les 256 Coal sont dans le coffre du haut)
local KIT = {
  { "minecraft:crafting_table", 1 }, { "minecraft:ender_pearl", 16 },
  { "endertendril:ender_tendril_seed", 4 }, { "advancedperipherals:chunk_controller", 1 },
  { "minecraft:sugar_cane", 12 }, { "minecraft:sheep_spawn_egg", 1 },
  { "chickenchunks:chunk_loader", 1 },
}

-- manquants : { nom = quantite } ; remplace la quantite du kit (0 = absent)
local function base(manquants, sansCoffreCarbu, dansDepot)
  manquants = manquants or {}
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  if not sansCoffreCarbu then
    S.carbu = S.coffre(0, 1, 0)
    for i = 1, 4 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  end
  S.tampon = S.coffre(1, 0, 0)
  for _, it in ipairs(KIT) do
    local n = manquants[it[1]] or it[2]
    if n > 0 and not dansDepot then S.ajouter(it[1], n) end
    if n > 0 and dansDepot then
      -- tout le kit au coffre de depot (piles pleines, comme un /give puis un rangement)
      local reste, slot = n, 10
      while reste > 0 do
        while S.depot.inv[slot] do slot = slot + 1 end
        local k = math.min(reste, it[1] == "minecraft:ender_pearl" and 16 or 64)
        S.depot.inv[slot] = { name = it[1], count = k }
        reste = reste - k
      end
    end
  end
  for _, n in ipairs({ "central.lua", "maj.lua", "fermiere.lua", "bucheronne.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  return S
end

local function sortie(S) return table.concat(S.sortie, "\n") end
local function existe(S, nom)
  local f = io.open(S.dossier .. "/" .. nom, "r")
  if f then f:close() return true end
  return false
end

print("1. kit complet : aucun message de manque, le chantier demarre")
do
  local S = base()
  S.limiteActions = S.actions + 300
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("Kit complet") ~= nil, "'Kit complet'")
  verifier(o:find("INDISPENSABLE") == nil, "rien d'indispensable")
  verifier(existe(S, "etat_pionniere"), "le chantier est enregistre")
end

print("1b. tout le kit au coffre de depot : elle prend ce qu'il lui faut sur elle")
do
  local S = base(nil, nil, true)
  S.limiteActions = S.actions + 400
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("Kit complet") ~= nil, "'Kit complet' avec le kit au depot")
  verifier(o:find("INDISPENSABLE") == nil, "rien d'indispensable")
  local function sur(nom) local n = 0 for _, it in pairs(S.t.inv) do if it.name == nom then n = n + it.count end end return n end
  local function au(nom) local n = 0 for _, it in pairs(S.depot.inv) do if it.name == nom then n = n + it.count end end return n end
  verifier(au("minecraft:crafting_table") == 0 and au("advancedperipherals:chunk_controller") == 0,
    "Crafting Table et Chunk Controller pris au depot")
  verifier(au("minecraft:ender_pearl") + sur("minecraft:ender_pearl") == 16, "les 16 Ender Pearl sont la")
  verifier(existe(S, "etat_pionniere"), "le chantier demarre")
end

print("2. indispensable manquant : elle attend, puis repart quand on l'ajoute")
do
  local S = base({ ["minecraft:ender_pearl"] = 0, ["minecraft:sugar_cane"] = 1 })
  local dormi = 0
  S.surTemps = function(dt)
    if dt == 10 then
      dormi = dormi + 1
      if dormi == 3 then
        S.ajouter("minecraft:ender_pearl", 16)
        S.ajouter("minecraft:sugar_cane", 11)
      end
    end
  end
  S.limiteActions = S.actions + 400
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("INDISPENSABLE, il manque") ~= nil, "annonce ce qui manque")
  verifier(o:find("Ender Pearl 0/16") ~= nil, "Ender Pearl 0/16")
  verifier(o:find("Sugar Cane 1/12") ~= nil, "Sugar Cane 1/12 (moins de 3 : pas de Floppy Disk)")
  verifier(dormi >= 3, "elle a attendu (" .. dormi .. " pauses)")
  verifier(o:find("Kit complet") ~= nil, "kit complet apres ajout")
  verifier(existe(S, "etat_pionniere"), "le chantier demarre ensuite")
  local _, n = o:gsub("INDISPENSABLE", "")
  verifier(n == 1, "le message n'est pas repete a chaque attente")
end

print("3. facultatif manquant : simple avertissement, elle continue")
do
  local S = base({ ["advancedperipherals:chunk_controller"] = 0, ["minecraft:sheep_spawn_egg"] = 0,
    ["endertendril:ender_tendril_seed"] = 0, ["minecraft:sugar_cane"] = 6, ["minecraft:ender_pearl"] = 8 })
  S.limiteActions = S.actions + 300
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("Facultatif") ~= nil, "avertissement facultatif")
  verifier(o:find("Chunk Controller") ~= nil and o:find("Sheep Spawn Egg") ~= nil and o:find("Ender Tendril Seed 0/4") ~= nil,
    "Chunk Controller, Sheep Spawn Egg, Ender Tendril Seed signales")
  verifier(o:find("Sugar Cane 6/12") ~= nil and o:find("Ender Pearl 8/16") ~= nil, "Sugar Cane 6/12, Ender Pearl 8/16")
  verifier(o:find("INDISPENSABLE") == nil, "pas d'attente")
  verifier(existe(S, "etat_pionniere"), "le chantier demarre")
end

print("3b. rien de l'ancien kit n'est reclame ; Coal : 64 au moins, 256 voulus")
do
  local S = base()
  S.carbu.inv = { { name = "minecraft:coal", count = 40 } }
  S.limiteActions = S.actions + 60
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("INDISPENSABLE") ~= nil and o:find("Coal 40/256") ~= nil, "Coal 40/256 : elle attend")
  for _, m in ipairs({ "buches", "pousses", "redstone", "disquette", "sable", "seau", "poubelle", "modem", "Tank", "Ender Chest", "Linking" }) do
    verifier(not o:find(" - " .. m), "ne reclame pas : " .. m)
  end
end

print("4. coffre carburant absent : indispensable")
do
  local S = base({}, true)
  S.limiteActions = S.actions + 60
  sim.lancer(S, "tortues/pionniere.lua", "base")
  verifier(sortie(S):find("coffre de charbon AU%-DESSUS") ~= nil, "coffre de charbon signale")
  local o = sortie(S)
  local e = S.textutils.unserialize(io.open(S.dossier .. "/etat_pionniere"):read("a") or "nil")
  verifier(not e or e.kitAVerifier == true, "rien n'avance : la verification reste a refaire")
  -- on ajoute le coffre puis `reprendre` : la verification repart
  S.carbu = S.coffre(0, 1, 0)
  for i = 1, 4 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  local avant = #S.sortie
  S.limiteActions = S.actions + 300
  local okr, errr = sim.lancer(S, "tortues/pionniere.lua", "reprendre")
  if os.getenv("DBG") then print(okr, errr, io.open(S.dossier .. "/etat_pionniere") ~= nil) end
  local r = table.concat(S.sortie, "\n", avant + 1)
  if os.getenv("DBG") then print(r) end
  verifier(r:find("Kit complet") ~= nil, "reprendre refait la verification")
  local e2 = S.textutils.unserialize(io.open(S.dossier .. "/etat_pionniere"):read("a"))
  verifier(e2.kitAVerifier == nil, "drapeau efface ensuite")
end

print("5. `tant-pis` : elle continue malgre l'indispensable")
do
  local S = base({ ["minecraft:ender_pearl"] = 0 })
  S.limiteActions = S.actions + 300
  sim.lancer(S, "tortues/pionniere.lua", "base", "tant-pis")
  verifier(sortie(S):find("tant%-pis") ~= nil, "message tant-pis")
  verifier(existe(S, "etat_pionniere"), "le chantier demarre")
end

print("6. pas de verification quand la base est deja avancee")
do
  local S = base({ ["minecraft:ender_pearl"] = 0 })
  local f = io.open(S.dossier .. "/base_central", "w"); f:write("{}"); f:close()
  S.limiteActions = S.actions + 300
  sim.lancer(S, "tortues/pionniere.lua", "base")
  verifier(sortie(S):find("Verification du kit") == nil, "aucune verification")
end

print("7. pas de verification a la reprise apres redemarrage")
do
  local S = base()
  S.limiteActions = S.actions + 300
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local avant = #S.sortie
  S.limiteActions = S.actions + 100
  sim.lancer(S, "tortues/pionniere.lua", "reprendre")
  local o = table.concat(S.sortie, "\n", avant + 1)
  verifier(o:find("Verification du kit") == nil, "aucune verification a la reprise")
end

print("8. le Chunk Loader du depot est pose a droite, derriere la base")
do
  local S = base(nil, false, true)
  local function pose()
    local b = S.bloc(6, -1, -7)
    return b ~= nil and b.name == "chickenchunks:chunk_loader"
  end
  S.arretSi = pose
  S.limiteActions = S.actions + 60000
  sim.lancer(S, "tortues/pionniere.lua", "base")
  verifier(pose(), "Chunk Loader pose en x=6 y=-1 z=-7")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
