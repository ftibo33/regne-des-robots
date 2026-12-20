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
--  « regne » : le central les note dans son registre. Pas de reponse
--  attendue, rien de bloquant : sans modem, ou sans central, la tortue
--  continue son travail comme si de rien n'etait.
-- =====================================================================

local R = {}
local PROTOCOLE = "regne"
local INTERVALLE = 30          -- secondes entre deux etats (sauf force)
local MODEMS = {
  ["computercraft:wireless_modem_normal"] = true,
  ["computercraft:wireless_modem_advanced"] = true,
}

local ouvert = nil
local dernier = nil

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
  if ouvert ~= nom then
    if not pcall(rednet.open, nom) then return false end
    ouvert = nom
  end
  return true
end

-- La tortue porte-t-elle un modem sans fil (equipe) ?
function R.actif() return modemSansFil() ~= nil end

-- Equipe un modem sans fil porte dans l'inventaire : sur un cote libre,
-- sinon a la place de l'etabli (l'etabli retourne dans l'inventaire ; un
-- programme qui veut fabriquer le re-equipe, puis rappelle equiper()).
-- La pioche n'est jamais enlevee. Renvoie true si un modem est equipe.
function R.equiper()
  if not turtle then return false end
  if modemSansFil() then return R.ouvrir() end
  local slot
  for s = 1, 16 do
    local d = turtle.getItemDetail(s)
    if d and MODEMS[d.name] then slot = s; break end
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

-- Envoie l'etat de la tortue au central : au plus toutes les INTERVALLE
-- secondes, sauf avec force = true (demarrage, fin de chantier...).
-- info : role, x, y, z, dir, mode, message... (tout est facultatif).
function R.etat(info, force)
  local t = os.clock()
  if not force and dernier and t - dernier < INTERVALLE then return false end
  if not R.ouvrir() then return false end
  dernier = t
  local msg = { type = "etat", label = os.getComputerLabel and os.getComputerLabel() or nil }
  if turtle then msg.carburant = turtle.getFuelLevel() end
  for k, v in pairs(info or {}) do msg[k] = v end
  return (pcall(rednet.broadcast, msg, PROTOCOLE))
end

return R
