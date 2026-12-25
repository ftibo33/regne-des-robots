-- Tests de la Sugar Cane (rive naturelle) et du Linking Tool de rechange.
-- Lancer depuis la racine du depot : lua tests/test_cannes.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local CANNE, OUTIL = "minecraft:sugar_cane", "functionalstorage:linking_tool"
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function compte(inv, nom)
  local n = 0
  for _, it in pairs(inv or {}) do if it.name == nom then n = n + it.count end end
  return n
end

-- Prairie ; riviere (surface 2 blocs plus bas) en x = -20..-14 + une rive
-- irreguliere ; berge haute d'un bloc au-dessus de l'eau.
local EAU = { name = "minecraft:water", tags = { ["minecraft:replaceable"] = true } }
local function riviere(x, y, z)
  if y <= -41 then return { name = "minecraft:bedrock" } end
  local bord = -14 - (z % 3 == 0 and 1 or 0)
  if x <= bord and x >= -21 then
    if y >= -2 then return nil end
    if y >= -4 then return EAU end
    return { name = "minecraft:sand" }
  end
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  return { name = "minecraft:stone" }
end
local function prairie(x, y, z)
  if y >= 0 then return nil end
  return { name = y <= -41 and "minecraft:bedrock" or y >= -4 and "minecraft:dirt" or "minecraft:stone" }
end

local function base(monde, kit)
  local S = sim.nouveau({ fuel = 1000, monde = monde })
  S.poser(0, 0, -1, { name = "functionalstorage:storage_controller", inv = {}, taille = 24, tiroirs = true })
  S.depot = S.bloc(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  S.poser(0, -1, 0, { name = "trashcans:item_trash_can" })
  for _, it in ipairs({ { "minecraft:crafting_table", 1 }, { OUTIL, 1 } }) do
    S.ajouter(it[1], it[2])
  end
  local i = 0
  for nom, n in pairs(kit or {}) do i = i + 1; S.depot.inv[i] = { name = nom, count = n } end
  -- hotes GPS et massif : ne doivent jamais etre casses
  S.gardes = { { -5, 4, -6 }, { 5, 4, -6 }, { 0, 4, 5 }, { 0, 10, -1 } }
  for _, g in ipairs(S.gardes) do S.poser(g[1], g[2], g[3], { name = "computercraft:computer_normal" }) end
  S.fautes = {}
  S.creuse = function(x, y, z, b)
    if (x >= -12 and x <= 6 and z >= -8 and z <= 7) or (x >= 3 and z <= -7) then
      S.fautes[#S.fautes + 1] = ("%s en %d,%d,%d"):format(b.name, x, y, z)
    end
  end
  return S
end
local function lancer(S, coupures)
  local ok, err = sim.lancer(S, PROG, "cannes")
  while not ok and err == "REDEMARRAGE_SIMULE" do
    if coupures and #coupures > 0 then S.limiteActions = S.actions + table.remove(coupures, 1) end
    ok, err = sim.lancer(S, PROG, "reprendre")
  end
  if not ok then print("     " .. tostring(err)) end
  return ok
end
local function pieds(S)
  local l = {}
  for k, b in pairs(S.blocs) do
    if b and b.name == CANNE then
      local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
      x, y, z = tonumber(x), tonumber(y), tonumber(z)
      if not (S.bloc(x, y - 1, z) and S.bloc(x, y - 1, z).name == CANNE) then l[#l + 1] = { x, y, z } end
    end
  end
  return l
end
local function pousser(S)
  for _, p in ipairs(pieds(S)) do
    for h = 1, 2 do S.poser(p[1], p[2] + h, p[3], { name = CANNE }) end
  end
end
local function rentree(S) return S.t.x == 0 and S.t.y == 0 and S.t.z == 0 end
local function total(S, nom) return compte(S.depot.inv, nom) + compte(S.t.inv, nom) end

print("1. une canne au depot : plantee, puis multipliee, puis Linking Tool")
do
  local S = base(riviere, { [CANNE] = 1, ["minecraft:gold_ingot"] = 12, ["minecraft:diamond"] = 6,
    ["minecraft:oak_log"] = 40 })
  local fuel = S.t.fuel
  verifier(lancer(S) and rentree(S), "sortie terminee, de retour a la base")
  verifier(#pieds(S) == 1, "1 pied plante (" .. #pieds(S) .. ")")
  local p = pieds(S)[1]
  verifier(p and S.canneTient(p[1], p[2], p[3]), "au bord de l'eau")
  for tour = 1, 6 do
    pousser(S)
    verifier(lancer(S) and rentree(S), "coupe " .. tour .. " : pieds " .. #pieds(S)
      .. ", cannes " .. total(S, CANNE) .. ", papier " .. total(S, "minecraft:paper") .. ", carburant " .. S.t.fuel)
  end
  verifier(#pieds(S) == 3, "3 pieds (" .. #pieds(S) .. ")")
  verifier(total(S, OUTIL) == 2 and compte(S.t.inv, OUTIL) == 1 and compte(S.depot.inv, OUTIL) == 1,
    "un Linking Tool sur elle, un au depot")
  verifier(total(S, "minecraft:gold_ingot") == 10 and total(S, "minecraft:diamond") == 5, "2 or et 1 diamant depenses")
  verifier(total(S, CANNE) >= 4, "reserve de cannes (" .. total(S, CANNE) .. ")")
  local pas = S.pas
  pousser(S)
  lancer(S)
  verifier(S.pas == pas, "objectif atteint : plus aucune sortie")
  verifier(#S.fautes == 0, "rien creuse dans la base ni chez la bucheronne " .. (S.fautes[1] or ""))
  verifier(not S.casse, "aucun coffre casse")
  verifier((S.dansLEau or 0) == 0, "jamais dans l'eau")
  -- la recolte de sable evite les pieds
  sim.lancer(S, PROG, "sable")
  verifier(#pieds(S) == 3, "la recolte de sable laisse les pieds")
end

print("2. aucune canne au depot : elle trouve une canne sauvage sur la rive")
do
  local S = base(riviere)
  S.poser(-13, -2, 14, nil)
  S.poser(-13, -1, 14, nil)
  for h = 0, 2 do S.poser(-13, -2 + h, 14, { name = CANNE }) end
  local ok
  for _ = 1, 4 do ok = lancer(S); if #pieds(S) > 0 and #(S.sortie) > 0 and S.pas > 0 then break end end
  verifier(ok and rentree(S), "de retour a la base")
  local vu = false
  for _, l in ipairs(S.sortie) do if l:find("sauvage") then vu = true end end
  verifier(vu, "canne sauvage trouvee et replantee")
  pousser(S); lancer(S)
  verifier(total(S, CANNE) > 0 or #pieds(S) > 1, "elle se multiplie")
end

print("3. pas d'eau : abandonne, le dit une fois, et ne ressort plus")
do
  local S = base(prairie, { [CANNE] = 2 })
  for _ = 1, 4 do verifier(lancer(S) and rentree(S), "de retour, carburant " .. S.t.fuel) end
  local pas = S.pas
  lancer(S)
  verifier(S.pas == pas, "plus de sortie")
  verifier(total(S, CANNE) == 2, "les 2 cannes sont rendues")
end

print("4. peu de charbon : elle ne sort pas")
do
  local S = base(riviere, { [CANNE] = 1 })
  S.carbu.inv = { { name = "minecraft:coal", count = 40 } }
  lancer(S)
  verifier((S.pas or 0) == 0, "aucun pas")
  verifier(S.sortie[#S.sortie]:find("charbons") ~= nil, "et dit pourquoi : " .. S.sortie[#S.sortie])
end

print("5. arrets en pleine sortie : elle rentre, rien n'est perdu")
do
  local bons, n = 0, 0
  for k = 30, 900, 45 do
    n = n + 1
    local S = base(riviere, { [CANNE] = 1 })
    S.limiteActions = k
    local ok = lancer(S, { 25 })
    if ok and rentree(S) and #pieds(S) + total(S, CANNE) >= 1 and #S.fautes == 0 and not S.casse then bons = bons + 1
    else print("     arret a " .. k .. " : ok=" .. tostring(ok) .. " pos " .. S.t.x .. "," .. S.t.y .. "," .. S.t.z .. " " .. (S.fautes[1] or "")) end
  end
  verifier(bons == n, bons .. " / " .. n .. " arrets repris")
end

print("6. pionniere cannes sur la gardienne au repos : son chantier est garde")
do
  local S = base(riviere, { [CANNE] = 1 })
  local function etat()
    local f = io.open(S.dossier .. "/etat_pionniere"); local t = f:read("a"); f:close()
    return S.textutils.unserialize(t)
  end
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "base", mode = "base", gardienne = true,
    plan = "galeries", etape = 12, repere = "garde" })); f:close()
  local ok, err = sim.lancer(S, PROG, "cannes")
  verifier(ok and rentree(S) and #pieds(S) == 1, "un pied plante, de retour " .. tostring(err))
  local e = etat()
  verifier(e.gardienne and e.mode == "base" and e.etape == 12 and e.repere == "garde" and not e.canneVol, "chantier intact")
end

print("7. gardienne avec des fours en cuisson : outil fabrique puis cannes plantees")
do
  local S = base(riviere, { [CANNE] = 10, ["minecraft:gold_ingot"] = 10, ["minecraft:diamond"] = 5,
    ["functionalstorage:oak_4"] = 1 })
  S.t.fuel = 1954
  S.carbu.inv = {}                        -- pas de charbon, mais assez de carburant
  local f = io.open(S.dossier .. "/etat_pionniere", "w")
  f:write(S.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, type = "base", mode = "base", gardienne = true,
    plan = "galeries", etape = 358, cuisson = true, fours = 4 })); f:close()
  local ok, err = sim.lancer(S, PROG, "cannes")
  verifier(ok and rentree(S), "de retour " .. tostring(err))
  verifier(total(S, OUTIL) == 2, "Linking Tool de rechange fabrique")
  verifier(#pieds(S) == 3, "3 pieds plantes dans la meme commande (" .. #pieds(S) .. ")")
  local bilan
  for _, l in ipairs(S.sortie) do bilan = l:match("^Bilan : .*") or bilan end
  verifier(bilan ~= nil, "bilan affiche : " .. tostring(bilan))
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
