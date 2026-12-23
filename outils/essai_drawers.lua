-- essai_drawers.lua : a lancer sur la tortue, FACE au Storage Controller
-- (Drawers relies). Ne casse rien : au plus 3 items bougent, puis sont remis.
-- Mets 3 items d'un meme type dans la tortue (case 1), ex. 3 cobblestone.
local function liste()
  local ok, l = pcall(peripheral.call, "front", "list")
  return ok and l or {}
end
local function total(nom)
  local n = 0
  for _, it in pairs(liste()) do if it.name == nom then n = n + it.count end end
  return n
end
local function ou(nom)   -- cases (numeros) du controleur qui contiennent nom
  local r = {}
  for s, it in pairs(liste()) do if it.name == nom then r[#r + 1] = s .. "=" .. it.count end end
  return table.concat(r, " ")
end

print("type devant :", peripheral.getType("front"))
print("size :", peripheral.call("front", "size"))
local l = liste()
local derniere, nomDerniere = 0, nil
for s, it in pairs(l) do if s > derniere then derniere, nomDerniere = s, it.name end end

local d = turtle.getItemDetail(1)
if not d then print("Mets des items dans la case 1"); return end
turtle.select(1)

print("--- A : turtle.drop(2) de " .. d.name)
print("avant :", ou(d.name))
print("retour :", turtle.drop(2))
print("apres :", ou(d.name))

print("--- B : turtle.suck(1) (prend la 1re case non vide)")
local av = turtle.getItemCount(1)
local ok = turtle.suck(1)
print("retour :", ok, " item pris :", (turtle.getItemDetail(1) or {}).name, turtle.getItemCount(1) - av)

print("--- C : retirer " .. tostring(nomDerniere) .. " (case " .. derniere .. ", la derniere)")
print("pushItems front->front vers la case 1 :", pcall(peripheral.call, "front", "pushItems", "front", derniere, 1, 1))
print("liste apres :", ou(nomDerniere))
turtle.select(2)
print("suck(1) en case 2 :", turtle.suck(1), (turtle.getItemDetail(2) or {}).name)
print("--- D : on remet tout (drop de toutes les cases)")
for s = 1, 16 do
  if turtle.getItemCount(s) > 0 then
    local det = turtle.getItemDetail(s)
    if det.name == d.name or det.name == nomDerniere then turtle.select(s); turtle.drop() end
  end
end
print("fini. cobble/1er item :", ou(d.name))
