-- Manifeste des programmes des tortues, lu par maj.lua.
-- Pour ajouter un programme : ajoute une ligne dans "communs" (toutes les
-- tortues) ou dans le role voulu. "source" = chemin dans le depot,
-- "dest" = nom du fichier dans la tortue.
-- Ne jamais lister startup.lua ni les fichiers etat_* : maj les refuse.
{
  communs = {
    { source = "tortues/maj.lua", dest = "maj.lua" },
    -- liaison avec le central (rednet), utilisee par toutes les tortues
    { source = "tortues/radio.lua", dest = "radio.lua" },
  },
  roles = {
    pionniere = {
      { source = "tortues/pionniere.lua", dest = "pionniere.lua" },
      -- la pionniere porte le programme du central et le lui transmet
      -- par disquette quand elle le pose
      { source = "tortues/central.lua", dest = "central.lua" },
      -- et ceux des tortues qu'elle fabrique (usine a tortues)
      { source = "tortues/fermiere.lua", dest = "fermiere.lua" },
      { source = "tortues/bucheronne.lua", dest = "bucheronne.lua" },
    },
    fermiere = {
      { source = "tortues/fermiere.lua", dest = "fermiere.lua" },
    },
    bucheronne = {
      { source = "tortues/bucheronne.lua", dest = "bucheronne.lua" },
    },
    central = {
      { source = "tortues/central.lua", dest = "central.lua" },
    },
  },
}
