-- =====================================================================
--  mineuse.lua : demarrage de la tortue « mineuse » (role de l'usine)
--  Projet « Le regne des robots »
--
--  La disquette du central ne peut pas porter pionniere.lua (trop gros) :
--  ce petit programme le telecharge avec `maj mineuse` au premier demarrage
--  (il faut le reseau), puis lance la mineuse nomade. Apres un redemarrage
--  du jeu, il reprend le chantier en cours.
-- =====================================================================
if not fs.exists("/pionniere.lua") then
  print("Premier demarrage : telechargement du programme (maj)...")
  while not fs.exists("/pionniere.lua") do
    shell.run("/maj.lua", "mineuse")
    if not fs.exists("/pionniere.lua") then
      print("Echec du telechargement, nouvel essai dans 60 s")
      sleep(60)
    end
  end
end
if fs.exists("/etat_pionniere") or fs.exists("/etat_pionniere.tmp") then
  shell.run("/pionniere.lua", "reprendre")
else
  shell.run("/pionniere.lua", "mineuse")
end
