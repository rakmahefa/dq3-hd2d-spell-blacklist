-- Faux « BattlePlayerAIModule » pour les tests (écrit pour ce dépôt, rien du jeu)
local module = { PlayerAIList = {} }
local ActionData = {}
ActionData.__index = ActionData
function ActionData.new(iChar, index)
  return setmetatable({ index = index }, ActionData)
end
function ActionData:GetActionId()
  return GetBattleActionIdFromIndex(self.index)
end
function BS_PLAYER_AI_INIT(iChar, actionIndexTable)
  local actionDataList = {}
  for index, value in ipairs(actionIndexTable) do
    table.insert(actionDataList, ActionData.new(iChar, value))
  end
  module.PlayerAIList[iChar + 1] = { actionDataList = actionDataList }
end
return module
