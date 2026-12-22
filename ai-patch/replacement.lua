-- DQ3Blacklist : la liste est relue à chaque tour depuis LIST_FILE
local LIST_FILE = "dq3_blacklist.txt"
local ACTIONS_FILE = "dq3_actions.txt"
local DEFAULT_LIST = {}
local seenActions = {}
local function readBlacklist()
  local ok, list = pcall(function()
    local f = io.open(LIST_FILE, "r")
    if not f then
      return nil
    end
    local t = {}
    for line in f:lines() do
      local id = line:match("^%s*([A-Z0-9_]+)")
      if id then
        t[id] = true
      end
    end
    f:close()
    return t
  end)
  if ok and list then
    return list
  end
  return DEFAULT_LIST
end
local function writeActions(iChar, ids)
  pcall(function()
    seenActions[iChar] = ids
    local f = io.open(ACTIONS_FILE, "w")
    if not f then
      return
    end
    for c = 0, 23 do
      if seenActions[c] then
        f:write("[personnage " .. c .. "]\n")
        for _, id in ipairs(seenActions[c]) do
          f:write(id .. "\n")
        end
      end
    end
    f:close()
  end)
end
function BS_PLAYER_AI_INIT(iChar, actionIndexTable)
  local actionDataList = {}
  local blacklist = readBlacklist()
  local ids = {}
  for index, value in ipairs(actionIndexTable) do
    local id = tostring(GetBattleActionIdFromIndex(value))
    table.insert(ids, id)
    if not blacklist[id] then
      table.insert(actionDataList, ActionData.new(iChar, value))
    end
  end
  writeActions(iChar, ids)
