-- Verifie les limites du compilateur de CC:Tweaked (Cobalt), plus strict
-- que lua5.4 : au plus 200 variables locales par fonction (le niveau
-- principal compris) et 60 upvalues. On garde de la marge (180 / 50).
-- Lancer depuis la racine du depot : lua tests/test_limites.lua
-- (utilise luac5.4, installe avec lua5.4)
local MAX_LOCALES, MAX_UPVALUES = 180, 50
local FICHIERS = { "pionniere", "central", "radio", "fermiere", "bucheronne", "maj", "eclaireuse" }
local echecs = 0
for _, nom in ipairs(FICHIERS) do
  local chemin = "tortues/" .. nom .. ".lua"
  local p = assert(io.popen("luac5.4 -l -l -p " .. chemin .. " 2>&1"))
  local texte = p:read("a")
  p:close()
  local maxL, maxU, ou = 0, 0, ""
  local entete
  for ligne in texte:gmatch("[^\n]+") do
    if ligne:match("^main <") or ligne:match("^function <") then entete = ligne end
    local u, l = ligne:match("(%d+) upvalues?, (%d+) locals?")
    if u then
      u, l = tonumber(u), tonumber(l)
      if l > maxL then maxL, ou = l, entete or "?" end
      if u > maxU then maxU = u end
    end
  end
  if maxL == 0 then
    print("  ECHEC " .. chemin .. " : luac5.4 n'a rien liste (" .. texte:sub(1, 80) .. ")")
    echecs = echecs + 1
  else
    local bon = maxL <= MAX_LOCALES and maxU <= MAX_UPVALUES
    print(("  %s %s : %d locales au plus (%s), %d upvalues au plus"):format(
      bon and "ok  " or "ECHEC", chemin, maxL, ou:match("<[^>]+>") or ou, maxU))
    if not bon then echecs = echecs + 1 end
  end
end
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
