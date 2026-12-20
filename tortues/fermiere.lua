-- =====================================================================
--  fermiere.lua : tortue fermiere (perles de l'Ender, Ender Tendril)
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Fabriquee par la pionniere (`pionniere tortue`) et posee derriere le
--  lecteur de disquette du central. La disquette lui a installe ce
--  programme, son role (fichier /role) et son nom.
--
--  Pour l'instant : se presente, brule le charbon recu et, si elle a un
--  modem sans fil (equipe ou dans son inventaire), se signale au central
--  (registre des tortues, radio.lua).
--  Le cycle de culture des perles (planter les graines d'Ender Tendril,
--  recolter les perles) arrive dans une prochaine version : 'maj', puis
--  redemarrer la tortue.
-- =====================================================================

-- carburant : le charbon donne par la pionniere
for s = 1, 16 do
  local it = turtle.getItemDetail(s)
  if it and it.name:find("coal") then turtle.select(s); turtle.refuel() end
end
turtle.select(1)

print(("Fermiere #%d (%s)"):format(os.getComputerID(), os.getComputerLabel() or "sans nom"))
print("Carburant : " .. tostring(turtle.getFuelLevel()))

-- presentation au central (radio.lua) : equipe un modem sans fil porte,
-- puis envoie son etat. Sans modem ni central, elle continue sans.
local radio
if fs.exists("/radio.lua") then
  local ok, r = pcall(dofile, "/radio.lua")
  if ok and type(r) == "table" then radio = r end
end
if radio and (radio.actif() or radio.equiper()) then
  radio.etat({ role = "fermiere", mode = "attente", message = "je viens de demarrer" }, true)
  print("Etat envoye au central (registre des tortues).")
else
  print("Pas de modem sans fil : le central ne me voit pas encore.")
end

print("Mon cycle de culture des perles arrive dans une")
print("prochaine version : tape 'maj' puis redemarre-moi.")
