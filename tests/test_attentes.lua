-- La gardienne n'attend plus 15 minutes entre deux lots d'une machine : elle
-- revient quand le lot doit etre pret. Sans rien a attendre, elle garde son
-- rythme lent et ne fait aucun trajet.
-- Lancer depuis la racine du depot : lua tests/test_attentes.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

-- Une gardienne avec son Enrichment Chamber au solaire et `bruts` Raw Iron au
-- depot, pendant `duree` secondes. Renvoie les heures des lots lances et le
-- nombre de pas faits dans la derniere demi-heure.
local function gardienne(bruts, duree)
  local S = sim.nouveau({ fuel = 5000, monde = prairie })
  S.depot = S.coffre(0, 0, -1); S.depot.taille = 54
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 8 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:crafting_table", 1 },
      { "minecraft:bucket", 1 }, { "enderstorage:ender_chest", 1 } }) do S.ajouter(it[1], it[2]) end
  for i = 1, 4 do S.poser(-1 - i, 0, 0, { name = "minecraft:furnace", inv = {}, taille = 3 }) end
  S.poser(-8, -1, 0, { name = "mekanismgenerators:heat_generator" })
  S.poser(-7, -1, 0, { name = "mekanism:metallurgic_infuser", mek = { mode = "NONE", quantite = 0 } })
  S.poser(-7, -1, 4, { name = "mekanism:enrichment_chamber", mek = { mode = "NONE", quantite = 0, chambre = true } })
  local s = 1
  local function depot(nom, n) S.depot.inv[s] = { name = nom, count = n }; s = s + 1 end
  while bruts > 0 do depot("minecraft:raw_iron", math.min(64, bruts)); bruts = bruts - 64 end
  depot("minecraft:glass", 64); depot("minecraft:glass", 64); depot("minecraft:glass", 64); depot("minecraft:glass", 64)
  local function ecrire(nom, v)
    local f = assert(io.open(S.dossier .. "/" .. nom, "w")); f:write(S.textutils.serialize(v)); f:close()
  end
  ecrire("etat_pionniere", { x = 0, y = 0, z = 0, dir = 0, plan = "galeries", mode = "base", infini = true, tunnel = 9, branche = 3, bras = 1, tour = 1,
    fait = {},
    base = true, gardienne = true, jumeau = true, fours = 4, poubelle = true,
    largeur = 1, longueur = 1, profondeur = 1, etape = 0,
    machines = { generateur = true, infuseur = true, poches = true, lave = 3,
      u2 = { chambre = true, sansLave = true, cable = true, solaire = true, solaireVu = true } } })
  ecrire("base_central", { ordi = true, modem = true })
  ecrire("usine", { roles = { bucheronne = 1, fermiere = 2, mineuse = 3 }, nees = 3 })
  S.poser(0, 0, -5, { name = "enderstorage:ender_chest", inv = {}, taille = 27 })
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
  local lots, pasFin, enCours = {}, 0, false
  local x, y, z = 0, 0, 0
  S.surTemps = function()
    local m = S.bloc(-7, -1, 4).mek
    local plein = m.entree ~= nil or (m.quantiteEntree or 0) > 0
    local e = io.open(S.dossier .. "/etat_pionniere", "r")
    local t = e and S.textutils.unserialize(e:read("a")); if e then e:close() end
    local lot = t and t.enrichissement
    if lot and lot.pret ~= enCours and not lot.retards then lots[#lots + 1] = S.temps; enCours = lot.pret end
    if S.temps > duree - 1800 and (S.t.x ~= x or S.t.y ~= y or S.t.z ~= z) then pasFin = pasFin + 1 end
    x, y, z = S.t.x, S.t.y, S.t.z
    if S.temps > duree then S.surTemps = nil; S.arretee = true; error("REDEMARRAGE_SIMULE", 0) end
  end
  local ok, err = sim.lancer(S, "tortues/pionniere.lua", "reprendre")
  return lots, pasFin, ok, err, S
end

print("1. trois lots de l'Enrichment Chamber s'enchainent")
local lots = gardienne(144, 3600)
verifier(#lots >= 3, "3 lots lances : " .. #lots)
if #lots >= 3 then
  -- le 1er passage cherche des cannes (long) : on mesure du 2e au 3e lot
  local duree = lots[3] - lots[2]
  verifier(duree < 600, ("du 2e au 3e lot : %d s (avant : 1800 s)"):format(math.floor(duree)))
end

print("2. rien a fabriquer : aucun passage rapproche")
local vide = select(2, gardienne(0, 5400))
verifier(vide < 150, "pas faits dans la derniere demi-heure (coffre jumeau compris) : " .. vide)
os.exit(echecs == 0 and 0 or 1)
