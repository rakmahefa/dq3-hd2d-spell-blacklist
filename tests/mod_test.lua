-- Simulation de UE4SS : lance mod/main.lua avec de faux widgets.
-- Usage : lua5.1 tests/mod_test.lua racine_du_depot [fast|slow]   (dans un dossier vide)
--   fast : les widgets ont leurs propriétés directes (ListTop, ItemCursor…) : mode rapide attendu
--   slow : propriétés absentes : le mod doit se replier sur la recherche complète
local ROOT, MODE = arg[1], arg[2] or "fast"
local PP = "/Engine/Transient.G_1:GI_C_2.WB_FieldMagic_Root_C_9.WidgetTree."
local P = "X " .. PP
local state = { cursor = "00", topCursor = 1, menu = true, spellList = true, down = false, opacity = {} }
local calls = { GopTextBlock = 0, Image = 0, Widget = 0, NicolaRichTextBlock = 0, Root = 0 }
local function w(t) t.IsVisible = t.IsVisible or function() return true end; t.IsValid = function() return true end; return t end
local function tree(o) return { GetOuter = function() return o end } end
local menu = w({ IsVisible = function() return state.menu end })
local list = w({ GetOuter = function() return tree(menu) end, IsVisible = function() return state.spellList end })
local texts, images, byPath = {}, {}, {}
for slot, name in pairs({ ["00"] = "Premiers secours", ["02"] = "Tornade" }) do
  local cursorImg = w({ GetFullName = function() return P .. "ListMagicSkill.WidgetTree." .. slot .. ".WidgetTree.ItemCursor" end,
    GetVisibility = function() return state.cursor == slot and 3 or 2 end })
  local row = w({ GetOuter = function() return tree(list) end, SetRenderOpacity = function(_, v) state.opacity[slot] = v end,
    ItemCursor = cursorImg, GetFullName = function() return "WB_FieldMagic_List1Item_C " .. PP .. "ListMagicSkill.WidgetTree." .. slot end })
  local text = w({ GetFullName = function() return P .. "ListMagicSkill.WidgetTree." .. slot .. ".WidgetTree.ItemText" end,
    GetOuter = function() return tree(row) end, GetText = function() return { ToString = function() return name end } end })
  texts[#texts + 1] = text; images[#images + 1] = cursorImg; list[slot] = row
  byPath[PP .. "ListMagicSkill.WidgetTree." .. slot .. ".WidgetTree.ItemText"] = text
end
-- ListTop réel : 7 lignes, seules 00 à 03 sont affichées ; les curseurs des lignes masquées disent « visible » (0)
state.names = { "N~", "Freya", "Jiji", "Eleanor" }
local topList = w({})
for i = 0, 6 do
  local topRow
  local cursor = w({ GetFullName = function() return P .. "ListTop.WidgetTree.0" .. i .. ".WidgetTree.ItemCursor" end,
    GetOuter = function() return tree(topRow) end,
    GetVisibility = function() if i > 3 then return 0 end; return (state.allTop or state.topCursor == i + 1) and 3 or 2 end })
  -- curseur « sans focus » : même sens (personnage choisi, liste des sorts active), seulement sur la ligne 00
  local cursorNF = w({ GetFullName = function() return P .. "ListTop.WidgetTree.0" .. i .. ".WidgetTree.ItemCursorNF" end,
    GetOuter = function() return tree(topRow) end,
    GetVisibility = function() return (i == 0 and state.nf) and 3 or 2 end })
  topRow = w({ IsVisible = function() return i <= 3 end, ItemCursor = cursor, ItemCursorNF = cursorNF,
    GetFullName = function() return "WB_Field_Item_List1_Item_C " .. PP .. "ListTop.WidgetTree.0" .. i end })
  local text = w({ GetFullName = function() return P .. "ListTop.WidgetTree.0" .. i .. ".WidgetTree.ItemText" end,
    GetOuter = function() return tree(topRow) end,
    GetText = function() return { ToString = function() return state.names[i + 1] or "どうぐぶくろ" end } end })
  texts[#texts + 1] = text; images[#images + 1] = cursor; images[#images + 1] = cursorNF
  topList["0" .. i] = topRow
  byPath[PP .. "ListTop.WidgetTree.0" .. i .. ".WidgetTree.ItemText"] = text
end
state.desc = "Soigne un allié."
local descW = w({ GetFullName = function() return P .. "WindowSub.WidgetTree.ItemText" end,
  GetText = function() return { ToString = function() return state.desc end } end,
  SetText = function(_, t) state.desc = t.text end })
if MODE == "fast" then   -- propriétés directes des widgets (ce que le vrai jeu expose)
  menu.ListTop, menu.ListMagicSkill, menu.WindowSub = topList, list, w({ ItemText = descW })
end
FText = function(s) return { text = s } end
StaticFindObject = function(path) return byPath[path] end
FindAllOf = function(c)
  if c == "Image" then calls.Image = calls.Image + 1; return images
  elseif c == "GopTextBlock" then calls.GopTextBlock = calls.GopTextBlock + 1; return texts
  elseif c == "WB_FieldMagic_Root_C" then calls.Root = calls.Root + 1; return { menu }
  elseif c == "NicolaRichTextBlock" then calls.NicolaRichTextBlock = calls.NicolaRichTextBlock + 1; return { descW }
  elseif c == "Widget" then calls.Widget = calls.Widget + 1; return {}
  else return {} end
end
FindFirstOf = function() return { IsValid = function() return true end, IsInputKeyDown = function() return state.down end } end
FName = function(s) return s end; ExecuteInGameThread = function(f) f() end
LoopAsync = function(_, f) TICK = f end; RegisterKeyBind = function() end; Key = { F9 = 1 }
dofile(ROOT .. "/mod/main.lua")

local function run(n) for _ = 1, n do TICK() end end
local function press() state.down = true; run(2); state.down = false; run(2) end
local function file() local f = io.open("dq3_blacklist.txt"); local s = f and f:read("*a") or ""; if f then f:close() end; return s end
local function write(s) local f = io.open("dq3_blacklist.txt", "w"); f:write(s); f:close() end
local fails = 0
local function check(label, cond) print((cond and "ok   " or "ECHEC ") .. label); if not cond then fails = fails + 1 end end

local f = io.open("dq3_noms.txt", "w"); f:write("Premiers secours=MAGIC_RECOVER_MAGIC_HOIMI\nTornade=MAGIC_ATTACK_MAGIC_BAGI,MAGIC_MONSTER_SKILL_BR_GROUP_BAGI\n"); f:close()
os.remove("dq3_blacklist.txt")

run(6)
state.topCursor = 2; run(6)
state.cursor = "02"; press()
check("Y sur Tornade (perso 2 = Freya) : section [Freya] avec les 2 identifiants",
  file():find("%[Freya%]\nMAGIC_ATTACK_MAGIC_BAGI   # Tornade\nMAGIC_MONSTER_SKILL_BR_GROUP_BAGI") ~= nil)
run(6); check("ligne pâle pour le perso 2", state.opacity["02"] == 0.35)
state.topCursor = 3; run(6)
check("perso 3 : la ligne redevient normale (autre personnage)", state.opacity["02"] == 1.0)
state.cursor = "00"; press()
check("Y sur Premiers secours (perso 3 = Jiji) : section [Jiji] créée", file():find("%[Jiji%]\nMAGIC_RECOVER_MAGIC_HOIMI") ~= nil)
state.topCursor = 2; run(6); state.cursor = "02"; press()
check("Y à nouveau (perso 2) : débloqué, section [Jiji] intacte",
  not file():find("BAGI") and file():find("%[Jiji%]\nMAGIC_RECOVER_MAGIC_HOIMI") ~= nil)
write("MAGIC_ATTACK_MAGIC_BAGI   # ancien format\n"); run(6); press()
check("ligne globale ancienne : Y débloque pour tous", not file():find("BAGI"))
state.menu = false; run(6); state.opacity = {}
state.menu = true; state.topCursor = 0; run(2)
local before = file(); press()
check("personnage non détecté : rien n'est écrit", file() == before)
-- plusieurs curseurs visibles : ambigu, on n'écrit rien
state.menu = false; run(6); state.menu = true; state.topCursor = 0; state.allTop = true; run(6)
before = file(); state.cursor = "00"; press()
check("curseurs multiples : personnage refusé, rien d'écrit", file() == before)
local lf = io.open("dq3_mod.log"); local lt = lf and lf:read("*a") or ""; if lf then lf:close() end
check("dq3_mod.log écrit (détection ambiguë signalée)", lt:find("ambiguë", 1, true) ~= nil)
-- curseur sans focus (liste des sorts active) : le personnage reste détecté
state.allTop = false; state.menu = false; run(6); state.menu = true; state.topCursor = 0; state.nf = true; run(6)
state.cursor = "00"; press()
check("curseur NF de la ligne 00 : personnage 1 détecté, section [N~] écrite", file():find("%[N~%]\nMAGIC_RECOVER_MAGIC_HOIMI") ~= nil)
-- ===== identité par nom =====
os.remove("dq3_blacklist.txt"); state.nf = false; state.topCursor = 2; state.cursor = "02"; run(6); press()
check("nom : Freya bloquée par nom", file():find("^%[Freya%]\nMAGIC_ATTACK_MAGIC_BAGI") ~= nil)
state.names = { "Freya", "N~", "Jiji", "Eleanor" }; run(6)                 -- le joueur change l'ordre : Freya passe en position 1
state.topCursor = 1; run(6)
check("ordre du groupe changé : Freya (position 1) est pâle, N~ (position 2) ne l'est pas", state.opacity["02"] == 0.35)
state.topCursor = 2; run(6)
check("ordre du groupe changé : N~ (position 2) n'hérite pas du blocage de Freya", state.opacity["02"] == 1.0)
state.names = { "N~", "Freya", "Jiji", "Eleanor" }
write("[2]\nMAGIC_ATTACK_MAGIC_BAGI   # ancien format par position\n"); state.topCursor = 2; run(6); press()
check("ancienne section [2] : Y la débloque (pas de doublon)", not file():find("BAGI"))
state.names = { "N~", "Freya", "Freya", "Eleanor" }; os.remove("dq3_blacklist.txt"); state.topCursor = 2; run(6); press()
check("homonymes : section par position [2]", file():find("^%[2%]\nMAGIC_ATTACK_MAGIC_BAGI") ~= nil)
state.names = { "N~", "A]B", "Jiji", "Eleanor" }; os.remove("dq3_blacklist.txt"); state.topCursor = 2; run(6); press()
check("nom avec crochet : section par position [2]", file():find("^%[2%]\nMAGIC_ATTACK_MAGIC_BAGI") ~= nil)
state.names = { "N~", "Freya", "Jiji", "Eleanor" }; os.remove("dq3_blacklist.txt"); state.opacity = {}

-- ===== ligne d'aide dans la description =====
os.remove("dq3_hint.txt")
local HINT = "Appuyez sur Y pour bloquer / débloquer ce sort en combat automatique"
local YEL, WHI = "\n<i>" .. HINT .. "</>", "\n<b>" .. HINT .. "</>"
local function suffix(d, base) return d == base .. YEL and "i" or d == base .. WHI and "b" or nil end
state.allTop = false; state.nf = false; state.menu = true; state.topCursor = 1; state.cursor = "00"; state.desc = "Soigne un allié."
local seen = {}
for _ = 1, 40 do run(1); local x = suffix(state.desc, "Soigne un allié."); if x then seen[x] = true end end
check("aide ajoutée avec style par défaut, en alternant jaune (i) et blanc (b)", seen.i and seen.b)
check("aide jamais dupliquée", select(2, state.desc:gsub("Appuyez sur Y", "")) == 1)
state.desc = "Autre description."; run(4)
check("le jeu réécrit la description : l'aide revient", suffix(state.desc, "Autre description.") ~= nil)
state.cursor = "none"; run(10)
check("liste sans focus : aide retirée, description d'origine rendue", state.desc == "Autre description.")
state.desc = "aaaaaaaaa\r\na\r\na"; state.cursor = "00"; run(10)
check("texte de remplissage : jamais modifié", state.desc == "aaaaaaaaa\r\na\r\na")
local hf = io.open("dq3_hint.txt", "w"); hf:write("Y = bloquer\nYellow\n-\n"); hf:close()
state.desc = "Une description."; run(30)
check("dq3_hint.txt : texte et style personnalisés, sans clignotement", state.desc == "Une description.\n<Yellow>Y = bloquer</>")
hf = io.open("dq3_hint.txt", "w"); hf:write("Y = bloquer\n-\n-\n"); hf:close()
state.desc = "Une description."; run(30)
check("style « - » : texte simple", state.desc == "Une description.\nY = bloquer")
hf = io.open("dq3_hint.txt", "w"); hf:write("# commentaire ignoré\nY = bloquer\n# autre commentaire\n-\n-\n"); hf:close()
state.desc = "Une description."; run(30)
check("dq3_hint.txt : les lignes # sont ignorées", state.desc == "Une description.\nY = bloquer")
os.remove("dq3_hint.txt")
state.menu = false; run(10)
check("menu fermé : aide retirée", not state.desc:find("Y = bloquer", 1, true) and not state.desc:find("Appuyez", 1, true))
os.remove("dq3_hint.txt")
state.menu = true; state.desc = "Sans FText."; FText = nil; run(10)
check("FText indisponible : description intacte, pas de plantage", state.desc == "Sans FText.")
local lf2 = io.open("dq3_mod.log"); local lt2 = lf2:read("*a"); lf2:close()
check("FText indisponible : signalé dans dq3_mod.log", lt2:find("FText indisponible", 1, true) ~= nil and not lt2:find("Erreur :", 1, true))
-- ===== mode et performances =====
local lg = io.open("dq3_mod.log"); local logtext = lg:read("*a"); lg:close()
if MODE == "fast" then
  check("mode rapide actif", logtext:find("Mode rapide actif", 1, true) ~= nil)
  check("mode rapide : aucune recherche de tous les textes / images / descriptions", calls.GopTextBlock == 0 and calls.Image == 0 and calls.NicolaRichTextBlock == 0)
  local before = calls.Root
  state.menu = true; run(200)
  check("mode rapide : menu ouvert pendant 200 passages = aucune recherche du tout", calls.Root == before and calls.GopTextBlock == 0 and calls.Image == 0)
else
  check("repli : mode rapide indisponible signalé dans le journal", logtext:find("repli sur la recherche complète", 1, true) ~= nil)
  check("repli : fonctionne avec la recherche complète", calls.GopTextBlock > 0 and calls.Image > 0)
end
check("aucun diagnostic automatique (FindAllOf Widget jamais appelé)", calls.Widget == 0)
os.exit(fails == 0 and 0 or 1)
