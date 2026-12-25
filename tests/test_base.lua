-- Tests de `pionniere base` : mise en place complete puis galeries sans fin.
-- Lancer depuis la racine du depot : lua tests/test_base.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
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

-- Copie du programme avec un reseau minuscule (tunnel 3, branches 2),
-- pour voir le prolongement sans attendre des heures de simulation.
local PROG = os.tmpname() .. "_pionniere.lua"
do
  local t = lireFichier("tortues/pionniere.lua")
  local n1, n2
  t, n1 = t:gsub("K%.GALERIE_TUNNEL = 60", "K.GALERIE_TUNNEL = 3")
  t, n2 = t:gsub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = 2")
  assert(n1 == 1 and n2 == 1, "reglages des galeries introuvables")
  local f = assert(io.open(PROG, "w")); f:write(t); f:close()
end

-- Prairie : herbe en y=-1, terre jusqu'a -4, pierre, roche-mere a -41.
-- Du fer et du diamant au niveau des galeries (-35), sur les flancs.
local function monde(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:sand", 128 },
  { "minecraft:oak_log", 32 }, { "minecraft:redstone", 5 },
  { "computercraft:disk", 1 }, { "minecraft:ender_pearl", 3 },
  { "endertendril:ender_tendril_seed", 4 }, { "minecraft:oak_sapling", 16 },
}

local function base()
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  S.carbu.inv[2] = { name = "minecraft:coal", count = 64 }
  S.carbu.inv[3] = { name = "minecraft:coal", count = 64 }
  -- KIT_DEPOT=1 : tout le kit au coffre de depot (rien dans la tortue)
  local slot = 1
  for _, it in ipairs(KIT) do
    if os.getenv("KIT_DEPOT") then
      S.depot.inv[slot] = { name = it[1], count = it[2] }; slot = slot + 1
    else
      S.ajouter(it[1], it[2])
    end
  end
  for _, n in ipairs({ "radio.lua", "central.lua", "maj.lua", "fermiere.lua", "bucheronne.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
  return S
end

local function usine(S)
  local u = S.textutils.unserialize(lireFichier(S.dossier .. "/usine") or "nil")
  return u or {}
end

print("1. base : central, puis bucheronne puis fermiere, puis galeries sans fin")
local S = base()
local ordre, tunnels = {}, {}
local function nbTunnels() local n = 0 for _ in pairs(tunnels) do n = n + 1 end return n end
do
  local ok, err = true, nil
  local pris = false
  for tour = 1, 60 do
    S.limiteActions = S.actions + 4000
    if tour == 1 then ok, err = sim.lancer(S, PROG, "base")
    else ok, err = sim.lancer(S, PROG, "reprendre") end
    if tour == 1 then
      verifier(not ok and err == "REDEMARRAGE_SIMULE", "ne s'arrete pas toute seule (boucle sans fin)")
    end
    local u = usine(S)
    for _, r in ipairs({ "fermiere", "bucheronne" }) do
      if u.roles and u.roles[r] and not ordre[r] then ordre[r] = tour; ordre[#ordre + 1] = r end
    end
    -- la tortue neuve quitte le berceau (ce que fait le vrai jeu)
    local b = S.bloc(0, 0, -4)
    if b and u.roles and not (u.roles.fermiere and u.roles.bucheronne) then S.poser(0, 0, -4, nil) end
    local e = S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
    if e and e.tunnel then tunnels[e.tunnel] = true end
    if os.getenv("DBG") then print(tour, e and e.tunnel, e and e.etape, e and e.mode, S.t.x, S.t.y, S.t.z) end
    -- le fer et les diamants arrivent "par la mine" : on les met au depot
    if tour == 2 and not u.roles then
      S.depot.inv[20] = { name = "minecraft:iron_ingot", count = 14 }
      S.depot.inv[21] = { name = "minecraft:diamond", count = 6 }
      S.depot.inv[22] = { name = "minecraft:oak_sapling", count = 16 }
      S.depot.inv[23] = { name = "minecraft:dirt", count = 8 }
      S.depot.inv[24] = { name = "minecraft:redstone", count = 4 }
    end
    if nbTunnels() >= 3 and ordre.fermiere and ordre.bucheronne then break end
  end
end
local c = S.textutils.unserialize(lireFichier(S.dossier .. "/base_central") or "nil") or {}
verifier(c.ordi and c.modem, "ordinateur central et modem poses")
verifier(S.bloc(0, 0, -2) and S.bloc(0, 0, -2).allume, "central allume")
verifier(ordre[1] == "bucheronne" and ordre[2] == "fermiere", "bucheronne puis fermiere : " .. table.concat(ordre, ", "))
local u = usine(S)
verifier(u.nees == 2, "2 tortues fabriquees, pas plus (" .. tostring(u.nees) .. ")")
verifier(nbTunnels() >= 3, "tunnel prolonge (3 -> 6 -> 9...) quand le reseau est epuise")
local e = S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
verifier(e and e.infini and e.plan == "galeries", "toujours en galeries (sans fin)")
verifier(S.fs.exists("startup.lua"), "reprise automatique au demarrage")

-- une ligne par grande etape, malgre les nombreux redemarrages
do
  local j = lireFichier(S.dossier .. "/jalons") or ""
  for _, etape in ipairs({ "Debut de la base", "Atelier pret", "Ordinateur central pose", "Modem du central pose",
    "Premier puits termine", "Naissance : bucheronne", "Naissance : fermiere" }) do
    local _, n = j:gsub(etape:gsub("%p", "%%%0"), "")
    verifier(n == 1, "jalon : " .. etape .. " (" .. n .. ")")
  end
end

print("2. reprise : etape deja faite sautee, pas de doublon")
do
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  verifier(usine(S).nees == 2, "toujours 2 tortues apres une reprise")
end

print("3. commande refusee si un chantier est en cours")
do
  local ok = sim.lancer(S, PROG, "base")
  local dernier = S.sortie[#S.sortie] or ""
  verifier(tostring(dernier):find("deja en cours") ~= nil or tostring(S.sortie[#S.sortie - 1]):find("deja en cours") ~= nil,
    "message 'chantier deja en cours'")
end

os.remove(PROG)
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
