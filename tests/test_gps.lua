-- Tests de la constellation GPS (4 hotes en l'air au-dessus de la base).
-- Lancer depuis la racine du depot : lua tests/test_gps.lua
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

local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 128 },
  { "minecraft:sand", 64 }, { "minecraft:oak_log", 32 },
  { "minecraft:redstone", 12 }, { "computercraft:disk", 1 },
  { "minecraft:ender_pearl", 3 },
}

-- Base avec le central (et son modem Ender si `or` est donne), pret pour `pionniere gps`
local function base(opts)
  local S = sim.nouveau({ fuel = 3000, monde = prairie })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  for _, it in ipairs(KIT) do S.ajouter(it[1], it[2]) end
  os.execute(("cp tortues/central.lua %s/central.lua"):format(S.dossier))
  os.execute(("cp tortues/maj.lua %s/maj.lua"):format(S.dossier))
  os.execute(("cp tortues/radio.lua %s/radio.lua"):format(S.dossier))
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
  if opts.or_ then
    S.depot.inv[20] = { name = "minecraft:gold_ingot", count = opts.or_ }
    S.depot.inv[21] = { name = "minecraft:ender_eye", count = opts.yeux or 0 }
  end
  return S
end

print("1. central + modem Ender, puis les 4 hotes GPS (40 or + 5 yeux)")
do
  local S = base({ or_ = 40, yeux = 5 })
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "central termine sans erreur " .. tostring(err))
  verifier(S.bloc(-1, 0, -2) and S.bloc(-1, 0, -2).name == "computercraft:wireless_modem_advanced",
    "modem Ender du central pose")
  local ok2, err2 = sim.lancer(S, PROG, "gps")
  verifier(ok2, "gps termine sans erreur " .. tostring(err2))
  local g = lireFichier(S.dossier .. "/base_gps")
  verifier(g and g:find("%[\"fini\"%] = true") ~= nil, "base_gps : fini")
  local hotes = { { -5, 4, -6 }, { 5, 4, -6 }, { 0, 4, 5 }, { 0, 10, -1 } }
  for n, m in ipairs(hotes) do
    local o, mo = S.bloc(m[1] + 1, m[2], m[3]), S.bloc(m[1], m[2], m[3])
    verifier(o and o.name == "computercraft:computer_normal" and o.allume,
      ("hote %d : ordinateur allume en (%d,%d,%d)"):format(n, m[1] + 1, m[2], m[3]))
    verifier(mo and mo.name == "computercraft:wireless_modem_advanced",
      ("hote %d : modem Ender en (%d,%d,%d)"):format(n, m[1], m[2], m[3]))
    verifier(S.hotes and S.hotes[n] == ("%d %d %d %d"):format(m[1] + 1, m[2], m[3], n),
      ("hote %d : programme avec ses coordonnees (%s)"):format(n, tostring(S.hotes and S.hotes[n])))
  end
  verifier(not S.bloc(0, 0, -4), "berceau libre")
  verifier(lireFichier(S.dossier .. "/disk/gps_hote") == nil, "gps_hote efface de la disquette")
  local startup = lireFichier(S.dossier .. "/disk/startup.lua") or ""
  verifier(startup:find("gps_hote", 1, true) and startup:find("gps%-"), "startup de la disquette gere les hotes")
  verifier(S.bloc(0, 0, -2) and S.bloc(0, 0, -2).name == "computercraft:computer_normal", "central intact")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
  verifier(compte(S.depot.inv, "minecraft:gold_ingot") == 0, "40 lingots d'or consommes")
  local ok3 = sim.lancer(S, PROG, "gps")
  verifier(ok3 and S.sortie[#S.sortie - 1]:find("deja poses") ~= nil, "relance : deja pose (" .. tostring(S.sortie[#S.sortie]) .. ")")
end

print("2. pas assez d'or : ne bloque rien, attend le passage suivant")
do
  local S = base({ or_ = 8 + 8, yeux = 5 })   -- central + 1 hote seulement
  sim.lancer(S, PROG, "central")
  sim.lancer(S, PROG, "gps")
  local g = lireFichier(S.dossier .. "/base_gps") or ""
  verifier(not g:find("%[\"fini\"%] = true"), "pas fini")
  verifier(S.bloc(-4, 4, -6) and S.bloc(-4, 4, -6).name == "computercraft:computer_normal", "hote 1 pose")
  verifier(S.bloc(4, 4, -6) == nil, "hote 2 pas pose")
  local tout = table.concat(S.sortie, " | ")
  verifier(tout:find("il me manque de l'or") ~= nil, "dit qu'il manque de l'or")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
  -- l'or arrive : le reste se pose
  S.depot.inv[22] = { name = "minecraft:gold_ingot", count = 24 }
  local ok = sim.lancer(S, PROG, "gps")
  verifier(ok, "relance sans erreur")
  verifier((lireFichier(S.dossier .. "/base_gps") or ""):find("%[\"fini\"%] = true") ~= nil, "constellation finie")
  verifier(S.bloc(0, 10, -1) ~= nil, "hote 4 pose")
  verifier(S.hotes and S.hotes[1] and not S.hotes[1]:find("^0 "), "hote 1 reste programme pour (-5,4,-6)")
end

print("3. sans modem Ender au central (or manquant) : le GPS attend le central")
do
  local S = base({})
  sim.lancer(S, PROG, "central")
  sim.lancer(S, PROG, "gps")
  verifier(S.bloc(-4, 4, -6) == nil, "aucun hote pose")
  verifier(not lireFichier(S.dossier .. "/base_gps"), "pas d'etat GPS")
end

print("4. colonie : pas de seconde constellation ; elle dit au central sa base et ses filles")
do
  local S = base({ or_ = 40, yeux = 5 })
  local prog = S.dossier .. "/essai.lua"
  local code = lireFichier(PROG):gsub('if args%[1%] == "gps" then', [[if args[1] == "essai" then
    for _, colonie in ipairs({ false, true }) do
      etat = { x = 0, y = 0, z = 0, dir = 0, type = "base", mode = "base", base = true, surface = { colonie = colonie } }
      print(("colonie=%%s voulu=%%s regle=%%s or=%%d"):format(tostring(colonie), tostring(K.gpsVoulu()), tostring(K.gpsRegle()), K.orVoulu()))
    end
    local b, f, n = K.famille()
    print(K.nom("central") .. " " .. tostring(n and n.bucheronne2) .. " " .. os.getComputerLabel())
    os.setComputerLabel("pionniere3"); print("ensuite " .. K.nom("mineuse"))
    etat.surface.colonie = false; print("principale " .. K.nom("mineuse"))
    table.sort(f)
    print("base " .. tostring(b) .. " filles " .. table.concat(f, ","))
    return
  end
  if args[1] == "gps" then]], 1)
  local f = io.open(prog, "w"); f:write(code); f:close()
  f = io.open(S.dossier .. "/base_central", "w"); f:write("{ ordi = true, id = 11 }"); f:close()
  f = io.open(S.dossier .. "/usine", "w"); f:write("{ roles = { bucheronne = 12, fermiere = 13, mineuse = true } }"); f:close()
  local ok, err = sim.lancer(S, prog, "essai")
  local tout = table.concat(S.sortie, "\n")
  verifier(ok, "sans erreur " .. tostring(err))
  verifier(tout:find("colonie=false voulu=true regle=false or=%d%d"), "base ordinaire : GPS voulu\n" .. tout)
  verifier(tout:find("colonie=true voulu=false regle=true or=0", 1, true), "colonie : ni GPS ni or a chercher pour lui")
  verifier(tout:find("base 11 filles 12,13", 1, true), "base et filles")
  verifier(tout:find("central2 12 pionniere2", 1, true) and tout:find("ensuite mineuse3", 1, true)
    and tout:find("principale mineuse1", 1, true), "noms : numero de la base, 1 pour la principale")
end

print("4b. numero du central note -1 par une ancienne version : relu au passage suivant")
do
  local S = base({ or_ = 40, yeux = 5 })
  sim.lancer(S, PROG, "central")
  local c = lireFichier(S.dossier .. "/base_central")
  local bon = tonumber(c:match('%["id"%] = (%-?%d+)'))
  local f = io.open(S.dossier .. "/base_central", "w"); f:write((c:gsub('(%["id"%] = )%-?%d+', "%1-1"))); f:close()
  sim.lancer(S, PROG, "gps")
  local lu = tonumber((lireFichier(S.dossier .. "/base_central") or ""):match('%["id"%] = (%-?%d+)'))
  verifier(bon and bon >= 0 and lu == bon, ("numero relu : %s (attendu %s)"):format(tostring(lu), tostring(bon)))
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0 and not S.casse, "de retour a la base, rien de casse")
end

print("5. modem Ender equipe par erreur, etabli equipe, deux modems dans l'inventaire")
do
  local S = base({ or_ = 40, yeux = 5 })
  sim.lancer(S, PROG, "central")
  local T = S.tortue
  -- etat observe en jeu : le modem Ender est equipe, l'ordinaire dans l'inventaire
  T.gauche = "computercraft:wireless_modem_advanced"
  T.droite = "minecraft:diamond_pickaxe"
  S.ajouter("computercraft:wireless_modem_normal", 1)
  local table_ = false
  for _, it in pairs(T.inv) do if it.name == "minecraft:crafting_table" then table_ = true end end
  if not table_ then S.ajouter("minecraft:crafting_table", 1) end
  local ok, err = sim.lancer(S, PROG, "gps")
  verifier(ok, "gps termine sans erreur " .. tostring(err))
  verifier((lireFichier(S.dossier .. "/base_gps") or ""):find("%[\"fini\"%] = true") ~= nil, "constellation finie")
  verifier(T.gauche ~= "computercraft:wireless_modem_advanced" and T.droite ~= "computercraft:wireless_modem_advanced",
    "le modem Ender n'est plus equipe")
  verifier(T.gauche == "computercraft:wireless_modem_normal" or T.droite == "computercraft:wireless_modem_normal",
    "le modem ordinaire est equipe")
  verifier(compte(S.depot.inv, "minecraft:gold_ingot") == 8, "le modem equipe a servi : 8 lingots d'or gardes")
  local tout = table.concat(S.sortie, " | ")
  verifier(tout:find("plus de modem Ender") == nil, "pas de panne de modem Ender")
end

print("5b. constellation commencee avant le correctif : les hotes suivants gardent la regle ancienne")
do
  local S = base({ or_ = 40, yeux = 5 })
  sim.lancer(S, PROG, "central")
  S.poser(-4, 4, -6, { name = "computercraft:computer_normal", allume = true })
  S.poser(-5, 4, -6, { name = "computercraft:wireless_modem_advanced" })
  local f = io.open(S.dossier .. "/base_gps", "w")
  f:write('{ hotes = { { -5, 4, -6 } }, ordi = { true } }'); f:close()
  local ok, err = sim.lancer(S, PROG, "gps")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.hotes and S.hotes[2] == "5 4 -6 2", "hote 2 programme comme l'hote 1 (" .. tostring(S.hotes and S.hotes[2]) .. ")")
  verifier((lireFichier(S.dossier .. "/base_gps") or ""):find('["regle"] = "modem"', 1, true) ~= nil, "regle ancienne notee")
end

print("6. reprise : ordinateurs deja poses (avec ou sans modem), rien note dans base_gps")
do
  local hotes = { { -5, 4, -6 }, { 5, 4, -6 }, { 0, 4, 5 }, { 0, 10, -1 } }
  for _, avecModem in ipairs({ false, true }) do
    local S = base({ or_ = 40, yeux = 5 })
    sim.lancer(S, PROG, "central")
    for _, m in ipairs(hotes) do
      S.poser(m[1] + 1, m[2], m[3], { name = "computercraft:computer_normal", allume = true })
      if avecModem then S.poser(m[1], m[2], m[3], { name = "computercraft:wireless_modem_advanced" }) end
    end
    local ok, err = sim.lancer(S, PROG, "gps")
    local quoi = avecModem and "ordinateurs et modems deja la : " or "ordinateurs deja la : "
    verifier(ok, quoi .. "termine sans erreur " .. tostring(err))
    verifier((lireFichier(S.dossier .. "/base_gps") or ""):find("%[\"fini\"%] = true") ~= nil, quoi .. "constellation finie")
    for n, m in ipairs(hotes) do
      local o, mo = S.bloc(m[1] + 1, m[2], m[3]), S.bloc(m[1], m[2], m[3])
      verifier(o and o.name == "computercraft:computer_normal", quoi .. ("hote %d : ordinateur intact"):format(n))
      verifier(mo and mo.name == "computercraft:wireless_modem_advanced", quoi .. ("hote %d : modem Ender en place"):format(n))
    end
    verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, quoi .. "de retour a la base")
  end
end

print("4. radio.localiser (gps.locate simule)")
do
  _G.turtle = { getEquippedLeft = function() return nil end, getEquippedRight = function() return nil end,
    getItemDetail = function() return nil end }
  _G.peripheral = { find = function() return { isWireless = function() return true end } end }
  _G.gps = { locate = function() return 0.0, 0.0000001, -0.000001 end }
  local R = dofile("tortues/radio.lua")
  local x, y, z = R.localiser(1)
  verifier(x == 0 and y == 0 and z == 0, "position arrondie (0, 0, 0)")
  _G.gps = { locate = function() return nil end }
  verifier(R.localiser(1) == nil, "sans reponse : nil")
  _G.turtle, _G.peripheral, _G.gps = nil, nil, nil
end

print(echecs == 0 and "TOUT PASSE" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
