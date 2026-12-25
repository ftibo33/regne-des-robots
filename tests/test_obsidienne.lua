-- Tests de l'obsidienne : seau d'eau pris a la riviere, verse sur la lave du
-- fond et toujours repris, puis Ender Chests (suite de tests/test_laine.lua).
-- Lancer depuis la racine du depot : lua5.4 tests/test_obsidienne.lua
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

print("1. sans Obsidian au depot : seau d'eau a la riviere, lave du fond -> Obsidian -> Ender Chests")
-- lave sous les galeries (y = -36) ; `grotte` : la galerie est a l'air libre
local LAC
local mondeSansLac = monde
local function mondeLac(x, y, z)
  if LAC and z >= 4 and z <= 300 then
    if y == -36 then return { name = "minecraft:lava" } end
    if LAC == "grotte" and (y == -35 or y == -34) then return nil end
  end
  return mondeSansLac(x, y, z)
end
local function eauAuFond(S)
  local n = 0
  for c, b in pairs(S.blocs) do
    if b and b.name == "minecraft:water" and tonumber(c:match(",(%-?%d+),")) < -10 then n = n + 1 end
  end
  return n
end
local SANS_OBSI = {}
for _, it in ipairs(TOUT) do if it[1] ~= "minecraft:obsidian" then SANS_OBSI[#SANS_OBSI + 1] = it end end
for _, cas in ipairs({ { "roche", 20000 }, { "grotte", 20000 }, { "roche", 4001 } }) do
  LAC = cas[1]
  monde = mondeLac
  local S = partie({ mouton(-6, 20, 2) }, SANS_OBSI, true)
  local nom = cas[1] .. ", arret toutes les " .. cas[2] .. " actions"
  verifier(jouer(S, math.ceil(400000 / cas[2]), cas[2], mineuseNee), nom .. " : la mineuse est nee")
  verifier((S.eauVersee or 0) >= 1, nom .. " : eau versee " .. tostring(S.eauVersee) .. " fois")
  verifier(eauAuFond(S) == 0, nom .. " : aucune eau laissee au fond")
  verifier(not S.eauDansTortue and not S.casse, nom .. " : jamais d'eau sans paroi, rien de protege casse")
end

print("2. le redemarrage tombe juste apres l'eau versee, ou le seau ne la reprend pas")
for _, refus in ipairs({ false, true }) do
  LAC = "roche"
  monde = mondeLac
  local S = partie({ mouton(-6, 20, 2) }, SANS_OBSI, true)
  S.refuserSeau = false
  local function arret()          -- arret des que l'eau est au fond
    if (S.eauVersee or 0) >= 1 and eauAuFond(S) > 0 then S.coupe = true; return true end
    return false
  end
  local coupe = false
  for t = 1, 200 do
    -- a chaque action (S.arretSi ne regarde que toutes les 10, l'eau peut etre deja reprise)
    S.surTemps = not S.coupe and function()
      if not S.coupe and arret() then S.arretee = true; error("REDEMARRAGE_SIMULE", 0) end
    end or nil
    S.limiteActions = S.actions + 5000
    sim.lancer(S, PROG, t == 1 and "base" or "reprendre")
    if S.coupe and not coupe then coupe = true; S.refuserSeau = refus end
    if coupe and refus and eauAuFond(S) == 0 then break end
    if mineuseNee(S) then break end
  end
  local nom = refus and "seau refuse" or "coupure"
  verifier(coupe, nom .. " : coupee avec l'eau versee")
  verifier(eauAuFond(S) == 0, nom .. " : l'eau a disparu ensuite")
  verifier(refus or mineuseNee(S), nom .. " : elle continue normalement")
  verifier(not etat(S).eau, nom .. " : rien en suspens")
end

print("3. `pionniere obsidienne` : essai sur place")
do
  local S = sim.nouveau({ fuel = 100, monde = function(x, y, z)
    if y == -1 and x == 0 and z == 0 then return { name = "minecraft:lava" } end
    if y <= -1 then return { name = "minecraft:stone" } end
  end })
  S.ajouter("minecraft:water_bucket", 1)
  S.ajouter("minecraft:cobblestone", 1)
  sim.lancer(S, PROG, "obsidienne")
  verifier(nb(S.tortue.inv, "minecraft:obsidian") == 1, "une Obsidian")
  verifier(nb(S.tortue.inv, "minecraft:water_bucket") == 1, "le seau d'eau est repris")
  verifier(not lireFichier(S.dossier .. "/etat_pionniere"), "aucun chantier laisse")
end

os.remove(PROG)
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
