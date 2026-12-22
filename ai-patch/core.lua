-- DQ3Blacklist : noyau commun (inséré tel quel dans les deux méthodes de patch)
-- Format de dq3_blacklist.txt :
--   lignes avant tout [N] : valables pour tous les personnages
--   [N] (N = 1 à 4, position dans le groupe) : valables pour ce personnage seulement
--   [Nom] (nom du personnage, tel qu'affiché dans le menu) : valables pour ce personnage, où qu'il soit dans le groupe
local DQ3BL_LIST_FILE = "dq3_blacklist.txt"
local DQ3BL_ACTIONS_FILE = "dq3_actions.txt"
local DQ3BL_PROBE_FILE = "dq3_probe.txt"
local DQ3BL_PLAYER_BASE = 20
local dq3blSeen = {}

local function dq3bl_read()
  local ok, res = pcall(function()
    local f = io.open(DQ3BL_LIST_FILE, "r")
    if not f then
      return nil
    end
    local all, slots, names, cur = {}, {}, {}, nil
    for line in f:lines() do
      line = line:gsub("\r$", "")
      local head = line:match("^%s*%[(.-)%]")
      if head then
        head = head:gsub("^%s+", ""):gsub("%s+$", "")
        local num = head:match("^%d+$") and tonumber(head)
        if num then
          slots[num] = slots[num] or {}
          cur = slots[num]
        else
          names[head] = names[head] or {}
          cur = names[head]
        end
      else
        local id = line:match("^%s*([A-Z0-9_]+)")
        if id then
          (cur or all)[id] = true
        end
      end
    end
    f:close()
    return { all = all, slots = slots, names = names }
  end)
  if ok and res then
    return res
  end
  return { all = {}, slots = {}, names = {} }
end

-- Nom du personnage (celui du menu) à partir de son emplacement de combat ; nil si indisponible
local function dq3bl_nameOf(iChar)
  local ok, name = pcall(function()
    return GetPartyMemberName(iChar - DQ3BL_PLAYER_BASE + 1, UNIT_NAME_NAME)
  end)
  if ok and type(name) == "string" and name ~= "" then
    return name
  end
  return nil
end

local function dq3bl_isBlocked(list, iChar, id, name)
  if list.all[id] then
    return true
  end
  local s = list.slots[iChar - DQ3BL_PLAYER_BASE + 1]
  if s ~= nil and s[id] == true then
    return true
  end
  local n = name and list.names[name]
  return n ~= nil and n[id] == true
end

local function dq3bl_describe(v)
  if type(v) ~= "table" then
    return tostring(v)
  end
  local out = {}
  for k, x in pairs(v) do
    out[#out + 1] = tostring(k) .. "=" .. tostring(x)
  end
  table.sort(out)
  return "{" .. table.concat(out, ", ") .. "}"
end

local function dq3bl_record(iChar, ids, blocked, name)
  pcall(function()
    local probe = false
    local pf = io.open(DQ3BL_PROBE_FILE, "r")
    if pf then
      pf:close()
      probe = true
    end
    local lines = { "[personnage " .. iChar .. "]" .. (name and ("  # nom : " .. name) or "") }
    for _, id in ipairs(ids) do
      lines[#lines + 1] = id
    end
    if probe then
      for _, id in ipairs(blocked or {}) do
        lines[#lines + 1] = "# bloqué " .. id
      end
      for k = 0, 5 do
        pcall(function()
          lines[#lines + 1] = "# groupe " .. k .. " : nom=" .. tostring(GetPartyMemberName(k, UNIT_NAME_NAME))
            .. " metier=" .. tostring(GetPartyMemberJob(k)) .. " genre=" .. tostring(GetPartyMemberGender(k))
        end)
      end
      pcall(function()
        lines[#lines + 1] = "# unit " .. dq3bl_describe(GetBattleUnitParam(iChar))
      end)
      pcall(function()
        lines[#lines + 1] = "# party " .. dq3bl_describe(GetPartyInfo(iChar - DQ3BL_PLAYER_BASE))
      end)
    end
    dq3blSeen[iChar] = table.concat(lines, "\n")
    local f = io.open(DQ3BL_ACTIONS_FILE, "w")
    if not f then
      return
    end
    for c = 0, 23 do
      if dq3blSeen[c] then
        f:write(dq3blSeen[c] .. "\n")
      end
    end
    f:close()
  end)
end
