-- Weapon wheel by kind, up to 4 layers.
-- Hold and select keys come from keys.txt. See README.md in the mod folder.
-- A chosen weapon replaces the one in the active slot, so it is drawn immediately.
-- Inventory LMB on a weapon opens Equip / Close / layer buttons.
-- Passive magic recharge is left to the game: only the three equipped weapons charge.

local MOD = "[TypeWheel]"

local function log(message)
    print(MOD .. " " .. tostring(message) .. "\n")
end

local function valid(object)
    if object == nil then
        return false
    end
    local ok, result = pcall(function()
        return object:IsValid()
    end)
    return ok and result == true
end

local function objectOf(wrapper)
    if wrapper == nil then
        return nil
    end
    local ok, inner = pcall(function()
        return wrapper:get()
    end)
    if ok and valid(inner) then
        return inner
    end
    if valid(wrapper) then
        return wrapper
    end
    return nil
end

local libs = {}
local function lib(path)
    local cached = libs[path]
    if valid(cached) then
        return cached
    end
    local found = StaticFindObject(path)
    if valid(found) then
        libs[path] = found
        return found
    end
    return nil
end

local function construct(outer, classPath)
    local class = lib(classPath)
    if class == nil or not valid(outer) then
        return nil
    end
    local widget = StaticConstructObject(class, outer)
    if valid(widget) then
        return widget
    end
    return nil
end

local SECTORS = {
    { id = "sword", label = "Мечи" },
    { id = "rapier", label = "Рапиры" },
    { id = "gun", label = "Пушки" },
    { id = "hammer", label = "Молоты" },
    { id = "spear", label = "Копья" },
    { id = "axe", label = "Топоры" },
    { id = "dagger", label = "Кинжалы" },
    { id = "fist", label = "Кулаки" },
    { id = "staff", label = "Жезлы" },
    { id = "scythe", label = "Косы" },
    { id = "torch", label = "Факелы" },
    { id = "other", label = "Прочее" },
}

local KIND_RULES = {
    { id = "rapier", words = { "rapier", "piercer", "рапир" } },
    { id = "sword", words = { "vampireknife", "scimitar", "скимитар", "sword", "blade", "zwei", "zerkhander", "меч", "клинок" } },
    { id = "gun", words = { "rifle", "shotgun", "sniper", "launcher", "crossbow", "blaster", "svt", "gun", "винтов", "дробов", "арбалет", "бластер", "ружь", "пушк" } },
    { id = "spear", words = { "spear", "lance", "trident", "halberd", "копь", "трезуб", "алебард" } },
    { id = "hammer", words = { "hammer", "morningstar", "flail", "mace", "club", "молот", "булав", "дубин", "палиц" } },
    { id = "axe", words = { "axe", "топор", "секир" } },
    { id = "scythe", words = { "scythe", "коса" } },
    { id = "dagger", words = { "dagger", "кинжал" } },
    { id = "fist", words = { "cestus", "claw", "katar", "golem", "цестус", "кулак", "когот" } },
    { id = "staff", words = { "rod", "staff", "жезл", "посох" } },
    { id = "torch", words = { "torch", "lamp", "факел" } },
}

local SECTOR_LABEL = {}
for _, sector in ipairs(SECTORS) do
    SECTOR_LABEL[sector.id] = sector.label
end

local SLOW = 0.1

local assignments = {}
local hotkeys = {}
local itemMeta = {}
local knownItems = {}
local savedTypes = {}
local typeCache = {}
local panelHiddenFor = nil
local inventoryField = nil
local fontSource = nil
local lastMenu = nil
local press = nil
local listClickAt = 0
local panel = nil
local panelRequest = nil
local allowVanillaEquip = false
local wheel = nil
local wheelLayer = 1
local savedDilation = 1
local slowed = false
local pendingSelect = nil
local statusText = ""
local loggedEquipSlot = false
local loggedAlt = false
local loggedInput = false
local loggedViewport = false
local nextWeaponKey = "Two"
local viewScale = 1
local gameButton = nil
local uiState = {
    wheel = "CapsLock",
    select = { "SpaceBar", "MiddleMouseButton" },
    selectWas = false,
    layers = 4,
    hint = true,
    layersBad = false,
}

local function tr(id)
    if uiState.localeForce or uiState.pack == nil or uiState.base == nil then
        uiState.localeForce = false
        if uiState.base == nil then
            uiState.base = {
                sword = "Мечи",
                rapier = "Рапиры",
                gun = "Пушки",
                hammer = "Молоты",
                spear = "Копья",
                axe = "Топоры",
                dagger = "Кинжалы",
                fist = "Кулаки",
                staff = "Жезлы",
                scythe = "Косы",
                torch = "Факелы",
                other = "Прочее",
                off_wheel = "Не на колесе",
                equip = "Экипировать",
                clear = "Очистить слой",
                remove = "Убрать",
                close = "Закрыть",
                reset = "Полный сброс",
                empty = "пусто",
                in_hand = "  · в руках",
                layer = "Слой",
                space = "Пробел",
                hint = "%s — в руки · цифра — слот",
                layer_empty = "На этом слое пусто",
                layer_pending = "Слой назначен. Откройте инвентарь и снова удерживайте %s",
                equip_failed = "Не удалось экипировать",
                layers_bad = "укажите количество слоев от 1 до 4",
            }
        end
        local culture = nil
        if uiState.i18n == nil then
            local found = StaticFindObject("/Script/Engine.Default__KismetInternationalizationLibrary")
            if found == nil then
                found = StaticFindObject("/Script/Engine.KismetInternationalizationLibrary")
            end
            uiState.i18n = found or false
        end
        if uiState.i18n ~= false and valid(uiState.i18n) then
            pcall(function()
                local value = uiState.i18n:GetCurrentCulture()
                if type(value) == "string" then
                    culture = value
                elseif value ~= nil and value.ToString ~= nil then
                    culture = value:ToString()
                end
            end)
        end
        if type(culture) == "string" then
            culture = culture:match("^%s*(.-)%s*$")
        end
        if culture == "" or culture == "None" then
            culture = nil
        end
        if culture == nil then
            local base = os.getenv("LOCALAPPDATA")
            if type(base) == "string" and base ~= "" then
                local handle = io.open(base .. "\\QueensDomain\\Saved\\Config\\WindowsNoEditor\\GameUserSettings.ini", "r")
                if handle ~= nil then
                    for line in handle:lines() do
                        local value = line:match("^%s*Culture%s*=%s*(%S+)%s*$")
                        if value ~= nil then
                            culture = value
                        end
                    end
                    handle:close()
                end
            end
        end
        local packs = {}
        local function readLocale(path)
            local handle = io.open(path, "r")
            if handle == nil then
                return false
            end
            local section = nil
            local first = true
            for line in handle:lines() do
                if first then
                    first = false
                    if line:sub(1, 3) == "\239\187\191" then
                        line = line:sub(4)
                    end
                end
                local trimmed = line:match("^%s*(.-)%s*$")
                if trimmed ~= nil and trimmed ~= "" and trimmed:sub(1, 1) ~= "#" then
                    local header = trimmed:match("^%[(.+)%]$")
                    if header ~= nil then
                        section = header
                        if packs[section] == nil then
                            packs[section] = {}
                        end
                    elseif section ~= nil then
                        local key, value = trimmed:match("^([%w_%-]+)%s*=%s*(.*)$")
                        if key ~= nil then
                            packs[section][key] = value
                        end
                    end
                end
            end
            handle:close()
            return true
        end
        local source = nil
        pcall(function()
            local info = debug.getinfo(1, "S")
            source = info.source
        end)
        local opened = false
        if type(source) == "string" then
            if source:sub(1, 1) == "@" then
                source = source:sub(2)
            end
            local root = source:match("^(.*[\\/])Scripts[\\/][^\\/]+$")
            if root ~= nil then
                opened = readLocale(root .. "locale.txt")
            end
        end
        if not opened then
            opened = readLocale("Mods\\TypeWeaponWheel\\locale.txt") or readLocale("Mods/TypeWeaponWheel/locale.txt")
        end
        local cursor = culture
        local chosen = nil
        local guard = 0
        while type(cursor) == "string" and cursor ~= "" and guard < 6 do
            guard = guard + 1
            if packs[cursor] ~= nil then
                chosen = packs[cursor]
                break
            end
            cursor = cursor:match("^(.*)%-[^%-]+$")
        end
        if chosen == nil then
            chosen = packs.ru
            culture = culture or "ru"
        end
        local pack = {}
        for key, value in pairs(uiState.base) do
            pack[key] = value
        end
        if chosen ~= nil then
            for key, value in pairs(chosen) do
                if type(value) == "string" and value ~= "" then
                    pack[key] = value
                end
            end
        end
        uiState.pack = pack
        uiState.culture = culture or "ru"
        for _, sector in ipairs(SECTORS) do
            local label = pack[sector.id] or sector.label
            sector.label = label
            SECTOR_LABEL[sector.id] = label
        end
        if uiState.loggedCulture ~= uiState.culture then
            uiState.loggedCulture = uiState.culture
            log("locale " .. tostring(uiState.culture))
        end
    end
    local value = uiState.pack[id]
    if type(value) ~= "string" or value == "" then
        value = uiState.base[id]
    end
    if type(value) ~= "string" then
        return tostring(id)
    end
    return value
end

local function px(value)
    return math.floor(value * viewScale + 0.5)
end

local function layersPath()
    if type(uiState.dataRoot) ~= "string" then
        local source = nil
        pcall(function()
            local info = debug.getinfo(1, "S")
            source = info.source
        end)
        local root = nil
        if type(source) == "string" then
            if source:sub(1, 1) == "@" then
                source = source:sub(2)
            end
            root = source:match("^(.*[\\/])Scripts[\\/][^\\/]+$")
        end
        if root == nil then
            root = "Mods\\TypeWeaponWheel\\"
        end
        uiState.dataRoot = root
    end
    return uiState.dataRoot .. "layers.txt"
end

local saveQueue = {}

local function enqueueSave(path, content)
    saveQueue[#saveQueue + 1] = { path = path, content = content }
end

local function flushSave(job)
    local file = io.open(job.path, "w")
    if file == nil then
        if uiState.saveFailed ~= job.path then
            uiState.saveFailed = job.path
            log("could not write " .. tostring(job.path))
        end
        return
    end
    file:write(job.content)
    file:close()
end

local function readSaved(name)
    local path = layersPath()
    if path == nil then
        return nil
    end
    path = path:gsub("layers%.txt$", name)
    local file = io.open(path, "r")
    local legacy = false
    if file == nil then
        local base = os.getenv("LOCALAPPDATA")
        if type(base) == "string" and base ~= "" then
            file = io.open(base .. "\\QueensDomain\\Saved\\TypeWeaponWheel\\" .. name, "r")
            legacy = file ~= nil
        end
    end
    if file == nil then
        return nil
    end
    local content = file:read("*a")
    file:close()
    if type(content) ~= "string" then
        content = ""
    end
    if legacy then
        enqueueSave(path, content)
    end
    return content
end

local function pumpSaves()
    local job = table.remove(saveQueue, 1)
    if job == nil then
        return
    end
    pcall(flushSave, job)
end

local function loadConfig()
    local function scriptKeysPath()
        local source = nil
        pcall(function()
            local info = debug.getinfo(1, "S")
            source = info.source
        end)
        if type(source) ~= "string" then
            return nil
        end
        if source:sub(1, 1) == "@" then
            source = source:sub(2)
        end
        local root = source:match("^(.*[\\/])Scripts[\\/][^\\/]+$")
        if root == nil then
            return nil
        end
        return root .. "keys.txt"
    end
    local savedKeys = nil
    local savedRoot = layersPath()
    if savedRoot ~= nil then
        savedKeys = savedRoot:gsub("layers.txt", "keys.txt")
    end
    local keysFile, file = nil, nil
    local candidates = {
        "Mods\\TypeWeaponWheel\\keys.txt",
        "Mods/TypeWeaponWheel/keys.txt",
        scriptKeysPath(),
        savedKeys,
    }
    for _, candidate in ipairs(candidates) do
        if type(candidate) == "string" then
            local handle = io.open(candidate, "r")
            if handle ~= nil then
                keysFile = candidate
                file = handle
                break
            end
        end
    end
    if file == nil then
        log("keys.txt not found, defaults " .. uiState.wheel .. " / " .. table.concat(uiState.select, " "))
    else
        local select = {}
        for line in file:lines() do
            local trimmed = line:match("^%s*(.-)%s*$")
            if trimmed ~= nil and trimmed ~= "" and trimmed:sub(1, 1) ~= "#" then
                local keyName, keyValue = trimmed:match("^([%w_]+)%s*=%s*(%S+)%s*$")
                if keyName == "wheel" and keyValue ~= nil then
                    uiState.wheel = keyValue
                elseif keyName == "select" and keyValue ~= nil then
                    select[#select + 1] = keyValue
                elseif keyName == "layers" and keyValue ~= nil then
                    local number = tonumber(keyValue)
                    if number ~= nil and number >= 1 and number <= 4 and number == math.floor(number) then
                        uiState.layers = number
                        uiState.layersBad = false
                    else
                        uiState.layersBad = true
                    end
                elseif keyName == "hint" and keyValue ~= nil then
                    local hint = string.lower(keyValue)
                    if hint == "0" or hint == "off" or hint == "false" or hint == "no" then
                        uiState.hint = false
                    elseif hint == "1" or hint == "on" or hint == "true" or hint == "yes" then
                        uiState.hint = true
                    end
                end
            end
        end
        file:close()
        if #select > 0 then
            uiState.select = select
        end
        log("keys file " .. tostring(keysFile))
    end
    log("keys " .. uiState.wheel .. " / " .. table.concat(uiState.select, " ") .. " / layers " .. tostring(uiState.layers) .. " / hint " .. (uiState.hint and "1" or "0"))
    if uiState.layersBad then
        log("layers value must be an integer from 1 to 4")
    end
end

local savesOnAsyncThread = false
if LoopAsync ~= nil then
    LoopAsync(200, pumpSaves)
    savesOnAsyncThread = true
end

local function loadAssignments()
    local content = readSaved("layers.txt")
    if content == nil then
        return
    end
    for line in content:gmatch("[^\r\n]+") do
        local layer, key, className, fname = line:match("^(%d)\t([^\t]+)\t([^\t]*)\t([^\t]*)$")
        if layer == nil then
            layer, key = line:match("^(%d)\t([^\t]+)$")
        end
        layer = tonumber(layer)
        if layer and key and layer >= 1 and layer <= 4 then
            assignments[key] = layer
            if className ~= nil and className ~= "" then
                itemMeta[key] = { class = className, fname = fname }
            end
        end
    end
end

local function saveAssignments()
    local path = layersPath()
    if path == nil then
        return
    end
    local lines = {}
    for key, layer in pairs(assignments) do
        if layer >= 1 and layer <= 4 then
            local meta = itemMeta[key] or {}
            lines[#lines + 1] = table.concat({
                tostring(layer),
                key,
                meta.class or "",
                meta.fname or "",
            }, "\t")
        end
    end
    enqueueSave(path, table.concat(lines, "\n") .. "\n")
end

local function hotkeyPath()
    local path = layersPath()
    if path == nil then
        return nil
    end
    return path:gsub("layers%.txt$", "hotkeys.txt")
end

-- Gamepad buttons that act like digits while the wheel is open. Start/Back open game menus,
-- R3/L3 drive the selection and the D-pad switches layers, so they are not here.
-- Icons follow the game's ButtonIconStyle (Xbox / PlayStation / Switch) from IconStylePref.
local PAD_HOTKEYS = {
    { id = "A", key = "Gamepad_FaceButton_Bottom" },
    { id = "B", key = "Gamepad_FaceButton_Right" },
    { id = "X", key = "Gamepad_FaceButton_Left" },
    { id = "Y", key = "Gamepad_FaceButton_Top" },
    { id = "LB", key = "Gamepad_LeftShoulder" },
    { id = "RB", key = "Gamepad_RightShoulder" },
    { id = "LT", key = "Gamepad_LeftTrigger" },
    { id = "RT", key = "Gamepad_RightTrigger" },
}

local PAD_STYLE_ICONS = {
    xbox = {
        A = "GamepadA", B = "GamepadB", X = "GamepadX", Y = "GamepadY",
        LB = "LB", RB = "RB", LT = "LT", RT = "RT",
    },
    ps = {
        A = "GamepadCross", B = "GamepadCircle", X = "GamepadSquare", Y = "GamepadTriangle",
        LB = "L1", RB = "R1", LT = "L2", RT = "R2",
    },
    -- Switch face labels are swapped vs Xbox for the same physical positions.
    switch = {
        A = "GamepadB", B = "GamepadA", X = "GamepadY", Y = "GamepadX",
        LB = "L", RB = "R", LT = "ZL", RT = "ZR",
    },
}

local function padStyleName()
    local pref = nil
    pcall(function()
        local save = FindFirstOf("FS_SystemSave_C")
        if valid(save) then
            pref = save.IconStylePref
        end
    end)
    local text = nil
    local raw = tostring(pref)
    if type(pref) == "number" then
        -- From live logs: 0 Xbox, 1 PlayStation, 2 Switch.
        text = ({ [0] = "Xbox", [1] = "Playstation", [2] = "Switch", [3] = "Switch" })[pref]
    elseif type(pref) == "string" then
        text = pref
    else
        pcall(function()
            if pref ~= nil and pref.ToString ~= nil then
                text = pref:ToString()
            elseif pref ~= nil and pref.GetFName ~= nil then
                text = pref:GetFName():ToString()
            end
        end)
    end
    local style = "xbox"
    if type(text) == "string" then
        local lower = text:lower()
        if lower:find("play", 1, true) or lower:find("ps", 1, true) or lower == "1" then
            style = "ps"
        elseif lower:find("switch", 1, true) or lower:find("nintendo", 1, true) or lower == "2" or lower == "3" then
            style = "switch"
        elseif lower:find("xbox", 1, true) or lower == "0" then
            style = "xbox"
        end
    end
    if uiState.padStyleLogged ~= style then
        uiState.padStyleLogged = style
        log("pad style " .. style .. " raw " .. raw .. " text " .. tostring(text))
    end
    return style
end

-- Physical face-button icons (ids A/B/X/Y = bottom/right/left/top, Xbox names).
local function padIconFor(id)
    local map = PAD_STYLE_ICONS[padStyleName()] or PAD_STYLE_ICONS.xbox
    return map[id] or id
end

-- Confirm / cancel icons for hints (Nintendo labels match Xbox letters, not positions).
local function padActionIcon(action)
    local style = padStyleName()
    if action == "confirm" then
        if style == "ps" then
            return "GamepadCross"
        end
        return "GamepadA"
    end
    if style == "ps" then
        return "GamepadCircle"
    end
    return "GamepadB"
end

local function padConfirmKey()
    -- Switch A is Right; Xbox A / PlayStation Cross are Bottom.
    if padStyleName() == "switch" then
        return "Gamepad_FaceButton_Right"
    end
    return "Gamepad_FaceButton_Bottom"
end

local function padHotkeyIcon(pad)
    if pad == nil then
        return nil
    end
    return padIconFor(pad.id)
end

local function loadHotkeys()
    local content = readSaved("hotkeys.txt")
    if content == nil then
        return
    end
    for line in content:gmatch("[^\r\n]+") do
        local digit, key, className, fname = line:match("^(%w+)\t([^\t]+)\t([^\t]*)\t([^\t]*)$")
        if digit == nil then
            digit, key = line:match("^(%w+)\t([^\t]+)$")
        end
        if digit ~= nil and key ~= nil then
            hotkeys[digit] = key
            if className ~= nil and className ~= "" then
                itemMeta[key] = { class = className, fname = fname }
            end
        end
    end
end

local function saveHotkeys()
    local path = hotkeyPath()
    if path == nil then
        return
    end
    local lines = {}
    local ids = {}
    for digit = 0, 9 do
        ids[#ids + 1] = tostring(digit)
    end
    for _, pad in ipairs(PAD_HOTKEYS) do
        ids[#ids + 1] = pad.id
    end
    for _, id in ipairs(ids) do
        local key = hotkeys[id]
        if key ~= nil then
            local meta = itemMeta[key] or {}
            lines[#lines + 1] = table.concat({
                id,
                key,
                meta.class or "",
                meta.fname or "",
            }, "\t")
        end
    end
    enqueueSave(path, table.concat(lines, "\n") .. "\n")
end

local function displayName(item)
    if not valid(item) then
        return "?"
    end
    local ok, name = pcall(function()
        local text = item.Name
        if text ~= nil and text.ToString ~= nil then
            return text:ToString()
        end
        return tostring(text)
    end)
    if ok and type(name) == "string" and name ~= "" then
        return name
    end
    local okName, fname = pcall(function()
        return item:GetFName():ToString()
    end)
    if okName and type(fname) == "string" then
        return fname
    end
    return "?"
end

-- Asset path, so bindings survive a game language change. Older files keyed by the
-- localized name are moved over in rememberItem.
local function itemKey(item)
    if not valid(item) then
        return "?"
    end
    local ok, full = pcall(function()
        return item:GetFullName()
    end)
    if ok and type(full) == "string" then
        local path = full:match("^%S+ (.+)$")
        if path ~= nil and path ~= "" then
            return path
        end
    end
    return displayName(item)
end

local isWeapon

local function rememberItem(item)
    if not isWeapon(item) then
        return
    end
    local key = itemKey(item)
    knownItems[key] = item
    local legacy = displayName(item)
    if legacy ~= key then
        if assignments[legacy] ~= nil then
            if assignments[key] == nil then
                assignments[key] = assignments[legacy]
            end
            assignments[legacy] = nil
            saveAssignments()
            log("layer key moved " .. legacy)
        end
        local movedDigit = false
        for id, bound in pairs(hotkeys) do
            if bound == legacy then
                hotkeys[id] = key
                movedDigit = true
            end
        end
        if movedDigit then
            saveHotkeys()
            log("hotkey key moved " .. legacy)
        end
    end
    local className, fname = nil, nil
    pcall(function()
        className = item:GetClass():GetName()
    end)
    pcall(function()
        fname = item:GetFName():ToString()
    end)
    local meta = itemMeta[key]
    if className ~= nil and (meta == nil or meta.class ~= className) then
        itemMeta[key] = { class = className, fname = fname }
        if assignments[key] ~= nil then
            saveAssignments()
        end
    end
end

local function rememberMenu(menu)
    if not valid(menu) then
        return
    end
    pcall(function()
        menu.InventoryEntries:ForEach(function(_, element)
            local row = element:get()
            if valid(row) then
                rememberItem(row.Item)
            end
        end)
    end)
end

local function resolveAssigned()
    local menus = FindAllOf("GameMenu_C")
    if type(menus) == "table" then
        for _, menu in ipairs(menus) do
            rememberMenu(menu)
        end
    end
    local pending = {}
    for key, _ in pairs(assignments) do
        pending[key] = true
    end
    for _, key in pairs(hotkeys) do
        pending[key] = true
    end
    for key, _ in pairs(pending) do
        if not valid(knownItems[key]) then
            local meta = itemMeta[key]
            if meta ~= nil and meta.class ~= nil and meta.class ~= "" then
                local list = FindAllOf(meta.class)
                if type(list) == "table" then
                    for _, object in ipairs(list) do
                        if valid(object) and itemKey(object) == key and isWeapon(object) then
                            knownItems[key] = object
                            break
                        end
                    end
                end
            end
        end
    end
end

local function hotkeyDigit(item)
    local key = itemKey(item)
    for digit = 0, 9 do
        local id = tostring(digit)
        if hotkeys[id] == key then
            return id
        end
    end
    return nil
end

local function padHotkey(item)
    local key = itemKey(item)
    for _, pad in ipairs(PAD_HOTKEYS) do
        if hotkeys[pad.id] == key then
            return pad
        end
    end
    return nil
end

-- Keyboard digits and gamepad buttons are separate: an item keeps one of each.
local function assignHotkey(digit, item)
    local key = itemKey(item)
    local isDigit = digit:match("^%d$") ~= nil
    for id, name in pairs(hotkeys) do
        if name == key and id ~= digit and (id:match("^%d$") ~= nil) == isDigit then
            hotkeys[id] = nil
        end
    end
    hotkeys[digit] = key
    rememberItem(item)
    saveHotkeys()
    log("hotkey " .. digit .. " " .. displayName(item))
end

local function itemForHotkey(digit)
    local key = hotkeys[digit]
    if key == nil then
        return nil
    end
    resolveAssigned()
    local item = knownItems[key]
    if valid(item) then
        return item
    end
    return nil
end


isWeapon = function(item)
    if not valid(item) then
        return false
    end
    local equippable = false
    pcall(function()
        equippable = item.Equippable == true
    end)
    if not equippable then
        return false
    end
    local ok, slot = pcall(function()
        return item.EquipSlot
    end)
    if ok and slot == 3 then
        return true
    end
    if ok and not loggedEquipSlot then
        loggedEquipSlot = true
        log("weapon EquipSlot value is " .. tostring(slot) .. ", expected 3")
    end
    return false
end


local function classText(item)
    local parts = {}
    local seen = {}
    local function useful(text)
        if type(text) ~= "string" or text == "" or text == "None" then
            return false
        end
        if text:find("/", 1, true) or text:find("_C", 1, true) or text:find("_Item", 1, true) or text:find("WeaponScript", 1, true) then
            return true
        end
        return #text <= 80 and text:find("%s") == nil
    end
    local function push(value)
        local chunks = {}
        if type(value) == "string" then
            chunks[1] = value
        elseif type(value) == "userdata" then
            pcall(function()
                if value.ToString ~= nil then
                    local text = value:ToString()
                    if type(text) == "string" then
                        chunks[#chunks + 1] = text
                    end
                end
            end)
            if valid(value) then
                pcall(function()
                    local text = value:GetFullName()
                    if type(text) == "string" then
                        chunks[#chunks + 1] = text
                    end
                end)
                pcall(function()
                    local text = value:GetPathName()
                    if type(text) == "string" then
                        chunks[#chunks + 1] = text
                    end
                end)
                pcall(function()
                    local text = value:GetFName():ToString()
                    if type(text) == "string" then
                        chunks[#chunks + 1] = text
                    end
                end)
                pcall(function()
                    local class = value:GetClass()
                    if valid(class) then
                        local text = class:GetFullName()
                        if type(text) == "string" then
                            chunks[#chunks + 1] = text
                        end
                        local name = class:GetFName():ToString()
                        if type(name) == "string" then
                            chunks[#chunks + 1] = name
                        end
                    end
                end)
            end
        end
        for _, text in ipairs(chunks) do
            if useful(text) and not seen[text] then
                seen[text] = true
                parts[#parts + 1] = text
            end
        end
    end
    pcall(function()
        push(item)
        push(item:GetFullName())
        push(item:GetPathName())
        push(item:GetFName())
    end)
    pcall(function()
        local class = item:GetClass()
        push(class)
        push(class:GetFullName())
        push(class:GetFName())
    end)
    pcall(function()
        local outer = item:GetOuter()
        push(outer)
    end)
    local fields = {
        "ItemData", "ItemClass", "WeaponClass", "WeaponScript", "Script",
        "Class", "Template", "Definition", "Data", "Weapon", "Item", "RowName", "ItemID",
    }
    for _, field in ipairs(fields) do
        pcall(function()
            push(item[field])
        end)
    end
    pcall(function()
        item:GetClass():ForEachProperty(function(prop)
            local name = prop:GetName()
            if type(name) == "string" and name ~= "Name" then
                local value = nil
                pcall(function()
                    value = item[name]
                end)
                if type(value) == "userdata" or type(value) == "string" then
                    push(value)
                end
            end
        end)
    end)
    return table.concat(parts, " ")
end

local function lowerText(text)
    local parts = {}
    local i = 1
    local n = #text
    while i <= n do
        local b = text:byte(i)
        if b == 0xD0 and i < n then
            local b2 = text:byte(i + 1)
            if b2 >= 0x90 and b2 <= 0x9F then
                parts[#parts + 1] = string.char(0xD0, b2 + 0x20)
            elseif b2 >= 0xA0 and b2 <= 0xAF then
                parts[#parts + 1] = string.char(0xD1, b2 - 0x20)
            else
                parts[#parts + 1] = text:sub(i, i + 1)
            end
            i = i + 2
        elseif b < 128 then
            parts[#parts + 1] = string.char(b):lower()
            i = i + 1
        else
            local len = 1
            if b >= 0xF0 then
                len = 4
            elseif b >= 0xE0 then
                len = 3
            elseif b >= 0xC0 then
                len = 2
            end
            parts[#parts + 1] = text:sub(i, math.min(n, i + len - 1))
            i = i + len
        end
    end
    return table.concat(parts)
end

local function matchKind(text)
    if text == nil or text == "" then
        return nil
    end
    local lower = lowerText(text)
    for _, rule in ipairs(KIND_RULES) do
        for _, word in ipairs(rule.words) do
            if lower:find(word, 1, true) then
                return rule.id
            end
        end
    end
    return nil
end

local function scriptText(item)
    local parts = {}
    pcall(function()
        local list = FindAllOf("WeaponSystem_C")
        if type(list) ~= "table" then
            return
        end
        for _, system in ipairs(list) do
            if valid(system) then
                local script = system:GetWeaponScriptFromWeaponItem(item)
                if valid(script) then
                    local class = script:GetClass()
                    local full = class:GetFullName()
                    if type(full) == "string" and full ~= "" then
                        parts[#parts + 1] = full
                    end
                    local name = class:GetFName():ToString()
                    if type(name) == "string" and name ~= "" then
                        parts[#parts + 1] = name
                    end
                end
            end
        end
    end)
    return table.concat(parts, " ")
end

local function weaponType(item)
    local key = itemKey(item)
    local cached = typeCache[key]
    if cached ~= nil then
        return cached
    end
    local source = classText(item)
    local result = matchKind(source)
    if result == nil then
        result = matchKind(scriptText(item))
    end
    if result == nil then
        result = matchKind(displayName(item))
    end
    if result == nil then
        result = "other"
        if source ~= "" then
            typeCache[key] = result
        end
        if not uiState.loggedKind then
            uiState.loggedKind = true
            log("kind miss " .. key .. " :: " .. source:sub(1, 240))
        end
    else
        typeCache[key] = result
    end
    return result
end

local function getSave(context)
    local statics = lib("/Script/Engine.Default__GameplayStatics")
    if statics == nil or not valid(context) then
        return nil
    end
    local ok, instance = pcall(function()
        return statics:GetGameInstance(context)
    end)
    if ok and valid(instance) and valid(instance.ActiveSaveSlot) then
        return instance.ActiveSaveSlot
    end
    return nil
end

local function takeWeapon(item, into)
    if isWeapon(item) then
        into[itemKey(item)] = item
    end
end

local function walkContainer(container, into)
    pcall(function()
        container:ForEach(function(key, value)
            pcall(function()
                takeWeapon(key:get(), into)
            end)
            pcall(function()
                takeWeapon(value:get(), into)
            end)
        end)
    end)
end

local function collectWeapons(context)
    local into = {}
    local save = getSave(context)
    if save == nil then
        return into
    end
    for _, name in ipairs({ "Inventory", "InventoryContents" }) do
        local ok, value = pcall(function()
            return save[name]
        end)
        if ok then
            walkContainer(value, into)
        end
    end
    if inventoryField ~= nil then
        local ok, value = pcall(function()
            return save[inventoryField]
        end)
        if ok then
            walkContainer(value, into)
        end
    else
        pcall(function()
            save:GetClass():ForEachProperty(function(prop)
                local name = prop:GetName()
                local ok, value = pcall(function()
                    return save[name]
                end)
                if ok and type(value) == "userdata" then
                    local before = 0
                    for _ in pairs(into) do
                        before = before + 1
                    end
                    walkContainer(value, into)
                    local after = 0
                    for _ in pairs(into) do
                        after = after + 1
                    end
                    if after > before and name ~= "EquippedItems" and name ~= "EquippedItemSlots" then
                        inventoryField = name
                        log("inventory field " .. name)
                    end
                end
            end)
        end)
    end
    pcall(function()
        save.EquippedItems:ForEach(function(key, _)
            takeWeapon(key:get(), into)
        end)
    end)
    return into
end

local function slotIdOf(context, item)
    local save = getSave(context)
    if save == nil or not valid(item) then
        return nil
    end
    local found = nil
    local address = item:GetAddress()
    pcall(function()
        save.EquippedItems:ForEach(function(key, value)
            local equipped = key:get()
            if valid(equipped) and equipped:GetAddress() == address then
                found = value:get()
                return true
            end
        end)
    end)
    return found
end

local function weaponSlotIndex(context, item)
    local slotId = slotIdOf(context, item)
    if slotId == nil then
        return nil
    end
    local mathLib = lib("/Game/Player/Assets/Blueprints/PlayerMathFunctions.Default__PlayerMathFunctions_C")
    if mathLib == nil then
        return nil
    end
    for index = 0, 2 do
        local ok, id = pcall(function()
            return mathLib:GetSlotIDFromSlotTypeAndIndex(3, index, context)
        end)
        if ok and id == slotId then
            return index
        end
    end
    return nil
end

local function readObjectProp(object, names)
    if not valid(object) then
        return nil
    end
    for _, name in ipairs(names) do
        local ok, value = pcall(function()
            return object[name]
        end)
        if ok and valid(value) then
            return value
        end
    end
    return nil
end

local function inHandItem(player)
    local names = { "CurrentInHandWeapon", "InHandWeapon", "CurrentWeapon", "CurrentWeaponRef" }
    local direct = readObjectProp(player, names)
    if isWeapon(direct) then
        return direct
    end
    local system = readObjectProp(player, { "WeaponSelection", "WeaponSystem" })
    local fromSystem = readObjectProp(system, names)
    if isWeapon(fromSystem) then
        return fromSystem
    end
    local ok, value = pcall(function()
        return player:GetInHandWeapon()
    end)
    if ok and isWeapon(value) then
        return value
    end
    return nil
end

local function rememberNextWeaponKey(controller)
    if not valid(controller) then
        return
    end
    pcall(function()
        controller.PlayerInput.ActionMappings:ForEach(function(_, element)
            local mapping = element:get()
            if mapping.ActionName:ToString() == "NextWeapon" then
                local key = mapping.Key.KeyName:ToString()
                if key ~= nil and key ~= "" and key ~= "None" then
                    nextWeaponKey = key
                end
            end
        end)
    end)
end


local function pressKey(controller, keyName)
    if not valid(controller) or keyName == nil then
        return false
    end
    local ok, err = pcall(function()
        local key = { KeyName = FName(keyName) }
        controller:InputKey(key, 0, 1.0, false)
        controller:InputKey(key, 1, 1.0, false)
    end)
    if not ok and not loggedInput then
        loggedInput = true
        log("InputKey failed: " .. tostring(err))
    end
    return ok
end

local function findMenu()
    local hidden = uiState.hiddenMenu
    local function skip(menu)
        if not valid(menu) then
            return true
        end
        if not valid(hidden) then
            return false
        end
        local left, right = nil, nil
        pcall(function()
            left = menu:GetAddress()
        end)
        pcall(function()
            right = hidden:GetAddress()
        end)
        return left ~= nil and left == right
    end
    if not skip(uiState.sessionMenu) then
        return uiState.sessionMenu
    end
    if type(uiState.menuPath) == "string" then
        local found = nil
        pcall(function()
            found = StaticFindObject(uiState.menuPath)
        end)
        if not skip(found) then
            uiState.sessionMenu = found
            return found
        end
    end
    if not skip(lastMenu) then
        return lastMenu
    end
    local list = FindAllOf("GameMenu_C")
    if type(list) ~= "table" then
        return nil
    end
    for _, menu in pairs(list) do
        if not skip(menu) and uiState.sessionAddress ~= nil then
            local address = nil
            pcall(function()
                address = menu:GetAddress()
            end)
            if address == uiState.sessionAddress then
                uiState.sessionMenu = menu
                return menu
            end
        end
    end
    return nil
end

local function firstWeaponSlot(menu)
    local index, slotType = 0, 3
    local slot = nil
    pcall(function()
        slot = menu.WeaponSlot_1
    end)
    if valid(slot) then
        pcall(function()
            if type(slot.SlotIndex) == "number" then
                index = slot.SlotIndex
            end
        end)
        pcall(function()
            if type(slot.SlotType) == "number" then
                slotType = slot.SlotType
            end
        end)
    end
    return index, slotType
end

local function equippedInSlot(menu, slotType, index)
    local mathLib = lib("/Game/Player/Assets/Blueprints/PlayerMathFunctions.Default__PlayerMathFunctions_C")
    local save = getSave(menu)
    if mathLib == nil or save == nil then
        return nil
    end
    local ok, slotId = pcall(function()
        return mathLib:GetSlotIDFromSlotTypeAndIndex(slotType, index, menu)
    end)
    if not ok or slotId == nil then
        return nil
    end
    local found = nil
    pcall(function()
        save.EquippedItemSlots:ForEach(function(key, value)
            if key:get() == slotId then
                found = value:get()
                return true
            end
        end)
    end)
    return found
end

local function hideEquipModal(menu)
    pcall(function()
        menu:CloseEquipItemMenu()
    end)
    pcall(function()
        local modal = menu.EquipModal
        if valid(modal) then
            modal:SetVisibility(1)
        end
    end)
end

local function callNamed(obj, name, arg)
    if not valid(obj) then
        return false
    end
    local ok, err = pcall(function()
        if arg == nil then
            obj[name](obj)
        else
            obj[name](obj, arg)
        end
    end)
    if not ok then
        log(name .. " failed " .. tostring(err))
    end
    return ok
end

local function weaponSystemOf(player)
    local direct = readObjectProp(player, { "WeaponSelection", "WeaponSystem" })
    if valid(direct) then
        return direct
    end
    local list = FindAllOf("WeaponSystem_C")
    if type(list) ~= "table" then
        return nil
    end
    local playerAddress = nil
    pcall(function()
        playerAddress = player:GetAddress()
    end)
    for _, system in ipairs(list) do
        if valid(system) then
            local owner = nil
            pcall(function()
                owner = system:GetOwner()
            end)
            if valid(owner) and playerAddress ~= nil and owner:GetAddress() == playerAddress then
                return system
            end
        end
    end
    return nil
end

local function numberProp(object, name)
    if not valid(object) then
        return nil
    end
    local ok, value = pcall(function()
        return object[name]
    end)
    local n = tonumber(value)
    if ok and n ~= nil then
        return n
    end
    return nil
end

local function activeWeaponIndex(player)
    local hand = inHandItem(player)
    local fromHand = weaponSlotIndex(player, hand)
    local system = weaponSystemOf(player)
    local current = numberProp(system, "SelectedWeaponSlot")
    if current == nil then
        current = numberProp(system, "CurrentIndex")
    end
    local index = fromHand
    if index == nil and current ~= nil and current >= 0 and current <= 2 then
        index = current
    end
    if index == nil or index < 0 or index > 2 then
        index = 0
    end
    return index, system, hand, current
end


local function tryPutInHand(player, controller, hud, item)
    local menu = findMenu()
    if not valid(menu) then
        log("no inventory menu for equip")
        return false
    end
    local _, slotType = firstWeaponSlot(menu)
    local index = activeWeaponIndex(player)
    local current = equippedInSlot(menu, slotType, index)
    if valid(current) and itemKey(current) == itemKey(item) then
        log("already in active slot " .. tostring(index) .. " " .. displayName(item))
        return true
    end
    local menuVisible = true
    pcall(function()
        menuVisible = menu:IsVisible() == true
    end)
    log("equip active slot " .. tostring(index) .. " " .. displayName(item))
    allowVanillaEquip = true
    local opened, openErr = pcall(function()
        menu:OpenEquipItemMenu(item)
    end)
    allowVanillaEquip = false
    if not opened then
        log("open equip failed " .. tostring(openErr))
    end
    pcall(function()
        menu.EquipType = slotType
    end)
    local ok, err = pcall(function()
        menu["ItemWe'reActioningOn"] = item
        menu:ToggleItemInSlot(index)
    end)
    hideEquipModal(menu)
    if not menuVisible then
        pcall(function()
            menu:SetVisibility(1)
        end)
    end
    if not ok then
        log("toggle failed " .. tostring(err))
        return false
    end
    local now = equippedInSlot(menu, slotType, index)
    local nowName = valid(now) and displayName(now) or "empty"
    log("active slot " .. tostring(index) .. " now " .. nowName)
    return true
end

local function beginSelect(player, controller, hud, item)
    if not valid(player) or not isWeapon(item) then
        return
    end
    pendingSelect = nil
    if tryPutInHand(player, controller, hud, item) then
        statusText = displayName(item)
        if wheel ~= nil then
            local index = activeWeaponIndex(player)
            wheel.slotHold = {
                index = index,
                name = displayName(item),
                untilClock = os.clock() + 2.5,
            }
            wheel.slotDirty = true
        end
        if uiState.padOpen == true then
            uiState.padOpen = nil
        end
    else
        statusText = tr("equip_failed")
    end
end

local function advanceSelect(player, controller)
    if pendingSelect == nil then
        return
    end
    local hand = inHandItem(player)
    if valid(hand) and itemKey(hand) == pendingSelect.key then
        pendingSelect = nil
        return
    end
    if not pendingSelect.armed then
        pendingSelect.armed = true
        return
    end
    local steps = pendingSelect.steps or 0
    if steps <= 0 or pendingSelect.tries >= steps then
        pendingSelect = nil
        return
    end
    if slotIdOf(player, pendingSelect.item) == nil then
        pendingSelect = nil
        return
    end
    rememberNextWeaponKey(controller)
    pressKey(controller, nextWeaponKey)
    pendingSelect.tries = pendingSelect.tries + 1
end

local function findFont(widget, depth)
    if depth > 6 or not valid(widget) then
        return
    end
    if gameButton == nil then
        local buttonClass = lib("/Script/UMG.Button")
        if buttonClass ~= nil then
            local ok, isButton = pcall(function()
                return widget:IsA(buttonClass)
            end)
            if ok and isButton then
                gameButton = widget
            end
        end
    end
    if fontSource == nil then
        local textClass = lib("/Script/UMG.TextBlock")
        if textClass ~= nil then
            local ok, isText = pcall(function()
                return widget:IsA(textClass)
            end)
            if ok and isText and widget.Font ~= nil then
                fontSource = widget
            end
        end
    end
    if gameButton ~= nil and fontSource ~= nil then
        return
    end
    local okCount, count = pcall(function()
        return widget:GetChildrenCount()
    end)
    if not okCount or type(count) ~= "number" then
        return
    end
    for index = 0, count - 1 do
        local okChild, child = pcall(function()
            return widget:GetChildAt(index)
        end)
        if okChild then
            findFont(child, depth + 1)
        end
        if gameButton ~= nil and fontSource ~= nil then
            return
        end
    end
end

local function makeLabel(outer, text, size)
    local label = construct(outer, "/Script/UMG.TextBlock")
    if label == nil then
        return nil
    end
    if valid(fontSource) then
        pcall(function()
            label:SetFont(fontSource.Font)
        end)
        pcall(function()
            label:SetColorAndOpacity(fontSource.ColorAndOpacity)
        end)
    end
    pcall(function()
        local font = label.Font
        font.Size = px(size or 16)
        label:SetFont(font)
    end)
    pcall(function()
        label:SetColorAndOpacity({
            SpecifiedColor = { R = 0.93, G = 0.84, B = 0.58, A = 1 },
            ColorUseRule = 0,
        })
    end)
    pcall(function()
        label:SetText(FText(text))
    end)
    pcall(function()
        label:SetJustification(1)
    end)
    label:SetVisibility(4)
    return label
end

local function makeButton(outer, text, onClick, fontSize, plain, holdSeconds)
    local button = construct(outer, "/Script/UMG.Button")
    local label = makeLabel(outer, text, fontSize or 16)
    if button == nil or label == nil then
        return nil
    end
    local fill = nil
    if valid(gameButton) and not plain then
        pcall(function()
            button:SetStyle(gameButton.WidgetStyle)
        end)
    end
    pcall(function()
        button:SetBackgroundColor({ R = 0.08, G = 0.055, B = 0.03, A = 0.94 })
    end)
    if holdSeconds ~= nil then
        local overlay = construct(outer, "/Script/UMG.Overlay")
        fill = construct(outer, "/Script/UMG.Border")
        if overlay ~= nil and fill ~= nil then
            pcall(function()
                fill:SetBrushColor({ R = 1, G = 0.42, B = 0, A = 0.96 })
                fill:SetRenderTransformPivot({ X = 0, Y = 0.5 })
                fill:SetRenderScale({ X = 0, Y = 1 })
            end)
            fill:SetVisibility(4)
            label:SetVisibility(4)
            local function place(widget, alignH, alignV)
                local slot = nil
                local ok = pcall(function()
                    slot = overlay:AddChildToOverlay(widget)
                end)
                if not ok or slot == nil then
                    pcall(function()
                        slot = overlay:AddChild(widget)
                    end)
                end
                if slot ~= nil then
                    pcall(function()
                        slot:SetHorizontalAlignment(alignH)
                        slot:SetVerticalAlignment(alignV)
                    end)
                end
            end
            place(fill, 0, 0)
            place(label, 2, 2)
            overlay:SetVisibility(4)
            local placed = pcall(function()
                button:SetContent(overlay)
            end)
            if not placed then
                fill = nil
                pcall(function()
                    button:SetContent(label)
                end)
            end
        else
            fill = nil
            pcall(function()
                button:SetContent(label)
            end)
        end
    else
        pcall(function()
            button:SetContent(label)
        end)
    end
    button:SetVisibility(0)
    return {
        widget = button,
        label = label,
        onClick = onClick,
        wasPressed = false,
        text = text,
        fill = fill,
        holdSeconds = holdSeconds,
    }
end

local function padTexture(name)
    uiState.padIcons = uiState.padIcons or {}
    local texture = uiState.padIcons[name]
    if not valid(texture) then
        local path = "/Game/UI/Input/Images/" .. name .. "." .. name
        pcall(function()
            texture = StaticFindObject(path)
            if not valid(texture) and LoadAsset ~= nil then
                texture = LoadAsset(path)
            end
        end)
        uiState.padIcons[name] = texture
    end
    if valid(texture) then
        return texture
    end
    return nil
end

local function paintButton(entry, selected, hovered)
    if entry == nil or not valid(entry.widget) then
        return
    end
    local color = { R = 0.08, G = 0.055, B = 0.03, A = 0.94 }
    local hold = entry.holdFraction
    if type(hold) == "number" and hold > 0 then
        color = {
            R = 0.08 + 0.92 * hold,
            G = 0.055 + 0.365 * hold,
            B = 0.03 * (1 - hold),
            A = 0.98,
        }
    elseif selected then
        if hovered then
            color = { R = 0.82, G = 0.38, B = 0.08, A = 0.98 }
        else
            color = { R = 0.5, G = 0.2, B = 0.04, A = 0.98 }
        end
    elseif hovered then
        color = { R = 0.34, G = 0.24, B = 0.08, A = 0.98 }
    end
    pcall(function()
        entry.widget:SetBackgroundColor(color)
    end)
end

local function fireClick(entry)
    if entry == nil or entry.onClick == nil then
        return
    end
    local now = os.clock()
    if entry.lastFire ~= nil and now - entry.lastFire < 0.15 then
        return
    end
    entry.lastFire = now
    entry.onClick()
end

local function pollButtons(entries, ready)
    if not ready then
        return nil
    end
    local hovered = nil
    for _, entry in ipairs(entries) do
        if valid(entry.widget) then
            local pressed, over = false, false
            pcall(function()
                pressed = entry.widget:IsPressed() == true
            end)
            pcall(function()
                over = entry.widget:IsHovered() == true
            end)
            entry.hovered = over
            if over then
                hovered = entry
            end
            if entry.holdSeconds ~= nil then
                local down = pressed
                local fraction = 0
                if down then
                    if entry.holdStart == nil then
                        entry.holdStart = os.clock()
                    end
                    fraction = (os.clock() - entry.holdStart) / entry.holdSeconds
                    if fraction >= 1 then
                        fraction = 1
                        if not entry.holdFired then
                            entry.holdFired = true
                            fireClick(entry)
                        end
                    end
                else
                    entry.holdStart = nil
                    entry.holdFired = false
                end
                entry.holdFraction = fraction
                if valid(entry.fill) then
                    pcall(function()
                        entry.fill:SetRenderTransformPivot({ X = 0, Y = 0.5 })
                        entry.fill:SetRenderScale({ X = fraction, Y = 1 })
                        entry.fill:SetBrushColor({ R = 1, G = 0.42, B = 0, A = 0.96 })
                    end)
                end
            elseif entry.fireOnRelease then
                if not pressed and entry.wasPressed then
                    fireClick(entry)
                end
            elseif pressed and not entry.wasPressed and not entry.middleOnly then
                fireClick(entry)
            end
            entry.wasPressed = pressed
            paintButton(entry, entry.selected == true, over)
        end
    end
    return hovered
end

local function canvasSlot(host, widget, x, y, w, h, z, alignX, alignY)
    local slot = host:AddChildToCanvas(widget)
    slot:SetAutoSize(false)
    slot:SetPosition({ X = x, Y = y })
    slot:SetSize({ X = w, Y = h })
    slot:SetAlignment({ X = alignX or 0, Y = alignY or 0 })
    slot:SetZOrder(z or 1)
    return slot
end

local function mousePair(a, b, c)
    if type(a) == "number" and type(b) == "number" then
        return a, b
    end
    if (type(a) == "table" or type(a) == "userdata") and a ~= nil then
        local x, y = tonumber(a.X), tonumber(a.Y)
        if x ~= nil and y ~= nil then
            return x, y
        end
    end
    if type(a) == "boolean" and a and type(b) == "number" and type(c) == "number" then
        return b, c
    end
    if type(b) == "number" and type(c) == "number" then
        return b, c
    end
    return nil, nil
end

local function mousePoint(widget)
    local layout = lib("/Script/UMG.Default__WidgetLayoutLibrary")
    if layout == nil then
        return nil
    end
    local ok, a, b, c = pcall(function()
        return layout:GetMousePositionOnViewport(widget)
    end)
    if not ok then
        return nil
    end
    local x, y = mousePair(a, b, c)
    if x == nil then
        return nil
    end
    return { X = x, Y = y }
end

local function viewportSize(widget)
    local layout = lib("/Script/UMG.Default__WidgetLayoutLibrary")
    local width, height = 1920, 1080
    if layout == nil then
        return width, height
    end
    pcall(function()
        local size = layout:GetViewportSize(widget)
        local scale = layout:GetViewportScale(widget)
        if type(scale) ~= "number" or scale <= 0 then
            scale = 1
        end
        width = size.X / scale
        height = size.Y / scale
        uiState.dpi = scale
        uiState.viewPixels = { X = size.X, Y = size.Y }
    end)
    local fit = math.min(width / 2560, height / 1440)
    if fit < 0.55 then
        fit = 0.55
    elseif fit > 1.6 then
        fit = 1.6
    end
    viewScale = fit
    if not loggedViewport then
        loggedViewport = true
        log(string.format("viewport %dx%d scale %.2f", math.floor(width), math.floor(height), fit))
    end
    return width, height
end

local function destroyPanel()
    if panel ~= nil and valid(panel.root) then
        pcall(function()
            panel.root:RemoveFromParent()
        end)
    end
    panel = nil
end

local function layerCaption(layer)
    return tr("layer") .. " " .. tostring(layer)
end

local function refreshPanelLabels()
    if panel == nil or not valid(panel.item) then
        return
    end
    local layer = assignments[itemKey(panel.item)]
    local current = tr("off_wheel")
    if layer ~= nil then
        current = layerCaption(layer)
    end
    for _, entry in ipairs(panel.buttons) do
        entry.selected = entry.layer ~= nil and entry.layer == layer
        if entry.kind == "status" and valid(entry.label) then
            pcall(function()
                entry.label:SetText(FText(current .. " · " .. (SECTOR_LABEL[weaponType(panel.item)] or "")))
            end)
        elseif entry.kind == "layer" and entry.layer ~= nil then
            entry.occupied = false
            if valid(entry.label) then
                pcall(function()
                    entry.label:SetText(FText(layerCaption(entry.layer)))
                end)
            end
            paintButton(entry, entry.selected == true, entry.hovered == true)
        end
    end
end

local function sameIcon(widget, item)
    local icon = nil
    pcall(function()
        icon = item.ItemIcon
    end)
    if not valid(icon) then
        return false
    end
    local texture = nil
    pcall(function()
        texture = widget.Brush.ResourceObject
    end)
    if not valid(texture) then
        pcall(function()
            texture = widget.Brush.Resource
        end)
    end
    return valid(texture) and texture:GetAddress() == icon:GetAddress()
end

local function widgetBox(widget)
    local x, y, w, h = 0, 0, 0, 0
    local current = widget
    local first = true
    local guard = 0
    while valid(current) and guard < 12 do
        guard = guard + 1
        local slot = nil
        pcall(function()
            slot = current.Slot
        end)
        if valid(slot) then
            local ok, pos = pcall(function()
                return slot:GetPosition()
            end)
            if ok and pos ~= nil and type(pos.X) == "number" then
                x = x + pos.X
                y = y + pos.Y
            end
            if first then
                local okSize, size = pcall(function()
                    return slot:GetSize()
                end)
                if okSize and size ~= nil and type(size.X) == "number" then
                    w, h = size.X, size.Y
                end
            end
        end
        first = false
        local parent = nil
        pcall(function()
            parent = current:GetParent()
        end)
        current = parent
    end
    return x, y, w, h
end

local function findLargestIcon(widget, item, depth, best)
    if depth > 8 or not valid(widget) then
        return best
    end
    if sameIcon(widget, item) then
        local x, y, w, h = widgetBox(widget)
        local area = w * h
        if best == nil or area > best.area then
            best = { x = x, y = y, w = w, h = h, area = area }
        end
    end
    local okCount, count = pcall(function()
        return widget:GetChildrenCount()
    end)
    if okCount and type(count) == "number" then
        for index = 0, count - 1 do
            local okChild, child = pcall(function()
                return widget:GetChildAt(index)
            end)
            if okChild then
                best = findLargestIcon(child, item, depth + 1, best)
            end
        end
    end
    return best
end

local function showPanel(menu, item, pad)
    if not valid(menu) or not isWeapon(item) then
        return
    end
    uiState.localeForce = true
    destroyPanel()
    local root = menu.WidgetTree.RootWidget
    if not valid(root) then
        return
    end
    findFont(root, 0)
    local tree = menu.WidgetTree
    local frame = construct(tree, "/Script/UMG.Border")
    if frame == nil then
        log("could not create inventory panel")
        return
    end
    pcall(function()
        frame:SetBrushColor({ R = 0.05, G = 0.035, B = 0.02, A = 0.96 })
    end)
    pcall(function()
        frame:SetPadding({ Left = px(18), Top = px(16), Right = px(18), Bottom = px(16) })
    end)
    frame:SetVisibility(0)
    pcall(function()
        frame:SetClipping(1)
    end)
    local box = construct(tree, "/Script/UMG.VerticalBox")
    if box == nil then
        return
    end
    frame:SetContent(box)
    rememberItem(item)
    local width, height = viewportSize(menu)
    local margin = px(8)
    local posX = width - margin
    local posY = math.floor(height * 0.16)
    local alignX, alignY = 1, 0
    if pad then
        posX, posY = math.floor(width * 0.5), math.floor(height * 0.5)
        alignX, alignY = 0.5, 0.5
    end
    local panelSlot = canvasSlot(root, frame, posX, posY, px(280), px(320), 30000, alignX, alignY)
    pcall(function()
        panelSlot:SetAnchors({
            Minimum = { X = 0, Y = 0 },
            Maximum = { X = 0, Y = 0 },
        })
        panelSlot:SetAlignment({ X = alignX, Y = alignY })
        panelSlot:SetAutoSize(true)
        panelSlot:SetPosition({ X = posX, Y = posY })
    end)

    local buttons = {}
    local function addRow(text, onClick, kind, layer)
        local entry = makeButton(tree, text, onClick, 15)
        if entry == nil then
            return
        end
        entry.kind = kind
        entry.layer = layer
        entry.fireOnRelease = true
        local slot = box:AddChildToVerticalBox(entry.widget)
        if valid(slot) then
            pcall(function()
                slot:SetPadding({ Left = 0, Top = 2, Right = 0, Bottom = 2 })
            end)
        end
        buttons[#buttons + 1] = entry
    end

    addRow(displayName(item), function() end, "name", nil)
    addRow(tr("off_wheel"), function() end, "status", nil)
    addRow(tr("equip"), function()
        panelHiddenFor = itemKey(item)
        panelRequest = nil
        destroyPanel()
        allowVanillaEquip = true
        local ok, err = pcall(function()
            menu:OpenEquipItemMenu(item)
        end)
        allowVanillaEquip = false
        if not ok then
            log("OpenEquipItemMenu failed: " .. tostring(err))
        end
    end, "equip", nil)
    for layer = 1, pad and 1 or uiState.layers do
        local captured = layer
        local row = construct(tree, "/Script/UMG.HorizontalBox")
        local layerButton = makeButton(tree, layerCaption(layer), function()
            assignments[itemKey(item)] = captured
            saveAssignments()
            typeCache[itemKey(item)] = nil
            refreshPanelLabels()
            log(displayName(item) .. " -> layer " .. tostring(captured) .. " / " .. weaponType(item))
        end, 15)
        local clearButton = makeButton(tree, tr("clear"), function()
            local removed = {}
            local removedAddr = {}
            for key, assigned in pairs(assignments) do
                if assigned == captured then
                    local known = knownItems[key]
                    if valid(known) then
                        pcall(function()
                            removedAddr[known:GetAddress()] = true
                        end)
                    end
                    assignments[key] = nil
                    removed[key] = true
                end
            end
            for id, bound in pairs(hotkeys) do
                if bound ~= nil then
                    local drop = removed[bound] == true
                    if not drop then
                        local known = knownItems[bound]
                        if valid(known) then
                            pcall(function()
                                local addr = known:GetAddress()
                                if removedAddr[addr] then
                                    drop = true
                                end
                            end)
                        end
                    end
                    if drop then
                        hotkeys[id] = nil
                    end
                end
            end
            saveAssignments()
            saveHotkeys()
            refreshPanelLabels()
            log("cleared layer " .. tostring(captured))
        end, 15, false, 1.5)
        if row ~= nil and layerButton ~= nil and clearButton ~= nil then
            layerButton.kind = "layer"
            layerButton.layer = captured
            layerButton.fireOnRelease = true
            clearButton.kind = "clear"
            local layerSlot = row:AddChildToHorizontalBox(layerButton.widget)
            local clearSlot = row:AddChildToHorizontalBox(clearButton.widget)
            pcall(function()
                layerSlot:SetPadding({ Left = 0, Top = 0, Right = 8, Bottom = 0 })
                layerSlot:SetSize({ SizeRule = 1, Value = 1 })
                clearSlot:SetSize({ SizeRule = 0, Value = 0 })
            end)
            local rowSlot = box:AddChildToVerticalBox(row)
            if valid(rowSlot) then
                pcall(function()
                    rowSlot:SetPadding({ Left = 0, Top = 1, Right = 0, Bottom = 1 })
                end)
            end
            buttons[#buttons + 1] = layerButton
            buttons[#buttons + 1] = clearButton
        end
    end
    addRow(tr("remove"), function()
        local key = itemKey(item)
        local addr = nil
        if valid(item) then
            pcall(function()
                addr = item:GetAddress()
            end)
        end
        assignments[key] = nil
        for id, bound in pairs(hotkeys) do
            if bound ~= nil then
                local drop = bound == key
                if not drop and addr ~= nil then
                    local known = knownItems[bound]
                    if valid(known) then
                        pcall(function()
                            if known:GetAddress() == addr then
                                drop = true
                            end
                        end)
                    end
                end
                if drop then
                    hotkeys[id] = nil
                end
            end
        end
        saveAssignments()
        saveHotkeys()
        refreshPanelLabels()
        log("removed " .. key)
    end, "remove", nil)
    local resetButton = makeButton(tree, tr("reset"), function()
        local keys = {}
        for key in pairs(assignments) do
            keys[#keys + 1] = key
        end
        for _, key in ipairs(keys) do
            assignments[key] = nil
        end
        for id in pairs(hotkeys) do
            hotkeys[id] = nil
        end
        saveAssignments()
        saveHotkeys()
        refreshPanelLabels()
        log("cleared all bindings")
    end, 15, false, 1.5)
    if resetButton ~= nil then
        resetButton.kind = "reset"
        local resetSlot = box:AddChildToVerticalBox(resetButton.widget)
        if valid(resetSlot) then
            pcall(function()
                resetSlot:SetPadding({ Left = 0, Top = 2, Right = 0, Bottom = 2 })
            end)
        end
        buttons[#buttons + 1] = resetButton
    end
    addRow(tr("close"), function()
        panelHiddenFor = itemKey(item)
        panelRequest = nil
        destroyPanel()
    end, "close", nil)
    local hint = pad and construct(tree, "/Script/UMG.HorizontalBox") or nil
    if hint ~= nil then
        local ru = tostring(uiState.culture):sub(1, 2) == "ru"
        local parts = {
            { icon = "DPad", fallback = "D-pad" },
            { text = ru and " выбор   " or " select   " },
            { icon = padActionIcon("confirm"), fallback = "A" },
            { text = ru and " нажать   R3 " or " press   R3 " },
            { text = ru and "закрыть" or "close" },
        }
        for _, part in ipairs(parts) do
            local widget = nil
            if part.icon ~= nil then
                local texture = padTexture(part.icon)
                if texture ~= nil then
                    pcall(function()
                        widget = construct(tree, "/Script/UMG.Image")
                        widget:SetBrushFromTexture(texture, false)
                        widget:SetBrushSize({ X = px(22), Y = px(22) })
                        widget:SetVisibility(4)
                    end)
                end
                if not valid(widget) then
                    widget = makeLabel(tree, part.fallback, 13)
                end
            else
                widget = makeLabel(tree, part.text, 13)
            end
            if valid(widget) then
                pcall(function()
                    local slot = hint:AddChildToHorizontalBox(widget)
                    slot:SetVerticalAlignment(2)
                end)
            end
        end
        pcall(function()
            local slot = box:AddChildToVerticalBox(hint)
            slot:SetPadding({ Left = 0, Top = 6, Right = 0, Bottom = 0 })
            slot:SetHorizontalAlignment(2)
        end)
    end

    panel = {
        root = frame,
        item = item,
        buttons = buttons,
        slot = panelSlot,
        readyAt = 0,
        holdUntil = os.clock() + 0.6,
        pad = pad,
    }
    refreshPanelLabels()
end

local function requestPanel(menu, item)
    if not isWeapon(item) then
        return
    end
    panelHiddenFor = nil
    if panel ~= nil and valid(panel.item) and itemKey(panel.item) == itemKey(item) then
        return
    end
    panelRequest = { menu = menu, item = item, age = 0 }
end

local function servicePanel(menu)
    if panelRequest ~= nil and valid(panelRequest.menu) then
        panelRequest.age = panelRequest.age + 1
        if press == nil and panelRequest.age >= 2 then
            local request = panelRequest
            panelRequest = nil
            pcall(function()
                request.menu:CloseEquipItemMenu()
            end)
            showPanel(request.menu, request.item)
        end
    end
    if panel ~= nil then
        if not valid(panel.root) or not valid(menu) then
            panel = nil
            return
        end
        local ready = os.clock() >= panel.readyAt
        pollButtons(panel.buttons, ready)
        local controller = uiState.pc
        if not ready or not valid(controller) then
            return
        end
        -- Gamepad panel (opened with R3 in the inventory). The game menu swallows gamepad keys
        -- before PlayerInput, so onMenuKey feeds them in from GameMenu's OnPreviewKeyDown. Focus
        -- is kept on the highlighted row so the inventory list behind it does not react.
        local current = panel
        if current.pad ~= true then
            return
        end
        local rows = {}
        for _, entry in ipairs(current.buttons) do
            if entry.kind ~= "name" and entry.kind ~= "status" and valid(entry.widget) then
                rows[#rows + 1] = entry
            end
        end
        if #rows == 0 then
            return
        end
        if current.padIndex == nil then
            current.padIndex = 1
            for index, entry in ipairs(rows) do
                if entry.kind == "layer" then
                    current.padIndex = index
                    break
                end
            end
        end
        local focusedIndex = nil
        for index, entry in ipairs(rows) do
            local has = false
            pcall(function()
                has = entry.widget:HasUserFocus(controller) == true
            end)
            if has then
                focusedIndex = index
            end
        end
        local now = os.clock()
        local step = current.navStep
        if step ~= nil and now >= (current.navAt or 0) then
            current.navStep = nil
            if focusedIndex ~= nil and focusedIndex ~= current.padIndex then
                current.padIndex = focusedIndex
            else
                current.padIndex = (current.padIndex - 1 + step) % #rows + 1
                focusedIndex = nil
            end
        elseif step == nil and focusedIndex ~= nil then
            current.padIndex = focusedIndex
        end
        local entry = rows[current.padIndex]
        if focusedIndex ~= current.padIndex then
            local ok = pcall(function()
                entry.widget:SetUserFocus(controller)
            end)
            current.focusSets = (current.focusSets or 0) + 1
            if current.focusSets <= 3 or current.focusSets == 30 then
                log("pad panel focus row " .. current.padIndex .. " ok " .. tostring(ok) .. " sets " .. current.focusSets)
            end
        end
        if current.aStart ~= nil then
            local held = current.aLast ~= nil and now - current.aLast < 0.35
            local native = (entry.lastFire or 0) >= current.aStart or entry.holdStart ~= nil
            if entry.holdSeconds ~= nil then
                if held and not native then
                    local fraction = math.min(1, (now - current.aStart) / entry.holdSeconds)
                    entry.holdFraction = fraction
                    if valid(entry.fill) then
                        pcall(function()
                            entry.fill:SetRenderScale({ X = fraction, Y = 1 })
                        end)
                    end
                    if fraction >= 1 and current.aFired ~= true then
                        current.aFired = true
                        fireClick(entry)
                    end
                elseif not held then
                    current.aStart = nil
                    current.aFired = nil
                end
            elseif not held then
                current.aStart = nil
                if not native then
                    fireClick(entry)
                end
            end
        end
        if panel == current then
            paintButton(entry, entry.selected == true, true)
        end
    end
end

local function keyDown(controller, name)
    local ok, down = pcall(function()
        return controller:IsInputKeyDown({ KeyName = FName(name) })
    end)
    if not ok and not loggedAlt then
        loggedAlt = true
        log("IsInputKeyDown(" .. name .. ") failed: " .. tostring(down))
    end
    return ok and down == true
end

local function capsDown(controller)
    return keyDown(controller, uiState.wheel)
end

local function justPressed(controller, name)
    local ok, down = pcall(function()
        return controller:WasInputKeyJustPressed({ KeyName = FName(name) })
    end)
    return ok and down == true
end

local function spacePressed(controller)
    local down = false
    for _, name in ipairs(uiState.select) do
        if keyDown(controller, name) then
            down = true
        end
    end
    local pressed = down and uiState.selectWas ~= true
    uiState.selectWas = down
    return pressed
end

local DIGITS = {
    { id = "1", keys = { "One", "NumPadOne" } },
    { id = "2", keys = { "Two", "NumPadTwo" } },
    { id = "3", keys = { "Three", "NumPadThree" } },
    { id = "4", keys = { "Four", "NumPadFour" } },
    { id = "5", keys = { "Five", "NumPadFive" } },
    { id = "6", keys = { "Six", "NumPadSix" } },
    { id = "7", keys = { "Seven", "NumPadSeven" } },
    { id = "8", keys = { "Eight", "NumPadEight" } },
    { id = "9", keys = { "Nine", "NumPadNine" } },
    { id = "0", keys = { "Zero", "NumPadZero" } },
}
local digitWasDown = {}

local function digitPressed(controller)
    local pressed = nil
    for _, digit in ipairs(DIGITS) do
        local down = false
        for _, key in ipairs(digit.keys) do
            if keyDown(controller, key) then
                down = true
            end
        end
        local was = digitWasDown[digit.id] == true
        digitWasDown[digit.id] = down
        if down and not was and pressed == nil then
            pressed = digit.id
        end
    end
    return pressed
end

local function padPressed(controller)
    local pressed = nil
    for _, pad in ipairs(PAD_HOTKEYS) do
        local down = keyDown(controller, pad.key)
        local was = digitWasDown[pad.id] == true
        digitWasDown[pad.id] = down
        if down and not was and pressed == nil then
            pressed = pad.id
        end
    end
    return pressed
end

local savedJumpMax = nil
local savedJumpZ = nil
local savedMoveJumpZ = nil
local jumpBlocked = false
local inputDisabled = false

local function stopUpward(player)
    pcall(function()
        local move = player.CharacterMovement
        local velocity = move.Velocity
        if type(velocity.Z) == "number" and velocity.Z > 0 then
            move.Velocity = { X = velocity.X, Y = velocity.Y, Z = 0 }
        end
    end)
    pcall(function()
        player.bPressedJump = false
    end)
end

local function blockJump(player, controller)
    if not valid(player) then
        return
    end
    pcall(function()
        if not jumpBlocked then
            local current = player.JumpMaxCount
            if type(current) == "number" then
                savedJumpMax = current
            end
            local jumpZ = player.JumpZVelocity
            if type(jumpZ) == "number" then
                savedJumpZ = jumpZ
            end
            jumpBlocked = true
        end
        player.JumpMaxCount = 0
        player.JumpZVelocity = 0
    end)
    pcall(function()
        local move = player.CharacterMovement
        if savedMoveJumpZ == nil then
            local jumpZ = move.JumpZVelocity
            if type(jumpZ) == "number" then
                savedMoveJumpZ = jumpZ
            end
        end
        move.JumpZVelocity = 0
    end)
    stopUpward(player)
    if wheel ~= nil and not inputDisabled and valid(controller) then
        local ok = pcall(function()
            player:DisableInput(controller)
        end)
        if ok then
            inputDisabled = true
        end
    end
end

local function allowJump(player, controller)
    if inputDisabled and valid(player) then
        local target = controller
        if not valid(target) then
            pcall(function()
                target = player:GetController()
            end)
        end
        if valid(target) then
            pcall(function()
                player:EnableInput(target)
            end)
        end
        inputDisabled = false
    end
    if not jumpBlocked then
        return
    end
    jumpBlocked = false
    local restore = savedJumpMax
    local restoreZ = savedJumpZ
    local restoreMoveZ = savedMoveJumpZ
    savedJumpMax = nil
    savedJumpZ = nil
    savedMoveJumpZ = nil
    if not valid(player) then
        return
    end
    pcall(function()
        if type(restore) == "number" then
            player.JumpMaxCount = restore
        end
        if type(restoreZ) == "number" then
            player.JumpZVelocity = restoreZ
        end
        player.bPressedJump = false
    end)
    pcall(function()
        if type(restoreMoveZ) == "number" then
            player.CharacterMovement.JumpZVelocity = restoreMoveZ
        end
    end)
end

local function cursorShown(controller)
    local shown = false
    pcall(function()
        shown = controller.bShowMouseCursor == true
    end)
    return shown
end

local function modalOpen(player)
    local open = false
    pcall(function()
        open = player:IsInModalMenu() == true
    end)
    return open
end

local function setDilation(context, value)
    local statics = lib("/Script/Engine.Default__GameplayStatics")
    if statics == nil then
        return false
    end
    local ok = pcall(function()
        statics:SetGlobalTimeDilation(context, value)
    end)
    return ok
end

local function currentDilation(context)
    local statics = lib("/Script/Engine.Default__GameplayStatics")
    local value = 1
    if statics ~= nil then
        pcall(function()
            value = statics:GetGlobalTimeDilation(context)
        end)
    end
    if type(value) ~= "number" then
        return 1
    end
    return value
end

local function setCursor(controller, shown)
    pcall(function()
        controller.bShowMouseCursor = shown
    end)
end

local function setWheelInput(controller, widget)
    local ui = lib("/Script/UMG.Default__WidgetBlueprintLibrary")
    if ui == nil then
        return
    end
    local ok = pcall(function()
        ui:SetInputMode_UIOnlyEx(controller, widget, 0, false)
    end)
    if not ok then
        pcall(function()
            ui:SetInputMode_UIOnly(controller, widget)
        end)
    end
end

local function restoreGameInput(controller)
    local ui = lib("/Script/UMG.Default__WidgetBlueprintLibrary")
    if ui ~= nil then
        pcall(function()
            ui:SetInputMode_GameOnly(controller)
        end)
    end
    setCursor(controller, false)
end

local function destroyWheel()
    if wheel ~= nil and valid(wheel.root) then
        pcall(function()
            wheel.root:RemoveFromParent()
        end)
    end
    wheel = nil
end

-- FS_PlayerController keeps a sleeping cursor where HideCursor caught it and pulls it back there,
-- so the centre has to be set right before HideCursor, not after the wheel opens.
local function parkCursor(controller, pixels)
    if not valid(controller) then
        return
    end
    if pixels == nil then
        local layout = lib("/Script/UMG.Default__WidgetLayoutLibrary")
        pcall(function()
            local size = layout:GetViewportSize(controller)
            if size.X > 0 and size.Y > 0 then
                pixels = { X = math.floor(size.X * 0.5), Y = math.floor(size.Y * 0.5) }
            end
        end)
    end
    if pixels == nil then
        return
    end
    pcall(function()
        controller:SetMouseLocation(pixels.X, pixels.Y)
    end)
    pcall(function()
        controller:HideCursor()
    end)
end

local function closeWheel(controller, player)
    local park = uiState.cursorPixels
    if park ~= nil and valid(controller) then
        pcall(function()
            controller:SetMouseLocation(park.X, park.Y)
        end)
    end
    destroyWheel()
    if slowed and valid(player) then
        setDilation(player, savedDilation)
    end
    slowed = false
    pendingSelect = nil
    allowJump(player, controller)
    uiState.cursorHold = nil
    uiState.cursorGuard = nil
    uiState.cursorCenter = nil
    uiState.cursorPixels = nil
    uiState.cursorTargetPx = nil
    uiState.cursorOpen = nil
    uiState.padOpen = nil
    uiState.padEntry = nil
    uiState.padPick = nil
    uiState.padNavAt = nil
    if uiState.lookBlocked == true then
        local owner = valid(controller) and controller or uiState.pc
        if valid(owner) then
            pcall(function()
                owner:SetIgnoreLookInput(false)
            end)
        end
        uiState.lookBlocked = nil
    end
    if valid(controller) then
        restoreGameInput(controller)
        parkCursor(controller, park)
    end
end

local function placeSectorButtons(host, tree, cx, cy, width, height, items, handKey)
    local buttons = {}
    local grouped = {}
    for _, sector in ipairs(SECTORS) do
        grouped[sector.id] = {}
    end
    for _, item in ipairs(items) do
        local kind = weaponType(item)
        local bucket = grouped[kind] or grouped.other
        bucket[#bucket + 1] = item
    end
    local active = {}
    for _, sector in ipairs(SECTORS) do
        if #(grouped[sector.id] or {}) > 0 then
            active[#active + 1] = sector
        end
    end
    local columns = {}
    local count = #active
    for index, sector in ipairs(active) do
        local angle = -math.pi / 2
        if count > 1 then
            angle = -math.pi / 2 + (index - 1) * (2 * math.pi / count)
        end
        columns[sector.id] = {
            x = math.cos(angle) * px(560),
            y = math.sin(angle) * px(320),
        }
    end
    local bh = px(34)
    local step = bh + px(14)
    local nameW = px(300)
    for _, sector in ipairs(SECTORS) do
        local bucket = grouped[sector.id]
        local column = columns[sector.id]
        if #bucket > 0 and column ~= nil then
            local stackTop = cy + column.y
            local stackHeight = px(34) + #bucket * step
            if stackTop + stackHeight > height - px(24) then
                stackTop = height - px(24) - stackHeight
            end
            if stackTop < px(24) then
                stackTop = px(24)
            end
            local columnX = math.max(nameW / 2 + px(12), math.min(width - nameW / 2 - px(12), cx + column.x))
            local title = makeLabel(tree, sector.label, 18)
            if title ~= nil then
                canvasSlot(host, title, columnX, stackTop, nameW, px(30), 4, 0.5, 0.5)
            end
            for index, item in ipairs(bucket) do
                local entry = makeButton(tree, displayName(item), function() end)
                if entry ~= nil then
                    entry.middleOnly = true
                    entry.item = item
                    entry.sector = sector.id
                    entry.row = index
                    entry.selected = handKey ~= nil and itemKey(item) == handKey
                    local buttonY = stackTop + px(52) + (index - 1) * step
                    entry.rect = {
                        x = columnX - nameW / 2,
                        y = buttonY - bh / 2,
                        w = nameW,
                        h = bh,
                    }
                    local frame = construct(tree, "/Script/UMG.Border")
                    if frame ~= nil then
                        pcall(function()
                            frame:SetBrushColor({ R = 0.62, G = 0.46, B = 0.18, A = 0.95 })
                        end)
                        frame:SetVisibility(4)
                        canvasSlot(host, frame, columnX, buttonY, nameW + px(8), bh + px(8), 7, 0.5, 0.5)
                    end
                    canvasSlot(host, entry.widget, columnX, buttonY, nameW, bh, 8, 0.5, 0.5)
                    local marks = {}
                    local digit = hotkeyDigit(item)
                    if digit ~= nil then
                        marks[#marks + 1] = { text = digit }
                    end
                    local pad = padHotkey(item)
                    if pad ~= nil then
                        marks[#marks + 1] = { pad = pad }
                    end
                    for markIndex, markInfo in ipairs(marks) do
                        local badge = px(34)
                        local gap = px(10)
                        local reach = nameW / 2 + gap + badge / 2 + (markIndex - 1) * (badge + px(4))
                        local toRight = column.x > 0
                        local digitX = columnX + (toRight and 1 or -1) * reach
                        if digitX - badge / 2 < px(8) then
                            digitX = columnX + reach
                        elseif digitX + badge / 2 > width - px(8) then
                            digitX = columnX - reach
                        end
                        local plate = construct(tree, "/Script/UMG.Border")
                        if plate ~= nil then
                            pcall(function()
                                plate:SetBrushColor({ R = 0.16, G = 0.1, B = 0.04, A = 0.96 })
                            end)
                            plate:SetVisibility(4)
                            canvasSlot(host, plate, digitX, buttonY, badge, badge, 8, 0.5, 0.5)
                        end
                        local icon = nil
                        if markInfo.pad ~= nil then
                            local texture = padTexture(padHotkeyIcon(markInfo.pad))
                            if texture ~= nil then
                                pcall(function()
                                    icon = construct(tree, "/Script/UMG.Image")
                                    icon:SetBrushFromTexture(texture, false)
                                    icon:SetVisibility(4)
                                end)
                            end
                            if valid(icon) then
                                canvasSlot(host, icon, digitX, buttonY, badge - px(4), badge - px(4), 9, 0.5, 0.5)
                            end
                        end
                        if not valid(icon) then
                            local mark = makeLabel(tree, markInfo.text or markInfo.pad.id, 18)
                            if mark ~= nil then
                                canvasSlot(host, mark, digitX, buttonY, badge, badge, 9, 0.5, 0.5)
                            end
                        end
                    end
                    buttons[#buttons + 1] = entry
                end
            end
        end
    end
    return buttons
end

local function equipSlotNames(player, hud)
    local names = { tr("empty"), tr("empty"), tr("empty") }
    local function idText(value)
        if value == nil then
            return nil
        end
        local kind = type(value)
        if kind == "number" then
            return string.format("%.0f", value)
        end
        if kind == "string" then
            if value == "" or value == "None" or value:find("UberGraph", 1, true) or value:find("PointerTo", 1, true) then
                return nil
            end
            return value
        end
        local text = nil
        pcall(function()
            if value.ToString ~= nil then
                text = value:ToString()
            end
        end)
        if type(text) ~= "string" or text == "" or text == "None" or text:find("userdata", 1, true) or text:find("UberGraph", 1, true) then
            text = nil
            pcall(function()
                if value.GetFName ~= nil then
                    text = value:GetFName():ToString()
                end
            end)
        end
        if type(text) == "string" and text ~= "" and text ~= "None" and not text:find("UberGraph", 1, true) and not text:find("PointerTo", 1, true) then
            return text
        end
        local n = nil
        pcall(function()
            n = tonumber(value)
        end)
        if type(n) == "number" then
            return string.format("%.0f", n)
        end
        return nil
    end
    local function readable(value)
        if value == nil then
            return nil
        end
        local current = value
        pcall(function()
            if current.get ~= nil then
                local inner = current:get()
                if inner ~= nil then
                    current = inner
                end
            end
        end)
        if valid(current) then
            local shown = displayName(current)
            if shown ~= nil and shown ~= "" and shown ~= "?" and not shown:find("UberGraph", 1, true) and not shown:find("PointerTo", 1, true) then
                return shown
            end
        end
        if type(current) == "userdata" then
            for _, field in ipairs({ "Item", "Weapon", "EquippedItem", "ItemData", "ItemRef", "ItemReference", "Name" }) do
                local inner = nil
                pcall(function()
                    inner = current[field]
                end)
                if valid(inner) then
                    local shown = displayName(inner)
                    if shown ~= nil and shown ~= "" and shown ~= "?" and not shown:find("UberGraph", 1, true) then
                        return shown
                    end
                end
                local text = idText(inner)
                if text ~= nil and not text:match("^%d+$") and not text:find("Default__", 1, true) then
                    return text
                end
            end
        end
        local text = idText(current)
        if text ~= nil and not text:match("^%d+$") and not text:find("Default__", 1, true) then
            return text
        end
        return nil
    end
    local function put(index, label)
        if label == nil or index < 0 or index > 2 then
            return false
        end
        if names[index + 1] == tr("empty") then
            names[index + 1] = label
            return true
        end
        return false
    end
    local save = getSave(player)
    local mathLib = lib("/Game/Player/Assets/Blueprints/PlayerMathFunctions.Default__PlayerMathFunctions_C")
    local slotIds = {}
    local expect = {}
    if mathLib ~= nil and valid(player) then
        for index = 0, 2 do
            local ok, id = pcall(function()
                return mathLib:GetSlotIDFromSlotTypeAndIndex(3, index, player)
            end)
            if ok and id ~= nil then
                slotIds[index] = id
                expect[index] = idText(id)
            end
        end
    end
    local function indexOf(value)
        local text = idText(value)
        if text == nil then
            return nil
        end
        for index = 0, 2 do
            if expect[index] ~= nil and text == expect[index] then
                return index
            end
        end
        return nil
    end
    local notes = {}
    local equipped, slots = nil, nil
    if save ~= nil then
        pcall(function()
            equipped = save.EquippedItems
        end)
        pcall(function()
            slots = save.EquippedItemSlots
        end)
        local weapons = collectWeapons(player)
        for _, item in pairs(weapons) do
            if isWeapon(item) and equipped ~= nil then
                local has = false
                local ok = pcall(function()
                    has = equipped:Contains(item) == true
                end)
                if ok and has then
                    local id = nil
                    local found = pcall(function()
                        id = equipped:Find(item)
                    end)
                    if found and id ~= nil then
                        pcall(function()
                            if id.get ~= nil then
                                local inner = id:get()
                                if inner ~= nil then
                                    id = inner
                                end
                            end
                        end)
                        local slot = indexOf(id)
                        if slot == nil then
                            local n = tonumber(idText(id))
                            if n ~= nil and n >= 0 and n <= 2 then
                                slot = n
                            end
                        end
                        if slot ~= nil then
                            put(slot, displayName(item))
                        end
                    end
                end
            end
        end
        local function walk(map, tag)
            if map == nil then
                notes[#notes + 1] = tag .. " nil"
                return
            end
            local count = nil
            pcall(function()
                count = map:Num()
            end)
            if count == nil then
                pcall(function()
                    count = map:GetNum()
                end)
            end
            notes[#notes + 1] = tag .. " n=" .. tostring(count)
            local seen = 0
            local ok, err = pcall(function()
                map:ForEach(function(key, value)
                    seen = seen + 1
                    local left, right = nil, nil
                    pcall(function()
                        left = key:get()
                    end)
                    pcall(function()
                        right = value:get()
                    end)
                    local slot = indexOf(left)
                    local label = readable(right)
                    if slot == nil then
                        slot = indexOf(right)
                        label = readable(left)
                    end
                    put(slot or -1, label)
                    if seen <= 6 then
                        notes[#notes + 1] = tag .. " " .. tostring(idText(left)) .. "=>" .. tostring(readable(right) or idText(right))
                    end
                end)
            end)
            if not ok then
                notes[#notes + 1] = tag .. " each " .. tostring(err)
            end
        end
        walk(slots, "slots")
        walk(equipped, "items")
    else
        notes[#notes + 1] = "save nil"
    end
    local function goodText(text)
        if type(text) ~= "string" then
            return nil
        end
        local trimmed = text:gsub("^%s+", ""):gsub("%s+$", "")
        if #trimmed < 2 or #trimmed > 80 then
            return nil
        end
        local lower = string.lower(trimmed)
        if lower == "itemname" or lower == "name" or lower == "text" or lower == "none" or lower == "button" or lower == "image" then
            return nil
        end
        if lower:find("uber", 1, true) or lower:find("pointerto", 1, true) or lower:find("default__", 1, true) then
            return nil
        end
        if trimmed:match("^[%d%s%./_%-]+$") then
            return nil
        end
        return trimmed
    end
    local function textFrom(obj)
        if obj == nil then
            return nil
        end
        local found = nil
        local function take(text)
            local good = goodText(text)
            if good ~= nil and (found == nil or #good > #found) then
                found = good
            end
        end
        pcall(function()
            if obj.GetText ~= nil then
                local value = obj:GetText()
                if value ~= nil and value.ToString ~= nil then
                    take(value:ToString())
                end
            end
        end)
        pcall(function()
            local value = obj.Text
            if value ~= nil and value.ToString ~= nil then
                take(value:ToString())
            end
        end)
        return found
    end
    local function fromWidgets(host)
        if not valid(host) then
            return
        end
        for index = 1, 3 do
            local widget = nil
            pcall(function()
                widget = host["WeaponSlot_" .. tostring(index)]
            end)
            if not valid(widget) then
                pcall(function()
                    widget = host["WeaponSlot" .. tostring(index)]
                end)
            end
            if valid(widget) then
                local label = nil
                local function take(text)
                    if label == nil or (text ~= nil and #text > #label) then
                        label = text
                    end
                end
                for _, field in ipairs({ "ItemName", "ItemNameText", "NameText", "WeaponName", "ItemText" }) do
                    local obj = nil
                    pcall(function()
                        obj = widget[field]
                    end)
                    take(textFrom(obj))
                    if isWeapon(obj) then
                        local shown = displayName(obj)
                        if goodText(shown) ~= nil then
                            take(shown)
                        end
                    end
                end
                local function walk(obj, depth)
                    if depth > 6 or not valid(obj) then
                        return
                    end
                    take(textFrom(obj))
                    pcall(function()
                        local count = obj:GetChildrenCount()
                        for child = 0, count - 1 do
                            walk(obj:GetChildAt(child), depth + 1)
                        end
                    end)
                    pcall(function()
                        local root = obj.WidgetTree.RootWidget
                        if valid(root) and root ~= obj then
                            walk(root, depth + 1)
                        end
                    end)
                end
                walk(widget, 0)
                put(index - 1, label)
                if not uiState.loggedSlots then
                    notes[#notes + 1] = "w" .. tostring(index) .. "=" .. tostring(label)
                end
            end
        end
    end
    fromWidgets(findMenu())
    fromWidgets(hud)
    if not uiState.loggedSlots then
        uiState.loggedSlots = true
        log("equip slots " .. table.concat(names, " | ") .. " expect " .. tostring(expect[0]) .. "," .. tostring(expect[1]) .. "," .. tostring(expect[2]) .. " " .. table.concat(notes, " ; "))
    end
    return names
end

local function refreshSlotLines(player, hud)
    if wheel == nil or wheel.slotLines == nil then
        return
    end
    local names = equipSlotNames(player, hud)
    local hold = wheel.slotHold
    local now = os.clock()
    if hold ~= nil then
        local caughtUp = hold.index ~= nil and names[hold.index + 1] == hold.name
        if caughtUp or now > (hold.untilClock or 0) then
            wheel.slotHold = nil
        elseif hold.index ~= nil and hold.index >= 0 and hold.index <= 2 then
            names[hold.index + 1] = hold.name
        end
    end
    local hand = inHandItem(player)
    local handName = valid(hand) and displayName(hand) or nil
    if (handName == nil or handName == "?") and wheel.slotHold ~= nil then
        handName = wheel.slotHold.name
    end
    for index = 0, 2 do
        local line = wheel.slotLines[index + 1]
        if valid(line) then
            local text = tostring(index + 1) .. "  " .. names[index + 1]
            if handName ~= nil and handName ~= "?" and names[index + 1] == handName then
                text = text .. tr("in_hand")
            end
            pcall(function()
                line:SetText(FText(text))
            end)
        end
    end
end

local function buildWheel(hud, player)
    uiState.localeForce = true
    if uiState.layers < 1 or uiState.layers > 4 then
        uiState.layers = 4
    end
    if wheelLayer > uiState.layers then
        wheelLayer = uiState.layers
    end
    if wheelLayer < 1 then
        wheelLayer = 1
    end
    -- A wheel opened from the gamepad shows only the first layer.
    local shownLayer, layerCount = wheelLayer, uiState.layers
    if uiState.padOpen == true then
        shownLayer, layerCount = 1, 1
    end
    local held = nil
    if wheel ~= nil then
        held = wheel.slotHold
    end
    destroyWheel()
    local rootWidget = hud.WidgetTree.RootWidget
    if not valid(rootWidget) then
        log("HUD has no root")
        return false
    end
    findFont(rootWidget, 0)
    local tree = hud.WidgetTree
    local host = rootWidget
    local width, height = viewportSize(hud)
    local canvas = construct(tree, "/Script/UMG.CanvasPanel")
    if canvas == nil then
        log("could not create wheel canvas")
        return false
    end
    local added = pcall(function()
        canvasSlot(host, canvas, 0, 0, width, height, 25000, 0, 0)
    end)
    if not added then
        log("HUD root is not a canvas")
        return false
    end
    local dim = construct(tree, "/Script/UMG.Border")
    if dim ~= nil then
        pcall(function()
        dim:SetBrushColor({ R = 0.02, G = 0.015, B = 0.01, A = 0.62 })
        end)
        dim:SetVisibility(0)
        canvasSlot(canvas, dim, 0, 0, width, height, 1, 0, 0)
    end
    local cx, cy = width * 0.5, height * 0.5
    if uiState.layersBad then
        statusText = tr("layers_bad")
    elseif layerCount > 1 then
        statusText = tr("layer") .. " " .. tostring(shownLayer)
    else
        statusText = ""
    end
    local center = makeLabel(tree, statusText, 20)
    if uiState.hint then
        local selectKey = uiState.select[1] or "SpaceBar"
        if selectKey == "SpaceBar" then
            selectKey = tr("space")
        end
        local hintText = tr("hint")
        local formatted, text = pcall(string.format, hintText, selectKey)
        if formatted then
            hintText = text
        end
        local hint = makeLabel(tree, hintText, 14)
        if hint ~= nil then
            canvasSlot(canvas, hint, cx, cy + px(16), px(640), px(28), 5, 0.5, 0.5)
        end
    end
    if center ~= nil then
        canvasSlot(canvas, center, cx, cy - px(18), px(640), px(32), 5, 0.5, 0.5)
    end

    local owned = {}
    resolveAssigned()
    for key, item in pairs(knownItems) do
        if valid(item) then
            owned[key] = item
        end
    end
    local fromSave = collectWeapons(player)
    for key, item in pairs(fromSave) do
        owned[key] = item
    end
    local items = {}
    local assignedHere = 0
    for key, layer in pairs(assignments) do
        if layer == shownLayer then
            assignedHere = assignedHere + 1
            local item = owned[key]
            if valid(item) then
                items[#items + 1] = item
            end
        end
    end
    table.sort(items, function(a, b)
        return displayName(a) < displayName(b)
    end)
    local hand = inHandItem(player)
    local handKey = valid(hand) and itemKey(hand) or nil
    local buttons = placeSectorButtons(canvas, tree, cx, cy, width, height, items, handKey)

    local layerButtons = {}
    if layerCount > 1 then
        for layer = 1, layerCount do
            local captured = layer
            local entry = makeButton(tree, tostring(layer), function()
                wheelLayer = captured
                if wheel ~= nil then
                    wheel.rebuild = true
                end
            end)
            if entry ~= nil then
                entry.selected = layer == wheelLayer
                local x = cx - (layerCount - 1) * px(30) + (layer - 1) * px(60)
                canvasSlot(canvas, entry.widget, x, cy + px(78), px(52), px(32), 9, 0.5, 0.5)
                layerButtons[#layerButtons + 1] = entry
            end
        end
    end

    local slotLines = {}
    for index = 0, 2 do
        local line = makeLabel(tree, tostring(index + 1), 15)
        if line ~= nil then
            canvasSlot(canvas, line, cx, cy + px(116) + index * px(24), px(820), px(26), 6, 0.5, 0.5)
            slotLines[index + 1] = line
        end
    end

    if uiState.layersBad then
        local warn = makeLabel(tree, tr("layers_bad"), 16)
        if warn ~= nil then
            canvasSlot(canvas, warn, cx, height - px(36), px(760), px(28), 5, 0.5, 0.5)
        end
    end
    if #items == 0 then
        local emptyText = tr("layer_empty")
        if assignedHere > 0 then
            local pending = tr("layer_pending")
            local formatted, text = pcall(string.format, pending, tostring(uiState.wheel))
            if formatted then
                emptyText = text
            end
        end
        local empty = makeLabel(tree, emptyText, 16)
        if empty ~= nil then
            canvasSlot(canvas, empty, cx, height - px(72), px(760), px(28), 5, 0.5, 0.5)
        end
    end

    wheel = {
        root = canvas,
        buttons = buttons,
        layerButtons = layerButtons,
        center = center,
        slotLines = slotLines,
        slotHold = held,
        slotDirty = false,
        slotRefreshAt = 0,
        playerSelect = nil,
        rebuild = false,
    }
    refreshSlotLines(player, hud)
    if not uiState.layersBad and layerCount > 1 then
        statusText = tr("layer") .. " " .. tostring(shownLayer)
    elseif not uiState.layersBad then
        statusText = ""
    end
    return true
end

local function openWheel(hud, player, controller)
    local dilation = currentDilation(player)
    if dilation < 0.05 then
        return
    end
    savedDilation = dilation
    blockJump(player, controller)
    if setDilation(player, SLOW) then
        slowed = true
    end
    setCursor(controller, true)
    if buildWheel(hud, player) then
        setWheelInput(controller, wheel.root)
        if uiState.lookBlocked ~= true then
            uiState.lookBlocked = pcall(function()
                controller:SetIgnoreLookInput(true)
            end) or nil
        end
        uiState.cursorOpen = mousePoint(hud)
        local width, height = viewportSize(hud)
        local dpi = uiState.dpi
        if type(dpi) ~= "number" or dpi <= 0 then
            dpi = 1
        end
        local pixelW, pixelH = width * dpi, height * dpi
        if uiState.viewPixels ~= nil and type(uiState.viewPixels.X) == "number" then
            pixelW, pixelH = uiState.viewPixels.X, uiState.viewPixels.Y
        end
        local centerX = math.floor(pixelW * 0.5)
        local centerY = math.floor(pixelH * 0.5)
        uiState.cursorCenter = { X = width * 0.5, Y = height * 0.5 }
        uiState.cursorPixels = { X = centerX, Y = centerY }
        uiState.cursorHold = true
        uiState.cursorFrames = 0
        uiState.cursorSleep = nil
        uiState.cursorLast = nil
        uiState.cursorFollow = nil
        uiState.cursorFree = nil
        uiState.cursorTargetPx = nil
        pcall(function()
            controller:SetCursorCanWake(true)
        end)
        pcall(function()
            controller:SetCursorShowableOnWake(true)
        end)
        local ok, err = pcall(function()
            controller:SetMouseLocation(centerX, centerY)
        end)
        if not ok and uiState.cursorErr ~= true then
            uiState.cursorErr = true
            log("SetMouseLocation " .. tostring(err))
        end
        blockJump(player, controller)
    else
        closeWheel(controller, player)
    end
end

local selectRequested = false
local lastSelectAt = 0

local function weaponUnderCursor(widget, at)
    if wheel == nil then
        return nil
    end
    local point = at or mousePoint(widget)
    if point == nil then
        return nil
    end
    local found = nil
    for _, entry in ipairs(wheel.buttons) do
        local rect = entry.rect
        if entry.item ~= nil and rect ~= nil and point.X >= rect.x and point.X <= rect.x + rect.w and point.Y >= rect.y and point.Y <= rect.y + rect.h then
            found = entry
        end
    end
    return found
end

local function updateWheel(hud, player, controller)
    if wheel ~= nil and wheel.rebuild then
        buildWheel(hud, player)
        return
    end
    if wheel == nil or not valid(wheel.root) then
        return
    end
    setCursor(controller, true)
    local hovered = pollButtons(wheel.buttons, true)
    pollButtons(wheel.layerButtons, true)
    local under = weaponUnderCursor(hud)
    if uiState.cursorHold == true then
        -- While FS_PlayerController keeps the cursor asleep it pins it to its own spot and
        -- applies mouse motion there; the motion is carried over to the wheel centre instead.
        local point = mousePoint(hud)
        local center = uiState.cursorCenter
        uiState.cursorFrames = (uiState.cursorFrames or 0) + 1
        local awake = nil
        pcall(function()
            awake = controller:IsCursorAwake() == true
        end)
        local target = { X = center.X, Y = center.Y }
        local release = false
        local moved = false
        if awake == true and uiState.cursorFrames >= 2 then
            release = true
        elseif point ~= nil and uiState.cursorFrames >= 2 then
            local last = uiState.cursorLast or center
            local sleep = uiState.cursorSleep
            local lx, ly = point.X - last.X, point.Y - last.Y
            local fromLast = lx * lx + ly * ly
            local free = false
            if sleep == nil then
                if fromLast > 120 * 120 then
                    uiState.cursorSleep = { X = point.X, Y = point.Y }
                    uiState.cursorFree = 0
                elseif fromLast > 3 * 3 or (uiState.cursorFree or 0) > 0 then
                    free = true
                end
            else
                local px = point.X - (sleep.X + last.X - center.X)
                local py = point.Y - (sleep.Y + last.Y - center.Y)
                local fromPin = px * px + py * py
                if fromPin < fromLast then
                    uiState.cursorFree = 0
                    target = { X = center.X + point.X - sleep.X, Y = center.Y + point.Y - sleep.Y }
                    if fromPin > 1 then
                        moved = true
                    end
                elseif fromLast > 3 * 3 or (uiState.cursorFree or 0) > 0 then
                    free = true
                else
                    target = { X = last.X, Y = last.Y }
                end
            end
            if free then
                moved = true
                target = { X = point.X, Y = point.Y }
                uiState.cursorFree = (uiState.cursorFree or 0) + 1
                release = awake == nil and uiState.cursorFree >= 3
            end
        end
        if moved then
            uiState.cursorFollow = (uiState.cursorFollow or 0) + 1
        end
        if awake == nil and (uiState.cursorFollow or 0) > 240 then
            release = true
        end
        if release then
            uiState.cursorHold = nil
            uiState.cursorTargetPx = nil
        else
            local width, height = center.X * 2, center.Y * 2
            target.X = math.max(0, math.min(width, target.X))
            target.Y = math.max(0, math.min(height, target.Y))
            uiState.cursorLast = target
            under = nil
            if uiState.cursorFollow ~= nil then
                under = weaponUnderCursor(hud, target)
            end
            local pixels = uiState.cursorPixels
            if pixels ~= nil then
                local tx = math.floor(target.X * pixels.X / center.X + 0.5)
                local ty = math.floor(target.Y * pixels.Y / center.Y + 0.5)
                uiState.cursorTargetPx = { X = tx, Y = ty }
                local ok, err = pcall(function()
                    controller:SetMouseLocation(tx, ty)
                end)
                if not ok and uiState.cursorErr ~= true then
                    uiState.cursorErr = true
                    log("SetMouseLocation " .. tostring(err))
                end
            end
        end
    end
    -- D-pad: left/right turns to the previous/next column around the wheel,
    -- up/down moves within the column's list. L3 drops the selection, so gamepad
    -- buttons equip their bound weapon instead of binding the selected one.
    local l3 = keyDown(controller, "Gamepad_LeftThumbstick")
    if l3 and uiState.l3Was ~= true then
        uiState.padEntry = nil
        uiState.padPick = nil
    end
    uiState.l3Was = l3
    local stickX = (keyDown(controller, "Gamepad_DPad_Right") and 1 or 0) - (keyDown(controller, "Gamepad_DPad_Left") and 1 or 0)
    local stickY = (keyDown(controller, "Gamepad_DPad_Up") and 1 or 0) - (keyDown(controller, "Gamepad_DPad_Down") and 1 or 0)
    local stick = math.sqrt(stickX * stickX + stickY * stickY)
    local padEntry = uiState.padEntry
    if padEntry ~= nil then
        local present = false
        for _, entry in ipairs(wheel.buttons) do
            if entry == padEntry then
                present = true
                break
            end
        end
        if not present then
            padEntry = nil
            for _, entry in ipairs(wheel.buttons) do
                if entry.item ~= nil and itemKey(entry.item) == uiState.padPick then
                    padEntry = entry
                    break
                end
            end
            uiState.padEntry = padEntry
        end
    end
    if stick < 0.5 then
        uiState.padNavAt = nil
    elseif uiState.padNavAt == nil or os.clock() >= uiState.padNavAt then
        uiState.padNavAt = os.clock() + (uiState.padNavAt == nil and 0.35 or 0.18)
        local columns, columnOf = {}, {}
        for _, entry in ipairs(wheel.buttons) do
            if entry.item ~= nil and entry.sector ~= nil then
                local list = columnOf[entry.sector]
                if list == nil then
                    list = {}
                    columnOf[entry.sector] = list
                    columns[#columns + 1] = list
                end
                list[#list + 1] = entry
            end
        end
        local col, row = nil, nil
        if padEntry ~= nil then
            for c, list in ipairs(columns) do
                for r, entry in ipairs(list) do
                    if entry == padEntry then
                        col, row = c, r
                    end
                end
            end
        end
        local best = nil
        if #columns > 0 then
            if col == nil then
                col = (math.abs(stickX) > math.abs(stickY) and stickX < 0) and #columns or 1
                best = columns[col][1]
            elseif math.abs(stickX) > math.abs(stickY) then
                col = (col - 1 + (stickX > 0 and 1 or -1)) % #columns + 1
                best = columns[col][math.min(row, #columns[col])]
            else
                local list = columns[col]
                row = (row - 1 + (stickY > 0 and -1 or 1)) % #list + 1
                best = list[row]
            end
        end
        if best ~= nil then
            padEntry = best
            uiState.padEntry = best
            uiState.padPick = itemKey(best.item)
        end
    end
    if padEntry ~= nil then
        under = padEntry
    end
    local shown = under
    if (shown == nil or shown.item == nil) and uiState.cursorHold ~= true then
        shown = hovered
    end
    if shown ~= nil and shown.item ~= nil then
        statusText = displayName(shown.item) .. " · " .. (SECTOR_LABEL[weaponType(shown.item)] or "")
    end
    if valid(wheel.center) then
        pcall(function()
            wheel.center:SetText(FText(statusText))
        end)
    end
    local hand = inHandItem(player)
    local handKey = valid(hand) and itemKey(hand) or nil
    for _, entry in ipairs(wheel.buttons) do
        local held = handKey ~= nil and entry.item ~= nil and itemKey(entry.item) == handKey
        paintButton(entry, held, under == entry)
    end
    blockJump(player, controller)
    local moveX, moveY = 0, 0
    if keyDown(controller, "D") or keyDown(controller, "Right") then
        moveX = moveX + 1
    end
    if keyDown(controller, "A") or keyDown(controller, "Left") then
        moveX = moveX - 1
    end
    if keyDown(controller, "W") or keyDown(controller, "Up") then
        moveY = moveY + 1
    end
    if keyDown(controller, "S") or keyDown(controller, "Down") then
        moveY = moveY - 1
    end
    if inputDisabled and (moveX ~= 0 or moveY ~= 0) then
        local yaw = 0
        pcall(function()
            yaw = controller:GetControlRotation().Yaw
        end)
        local rad = math.rad(yaw or 0)
        local forwardX, forwardY = math.cos(rad), math.sin(rad)
        local rightX, rightY = -forwardY, forwardX
        pcall(function()
            player:AddMovementInput({
                X = forwardX * moveY + rightX * moveX,
                Y = forwardY * moveY + rightY * moveX,
                Z = 0,
            }, 1, false)
        end)
    end
    local choosing = selectRequested or spacePressed(controller)
    selectRequested = false
    if choosing then
        local now = os.clock()
        local target = under
        if target ~= nil and target.item ~= nil then
            if now - lastSelectAt >= 0.3 then
                lastSelectAt = now
                log("select " .. displayName(target.item))
                beginSelect(player, controller, hud, target.item)
            end
        else
            log("cursor is not on a weapon")
        end
    end
    local digit = digitPressed(controller)
    local padId = padPressed(controller)
    digit = digit or padId
    if digit ~= nil then
        local target = under
        if target ~= nil and target.item ~= nil then
            assignHotkey(digit, target.item)
            statusText = digit .. " — " .. displayName(target.item)
            wheel.rebuild = true
        else
            local bound = itemForHotkey(digit)
            if valid(bound) then
                log("hotkey equip " .. digit .. " " .. displayName(bound))
                beginSelect(player, controller, hud, bound)
            end
        end
    end
    local padWheel = uiState.padOpen == true
    if not padWheel and (justPressed(controller, "MouseScrollUp") or justPressed(controller, "MouseWheelUp")) then
        wheelLayer = wheelLayer - 1
        if wheelLayer < 1 then
            wheelLayer = uiState.layers
        end
        wheel.rebuild = true
    elseif not padWheel and (justPressed(controller, "MouseScrollDown") or justPressed(controller, "MouseWheelDown")) then
        wheelLayer = wheelLayer + 1
        if wheelLayer > uiState.layers then
            wheelLayer = 1
        end
        wheel.rebuild = true
    end
    advanceSelect(player, controller)
    local now = os.clock()
    if wheel ~= nil and (wheel.slotDirty or (wheel.slotHold ~= nil and now >= (wheel.slotRefreshAt or 0))) then
        wheel.slotDirty = false
        wheel.slotRefreshAt = now + 0.2
        refreshSlotLines(player, hud)
    end
end

local inspectField = nil
local descriptionPane = nil
local actionWasOpen = false
local inspectHadItem = false

local function menuShown(menu)
    if not valid(menu) then
        return false
    end
    local inView, visible = false, false
    local sawView, sawVisible = false, false
    local okView = pcall(function()
        inView = menu:IsInViewport() == true
        sawView = true
    end)
    local okVisible = pcall(function()
        visible = menu:IsVisible() == true
        sawVisible = true
    end)
    if okView and sawView and okVisible and sawVisible then
        return inView and visible
    end
    if okVisible and sawVisible then
        return visible
    end
    return okView and sawView and inView
end

local function findInspect(menu)
    if not valid(menu) then
        return nil
    end
    if inspectField ~= nil then
        local cached = nil
        pcall(function()
            cached = menu[inspectField]
        end)
        if valid(cached) then
            return cached
        end
    end
    local found = nil
    pcall(function()
        menu:GetClass():ForEachProperty(function(prop)
            if found ~= nil then
                return
            end
            local name = prop:GetName()
            if type(name) == "string" and name:find("Inspect", 1, true) then
                local value = nil
                pcall(function()
                    value = menu[name]
                end)
                local className = ""
                pcall(function()
                    className = value:GetClass():GetName()
                end)
                if valid(value) and className:find("InspectItem", 1, true) then
                    inspectField = name
                    found = value
                end
            end
        end)
    end)
    if valid(found) then
        return found
    end
    local list = FindAllOf("FS_InspectItem_C")
    if type(list) == "table" then
        for _, widget in ipairs(list) do
            if valid(widget) then
                return widget
            end
        end
    end
    return nil
end

local function childVisible(widget, name)
    if not valid(widget) then
        return nil
    end
    local child = nil
    pcall(function()
        child = widget[name]
    end)
    if not valid(child) then
        return nil
    end
    local vis = nil
    local ok = pcall(function()
        vis = child:GetVisibility()
    end)
    if not ok or type(vis) ~= "number" then
        return nil
    end
    if vis == 1 or vis == 2 then
        return false
    end
    return true
end

local function widgetShown(widget)
    if not valid(widget) then
        return nil
    end
    local vis = nil
    local ok = pcall(function()
        vis = widget:GetVisibility()
    end)
    if not ok or type(vis) ~= "number" then
        return nil
    end
    if vis == 1 or vis == 2 then
        return false
    end
    return true
end

local function menuField(menu, name)
    local value = nil
    pcall(function()
        value = menu[name]
    end)
    if valid(value) then
        return value
    end
    return nil
end

local function descriptionWidget(menu)
    if descriptionPane ~= nil then
        local cached = menuField(menu, descriptionPane)
        if cached ~= nil then
            return cached
        end
    end
    for _, name in ipairs({
        "ItemInspect_DescriptionScrollbox",
        "FS_DescriptionText",
        "ItemActionModal",
        "FS_InspectItem",
        "DescriptionScrollbox",
    }) do
        local value = menuField(menu, name)
        if value ~= nil and widgetShown(value) == true then
            descriptionPane = name
            log("description pane " .. name)
            return value
        end
    end
    return findInspect(menu)
end

local function descriptionState(widget)
    local shown = widgetShown(widget)
    if shown == true then
        return "open"
    end
    if shown == false then
        return "closed"
    end
    if not valid(widget) then
        return "unknown"
    end
    local saw = false
    local open = false
    for _, name in ipairs({ "DescriptionWindow", "OptionsWindow", "3DWindow", "TitleText" }) do
        local childShown = childVisible(widget, name)
        if childShown ~= nil then
            saw = true
            if childShown then
                open = true
            end
        end
    end
    if not saw then
        return "unknown"
    end
    if open then
        return "open"
    end
    return "closed"
end

local function inspectItem(widget)
    if not valid(widget) then
        return nil
    end
    local item = nil
    pcall(function()
        item = widget.CurrentItem
    end)
    if not valid(item) then
        pcall(function()
            item = widget.ItemData
        end)
    end
    return item
end

local function closeModPanel()
    panelRequest = nil
    panelHiddenFor = nil
    press = nil
    destroyPanel()
end

local function followInspect(menu)
    if not menuShown(menu) then
        descriptionPane = nil
        actionWasOpen = false
        inspectHadItem = false
        if panel ~= nil or panelRequest ~= nil then
            closeModPanel()
        end
        return
    end
    if panel ~= nil and panel.pad == true then
        return
    end
    local action = nil
    pcall(function()
        action = menu.ItemActionOpen
    end)
    if action == true then
        actionWasOpen = true
    elseif action == false and actionWasOpen and panel ~= nil and os.clock() >= (panel.holdUntil or 0) then
        actionWasOpen = false
        panelRequest = nil
        destroyPanel()
        return
    end
    local inspect = findInspect(menu)
    local item = inspectItem(inspect)
    local state = descriptionState(descriptionWidget(menu))
    if state ~= "closed" and isWeapon(item) then
        inspectHadItem = true
        local key = itemKey(item)
        if panelHiddenFor ~= nil and panelHiddenFor ~= key then
            panelHiddenFor = nil
        end
        if panelHiddenFor == nil and (panel == nil or not valid(panel.item) or itemKey(panel.item) ~= key) then
            showPanel(menu, item)
        end
        return
    end
    local heldLongEnough = panel ~= nil and os.clock() >= (panel.holdUntil or 0)
    if heldLongEnough and (state == "closed" or (inspectHadItem and not isWeapon(item))) then
        inspectHadItem = false
        panelRequest = nil
        destroyPanel()
    end
end

local function callMenuAction(objects, names)
    local detail = ""
    for index = 1, #objects do
        local obj = objects[index]
        if valid(obj) then
            for nameIndex = 1, #names do
                local name = names[nameIndex]
                local ok, err = pcall(function()
                    obj[name](obj)
                end)
                if ok then
                    return true, name
                end
                if detail == "" then
                    detail = name .. ": " .. tostring(err)
                end
            end
        end
    end
    return false, detail
end

local function onMenuTick(context)
    local menu = objectOf(context)
    if not valid(menu) then
        return
    end
    lastMenu = menu
    if menuShown(menu) then
        local address = nil
        pcall(function()
            address = menu:GetAddress()
        end)
        if address ~= nil and address ~= uiState.sessionAddress then
            uiState.sessionMenu = menu
            uiState.sessionAddress = address
            uiState.menuPinned = nil
            pcall(function()
                local full = menu:GetFullName()
                local path = nil
                if type(full) == "string" then
                    path = full:match("^%S+ (.+)$")
                end
                uiState.menuPath = path or full
            end)
        end
    end
    pcall(function()
        local controller = menu:GetOwningPlayer()
        if valid(controller) then
            uiState.pc = controller
        end
    end)
    rememberMenu(menu)
    if (uiState.menuWarm == "opening" or uiState.menuWarm == "shown") and menuShown(menu) then
        uiState.menuWarmTicks = (uiState.menuWarmTicks or 0) + 1
        if uiState.menuWarmTicks == 1 then
            uiState.menuWarm = "shown"
        elseif uiState.menuWarmTicks >= 2 then
            local controller = uiState.pc
            local player = nil
            pcall(function()
                player = controller.Pawn
            end)
            local closed, detail = callMenuAction({ menu, player, controller }, { "ExitMenu", "ExitUIMode", "CloseMenu" })
            if closed then
                uiState.menuWarm = "closing"
                uiState.menuWarmAt = os.clock()
                log("closing inventory for the wheel via " .. detail)
            elseif uiState.menuWarmLogged ~= "close" then
                uiState.menuWarmLogged = "close"
                log("inventory close failed: " .. detail)
            end
        end
    end
    followInspect(menu)
    if not menuShown(menu) then
        return
    end
    servicePanel(menu)

    local entry = nil
    pcall(function()
        menu.InventoryEntries:ForEach(function(_, element)
            local row = element:get()
            if valid(row) and valid(row.FS_Button) and isWeapon(row.Item) then
                local pressed = false
                local ok = pcall(function()
                    pressed = row.FS_Button:IsPressed() == true
                end)
                if ok and pressed then
                    entry = row
                    return true
                end
            end
        end)
    end)

    if entry ~= nil then
        listClickAt = os.clock()
    end
    if press ~= nil and not valid(press.menu) then
        press = nil
    end
    if press == nil then
        if entry ~= nil then
            press = { menu = menu, entry = entry, item = entry.Item, start = mousePoint(menu) or { X = 0, Y = 0 } }
        end
        return
    end
    local still = valid(press.entry) and valid(press.entry.FS_Button)
    local held = false
    if still then
        pcall(function()
            held = press.entry.FS_Button:IsPressed() == true
        end)
    end
    if held then
        return
    end
    local finished = press
    press = nil
    local point = mousePoint(menu)
    local moved = false
    if point ~= nil and finished.start ~= nil and type(finished.start.X) == "number" then
        local dx = point.X - finished.start.X
        local dy = point.Y - finished.start.Y
        moved = math.sqrt(dx * dx + dy * dy) > 14
    end
    if not moved and isWeapon(finished.item) then
        requestPanel(menu, finished.item)
    end
end

local function onOpenEquip(context, itemWrapper)
    if allowVanillaEquip then
        return
    end
    if panel ~= nil and panel.pad == true then
        return
    end
    if press == nil and os.clock() - listClickAt > 0.3 then
        return
    end
    local menu = objectOf(context)
    local item = objectOf(itemWrapper)
    if isWeapon(item) then
        requestPanel(menu, item)
    end
end

local warmState = { tries = 0, nextAt = 0, done = false }

local function assignedItemsReady()
    local any = false
    for key, _ in pairs(assignments) do
        any = true
        if not valid(knownItems[key]) then
            return false
        end
    end
    for _, key in pairs(hotkeys) do
        any = true
        if not valid(knownItems[key]) then
            return false
        end
    end
    return any
end

local function createHiddenMenu(controller)
    local class = StaticFindObject("/Game/UI/Menus/GameMenu.GameMenu_C")
    local ui = lib("/Script/UMG.Default__WidgetBlueprintLibrary")
    if not valid(class) or ui == nil or not valid(controller) then
        return nil
    end
    local widget = nil
    pcall(function()
        widget = ui:Create(controller, class, controller)
    end)
    if not valid(widget) then
        pcall(function()
            widget = ui:Create(controller, class)
        end)
    end
    if not valid(widget) then
        return nil
    end
    pcall(function()
        widget:SetVisibility(1)
    end)
    uiState.hiddenMenu = widget
    return widget
end

-- Builds the menu the way the Status action does (Create + AddToViewport, so Construct runs),
-- kept collapsed, then closed through GameMenu.Close, which undoes Construct:
-- ReenableRendering, UnDuckMusic, ExitUIMode, RemoveFromParent.
local function prepareEquipMenu(player, controller)
    local prep = uiState.prep
    if prep == nil then
        prep = { stage = "wait", at = os.clock() + 1.0 }
        uiState.prep = prep
    end
    if prep.stage == "done" then
        return
    end
    local now = os.clock()
    local function cheapOff()
        if menuShown(uiState.sessionMenu) and uiState.sessionMenu ~= prep.menu then
            return
        end
        local gi = FindFirstOf("FS_GameInstance_C")
        if not valid(gi) then
            return
        end
        local on = false
        pcall(function()
            on = gi.CheapRenderEnabled == true
        end)
        if on then
            pcall(function()
                gi:SetMenuCheapRenderFlag(false)
            end)
            if not prep.cheapLogged then
                prep.cheapLogged = true
                log("equip menu: render flag reset")
            end
        end
    end
    if prep.stage == "wait" then
        if valid(findMenu()) then
            prep.stage = "done"
            return
        end
        if now < prep.at or wheel ~= nil or slowed or cursorShown(controller) or modalOpen(player) then
            return
        end
        local intro = false
        pcall(function()
            intro = player.InIntroCutscene == true
        end)
        if intro then
            return
        end
        local class = StaticFindObject("/Game/UI/Menus/GameMenu.GameMenu_C")
        local ui = lib("/Script/UMG.Default__WidgetBlueprintLibrary")
        if not valid(class) or ui == nil then
            prep.stage = "done"
            log("equip menu: no GameMenu class")
            return
        end
        local menu = nil
        pcall(function()
            menu = ui:Create(player, class, controller)
        end)
        if not valid(menu) then
            prep.stage = "done"
            log("equip menu was not created")
            return
        end
        pcall(function()
            menu:SetVisibility(1)
        end)
        local added, err = pcall(function()
            menu:AddToViewport(0)
        end)
        pcall(function()
            menu:SetVisibility(1)
        end)
        if not added then
            prep.stage = "done"
            log("equip menu AddToViewport failed " .. tostring(err))
            return
        end
        prep.menu = menu
        prep.stage = "built"
        prep.at = now + 0.35
        prep.frames = 0
        log("equip menu built hidden")
        return
    end
    local menu = prep.menu
    if not valid(menu) then
        prep.stage = "done"
        cheapOff()
        log("equip menu lost before close")
        return
    end
    if prep.stage == "built" then
        prep.frames = prep.frames + 1
        pcall(function()
            if menu:IsVisible() == true then
                menu:SetVisibility(1)
            end
        end)
        cheapOff()
        if now < prep.at or prep.frames < 6 then
            return
        end
        local layout = lib("/Script/UMG.Default__WidgetLayoutLibrary")
        pcall(function()
            local size = layout:GetViewportSize(controller)
            controller:SetMouseLocation(math.floor(size.X * 0.5), math.floor(size.Y * 0.5))
        end)
        local closed, err = pcall(function()
            menu:Close()
        end)
        pcall(function()
            menu:SetVisibility(1)
        end)
        parkCursor(controller, nil)
        if not closed then
            log("equip menu Close failed " .. tostring(err))
            pcall(function()
                menu:RemoveFromParent()
            end)
            local ui = lib("/Script/UMG.Default__WidgetBlueprintLibrary")
            if ui ~= nil then
                pcall(function()
                    ui:SetInputMode_GameOnly(controller)
                end)
            end
            setCursor(controller, false)
        end
        local address = nil
        pcall(function()
            address = menu:GetAddress()
        end)
        uiState.sessionMenu = menu
        uiState.sessionAddress = address
        uiState.menuPinned = nil
        pcall(function()
            local full = menu:GetFullName()
            if type(full) == "string" then
                uiState.menuPath = full:match("^%S+ (.+)$") or full
            end
        end)
        lastMenu = menu
        prep.stage = "closing"
        prep.at = now + 3
        log("equip menu ready")
        return
    end
    if prep.stage == "closing" then
        cheapOff()
        if now < prep.at then
            return
        end
        local inView = false
        pcall(function()
            inView = menu:IsInViewport() == true
        end)
        if inView and not menuShown(menu) then
            pcall(function()
                menu:RemoveFromParent()
            end)
        end
        prep.stage = "done"
        log("equip menu settled, was in viewport " .. tostring(inView))
    end
end

local function warmWheel(player, controller)
    if warmState.done or os.clock() < warmState.nextAt then
        return
    end
    warmState.nextAt = os.clock() + 0.5
    warmState.tries = warmState.tries + 1
    resolveAssigned()
    local found = collectWeapons(player)
    for _, item in pairs(found) do
        rememberItem(item)
    end
    if assignedItemsReady() then
        warmState.done = true
        log("wheel items ready")
        return
    end
    local menu = findMenu()
    if not valid(menu) and valid(uiState.hiddenMenu) then
        menu = uiState.hiddenMenu
    end
    if not valid(menu) then
        menu = createHiddenMenu(controller)
        if valid(menu) then
            lastMenu = menu
            log("inventory prepared for the wheel")
        end
    end
    if valid(menu) then
        local shown = false
        pcall(function()
            shown = menu:IsInViewport() == true and menu:IsVisible() == true
        end)
        if not shown then
            pcall(function()
                menu:UpdateInventory()
            end)
            pcall(function()
                menu:SetVisibility(1)
            end)
        end
        rememberMenu(menu)
    end
    if assignedItemsReady() or warmState.tries >= 8 then
        warmState.done = true
        if assignedItemsReady() then
            log("wheel items ready")
        end
    end
end

local function hideWheelLoading()
    if valid(uiState.warmLabel) then
        pcall(function()
            uiState.warmLabel:RemoveFromParent()
        end)
    end
    uiState.warmLabel = nil
end

local function showWheelLoading(hud)
    if valid(uiState.warmLabel) or not valid(hud) then
        return
    end
    local root = nil
    local tree = nil
    pcall(function()
        tree = hud.WidgetTree
        root = tree.RootWidget
    end)
    if not valid(root) or not valid(tree) then
        return
    end
    findFont(root, 0)
    local width, height = viewportSize(hud)
    local label = makeLabel(tree, tr("wheel_loading"), 22)
    if label == nil then
        return
    end
    local placed = pcall(function()
        canvasSlot(root, label, width * 0.5, height * 0.5, px(760), px(48), 26000, 0.5, 0.5)
    end)
    if placed then
        uiState.warmLabel = label
    end
end

local function finishMenuWarm(controller, failed)
    hideWheelLoading()
    if failed then
        uiState.menuWarm = "failed"
        if uiState.menuWarmLogged ~= "failed" then
            uiState.menuWarmLogged = "failed"
            log("inventory was not ready for the wheel")
        end
    else
        uiState.menuWarm = "done"
        setCursor(controller, false)
        if uiState.menuWarmLogged ~= "done" then
            uiState.menuWarmLogged = "done"
            log("inventory ready for the wheel")
        end
    end
end

local function advanceMenuWarm(hud, player, controller)
    local state = uiState.menuWarm
    if state ~= "opening" and state ~= "shown" and state ~= "closing" then
        return false
    end
    showWheelLoading(hud)
    local elapsed = os.clock() - (uiState.menuWarmAt or os.clock())
    if state == "opening" and elapsed > 2 then
        finishMenuWarm(controller, true)
        return false
    end
    if state == "shown" and elapsed > 2.5 then
        local menu = findMenu()
        local closed, detail = callMenuAction({ menu, player, controller }, { "ExitMenu", "ExitUIMode", "CloseMenu" })
        uiState.menuWarm = "closing"
        uiState.menuWarmAt = os.clock()
        if closed then
            log("closing inventory for the wheel via " .. detail)
        else
            log("inventory close failed: " .. detail)
        end
        return true
    end
    if state == "closing" then
        local menu = findMenu()
        if not modalOpen(player) and menu ~= nil and not menuShown(menu) then
            finishMenuWarm(controller, false)
            return false
        end
        if elapsed > 3 then
            if modalOpen(player) then
                callMenuAction({ menu, player, controller }, { "ExitMenu", "ExitUIMode", "CloseMenu" })
            end
            finishMenuWarm(controller, menu == nil)
            return false
        end
    end
    return true
end

local function onHudTick(context)
    if not savesOnAsyncThread then
        pumpSaves()
    end
    local hud = objectOf(context)
    if not valid(hud) then
        return
    end
    local controller = nil
    pcall(function()
        controller = hud:GetOwningPlayer()
    end)
    local player = nil
    if valid(controller) then
        pcall(function()
            player = controller.Pawn
        end)
    end
    if not valid(player) or not valid(controller) then
        if wheel ~= nil then
            closeWheel(controller, player)
        end
        return
    end
    uiState.pc = controller
    prepareEquipMenu(player, controller)
    if valid(uiState.sessionMenu) and uiState.menuPinned ~= uiState.sessionAddress then
        local menu = uiState.sessionMenu
        local address = uiState.sessionAddress
        local kept = false
        local ok, err = pcall(function()
            local class = lib("/Script/UMG.CanvasPanel")
            if class == nil then
                error("no canvas class")
            end
            local pin = nil
            local flags = 192
            if EObjectFlags ~= nil and type(EObjectFlags.RF_MarkAsRootSet) == "number" then
                local transient = EObjectFlags.RF_Transient
                if type(transient) ~= "number" then
                    transient = 64
                end
                flags = transient + EObjectFlags.RF_MarkAsRootSet
            end
            local built, buildErr = pcall(function()
                pin = StaticConstructObject(class, menu, FName("TypeWheelMenuKeep" .. tostring(address)), flags)
            end)
            if not built or not valid(pin) then
                pin = construct(menu, "/Script/UMG.CanvasPanel")
                if not valid(pin) then
                    error(tostring(buildErr or "pin was not created"))
                end
            end
            local outerOk = false
            pcall(function()
                outerOk = pin:GetOuter():GetAddress() == address
            end)
            if not outerOk then
                error("pin is not attached to the inventory menu")
            end
            local rooted = false
            if EInternalObjectFlags ~= nil and type(EInternalObjectFlags.RootSet) == "number" then
                pcall(function()
                    rooted = pin:HasAnyInternalFlags(EInternalObjectFlags.RootSet) == true
                end)
            end
            if not rooted then
                error("inventory menu was not rooted")
            end
            uiState.menuPin = pin
            kept = true
        end)
        if kept then
            uiState.menuPinned = address
            if uiState.menuKept ~= true then
                uiState.menuKept = true
                log("inventory menu kept")
            end
        elseif uiState.menuKeepFailed ~= true then
            uiState.menuKeepTries = (uiState.menuKeepTries or 0) + 1
            if uiState.menuKeepTries >= 20 then
                uiState.menuKeepFailed = true
                log("inventory menu was not kept " .. tostring(err))
            end
        end
    end
    warmWheel(player, controller)
    if panel ~= nil or panelRequest ~= nil then
        followInspect(findMenu())
    end

    local r3 = keyDown(controller, "Gamepad_RightThumbstick")
    if r3 and uiState.r3Was ~= true then
        if wheel ~= nil and uiState.padEntry ~= nil then
            selectRequested = true
        elseif wheel ~= nil or slowed then
            uiState.padOpen = nil
        elseif not cursorShown(controller) and not modalOpen(player) then
            uiState.padOpen = true
        end
    end
    uiState.r3Was = r3
    if uiState.padOpen == true and modalOpen(player) then
        uiState.padOpen = nil
    end
    local caps = capsDown(controller) or uiState.padOpen == true
    if caps then
        blockJump(player, controller)
    end
    advanceMenuWarm(hud, player, controller)
    if caps and wheel == nil and not slowed and not cursorShown(controller) and not modalOpen(player) then
        openWheel(hud, player, controller)
    elseif not caps and (wheel ~= nil or slowed) then
        closeWheel(controller, player)
        return
    end
    if not caps then
        allowJump(player, controller)
    end
    if wheel ~= nil then
        updateWheel(hud, player, controller)
    else
        selectRequested = false
    end
end

local function restoreIfSlow(context)
    if slowed then
        local player = objectOf(context)
        if not valid(player) then
            player = nil
        end
        closeWheel(nil, player)
    end
    destroyPanel()
    destroyWheel()
    lastMenu = nil
    uiState.sessionMenu = nil
    uiState.sessionAddress = nil
    uiState.menuPath = nil
    uiState.menuPinned = nil
    uiState.pinnedAddress = nil
    uiState.hiddenMenu = nil
    uiState.prep = nil
    uiState.menuWarm = nil
    uiState.menuWarmTicks = nil
    uiState.padOpen = nil
    hideWheelLoading()
    uiState.cursorGuard = nil
    uiState.cursorCenter = nil
    pcall(function()
        if valid(uiState.menuPin) then
            uiState.menuPin.DestinationObject = nil
        end
    end)
    press = nil
    panelRequest = nil
    fontSource = nil
    libs = {}
end

local bound = {}
local function bind(path, fn, post)
    if bound[path] then
        return
    end
    local classPath = path:match("^(.*):")
    local class = StaticFindObject(classPath)
    if not valid(class) then
        return
    end
    local ok, err = pcall(function()
        local pre = function(...)
            local ran, why = pcall(fn, ...)
            if not ran then
                log(path .. " " .. tostring(why))
            end
        end
        if post == nil then
            RegisterHook(path, pre)
        else
            RegisterHook(path, pre, function(...)
                local ran, why = pcall(post, ...)
                if not ran then
                    log(path .. " post " .. tostring(why))
                end
            end)
        end
    end)
    bound[path] = true
    if ok then
        log("hooked " .. path)
    else
        log("hook failed " .. path .. " " .. tostring(err))
    end
end

local function onInspectOpen(context, itemWrapper)
    local item = objectOf(itemWrapper)
    local menu = findMenu()
    if not valid(menu) then
        local owner = objectOf(context)
        pcall(function()
            menu = owner:GetOuter()
        end)
        if not valid(menu) then
            menu = lastMenu
        end
    end
    -- Pad panel is opened with R3 and must not be replaced by the mouse inspect panel.
    if panel ~= nil and panel.pad == true then
        return
    end
    if isWeapon(item) and valid(menu) then
        panelHiddenFor = nil
        showPanel(menu, item)
    end
end

local function onInspectClose()
    -- A/Confirm in the inventory often opens and closes the game inspect briefly;
    -- that must not tear down the gamepad mod menu.
    if panel ~= nil and panel.pad == true then
        actionWasOpen = false
        inspectHadItem = false
        return
    end
    if panel ~= nil and valid(panel.item) then
        panelHiddenFor = itemKey(panel.item)
    elseif panelRequest ~= nil and valid(panelRequest.item) then
        panelHiddenFor = itemKey(panelRequest.item)
    end
    actionWasOpen = false
    inspectHadItem = false
    panelRequest = nil
    destroyPanel()
end

local function eventHandled()
    local ui = lib("/Script/UMG.Default__WidgetBlueprintLibrary")
    if ui == nil then
        return nil
    end
    local reply = nil
    pcall(function()
        reply = ui:Handled()
    end)
    return reply
end

local function onMenuKey(context, _, keyEvent)
    local menu = objectOf(context)
    local name = nil
    local ok, why = pcall(function()
        local input = lib("/Script/Engine.Default__KismetInputLibrary")
        name = input:GetKey(keyEvent:get()).KeyName:ToString()
    end)
    if (uiState.menuKeyLogs or 0) < 40 then
        uiState.menuKeyLogs = (uiState.menuKeyLogs or 0) + 1
        log("menu key " .. tostring(name) .. (ok and "" or (" " .. tostring(why)))
            .. (panel ~= nil and panel.pad == true and " pad" or ""))
    end
    if type(name) ~= "string" then
        return nil
    end
    local now = os.clock()
    local function take()
        uiState.padBackAt = now
        return eventHandled()
    end
    if name == "Gamepad_RightThumbstick" then
        if panel ~= nil and panel.pad == true then
            destroyPanel()
            return take()
        end
        local item, source = nil, "SelectedItem"
        pcall(function()
            item = menu.SelectedItem
        end)
        if not isWeapon(item) then
            source = "SelectedIndex"
            item = nil
            pcall(function()
                local want = menu.SelectedIndex
                local index = 0
                menu.InventoryEntries:ForEach(function(_, element)
                    if index == want then
                        item = element:get().Item
                    end
                    index = index + 1
                end)
            end)
        end
        if isWeapon(item) then
            log("pad panel for " .. displayName(item) .. " via " .. source)
            panelRequest = nil
            showPanel(menu, item, true)
        else
            log("pad panel: no weapon selected")
        end
        return take()
    end
    if panel == nil or panel.pad ~= true then
        return nil
    end
    -- Navigation + confirm only. Closing the pad panel is R3 alone; B/O/Nintendo-B
    -- are left to the game (they close the whole inventory — accepted behaviour).
    -- Switch confirm is Right (A); Xbox/PS confirm is Bottom (A / Cross).
    if name == "Gamepad_DPad_Up" or name == "Gamepad_LeftStick_Up" then
        panel.navStep, panel.navAt = -1, now + 0.03
        return take()
    elseif name == "Gamepad_DPad_Down" or name == "Gamepad_LeftStick_Down" then
        panel.navStep, panel.navAt = 1, now + 0.03
        return take()
    elseif name == padConfirmKey() then
        if panel.aStart == nil then
            panel.aStart = now
            panel.aFired = nil
            log("pad panel confirm on row " .. tostring(panel.padIndex) .. " style " .. padStyleName())
        end
        panel.aLast = now
        return take()
    end
    return nil
end

local function bindHooks()
    bind("/Game/UI/HUD/FS_PlayerHUD.FS_PlayerHUD_C:Tick", onHudTick, function()
        if uiState.cursorHold ~= true or uiState.cursorPixels == nil or wheel == nil then
            return
        end
        local controller = uiState.pc
        if not valid(controller) then
            return
        end
        local spot = uiState.cursorTargetPx or uiState.cursorPixels
        pcall(function()
            controller:SetMouseLocation(spot.X, spot.Y)
        end)
    end)
    bind("/Game/UI/Menus/GameMenu.GameMenu_C:Tick", onMenuTick)
    do
        local path = "/Game/UI/Menus/GameMenu.GameMenu_C:OnPreviewKeyDown"
        if not bound[path] and valid(StaticFindObject("/Game/UI/Menus/GameMenu.GameMenu_C")) then
            local ok, err = pcall(function()
                RegisterHook(path, function(...)
                    local ran, result = pcall(onMenuKey, ...)
                    if not ran then
                        log(path .. " " .. tostring(result))
                        uiState.menuKeyReply = nil
                        return
                    end
                    uiState.menuKeyReply = result
                end, function()
                    local reply = uiState.menuKeyReply
                    uiState.menuKeyReply = nil
                    if reply ~= nil then
                        return reply
                    end
                end)
            end)
            bound[path] = true
            if ok then
                log("hooked " .. path)
            else
                log("hook failed " .. path .. " " .. tostring(err))
            end
        end
    end
    bind("/Game/UI/Menus/GameMenu.GameMenu_C:OpenEquipItemMenu", onOpenEquip)
    bind("/Game/UI/Menus/GameMenu.GameMenu_C:CloseItemActionMenu", onInspectClose)
    bind("/Game/UI/Widgets/FS_InspectItem.FS_InspectItem_C:OpenForItem", onInspectOpen)
    bind("/Game/UI/Widgets/FS_InspectItem.FS_InspectItem_C:CloseInspectModal", onInspectClose)
    local jumpPath = "/Script/Engine.Character:Jump"
    if not bound[jumpPath] and valid(StaticFindObject("/Script/Engine.Character")) then
        local ok, err = pcall(function()
            RegisterHook(jumpPath, function(context)
                if not jumpBlocked and wheel == nil then
                    return
                end
                local character = objectOf(context)
                if valid(character) then
                    pcall(function()
                        character.JumpZVelocity = 0
                        character.bPressedJump = false
                    end)
                end
            end, function(context)
                if not jumpBlocked and wheel == nil then
                    return
                end
                local character = objectOf(context)
                if not valid(character) then
                    return
                end
                pcall(function()
                    character.bPressedJump = false
                end)
                pcall(function()
                    character:StopJumping()
                end)
                pcall(function()
                    character:ResetJumpState()
                end)
                stopUpward(character)
            end)
        end)
        if ok then
            bound[jumpPath] = true
            log("hooked " .. jumpPath)
        else
            log("hook failed " .. jumpPath .. " " .. tostring(err))
        end
    end
end

loadAssignments()
loadHotkeys()
loadConfig()
local typesContent = readSaved("types.txt")
if typesContent ~= nil then
    for line in typesContent:gmatch("[^\r\n]+") do
        local typeId, key = line:match("^(%a+)\t(.+)$")
        if typeId ~= nil and key ~= nil then
            savedTypes[key] = typeId
        end
    end
end
if RegisterInitGameStatePostHook ~= nil then
    RegisterInitGameStatePostHook(function()
        restoreIfSlow(nil)
    end)
end
if LoopInGameThreadWithDelay ~= nil then
    LoopInGameThreadWithDelay(1000, bindHooks)
else
    log("LoopInGameThreadWithDelay is missing")
end
log("loaded")
