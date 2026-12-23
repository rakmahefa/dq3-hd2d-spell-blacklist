# DQ3 HD-2D : liste noire de sorts pour le combat automatique

Mod pour **Dragon Quest III HD-2D Remake** (PC, testé sous Linux/Wine) : on choisit, depuis la liste des sorts et aptitudes, ceux que l'IA ne doit **jamais** lancer en combat automatique (équivalent de la fonction de DQ I & II HD-2D). Utilisable à la main toujours.

- **Y** (manette) dans la liste des sorts hors combat : bloque ou débloque le sort sous le curseur (sorts **et** aptitudes). Un sort bloqué apparaît **pâle**.
- Une **ligne d'aide** clignote sous la description du sort quand la liste a le focus (jaune / orange brûlé). Le pak recolore les lignes `i` (jaune) et `b` (orange brûlé) de la table de styles `RichTextStyleFieldItem` (en place, taille inchangée ; attention : tout autre texte du menu qui utilise `<b>` devient orange). Réglable avec `dq3_hint.txt` (voir `mod/dq3_hint.txt.example`) : texte, style principal (`i`), style alterné (`b`, `-` = pas de clignotement), durée d'une phase en ms (600). `RICHTEXT=0` désactive la recoloration à la construction.
- Le blocage est **par personnage** (par son nom ; position en repli), avec des lignes « tous » possibles.
- Version du jeu testée : `DQIIIHD2DRemake.exe` SHA-256 `8d87e1134cbca4a4fb6d1535cba792afbd6de040851d5b208a08346dc59bff9e`.

## Comment ça marche

1. **`DQ3Blacklist_P.pak`** remplace `BattlePlayerAIModule` (l'IA des alliés est écrite en Lua dans le jeu) : à chaque tour, il relit `dq3_blacklist.txt` et retire les actions listées de celles que l'IA peut choisir. Il écrit aussi `dq3_actions.txt` (identifiants vus par personnage).
2. **`mod/main.lua`** (UE4SS) détecte Y dans le menu, retrouve le personnage et le sort sous le curseur, modifie `dq3_blacklist.txt` et rend la ligne pâle.
3. Le pak contient aussi `RichTextStyleFieldItem.uexp` avec la couleur de la ligne `i` changée (jaune), pour la ligne d'aide.
4. **`dq3_noms.txt`** relie le nom affiché (français) aux identifiants internes.

## Format de `dq3_blacklist.txt`

```
MAGIC_ATTACK_MAGIC_MERA     # avant tout [..] : tous les personnages
[Freya]                     # ce personnage, quelle que soit sa place dans le groupe
MAGIC_ATTACK_MAGIC_BAGI
[2]                         # position 2 du groupe (ancien format, ou homonymes)
MAGIC_SUPPORT_MAGIC_RARIHO
```

`Y` agit sur le personnage dont le menu est ouvert et écrit une section **à son nom** (celui affiché dans la liste du haut du menu). Si deux personnages portent le même nom, ou si le nom contient un crochet, c'est la position qui est utilisée. Les anciennes sections `[N]` restent valables ; `Y` les retire si besoin. Une ligne « tous les personnages » se débloque pour tous avec `Y`.

Côté combat, le nom vient de `GetPartyMemberName(position, UNIT_NAME_NAME)`. Si le jeu ne le fournit pas, le blocage retombe sur la position. Avec un fichier `dq3_probe.txt`, `dq3_actions.txt` indique le nom vu pour chaque personnage (`# nom : …`) et la table du groupe, pour vérifier.

## Installation

Aucun fichier du jeu n'est dans ce dépôt : le pak et `dq3_noms.txt` se **génèrent à partir de ta copie du jeu**, soit sur la **page web du projet** (tout reste dans ton navigateur), soit en ligne de commande.

1. Installer UE4SS pour DQ III ([DQIII UE4SS Compatibility Core](https://github.com/OMGitsMatt45/RE-UE4SS/releases/tag/dqiii-core-v0.1.0)). Sous Linux : `tools/install-ue4ss-linux.sh` et `WINEDLLOVERRIDES="dwmapi=n,b"` au lancement.
2. Copier `mod/main.lua` dans `Game/Binaries/Win64/ue4ss/Mods/DQ3Blacklist/Scripts/` et créer un fichier vide `enabled.txt` dans `DQ3Blacklist/`.
3. Construire `DQ3Blacklist_P.pak` (page web ou `tools/build_pak.sh`) et le copier dans `Game/Content/Paks/`.
4. Générer `dq3_noms.txt`, puis le copier avec `mod/dq3_blacklist.example.txt` (renommé `dq3_blacklist.txt`) dans `Game/Binaries/Win64/`.

Si UE4SS plante : supprimer `dwmapi.dll`. Le blocage par le pak continue de marcher en éditant `dq3_blacklist.txt` à la main.

## Page web (GitHub Pages)

`site/` est publiée par la CI. Elle ouvre ton `Game-WindowsNoEditor.pak` **sans l'envoyer** (lecture par morceaux dans le navigateur) avec ta clé AES, puis :
construit `DQ3Blacklist_P.pak`, génère `dq3_noms.txt` (langue au choix), exporte la liste des fichiers ou extrait un fichier. Limites : compressions Zlib et Gzip seulement (pas Oodle), pak écrit au format V8B, clé AES à fournir.

## Ligne de commande

Outils : [repak](https://github.com/trumank/repak), python3, et la clé AES du pak ([AESDumpster](https://illusory.dev/aesdumpster/)).

```bash
PAK=".../Game/Content/Paks/Game-WindowsNoEditor.pak" AES_KEY=0x... ./tools/build_pak.sh   # pak V11

D=Game/Content/Nicola/Data/DataTable
repak --aes-key 0x... unpack -o extrait -i $D/GOP_Magic.uasset -i $D/GOP_Magic.uexp \
  -i $D/GOP_Text_Noun_FRENCH.uasset -i $D/GOP_Text_Noun_FRENCH.uexp "$PAK"
python3 tools/gen_names.py extrait dq3_noms.txt
```

Par défaut, le script d'origine est **enveloppé** (`ai-patch/wrapper.lua`, modèle compilé `ai-patch/wrapper.luac`). `MODE=decompile` (java, unluac, luac5.1) décompile et patche à la place : c'est la méthode validée en jeu avant l'enveloppe.

## Développement

`bash tests/run_all.sh` (Lua 5.1, Node 22, python3 + `cryptography`, repak) : enveloppe et mode décompilation, simulation du mod UE4SS, lecteur/écrivain de paks (validés par repak), page web avec un faux jeu. La CI (`.github/workflows/ci.yml`) lance ces tests, produit les artefacts `DQ3Blacklist-mod.zip` et `site`, et déploie la page. Régénérer le modèle : `python3 tools/build_template.py` (la CI vérifie qu'il est à jour).

## Performances

Le mod mémorise les widgets du menu des sorts à l'ouverture (mode rapide, indiqué dans `dq3_mod.log` : « Mode rapide actif »). S'il ne peut pas, il se replie sur une recherche complète nettement plus lente (message « repli sur la recherche complète »). Le journal `dq3_mod.log` est remis à zéro au-delà de 200 Ko.

## Limites connues

- Le nom utilisé côté combat (`GetPartyMemberName`) est à valider en jeu (voir ci-dessus) ; la détection du personnage dans le menu (liste du haut) est validée ; `F9` écrit un diagnostic dans `UE4SS.log`. Si elle échoue, `Y` n'écrit rien.
- L'enveloppe du script d'origine et le pak V8B de la page web n'ont pas encore été essayés dans le jeu.
- Couleur : l'appel `SetColorAndOpacity` rendait la ligne invisible ; on utilise donc l'opacité (`SetRenderOpacity`).
- Langue : les noms de `dq3_noms.txt` suivent la langue choisie à la génération (français ici).
- Un plantage UE4SS a été observé avec une première version du script (boucle trop agressive) ; voir `docs/NOTES.md`.

Notes techniques : [docs/NOTES.md](docs/NOTES.md).
