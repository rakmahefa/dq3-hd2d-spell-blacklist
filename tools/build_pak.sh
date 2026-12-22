#!/usr/bin/env bash
# Reconstruit DQ3Blacklist_P.pak à partir de TON pak du jeu (rien du jeu n'est distribué ici).
#   PAK=".../Game/Content/Paks/Game-WindowsNoEditor.pak"   (obligatoire)
#   AES_KEY=0x...        (inutile si l'index du pak n'est pas chiffré)
#   REPAK=repak          (optionnel)
#   RICHTEXT=0           (désactive la recoloration en jaune du style « i »)
#   MODE=wrapper         (défaut : enveloppe le script d'origine, sans java ni décompilation)
#   MODE=decompile       (décompile avec unluac, insère le patch, recompile ; nécessite
#                         java, luac5.1 et UNLUAC_CP=dossier contenant unluac/Main.class)
# Pak produit au format V11 (celui de ton jeu).
set -euo pipefail
: "${PAK:?PAK manquant}"
REPAK="${REPAK:-repak}"; MODE="${MODE:-wrapper}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
W="$HERE/work"; rm -rf "$W"; mkdir -p "$W"
M=Game/Content/LuaScriptBin/Src/Nicola_Handling/Battle/BattlePlayerAIModule.lub
KEY=(); [[ -n "${AES_KEY:-}" ]] && KEY=(--aes-key "$AES_KEY")

RT=Game/Content/Nicola/Data/RichText/RichTextStyleFieldItem
"$REPAK" "${KEY[@]}" unpack -o "$W/orig" -i "$M" -i "$RT.uasset" -i "$RT.uexp" "$PAK"
mkdir -p "$W/pak/$(dirname "$M")"
case "$MODE" in
  wrapper)
    python3 "$HERE/tools/make_wrapper.py" "$W/orig/$M" "$W/pak/$M" ;;
  decompile)
    : "${UNLUAC_CP:?UNLUAC_CP manquant pour MODE=decompile}"
    java -cp "$UNLUAC_CP" unluac.Main "$W/orig/$M" > "$W/module.lua"
    python3 "$HERE/tools/patch_ai.py" "$W/module.lua" "$W/module_patched.lua"
    luac5.1 -o "$W/pak/$M" "$W/module_patched.lua" ;;
  *) echo "MODE inconnu : $MODE" >&2; exit 1 ;;
esac
# style « i » recoloré en jaune pour la ligne d'aide (RICHTEXT=0 pour désactiver)
if [[ "${RICHTEXT:-1}" != 0 && -f "$W/orig/$RT.uexp" ]]; then
  mkdir -p "$W/pak/$(dirname "$RT")"
  python3 "$HERE/tools/patch_richtext.py" "$W/orig/$RT.uasset" "$W/orig/$RT.uexp" "$W/pak/$RT.uexp"
fi
"$REPAK" pack --version V11 "$W/pak" "$HERE/DQ3Blacklist_P.pak"
echo "OK ($MODE) : $HERE/DQ3Blacklist_P.pak  ->  à copier dans Game/Content/Paks/"
