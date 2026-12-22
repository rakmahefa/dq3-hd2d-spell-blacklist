-- Simulation de UE4SS : lance mod/main.lua avec de faux widgets. Usage : lua5.1 tests/mod_test.lua (dossier vide)
local ROOT = arg[1]
local P = "X /Engine/Transient.G_1:GI_C_2.WB_FieldMagic_Root_C_9.WidgetTree."
local state = { cursor = "00", topCursor = 1, menu = true, spellList = true, down = false, opacity = {} }
local function w(t) t.IsVisible = t.IsVisible or function() return true end; t.IsValid = function() return true end; return t end
local function tree(o) return { GetOuter = function() return o end } end
local menu = w({ IsVisible = function() return state.menu end })
local list = w({ GetOuter = function() return tree(menu) end, IsVisible = function() return state.spellList end })
local texts, images = {}, {}
for slot, name in pairs({ ["00"] = "Premiers secours", ["02"] = "Tornade" }) do
  local row = w({ GetOuter = function() return tree(list) end, SetRenderOpacity = function(_, v) state.opacity[slot] = v end })
  texts[#texts + 1] = { GetFullName = function() return P .. "ListMagicSkill.WidgetTree." .. slot .. ".WidgetTree.ItemText" end,
    GetOuter = function() return tree(row) end, GetText = function() return { ToString = function() return name end } end }
  images[#images + 1] = { GetFullName = function() return P .. "ListMagicSkill.WidgetTree." .. slot .. ".WidgetTree.ItemCursor" end,
    GetVisibility = function() return state.cursor == slot and 3 or 2 end }
end
for i = 0, 3 do
  images[#images + 1] = { GetFullName = function() return P .. "ListTop.WidgetTree.0" .. i .. ".WidgetTree.ItemCursor" end,
    GetVisibility = function() return (state.allTop or state.topCursor == i + 1) and 3 or 2 end }
end
FindAllOf = function(c)
  if c == "Image" then return images elseif c == "GopTextBlock" then return texts
  elseif c == "WB_FieldMagic_Root_C" then return { menu } else return {} end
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
check("Y sur Tornade (perso 2) : section [2] avec les 2 identifiants",
  file():find("%[2%]\nMAGIC_ATTACK_MAGIC_BAGI   # Tornade\nMAGIC_MONSTER_SKILL_BR_GROUP_BAGI") ~= nil)
run(6); check("ligne pâle pour le perso 2", state.opacity["02"] == 0.35)
state.topCursor = 3; run(6)
check("perso 3 : la ligne redevient normale (autre personnage)", state.opacity["02"] == 1.0)
state.cursor = "00"; press()
check("Y sur Premiers secours (perso 3) : section [3] créée", file():find("%[3%]\nMAGIC_RECOVER_MAGIC_HOIMI") ~= nil)
state.topCursor = 2; run(6); state.cursor = "02"; press()
check("Y à nouveau (perso 2) : débloqué, section [3] intacte",
  not file():find("BAGI") and file():find("%[3%]\nMAGIC_RECOVER_MAGIC_HOIMI") ~= nil)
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
check("dq3_mod.log écrit (détection ambiguë signalée)", lt:find("ambiguë", 1, true) ~= nil and lt:find("DIAGNOSTIC", 1, true) ~= nil)
os.exit(fails == 0 and 0 or 1)
