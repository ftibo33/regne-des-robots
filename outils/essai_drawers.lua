-- essai_drawers.lua (v2) : a lancer sur une tortue FACE au Storage Controller
-- (Drawers relies, au moins 2 sortes d'objets deja dedans).
-- Preparation : 3 objets identiques en case 1 de la tortue (ex. 3 cobblestone),
-- un coffre VIDE au-dessus et/ou en dessous de la tortue (et/ou derriere elle).
-- Ne perd rien : au plus 2 objets bougent, puis sont remis dans le Controller.
-- Resultat : un petit tableau a la fin, tient dans une capture.
local R = {}
local function note(cle, ok, detail)
  R[#R + 1] = { cle, ok, detail or "" }
end
local function liste()
  local ok, l = pcall(peripheral.call, "front", "list")
  return ok and type(l) == "table" and l or {}
end
local function nbPris(s) return turtle.getItemCount(s) end

print("type devant : " .. tostring(peripheral.getType("front")))
local d = turtle.getItemDetail(1)
if not d then print("Mets des objets dans la case 1"); return end
local nom1 = d.name

-- A : drop range-t-il dans un Drawer ? (compte avant/apres)
local function total(nom)
  local n = 0
  for _, it in pairs(liste()) do if it.name == nom then n = n + it.count end end
  return n
end
local avant = total(nom1)
turtle.select(1)
local okA = turtle.drop(2)
note("A drop", okA and total(nom1) == avant + 2, "retour=" .. tostring(okA) .. " +" .. (total(nom1) - avant))

-- B : suck prend-il la 1re case non vide ?
local c0 = nbPris(1)
local okB = turtle.suck(1)
note("B suck", okB, "retour=" .. tostring(okB))

-- C : retirer un objet precis (derniere case) via la case 1 du Controller
local kMax, nomC = 0, nil
for s, it in pairs(liste()) do if s > kMax then kMax, nomC = s, it.name end end
if nomC then
  turtle.select(2)
  local okP, m = pcall(peripheral.call, "front", "pushItems", "front", kMax, 1, 1)
  local got = okP and m == 1 and turtle.suck(1)
  local it2 = turtle.getItemDetail(2)
  note("C case1", got and it2 and it2.name == nomC,
    "pcall=" .. tostring(okP) .. " pousse=" .. tostring(m) .. " pris=" .. tostring(it2 and it2.name))
  if it2 then turtle.select(2); turtle.drop() end
else
  note("C case1", false, "controleur vide")
end

-- D, E, F : guichet = coffre colle a une autre face (pushItems Controller -> face)
local faces = {
  { "D top", "top", turtle.suckUp },
  { "E bottom", "bottom", turtle.suckDown },
}
for _, f in ipairs(faces) do
  local cle, cote, aspirer = f[1], f[2], f[3]
  local t = peripheral.getType(cote)
  if not t then
    note(cle, nil, "rien de branche")
  elseif not peripheral.hasType(cote, "inventory") then
    note(cle, nil, "pas un inventaire (" .. tostring(t) .. ")")
  elseif kMax == 0 then
    note(cle, false, "controleur vide")
  else
    local okP, m = pcall(peripheral.call, "front", "pushItems", cote, kMax, 1)
    turtle.select(3)
    local got = okP and m == 1 and aspirer(1)
    local it3 = turtle.getItemDetail(3)
    note(cle, got and it3 and it3.name == nomC,
      "pcall=" .. tostring(okP) .. " pousse=" .. tostring(m) .. " pris=" .. tostring(it3 and it3.name))
    if it3 then turtle.select(3); turtle.drop() end
  end
end
-- derriere la tortue (pas de suck possible sans se retourner : on regarde seulement)
local tb = peripheral.getType("back")
if tb and peripheral.hasType("back", "inventory") and kMax > 0 then
  local okP, m = pcall(peripheral.call, "front", "pushItems", "back", kMax, 1)
  note("F back", okP and m == 1, "pcall=" .. tostring(okP) .. " pousse=" .. tostring(m) .. " (reprends-le a la main)")
else
  note("F back", nil, "rien de branche")
end

-- remet les objets de la case 1
turtle.select(1)
if turtle.getItemCount(1) > 0 and (turtle.getItemDetail(1) or {}).name == nom1 then turtle.drop() end
turtle.select(1)

term.clear(); term.setCursorPos(1, 1)
print("=== RESULTAT (OK / KO / -) ===")
for _, r in ipairs(R) do
  local etat = r[2] == nil and "-  " or (r[2] and "OK " or "KO ")
  print(etat .. r[1] .. " " .. r[3])
end
