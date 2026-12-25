-- Tests du suivi de filon et de la sonde des parois.
-- Lancer depuis la racine du depot : lua tests/test_filon.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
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
local function libre(S, x, y, z)
  local b = S.bloc(x, y, z)
  return b == nil or b == false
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

-- Un filon de fer : une case sur le flanc du tunnel, puis une grappe au-dela.
local FILON = {
  ["1,-35,3"] = "minecraft:iron_ore", ["2,-35,3"] = "minecraft:iron_ore",
  ["3,-35,3"] = "minecraft:iron_ore", ["3,-34,3"] = "minecraft:iron_ore",
  ["3,-35,4"] = "minecraft:iron_ore", ["2,-36,3"] = "minecraft:iron_ore",
  ["9,-35,9"] = "minecraft:iron_ore",          -- isole, hors de portee
  ["2,-35,2"] = "minecraft:copper_ore",         -- cuivre : on n'y court pas
  ["1,-33,3"] = "minecraft:diamond_ore",
  ["0,-34,3"] = "minecraft:coal_ore",
}

print("1. un filon est suivi en entier, le cuivre et l'isole sont laisses")
do
  local S = base({ minerais = FILON })
  local ok, err = sim.lancer(S, PROG, "galeries", "6", "4")
  verifier(ok, "termine " .. tostring(err))
  for _, c in ipairs({ { 1, -35, 3 }, { 2, -35, 3 }, { 3, -35, 3 }, { 3, -34, 3 },
      { 3, -35, 4 }, { 2, -36, 3 } }) do
    verifier(libre(S, c[1], c[2], c[3]), ("minerai %d,%d,%d pris"):format(c[1], c[2], c[3]))
  end
  verifier(not libre(S, 2, -35, 2), "cuivre laisse en place")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
  verifier(not io.open(S.dossier .. "/etat_pionniere", "r"), "etat efface a la fin")
end

print("1a. minerai de redstone : pris, sauf si le depot en a 512")
for _, pleine in ipairs({ false, true }) do
  local S = base({ minerais = { ["1,-35,3"] = "minecraft:deepslate_redstone_ore", ["1,-35,6"] = "minecraft:iron_ore" } })
  S.limiteActions = S.actions + 60             -- en route : l'etat existe
  sim.lancer(S, PROG, "galeries", "6", "4")
  local f = io.open(S.dossier .. "/etat_pionniere"); local t = f:read("a"); f:close()
  if pleine then t = t:gsub("^{", "{ redstonePleine = true,", 1) end
  f = io.open(S.dossier .. "/etat_pionniere", "w"); f:write(t); f:close()
  S.limiteActions = nil
  local ok, err = sim.lancer(S, PROG, "reprendre")
  verifier(ok, "termine " .. tostring(err))
  verifier(libre(S, 1, -35, 3) == not pleine, pleine and "minerai laisse" or "minerai pris")
  verifier(libre(S, 1, -35, 6), "le fer est toujours pris")
end

print("1b. parois : flancs du haut et du bas, plafond et sol de la galerie")
do
  local S = base({ minerais = {
    ["1,-36,3"] = "minecraft:diamond_ore",    -- flanc, ras du sol
    ["-1,-34,5"] = "minecraft:diamond_ore",   -- flanc, ras du plafond
    ["0,-33,6"] = "minecraft:gold_ore",       -- plafond
    ["0,-37,4"] = "minecraft:gold_ore",       -- sol
    ["0,-37,5"] = "minecraft:gold_ore",       -- voisin du sol
  } })
  local ok, err = sim.lancer(S, PROG, "galeries", "6", "4")
  verifier(ok, "termine " .. tostring(err))
  for _, c in ipairs({ { 1, -36, 3 }, { -1, -34, 5 }, { 0, -33, 6 }, { 0, -37, 4 }, { 0, -37, 5 } }) do
    verifier(libre(S, c[1], c[2], c[3]), ("minerai %d,%d,%d pris"):format(c[1], c[2], c[3]))
  end
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
end

print("2. redemarrages au hasard en plein detour")
do
  local bons, coupees = 0, 0
  for essai = 1, 12 do
    local S = base({ minerais = FILON })
    local coup = {}
    for k = 1, 10 do coup[k] = 15 + (essai * 29 + k * 53) % 120 end
    S.limiteActions = 60 + essai * 9
    local ok, err, n = lancer(S, coup, "galeries", "6", "4")
    coupees = coupees + n
    local bon = ok and S.t.x == 0 and S.t.y == 0 and S.t.z == 0
    for _, c in ipairs({ { 1, -35, 3 }, { 3, -35, 3 }, { 3, -34, 3 }, { 2, -36, 3 } }) do
      bon = bon and libre(S, c[1], c[2], c[3])
    end
    if bon then bons = bons + 1 else print("    essai " .. essai .. " : " .. tostring(err)) end
  end
  verifier(coupees > 0, "des redemarrages ont eu lieu (" .. coupees .. ")")
  verifier(bons == 12, "12 essais : " .. bons .. " reussis")
end

print("3. carburant juste : le detour ne mange pas le retour")
do
  local S = base({ minerais = FILON, fuel = 160, charbon = 64 })
  local ok, err = sim.lancer(S, PROG, "galeries", "6", "4")
  verifier(ok, "termine " .. tostring(err))
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
end

print("4. la sonde des parois est reglable (PAROIS) : sans elle, moins d'actions")
do
  local function actions(parois)
    local S = base({ fuel = 5000 })
    S.reglages = { PAROIS = parois }
    assert(sim.lancer(S, PROG, "galeries", "12", "4"))
    return S.actions
  end
  local sans, avec = actions(false), actions(true)
  print(("    actions, tunnel 12 et branches 4 : sans sonde %d, avec %d"):format(sans, avec))
  verifier(avec > sans, "la sonde ajoute des deplacements (et se coupe avec PAROIS = false)")
end

if echecs > 0 then print(echecs .. " ECHEC(S)") os.exit(1) end
print("Tout est ok.")
