-- Tests de la chercheuse : elle installe sa station, recolte les ruches au
-- Scoop, croise les abeilles et remplit la vitrine.
-- Lancer depuis la racine du depot : lua tests/test_chercheuse.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

-- Genetique reduite de Forestry (drones haploides) : la princesse porte deux
-- especes, un fils recoit une des deux, une fille recoit une de sa mere et
-- celle de son pere. MUTATIONS n'est connu que du test, jamais du programme.
local MUTATIONS = { ["Forest+Meadows"] = "Common", ["Common+Forest"] = "Cultivated", ["Common+Meadows"] = "Cultivated" }
local VIE = 600

local function abeilles(S, chance)
  S.surTemps = function()
    local a = S.apiary
    if not a then return end
    local inv = a.inv
    if inv[1] and inv[1].name:find("princess") and inv[2] then
      local pere = inv[2].name:match("#(%a+)")
      S.dronesPoses = math.max(S.dronesPoses or 0, inv[2].count)
      inv[2].count = inv[2].count - 1
      if inv[2].count == 0 then inv[2] = nil end
      S.reine = { m = { inv[1].name:match("#(%a+)|(%a+)") }, pere = pere, fin = S.temps + VIE }
      inv[1] = { name = "forestry:queen_bee#" .. S.reine.m[1], count = 1 }
      S.mariages = (S.mariages or 0) + 1
    elseif S.reine and S.temps >= S.reine.fin and not S.sterile then
      local r = S.reine
      S.reine, inv[1] = nil, nil
      local function sortir(nom)
        for s = 3, 9 do
          if inv[s] and inv[s].name == nom then inv[s].count = inv[s].count + 1; return end
        end
        for s = 3, 9 do if not inv[s] then inv[s] = { name = nom, count = 1 }; return end end
        S.perdues = true
      end
      -- chaque cote de la fille peut muter ; Common et Cultivated se cachent
      local m = r.m[math.random(2)]
      local cle = m < r.pere and m .. "+" .. r.pere or r.pere .. "+" .. m
      local n = MUTATIONS[cle]
      local x = n and math.random() < chance and n or r.m[math.random(2)]
      local y = n and math.random() < chance and n or r.pere
      if x == n or y == n then S.vraies = S.vraies or {}; S.vraies[n] = S.vraies[n] or {}; S.vraies[n][cle] = true end
      local RANG = { Forest = 1, Meadows = 2, Common = 3, Cultivated = 4 }
      if RANG[y] < RANG[x] then x, y = y, x end
      if not S.sansFille then sortir("forestry:princess_bee#" .. x .. "|" .. y) end
      sortir("forestry:drone_bee#" .. r.m[math.random(2)] .. "|" .. math.random(3))
      sortir("forestry:drone_bee#" .. r.m[math.random(2)] .. "|" .. math.random(3))
      sortir("forestry:honey_comb")
    end
  end
  S.ruche = function(nom)
    local e = nom:find("forest_hive") and "Forest" or "Meadows"
    return { { "forestry:princess_bee#" .. e .. "|" .. e, 1 }, { "forestry:drone_bee#" .. e .. "|1", 1 }, { "forestry:honey_comb", 1 } }
  end
end

local function nouvelle(chance, sans)
  local S = sim.nouveau({ fuel = 0, monde = function(x, y, z)
    if y > 0 or y == 0 and (x + z) % 5 ~= 0 then return nil end
    if y == 0 then
      if x == 0 and z == 0 then return nil end
      return { name = "minecraft:short_grass", rien = true }
    end
    return { name = y == -1 and "minecraft:grass_block" or "minecraft:dirt" }
  end })
  abeilles(S, chance)
  for _, o in ipairs({ { "forestry:apiary", 1 }, { "forestry:scoop", 1 }, { "forestry:forest_hive", 3 },
    { "forestry:meadows_hive", 3 }, { "minecraft:chest", 2 }, { "minecraft:item_frame", 4 }, { "minecraft:oak_sign", 4 },
    { "minecraft:cobblestone", 8 }, { "minecraft:dandelion", 8 }, { "minecraft:coal", 16 },
    { "chickenchunks:chunk_loader", 1 } }) do
    if o[1] ~= sans then S.ajouter(o[1], o[2]) end
  end
  os.execute("cp tortues/radio.lua " .. S.dossier .. "/radio.lua")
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

local function finie(S, quoi)
  local e, c = table_(S, "etat_chercheuse"), table_(S, "carnet")
  verifier(e and e.phase == "fini", quoi .. "essai termine, " .. (e and e.generation or "?") .. " generations")
  if not (e and e.phase == "fini") then print(lire(S, "journal"):sub(-1500)); return end
  for _, n in ipairs({ "Common", "Cultivated" }) do
    local o, juste = c.especes[n] and c.especes[n].origine or "", false
    for cle in pairs(S.vraies[n] or {}) do
      local a, b = cle:match("(%a+)%+(%a+)")
      juste = juste or o:find(a, 1, true) ~= nil and o:find(b, 1, true) ~= nil
    end
    -- Cultivated peut naitre d'une Common restee cachee : ses parents sont alors faux
    verifier(o ~= "" and (juste or n == "Cultivated"), quoi .. n .. " trouvee, parents " .. o)
  end
  local pleins, panneaux = 0, 0
  for x = -2, 1 do
    local cadre = S.cadres[x .. ",1,-3"]
    if cadre and cadre.objet and cadre.objet:find("drone_bee") then pleins = pleins + 1 end
    local p = S.bloc(x, 0, -3)
    if p and p.texte and cadre and cadre.objet and p.texte:match("^%a+") == cadre.objet:match("#(%a+)") then panneaux = panneaux + 1 end
  end
  verifier(pleins == #e.vitrine and pleins >= 3 and panneaux == pleins, quoi .. pleins .. " cadres remplis, " .. panneaux .. " panneaux justes")
  verifier(S.dronesPoses == 1, quoi .. "un seul drone a la fois dans l'Apiary")
  verifier((S.ruchesPerdues or 0) == 0, quoi .. "aucune ruche cassee a la pioche")
  verifier(S.tortue.x == 0 and S.tortue.z == 0 and S.tortue.dir == 0, quoi .. "chez elle, face a l'Apiary")
  verifier(not S.perdues and (S.casse or 0) == 0, quoi .. "rien de perdu ni de casse")
end

print("1. essai complet")
do
  math.randomseed(7)
  local S = nouvelle(0.15)
  lancer(S)
  finie(S, "")
  local j = lire(S, "journal")
  verifier(j:find("8 fleurs plantees", 1, true) ~= nil, "8 fleurs")
  verifier(S.bloc(3, 0, 1) and S.bloc(3, 0, 1).name == "chickenchunks:chunk_loader", "Chunk Loader pose")
  verifier(j:find("Drone repris dans le cadre", 1, true) ~= nil, "drone repris dans le cadre puis remis")
  verifier(lire(S, "jalons"):find("Nouvelle espece : Common (parents probables Forest x Meadows", 1, true) ~= nil, "jalon de la nouvelle espece")
  verifier(S.mariages == table_(S, "etat_chercheuse").generation, "chaque mariage compte une fois")
  local n = S.pas
  lancer(S, "carnet")
  verifier(sorties(S):find("Forest x Meadows : ", 1, true) and S.pas == n, "carnet lisible, sans bouger")
end

print("2. plusieurs parties (hasard different) : elle trouve toujours")
do
  local pire = 0
  for g = 1, 12 do
    math.randomseed(100 + g)
    local S = nouvelle(0.15)
    lancer(S)
    local e = table_(S, "etat_chercheuse")
    if not (e and e.phase == "fini") then verifier(false, "partie " .. g .. " : " .. lire(S, "journal"):sub(-300)) end
    pire = math.max(pire, e and e.generation or 0)
  end
  verifier(true, "12 parties, " .. pire .. " generations au pire")
end

print("3. coupures partout")
for _, graine in ipairs({ 1, 2, 3, 4, 5, 6 }) do
  math.randomseed(graine)
  local S = nouvelle(0.1)
  local n, remises, perdue = 0, 0, false
  repeat
    S.limiteActions = S.actions + math.random(60, 250)
    -- coupee en plein quart de tour loin de l'Apiary : Frank la repose
    if perdue then
      remises = remises + 1
      S.tortue.x, S.tortue.y, S.tortue.z = 0, 0, 0
      S.tortue.dir = 0
    end
    S.sortie = {}
    lancer(S, perdue and "maison" or n > 0 and "reprendre" or nil)
    perdue = sorties(S):find("chercheuse maison", 1, true) ~= nil
    n = n + 1
    local e = table_(S, "etat_chercheuse")
  until n > 3000 or e and e.phase == "fini" or lire(S, "journal"):find("Arret")
  finie(S, n .. " coupures, reposee " .. remises .. " fois : ")
  local e = table_(S, "etat_chercheuse")
  verifier(math.abs((S.mariages or 0) - (e and e.generation or 0)) <= 1, "generations comptees juste (" .. (S.mariages or 0) .. " mariages)")
end

print("4. kit incomplet, Scoop refuse")
do
  local S = nouvelle(0.15, "minecraft:item_frame")
  lancer(S)
  verifier(sorties(S):find("4 Item Frame", 1, true) and not table_(S, "etat_chercheuse") and not S.pas, "elle nomme ce qui manque et ne bouge pas")
  S = nouvelle(0.15)
  S.sansMod = true
  lancer(S)
  verifier(sorties(S):find("regne-recettes 1.4.0", 1, true) and not table_(S, "etat_chercheuse"), "Scoop refuse : elle nomme le mod")
end

print("5. la reine ne travaille pas")
do
  local S = nouvelle(0.15)
  S.sterile = true
  S.limiteActions = 6000
  lancer(S)
  verifier(lire(S, "journal"):find("toujours rien apres 3 jours", 1, true) ~= nil, "elle le dit au bout de 3 jours")
end

print("6. lignee eteinte : reserve, puis arret clair, puis une ruche la relance")
do
  math.randomseed(3)
  local S = nouvelle(0)
  S.sansFille = true
  lancer(S)
  verifier(S.mariages == 6 and lire(S, "journal"):find("plus de princesse", 1, true) ~= nil, "6 princesses utilisees, puis elle demande un Hive")
  S.sansFille = false
  abeilles(S, 0.5)
  S.ajouter("forestry:meadows_hive", 1)
  lancer(S, "reprendre")
  local c = table_(S, "carnet")
  verifier(S.mariages > 6 and c.especes.Common ~= nil, "relancee")
end

print("7. perdue en route : `chercheuse maison`")
do
  local S = nouvelle(0.5)
  S.arretSi = function() return S.bloc(0, 0, 1) and S.bloc(0, 0, 1).name == "forestry:apiary" and S.tortue.z == 3 end
  lancer(S)
  local e = table_(S, "etat_chercheuse")
  e.tourne = true
  local f = io.open(S.dossier .. "/etat_chercheuse", "w"); f:write(S.textutils.serialize(e)); f:close()
  lancer(S, "reprendre")
  verifier(sorties(S):find("chercheuse maison", 1, true) ~= nil, "elle demande d'etre reposee")
  S.tortue.x, S.tortue.y, S.tortue.z, S.tortue.dir = 0, 0, 0, 2
  lancer(S, "maison")
  finie(S, "")
end

print("8. arretee par le defaut de la PR 127 (table en double dans l'etat), puis corrigee et reprise")
do
  math.randomseed(11)
  local S = nouvelle(0.15)
  local f = io.open("tortues/chercheuse.lua", "r"); local bon = f:read("a"); f:close()
  local mauvais, n = bon:gsub("genes = genes, origine", "genes = f.genes, origine", 1)
  assert(n == 1)
  local prog = S.dossier .. "/ancienne.lua"
  f = io.open(prog, "w"); f:write(mauvais); f:close()
  local ok, err = sim.lancer(S, prog)
  verifier(not ok and tostring(err):find("repeated entries", 1, true), "l'ancien programme s'arrete comme en jeu")
  local e, mariages = table_(S, "etat_chercheuse"), S.mariages
  local avant = e and e.generation
  verifier(avant and avant == mariages and #e.vitrine >= 1, "etat intact sur le disque, generation " .. tostring(avant))
  lancer(S, "reprendre")
  verifier(S.mariages > mariages and table_(S, "etat_chercheuse").generation == S.mariages, "elle continue le compte, rien de perdu")
  finie(S, "apres reprise : ")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
