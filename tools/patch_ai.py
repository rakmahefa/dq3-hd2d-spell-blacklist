#!/usr/bin/env python3
"""Mode « décompilation » : insère le noyau dans le BattlePlayerAIModule décompilé (unluac).
Usage : patch_ai.py module_decompile.lua module_patche.lua"""
import sys, pathlib

OLD = '''function BS_PLAYER_AI_INIT(iChar, actionIndexTable)
  local actionDataList = {}
  for index, value in ipairs(actionIndexTable) do
    table.insert(actionDataList, ActionData.new(iChar, value))
  end
'''
NEW = '''function BS_PLAYER_AI_INIT(iChar, actionIndexTable)
  local actionDataList = {}
  local blacklist = dq3bl_read()
  local name = dq3bl_nameOf(iChar)
  local ids, blocked = {}, {}
  for index, value in ipairs(actionIndexTable) do
    local id = tostring(GetBattleActionIdFromIndex(value))
    table.insert(ids, id)
    if dq3bl_isBlocked(blacklist, iChar, id, name) then
      table.insert(blocked, id)
    else
      table.insert(actionDataList, ActionData.new(iChar, value))
    end
  end
  dq3bl_record(iChar, ids, blocked, name)
'''
src, dst = sys.argv[1:3]
core = (pathlib.Path(__file__).resolve().parent.parent / "ai-patch" / "core.lua").read_text()
text = pathlib.Path(src).read_text()
if text.count(OLD) != 1:
    sys.exit("Point d'ancrage introuvable : le jeu a changé, adapter OLD dans patch_ai.py")
pathlib.Path(dst).write_text(text.replace(OLD, core + "\n" + NEW))
