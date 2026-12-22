-- DQ3Blacklist : Y dans la liste des sorts = bloquer / débloquer pour LE PERSONNAGE dont le menu est ouvert
-- (pâle = bloqué). Fichiers lus dans Game/Binaries/Win64 :
--   dq3_blacklist.txt : lignes avant tout [..] = tous ; [Nom] = ce personnage (nom du menu) ; [N] = position N
--   dq3_noms.txt      : Nom affiché=ID1,ID2
-- F9 : écrit le détail du menu dans dq3_mod.log (diagnostic ; fait aussi automatiquement à l'ouverture de la liste)

local LIST_FILE, NAMES_FILE = "dq3_blacklist.txt", "dq3_noms.txt"
local FADED, NORMAL = 0.35, 1.0   -- opacité d'un sort bloqué / autorisé
local ITEM = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListMagicSkill%.WidgetTree%.(%d%d)%.WidgetTree%."
local TOP = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListTop%.WidgetTree%.(%d%d)%.WidgetTree%.([%w_]+)$"
local TOPTEXT = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListTop%.WidgetTree%.(%d%d)%.WidgetTree%.ItemText$"

local LOG_FILE = "dq3_mod.log"   -- journal propre au mod (écrit tout de suite, indépendant de UE4SS.log)

-- Ligne d'aide affichée sous la description du sort (fenêtre du bas).
-- dq3_hint.txt (facultatif) : ligne 1 = texte ; ligne 2 = style principal ; ligne 3 = style alterné
-- (clignotement) ; ligne 4 = durée d'une phase en ms. « - » = aucun style / pas de clignotement.
-- Les lignes commençant par # sont ignorées. Styles = lignes de RichTextStyleFieldItem : le pak
-- recolore « i » en jaune et « b » en orange brûlé : le texte alterne donc jaune / orange brûlé.
local HINT_FILE = "dq3_hint.txt"
local HINT_DEFAULT = "Appuyez sur Y pour bloquer / débloquer ce sort en combat automatique"
local HINT_STYLE_DEFAULT, HINT_BLINK_DEFAULT, HINT_MS_DEFAULT = "i", "b", 600
local DESC = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.WindowSub%.WidgetTree%.ItemText$"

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

-- Analyse du fichier : pour chaque ligne, sa section (nil = tous ; nombre = position ; texte = nom du
-- personnage) et son identifiant éventuel
local function parse(lines)
    local info, section = {}, nil
    for i, line in ipairs(lines) do
        local head = line:match("^%s*%[(.-)%]")
        if head then
            head = head:gsub("^%s+", ""):gsub("%s+$", "")
            section = head:match("^%d+$") and tonumber(head) or head
            info[i] = { header = section }
        else
            info[i] = { section = section, id = line:match("^%s*([A-Z0-9_]+)") }
        end
    end
    return info
end

-- Clés de section du personnage courant : son nom (s'il est utilisable et unique) et sa position
local function blockedFor(slot, name)
    local set, lines = {}, readLines(LIST_FILE)
    for _, e in ipairs(parse(lines)) do
        if e.id and (e.section == nil or e.section == slot or (name ~= nil and e.section == name)) then set[e.id] = true end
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

-- Bloque / débloque pour le personnage (tous les identifiants d'un même nom ensemble).
-- `key` = section à écrire (nom du personnage, ou position à défaut) ; `slot` sert aux anciennes sections [N].
local function toggle(slot, key, ids, name)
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

    local out, removed = removeWhere(key)
    if not removed and key ~= slot then out, removed = removeWhere(slot) end   -- ancienne section [N]
    if removed then
        if writeLines(LIST_FILE, out) then log("Débloqué pour " .. tostring(key) .. " : " .. name) end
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
        if e.header == key or (e.section == key and not e.header) then last = i end
    end
    local add = {}
    for _, id in ipairs(ids) do add[#add + 1] = id .. "   # " .. name end
    if last then
        for k = #add, 1, -1 do table.insert(lines, last + 1, add[k]) end
    else
        lines[#lines + 1] = "[" .. key .. "]"
        for _, l in ipairs(add) do lines[#lines + 1] = l end
    end
    if writeLines(LIST_FILE, lines) then log("Bloqué pour " .. tostring(key) .. " : " .. name) end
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

local currentSlot, currentName   -- currentName = nom utilisable comme section (unique, sans crochets), sinon nil

-- Noms affichés dans la liste du haut (lignes visibles seulement) : position -> nom
local function topNames()
    local names = {}
    for _, text in ipairs(FindAllOf("GopTextBlock") or {}) do
        pcall(function()
            local root, nn = text:GetFullName():match(TOPTEXT)
            if not root then return end
            if text:GetOuter():GetOuter():IsVisible() then names[tonumber(nn) + 1] = text:GetText():ToString() end
        end)
    end
    return names
end

local function usableName(names, slot)
    local n = names[slot]
    if not n then return nil end
    n = n:gsub("^%s+", ""):gsub("%s+$", "")
    if n == "" or n:match("^%d+$") or n:find("[%[%]\r\n]") or n:sub(1, 1) == "#" then return nil end
    for k, other in pairs(names) do
        if k ~= slot and other:gsub("^%s+", ""):gsub("%s+$", "") == n then return nil end   -- homonyme : on garde la position
    end
    return n
end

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
        local names = topNames()
        local name = usableName(names, slot)
        if slot ~= currentSlot or name ~= currentName then
            currentSlot, currentName = slot, name
            log("Personnage détecté : " .. slot .. " (" .. tostring(names[slot]) .. ")" .. (name and "" or " — section par position"))
        end
    elseif count > 1 then
        if not ambiguousShown then
            ambiguousShown = true
            log("Détection ambiguë (" .. count .. " curseurs visibles) : personnage inconnu, rien ne sera écrit. Envoie dq3_mod.log.")
        end
        currentSlot, currentName = nil, nil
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


-- ===== Ligne d'aide dans la fenêtre de description =====
local function styleOf(line, default)
    if not line then return default end
    local t = line:match("^%s*([%w_%-]+)%s*$")
    if not t then return default end
    return t ~= "-" and t or nil
end

local function readHint()
    local lines = {}
    for _, l in ipairs(readLines(HINT_FILE)) do
        if not l:match("^%s*#") then lines[#lines + 1] = l end   -- les lignes « # … » sont des commentaires
    end
    local text = (lines[1] and lines[1]:match("%S")) and lines[1] or HINT_DEFAULT
    local a = styleOf(lines[2], HINT_STYLE_DEFAULT)
    local b = styleOf(lines[3], HINT_BLINK_DEFAULT)
    local ms = tonumber(lines[4] and lines[4]:match("%d+")) or HINT_MS_DEFAULT
    return text, a, (b ~= a) and b or nil, math.max(ms, 120)
end

-- Variantes du texte (principale, alternée) : <style>texte</>
local function variantsOf(text, a, b)
    local function mk(style) return style and ("<" .. style .. ">" .. text .. "</>") or text end
    local v = { mk(a) }
    if b then v[2] = mk(b) end
    return v
end

local descWidget, listActive, hintLogged, hintDisabled = nil, false, false, false
local menuOpenState, hintApplied = false, false
local appliedMarkups = {}   -- toutes les variantes déjà écrites : on sait les retirer même si dq3_hint.txt change
local ticks = 0

local function findDescription()
    if descWidget then
        local ok, valid = pcall(function() return descWidget:IsValid() end)
        if ok and valid then return descWidget end
    end
    descWidget = nil
    for _, w in ipairs(FindAllOf("NicolaRichTextBlock") or {}) do
        local ok, full = pcall(function() return w:GetFullName() end)
        if ok and full:match(DESC) then descWidget = w; break end
    end
    return descWidget
end

-- Ajoute la ligne d'aide quand la liste des sorts a le focus (en alternant les deux styles), la retire sinon.
local function updateHint()
    if hintDisabled then return end
    if not menuOpenState and not hintApplied then return end   -- rien à faire hors du menu
    if not FText then
        hintDisabled = true
        log("FText indisponible : la ligne d'aide est désactivée.")
        return
    end
    local w = findDescription()
    if not w then return end
    local text, a, b, ms = readHint()
    local variants = variantsOf(text, a, b)
    local cur = w:GetText():ToString()
    local at, found
    for i, v in ipairs(variants) do
        at = cur:find("\n" .. v, 1, true)
        if at then found = i; break end
    end
    if not at then
        for v in pairs(appliedMarkups) do
            at = cur:find("\n" .. v, 1, true)
            if at then break end
        end
    end
    if listActive then
        -- texte vide ou valeur de remplissage (« aaaa ») : pas de vraie description à compléter
        if not at and (cur == "" or cur:match("^[a%s]*$")) then return end
        local want = (b and math.floor(ticks * 60 / ms) % 2 == 1) and 2 or 1
        if found == want then return end
        local base = at and cur:sub(1, at - 1) or cur
        w:SetText(FText(base .. "\n" .. variants[want]))
        hintApplied = true
        for _, v in ipairs(variants) do appliedMarkups[v] = true end
        if not hintLogged then
            hintLogged = true
            log("Ligne d'aide ajoutée (styles " .. tostring(a) .. " / " .. tostring(b) .. ") : " .. text)
            pcall(function() log("TextStyleSet de la description : " .. w.TextStyleSet:GetFullName()) end)
        end
    elseif at then
        w:SetText(FText(cur:sub(1, at - 1)))
        hintApplied = false
    elseif not menuOpenState then
        hintApplied = false
    end
end

local function cursorOnList(items)
    for _, img in ipairs(FindAllOf("Image") or {}) do
        local ok, hit = pcall(function()
            local root, slot = img:GetFullName():match(ITEM .. "ItemCursor$")
            if not (root and items[root .. "/" .. slot]) then return false end
            local v = img:GetVisibility()
            return v ~= 1 and v ~= 2
        end)
        if ok and hit then return true end
    end
    return false
end

local painted, errorShown = {}, false

local listWasOpen = false

local function paint()
    menuOpenState = menuVisible()
    if not menuOpenState then currentSlot, currentName = nil, nil; listWasOpen = false; listActive = false; updateHint() return end
    detectSlot()
    local blocked, names = blockedFor(currentSlot, currentName), readNames()
    local items = visibleItems()
    local open = next(items) ~= nil
    if open and not listWasOpen then dumpMenu("ouverture de la liste") end
    listWasOpen = open
    listActive = open and cursorOnList(items)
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
            if ids then toggle(currentSlot, currentName or currentSlot, ids, item.name)
            else log("Nom inconnu dans " .. NAMES_FILE .. " : " .. item.name) end
            return
        end
    end
end

RegisterKeyBind(Key.F9, function()
    ExecuteInGameThread(function() dumpMenu("F9") end)
end)

local Y = { KeyName = FName("Gamepad_FaceButton_Top") }
local wasDown, pending, pc = false, false, nil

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
    if ticks % 2 == 0 then updateHint() end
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
