#!/usr/bin/env python3
"""Applique le patch de liste noire au BattlePlayerAIModule décompilé.
Usage : patch_ai.py module_decompile.lua module_patche.lua"""
import sys, pathlib

OLD = '''function BS_PLAYER_AI_INIT(iChar, actionIndexTable)
  local actionDataList = {}
  for index, value in ipairs(actionIndexTable) do
    table.insert(actionDataList, ActionData.new(iChar, value))
  end
'''
src, dst = sys.argv[1:3]
repl = (pathlib.Path(__file__).resolve().parent.parent / "ai-patch" / "replacement.lua").read_text()
text = pathlib.Path(src).read_text()
if text.count(OLD) != 1:
    sys.exit("Point d'ancrage introuvable : le jeu a changé, adapter OLD dans patch_ai.py")
pathlib.Path(dst).write_text(text.replace(OLD, repl))
