-- Tests du cycle de minage en galeries (puits + tunnel + branches).
-- Lancer depuis la racine du depot : lua tests/test_galeries.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function compte(inv, test)
  local n = 0
  for _, it in pairs(inv or {}) do if test(it.name) then n = n + it.count end end
  return n
end
local function nom(n) return function(x) return x == n end end

-- Prairie : herbe en y=-1, terre jusqu'a -4, pierre, roche-mere a -41
-- (la melee de roche-mere est inutile ici : un seul puits).
local function monde(minerais)
  return function(x, y, z)
    if y >= 0 then return nil end
    local m = minerais and minerais[x .. "," .. y .. "," .. z]
    if m then return { name = m } end
    if y == -1 then return { name = "minecraft:grass_block" } end
    if y >= -4 then return { name = "minecraft:dirt" } end
    if y <= -41 then return { name = "minecraft:bedrock" } end
    return { name = "minecraft:stone" }
  end
end

local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = opts.fuel or 3000, monde = monde(opts.minerais) })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = opts.charbon or 32 }
  return S
end

local function lancer(S, coupures, ...)
  local ok, err = sim.lancer(S, PROG, ...)
  local n = 0
  while not ok and err == "REDEMARRAGE_SIMULE" do
    n = n + 1
    if coupures and #coupures > 0 then S.limiteActions = S.actions + table.remove(coupures, 1) end
    ok, err = sim.lancer(S, PROG, "reprendre")
  end
  return ok, err, n
end

local function libre(S, x, y, z)
  local b = S.bloc(x, y, z)
  return b == nil or b == false
end

print("1. galeries 6 x 4 : puits jusqu'a la roche-mere, niveau = fond + 5")
do
  local S = base({ minerais = {
    ["1,-35,2"] = "minecraft:iron_ore",      -- flanc du tunnel
    ["2,-35,5"] = "minecraft:diamond_ore",   -- flanc d'une branche
    ["-3,-35,3"] = "minecraft:coal_ore",     -- flanc d'une branche
    ["1,-35,3"] = "minecraft:copper_ore",    -- cuivre : laisse
  } })
  local ok, err = sim.lancer(S, PROG, "galeries", "6", "4")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
  verifier(libre(S, 0, -40, 1) and not libre(S, 0, -41, 1), "puits jusqu'a -40, roche-mere intacte")
  for z = 2, 7 do verifier(libre(S, 0, -35, z), "tunnel creuse en z=" .. z) end
  for x = 1, 4 do
    verifier(libre(S, x, -35, 4) and libre(S, -x, -35, 4), "branches creusees en x=+-" .. x)
    verifier(libre(S, x, -35, 7) and libre(S, -x, -35, 7), "2e noeud, x=+-" .. x)
  end
  verifier(libre(S, 0, -36, 3) and libre(S, 0, -34, 3), "tunnel : une couche au-dessus et en dessous")
  verifier(not libre(S, 5, -35, 4), "branche pas plus longue que demande")
  verifier(not libre(S, 0, -35, 8), "tunnel pas plus long que demande")
  verifier(libre(S, 1, -35, 2), "minerai de fer du flanc creuse")
  verifier(libre(S, 2, -35, 5) and libre(S, -3, -35, 3), "minerais des flancs de branche creuses")
  verifier(not libre(S, 1, -35, 3) or S.bloc(1, -35, 3).name == "minecraft:copper_ore", "cuivre laisse en place")
  verifier(S.bloc(0, -1, 2) and S.bloc(0, -1, 2).name == "minecraft:grass_block", "surface intacte")
  verifier(S.bloc(1, -1, 1) and S.bloc(1, -1, 1).name == "minecraft:grass_block", "surface intacte a cote du puits")
  verifier(not io.open(S.dossier .. "/etat_pionniere", "r"), "etat efface a la fin")
  verifier(compte(S.depot.inv, nom("minecraft:iron_ore")) + compte(S.depot.inv, nom("minecraft:raw_iron")) > 0
    or compte(S.t.inv, nom("minecraft:raw_iron")) > 0, "fer rapporte")
end

print("2. niveau impose (-20)")
do
  local S = base()
  local ok, err = sim.lancer(S, PROG, "galeries", "3", "2", "-20")
  verifier(ok, "termine " .. tostring(err))
  verifier(libre(S, 0, -20, 2) and libre(S, 2, -20, 4), "galeries a -20")
  verifier(not libre(S, 0, -22, 1), "puits arrete a -20 (rien en -22)")
end

print("3. redemarrages au hasard")
do
  local reussis, coupees = 0, 0
  for essai = 1, 12 do
    local S = base()
    local coup = {}
    for k = 1, 8 do coup[k] = 40 + (essai * 37 + k * 91) % 400 end
    S.limiteActions = 25 + essai * 13
    local ok, err, n = lancer(S, coup, "galeries", "6", "4")
    coupees = coupees + n
    local bon = ok and S.t.y == 0 and S.t.x == 0 and S.t.z == 0
    for z = 2, 7 do bon = bon and libre(S, 0, -35, z) end
    for x = 1, 4 do bon = bon and libre(S, x, -35, 7) and libre(S, -x, -35, 4) end
    if bon then reussis = reussis + 1 else print("    essai " .. essai .. " : " .. tostring(err)) end
  end
  verifier(coupees > 0, "des redemarrages ont bien eu lieu (" .. coupees .. ")")
  verifier(reussis == 12, "12 essais avec coupures : " .. reussis .. " reussis")
end

print("4. carburant juste : retour pour faire le plein, puis reprise")
do
  local S = base({ fuel = 120, charbon = 64 })
  local ok, err = sim.lancer(S, PROG, "galeries", "6", "4")
  verifier(ok, "termine " .. tostring(err))
  verifier(libre(S, -4, -35, 7), "toutes les branches faites malgre le carburant bas")
  local rentrees = 0
  for _, l in ipairs(S.sortie) do if tostring(l):find("Retour a la base") then rentrees = rentrees + 1 end end
  verifier(rentrees >= 1, "au moins un retour pour le carburant (" .. rentrees .. ")")
end

print("5. branche bloquee : abandonnee, les autres continuent")
do
  local S = base()
  S.poser(2, -35, 4, { name = "minecraft:bedrock" })
  local ok, err = sim.lancer(S, PROG, "galeries", "6", "4")
  verifier(ok, "termine " .. tostring(err))
  verifier(not libre(S, 3, -35, 4), "branche de droite abandonnee apres l'obstacle")
  verifier(libre(S, -4, -35, 4) and libre(S, 4, -35, 7), "autres branches creusees")
end

print("6. grotte : branches sautees, branches laissees")
do
  -- couloir vide x=0, z=2..9 (comme une grotte traversee par le tunnel)
  local function essai(grotte)
    local S = base({ fuel = 5000 })
    if grotte then
      for z = 2, 9 do for y = -36, -34 do S.poser(0, y, z, nil) end end
    end
    local f0 = S.actions
    local ok, err = sim.lancer(S, PROG, "galeries", "9", "4")
    return S, ok, err, S.actions - f0
  end
  local S0, ok0, _, cout0 = essai(false)
  local S1, ok1, err1, cout1 = essai(true)
  verifier(ok0 and ok1, "termine " .. tostring(err1))
  verifier(libre(S0, 1, -35, 4) and libre(S0, 1, -35, 7), "sans grotte : branches creusees")
  verifier(not libre(S1, 1, -35, 4) and not libre(S1, -1, -35, 5), "grotte : branches du 1er noeud sautees")
  verifier(cout1 < cout0, "moins de deplacements dans la grotte (" .. cout1 .. " < " .. cout0 .. ")")
  local dit = false
  for _, l in ipairs(S1.sortie) do if tostring(l):find("Grotte") then dit = true end end
  verifier(dit, "le journal parle de la grotte")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
