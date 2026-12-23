-- Tests des galeries dans les quatre directions (bras) et du depart avec reserve
-- de carburant. Lancer depuis la racine du depot : lua tests/test_quatre_bras.lua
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
  sub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = 2")
  sub("K%.LIMITE_BRAS = 120", "K.LIMITE_BRAS = 9")
  sub("K%.RALLONGE_BRAS = 60", "K.RALLONGE_BRAS = 3")
  sub("K%.NIVEAU_MAX_ARRIERE = %-16", "K.NIVEAU_MAX_ARRIERE = -2")
  sub("K%.ECART_HAUT = 81", "K.ECART_HAUT = 10")
  sub("K%.ECART_OR = 41", "K.ECART_OR = 5")
  sub("K%.ECART_HAUT_NOMADE = 69", "K.ECART_HAUT_NOMADE = 10")
  sub("K%.ECART_OR_NOMADE = 37", "K.ECART_OR_NOMADE = 5")
  sub("K%.ETAPES_ALTERNE = 600", "K.ETAPES_ALTERNE = 100000")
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


print("1. les quatre bras sont minees l'un apres l'autre, puis un 2e tour")
local S = base()
local vus, fin = {}, nil
for tour = 1, 120 do
  S.limiteActions = S.actions + 3000
  local ok, err
  if tour == 1 then ok, err = sim.lancer(S, PROG, "base")
  else ok, err = sim.lancer(S, PROG, "reprendre") end
  local e = etat(S)
  if e and e.plan == "galeries" and e.bras then
    local cle = (e.reseau or "profond") .. e.tour .. "/" .. e.bras
    if not vus[cle] then vus[cle] = true; if os.getenv("DBG") then print(tour, cle, e.tunnel, e.etape) end end
    if e.tour >= 2 and e.bras >= 2 and (e.reseau or "profond") == "profond" then fin = e break end
  end
end
verifier(fin ~= nil, "elle arrive au bras 2 du tour 2")
if fin then
  local n = fin.niveau
  local function tout(cases)
    for _, c in ipairs(cases) do if not libre(S, c[1], n, c[2]) then return false, c[1] .. "," .. c[2] end end
    return true
  end
  local c2, c3, c4 = {}, {}, {}
  for a = 1, 9 do c2[#c2 + 1] = { a, 1 }; c3[#c3 + 1] = { 0, 1 - a }; c4[#c4 + 1] = { -a, 1 } end
  local ok, ou = tout(c2); verifier(ok, "bras droite (+x) creuse sur 9 blocs " .. tostring(ou))
  ok, ou = tout(c3); verifier(ok, "bras arriere (-z) creuse sur 9 blocs " .. tostring(ou))
  ok, ou = tout(c4); verifier(ok, "bras gauche (-x) creuse sur 9 blocs " .. tostring(ou))
  -- branches : droite en x = 9 (apres le tronc nu de 6), z = 1 +/- 2
  ok, ou = tout({ { 9, 3 }, { 9, -1 }, { 8, 1 } }); verifier(ok, "branches du bras droite")
  verifier(fin.fait and fin.fait[1] and fin.fait[1] >= 9, "le bras avant est marque fait (" .. tostring(fin.fait and fin.fait[1]) .. ")")
  -- les branches des bras avant (x de -2 a 2) ne touchent pas le tronc du bras droite : z = 1
  verifier(not libre(S, 4, n, 4), "pas de galerie hors des bras (4, 4)")
  verifier(not libre(S, 4, n, -4), "pas de galerie hors des bras (4, -4)")
end

print("2. ancien etat : un tunnel avant deja tres long -> elle change de direction")
do
  local S2 = base()
  S2.limiteActions = S2.actions + 3000
  sim.lancer(S2, PROG, "base")
  local e = etat(S2)
  local tours = 0
  while not (e and e.plan == "galeries" and e.niveau) and tours < 60 do
    tours = tours + 1
    S2.limiteActions = S2.actions + 3000
    sim.lancer(S2, PROG, "reprendre")
    e = etat(S2)
  end
  verifier(e and e.niveau, "puits fait")
  if e and e.niveau then
    -- on reecrit l'etat comme avant ce changement : tunnel de 240, etape avancee
    e.bras, e.tour, e.fait = nil, nil, nil
    e.tunnel = 240
    e.etape = 20 * (3 + 2 * e.branche) + 4
    local f = assert(io.open(S2.dossier .. "/etat_pionniere", "w"))
    f:write(S2.textutils.serialize(e)); f:close()
    S2.limiteActions = S2.actions + 1500
    sim.lancer(S2, PROG, "reprendre")
    local e2 = etat(S2)
    verifier(e2 and e2.bras and e2.bras >= 2, "elle est passee au bras suivant (bras " .. tostring(e2 and e2.bras) .. ")")
    verifier(e2 and e2.fait and e2.fait[1] == 60, "le bras avant garde sa longueur deja minee (60)")
  end
end

print("3. carburant juste suffisant pour l'aller-retour : elle attend a la base")
do
  local S3 = base()
  local e, tours = nil, 0
  repeat
    tours = tours + 1
    S3.limiteActions = S3.actions + 3000
    if tours == 1 then sim.lancer(S3, PROG, "base") else sim.lancer(S3, PROG, "reprendre") end
    e = etat(S3)
  until (e and e.plan == "galeries" and e.niveau and e.mode == "minage") or tours > 60
  -- plus de charbon nulle part, peu de carburant dans la tortue
  S3.carbu.inv = { [1] = { name = "minecraft:coal", count = 2 } }   -- de quoi rentrer, pas de quoi repartir
  S3.depot.inv = {}
  S3.tortue.fuel = 150
  local avant = etat(S3)
  S3.limiteActions = S3.actions + 1500
  sim.lancer(S3, PROG, "reprendre")
  local apres = etat(S3)
  local j = lireFichier(S3.dossier .. "/journal") or ""
  if os.getenv("DBG") then print(j:sub(-1200), avant.etape, apres.etape, apres.mode, S3.tortue.fuel) end
  verifier(j:find("J'attends le charbon de bois a la base", 1, true) ~= nil, "message d'attente clair dans le journal")
  S3.limiteActions = S3.actions + 800
  sim.lancer(S3, PROG, "reprendre")
  local encore = etat(S3)
  verifier(encore.mode ~= "minage" and encore.etape == apres.etape,
    "elle ne repart pas avec le strict minimum (mode " .. tostring(encore.mode) .. ")")
  S3.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  S3.limiteActions = S3.actions + 3000
  sim.lancer(S3, PROG, "reprendre")
  local fin = etat(S3)
  verifier(fin and (fin.etape > avant.etape + 3 or fin.bras ~= avant.bras), "avec du charbon, elle repart miner")
end

os.remove(PROG)
if echecs > 0 then print(echecs .. " echec(s)") os.exit(1) end
print("Tous les tests passent.")
