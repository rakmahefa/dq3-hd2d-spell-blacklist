-- DQ3Blacklist : Y dans la liste des sorts = bloquer / débloquer (pâle = bloqué)
-- Fichiers lus dans Game/Binaries/Win64 :
--   dq3_blacklist.txt (identifiants bloqués), dq3_noms.txt (Nom affiché=ID1,ID2)

local LIST_FILE, NAMES_FILE = "dq3_blacklist.txt", "dq3_noms.txt"
local FADED, NORMAL = 0.35, 1.0   -- opacité d'un sort bloqué / autorisé
local ITEM = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListMagicSkill%.WidgetTree%.(%d%d)%.WidgetTree%."

local function log(msg) print("[DQ3BL] " .. msg .. "\n") end

local function readLines(path)
    local lines = {}
    local f = io.open(path, "r")
    if not f then return lines end
    for line in f:lines() do lines[#lines + 1] = (line:gsub("\r$", "")) end
    f:close()
    return lines
end

local function idOf(line) return line:match("^%s*([A-Z0-9_]+)") end

local function readBlocked()
    local t = {}
    for _, line in ipairs(readLines(LIST_FILE)) do
        local id = idOf(line)
        if id then t[id] = true end
    end
    return t
end

local function readNames()
    local t = {}
    for _, line in ipairs(readLines(NAMES_FILE)) do
        local name, list = line:match("^(.-)%s*=%s*([A-Z0-9_,]+)%s*$")
        if name then
            local ids = {}
            for id in list:gmatch("[^,]+") do ids[#ids + 1] = id end
            t[name] = ids
        end
    end
    return t
end

local function isBlocked(blocked, ids)
    for _, id in ipairs(ids or {}) do
        if blocked[id] then return true end
    end
    return false
end

-- Un nom peut avoir plusieurs identifiants : ils sont bloqués ensemble
local function toggle(ids, name)
    local mine = {}
    for _, id in ipairs(ids) do mine[id] = true end
    local out, removed = {}, false
    for _, line in ipairs(readLines(LIST_FILE)) do
        if mine[idOf(line) or ""] then removed = true else out[#out + 1] = line end
    end
    if not removed then
        for _, id in ipairs(ids) do out[#out + 1] = id .. "   # " .. name end
    end
    local f = io.open(LIST_FILE, "w")
    if not f then log("Impossible d'écrire " .. LIST_FILE) return end
    f:write(table.concat(out, "\n") .. "\n")
    f:close()
    log((removed and "Débloqué : " or "Bloqué : ") .. name)
end

-- Lignes de la liste des sorts actuellement affichée
local function visibleItems()
    local items = {}
    for _, text in ipairs(FindAllOf("GopTextBlock") or {}) do
        pcall(function()
            local root, slot = text:GetFullName():match(ITEM .. "ItemText$")
            if not root then return end
            local row = text:GetOuter():GetOuter()      -- la ligne (00 à 09)
            local list = row:GetOuter():GetOuter()      -- la liste
            local menu = list:GetOuter():GetOuter()     -- le menu des sorts
            if menu:IsVisible() and list:IsVisible() then
                items[root .. "/" .. slot] = { row = row, name = text:GetText():ToString() }
            end
        end)
    end
    return items
end

local painted, errorShown = {}, false

local function paint()
    local blocked, names = readBlocked(), readNames()
    for key, item in pairs(visibleItems()) do
        if isBlocked(blocked, names[item.name]) then
            item.row:SetRenderOpacity(FADED)
            painted[key] = true
        elseif painted[key] then
            item.row:SetRenderOpacity(NORMAL)
            painted[key] = nil
        end
    end
end

local function onY()
    local items = visibleItems()
    for _, img in ipairs(FindAllOf("Image") or {}) do
        local root, slot = img:GetFullName():match(ITEM .. "ItemCursor$")
        local item = root and items[root .. "/" .. slot]
        -- visibilité 1 ou 2 = curseur caché
        if item and img:GetVisibility() ~= 1 and img:GetVisibility() ~= 2 then
            local ids = readNames()[item.name]
            if ids then toggle(ids, item.name)
            else log("Nom inconnu dans " .. NAMES_FILE .. " : " .. item.name) end
            return
        end
    end
end

local Y = { KeyName = FName("Gamepad_FaceButton_Top") }
local wasDown, ticks, pending, pc = false, 0, false, nil

local function tick()
    if not pc or not pc:IsValid() then
        pc = FindFirstOf("PlayerController")
        if not pc or not pc:IsValid() then return end
    end
    local down = pc:IsInputKeyDown(Y)
    local pressed = down and not wasDown
    wasDown = down
    if pressed then onY() end
    ticks = ticks + 1
    if pressed or ticks % 8 == 0 then paint() end
end

LoopAsync(60, function()
    if pending then return false end      -- jamais deux tâches en attente
    pending = true
    ExecuteInGameThread(function()
        local ok, err = pcall(tick)
        pending = false
        if not ok and not errorShown then
            errorShown = true
            log("Erreur : " .. tostring(err))
        end
    end)
    return false
end)

log("Chargé. Y dans la liste des sorts pour bloquer / débloquer.")
