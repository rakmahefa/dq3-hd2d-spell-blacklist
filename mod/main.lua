-- DQ3Blacklist : Y dans la liste des sorts = bloquer / débloquer pour LE PERSONNAGE dont le menu est ouvert
-- (pâle = bloqué). Fichiers lus dans Game/Binaries/Win64 :
--   dq3_blacklist.txt : lignes avant tout [N] = tous les personnages ; [N] = personnage en position N du groupe
--   dq3_noms.txt      : Nom affiché=ID1,ID2
-- F9 : écrit le détail du menu dans dq3_mod.log (diagnostic ; fait aussi automatiquement à l'ouverture de la liste)

local LIST_FILE, NAMES_FILE = "dq3_blacklist.txt", "dq3_noms.txt"
local FADED, NORMAL = 0.35, 1.0   -- opacité d'un sort bloqué / autorisé
local ITEM = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListMagicSkill%.WidgetTree%.(%d%d)%.WidgetTree%."
local TOP = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListTop%.WidgetTree%.(%d%d)%.WidgetTree%.([%w_]+)$"

local LOG_FILE = "dq3_mod.log"   -- journal propre au mod (écrit tout de suite, indépendant de UE4SS.log)

local function log(msg)
    print("[DQ3BL] " .. msg .. "\n")
    pcall(function()
        local f = io.open(LOG_FILE, "a")
        if f then f:write(os.date("%H:%M:%S ") .. msg .. "\n"); f:close() end
    end)
end

local function readLines(path)
    local lines = {}
    local f = io.open(path, "r")
    if not f then return lines end
    for line in f:lines() do lines[#lines + 1] = (line:gsub("\r$", "")) end
    f:close()
    return lines
end

local function writeLines(path, lines)
    local f = io.open(path, "w")
    if not f then log("Impossible d'écrire " .. path) return false end
    f:write(table.concat(lines, "\n") .. "\n")
    f:close()
    return true
end

-- Analyse du fichier : pour chaque ligne, sa section (nil = tous) et son identifiant éventuel
local function parse(lines)
    local info, section = {}, nil
    for i, line in ipairs(lines) do
        local head = line:match("^%s*%[(%d+)%]")
        if head then
            section = tonumber(head)
            info[i] = { header = section }
        else
            info[i] = { section = section, id = line:match("^%s*([A-Z0-9_]+)") }
        end
    end
    return info
end

local function blockedFor(slot)
    local set, lines = {}, readLines(LIST_FILE)
    for i, e in ipairs(parse(lines)) do
        if e.id and (e.section == nil or e.section == slot) then set[e.id] = true end
    end
    return set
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

-- Bloque / débloque pour le personnage `slot` (tous les identifiants d'un même nom ensemble)
local function toggle(slot, ids, name)
    local mine = {}
    for _, id in ipairs(ids) do mine[id] = true end
    local lines = readLines(LIST_FILE)
    local info = parse(lines)

    local function removeWhere(sectionWanted)
        local out, removed = {}, false
        for i, line in ipairs(lines) do
            local e = info[i]
            if e.id and mine[e.id] and e.section == sectionWanted then removed = true
            else out[#out + 1] = line end
        end
        return out, removed
    end

    local out, removed = removeWhere(slot)
    if removed then
        if writeLines(LIST_FILE, out) then log("Débloqué pour le personnage " .. slot .. " : " .. name) end
        return
    end
    out, removed = removeWhere(nil)
    if removed then
        if writeLines(LIST_FILE, out) then log("Débloqué pour TOUS les personnages : " .. name) end
        return
    end

    -- ajout à la fin de la section [slot] (créée si besoin)
    local last
    for i, e in ipairs(info) do
        if e.header == slot or (e.section == slot and not e.header) then last = i end
    end
    local add = {}
    for _, id in ipairs(ids) do add[#add + 1] = id .. "   # " .. name end
    if last then
        for k = #add, 1, -1 do table.insert(lines, last + 1, add[k]) end
    else
        lines[#lines + 1] = "[" .. slot .. "]"
        for _, l in ipairs(add) do lines[#lines + 1] = l end
    end
    if writeLines(LIST_FILE, lines) then log("Bloqué pour le personnage " .. slot .. " : " .. name) end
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

local function menuVisible()
    for _, root in ipairs(FindAllOf("WB_FieldMagic_Root_C") or {}) do
        local ok, vis = pcall(function() return root:IsValid() and root:IsVisible() end)
        if ok and vis then return true end
    end
    return false
end

local currentSlot

-- Personnage dont le menu est ouvert : ligne de ListTop dont un curseur est visible.
-- Un seul curseur visible = personnage sûr. Plusieurs = ambigu : on refuse de deviner.
-- Aucun = on garde le dernier personnage vu tant que le menu reste ouvert.
local ambiguousShown = false
local function detectSlot()
    local seen, count = {}, 0
    for _, img in ipairs(FindAllOf("Image") or {}) do
        pcall(function()
            local _, nn, child = img:GetFullName():match(TOP)
            if nn and child:find("ursor", 1, true) then
                -- les lignes inutilisées de ListTop (04 à 06) sont masquées mais leurs curseurs
                -- se déclarent « visibles » : on exige que la ligne elle-même soit affichée
                local row = img:GetOuter():GetOuter()
                local v = img:GetVisibility()
                if row:IsVisible() and v ~= 1 and v ~= 2 and not seen[nn] then
                    seen[nn] = true; count = count + 1
                end
            end
        end)
    end
    if count == 1 then
        local only = next(seen)
        local slot = tonumber(only) + 1
        ambiguousShown = false
        if slot ~= currentSlot then
            currentSlot = slot
            log("Personnage détecté : " .. slot)
        end
    elseif count > 1 then
        if not ambiguousShown then
            ambiguousShown = true
            log("Détection ambiguë (" .. count .. " curseurs visibles) : personnage inconnu, rien ne sera écrit. Envoie dq3_mod.log.")
        end
        currentSlot = nil
    end
end

-- Diagnostic : tout ce qui n'est pas une ligne de la liste des sorts, avec visibilité et opacité
local function dumpMenu(why)
    log("===== DIAGNOSTIC (" .. why .. ") personnage détecté : " .. tostring(currentSlot) .. " =====")
    for _, w in ipairs(FindAllOf("Widget") or {}) do
        pcall(function()
            local full = w:GetFullName()
            if full:find("WB_FieldMagic_Root_C", 1, true)
                and not full:find("ListMagicSkill%.WidgetTree%.%d%d%.WidgetTree%.") then
                local line = full:gsub("/Engine/Transient%.[^%.]+%.", ""):gsub("WB_FieldMagic_Root_C_%d+%.WidgetTree%.", "")
                pcall(function() line = line .. " | vis=" .. tostring(w:GetVisibility()) end)
                pcall(function() line = line .. " op=" .. tostring(w:GetRenderOpacity()) end)
                if w:GetClass():GetFullName():find("Text", 1, true) then
                    pcall(function() line = line .. " texte=" .. w:GetText():ToString() end)
                end
                log(line)
            end
        end)
    end
    for i, l in ipairs(readLines(LIST_FILE)) do if i <= 40 then log("  [" .. LIST_FILE .. "] " .. l) end end
    log("===== FIN DIAGNOSTIC =====")
end

local painted, errorShown = {}, false

local listWasOpen = false

local function paint()
    if not menuVisible() then currentSlot = nil; listWasOpen = false return end
    detectSlot()
    local blocked, names = blockedFor(currentSlot), readNames()
    local items = visibleItems()
    local open = next(items) ~= nil
    if open and not listWasOpen then dumpMenu("ouverture de la liste") end
    listWasOpen = open
    for key, item in pairs(items) do
        if currentSlot and isBlocked(blocked, names[item.name]) then
            item.row:SetRenderOpacity(FADED)
            painted[key] = true
        elseif painted[key] then
            item.row:SetRenderOpacity(NORMAL)
            painted[key] = nil
        end
    end
end

local function onY()
    if not currentSlot then
        log("Personnage non détecté : rouvre le menu depuis le choix du personnage (F9 pour diagnostiquer).")
        return
    end
    local items = visibleItems()
    for _, img in ipairs(FindAllOf("Image") or {}) do
        local root, slot = img:GetFullName():match(ITEM .. "ItemCursor$")
        local item = root and items[root .. "/" .. slot]
        -- visibilité 1 ou 2 = curseur caché
        if item and img:GetVisibility() ~= 1 and img:GetVisibility() ~= 2 then
            local ids = readNames()[item.name]
            if ids then toggle(currentSlot, ids, item.name)
            else log("Nom inconnu dans " .. NAMES_FILE .. " : " .. item.name) end
            return
        end
    end
end

RegisterKeyBind(Key.F9, function()
    ExecuteInGameThread(function() dumpMenu("F9") end)
end)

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
    ticks = ticks + 1
    if pressed then
        if currentSlot == nil then paint() end   -- dernière chance de détecter le personnage
        onY()
    end
    if pressed or ticks % 5 == 0 then paint() end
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

log("Chargé (journal : " .. LOG_FILE .. "). Y dans la liste des sorts = bloquer / débloquer pour ce personnage.")
