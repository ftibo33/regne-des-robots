-- maj : met a jour les programmes de la tortue depuis GitHub.
--
-- Usage :
--   maj                      met a jour (role memorise, sinon pionniere)
--   maj <role>               change de role puis met a jour
--   maj <role> <branche>     prend les fichiers d'une branche (pour tester)
--   maj disquette [role]     prepare une disquette d'installation
--   maj roles                liste les roles du manifeste
--
-- Premiere installation, une seule commande :
--   wget run https://raw.githubusercontent.com/ftibo33/regne-des-robots/main/tortues/maj.lua pionniere
--
-- La liste des fichiers vient de tortues/manifeste.lua dans le depot.
-- Tout est telecharge AVANT d'ecrire quoi que ce soit : si un fichier
-- manque, rien n'est modifie. startup.lua et les fichiers etat_* ne sont
-- jamais touches, donc un chantier en cours reprend normalement.
--
-- Compte rendu : a la fin, le fichier /maj_resultat contient « ok <n> <version> »
-- (n fichiers mis a jour) ou « echec <raison> ». radio.lua le lit quand le
-- central ordonne la mise a jour a distance (ordre « maj »).

local DEPOT = "ftibo33/regne-des-robots"
local BRANCHE_DEFAUT = "main"
local ROLE_DEFAUT = "pionniere"
local MANIFESTE = "tortues/manifeste.lua"
local FICHIER_ROLE = "/role"  -- role memorise de la tortue
local FICHIER_RESULTAT = "/maj_resultat"

-- Compte rendu de la mise a jour (lu par radio.lua).
local function compteRendu(texte)
  local f = fs.open(FICHIER_RESULTAT, "w")
  if f then f.write(texte); f.close() end
end

-- Fichiers que maj ne doit jamais ecraser.
local function protege(dest)
  local nom = fs.getName(dest)
  return nom == "startup.lua" or nom == "startup" or nom == "role"
    or nom:sub(1, 5) == "etat_"
end

local function lireFichier(chemin)
  if not fs.exists(chemin) then return nil end
  local f = fs.open(chemin, "rb")
  local s = f.readAll()
  f.close()
  return s
end

-- Ecrit via un fichier temporaire : un arret en pleine ecriture ne laisse
-- pas un programme a moitie ecrit. pionniere.lua depasse 490 000 octets et le
-- disque d'une tortue en a 1 000 000 : quand l'ancien et le nouveau ne tiennent
-- pas ensemble, l'ancien est retire d'abord (le nouveau est deja en memoire).
local function ecrireFichier(chemin, contenu)
  local tmp = chemin .. ".maj"
  if fs.exists(tmp) then fs.delete(tmp) end      -- reste d'une mise a jour ratee
  local ok, libre = pcall(fs.getFreeSpace, chemin)
  if ok and type(libre) == "number" and libre < #contenu + 2000 and fs.exists(chemin) then
    fs.delete(chemin)
  end
  local f = fs.open(tmp, "wb")
  f.write(contenu)
  f.close()
  if fs.exists(chemin) then fs.delete(chemin) end
  fs.move(tmp, chemin)
end

local function telecharger(url)
  local rep, err = http.get(url, nil, true)
  if not rep then return nil, err end
  local code = rep.getResponseCode()
  local corps = rep.readAll()
  rep.close()
  if code ~= 200 then return nil, "code HTTP " .. tostring(code) end
  return corps
end

-- Cherche le numero du dernier commit de la branche. Telecharger par
-- numero de commit evite le cache de 5 minutes de GitHub et garantit que
-- tous les fichiers viennent de la meme version. En cas d'echec (limite
-- de l'API atteinte, par exemple), on se rabat sur le nom de la branche.
local function dernierCommit(branche)
  local ok, rep = pcall(http.get,
    "https://api.github.com/repos/" .. DEPOT .. "/commits/" .. branche,
    { ["Accept"] = "application/vnd.github.sha" })
  if not ok or not rep then return nil end
  local code = rep.getResponseCode()
  local sha = rep.readAll()
  rep.close()
  if code == 200 and sha and sha:match("^%x+$") and #sha == 40 then return sha end
  return nil
end

local function urlBrute(ref, source)
  return "https://raw.githubusercontent.com/" .. DEPOT .. "/" .. ref .. "/" .. source
end

local function chargerManifeste(ref)
  local texte, err = telecharger(urlBrute(ref, MANIFESTE))
  if not texte then return nil, "manifeste introuvable (" .. tostring(err) .. ")" end
  local m = textutils.unserialize(texte)
  if type(m) ~= "table" or type(m.roles) ~= "table" then
    return nil, "manifeste illisible"
  end
  return m
end

local function roleMemorise()
  local r = lireFichier(FICHIER_ROLE)
  if r then r = r:match("^%s*(%S+)") end
  return r
end

local function preparerDisquette(role)
  local drive = peripheral.find("drive")
  local chemin = drive and drive.getMountPath and drive.getMountPath()
  if not chemin then
    print("Il faut un lecteur de disquette avec une disquette.")
    return false
  end
  local moi = shell and shell.getRunningProgram() or "maj.lua"
  local code = lireFichier("/" .. moi) or lireFichier("/maj.lua")
  if not code then
    print("Je ne trouve pas maj.lua sur cette tortue.")
    return false
  end
  ecrireFichier(fs.combine(chemin, "maj.lua"), code)
  ecrireFichier(fs.combine(chemin, "startup.lua"), ([[
-- Installe les programmes d'une nouvelle tortue (role %s).
-- Ne fait rien si la tortue a deja son role.
if not fs.exists("/role") then
  shell.run("/%s/maj.lua", "%s")
end
]]):format(role, chemin, role))
  if drive.setDiskLabel then pcall(drive.setDiskLabel, "maj " .. role) end
  print(("Disquette prete dans %s (role %s)."):format(chemin, role))
  print("Une tortue neuve a cote du lecteur l'installera au demarrage.")
  return true
end

-- Programme principal ----------------------------------------------------

if not http then
  print("Le HTTP est desactive (config computercraft-server.toml).")
  compteRendu("echec HTTP desactive")
  return
end

local args = { ... }

if args[1] == "disquette" then
  preparerDisquette(args[2] or roleMemorise() or ROLE_DEFAUT)
  return
end

local listerRoles = args[1] == "roles"
local role = (not listerRoles and args[1]) or roleMemorise() or ROLE_DEFAUT
local branche = args[2] or BRANCHE_DEFAUT

local sha = dernierCommit(branche)
local ref = sha or branche
if sha then
  print(("Version %s (%s)"):format(sha:sub(1, 7), branche))
else
  print("Version : derniere de " .. branche .. " (cache GitHub possible)")
end

local manifeste, err = chargerManifeste(ref)
if not manifeste then print("Echec : " .. err) compteRendu("echec " .. err) return end

if listerRoles then
  local noms = {}
  for nom in pairs(manifeste.roles) do noms[#noms + 1] = nom end
  table.sort(noms)
  print("Roles : " .. table.concat(noms, ", "))
  return
end

-- « maj bucheronne2 » tape sur la tortue : le numero de la base ne compte pas
local sansNumero = role:match("^(%a+)%d+$")
if sansNumero and not manifeste.roles[role] then role = sansNumero end

if not manifeste.roles[role] then
  print("Role inconnu : " .. role)
  print("Tape 'maj roles' pour la liste.")
  compteRendu("echec role inconnu : " .. role)
  return
end

local liste = {}
for _, groupe in ipairs({ manifeste.communs or {}, manifeste.roles[role] }) do
  for _, f in ipairs(groupe) do liste[#liste + 1] = f end
end

-- 1. Tout telecharger en memoire.
local recus = {}
for _, f in ipairs(liste) do
  local dest = "/" .. fs.combine("", f.dest)
  if protege(dest) then
    print("Refuse (fichier protege) : " .. f.dest)
  else
    local contenu, e = telecharger(urlBrute(ref, f.source))
    if not contenu then
      print(("Echec sur %s : %s"):format(f.source, tostring(e)))
      print("Rien n'a ete modifie.")
      compteRendu(("echec %s : %s"):format(f.source, tostring(e)))
      return
    end
    recus[#recus + 1] = { dest = dest, contenu = contenu }
  end
end

-- 2. Ecrire seulement ce qui a change.
local changes = 0
for _, r in ipairs(recus) do
  if lireFichier(r.dest) ~= r.contenu then
    ecrireFichier(r.dest, r.contenu)
    print("  mis a jour : " .. r.dest)
    changes = changes + 1
  else
    print("  inchange   : " .. r.dest)
  end
end

if roleMemorise() ~= role then
  ecrireFichier(FICHIER_ROLE, role .. "\n")
  print("Role memorise : " .. role)
end
print(("Termine : %d fichier(s) mis a jour."):format(changes))
compteRendu(("ok %d %s"):format(changes, sha and sha:sub(1, 7) or ref))
