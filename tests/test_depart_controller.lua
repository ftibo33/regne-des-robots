-- Depart exact d'une nouvelle partie avec un Storage Controller comme depot :
-- le kit reel dans le Controller, 4 Drawers 2x2 deja relies (16 cases),
-- `pionniere base` jusqu'a la naissance des tortues. Elle ne doit jamais
-- rester bloquee sur un objet refuse, ni en perdre.
-- Lancer depuis la racine du depot : lua tests/test_depart_controller.lua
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
local function monde(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  if y == -35 and (x + z) % 5 == 0 then return { name = "minecraft:iron_ore" } end
  if y == -35 and (x + z) % 11 == 0 then return { name = "minecraft:diamond_ore" } end
  if y == -36 and (x + z) % 7 == 0 then return { name = "minecraft:redstone_ore" } end
  if y == -34 and (x + z) % 13 == 0 then return { name = "minecraft:coal_ore" } end
  if y == -35 and (x + z) % 17 == 0 then return { name = "minecraft:gold_ore" } end
  if y == -36 and (x + z) % 19 == 0 then return { name = "minecraft:copper_ore" } end
  if y == -36 and (x + z) % 23 == 0 then return { name = "minecraft:lapis_ore" } end
  if y == -34 and (x + z) % 29 == 0 then return { name = "mekanism:osmium_ore" } end
  if y == -34 and (x + z) % 31 == 0 then return { name = "minecraft:emerald_ore" } end
  return { name = "minecraft:stone" }
end
-- Le kit de docs/installation.md (section 6), tout dans le Controller
local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:sand", 128 },
  { "minecraft:oak_log", 32 }, { "minecraft:redstone", 5 },
  { "computercraft:disk", 1 }, { "computercraft:wireless_modem_normal", 1 },
  { "minecraft:ender_pearl", 16 }, { "endertendril:ender_tendril_seed", 4 },
  { "enderstorage:ender_chest", 2 }, { "mekanism:basic_fluid_tank", 1 },
  { "minecraft:oak_sapling", 16 }, { "minecraft:dirt", 8 },
  { "advancedperipherals:chunk_controller", 1 },
}
local function base(buches, sansOutil)
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  if not sansOutil then S.ajouter("functionalstorage:linking_tool", 1) end   -- a la main : seulement dans la tortue
  S.poser(0, 0, -1, { name = "functionalstorage:storage_controller", inv = {}, taille = 16, tiroirs = true })
  S.depot = S.bloc(0, 0, -1)
  for i, it in ipairs(KIT) do
    local n = it[2]
    if it[1] == "minecraft:oak_log" and buches then n = buches end
    S.depot.inv[i] = { name = it[1], count = n }
  end
  for i, x in ipairs({ -2, -3, -4, -5 }) do
    S.poser(x, 0, -1, { name = "functionalstorage:oak_4", lie = true })
  end
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6, PAROIS = false, PURGES = false }
  return S
end
local function types(S)
  local n, liste = 0, {}
  for s = 1, S.depot.taille do
    local it = S.depot.inv[s]
    if it then n = n + 1; liste[#liste + 1] = it.name:gsub("^[%w_]+:", "") .. "=" .. it.count end
  end
  return n, liste
end

local function jouer(titre, buches, attendu)
  print(titre)
  local S = base(buches)
  local bloque, ordre = 0, nil
  for tour = 1, tonumber(os.getenv("TOURS") or 30) do
    S.limiteActions = S.actions + 4000
    if tour == 1 then sim.lancer(S, PROG, "base") else sim.lancer(S, PROG, "reprendre") end
    local j = lire(S.dossier .. "/journal") or ""
    if j:find("depot plein ou absent", 1, true) then bloque = bloque + 1 end
    if os.getenv("DBG") then local n = types(S); print(tour, "cases", n .. "/" .. S.depot.taille) end
    local u = S.textutils.unserialize(lire(S.dossier .. "/usine") or "nil") or {}
    -- le fer et les diamants arrivent "par la mine" : dans le Controller, en cases libres
    if tour == 3 and not u.roles then
      for _, it in ipairs({ { "minecraft:iron_ingot", 14 }, { "minecraft:diamond", 6 } }) do
        for sl = 1, S.depot.taille do
          if not S.depot.inv[sl] then S.depot.inv[sl] = { name = it[1], count = it[2] }; break end
        end
      end
    end
    ordre = ordre or {}
    if u.roles then
      for _, r in ipairs({ "bucheronne", "fermiere" }) do
        if u.roles[r] and not ordre[r] then ordre[r] = tour; ordre[#ordre + 1] = r end
      end
    end
    local b = S.bloc(0, 0, -4)
    if b and u.roles and not (u.roles.fermiere and u.roles.bucheronne) then S.poser(0, 0, -4, nil) end
  end
  local n, liste = types(S)
  print("Controller : " .. n .. "/" .. S.depot.taille .. " cases : " .. table.concat(liste, " "))
  local j = lire(S.dossier .. "/journal") or ""
  if os.getenv("DBG") == "2" then print(j) end
  verifier(bloque == 0, "jamais bloquee sur « Coffre de depot plein »")
  if os.getenv("DBG3") then for _, l in ipairs(S.sortie) do if l:find("Linking", 1, true) then print("SORTIE: " .. l) end end end
  verifier(not table.concat(S.sortie, "\n"):find("Linking Tool dans mon inventaire", 1, true), "le controle du kit ne se plaint pas du Linking Tool (dans la tortue)")
  verifier(not S.casse, "rien de casse")
  local e = S.textutils.unserialize(lire(S.dossier .. "/etat_pionniere") or "nil") or {}
  verifier(not e.depotPlein, "Controller : pas de purge tant que le massif peut s'agrandir")
  verifier(e.plan == "galeries" and (e.etape or 0) > 0, "elle mine toujours (etape " .. tostring(e.etape) .. ")")
  verifier(ordre ~= nil and ordre.bucheronne ~= nil, "la bucheronne est fabriquee avec le fer et les diamants du Controller")
  return S, j
end

local S, j = jouer("1. kit reel (32 buches) : le massif s'agrandit des la premiere minute", nil)
verifier(S.depot.taille == 32, "Controller : 32 cases (" .. S.depot.taille .. ")")

print("2. 16 buches seulement : Controller plein, objets neufs refuses -> gardes sur elle, sans attente")
do
  local S = base(16)
  S.depot.inv[16] = { name = "minecraft:flint", count = 1 }     -- la derniere case est prise : Controller plein
  S.ajouter("minecraft:diamond", 3)
  S.ajouter("minecraft:gold_ingot", 4)
  S.ajouter("minecraft:lapis_lazuli", 5)
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "atelier")
  local j = lire(S.dossier .. "/journal") or ""
  verifier(j:find("Depot presque plein", 1, true) == nil, "Controller sans case libre mais massif extensible : pas de purge")
  verifier(j:find("depot plein ou absent", 1, true) == nil, "pas d'attente « depot plein »")
  verifier(j:find("n'a plus de case pour", 1, true) ~= nil, "objet refuse signale au journal")
  local garde = 0
  for _, it in pairs(S.t.inv) do
    if it.name == "minecraft:diamond" or it.name == "minecraft:gold_ingot" or it.name == "minecraft:lapis_lazuli" then
      garde = garde + it.count
    end
  end
  if os.getenv("DBG3") then for _, it in pairs(S.t.inv) do print("INV", it.name, it.count) end end
  verifier(garde == 12, "rien de perdu : les 12 objets refuses sont sur elle (" .. garde .. ")")
  verifier(not S.casse, "rien de casse")
end

print("3. sans Linking Tool dans la tortue : avertissement facultatif, elle continue")
do
  local S = base(nil, true)
  S.limiteActions = S.actions + 400
  sim.lancer(S, PROG, "base")
  local o = table.concat(S.sortie, "\n")
  verifier(o:find("Linking Tool", 1, true) ~= nil and o:find("Facultatif", 1, true) ~= nil, "avertissement Linking Tool")
  verifier(o:find("INDISPENSABLE", 1, true) == nil, "pas d'attente")
end

print("4. massif plein et Controller sans case libre : les purges reprennent (dernier recours)")
do
  local S = base(16)
  S.depot.inv[16] = { name = "minecraft:flint", count = 1 }
  S.ajouter("minecraft:diamond", 3)
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "base")
  local f = io.open(S.dossier .. "/etat_pionniere")
  local e = S.textutils.unserialize(f:read("a")); f:close()
  e.stock = e.stock or {}
  e.stock.n, e.stock.plein = 24, true
  f = io.open(S.dossier .. "/etat_pionniere", "w"); f:write(S.textutils.serialize(e)); f:close()
  S.tortue.dir = e.dir
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  f = io.open(S.dossier .. "/etat_pionniere"); local e3 = S.textutils.unserialize(f:read("a")); f:close()
  verifier(e3.depotPlein == true, "massif plein : purges actives (cases libres <= 4)")
end

if echecs > 0 then print(echecs .. " ECHEC(S)") os.exit(1) end
print("TOUT EST BON")
