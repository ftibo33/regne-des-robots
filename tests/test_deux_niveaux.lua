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
  sub("K%.NOUVEAU_DEPART = true", "K.NOUVEAU_DEPART = false")   -- base deja lancee : voir test_nouveau_depart
  sub("K%.ECART_HAUT = 81", "K.ECART_HAUT = 10")
  sub("K%.ECART_OR = 41", "K.ECART_OR = 5")
  sub("K%.ECART_HAUT_NOMADE = 69", "K.ECART_HAUT_NOMADE = 10")
  sub("K%.ECART_OR_NOMADE = 37", "K.ECART_OR_NOMADE = 5")
  sub("K%.GPS = true", "K.GPS = false")   -- l'or du GPS a son propre test
  sub("K%.ETAPES_MIN = 150", "K.ETAPES_MIN = 3")
  sub("K%.ETAPES_ALTERNE = 600", "K.ETAPES_ALTERNE = 12")
  -- ces tests suivent le choix du reseau avant la mineuse nomade : l'usine ne la fabrique pas
  sub("K%.ROLES_BASE = { \"bucheronne\", \"fermiere\", \"mineuse\" }", "K.ROLES_BASE = { \"bucheronne\", \"fermiere\" }")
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
  { "endertendril:ender_tendril_seed", 4 }, { "minecraft:oak_sapling", 16 },
}

local function base(sansDiamants)
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs(KIT) do S.ajouter(it[1], it[2]) end
  if not sansDiamants then S.ajouter("minecraft:diamond", 3) end   -- la pioche est assuree
  for _, n in ipairs({ "central.lua", "maj.lua", "fermiere.lua", "bucheronne.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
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
verifier(e and e.ranges and (e.ranges.haut or e.ranges.profond), "l'autre reseau garde sa progression (etat.ranges)")
local haut, profond
if e then
  haut = (e.reseau == "haut") and e.niveau or (e.ranges and (e.ranges.haut or e.ranges.profond) or {}).niveau
  profond = (e.reseau == "haut") and (e.ranges and (e.ranges.haut or e.ranges.profond) or {}).niveau or e.niveau
end
verifier(profond == -36 or profond == -35, "niveau profond = fond + 5 (" .. tostring(profond) .. ")")
verifier(haut == (profond or 0) + 10, "niveau haut = profond + ecart (" .. tostring(haut) .. ")")
verifier(haut and libre(S, 0, haut, 2) and libre(S, 0, haut, 4), "tunnel creuse au niveau haut")
verifier(profond and libre(S, 0, profond, 2), "tunnel creuse au niveau profond")
verifier(haut and libre(S, 0, haut, 1), "puits traverse le niveau haut")
verifier(haut and S.bloc(0, haut + 5, 3) and not libre(S, 0, haut + 5, 3), "rien creuse hors des galeries")
local u = S.textutils.unserialize(lireFichier(S.dossier .. "/usine") or "nil") or {}
verifier(u.roles and u.roles.bucheronne and u.roles.fermiere, "les deux tortues fabriquees")

print("1b. sans fer ET sans 3 diamants : elle reste au fond ; avec 3 diamants elle monte aussitot")
do
  local S1 = base(true)
  local vu = false
  for tour = 1, 12 do
    S1.limiteActions = S1.actions + 3000
    if tour == 1 then sim.lancer(S1, PROG, "base") else sim.lancer(S1, PROG, "reprendre") end
    local e1 = etat(S1)
    if e1 and e1.reseau == "haut" then vu = true end
  end
  verifier(not vu, "pas de montee avant les 3 diamants")
  S1.depot.inv[24] = { name = "minecraft:diamond", count = 3 }
  local montee = false
  for tour = 1, 12 do
    S1.limiteActions = S1.actions + 3000
    sim.lancer(S1, PROG, "reprendre")
    local e1 = etat(S1)
    if e1 and e1.reseau == "haut" then montee = true; break end
  end
  verifier(montee, "monte au reseau haut des les 3 diamants")
end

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

print("7. reserve de fer : bucheronne et fermiere faites, fer sous 32 -> reseau haut, jusqu'a 64")
do
  local S7 = base()
  local u7 = S7.textutils.serialize({ roles = { bucheronne = 1, fermiere = 2 }, nees = 2 })
  local f = assert(io.open(S7.dossier .. "/usine", "w")); f:write(u7); f:close()
  S7.depot.inv[20] = { name = "minecraft:iron_ingot", count = 10 }
  local vu = {}
  local etapeFer = 0
  for tour = 1, 40 do
    S7.limiteActions = S7.actions + 3000
    if tour == 1 then sim.lancer(S7, PROG, "base") else sim.lancer(S7, PROG, "reprendre") end
    local e7 = etat(S7)
    local r = e7 and e7.plan == "galeries" and (e7.reseau or "profond")
    if r then vu[#vu + 1] = r end
    local haut = false
    for _, x in ipairs(vu) do if x == "haut" then haut = true end end
    -- 1er passage en haut : le fer monte a 40 (entre les deux seuils) : elle doit y rester
    if haut and etapeFer == 0 then
      etapeFer = tour
      S7.depot.inv[20] = { name = "minecraft:iron_ingot", count = 40 }
    end
    -- 8 tours plus tard : 70 lingots, elle doit repartir au fond
    if etapeFer > 0 and tour == etapeFer + 8 then
      S7.depot.inv[20] = { name = "minecraft:iron_ingot", count = 70 }
    end
    if etapeFer > 0 and tour > etapeFer + 8 and r == "profond" then break end
  end
  local premier = vu[1]
  verifier(premier == "profond", "elle commence au fond")
  local haut, dernier = false, vu[#vu]
  for _, x in ipairs(vu) do if x == "haut" then haut = true end end
  verifier(haut, "fer sous la reserve (10 < 32) : elle monte au reseau haut")
  -- entre les deux seuils (40) : toujours en haut
  local resteHaut = true
  for i = etapeFer + 1, math.min(etapeFer + 8, #vu) do if vu[i] ~= "haut" then resteHaut = false end end
  verifier(resteHaut, "a 40 lingots (entre 32 et 64) elle reste en haut")
  verifier(dernier == "profond", "a 70 lingots (au-dessus de 64) elle repart au fond")
end

print("8. modem Ender : or + redstone au depot, aucun oeil ni poudre -> bloc, cuisson, oeil, modem")
do
  local S8 = base()
  local u8 = S8.textutils.serialize({ roles = { bucheronne = 1, fermiere = 2 }, nees = 2 })
  local f = assert(io.open(S8.dossier .. "/usine", "w")); f:write(u8); f:close()
  S8.depot.inv[20] = { name = "minecraft:gold_ingot", count = 8 }
  S8.depot.inv[21] = { name = "minecraft:redstone", count = 73 }    -- 64 gardees (plancher) + 1 bloc (9)
  for tour = 1, 25 do
    S8.limiteActions = S8.actions + 3000
    if tour == 1 then sim.lancer(S8, PROG, "base") else sim.lancer(S8, PROG, "reprendre") end
    if central(S8).ender then break end
  end
  verifier((S8.fabrique or {})["minecraft:redstone_block"] ~= nil, "un bloc de redstone fabrique (" .. tostring((S8.fabrique or {})["minecraft:redstone_block"]) .. ")")
  verifier((S8.fabrique or {})["minecraft:ender_eye"] == 1, "un oeil de l'Ender fabrique avec la premiere poudre")
  verifier(central(S8).ender == true, "modem Ender pose")
end

os.remove(PROG)
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
