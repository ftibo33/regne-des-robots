-- Tests de la brique 2 (atelier) dans le simulateur.
-- Lancer depuis la racine du depot : lua tests/test_atelier.lua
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

-- Base : depot derriere, carburant dessus, coffre a cuire a droite.
local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = opts.fuel or 3000, monde = opts.monde })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  if opts.tampon ~= false then S.tampon = S.coffre(1, 0, 0) end
  S.carbu.inv[1] = { name = "minecraft:coal", count = opts.charbon or 32 }
  for _, it in ipairs(opts.kit or {}) do S.ajouter(it[1], it[2]) end
  return S
end

local function tout(S, nom)
  local n = compte(S.t.inv, nom)
  for _, b in pairs(S.blocs) do if b and b.inv then n = n + compte(b.inv, nom) end end
  return n
end

local totalCoupures = 0
local function lancerJusquauBout(S, args, coupures)
  local ok, err = sim.lancer(S, PROG, table.unpack(args))
  local n = 0
  while not ok and err == "REDEMARRAGE_SIMULE" do
    n = n + 1
    totalCoupures = totalCoupures + 1
    if coupures and #coupures > 0 then S.limiteActions = S.actions + table.remove(coupures, 1) end
    ok, err = sim.lancer(S, PROG, "reprendre")
  end
  return ok, err, n
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 },
  { "minecraft:sand", 64 }, { "minecraft:sand", 64 }, { "minecraft:oak_log", 32 },
}

-- Prairie : herbe en surface, pas de sable a recolter autour de la base
local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

print("1. pionniere atelier avec le kit")
do
  local S = base({ kit = KIT, monde = prairie })
  S.reglages = { RAYON_SABLE = 6 }   -- pas de sable : tour complet court
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local fours = 0
  for i = 2, 5 do
    local b = S.bloc(-i, 0, 0)
    if b and b.name == "minecraft:furnace" then fours = fours + 1 end
  end
  verifier(fours == 4, "4 fours poses a gauche (" .. fours .. ")")
  verifier(S.t.gauche == "minecraft:crafting_table", "etabli equipe a gauche")
  -- 128 du kit
  verifier(compte(S.depot.inv, "minecraft:glass") >= 128, "au moins 128 verres au depot (" .. compte(S.depot.inv, "minecraft:glass") .. ")")
  verifier(compte(S.depot.inv, "minecraft:oak_log") == 16, "16 buches gardees au depot")
  verifier(compte(S.carbu.inv, "minecraft:charcoal") == 16, "16 charbons de bois au coffre du haut (" .. compte(S.carbu.inv, "minecraft:charcoal") .. ")")
  verifier(compte(S.t.inv, "minecraft:bucket") == 1, "le seau est revenu dans la tortue")
  verifier(tout(S, "minecraft:sand") == 0, "plus de sable nulle part")
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
  verifier(S.t.x == 0 and S.t.y == 0 and S.t.z == 0, "de retour a la base")
  verifier(not S.fs.exists("etat_pionniere"), "etat efface")
  print(("     duree simulee %.0f s, charbon restant %d"):format(S.temps, compte(S.carbu.inv, "minecraft:coal")))
end

print("1c. 8 blocs de terre en tete du coffre du haut : pris au passage, le charbon est quand meme servi")
do
  local S = base({ kit = KIT, monde = prairie, charbon = 0 })
  S.carbu.inv[1] = { name = "minecraft:dirt", count = 8 }
  S.carbu.inv[2] = { name = "minecraft:coal", count = 32 }
  S.reglages = { RAYON_SABLE = 6 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(compte(S.carbu.inv, "minecraft:dirt") == 0, "la terre ne reste pas au coffre du haut")
  verifier(compte(S.depot.inv, "minecraft:glass") >= 128, "l'atelier a quand meme cuit le verre")
end

print("1b. blocs de charbon de bois de Mekanism dans le coffre du haut")
do
  local S = base({ monde = prairie, kit = KIT })
  S.reglages = { RAYON_SABLE = 6 }
  S.carbu.inv[1] = { name = "mekanism:block_charcoal", count = 8 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(compte(S.depot.inv, "minecraft:glass") >= 128, "le sable est cuit (" .. compte(S.depot.inv, "minecraft:glass") .. " verres)")
  verifier(tout(S, "mekanism:block_charcoal") > 0 and tout(S, "mekanism:block_charcoal") < 8,
    "blocs utilises, pas jetes (" .. tout(S, "mekanism:block_charcoal") .. " restants)")
  verifier(S.sortie[#S.sortie - 1]:find("Tout est cuit") ~= nil, "message de fin : " .. S.sortie[#S.sortie - 1])
end

print("2. pas assez de cobblestone")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 5 } } })
  local ok = sim.lancer(S, PROG, "atelier")
  verifier(ok, "s'arrete proprement")
  verifier(S.sortie[#S.sortie]:find("cobblestone") ~= nil, "explique le manque : " .. S.sortie[#S.sortie])
end

print("3. carriere avec atelier : fours faits au premier retour, fer cuit")
do
  local S = base({ kit = { { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
    { "minecraft:crafting_table", 1 } }, charbon = 64 })
  local ok, err = sim.lancer(S, PROG, "6", "6", "12")
  verifier(ok, "carriere terminee " .. tostring(err))
  local fours = 0
  for i = 2, 5 do local b = S.bloc(-i, 0, 0); if b and b.name == "minecraft:furnace" then fours = fours + 1 end end
  verifier(fours == 4, "4 fours poses (" .. fours .. ")")
  -- la fin de carriere attend la cuisson : tout le fer est deja en lingots
  local lingots = compte(S.depot.inv, "minecraft:iron_ingot")
  verifier(lingots > 0 and tout(S, "minecraft:raw_iron") == 0,
    ("fer cuit des la fin de la carriere : %d lingots au depot"):format(lingots))
  local ok2 = sim.lancer(S, PROG, "atelier")
  verifier(ok2, "pionniere atelier ensuite ne casse rien")
  verifier(tout(S, "minecraft:furnace") == 0 and S.bloc(-6, 0, 0) == nil, "pas de four en trop")
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
  verifier(S.depot.inv and compte(S.depot.inv, "minecraft:sand") <= 256, "sable stocke <= plafond")
  verifier(compte(S.tampon.inv, "minecraft:sand") + compte(S.depot.inv, "minecraft:sand") <= 256,
    ("sable stocke au total : %d"):format(compte(S.tampon.inv, "minecraft:sand") + compte(S.depot.inv, "minecraft:sand")))
  print(("     au sol : %d, poubelle : %d, duree %.0f s"):format(S.auSol or 0, S.poubelle or 0, S.temps))
end

print("4. sans coffre a cuire : comportement de la brique 1")
do
  local S = base({ tampon = false, kit = { { "minecraft:crafting_table", 1 } } })
  local ok, err = sim.lancer(S, PROG, "4", "4", "6")
  verifier(ok, "carriere terminee " .. tostring(err))
  verifier(S.bloc(-2, 0, 0) == nil, "aucun four pose")
  verifier(S.t.gauche == nil, "etabli pas equipe")
  verifier(compte(S.depot.inv, "minecraft:sand") > 0, "le sable va au depot")
end

print("5. redemarrages au hasard pendant l'atelier et la carriere")
math.randomseed(42)
for essai = 1, 40 do
  local kit = { { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
    { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 }, { "minecraft:sand", 64 } }
  local S = base({ kit = kit, charbon = 64 })
  local args = (essai % 2 == 0) and { "atelier" } or { "5", "5", "9" }
  S.limiteActions = math.random(20, 900)
  local coupures = { math.random(20, 600), math.random(20, 600) }
  local ok, err, n = lancerJusquauBout(S, args, coupures)
  local fours = 0
  for i = 2, 5 do local b = S.bloc(-i, 0, 0); if b and b.name == "minecraft:furnace" then fours = fours + 1 end end
  local bien = ok and not S.casse and S.t.x == 0 and S.t.y == 0 and S.t.z == 0
    and fours == 4 and tout(S, "minecraft:bucket") >= 1 and tout(S, "minecraft:crafting_table") == 0
    and S.t.gauche == "minecraft:crafting_table"
  if not bien then
    print(("  ECHEC essai %d (%s, %d coupures) ok=%s err=%s casse=%s pos=%d,%d,%d fours=%d"):format(
      essai, args[1], n, tostring(ok), tostring(err), tostring(S.casse), S.t.x, S.t.y, S.t.z, fours))
    for _, l in ipairs(S.journal) do print("     " .. l) end
    for i = math.max(1, #S.sortie - 8), #S.sortie do print("     > " .. S.sortie[i]) end
    echecs = echecs + 1
  end
end
print(("  40 essais faits, %d redemarrages simules"):format(totalCoupures))

print("6. plafond de sable (fours sans charbon : rien ne cuit)")
do
  local S = base({ kit = { { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
    { "minecraft:crafting_table", 1 } }, charbon = 0, fuel = 20000 })
  S.carbu.inv[1] = nil
  S.reglages = { PURGES = true }   -- le rejet du surplus est suspendu par defaut
  local ok, err = sim.lancer(S, PROG, "10", "10", "6")
  verifier(ok, "carriere terminee " .. tostring(err))
  local stocke = compte(S.tampon.inv, "minecraft:sand") + compte(S.depot.inv, "minecraft:sand")
  local dansFours = tout(S, "minecraft:sand") - stocke - compte(S.t.inv, "minecraft:sand")
  verifier(stocke <= 256 and dansFours <= 4 * 64, ("sable stocke : %d (plafond 256), %d dans les fours, le reste a la poubelle"):format(stocke, dansFours))
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
end

print("7. plafond de verre : au-dela de 128 verres, le sable reste du sable")
do
  local S = base({ monde = prairie, charbon = 64, kit = { { "minecraft:crafting_table", 1 },
    { "minecraft:cobblestone", 32 }, { "minecraft:sand", 64 }, { "minecraft:sand", 64 },
    { "minecraft:sand", 64 }, { "minecraft:sand", 64 } } })
  S.reglages = { RAYON_SABLE = 6 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine " .. tostring(err))
  verifier(compte(S.depot.inv, "minecraft:glass") == 128, ("128 verres au depot (%d)"):format(compte(S.depot.inv, "minecraft:glass")))
  verifier(compte(S.depot.inv, "minecraft:sand") == 128, ("128 sables gardes au depot (%d)"):format(compte(S.depot.inv, "minecraft:sand")))
end

print("8. sable deja dans le coffre a cuire, verre au plafond : il va au depot")
do
  local S = base({ monde = prairie, charbon = 64, kit = { { "minecraft:crafting_table", 1 },
    { "minecraft:cobblestone", 32 } } })
  S.reglages = { RAYON_SABLE = 6 }
  S.depot.inv[1] = { name = "minecraft:glass", count = 64 }
  S.depot.inv[2] = { name = "minecraft:glass", count = 64 }
  S.tampon.inv[1] = { name = "minecraft:sand", count = 64 }
  S.tampon.inv[2] = { name = "minecraft:sand", count = 38 }
  S.tampon.inv[3] = { name = "minecraft:raw_iron", count = 5 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine " .. tostring(err))
  verifier(compte(S.depot.inv, "minecraft:sand") == 102, ("102 sables au depot (%d)"):format(compte(S.depot.inv, "minecraft:sand")))
  verifier(compte(S.tampon.inv, "minecraft:sand") == 0, "plus de sable dans le coffre a cuire")
  verifier(compte(S.depot.inv, "minecraft:glass") == 128, "pas de verre en plus")
  verifier(compte(S.depot.inv, "minecraft:iron_ingot") == 5, "le fer, lui, est cuit")
end

print("9. depart avec une seule pile de charbon : les fours en gardent assez")
do
  local S = base({ monde = prairie, charbon = 64, fuel = 0, kit = {
    { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 }, { "minecraft:crafting_table", 1 },
    { "minecraft:sand", 64 }, { "minecraft:sand", 64 }, { "minecraft:oak_log", 32 } } })
  S.reglages = { RAYON_SABLE = 4 }
  local ok, err = sim.lancer(S, PROG, "5", "5", "9")
  verifier(ok, "carriere terminee " .. tostring(err))
  local ok2 = sim.lancer(S, PROG, "atelier")
  local manque = false
  for _, l in ipairs(S.sortie) do if l:find("manquent de charbon") then manque = true end end
  verifier(ok2 and not manque, "pas de panne de charbon aux fours")
  verifier(compte(S.depot.inv, "minecraft:glass") == 128, ("128 verres (%d)"):format(compte(S.depot.inv, "minecraft:glass")))
  print(("     carburant tortue %d, charbon + charbon de bois au coffre du haut : %d"):format(S.t.fuel,
    compte(S.carbu.inv, "minecraft:coal") + compte(S.carbu.inv, "minecraft:charcoal")))
end

print("10. attente de cuisson : la meme ligne n'est pas repetee")
do
  local S = base({ kit = KIT, monde = prairie })
  S.reglages = { RAYON_SABLE = 4 }
  sim.lancer(S, PROG, "atelier")
  local double = 0
  for i = 2, #S.sortie do
    if S.sortie[i]:find("Cuisson en cours") and S.sortie[i] == S.sortie[i - 1] then double = double + 1 end
  end
  local n = 0
  for _, l in ipairs(S.sortie) do if l:find("Cuisson en cours") then n = n + 1 end end
  verifier(double == 0 and n >= 1, ("%d ligne(s) de cuisson, aucune repetee"):format(n))
end

print("11. fin de carriere avec atelier : le verre ne reste pas dans les fours")
do
  local S = base({ kit = KIT, monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local ok, err = sim.lancer(S, PROG, "5", "5", "9")
  verifier(ok, "carriere terminee " .. tostring(err))
  local dansFours = 0
  for i = 2, 5 do
    local b = S.bloc(-i, 0, 0)
    -- entree (1) et sortie (3) ; le charbon restant (2) peut y rester
    if b and b.inv then
      for _, sl in ipairs({ 1, 3 }) do dansFours = dansFours + (b.inv[sl] and b.inv[sl].count or 0) end
    end
  end
  verifier(dansFours == 0, ("fours vides a la fin (%d objet(s) dedans)"):format(dansFours))
  local verre = compte(S.depot.inv, "minecraft:glass")
  verifier(verre == 128, ("verre range au depot : %d"):format(verre))
  local fini = false
  for _, l in ipairs(S.sortie) do if l:find("Tout est cuit") then fini = true end end
  verifier(fini, "elle annonce la fin de la cuisson")
end

print("12. minerais bruts poses au depot (or, fer) : cuits par pionniere atelier")
do
  local S = base({ kit = KIT, monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.depot.inv[5] = { name = "minecraft:raw_gold", count = 64 }
  S.depot.inv[9] = { name = "minecraft:raw_gold", count = 30 }
  S.depot.inv[12] = { name = "minecraft:raw_iron", count = 20 }
  S.depot.inv[1] = { name = "minecraft:dirt", count = 10 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(tout(S, "minecraft:raw_gold") == 0 and tout(S, "minecraft:raw_iron") == 0,
    ("plus de minerai brut (or %d, fer %d)"):format(tout(S, "minecraft:raw_gold"), tout(S, "minecraft:raw_iron")))
  verifier(compte(S.depot.inv, "minecraft:gold_ingot") == 94,
    ("94 lingots d'or au depot (%d)"):format(compte(S.depot.inv, "minecraft:gold_ingot")))
  verifier(compte(S.depot.inv, "minecraft:iron_ingot") == 20,
    ("20 lingots de fer au depot (%d)"):format(compte(S.depot.inv, "minecraft:iron_ingot")))
  verifier(compte(S.depot.inv, "minecraft:dirt") == 10, "le reste du depot n'a pas bouge")
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
end

print("12b. paquets de 8 : 6 minerais coutent 1 seul charbon de plus")
do
  local function brule(minerais)
    local S = base({ kit = KIT, monde = prairie, charbon = 64 })
    S.reglages = { RAYON_SABLE = 4 }
    if minerais > 0 then S.depot.inv[2] = { name = "minecraft:raw_iron", count = minerais } end
    local avant = tout(S, "minecraft:coal")
    local ok, err = sim.lancer(S, PROG, "atelier")
    verifier(ok, "atelier termine " .. tostring(err))
    if minerais > 0 then
      verifier(compte(S.depot.inv, "minecraft:iron_ingot") == minerais, minerais .. " lingots de fer au depot")
    end
    return avant - tout(S, "minecraft:coal") + tout(S, "minecraft:charcoal") * 0
  end
  local sans, avec = brule(0), brule(6)
  verifier(avec - sans == 1, ("1 charbon de plus pour 6 minerais (%d -> %d)"):format(sans, avec))
end

print("12b2. reserve de cobblestone pour les machines Mekanism (apres le GPS seulement)")
do
  local function pierre(gpsFini)
    local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 64 } },
      monde = prairie, charbon = 64 })
    S.reglages = { RAYON_SABLE = 4 }
    if gpsFini then
      local f = io.open(S.dossier .. "/base_gps", "w"); f:write('{ fini = true }'); f:close()
    end
    local ok, err = sim.lancer(S, PROG, "atelier")
    verifier(ok, "atelier termine " .. tostring(err))
    return compte(S.depot.inv, "minecraft:stone")
  end
  local avant, apres = pierre(false), pierre(true)
  verifier(avant > 0, ("GPS pas fini : la cobblestone est cuite (%d stone)"):format(avant))
  verifier(apres < avant, ("GPS fini, machines a faire : cobblestone gardee (%d -> %d stone)"):format(avant, apres))
end

print("12c. buches de la bucheronne au depot : cuites en charbon de bois, 16 gardees")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.depot.inv[1] = { name = "minecraft:oak_log", count = 64 }
  S.depot.inv[2] = { name = "minecraft:oak_log", count = 36 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(compte(S.depot.inv, "minecraft:oak_log") == 16, "16 buches gardees au depot (" .. compte(S.depot.inv, "minecraft:oak_log") .. ")")
  verifier(tout(S, "minecraft:charcoal") == 84, "84 charbons de bois produits (" .. tout(S, "minecraft:charcoal") .. ")")
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
end

print("12d. assez de charbon (CHARBON_VOULU) : les buches restent au depot")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.carbu.inv[2] = { name = "minecraft:charcoal", count = 64 }
  for i = 3, 10 do S.carbu.inv[i] = { name = "minecraft:charcoal", count = 64 } end
  S.depot.inv[1] = { name = "minecraft:oak_log", count = 64 }
  S.depot.inv[2] = { name = "minecraft:oak_log", count = 36 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(compte(S.depot.inv, "minecraft:oak_log") == 100, "les 100 buches n'ont pas bouge (" .. compte(S.depot.inv, "minecraft:oak_log") .. ")")
end

print("12e. pionniere atelier veille : elle reste et cuit les buches apportees plus tard")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local depose = false
  S.surTemps = function()
    if S.temps > 2000 and not depose then
      depose = true
      S.depot.inv[1] = { name = "minecraft:oak_log", count = 40 }
    end
    if S.temps > 5000 then error("FIN_TEST", 0) end
  end
  local ok, err = sim.lancer(S, PROG, "atelier", "veille")
  verifier(not ok and err == "FIN_TEST", "tourne encore apres 5000 s : " .. tostring(err))
  verifier(tout(S, "minecraft:charcoal") == 24, "24 charbons de bois produits (" .. tout(S, "minecraft:charcoal") .. ")")
  verifier(not S.casse, "aucun coffre, four ou poubelle casse")
end

print("12f. rentree l'inventaire plein : elle vide d'abord, puis reprend les buches du depot")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local plein, vide, reprise, lu = false, nil, nil, 0
  S.surTemps = function()
    if S.temps > 2000 and not plein then
      plein = true
      S.depot.inv[1] = { name = "minecraft:oak_log", count = 64 }
      for i = 1, 16 do
        if not S.t.inv[i] then S.t.inv[i] = { name = "minecraft:iron_ingot", count = 64 } end
      end
    end
    if plein and not vide and compte(S.depot.inv, "minecraft:iron_ingot") > 0 then vide = S.temps end
    while lu < #S.sortie do
      lu = lu + 1
      if plein and not reprise and S.sortie[lu]:find("reprise(s) au depot pour le charbon", 1, true) then reprise = S.temps end
    end
    if S.temps > 5000 then error("FIN_TEST", 0) end
  end
  local ok, err = sim.lancer(S, PROG, "atelier", "veille")
  verifier(not ok and err == "FIN_TEST", "tourne : " .. tostring(err))
  verifier(vide ~= nil and reprise ~= nil and reprise - vide < 120,
    ("buches reprises au meme passage (depot %s s, buches %s s)"):format(tostring(vide and math.floor(vide)), tostring(reprise and math.floor(reprise))))
end

print("13. cuivre trouve en carriere : garde et cuit en lingots (plus jete)")
do
  local function cuivre(x, y, z)
    if y <= -3 and y >= -6 and x >= 1 and x <= 3 and z >= 2 and z <= 3 then
      return { name = "minecraft:copper_ore" }
    end
    return prairie(x, y, z)
  end
  local S = base({ kit = KIT, monde = cuivre, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local ok, err = sim.lancer(S, PROG, "5", "5", "9")
  verifier(ok, "carriere terminee " .. tostring(err))
  verifier(tout(S, "minecraft:copper_ingot") > 0,
    ("cuivre cuit en lingots (brut %d, lingots %d)"):format(tout(S, "minecraft:raw_copper"), tout(S, "minecraft:copper_ingot")))
  verifier(tout(S, "minecraft:raw_copper") + tout(S, "minecraft:copper_ingot") == 24, "tout le cuivre garde")
end

print("14. redstone du depot -> blocs -> poudre de blaze (plancher : 64 redstone)")
do
  local S = base({ kit = KIT, monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.depot.inv[5] = { name = "minecraft:redstone", count = 64 + 9 * 5 + 4 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(tout(S, "minecraft:redstone") == 64 + 4, ("reste 64 + 4 redstone (%d)"):format(tout(S, "minecraft:redstone")))
  verifier(compte(S.depot.inv, "minecraft:blaze_powder") == 5,
    ("5 poudres de blaze au depot (%d)"):format(compte(S.depot.inv, "minecraft:blaze_powder")))
  verifier(tout(S, "minecraft:redstone_block") == 0, "plus de bloc de redstone en route")
end

print("15. redstone sous la reserve : rien n'est fabrique")
do
  local S = base({ kit = KIT, monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.depot.inv[5] = { name = "minecraft:redstone", count = 16 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(tout(S, "minecraft:redstone") == 16 and tout(S, "minecraft:blaze_powder") == 0, "redstone intacte")
end

print("15a. ratio : il reste au moins 2 fois plus de redstone que de poudre")
do
  local S = base({ kit = KIT, monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.depot.inv[5] = { name = "minecraft:redstone", count = 200 }
  S.depot.inv[6] = { name = "minecraft:blaze_powder", count = 120 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(tout(S, "minecraft:redstone") == 200 and tout(S, "minecraft:blaze_powder") == 120,
    ("rien converti (redstone %d, poudre %d)"):format(tout(S, "minecraft:redstone"), tout(S, "minecraft:blaze_powder")))
  local S2 = base({ kit = KIT, monde = prairie, charbon = 64 })
  S2.reglages = { RAYON_SABLE = 4 }
  S2.depot.inv[5] = { name = "minecraft:redstone", count = 100 }
  S2.depot.inv[6] = { name = "minecraft:blaze_powder", count = 20 }
  ok, err = sim.lancer(S2, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  local r, p = tout(S2, "minecraft:redstone"), tout(S2, "minecraft:blaze_powder")
  verifier(p > 20 and r >= 64 and r >= 2 * p, ("converti jusqu'au ratio (redstone %d, poudre %d)"):format(r, p))
end

print("15b. fragments de quartz du depot -> quartz (plafond 64, surplus jete)")
do
  local FRAG = "overworldquartzore:quartz_fragment"
  local S = base({ kit = KIT, monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.depot.inv[5] = { name = FRAG, count = 4 * 5 + 3 }
  S.depot.inv[6] = { name = "minecraft:quartz", count = 3 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(tout(S, "minecraft:quartz") == 8, ("3 + 5 quartz (%d)"):format(tout(S, "minecraft:quartz")))
  verifier(tout(S, FRAG) == 3, ("3 fragments restent (%d)"):format(tout(S, FRAG)))
end

print("15c. quartz au plafond : plus de fabrication")
do
  local FRAG = "overworldquartzore:quartz_fragment"
  local S = base({ kit = KIT, monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  S.depot.inv[5] = { name = FRAG, count = 40 }
  S.depot.inv[6] = { name = "minecraft:quartz", count = 64 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier termine " .. tostring(err))
  verifier(tout(S, "minecraft:quartz") == 64 and tout(S, FRAG) == 40, "rien fabrique")
end

print("16. plus de charbon, carburant bas, buches au depot : amorcage du charbon de bois")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier construit " .. tostring(err))
  -- plus aucun charbon nulle part, carburant a 50, la bucheronne a livre des buches
  S.carbu.inv = {}
  S.t.fuel = 50
  S.depot.inv = { [1] = { name = "minecraft:oak_log", count = 40 } }
  S.surTemps = function() if S.temps > 4000 then error("FIN_TEST", 0) end end
  local ok2, err2 = sim.lancer(S, PROG, "atelier", "veille")

  verifier(not ok2 and err2 == "FIN_TEST", "ne reste pas bloquee : " .. tostring(err2))
  local charbon = tout(S, "minecraft:charcoal")
  verifier(charbon >= 20, ("du charbon de bois produit (%d)"):format(charbon))
  verifier(compte(S.carbu.inv, "minecraft:charcoal") > 0, "le charbon de bois arrive au coffre du haut")
  verifier(S.t.fuel >= 100, ("carburant remonte (%d)"):format(S.t.fuel))
  -- economie : les buches cuisent en charbon de bois (le reste a servi de combustible)
  verifier(charbon >= 20, ("au moins 20 charbons de bois sur 34 buches utilisables (%d)"):format(charbon))
  -- reserve : 3 buches d'une meme sorte par tortue de base a fabriquer (2) = 6, jamais brulees
  verifier(tout(S, "minecraft:oak_log") >= 6, ("les 6 buches reservees aux tortues sont intactes (%d)"):format(tout(S, "minecraft:oak_log")))
end

print("17. panne seche, il ne reste que la reserve de buches : rien n'est brule, message clair")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier construit " .. tostring(err))
  S.carbu.inv = {}
  S.t.fuel = 50
  S.depot.inv = { [1] = { name = "minecraft:oak_log", count = 6 } }
  S.surTemps = function() if S.temps > 600 then error("FIN_TEST", 0) end end
  local ok2, err2 = sim.lancer(S, PROG, "atelier", "veille")
  verifier(not ok2 and err2 == "FIN_TEST", "elle attend : " .. tostring(err2))
  verifier(compte(S.depot.inv, "minecraft:oak_log") == 6 and tout(S, "minecraft:charcoal") == 0,
    "les 6 buches sont intactes, rien n'est cuit")
  verifier(S.t.fuel <= 50, "carburant jamais augmente par des buches (" .. S.t.fuel .. ")")
  local msg
  for _, l in ipairs(S.sortie) do if tostring(l):find("gardees pour fabriquer") then msg = l end end
  verifier(msg ~= nil and msg:find("6 gardees") ~= nil, "message : " .. tostring(msg))
end

print("18. buches de deux sortes : la reserve (3 par tortue a fabriquer) est prise sur la sorte la plus abondante")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier construit " .. tostring(err))
  S.carbu.inv = {}
  S.t.fuel = 50
  S.depot.inv = { [1] = { name = "minecraft:oak_log", count = 14 }, [2] = { name = "minecraft:birch_log", count = 3 } }
  S.surTemps = function() if S.temps > 3000 then error("FIN_TEST", 0) end end
  sim.lancer(S, PROG, "atelier", "veille")
  verifier(tout(S, "minecraft:oak_log") >= 9, ("au moins 9 chenes gardes (%d)"):format(tout(S, "minecraft:oak_log")))
  verifier(S.t.fuel >= 50, "les chenes en trop ont servi a amorcer (carburant " .. S.t.fuel .. ")")
end

print("19. panne seche, 2 buches sur elle + 3 de reserve : pas de boucle d'amorcage, message vrai, journal sur disque")
do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } },
    monde = prairie, charbon = 64 })
  S.reglages = { RAYON_SABLE = 4 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "atelier construit " .. tostring(err))
  S.carbu.inv = {}
  S.t.fuel = 50
  S.depot.inv = { [1] = { name = "minecraft:oak_log", count = 3 } }
  S.tampon.inv = { [1] = { name = "minecraft:oak_log", count = 2 } }
  S.surTemps = function() if S.temps > 1200 then error("FIN_TEST", 0) end end
  local ok2, err2 = sim.lancer(S, PROG, "atelier", "veille")
  verifier(not ok2 and err2 == "FIN_TEST", "elle attend : " .. tostring(err2))
  local amorces, trop = 0, 0
  for _, l in ipairs(S.sortie) do
    if tostring(l):find("Amorcage") then amorces = amorces + 1 end
    if tostring(l):find("trop peu de buches") then trop = trop + 1 end
  end
  verifier(amorces == 0, "aucun faux amorcage (" .. amorces .. ")")
  verifier(trop > 0, "message d'attente vrai (" .. trop .. ")")
  local f = io.open(S.dossier .. "/journal", "r")
  local texte = f and f:read("a") or ""
  if f then f:close() end
  verifier(texte:find("trop peu de buches", 1, true) ~= nil, "message dans le journal sur disque")
  local lignes = 0
  for _ in texte:gmatch("[^\n]+") do lignes = lignes + 1 end
  verifier(lignes < 15, "message repete borne dans le journal (" .. lignes .. " lignes)")
  verifier(texte:find("repete", 1, true) ~= nil, "repetitions comptees")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
