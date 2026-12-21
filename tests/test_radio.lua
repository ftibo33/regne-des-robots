-- Tests de la liaison avec le central (radio.lua) dans le simulateur.
-- Lancer depuis la racine du depot : lua tests/test_radio.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local PROG = "tortues/pionniere.lua"
local MODEM = "computercraft:wireless_modem_normal"
local echecs = 0

local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end

local function compte(inv, nom)
  local n = 0
  for _, it in pairs(inv) do if it.name == nom then n = n + it.count end end
  return n
end

local function prairie(x, y, z)
  if y >= 0 then return nil end
  if y == -1 then return { name = "minecraft:grass_block" } end
  if y >= -4 then return { name = "minecraft:dirt" } end
  if y <= -41 then return { name = "minecraft:bedrock" } end
  return { name = "minecraft:stone" }
end

local function base(opts)
  opts = opts or {}
  local S = sim.nouveau({ fuel = 3000, monde = prairie })
  S.depot = S.coffre(0, 0, -1)
  S.carbu = S.coffre(0, 1, 0)
  S.tampon = S.coffre(1, 0, 0)
  S.carbu.inv[1] = { name = "minecraft:coal", count = 64 }
  for _, it in ipairs(opts.kit or {}) do S.ajouter(it[1], it[2]) end
  os.execute(("cp tortues/radio.lua tortues/central.lua tortues/maj.lua %s/"):format(S.dossier))
  if opts.centralFini then
    local f = io.open(S.dossier .. "/base_central", "w")
    f:write('{ ordi = true, lecteur = true, disquette = true, modem = true }')
    f:close()
  end
  S.reglages = { RAYON_SABLE = 6 }
  return S
end

local KIT = {
  { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
  { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 32 },
  { "minecraft:sand", 64 }, { MODEM, 1 },
}

print("1. central deja equipe : la pionniere prend le modem, garde l'etabli pour fabriquer")
do
  local S = base({ kit = KIT, centralFini = true })
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local fours = 0
  for i = 2, 5 do local b = S.bloc(-i, 0, 0); if b and b.name == "minecraft:furnace" then fours = fours + 1 end end
  verifier(fours == 4, "4 fours fabriques et poses malgre le modem (" .. fours .. ")")
  verifier(S.t.gauche == MODEM or S.t.droite == MODEM, "modem equipe a la fin")
  verifier(S.t.droite == "minecraft:diamond_pickaxe", "pioche toujours la")
  verifier(compte(S.t.inv, "minecraft:crafting_table") == 1, "etabli dans l'inventaire")
  local n, avecPos, roleOk = #(S.radio or {}), 0, true
  for _, r in ipairs(S.radio or {}) do
    if r.msg.x and r.msg.z then avecPos = avecPos + 1 end
    if r.msg.role ~= "pionniere" or r.protocole ~= "regne" or r.msg.type ~= "etat" then roleOk = false end
  end
  verifier(n >= 2, ("etats envoyes au central : %d"):format(n))
  verifier(roleOk and avecPos == n, "role pionniere, protocole regne, position a chaque fois")
  -- 30 s minimum entre deux etats : pas un message par pas
  verifier(n < 200, "pas un message a chaque pas (" .. n .. ")")
end

print("2. central sans modem : le modem porte est garde pour le central")
do
  local S = base({ kit = KIT })
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.t.gauche ~= MODEM and S.t.droite ~= MODEM, "modem pas equipe")
  verifier(S.radio == nil, "rien envoye")
end

print("3. sans radio.lua (ancienne installation) : tout marche comme avant")
do
  local S = base({ kit = KIT, centralFini = true })
  os.remove(S.dossier .. "/radio.lua")
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.radio == nil, "rien envoye")
end

print("4. central pose dans la foulee : la pionniere equipe son propre modem apres celui du central")
do
  local kit = {
    { "trashcans:item_trash_can", 1 }, { "minecraft:bucket", 1 },
    { "minecraft:crafting_table", 1 }, { "minecraft:cobblestone", 64 },
    { "minecraft:sand", 64 }, { "minecraft:redstone", 4 }, { "computercraft:disk", 1 },
    { "minecraft:ender_pearl", 1 }, { MODEM, 1 },
  }
  local S = base({ kit = kit })
  local ok, err = sim.lancer(S, PROG, "central")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local m = S.bloc(-1, 0, -2)
  verifier(m and m.name == MODEM, "modem du central pose")
  verifier(S.t.gauche == MODEM or S.t.droite == MODEM, "modem de la tortue equipe")
  verifier(#(S.radio or {}) >= 1, "etat envoye apres la pose")
  verifier((S.fabrique or {})[MODEM] == 1, "un seul modem fabrique (le sien vient du kit)")
end

print("5. modem range au fond du coffre de depot : elle le prend et l'equipe")
do
  local kit = {}
  for _, it in ipairs(KIT) do if it[1] ~= MODEM then kit[#kit + 1] = it end end
  local S = base({ kit = kit, centralFini = true })
  S.depot.inv[1] = { name = "minecraft:iron_ingot", count = 5 }
  S.depot.inv[12] = { name = MODEM, count = 1 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.t.gauche == MODEM or S.t.droite == MODEM, "modem equipe")
  verifier(compte(S.depot.inv, MODEM) == 0, "plus de modem au depot")
  verifier(compte(S.depot.inv, "minecraft:iron_ingot") == 5, "le fer est reste au depot")
  verifier(#(S.radio or {}) >= 1, "etat envoye au central")
end

print("6. central sans modem : celui du depot n'est pas pris pour elle")
do
  local kit = {}
  for _, it in ipairs(KIT) do if it[1] ~= MODEM then kit[#kit + 1] = it end end
  local S = base({ kit = kit })
  S.depot.inv[12] = { name = MODEM, count = 1 }
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  verifier(S.t.gauche ~= MODEM and S.t.droite ~= MODEM, "modem pas equipe")
end

print("7. Chunky Turtle (controleur + pioche) : modem dans l'inventaire, echange pour parler")
do
  local CHUNK = "advancedperipherals:chunk_controller"
  local S = base({ kit = KIT, centralFini = true })
  S.t.gauche = CHUNK
  local ok, err = sim.lancer(S, PROG, "atelier")
  verifier(ok, "termine sans erreur " .. tostring(err))
  local fours = 0
  for i = 2, 5 do local b = S.bloc(-i, 0, 0); if b and b.name == "minecraft:furnace" then fours = fours + 1 end end
  verifier(fours == 4, "4 fours fabriques malgre les deux cotes pris (" .. fours .. ")")
  verifier(S.t.gauche == CHUNK and S.t.droite == "minecraft:diamond_pickaxe", "controleur et pioche equipes a la fin")
  verifier(compte(S.t.inv, MODEM) == 1, "modem toujours dans l'inventaire")
  verifier(compte(S.t.inv, "minecraft:crafting_table") == 1, "etabli dans l'inventaire")
  local n = #(S.radio or {})
  verifier(n >= 1, ("etat envoye au central : %d"):format(n))
  verifier(n < 40, "echanges espaces (" .. n .. ")")
end

print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
