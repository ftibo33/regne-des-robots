-- =====================================================================
--  fermiere.lua : tortue fermiere (perles de l'Ender, Ender Tendril)
--  Projet « Le regne des robots »  (CC:Tweaked 1.122, Minecraft 1.21.1)
--
--  Fabriquee par la pionniere (`pionniere tortue`) et posee derriere le
--  lecteur de disquette du central. La disquette lui a installe ce
--  programme, son role (fichier /role) et son nom.
--
--  Pour l'instant : se presente, brule le charbon recu et, si elle a un
--  modem sans fil, se signale au central (registre des tortues).
--  Le cycle de culture des perles (planter les graines d'Ender Tendril,
--  recolter les perles) arrive dans une prochaine version : 'maj', puis
--  redemarrer la tortue.
-- =====================================================================

local PROTOCOLE = "regne"

-- carburant : le charbon donne par la pionniere
for s = 1, 16 do
  local it = turtle.getItemDetail(s)
  if it and it.name:find("coal") then turtle.select(s); turtle.refuel() end
end
turtle.select(1)

print(("Fermiere #%d (%s)"):format(os.getComputerID(), os.getComputerLabel() or "sans nom"))
print("Carburant : " .. tostring(turtle.getFuelLevel()))

-- presentation au central, s'il y a un modem sans fil sur la tortue
local modem = peripheral.find("modem", function(_, p) return p.isWireless() end)
if modem then
  rednet.open(peripheral.getName(modem))
  local central = rednet.lookup(PROTOCOLE, "central")
  if central then
    rednet.send(central, { type = "etat", role = "fermiere", label = os.getComputerLabel(),
      carburant = turtle.getFuelLevel(), mode = "attente" }, PROTOCOLE)
    print("Signalee au central #" .. central)
  else
    print("Central introuvable (modem du central absent ?)")
  end
else
  print("Pas de modem sans fil : le central ne me voit pas encore.")
end

print("Mon cycle de culture des perles arrive dans une")
print("prochaine version : tape 'maj' puis redemarre-moi.")
