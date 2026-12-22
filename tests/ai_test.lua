-- Usage : lua5.1 tests/ai_test.lua module.lub   (dans un dossier de travail vide)
local ids = { "MAGIC_ATTACK_MAGIC_MERA", "MAGIC_ATTACK_MAGIC_BAGI", "MAGIC_ATTACK_MAGIC_BAGIMA", "MAGIC_RECOVER_MAGIC_HOIMI" }
IsEnableBattleLog = function() return false end
IsEditor = function() return false end
GetEnum = function() return {} end
IsActionItem = function() return false end
GetActionEffectType = function() return 0 end
GetBattleUnitParam = function() return { hp = 5 } end
GetPartyInfo = function() return { name = "x" } end
UNIT_NAME_NAME = 1
local party = { "N~", "Freya", "Jiji", "Éléonore Ça" }
GetPartyMemberName = function(i, kind) return party[i] end
GetPartyMemberJob = function(i) return 10 + (i or 0) end
GetPartyMemberGender = function(i) return 1 end
GetBattleActionIdFromIndex = function(i) return ids[i] end

local path = assert(arg[1], "module manquant")
local fails = 0
local function check(label, cond)
  print((cond and "ok   " or "ECHEC ") .. label)
  if not cond then fails = fails + 1 end
end
local function kept(m, iChar)
  local out = {}
  for _, a in ipairs(m.PlayerAIList[iChar + 1].actionDataList) do
    out[#out + 1] = a:GetActionId():gsub("MAGIC_%a+_MAGIC_", "")
  end
  table.sort(out)
  return table.concat(out, ",")
end
local function write(name, text) local f = io.open(name, "w"); f:write(text); f:close() end

-- environnement isolé comme celui du jeu : le module est chargé avec son propre env
local env = setmetatable({}, { __index = _G })
local m = assert(setfenv(assert(loadfile(path)), env))()
local run = env.BS_PLAYER_AI_INIT
check("BS_PLAYER_AI_INIT défini dans l'env du module", type(run) == "function" and rawget(_G, "BS_PLAYER_AI_INIT") == nil)

os.remove("dq3_blacklist.txt")
run(20, { 1, 2, 3, 4 }); check("sans fichier : tout est gardé", kept(m, 20) == "BAGI,BAGIMA,HOIMI,MERA")

write("dq3_blacklist.txt", "MAGIC_ATTACK_MAGIC_MERA  # tous\r\n[2]\r\nMAGIC_ATTACK_MAGIC_BAGI\r\n# commentaire\r\n[3]\r\nMAGIC_RECOVER_MAGIC_HOIMI\r\n")
run(20, { 1, 2, 3, 4 }); check("perso 1 : seul MERA bloqué", kept(m, 20) == "BAGI,BAGIMA,HOIMI")
run(21, { 1, 2, 3, 4 }); check("perso 2 : MERA et BAGI bloqués", kept(m, 21) == "BAGIMA,HOIMI")
run(22, { 1, 2, 3, 4 }); check("perso 3 : MERA et HOIMI bloqués", kept(m, 22) == "BAGI,BAGIMA")
run(23, { 1, 2, 3, 4 }); check("perso 4 : seul MERA bloqué", kept(m, 23) == "BAGI,BAGIMA,HOIMI")

local f = io.open("dq3_actions.txt"); local actions = f:read("*a"); f:close()
check("dq3_actions.txt écrit", actions:find("[personnage 20]", 1, true) and actions:find("[personnage 23]", 1, true))
check("pas de sonde par défaut", not actions:find("# unit", 1, true))
write("dq3_probe.txt", "")
run(20, { 1, 2 }); f = io.open("dq3_actions.txt"); actions = f:read("*a"); f:close()
check("sonde activée par dq3_probe.txt", actions:find("# unit {hp=5}", 1, true) and actions:find("# party {name=x}", 1, true))
check("sonde : actions bloquées listées", actions:find("# bloqué MAGIC_ATTACK_MAGIC_MERA", 1, true))

-- ===== sections par nom =====
write("dq3_blacklist.txt", "[Freya]\r\nMAGIC_ATTACK_MAGIC_MERA\r\n[ Éléonore Ça ]\r\nMAGIC_ATTACK_MAGIC_BAGI\r\n[2]\r\nMAGIC_RECOVER_MAGIC_HOIMI\r\n")
run(20, { 1, 2, 3, 4 }); check("nom : N~ (pas de section) : rien de bloqué", kept(m, 20) == "BAGI,BAGIMA,HOIMI,MERA")
run(21, { 1, 2, 3, 4 }); check("nom : [Freya] bloque MERA + [2] (position) bloque HOIMI", kept(m, 21) == "BAGI,BAGIMA")
run(23, { 1, 2, 3, 4 }); check("nom : [ Éléonore Ça ] (accents, espaces) bloque BAGI", kept(m, 23) == "BAGIMA,HOIMI,MERA")
party = { "Freya", "N~", "Jiji", "Éléonore Ça" }          -- le joueur change l'ordre du groupe
run(20, { 1, 2, 3, 4 }); check("ordre du groupe changé : [Freya] la suit en position 1", kept(m, 20) == "BAGI,BAGIMA,HOIMI")
run(21, { 1, 2, 3, 4 }); check("ordre du groupe changé : N~ en position 2 reste bloqué par [2] seulement", kept(m, 21) == "BAGI,BAGIMA,MERA")
party = { "N~", "Freya", "Jiji", "Éléonore Ça" }
local gp = GetPartyMemberName; GetPartyMemberName = nil
run(21, { 1, 2, 3, 4 }); check("GetPartyMemberName absent : repli sur la position ([2] bloque HOIMI), pas de plantage", kept(m, 21) == "BAGI,BAGIMA,MERA")
GetPartyMemberName = gp
write("dq3_probe.txt", ""); run(21, { 1, 2 }); f = io.open("dq3_actions.txt"); actions = f:read("*a"); f:close()
check("sonde : nom du personnage et table du groupe écrits", actions:find("# nom : Freya", 1, true) and actions:find("# groupe 2 : nom=Freya metier=12 genre=1", 1, true))
os.remove("dq3_probe.txt")
local io_real = io; io = nil
run(20, { 1, 2 }); check("sans io : ne plante pas, tout gardé", kept(m, 20) == "BAGI,MERA")
io = io_real
os.exit(fails == 0 and 0 or 1)
