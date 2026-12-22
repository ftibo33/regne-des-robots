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

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:sand", 128 },
  { "minecraft:oak_log", 32 }, { "minecraft:redstone", 5 },
  { "computercraft:disk", 1 }, { "computercraft:wireless_modem_normal", 1 },
  { "minecraft:ender_pearl", 16 }, { "endertendril:ender_tendril_seed", 4 },
  { "minecraft:oak_sapling", 16 }, { "minecraft:dirt", 8 },
  { "advancedperipherals:chunk_controller", 1 },
  { "enderstorage:ender_chest", 2 },
}

-- manquants : { nom = quantite } ; remplace la quantite du kit (0 = absent)
local function base(manquants, sansCoffreCarbu)
  manquants = manquants or {}
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  if not sansCoffreCarbu then
    S.carbu = S.coffre(0, 1, 0)
    for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  end
  S.tampon = S.coffre(1, 0, 0)
  for _, it in ipairs(KIT) do
    local n = manquants[it[1]] or it[2]
    if n > 0 then S.ajouter(it[1], n) end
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

print("2. indispensable manquant : elle attend, puis repart quand on l'ajoute")
do
  local S = base({ ["minecraft:redstone"] = 1, ["computercraft:disk"] = 0 })
  local dormi = 0
  S.surTemps = function(dt)
    if dt == 10 then
      dormi = dormi + 1
      if dormi == 3 then
        S.ajouter("minecraft:redstone", 4)
        S.ajouter("computercraft:disk", 1)
      end
    end
  end
  S.limiteActions = S.actions + 400
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("INDISPENSABLE, il manque") ~= nil, "annonce ce qui manque")
  verifier(o:find("redstone 1/5") ~= nil, "redstone 1/5")
  verifier(o:find("disquette") ~= nil, "disquette")
  verifier(dormi >= 3, "elle a attendu (" .. dormi .. " pauses)")
  verifier(o:find("Kit complet") ~= nil, "kit complet apres ajout")
  verifier(existe(S, "etat_pionniere"), "le chantier demarre ensuite")
  local _, n = o:gsub("INDISPENSABLE", "")
  verifier(n == 1, "le message n'est pas repete a chaque attente")
end

print("3. facultatif manquant : simple avertissement, elle continue")
do
  local S = base({ ["trashcans:item_trash_can"] = 0, ["advancedperipherals:chunk_controller"] = 0,
    ["minecraft:sand"] = 0, ["minecraft:redstone"] = 4 })
  S.limiteActions = S.actions + 300
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("Facultatif") ~= nil, "avertissement facultatif")
  verifier(o:find("poubelle") ~= nil and o:find("chunk controller") ~= nil and o:find("sable 0/64") ~= nil,
    "poubelle, chunk controller, sable signales")
  verifier(o:find("redstone 4/5") ~= nil, "redstone 4/5 (facultatif au-dessus de 3)")
  verifier(o:find("INDISPENSABLE") == nil, "pas d'attente")
  verifier(existe(S, "etat_pionniere"), "le chantier demarre")
end

print("3b. bûches et pousses de chene : indispensables")
do
  local S = base({ ["minecraft:oak_log"] = 2, ["minecraft:oak_sapling"] = 0 })
  S.limiteActions = S.actions + 60
  sim.lancer(S, "tortues/pionniere.lua", "base")
  local o = sortie(S)
  verifier(o:find("INDISPENSABLE") ~= nil and o:find("buches 2/16") ~= nil
    and o:find("pousses chene 0/16") ~= nil, "bûches et pousses signalées comme manque")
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
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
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
  local S = base({ ["computercraft:disk"] = 0 })
  S.limiteActions = S.actions + 300
  sim.lancer(S, "tortues/pionniere.lua", "base", "tant-pis")
  verifier(sortie(S):find("tant%-pis") ~= nil, "message tant-pis")
  verifier(existe(S, "etat_pionniere"), "le chantier demarre")
end

print("6. pas de verification quand la base est deja avancee")
do
  local S = base({ ["computercraft:disk"] = 0 })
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

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
