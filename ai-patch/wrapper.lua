-- DQ3Blacklist : enveloppe de BattlePlayerAIModule.
-- Le script d'origine (bytecode) est placé tel quel dans la constante ORIGINAL
-- (remplacée par tools/make_wrapper.py ou par la page web), puis exécuté ici.
local ORIGINAL = "<<DQ3BL-ORIGINAL-MODULE>>"
local loader = loadstring or load
local chunk = assert(loader(ORIGINAL, "=BattlePlayerAIModule"))
pcall(function()
  setfenv(chunk, getfenv(1))
end)
local module = chunk(...)

--CORE--

local originalInit = BS_PLAYER_AI_INIT
if originalInit then
  function BS_PLAYER_AI_INIT(iChar, actionIndexTable)
    local filtered = actionIndexTable
    pcall(function()
      local list = dq3bl_read()
      local name = dq3bl_nameOf(iChar)
      local ids, keep, blocked = {}, {}, {}
      for _, value in ipairs(actionIndexTable) do
        local id = tostring(GetBattleActionIdFromIndex(value))
        ids[#ids + 1] = id
        if dq3bl_isBlocked(list, iChar, id, name) then
          blocked[#blocked + 1] = id
        else
          keep[#keep + 1] = value
        end
      end
      dq3bl_record(iChar, ids, blocked, name)
      filtered = keep
    end)
    return originalInit(iChar, filtered)
  end
end
return module
