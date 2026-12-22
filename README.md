# DQ3 HD-2D : liste noire de sorts pour le combat automatique

Mod pour **Dragon Quest III HD-2D Remake** (PC, testé sous Linux/Wine) : on choisit, depuis la liste des sorts et aptitudes, ceux que l'IA ne doit **jamais** lancer en combat automatique (équivalent de la fonction de DQ I & II HD-2D). Utilisable à la main toujours.

- **Y** (manette) dans la liste des sorts hors combat : bloque ou débloque le sort sous le curseur. Un sort bloqué apparaît **pâle**.
- La liste est partagée par **toute l'équipe** (pas encore de blocage par personnage).
- Version du jeu testée : `DQIIIHD2DRemake.exe` SHA-256 `8d87e1134cbca4a4fb6d1535cba792afbd6de040851d5b208a08346dc59bff9e`.

## Comment ça marche

1. **`DQ3Blacklist_P.pak`** remplace `BattlePlayerAIModule` (l'IA des alliés est écrite en Lua dans le jeu) : à chaque tour, il relit `dq3_blacklist.txt` et retire les actions listées de celles que l'IA peut choisir. Il écrit aussi `dq3_actions.txt` (identifiants vus par personnage).
2. **`mod/main.lua`** (UE4SS) détecte Y dans le menu, retrouve le sort sous le curseur, modifie `dq3_blacklist.txt` et rend la ligne pâle.
3. **`dq3_noms.txt`** relie le nom affiché (français) aux identifiants internes.

## Installation

Aucun fichier du jeu n'est dans ce dépôt : le pak et `dq3_noms.txt` se **génèrent à partir de ta copie du jeu** (voir plus bas).

1. Installer UE4SS pour DQ III ([DQIII UE4SS Compatibility Core](https://github.com/OMGitsMatt45/RE-UE4SS/releases/tag/dqiii-core-v0.1.0)). Sous Linux : `tools/install-ue4ss-linux.sh` et `WINEDLLOVERRIDES="dwmapi=n,b"` au lancement.
2. Copier `mod/main.lua` dans `Game/Binaries/Win64/ue4ss/Mods/DQ3Blacklist/Scripts/` et créer un fichier vide `enabled.txt` dans `DQ3Blacklist/`.
3. Copier `DQ3Blacklist_P.pak` dans `Game/Content/Paks/`.
4. Copier `dq3_noms.txt` et `mod/dq3_blacklist.example.txt` (renommé `dq3_blacklist.txt`) dans `Game/Binaries/Win64/`.

Si UE4SS plante : supprimer `dwmapi.dll`. Le blocage par le pak continue de marcher en éditant `dq3_blacklist.txt` à la main.

## Construire pak et noms depuis son jeu

Outils : [repak](https://github.com/trumank/repak), java + [unluac](https://github.com/HansWessels/unluac) (`javac -d build $(find src -name '*.java')`), `luac5.1`, python3, et la clé AES du pak (retrouvée avec [AESDumpster](https://illusory.dev/aesdumpster/)).

```bash
PAK=".../Game/Content/Paks/Game-WindowsNoEditor.pak" AES_KEY=0x... \
UNLUAC_CP=/chemin/unluac/build REPAK=repak ./tools/build_pak.sh

D=Game/Content/Nicola/Data/DataTable
repak --aes-key 0x... unpack -o extrait -i $D/GOP_Magic.uasset -i $D/GOP_Magic.uexp \
  -i $D/GOP_Text_Noun_FRENCH.uasset -i $D/GOP_Text_Noun_FRENCH.uexp "$PAK"
python3 tools/gen_names.py extrait dq3_noms.txt
```

Le patch est dans `ai-patch/replacement.lua` ; `tools/patch_ai.py` l'insère dans le script décompilé. Si une mise à jour du jeu change l'ancre, le script s'arrête avec un message.

## Limites connues

- Blocage commun à tous les personnages.
- Couleur : l'appel `SetColorAndOpacity` rendait la ligne invisible ; on utilise donc l'opacité (`SetRenderOpacity`).
- Langue : les noms de `dq3_noms.txt` suivent la langue choisie à la génération (français ici).
- Un plantage UE4SS a été observé avec une première version du script (boucle trop agressive) ; voir `docs/NOTES.md`.

Notes techniques : [docs/NOTES.md](docs/NOTES.md).
