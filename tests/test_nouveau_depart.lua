-- Nouveau depart (25 dec.) : le kit reduit exact de docs/installation.md, un
-- coffre double pour depot, 5 chenes sur le site. `pionniere base` doit tout
-- faire seule, dans l'ordre, jusqu'aux Drawers, sans rien perdre, meme avec un
-- redemarrage a chaque tranche.
-- FIN=1 BRANCHE=12 TRANCHE=9000 TOURS=35 : la suite, jusqu'a la mineuse et au
-- kit de colonie (~3 min). TRACE=1 : une ligne par tranche. DBG=n : le journal.
-- Lancer depuis la racine du depot : lua5.4 tests/test_nouveau_depart.lua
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
  t = t:gsub("K%.GALERIE_TUNNEL = 60", "K.GALERIE_TUNNEL = 3"):gsub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = " .. (os.getenv("BRANCHE") or 2))
  local f = assert(io.open(PROG, "w")); f:write(t); f:close()
end

-- 5 chenes (dont un dans le futur bois de la bucheronne), une plage au nord,
-- une riviere, de l'herbe partout ailleurs
local ARBRES = { { 9, 5, 4 }, { -9, 10, 5 }, { 12, -13, 6 }, { -16, -12, 5 }, { 3, 17, 4 } }
local S
local function monde(x, y, z)
  if y >= 0 and y <= 8 then
    for i, a in ipairs(ARBRES) do
      local dx, dz, h = math.abs(x - a[1]), math.abs(z - a[2]), a[3]
      if dx == 0 and dz == 0 and y < h then return { name = "minecraft:oak_log" } end
      local rayon = (y >= h - 3 and y <= h - 2) and 2 or (y >= h - 1 and y <= h) and 1 or -1
      if math.max(dx, dz) <= rayon and dx + dz < 4 then
        local d = 7
        for k = 0, h - 1 do
          if S and S.blocs[a[1] .. "," .. k .. "," .. a[2]] == nil then d = math.min(d, dx + dz + math.abs(y - k)) end
        end
        return { name = "minecraft:oak_leaves", rien = true, state = { distance = d, persistent = false } }
      end
    end
  end
  if y >= 0 then return nil end
  if y == -1 and z >= 21 then return { name = "minecraft:water" } end
  if z >= 18 and y >= -3 then return { name = "minecraft:sand" } end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -128 then return { name = "minecraft:bedrock" } end
  local function h(m, r) return (x * 7 + z * 13 + y * 5) % m == r end
  if y <= -112 then
    if h(37, 0) then return { name = "minecraft:diamond_ore", donne = { "minecraft:diamond", 1 } } end
    if h(29, 1) then return { name = "minecraft:redstone_ore", donne = { "minecraft:redstone", 4 } } end
    if h(47, 2) then return { name = "minecraft:gold_ore" } end
  end
  if h(31, 3) then return { name = "minecraft:iron_ore" } end
  if h(37, 4) then return { name = "minecraft:coal_ore" } end
  if h(41, 5) then return { name = "minecraft:copper_ore" } end
  if h(43, 6) then return { name = "mekanism:osmium_ore", donne = { "mekanism:raw_osmium", 1 } } end
  return { name = "minecraft:stone" }
end

local KIT = { { "minecraft:crafting_table", 1 }, { "minecraft:ender_pearl", 16 },
  { "endertendril:ender_tendril_seed", 4 }, { "advancedperipherals:chunk_controller", 1 },
  { "minecraft:sugar_cane", 12 }, { "minecraft:sheep_spawn_egg", 1 } }

local function au(depot, nom)
  local n = 0
  for _, it in pairs(depot.inv) do if it.name == nom then n = n + it.count end end
  return n
end
local function base()
  S = sim.nouveau({ fuel = 0, monde = monde })
  S.passageCoffres = true
  local d = S.coffreDouble(0, 0, -1, 1, -1)
  for i, it in ipairs(KIT) do d.inv[i] = { name = it[1], count = it[2] } end
  S.carbu = S.coffre(0, 1, 0)
  for i = 1, 4 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  S.tampon = S.coffre(1, 0, 0)
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua", "gps_hote.lua" }) do
    os.execute(("cp tortues/%s %s/%s 2>/dev/null"):format(n, S.dossier, n))
  end
  S.reglages = { PAROIS = false, PURGES = false }
  local feuilles = 0
  S.creuse = function(_, _, _, b)
    if b.name == "minecraft:oak_leaves" then
      feuilles = feuilles + 1
      if feuilles % 20 == 0 then S.ajouter("minecraft:oak_sapling", 1) end
    end
  end
  -- la bucheronne simulee : 16 buches par demi-heure une fois nee ; et du quartz
  -- trouve par la mineuse
  local attente = 0
  S.surTemps = function(dt)
    attente = attente + dt
    if attente < 1800 then return end
    attente = 0
    local d = S.bloc(0, 0, -1)
    if not (d and d.inv and (d.taille or 0) > 0) then return end
    if not (lire(S.dossier .. "/usine") or ""):find("bucheronne") then return end
    for _, a in ipairs({ { "minecraft:oak_log", 16, 64 }, { "minecraft:quartz", 2, 32 }, { "minecraft:oak_sapling", 6, 64 } }) do
      if au(d, a[1]) < a[3] then
        for s = 1, d.taille do
          local it = d.inv[s]
          if not it or it.name == a[1] and it.count <= 48 then
            d.inv[s] = { name = a[1], count = (it and it.count or 0) + a[2] }
            break
          end
        end
      end
    end
  end
  return S
end

print("Partie : le kit exact, un redemarrage a chaque tranche")
base()
local TRANCHE = tonumber(os.getenv("TRANCHE") or 2500)
local jalons, usine, coupes, phases = "", "", 0, {}
for tour = 1, tonumber(os.getenv("TOURS") or 200) do
  -- pendant le passage aux Drawers, elle est arretee toutes les 97 a 337 actions
  local function etape()
    if not (S.fabrique or {})["functionalstorage:storage_controller"] then return nil end
    local p = (lire(S.dossier .. "/depart") or ""):match('drawers"?%]?%s*=%s*"(%w+)"')
    return p ~= "fini" and p or nil
  end
  local p = etape()
  if p then coupes = coupes + 1; phases[p] = true
  else S.arretSi = etape end
  S.limiteActions = S.actions + (p and 97 + 40 * (coupes % 7) or TRANCHE)
  local _, arret = sim.lancer(S, PROG, tour == 1 and "base" or "reprendre")
  S.arretSi = nil
  if os.getenv("TRACE") then
    io.stderr:write(("%d %s a=%d T=%.0f f=%s [%d,%d,%d] t=%.0fs %s\n"):format(tour, tostring(arret), S.actions, S.temps or 0, S.t.fuel, S.t.x, S.t.y, S.t.z,
      os.clock(), (lire(S.dossier .. "/journal") or ""):match("([^\n]*)\n?$"):sub(1, 150)))
  end
  jalons = lire(S.dossier .. "/jalons") or ""
  usine = lire(S.dossier .. "/usine") or ""
  -- les tortues neuves quittent le berceau
  if not usine:find("enPose") then S.poser(0, 0, -4, nil) end
  if jalons:find("Depot passe aux Drawers", 1, true) and os.getenv("FIN") == nil then break end
end
if os.getenv("DBG") then
  print(jalons)
  local j = (lire(S.dossier .. "/journal.old") or "") .. (lire(S.dossier .. "/journal") or "")
  print(j:sub(-tonumber(os.getenv("DBG"))))
  local d = S.bloc(0, 0, -1)
  for _, it in pairs(d and d.inv or {}) do io.write(it.name, "=", it.count, " ") end
  print(); print("etat", S.t.x, S.t.y, S.t.z, S.t.fuel, S.actions)
end
local ordre = { "Debut de la base", "Premier arbre coupe", "Trash Can", "Floppy Disk",
  "Ordinateur central pose", "Naissance : bucheronne", "Naissance : fermiere", "Depot passe aux Drawers" }
local pos = 0
for _, t in ipairs(ordre) do
  local p = jalons:find(t, pos + 1, true)
  verifier(p ~= nil, "dans l'ordre : " .. t)
  pos = p or pos
end
verifier(jalons:find("Premiere Sugar Cane plantee", 1, true) ~= nil, "les cannes du kit sont plantees")
local n = 0
for _ in pairs(phases) do n = n + 1 end
verifier(n >= 3, ("arretee %d fois pendant le passage aux Drawers, dans %d etapes"):format(coupes, n))
verifier((S.casse or 0) == 0, "aucun coffre plein ni four casse")
local d = S.bloc(0, 0, -1)
verifier(d and d.name == "functionalstorage:storage_controller", "le depot est un Storage Controller")
verifier(d and (d.taille or 0) >= 16, "des Drawers sont relies (" .. tostring(d and d.taille) .. " cases)")
verifier(not (S.bloc(0, 0, 1) and S.bloc(0, 0, 1).inv) and not (S.bloc(0, 0, 2) and S.bloc(0, 0, 2).inv)
  and not (S.bloc(1, 0, -1) and S.bloc(1, 0, -1).inv), "coffres de passage et moitie du coffre double retires")
-- ferme en surface, modem de la pionniere, numero du central
local tout = (lire(S.dossier .. "/journal.old") or "") .. (lire(S.dossier .. "/journal") or "")
verifier((lire(S.dossier .. "/etat_pionniere") or ""):find("fermeSurface") ~= nil, "la ferme est protegee des sa naissance")
verifier(S.t.gauche == "computercraft:wireless_modem_normal" or S.t.droite == "computercraft:wireless_modem_normal"
  or au(S.t, "computercraft:wireless_modem_normal") > 0, "la pionniere a son modem")
verifier(not tout:find("#-1", 1, true) and not jalons:find("#-1", 1, true), "pas de numero -1")
verifier(not tout:find("case protegee", 1, true) and not tout:find("retour impossible", 1, true)
  and not tout:find("chemin introuvable", 1, true), "aucun trajet bloque par une zone protegee")
print(echecs == 0 and "TOUT EST BON" or (echecs .. " echec(s)"))
os.exit(echecs == 0 and 0 or 1)
