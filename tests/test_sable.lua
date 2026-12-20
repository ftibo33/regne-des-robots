-- Tests de la brique 3 (recolte de sable) dans le simulateur.
-- Lancer depuis la racine du depot : lua tests/test_sable.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local RAYON = 24
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function compte(inv, nom)
  local n = 0
  for _, it in pairs(inv or {}) do if it.name == nom then n = n + it.count end end
  return n
end

-- Monde « riviere » (vue de dessus, la base en 0,0) :
--   prairie partout (herbe en y = -1, terre dessous) ;
--   plage de sable x = 4..9, z = -12..12, sur 4 blocs (y = -1..-4) ;
--   riviere x = 10..13 : eau en y = -1..-2, lit de sable dessous ;
--   un arbre sur la plage en (6, z = 2), une dune en (7, z = -4) haute
--   jusqu'a y = 2 (le sable tombe), de l'herbe haute ca et la ;
--   du sable aussi SOUS la base (zone interdite) pour verifier qu'il reste.
local function riviere(x, y, z)
  local plage = x >= 4 and x <= 9 and z >= -12 and z <= 12
  local eau = x >= 10 and x <= 13
  local sousBase = x >= -6 and x <= 2 and z >= -2 and z <= 1
  if x == 6 and z == 2 and y >= 0 and y <= 4 then return { name = "minecraft:oak_log" } end
  if y >= 3 and y <= 5 and math.abs(x - 6) <= 1 and math.abs(z - 2) <= 1 then
    return { name = "minecraft:oak_leaves" }
  end
  if x == 7 and z == -4 and y >= 0 and y <= 2 then return { name = "minecraft:sand" } end
  if y == 0 and (x * 13 + z * 7) % 11 == 0 and not eau and not sousBase then
    return { name = "minecraft:poppy", tags = { ["minecraft:flowers"] = true } }
  end
  if y == 0 and (x * 31 + z * 17) % 5 == 0 and not eau and not sousBase then
    return { name = "minecraft:short_grass", rien = true }
  end
  if y >= 0 then return nil end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  if eau then
    if y >= -2 then return { name = "minecraft:water" } end
    if y >= -4 then return { name = "minecraft:sand" } end
    return { name = "minecraft:stone" }
  end
  if (plage or sousBase) and y >= -4 then return { name = "minecraft:sand" } end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  return { name = "minecraft:stone" }
end

local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

-- Base : depot derriere, carburant dessus, coffre a cuire a droite,
-- poubelle dessous. Surveille ou la tortue creuse et passe.
local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = opts.fuel or 3000, monde = opts.monde or riviere })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  if opts.tampon ~= false then S.tampon = S.coffre(1, 0, 0) end
  S.poser(0, -1, 0, { name = "trashcans:item_trash_can" })
  if opts.charbon ~= 0 then S.carbu.inv[1] = { name = "minecraft:coal", count = opts.charbon or 32 } end
  for _, it in ipairs(opts.kit or {}) do S.ajouter(it[1], it[2]) end
  S.fautes = {}
  S.loin = 0
  S.creuse = function(x, y, z, b)
    if x >= -6 and x <= 2 and z >= -2 and z <= 1 and y <= 0
       and not (opts.carriere and x >= 0 and z >= 1)
       and not (opts.carriere and z == 0 and y == -1 and x <= -1) then  -- tunnel des fours
      S.fautes[#S.fautes + 1] = ("creuse dans la base : %s en %d,%d,%d"):format(b.name, x, y, z)
    end
    if b.name == "minecraft:sand" and y < -1 and x >= 10 and x <= 13 then
      S.fautes[#S.fautes + 1] = ("sable creuse sous l'eau en %d,%d,%d"):format(x, y, z)
    end
  end
  S.surveiller = function(T)
    S.loin = math.max(S.loin, math.abs(T.x), math.abs(T.z))
  end
  return S
end

local function stock(S)
  local n = 0
  for _, b in ipairs({ S.depot, S.tampon }) do
    if b then n = n + compte(b.inv, "minecraft:sand") + compte(b.inv, "minecraft:glass") end
  end
  return n
end

local function aLaBase(S) return S.t.x == 0 and S.t.y == 0 and S.t.z == 0 end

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

print("1. pionniere sable : remplit jusqu'au plafond sur la plage")
do
  local S = base()
  local ok, err = sim.lancer(S, PROG, "sable")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(stock(S) == 256, ("stock de sable : %d (plafond 256)"):format(stock(S)))
  verifier(aLaBase(S) and S.t.dir == 0, "de retour a la base, face a la carriere")
  verifier(#S.fautes == 0, "rien creuse dans la base ni sous l'eau " .. (S.fautes[1] or ""))
  verifier(not S.casse, "aucun coffre ou poubelle casse")
  verifier((S.dansLEau or 0) == 0, "n'est jamais entree dans la riviere")
  verifier(S.loin <= RAYON, ("reste dans le rayon : %d <= %d"):format(S.loin, RAYON))
  verifier(not S.fs.exists("etat_pionniere"), "etat efface")
  verifier(S.bloc(1, -1, 0) and S.bloc(1, -1, 0).name == "minecraft:sand", "le sable sous la base est intact")
  verifier(compte(S.depot.inv, "minecraft:poppy") == 0 and (S.poubelle or 0) > 0,
    ("fleurs a la poubelle (%d items), pas au depot"):format(S.poubelle or 0))
  verifier(compte(S.t.inv, "minecraft:sand") == 0, "plus de sable sur la tortue")
  print(("     duree %.0f s, carburant %d, chutes de sable %d, poubelle %d"):format(
    S.temps, S.t.fuel, S.chutes or 0, S.poubelle or 0))
end

print("2. stock deja plein : ne sort pas et dit pourquoi")
do
  local S = base()
  S.depot.inv[1] = { name = "minecraft:sand", count = 64 }
  for i = 1, 3 do S.tampon.inv[i] = { name = "minecraft:sand", count = 64 } end
  local avant = S.t.fuel
  local ok = sim.lancer(S, PROG, "sable")
  verifier(ok and S.t.fuel == avant, "aucun pas fait")
  local m = S.sortie[#S.sortie]
  verifier(m:find("plafond") ~= nil and m:find("depot 128 sable") ~= nil and m:find("a cuire 128 sable") ~= nil, "le dit, avec le detail : " .. m)
end

print("2b. 2 piles de sable + 3 piles de verre (cas de Frank)")
do
  local S = base()
  S.depot.inv[1] = { name = "minecraft:sand", count = 64 }
  S.depot.inv[2] = { name = "minecraft:sand", count = 64 }
  for i = 3, 5 do S.depot.inv[i] = { name = "minecraft:glass", count = 64 } end
  local ok = sim.lancer(S, PROG, "sable")
  verifier(ok, "pionniere sable : le verre ne compte pas")
  local sable = compte(S.depot.inv, "minecraft:sand") + compte(S.tampon.inv, "minecraft:sand")
  verifier(sable == 256, ("sable remonte a %d"):format(sable))
  -- en automatique, sable + verre suffit : pas de sortie
  local avant = S.t.fuel
  sim.lancer(S, PROG, "1", "1", "1")
  verifier(avant - S.t.fuel < 20, "en chantier, sable + verre au-dessus du seuil : pas de sortie")
end

print("2c. pas de carburant : le dit avec les chiffres")
do
  local S = base({ fuel = 50, charbon = 0 })
  sim.lancer(S, PROG, "sable")
  local m = S.sortie[#S.sortie]
  verifier(m:find("carburant trop bas : 50") ~= nil, "message : " .. m)
end

print("3. pas de sable autour : un tour complet, puis plus aucune sortie")
do
  local S = base({ monde = prairie, fuel = 20000 })
  S.reglages = { RAYON_SABLE = 12 }   -- le tour complet est long a simuler
  local ok, err = sim.lancer(S, PROG, "sable")
  verifier(ok and aLaBase(S), "revient a la base " .. tostring(err))
  local trouve = false
  for _, l in ipairs(S.sortie) do if l:find("epuisee") then trouve = true end end
  verifier(trouve, "dit qu'il n'y a rien dans le rayon")
  verifier(#S.fautes == 0 and S.loin <= 12, "ni dans la base ni hors du rayon")
  print(("     carburant depense : %d"):format(20000 - S.t.fuel))
  -- chantier ensuite : les colonnes vides sont connues, plus de sortie
  local avant = S.t.fuel
  local ok2 = sim.lancer(S, PROG, "1", "1", "1")
  verifier(ok2 and avant - S.t.fuel < 20, ("chantier suivant sans tournee inutile (%d de carburant)"):format(avant - S.t.fuel))
  avant = S.t.fuel
  sim.lancer(S, PROG, "sable")
  verifier(avant - S.t.fuel < 20, ("pionniere sable se souvient des colonnes vides (%d de carburant)"):format(avant - S.t.fuel))
  verifier(S.sortie[#S.sortie]:find("plus de sable connu") ~= nil, "et le dit : " .. S.sortie[#S.sortie])
  sim.lancer(S, PROG, "sable", "oublier")
  verifier(avant - S.t.fuel > 1000, "pionniere sable oublier revisite toutes les colonnes")
end

print("3b. plage a 16-20 blocs, peu de carburant : plusieurs sorties")
do
  local function loin(x, y, z)
    if y >= 0 then return nil end
    if y <= -41 then return { name = "minecraft:bedrock" } end
    if x >= 16 and x <= 20 and z >= -10 and z <= 10 and y >= -4 then return { name = "minecraft:sand" } end
    if y == -1 then return { name = "minecraft:grass_block" } end
    if y >= -4 then return { name = "minecraft:dirt" } end
    return { name = "minecraft:stone" }
  end
  local S = base({ monde = loin, fuel = 400, charbon = 192 })
  local ok, err = sim.lancer(S, PROG, "sable")
  verifier(ok and aLaBase(S), "revient a la base " .. tostring(err))
  verifier(stock(S) == 256, ("stock de sable : %d"):format(stock(S)))
  local sorties = 0
  for _, l in ipairs(S.sortie) do if l:find("Recolte de sable") then sorties = sorties + 1 end end
  verifier(sorties >= 2, ("%d sorties, plein refait entre elles"):format(sorties))
  print(("     duree %.0f s, charbon restant %d"):format(S.temps, compte(S.carbu.inv, "minecraft:coal")))
end

print("4. peu de carburant, pas de charbon : rentre a temps")
do
  local S = base({ fuel = 300, charbon = 0 })
  local ok, err = sim.lancer(S, PROG, "sable")
  verifier(ok and aLaBase(S), "revient a la base " .. tostring(err))
  verifier(S.t.fuel > 0, "jamais en panne (reste " .. S.t.fuel .. ")")
  verifier(stock(S) > 0 and stock(S) < 256, ("rapporte un peu de sable : %d"):format(stock(S)))
end

print("5. sable sous l'eau autorise ? non par defaut, la riviere est intacte")
do
  local S = base()
  sim.lancer(S, PROG, "sable")
  local intact = true
  for x = 10, 13 do for z = -12, 12 do
    local b = S.bloc(x, -3, z)
    if not (b and b.name == "minecraft:sand") then intact = false end
  end end
  verifier(intact, "lit de la riviere intact")
  local trous = {}
  for x = -RAYON, RAYON do for z = -RAYON, RAYON do for y = -4, -1 do
    if S.bloc(x, y, z) == nil then
      for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local v = S.bloc(x + d[1], y, z + d[2])
        if v and v.name == "minecraft:water" then trous[#trous + 1] = ("%d,%d,%d"):format(x, y, z) end
      end
    end
  end end end
  verifier(#trous == 0, "aucun trou ouvert a cote de l'eau " .. (trous[1] or ""))
  local bord = 0
  for z = -12, 12 do
    local b = S.bloc(9, -1, z)
    if b and b.name == "minecraft:sand" then bord = bord + 1 end
  end
  verifier(bord == 25, ("bande de sable au bord de l'eau intacte ou rebouchee (%d / 25)"):format(bord))
end

print("6. carriere : recolte au premier retour quand le stock est bas")
do
  local S = base({ carriere = true, kit = { { "minecraft:bucket", 1 },
    { "minecraft:crafting_table", 1 } }, charbon = 64 })
  local ok, err = sim.lancer(S, PROG, "3", "3", "9")
  verifier(ok, "carriere terminee " .. tostring(err))
  local total = 0
  for _, b in pairs(S.blocs) do
    if b and b.inv then total = total + compte(b.inv, "minecraft:sand") + compte(b.inv, "minecraft:glass") end
  end
  verifier(total >= 192, ("sable + verre (coffres et fours) : %d"):format(total))
  local ok2 = sim.lancer(S, PROG, "atelier")
  verifier(ok2 and compte(S.depot.inv, "minecraft:glass") > 0,
    ("puis pionniere atelier le cuit : %d verres"):format(compte(S.depot.inv, "minecraft:glass")))
  verifier(#S.fautes == 0, "rien creuse dans la base " .. (S.fautes[1] or ""))
  verifier(aLaBase(S) and not S.casse, "a la base, rien de casse")
end

print("7. redemarrages au hasard pendant la recolte")
math.randomseed(7)
local mauvais = 0
for essai = 1, 20 do
  local S = base()
  S.reglages = { RAYON_SABLE = 12 }
  local args = (essai % 4 == 0) and { "3", "3", "6" } or { "sable" }
  if args[1] == "3" then S.casse = nil end
  S.limiteActions = math.random(20, 1500)
  local coupures = { math.random(20, 1500), math.random(20, 1500), math.random(20, 1500) }
  local ok, err, n = lancerJusquauBout(S, args, coupures)
  local fautes = {}
  for _, f in ipairs(S.fautes) do
    if not (args[1] == "3" and f:find("creuse dans la base") and f:find(",%-?%d+,[1-9]")) then
      fautes[#fautes + 1] = f
    end
  end
  local bien = ok and aLaBase(S) and not S.casse and #fautes == 0
    and (args[1] ~= "sable" or stock(S) == 256)
  if not bien then
    mauvais = mauvais + 1
    print(("  ECHEC essai %d (%s, %d coupures) ok=%s err=%s pos=%d,%d,%d stock=%d %s"):format(
      essai, args[1], n, tostring(ok), tostring(err), S.t.x, S.t.y, S.t.z, stock(S), fautes[1] or ""))
    for i = math.max(1, #S.sortie - 6), #S.sortie do print("     > " .. S.sortie[i]) end
  end
end
verifier(mauvais == 0, ("20 essais, %d redemarrages simules"):format(totalCoupures))

print("8. base introuvable au retour : s'arrete au lieu de creuser au hasard")
do
  local S = base()
  local retire = false
  S.surveiller = function(T)
    if not retire and math.abs(T.x) + math.abs(T.z) > 6 then
      retire = true
      S.poser(0, 0, -1, nil)   -- le coffre de depot disparait
    end
  end
  local ok, err = sim.lancer(S, PROG, "sable")
  verifier(not ok and tostring(err):find("hors de la base") ~= nil, "arret : " .. tostring(err))
  verifier(S.fs.exists("etat_pionniere"), "etat garde pour reprendre")
  local dit = false
  for _, l in ipairs(S.sortie) do if l:find("perdue") then dit = true end end
  verifier(dit, "explique qu'elle est perdue")
end

print("9. tortue laissee dans un autre sens a la base : elle se recale")
for decalage = 1, 3 do
  local S = base({ kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 } } })
  S.t.dir = decalage                 -- le jeu dit autre chose que son etat
  local ok, err = sim.lancer(S, PROG, "sable")
  verifier(ok and aLaBase(S) and S.t.dir == 0 and stock(S) == 256 and #S.fautes == 0 and not S.casse,
    ("decalage %d : recolte complete, face a la carriere a la fin %s"):format(decalage, err or (S.fautes[1] or "")))
  S.t.dir = (S.t.dir + decalage) % 4 -- un virage perdu juste avant la fin
  local ok2 = sim.lancer(S, PROG, "atelier")
  local dit = false
  for _, l in ipairs(S.sortie) do if l:find("Pose un coffre a DROITE") then dit = true end end
  verifier(ok2 and not dit and S.bloc(-2, 0, 0) ~= nil and S.t.dir == 0 and not S.casse,
    ("decalage %d : pionniere atelier reconnait la base, pose les fours a gauche"):format(decalage))
end
do
  local S = base({ carriere = true })
  S.t.dir = 2                        -- laissee face au coffre de depot
  local ok, err = sim.lancer(S, PROG, "3", "3", "3")
  verifier(ok and not S.casse and #S.fautes == 0 and S.bloc(0, 0, 1) == nil and S.bloc(1, -1, 2) == nil,
    "chantier lance de travers : la carriere part quand meme devant la base " .. tostring(err))
end

print("10. la recolte ne descend pas dans la fosse de la carriere")
do
  local S = base({ carriere = true, monde = prairie, fuel = 20000 })
  S.reglages = { RAYON_SABLE = 8 }
  local dansFosse = 0
  local ok = sim.lancer(S, PROG, "4", "4", "3")
  S.surveiller = function(T)
    if T.x >= 0 and T.x <= 3 and T.z >= 1 and T.z <= 4 and T.y < 1 and not (T.x == 0 and T.z == 1) then
      dansFosse = dansFosse + 1
    end
  end
  local ok2 = sim.lancer(S, PROG, "sable", "oublier")
  verifier(ok and ok2 and dansFosse == 0, ("aucune descente dans la fosse (%d pas)"):format(dansFosse))
end

print("11. carburant juste : ne brule jamais l'etabli ni les buches du kit")
do
  local S = base({ fuel = 300, charbon = 0, kit = { { "minecraft:crafting_table", 1 },
    { "minecraft:oak_log", 32 } } })
  S.reglages = { RAYON_SABLE = 12 }
  sim.lancer(S, PROG, "sable")
  local function partout(nom)
    local n = compte(S.t.inv, nom)
    for _, b in pairs(S.blocs) do if b and b.inv then n = n + compte(b.inv, nom) end end
    return n
  end
  verifier(partout("minecraft:crafting_table") == 1, "l'etabli est toujours la")
  verifier(partout("minecraft:oak_log") == 32, ("les 32 buches sont la (%d)"):format(partout("minecraft:oak_log")))
end

print("12. une colonne creusee jusqu'au bout n'est pas revisitee")
do
  local S = base()
  local ok = sim.lancer(S, PROG, "sable")
  -- on vide les coffres : elle doit aller plus loin, sans repasser
  -- par les colonnes deja creusees jusqu'a la limite de portee
  S.depot.inv, S.tampon.inv = {}, {}
  local visites = {}
  S.surveiller = function(T)
    if T.y <= -1 then visites[T.x .. "," .. T.z] = true end
  end
  local creusees = {}
  local avant = S.creuse
  S.creuse = function(x, y, z, b) creusees[x .. "," .. z] = true; avant(x, y, z, b) end
  local ok2 = sim.lancer(S, PROG, "sable")
  local revues = 0
  for k in pairs(visites) do if not creusees[k] then revues = revues + 1 end end
  verifier(ok and ok2 and revues == 0, ("aucune descente dans un ancien trou vide (%d)"):format(revues))
end

print("13. fours servis avant de partir chercher du sable")
do
  local S = base({ charbon = 64, kit = { { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 },
    { "minecraft:sand", 64 }, { "minecraft:sand", 64 } } })
  local premiere
  S.surveiller = function(T)
    if not premiere and T.x >= 4 then
      premiere = 0
      for i = 2, 5 do
        local f = S.bloc(-i, 0, 0)
        if f and f.inv and f.inv[2] then premiere = premiere + 1 end
      end
    end
  end
  sim.lancer(S, PROG, "atelier")
  verifier(premiere == 4, ("les 4 fours ont du charbon avant la 1re sortie (%s)"):format(tostring(premiere)))
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
