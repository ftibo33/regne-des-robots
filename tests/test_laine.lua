-- Tests de la laine : sans Ender Chest dans le kit, la pionniere fabrique un
-- Crook pour la bucheronne, puis, avec les String rapportees au depot (ici
-- posees a la main), la Wool et les 2 Ender Chests de la mineuse.
-- Lancer depuis la racine du depot : lua5.4 tests/test_laine.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function lireFichier(chemin)
  local f = io.open(chemin, "r")
  if not f then return nil end
  local t = f:read("a"); f:close(); return t
end
local function nb(inv, nom)
  local n = 0
  for _, it in pairs(inv or {}) do if it and it.name == nom then n = n + it.count end end
  return n
end
local PROG = os.tmpname() .. "_pionniere.lua"
os.execute("cp tortues/pionniere.lua " .. PROG)

-- Collines loin de la base, riviere en x = -16..-13, falaise en z = 30, un
-- arbre en (6, 12), bois de la bucheronne derriere.
local function sol(x, z)
  if math.max(math.abs(x), math.abs(z)) <= 9 then return -1 end
  if z >= 30 then return 6 end
  return -1 + math.floor(2.5 * math.sin(x / 6) + 2.5 * math.cos(z / 7))
end
local monde = function(x, y, z)
  local h = sol(x, z)
  if x == 6 and z == 12 and y > h and y <= h + 5 then return { name = "minecraft:oak_log" } end
  if math.abs(x - 6) <= 2 and math.abs(z - 12) <= 2 and y >= h + 4 and y <= h + 6 then
    return { name = "minecraft:oak_leaves" }
  end
  if x >= -16 and x <= -13 and y == h then return { name = "minecraft:water", tags = { ["minecraft:replaceable"] = true } } end
  if y == h + 1 and (x * 31 + z * 17) % 11 == 0 then return { name = "minecraft:short_grass", rien = true } end
  if y > h then return nil end
  if y == h then return { name = "minecraft:grass_block" } end
  if y >= h - 3 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

local function partie(extra, chunky)
  local S = sim.nouveau({ fuel = 3000, monde = function(x, y, z) return monde(x, y, z) end })
  S.depot = S.coffre(0, 0, -1, 54)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 8 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
      { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 64 }, { "minecraft:sand", 64 },
      { "minecraft:oak_log", 32 }, { "minecraft:redstone", 5 }, { "computercraft:disk", 1 },
      { "minecraft:ender_pearl", 1 } }) do S.ajouter(it[1], it[2]) end
  if chunky then S.tortue.gauche = "advancedperipherals:chunk_controller" end
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  local i = 30
  for _, it in ipairs(extra) do S.depot.inv[i] = { name = it[1], count = it[2] }; i = i + 1 end
  S.reglages = { RECOLTE_SABLE = false, PAROIS = false }
  local f = io.open(S.dossier .. "/usine", "w")
  f:write(S.textutils.serialize({ roles = { bucheronne = 1, fermiere = 2 }, nees = 2 })); f:close()
  -- blocs creuses en surface, hors de la base : seulement des vegetaux
  S.degats = {}
  S.creuse = function(x, y, z, b)
    local e = S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
    if e and e.laine then
      S.tour = true
      local seuil = x == 0 and z >= 0 and z <= 2
      if not seuil and not (b.name:find("leaves") or b.name:find("grass$")) then
        S.degats[#S.degats + 1] = b.name .. " " .. x .. "," .. y .. "," .. z
      end
    end
  end
  S.surveiller = function(T)
    if T.y == sol(T.x, T.z) and T.x >= -16 and T.x <= -13 and T.y > -10 and math.abs(T.z) > 1 then S.plonge = true end
    if math.max(math.abs(T.x), math.abs(T.z)) > 2 and T.y > -10 then
      S.loin = math.max(S.loin or 0, math.abs(T.x), math.abs(T.z))
      if T.x >= 4 and T.x <= 24 and T.z <= -5 and T.z >= -23 then S.dansLeBois = true end
    end
  end
  return S
end
local function etat(S) return S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil") end
local function jouer(S, tours, pas, fini)
  for t = 1, tours do
    S.limiteActions = S.actions + pas
    local ok, err = sim.lancer(S, PROG, t == 1 and "base" or "reprendre")
    if not ok and not tostring(err):find("REDEMARRAGE") then error(err) end
    if fini(S) then return true end
  end
  return false
end
local TOUT = { { "minecraft:blaze_powder", 40 }, { "minecraft:obsidian", 4 }, { "minecraft:ender_pearl", 16 },
  { "minecraft:iron_ingot", 20 }, { "minecraft:diamond", 6 }, { "minecraft:redstone", 20 }, { "minecraft:oak_log", 32 } }
local function mineuseNee(S)
  local u = S.textutils.unserialize(lireFichier(S.dossier .. "/usine") or "nil")
  return u and u.roles and u.roles.mineuse ~= nil
end

local CROOK, FIL, COFFRE = "exdeorum:crook", "minecraft:string", "enderstorage:ender_chest"
local function crooks(S) return nb(S.depot.inv, CROOK) + nb(S.tortue.inv, CROOK) end

print("1. pas de String : un Crook au depot pour la bucheronne, puis les 2 Ender Chests (avec des redemarrages)")
for _, pas in ipairs({ 20000, 1777 }) do
  local S = partie(TOUT, true)
  verifier(jouer(S, 60, pas, function(s) return crooks(s) > 0 end), "Crook fabrique (arret toutes les " .. pas .. " actions)")
  verifier(not mineuseNee(S), "la mineuse attend la laine")
  S.depot.inv[50] = { name = FIL, count = 9 }          -- la bucheronne les rapporte
  local ok = jouer(S, 80, pas, mineuseNee)
  verifier(ok, "la mineuse est nee")
  local t = S.bloc(0, 0, -4)
  verifier(t and nb(t.inv, COFFRE) == 1, "elle a recu un Ender Chest")
  verifier(crooks(S) == 1, "un seul Crook (" .. crooks(S) .. ")")
  verifier(nb(S.depot.inv, FIL) == 1, "8 String employees, 1 reste")
  verifier(not S.casse, "rien de protege casse")
end

-- le numero de la base se lit dans le nom, comme dans une colonie
do
  local prog, k = lireFichier("tortues/pionniere.lua"):gsub("  if not K%.colonie%(%) then return 1 end\n", "", 1)
  assert(k == 1)
  local f = io.open(PROG, "w"); f:write(prog); f:close()
end
print("1b. colonie : la laine est teinte, bleue a la base 2, bleu clair a la base 3 ; jamais un coffre blanc")
for base, extra in pairs({ [2] = { "minecraft:lapis_lazuli", 2 }, [3] = { "minecraft:lapis_lazuli", 1, "minecraft:bone_meal", 1 } }) do
  local quoi = "base " .. base .. " : "
  local L = { table.unpack(TOUT) }
  local S = partie(L, true)
  S.etiquette = "pionniere" .. base
  S.depot.inv[50] = { name = FIL, count = 8 }
  local function journal() return (lireFichier(S.dossier .. "/journal.old") or "") .. (lireFichier(S.dossier .. "/journal") or "") end
  verifier(jouer(S, 60, 4000, function() return journal():find("Lapis Lazuli 0 /", 1, true) end), quoi .. "elle attend le Lapis Lazuli")
  verifier(not mineuseNee(S) and nb(S.depot.inv, COFFRE) == 0, quoi .. "pas de coffre blanc en attendant")
  for i = 1, #extra, 2 do S.depot.inv[50 + i] = { name = extra[i], count = extra[i + 1] } end
  verifier(jouer(S, 80, 4000, mineuseNee), quoi .. "la mineuse est nee")
  local c = base == 2 and "minecraft:blue_wool" or "minecraft:light_blue_wool"
  verifier((S.fabrique or {})[c] == 2 and etat(S).couleurCoffres .. "_wool" == c:sub(11), quoi .. "2 " .. c)
end
do
  local S = partie({ { COFFRE, 2 }, TOUT[4], TOUT[5] }, true)
  S.etiquette = "pionniere2"
  jouer(S, 15, 5000, mineuseNee)
  verifier(not mineuseNee(S) and (lireFichier(S.dossier .. "/journal") or ""):find("couleur inconnue", 1, true),
    "colonie, 2 coffres venus d'ailleurs : pas utilises, elle le dit")
end
os.execute("cp tortues/pionniere.lua " .. PROG)

print("2. les 2 Ender Chests du kit sont la : ni Crook ni sortie")
do
  local S = partie({ { COFFRE, 2 }, TOUT[4], TOUT[5] }, true)
  verifier(jouer(S, 40, 5000, mineuseNee), "la mineuse nait comme avant")
  verifier(crooks(S) == 0 and not lireFichier(S.dossier .. "/laine"), "pas de Crook, pas de sortie")
end

print("3. `pionniere laine` : la gardienne fait 2 coffres de plus sans toucher a la mineuse")
do
  local S = partie(TOUT, false)
  S.depot.inv[29] = { name = COFFRE, count = 1 }
  local f = io.open(S.dossier .. "/usine", "w")
  f:write(S.textutils.serialize({ roles = { bucheronne = 1, fermiere = 2, mineuse = 3 }, nees = 3 })); f:close()
  jouer(S, 60, 3000, function(s) local e = etat(s); return e and e.gardienne and e.jumeau end)
  S.depot.inv[50] = { name = FIL, count = 8 }
  sim.lancer(S, PROG, "laine")
  local avant = nb(S.depot.inv, COFFRE)
  for _ = 1, 40 do
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
    if not etat(S).laineEssai then break end
  end
  verifier(nb(S.depot.inv, COFFRE) + nb(S.tortue.inv, COFFRE) == avant + 2, "2 Ender Chests de plus")
  local e = etat(S)
  verifier(e.gardienne and not e.laineEssai, "elle reste gardienne, essai termine")
end

os.remove(PROG)
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
