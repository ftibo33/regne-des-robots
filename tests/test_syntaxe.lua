-- Compile tous les programmes de tortues/ avec luac5.1 : CC:Tweaked (Cobalt) est
-- proche de Lua 5.1 et refuse la syntaxe de Lua 5.3/5.4 (`//`, `&`, `<<`, `goto`...)
-- que lua5.4 accepte sans rien dire. Lancer depuis la racine du depot :
--   lua tests/test_syntaxe.lua   (apt-get install lua5.1)
local echecs, n = 0, 0
local ls = assert(io.popen("ls tortues/*.lua"))
for chemin in ls:lines() do
  n = n + 1
  -- manifeste.lua est une table de donnees (lue par maj.lua avec « return » devant)
  local p = assert(io.popen("luac5.1 -p " .. chemin .. " 2>&1"))
  local sortie = p:read("a")
  p:close()
  if chemin:find("manifeste", 1, true) then
    print("  ok   " .. chemin .. " (table de donnees, ignore)")
  elseif sortie == "" then
    print("  ok   " .. chemin)
  else
    print("  ECHEC " .. chemin .. " : " .. sortie:gsub("\n.*", ""))
    echecs = echecs + 1
  end
end
ls:close()
if n == 0 then print("  ECHEC aucun fichier trouve") echecs = 1 end
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
