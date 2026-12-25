-- Tests des jalons : fichier separe du journal, une ligne datee par etape.
-- Lancer depuis la racine du depot : lua tests/test_jalons.lua
package.path = "tests/?.lua;" .. package.path
local sim = require("simulateur")
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function lire(chemin)
  local f = io.open(chemin, "r")
  if not f then return "" end
  local t = f:read("a")
  f:close()
  return t
end
local function ecrire(chemin, texte)
  local f = assert(io.open(chemin, "w")); f:write(texte); f:close()
end
local function compter(texte, motif)
  local _, n = texte:gsub(motif, "")
  return n
end

local S = sim.nouveau({ fuel = 100 })
os.execute(("cp tortues/radio.lua %s/"):format(S.dossier))
-- un petit programme qui charge radio.lua comme les tortues, puis fait `corps`
local function jouer(corps)
  local prog = S.dossier .. "/essai.lua"
  ecrire(prog, 'local radio = dofile("/radio.lua")\n' .. corps)
  local ok, err = sim.lancer(S, prog)
  verifier(ok, "termine sans erreur " .. tostring(err or ""))
end
local function jalons() return lire(S.dossier .. "/jalons") end

print("1. une ligne datee, la premiere fois seulement, meme apres un redemarrage")
jouer([[radio.jalon("GPS en place", "4 hotes"); radio.jalon("GPS en place", "autre detail")
  radio.jalon("GPS verifie")]])
jouer([[radio.jalon("GPS en place", "encore"); radio.jalon("GPS verifie"); radio.jalon("Naissance : mineuse", "#7")]])
local t = jalons()
verifier(compter(t, "\n") == 3, "3 lignes\n" .. t)
verifier(t:match("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d j%d+ GPS en place %(4 hotes%)\n") ~= nil, "date, jour du jeu, etape, detail")

print("2. la rotation du journal n'efface pas les jalons")
jouer([[for i = 1, 2000 do radio.journal("[0,0,0]", "message de remplissage numero " .. i) end]])
verifier(S.fs.exists("journal.old"), "le journal a tourne")
verifier(jalons() == t, "jalons intacts")

print("3. disque plein : pas de plantage, l'etape est notee plus tard")
jouer([[local vrai = fs.open
  fs.open = function(n, m) if m == "a" then error("Out of space") end return vrai(n, m) end
  radio.jalon("Kit de colonie complet")
  fs.open = function(n, m) if m == "a" then return nil end return vrai(n, m) end
  radio.jalon("Kit de colonie complet")
  fs.open = vrai
  radio.jalon("Kit de colonie complet")]])
verifier(compter(jalons(), "Kit de colonie complet") == 1, "notee une fois le disque libere")

print("4. commande jalons des trois programmes")
for _, p in ipairs({ "pionniere", "bucheronne", "fermiere" }) do
  S.sortie, S.reglages = {}, nil
  local ok, err = sim.lancer(S, "tortues/" .. p .. ".lua", "jalons")
  verifier(ok and table.concat(S.sortie, "\n"):find("GPS en place (4 hotes)", 1, true) ~= nil,
    p .. " jalons " .. tostring(err or ""))
end

print("5. outils/journaux.sh, choix 5 : toutes les tortues, dans l'ordre")
do
  local monde = S.dossier .. "/Mon monde"
  local function ordi(n, role, texte)
    local d = monde .. "/computercraft/computer/" .. n
    os.execute(("mkdir -p '%s'"):format(d))
    ecrire(d .. "/role", role .. "\n")
    if texte then ecrire(d .. "/jalons", texte) end
  end
  ordi(1, "pionniere", "2026-12-31 23:50 j3 Naissance : fermiere (#2)\n2027-01-01 02:00 j9 GPS en place (4 hotes)\n")
  ordi(2, "fermiere", "2027-01-01 00:10 j4 Salle de la ferme prete\n")
  ordi(3, "central")
  local p = io.popen(("printf '5\\nq\\n' | bash outils/journaux.sh '%s'"):format(monde))
  local s = p:read("a")
  p:close()
  local a, b, c = s:find("Naissance : fermiere (#2)", 1, true), s:find("Salle de la ferme", 1, true), s:find("GPS en place", 1, true)
  verifier(a and b and c and a < b and b < c, "tri par date, d'une annee a l'autre\n" .. s)
end

os.execute(("rm -rf '%s'"):format(S.dossier))
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
