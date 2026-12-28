-- Tests de l'eclaireuse : elle part, retient le premier terrain convenable,
-- aplanit la base et revient a son point de depart.
-- Lancer depuis la racine du depot : lua tests/test_eclaireuse.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

-- Dans le repere du simulateur (x droite, z devant), la tortue regarde vers
-- l'est (S.geoF0 = 1) : X monde = z, Z monde = x. Le sol du depart est a
-- y = -1.

-- Plaine d'herbe bosselee. opts : bosses, trous, arbres, neige, ocean
-- (partout sauf au depart).
local function monde(opts)
  opts = opts or {}
  return function(x, y, z)
    local X, Z = z, x
    local loin = math.max(math.abs(X), math.abs(Z)) >= 6
    local h = -1
    if loin and opts.bosses and X % 5 < 2 and Z % 4 < 2 then h = 0 end
    if loin and opts.trous and X % 7 == 3 and Z % 5 < 2 then h = -2 end
    if loin and opts.ocean then
      if y == -1 then return { name = "minecraft:water" } end
      h = -2
    end
    if y > h then
      if loin and opts.arbres and X % 9 == 0 and Z % 9 == 0 and y <= h + 4 then
        return { name = "minecraft:oak_log" }
      end
      if loin and opts.neige and y == h + 1 then return { name = "minecraft:snow" } end
      return nil
    end
    if y == h then return { name = "minecraft:grass_block" } end
    if y >= h - 3 then return { name = "minecraft:dirt" } end
    if y < -40 then return { name = "minecraft:bedrock" } end
    return { name = "minecraft:stone" }
  end
end

local function nouvelle(opts, charbon)
  local S = sim.nouveau({ fuel = 0, monde = monde(opts) })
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

local function sorties(S) return table.concat(S.sortie, "\n") end
local function aLaMaison(S) return S.tortue.x == 0 and S.tortue.y == 0 and S.tortue.z == 0 end

local V = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
-- Colonnes de la base (x -9..2, z -5..5 du repere de la base) qui ne sont
-- pas a la hauteur du site : sol manquant, ou quelque chose au-dessus.
local function defauts(S, s)
  local F, R, n = V[s.face], V[(s.face + 1) % 4], 0
  for a = -9, 2 do
    for b = -5, 5 do
      local X, Z = s.x + R[1] * a + F[1] * b, s.z + R[2] * a + F[2] * b
      local sol = S.bloc(Z, s.y - 1, X)
      local mauvais = not sol
      for y = s.y, s.y + 6 do if S.bloc(Z, y, X) then mauvais = true end end
      if mauvais then n = n + 1 end
    end
  end
  return n
end

local function reussite(S)
  local e = etat(S)
  local s = e and e.sites[1]
  verifier(e and e.phase == "fini", "recherche terminee")
  verifier(s ~= nil, "un site retenu")
  if s then
    verifier(s.x >= 80, "loin du depart : X " .. s.x)
    local n = defauts(S, s)
    verifier(n == 0, "base aplanie (" .. n .. " colonnes a revoir, " .. s.travail .. " blocs prevus)")
  end
  verifier(aLaMaison(S), "revenue au point de depart")
  if not (s and aLaMaison(S)) then print(sorties(S)) end
end

print("Scenario 1 : plaine bosselee, trous et quelques arbres")
do
  local S = nouvelle({ bosses = true, trous = true, arbres = true })
  lancer(S, "est", "128")
  reussite(S)
  verifier(S.tortue.gauche == "advancedperipherals:chunk_controller", "controleur de chunks toujours equipe")
  verifier(S.tortue.droite == "minecraft:diamond_pickaxe", "pioche remise a la fin")
end

print("Scenario 2 : ocean, aucun site, elle rentre")
do
  local S = nouvelle({ ocean = true }, 64)
  lancer(S, "est", "128")
  local e = etat(S)
  verifier(e and #e.sites == 0, "aucun site")
  verifier(sorties(S):find("trop d'eau") ~= nil, "ocean reconnu")
  verifier(aLaMaison(S), "rentree avant la panne de charbon")
end

print("Scenario 3 : neige, aucun site")
do
  local S = nouvelle({ neige = true }, 64)
  lancer(S, "est", "128")
  local e = etat(S)
  verifier(e and #e.sites == 0, "aucun site")
  verifier(sorties(S):find("neige ou glace") ~= nil, "neige reconnue")
  verifier(aLaMaison(S), "rentree")
end

print("Scenario 4 : redemarrage pendant le terrassement")
do
  local S = nouvelle({ bosses = true, trous = true })
  S.arretSi = function()
    local e = etat(S)
    return e and e.phase == "terrasser" and e.travaux.i > 2
  end
  lancer(S, "est", "128")
  local e = etat(S)
  verifier(e and e.phase == "terrasser", "coupee en plein terrassement")
  lancer(S, "reprendre")
  reussite(S)
end

print("Scenario 5 : pas assez de charbon, elle ne part pas")
do
  local S = nouvelle({}, 5)
  lancer(S, "est", "2500")
  verifier(aLaMaison(S) and etat(S) == nil, "reste sur place")
end

print("Scenario 6 : peu de charbon, elle coupe des arbres et les cuit")
do
  local S = nouvelle({ arbres = true }, 22)
  S.ajouter("minecraft:furnace", 1)
  lancer(S, "est", "128")
  verifier(sorties(S):find("Ravitaillement : %d+ buches") ~= nil, "des buches coupees")
  reussite(S)
end

print("Scenario 7 : deplacee a la main sans pioche, puis abandon")
do
  local S = nouvelle({})
  S.limiteActions = 150
  lancer(S, "est", "128")
  S.tortue.droite = nil
  for i, c in pairs(S.tortue.inv) do if c.name == "minecraft:diamond_pickaxe" then S.tortue.inv[i] = nil end end
  local x, y, z = S.tortue.x, S.tortue.y, S.tortue.z
  S.sortie = {}
  S.ajouter("advancedperipherals:geo_scanner", 1)
  lancer(S, "reprendre")
  verifier(sorties(S):find("il me manque une pioche") ~= nil, "pioche manquante annoncee")
  verifier(S.tortue.x == x and S.tortue.y == y and S.tortue.z == z, "reste sur place")
  lancer(S, "abandon")
  verifier(etat(S) == nil, "recherche oubliee")
end

print("Scenario 8 : recherche laissee par une ancienne version")
do
  local S = nouvelle({})
  local f = io.open(S.dossier .. "/etat_eclaireuse", "w")
  f:write('{ x = 0, y = 0, z = 0, phase = "chercher", point = 3, direction = 1, distance = 128, sites = {}, examines = {} }')
  f:close()
  lancer(S, "reprendre")
  verifier(sorties(S):find("Ancienne recherche") ~= nil and aLaMaison(S), "elle ne la reprend pas")
end

if echecs > 0 then print(echecs .. " echec(s)"); os.exit(1) end
print("Tous les tests de l'eclaireuse passent.")
