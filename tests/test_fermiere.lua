-- Tests de la fermiere (culture des perles d'Ender Tendril) dans le
-- simulateur. Lancer depuis la racine du depot : lua tests/test_fermiere.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/fermiere.lua"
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

local GRAINE = "endertendril:ender_tendril_seed"
local LIANE = "endertendril:ender_tendril"
local PERLE = "endertendril:tendril_pearl"
local FLEUR = "endertendril:flowering_ender_tendril"
local POUSSE = 900          -- s par bloc de liane (simulation)
local AGE_PAS = 1200        -- s par cran d'age d'une fleur (0..15)

-- Prairie : herbe haute au-dessus du sol, terre, pierre, bedrock
local function prairie(x, y, z)
  if y == 0 and (x + z) % 3 == 0 then return { name = "minecraft:short_grass", rien = true } end
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  if x == 2 and z == -8 and y == -10 then return { name = "minecraft:iron_ore" } end
  if x == 0 and z == -10 and y == -12 then return { name = "minecraft:coal_ore" } end
  if x == 2 and z == -10 and y == -10 then return { name = "minecraft:copper_ore" } end
  return { name = "minecraft:stone" }
end

local function cle(x, y, z) return x .. "," .. y .. "," .. z end

-- Base complete, la fermiere dans le berceau (0, 0, -4), mal tournee.
local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = 0, monde = prairie })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:charcoal", count = 64 }
  S.poser(0, 0, -2, { name = "computercraft:computer_normal" })
  S.poser(0, 0, -3, { name = "computercraft:disk_drive", inv = { [1] = { name = "computercraft:disk", count = 1 } }, taille = 1 })
  S.t.x, S.t.y, S.t.z, S.t.dir = 0, 0, -4, 2
  S.t.droite = "minecraft:diamond_pickaxe"
  S.ajouter("minecraft:charcoal", 16)
  if opts.graines ~= 0 then S.ajouter(GRAINE, opts.graines or 4) end
  S.sol = {}
  -- pousse des lianes : un bloc toutes les POUSSE s sous la plus basse ;
  -- fleurs aux blocs 3 et 7 sous la graine, dont l'age monte d'un cran
  -- toutes les AGE_PAS s (0..15)
  S.surTemps = function(dt)
    S.horloge = (S.horloge or 0) + dt
    S.horlogeAge = (S.horlogeAge or 0) + dt
    while S.horlogeAge >= AGE_PAS do
      S.horlogeAge = S.horlogeAge - AGE_PAS
      for _, bl in pairs(S.blocs) do
        if bl and bl.name == FLEUR and bl.state.age < 15 then bl.state.age = bl.state.age + 1 end
      end
    end
    while S.horloge >= POUSSE do
      S.horloge = S.horloge - POUSSE
      local racines = {}
      for k, bl in pairs(S.blocs) do
        if bl and bl.name == GRAINE then racines[#racines + 1] = k end
      end
      for _, k in ipairs(racines) do
        local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
        x, y, z = tonumber(x), tonumber(y), tonumber(z)
        local yy = y - 1
        while S.bloc(x, yy, z) and (S.bloc(x, yy, z).name == LIANE or S.bloc(x, yy, z).name == FLEUR) do yy = yy - 1 end
        if S.bloc(x, yy, z) == nil and not (S.t.x == x and S.t.y == yy and S.t.z == z) then
          local k2 = y - yy
          if k2 == 3 or k2 == 7 then S.poser(x, yy, z, { name = FLEUR, rien = true, state = { age = 0 } })
          else S.poser(x, yy, z, { name = LIANE, rien = true }) end
        end
      end
    end
    if S.fin and S.temps >= S.fin then error("FIN_TEST", 0) end
  end
  -- cassee : toute la liane tombe ; la graine du bas va dans la tortue,
  -- une perle par fleur MURE (age 15) tombe au sol en bas de la colonne
  local function partie(b) return b.name == LIANE or b.name == GRAINE or b.name == FLEUR end
  S.creuse = function(x, y, z, b)
    if not partie(b) then return end
    S.poser(x, y, z, b)    -- le bloc casse fait partie de la colonne
    local perles, bas = 0, y
    local yy = y
    while S.bloc(x, yy + 1, z) and partie(S.bloc(x, yy + 1, z)) do yy = yy + 1 end
    while S.bloc(x, yy, z) and partie(S.bloc(x, yy, z)) do
      local bl = S.bloc(x, yy, z)
      if bl.name == FLEUR and bl.state.age >= 15 then perles = perles + 1 end
      if bl.name == FLEUR then S.fleursCassees = (S.fleursCassees or 0) + 1 end
      if bl.name == FLEUR and bl.state.age < 15 then S.vertesCassees = (S.vertesCassees or 0) + 1 end
      S.poser(x, yy, z, nil); bas = yy; yy = yy - 1
    end
    S.ajouter(GRAINE, 1)
    S.recoltes = (S.recoltes or 0) + 1
    local k = cle(x, bas, z)
    S.sol[k] = S.sol[k] or {}
    if perles > 0 then table.insert(S.sol[k], { name = PERLE, count = perles }) end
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
end

print("1. premier demarrage dans le berceau, 30 h de culture")
local S1
do
  local S = base()
  S.fin = 30 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  intacte(S, "")
  verifier(S.bloc(1, -14, -5) == nil and S.bloc(1, -14, -12) == nil, "allee creusee au plancher")
  verifier(S.bloc(0, -6, -6) ~= nil and S.bloc(0, -6, -6).name ~= "minecraft:air", "plafond au-dessus de la liane (0,-6,-6)")
  verifier((S.recoltes or 0) >= 4, ("lianes recoltees : %d"):format(S.recoltes or 0))
  verifier(compte(S.depot.inv, nom(PERLE)) > 0, ("perles au depot : %d"):format(compte(S.depot.inv, nom(PERLE))))
  local graines = 0
  for _, b in pairs(S.blocs) do if b and b.name == GRAINE then graines = graines + 1 end end
  verifier(graines == 4, ("4 lianes replantees : %d"):format(graines))
  verifier(S.t.fuel > 0, "carburant restant : " .. S.t.fuel)
  verifier(compte(S.depot.inv, nom("minecraft:dirt")) == 0, "pas de terre au depot")
  verifier(compte(S.depot.inv, nom("minecraft:raw_iron")) == 1, "fer brut de la salle depose au depot")
  verifier(compte(S.depot.inv, nom("minecraft:raw_copper")) == 0, "cuivre brut jete, pas au depot")
  local tout = table.concat(S.sortie, "\n")
  verifier(tout:find("Recolte en") ~= nil, "annonce ses recoltes")
  if echecs > 0 then for i = math.max(1, #S.sortie - 25), #S.sortie do print("     > " .. S.sortie[i]) end end
  S1 = S
end

print("1c. journal sur disque (radio.lua) : lignes datees, `fermiere journal`")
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
  sim.lancer(S, PROG, "journal", "2")
  local lignes = 0
  for _ in table.concat(S.sortie, "\n", n + 1):gmatch("[^\n]+") do lignes = lignes + 1 end
  verifier(lignes == 2, "journal 2 affiche 2 lignes (" .. lignes .. ")")
end

print("1d. signe de vie regulier pendant l'attente (central : muette apres 15 min)")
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

print("1e. ne casse jamais une liane dont une fleur est verte")
do
  local S = base()
  S.fin = 6 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier((S.vertesCassees or 0) == 0, "aucune fleur verte cassee : " .. tostring(S.vertesCassees))
  verifier((S.recoltes or 0) == 0, "aucune recolte avant maturite (6 h) : " .. tostring(S.recoltes))
  local n = 0
  for _, b in pairs(S.blocs) do if b and b.name == FLEUR then n = n + 1 end end
  verifier(n == 8, "8 fleurs encore en place : " .. n)
end

print("1f. une ferme deja plantee (ancien etat : 'sol' ancien) n'est pas recoltee verte")
do
  local S = base()
  S.fin = 3 * 3600
  lancer(S)
  -- ancien format : liane au sol depuis 10 h (ancienne MATURITE depassee)
  local f = io.open(S.dossier .. "/ferme", "r"); local t = S.textutils.unserialize(f:read("a")); f:close()
  for _, l in pairs(t.lianes) do l.sol = 0; l.verif = nil; l.pret = nil end
  f = io.open(S.dossier .. "/ferme", "w"); f:write(S.textutils.serialize(t)); f:close()
  S.fin = S.temps + 3600
  lancer(S)
  verifier((S.vertesCassees or 0) == 0, "toujours aucune fleur verte cassee : " .. tostring(S.vertesCassees))
end

print("2. fermiere etat")
do
  local S = S1
  local n = #S.sortie
  local ok, err = sim.lancer(S, PROG, "etat")
  verifier(ok, "sans erreur " .. tostring(err))
  verifier((S.sortie[n + 1] or ""):find("construite") ~= nil, "resume : " .. tostring(S.sortie[n + 1]))
end

print("3. sans graine : creuse la salle et attend")
do
  local S = base({ graines = 0 })
  S.fin = 2 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  intacte(S, "")
  verifier(S.bloc(1, -14, -12) == nil, "salle creusee")
  local graines = 0
  for _, b in pairs(S.blocs) do if b and b.name == GRAINE then graines = graines + 1 end end
  verifier(graines == 0, "rien de plante")
end

print("4. carburant : va au coffre du haut")
do
  local S = base()
  S.fin = 60 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier(compte(S.carbu.inv, nom("minecraft:charcoal")) < 64, "a pris du charbon au coffre du haut")
  verifier(S.t.fuel > 0, "jamais en panne : " .. S.t.fuel)
  intacte(S, "")
end

print("5. redemarrages au hasard")
math.randomseed(5)
local total = 0
for essai = 1, 25 do
  local S = base()
  S.fin = 20 * 3600
  S.limiteActions = math.random(30, 1500)
  local coupures = { math.random(30, 1500), math.random(30, 1500), math.random(30, 1500) }
  local ok, err = sim.lancer(S, PROG)
  local n = 0
  while not ok and err == "REDEMARRAGE_SIMULE" do
    n = n + 1
    if #coupures > 0 then S.limiteActions = S.actions + table.remove(coupures, 1) end
    ok, err = sim.lancer(S, PROG)
  end
  total = total + n
  local bien = (ok or err == "FIN_TEST") and not S.casse and (S.recoltes or 0) >= 4
    and compte(S.depot.inv, nom(PERLE)) > 0
  if not bien then
    print(("  ECHEC essai %d (%d coupures) err=%s pos=%d,%d,%d recoltes=%s"):format(essai, n,
      tostring(err), S.t.x, S.t.y, S.t.z, tostring(S.recoltes)))
    for i = math.max(1, #S.sortie - 10), #S.sortie do print("     > " .. S.sortie[i]) end
    echecs = echecs + 1
  end
end
print(("  25 essais faits, %d redemarrages simules"):format(total))

print("6. depot double : un coffre occupe (1, 0, -1)")
do
  local S = base()
  local cote = S.coffre(1, 0, -1)
  S.t.fuel = 0
  S.fin = 30 * 3600
  local ok, err = lancer(S)
  verifier(ok, "tourne sans erreur " .. tostring(err))
  verifier((S.recoltes or 0) >= 4, ("lianes recoltees : %d"):format(S.recoltes or 0))
  verifier(compte(cote.inv, nom(PERLE)) > 0, ("perles dans le coffre voisin : %d"):format(compte(cote.inv, nom(PERLE))))
  verifier(compte(S.carbu.inv, nom("minecraft:charcoal")) < 64, "a pris du charbon au coffre du haut")
  verifier(S.t.fuel > 0, "jamais en panne : " .. S.t.fuel)
  verifier(S.bloc(1, 0, -1) and S.bloc(1, 0, -1).name == "minecraft:chest" and not S.casse, "coffre intact")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
