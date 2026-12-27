-- Tests de l'enclos : le Sheep Spawn Egg du kit donne la laine des 2 Ender Chests.
-- Lancer depuis la racine du depot : lua5.4 tests/test_enclos.lua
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
  -- assez profond pour que les galeries (niveau de l'or = fond + 41) restent sous terre
  if y <= -61 then return { name = "minecraft:bedrock" } end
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


local OEUF = { "minecraft:sheep_spawn_egg", 1 }
local function lire(S, nom) return S.textutils.unserialize(lireFichier(S.dossier .. "/" .. nom) or "nil") end
local function laines(S, nom) return nb(S.depot.inv, nom or "minecraft:white_wool") end
-- enclos ferme : 12 murs de 2 blocs, herbe intacte dessous, mouton au milieu
-- `bois` : la recolte de sable, elle, a le droit d'y passer
local function controler(S, bois)
  local l = lire(S, "enclos")
  local trous, herbe = 0, 0
  for dx = -2, 2 do
    for dz = -2, 2 do
      local bord = math.max(math.abs(dx), math.abs(dz)) == 2
      local coin = math.abs(dx) == 2 and math.abs(dz) == 2
      if bord and not coin then
        for h = 1, 2 do
          local b = S.bloc(l.x + dx, l.y + h, l.z + dz)
          if not b or b.rien or b.name:find("leaves") then trous = trous + 1 end
        end
      elseif not bord then
        local b = S.bloc(l.x + dx, l.y, l.z + dz)
        if b and b.name == "minecraft:grass_block" then herbe = herbe + 1 end
      end
    end
  end
  verifier(trous == 0, "murs complets (" .. trous .. " trou(s))")
  verifier(herbe == 9, "9 blocs d'herbe intacts (" .. herbe .. ")")
  local m = S.moutons[#S.moutons]
  verifier(m and m.oeuf and m.x == l.x and m.z == l.z and m.y == l.y + 1 and not S.moutonDansTortue, "mouton ne au milieu de l'enclos")
  verifier(#S.degats == 0, "rien creuse que des vegetaux " .. table.concat(S.degats, " ; "))
  verifier(not S.casse, "base intacte")
  verifier(bois or not S.dansLeBois, "elle contourne le bois")
end

print("1. oeuf au depot : enclos, 2 laines, 2 Ender Chests, mineuse (avec des redemarrages)")
for _, coupures in ipairs({ false, true }) do
  local S = partie({}, { OEUF, table.unpack(TOUT) }, true)
  S.laineOeuf, S.repousse = 1, 100
  if coupures then                  -- coupee dehors, un peu plus tard a chaque lancement
    local avant, lancement, coupe = S.surveiller, 0, nil
    S.surveiller = function(T)
      avant(T)
      if S.limiteActions ~= coupe and math.max(math.abs(T.x), math.abs(T.z)) > 5 and T.y > -10 and lancement < 60 then
        lancement = lancement + 1
        coupe = S.actions + 7 + 13 * lancement
        S.limiteActions = coupe
      end
    end
    S.nbCoupures = function() return lancement end
  end
  local ok = jouer(S, 200, 20000, mineuseNee)
  verifier(ok, "la mineuse est nee" .. (coupures and " (" .. S.nbCoupures() .. " coupures en route)" or ""))
  verifier(#S.moutons == 1 and nb(S.depot.inv, OEUF[1]) == 0, "un seul oeuf pose")
  verifier((S.tontes or 0) >= 2, "elle attend la repousse (" .. tostring(S.tontes) .. " tontes)")
  controler(S)
end

print("2. pas assez de cobblestone ou de fer : l'oeuf reste au depot, pas de recherche au loin")
do
  local S = partie({}, { OEUF }, true)
  jouer(S, 6, 2000, function() return false end)
  verifier(not S.tontes and #S.moutons == 0, "aucun mouton")
  verifier(nb(S.depot.inv, OEUF[1]) + nb(S.tortue.inv, OEUF[1]) == 1, "oeuf garde")
  verifier(not lire(S, "laine"), "pas de recherche de moutons sauvages")
end

print("3. mouton noir : 2 laines noires, meme couleur")
do
  local S = partie({}, { OEUF, TOUT[4] }, true)
  S.laineOeuf, S.couleurOeuf = 3, "minecraft:black_wool"
  verifier(jouer(S, 60, 5000, function(s) return laines(s, "minecraft:black_wool") >= 2 end), "laines noires au depot")
  verifier(lire(S, "enclos").couleur == "minecraft:black_wool", "couleur notee")
end

print("4. aucun terrain plat : abandon, puis un mouton sauvage")
do
  local S = partie({ mouton(-6, 20, 2) }, { OEUF, TOUT[4] }, true)
  local f = io.open(S.dossier .. "/enclos", "w"); f:write("{ i = 9999 }"); f:close()
  verifier(jouer(S, 80, 5000, function(s) return laines(s) >= 2 end), "laine trouvee dans la nature")
  verifier(lire(S, "enclos").refus == true, "abandon note")
  verifier(nb(S.depot.inv, OEUF[1]) == 1, "oeuf rendu au depot")
end

print("5. `pionniere enclos` sur la gardienne")
do
  local S = partie({}, { OEUF, TOUT[4] }, false)
  S.depot.inv[29] = { name = "minecraft:white_wool", count = 5 }
  S.depot.inv[28] = { name = "enderstorage:ender_chest", count = 2 }
  S.limiteActions = S.actions + 400
  sim.lancer(S, PROG, "base")
  sim.lancer(S, PROG, "enclos")
  verifier(etat(S).enclosEssai, "essai demande")
  verifier(jouer(S, 60, 3000, function(s) local e = etat(s); return e and not e.enclosEssai end), "essai termine")
  verifier(laines(S) + nb(S.tortue.inv, "minecraft:white_wool") >= 7, "2 laines de plus")
  controler(S)
end

print("6. recolte de sable avec l'enclos en travers du chemin : elle passe par-dessus")
do
  local S = partie({}, { OEUF, TOUT[4] }, false)
  local f = io.open(S.dossier .. "/enclos", "w"); f:write("{ i = 1, x = 8, y = -1, z = 1, murs = true, mouton = true }"); f:close()
  for dx = -2, 2 do
    for dz = -2, 2 do
      if math.abs(dx) + math.abs(dz) < 4 then
        S.poser(8 + dx, -1, 1 + dz, { name = "minecraft:grass_block" })
        for h = 0, 1 do
          if math.max(math.abs(dx), math.abs(dz)) == 2 then S.poser(8 + dx, h, 1 + dz, { name = "minecraft:cobblestone" }) end
        end
      end
    end
  end
  for x = 14, 16 do for z = 0, 2 do S.poser(x, sol(x, z), z, { name = "minecraft:sand" }) end end
  S.moutons = { { x = 8, y = 0, z = 1, oeuf = true, laine = 2, tondu = 0 } }
  S.reglages = { PAROIS = false }
  sim.lancer(S, PROG, "sable")
  verifier(S.depot.inv and nb(S.depot.inv, "minecraft:sand") + nb(S.tampon.inv, "minecraft:sand") + nb(S.tortue.inv, "minecraft:sand") > 64, "du sable rapporte d'au-dela de l'enclos")
  controler(S, true)
end

os.remove(PROG)
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
