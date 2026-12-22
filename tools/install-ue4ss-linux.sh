#!/usr/bin/env bash
# Équivalent Linux de "Manage-DQIII.ps1 -Action Install". Jeu fermé.
# À lancer depuis le dossier extrait du ZIP (celui qui contient payload/).
# Usage : bash install-dqiii.sh "/chemin/du/jeu" [/chemin/vers/main.lua]
set -euo pipefail

GAME="${1:?Indique le dossier du jeu}"
MOD="${2:-}"
BIN="${GAME%/}/Game/Binaries/Win64"
EXE="$BIN/DQIIIHD2DRemake.exe"
EXPECTED=00762b2cec4a91373f8ac8479666bfa6dc7d8267e530bcb352e90b5624ac5af0

[[ -d payload ]] || { echo "payload/ introuvable : va dans le dossier extrait."; exit 1; }
[[ -f "$EXE" ]] || { echo "Exécutable introuvable : $EXE"; exit 1; }
[[ -z "$MOD" || -f "$MOD" ]] || { echo "Script introuvable : $MOD"; exit 1; }

ACTUAL=$(sha256sum "$EXE" | cut -d' ' -f1)
if [[ "$ACTUAL" != "$EXPECTED" ]]; then
    echo "Version du jeu différente de celle testée. Rien n'a été copié."
    echo "Ton empreinte : $ACTUAL"
    exit 1
fi

# Ne rien écraser : on vérifie tout avant de copier
while IFS= read -r f; do
    [[ ! -e "$BIN/$f" ]] || { echo "Existe déjà : $BIN/$f. Rien n'a été copié."; exit 1; }
done < <(cd payload && find . -type f)

cp -r payload/. "$BIN/"

if [[ -n "$MOD" ]]; then
    mkdir -p "$BIN/ue4ss/Mods/DQ3Blacklist/Scripts"
    cp "$MOD" "$BIN/ue4ss/Mods/DQ3Blacklist/Scripts/main.lua"
    touch "$BIN/ue4ss/Mods/DQ3Blacklist/enabled.txt"
fi

echo "Installé. Lance le jeu avec WINEDLLOVERRIDES=\"dwmapi=n,b\""
