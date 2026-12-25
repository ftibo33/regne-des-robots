-- Tests de la laine : sans Ender Chest dans le kit, la pionniere va tondre un
-- mouton en pleine nature, puis fabrique les 2 Ender Chests de la mineuse.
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

local function mouton(x, z, laine, nom)
  return { x = x, y = sol(x, z) + 1, z = z, laine = laine, nom = nom }
end

local function partie(moutons, extra, chunky)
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
  S.moutons = moutons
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

print("1. un mouton blanc a 20 blocs : tonte, 2 Ender Chests, mineuse (avec des redemarrages)")
for _, pas in ipairs({ 20000, 1777 }) do
  local S = partie({ mouton(-6, 20, 2), mouton(10, -14, 3) }, TOUT, true)
  local ok = jouer(S, 80, pas, mineuseNee)
  verifier(ok, "la mineuse est nee (arret toutes les " .. pas .. " actions)")
  local t = S.bloc(0, 0, -4)
  verifier(t and nb(t.inv, "enderstorage:ender_chest") == 1, "elle a recu un Ender Chest")
  verifier(S.moutons[2].laine == 3, "le mouton dans le bois de la bucheronne n'est pas approche")
  verifier(S.tontes == 1, "un seul mouton tondu (" .. tostring(S.tontes) .. ")")
  verifier(#S.degats == 0, "rien creuse en surface que des vegetaux " .. table.concat(S.degats, " ; "))
  verifier(not S.dansLeBois, "elle contourne le bois")
  verifier(not S.casse, "rien de protege casse")
end

print("2. couleurs : un mouton noir (1) puis un blanc (1) puis un noir (2)")
do
  local S = partie({ mouton(5, 8, 1, "minecraft:black_wool"), mouton(-8, 8, 1),
    mouton(14, 4, 2, "minecraft:black_wool") }, { TOUT[4] }, true)
  local function noires(s) return nb(s.depot.inv, "minecraft:black_wool") >= 2 end
  verifier(jouer(S, 40, 5000, noires), "elle continue jusqu'a 2 laines de la meme couleur")
  local e = etat(S)
  verifier(e and e.obsidienneVoulue, "l'obsidienne rencontree en minant est gardee comme un minerai")
end

print("3. aucun mouton, pas de controleur : elle reste dans le rayon et reprend le minage")
do
  local S = partie({}, { TOUT[4] }, false)
  local function fini(s)
    local l = s.textutils.unserialize(lireFichier(s.dossier .. "/laine") or "nil")
    local e = etat(s)
    return l and l.fini and e and (e.creuses or 0) > 0
  end
  verifier(jouer(S, 80, 5000, fini), "zone parcourue, puis minage")
  verifier((S.loin or 0) <= 28, "jamais loin de la base (" .. tostring(S.loin) .. ")")
  verifier(S.tortue.fuel > 0, "jamais en panne")
  verifier(not S.plonge, "elle passe au-dessus de la riviere sans y plonger")
end

print("4. les 2 Ender Chests du kit sont la : aucune sortie")
do
  local S = partie({ mouton(4, 7, 2) }, { { "enderstorage:ender_chest", 2 }, TOUT[4], TOUT[5] }, true)
  verifier(jouer(S, 40, 5000, mineuseNee), "la mineuse nait comme avant")
  verifier(not S.tontes and not lireFichier(S.dossier .. "/laine"), "pas de recherche de laine")
end

print("5. `pionniere laine` : la gardienne fait 2 coffres de plus sans toucher a la mineuse")
do
  local S = partie({ mouton(-6, 14, 2) }, TOUT, false)
  S.depot.inv[29] = { name = "enderstorage:ender_chest", count = 1 }
  local f = io.open(S.dossier .. "/usine", "w")
  f:write(S.textutils.serialize({ roles = { bucheronne = 1, fermiere = 2, mineuse = 3 }, nees = 3 })); f:close()
  jouer(S, 60, 3000, function(s) local e = etat(s); return e and e.gardienne and e.jumeau end)
  local e = etat(S)
  verifier(e and e.gardienne and not S.tontes, "gardienne, aucune tonte d'elle-meme")
  sim.lancer(S, PROG, "laine")
  local avant = nb(S.depot.inv, "enderstorage:ender_chest")
  for _ = 1, 40 do
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
    if not etat(S).laineEssai then break end
  end
  verifier(S.tontes == 1, "mouton tondu")
  verifier(nb(S.depot.inv, "enderstorage:ender_chest") + nb(S.tortue.inv, "enderstorage:ender_chest") == avant + 2, "2 Ender Chests de plus")
  e = etat(S)
  verifier(e.gardienne and not e.laineEssai, "elle reste gardienne, essai termine")
end

os.remove(PROG)
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
