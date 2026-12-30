-- =====================================================================
--  central.lua : ordinateur central de la base
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Pose par la tortue pionniere derriere le coffre de depot, installe
--  depuis la disquette du lecteur voisin. Il demarre seul (startup.lua).
--
--  Ce qu'il fait :
--    - affiche l'etat de la base a l'ecran ;
--    - tient le registre des tortues (fichier « registre ») : chaque
--      tortue qui envoie son etat y est notee, avec l'heure du dernier
--      message. Une tortue muette depuis SILENCE_MAX secondes est signalee
--      (plus tard : tortues de releve) ;
--    - repond aux messages « ping » et « registre » ;
--    - envoie des ordres aux tortues (mise a jour a distance) : tape sur le
--      clavier de l'ordinateur, la ligne de commande est en bas de l'ecran :
--        maj <tortue|tout> [branche]   met a jour les programmes de la tortue
--        annuler <tortue|tout>         retire l'ordre en attente
--      <tortue> = son nom (« bucheronne1 »), ou un bout du nom ou du role
--      (« mineuse »). L'ordre est garde dans le fichier « ordres » et
--      remis a la tortue quand elle donne de ses nouvelles (une tortue ne
--      repond pas a tout instant : la Chunky Turtle n'ecoute que quelques
--      secondes toutes les 5 min). Elle telecharge, rend compte, puis
--      redemarre au prochain point sur et reprend son chantier.
--  Le registre a besoin d'un modem sans fil (perle de l'Ender) : sans
--  modem, il attend et le detecte des qu'on en pose un.
--
--  Protocole rednet « regne » (tables) :
--    { type = "etat", role = "pionniere", x =, y =, z =, carburant =, mode = }
--    { type = "ping" }      -> { type = "pong", central = <id> }
--    { type = "registre" }  -> { type = "registre", tortues = {...} }
--    { type = "majResultat", ok =, changes =, texte = }  (rapport d'un ordre « maj »)
--  En reponse a un « etat » : { type = "ordre", pour = <id>, ordre = "maj", branche = }
--  Le central s'annonce avec rednet.host("regne", "central-<id>") : le numero
--  est necessaire, rednet refuse deux fois le meme nom (« Hostname in use ») et
--  un modem Ender entend le central d'une autre base.
--
--  Plusieurs bases : la pionniere joint a son etat « base » (numero du central
--  qu'elle a pose) et « filles » (numeros des tortues qu'elle a fabriquees).
--  Celles d'une autre base sont notees dans le fichier « ailleurs », sorties du
--  registre et ignorees : « maj tout » ne touche que cette base. Une tortue dont
--  personne ne parle (eclaireuse, ancien programme) est gardee.
--
--  Noms : le role et le numero de la base (bucheronne2). La pionniere les donne
--  (« noms » et « numero » de son etat) ; le central les garde dans le fichier
--  « noms », les affiche, prend le sien (central2) et les fait prendre aux
--  tortues qui en portent un autre : { type = "ordre", ordre = "nom", nom = }.
--  Le numero d'ordinateur du jeu n'est jamais affiche.
-- =====================================================================

local PROTOCOLE = "regne"
local NOM_HOTE = "central-" .. os.getComputerID()
local FICHIER_AILLEURS = "ailleurs"
local FICHIER_NOMS = "noms"
local FICHIER_REGISTRE = "registre"
local SILENCE_MAX = 900         -- secondes sans nouvelles = tortue muette (la pionniere
                                -- Chunky ne parle que toutes les 5 min)
local RAFRAICHIR = 5            -- secondes entre deux affichages
local FICHIER_ORDRES = "ordres"
local DELAI_RENVOI = 120        -- secondes avant de renvoyer un ordre non confirme
local DELAI_ECHEC = 600         -- secondes avant de renvoyer un ordre qui a echoue

local registre = {}
local ailleurs = {}             -- [id] = numero du central de l'autre base
local noms = { ids = {} }       -- numero de la base, et ids[id] = nom de la tortue
local ordres = {}               -- [id] = { ordre, branche, prochain, erreur }
local saisie = ""               -- ligne de commande en cours de frappe
local retour = ""               -- reponse a la derniere commande
local modem = nil
local depart = os.epoch("utc")

local function maintenant() return os.epoch("utc") end

local function lireRegistre()
  if not fs.exists(FICHIER_REGISTRE) then return {} end
  local f = fs.open(FICHIER_REGISTRE, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return type(t) == "table" and t or {}
end

local function ecrireRegistre()
  local f = fs.open(FICHIER_REGISTRE .. ".tmp", "w")
  f.write(textutils.serialize(registre))
  f.close()
  if fs.exists(FICHIER_REGISTRE) then fs.delete(FICHIER_REGISTRE) end
  fs.move(FICHIER_REGISTRE .. ".tmp", FICHIER_REGISTRE)
end

local function lireTable(nom)
  if not fs.exists(nom) then return {} end
  local f = fs.open(nom, "r")
  local t = textutils.unserialize(f.readAll())
  f.close()
  return type(t) == "table" and t or {}
end

local function lireOrdres() return lireTable(FICHIER_ORDRES) end

local function ecrireOrdres()
  local f = fs.open(FICHIER_ORDRES .. ".tmp", "w")
  f.write(textutils.serialize(ordres))
  f.close()
  if fs.exists(FICHIER_ORDRES) then fs.delete(FICHIER_ORDRES) end
  fs.move(FICHIER_ORDRES .. ".tmp", FICHIER_ORDRES)
end

-- Cherche un modem sans fil (ou ender) et ouvre rednet dessus.
local function chercherModem()
  local m = peripheral.find("modem", function(_, p) return p.isWireless() end)
  if not m then
    if modem then pcall(rednet.unhost, PROTOCOLE) end
    modem = nil
    return false
  end
  local nom = peripheral.getName(m)
  if modem ~= nom then
    rednet.open(nom)
    pcall(rednet.host, PROTOCOLE, NOM_HOTE)      -- une annonce refusee n'arrete pas le central
    modem = nom
  end
  return true
end

local function duree(ms)
  local s = math.floor(ms / 1000)
  if s < 60 then return s .. " s" end
  if s < 3600 then return math.floor(s / 60) .. " min" end
  return ("%d h %02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60))
end

-- Nom a montrer. Une tortue que la pionniere n'a pas (encore) nommee garde le
-- sien, sans l'ancien suffixe « -12 » (numero d'ordinateur).
local function nomDe(id)
  local t = registre[id] or {}
  return noms.ids[id] or ((t.label or t.role or "?"):gsub("%-%d+$", ""))
end

local function parNom(liste)
  table.sort(liste, function(a, b)
    local na, nb = nomDe(a), nomDe(b)
    if na ~= nb then return na < nb end
    return a < b
  end)
  return liste
end

local function listeNoms(liste)
  local t = {}
  for i, id in ipairs(parNom(liste)) do t[i] = nomDe(id) end
  return table.concat(t, ", ")
end

local function afficher()
  term.clear()
  term.setCursorPos(1, 1)
  local larg = term.getSize()
  print("Ordinateur central" .. (noms.numero and (" : central" .. noms.numero) or ""))
  print(("En marche depuis %s"):format(duree(maintenant() - depart)))
  if modem then
    print("Modem : " .. modem .. " (rednet ouvert)")
  else
    print("Modem : aucun. En attente d'un modem sans fil")
    print("(perle de l'Ender) pour parler aux tortues.")
  end
  print(string.rep("-", larg))
  local ids = {}
  for id in pairs(registre) do ids[#ids + 1] = id end
  parNom(ids)
  if #ids == 0 then
    print("Aucune tortue enregistree.")
  else
    local muettes = 0
    for _, t in pairs(registre) do
      if maintenant() - (t.vu or 0) > SILENCE_MAX * 1000 then muettes = muettes + 1 end
    end
    print(("Tortues : %d, dont %d muette(s)"):format(#ids, muettes))
    for _, id in ipairs(ids) do
      local t = registre[id]
      local age = maintenant() - (t.vu or 0)
      local muette = age > SILENCE_MAX * 1000
      local pos = t.x and ("[%d,%d,%d]"):format(t.x, t.y or 0, t.z or 0) or ""
      local carb = t.carburant and (" carb " .. tostring(t.carburant)) or ""
      print(("%s %s %s%s"):format(nomDe(id), t.mode or "", pos, carb):sub(1, larg))
      -- l'ordre en attente s'ajoute juste apres l'anciennete : il ne cache
      -- ni « MUETTE » ni le dernier message (coupe en fin de ligne)
      local ordre = ""
      if ordres[id] then
        ordre = " | MAJ " .. (ordres[id].erreur and ("echec : " .. ordres[id].erreur) or "en attente")
      elseif t.majInfo then
        ordre = " | " .. t.majInfo
      end
      local suite = muette and ("  MUETTE depuis " .. duree(age) .. ordre)
        or ("  il y a " .. duree(age) .. ordre .. (t.message and (" : " .. t.message) or ""))
      print(suite:sub(1, larg))
    end
  end
  -- ligne de commande, tout en bas
  local _, haut = term.getSize()
  if retour ~= "" then
    term.setCursorPos(1, haut - 1)
    term.write(retour:sub(1, larg))
  end
  term.setCursorPos(1, haut)
  term.write(("> " .. saisie):sub(-larg))
end

-- Tortues visees par une commande : « tout », un nom (« bucheronne1 »), ou un
-- bout du nom ou du role (« mineuse »). Renvoie la liste des numeros d'ordinateur.
local function cibles(texte)
  local liste = {}
  if texte == "tout" then
    for id in pairs(registre) do liste[#liste + 1] = id end
  elseif tonumber(texte) then
    liste[1] = tonumber(texte)
  else
    for id in pairs(registre) do
      if nomDe(id) == texte then liste[#liste + 1] = id end
    end
    if #liste == 0 then
      for id, t in pairs(registre) do
        if nomDe(id):find(texte, 1, true) or t.role == texte then liste[#liste + 1] = id end
      end
    end
  end
  return parNom(liste)
end

local function commande(ligne)
  local mots = {}
  for m in ligne:gmatch("%S+") do mots[#mots + 1] = m end
  local cmd, cible, branche = mots[1], mots[2], mots[3]
  if not cmd then return end
  if (cmd ~= "maj" and cmd ~= "annuler") or not cible then
    retour = "maj <tortue|tout> [branche] / annuler <tortue|tout>"
    return
  end
  local liste = cibles(cible)
  if #liste == 0 then 
    local toutes = {}
    for id in pairs(registre) do toutes[#toutes + 1] = id end
    retour = ("Pas de %s ici : %s"):format(cible, listeNoms(toutes))
    return
  end
  for _, id in ipairs(liste) do
    if cmd == "maj" then
      ordres[id] = { ordre = "maj", branche = branche, prochain = 0 }
    else
      ordres[id] = nil
    end
  end
  ecrireOrdres()
  retour = (cmd == "maj" and "MAJ demandee : " or "Annule : ") .. listeNoms(liste)
end

-- Une pionniere dit a quelle base elle est, avec ses filles.
local function trier(id, msg)
  if type(msg.base) ~= "number" then return end
  local autre = msg.base ~= os.getComputerID() and msg.base or nil
  local change = false
  local function noter(n)
    if type(n) ~= "number" or ailleurs[n] == autre and not (autre and registre[n]) then return end
    ailleurs[n] = autre
    if autre then registre[n], ordres[n] = nil, nil end
    change = true
  end
  noter(id)
  for _, n in ipairs(type(msg.filles) == "table" and msg.filles or {}) do noter(n) end
  if not change then return end
  local f = fs.open(FICHIER_AILLEURS, "w")
  f.write(textutils.serialize(ailleurs))
  f.close()
  ecrireRegistre()
  ecrireOrdres()
end

-- Le central porte son nom aussi (central2).
local function seNommer()
  if noms.numero and os.setComputerLabel then os.setComputerLabel("central" .. noms.numero) end
end

-- Les noms que donne la pionniere de cette base.
local function noterNoms(msg)
  if msg.base ~= os.getComputerID() or type(msg.noms) ~= "table" or type(msg.numero) ~= "number" then return end
  local neufs = { numero = msg.numero, ids = {} }
  for nom, n in pairs(msg.noms) do
    if type(n) == "number" then neufs.ids[n] = tostring(nom) end
  end
  local pareil = neufs.numero == noms.numero
  for n, nom in pairs(neufs.ids) do pareil = pareil and noms.ids[n] == nom end
  for n in pairs(noms.ids) do pareil = pareil and neufs.ids[n] ~= nil end
  if pareil then return end
  noms = neufs
  local f = fs.open(FICHIER_NOMS, "w")
  f.write(textutils.serialize(noms))
  f.close()
  seNommer()
end

local function traiter(id, msg)
  if type(msg) ~= "table" then return end
  if msg.type == "etat" then trier(id, msg); noterNoms(msg) end
  if ailleurs[id] and (msg.type == "etat" or msg.type == "majResultat") then return end
  if msg.type == "etat" then
    local t = registre[id] or {}
    for _, k in ipairs({ "role", "label", "x", "y", "z", "dir", "carburant", "mode", "message" }) do
      if msg[k] ~= nil then t[k] = msg[k] end
    end
    t.message = msg.message
    t.vu = maintenant()
    registre[id] = t
    ecrireRegistre()
    local o = ordres[id]
    if o and maintenant() >= (o.prochain or 0) then
      o.prochain = maintenant() + DELAI_RENVOI * 1000
      ecrireOrdres()
      rednet.send(id, { type = "ordre", pour = id, ordre = o.ordre, branche = o.branche }, PROTOCOLE)
    elseif noms.ids[id] and msg.label ~= noms.ids[id] then
      rednet.send(id, { type = "ordre", pour = id, ordre = "nom", nom = noms.ids[id] }, PROTOCOLE)
    end
  elseif msg.type == "majResultat" then
    local t = registre[id] or {}
    local o = ordres[id]
    if msg.ok then
      ordres[id] = nil
      t.majInfo = (msg.changes or 0) > 0
        and ("maj OK %s (%d fichiers)"):format(tostring(msg.texte or ""), msg.changes)
        or ("deja a jour %s"):format(tostring(msg.texte or ""))
    else
      if o then
        o.erreur = tostring(msg.texte or "?")
        o.prochain = maintenant() + DELAI_ECHEC * 1000
      end
      t.majInfo = "maj ECHEC : " .. tostring(msg.texte or "?")
    end
    registre[id] = t
    ecrireRegistre()
    ecrireOrdres()
  elseif msg.type == "ping" then
    rednet.send(id, { type = "pong", central = os.getComputerID() }, PROTOCOLE)
  elseif msg.type == "registre" then
    rednet.send(id, { type = "registre", tortues = registre }, PROTOCOLE)
  end
end

registre = lireRegistre()
ordres = lireOrdres()
ailleurs = lireTable(FICHIER_AILLEURS)
noms = lireTable(FICHIER_NOMS)
noms.ids = type(noms.ids) == "table" and noms.ids or {}
seNommer()
chercherModem()
afficher()
local minuterie = os.startTimer(RAFRAICHIR)
while true do
  local ev = { os.pullEvent() }
  if ev[1] == "rednet_message" and ev[4] == PROTOCOLE then
    traiter(ev[2], ev[3])
    afficher()
  elseif ev[1] == "char" then
    saisie = saisie .. ev[2]
    afficher()
  elseif ev[1] == "key" and keys and ev[2] == keys.backspace then
    saisie = saisie:sub(1, -2)
    afficher()
  elseif ev[1] == "key" and keys and (ev[2] == keys.enter or ev[2] == keys.numPadEnter) then
    retour = ""
    commande(saisie)
    saisie = ""
    afficher()
  elseif ev[1] == "peripheral" or ev[1] == "peripheral_detach" then
    chercherModem()
    afficher()
  elseif ev[1] == "timer" and ev[2] == minuterie then
    afficher()
    minuterie = os.startTimer(RAFRAICHIR)
  end
end
