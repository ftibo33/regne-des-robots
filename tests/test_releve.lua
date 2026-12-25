-- Tests de la relève : l'usine fabrique la mineuse nomade (coffre Ender +
-- contrôleur de chunks donnes), elle s'oriente avec le lecteur et creuse a
-- l'oppose, et la pionniere devient gardienne (coffre jumeau, charbon en tete).
-- Lancer depuis la racine du depot : lua tests/test_releve.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function lireFichier(chemin)
  local f = io.open(chemin, "r")
  if not f then return nil end
  local t = f:read("a"); f:close(); return t
end
local function nb(inv, nom)
  local n = 0
  for _, it in pairs(inv or {}) do if it and it.name == nom then n = n + it.count end end
  return n
end

local PROG = os.tmpname() .. "_pionniere.lua"
do
  local t = lireFichier("tortues/pionniere.lua")
  local function sub(a, b)
    local n
    t, n = t:gsub(a, b)
    assert(n == 1, "reglage introuvable : " .. a)
  end
  sub("K%.GALERIE_BRANCHE = 24", "K.GALERIE_BRANCHE = 2")
  sub("K%.LIMITE_BRAS = 120", "K.LIMITE_BRAS = 9")
  sub("K%.RALLONGE_BRAS = 60", "K.RALLONGE_BRAS = 3")
  sub("K%.NIVEAU_MAX_ARRIERE = %-16", "K.NIVEAU_MAX_ARRIERE = -2")
  sub("K%.ECART_HAUT = 81", "K.ECART_HAUT = 10")
  sub("K%.ECART_OR = 41", "K.ECART_OR = 5")
  sub("K%.ECART_HAUT_NOMADE = 69", "K.ECART_HAUT_NOMADE = 10")
  sub("K%.ECART_OR_NOMADE = 37", "K.ECART_OR_NOMADE = 5")
  sub("K%.ETAPES_ALTERNE = 600", "K.ETAPES_ALTERNE = 100000")
  local f = assert(io.open(PROG, "w")); f:write(t); f:close()
end

local function monde(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

print("1. l'usine fabrique la mineuse : coffre Ender et controleur de chunks donnes")
do
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  S.carbu.inv[2] = { name = "minecraft:coal", count = 64 }
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
      { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 64 }, { "minecraft:sand", 64 },
      { "minecraft:oak_log", 32 }, { "minecraft:redstone", 5 }, { "computercraft:disk", 1 },
      { "minecraft:ender_pearl", 1 }, { "enderstorage:ender_chest", 2 } }) do
    S.ajouter(it[1], it[2])
  end
  S.tortue.gauche = "advancedperipherals:chunk_controller"
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
  local ok, err = sim.lancer(S, PROG, "central")
  assert(ok, tostring(err))
  S.depot.inv[20] = { name = "minecraft:iron_ingot", count = 7 }
  S.depot.inv[21] = { name = "minecraft:diamond", count = 3 }
  S.casse = nil
  ok, err = sim.lancer(S, PROG, "tortue", "mineuse")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local t = S.bloc(0, 0, -4)
  verifier(t and t.name == "computercraft:turtle_normal" and t.allume, "tortue posee et allumee dans le berceau")
  verifier(t and nb(t.inv, "enderstorage:ender_chest") == 1, "1 coffre Ender donne a la mineuse")
  verifier(t and nb(t.inv, "advancedperipherals:chunk_controller") == 1, "son controleur de chunks cede a la mineuse")
  verifier(S.tortue.gauche ~= "advancedperipherals:chunk_controller", "la pionniere ne le porte plus")
  verifier(nb(S.tortue.inv, "enderstorage:ender_chest") + nb(S.depot.inv, "enderstorage:ender_chest") == 1, "le 2e coffre Ender (jumeau) reste sur elle ou au depot")
  verifier((lireFichier(S.dossier .. "/disk/role_tortue") or ""):find("mineuse") ~= nil, "role mineuse sur la disquette")
  verifier(lireFichier(S.dossier .. "/disk/mineuse.lua") == lireFichier("tortues/mineuse.lua"), "mineuse.lua sur la disquette")
  verifier(not S.casse, "rien de protege casse")
end

print("2. la mineuse neuve s'oriente avec le lecteur et creuse a l'oppose")
for _, cas in ipairs({ { nom = "lecteur derriere", dx = 0, dz = -1, puits = { 0, 1 } },
                       { nom = "lecteur a droite", dx = 1, dz = 0, puits = { -1, 0 } } }) do
  local S = sim.nouveau({ fuel = 2000, monde = monde })
  S.poser(cas.dx, 0, cas.dz, { name = "computercraft:disk_drive", inv = {}, taille = 1 })
  S.ajouter("enderstorage:ender_chest", 1)
  S.ajouter("minecraft:coal", 16)
  os.execute(("cp tortues/radio.lua tortues/maj.lua %s/"):format(S.dossier))
  local f = io.open(S.dossier .. "/role", "w"); f:write("mineuse\n"); f:close()
  S.limiteActions = S.actions + 1200
  sim.lancer(S, PROG, "mineuse")
  local e = S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
  verifier(e and e.nomade and e.sansBase and e.role == "mineuse", cas.nom .. " : etat nomade sans base")
  local px, pz = cas.puits[1], cas.puits[2]
  local b = S.bloc(px, -2, pz)
  verifier(b == nil or b == false, cas.nom .. " : puits creuse du cote oppose au lecteur")
  verifier(S.bloc(cas.dx, 0, cas.dz) and S.bloc(cas.dx, 0, cas.dz).name == "computercraft:disk_drive", cas.nom .. " : lecteur intact")
  verifier(S.tortue.y < -1, cas.nom .. " : elle descend (y " .. S.tortue.y .. ")")
  local vu = false
  for _, r in ipairs(S.radio or {}) do if r.msg.role == "mineuse" then vu = true end end
  S.tortue.gauche = nil
end

print("3. la pionniere devient gardienne : coffre jumeau, charbon en tete, stock vide")
do
  local S = sim.nouveau({ fuel = 3000, monde = monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  for _, it in ipairs({ { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
      { "minecraft:crafting_table", 1 }, { "minecraft:sand", 128 }, { "minecraft:oak_log", 32 },
      { "minecraft:redstone", 5 }, { "computercraft:disk", 1 }, { "minecraft:ender_pearl", 4 },
      { "endertendril:ender_tendril_seed", 4 }, { "minecraft:oak_sapling", 16 },
      { "enderstorage:ender_chest", 1 } }) do S.ajouter(it[1], it[2]) end
  S.ajouter("minecraft:diamond", 3)
  for _, n in ipairs({ "central.lua", "maj.lua", "radio.lua", "fermiere.lua", "bucheronne.lua", "mineuse.lua" }) do
    os.execute(("cp tortues/%s %s/%s"):format(n, S.dossier, n))
  end
  S.reglages = { RAYON_SABLE = 6, PAROIS = false }
  -- la mineuse est deja nee : des qu'elle rentre, la pionniere reste
  local f = io.open(S.dossier .. "/usine", "w")
  f:write(S.textutils.serialize({ roles = { bucheronne = 1, fermiere = 2, mineuse = 3 }, nees = 3 })); f:close()
  S.ender = { [1] = { name = "minecraft:diamond", count = 5 }, [2] = { name = "minecraft:raw_iron", count = 9 },
    [3] = { name = "minecraft:coal", count = 3 } }
  local e, g
  for tour = 1, 90 do
    S.limiteActions = S.actions + 3000
    if tour == 1 then sim.lancer(S, PROG, "base") else sim.lancer(S, PROG, "reprendre") end
    e = S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
    if e and e.gardienne and e.jumeau then g = true break end
  end
  S.limiteActions = S.actions + 3000   -- laisse finir le service en cours
  sim.lancer(S, PROG, "reprendre")
  verifier(g, "elle devient gardienne et pose le coffre jumeau")
  local b = S.bloc(0, 0, -5)
  verifier(b and b.name == "enderstorage:ender_chest", "jumeau en (0, 0, -5)")
  verifier(S.ender[1] and S.ender[1].name == "minecraft:coal" and S.ender[1].count > 3, "charbon EN TETE du coffre")
  verifier(nb(S.ender, "minecraft:diamond") == 0 and nb(S.ender, "minecraft:raw_iron") == 0, "le stock du coffre a ete vide")
  local tout = nb(S.depot.inv, "minecraft:diamond") + nb(S.tampon.inv, "minecraft:diamond")
  verifier(tout >= 5, "les diamants sont au depot (" .. tout .. ")")
  local fer = 0
  for _, inv in ipairs({ S.depot.inv, S.tampon.inv }) do
    fer = fer + nb(inv, "minecraft:raw_iron") + nb(inv, "minecraft:iron_ingot")
  end
  for _, bl in pairs(S.blocs) do
    if bl and bl.name == "minecraft:furnace" then
      fer = fer + nb(bl.inv, "minecraft:raw_iron") + nb(bl.inv, "minecraft:iron_ingot")
    end
  end
  verifier(fer >= 9, "le fer est au depot, a cuire ou cuit (" .. fer .. ")")
  -- Geo Scanner pas fait et redstone trop basse (5) : le fond passe avant l'or
  -- (decision de Frank, 23 dec.) -> aucune cobblestone (profond)
  verifier(nb(S.ender, "minecraft:cobblestone") == 0, "voeu : redstone du scanner manquante, fond d'abord")
  S.depot.inv[22] = { name = "minecraft:redstone", count = 64 }
  for _ = 1, 3 do
    if nb(S.ender, "minecraft:cobblestone") == 2 then break end
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
  end
  -- toutes les tortues de base sont faites : l'or du GPS passe avant la
  -- reserve de fer -> deux cobblestones (niveau de l'or)
  verifier(nb(S.ender, "minecraft:cobblestone") == 2, "voeu : GPS sans or, deux cobblestones (avant la reserve de fer)")
  -- de l'or au depot : reste la reserve de fer -> une cobblestone (niveau haut)
  S.depot.inv[25] = { name = "minecraft:gold_ingot", count = 64 }
  S.depot.inv[24] = { name = "minecraft:gold_ingot", count = 64 }
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  verifier(nb(S.ender, "minecraft:cobblestone") == 1, "voeu : peu de fer, une cobblestone dans le jumeau")
  -- l'or repart (haut -> or) avec l'ancienne cobblestone deja dans le coffre :
  -- le voeu doit bien passer a deux
  S.depot.inv[25] = nil
  S.depot.inv[24] = nil
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  for _ = 1, 3 do          -- le service peut etre coupe en route : on le laisse finir
    if nb(S.ender, "minecraft:cobblestone") == 2 then break end
    S.limiteActions = S.actions + 3000
    sim.lancer(S, PROG, "reprendre")
  end
  verifier(nb(S.ender, "minecraft:cobblestone") == 2, "voeu haut -> or : deux cobblestones malgre l'ancienne deja au coffre")
  S.depot.inv[25] = { name = "minecraft:gold_ingot", count = 64 }
  S.depot.inv[24] = { name = "minecraft:gold_ingot", count = 64 }
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  -- beaucoup de fer : le voeu disparait
  S.depot.inv[27] = { name = "minecraft:iron_ingot", count = 64 }
  S.depot.inv[26] = { name = "minecraft:iron_ingot", count = 64 }
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  verifier(nb(S.ender, "minecraft:cobblestone") == 0, "voeu retire quand ni fer ni or ne manquent")
  -- 512 redstone au depot : trois cobblestones (le fond, sans le minerai de redstone)
  local avant = {}
  for i = 1, 27 do avant[i] = S.depot.inv[i]; S.depot.inv[i] = nil end
  for i = 1, 9 do S.depot.inv[i] = { name = "minecraft:redstone", count = 64 } end
  for i = 10, 11 do S.depot.inv[i] = { name = "minecraft:blaze_powder", count = 64 } end
  for i = 12, 13 do S.depot.inv[i] = { name = "minecraft:iron_ingot", count = 64 } end
  for i = 14, 15 do S.depot.inv[i] = { name = "minecraft:gold_ingot", count = 64 } end
  for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
  S.ajouter("minecraft:cobblestone", 32)
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  verifier(nb(S.ender, "minecraft:cobblestone") == 3, "assez de redstone : trois cobblestones (" .. nb(S.ender, "minecraft:cobblestone") .. ")")
  for i = 1, 27 do S.depot.inv[i] = avant[i] end
  -- la mineuse est partie sans controleur de chunks et le demande (une cobbled
  -- deepslate dans le coffre) : la gardienne n'en a plus, elle en fabrique un
  do
    for i = 1, 3 do S.carbu.inv[i] = { name = "minecraft:coal", count = 64 } end
    S.ender[20] = { name = "minecraft:cobbled_deepslate", count = 1 }
    local function mettre(nom, n)
      for i = 1, 27 do
        if not S.depot.inv[i] then S.depot.inv[i] = { name = nom, count = n }; return end
      end
      error("depot plein")
    end
    mettre("minecraft:ender_eye", 16)
    for _ = 1, 30 do
      if nb(S.ender, "advancedperipherals:chunk_controller") == 1 then break end
      S.limiteActions = S.actions + 3000
      sim.lancer(S, PROG, "reprendre")
    end
    -- un seul controleur fabrique (4 fer, 4 redstone, 1 oeil) : pas un par service
    verifier(nb(S.ender, "advancedperipherals:chunk_controller") + nb(S.tortue.inv, "advancedperipherals:chunk_controller") <= 1, "un seul controleur fabrique")
    verifier(nb(S.ender, "advancedperipherals:chunk_controller") == 1, "le controleur de chunks fabrique est dans le coffre jumeau")
  end
  -- elle ne mine plus et reste a la base
  local etape = e.etape
  S.limiteActions = S.actions + 3000
  sim.lancer(S, PROG, "reprendre")
  local e2 = S.textutils.unserialize(lireFichier(S.dossier .. "/etat_pionniere") or "nil")
  verifier(e2.etape == etape, "elle ne mine plus")
  verifier(S.tortue.y >= 0, "elle reste en surface (y " .. S.tortue.y .. ")")
  verifier(not S.casse, "rien de protege casse")
  verifier(S.bloc(0, 0, -4) == nil or S.bloc(0, 0, -4) == false or S.bloc(0, 0, -4).name == "computercraft:turtle_normal", "berceau libre")
end

print("4. K.poserVoeu : le nombre exact, meme si une cobblestone seule est dans une case avant la pile")
do
  local src = lireFichier(PROG)
  local corps = src:match("(function K%.poserVoeu%(n%).-\nend)\n")
  verifier(corps ~= nil, "K.poserVoeu existe")
  if corps then
    local inv = { [1] = { name = "minecraft:cobblestone", count = 1 }, [6] = { name = "minecraft:cobblestone", count = 64 } }
    local depose, sel = 0, 1
    local turtle = {
      getItemDetail = function(i) return inv[i] and { name = inv[i].name, count = inv[i].count } end,
      select = function(i) sel = i return true end,
      dropDown = function(k)
        if not inv[sel] or k > 64 then return false end
        k = math.min(k, inv[sel].count); inv[sel].count = inv[sel].count - k; depose = depose + k
        if inv[sel].count == 0 then inv[sel] = nil end
        return true
      end }
    local K = { MARQUEUR_HAUT = "minecraft:cobblestone" }
    local f = assert(load(corps:gsub("^function K%.poserVoeu", "K.poserVoeu = function"):gsub("^K%.poserVoeu = function%(n%)", "K.poserVoeu = function(n)") .. "\nreturn K.poserVoeu", "poserVoeu", "t", { turtle = turtle, K = K, math = math }))
    local pose = f()(2)
    verifier(pose == 2 and depose == 2, "deux cobblestones deposees (" .. tostring(pose) .. ")")
  end
end

os.remove(PROG)
if echecs > 0 then print(echecs .. " echec(s)") os.exit(1) end
print("Tous les tests passent.")
