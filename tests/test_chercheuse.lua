-- Tests de la chercheuse : elle installe sa station, recolte les ruches au
-- Scoop, croise les abeilles et remplit la vitrine.
-- Lancer depuis la racine du depot : lua tests/test_chercheuse.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0
local choix = {}                 -- numeros de sections a lancer ; aucun = toutes
for _, a in ipairs(arg) do choix[a] = true end
local function section(titre)
  if next(choix) and not choix[titre:match("^%d+")] then return false end
  print(titre)
  return true
end
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

-- Genetique reduite de Forestry (drones haploides) : la princesse porte deux
-- especes, un fils recoit une des deux, une fille recoit une de sa mere et
-- celle de son pere. MUTATIONS n'est connu que du test, jamais du programme.
local MUTATIONS = { ["Forest+Meadows"] = { "Common" }, ["Common+Forest"] = { "Cultivated" }, ["Common+Meadows"] = { "Cultivated" },
  ["Common+Cultivated"] = { "Noble", "Diligent" }, ["Cultivated+Diligent"] = { "Unweary" }, ["Cultivated+Noble"] = { "Majestic" } }
local RANG = { Forest = 1, Meadows = 2, Common = 3, Cultivated = 4, Noble = 5, Diligent = 6, Unweary = 7, Majestic = 8, Miry = 0 }
local VIE = 600

local function abeilles(S, chance)
  S.vraies = S.vraies or {}
  local function vivre(a, principal)
    local inv = a.inv
    if inv[1] and inv[1].name:find("princess") and inv[2] then
      local pere = inv[2].name:match("#(%a+)")
      S.dronesPoses = math.max(S.dronesPoses or 0, inv[2].count)
      inv[2].count = inv[2].count - 1
      if inv[2].count == 0 then inv[2] = nil end
      a.reine = { m = { inv[1].name:match("#(%a+)|(%a+)") }, pere = pere, fin = S.temps + VIE }
      inv[1] = { name = "forestry:queen_bee#" .. a.reine.m[1], count = 1 }
      if a.reine.m[1] == "Miry" then S.reineMiry = true end
      if principal then S.mariages = (S.mariages or 0) + 1 else S.mariages2 = (S.mariages2 or 0) + 1 end
    elseif a.reine and S.temps >= a.reine.fin and not S.sterile then
      local r = a.reine
      a.reine, inv[1] = nil, nil
      local function sortir(nom)
        for s = 3, 9 do
          if inv[s] and inv[s].name == nom then inv[s].count = inv[s].count + 1; return end
        end
        for s = 3, 9 do if not inv[s] then inv[s] = { name = nom, count = 1 }; return end end
        S.perdues = true
      end
      -- chaque cote de la fille peut muter ; les nouvelles se cachent
      local function muter(sinon)
        local m = r.m[math.random(2)]
        local cle = m < r.pere and m .. "+" .. r.pere or r.pere .. "+" .. m
        local n = MUTATIONS[cle]
        if not n or math.random() >= chance then return sinon end
        n = n[math.random(#n)]
        S.vraies[n] = S.vraies[n] or {}
        S.vraies[n][cle] = true
        return n
      end
      local x, y = muter(r.m[math.random(2)]), muter(r.pere)
      if RANG[y] < RANG[x] then x, y = y, x end
      if not S.sansFille then sortir("forestry:princess_bee#" .. x .. "|" .. y) end
      sortir("forestry:drone_bee#" .. r.m[math.random(2)] .. "|" .. math.random(3))
      sortir("forestry:drone_bee#" .. r.m[math.random(2)] .. "|" .. math.random(3))
      sortir("forestry:honey_comb")
    end
  end
  S.surTemps = function()
    for i, a in ipairs(S.apiaries or {}) do vivre(a, i == 1) end
  end
  S.ruche = function(nom)
    local e = nom:find("forest_hive") and "Forest" or "Meadows"
    return { { "forestry:princess_bee#" .. e .. "|" .. e, 1 }, { "forestry:drone_bee#" .. e .. "|1", 1 }, { "forestry:honey_comb", 1 } }
  end
end

local function monde()
  local S = sim.nouveau({ fuel = 0, monde = function(x, y, z)
    -- des arbres derriere la vitrine et sur les cotes, comme en jeu
    if z <= -4 and y >= 0 and y <= 4 and (x < -2 or x > 1) then return { name = (x + z) % 3 == 0 and "minecraft:oak_log" or "minecraft:oak_leaves" } end
    if y > 0 or y == 0 and (x + z) % 5 ~= 0 then return nil end
    if y == 0 then
      if x == 0 and z == 0 then return nil end
      return { name = "minecraft:short_grass", rien = true }
    end
    return { name = y == -1 and "minecraft:grass_block" or "minecraft:dirt" }
  end })
  os.execute("cp tortues/radio.lua " .. S.dossier .. "/radio.lua")
  return S
end

local function donner(S, l, sans) for _, o in ipairs(l) do if o[1] ~= sans then S.ajouter(o[1], o[2]) end end end

-- Kit complet : le Scoop est deja equipe, il ne reste aucune case de trop
local function nouvelle(chance, sans, cans)
  local S = monde()
  abeilles(S, chance)
  S.t.gauche = "forestry:scoop"
  donner(S, { { "forestry:apiary", 2 }, { "forestry:forest_hive", 3 }, { "forestry:meadows_hive", 3 }, { "minecraft:chest", 3 },
    { "minecraft:item_frame", 12 }, { "minecraft:oak_sign", 32 }, { "minecraft:cobblestone", 48 }, { "minecraft:dandelion", 8 },
    { "minecraft:coal", 64 }, { "chickenchunks:chunk_loader", 1 }, { "forestry:analyzer", 1 }, { "advancedperipherals:block_reader", 1 },
    { "mekanismgenerators:solar_generator", 1 }, { "mekanism:basic_universal_cable", 1 }, { "trashcans:item_trash_can", 1 },
    { "forestry:can", cans or 16 } }, sans)
  return S
end

local function lire(S, nom)
  local f = io.open(S.dossier .. "/" .. nom, "r")
  if not f then return "" end
  local t = f:read("a"); f:close()
  return t
end
local function table_(S, nom) local t = lire(S, nom); return t ~= "" and S.textutils.unserialize(t) or nil end
local function lancer(S, ...)
  local ok, err = sim.lancer(S, "tortues/chercheuse.lua", ...)
  if not ok and not tostring(err):find("REDEMARRAGE_SIMULE", 1, true) then print(err); echecs = echecs + 1 end
  return ok
end
local function sorties(S) return table.concat(S.sortie, "\n") end

local function ecrire(S, nom, t)
  local f = io.open(S.dossier .. "/" .. nom, "w"); f:write(S.textutils.serialize(t)); f:close()
end

local COL = { -2, -1, 0, 1, 2, -3, 3, -4, 4, -5, 5, -6, 6, -7, 7, -8 }
local function exposees(S)
  local n = 0
  for _, x in ipairs(COL) do
    local c = S.cadres and S.cadres[x .. ",1,-3"]
    if c and c.objet then n = n + 1 end
  end
  return n
end
-- Lance jusqu'a n especes en vitrine, puis laisse finir le tour en cours.
local function jusqua(S, n, cmd)
  S.arretSi = function() return exposees(S) >= n and S.t.x == 0 and S.t.z == 0 and S.t.y == 0 and S.apiary.reine and S.apiary.vu == S.mariages end
  local ancien = S.surTemps
  S.surTemps = function(dt) ancien(dt); if S.temps > 4e6 then S.arretSi = function() return true end end
    if S.t.x == 2 and S.t.y == 0 and S.t.z == 0 then S.apiary.vu = S.mariages end end
  lancer(S, cmd)
  S.surTemps = ancien
end

local function controler(S, n, quoi, certains)
  local e, c = table_(S, "etat_chercheuse"), table_(S, "carnet")
  verifier(e and #e.vitrine >= n, quoi .. (e and #e.vitrine or 0) .. " especes en vitrine, " .. (e and e.generation or "?") .. " generations")
  if not (e and #e.vitrine >= n) then print(lire(S, "journal"):sub(-1500)); return end
  local sures, fausses = 0, {}
  for nom, f in pairs(c.especes) do
    if f.sur then
      sures = sures + 1
      local a, b = f.origine:match("^(%a+) x (%a+)$")
      if not (a and S.vraies[nom] and S.vraies[nom][a .. "+" .. b]) then fausses[#fausses + 1] = nom .. " = " .. f.origine end
    end
  end
  verifier(#fausses == 0 and sures >= (certains or 0), quoi .. sures .. " parents certains, tous vrais" .. (fausses[1] and " SAUF " .. table.concat(fausses, ", ") or ""))
  local justes, hauts, longues = 0, 0, 0
  for i, nom in ipairs(e.vitrine) do
    local x = COL[i]
    local cadre, bas, haut = S.cadres[x .. ",1,-3"], S.bloc(x, 0, -3), S.bloc(x, 2, -3)
    if cadre and cadre.objet and cadre.objet:match("#(%a+)") == nom and bas and bas.texte and bas.texte:match("^%a+") == nom then justes = justes + 1 end
    if haut and haut.texte and haut.texte:find("^vie %d+ vit") then hauts = hauts + 1
    elseif not c.especes[nom].traits then      -- permis seulement si plus aucun drone n'est a lire au coffre
      local reste = false
      for _, it in pairs(S.bloc(-1, 0, 0).inv) do reste = reste or it.name:find("drone_bee#" .. nom, 1, true) ~= nil end
      if not reste then hauts = hauts + 1 end
    end
    for _, p in ipairs({ bas or {}, haut or {} }) do
      local k = 0
      for l in ((p.texte or "") .. "\n"):gmatch("(.-)\n") do k = k + 1; if #l > 15 or k > 4 then longues = longues + 1 end end
    end
  end
  verifier(justes == #e.vitrine, quoi .. justes .. " cadres et panneaux justes")
  verifier(hauts == #e.vitrine, quoi .. hauts .. " panneaux de traits (ou espece sans drone a lire)")
  verifier(longues == 0, quoi .. "aucune ligne de panneau trop longue")
  verifier(S.dronesPoses == 1, quoi .. "un seul drone a la fois dans un Apiary")
  verifier((S.ruchesPerdues or 0) == 0, quoi .. "aucune ruche cassee a la pioche")
  verifier(not S.perdues and (S.casse or 0) == 0 and (S.auSol or 0) == 0, quoi .. "rien de perdu, de casse ni au sol")
end

if section("1. essai complet, station neuve") then
  math.randomseed(7)
  local S = nouvelle(0.15)
  jusqua(S, 6)
  controler(S, 6, "", 1)
  local j, e = lire(S, "journal"), table_(S, "etat_chercheuse")
  verifier(j:find("8 fleurs plantees", 1, true) ~= nil, "8 fleurs")
  verifier(S.bloc(3, 0, 1) and S.bloc(3, 0, 1).name == "chickenchunks:chunk_loader", "Chunk Loader pose")
  verifier(S.bloc(-1, 0, 0).cases ~= nil, "coffre double pour les abeilles")
  verifier(j:find("Genes de la fille", 1, true) ~= nil and j:find("probables", 1, true) == nil, "genes lus, plus aucun parent probable")
  verifier(S.mariages == e.generation + 1 or S.mariages == e.generation, "chaque mariage compte une fois")
  verifier(S.analyses <= e.generation + 20, S.analyses .. " analyses pour " .. e.generation .. " generations")
  verifier(S.mariages2 > e.generation / 2, S.mariages2 .. " reines au second Apiary, " .. e.combs .. " Honey Combs")
  print("       carburant : " .. (64 * 80 - S.t.fuel - 80 * (function() local n = 0 for _, i in pairs(S.t.inv) do if i.name == "minecraft:coal" then n = n + i.count end end return n end)()) .. " pour " .. e.generation .. " generations")
  local n = S.pas
  S.sortie = {}
  lancer(S, "carnet")
  verifier(sorties(S):find("Forest x Meadows : ", 1, true) and S.pas == n, "carnet lisible, sans bouger")
  S.sortie = {}
  lancer(S, "carnet", "Cultivated")
  verifier(sorties(S):find("vie 10, vitesse 1.2, fertilite 2", 1, true) ~= nil, "fiche d'une espece")
  local vus = {}
  for i = 0, 3 do local p = S.bloc(COL[4], i, -3); if p and p.texte then vus[#vus + 1] = p.texte end end
  print("       " .. table.concat(vus, "\n--\n"):gsub("\n", "\n       "))
end

if section("2. plusieurs parties (hasard different)") then for g = 1, 6 do
  math.randomseed(100 + g)
  local S = nouvelle(0.15)
  jusqua(S, 5)
  controler(S, 5, "partie " .. g .. " : ")
end end

-- Station laissee par le premier essai (PR 127 et 129), arretee sur « Essai
-- reussi » : 4 cadres, un panneau tronque, le Scoop equipe a gauche.
local function stationV1(chance)
  local S = monde()
  abeilles(S, chance)
  S.t.gauche = "forestry:scoop"
  S.poser(0, 0, 1, { name = "forestry:apiary", inv = {}, taille = 9 })
  S.apiary = S.bloc(0, 0, 1); S.apiaries = { S.apiary }
  S.coffre(-1, 0, 0).face = 3
  S.coffre(1, 0, 0).face = 1
  S.bloc(1, 0, 0).inv[1] = { name = "forestry:honey_comb", count = 12 }
  local inv = S.bloc(-1, 0, 0).inv
  for i, a in ipairs({ { "princess", "Forest|Forest" }, { "princess", "Meadows|Meadows" }, { "princess", "Meadows|Cultivated" },
    { "drone", "Forest|1", 9 }, { "drone", "Meadows|1", 7 }, { "drone", "Common|1", 4 }, { "drone", "Cultivated|1", 1 },
    { "drone", "Cultivated|2", 1 }, { "princess", "Forest|Forest" } }) do
    inv[i] = { name = "forestry:" .. a[1] .. "_bee#" .. a[2], count = a[3] or 1 }
  end
  S.poser(3, 0, 1, { name = "chickenchunks:chunk_loader" })
  for _, f in ipairs({ { -2, 3 }, { -1, 3 }, { 0, 3 }, { 1, 3 }, { 1, 2 }, { 0, 2 }, { -1, 2 }, { -2, 2 } }) do S.poser(f[1], 0, f[2], { name = "minecraft:dandelion" }) end
  local v = { "Forest", "Meadows", "Common", "Cultivated" }
  S.cadres = {}
  for i, x in ipairs({ -2, -1, 0, 1 }) do
    S.poser(x, 0, -4, { name = "minecraft:cobblestone" }); S.poser(x, 1, -4, { name = "minecraft:cobblestone" })
    S.cadres[x .. ",1,-3"] = { objet = "forestry:drone_bee#" .. v[i] .. "|1" }
    S.poser(x, 0, -3, { name = "minecraft:oak_wall_sign", texte = v[i] .. "\n(Common ou Forest) x Meadows" })
  end
  S.vraies = { Common = { ["Forest+Meadows"] = true }, Cultivated = { ["Common+Meadows"] = true } }
  ecrire(S, "etat_chercheuse", { x = 0, y = 0, z = 0, cap = 0, etape = 6, cadres = { true, true, true, true }, vitrine = v,
    generation = 19, attente = 0, phase = "fini", lieu = "labo",
    fille = { espece = "Meadows", genes = { "Meadows", "Common", "Cultivated" }, origine = "Common x Cultivated" } })
  local function f(o, g) return { origine = o, date = "30/12/2026", generation = g, lieu = "labo" } end
  ecrire(S, "carnet", { couples = { ["Forest x Meadows"] = { generations = 12, enfants = { Forest = 20 }, lieu = "labo" },
    ["Common x Meadows"] = { generations = 4, enfants = { Common = 6 }, lieu = "labo" } },
    especes = { Forest = f("ruche", 0), Meadows = f("ruche", 0), Common = f("Forest x Meadows", 13), Cultivated = f("(Common ou Forest) x Meadows", 18) } })
  S.ajouter("minecraft:coal", 5)
  return S
end
local SUITE = { { "forestry:analyzer", 1 }, { "advancedperipherals:block_reader", 1 }, { "mekanismgenerators:solar_generator", 1 },
  { "mekanism:basic_universal_cable", 1 }, { "forestry:apiary", 1 }, { "minecraft:chest", 1 }, { "trashcans:item_trash_can", 1 },
  { "forestry:can", 16 }, { "minecraft:item_frame", 12 }, { "minecraft:oak_sign", 32 }, { "minecraft:cobblestone", 64 }, { "minecraft:coal", 59 } }

if section("3. la station du premier essai continue") then
  math.randomseed(21)
  local S = stationV1(0.15)
  lancer(S)
  verifier(sorties(S):find("1 Analyzer", 1, true) and sorties(S):find("1 Honey Can", 1, true) and not S.pas, "sans materiel : elle dit ce qui manque et ne bouge pas")
  donner(S, SUITE)
  jusqua(S, 6)
  controler(S, 6, "")
  local c, e = table_(S, "carnet"), table_(S, "etat_chercheuse")
  verifier(e.generation > 19 and c.couples["Forest x Meadows"].generations >= 12 and c.especes.Common.date == "30/12/2026", "carnet et generations gardes")
  local p = S.bloc(1, 0, -3).texte
  verifier(p:find("^Cultivated\n%a+/?%a*\nx %a+ ?%??\ng18 30/12/26$") ~= nil, "panneau de Cultivated refait : " .. p:gsub("\n", " | "))
  verifier(S.bloc(1, 0, 0).inv[1].count > 12, "Honey Combs gardes")
end

if section("4. coupures partout") then for _, graine in ipairs({ 1, 2, 3, 4, 5, 6 }) do
  math.randomseed(graine)
  local S = graine % 2 == 0 and nouvelle(0.12) or stationV1(0.12)
  if graine % 2 == 1 then donner(S, SUITE) end
  local n, remises, perdue, debut = 0, 0, false, graine % 2 == 1 and 19 or 0
  repeat
    S.limiteActions = S.actions + math.random(60, 400)
    -- coupee en plein quart de tour loin de l'Apiary : Frank la repose
    if perdue then
      remises = remises + 1
      S.t.x, S.t.y, S.t.z, S.t.dir = 0, 0, 0, 0
    end
    S.sortie = {}
    lancer(S, perdue and "maison" or n > 0 and "reprendre" or nil)
    perdue = sorties(S):find("chercheuse maison", 1, true) ~= nil
    n = n + 1
    local e = table_(S, "etat_chercheuse")
  until n > 4000 or lire(S, "journal"):find("Arret") or e and #e.vitrine >= 5 and not next(e.dit) and #e.textes == #e.vitrine
    and e.textes[#e.textes].haut
  local quoi = "graine " .. graine .. ", " .. n .. " coupures, reposee " .. remises .. " fois : "
  controler(S, 5, quoi)
  local e = table_(S, "etat_chercheuse")
  verifier(math.abs((S.mariages or 0) - (e.generation - debut)) <= 1, quoi .. "generations comptees juste")
end end

if section("5. kit incomplet, Scoop refuse") then
  local S = nouvelle(0.15, "minecraft:item_frame")
  lancer(S)
  verifier(sorties(S):find("4 Item Frame", 1, true) and not table_(S, "etat_chercheuse") and not S.pas, "elle nomme ce qui manque et ne bouge pas")
  S = nouvelle(0.15, "chickenchunks:chunk_loader")
  S.t.gauche = nil
  S.ajouter("forestry:scoop", 1)
  S.sansMod = true
  lancer(S)
  verifier(sorties(S):find("regne-recettes 1.4.0", 1, true) and not table_(S, "etat_chercheuse"), "Scoop refuse : elle nomme le mod")
end

if section("6. la reine ne travaille pas") then
  local S = nouvelle(0.15)
  S.sterile = true
  S.limiteActions = 9000
  lancer(S)
  verifier(lire(S, "journal"):find("toujours rien apres 3 jours", 1, true) ~= nil, "elle le dit au bout de 3 jours")
end

if section("7. lignee eteinte : reserve, puis arret clair, puis une ruche la relance") then
  math.randomseed(3)
  local S = nouvelle(0)
  S.sansFille = true
  lancer(S)
  verifier(S.mariages + S.mariages2 == 6 and lire(S, "journal"):find("plus de princesse", 1, true) ~= nil, "6 princesses utilisees, puis elle demande un Hive")
  S.sansFille = false
  abeilles(S, 0.5)
  S.ajouter("forestry:meadows_hive", 1)
  local avant = S.mariages
  jusqua(S, 3, "reprendre")
  verifier(S.mariages > avant and table_(S, "carnet").especes.Common ~= nil, "relancee")
end

if section("8. perdue en route : `chercheuse maison`") then
  math.randomseed(8)
  local S = nouvelle(0.5)
  S.arretSi = function() return S.bloc(0, 0, 1) and S.bloc(0, 0, 1).name == "forestry:apiary" and S.t.z == 3 end
  lancer(S)
  local e = table_(S, "etat_chercheuse")
  e.tourne = true
  ecrire(S, "etat_chercheuse", e)
  lancer(S, "reprendre")
  verifier(sorties(S):find("chercheuse maison", 1, true) ~= nil, "elle demande d'etre reposee")
  S.t.x, S.t.y, S.t.z, S.t.dir = 0, 0, 0, 2
  jusqua(S, 4, "maison")
  controler(S, 4, "")
end

if section("9. plus de miel : elle continue en deduisant, puis relit des qu'il revient") then
  math.randomseed(9)
  local S = nouvelle(0.2, nil, 1)
  jusqua(S, 5)
  local j = lire(S, "journal")
  verifier(j:find("Plus de miel", 1, true) ~= nil and S.analyses == 10, "10 analyses avec une Honey Can, puis elle le dit")
  verifier(j:find("parents probables", 1, true) ~= nil, "parents probables sans miel")
  local n = S.analyses
  S.ajouter("forestry:can", 32)
  jusqua(S, 6, "reprendre")
  verifier(S.analyses > n, "elle relit les genes")
  controler(S, 6, "")
end

if section("10. la nuit : l'analyse attend le courant") then
  math.randomseed(10)
  local S = nouvelle(0.15)
  S.nuit = true
  S.arretSi = function() return S.analyzer and S.analyzer.inv[1] and S.temps > 3000 end
  lancer(S)
  S.nuit = false
  jusqua(S, 4, "reprendre")
  controler(S, 4, "")
end

if section("11. materiel de vitrine epuise : la recherche continue") then
  math.randomseed(12)
  local S = nouvelle(0.2, "minecraft:item_frame")
  S.ajouter("minecraft:item_frame", 4)
  S.arretSi = function() return S.t.x == 0 and S.t.z == 0 and S.t.y == 0 and S.apiary.reine and lire(S, "journal"):find("il me manque 1 Item Frame", 1, true) ~= nil end
  lancer(S)
  verifier(exposees(S) == 4 and lire(S, "journal"):find("il me manque 1 Item Frame", 1, true) ~= nil, "elle le dit et garde les especes au coffre")
  S.ajouter("minecraft:item_frame", 2)
  jusqua(S, 6, "reprendre")
  controler(S, 6, "")
end

if section("12. Block Reader pose a l'envers par la PR 130, puis Analyzer detruit : Frank les remplace") then
  for coupure = 0, 12 do
    math.randomseed(40 + coupure)
    local S = stationV1(0.15)
    donner(S, SUITE)
    -- station telle qu'elle s'est arretee en jeu : Analyzer, cable et solaire poses
    local e = table_(S, "etat_chercheuse")
    e.etape, e.phase, e.science, e.y, e.cap = 7, "cours", true, 1, 2
    e.lues, e.dit, e.textes, e.hauts, e.combs = {}, {}, {}, {}, 0
    ecrire(S, "etat_chercheuse", e)
    S.t.y, S.t.dir = 1, 2
    S.poser(0, -1, 0, { name = "trashcans:item_trash_can" })
    S.poser(0, 0, -1, { name = "forestry:analyzer", inv = {}, taille = 12, miel = 0, pos = { 0, 0, -1 } })
    S.analyzer = S.bloc(0, 0, -1)
    S.poser(0, 1, -1, { name = "advancedperipherals:block_reader", vise = { 0, 2, -1 } })
    S.poser(1, 0, -1, { name = "mekanism:basic_universal_cable" })
    S.poser(1, 1, -1, { name = "mekanismgenerators:solar_generator" })
    for s = 1, 16 do
      local it = S.t.inv[s]
      if it and (it.name:find("analyzer") or it.name:find("reader") or it.name:find("mekanism") or it.name:find("trash")) then S.t.inv[s] = nil end
    end
    lancer(S)
    verifier(sorties(S):find("ne voit pas", 1, true) ~= nil and S.bloc(0, 0, -1) ~= nil and (S.casse or 0) == 0, "elle s'arrete sans rien casser")
    -- Frank casse les deux et les remet dans l'inventaire
    S.poser(0, 0, -1, nil); S.poser(0, 1, -1, nil); S.analyzer = nil
    S.ajouter("forestry:analyzer", 1); S.ajouter("advancedperipherals:block_reader", 1)
    if coupure > 0 then
      S.limiteActions = S.actions + 25 * coupure
      lancer(S)
    end
    jusqua(S, 5, "reprendre")
    local v = S.bloc(0, 1, -1)
    verifier(v and v.vise and v.vise[2] == 0 and (S.analyses or 0) > 5, "coupure " .. coupure .. " : Block Reader vers le bas, " .. (S.analyses or 0) .. " analyses")
    if coupure % 6 == 0 then controler(S, 5, "") end
  end
end

if section("13. un drone Miry laisse au coffre n'est pas une decouverte") then
  for g = 1, 6 do
    math.randomseed(70 + g)
    local S = stationV1(0.15)
    donner(S, SUITE)
    local inv = S.bloc(-1, 0, 0).inv
    inv[12] = { name = "forestry:drone_bee#Miry|1", count = 1 }
    if g > 3 then           -- en jeu : fiche fausse deja ecrite, gene Miry deja dans la lignee
      local c = table_(S, "carnet")
      c.especes.Miry = { origine = "Forest x Miry", date = "31/12/2026", generation = 20, lieu = "labo" }
      ecrire(S, "carnet", c)
      inv[13] = { name = "forestry:princess_bee#Forest|Miry", count = 1 }
      inv[1].name = "forestry:princess_bee#Forest|Miry"
    end
    jusqua(S, 6)
    local c = table_(S, "carnet")
    verifier(c.especes.Miry and c.especes.Miry.origine == "introduite" and not lire(S, "journal"):find("NOUVELLE ESPECE : Miry", 1, true), "partie " .. g .. " : Miry introduite")
    verifier(not S.reineMiry, "aucune reine Miry")
    controler(S, 6, "")
  end
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
