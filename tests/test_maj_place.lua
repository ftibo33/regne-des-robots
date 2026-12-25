-- maj.lua sur le disque d'une tortue (1 000 000 octets) : pionniere.lua est trop
-- gros pour tenir deux fois, la mise a jour doit passer quand meme.
-- Lancer depuis la racine du depot : lua tests/test_maj_place.lua
local echecs = 0
local function verifier(cond, msg)
  if cond then print("  ok   " .. msg) else print("  ECHEC " .. msg); echecs = echecs + 1 end
end
local function lire(chemin) local f = assert(io.open(chemin, "rb")); local t = f:read("a"); f:close(); return t end

local PLACE = 1000000
local function lancer(disque)
  local function norme(n) return "/" .. (n:gsub("^/+", "")) end
  local function libre()
    local n = 0
    for _, t in pairs(disque) do n = n + math.max(500, #t) end
    return PLACE - n
  end
  local fs = {
    exists = function(n) return disque[norme(n)] ~= nil end,
    delete = function(n) disque[norme(n)] = nil end,
    move = function(a, b) disque[norme(b)] = disque[norme(a)]; disque[norme(a)] = nil end,
    combine = function(a, b) return (a .. "/" .. b):gsub("^/+", "") end,
    getName = function(n) return n:match("[^/]+$") end,
    getFreeSpace = libre,
    open = function(n, mode)
      n = norme(n)
      if mode:find("r") then return { readAll = function() return disque[n] end, close = function() end } end
      disque[n] = ""
      return { close = function() end, write = function(t)
        if #t > libre() then disque[n] = t:sub(1, math.max(0, libre())); error("Out of space", 0) end
        disque[n] = t
      end }
    end,
  }
  local function reponse(t) return { getResponseCode = function() return 200 end, readAll = function() return t end, close = function() end } end
  local env = setmetatable({
    fs = fs, print = function() end,
    http = { get = function(url)
      if url:find("api.github.com", 1, true) then return nil end
      return reponse(lire((url:match("/main/(.+)$"))))
    end },
    textutils = { unserialize = function(t) local f = load("return " .. t); return f and f() end },
    shell = { getRunningProgram = function() return "maj.lua" end },
  }, { __index = _G })
  return pcall(assert(loadfile("tortues/maj.lua", "t", env)), "pionniere")
end

local pion = lire("tortues/pionniere.lua")
local function disque()
  return { ["/pionniere.lua"] = "-- ancienne version" .. pion, ["/journal"] = ("j"):rep(24000), ["/journal.old"] = ("j"):rep(24000) }
end
print("1. ancien et nouveau pionniere.lua ne tiennent pas ensemble")
local d = disque()
local ok, err = lancer(d)
verifier(ok, "mise a jour sans erreur " .. tostring(err or ""))
verifier(d["/pionniere.lua"] == pion and not d["/pionniere.lua.maj"], "nouveau programme en place, rien d'oublie")
print("2. reste d'une mise a jour ratee par l'ancien maj.lua")
d = disque()
d["/pionniere.lua.maj"] = pion:sub(1, 300000)
ok, err = lancer(d)
verifier(ok, "mise a jour sans erreur " .. tostring(err or ""))
verifier(d["/pionniere.lua"] == pion and not d["/pionniere.lua.maj"], "nouveau programme en place, reste efface")
verifier(d["/bucheronne.lua"] == lire("tortues/bucheronne.lua"), "les autres programmes aussi")
print(echecs == 0 and "TOUT EST BON" or (echecs .. " ECHEC(S)"))
os.exit(echecs == 0 and 0 or 1)
