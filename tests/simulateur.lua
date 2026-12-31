-- Simulateur minimal de tortue CC:Tweaked pour tester les programmes hors
-- du jeu (lua5.4). Il imite le monde (blocs, coffres, fours, poubelle),
-- l'API turtle, peripheral, fs, textutils et sleep.
--
-- Usage : lua tests/test_atelier.lua   (voir ce fichier)
-- opts.monde(x, y, z) : terrain sur mesure (bloc ou nil), sinon plage.
-- Le sable et le gravier tombent quand on creuse dessous. L'eau ne coule
-- pas mais se traverse ; l'herbe haute bloque mais se casse sans rien.
-- Recettes : four, vitre, ordinateur, lecteur de disquette, modem, et pour
-- l'usine : planches, batons, coffre, pioche, tortue, Mining Turtle (grille
-- fixe, en haut a gauche). Lecteur de disquette et ordinateur : voir periph().
local M = {}

local CUISSON = {
  ["minecraft:raw_iron"] = "minecraft:iron_ingot",
  ["minecraft:raw_gold"] = "minecraft:gold_ingot",
  ["mekanism:raw_osmium"] = "mekanism:ingot_osmium",
  ["minecraft:raw_copper"] = "minecraft:copper_ingot",
  ["minecraft:sand"] = "minecraft:glass",
  ["minecraft:red_sand"] = "minecraft:glass",
  ["minecraft:oak_log"] = "minecraft:charcoal",
  ["minecraft:birch_log"] = "minecraft:charcoal",
  ["minecraft:cobblestone"] = "minecraft:stone",
  ["minecraft:redstone_block"] = "minecraft:blaze_powder",
  ["mekanism:dust_iron"] = "minecraft:iron_ingot",
  ["mekanism:dust_gold"] = "minecraft:gold_ingot",
  ["mekanism:dust_osmium"] = "mekanism:ingot_osmium",
  ["mekanism:dust_copper"] = "minecraft:copper_ingot",
  ["mekanism:dust_steel"] = "mekanism:ingot_steel",
  ["exdeorum:unfired_porcelain_crucible"] = "exdeorum:porcelain_crucible",
}
local VALEUR_FOUR = { ["minecraft:coal"] = 8, ["minecraft:charcoal"] = 8,
  ["minecraft:coal_block"] = 80, ["minecraft:oak_log"] = 1.5, ["minecraft:lava_bucket"] = 100,
  ["mekanism:block_charcoal"] = 80 }
local VALEUR_TORTUE = { ["minecraft:coal"] = 80, ["minecraft:charcoal"] = 80,
  ["minecraft:coal_block"] = 800, ["minecraft:oak_log"] = 15, ["minecraft:lava_bucket"] = 1000,
  ["minecraft:crafting_table"] = 15, ["minecraft:chest"] = 15, ["minecraft:oak_planks"] = 15,
  ["mekanism:block_charcoal"] = 800, ["minecraft:stick"] = 5 }
local DROP = {
  ["minecraft:stone"] = "minecraft:cobblestone", ["minecraft:grass_block"] = "minecraft:dirt",
  ["minecraft:iron_ore"] = "minecraft:raw_iron", ["minecraft:coal_ore"] = "minecraft:coal",
  ["minecraft:gold_ore"] = "minecraft:raw_gold", ["minecraft:copper_ore"] = "minecraft:raw_copper",
}
local PILE = { ["functionalstorage:linking_tool"] = 1, ["minecraft:bucket"] = 16, ["minecraft:lava_bucket"] = 1, ["minecraft:water_bucket"] = 1,
  ["computercraft:disk"] = 1, ["computercraft:turtle_normal"] = 1 }
local function pile(nom)
  if nom:find("^forestry:princess_bee") or nom == "forestry:scoop" then return 1 end
  if nom:find("trash_can") or nom:find("pickaxe") or nom == "minecraft:shears" then return 1 end
  return PILE[nom] or 64
end
M.CUISSON = CUISSON
-- Abeilles : « forestry:drone_bee#Forest » porte son espece apres le # ; le
-- programme voit le nom sans le #, et l'espece dans displayName (detail).
local TITRE = { drone = "Drone", princess = "Princess", queen = "Queen" }
local function vuDe(it, detail)
  local base, espece = it.name:match("^(.-)#([^|]+)")
  return { name = base or it.name, count = it.count, damage = detail and it.damage or nil, nbt = base and it.name or nil,
    displayName = detail and espece and (espece .. " " .. TITRE[base:match("(%l+)_bee")]) or nil }
end

-- Abeille en NBT, comme Forestry l'ecrit : « ~ » a la fin du nom = analysee.
-- Princesse : #active|cachee ; drone (haploide) : #espece|numero du genome.
local function abeilleNBT(it, case)
  local base, a, b = it.name:match("^(.-)#(%a+)|(%w+)")
  local function id(e) return "forestry:" .. e:lower() end
  local function paire(x, y) return { active = { value = x, dominant = 1 }, inactive = { value = y or x, dominant = 0 } } end
  local g = { ["forestry:bee_species"] = paire(id(a), base:find("princess") and id(b) or id(a)),
    ["forestry:lifespan"] = paire(a == "Cultivated" and 10 or 30), ["forestry:speed"] = paire(a == "Cultivated" and 1.2000000476837158 or 0.6000000238418579),
    ["forestry:fertility"] = paire(2), ["forestry:temperature_tolerance"] = paire("NONE"),
    ["forestry:humidity_tolerance"] = paire(a == "Forest" and "BOTH_1" or "DOWN_1"), ["forestry:flower_type"] = paire("forestry:flower_type_vanilla"),
    ["forestry:activity"] = paire("forestry:activity_diurnal"), ["forestry:bee_effect"] = paire("forestry:bee_effect_none"),
    ["forestry:tolerates_rain"] = paire(0), ["forestry:cave_dwelling"] = paire(0), ["forestry:pollination"] = paire(5) }
  return { Slot = case, id = base, count = it.count, components = { ["forestry:analyzed"] = it.name:find("~", 1, true) and 1 or 0,
    ["forestry:genome"] = { karyotype = "forestry:bee_species", genome = g } } }
end

local function cle(x, y, z) return x .. "," .. y .. "," .. z end
local DX = { [0] = 0, 1, 0, -1 }
local DZ = { [0] = 1, 0, -1, 0 }

function M.nouveau(opts)
  opts = opts or {}
  local S = { blocs = {}, temps = 0, actions = 0, journal = {}, sortie = {},
    limiteActions = nil, dossier = opts.dossier or os.tmpname() .. "_d" }
  os.execute("rm -rf " .. S.dossier .. " && mkdir -p " .. S.dossier)
  local T = { x = 0, y = 0, z = 0, dir = 0, inv = {}, sel = 1, fuel = opts.fuel or 2000,
    gauche = nil, droite = "minecraft:diamond_pickaxe" }
  S.t = T

  -- Monde : sable jusqu'a -4, pierre jusqu'a -40, bedrock en -41
  function S.bloc(x, y, z)
    local b = S.blocs[cle(x, y, z)]
    if b ~= nil then return b or nil end
    if opts.monde then return opts.monde(x, y, z) end
    if y >= 0 then return nil end
    if y >= -4 then return { name = "minecraft:sand" } end
    if y <= -41 then return { name = "minecraft:bedrock" } end
    local h = (x * 7349 + y * 1931 + z * 3571) % 97
    if h == 0 then return { name = "minecraft:iron_ore" } end
    if h == 1 then return { name = "minecraft:coal_ore" } end
    return { name = "minecraft:stone" }
  end
  -- Sugar Cane : sur une autre canne, ou sur terre / sable / herbe touchant de l'eau
  function S.canneTient(x, y, z)
    local d = S.bloc(x, y - 1, z)
    if not d then return false end
    if d.name == "minecraft:sugar_cane" then return true end
    if not ({ ["minecraft:sand"] = 1, ["minecraft:dirt"] = 1, ["minecraft:grass_block"] = 1 })[d.name] then return false end
    for i = 0, 3 do
      local v = S.bloc(x + DX[i], y - 1, z + DZ[i])
      if v and v.name == "minecraft:water" then return true end
    end
    return false
  end
  local fours = {}       -- les fours seulement : avancerTemps passe a chaque action
  function S.poser(x, y, z, b)
    local c = cle(x, y, z)
    S.blocs[c] = b or false
    fours[c] = b and b.name == "minecraft:furnace" and b or nil
  end
  -- coffre double : deux cases, un seul contenu de 54 cases
  function S.coffreDouble(x, y, z, x2, z2)
    local b = { name = "minecraft:chest", inv = {}, taille = 54 }
    b.cases = { { x, y, z }, { x2, y, z2 } }
    S.poser(x, y, z, b)
    S.poser(x2, y, z2, b)
    return b
  end
  function S.coffre(x, y, z, taille)
    S.poser(x, y, z, { name = "minecraft:chest", inv = {}, taille = taille or 27 })
    return S.bloc(x, y, z)
  end

  local function tic(dt)
    S.actions = S.actions + 1
    -- une fois arretee, toute action echoue jusqu'au relancement (un
    -- pcall du programme ne peut pas avaler l'arret)
    if S.arretee then error("REDEMARRAGE_SIMULE", 0) end
    -- S.arretSi() : arret simule des que la condition est vraie (verifiee toutes
    -- les 10 actions), pour des tests qui doivent s'arreter a un moment precis
    if S.arretSi and S.actions % 10 == 0 and S.arretSi() then
      S.arretSi = nil
      S.arretee = true
      error("REDEMARRAGE_SIMULE", 0)
    end
    if S.limiteActions and S.actions >= S.limiteActions then
      S.limiteActions = nil
      S.arretee = true
      error("REDEMARRAGE_SIMULE", 0)
    end
    S.avancerTemps(dt or 0.4)
  end

  -- Fours : un item toutes les 10 s s'il y a du combustible
  function S.avancerTemps(dt)
    S.temps = S.temps + dt
    if S.surTemps then S.surTemps(dt) end
    -- Analyzer : 100 mB de miel et 31 s par pile, s'il a du courant (cable
    -- voisin sous un Solar Generator) ; une pile deja analysee passe pour rien
    local A = S.analyzer
    if A then
      local can = A.inv[2]
      if can and A.miel <= 9000 then
        A.miel, can.count = A.miel + 1000, can.count - 1
        if can.count == 0 then A.inv[2] = nil end
      end
      if not A.inv[1] then
        for s = 3, 8 do if A.inv[s] then A.inv[1], A.inv[s], A.prog = A.inv[s], nil, 0; break end end
      end
      local it, courant = A.inv[1], false
      for i = 0, 3 do
        local x, y, z = A.pos[1] + DX[i], A.pos[2], A.pos[3] + DZ[i]
        local c, sol = S.bloc(x, y, z), S.bloc(x, y + 1, z)
        courant = courant or c and sol and c.name == "mekanism:basic_universal_cable" and sol.name == "mekanismgenerators:solar_generator"
      end
      if it then
        local faite = it.name:find("~", 1, true)
        if faite or courant and A.miel >= 100 and not S.nuit then A.prog = A.prog + dt end
        if A.prog >= (faite and 1 or 31) then
          for s = 9, 12 do
            if not A.inv[s] then
              if not faite then it.name = it.name .. "~"; A.miel = A.miel - 100; S.analyses = (S.analyses or 0) + 1 end
              A.inv[s], A.inv[1] = it, nil
              break
            end
          end
        end
      end
    end
    -- Porcelain Crucible (Ex Deorum) : 1 mB toutes les 10 ticks au-dessus d'une Torch
    for k, b in pairs(S.blocs) do
      if b and b.solides then
        local x, y, z = k:match("(-?%d+),(-?%d+),(-?%d+)")
        local d = S.bloc(tonumber(x), tonumber(y) - 1, tonumber(z))
        if d and d.name == "minecraft:torch" then
          local n = math.min(b.solides, 2 * dt, 4000 - b.lave)
          b.solides, b.lave = b.solides - n, b.lave + n
        end
      end
    end
    for _, b in pairs(fours) do
      do
        b.prog = (b.prog or 0) + dt
        while b.prog >= 10 do
          b.prog = b.prog - 10
          local e = b.inv[1]
          if not e then b.prog = 0 break end
          local prod = CUISSON[e.name]
          local o = b.inv[3]
          if not prod or (o and (o.name ~= prod or o.count >= 64)) then b.prog = 0 break end
          if (b.brule or 0) <= 0 then
            local c = b.inv[2]
            if not c then b.prog = 0 break end
            b.brule = VALEUR_FOUR[c.name] or 0
            c.count = c.count - 1
            if c.count == 0 then
              b.inv[2] = (c.name == "minecraft:lava_bucket") and { name = "minecraft:bucket", count = 1 } or nil
            end
          end
          b.brule = b.brule - 1
          e.count = e.count - 1
          if e.count == 0 then b.inv[1] = nil end
          if o then o.count = o.count + 1 else b.inv[3] = { name = prod, count = 1 } end
        end
      end
    end
  end

  local function liquide(b) return b and (b.name == "minecraft:water" or b.name == "minecraft:lava") end
  S.liquide = liquide
  local TOMBE = { ["minecraft:sand"] = true, ["minecraft:red_sand"] = true, ["minecraft:gravel"] = true }
  -- Le sable au-dessus d'un trou tombe jusqu'a un bloc (ou la tortue)
  local function gravite(x, y, z)
    local yy = y + 1
    while true do
      local b = S.bloc(x, yy, z)
      if not (b and TOMBE[b.name]) then return end
      local bas = yy - 1
      while true do
        local d = S.bloc(x, bas - 1, z)
        if (d and not liquide(d)) or (T.x == x and T.y == bas - 1 and T.z == z) then break end
        bas = bas - 1
      end
      if T.x == x and T.y == bas and T.z == z then return end
      S.poser(x, yy, z, nil)
      S.poser(x, bas, z, { name = b.name })
      S.chutes = (S.chutes or 0) + 1
      yy = yy + 1
    end
  end
  S.gravite = gravite

  local function devant(sens)
    if sens == "haut" then return T.x, T.y + 1, T.z end
    if sens == "bas" then return T.x, T.y - 1, T.z end
    return T.x + DX[T.dir], T.y, T.z + DZ[T.dir]
  end

  -- Inventaire de la tortue
  local function ajouter(nom, n, selFirst)
    -- comme CC:Tweaked pour suck : la case choisie d'abord (vide ou meme objet)
    if selFirst then
      local it = T.inv[T.sel]
      if not it then
        local k = math.min(n, pile(nom)); T.inv[T.sel] = { name = nom, count = k }; n = n - k
      elseif it.name == nom and it.count < pile(nom) then
        local k = math.min(n, pile(nom) - it.count); it.count = it.count + k; n = n - k
      end
      if n == 0 then return 0 end
    end
    for s = 1, 16 do
      local it = T.inv[s]
      if it and it.name == nom and it.count < pile(nom) then
        local k = math.min(n, pile(nom) - it.count); it.count = it.count + k; n = n - k
      end
      if n == 0 then return 0 end
    end
    local ordre = { T.sel }
    for s = 1, 16 do if s ~= T.sel then ordre[#ordre + 1] = s end end
    for _, s in ipairs(ordre) do
      if not T.inv[s] then
        local k = math.min(n, pile(nom)); T.inv[s] = { name = nom, count = k }; n = n - k
      end
      if n == 0 then return 0 end
    end
    return n
  end
  S.ajouter = ajouter
  local function retirer(s, n)
    local it = T.inv[s]; it.count = it.count - n
    if it.count <= 0 then T.inv[s] = nil end
  end

  -- Faces d'inventaire : comportement des cotes d'un four (vanilla)
  local function inserer(b, face, nom, n)
    if b.name:find("trash_can") then return n end
    if b.name == "computercraft:disk_drive" then
      if b.inv[1] or nom ~= "computercraft:disk" then return 0 end
      b.inv[1] = { name = nom, count = 1 }
      os.execute("mkdir -p " .. S.dossier .. "/disk")
      return 1
    end
    if b.name == "minecraft:furnace" then
      local slot
      if face == "haut" then slot = 1
      elseif VALEUR_FOUR[nom] then slot = 2
      else return 0 end
      local it = b.inv[slot]
      if it and it.name ~= nom then return 0 end
      local k = math.min(n, pile(nom) - (it and it.count or 0))
      if k <= 0 then return 0 end
      if it then it.count = it.count + k else b.inv[slot] = { name = nom, count = k } end
      return k
    end
    if b.inv and b.tiroirs then
      if S.refuserObjet == nom then return 0 end    -- plus de case pour cet objet
      -- Storage Controller : une case = un type d'objet, jusqu'a 512 (2x2 : 8 piles)
      local CAP = 512
      local reste = n
      if b.ordre then
        -- comme CC:Tweaked + NeoForge : premiere case qui accepte, dans l'ordre (vide ou meme objet)
        for s = 1, b.taille do
          if reste == 0 then break end
          local it = b.inv[s]
          if not it then
            local k = math.min(reste, CAP); b.inv[s] = { name = nom, count = k }; reste = reste - k
          elseif it.name == nom and it.count < CAP then
            local k = math.min(reste, CAP - it.count); it.count = it.count + k; reste = reste - k
          end
        end
        return n - reste
      end
      for s = 1, b.taille do
        local it = b.inv[s]
        if it and it.name == nom and it.count < CAP then
          local k = math.min(reste, CAP - it.count); it.count = it.count + k; reste = reste - k
        end
      end
      for s = 1, b.taille do
        if reste == 0 then break end
        if not b.inv[s] then
          local k = math.min(reste, CAP); b.inv[s] = { name = nom, count = k }; reste = reste - k
        end
      end
      return n - reste
    end
    if b.name == "forestry:analyzer" then   -- case 2 : Honey Can ; 3 a 8 : abeilles
      local d, f = 3, 8
      if nom == "forestry:can" then d, f = 2, 2 elseif not nom:find("_bee#") then return 0 end
      for s = d, f do
        local it = b.inv[s]
        if not it then b.inv[s] = { name = nom, count = n }; return n end
        if it.name == nom and it.count + n <= pile(nom) then it.count = it.count + n; return n end
      end
      return 0
    end
    if b.name == "forestry:apiary" then     -- princesse en 1, drones en 2, rien ailleurs
      local s = nom:find("princess_bee") and 1 or nom:find("drone_bee") and 2
      local it = s and b.inv[s]
      if not s or (it and it.name ~= nom) then return 0 end
      local k = math.min(n, pile(nom) - (it and it.count or 0))
      if k <= 0 then return 0 end
      b.inv[s] = { name = nom, count = k + (it and it.count or 0) }
      return k
    end
    if b.inv then
      local reste = n
      for s = 1, b.taille do
        local it = b.inv[s]
        if it and it.name == nom and it.count < pile(nom) then
          local k = math.min(reste, pile(nom) - it.count); it.count = it.count + k; reste = reste - k
        end
      end
      for s = 1, b.taille do
        if reste == 0 then break end
        if not b.inv[s] then
          local k = math.min(reste, pile(nom)); b.inv[s] = { name = nom, count = k }; reste = reste - k
        end
      end
      return n - reste
    end
    return 0
  end
  local function extraire(b, face, n)
    if b.name == "minecraft:furnace" then
      local slots = face == "bas" and { 3, 2 } or { 1 }
      for _, s in ipairs(slots) do
        local it = b.inv[s]
        if it and (s ~= 2 or it.name == "minecraft:bucket") then
          local k = math.min(n, it.count)
          local nom = it.name
          it.count = it.count - k
          if it.count == 0 then b.inv[s] = nil end
          return nom, k
        end
      end
      return nil
    end
    if b.inv then
      local nom, pris = nil, 0
      for s = b.name == "forestry:apiary" and 3 or b.name == "forestry:analyzer" and 9 or 1, b.taille do
        local it = b.inv[s]
        if it and (nom == nil or it.name == nom) then
          nom = it.name
          local k = math.min(n - pris, it.count)
          it.count = it.count - k; pris = pris + k
          if it.count == 0 then b.inv[s] = nil end
          if pris >= n then break end
        end
      end
      return nom, pris
    end
    return nil
  end

  local turtle = {}
  local function bouger(sens, dx, dy, dz)
    return function()
      tic()
      if T.fuel <= 0 then return false, "Out of fuel" end
      local x, y, z
      if sens == "avant" then x, y, z = T.x + DX[T.dir], T.y, T.z + DZ[T.dir]
      else x, y, z = T.x + dx, T.y + dy, T.z + dz end
      local b = S.bloc(x, y, z)
      if b and not liquide(b) then return false, "Movement obstructed" end
      local ax, ay, az = T.x, T.y, T.z
      T.x, T.y, T.z = x, y, z
      T.fuel = T.fuel - 1
      S.pas = (S.pas or 0) + 1
      if b then S.dansLEau = (S.dansLEau or 0) + 1 end
      gravite(ax, ay, az)       -- ce qui reposait sur la tortue tombe
      if S.surveiller then S.surveiller(T) end
      return true
    end
  end
  turtle.forward = bouger("avant")
  local travaille   -- Metallurgic Infuser simule (defini plus bas)
  turtle.up = bouger("haut", 0, 1, 0)
  turtle.down = bouger("bas", 0, -1, 0)
  turtle.turnLeft = function() tic(); T.dir = (T.dir + 3) % 4; return true end
  turtle.turnRight = function() tic(); T.dir = (T.dir + 1) % 4; return true end
  for _, sens in ipairs({ "avant", "haut", "bas" }) do
    local suf = ({ avant = "", haut = "Up", bas = "Down" })[sens]
    turtle["detect" .. suf] = function()
      tic(0.05)
      local b = S.bloc(devant(sens))
      return b ~= nil and not liquide(b)
    end
    turtle["inspect" .. suf] = function()
      tic(0.05)
      local b = S.bloc(devant(sens))
      if not b then return false, "No block to inspect" end
      if b.pret and S.temps >= b.pret then b.pret, b.state.level = nil, 8 end
      return true, { name = b.name, state = b.state or { level = 0 }, tags = b.tags or {} }
    end
    turtle["dig" .. suf] = function(cote)
      tic()
      local x, y, z = devant(sens)
      local b = S.bloc(x, y, z)
      if not b or liquide(b) then return false, "Nothing to dig here" end
      if b.name == "minecraft:bedrock" then return false, "Cannot break unbreakable block" end
      -- comme TurtleToolCommand : le cote gauche d'abord ; les Shears (mod
      -- regne-recettes) ne cassent que les feuilles, et les rendent entieres
      local outil
      for _, o in ipairs({ cote ~= "right" and T.gauche or false, cote ~= "left" and T.droite or false }) do
        if o == "minecraft:diamond_pickaxe"
            or (o == "forestry:scoop" and b.name:find("^forestry:.*_hive$"))
            or ((o == "minecraft:shears" or o == "exdeorum:crook") and b.name:find("_leaves$")) then
          outil = outil or o
        end
      end
      if not outil then return false, "No tool to dig with" end
      S.poser(x, y, z, nil)
      -- Ex Deorum : une feuille sur S.chanceVer donne un Silkworm ; infestee
      -- (200 s apres la pose du ver, a moins de 7 blocs), une sur deux un String
      if outil == "exdeorum:crook" then
        local v = S.ver
        if v and S.temps - v.t >= 200 and math.max(math.abs(x - v.x), math.abs(y - v.y), math.abs(z - v.z)) <= 6 then
          S.infestees = (S.infestees or 0) + 1
          if S.infestees % 2 == 0 then ajouter("minecraft:string", 1) end
        else
          S.cassees = (S.cassees or 0) + 1
          if S.cassees % (S.chanceVer or 30) == 0 then ajouter("exdeorum:silkworm", 1) end
        end
        if S.creuse then S.creuse(x, y, z, b) end
        gravite(x, y, z)
        return true
      end
      if outil == "minecraft:shears" then
        ajouter(b.name, 1)
        S.cueillies = (S.cueillies or 0) + 1
        gravite(x, y, z)
        return true
      end
      if b.name:find("^forestry:.*_hive$") then     -- la pioche detruit la ruche pour rien
        S.ruchesPerdues = (S.ruchesPerdues or 0) + (outil == "forestry:scoop" and 0 or 1)
        for _, it in ipairs(outil == "forestry:scoop" and S.ruche(b.name) or {}) do ajouter(it[1], it[2]) end
        return true
      end
      local nom = DROP[b.name] or b.name
      local vide = b.inv and next(b.inv) == nil
      if b.cases then       -- moitie d'un coffre double : l'autre devient un coffre simple
        for _, c in ipairs(b.cases) do
          if not (c[1] == x and c[2] == y and c[3] == z) then S.coffre(c[1], c[2], c[3]) end
        end
      end
      -- le coffre Ender se rend lui-meme, sans rien emporter (contenu partage)
      if b.inv and b.name ~= "enderstorage:ender_chest" then
        for _, it in pairs(b.inv) do ajouter(it.name, it.count) end
      end
      -- Forestry : la hache est exigee ; a la pioche, detruit sans rien rendre
      if b.name == "forestry:analyzer" or b.name == "forestry:apiary" then
        S.casse = (S.casse or 0) + 1
        return true
      end
      if b.donne then ajouter(b.donne[1], b.donne[2])       -- minerai qui donne plusieurs objets
      elseif not b.rien then ajouter(nom, 1) end
      if b.name == "minecraft:composter" and b.state.level == 8 then ajouter("minecraft:bone_meal", 1) end
      if S.creuse then S.creuse(x, y, z, b) end
      gravite(x, y, z)
      -- S.passageCoffres : un coffre VIDE peut etre casse (passage aux Drawers)
      if S.passageCoffres and vide and b.name == "minecraft:chest" then return true end
      if b.name == "minecraft:chest" or b.name == "minecraft:furnace" or b.name:find("trash") then
        S.casse = (S.casse or 0) + 1
        S.journal[#S.journal + 1] = "BLOC PROTEGE CASSE : " .. b.name .. " en " .. cle(x, y, z)
      end
      return true
    end
    turtle["place" .. suf] = function(texte)
      tic()
      local x, y, z = devant(sens)
      local it = T.inv[T.sel]
      if not it then return false, "No items to place" end
      local b = S.bloc(x, y, z)
      -- Item Frame (entite, S.cadres) : pose contre le bloc suivant, puis rempli
      S.cadres = S.cadres or {}
      local cadre = S.cadres[cle(x, y, z)]
      if cadre then
        if cadre.objet then return false, "Cannot place item here" end
        cadre.objet = it.name
        retirer(T.sel, 1)
        return true
      end
      if it.name == "minecraft:item_frame" then
        if b or not S.bloc(2 * x - T.x, 2 * y - T.y, 2 * z - T.z) then return false, "Cannot place item here" end
        S.cadres[cle(x, y, z)] = {}
        retirer(T.sel, 1)
        return true
      end
      if it.name:find("_bee#") then return false, "Cannot place item here" end
      if it.name == "minecraft:dandelion" or it.name == "minecraft:poppy" then
        local sol = S.bloc(x, y - 1, z)
        if not sol or sol.name ~= "minecraft:grass_block" then return false, "Cannot place block here" end
      end
      -- Composter : 30 % de chance par pousse (toujours au premier), plein a 7,
      -- Bone Meal forme 1 s plus tard (niveau 8)
      if b and b.name == "minecraft:composter" then
        if b.state.level >= 7 or not (it.name:find("sapling") or it.name:find("leaves") or it.name == "minecraft:sugar_cane") then
          return false, "Cannot place item here"
        end
        S.composte = (S.composte or 0) + 1
        if b.state.level == 0 or (S.composte * 7) % 10 < 3 then b.state.level = b.state.level + 1 end
        if b.state.level == 7 then b.pret = S.temps + 1 end
        retirer(T.sel, 1)
        return true
      end
      if it.name == "minecraft:bucket" and b and b.solides then
        if b.lave < 1000 then return false, "Cannot place item here" end
        b.lave = b.lave - 1000
        retirer(T.sel, 1)
        ajouter("minecraft:lava_bucket", 1)
        return true
      end
      if it.name == "minecraft:bucket" then
        -- Basic Fluid Tank : un seau vide devient un Lava Bucket tant qu'il reste de la lave
        if b and b.name == "mekanism:basic_fluid_tank" and (b.seaux or 0) > 0 then
          b.seaux = b.seaux - 1
          retirer(T.sel, 1)
          ajouter("minecraft:lava_bucket", 1)
          return true
        end
        -- source d'eau ou de lave : le seau se remplit, la case se vide
        if b and liquide(b) and ((b.state or {}).level or 0) == 0 and not (S.refuserSeau and b.name == "minecraft:water") then
          S.poser(x, y, z, nil)
          retirer(T.sel, 1)
          ajouter(b.name == "minecraft:water" and "minecraft:water_bucket" or "minecraft:lava_bucket", 1)
          return true
        end
        return false
      end
      -- seau d'eau : il faut un bloc plein derriere la case, sinon l'eau irait
      -- dans la tortue elle-meme ; la lave voisine (source) devient obsidienne
      if it.name == "minecraft:water_bucket" then
        if b and not liquide(b) then return false end
        local fond = S.bloc(2 * x - T.x, 2 * y - T.y, 2 * z - T.z)
        if not fond or liquide(fond) then S.eauDansTortue = true; return false end
        S.poser(x, y, z, { name = "minecraft:water" })
        for _, v in ipairs({ { 0, -1, 0 }, { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }) do
          local l = S.bloc(x + v[1], y + v[2], z + v[3])
          if l and l.name == "minecraft:lava" then S.poser(x + v[1], y + v[2], z + v[3], { name = "minecraft:obsidian" }) end
        end
        S.eauVersee = (S.eauVersee or 0) + 1
        retirer(T.sel, 1)
        ajouter("minecraft:bucket", 1)
        return true
      end
      -- Shears : tond un mouton (S.moutons = { { x, y, z, laine, nom } }) situe
      -- a 1 ou 2 blocs dans ce sens (portee de 1,5 bloc, mouton de 1,3 de haut)
      if it.name == "minecraft:shears" then
        for _, m in ipairs(S.moutons or {}) do
          -- S.repousse : secondes pour que la laine revienne (mouton ne d'un oeuf)
          if m.oeuf and m.laine == 0 and S.repousse and S.temps - m.tondu >= S.repousse then m.laine = m.repousse or 1 end
          if m.x == x and m.z == z and (y == m.y or (sens == "bas" and y == m.y + 1)) and (m.laine or 0) > 0 then
            ajouter(m.nom or "minecraft:white_wool", m.laine)
            m.laine, m.tondu = 0, S.temps
            S.tontes = (S.tontes or 0) + 1
            return true
          end
        end
        return false, "Cannot place item here"
      end
      -- oeuf de mouton : sur le bloc voisin (le mouton nait alors dans la case de
      -- la tortue, S.moutonDansTortue) ou sur celui d'apres (il nait devant)
      if it.name == "minecraft:sheep_spawn_egg" then
        local cx, cy, cz = x, y, z
        if b then cx, cy, cz = T.x, T.y, T.z; S.moutonDansTortue = true
        elseif not S.bloc(2 * x - T.x, 2 * y - T.y, 2 * z - T.z) then return false, "Cannot place item here" end
        S.moutons = S.moutons or {}
        S.moutons[#S.moutons + 1] = { x = cx, y = cy, z = cz, oeuf = true, tondu = 0,
          laine = S.laineOeuf or 2, nom = S.couleurOeuf }
        retirer(T.sel, 1)
        return true
      end
      -- Linking Tool (Functional Storage) : utilise sur le Controller puis sur un Drawer
      if it.name == "functionalstorage:linking_tool" then
        if not b then return false, "Nothing to use the tool on" end
        if b.name == "functionalstorage:storage_controller" then S.outilLie = b; return true end
        local n = b.name:match("^functionalstorage:[%l_]+_([124])$")
        if not n then return false end
        if not S.outilLie or S.refuserLiaison then return false end
        if not b.lie then
          b.lie = true
          S.outilLie.taille = S.outilLie.taille + tonumber(n)
        end
        return true
      end
      if it.name == "exdeorum:silkworm" then
        if not (b and b.name:find("_leaves$")) then return false, "Cannot place item here" end
        S.ver = { t = S.temps, x = x, y = y, z = z }
        S.vers = (S.vers or 0) + 1
        retirer(T.sel, 1)
        return true
      end
      if b and not liquide(b) then return false, "Cannot place block here" end
      if it.name == "minecraft:sugar_cane" and not S.canneTient(x, y, z) then
        return false, "Cannot place block here"
      end
      if it.name == "minecraft:lava_bucket" then
        if b and not liquide(b) then return false, "Cannot place block here" end
        local fond = S.bloc(2 * x - T.x, 2 * y - T.y, 2 * z - T.z)
        local durcie = false      -- une source d'eau contre elle : Obsidian aussitot
        for _, v in ipairs({ { 0, 1, 0 }, { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }) do
          local l = S.bloc(x + v[1], y + v[2], z + v[3])
          if l and l.name == "minecraft:water" then durcie = true end
        end
        if durcie and (not fond or liquide(fond)) then return false end
        S.poser(x, y, z, { name = durcie and "minecraft:obsidian" or "minecraft:lava" })
        retirer(T.sel, 1)
        ajouter("minecraft:bucket", 1)
        return true
      end
      local nb = { name = it.name, texte = texte }
      if it.name == "forestry:apiary" then nb.inv = {}; nb.taille = 9; S.apiary = S.apiary or nb; S.apiaries = S.apiaries or {}; table.insert(S.apiaries, nb) end
      if it.name == "forestry:analyzer" then nb.inv = {}; nb.taille = 12; nb.miel, nb.pos = 0, { x, y, z }; S.analyzer = nb end
      -- Advanced Peripherals : l'avant est a l'oppose du regard du faux joueur.
      -- CC:Tweaked (TurtlePlaceCommand.deploy) le place face au bloc d'appui :
      -- celui d'apres, sinon le sol de la case, sinon la tortue elle-meme
      if it.name == "advancedperipherals:block_reader" then
        local dx, dy, dz = x - T.x, y - T.y, z - T.z            -- regard vers le bloc d'apres
        if not S.bloc(x + dx, y + dy, z + dz) then
          if dy == 0 and S.bloc(x, y - 1, z) then dx, dy, dz = 0, -1, 0 else dx, dy, dz = -dx, -dy, -dz end
        end
        nb.vise = { x - dx, y - dy, z - dz }
      end
      if it.name == "mekanism:metallurgic_infuser" then nb.mek = { mode = "NONE", quantite = 0 } end
      if it.name == "mekanism:enrichment_chamber" then nb.mek = { mode = "NONE", quantite = 0, chambre = true } end
      if it.name == "mekanism:crusher" then nb.mek = { mode = "NONE", quantite = 0, broyeur = { x, y, z } } end
      if it.name == "minecraft:oak_sapling" then
        local sol = S.bloc(x, y - 1, z)
        if not sol or not (sol.name:find("dirt") or sol.name:find("grass_block")) then return false, "Cannot place block here" end
        nb.plante = S.temps
      end
      if it.name == "minecraft:furnace" then nb.inv = {} end
      if it.name == "functionalstorage:storage_controller" then nb.inv = {}; nb.taille = 0; nb.tiroirs = true end
      if it.name == "minecraft:chest" then
        nb.inv = {}; nb.taille = 27; nb.face = T.dir
        -- a cote d'un coffre simple de meme face : un coffre double
        local g = (T.dir + 1) % 4
        for _, k in ipairs({ 1, -1 }) do
          local vx, vz = x + k * DX[g], z + k * DZ[g]
          local v = S.bloc(vx, y, vz)
          if v and v.name == "minecraft:chest" and v.face == T.dir and not v.cases and sens == "avant" and not nb.cases then
            nb = { name = it.name, inv = v.inv, taille = 54, face = T.dir, cases = { { x, y, z }, { vx, y, vz } } }
            S.poser(vx, y, vz, nb)
          end
        end
      end
      if it.name == "generatorgalore:copper_generator" then nb.inv = {}; nb.taille = 2; nb.fe = 0; nb.state = { lit = false } end
      if it.name == "minecraft:composter" then nb.state = { level = 0 } end
      if it.name == "exdeorum:porcelain_crucible" then nb.solides, nb.lave = 0, 0 end
      if it.name == "minecraft:torch" then
        local sol = S.bloc(x, y - 1, z)
        if not sol or liquide(sol) then return false, "Cannot place block here" end
      end
      if it.name == "mekanism:basic_fluid_tank" then nb.seaux = S.seauxDuTank or 0 end
      if it.name == "computercraft:disk_drive" then nb.inv = {}; nb.taille = 1 end
      if it.name == "computercraft:turtle_normal" then nb.inv = {}; nb.taille = 16 end
      -- coffres Ender de meme couleur : un seul contenu, partage (S.ender)
      if it.name == "enderstorage:ender_chest" then
        S.ender = S.ender or {}
        nb.inv = S.ender; nb.taille = 27
      end
      S.poser(x, y, z, nb)
      retirer(T.sel, 1)
      return true
    end
    turtle["attack" .. suf] = function()
      tic(0.05)
      local cadre = S.cadres and S.cadres[cle(devant(sens))]
      if not cadre then return false, "Nothing to attack here" end
      if cadre.objet then ajouter(cadre.objet, 1); cadre.objet = nil
      else S.cadres[cle(devant(sens))] = nil; ajouter("minecraft:item_frame", 1) end
      return true
    end
    turtle["drop" .. suf] = function(n)
      tic(0.05)
      if n ~= nil and (n < 0 or n > 64) then error("Item count " .. n .. " out of range", 2) end
      local it = T.inv[T.sel]
      if not it then return false, "No items to drop" end
      n = math.min(n or it.count, it.count)
      local b = S.bloc(devant(sens))
      local face = ({ avant = "cote", haut = "bas", bas = "haut" })[sens]
      if not b then
        S.auSol = (S.auSol or 0) + n
        retirer(T.sel, n)
        return true
      end
      if b.solides then             -- une Cobblestone (250 mB) a la fois, 1000 mB en attente au plus
        if it.name ~= "minecraft:cobblestone" or b.solides + 250 > 1000 then return false, "No space for items" end
        b.solides = b.solides + 250
        retirer(T.sel, 1)
        return true
      end
      if b.mek then
        local M = b.mek
        if M.mode == "EXTRA" then
          local apport = ({ ["minecraft:redstone"] = "redstone", ["minecraft:coal"] = "carbon",
            ["minecraft:charcoal"] = "carbon" })[it.name]
          if not apport or (M.quantite > 0 and M.infuse ~= apport) then return false, "No space for items" end
          M.infuse = apport; M.quantite = M.quantite + 10 * n
          retirer(T.sel, n); return true
        elseif M.mode == "INPUT" or M.mode == "INPUT_OUTPUT" then
          if M.entree and M.entree.name ~= it.name then return false, "No space for items" end
          M.vu = S.temps
          M.entree = { name = it.name, count = (M.entree and M.entree.count or 0) + n }
          retirer(T.sel, n); return true
        end
        return false, "No space for items"
      end
      if not (b.inv or b.name:find("trash_can")) then
        S.auSol = (S.auSol or 0) + n; retirer(T.sel, n); return true
      end
      local nom = it.name
      local k = inserer(b, face, nom, n)
      if b.name:find("trash_can") then k = n; S.poubelle = (S.poubelle or 0) + n end
      if k == 0 then return false, "No space for items" end
      retirer(T.sel, k)
      return true
    end
    turtle["suck" .. suf] = function(n)
      tic(0.05)
      if n ~= nil and (n < 0 or n > 64) then error("Item count " .. n .. " out of range", 2) end
      n = n or 64
      local b = S.bloc(devant(sens))
      local sol = S.sol and S.sol[cle(devant(sens))]
      if (not b or liquide(b)) and sol and #sol > 0 then
        -- items au sol devant la tortue (entites)
        local it = table.remove(sol, 1)
        local reste = ajouter(it.name, it.count)
        if reste > 0 then table.insert(sol, 1, { name = it.name, count = reste }) end
        return reste < it.count
      end
      if b and b.mek then
        travaille(b)
        local M = b.mek
        if M.mode ~= "OUTPUT" or not M.sortie then return false, "No items to take" end
        local k = math.min(M.sortie.count, 64)
        local reste = ajouter(M.sortie.name, k, true)
        M.sortie.count = M.sortie.count - (k - reste)
        if M.sortie.count == 0 then M.sortie = nil end
        return reste < k
      end
      if not b or not (b.inv) then return false, "No items to take" end
      local face = ({ avant = "cote", haut = "bas", bas = "haut" })[sens]
      -- verifie la place avant d'extraire
      local libre = false
      for s = 1, 16 do if not T.inv[s] then libre = true end end
      if not libre then return false, "No space for items" end
      local nom, k = extraire(b, face, n)
      if not nom or k == 0 then return false, "No items to take" end
      local reste = ajouter(nom, k, true)
      if reste > 0 then inserer(b, face, nom, reste) end
      return true
    end
  end
  turtle.select = function(s) T.sel = s; return true end
  turtle.getSelectedSlot = function() return T.sel end
  turtle.getItemCount = function(s) s = s or T.sel; return T.inv[s] and T.inv[s].count or 0 end
  turtle.getItemSpace = function(s)
    s = s or T.sel; local it = T.inv[s]
    return it and (pile(it.name) - it.count) or 64
  end
  turtle.getItemDetail = function(s, detail)
    s = s or T.sel; local it = T.inv[s]
    return it and vuDe(it, detail) or nil
  end
  turtle.compareTo = function(s)
    local a, b = T.inv[T.sel], T.inv[s]
    return a ~= nil and b ~= nil and a.name == b.name
  end
  turtle.transferTo = function(s, n)
    tic(0.05)
    local a = T.inv[T.sel]
    if not a then return false end
    n = math.min(n or a.count, a.count)
    local b = T.inv[s]
    if b and b.name ~= a.name then return false end
    local k = math.min(n, pile(a.name) - (b and b.count or 0))
    if k <= 0 then return false end
    if b then b.count = b.count + k else T.inv[s] = { name = a.name, count = k } end
    retirer(T.sel, k)
    return true
  end
  turtle.getFuelLevel = function() return T.fuel end
  turtle.getFuelLimit = function() return 20000 end
  turtle.refuel = function(n)
    local it = T.inv[T.sel]
    if not it or not VALEUR_TORTUE[it.name] then return false, "Items not combustible" end
    if n == 0 then return true end
    n = math.min(n or it.count, it.count)
    T.fuel = T.fuel + n * VALEUR_TORTUE[it.name]
    local nom = it.name
    retirer(T.sel, n)
    if nom == "minecraft:lava_bucket" then ajouter("minecraft:bucket", n) end
    return true
  end
  local function equiper(cote)
    return function()
      tic()
      local it = T.inv[T.sel]
      local ancien = T[cote]
      if it then
        if it.name ~= "minecraft:crafting_table" and it.name ~= "minecraft:diamond_pickaxe"
            and it.name ~= "computercraft:wireless_modem_normal"
            and it.name ~= "computercraft:wireless_modem_advanced"
            and it.name ~= "advancedperipherals:chunk_controller"
            and it.name ~= "advancedperipherals:geo_scanner"
            and not ((it.name == "minecraft:shears" or it.name == "exdeorum:crook"
              or it.name == "forestry:scoop") and not S.sansMod) then
          return false, "Not a valid upgrade"
        end
        T[cote] = it.name; retirer(T.sel, 1)
      else T[cote] = nil end
      if ancien then ajouter(ancien, 1) end
      -- Retirer un modem le detruit : au prochain equipement (meme cote, meme
      -- nom) c'est un modem neuf, ses canaux rednet sont fermes.
      if ancien and ancien:find("wireless_modem", 1, true) then S.rednetOuvert = nil end
      return true
    end
  end
  turtle.equipLeft = equiper("gauche")
  turtle.equipRight = equiper("droite")
  turtle.getEquippedLeft = function() return T.gauche and { name = T.gauche, count = 1 } or nil end
  turtle.getEquippedRight = function() return T.droite and { name = T.droite, count = 1 } or nil end
  S.turtle = turtle
  S.tortue = T

  -- Etabli : recettes a grille fixe (cases de l'inventaire)
  local C, P, V, R = "minecraft:cobblestone", "minecraft:stone", "minecraft:glass", "minecraft:redstone"
  local RECETTES = {
    { produit = "minecraft:furnace", n = 1,
      grille = { [1] = C, [2] = C, [3] = C, [5] = C, [7] = C, [9] = C, [10] = C, [11] = C } },
    -- Ender Chests (Ender Storage)
    { produit = "trashcans:item_trash_can", n = 1,
      grille = { [1] = P, [2] = P, [3] = P, [5] = C, [6] = "minecraft:chest", [7] = C, [9] = C, [10] = C, [11] = C } },
    { produit = "computercraft:disk", n = 1, grille = { [1] = "minecraft:paper", [2] = R } },
    -- Porcelain Crucible (Ex Deorum) et ses ingredients
    { produit = "minecraft:clay_ball", n = 8, reste = "minecraft:bucket",
      grille = { [1] = "minecraft:dirt", [2] = "minecraft:dirt", [3] = "minecraft:dirt", [5] = "minecraft:dirt",
                 [6] = "minecraft:water_bucket", [7] = "minecraft:dirt", [9] = "minecraft:dirt",
                 [10] = "minecraft:dirt", [11] = "minecraft:dirt" } },
    { produit = "minecraft:oak_slab", n = 6, grille = { [1] = "minecraft:oak_planks", [2] = "minecraft:oak_planks",
      [3] = "minecraft:oak_planks" } },
    { produit = "minecraft:composter", n = 1, grille = { [1] = "minecraft:oak_slab", [3] = "minecraft:oak_slab",
      [5] = "minecraft:oak_slab", [7] = "minecraft:oak_slab", [9] = "minecraft:oak_slab", [10] = "minecraft:oak_slab",
      [11] = "minecraft:oak_slab" } },
    { produit = "minecraft:torch", n = 4, grille = { [1] = "minecraft:coal", [5] = "minecraft:stick" } },
    { produit = "minecraft:torch", n = 4, grille = { [1] = "minecraft:charcoal", [5] = "minecraft:stick" } },
    { produit = "exdeorum:porcelain_clay_ball", n = 1, mod = "exdeorum",
      grille = { [1] = "minecraft:clay_ball", [2] = "minecraft:bone_meal" } },
    { produit = "exdeorum:unfired_porcelain_crucible", n = 1, mod = "exdeorum",
      grille = { [1] = "exdeorum:porcelain_clay_ball", [3] = "exdeorum:porcelain_clay_ball",
                 [5] = "exdeorum:porcelain_clay_ball", [7] = "exdeorum:porcelain_clay_ball",
                 [9] = "exdeorum:porcelain_clay_ball", [10] = "exdeorum:porcelain_clay_ball",
                 [11] = "exdeorum:porcelain_clay_ball" } },
    { produit = "minecraft:shears", n = 1, grille = { [2] = "minecraft:iron_ingot", [5] = "minecraft:iron_ingot" } },
    { produit = "minecraft:bucket", n = 1, grille = { [1] = "minecraft:iron_ingot", [3] = "minecraft:iron_ingot",
      [6] = "minecraft:iron_ingot" } },
    { produit = "minecraft:blaze_rod", n = 1, grille = { [1] = "minecraft:blaze_powder",
      [5] = "minecraft:blaze_powder", [9] = "minecraft:blaze_powder" } },
    { produit = "enderstorage:ender_chest", n = 1,
      grille = { [1] = "minecraft:blaze_rod", [2] = "minecraft:white_wool", [3] = "minecraft:blaze_rod",
                 [5] = "minecraft:obsidian", [6] = "minecraft:chest", [7] = "minecraft:obsidian",
                 [9] = "minecraft:blaze_rod", [10] = "minecraft:ender_pearl", [11] = "minecraft:blaze_rod" } },
    { produit = "enderstorage:ender_chest", n = 1,
      grille = { [1] = "minecraft:blaze_rod", [2] = "minecraft:blue_wool", [3] = "minecraft:blaze_rod",
                 [5] = "minecraft:obsidian", [6] = "minecraft:chest", [7] = "minecraft:obsidian",
                 [9] = "minecraft:blaze_rod", [10] = "minecraft:ender_pearl", [11] = "minecraft:blaze_rod" } },
    { produit = "enderstorage:ender_chest", n = 1,
      grille = { [1] = "minecraft:blaze_rod", [2] = "minecraft:light_blue_wool", [3] = "minecraft:blaze_rod",
                 [5] = "minecraft:obsidian", [6] = "minecraft:chest", [7] = "minecraft:obsidian",
                 [9] = "minecraft:blaze_rod", [10] = "minecraft:ender_pearl", [11] = "minecraft:blaze_rod" } },
    -- teintures et Wool teinte (sans forme en jeu)
    { produit = "minecraft:blue_dye", n = 1, grille = { [1] = "minecraft:lapis_lazuli" } },
    { produit = "minecraft:white_dye", n = 1, grille = { [1] = "minecraft:bone_meal" } },
    { produit = "minecraft:light_blue_dye", n = 2, grille = { [1] = "minecraft:blue_dye", [2] = "minecraft:white_dye" } },
    { produit = "minecraft:blue_wool", n = 1, grille = { [1] = "minecraft:white_wool", [2] = "minecraft:blue_dye" } },
    { produit = "minecraft:light_blue_wool", n = 1, grille = { [1] = "minecraft:white_wool", [2] = "minecraft:light_blue_dye" } },
    { produit = "minecraft:glass_pane", n = 16,
      grille = { [1] = V, [2] = V, [3] = V, [5] = V, [6] = V, [7] = V } },
    { produit = "computercraft:computer_normal", n = 1,
      grille = { [1] = P, [2] = P, [3] = P, [5] = P, [6] = R, [7] = P, [9] = P,
                 [10] = "minecraft:glass_pane", [11] = P } },
    { produit = "computercraft:wireless_modem_normal", n = 1,
      grille = { [1] = P, [2] = P, [3] = P, [5] = P, [6] = "minecraft:ender_pearl", [7] = P,
                 [9] = P, [10] = P, [11] = P } },
    { produit = "minecraft:quartz", n = 1,
      grille = { [1] = "overworldquartzore:quartz_fragment", [2] = "overworldquartzore:quartz_fragment",
                 [5] = "overworldquartzore:quartz_fragment", [6] = "overworldquartzore:quartz_fragment" } },
    { produit = "minecraft:ender_eye", n = 1,
      grille = { [1] = "minecraft:ender_pearl", [2] = "minecraft:blaze_powder" } },
    { produit = "computercraft:wireless_modem_advanced", n = 1,
      grille = { [1] = "minecraft:gold_ingot", [2] = "minecraft:gold_ingot", [3] = "minecraft:gold_ingot",
                 [5] = "minecraft:gold_ingot", [6] = "minecraft:ender_eye", [7] = "minecraft:gold_ingot",
                 [9] = "minecraft:gold_ingot", [10] = "minecraft:gold_ingot", [11] = "minecraft:gold_ingot" } },
    -- Geo Scanner et ses ingredients
    { produit = "computercraft:wired_modem", n = 1,
      grille = { [1] = P, [2] = P, [3] = P, [5] = P, [6] = R, [7] = P, [9] = P, [10] = P, [11] = P } },
    { produit = "computercraft:wired_modem_full", n = 1, grille = { [1] = "computercraft:wired_modem" } },
    { produit = "minecraft:iron_bars", n = 16,
      grille = { [1] = "minecraft:iron_ingot", [2] = "minecraft:iron_ingot", [3] = "minecraft:iron_ingot",
                 [5] = "minecraft:iron_ingot", [6] = "minecraft:iron_ingot", [7] = "minecraft:iron_ingot" } },
    { produit = "advancedperipherals:peripheral_casing", n = 1,
      grille = { [1] = "minecraft:iron_ingot", [2] = "minecraft:iron_bars", [3] = "minecraft:iron_ingot",
                 [5] = "minecraft:iron_bars", [6] = "minecraft:redstone_block", [7] = "minecraft:iron_bars",
                 [9] = "minecraft:iron_ingot", [10] = "minecraft:iron_bars", [11] = "minecraft:iron_ingot" } },
    { produit = "minecraft:observer", n = 1,
      grille = { [1] = C, [2] = C, [3] = C, [5] = R, [6] = R, [7] = "minecraft:quartz",
                 [9] = C, [10] = C, [11] = C } },
    { produit = "advancedperipherals:geo_scanner", n = 1,
      grille = { [1] = "minecraft:diamond", [2] = "computercraft:wired_modem_full", [3] = "minecraft:diamond",
                 [5] = "minecraft:diamond", [6] = "advancedperipherals:peripheral_casing", [7] = "minecraft:diamond",
                 [9] = "minecraft:redstone_block", [10] = "minecraft:observer", [11] = "minecraft:redstone_block" } },
    { produit = "computercraft:disk_drive", n = 1,
      grille = { [1] = P, [2] = P, [3] = P, [5] = P, [6] = R, [7] = P, [9] = P, [10] = R, [11] = P } },
    { produit = "advancedperipherals:chunk_controller", n = 1,
      grille = { [1] = "minecraft:iron_ingot", [2] = R, [3] = "minecraft:iron_ingot",
                 [5] = R, [6] = "minecraft:ender_eye", [7] = R,
                 [9] = "minecraft:iron_ingot", [10] = R, [11] = "minecraft:iron_ingot" } },
    { produit = "minecraft:redstone_block", n = 1,
      grille = { [1] = R, [2] = R, [3] = R, [5] = R, [6] = R, [7] = R, [9] = R, [10] = R, [11] = R } },
    -- Solar Generator (Mekanism Generators 10.7.20)
    { produit = "mekanismgenerators:solar_panel", n = 1,
      grille = { [1] = "minecraft:glass_pane", [2] = "minecraft:glass_pane", [3] = "minecraft:glass_pane",
                 [5] = R, [6] = "mekanism:alloy_infused", [7] = R,
                 [9] = "mekanism:ingot_osmium", [10] = "mekanism:ingot_osmium", [11] = "mekanism:ingot_osmium" } },
    { produit = "mekanism:energy_tablet", n = 1,
      grille = { [1] = R, [2] = "minecraft:gold_ingot", [3] = R,
                 [5] = "mekanism:alloy_infused", [6] = "minecraft:gold_ingot", [7] = "mekanism:alloy_infused",
                 [9] = R, [10] = "minecraft:gold_ingot", [11] = R } },
    { produit = "mekanism:basic_universal_cable", n = 8,
      grille = { [1] = "mekanism:ingot_steel", [2] = R, [3] = "mekanism:ingot_steel" } },
    { produit = "mekanismgenerators:solar_generator", n = 1,
      grille = { [1] = "mekanismgenerators:solar_panel", [2] = "mekanismgenerators:solar_panel",
                 [3] = "mekanismgenerators:solar_panel", [5] = "mekanism:alloy_infused",
                 [6] = "minecraft:iron_ingot", [7] = "mekanism:alloy_infused", [9] = "mekanism:ingot_osmium",
                 [10] = "mekanism:energy_tablet", [11] = "mekanism:ingot_osmium" } },
    -- Copper Generator (Generator Galore 1.21.1-1.3.4)
    { produit = "generatorgalore:copper_generator", n = 1,
      grille = { [1] = "minecraft:copper_ingot", [2] = "minecraft:copper_ingot", [3] = "minecraft:copper_ingot",
                 [5] = "minecraft:copper_ingot", [6] = "minecraft:furnace", [7] = "minecraft:copper_ingot",
                 [9] = "minecraft:copper_ingot", [10] = "minecraft:redstone_block", [11] = "minecraft:copper_ingot" } },
    -- machines Mekanism (tier 1)
    { produit = "mekanism:metallurgic_infuser", n = 1,
      grille = { [1] = "minecraft:iron_ingot", [2] = "minecraft:furnace", [3] = "minecraft:iron_ingot",
                 [5] = "minecraft:redstone", [6] = "mekanism:ingot_osmium", [7] = "minecraft:redstone",
                 [9] = "minecraft:iron_ingot", [10] = "minecraft:furnace", [11] = "minecraft:iron_ingot" } },
    { produit = "mekanismgenerators:heat_generator", n = 1,
      grille = { [1] = "minecraft:iron_ingot", [2] = "minecraft:iron_ingot", [3] = "minecraft:iron_ingot",
                 [5] = "minecraft:oak_planks", [6] = "mekanism:ingot_osmium", [7] = "minecraft:oak_planks",
                 [9] = "minecraft:copper_ingot", [10] = "minecraft:furnace", [11] = "minecraft:copper_ingot" } },
    { produit = "mekanism:steel_casing", n = 1,
      grille = { [1] = "mekanism:ingot_steel", [2] = "minecraft:glass", [3] = "mekanism:ingot_steel",
                 [5] = "minecraft:glass", [6] = "mekanism:ingot_osmium", [7] = "minecraft:glass",
                 [9] = "mekanism:ingot_steel", [10] = "minecraft:glass", [11] = "mekanism:ingot_steel" } },
    -- Enrichment Chamber : le tag mekanism:alloys/basic ne contient que la redstone
    { produit = "mekanism:enrichment_chamber", n = 1,
      grille = { [1] = "minecraft:redstone", [2] = "mekanism:basic_control_circuit", [3] = "minecraft:redstone",
                 [5] = "minecraft:iron_ingot", [6] = "mekanism:steel_casing", [7] = "minecraft:iron_ingot",
                 [9] = "minecraft:redstone", [10] = "mekanism:basic_control_circuit", [11] = "minecraft:redstone" } },
    -- Crook (Ex Deorum) et Wool de String
    { produit = "exdeorum:crook", n = 1, mod = "exdeorum",
      grille = { [1] = "minecraft:stick", [2] = "minecraft:stick", [6] = "minecraft:stick", [10] = "minecraft:stick" } },
    { produit = "minecraft:white_wool", n = 1, grille = { [1] = "minecraft:string", [2] = "minecraft:string",
      [5] = "minecraft:string", [6] = "minecraft:string" } },
    { produit = "mekanism:crusher", n = 1, reste = "minecraft:bucket", nReste = 2,
      grille = { [1] = "minecraft:redstone", [2] = "mekanism:basic_control_circuit", [3] = "minecraft:redstone",
                 [5] = "minecraft:lava_bucket", [6] = "mekanism:steel_casing", [7] = "minecraft:lava_bucket",
                 [9] = "minecraft:redstone", [10] = "mekanism:basic_control_circuit", [11] = "minecraft:redstone" } },
    -- papier et Linking Tool (Functional Storage 1.5.7)
    { produit = "minecraft:paper", n = 3, grille = { [1] = "minecraft:sugar_cane",
      [2] = "minecraft:sugar_cane", [3] = "minecraft:sugar_cane" } },
    { produit = "functionalstorage:linking_tool", n = 1,
      grille = { [1] = "minecraft:paper", [2] = "minecraft:paper", [3] = "minecraft:gold_ingot",
                 [5] = "minecraft:paper", [6] = "functionalstorage:oak_4", [7] = "minecraft:gold_ingot",
                 [9] = "minecraft:paper", [10] = "minecraft:diamond", [11] = "minecraft:paper" } },
    -- kit de colonie : seau, Storage Controller et leurs ingredients
    { produit = "minecraft:bucket", n = 1,
      grille = { [1] = "minecraft:iron_ingot", [3] = "minecraft:iron_ingot", [6] = "minecraft:iron_ingot" } },
    { produit = "minecraft:quartz_block", n = 1,
      grille = { [1] = "minecraft:quartz", [2] = "minecraft:quartz", [5] = "minecraft:quartz", [6] = "minecraft:quartz" } },
    { produit = "minecraft:redstone_torch", n = 1,
      grille = { [1] = "minecraft:redstone", [5] = "minecraft:stick" } },
    { produit = "minecraft:comparator", n = 1,
      grille = { [2] = "minecraft:redstone_torch", [5] = "minecraft:redstone_torch", [6] = "minecraft:quartz",
                 [7] = "minecraft:redstone_torch", [9] = P, [10] = P, [11] = P } },
    { produit = "functionalstorage:oak_1", n = 1,
      grille = { [1] = "minecraft:oak_planks", [2] = "minecraft:oak_planks", [3] = "minecraft:oak_planks",
                 [5] = "minecraft:oak_planks", [6] = "minecraft:chest", [7] = "minecraft:oak_planks",
                 [9] = "minecraft:oak_planks", [10] = "minecraft:oak_planks", [11] = "minecraft:oak_planks" } },
    { produit = "functionalstorage:storage_controller", n = 1,
      grille = { [1] = P, [2] = "minecraft:quartz_block", [3] = P, [5] = "functionalstorage:oak_1",
                 [6] = "minecraft:comparator", [7] = "functionalstorage:oak_1",
                 [9] = P, [10] = "minecraft:quartz_block", [11] = P } },
    -- usine a tortues
    { produit = "minecraft:oak_planks", n = 4, grille = { [1] = "minecraft:oak_log" } },
    { produit = "functionalstorage:oak_4", n = 4, grille = { [1] = "minecraft:chest",
      [2] = "minecraft:oak_planks", [3] = "minecraft:chest", [5] = "minecraft:oak_planks",
      [6] = "minecraft:oak_planks", [7] = "minecraft:oak_planks", [9] = "minecraft:chest",
      [10] = "minecraft:oak_planks", [11] = "minecraft:chest" } },
    { produit = "minecraft:birch_planks", n = 4, grille = { [1] = "minecraft:birch_log" } },
    { produit = "minecraft:stick", n = 4, grille = { [1] = "minecraft:oak_planks", [5] = "minecraft:oak_planks" } },
    { produit = "minecraft:stick", n = 4, grille = { [1] = "minecraft:birch_planks", [5] = "minecraft:birch_planks" } },
    { produit = "minecraft:chest", n = 1, grille = { [1] = "minecraft:oak_planks", [2] = "minecraft:oak_planks",
      [3] = "minecraft:oak_planks", [5] = "minecraft:oak_planks", [7] = "minecraft:oak_planks",
      [9] = "minecraft:oak_planks", [10] = "minecraft:oak_planks", [11] = "minecraft:oak_planks" } },
    { produit = "minecraft:chest", n = 1, grille = { [1] = "minecraft:birch_planks", [2] = "minecraft:birch_planks",
      [3] = "minecraft:birch_planks", [5] = "minecraft:birch_planks", [7] = "minecraft:birch_planks",
      [9] = "minecraft:birch_planks", [10] = "minecraft:birch_planks", [11] = "minecraft:birch_planks" } },
    { produit = "minecraft:diamond_pickaxe", n = 1, grille = { [1] = "minecraft:diamond",
      [2] = "minecraft:diamond", [3] = "minecraft:diamond", [6] = "minecraft:stick", [10] = "minecraft:stick" } },
    { produit = "computercraft:turtle_normal", n = 1, grille = { [1] = "minecraft:iron_ingot",
      [2] = "minecraft:iron_ingot", [3] = "minecraft:iron_ingot", [5] = "minecraft:iron_ingot",
      [6] = "computercraft:computer_normal", [7] = "minecraft:iron_ingot", [9] = "minecraft:iron_ingot",
      [10] = "minecraft:chest", [11] = "minecraft:iron_ingot" } },
    { produit = "computercraft:turtle_normal", n = 1, mineuse = true,
      grille = { [1] = "computercraft:turtle_normal", [2] = "minecraft:diamond_pickaxe" } },
  }
  -- Metallurgic Infuser simule : le travail se fait en entier des qu'on le
  -- consulte (energie et duree ne sont pas simulees)
  local MEK = {
    ["minecraft:copper_ingot"] = { genre = "redstone", cout = 10, sortie = "mekanism:alloy_infused" },
    ["mekanism:ingot_osmium"] = { genre = "redstone", cout = 20, sortie = "mekanism:basic_control_circuit" },
    ["minecraft:iron_ingot"] = { genre = "carbon", cout = 10, sortie = "mekanism:enriched_iron" },
    ["mekanism:enriched_iron"] = { genre = "carbon", cout = 10, sortie = "mekanism:dust_steel" },
  }
  travaille = function(b)
    local M = b.mek
    if M.broyeur then       -- Crusher : 1 pour 1, 10 s par objet, le jour, avec son Solar Generator sur son cable
      local c = M.broyeur
      local cable, sol = S.bloc(c[1] + 1, c[2], c[3]), S.bloc(c[1] + 1, c[2] + 1, c[3])
      local alimente = cable and cable.name == "mekanism:basic_universal_cable" and sol and sol.name == "mekanismgenerators:solar_generator"
      local dt = S.temps - (M.vu or S.temps)
      M.vu = S.temps
      local e = M.entree
      local prod = e and ({ ["minecraft:cobblestone"] = "minecraft:gravel", ["minecraft:gravel"] = "minecraft:sand" })[e.name]
      if not (alimente and prod) then M.reste = 0; return end
      M.reste = (M.reste or 0) + dt / 2                  -- une moitie de nuit
      local n = math.min(math.floor(M.reste / 10), e.count, 64 - (M.sortie and M.sortie.count or 0))
      if M.sortie and M.sortie.name ~= prod then n = 0 end
      M.reste = M.reste - 10 * n
      if n > 0 then
        e.count = e.count - n
        M.sortie = { name = prod, count = (M.sortie and M.sortie.count or 0) + n }
        if e.count == 0 then M.entree = nil end
      end
      return
    end
    if M.chambre then       -- Enrichment Chamber : 3 bruts -> 4 poudres
      local e = M.entree
      local poudre = e and e.name:match("^[%w_]+:raw_(%w+)$")
      poudre = poudre and ("mekanism:dust_" .. poudre)
      while poudre and e.count >= 3 and (not M.sortie or M.sortie.name == poudre) do
        e.count = e.count - 3
        M.sortie = { name = poudre, count = (M.sortie and M.sortie.count or 0) + 4 }
      end
      if e and e.count == 0 then M.entree = nil end
      return
    end
    local r = M.entree and MEK[M.entree.name]
    while r and M.entree.count > 0 and M.infuse == r.genre and M.quantite >= r.cout
        and (not M.sortie or M.sortie.name == r.sortie) do
      M.entree.count = M.entree.count - 1
      M.quantite = M.quantite - r.cout
      M.sortie = { name = r.sortie, count = (M.sortie and M.sortie.count or 0) + 1 }
    end
    if M.entree and M.entree.count == 0 then M.entree = nil end
  end
  -- S.energie = true : l'Infuser ne travaille qu'avec du courant (10 000 J par
  -- operation), donne par les Copper Generator voisins (38 400 J par charbon) ou
  -- par un Solar Generator pose sur son cable. S.charbonBrule compte les charbons.
  local sansEnergie = travaille
  travaille = function(b)
    local M = b.mek
    if not S.energie or M.chambre or M.broyeur then return sansEnergie(b) end
    if S.bloc(-6, 0, 0) and S.bloc(-6, 0, 0).name == "mekanismgenerators:solar_generator" then return sansEnergie(b) end
    M.joules = M.joules or 0
    local r = M.entree and MEK[M.entree.name]
    while r and M.entree and M.infuse == r.genre and M.quantite >= r.cout do
      if M.joules < 10000 then
        for _, x in ipairs({ -8, -6 }) do
          local g = S.bloc(x, -1, 0)
          local c = g and g.name == "generatorgalore:copper_generator" and g.inv[1]
          if c and M.joules < 10000 then
            c.count = c.count - 1
            if c.count == 0 then g.inv[1] = nil end
            M.joules = M.joules + 38400
            S.charbonBrule = (S.charbonBrule or 0) + 1
          end
        end
      end
      if M.joules < 10000 then break end
      M.joules = M.joules - 10000
      local nom, reste = M.entree.name, M.entree.count - 1
      M.entree.count = 1
      sansEnergie(b)
      if reste > 0 then M.entree = { name = nom, count = reste } end
    end
  end
  local function craft(limite)
    limite = limite or 64
    for _, rec in ipairs(RECETTES) do
      local m, bon = 64, not (rec.mod and S.sansMod == rec.mod)
      for s = 1, 16 do
        local it, voulu = T.inv[s], rec.grille[s]
        if voulu then
          if not it or it.name ~= voulu then bon = false; break end
          m = math.min(m, it.count)
        elseif it then bon = false; break end
      end
      if bon then
        m = math.min(m, limite)
        for s in pairs(rec.grille) do retirer(s, m) end
        S.fabrique = S.fabrique or {}
        local cle = rec.mineuse and "mining_turtle" or rec.produit
        S.fabrique[cle] = (S.fabrique[cle] or 0) + m
        ajouter(rec.produit, m * rec.n)
        if rec.reste then ajouter(rec.reste, m * (rec.nReste or 1)) end      -- le Bucket vide du Water Bucket
        return true
      end
    end
    return false, "No matching recipes"
  end

  -- peripheral
  local peripheral = {}
  local function blocCote(cote)
    if cote == "top" then return S.bloc(T.x, T.y + 1, T.z) end
    if cote == "bottom" then return S.bloc(T.x, T.y - 1, T.z) end
    local rel = ({ front = 0, right = 1, back = 2, left = 3 })[cote]
    if not rel then return nil end
    local cache = (cote == "left" and T.gauche) or (cote == "right" and T.droite) or ""
    if cache:find("wireless_modem", 1, true) then return nil end   -- le modem cache le bloc de son cote
    local d = (T.dir + rel) % 4
    return S.bloc(T.x + DX[d], T.y, T.z + DZ[d])
  end
  local function periph(cote)
    if cote == "left" and T.gauche == "minecraft:crafting_table" then return { types = { "workbench" }, craft = craft } end
    if cote == "right" and T.droite == "minecraft:crafting_table" then return { types = { "workbench" }, craft = craft } end
    local equipe = (cote == "left" and T.gauche) or (cote == "right" and T.droite)
    if equipe == "computercraft:wireless_modem_normal" or equipe == "computercraft:wireless_modem_advanced" then
      return { types = { "modem" }, isWireless = function() return true end }
    end
    local lecteur = blocCote(cote)
    if lecteur and lecteur.name == "advancedperipherals:block_reader" then
      return { types = { "block_reader" }, getBlockData = function()
        tic(0.05)
        local b = S.bloc(lecteur.vise[1], lecteur.vise[2], lecteur.vise[3])
        if not (b and b.name == "forestry:analyzer") then return nil end
        local d = { Items = {}, Energy = 20000, tanks = {} }
        if b.miel > 0 then d.tanks[1] = { tank = 0, Fluid = { id = "forestry:honey", amount = b.miel } } end
        for s = 1, 12 do
          local it = b.inv[s]
          if it then d.Items[#d.Items + 1] = s == 2 and { Slot = 1, id = it.name, count = it.count } or abeilleNBT(it, s - 1) end
        end
        return d
      end }
    end
    if equipe == "advancedperipherals:geo_scanner" then
      -- Geo Scanner : blocs non vides du cube, positions RELATIVES dans les axes
      -- du MONDE. S.geoF0 : vers ou regarde « devant » (dir 0) de la tortue
      -- (0 nord, 1 est, 2 sud, 3 ouest, sens des aiguilles d'une montre).
      local V = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
      return { types = { "geo_scanner" },
        scan = function(r)
          S.scans = (S.scans or 0) + 1
          if (S.geoRefroidit or 0) > 0 then
            S.geoRefroidit = S.geoRefroidit - 1
            return nil, "scan_blocks is on cooldown"
          end
          if r > 8 then return nil, "Radius is exceed max value" end
          local F = V[S.geoF0 or 0]
          local R = V[((S.geoF0 or 0) + 1) % 4]
          local res = {}
          for tx = -r, r do for dy = -r, r do for tz = -r, r do
            local b = S.bloc(T.x + tx, T.y + dy, T.z + tz)
            if b and not (tx == 0 and dy == 0 and tz == 0) then
              res[#res + 1] = { x = tx * R[1] + tz * F[1], y = dy, z = tx * R[2] + tz * F[2],
                name = b.name, tags = {} }
            end
          end end end
          tic(0.05)
          return res
        end }
    end
    -- un outil (pioche, Shears) laisse voir le bloc de son cote (TurtleBlockEntity.isPeripheralBlockedOnSide)
    if equipe and equipe ~= "minecraft:diamond_pickaxe" and equipe ~= "minecraft:shears" then return nil end
    local b = blocCote(cote)
    if b and b.name == "computercraft:computer_normal" then
      return { types = { "computer" },
        -- disquette de la base : un ordinateur neuf sans nom, a cote d'un
        -- lecteur dont la disquette porte gps_hote, devient un hote GPS
        turnOn = function()
          b.allume = true
          if not b.label then
            local f = io.open(S.dossier .. "/disk/gps_hote", "r")
            if f then
              local t = f:read("a"); f:close()
              local n = t:match("%d+ %-?%d+ %-?%d+ (%d+)")
              b.label = "gps-" .. n
              S.hotes = S.hotes or {}
              S.hotes[tonumber(n)] = t
            end
          end
        end,
        getLabel = function() return b.label end,
        isOn = function() return b.allume == true end,
        getID = function() return 7 end }
    end
    if b and b.name == "computercraft:turtle_normal" then
      return { types = { "turtle" },
        turnOn = function() b.allume = true end,
        isOn = function() return b.allume == true end,
        getID = function() return 12 end }
    end
    if b and b.name == "computercraft:disk_drive" then
      return { types = { "drive" },
        isDiskPresent = function() return b.inv[1] ~= nil end,
        getMountPath = function() return b.inv[1] and "disk" or nil end,
        setDiskLabel = function(l) b.etiquette = l end }
    end
    if b and b.name == "mekanismgenerators:solar_generator" then
      -- voit le soleil de jour, si rien (tortue comprise) n'est au-dessus
      local x, y, z = T.x, T.y - 1, T.z
      if cote ~= "bottom" then x, y, z = T.x + DX[T.dir], T.y, T.z + DZ[T.dir] end   -- "front"
      local function soleil()
        if (S.heure or 12) < 6 or (S.heure or 12) > 18 or cote == "bottom" then return false end
        for h = 1, 40 do if S.bloc(x, y + h, z) then return false end end
        return true
      end
      return { types = { "solarGenerator" }, canSeeSun = soleil,
        getProductionRate = function() return soleil() and 50 or 0 end }
    end
    if b and b.mek then
      local M = b.mek
      local function pile_(t) return t and { name = t.name, count = t.count } or { name = "minecraft:air", count = 0 } end
      return { types = { M.broyeur and "crusher" or M.chambre and "enrichmentChamber" or "metallurgicInfuser" },
        getInput = function() travaille(b); return pile_(M.entree) end,
        getOutput = function() travaille(b); return pile_(M.sortie) end,
        getInfuseType = function()
          return { name = M.infuse and ("mekanism:" .. M.infuse) or "mekanism:empty", amount = M.quantite }
        end,
        getEnergy = function() return M.joules or 0 end,
        dumpInfuseType = function() M.quantite = 0; M.infuse = nil end,
        setMode = function(type, side, mode)
          if type == "ITEM" and side == "TOP" then M.mode = mode end
        end }
    end
    if b and b.inv then
      local taille = b.taille or 3
      return { types = { b.name, "inventory" },
        getEnergy = b.fe and function() return b.fe end or nil,
        pushItems = function(vers, de, limite, aCase)
          local b2 = blocCote(vers)
          if not (b2 and b2.inv) then error("Target '" .. vers .. "' does not exist") end
          local it = b.inv[de]
          if not it then return 0 end
          local k = math.min(limite or 64, it.count)
          if not aCase then   -- sans case voulue : une pile du meme objet, sinon la premiere case vide
            for s2 = 1, (b2.taille or 3) do
              local c2 = b2.inv[s2]
              if c2 and c2.name == it.name and c2.count < pile(it.name) then aCase = s2; break end
            end
            if not aCase then
              for s2 = 1, (b2.taille or 3) do if not b2.inv[s2] then aCase = s2; break end end
            end
            if not aCase then return 0 end
          end
          local cible = b2.inv[aCase]
          if cible and cible.name ~= it.name then return 0 end
          k = math.min(k, pile(it.name) - (cible and cible.count or 0))
          if k <= 0 then return 0 end
          if cible then cible.count = cible.count + k else b2.inv[aCase] = { name = it.name, count = k } end
          it.count = it.count - k
          if it.count == 0 then b.inv[de] = nil end
          return k
        end,
        pullItems = function(de, deCase, limite, aCase)
          local b2 = blocCote(de)
          if not (b2 and b2.inv) then error("Source '" .. de .. "' does not exist") end
          local it = b2.inv[deCase]
          if not it then return 0 end
          local cap = b.tiroirs and 512 or pile(it.name)
          local k = math.min(limite or 64, it.count, pile(it.name))
          if aCase then
            if aCase < 1 or aCase > taille then error("To slot is out of range") end
            local cible = b.inv[aCase]
            if cible and cible.name ~= it.name then return 0 end
            k = math.min(k, cap - (cible and cible.count or 0))
            if k <= 0 then return 0 end
            if cible then cible.count = cible.count + k else b.inv[aCase] = { name = it.name, count = k } end
          else
            k = inserer(b, nil, it.name, k)
            if k <= 0 then return 0 end
          end
          it.count = it.count - k
          if it.count == 0 then b2.inv[deCase] = nil end
          return k
        end,
        list = function()
          local r = {}
          for s = 1, taille do if b.inv[s] then r[s] = vuDe(b.inv[s]) end end
          return r
        end,
        getItemDetail = function(s)
          local it = b.inv[s]
          if not it then return nil end
          local d = vuDe(it, true)
          d.maxCount = pile(it.name)
          return d
        end,
        size = function() return taille end }
    end
    return nil
  end
  peripheral.getType = function(c) local p = periph(c); if p then return table.unpack(p.types) end end
  peripheral.hasType = function(c, t)
    local p = periph(c); if not p then return nil end
    for _, x in ipairs(p.types) do if x == t then return true end end
    return false
  end
  peripheral.call = function(c, m, ...)
    tic(0.05)
    local p = periph(c)
    if not p or not p[m] then error("No peripheral / method " .. tostring(m) .. " on " .. c) end
    return p[m](...)
  end
  peripheral.find = function(t, filtre)
    for _, c in ipairs({ "top", "bottom", "left", "right", "front", "back" }) do
      local p = periph(c)
      if p then
        local bon = false
        for _, x in ipairs(p.types) do if x == t then bon = true end end
        if bon then
          local w = { _cote = c }
          for k, v in pairs(p) do if type(v) == "function" then w[k] = v end end
          if not filtre or filtre(c, w) then return w end
        end
      end
    end
    return nil
  end
  peripheral.getName = function(w) return w._cote end
  peripheral.wrap = function(c)
    local p = periph(c); if not p then return nil end
    local w = {}
    for k, v in pairs(p) do if type(v) == "function" then w[k] = v end end
    return w
  end
  S.peripheral = peripheral

  -- fs dans un dossier temporaire
  local fs = {}
  local function chemin(n) return S.dossier .. "/" .. n:gsub("^/", "") end
  fs.exists = function(n) local f = io.open(chemin(n), "r"); if f then f:close() return true end return false end
  fs.delete = function(n) os.remove(chemin(n)) end
  fs.move = function(a, b) os.rename(chemin(a), chemin(b)) end
  fs.getSize = function(n)
    local f = io.open(chemin(n), "r"); if not f then return 0 end
    local t = f:seek("end"); f:close(); return t
  end
  fs.getName = function(n) return n:match("[^/]+$") end
  fs.combine = function(a, b)
    local c = (a .. "/" .. b):gsub("/+", "/"):gsub("^/", ""):gsub("/$", "")
    return c
  end
  fs.getDir = function(n) return (n:gsub("^/", ""):match("^(.*)/[^/]*$")) or "" end
  fs.open = function(n, mode)
    local f = io.open(chemin(n), (mode:gsub("b", "")))
    if not f then return nil end
    return { write = function(s) f:write(s) end, readAll = function() return f:read("a") end,
      writeLine = function(s) f:write(s, "\n") end, readLine = function() return f:read("l") end,
      close = function() f:close() end }
  end
  S.fs = fs

  -- comme CC:Tweaked : une meme table rencontree deux fois est refusee
  local function ser(v, ind, vues)
    ind, vues = ind or "", vues or {}
    if type(v) == "table" then
      if vues[v] then error("Cannot serialize table with repeated entries", 0) end
      vues[v] = true
      local p = {}
      for k, x in pairs(v) do
        local kk = type(k) == "string" and ("[%q]"):format(k) or ("[" .. tostring(k) .. "]")
        p[#p + 1] = ind .. "  " .. kk .. " = " .. ser(x, ind .. "  ", vues)
      end
      return "{\n" .. table.concat(p, ",\n") .. "\n" .. ind .. "}"
    elseif type(v) == "string" then return ("%q"):format(v)
    else return tostring(v) end
  end
  S.textutils = { serialize = function(v) return ser(v) end,
    unserialize = function(s) local f = load("return " .. s); return f and f() end }
  return S
end

-- Lance un programme Lua dans l'environnement simule. Renvoie ok, err.
function M.lancer(S, fichier, ...)
  S.arretee = false
  local env = setmetatable({
    turtle = S.turtle, peripheral = S.peripheral, fs = S.fs, textutils = S.textutils,
    rednet = {
      open = function(c) S.rednetOuvert = c end,
      isOpen = function(c) return S.rednetOuvert ~= nil and (c == nil or S.rednetOuvert == c) end,
      -- comme CC:Tweaked : sans canal ouvert, le message part dans le vide
      -- (aucune erreur) ; S.radioPerdu les compte
      broadcast = function(m, p)
        if not S.rednetOuvert then S.radioPerdu = (S.radioPerdu or 0) + 1 return end
        S.radio = S.radio or {}
        S.radio[#S.radio + 1] = { msg = m, protocole = p, t = S.temps }
      end,
      -- S.ordresRecus : messages que le central renverrait, un par etat
      receive = function(p, delai)
        local o = table.remove(S.ordresRecus or {}, 1)
        if o then return 99, o, p end
        S.avancerTemps(delai or 0)
        return nil
      end },
    sleep = function(t)
      if S.arretee then error("REDEMARRAGE_SIMULE", 0) end
      S.avancerTemps(t or 0)
    end,
    print = function(...)
      local p = {}
      for i = 1, select("#", ...) do p[#p + 1] = tostring(select(i, ...)) end
      S.sortie[#S.sortie + 1] = table.concat(p, " ")
      if os.getenv("VERBEUX") then io.write(table.concat(p, " "), "\n") end
    end,
    shell = { run = function() end },
    os = setmetatable({ clock = function() return S.temps end,
      epoch = function(m)
        if m == "ingame" and S.jeuFige then return 0 end   -- doDaylightCycle false
        return math.floor(S.temps * (m == "ingame" and 72000 or 1000))
      end,
      time = function() return S.heure or 12 end,
      day = function() return 1 + math.floor(S.temps / 1200) end,
      getComputerID = function() return S.id or 1 end,
      -- maj.lua simule : un fichier change (S.majResultat pour autre chose)
      run = function(_, fichier, ...)
        S.majAppels = (S.majAppels or 0) + 1
        S.majArgs = { ... }
        local f = io.open(S.dossier .. "/maj_resultat", "w")
        f:write(S.majResultat or "ok 1 abc1234")
        f:close()
      end,
      reboot = function() S.reboots = (S.reboots or 0) + 1; error("REDEMARRAGE_SIMULE", 0) end,
      getComputerLabel = function() return S.etiquette end,
      setComputerLabel = function(l) S.etiquette = l end }, { __index = os }),
  }, { __index = _G })
  -- S.reglages = { NOM = valeur } remplace « local NOM = ... » dans le
  -- programme (pour accelerer certains tests)
  local fh = assert(io.open(fichier, "r"))
  local texte = fh:read("a")
  fh:close()
  -- Les purges du depot sont suspendues dans le programme (PURGES = false) ;
  -- les tests les gardent actives sauf demande contraire (S.reglages.PURGES).
  S.reglages = S.reglages or {}
  if S.reglages.PURGES == nil and texte:find("\nlocal PURGES = ", 1, true) then
    S.reglages.PURGES = true
  end
  for nom, v in pairs(S.reglages) do
    local n
    texte, n = texte:gsub("\nlocal " .. nom .. " = [^\n]-(%s*%-%-)", "\nlocal " .. nom .. " = " .. tostring(v) .. "%1", 1)
    assert(n == 1, "reglage introuvable : " .. nom)
  end
  env.dofile = function(nom)   -- comme CC:Tweaked : chemin dans le disque de la tortue
    local fn = assert(loadfile(S.dossier .. "/" .. nom:gsub("^/", ""), "t", env))
    return fn()
  end
  local f = assert(load(texte, "@" .. fichier, "t", env))
  return pcall(f, ...)
end

return M
