-- Tests de la brique 4 (ordinateur central) dans le simulateur.
-- Lancer depuis la racine du depot : lua tests/test_central.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function compte(inv, nom)
  local n = 0
  for _, it in pairs(inv) do if it.name == nom then n = n + it.count end end
  return n
end

local function lireFichier(chemin)
  local f = io.open(chemin, "r")
  if not f then return nil end
  local t = f:read("a")
  f:close()
  return t
end

-- Prairie : pas de sable a recolter autour de la base
local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

-- Base complete ; la tortue porte central.lua et maj.lua (comme apres maj)
local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = opts.fuel or 3000, monde = opts.monde or prairie })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = opts.charbon or 64 }
  for _, it in ipairs(opts.kit or {}) do S.ajouter(it[1], it[2]) end
  if opts.programme ~= false then
    os.execute(("cp tortues/central.lua %s/central.lua"):format(S.dossier))
    os.execute(("cp tortues/maj.lua %s/maj.lua"):format(S.dossier))
  end
  S.reglages = { RAYON_SABLE = 6 }
  return S
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 64 },
  { "minecraft:sand", 64 }, { "minecraft:oak_log", 32 },
  { "minecraft:redstone", 4 }, { "computercraft:disk", 1 },
  { "minecraft:ender_pearl", 1 },
}

local function verifierCentral(S, quoi)
  local ordi, lecteur = S.bloc(0, 0, -2), S.bloc(0, 0, -3)
  verifier(lecteur and lecteur.name == "computercraft:disk_drive", quoi .. "lecteur pose en (0,0,-3)")
  verifier(ordi and ordi.name == "computercraft:computer_normal", quoi .. "ordinateur pose en (0,0,-2)")
  verifier(ordi and ordi.allume, quoi .. "ordinateur allume")
  verifier(lecteur and lecteur.inv and lecteur.inv[1] and lecteur.inv[1].name == "computercraft:disk",
    quoi .. "disquette dans le lecteur")
  local central = lireFichier("tortues/central.lua")
  verifier(lireFichier(S.dossier .. "/disk/central.lua") == central, quoi .. "central.lua sur la disquette")
  verifier(lireFichier(S.dossier .. "/disk/startup.lua") ~= nil, quoi .. "startup.lua sur la disquette")
  verifier(S.fs.exists("base_central"), quoi .. "fichier base_central ecrit")
  local modem = S.bloc(-1, 0, -2)
  verifier(modem and modem.name == "computercraft:wireless_modem_normal",
    quoi .. "modem sans fil pose contre l'ordinateur (-1,0,-2)")
  verifier(not S.casse, quoi .. "aucun coffre, four ou poubelle casse")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, quoi .. "de retour a la base")
end

print("1. pionniere central avec le kit complet")
local S1
do
  local S = base({ kit = KIT })
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifierCentral(S, "")
  verifier((S.fabrique or {})["computercraft:computer_normal"] == 1, "1 ordinateur fabrique")
  verifier((S.fabrique or {})["computercraft:disk_drive"] == 1, "1 lecteur fabrique")
  verifier((S.fabrique or {})["minecraft:glass_pane"] == 1, "vitres fabriquees une fois")
  verifier(compte(S.depot.inv, "minecraft:glass_pane") == 15, "15 vitres en trop au depot")
  verifier(compte(S.depot.inv, "minecraft:redstone") == 1, "1 redstone restante au depot")
  verifier(S.sortie[#S.sortie - 2]:find("Ordinateur central pose") ~= nil
    and S.sortie[#S.sortie]:find("Modem") ~= nil,
    "message de fin : " .. tostring(S.sortie[#S.sortie - 2]) .. " / " .. tostring(S.sortie[#S.sortie]))
  verifier(not S.fs.exists("etat_pionniere"), "etat efface")
  print(("     duree simulee %.0f s, stone au depot %d"):format(S.temps, compte(S.depot.inv, "minecraft:stone")))
  local ok2 = sim.lancer(S, PROG, "central")
  verifier(ok2 and S.sortie[#S.sortie]:find("delete base_central") ~= nil, "relance : deja pose")
  S1 = S
end

print("1b. central deja pose sans modem, perle ajoutee ensuite")
do
  local kit = {}
  for _, it in ipairs(KIT) do
    if it[1] ~= "minecraft:ender_pearl" then kit[#kit + 1] = it end
  end
  local S = base({ kit = kit })
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.bloc(0, 0, -2) and S.bloc(0, 0, -2).allume, "ordinateur pose et allume")
  verifier(S.bloc(-1, 0, -2) == nil, "pas de modem sans perle")
  local tout = table.concat(S.sortie, " | ")
  verifier(tout:find("perle de l'Ender") ~= nil, "demande une perle de l'Ender")
  S.depot.inv[20] = { name = "minecraft:ender_pearl", count = 1 }
  local ok2, err2 = sim.lancer(S, PROG, "central")
  verifier(ok2, "relance sans erreur " .. tostring(err2))
  verifierCentral(S, "")
  verifier((S.fabrique or {})["computercraft:computer_normal"] == 1, "un seul ordinateur fabrique")
end

print("2. sans redstone ni disquette : le dit et s'arrete")
do
  local kit = {}
  for _, it in ipairs(KIT) do
    if it[1] ~= "minecraft:redstone" and it[1] ~= "computercraft:disk" then kit[#kit + 1] = it end
  end
  local S = base({ kit = kit })
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local fin = "(absent)"
  for _, l in ipairs(S.sortie) do
    if l:find("3 redstone") and l:find("disquette") then fin = l end
  end
  verifier(fin ~= "(absent)", "message : " .. fin)
  verifier(S.bloc(0, 0, -2) == nil, "rien de pose")
end

print("3. redstone et disquette rangees au fond du coffre de depot")
do
  local kit = {}
  for _, it in ipairs(KIT) do
    if it[1] ~= "minecraft:redstone" and it[1] ~= "computercraft:disk" then kit[#kit + 1] = it end
  end
  local S = base({ kit = kit })
  S.depot.inv[1] = { name = "minecraft:iron_ingot", count = 12 }
  S.depot.inv[2] = { name = "minecraft:oak_log", count = 16 }
  S.depot.inv[5] = { name = "minecraft:redstone", count = 2 }
  S.depot.inv[9] = { name = "minecraft:redstone", count = 3 }
  S.depot.inv[14] = { name = "computercraft:disk", count = 1 }
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifierCentral(S, "")
  verifier(compte(S.depot.inv, "minecraft:iron_ingot") == 12, "le fer est reste au depot")
  verifier(compte(S.depot.inv, "minecraft:redstone") == 2, "2 redstone restantes au depot")
end

print("4. programme central.lua absent de la tortue")
do
  local S = base({ kit = KIT, programme = false })
  local ok = sim.lancer(S, PROG, "central")
  verifier(ok, "s'arrete proprement")
  local conseil = "(absent)"
  for _, l in ipairs(S.sortie) do if l:find("maj") then conseil = l end end
  verifier(conseil ~= "(absent)", "conseille maj : " .. conseil)
end

print("5. carriere puis pionniere central")
do
  local S = base({ kit = KIT, monde = false })
  local ok, err = sim.lancer(S, PROG, "5", "5", "9")
  verifier(ok, "carriere terminee " .. tostring(err))
  -- le verre cuit encore a la fin de la carriere : pionniere central finit
  local ok2, err2 = sim.lancer(S, PROG, "central")
  verifier(ok2, "puis pionniere central " .. tostring(err2))
  verifierCentral(S, "")
  if echecs > 0 then
    for i = math.max(1, #S.sortie - 15), #S.sortie do print("     > " .. S.sortie[i]) end
  end
end

print("5b. carriere avec verre et stone deja au depot : central pose en chemin")
do
  local S = base({ kit = KIT, monde = false })
  S.depot.inv[3] = { name = "minecraft:glass", count = 6 }
  S.depot.inv[4] = { name = "minecraft:stone", count = 14 }
  local ok, err = sim.lancer(S, PROG, "5", "5", "9")
  verifier(ok, "carriere terminee " .. tostring(err))
  verifierCentral(S, "")
end

print("6. redemarrages au hasard pendant pionniere central")
math.randomseed(7)
local coupuresTotal = 0
for essai = 1, 40 do
  local S = base({ kit = KIT })
  S.limiteActions = math.random(20, 1500)
  local coupures = { math.random(20, 800), math.random(20, 800) }
  local ok, err = sim.lancer(S, PROG, "central")
  local n = 0
  while not ok and err == "REDEMARRAGE_SIMULE" do
    n = n + 1
    if #coupures > 0 then S.limiteActions = S.actions + table.remove(coupures, 1) end
    ok, err = sim.lancer(S, PROG, "reprendre")
  end
  coupuresTotal = coupuresTotal + n
  local ordi = S.bloc(0, 0, -2)
  local bien = ok and not S.casse and S.t.x == 0 and S.t.y == 0 and S.t.z == 0
    and ordi and ordi.allume and S.bloc(0, 0, -3) and S.bloc(0, 0, -3).name == "computercraft:disk_drive"
  if not bien then
    print(("  ECHEC essai %d (%d coupures) ok=%s err=%s pos=%d,%d,%d ordi=%s"):format(essai, n,
      tostring(ok), tostring(err), S.t.x, S.t.y, S.t.z, ordi and ordi.name or "aucun"))
    for _, l in ipairs(S.journal) do print("     " .. l) end
    for i = math.max(1, #S.sortie - 8), #S.sortie do print("     > " .. S.sortie[i]) end
    echecs = echecs + 1
  end
end
print(("  40 essais faits, %d redemarrages simules"):format(coupuresTotal))

print("7. demarrage de l'ordinateur sur la disquette")
do
  local D = os.tmpname() .. "_ordi"
  local S = sim.nouveau({ dossier = D })
  os.execute(("mkdir -p %s/disk && cp %s/disk/* %s/disk/"):format(D, S1.dossier, D))
  local fs = S.fs
  local lances, etiquette = {}, nil
  local env = setmetatable({
    fs = fs, print = function() end,
    shell = { getRunningProgram = function() return "disk/startup.lua" end,
              run = function(p) lances[#lances + 1] = p end },
    os = { getComputerLabel = function() return etiquette end,
           setComputerLabel = function(l) etiquette = l end },
  }, { __index = _G })
  local f = assert(load(lireFichier(D .. "/disk/startup.lua"), "@disk/startup.lua", "t", env))
  local ok, err = pcall(f)
  verifier(ok, "startup de la disquette sans erreur " .. tostring(err))
  verifier(lireFichier(D .. "/central.lua") == lireFichier("tortues/central.lua"), "central.lua copie sur l'ordinateur")
  verifier(lireFichier(D .. "/maj.lua") ~= nil, "maj.lua copie")
  verifier((lireFichier(D .. "/role") or ""):find("central") ~= nil, "role central memorise")
  verifier(lireFichier(D .. "/startup.lua") ~= nil, "startup.lua de l'ordinateur ecrit")
  verifier(etiquette == "central", "nomme central")
  verifier(lances[1] == "/central.lua", "central lance")
end

print("8. programme central : registre des tortues")
do
  local S = sim.nouveau({})
  local envoyes, ouvert = {}, nil
  local modem = { isWireless = function() return true end }
  local avecModem = false
  local evenements = {
    { "timer", 1 },
    { "peripheral", "top" },
    { "rednet_message", 12, { type = "etat", role = "pionniere", x = 3, y = 0, z = -1, mode = "minage" }, "regne" },
    { "rednet_message", 12, { type = "ping" }, "regne" },
    { "rednet_message", 13, "n'importe quoi", "autre" },
  }
  local i = 0
  local env = setmetatable({
    fs = S.fs, textutils = S.textutils, print = function() end,
    term = { clear = function() end, setCursorPos = function() end, getSize = function() return 51, 19 end,
      write = function() end },
    peripheral = {
      find = function(t, f) if avecModem and f(nil, modem) then return modem end end,
      getName = function() return "top" end },
    rednet = { open = function(n) ouvert = n end, host = function() end, unhost = function() end,
      send = function(id, m) envoyes[#envoyes + 1] = { id, m } end },
    os = { epoch = function() return 1000 * i end, getComputerID = function() return 7 end,
      startTimer = function() return 1 end,
      pullEvent = function()
        i = i + 1
        if i == 2 then avecModem = true end
        if i > #evenements then error("FIN", 0) end
        return table.unpack(evenements[i])
      end },
  }, { __index = _G })
  local f = assert(load(lireFichier("tortues/central.lua"), "@central.lua", "t", env))
  local ok, err = pcall(f)
  verifier(not ok and err == "FIN", "tourne jusqu'a la fin des evenements " .. tostring(err))
  verifier(ouvert == "top", "rednet ouvert sur le modem pose")
  local reg = S.textutils.unserialize(lireFichier(S.dossier .. "/registre") or "nil")
  verifier(reg and reg[12] and reg[12].role == "pionniere" and reg[12].x == 3, "tortue 12 notee au registre")
  verifier(envoyes[1] and envoyes[1][1] == 12 and envoyes[1][2].type == "pong", "repond au ping")
  verifier(#envoyes == 1, "ignore les autres protocoles")
end

print("9. plus de cobblestone apres les fours : elle en mine devant la base")
do
  local kit = {}
  for _, it in ipairs(KIT) do
    if it[1] == "minecraft:cobblestone" then kit[#kit + 1] = { it[1], 32 } else kit[#kit + 1] = it end
  end
  local S = base({ kit = kit })
  S.depot.inv[3] = { name = "minecraft:glass", count = 6 }
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifierCentral(S, "")
  local puits = 0
  for y = -1, -48, -1 do if S.bloc(0, y, 1) == nil then puits = puits + 1 else break end end
  verifier(puits > 0 and puits < 48, ("puits devant la base : %d blocs"):format(puits))
  local doubles = 0
  for i = 2, #S.sortie do if not S.sortie[i]:find("Prochain passage") and S.sortie[i]:find(S.sortie[i - 1], 1, true) then doubles = doubles + 1 end end
  verifier(doubles == 0, "pas de message en double")
  if doubles > 0 then for i = 1, #S.sortie do print("     > " .. S.sortie[i]) end end
end

print("9b. rien a miner (pas de stone sous la base) : le dit et s'arrete")
do
  local kit = {}
  for _, it in ipairs(KIT) do
    if it[1] == "minecraft:cobblestone" then kit[#kit + 1] = { it[1], 32 } else kit[#kit + 1] = it end
  end
  local S = base({ kit = kit, monde = function(x, y, z)
    if y >= 0 then return nil end
    if y <= -6 then return { name = "minecraft:bedrock" } end
    return { name = "minecraft:dirt" } end })
  S.depot.inv[3] = { name = "minecraft:glass", count = 6 }
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.bloc(0, 0, -2) == nil, "rien de pose")
  local tout = table.concat(S.sortie, " | ")
  verifier(tout:find("pas de stone dans le puits") ~= nil, "explique : " .. S.sortie[#S.sortie - 1])
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
