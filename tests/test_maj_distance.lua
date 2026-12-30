-- Tests de la mise a jour a distance (ordre « maj » du central).
-- Lancer depuis la racine du depot : lua tests/test_maj_distance.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local MODEM = "computercraft:wireless_modem_normal"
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

-- ---------------------------------------------------------------------
print("1. central : commande maj, ordre garde, remis a la tortue qui parle")
do
  local S = sim.nouveau({})
  local envoyes = {}
  local t = 0
  local modem = { isWireless = function() return true end }
  local function frappe(txt)
    local ev = {}
    for c in txt:gmatch(".") do ev[#ev + 1] = { "char", c } end
    ev[#ev + 1] = { "key", 28 }
    return ev
  end
  local evenements = {
    { "peripheral", "top" },
    { "rednet_message", 12, { type = "etat", role = "pionniere", label = "mineuse-12" }, "regne" },
    { "rednet_message", 13, { type = "etat", role = "bucheronne", label = "bucheronne-3" }, "regne" },
  }
  for _, e in ipairs(frappe("maj mineuse nomade-test")) do evenements[#evenements + 1] = e end
  local debut = #evenements
  evenements[#evenements + 1] = { "rednet_message", 13, { type = "etat", role = "bucheronne" }, "regne" }  -- pas visee
  evenements[#evenements + 1] = { "rednet_message", 12, { type = "etat", role = "pionniere" }, "regne" }   -- visee : ordre
  evenements[#evenements + 1] = { "rednet_message", 12, { type = "etat", role = "pionniere" }, "regne" }   -- trop tot : rien
  evenements[#evenements + 1] = { "rednet_message", 12, { type = "majResultat", ok = false, texte = "HTTP desactive" }, "regne" }
  evenements[#evenements + 1] = { "rednet_message", 12, { type = "majResultat", ok = true, changes = 3, texte = "abc1234" }, "regne" }
  evenements[#evenements + 1] = { "rednet_message", 12, { type = "etat", role = "pionniere" }, "regne" }   -- plus d'ordre
  local i = 0
  local sommets = {}
  local env = setmetatable({
    fs = S.fs, textutils = S.textutils, print = function() end,
    keys = { enter = 28, numPadEnter = 156, backspace = 14 },
    term = { clear = function() end, setCursorPos = function() end, getSize = function() return 51, 19 end,
             write = function() end },
    peripheral = { find = function(_, f) if i >= 1 and f(nil, modem) then return modem end end,
                   getName = function() return "top" end },
    rednet = { open = function() end, host = function() end, unhost = function() end,
      send = function(id, m) envoyes[#envoyes + 1] = { id = id, m = m, apres = i } end },
    os = { epoch = function() return t end, getComputerID = function() return 7 end,
      startTimer = function() return 1 end,
      pullEvent = function()
        i = i + 1
        if i > #evenements then error("FIN", 0) end
        t = t + 1000
        if i == debut + 3 then t = t + 200 * 1000 end   -- le delai de renvoi est passe
        if i == debut + 5 then sommets.ordresAvant = lireFichier(S.dossier .. "/ordres") end
        return table.unpack(evenements[i])
      end },
  }, { __index = _G })
  local f = assert(load(lireFichier("tortues/central.lua"), "@central.lua", "t", env))
  local ok, err = pcall(f)
  verifier(not ok and err == "FIN", "tourne jusqu'a la fin " .. tostring(err))
  -- 'mineuse' = bout du nom de la tortue 12 ; la 13 n'est pas visee
  local ordres = {}
  for _, e in ipairs(envoyes) do if e.m.type == "ordre" then ordres[#ordres + 1] = e end end
  verifier(#ordres == 2, "ordre envoye 2 fois seulement (apres le delai de renvoi) : " .. #ordres)
  verifier(ordres[1] and ordres[1].id == 12 and ordres[1].m.ordre == "maj" and ordres[1].m.pour == 12,
    "ordre maj pour la tortue 12")
  verifier(ordres[1] and ordres[1].m.branche == "nomade-test", "branche transmise")
  verifier(not (ordres[1] and ordres[1].apres == debut + 1), "la tortue 13 n'a rien recu")
  verifier(sommets.ordresAvant and sommets.ordresAvant:find("maj", 1, true), "ordre garde dans le fichier ordres")
  local apres = S.textutils.unserialize(lireFichier(S.dossier .. "/ordres") or "nil")
  verifier(apres and next(apres) == nil, "ordre retire apres la reussite")
  local reg = S.textutils.unserialize(lireFichier(S.dossier .. "/registre") or "nil")
  verifier(reg and reg[12] and reg[12].majInfo and reg[12].majInfo:find("abc1234", 1, true), "version notee au registre")
end

-- ---------------------------------------------------------------------
print("1a. deux bases : le nom d'hote pris n'arrete rien, chaque central garde ses tortues")
do
  local S = sim.nouveau({})
  local noms, envoyes = {}, {}
  local modem = { isWireless = function() return true end }
  local evenements = {
    { "peripheral", "top" },
    { "rednet_message", 20, { type = "etat", role = "bucheronne", label = "bucheronne-20" }, "regne" },   -- pas encore reclamee
    { "rednet_message", 30, { type = "etat", role = "eclaireuse", label = "eclaireuse" }, "regne" },
    { "rednet_message", 10, { type = "etat", role = "pionniere", label = "a moi", base = 7, filles = { 12 } }, "regne" },
    { "rednet_message", 12, { type = "etat", role = "bucheronne", label = "bucheronne-12" }, "regne" },
    { "rednet_message", 19, { type = "etat", role = "pionniere", label = "autre", base = 9, filles = { 20 } }, "regne" },
    { "rednet_message", 20, { type = "etat", role = "bucheronne", label = "bucheronne-20" }, "regne" },
  }
  for c in ("maj tout"):gmatch(".") do evenements[#evenements + 1] = { "char", c } end
  evenements[#evenements + 1] = { "key", 28 }
  for _, id in ipairs({ 20, 19, 12, 10 }) do
    evenements[#evenements + 1] = { "rednet_message", id, { type = "etat", role = "x" }, "regne" }
  end
  local function lancerCentral(evs)
    local i = 0
    local env = setmetatable({
      fs = S.fs, textutils = S.textutils, print = function() end,
      keys = { enter = 28, numPadEnter = 156, backspace = 14 },
      term = { clear = function() end, setCursorPos = function() end, getSize = function() return 51, 19 end, write = function() end },
      peripheral = { find = function(_, f) if f(nil, modem) then return modem end end, getName = function() return "top" end },
      rednet = { open = function() end, unhost = function() end,
        host = function(_, n) noms[#noms + 1] = n; error("Hostname in use", 0) end,
        send = function(id, m) envoyes[#envoyes + 1] = id end },
      os = { epoch = function() return 1e6 + i * 1000 end, getComputerID = function() return 7 end, startTimer = function() return 1 end,
        pullEvent = function() i = i + 1; if i > #evs then error("FIN", 0) end; return table.unpack(evs[i]) end },
    }, { __index = _G })
    local ok, err = pcall(assert(load(lireFichier("tortues/central.lua"), "@central.lua", "t", env)))
    verifier(not ok and err == "FIN", "le central tourne toujours (" .. tostring(err) .. ")")
  end
  lancerCentral(evenements)
  verifier(noms[1] == "central-7", "nom d'hote propre a ce central : " .. tostring(noms[1]))
  local r = S.textutils.unserialize(lireFichier(S.dossier .. "/registre"))
  verifier(r[10] and r[12] and r[30], "ses tortues et l'eclaireuse sont au registre")
  verifier(not r[19] and not r[20], "celles de l'autre base n'y sont pas")
  table.sort(envoyes)
  verifier(table.concat(envoyes, ",") == "10,12", "maj tout : seulement les siennes (" .. table.concat(envoyes, ",") .. ")")
  lancerCentral({ { "rednet_message", 20, { type = "etat", role = "bucheronne" }, "regne" } })
  r = S.textutils.unserialize(lireFichier(S.dossier .. "/registre"))
  verifier(not r[20], "retenu apres un redemarrage du central")
end

print("1c. noms : role et numero de la base, jamais le numero d'ordinateur")
do
  local S = sim.nouveau({})
  local envoyes, ecran, bas, etiquette = {}, {}, "", "central"
  local function lancerCentral(evs, frappes)
    for c in (frappes or ""):gmatch(".") do evs[#evs + 1] = c == "!" and { "key", 28 } or { "char", c } end
    local i = 0
    local env = setmetatable({
      fs = S.fs, textutils = S.textutils, print = function(l) ecran[#ecran + 1] = l end,
      keys = { enter = 28, numPadEnter = 156, backspace = 14 },
      term = { clear = function() ecran, bas = {}, "" end, setCursorPos = function() end,
        getSize = function() return 51, 19 end, write = function(l) bas = bas .. l .. "\n" end },
      peripheral = { find = function() end, getName = function() return "top" end },
      rednet = { open = function() end, unhost = function() end, host = function() end,
        send = function(id, m) envoyes[#envoyes + 1] = { id = id, m = m } end },
      os = { epoch = function() return 1e6 + i * 1000 end, getComputerID = function() return 7 end, startTimer = function() return 1 end,
        setComputerLabel = function(l) etiquette = l end,
        pullEvent = function() i = i + 1; if i > #evs then error("FIN", 0) end; return table.unpack(evs[i]) end },
    }, { __index = _G })
    local ok, err = pcall(assert(load(lireFichier("tortues/central.lua"), "@central.lua", "t", env)))
    verifier(not ok and err == "FIN", "le central tourne (" .. tostring(err) .. ")")
  end
  local function etat(id, m) m.type = "etat"; return { "rednet_message", id, m, "regne" } end
  lancerCentral({
    etat(12, { role = "bucheronne", label = "bucheronne-12" }),
    etat(10, { role = "pionniere", label = "pionniere2", base = 7, numero = 2, filles = { 12, 13 },
      noms = { pionniere2 = 10, bucheronne2 = 12, fermiere2 = 13 } }),
    etat(1, { role = "pionniere", label = "pionniere1", base = 9, numero = 1, filles = {}, noms = { pionniere1 = 1 } }),
    etat(12, { role = "bucheronne", label = "bucheronne-12" }),
    etat(13, { role = "fermiere", label = "fermiere2" }),
    etat(30, { role = "eclaireuse", label = "eclaireuse" }),
  })
  local texte = table.concat(ecran, "\n")
  verifier(texte:find("central2", 1, true) and texte:find("bucheronne2", 1, true) and texte:find("fermiere2", 1, true)
    and texte:find("pionniere2", 1, true) and texte:find("eclaireuse", 1, true), "les noms sont a l'ecran\n" .. texte)
  verifier(not texte:find("#", 1, true) and not texte:find("-12", 1, true) and not texte:find("pionniere1", 1, true), "ni numero, ni autre base")
  verifier(etiquette == "central2", "le central prend son nom")
  verifier(#envoyes == 1 and envoyes[1].id == 12 and envoyes[1].m.ordre == "nom" and envoyes[1].m.nom == "bucheronne2",
    "seule la tortue mal nommee recoit son nom")
  envoyes, etiquette = {}, "central"
  lancerCentral({}, "maj bucheronne2!")
  verifier(etiquette == "central2" and bas:find("MAJ demandee : bucheronne2\n", 1, true), "retenu au redemarrage, maj par le nom : " .. bas)
  lancerCentral({}, "maj bucheronne1!")
  verifier(bas:find("Pas de bucheronne1 ici", 1, true), "le nom d'une autre base est refuse")
  lancerCentral({ etat(12, { role = "bucheronne", label = "bucheronne-12" }), etat(13, { role = "fermiere", label = "fermiere2" }) })
  verifier(#envoyes == 1 and envoyes[1].id == 12 and envoyes[1].m.ordre == "maj", "l'ordre maj passe avant le nom, pour elle seule")
end

print("1b. central : une tortue muette avec un ordre en attente reste marquee MUETTE")
do
  local S = sim.nouveau({})
  local lignes = {}
  local t = 0
  local ev = {
    { "rednet_message", 12, { type = "etat", role = "pionniere", label = "pionniere-12", message = "je mine" }, "regne" },
    { "char", "m" }, { "char", "a" }, { "char", "j" }, { "char", " " }, { "char", "1" }, { "char", "2" }, { "key", 28 },
    { "timer", 1 },   -- 20 min plus tard : muette
  }
  local i = 0
  local env = setmetatable({
    fs = S.fs, textutils = S.textutils, print = function(l) lignes[#lignes + 1] = l end,
    keys = { enter = 28, numPadEnter = 156, backspace = 14 },
    term = { clear = function() lignes = {} end, setCursorPos = function() end,
             getSize = function() return 51, 19 end, write = function() end },
    peripheral = { find = function() return nil end, getName = function() return "top" end },
    rednet = { open = function() end, host = function() end, unhost = function() end, send = function() end },
    os = { epoch = function() return t end, getComputerID = function() return 7 end,
      startTimer = function() return 1 end,
      pullEvent = function()
        i = i + 1
        if i > #ev then error("FIN", 0) end
        if i == #ev then t = t + 1200 * 1000 end
        return table.unpack(ev[i])
      end },
  }, { __index = _G })
  local f = assert(load(lireFichier("tortues/central.lua"), "@central.lua", "t", env))
  pcall(f)
  local texte = table.concat(lignes, "\n")
  verifier(texte:find("MUETTE", 1, true) and texte:find("MAJ en attente", 1, true),
    "MUETTE et MAJ en attente sur la meme ligne")
end

-- ---------------------------------------------------------------------
print("2. radio : ordre recu, maj, compte rendu, redemarrage au point sur")
do
  local function monRadio(S)
    S.id = 5
    local env = setmetatable({}, { __index = _G })
    env.fs, env.textutils = S.fs, S.textutils
    env.sleep = function() end
    env.print = function() end
    env.os = setmetatable({ clock = function() S.horloge = (S.horloge or 0) + 0.2; return S.horloge end,
      getComputerID = function() return 5 end,
      getComputerLabel = function() return S.nomPris or "bucheronne-5" end,
      setComputerLabel = function(l) S.nomPris = l end,
      run = function(_, f, ...)
        S.majAppels = (S.majAppels or 0) + 1; S.majArgs = { ... }
        local h = io.open(S.dossier .. "/maj_resultat", "w"); h:write(S.majResultat); h:close()
        if S.majErreur then error(S.majErreur, 0) end
      end,
      reboot = function() S.reboots = (S.reboots or 0) + 1 end }, { __index = os })
    S.envoyes = {}
    env.rednet = { open = function() end,
      broadcast = function(m) S.envoyes[#S.envoyes + 1] = m end,
      receive = function() return table.remove(S.ordresRecus or {}, 1) and 3 or nil, S.ordreMsg end }
    env.peripheral = { find = function() return { isWireless = function() return true end } end,
      getName = function() return "right" end }
    local fn = assert(loadfile("tortues/radio.lua", "t", env))
    return fn()
  end
  local function ordre() return { type = "ordre", pour = 5, ordre = "maj" } end
  local function essai(resultat, erreur, role)
    local S = sim.nouveau({})
    S.majResultat, S.majErreur = resultat, erreur
    if role then local h = io.open(S.dossier .. "/role", "w"); h:write(role .. "\n"); h:close() end
    local h = io.open(S.dossier .. "/maj.lua", "w"); h:write("--"); h:close()
    local R = monRadio(S)
    S.ordresRecus = { true }
    S.ordreMsg = ordre()
    R.etat({ role = "bucheronne" }, true)
    return S, R
  end

  do
    local S = sim.nouveau({})
    local R = monRadio(S)
    S.ordresRecus, S.ordreMsg = { true }, { type = "ordre", pour = 5, ordre = "nom", nom = "bucheronne2" }
    R.etat({ role = "bucheronne" }, true)
    verifier(S.nomPris == "bucheronne2" and lireFichier(S.dossier .. "/nom") == "bucheronne2" and not R.majPrete(),
      "ordre « nom » : la tortue change de nom, sans redemarrer")
  end

  local S, R = essai("ok 2 abc1234", nil, nil)
  verifier(S.majAppels == 1 and S.majArgs[1] == "bucheronne", "maj lance avec le role de l'etat (pas de fichier role)")
  local rep = S.envoyes[#S.envoyes]
  verifier(rep.type == "majResultat" and rep.ok and rep.changes == 2 and rep.texte == "abc1234", "compte rendu envoye")
  verifier(R.majPrete(), "mise a jour en attente de redemarrage")
  verifier(S.reboots == nil, "pas de redemarrage tant que le point sur n'est pas la")
  R.redemarrerSiMaj()
  verifier(S.reboots == 1, "redemarre au point sur")
  R.redemarrerSiMaj()
  verifier(S.reboots == 1, "un seul redemarrage")

  S, R = essai("ok 0 abc1234", nil, "fermiere")
  verifier(S.majArgs[1] == "fermiere", "role du fichier /role prefere")
  verifier(not R.majPrete(), "rien a changer : pas de redemarrage")
  verifier(S.envoyes[#S.envoyes].ok == true and S.envoyes[#S.envoyes].changes == 0, "dit qu'elle est a jour")

  S, R = essai("echec HTTP desactive", nil, nil)
  verifier(S.envoyes[#S.envoyes].ok == false and S.envoyes[#S.envoyes].texte == "HTTP desactive", "echec rapporte")
  verifier(not R.majPrete(), "echec : pas de redemarrage")

  S, R = essai("", "boum", nil)
  verifier(S.envoyes[#S.envoyes].ok == false and not R.majPrete(), "maj qui plante : rapporte, pas de redemarrage")

  -- la mise a jour attend aussi pendant le sommeil
  S, R = essai("ok 1 abc1234", nil, nil)
  R.dormir(130, { role = "bucheronne" })
  verifier(S.reboots == 1, "R.dormir redemarre apres une mise a jour")

  -- ordre pour une autre tortue : ignore
  S = sim.nouveau({})
  S.majResultat = "ok 1 x"
  local R2 = monRadio(S)
  S.ordresRecus = { true }
  S.ordreMsg = { type = "ordre", pour = 99, ordre = "maj" }
  R2.etat({ role = "bucheronne" }, true)
  verifier(S.majAppels == nil, "ordre d'une autre tortue ignore")
end

-- ---------------------------------------------------------------------
print("3. pionniere : maj recue en plein chantier, redemarrage puis reprise")
do
  local function prairie(x, y, z)
    if y >= 0 then return nil end
    if y == -1 then return { name = "minecraft:grass_block" } end
    if y >= -4 then return { name = "minecraft:dirt" } end
    if y <= -41 then return { name = "minecraft:bedrock" } end
    return { name = "minecraft:stone" }
  end
  local function compte(inv, nom)
    local n = 0
    for _, it in pairs(inv) do if it.name == nom then n = n + it.count end end
    return n
  end
  local KIT = {
    { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
    { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 },
    { "minecraft:sand", 64 }, { MODEM, 1 },
  }
  local function chantier(redemarrages)
    local S = sim.nouveau({ fuel = 3000, monde = prairie })
    S.depot = S.coffre(0, 0, -1)
    S.carbu = S.coffre(0, 1, 0)
    S.tampon = S.coffre(1, 0, 0)
    S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
    for _, it in ipairs(KIT) do S.ajouter(it[1], it[2]) end
    os.execute(("cp tortues/radio.lua tortues/central.lua tortues/maj.lua %s/"):format(S.dossier))
    local h = io.open(S.dossier .. "/base_central", "w")
    h:write('{ ordi = true, lecteur = true, disquette = true, modem = true }')
    h:close()
    S.reglages = { RAYON_SABLE = 6 }
    S.ordresRecus = redemarrages and { { type = "ordre", pour = 1, ordre = "maj" } } or nil
    local ok, err = sim.lancer(S, PROG, "atelier")
    local n = 0
    while not ok and err == "REDEMARRAGE_SIMULE" and n < 20 do
      n = n + 1
      ok, err = sim.lancer(S, PROG, "reprendre")
    end
    return S, ok, err
  end
  local S, ok, err = chantier(true)
  local T, ok2 = chantier(false)
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.majAppels == 1, "maj lancee une fois")
  verifier(S.reboots == 1, "un redemarrage apres la mise a jour")
  local fours, fours2 = 0, 0
  for i = 2, 5 do
    local b, c = S.bloc(-i, 0, 0), T.bloc(-i, 0, 0)
    if b and b.name == "minecraft:furnace" then fours = fours + 1 end
    if c and c.name == "minecraft:furnace" then fours2 = fours2 + 1 end
  end
  verifier(fours == 4 and fours2 == 4, "4 fours poses comme sans mise a jour")
  verifier(S.t.x == T.t.x and S.t.y == T.t.y and S.t.z == T.t.z and S.t.dir == T.t.dir,
    "meme position finale qu'un chantier sans mise a jour")
  verifier(S.t.gauche == MODEM or S.t.droite == MODEM, "modem equipe a la fin")
  verifier(not S.casse, "rien de casse")
end

-- ---------------------------------------------------------------------
print("4. modem retire puis remis du meme cote (fabrication a l'etabli) : rednet rouvert")
do
  local S = sim.nouveau({})
  S.ajouter(MODEM, 1)
  S.ajouter("minecraft:crafting_table", 1)
  S.ajouter("minecraft:diamond_pickaxe", 1)
  os.execute(("cp tortues/radio.lua %s/"):format(S.dossier))
  local prog = S.dossier .. "/scenario.lua"
  local h = io.open(prog, "w")
  h:write([[
local radio = dofile("/radio.lua")
local function slotDe(nom)
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and d.name == nom then return s end
  end
end
radio.equiper()
radio.etat({ role = "pionniere" }, true)           -- 1er etat : modem equipe
turtle.select(slotDe("minecraft:crafting_table"))
turtle.equipLeft()                                 -- l'etabli prend la place du modem
turtle.select(slotDe("computercraft:wireless_modem_normal"))
turtle.equipLeft()                                 -- le modem revient du meme cote
radio.etat({ role = "pionniere" }, true)           -- 2e etat : doit partir
]])
  h:close()
  local ok, err = sim.lancer(S, prog)
  verifier(ok, "scenario sans erreur " .. tostring(err))
  verifier(#(S.radio or {}) == 2, ("les deux etats sont partis (%d, %d perdu(s))"):format(#(S.radio or {}), S.radioPerdu or 0))
end

if echecs > 0 then
  print(("%d echec(s)"):format(echecs))
  os.exit(1)
end
print("Tous les tests passent.")
