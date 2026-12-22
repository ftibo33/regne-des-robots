-- Tests des deux reseaux de galeries (profond / haut) et du modem Ender du
-- central. Lancer depuis la racine du depot : lua tests/test_deux_niveaux.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function lireFichier(chemin)
  local f = io.open(chemin, "r")
  if not f then return nil end
  local t = f:read("a")
  f:close()
  return t
end

-- Copie du programme : petit reseau, ecart haut/profond de 10 blocs, et
-- changement de reseau des 3 etapes.
local PROG = os.tmpname() .. "_pionniere.lua"
do
  local t = lireFichier("tortues/pionniere.lua")
  local function sub(a, b)
    local n
    t, n = t:gsub(a, b)
    assert(n == 1, "reglage introuvable : " .. a)
  end
  sub("K%.GALERIE_TUNNEL = 60", "K.GALERIE_TUNNEL = 3")
  sub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = 2")
  sub("K%.ECART_HAUT = 81", "K.ECART_HAUT = 10")
  sub("K%.ETAPES_MIN = 150", "K.ETAPES_MIN = 3")
  sub("K%.ETAPES_ALTERNE = 600", "K.ETAPES_ALTERNE = 12")
  local f = assert(io.open(PROG, "w")); f:write(t); f:close()
end

local function monde(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:sand", 128 },
  { "minecraft:oak_log", 32 }, { "minecraft:redstone", 5 },
  { "computercraft:disk", 1 }, { "minecraft:ender_pearl", 4 },
  { "endertendril:ender_tendril_seed", 4 },
}

local function base()
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs(KIT) do S.ajouter(it[1], it[2]) end
  for _, n in ipairs({ "central.lua", "maj.lua", "fermiere.lua", "bucheronne.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6 }
  return S
end

local function etat(S)
  return S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
end
local function libre(S, x, y, z)
  local b = S.bloc(x, y, z)
  return b == nil or b == false
end
local function central(S)
  return S.textutils.unserialize(lireFichier(S.dossier .. "/base_central") or "nil") or {}
end

print("1. sans fer au depot : passage au reseau haut, puis retour au fond")
local S = base()
local vuHaut, vuProfond, ordre = false, false, {}
do
  for tour = 1, 80 do
    S.limiteActions = S.actions + 3000
    local ok, err
    if tour == 1 then ok, err = sim.lancer(S, PROG, "base")
    else ok, err = sim.lancer(S, PROG, "reprendre") end
    local e = etat(S)
    if e and e.plan == "galeries" then
      if e.reseau == "haut" then vuHaut = true end
      if vuHaut and (e.reseau or "profond") == "profond" then vuProfond = true end
      if os.getenv("DBG") then print(tour, e.reseau, e.niveau, e.tunnel, e.etape, e.pasReseau) end
    end
    local u = S.textutils.unserialize(lireFichier(S.dossier .. "/usine") or "nil") or {}
    -- le fer arrive quand elle a mine un moment en haut
    if vuHaut and not S.fer then
      S.fer = true
      S.depot.inv[20] = { name = "minecraft:iron_ingot", count = 14 }
      S.depot.inv[21] = { name = "minecraft:diamond", count = 6 }
      S.depot.inv[22] = { name = "minecraft:oak_sapling", count = 16 }
      S.depot.inv[23] = { name = "minecraft:dirt", count = 8 }
    end
    if S.bloc(0, 0, -4) and u.roles and not (u.roles.fermiere and u.roles.bucheronne) then S.poser(0, 0, -4, nil) end
    if vuProfond and u.roles and u.roles.bucheronne and u.roles.fermiere then break end
  end
end
local e = etat(S)
verifier(vuHaut, "elle passe au reseau haut quand le fer manque")
verifier(vuProfond, "puis revient au reseau profond une fois le fer au depot")
verifier(e and e.autre and e.autre.niveau, "l'autre reseau garde sa progression (etat.autre)")
local haut, profond
if e then
  haut = (e.reseau == "haut") and e.niveau or (e.autre and e.autre.niveau)
  profond = (e.reseau == "haut") and (e.autre and e.autre.niveau) or e.niveau
end
verifier(profond == -36 or profond == -35, "niveau profond = fond + 5 (" .. tostring(profond) .. ")")
verifier(haut == (profond or 0) + 10, "niveau haut = profond + ecart (" .. tostring(haut) .. ")")
verifier(haut and libre(S, 0, haut, 2) and libre(S, 0, haut, 4), "tunnel creuse au niveau haut")
verifier(profond and libre(S, 0, profond, 2), "tunnel creuse au niveau profond")
verifier(haut and libre(S, 0, haut, 1), "puits traverse le niveau haut")
verifier(haut and S.bloc(0, haut + 5, 3) and not libre(S, 0, haut + 5, 3), "rien creuse hors des galeries")
local u = S.textutils.unserialize(lireFichier(S.dossier .. "/usine") or "nil") or {}
verifier(u.roles and u.roles.bucheronne and u.roles.fermiere, "les deux tortues fabriquees")

print("2. reprise apres redemarrage au milieu : meme reseau, meme etape")
do
  local avant = etat(S)
  S.limiteActions = S.actions + 400
  sim.lancer(S, PROG, "reprendre")
  local apres = etat(S)
  verifier(apres and avant and (apres.reseau or "profond") == (avant.reseau or "profond") or (apres and apres.pasReseau), "reseau conserve apres reprise")
end

print("3. ancien etat (sans reseau) : lu comme le reseau profond")
do
  local S3 = base()
  local f = assert(io.open(S3.dossier .. "/etat_pionniere", "w"))
  f:write(S3.textutils.serialize({ x = 0, y = 0, z = 0, dir = 0, plan = "galeries", tunnel = 3, branche = 2,
    niveau = -36, profondeur = 1000, etape = 4, mode = "minage", infini = true, base = true }))
  f:close()
  S3.limiteActions = 800
  sim.lancer(S3, PROG, "reprendre")
  local e3 = etat(S3)
  verifier(e3 and e3.plan == "galeries", "reprise sans erreur d'un etat de l'ancien format")
  verifier(e3 and (e3.reseau == nil or e3.reseau == "profond" or e3.reseau == "haut"), "reseau lisible")
end

print("4. modem Ender : or + oeil au depot -> remplace le modem du central")
do
  local S4 = base()
  S4.depot.inv[20] = { name = "minecraft:gold_ingot", count = 8 }
  S4.depot.inv[21] = { name = "minecraft:ender_eye", count = 1 }
  for tour = 1, 12 do
    S4.limiteActions = S4.actions + 3000
    if tour == 1 then sim.lancer(S4, PROG, "base") else sim.lancer(S4, PROG, "reprendre") end
    if central(S4).ender then break end
  end
  local c = central(S4)
  verifier(c.modem and c.ender, "central : modem + Ender notes")
  local m = S4.bloc(-1, 0, -2)
  verifier(m and m.name == "computercraft:wireless_modem_advanced", "modem Ender pose en (-1,0,-2) : " .. tostring(m and m.name))
  verifier((S4.fabrique or {})["computercraft:wireless_modem_advanced"] == 1, "un seul modem Ender fabrique")
  verifier((S4.fabrique or {})["minecraft:ender_eye"] == nil, "oeil existant utilise (pas d'oeil fabrique)")
end

print("5. modem Ender : pas assez d'or -> rien ne bloque, le modem normal reste")
do
  local S5 = base()
  S5.depot.inv[20] = { name = "minecraft:gold_ingot", count = 4 }
  S5.depot.inv[21] = { name = "minecraft:ender_eye", count = 1 }
  for tour = 1, 6 do
    S5.limiteActions = S5.actions + 2500
    if tour == 1 then sim.lancer(S5, PROG, "base") else sim.lancer(S5, PROG, "reprendre") end
  end
  local c = central(S5)
  verifier(c.modem and not c.ender, "central avec son modem normal")
  local m = S5.bloc(-1, 0, -2)
  verifier(m and m.name == "computercraft:wireless_modem_normal", "modem normal toujours la")
  local e5 = etat(S5)
  verifier(e5 and e5.plan == "galeries", "les galeries continuent")
  verifier(table.concat(S5.sortie, "|"):find("Modem Ender du central") ~= nil, "le manque d'or est signale")
end

print("6. modem Ender : pas d'oeil, mais poudre de blaze + perle -> elle fabrique l'oeil")
do
  local S6 = base()
  S6.depot.inv[20] = { name = "minecraft:gold_ingot", count = 8 }
  S6.depot.inv[21] = { name = "minecraft:blaze_powder", count = 65 }
  for tour = 1, 12 do
    S6.limiteActions = S6.actions + 3000
    if tour == 1 then sim.lancer(S6, PROG, "base") else sim.lancer(S6, PROG, "reprendre") end
    if central(S6).ender then break end
  end
  verifier((S6.fabrique or {})["minecraft:ender_eye"] == 1, "un oeil de l'Ender fabrique")
  verifier(central(S6).ender == true, "modem Ender pose")
end

os.remove(PROG)
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
