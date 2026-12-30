-- Tests de la bucheronne (ferme de chenes) dans le simulateur.
-- Lancer depuis la racine du depot : lua tests/test_bucheronne.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/bucheronne.lua"
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function compte(inv, test)
  local n = 0
  for _, it in pairs(inv or {}) do if test(it.name) then n = n + it.count end end
  return n
end
local function nom(n) return function(x) return x == n end end

local POUSSE = "minecraft:oak_sapling"
local BUCHE = "minecraft:oak_log"
local FEUILLE = "minecraft:oak_leaves"
local CROISSANCE = 1200       -- s de jeu entre la pousse et l'arbre (simulation)

-- Prairie : herbe au sol (y = -1), air au-dessus. Trois emplacements ont
-- un mauvais sol : pierre (8,-14), trou (12,-14), sable (16,-18).
local function prairie(x, y, z)
  if y == -1 and x == 8 and z == -14 then return { name = "minecraft:stone" } end
  if y == -1 and x == 12 and z == -14 then return nil end
  if y == -1 and x == 16 and z == -18 then return { name = "minecraft:sand" } end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y < -1 then return { name = "minecraft:stone" } end
  return nil
end

local function cle(x, y, z) return x .. "," .. y .. "," .. z end

-- Base complete, la bucheronne dans le berceau (0, 0, -4), mal tournee.
local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = 0, monde = opts.monde or prairie })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:charcoal", count = 64 }
  if opts.buches then S.depot.inv[1] = { name = BUCHE, count = opts.buches } end
  S.poser(0, 0, -2, { name = "computercraft:computer_normal" })
  S.poser(0, 0, -3, { name = "computercraft:disk_drive", inv = { [1] = { name = "computercraft:disk", count = 1 } }, taille = 1 })
  S.t.x, S.t.y, S.t.z, S.t.dir = 0, 0, -4, 2
  S.t.droite = "minecraft:diamond_pickaxe"
  S.ajouter("minecraft:charcoal", 16)
  if opts.pousses ~= 0 then S.ajouter(POUSSE, opts.pousses or 8) end
  S.nees, S.feuilles, S.arbres = {}, 0, 0
  -- croissance : une pousse devient un chene (5 buches, cime de feuilles)
  S.surTemps = function(dt)
    for k, b in pairs(S.blocs) do
      if b and b.name == POUSSE then
        S.nees[k] = (S.nees[k] or S.temps)
        local x0, y0, z0 = k:match("(-?%d+),(-?%d+),(-?%d+)")
        x0, y0, z0 = tonumber(x0), tonumber(y0), tonumber(z0)
        local libre = true
        if opts.exigeColonne then
          -- comme le jeu : 3 x 3 libre de y+1 a y+7 (air ou feuilles), colonne libre au-dessus
          local function vide(x, y, z)
            local b = S.bloc(x, y, z)
            return b == nil or b.name == FEUILLE
          end
          for h = 1, 7 do
            for dx = -1, 1 do for dz = -1, 1 do
              if not vide(x0 + dx, y0 + h, z0 + dz) then libre = false end
            end end
          end
          if opts.gros and opts.gros[k] then
            for h = 8, 14 do if not vide(x0, y0 + h, z0) then libre = false end end
          end
        end
        if libre and S.temps - S.nees[k] >= CROISSANCE then
          local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
          x, y, z = tonumber(x), tonumber(y), tonumber(z)
          S.nees[k] = nil
          S.poser(x, y, z, nil)
          S.arbres = S.arbres + 1
          for h = 0, 4 do S.poser(x, y + h, z, { name = BUCHE }) end
          if opts.limbes then
            -- gros chene : branches en diagonale (face, arete et coin), entourees de feuilles
            for _, l in ipairs(opts.limbes) do
              for dx = -1, 1 do for dy = -1, 1 do for dz = -1, 1 do
                if not S.bloc(x + l[1] + dx, y + l[2] + dy, z + l[3] + dz) then
                  S.poser(x + l[1] + dx, y + l[2] + dy, z + l[3] + dz, { name = FEUILLE, rien = true })
                end
              end end end
            end
            for _, l in ipairs(opts.limbes) do S.poser(x + l[1], y + l[2], z + l[3], { name = BUCHE }) end
          end
          for h = 2, 5 do
            local r = h <= 3 and 2 or 1
            for dx = -r, r do for dz = -r, r do
              if not (dx == 0 and dz == 0 and h <= 4) and not S.bloc(x + dx, y + h, z + dz) then
                S.poser(x + dx, y + h, z + dz, { name = FEUILLE, rien = true })
              end
            end end
          end
        end
      end
    end
    if S.fin and S.temps >= S.fin then error("FIN_TEST", 0) end
  end
  S.creuse = function(x, y, z, b)
    if b.name == FEUILLE then
      S.feuilles = S.feuilles + 1
      if S.feuilles % 12 == 0 then S.ajouter(POUSSE, 1) end
    end
  end
  return S
end

local function lancer(S, ...)
  local ok, err = sim.lancer(S, PROG, ...)
  return ok or err == "FIN_TEST", err
end

local function intacte(S, quoi)
  verifier(not S.casse, quoi .. "aucun coffre, four ou poubelle casse")
  verifier(S.bloc(0, 0, -3) and S.bloc(0, 0, -3).name == "computercraft:disk_drive", quoi .. "lecteur intact")
  verifier(S.bloc(0, 0, -2) and S.bloc(0, 0, -2).name == "computercraft:computer_normal", quoi .. "central intact")
  verifier(S.bloc(1, 0, 0) and S.bloc(1, 0, 0).name == "minecraft:chest", quoi .. "coffre a cuire intact")
  verifier(S.bloc(0, 1, 0) and S.bloc(0, 1, 0).name == "minecraft:chest", quoi .. "coffre du haut intact")
end

local function arbresDebout(S)
  local n = 0
  for x = 8, 20, 4 do for z = -10, -18, -4 do
    local b = S.bloc(x, 0, z)
    if b and (b.name == POUSSE or b.name == BUCHE) then n = n + 1 end
  end end
  return n
end

print("1. premier demarrage dans le berceau, 12 h de jeu")
do
  local S = base()
  S.fin = 12 * 3600
  local chezLesPerles = 0
  S.surveiller = function(T)
    if T.x >= 0 and T.x <= 2 and T.z >= -13 and T.z <= -5 then chezLesPerles = chezLesPerles + 1 end
  end
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(chezLesPerles == 0, "jamais au-dessus de la ferme des perles (x 0..2, z -5..-12) : " .. chezLesPerles)
  intacte(S, "")
  local buches = compte(S.depot.inv, nom(BUCHE))
  verifier(S.arbres >= 8, ("pousses devenues arbres : %d"):format(S.arbres))
  verifier(buches >= 20, ("buches au depot : %d"):format(buches))
  verifier(arbresDebout(S) >= 8, ("les 8 emplacements gardent pousse ou arbre : %d"):format(arbresDebout(S)))
  for _, p in ipairs({ { 8, -14 }, { 12, -14 }, { 16, -18 } }) do
    local b = S.bloc(p[1], -1, p[2])
    verifier(b and b.name == "minecraft:dirt", ("sol refait en terre en %d,%d"):format(p[1], p[2]))
    local a = S.bloc(p[1], 0, p[2])
    verifier(a and (a.name == POUSSE or a.name == BUCHE), ("arbre ou pousse en %d,%d"):format(p[1], p[2]))
  end
  verifier(S.t.fuel > 0, "carburant restant : " .. S.t.fuel)
  verifier(compte(S.depot.inv, nom(POUSSE)) >= 0 and compte(S.t.inv, nom(POUSSE)) <= 16 + 64, "pousses sur elle bornees")
  verifier(S.t.x == 2 and S.t.y == 0 and S.t.z == -4 or S.mode, "garee au parking ou en tournee : " .. S.t.x .. "," .. S.t.y .. "," .. S.t.z)
  verifier(compte(S.depot.inv, function(n) return n:find("dirt") end) == 0, "pas de terre au depot")
  verifier(compte(S.t.inv, nom("minecraft:dirt")) <= 8, "stock de terre borne : " .. compte(S.t.inv, nom("minecraft:dirt")))
  local feuillesRestantes = 0
  for _, b in pairs(S.blocs) do if b and b.name == FEUILLE then feuillesRestantes = feuillesRestantes + 1 end end
  verifier(S.feuilles > 0, ("feuilles cassees : %d (restantes %d)"):format(S.feuilles, feuillesRestantes))
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("coupe") ~= nil, "annonce ses coupes")
  if echecs > 0 then for i = math.max(1, #S.sortie - 25), #S.sortie do print("     > " .. S.sortie[i]) end end
end

print("2. depot plein de buches : elle ne coupe pas")
do
  local S = base({ buches = 250 })
  S.fin = 12 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  intacte(S, "")
  verifier(compte(S.depot.inv, nom(BUCHE)) == 250, "aucune buche ajoutee : " .. compte(S.depot.inv, nom(BUCHE)))
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("plafond 192") ~= nil, "annonce le plafond")
  local n = #S.sortie
  sim.lancer(S, PROG, "etat")
  local etat = table.concat(S.sortie, "\n", n + 1)
  verifier(etat:find("je ne coupe pas") ~= nil, "etat : explique qu'elle ne coupe pas")
  verifier(arbresDebout(S) >= 8, "les arbres adultes restent debout")
end

print("3. sans pousse : n'y va pas, ne plante rien")
do
  local S = base({ pousses = 0 })
  S.fin = 3 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(arbresDebout(S) == 0, "rien de plante")
  intacte(S, "")
end

print("4. carburant : va au coffre du haut")
do
  local S = base()
  S.t.fuel = 0
  S.carbu.inv[1].count = 512
  S.fin = 60 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(compte(S.carbu.inv, nom("minecraft:charcoal")) < 512, "a pris du charbon au coffre du haut")
  verifier(S.t.fuel > 0, "jamais en panne : " .. S.t.fuel)
  intacte(S, "")
end

print("5. bucheronne etat")
do
  local S = base()
  S.fin = 4 * 3600
  lancer(S)
  local n = #S.sortie
  local ok, err = sim.lancer(S, PROG, "etat")
  verifier(ok, "sans erreur " .. tostring(err))
  verifier((S.sortie[n + 1] or ""):find("Bois") ~= nil, "resume : " .. tostring(S.sortie[n + 1]))
end

print("7. un coffre occupe (1, 0, -1) : elle depose dedans, fait le plein, jette la terre en trop")
do
  local S = base()
  local cote = S.coffre(1, 0, -1)
  S.t.fuel = 0
  S.ajouter("minecraft:dirt", 28)
  S.fin = 12 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(compte(cote.inv, nom(BUCHE)) >= 20, "buches dans le coffre voisin : " .. compte(cote.inv, nom(BUCHE)))
  verifier(compte(S.t.inv, nom("minecraft:dirt")) <= 8, "terre bornee a 8 : " .. compte(S.t.inv, nom("minecraft:dirt")))
  verifier(compte(S.carbu.inv, nom("minecraft:charcoal")) < 64, "a pris du charbon au coffre du haut")
  verifier(S.t.fuel > 0, "jamais en panne : " .. S.t.fuel)
  verifier(S.bloc(1, 0, -1) and S.bloc(1, 0, -1).name == "minecraft:chest", "coffre voisin intact")
  verifier(not S.casse, "aucun coffre casse")
end

print("8. cycle jour/nuit coupe (temps de jeu fige) : elle coupe quand meme")
do
  local S = base()
  S.jeuFige = true
  S.fin = 12 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(compte(S.depot.inv, nom(BUCHE)) >= 20, "buches au depot : " .. compte(S.depot.inv, nom(BUCHE)))
  local n = #S.sortie
  sim.lancer(S, PROG, "etat")
  verifier(table.concat(S.sortie, "\n", n + 1):find("plante il y a 0 min") == nil, "l'age des plants avance")
end

print("9. 12 emplacements plantes : tous les arbres murs sont coupes a chaque tournee")
do
  local S = base({ pousses = 12 })
  S.fin = 30 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  local vus, coupes = {}, 0
  for _, l in ipairs(S.sortie) do
    local c = l:match("Arbre (%-?%d+,%-?%d+) coupe")
    if c then vus[c] = (vus[c] or 0) + 1; coupes = coupes + 1 end
  end
  local distincts = 0
  for _ in pairs(vus) do distincts = distincts + 1 end
  verifier(coupes >= 12, "au moins 12 coupes : " .. coupes)
  verifier(distincts == 12, "les 12 emplacements ont ete coupes : " .. distincts)
  local max, min = 0, 1e9
  for _, n in pairs(vus) do max = math.max(max, n); min = math.min(min, n) end
  verifier(max - min <= 2, ("coupes reparties (de %d a %d par arbre)"):format(min, max))
  local tourMax = 0
  for _, l in ipairs(S.sortie) do
    local n = l:match("Tournee : %d+ emplacement%(s%) regarde%(s%), (%d+) arbre")
    if n then tourMax = math.max(tourMax, tonumber(n)) end
  end
  verifier(tourMax > 4, "une tournee coupe tous les arbres murs (plus de 4) : " .. tourMax)
end

print("10. berceau emmure de terre, de tronc et de feuilles : elle se degage sans rien abimer")
do
  local S = base()
  S.poser(1, 0, -4, { name = "minecraft:dirt" })
  S.poser(2, 0, -4, { name = BUCHE })
  S.poser(1, 1, -4, { name = FEUILLE, rien = true })
  S.poser(-1, 0, -4, { name = "minecraft:dirt" })
  S.poser(0, 0, -5, { name = "minecraft:dirt" })      -- ferme des perles : interdit
  S.fin = 12 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(table.concat(S.sortie, "\n"):find("bloc interdit en 1,0,-4", 1, true) == nil, "pas de « bloc interdit » en 1,0,-4")
  verifier(compte(S.depot.inv, nom(BUCHE)) >= 20, "buches au depot : " .. compte(S.depot.inv, nom(BUCHE)))
  verifier(S.bloc(0, 0, -5) and S.bloc(0, 0, -5).name == "minecraft:dirt", "la ferme des perles reste intouchee")
  intacte(S, "")
end

print("11. journal sur disque (radio.lua) : lignes datees, bornees, `bucheronne journal`")
do
  local S = base()
  os.execute(("cp tortues/radio.lua %s/radio.lua"):format(S.dossier))
  S.fin = 4 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  local f = io.open(S.dossier .. "/journal", "r")
  local texte = f and f:read("a") or ""
  if f then f:close() end
  verifier(texte:find("Depart du berceau", 1, true) ~= nil, "le depart est dans le journal")
  verifier(texte:find("%d%d/%d%d %d%d:%d%d:%d%d j%d+ %[") ~= nil, "lignes datees")
  local n = #S.sortie
  sim.lancer(S, PROG, "journal", "3")
  local affiche = table.concat(S.sortie, "\n", n + 1)
  local lignes = 0
  for _ in affiche:gmatch("[^\n]+") do lignes = lignes + 1 end
  verifier(lignes == 3, "journal 3 affiche 3 lignes (" .. lignes .. ")")
  -- borne : un journal deja enorme est mis de cote (.old), pas agrandi sans fin
  local g = io.open(S.dossier .. "/journal", "w"); g:write(("x"):rep(30000)); g:close()
  S.fin = S.temps + 3600
  lancer(S)
  local o = io.open(S.dossier .. "/journal.old", "r")
  verifier(o ~= nil, "journal trop gros mis de cote en journal.old")
  if o then o:close() end
end

print("12. signe de vie regulier pendant l'attente (central : muette apres 15 min)")
do
  local S = base()
  os.execute(("cp tortues/radio.lua %s/radio.lua"):format(S.dossier))
  S.ajouter("computercraft:wireless_modem_normal", 1)
  S.fin = 6 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  local ecart, dernier, n = 0, nil, 0
  for _, r in ipairs(S.radio or {}) do
    n = n + 1
    if dernier then ecart = math.max(ecart, r.t - dernier) end
    dernier = r.t
  end
  verifier(n > 100, "messages envoyes : " .. n)
  verifier(ecart <= 300, "jamais plus de 5 min de silence (muette a 15 min) (ecart max " .. math.floor(ecart) .. " s)")
  local f = io.open(S.dossier .. "/journal", "r")
  local texte = f and f:read("a") or ""
  if f then f:close() end
  local lignes = 0
  for _ in texte:gmatch("[^\n]+") do lignes = lignes + 1 end
  verifier(lignes < 200, "le journal ne se remplit pas (" .. lignes .. " lignes)")
end

print("13. colline : de la terre sur et autour des pousses (y 1 et 2), un gros chene sous un plafond a y = 9")
do
  local TX, TZ = { 8, 12, 16, 20 }, { -10, -14, -18 }
  local function colline(x, y, z)
    if y == 1 or y == 2 then
      for _, tx in ipairs(TX) do for _, tz in ipairs(TZ) do
        if math.abs(x - tx) <= 1 and math.abs(z - tz) <= 1 then return { name = "minecraft:dirt" } end
      end end
    end
    if y == 9 and x == 12 and z == -14 then return { name = "minecraft:dirt" } end
    return prairie(x, y, z)
  end
  local S = base({ monde = colline, exigeColonne = true, gros = { ["12,0,-14"] = true } })
  -- une pousse deja plantee sous la terre, comme dans la capture de Frank
  S.poser(8, 0, -18, { name = POUSSE })
  S.fin = 36 * 3600
  local perles = 0
  S.surveiller = function(T)
    if T.x >= 0 and T.x <= 2 and T.z >= -13 and T.z <= -5 then perles = perles + 1 end
  end
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  intacte(S, "")
  verifier(perles == 0, "jamais sur la ferme des perles : " .. perles)
  local tout = table.concat(S.sortie, "\n")
  local degages = 0
  for _ in tout:gmatch("Place degagee autour de") do degages = degages + 1 end
  verifier(degages >= 11, "places degagees : " .. degages)
  verifier(S.arbres >= 12, ("arbres nes malgre la colline : %d"):format(S.arbres))
  verifier(S.bloc(8, 0, -18) == nil or S.bloc(8, 0, -18).name ~= "minecraft:dirt", "la pousse sous la terre est libre")
  verifier(S.t.fuel > 0, "carburant restant : " .. S.t.fuel)
  if echecs > 0 then for i = math.max(1, #S.sortie - 25), #S.sortie do print("     > " .. S.sortie[i]) end end
end

print("14. peu de carburant, coffre du haut vide : jamais en panne seche, se depanne avec ses buches")
do
  local S = base()
  S.carbu.inv[1] = nil
  S.t.inv = {}
  S.ajouter(POUSSE, 8)
  S.t.fuel = 120
  local mini = math.huge
  S.surveiller = function(T) if T.fuel < mini then mini = T.fuel end end
  S.fin = 24 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(mini >= 1, "carburant minimal : " .. tostring(mini))
  verifier(not S.casse, "rien de casse")
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("coupe") ~= nil or tout:find("faute de carburant") ~= nil, "elle coupe ou dit qu'elle manque de carburant")
  if echecs > 0 then for i = math.max(1, #S.sortie - 15), #S.sortie do print("     > " .. S.sortie[i]) end end
end

print("15. depense : une coupe sans balayage coute bien moins qu'avant")
do
  local S = base({ pousses = 12 })
  S.fin = 12 * 3600
  lancer(S)
  local n, somme = 0, 0
  for _, l in ipairs(S.sortie) do
    local g, f = l:match("coupe : (%d+) buche%(s%), (%d+) carburant")
    if g and not l:find("balayees") then n = n + 1; somme = somme + tonumber(f) end
  end
  verifier(n >= 4, "coupes sobres : " .. n)
  if n > 0 then verifier(somme / n <= 80, ("depense moyenne d'une coupe sobre : %.0f"):format(somme / n)) end
end

print("16. coffre du haut en petites piles : elle les reprend jusqu'a la cible (900)")
do
  local S = base()
  S.t.inv = {}
  S.ajouter(POUSSE, 8)
  S.t.fuel = 100
  S.carbu.inv = {}
  for i = 1, 10 do S.carbu.inv[i] = { name = "minecraft:charcoal", count = 2 } end
  S.fin = 20 * 60
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  local plein = tonumber(table.concat(S.sortie, "\n"):match("Carburant : (%d+)") or 0)
  verifier(plein >= 800, "carburant apres le plein : " .. plein)
end

print("16b. 8 blocs de terre en tete du coffre du haut (et de la terre sur elle) : elle les emporte et prend le charbon")
do
  local S = base()
  S.t.inv = {}
  S.ajouter("minecraft:dirt", 8)          -- case 1 : la terre qu'elle garde
  S.ajouter(POUSSE, 8)
  S.t.fuel = 100
  S.carbu.inv = { [1] = { name = "minecraft:dirt", count = 8 },
    [2] = { name = "minecraft:charcoal", count = 34 }, [3] = { name = "minecraft:charcoal", count = 13 },
    [4] = { name = "minecraft:charcoal", count = 33 } }
  S.fin = 20 * 60
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  local plein = tonumber(table.concat(S.sortie, "\n"):match("Carburant : (%d+)") or 0)
  verifier(plein >= 800, "carburant apres le plein : " .. plein)
  verifier(compte(S.carbu.inv, nom("minecraft:dirt")) == 0, "aucune terre remise au coffre du haut : " .. compte(S.carbu.inv, nom("minecraft:dirt")))
  verifier(compte(S.carbu.inv, function(n) return n:find("charcoal") end) > 0, "du charbon reste au coffre")
end

print("20. pommes et graines de ble : jamais dans le depot, graines Ender Tendril gardees")
do
  local S = base({ buches = 10 })
  S.ajouter("minecraft:apple", 12)
  S.ajouter("minecraft:wheat_seeds", 20)
  S.ajouter("endertendril:ender_tendril_seed", 4)
  for i = 1, 6 do S.ajouter("minecraft:dirt", 64) end   -- inventaire presque plein
  S.fin = 60 * 60
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(compte(S.depot.inv, nom("minecraft:apple")) == 0, "aucune pomme au depot")
  verifier(compte(S.depot.inv, nom("minecraft:wheat_seeds")) == 0, "aucune graine de ble au depot")
  verifier(compte(S.carbu.inv, nom("minecraft:apple")) + compte(S.carbu.inv, nom("minecraft:wheat_seeds")) == 0, "rien au coffre du haut")
  local tendril = compte(S.t.inv, nom("endertendril:ender_tendril_seed")) + compte(S.depot.inv, nom("endertendril:ender_tendril_seed"))
  verifier(tendril == 4, "graines Ender Tendril conservees : " .. tendril)
end

print("21. pousses tombees des feuilles : ramassees au sol en vol, sans balayer")
do
  local S = base({ pousses = 8 })
  S.sol = {}
  for _, x in ipairs({ 8, 12, 16, 20 }) do for _, z in ipairs({ -10, -14, -18 }) do
    S.sol[cle(x + 2, 0, z + 1)] = { { name = POUSSE, count = 2 } }
    S.sol[cle(x - 1, 0, z - 2)] = { { name = "minecraft:apple", count = 1 } }
  end end
  S.fin = 6 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("Pousses ramassees", 1, true) ~= nil, "annonce le ramassage au sol")
  local restes = 0
  for _, l in pairs(S.sol) do for _, it in ipairs(l) do if it.name == POUSSE then restes = restes + it.count end end end
  verifier(restes < 24, "des pousses ont ete ramassees : il en reste " .. restes .. " sur 24")
  verifier(S.t.fuel > 0, "carburant restant " .. S.t.fuel)
end

print("21b. depot pauvre en pousses : elle en ramasse bien plus que si le depot est fourni")
local passages = {}
for _, auDepot in ipairs({ 0, 64 }) do
  local S = base({ pousses = 30 })
  if auDepot > 0 then S.depot.inv[20] = { name = POUSSE, count = auDepot } end
  S.sol = {}
  for _, x in ipairs({ 8, 12, 16, 20 }) do for _, z in ipairs({ -10, -14, -18 }) do
    S.sol[cle(x + 2, 0, z + 1)] = { { name = POUSSE, count = 4 } }
  end end
  S.fin = 6 * 3600
  local ok, err = lancer(S)
  passages[auDepot] = select(2, table.concat(S.sortie, "\n"):gsub("Pousses ramassees", ""))
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(S.t.fuel > 0, "carburant restant " .. S.t.fuel)
end
verifier(passages[0] > 2 * passages[64], ("ramassages : %d (depot vide), %d (64 au depot)"):format(passages[0], passages[64]))

print("21b2. bois en terrasses, plus haut que la base : les pousses sont ramassees sur le relief")
do
  local HAUT = function(x, z) return x >= 5 and z <= -8 and (x >= 15 and 2 or 1) or 0 end
  local S = base({ pousses = 6, monde = function(x, y, z)
    local h = HAUT(x, z)
    if y == h - 1 then return { name = "minecraft:grass_block" } end
    if y < h - 1 and y >= -3 then return { name = "minecraft:dirt" } end
    if y < -3 then return { name = "minecraft:stone" } end
  end })
  S.carbu.inv[1].count = 512
  S.sol = {}
  local n = 0
  for _, x in ipairs({ 8, 12, 16, 20 }) do for _, z in ipairs({ -10, -14, -18 }) do
    -- (x + 2, z - 1) : terrasse intacte ; (x, z + 1) : couloir, creuse a y = 0
    S.sol[cle(x + 2, HAUT(x, z), z - 1)] = { { name = POUSSE, count = 2 } }
    S.sol[cle(x, 0, z + 1)] = { { name = POUSSE, count = 1 } }
    n = n + 3
  end end
  S.fin = 6 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  intacte(S, "")
  local restes = 0
  for _, l in pairs(S.sol) do for _, it in ipairs(l) do if it.name == POUSSE then restes = restes + it.count end end end
  verifier(restes <= n / 4, ("pousses laissees au sol : %d / %d"):format(restes, n))
  verifier(arbresDebout(S) >= 10, "le bois reste plante : " .. arbresDebout(S))
  verifier(S.t.fuel > 0, "carburant restant " .. S.t.fuel)
end

print("21c. Shears au depot : elle cueille des feuilles en coupant, sans carburant en plus, et s'arrete a 64")
local SHEARS, MODEM = "minecraft:shears", "computercraft:wireless_modem_normal"
local function feuillage(S)
  return compte(S.depot.inv, nom(FEUILLE)) + compte(S.t.inv, nom(FEUILLE))
end
local function cueillette(opts)
  local S = base({ pousses = 30 })
  S.t.gauche, S.t.droite = MODEM, "minecraft:diamond_pickaxe"
  if opts.inverse then S.t.gauche, S.t.droite = S.t.droite, S.t.gauche end
  S.sansMod = opts.sansMod
  S.depot.inv[1] = { name = "minecraft:coal", count = 5 }
  if opts.controleur then
    S.bloc(0, 0, -1).name = "functionalstorage:storage_controller"
    S.tampon.inv[1] = { name = "minecraft:sand", count = 3 }
  end
  if not opts.sans then S.depot.inv[7] = { name = SHEARS, count = 1 } end
  S.fin = opts.fin or 5 * 3600
  return S
end
local depenses = {}
for _, cas in ipairs({ { nom = "sans Shears", sans = true }, { nom = "coffre" }, { nom = "coffre, modem a droite", inverse = true },
    { nom = "Controller", controleur = true }, { nom = "Controller, modem a droite", controleur = true, inverse = true } }) do
  local S = cueillette(cas)
  local ok, err = lancer(S)
  local tout = table.concat(S.sortie, "\n")
  verifier(ok, cas.nom .. " : tourne sans erreur " .. tostring(err))
  local n = feuillage(S)
  depenses[cas.nom] = S.pas
  if cas.sans then verifier(n == 0, "aucune feuille")
  else
    verifier(n >= 64 and n <= 64 + 30, cas.nom .. " : " .. n .. " feuilles")
    verifier(compte(S.t.inv, nom(SHEARS)) == 1 and compte(S.depot.inv, nom(SHEARS)) == 0, "elle garde les Shears")
    local dites = 0
    for k in tout:gmatch("Feuilles : (%d+) cueillie") do dites = dites + tonumber(k) end
    verifier(dites == n, ("feuilles dites au journal : %d sur %d"):format(dites, n))
    verifier(tout:find("Feuilles : %d+ deposee") ~= nil, "le depot des feuilles aussi")
    local g, d = S.t.gauche, S.t.droite
    verifier((cas.inverse and d or g) == MODEM, "modem remis a sa place")
    verifier((cas.inverse and g or d) == "minecraft:diamond_pickaxe", "pioche intacte")
  end
  if cas.controleur then verifier(compte(S.tampon.inv, nom("minecraft:sand")) == 3 and compte(S.tampon.inv, nom(SHEARS)) == 0, "coffre a cuire comme avant") end
  verifier(compte(S.depot.inv, nom(BUCHE)) > 0 and arbresDebout(S) >= 10, "elle coupe et replante toujours")
  intacte(S, "")
end
verifier(depenses["coffre"] <= depenses["sans Shears"], ("deplacements : %d avec, %d sans"):format(depenses["coffre"], depenses["sans Shears"]))

print("21g. plus aucune pousse sur elle : elle en reprend au depot (coffre ou Controller)")
for _, controleur in ipairs({ false, true }) do
  local quoi = controleur and "Controller : " or "coffre : "
  local S = base({ pousses = 0 })
  S.depot.inv[1] = { name = "minecraft:coal", count = 5 }
  S.depot.inv[7] = { name = POUSSE, count = 40 }
  if controleur then
    S.bloc(0, 0, -1).name = "functionalstorage:storage_controller"
    S.tampon.inv[1] = { name = "minecraft:sand", count = 3 }
  end
  S.fin = 3600
  local ok, err = lancer(S)
  local tout = table.concat(S.sortie, "\n")
  verifier(ok, quoi .. "tourne sans erreur " .. tostring(err))
  verifier(tout:find("16 pousse%(s%) reprise%(s%) au depot") ~= nil, quoi .. "16 pousses reprises")
  verifier(arbresDebout(S) >= 10, quoi .. "elle plante (" .. arbresDebout(S) .. ")")
  if controleur then verifier(compte(S.tampon.inv, nom("minecraft:sand")) == 3 and compte(S.tampon.inv, nom(POUSSE)) == 0,
    quoi .. "coffre a cuire comme avant") end
  intacte(S, quoi)
end

print("21g2. nee sans modem : elle prend celui du depot et le garde")
do
  local S = base({ pousses = 16 })
  local M = "computercraft:wireless_modem_normal"
  if S.t.gauche == M then S.t.gauche = nil end
  if S.t.droite == M then S.t.droite = nil end
  os.execute(("cp tortues/radio.lua %s/"):format(S.dossier))
  S.depot.inv[5] = { name = M, count = 1 }
  S.fin = 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(S.t.gauche == M or S.t.droite == M, "modem equipe")
  verifier(table.concat(S.sortie, "\n"):find("Modem pris", 1, true) ~= nil and compte(S.depot.inv, nom(M)) == 0, "pris au depot")
end

print("21h. Crook en poche et a court de pousses : les feuilles sont cassees au Crook")
do
  local resultats = {}
  for _, crook in ipairs({ false, true }) do
    local S = base({ pousses = 6 })
    S.t.gauche, S.t.droite = "computercraft:wireless_modem_normal", "minecraft:diamond_pickaxe"
    S.depot.inv[1] = { name = "minecraft:coal", count = 5 }
    if crook then S.ajouter("exdeorum:crook", 1) end
    local f = assert(io.open(S.dossier .. "/vers", "w")); f:write("{ livres = 8 }"); f:close()
    S.fin = 4 * 3600
    local ok, err = lancer(S)
    local quoi = crook and "avec Crook : " or "sans : "
    verifier(ok, quoi .. "tourne sans erreur " .. tostring(err))
    resultats[crook] = { pousses = compte(S.depot.inv, nom(POUSSE)) + compte(S.t.inv, nom(POUSSE)), crook = S.cassees or 0 }
    if crook then
      local total = compte(S.t.inv, nom("exdeorum:crook")) + (S.t.gauche == "exdeorum:crook" and 1 or 0)
      verifier(total == 1, quoi .. "le Crook n'est pas perdu")
      verifier(S.t.gauche == "computercraft:wireless_modem_normal" or S.t.droite == "computercraft:wireless_modem_normal",
        quoi .. "modem remis")
    end
    intacte(S, quoi)
  end
  verifier(resultats[true].crook > 20, "feuilles cassees au Crook (" .. resultats[true].crook .. ")")
  verifier(resultats[true].pousses > resultats[false].pousses,
    ("plus de pousses : %d contre %d"):format(resultats[true].pousses, resultats[false].pousses))
end

print("21f. Crook au depot : un chene a part, un Silkworm, 8 String, puis elle s'arrete")
do
  local CROOK, FIL = "exdeorum:crook", "minecraft:string"
  for _, coupe in ipairs({ false, true }) do
    local S = base({ pousses = 30 })
    S.t.gauche, S.t.droite = MODEM, "minecraft:diamond_pickaxe"
    S.depot.inv[1] = { name = "minecraft:coal", count = 5 }
    S.depot.inv[7] = { name = CROOK, count = 1 }
    S.fin = 8 * 3600
    local ok, err
    if coupe then
      for _ = 1, 400 do
        S.limiteActions = S.actions + 997
        ok, err = lancer(S)
        if S.temps >= S.fin then break end
        ok = true
      end
      S.limiteActions = nil
    else ok, err = lancer(S) end
    local quoi = coupe and "avec coupures : " or ""
    verifier(ok, quoi .. "tourne sans erreur " .. tostring(err))
    local n = compte(S.depot.inv, nom(FIL)) + compte(S.t.inv, nom(FIL))
    verifier(n >= 8, quoi .. n .. " String")
    verifier((S.vers or 0) >= 1, quoi .. "un Silkworm pose")
    local total = compte(S.depot.inv, nom(CROOK)) + compte(S.t.inv, nom(CROOK))
      + (S.t.gauche == CROOK and 1 or 0) + (S.t.droite == CROOK and 1 or 0)
    verifier(total == 1, quoi .. "le Crook n'est pas perdu")
    verifier((S.t.gauche == MODEM or S.t.droite == MODEM) and (S.t.gauche == "minecraft:diamond_pickaxe"
      or S.t.droite == "minecraft:diamond_pickaxe"), quoi .. "pioche et modem en place")
    verifier(compte(S.depot.inv, nom(BUCHE)) > 0 and arbresDebout(S) >= 10, quoi .. "le bois continue")
    intacte(S, quoi)
    if n < 8 then
      for i = 1, 60 do print(S.sortie[i]) end
    end
  end
end

print("21d. mod trop ancien : Shears rendues au depot, tout continue comme avant")
do
  local S = cueillette({ sansMod = "tout" })
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(compte(S.depot.inv, nom(SHEARS)) == 1 and feuillage(S) == 0, "Shears au depot, pas de feuilles")
  verifier(S.t.gauche == MODEM, "modem en place")
  local _, n = table.concat(S.sortie, "\n"):gsub("Shears refusees", "")
  verifier(n == 1, "dit une seule fois : " .. n)
end

print("21e. coupures pendant la cueillette : modem et Shears jamais perdus")
do
  math.randomseed(21)
  local mauvais, coupes = 0, 0
  for essai = 1, 20 do
    local S = cueillette({ controleur = essai % 2 == 0, inverse = essai % 3 == 0 })
    S.limiteActions = math.random(200, 900)
    local ok, err = sim.lancer(S, PROG)
    while not ok and err == "REDEMARRAGE_SIMULE" do
      coupes = coupes + 1
      S.limiteActions = coupes % 40 ~= 0 and S.actions + math.random(200, 900) or nil
      ok, err = sim.lancer(S, PROG)
    end
    local function total(n)
      return compte(S.t.inv, nom(n)) + compte(S.depot.inv, nom(n)) + compte(S.tampon.inv, nom(n))
        + (S.t.gauche == n and 1 or 0) + (S.t.droite == n and 1 or 0)
    end
    if not (err == "FIN_TEST" and total(SHEARS) == 1 and total(MODEM) == 1 and feuillage(S) > 0 and not S.casse) then
      mauvais = mauvais + 1
      print("     essai " .. essai, err, total(SHEARS), total(MODEM), feuillage(S))
    end
  end
  verifier(mauvais == 0, ("20 essais, %d coupures"):format(coupes))
end

print("17. entre 'a sec' et 'depannage' (84), sans charbon ni buche : tournee de depannage, pas de blocage")
do
  local S = base()
  S.carbu.inv = {}
  S.t.inv = {}
  S.ajouter(POUSSE, 8)
  S.t.fuel = 84
  for x = 8, 20, 4 do for z = -10, -18, -4 do
    for h = 0, 4 do S.poser(x, h, z, { name = BUCHE }) end
  end end
  local mini = math.huge
  S.surveiller = function(T) if T.fuel < mini then mini = T.fuel end end
  S.fin = 3 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("tournee de depannage", 1, true) ~= nil, "annonce la tournee de depannage")
  verifier(tout:find("coupe :", 1, true) ~= nil, "coupe au moins un arbre")
  verifier(tout:find("Depannage :", 1, true) ~= nil, "brule des buches de sa recolte")
  verifier(tout:find("Depot illisible", 1, true) == nil, "pas de faux « depot illisible »")
  verifier(mini >= 1, "jamais en panne seche : " .. tostring(mini))
  verifier(compte(S.depot.inv, nom(BUCHE)) > 0, "des buches au depot ensuite : " .. compte(S.depot.inv, nom(BUCHE)))
  intacte(S, "")
  if echecs > 0 then for i = 1, math.min(25, #S.sortie) do print("     > " .. S.sortie[i]) end end
end

print("18. gros chenes a branches en diagonale : elle les suit, rien ne reste en l'air")
do
  local LIMBES = { { 1, 5, 0 }, { 2, 6, 1 }, { 3, 6, 1 }, { 3, 7, 2 }, { 1, 5, 1 }, { -1, 5, 0 }, { -2, 6, -1 } }
  local S = base({ pousses = 12, limbes = LIMBES })
  S.fin = 2 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  intacte(S, "")
  local restes = 0
  for x = 8, 20, 4 do for z = -10, -18, -4 do
    local tronc = S.bloc(x, 0, z)
    if not (tronc and tronc.name == BUCHE) then          -- site coupe (pas un arbre en cours de pousse)
      for _, l in ipairs(LIMBES) do
        local b = S.bloc(x + l[1], l[2], z + l[3])
        if b and b.name == BUCHE then restes = restes + 1 end
      end
    end
  end end
  verifier(restes == 0, "buches de branches restees en l'air : " .. restes)
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("Branches suivies", 1, true) ~= nil, "annonce les branches suivies")
  local n, somme = 0, 0
  for g, f in tout:gmatch("coupe : (%d+) buche%(s%), (%d+) carburant") do n = n + 1; somme = somme + tonumber(f) end
  verifier(n >= 8, "arbres coupes : " .. n)
  if n > 0 then
    local moy = somme / n
    verifier(moy <= 160, ("carburant moyen par gros chene : %.0f"):format(moy))
  end
  verifier(S.t.fuel > 0, "carburant restant " .. S.t.fuel)
  if echecs > 0 then for i = math.max(1, #S.sortie - 25), #S.sortie do print("     > " .. S.sortie[i]) end end
end

print("19. branches laissees par d'anciennes coupes : ratissage unique par emplacement")
do
  local LIMBES = { { 1, 5, 0 }, { 2, 6, 1 }, { 3, 6, 1 }, { 3, 7, 2 }, { -1, 6, 0 }, { -2, 7, -1 } }
  local S = base({ pousses = 4 })
  S.carbu.inv[1].count = 512
  local fiche = { "{ coupes = 5, buches = 30, arbres = {" }
  for x = 8, 20, 4 do for z = -10, -18, -4 do
    S.poser(x, 0, z, { name = POUSSE })
    for _, l in ipairs(LIMBES) do
      for dx = -1, 1 do for dy = -1, 1 do for dz = -1, 1 do
        if not S.bloc(x + l[1] + dx, l[2] + dy, z + l[3] + dz) then
          S.poser(x + l[1] + dx, l[2] + dy, z + l[3] + dz, { name = FEUILLE, rien = true })
        end
      end end end
    end
    for _, l in ipairs(LIMBES) do S.poser(x + l[1], l[2], z + l[3], { name = BUCHE }) end
    fiche[#fiche + 1] = ('["%d,%d"] = { plante = 1, degage = true },'):format(x, z)
  end end
  fiche[#fiche + 1] = "} }"
  local f = io.open(S.dossier .. "/bois", "w"); f:write(table.concat(fiche, "\n")); f:close()
  S.fin = 6 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  intacte(S, "")
  local restes, pousses = 0, 0
  for x = 8, 20, 4 do for z = -10, -18, -4 do
    for _, l in ipairs(LIMBES) do
      local b = S.bloc(x + l[1], l[2], z + l[3])
      if b and b.name == BUCHE then restes = restes + 1 end
    end
    local b = S.bloc(x, 0, z)
    if b and (b.name == POUSSE or b.name == BUCHE) then pousses = pousses + 1 end
  end end
  verifier(restes == 0, "branches laissees encore en l'air : " .. restes)
  verifier(pousses == 12, "les 12 emplacements gardent pousse ou arbre : " .. pousses)
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("Restes de cime", 1, true) ~= nil, "annonce le ratissage")
  local n = 0
  for _ in tout:gmatch("Restes de cime") do n = n + 1 end
  verifier(n <= 36, "au plus un ratissage par arbre coupe : " .. n)
  verifier(S.t.fuel > 0, "carburant restant " .. S.t.fuel)
  if echecs > 0 then for i = math.max(1, #S.sortie - 25), #S.sortie do print("     > " .. S.sortie[i]) end end
end

print("19b. bois plante et coupe par une autre (colonie) : les buches en l'air sont retrouvees")
do
  local DEHORS = { { 2, 6, 1 }, { 3, 6, 1 }, { 3, 7, 2 }, { -2, 7, -1 }, { -3, 8, -2 }, { 2, 11, 2 } }  -- rien contre le tronc
  local function essai(coupures)
    local S = base({ pousses = 4 })
    S.carbu.inv[1].count = 1024
    local n = 0
    for x = 8, 20, 4 do for z = -10, -18, -4 do
      S.poser(x, 0, z, { name = POUSSE })
      if (x + z) % 8 == 2 then for _, l in ipairs(DEHORS) do S.poser(x + l[1], l[2], z + l[3], { name = BUCHE }); n = n + 1 end end
    end end
    local ok, err
    if coupures then
      S.fin = 9 * 3600
      math.randomseed(coupures)
      for _ = 1, 4000 do
        S.limiteActions = S.actions + math.random(1000, 4000)
        ok, err = lancer(S)
        if err == "FIN_TEST" then break end
      end
    else S.fin = 9 * 3600; ok, err = lancer(S) end
    local restes = 0
    for x = 8, 20, 4 do for z = -10, -18, -4 do
      if (x + z) % 8 == 2 then for _, l in ipairs(DEHORS) do
        local b = S.bloc(x + l[1], l[2], z + l[3])
        if b and b.name == BUCHE then restes = restes + 1 end
      end end
    end end
    local q = coupures and "avec coupures : " or ""
    verifier(ok or coupures, q .. "tourne sans erreur " .. tostring(err))
    verifier(n > 0 and restes == 0, q .. ("buches encore en l'air : %d / %d"):format(restes, n))
    verifier(arbresDebout(S) >= 10, q .. "le bois est toujours plante : " .. arbresDebout(S))
    verifier(S.t.fuel > 0, q .. "carburant restant " .. S.t.fuel)
    intacte(S, q)
    local tout, k = table.concat(S.sortie, "\n"), 0
    for l in tout:gmatch("[^\n]*en l'air[^\n]*") do if not coupures and k < 12 then print("     > " .. l) end; k = k + 1 end
    verifier(k > 0, q .. "annonce le nettoyage")
  end
  essai()
  essai(3)
  local S = base()
  S.fin = 2 * 3600
  lancer(S)
  verifier(not table.concat(S.sortie, "\n"):find("en l'air", 1, true), "bois neuf : pas de survol")
end

print("6. redemarrages au hasard")
math.randomseed(7)
local total = 0
for essai = 1, 20 do
  local S = base()
  S.fin = 14 * 3600
  S.limiteActions = math.random(30, 2500)
  local coupures = { math.random(30, 2500), math.random(30, 2500), math.random(30, 2500) }
  local ok, err = sim.lancer(S, PROG)
  local n = 0
  while not ok and err == "REDEMARRAGE_SIMULE" do
    n = n + 1
    if #coupures > 0 then S.limiteActions = S.actions + table.remove(coupures, 1) end
    ok, err = sim.lancer(S, PROG)
  end
  total = total + n
  local bien = (ok or err == "FIN_TEST") and not S.casse and compte(S.depot.inv, nom(BUCHE)) > 0
  if not bien then
    print(("  ECHEC essai %d (%d coupures) err=%s pos=%d,%d,%d"):format(essai, n,
      tostring(err), S.t.x, S.t.y, S.t.z))
    for i = math.max(1, #S.sortie - 10), #S.sortie do print("     > " .. S.sortie[i]) end
    echecs = echecs + 1
  end
end
print(("  20 essais faits, %d redemarrages simules"):format(total))

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
