-- Tests de la brique 5 (usine a tortues) dans le simulateur.
-- Lancer depuis la racine du depot : lua tests/test_usine.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function compte(inv, nom)
  local n = 0
  for _, it in pairs(inv or {}) do if it.name == nom then n = n + it.count end end
  return n
end

local function lireFichier(chemin)
  local f = io.open(chemin, "r")
  if not f then return nil end
  local t = f:read("a")
  f:close()
  return t
end

local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 64 },
  { "minecraft:sand", 64 }, { "minecraft:oak_log", 32 },
  { "minecraft:redstone", 5 }, { "computercraft:disk", 1 },
  { "minecraft:ender_pearl", 1 },
}

-- Base avec le central deja pose (pionniere central), puis les
-- ressources de l'usine ajoutees au depot.
local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = 3000, monde = prairie })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  S.carbu.inv[2] = { name = "minecraft:coal", count = 64 }
  for _, it in ipairs(KIT) do S.ajouter(it[1], it[2]) end
  for _, n in ipairs({ "central.lua", "maj.lua", "fermiere.lua", "bucheronne.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6 }
  local ok, err = sim.lancer(S, PROG, "central")
  assert(ok, "central : " .. tostring(err))
  assert(S.bloc(0, 0, -2) and S.bloc(0, 0, -2).allume, "central non pose")
  S.fabrique = {}
  local ajouts = opts.depot or { { "minecraft:iron_ingot", 7 }, { "minecraft:diamond", 3 } }
  local s = 20
  for _, it in ipairs(ajouts) do
    S.depot.inv[s] = { name = it[1], count = it[2] }
    s = s + 1
  end
  return S
end

local function verifierTortue(S, quoi)
  local t = S.bloc(0, 0, -4)
  verifier(t and t.name == "computercraft:turtle_normal", quoi .. "tortue posee dans le berceau (0,0,-4)")
  verifier(t and t.allume, quoi .. "tortue allumee")
  verifier(t and (compte(t.inv, "minecraft:coal") + compte(t.inv, "minecraft:charcoal")) == 16,
    quoi .. "16 charbons donnes a la tortue")
  verifier(lireFichier(S.dossier .. "/disk/fermiere.lua") == lireFichier("tortues/fermiere.lua"),
    quoi .. "fermiere.lua sur la disquette")
  verifier((lireFichier(S.dossier .. "/disk/role_tortue") or ""):find("fermiere") ~= nil,
    quoi .. "role fermiere sur la disquette")
  verifier(S.bloc(0, 0, -3) and S.bloc(0, 0, -3).name == "computercraft:disk_drive", quoi .. "lecteur intact")
  verifier(S.bloc(0, 0, -2) and S.bloc(0, 0, -2).name == "computercraft:computer_normal", quoi .. "central intact")
  verifier(not S.casse, quoi .. "aucun coffre, four ou poubelle casse")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, quoi .. "de retour a la base")
  verifier(not S.fs.exists("etat_pionniere"), quoi .. "etat efface")
end

print("1. pionniere tortue : fer et diamants au depot, le reste du kit")
local S1
do
  local S = base()
  S.depot.inv[25] = { name = "endertendril:ender_tendril_seed", count = 4 }
  local ok, err = sim.lancer(S, PROG, "tortue")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifierTortue(S, "")
  local f = S.fabrique or {}
  verifier(f["minecraft:oak_planks"] == 3, "planches fabriquees (3 buches)")
  verifier(f["minecraft:chest"] == 1, "1 coffre fabrique")
  verifier(f["minecraft:stick"] == 1, "batons fabriques")
  verifier(f["minecraft:diamond_pickaxe"] == 1, "1 pioche en diamant fabriquee")
  verifier(f["computercraft:computer_normal"] == 1, "1 ordinateur fabrique")
  verifier(f["mining_turtle"] == 1, "1 Mining Turtle fabriquee")
  verifier(compte(S.depot.inv, "minecraft:iron_ingot") == 0, "fer utilise")
  verifier(compte(S.depot.inv, "minecraft:diamond") == 0, "diamants utilises")
  local t = S.bloc(0, 0, -4)
  verifier(t and compte(t.inv, "endertendril:ender_tendril_seed") == 4, "4 graines donnees a la fermiere")
  verifier(compte(S.depot.inv, "endertendril:ender_tendril_seed") == 0, "plus de graines au depot")
  local fin = S.sortie[#S.sortie - 1] or ""
  verifier(fin:find("posee derriere le lecteur") ~= nil, "message de fin : " .. fin)
  local u = S.textutils.unserialize(lireFichier(S.dossier .. "/usine") or "nil")
  verifier(u and u.nees == 1 and u.derniere == 12, "fichier usine : 1 tortue, #12")
  if echecs > 0 then for i = math.max(1, #S.sortie - 20), #S.sortie do print("     > " .. S.sortie[i]) end end
  S1 = S
end

print("1c. modem sans fil donne a la tortue neuve (perle + stone au depot), ou naissance sans modem")
do
  local S = base({ depot = { { "minecraft:iron_ingot", 7 }, { "minecraft:diamond", 3 },
    { "minecraft:ender_pearl", 1 }, { "minecraft:stone", 16 } } })
  local ok, err = sim.lancer(S, PROG, "tortue")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifierTortue(S, "")
  local t = S.bloc(0, 0, -4)
  verifier(t and compte(t.inv, "computercraft:wireless_modem_normal") == 1, "1 modem sans fil donne a la tortue")
  verifier(compte(S.depot.inv, "minecraft:ender_pearl") == 0, "la perle a servi")
  local S2 = base()
  local ok2, err2 = sim.lancer(S2, PROG, "tortue")
  verifier(ok2, "sans perle : termine sans erreur " .. tostring(err2))
  verifierTortue(S2, "sans perle : ")
  local t2 = S2.bloc(0, 0, -4)
  verifier(t2 and compte(t2.inv, "computercraft:wireless_modem_normal") == 0, "sans perle : naissance sans modem")
  verifier(table.concat(S2.sortie, "\n"):find("Pas de modem pour la tortue neuve", 1, true) ~= nil, "sans perle : le dit")
end

print("1b. pionniere tortue bucheronne : les pousses de chene du depot lui sont donnees")
do
  local S = base()
  S.depot.inv[25] = { name = "minecraft:oak_sapling", count = 12 }
  S.depot.inv[26] = { name = "minecraft:birch_sapling", count = 3 }
  S.depot.inv[27] = { name = "minecraft:dirt", count = 8 }
  -- disquette deja encombree par les programmes d'autres roles
  os.execute("mkdir -p " .. S.dossier .. "/disk")
  for _, n in ipairs({ "fermiere", "mineuse" }) do
    local f = io.open(S.dossier .. "/disk/" .. n .. ".lua", "w"); f:write("-- vieux"); f:close()
  end
  local ok, err = sim.lancer(S, PROG, "tortue", "bucheronne")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local t = S.bloc(0, 0, -4)
  verifier(t and t.name == "computercraft:turtle_normal" and t.allume, "tortue posee et allumee")
  verifier(t and compte(t.inv, "minecraft:oak_sapling") == 12, "12 pousses de chene donnees")
  verifier(t and compte(t.inv, "minecraft:dirt") == 8, "8 terres donnees")
  verifier(compte(S.depot.inv, "minecraft:birch_sapling") == 3, "les autres pousses restent au depot")
  verifier((lireFichier(S.dossier .. "/disk/role_tortue") or ""):find("bucheronne") ~= nil, "role bucheronne sur la disquette")
  verifier(lireFichier(S.dossier .. "/disk/bucheronne.lua") == lireFichier("tortues/bucheronne.lua"),
    "bucheronne.lua sur la disquette")
  verifier(lireFichier(S.dossier .. "/disk/fermiere.lua") == nil
    and lireFichier(S.dossier .. "/disk/mineuse.lua") == nil,
    "programmes des autres roles retires de la disquette")
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
end

print("2. il manque le fer et les diamants : le dit et s'arrete")
do
  local S = base({ depot = {} })
  local ok, err = sim.lancer(S, PROG, "tortue")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local tout = table.concat(S.sortie, " | ")
  verifier(tout:find("7 lingots de fer") ~= nil and tout:find("3 diamants") ~= nil,
    "message : fer et diamants")
  verifier(S.bloc(0, 0, -4) == nil, "rien dans le berceau")
  verifier(not (S.fabrique or {})["computercraft:computer_normal"], "rien fabrique")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "a la base")
end

print("3. pioche en diamant et coffre deja au depot")
do
  local S = base({ depot = { { "minecraft:iron_ingot", 7 }, { "minecraft:diamond_pickaxe", 1 },
    { "minecraft:chest", 1 } } })
  local ok, err = sim.lancer(S, PROG, "tortue")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifierTortue(S, "")
  local f = S.fabrique or {}
  verifier(not f["minecraft:diamond_pickaxe"] and not f["minecraft:chest"] and not f["minecraft:oak_planks"],
    "ni pioche, ni coffre, ni planches fabriques")
  verifier(f["mining_turtle"] == 1, "1 Mining Turtle fabriquee")
end

print("3b. redemarrage pendant une fabrication : la pioche attend dans le coffre a cuire")
do
  local S = base({ depot = {} })
  S.depot.inv[20] = { name = "computercraft:turtle_normal", count = 1 }
  S.tampon.inv[1] = { name = "minecraft:diamond_pickaxe", count = 1 }
  local f = io.open(S.dossier .. "/usine", "w"); f:write("{ equipee = false }"); f:close()
  local ok, err = sim.lancer(S, PROG, "tortue")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(not table.concat(S.sortie, " | "):find("diamants", 1, true), "ne reclame pas de diamants")
  verifierTortue(S, "")
  verifier((S.fabrique or {})["mining_turtle"] == 1, "Mining Turtle assemblee avec la pioche reprise")
end

print("3c. redemarrage apres l'assemblage de la Mining Turtle, avant d'ecrire l'etat")
do
  local S = base({ depot = {} })
  S.depot.inv[20] = { name = "computercraft:turtle_normal", count = 1 }
  local f = io.open(S.dossier .. "/usine", "w"); f:write("{ equipee = false, mineuseEnCours = true }"); f:close()
  local ok, err = sim.lancer(S, PROG, "tortue")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(not table.concat(S.sortie, " | "):find("diamants", 1, true), "ne reclame pas de diamants")
  verifierTortue(S, "")
  verifier(not (S.fabrique or {})["mining_turtle"], "pas refabriquee")
end

print("4. berceau occupe : la tortue fabriquee attend au depot")
do
  local S = S1
  S.depot.inv[20] = { name = "minecraft:iron_ingot", count = 7 }
  S.depot.inv[21] = { name = "minecraft:diamond", count = 3 }
  S.fabrique = {}
  local ok, err = sim.lancer(S, PROG, "tortue")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local tout = table.concat(S.sortie, " | ")
  verifier(tout:find("berceau occupe") ~= nil, "dit que le berceau est occupe")
  verifier(compte(S.depot.inv, "computercraft:turtle_normal") == 1, "Mining Turtle rangee au depot")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
  -- la fermiere s'en va : le berceau se libere
  S.poser(0, 0, -4, nil)
  S.fabrique = {}
  local ok2, err2 = sim.lancer(S, PROG, "tortue")
  verifier(ok2, "relance sans erreur " .. tostring(err2))
  verifierTortue(S, "")
  verifier(not (S.fabrique or {})["mining_turtle"], "la tortue du depot est reprise, pas refabriquee")
end

print("5. redemarrages au hasard pendant pionniere tortue")
math.randomseed(11)
local total = 0
for essai = 1, 30 do
  local S = base()
  S.limiteActions = S.actions + math.random(20, 1200)
  local coupures = { math.random(20, 600), math.random(20, 600) }
  local ok, err = sim.lancer(S, PROG, "tortue")
  local n = 0
  while not ok and err == "REDEMARRAGE_SIMULE" do
    n = n + 1
    if #coupures > 0 then S.limiteActions = S.actions + table.remove(coupures, 1)
    else S.limiteActions = nil end
    ok, err = sim.lancer(S, PROG, "reprendre")
  end
  total = total + n
  local t = S.bloc(0, 0, -4)
  local bien = ok and not S.casse and S.t.x == 0 and S.t.y == 0 and S.t.z == 0
    and t and t.name == "computercraft:turtle_normal" and t.allume
    and S.bloc(0, 0, -3) and S.bloc(0, 0, -3).name == "computercraft:disk_drive"
  if not bien then
    print(("  ECHEC essai %d (%d coupures) ok=%s err=%s pos=%d,%d,%d berceau=%s"):format(essai, n,
      tostring(ok), tostring(err), S.t.x, S.t.y, S.t.z, t and t.name or "vide"))
    for i = math.max(1, #S.sortie - 10), #S.sortie do print("     > " .. S.sortie[i]) end
    echecs = echecs + 1
  end
end
print(("  30 essais faits, %d redemarrages simules"):format(total))

-- Lance disk/startup.lua dans un environnement de tortue neuve
local function demarrer(dossierDisque, opts)
  local D = os.tmpname() .. "_tortue"
  local S = sim.nouveau({ dossier = D })
  os.execute(("mkdir -p %s/disk && cp %s/disk/* %s/disk/"):format(D, dossierDisque, D))
  for n, t in pairs(opts.fichiers or {}) do
    local f = io.open(D .. "/" .. n, "w"); f:write(t); f:close()
  end
  local lances, etiquette, brule = {}, opts.etiquette, 0
  local inv = { [1] = { name = "minecraft:charcoal", count = 16 } }
  local tortue = {
    getItemDetail = function(s) return inv[s] end,
    select = function() end,
    refuel = function() brule = brule + 1; return true end,
    getFuelLevel = function() return 1280 end,
  }
  local env = setmetatable({
    fs = S.fs, print = function() end, turtle = (not opts.ordinateur) and tortue or nil,
    shell = { getRunningProgram = function() return "disk/startup.lua" end,
              run = function(p) lances[#lances + 1] = p end },
    os = { getComputerLabel = function() return etiquette end,
           setComputerLabel = function(l) etiquette = l end,
           getComputerID = function() return 12 end },
  }, { __index = _G })
  local f = assert(load(lireFichier(D .. "/disk/startup.lua"), "@disk/startup.lua", "t", env))
  local ok, err = pcall(f)
  return { ok = ok, err = err, D = D, lances = lances, etiquette = etiquette, brule = brule }
end

print("6. demarrage d'une tortue neuve sur la disquette")
do
  local r = demarrer(S1.dossier, {})
  verifier(r.ok, "startup de la disquette sans erreur " .. tostring(r.err))
  verifier(lireFichier(r.D .. "/fermiere.lua") == lireFichier("tortues/fermiere.lua"), "fermiere.lua copie")
  verifier(lireFichier(r.D .. "/maj.lua") ~= nil, "maj.lua copie")
  verifier((lireFichier(r.D .. "/role") or ""):find("fermiere") ~= nil, "role fermiere memorise")
  verifier((lireFichier(r.D .. "/startup.lua") or ""):find("fermiere.lua") ~= nil, "startup.lua lance la fermiere")
  verifier(r.etiquette == "fermiere-12", "nommee fermiere-12 : " .. tostring(r.etiquette))
  verifier(r.brule == 1, "charbon brule")
  verifier(r.lances[1] == "/startup.lua", "demarre son programme")
  verifier(lireFichier(r.D .. "/central.lua") == nil, "pas de central.lua sur la tortue")
end

print("7. la pionniere redemarre au-dessus du lecteur : elle reprend son chantier")
do
  local r = demarrer(S1.dossier, { etiquette = "pionniere",
    fichiers = { role = "pionniere\n", ["startup.lua"] = "-- reprise\n" } })
  verifier(r.ok, "sans erreur " .. tostring(r.err))
  verifier(r.lances[1] == "/startup.lua" and #r.lances == 1, "lance son propre startup.lua")
  verifier((lireFichier(r.D .. "/role") or ""):find("pionniere") ~= nil, "role inchange")
  verifier(r.etiquette == "pionniere", "nom inchange")
end

print("8. l'ordinateur central demarre toujours en central")
do
  local r = demarrer(S1.dossier, { ordinateur = true })
  verifier(r.ok, "sans erreur " .. tostring(r.err))
  verifier(r.lances[1] == "/central.lua", "lance le central")
  verifier(r.etiquette == "central", "nomme central")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
