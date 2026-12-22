#!/usr/bin/env bash
# Reconstruit DQ3Blacklist_P.pak à partir de TON pak du jeu (rien n'est distribué ici).
# Prérequis : repak, java + unluac (classes compilées), luac5.1, python3.
#   PAK=".../Game/Content/Paks/Game-WindowsNoEditor.pak"
#   AES_KEY=0x...            (inutile si l'index du pak n'est pas chiffré)
#   UNLUAC_CP=/chemin/vers/unluac/build   (dossier contenant unluac/Main.class)
#   REPAK=repak               (optionnel)
set -euo pipefail
: "${PAK:?PAK manquant}" "${UNLUAC_CP:?UNLUAC_CP manquant}"
REPAK="${REPAK:-repak}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
W="$HERE/work"; rm -rf "$W"; mkdir -p "$W"
M=Game/Content/LuaScriptBin/Src/Nicola_Handling/Battle/BattlePlayerAIModule.lub
KEY=(); [[ -n "${AES_KEY:-}" ]] && KEY=(--aes-key "$AES_KEY")

"$REPAK" "${KEY[@]}" unpack -o "$W/orig" -i "$M" "$PAK"
java -cp "$UNLUAC_CP" unluac.Main "$W/orig/$M" > "$W/module.lua"
python3 "$HERE/tools/patch_ai.py" "$W/module.lua" "$W/module_patched.lua"
mkdir -p "$W/pak/$(dirname "$M")"
luac5.1 -o "$W/pak/$M" "$W/module_patched.lua"
"$REPAK" pack --version V11 "$W/pak" "$HERE/DQ3Blacklist_P.pak"
echo "OK : $HERE/DQ3Blacklist_P.pak  ->  à copier dans Game/Content/Paks/"
