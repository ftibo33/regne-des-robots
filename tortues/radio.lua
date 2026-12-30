-- =====================================================================
--  radio.lua : liaison des tortues avec l'ordinateur central (rednet)
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Module commun, charge par les programmes des tortues :
--      local radio = dofile("/radio.lua")   (ou chargerRadio(), voir
--                                             pionniere.lua)
--      radio.equiper()                    equipe un modem sans fil porte
--      radio.etat({ role = ..., x = ..., mode = ... }, force)
--
--  Les etats partent en diffusion (rednet.broadcast) sur le protocole
--  « regne » : le central les note dans son registre. Rien de bloquant :
--  sans modem, ou sans central, la tortue continue son travail comme si
--  de rien n'etait.
--
--  Ordres du central (type « ordre », voir central.lua) : apres chaque etat,
--  la tortue ecoute 1 s la reponse du central. Le central n'envoie un ordre
--  qu'en reponse a un etat : une tortue qui n'ecoute pas en permanence (la
--  Chunky Turtle ne parle que toutes les 5 min) le recoit des qu'elle parle.
--  Ordre « maj » : telecharge les programmes (maj.lua), rend compte au
--  central, puis redemarre au prochain point sur (R.redemarrerSiMaj) : juste
--  apres une sauvegarde d'etat de la pionniere, entre deux pas de sommeil de
--  la bucheronne ou de la fermiere. Au redemarrage, startup.lua reprend le
--  chantier la ou il en etait.
--  Ordre « nom » : la tortue prend le nom donne (bucheronne2 : role et base).
-- =====================================================================

local R = {}
local PROTOCOLE = "regne"
local INTERVALLE = 30          -- secondes entre deux etats (sauf force)
-- Avec une Chunky Turtle (Advanced Peripherals) : pas de cote libre pour le
-- modem (pioche + controleur de chunks). Le modem reste dans l'inventaire ;
-- toutes les INTERVALLE_CHUNKY s, la tortue l'echange contre le controleur,
-- envoie son etat, puis remet le controleur (le chunk reste charge le reste
-- du temps). Le central tolere ces silences (SILENCE_MAX de central.lua).
local INTERVALLE_CHUNKY = 300
local MODEMS = {
  ["computercraft:wireless_modem_normal"] = true,
  ["computercraft:wireless_modem_advanced"] = true,
}

local ouvert = nil
local dernier = nil
local RECEPTION = 1              -- secondes d'ecoute de la reponse du central
local ROLES_MAJ = { pionniere = true, bucheronne = true, fermiere = true, mineuse = true,
  eclaireuse = true }
local ordreRecu = nil            -- ordre arrive, a executer apres l'envoi
local majPrete = false           -- fichiers mis a jour, redemarrage en attente

local function modemSansFil()
  if not (peripheral and peripheral.find) then return nil end
  local ok, m = pcall(peripheral.find, "modem", function(_, p)
    return p.isWireless and p.isWireless()
  end)
  if ok then return m end
  return nil
end

-- Ouvre rednet sur le modem sans fil equipe. Renvoie true si c'est fait.
function R.ouvrir()
  if not rednet then return false end
  local m = modemSansFil()
  if not m then ouvert = nil; return false end
  local nom = peripheral.getName(m)
  -- Un modem retire puis remis du meme cote (echange avec l'etabli ou le
  -- controleur de chunks) a le meme nom mais des canaux fermes : rednet.send
  -- ne dit rien et n'envoie rien. On demande donc au modem lui-meme.
  local deja = ouvert == nom
  if deja and rednet.isOpen then
    local ok, o = pcall(rednet.isOpen, nom)
    deja = ok and o == true
  end
  if not deja then
    if not pcall(rednet.open, nom) then return false end
    ouvert = nom
  end
  return true
end

-- Controleur de chunks : equipe, ou dans l'inventaire.
local function estChunk(it) return it and it.name and it.name:find("chunk", 1, true) ~= nil end
local function estModem(it) return it and MODEMS[it.name] == true end
-- Seul le modem ordinaire est equipe par une tortue : le modem Ender
-- (wireless_modem_advanced) est un bloc a poser (central, hotes GPS).
local function estModemNormal(it) return it and it.name == "computercraft:wireless_modem_normal" end
local function estEtabli(it) return it and it.name == "minecraft:crafting_table" end
-- Geo Scanner prete le temps d'un scan (voir K.avecScanner de pionniere.lua) :
-- apres un redemarrage en plein scan, le controleur de chunks le remplace.
local function estScanner(it) return it and it.name == "advancedperipherals:geo_scanner" end

local function slotDe(test)
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if test(d) then return s end
  end
end

-- "left" ou "right" : le cote dont l'amelioration verifie test, sinon nil.
local function coteDe(test)
  local g = turtle.getEquippedLeft and turtle.getEquippedLeft()
  local d = turtle.getEquippedRight and turtle.getEquippedRight()
  if test(g) then return "left" end
  if test(d) then return "right" end
end

local function equiperSur(cote, slot)
  local avant = turtle.getSelectedSlot and turtle.getSelectedSlot() or 1
  turtle.select(slot)
  local ok = (cote == "left" and turtle.equipLeft or turtle.equipRight)()
  turtle.select(avant)
  return ok
end

-- Cote ou equiper un objet : un cote libre, sinon un cote dont
-- l'amelioration est remplacable (test). Renvoie "left", "right" ou nil.
local function coteLibre(remplacable)
  local g = turtle.getEquippedLeft and turtle.getEquippedLeft()
  local d = turtle.getEquippedRight and turtle.getEquippedRight()
  if g == nil then return "left" end
  if d == nil then return "right" end
  if remplacable(g) then return "left" end
  if remplacable(d) then return "right" end
end

-- Chunky Turtle (controleur equipe) ?
function R.chunky() return turtle ~= nil and coteDe(estChunk) ~= nil end

-- Remet le controleur de chunks s'il est dans l'inventaire (apres un
-- echange ou la fabrication avec l'etabli) : a la place du modem ou de
-- l'etabli. Renvoie true s'il est equipe (ou s'il n'y en a pas a remettre).
function R.restaurer()
  if not turtle then return false end
  local slot = slotDe(estChunk)
  if not slot then return true end
  local cote = coteLibre(function(it) return estModem(it) or estEtabli(it) or estScanner(it) end)
  if not cote then return false end
  return equiperSur(cote, slot)
end

-- La tortue peut-elle parler au central : modem equipe, ou modem porte
-- avec un controleur de chunks (echange periodique) ?
function R.actif()
  if modemSansFil() ~= nil then return true end
  return turtle ~= nil and (coteDe(estChunk) ~= nil or slotDe(estChunk) ~= nil)
    and slotDe(estModemNormal) ~= nil
end

-- Echange le controleur contre le modem, appelle f() (envoi), puis
-- remet le controleur. Renvoie le resultat de f, ou false.
local function avecModem(f)
  local cote = coteDe(estChunk)
  local slot = slotDe(estModemNormal)
  if not (cote and slot) then return false end
  if not equiperSur(cote, slot) then return false end
  local res = false
  for _ = 1, 10 do
    if R.ouvrir() then res = f(); break end
    sleep(0.1)
  end
  R.restaurer()
  ouvert = nil
  return res
end

-- Equipe un modem sans fil porte dans l'inventaire : sur un cote libre,
-- sinon a la place de l'etabli (l'etabli retourne dans l'inventaire ; un
-- programme qui veut fabriquer le re-equipe, puis rappelle equiper()).
-- La pioche n'est jamais enlevee. Renvoie true si un modem est equipe.
function R.equiper()
  if not turtle then return false end
  R.restaurer()                 -- le controleur de chunks passe avant tout
  if R.chunky() then return slotDe(estModemNormal) ~= nil end
  if modemSansFil() then return R.ouvrir() end
  local slot
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if estModemNormal(d) then slot = s; break end
  end
  if not slot then return false end
  local g = turtle.getEquippedLeft and turtle.getEquippedLeft()
  local d = turtle.getEquippedRight and turtle.getEquippedRight()
  local equiper
  if g == nil then equiper = turtle.equipLeft
  elseif d == nil then equiper = turtle.equipRight
  elseif g.name == "minecraft:crafting_table" then equiper = turtle.equipLeft
  elseif d.name == "minecraft:crafting_table" then equiper = turtle.equipRight end
  if not equiper then return false end
  local avant = turtle.getSelectedSlot and turtle.getSelectedSlot() or 1
  turtle.select(slot)
  local ok = equiper()
  turtle.select(avant)
  if not ok then return false end
  for _ = 1, 10 do
    if R.ouvrir() then return true end
    sleep(0.1)
  end
  return false
end

-- Position de la tortue d'apres la constellation GPS de la base (hotes
-- poses par la pionniere), dans le repere de la base : x droite, y haut,
-- z devant, base en 0, 0, 0. Renvoie x, y, z entiers, ou nil sans modem
-- ou sans reponse. Avec une Chunky Turtle, echange le controleur contre le
-- modem le temps de la mesure (comme R.etat).
function R.localiser(delai)
  if not (turtle and gps and gps.locate) then return nil end
  local function mesurer()
    local x, y, z = gps.locate(delai or 2)
    if not x then return false end
    return { math.floor(x + 0.5), math.floor(y + 0.5), math.floor(z + 0.5) }
  end
  local res
  if modemSansFil() then res = mesurer()
  elseif R.chunky() then res = avecModem(mesurer) end
  if res then return res[1], res[2], res[3] end
  return nil
end

-- Diffuse un message et ecoute brievement la reponse du central : un ordre
-- (type « ordre », pour cette tortue) est garde dans ordreRecu.
local function emettre(msg, ecouter)
  local ok = pcall(rednet.broadcast, msg, PROTOCOLE)
  if ok and ecouter and rednet.receive then
    local moi = os.getComputerID and os.getComputerID()
    local fin = os.clock() + RECEPTION
    while true do
      local reste = fin - os.clock()
      if reste <= 0 then break end
      local okr, id, rep = pcall(rednet.receive, PROTOCOLE, reste)
      if not okr or not id then break end
      if type(rep) == "table" and rep.type == "ordre" and (rep.pour == nil or rep.pour == moi) then
        ordreRecu = rep
        break
      end
    end
  end
  return ok
end

-- Envoie un message : modem equipe, ou echange avec le controleur de chunks.
local function envoyerMsg(msg, ecouter)
  if turtle ~= nil and not modemSansFil() and R.chunky() then
    return avecModem(function() return emettre(msg, ecouter) end)
  end
  if not R.ouvrir() then return false end
  return emettre(msg, ecouter)
end

-- Envoie l'etat de la tortue au central : au plus toutes les INTERVALLE
-- secondes, sauf avec force = true (demarrage, fin de chantier...).
-- info : role, x, y, z, dir, mode, message... (tout est facultatif).
-- La reponse du central peut etre un ordre, execute juste apres l'envoi.
function R.etat(info, force)
  local t = os.clock()
  local chunky = turtle ~= nil and not modemSansFil() and R.chunky()
  local seuil = chunky and INTERVALLE_CHUNKY or INTERVALLE
  if not force and dernier and t - dernier < seuil then return false end
  local msg = { type = "etat", label = os.getComputerLabel and os.getComputerLabel() or nil }
  if turtle then msg.carburant = turtle.getFuelLevel() end
  for k, v in pairs(info or {}) do msg[k] = v end
  local res = envoyerMsg(msg, true)
  if res then dernier = t end
  if ordreRecu then
    local o = ordreRecu
    ordreRecu = nil
    pcall(R.executer, o, info)
  end
  return res
end

-- ---------------------------------------------------------------------
-- Ordre « maj » : mise a jour a distance
-- ---------------------------------------------------------------------
local function lireTexte(chemin)
  if not fs.exists(chemin) then return nil end
  local f = fs.open(chemin, "r")
  local s = f.readAll()
  f.close()
  return s
end

-- Role de la tortue : fichier /role (ecrit par maj), sinon celui de ses etats.
local function roleDe(info)
  local r = lireTexte("/role")
  r = r and r:match("^%s*(%S+)")
  if r then return r end
  return info and info.role
end

-- Execute un ordre du central. Pour « maj » : lance maj.lua (tout est
-- telecharge avant d'ecrire quoi que ce soit), lit son compte rendu dans
-- /maj_resultat (« ok <fichiers modifies> <version> » ou « echec <raison> »)
-- et le transmet au central. Des fichiers ont change : redemarrage au
-- prochain point sur. Rien n'a change : rien ne bouge.
function R.executer(o, info)
  if type(o) == "table" and o.ordre == "nom" then       -- le central donne a chacune son nom
    if type(o.nom) ~= "string" or not o.nom:match("^%a+%d+$") or not os.setComputerLabel then return false end
    os.setComputerLabel(o.nom)
    R.noterNom()
    return true
  end
  if type(o) ~= "table" or o.ordre ~= "maj" then return false end
  local function rapport(ok, changes, texte)
    envoyerMsg({ type = "majResultat", ok = ok, changes = changes, texte = texte,
      label = os.getComputerLabel and os.getComputerLabel() or nil }, false)
  end
  local role = roleDe(info)
  if not fs.exists("/maj.lua") then rapport(false, 0, "maj.lua absent") return false end
  if not (role and ROLES_MAJ[role]) then rapport(false, 0, "role inconnu : " .. tostring(role)) return false end
  if fs.exists("/maj_resultat") then fs.delete("/maj_resultat") end
  local ok, err = pcall(os.run, setmetatable({}, { __index = _G }), "/maj.lua", role, o.branche)
  local res = lireTexte("/maj_resultat") or ""
  local statut, n, version = res:match("^(%a+) (%d+) ?(%S*)")
  if not ok then rapport(false, 0, "erreur : " .. tostring(err)) return false end
  if statut ~= "ok" then
    rapport(false, 0, res:match("^echec (.*)") or "maj n'a pas rendu de compte rendu")
    return false
  end
  n = tonumber(n) or 0
  rapport(true, n, version)
  if n > 0 then majPrete = true end
  return true
end

-- Une mise a jour est installee et attend le redemarrage ?
function R.majPrete() return majPrete end

-- A appeler aux points surs (juste apres une sauvegarde d'etat) : si une
-- mise a jour attend, remet le controleur de chunks puis redemarre.
function R.redemarrerSiMaj()
  if not majPrete then return false end
  majPrete = false
  if turtle then R.restaurer() end
  print("Mise a jour installee : redemarrage.")
  sleep(1)
  os.reboot()
  return true
end

-- Dort `secondes` en envoyant un signe de vie toutes les PAS_VEILLE s
-- (le central declare muette une tortue sans nouvelles depuis 15 min, et la
-- bucheronne ou la fermiere dorment 15 a 30 min d'un coup). R.etat limite
-- deja les envois (30 s, ou 5 min avec une Chunky Turtle) : rien n'est ecrit
-- au journal, aucun deplacement, aucun carburant.
local PAS_VEILLE = 60
function R.dormir(secondes, info)
  local reste = secondes
  while reste > 0 do
    local t = math.min(PAS_VEILLE, reste)
    sleep(t)
    reste = reste - t
    if reste > 0 then pcall(R.etat, info) end
    R.redemarrerSiMaj()   -- mise a jour recue : point sur, la tortue dort
  end
end

-- ---------------------------------------------------------------------
-- Journal sur disque (bucheronne, fermiere : `<programme> journal [n]`).
-- Une ligne par message avec l'heure reelle et le jour du jeu, dans le
-- fichier « journal ». Borne en taille : au-dela de JOURNAL_MAX octets le
-- fichier devient « journal.old » (l'ancien est ecrase), soit ~2 x
-- JOURNAL_MAX au plus. Un message identique repete n'est ecrit qu'a sa 1re,
-- 2e, 10e, 100e... fois (« repete N fois »).
-- ---------------------------------------------------------------------
local JOURNAL = "journal"
local JOURNAL_MAX = 24000
local dernierMsg, repetes = nil, 0

function R.journal(pos, msg)
  if msg == dernierMsg then
    repetes = repetes + 1
    local p = 1
    while p < repetes do p = p * 10 end
    if p ~= repetes then return end
    msg = ("(repete %d fois) %s"):format(repetes + 1, msg)
  else
    dernierMsg, repetes = msg, 0
  end
  pcall(function()
    if fs.exists(JOURNAL) and fs.getSize(JOURNAL) > JOURNAL_MAX then
      if fs.exists(JOURNAL .. ".old") then fs.delete(JOURNAL .. ".old") end
      fs.move(JOURNAL, JOURNAL .. ".old")
    end
    local ok, heure = pcall(os.date, "%d/%m %H:%M:%S")
    local f = fs.open(JOURNAL, "a")
    if f then
      f.writeLine(("%s j%d %s %s"):format(ok and heure or "?", os.day(), pos, msg))
      f.close()
    end
  end)
end

-- Affiche les n dernieres lignes du journal (20 par defaut).
function R.afficherJournal(n)
  n = n or 20
  local lignes = {}
  for _, nom in ipairs({ JOURNAL .. ".old", JOURNAL }) do
    if fs.exists(nom) then
      local f = fs.open(nom, "r")
      while true do
        local l = f.readLine()
        if not l then break end
        lignes[#lignes + 1] = l
      end
      f.close()
    end
  end
  if #lignes == 0 then print("Journal vide.") return end
  for i = math.max(1, #lignes - n + 1), #lignes do print(lignes[i]) end
end

-- ---------------------------------------------------------------------
-- Jalons (`<programme> jalons`) : les grandes etapes de la partie, une ligne
-- datee par etape, ecrite la premiere fois seulement. Le fichier « jalons »
-- est separe du journal et n'a pas de rotation : comme les etapes sont en
-- nombre fixe, il reste petit. La date commence par l'annee pour que
-- outils/journaux.sh puisse trier les jalons de toutes les tortues.
--   R.jalon("GPS en place", "4 hotes")
--     -> 2026-12-25 09:10 j12 GPS en place (4 hotes)
-- L'etape est reconnue a son texte (sans parenthese) ; le detail peut varier.
-- ---------------------------------------------------------------------
local JALONS = "jalons"
local jalonsVus

local function lireJalons()
  local lignes = {}
  if fs.exists(JALONS) then
    local f = fs.open(JALONS, "r")
    while true do
      local l = f.readLine()
      if not l then break end
      lignes[#lignes + 1] = l
    end
    f.close()
  end
  return lignes
end

-- N'arrete jamais la tortue : si l'ecriture echoue (disque plein), l'etape
-- n'est pas retenue et sera notee la prochaine fois.
function R.jalon(texte, detail)
  pcall(function()
    if not jalonsVus then
      local vus = {}
      for _, l in ipairs(lireJalons()) do
        local t = l:match("^%S+ %S+ j%d+ (.+)$")
        if t then vus[t:match("^(.-) %(") or t] = true end
      end
      jalonsVus = vus
    end
    if jalonsVus[texte] then return end
    local ok, heure = pcall(os.date, "%Y-%m-%d %H:%M")
    local f = fs.open(JALONS, "a")
    if not f then return end
    f.writeLine(("%s j%d %s%s"):format(ok and heure or "? ?", os.day(), texte,
      detail and (" (" .. detail .. ")") or ""))
    f.close()
    jalonsVus[texte] = true
  end)
end

-- Nom de la tortue (`label set ...`) recopie dans le fichier « nom » : le jeu ne
-- le range pas dans le dossier de l'ordinateur, et outils/journaux.sh en a
-- besoin pour distinguer deux tortues du meme role (deux bases).
function R.noterNom()
  pcall(function()
    local nom = os.getComputerLabel and os.getComputerLabel()
    if not nom or lireTexte("/nom") == nom then return end
    local f = fs.open("/nom", "w")
    if not f then return end
    f.write(nom)
    f.close()
  end)
end
R.noterNom()

function R.afficherJalons()
  local lignes = lireJalons()
  if #lignes == 0 then print("Aucun jalon pour l'instant.") end
  for _, l in ipairs(lignes) do print(l) end
end

return R
