-- DQ3Blacklist : Y dans la liste des sorts = bloquer / débloquer pour LE PERSONNAGE dont le menu est ouvert
-- (pâle = bloqué). Fichiers lus dans Game/Binaries/Win64 :
--   dq3_blacklist.txt : lignes avant tout [..] = tous ; [Nom] = ce personnage (nom du menu) ; [N] = position N
--   dq3_noms.txt      : Nom affiché=ID1,ID2
--   dq3_hint.txt      : réglage de la ligne d'aide (facultatif)
-- F9 : écrit le détail du menu dans dq3_mod.log (diagnostic ; lent, à n'utiliser que pour déboguer)
--
-- Performances : les widgets du menu sont trouvés UNE fois par ouverture (propriétés directes) puis
-- réutilisés. L'ancienne recherche complète (FindAllOf sur tous les textes et images du jeu) ne sert
-- plus que de repli si le mode rapide échoue.

local LIST_FILE, NAMES_FILE = "dq3_blacklist.txt", "dq3_noms.txt"
local FADED, NORMAL = 0.35, 1.0   -- opacité d'un sort bloqué / autorisé
local ITEM = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListMagicSkill%.WidgetTree%.(%d%d)%.WidgetTree%."
local TOP = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListTop%.WidgetTree%.(%d%d)%.WidgetTree%.([%w_]+)$"
local TOPTEXT = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.ListTop%.WidgetTree%.(%d%d)%.WidgetTree%.ItemText$"
local DESC = "(WB_FieldMagic_Root_C_%d+)%.WidgetTree%.WindowSub%.WidgetTree%.ItemText$"
local LOG_FILE = "dq3_mod.log"   -- journal propre au mod (écrit tout de suite, indépendant de UE4SS.log)
local MAX_LOG = 200 * 1024       -- au-delà, le journal est remis à zéro au démarrage

-- Ligne d'aide affichée sous la description du sort (fenêtre du bas).
-- dq3_hint.txt (facultatif) : ligne 1 = texte ; ligne 2 = style principal ; ligne 3 = style alterné
-- (clignotement) ; ligne 4 = durée d'une phase en ms. « - » = aucun style / pas de clignotement.
-- Les lignes commençant par # sont ignorées. Styles = lignes de RichTextStyleFieldItem : le pak
-- recolore « i » en jaune et « b » en orange brûlé : le texte alterne donc jaune / orange brûlé.
local HINT_FILE = "dq3_hint.txt"
local HINT_DEFAULT = "Appuyez sur Y pour bloquer / débloquer ce sort en combat automatique"
local HINT_STYLE_DEFAULT, HINT_BLINK_DEFAULT, HINT_MS_DEFAULT = "i", "b", 600

local ticks = 0   -- une unité = 60 ms ; sert d'horloge

pcall(function()   -- journal trop gros : on repart de zéro
    local f = io.open(LOG_FILE, "r")
    if f then
        local size = f:seek("end"); f:close()
        if size and size > MAX_LOG then os.remove(LOG_FILE) end
    end
end)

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

-- Lecture de fichier mémorisée (durée en unités de 60 ms), pour ne pas relire le disque à chaque passage
local fileCache = {}
local function cachedLines(path, ttl)
    local c = fileCache[path]
    if c and ticks - c.at < ttl then return c.lines end
    local lines = readLines(path)
    fileCache[path] = { at = ticks, lines = lines }
    return lines
end
local function forget(path) fileCache[path] = nil end

-- ===== liste noire =====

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

-- Identifiants bloqués pour le personnage courant : sa position, son nom (s'il est utilisable) et « tous »
local function blockedFor(slot, name)
    local set = {}
    for _, e in ipairs(parse(cachedLines(LIST_FILE, 10))) do
        if e.id and (e.section == nil or e.section == slot or (name ~= nil and e.section == name)) then set[e.id] = true end
    end
    return set
end

local function readNames()
    local t = {}
    for _, line in ipairs(cachedLines(NAMES_FILE, 60)) do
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
        forget(LIST_FILE)
        return
    end
    out, removed = removeWhere(nil)
    if removed then
        if writeLines(LIST_FILE, out) then log("Débloqué pour TOUS les personnages : " .. name) end
        forget(LIST_FILE)
        return
    end

    -- ajout à la fin de la section du personnage (créée si besoin)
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
    forget(LIST_FILE)
end

-- ===== accès à l'interface =====

local function validObj(o)
    if o == nil then return false end
    local ok, v = pcall(function() return o:IsValid() end)
    return ok and v == true
end

-- visibilité 1 (Collapsed) ou 2 (Hidden) = masqué
local function cursorOn(img)
    if img == nil then return false end
    local ok, v = pcall(function() return img:GetVisibility() end)
    return ok and v ~= 1 and v ~= 2
end

local function pathOf(w) return (w:GetFullName():match("^%S+ (.+)$")) end
local function fmt2(i) return string.format("%02d", i) end

local mode = "fast"                  -- "fast" : propriétés directes ; "slow" : recherche complète (repli)
local fastEver, fastFails, fastLogged = false, 0, false
local rootCache, fastState, generation = nil, nil, 0
local descSlow, descSearchAt = nil, -100

-- Menu des sorts ouvert (racine visible) : mémorisée tant qu'elle reste valide et visible
local function menuRoot()
    if rootCache then
        local ok, vis = pcall(function() return rootCache:IsValid() and rootCache:IsVisible() end)
        if ok and vis then return rootCache end
        rootCache, fastState = nil, nil
    end
    for _, r in ipairs(FindAllOf("WB_FieldMagic_Root_C") or {}) do
        local ok, vis = pcall(function() return r:IsValid() and r:IsVisible() end)
        if ok and vis then rootCache = r; generation = generation + 1; return r end
    end
    return nil
end

-- ---- mode rapide : une recherche par ouverture du menu, ensuite uniquement des widgets mémorisés ----
local function textOf(row)
    local t = StaticFindObject(pathOf(row) .. ".WidgetTree.ItemText")
    if not validObj(t) then error("texte introuvable : " .. tostring(pathOf(row))) end
    return t
end

local function fastBuild(root)
    local top, list, sub = root.ListTop, root.ListMagicSkill, root.WindowSub
    if not (validObj(top) and validObj(list)) then error("ListTop / ListMagicSkill non accessibles") end
    local st = { top = {}, rows = {}, list = list }
    for i = 0, 6 do
        local row = top[fmt2(i)]
        if validObj(row) then st.top[i] = { row = row, text = textOf(row) } end
    end
    for i = 0, 9 do
        local row = list[fmt2(i)]
        if validObj(row) then st.rows[i] = { row = row, text = textOf(row) } end
    end
    if next(st.top) == nil or next(st.rows) == nil then error("aucune ligne trouvée") end
    if validObj(sub) then
        local ok, d = pcall(function() return sub.ItemText end)
        if ok and validObj(d) then st.desc = d end
    end
    return st
end

local function fastSnapshot(root)
    if not fastState then fastState = fastBuild(root) end
    local st = fastState
    local snap = { top = {}, rows = {}, listOpen = false, desc = st.desc }
    for i, e in pairs(st.top) do
        if e.row:IsVisible() then
            snap.top[i + 1] = { name = e.text:GetText():ToString(), cursor = cursorOn(e.row.ItemCursor) or cursorOn(e.row.ItemCursorNF) }
        end
    end
    if st.list:IsVisible() then
        for i, e in pairs(st.rows) do
            if e.row:IsVisible() then
                snap.rows[i] = { row = e.row, name = e.text:GetText():ToString(), cursor = cursorOn(e.row.ItemCursor) }
                snap.listOpen = true
            end
        end
    end
    return snap
end

-- ---- mode lent (repli) : parcourt tous les textes et images du jeu, une fois chacun ----
local function slowSnapshot(root)
    local snap = { top = {}, rows = {}, listOpen = false }
    for _, text in ipairs(FindAllOf("GopTextBlock") or {}) do
        pcall(function()
            local full = text:GetFullName()
            local r, nn = full:match(TOPTEXT)
            if r then
                if text:GetOuter():GetOuter():IsVisible() then
                    snap.top[tonumber(nn) + 1] = { name = text:GetText():ToString(), cursor = false }
                end
                return
            end
            local r2, slot = full:match(ITEM .. "ItemText$")
            if r2 then
                local row = text:GetOuter():GetOuter()      -- la ligne (00 à 09)
                local list = row:GetOuter():GetOuter()      -- la liste
                local menu = list:GetOuter():GetOuter()     -- le menu des sorts
                if menu:IsVisible() and list:IsVisible() then
                    snap.rows[tonumber(slot)] = { row = row, name = text:GetText():ToString(), cursor = false }
                    snap.listOpen = true
                end
            end
        end)
    end
    for _, img in ipairs(FindAllOf("Image") or {}) do
        pcall(function()
            local full = img:GetFullName()
            local _, nn, child = full:match(TOP)
            if nn then
                local e = snap.top[tonumber(nn) + 1]
                if e and child:find("ursor", 1, true) and cursorOn(img) then e.cursor = true end
                return
            end
            local r, slot = full:match(ITEM .. "ItemCursor$")
            local e = r and snap.rows[tonumber(slot)]
            if e and cursorOn(img) then e.cursor = true end
        end)
    end
    return snap
end

-- Fenêtre de description (repli : une recherche espacée, résultat mémorisé)
local function findDescriptionSlow()
    if descSlow and validObj(descSlow) then return descSlow end
    descSlow = nil
    if ticks - descSearchAt < 16 then return nil end
    descSearchAt = ticks
    for _, w in ipairs(FindAllOf("NicolaRichTextBlock") or {}) do
        local ok, full = pcall(function() return w:GetFullName() end)
        if ok and full:match(DESC) then descSlow = w; break end
    end
    return descSlow
end

local lastSnap, lastDesc   -- dernier état de l'interface ; dernière fenêtre de description connue

-- État de l'interface, ou nil si le menu des sorts n'est pas ouvert
local function snapshot()
    local root = menuRoot()
    if not root then return nil end
    if mode == "fast" then
        local ok, snap = pcall(fastSnapshot, root)
        if ok then
            fastEver, fastFails = true, 0
            if not fastLogged then fastLogged = true; log("Mode rapide actif (propriétés directes des widgets).") end
            snap.desc = snap.desc or findDescriptionSlow()
            return snap
        end
        fastState, rootCache = nil, nil
        fastFails = fastFails + 1
        if not fastEver and fastFails >= 2 then
            mode = "slow"
            log("Mode rapide indisponible (" .. tostring(snap) .. ") : repli sur la recherche complète, plus lent.")
        end
        if mode == "fast" then return nil end
    end
    local snap = slowSnapshot(root)
    snap.desc = findDescriptionSlow()
    return snap
end

-- ===== personnage dont le menu est ouvert =====

local currentSlot, currentName   -- currentName = nom utilisable comme section (unique, sans crochets), sinon nil
local ambiguousShown = false

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local function usableName(top, slot)
    local e = top[slot]
    if not (e and e.name) then return nil end
    local n = trim(e.name)
    if n == "" or n:match("^%d+$") or n:find("[%[%]\r\n]") or n:sub(1, 1) == "#" then return nil end
    for k, other in pairs(top) do
        if k ~= slot and other.name and trim(other.name) == n then return nil end   -- homonyme : on garde la position
    end
    return n
end

-- Un seul curseur visible dans la liste du haut = personnage sûr. Plusieurs = ambigu : on refuse de deviner.
-- Aucun = on garde le dernier personnage vu tant que le menu reste ouvert.
local function detectSlot(snap)
    local seen, count = {}, 0
    for slot, e in pairs(snap.top) do
        if e.cursor then seen[slot] = true; count = count + 1 end
    end
    if count == 1 then
        local slot = next(seen)
        ambiguousShown = false
        local name = usableName(snap.top, slot)
        if slot ~= currentSlot or name ~= currentName then
            currentSlot, currentName = slot, name
            log("Personnage détecté : " .. slot .. " (" .. tostring(snap.top[slot].name) .. ")" .. (name and "" or " — section par position"))
        end
    elseif count > 1 then
        if not ambiguousShown then
            ambiguousShown = true
            log("Détection ambiguë (" .. count .. " curseurs visibles) : personnage inconnu, rien ne sera écrit. Envoie dq3_mod.log.")
        end
        currentSlot, currentName = nil, nil
    end
end

-- ===== ligne d'aide dans la fenêtre de description =====
local function styleOf(line, default)
    if not line then return default end
    local t = line:match("^%s*([%w_%-]+)%s*$")
    if not t then return default end
    return t ~= "-" and t or nil
end

local function readHint()
    local lines = {}
    for _, l in ipairs(cachedLines(HINT_FILE, 30)) do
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

local listActive, hintLogged, hintDisabled = false, false, false
local menuOpenState, hintApplied = false, false
local appliedMarkups = {}   -- toutes les variantes déjà écrites : on sait les retirer même si dq3_hint.txt change

-- Ajoute la ligne d'aide quand la liste des sorts a le focus (en alternant les deux styles), la retire sinon.
local function updateHint()
    if hintDisabled then return end
    if not menuOpenState and not hintApplied then return end   -- rien à faire hors du menu
    if not FText then
        hintDisabled = true
        log("FText indisponible : la ligne d'aide est désactivée.")
        return
    end
    local w = lastDesc
    if not (w and validObj(w)) then return end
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

-- ===== affichage (sorts bloqués pâles) et touche Y =====
local painted, errorShown = {}, false

local function paint()
    local snap = snapshot()
    menuOpenState = snap ~= nil
    lastSnap = snap
    if snap and snap.desc then lastDesc = snap.desc end
    if not snap then
        currentSlot, currentName, listActive = nil, nil, false
        updateHint()
        return
    end
    detectSlot(snap)
    local blocked, names = blockedFor(currentSlot, currentName), readNames()
    listActive = false
    for _, e in pairs(snap.rows) do
        if e.cursor then listActive = true end
    end
    for slot, item in pairs(snap.rows) do
        local key = generation .. "/" .. slot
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
    local snap = snapshot()
    if not snap then return end
    for _, item in pairs(snap.rows) do
        if item.cursor then
            local ids = readNames()[item.name]
            if ids then toggle(currentSlot, currentName or currentSlot, ids, item.name)
            else log("Nom inconnu dans " .. NAMES_FILE .. " : " .. item.name) end
            return
        end
    end
end

-- Diagnostic manuel (F9) : lent, il parcourt tous les widgets du menu
local function dumpMenu(why)
    log("===== DIAGNOSTIC (" .. why .. ") mode " .. mode .. ", personnage : " .. tostring(currentSlot) .. " =====")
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
