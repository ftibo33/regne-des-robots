-- `pionniere colonie` sur une plaine de terre bosselee, sans arbre, sans eau et
-- sans sable : tout le kit est dans la tortue. Elle doit poser ses coffres,
-- planter et couper ses arbres, creuser son bassin, planter ses cannes, faire son
-- sable au Crusher, puis continuer comme une base, avec un redemarrage a chaque
-- tranche d'actions.
-- TRACE=1 : une ligne par tranche. DBG=n : le journal. TRANCHE, TOURS.
-- Lancer depuis la racine du depot : lua5.4 tests/test_colonie_partout.lua
io.stdout:setvbuf("no")
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function lire(chemin)
  local f = io.open(chemin, "r"); if not f then return nil end
  local t = f:read("a"); f:close(); return t
end
local PROG = os.tmpname() .. "_pionniere.lua"
do
  local t = lire("tortues/pionniere.lua")
  t = t:gsub("K%.GALERIE_TUNNEL = 60", "K.GALERIE_TUNNEL = 3"):gsub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = 2")
  local f = assert(io.open(PROG, "w")); f:write(t); f:close()
end

-- hauteur du premier bloc libre : 0 sur la base aplanie par l'eclaireuse, -2 a 3 ailleurs
local function sol(x, z)
  if x >= -9 and x <= 2 and z >= -5 and z <= 5 then return 0 end
  return (math.floor(x / 6) * 3 + math.floor(z / 5) * 5) % 6 - 2
end
local troncs = {}
local function monde(x, y, z)
  local h = sol(x, z)
  if troncs[x .. "," .. z] and y >= h and y < h + 5 then return { name = "minecraft:oak_log" } end
  if y >= h then return nil end
  if y == h - 1 then return { name = "minecraft:grass_block" } end
  if y >= -5 then return { name = "minecraft:dirt" } end
  if y <= -128 then return { name = "minecraft:bedrock" } end
  local function r(m, k) return (x * 7 + z * 13 + y * 5) % m == k end
  if y <= -112 then
    if r(37, 0) then return { name = "minecraft:diamond_ore", donne = { "minecraft:diamond", 1 } } end
    if r(29, 1) then return { name = "minecraft:redstone_ore", donne = { "minecraft:redstone", 4 } } end
  end
  if r(31, 3) then return { name = "minecraft:iron_ore" } end
  return { name = "minecraft:stone" }
end

local KIT = { { "minecraft:chest", 4 }, { "minecraft:coal", 64 }, { "minecraft:coal", 64 }, { "minecraft:coal", 64 },
  { "minecraft:coal", 64 }, { "minecraft:crafting_table", 1 }, { "minecraft:ender_pearl", 16 },
  { "endertendril:ender_tendril_seed", 4 }, { "minecraft:sugar_cane", 12 }, { "chickenchunks:chunk_loader", 1 },
  { "minecraft:water_bucket", 1 }, { "minecraft:water_bucket", 1 }, { "minecraft:oak_sapling", 64 },
  { "mekanism:crusher", 1 }, { "mekanismgenerators:solar_generator", 3 }, { "mekanism:basic_universal_cable", 3 } }

local function partie(kit, tranche, tours, jusqua)
  local S = sim.nouveau({ fuel = 0, monde = monde })
  S.passageCoffres = true
  S.t.gauche = "advancedperipherals:chunk_controller"
  for i, it in ipairs(kit) do S.t.inv[i] = { name = it[1], count = it[2] } end
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s 2>/dev/null"):format(n, S.dossier, n))
  end
  S.reglages = { PAROIS = false, PURGES = false }
  -- les pousses deviennent des chenes s'il y a la place (rayon 1 des y + 1)
  local attente, bloquees = 0, {}
  S.surTemps = function(dt)
    attente = attente + dt
    if attente < 30 then return end
    attente = 0
    local l = {}
    for k, b in pairs(S.blocs) do if b and b.plante and S.temps - b.plante > 800 then l[#l + 1] = k end end
    for _, k in ipairs(l) do
      local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
      x, y, z = tonumber(x), tonumber(y), tonumber(z)
      local libre = not (S.t.x == x and S.t.z == z)
      for h = 1, 5 do for a = -1, 1 do for c = -1, 1 do
        local v = S.bloc(x + a, y + h, z + c)
        if v and not v.name:find("leaves") and not v.name:find("_log") then libre = false; bloquees[k] = v.name end
      end end end
      if libre then
        bloquees[k] = nil
        for h = 0, 4 do S.poser(x, y + h, z, { name = "minecraft:oak_log" }) end
        for h = 2, 5 do for a = -2, 2 do for c = -2, 2 do
          local rayon = h <= 3 and 2 or 1
          if math.max(math.abs(a), math.abs(c)) <= rayon and not S.bloc(x + a, y + h, z + c)
              and not (S.t.x == x + a and S.t.y == y + h and S.t.z == z + c) then
            S.poser(x + a, y + h, z + c, { name = "minecraft:oak_leaves", rien = true, state = { distance = 1 } })
          end
        end end end
      end
    end
  end
  S.bloquees = bloquees
  -- l'eau coule : une case creusee entre deux sources en devient une
  S.creuse = function(x, y, z)
    local n = 0
    for _, v in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local b = S.bloc(x + v[1], y, z + v[2])
      if b and b.name == "minecraft:water" then n = n + 1 end
    end
    if n >= 2 then S.poser(x, y, z, { name = "minecraft:water" })
    elseif n == 1 then S.fuite = x .. "," .. y .. "," .. z end
  end
  for tour = 1, tours do
    S.limiteActions = S.actions + tranche + 7 * (tour % 11)
    local ok, arret = sim.lancer(S, PROG, tour == 1 and "colonie" or "reprendre")
    if not ok and arret ~= "REDEMARRAGE_SIMULE" then verifier(false, "erreur : " .. tostring(arret)); break end
    if os.getenv("TRACE") then
      io.stderr:write(("%d a=%d T=%.0f f=%s [%d,%d,%d] %s\n"):format(tour, S.actions, S.temps, S.t.fuel, S.t.x, S.t.y, S.t.z,
        (lire(S.dossier .. "/journal") or ""):match("([^\n]*)\n?$"):sub(1, 150)))
    end
    S.jalons = lire(S.dossier .. "/jalons") or ""
    if not (lire(S.dossier .. "/usine") or ""):find("enPose") then S.poser(0, 0, -4, nil) end
    if S.jalons:find(jusqua, 1, true) then break end
    if ok then verifier(false, "le programme s'est arrete seul"); break end
  end
  S.tout = (lire(S.dossier .. "/journal.old") or "") .. (lire(S.dossier .. "/journal") or "")
  if os.getenv("DBG") then print(S.jalons); print(S.tout:sub(-tonumber(os.getenv("DBG")))) end
  return S
end
local function pres(S, nom)
  local l = {}
  for k, b in pairs(S.blocs) do if b and b.name == nom then l[#l + 1] = k end end
  table.sort(l)
  return l
end

for _, tranche in ipairs(os.getenv("TRANCHE") and { tonumber(os.getenv("TRANCHE")) } or { 331, 5000 }) do
  print(("Colonie, un redemarrage toutes les %d actions"):format(tranche))
  local S = partie(KIT, tranche, tonumber(os.getenv("TOURS") or 900), "Naissance : bucheronne")
  local d = S.bloc(0, 0, -1)
  verifier(d and d.cases and S.bloc(1, 0, -1) == d, "coffre double derriere elle")
  verifier(S.bloc(0, 1, 0) and S.bloc(0, 1, 0).name == "minecraft:chest"
    and S.bloc(1, 0, 0) and S.bloc(1, 0, 0).name == "minecraft:chest", "coffre carburant et coffre a cuire")
  for _, j in ipairs({ "Coffres de la base poses", "Premiere Oak Sapling plantee", "Premier arbre coupe",
      "Premieres buches de la colonie", "Bassin d'eau infinie creuse", "Premiere Sugar Cane plantee",
      "Crusher et son Solar Generator poses", "Premier Sand du Crusher", "Surface terminee",
      "Ordinateur central pose", "Naissance : bucheronne" }) do
    verifier(S.jalons:find(j, 1, true) ~= nil, "jalon : " .. j)
  end
  local eau = pres(S, "minecraft:water")
  verifier(#eau == 3 and not S.fuite, ("bassin de 3 cases (%s), sans fuite (%s)"):format(table.concat(eau, " "), tostring(S.fuite)))
  local trous = 0
  for _, k in ipairs(eau) do
    local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    for _, v in ipairs({ { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 }, { 0, -1, 0 } }) do
      if not S.bloc(x + v[1], y + v[2], z + v[3]) then trous = trous + 1 end
    end
  end
  verifier(trous == 0, "bassin etanche")
  local cannes, mal = pres(S, "minecraft:sugar_cane"), 0
  for _, k in ipairs(cannes) do
    local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
    if not S.canneTient(tonumber(x), tonumber(y), tonumber(z)) then mal = mal + 1 end
  end
  verifier(#cannes == 6 and mal == 0, #cannes .. " cannes, toutes contre l'eau")
  local ailleurs, n = 0, 0
  local PX, PZ = { [8] = 1, [12] = 1, [16] = 1, [20] = 1 }, { [-10] = 1, [-14] = 1, [-18] = 1 }
  for _, b in ipairs({ "minecraft:oak_sapling", "minecraft:oak_log" }) do
    for _, k in ipairs(pres(S, b)) do
      local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
      if not (PX[tonumber(x)] and PZ[tonumber(z)]) then ailleurs = ailleurs + 1 end
      if y == "0" then n = n + 1 end
    end
  end
  verifier(n == 12 and ailleurs == 0, n .. " emplacements de la bucheronne plantes, rien ailleurs")
  verifier(next(S.bloquees) == nil, "chaque pousse a la place de grandir" .. (next(S.bloquees) and " : " .. next(S.bloquees) or ""))
  verifier(not S.tout:find("Recolte de sable", 1, true), "jamais partie chercher du sable")
  verifier((S.casse or 0) == 0 and not S.eauDansTortue, "aucun coffre ni four casse")
  verifier(not S.tout:find("ligne droite", 1, true) and not S.tout:find("retour impossible", 1, true)
    and not S.tout:find("case protegee", 1, true), "aucun trajet rate")
end
print("Petit kit (1 canne, 1 panneau) et site boise : des arbres sur les emplacements")
do
  -- troncs de 5 sur deux emplacements, a cote d'un troisieme, et sur le bassin
  troncs = { ["8,-10"] = true, ["16,-14"] = true, ["13,-10"] = true, ["10,4"] = true, ["-14,8"] = true }
  local kit = {}
  for i, it in ipairs(KIT) do kit[i] = it end
  kit[9], kit[15], kit[16] = { "minecraft:sugar_cane", 1 }, { "mekanismgenerators:solar_generator", 1 },
    { "mekanism:basic_universal_cable", 1 }
  local S = partie(kit, 3000, 60, "Surface terminee")
  verifier(S.jalons:find("Surface terminee", 1, true) ~= nil, "surface terminee")
  verifier(#pres(S, "minecraft:water") == 3, "bassin creuse")
  verifier(#pres(S, "minecraft:sugar_cane") == 1, "la seule canne est plantee")
  local n = 0
  for _, b in ipairs({ "minecraft:oak_sapling", "minecraft:oak_log" }) do
    for _, k in ipairs(pres(S, b)) do if k:match("^%d+,0,%-%d+$") then n = n + 1 end end
  end
  verifier(n == 12, n .. " emplacements plantes")
  verifier((S.casse or 0) == 0, "rien de casse")
end
print(echecs == 0 and "TOUT EST BON" or (echecs .. " echec(s)"))
os.exit(echecs == 0 and 0 or 1)
