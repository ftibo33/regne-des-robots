-- Tests de l'eclaireuse : elle part, trouve le site prevu dans un monde
-- construit pour, ecarte les autres, et revient a son point de depart.
-- Lancer depuis la racine du depot : lua tests/test_eclaireuse.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

-- Dans le repere du simulateur (x droite, z devant), la tortue regarde vers
-- l'est (S.geoF0 = 1) : X monde = z, Z monde = x.
local SITE_X, SITE_Z = 128, 0      -- coordonnees monde du centre du bon site

-- Sol : pierre partout, sauf autour du site (herbe, sable, riviere, arbres).
local function monde(avecArbres, sansEau)
  return function(x, y, z)
    local X, Z = z, x
    local dx, dz = X - SITE_X, Z - SITE_Z
    local pres = math.max(math.abs(dx), math.abs(dz)) <= 40
    if y >= 0 then
      -- arbres en couronne, hors de la zone plate
      if pres and avecArbres and y <= 3 and dz >= 10 and dz <= 16 and dx % 5 == 0 and math.abs(dx) <= 20
          and (dz == 10 or dz == 16) then
        return { name = "minecraft:oak_log" }
      end
      return nil
    end
    if y == -1 and pres then
      if not sansEau and dz <= -16 and dz >= -19 then return { name = "minecraft:water" } end
      if dz <= -13 and dz >= -15 then return { name = "minecraft:sand" } end
      return { name = "minecraft:grass_block" }
    end
    if y < -40 then return { name = "minecraft:bedrock" } end
    return { name = "minecraft:stone" }
  end
end

local function nouvelle(avecArbres, charbon, sansEau)
  local S = sim.nouveau({ fuel = 0, monde = monde(avecArbres, sansEau) })
  S.geoF0 = 1
  S.tortue.gauche = "advancedperipherals:chunk_controller"
  S.ajouter("advancedperipherals:geo_scanner", 1)
  S.ajouter("minecraft:cobblestone", 1)
  S.ajouter("minecraft:coal", charbon or 256)
  os.execute("cp tortues/radio.lua " .. S.dossier .. "/radio.lua")
  return S
end

local function etat(S)
  local f = io.open(S.dossier .. "/etat_eclaireuse", "r")
  if not f then return nil end
  local t = f:read("a"); f:close()
  return S.textutils.unserialize(t)
end

local function lancer(S, ...)
  local ok, err = sim.lancer(S, "tortues/eclaireuse.lua", ...)
  if not ok and not tostring(err):find("REDEMARRAGE_SIMULE", 1, true) then
    print(err); echecs = echecs + 1
  end
  return ok
end

local function aLaMaison(S)
  return S.tortue.x == 0 and S.tortue.y == 0 and S.tortue.z == 0
end

print("Scenario 1 : un bon site a 128 blocs a l'est")
do
  local S = nouvelle(true)
  lancer(S, "est", "128")
  local e = etat(S)
  local s = e and e.sites[1]
  verifier(e and e.phase == "fini", "recherche terminee")
  verifier(s ~= nil, "un site accepte")
  if s then
    verifier(math.abs(s.x - SITE_X) <= 30 and math.abs(s.z - SITE_Z) <= 30, "le site est au bon endroit")
    verifier(s.y == 0, "hauteur du sol juste (Y 0)")
    verifier(s.arbres >= 5, "arbres comptes : " .. s.arbres)
    -- l'eau est au nord du site (dz negatif) : le bois ne doit pas y etre
    verifier(s.eau <= 20, "eau a portee : " .. s.eau)
  end
  verifier(aLaMaison(S), "revenue au point de depart")
  verifier(S.tortue.gauche == "advancedperipherals:chunk_controller", "controleur de chunks toujours equipe")
  verifier(S.tortue.droite == "minecraft:diamond_pickaxe", "pioche remise a la fin")
end

print("Scenario 2 : sans arbres, le site est ecarte et elle rentre")
do
  local S = nouvelle(false, 100)
  lancer(S, "est", "128")
  local e = etat(S)
  verifier(e and e.phase == "fini" and #e.sites == 0, "aucun site")
  verifier(aLaMaison(S), "rentree avant la panne de charbon")
end

print("Scenario 3 : redemarrage en route")
do
  local S = nouvelle(true)
  S.limiteActions = 150
  lancer(S, "est", "128")
  local avant = etat(S)
  verifier(avant and avant.phase ~= "fini", "coupee en route")
  lancer(S, "reprendre")
  local e = etat(S)
  verifier(e and e.phase == "fini" and e.sites[1] ~= nil, "site trouve apres la reprise")
  verifier(aLaMaison(S), "revenue au point de depart")
end

print("Scenario 4 : pas assez de charbon, elle ne part pas")
do
  local S = nouvelle(true, 5)
  lancer(S, "est", "2500")
  verifier(etat(S) == nil and aLaMaison(S), "reste sur place")
end

print("Scenario 5 : peu de charbon, elle coupe des arbres et les cuit")
do
  local S = nouvelle(true, 22, true)   -- des arbres, mais aucun bon site
  S.ajouter("minecraft:furnace", 1)
  lancer(S, "est", "128")
  local e = etat(S)
  local journal = table.concat(S.sortie, "\n")
  local buches = tonumber(journal:match("Ravitaillement : (%d+) buches"))
  verifier(buches and buches > 0, "des buches coupees : " .. tostring(buches))
  local charbon, four = 0, 0
  for _, it in pairs(S.tortue.inv) do
    if it.name == "minecraft:charcoal" or it.name == "minecraft:coal" then charbon = charbon + it.count end
    if it.name == "minecraft:furnace" then four = four + it.count end
  end
  -- parti avec 22 charbons : ce qui depasse vient des arbres
  local total = S.pas + S.tortue.fuel + 80 * charbon
  verifier(total > 22 * 80, "charbon de bois produit : carburant " .. total .. " pour 1760 emportes")
  verifier(four == 1, "four repris")
  verifier(e and e.phase == "fini" and aLaMaison(S), "rentree")
end

print("Scenario 6 : de l'eau loin des arbres, elle longe le rivage jusqu'a eux")
do
  -- une cote nord-sud (l'eau a l'ouest, x monde < 104), herbe et sable a
  -- l'est ; les arbres seulement 90 a 120 blocs au sud de l'arrivee
  local function cote(x, y, z)
    local X, Z = z, x
    if y >= 0 then
      if y <= 3 and Z >= 90 and Z <= 120 and (X == 122 or X == 130) and Z % 5 == 0 then
        return { name = "minecraft:oak_log" }
      end
      return nil
    end
    if y == -1 then
      if X < 112 then return { name = "minecraft:water" } end
      if X < 116 then return { name = "minecraft:sand" } end
      return { name = "minecraft:grass_block" }
    end
    if y < -40 then return { name = "minecraft:bedrock" } end
    return { name = "minecraft:stone" }
  end
  local S = sim.nouveau({ fuel = 0, monde = cote })
  S.geoF0 = 1
  S.tortue.gauche = "advancedperipherals:chunk_controller"
  S.ajouter("advancedperipherals:geo_scanner", 1)
  S.ajouter("minecraft:cobblestone", 1)
  S.ajouter("minecraft:coal", 256)
  lancer(S, "est", "128")
  local e = etat(S)
  local s = e and e.sites[1]
  local j = table.concat(S.sortie, "\n")
  verifier(j:find("je longe le rivage") ~= nil, "rivage trouve et suivi")
  verifier(s ~= nil, "site trouve le long de la cote")
  if s then
    verifier(s.z >= 70 and s.z <= 140, "au niveau des arbres : Z " .. s.z)
    verifier(s.x >= 112, "sur la terre ferme : X " .. s.x)
  end
  local large = 0
  for _, p in ipairs(e.rives) do if p[1] < 106 then large = large + 1 end end
  verifier(large == 0, "jamais partie au large")
  verifier(aLaMaison(S), "revenue au point de depart")
end

print("Scenario 7 : foret vallonnee a grands arbres, au bord d'une riviere")
do
  -- bosses d'un bloc, un arbre tous les 6 blocs avec sa cime a 8 de haut
  local function foret(x, y, z)
    local X, Z = z, x
    local h = (X > 3 and X % 7 < 2 and Z % 5 < 2) and 0 or -1     -- hauteur du sol
    if X >= 100 and X <= 107 then
      if y == -1 then return { name = "minecraft:water" } end
      if y >= 0 then return nil end
    end
    local tronc = X % 6 == 0 and Z % 6 == 0 and (X > 110 or X < 97)
    if y > h then
      if tronc and y <= 8 then return { name = "minecraft:oak_log" } end
      if y >= 7 and y <= 9 and (X % 6 <= 1 or X % 6 == 5) and (Z % 6 <= 1 or Z % 6 == 5) and (X > 110 or X < 97) then
        return { name = "minecraft:oak_leaves" }
      end
      return nil
    end
    if y == h then
      if X >= 96 and X <= 111 then return { name = "minecraft:sand" } end
      return { name = "minecraft:grass_block" }
    end
    if y < -40 then return { name = "minecraft:bedrock" } end
    return { name = "minecraft:stone" }
  end
  local S = sim.nouveau({ fuel = 0, monde = foret })
  S.geoF0 = 1
  S.tortue.gauche = "advancedperipherals:chunk_controller"
  S.ajouter("advancedperipherals:geo_scanner", 1)
  S.ajouter("minecraft:cobblestone", 1)
  S.ajouter("minecraft:coal", 256)
  lancer(S, "est", "96")
  local e = etat(S)
  verifier(e and e.sites[1] ~= nil, "site trouve malgre les troncs et les bosses")
  verifier(aLaMaison(S), "revenue au point de depart")
  if not aLaMaison(S) or not (e and e.sites[1]) then print(table.concat(S.sortie, "\n")); print(S.tortue.x, S.tortue.y, S.tortue.z, e and e.x, e and e.y, e and e.z, e and e.phase) end
end

print("Scenario 8 : deplacee a la main sans pioche, puis abandon")
do
  local S = nouvelle(true, 256)
  S.limiteActions = 150
  lancer(S, "est", "128")
  S.tortue.droite = nil
  for i, c in pairs(S.tortue.inv) do if c.name == "minecraft:diamond_pickaxe" then S.tortue.inv[i] = nil end end
  local x, y, z = S.tortue.x, S.tortue.y, S.tortue.z
  S.sortie = {}
  S.ajouter("advancedperipherals:geo_scanner", 1)
  lancer(S, "reprendre")
  verifier(table.concat(S.sortie, "\n"):find("il me manque une pioche") ~= nil, "pioche manquante annoncee")
  verifier(S.tortue.x == x and S.tortue.y == y and S.tortue.z == z, "reste sur place")
  lancer(S, "abandon")
  verifier(etat(S) == nil, "recherche oubliee")
end

if echecs > 0 then print(echecs .. " echec(s)"); os.exit(1) end
print("Tous les tests de l'eclaireuse passent.")
