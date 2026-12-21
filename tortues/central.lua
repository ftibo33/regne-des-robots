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
--    - repond aux messages « ping » et « registre ».
--  Le registre a besoin d'un modem sans fil (perle de l'Ender) : sans
--  modem, il attend et le detecte des qu'on en pose un.
--
--  Protocole rednet « regne » (tables) :
--    { type = "etat", role = "pionniere", x =, y =, z =, carburant =, mode = }
--    { type = "ping" }      -> { type = "pong", central = <id> }
--    { type = "registre" }  -> { type = "registre", tortues = {...} }
--  Le central s'annonce avec rednet.host("regne", "central") : une tortue
--  le trouve avec rednet.lookup("regne", "central").
-- =====================================================================

local PROTOCOLE = "regne"
local NOM_HOTE = "central"
local FICHIER_REGISTRE = "registre"
local SILENCE_MAX = 900         -- secondes sans nouvelles = tortue muette (la pionniere
                                -- Chunky ne parle que toutes les 5 min)
local RAFRAICHIR = 5            -- secondes entre deux affichages

local registre = {}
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
    rednet.host(PROTOCOLE, NOM_HOTE)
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

local function afficher()
  term.clear()
  term.setCursorPos(1, 1)
  local larg = term.getSize()
  print(("Ordinateur central #%d"):format(os.getComputerID()))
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
  table.sort(ids)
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
      print(("#%d %s %s %s%s"):format(id, t.label or t.role or "?", t.mode or "", pos, carb):sub(1, larg))
      local suite = muette and ("  MUETTE depuis " .. duree(age))
        or ("  il y a " .. duree(age) .. (t.message and (" : " .. t.message) or ""))
      print(suite:sub(1, larg))
    end
  end
end

local function traiter(id, msg)
  if type(msg) ~= "table" then return end
  if msg.type == "etat" then
    local t = registre[id] or {}
    for _, k in ipairs({ "role", "label", "x", "y", "z", "dir", "carburant", "mode", "message" }) do
      if msg[k] ~= nil then t[k] = msg[k] end
    end
    t.message = msg.message
    t.vu = maintenant()
    registre[id] = t
    ecrireRegistre()
  elseif msg.type == "ping" then
    rednet.send(id, { type = "pong", central = os.getComputerID() }, PROTOCOLE)
  elseif msg.type == "registre" then
    rednet.send(id, { type = "registre", tortues = registre }, PROTOCOLE)
  end
end

registre = lireRegistre()
chercherModem()
afficher()
local minuterie = os.startTimer(RAFRAICHIR)
while true do
  local ev = { os.pullEvent() }
  if ev[1] == "rednet_message" and ev[4] == PROTOCOLE then
    traiter(ev[2], ev[3])
    afficher()
  elseif ev[1] == "peripheral" or ev[1] == "peripheral_detach" then
    chercherModem()
    afficher()
  elseif ev[1] == "timer" and ev[2] == minuterie then
    afficher()
    minuterie = os.startTimer(RAFRAICHIR)
  end
end
