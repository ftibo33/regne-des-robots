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
  local S = sim.nouveau({ fuel = 0, monde = prairie })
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
        if S.temps - S.nees[k] >= CROISSANCE then
          local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
          x, y, z = tonumber(x), tonumber(y), tonumber(z)
          S.nees[k] = nil
          S.poser(x, y, z, nil)
          S.arbres = S.arbres + 1
          for h = 0, 4 do S.poser(x, y + h, z, { name = BUCHE }) end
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

print("9. 12 emplacements plantes : les plus anciens sont coupes d'abord")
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
  verifier(max - min <= 1, ("coupes reparties (de %d a %d par arbre)"):format(min, max))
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
