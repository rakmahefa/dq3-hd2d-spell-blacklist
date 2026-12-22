# Notes techniques

- Moteur : Unreal Engine 4.27, pak `Game-WindowsNoEditor.pak` à index chiffré (AES). Un pak `*_P.pak` non chiffré ajouté dans `Paks` est pris en compte (repak `--version V11`).
- Les scripts de combat sont du **Lua 5.1 compilé** (`.lub`, 64 bits) sous `Game/Content/LuaScriptBin`. L'IA : `Src/Nicola_Handling/Battle/BattlePlayerAI.lub` et `BattlePlayerAIModule.lub`. La décompilation avec unluac recompile à l'identique (vérifié instruction par instruction avec `luac5.1 -l`).
- Point d'entrée unique : `BS_PLAYER_AI_INIT(iChar, tableDindexActions)`. Toutes les décisions (soins, résurrection, attaque, etc.) passent par la liste d'actions construite ici ; en retirer une suffit à l'interdire. Une action sans poids n'est jamais choisie.
- `iChar` : emplacements 20 à 23 observés (prêtre = 23). Base possible d'un blocage par personnage.
- Les identifiants sont ceux de la table `GOP_Magic` (ex. `MAGIC_ATTACK_MAGIC_BAGI` = Tornade). Noms français : `GOP_Text_Noun_FRENCH`, clé `TEXT_NOUN_FRENCH_Magic_Name_*`, champ `SinglarNoun_M`. Les variantes du Dresseur de monstres sont `MAGIC_MONSTER_SKILL_BR_*` ; les effets d'objets `*_ITEM_*` sont exclus des noms.
- Menu des sorts hors combat : widget `WB_FieldMagic_Root_C`, liste `ListMagicSkill`, lignes `00` à `09`, `ItemText` (nom) et `ItemCursor` (visible = ligne sélectionnée). Presque aucune fonction n'est exposée à la réflexion (code natif).
- UE4SS : `RegisterKeyBind` ne gère pas la manette ; Y est lu avec `PlayerController:IsInputKeyDown({KeyName=FName("Gamepad_FaceButton_Top")})` depuis une boucle `LoopAsync` + `ExecuteInGameThread` (une seule tâche en attente à la fois, contrôleur mis en cache).
- Passer une table à `SetColorAndOpacity` (FLinearColor) a produit une ligne transparente ; `SetRenderOpacity(0.35)` fonctionne.
