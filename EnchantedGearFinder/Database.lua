local _, ns = ...

local Compat = ns.Compat
local Database = {}
ns.Database = Database

local DB_VERSION = 1

-- Verified Classic / Vanilla permanent SpellItemEnchantment IDs.
-- Live tooltip scanning enriches and supersedes display wording per client/locale
-- and automatically learns any custom WoW Forever enchant IDs at runtime.
local BUILTIN_ENCHANTS = {
    -- Weapons
    [1900] = { name = "Crusader", category = "Weapon", slotHint = "Weapon" },
    [803]  = { name = "Fiery Weapon", category = "Weapon", slotHint = "Weapon" },
    [1894] = { name = "Icy Weapon", category = "Weapon", slotHint = "Weapon" },
    [1898] = { name = "Lifestealing", category = "Weapon", slotHint = "Weapon" },
    [1899] = { name = "Unholy Weapon", category = "Weapon", slotHint = "Weapon" },
    [2504] = { name = "+30 Spell Power", category = "Weapon", slotHint = "Weapon" },
    [2505] = { name = "+55 Healing Spells", category = "Weapon", slotHint = "Weapon" },
    [2563] = { name = "+15 Strength", category = "Weapon", slotHint = "Weapon" },
    [2564] = { name = "+15 Agility", category = "Weapon", slotHint = "Weapon" },
    [2646] = { name = "+25 Agility", category = "Weapon", slotHint = "2H Weapon" },
    [2567] = { name = "+20 Spirit", category = "Weapon", slotHint = "Weapon" },
    [2568] = { name = "+22 Intellect", category = "Weapon", slotHint = "Weapon" },
    [1897] = { name = "+5 Weapon Damage", category = "Weapon", slotHint = "Weapon" },
    [1896] = { name = "+9 Weapon Damage", category = "Weapon", slotHint = "2H Weapon" },
    [853]  = { name = "+6 Beastslaying", category = "Weapon", slotHint = "Weapon" },
    [854]  = { name = "+6 Elemental Slayer", category = "Weapon", slotHint = "Weapon" },
    [37]   = { name = "Steel Weapon Chain", category = "Weapon", slotHint = "Weapon" },
    [34]   = { name = "Iron Counterweight", category = "Weapon", slotHint = "2H Weapon" },

    -- Ranged / Scopes
    [32]   = { name = "Scope (+2 Damage)", category = "Ranged", slotHint = "Ranged" },
    [33]   = { name = "Scope (+3 Damage)", category = "Ranged", slotHint = "Ranged" },
    [663]  = { name = "Scope (+5 Damage)", category = "Ranged", slotHint = "Ranged" },
    [664]  = { name = "Scope (+7 Damage)", category = "Ranged", slotHint = "Ranged" },
    [2523] = { name = "Biznicks 247x128 Accurascope", category = "Ranged", slotHint = "Ranged" },

    -- Chest
    [1891] = { name = "+4 All Stats", category = "Armor", slotHint = "Chest" },
    [928]  = { name = "+3 All Stats", category = "Armor", slotHint = "Chest" },
    [1892] = { name = "+100 Health", category = "Armor", slotHint = "Chest" },
    [908]  = { name = "+50 Health", category = "Armor", slotHint = "Chest" },

    -- Bracer
    [1885] = { name = "+9 Strength", category = "Armor", slotHint = "Wrist" },
    [1886] = { name = "+9 Stamina", category = "Armor", slotHint = "Wrist" },
    [1883] = { name = "+7 Intellect", category = "Armor", slotHint = "Wrist" },
    [1884] = { name = "+9 Spirit", category = "Armor", slotHint = "Wrist" },
    [852]  = { name = "+5 Stamina", category = "Armor", slotHint = "Wrist" },
    [2503] = { name = "+3 Defense", category = "Armor", slotHint = "Wrist" },

    -- Gloves & Boots
    [1887] = { name = "+7 Agility", category = "Armor", slotHint = "Hands / Feet" },
    [904]  = { name = "+5 Agility", category = "Armor", slotHint = "Hands / Feet" },
    [931]  = { name = "+1% Haste", category = "Armor", slotHint = "Hands" },
    [2613] = { name = "+2% Threat", category = "Armor", slotHint = "Hands" },
    [2614] = { name = "+20 Shadow Spell Damage", category = "Armor", slotHint = "Hands" },
    [2615] = { name = "+20 Frost Spell Damage", category = "Armor", slotHint = "Hands" },
    [2616] = { name = "+20 Fire Spell Damage", category = "Armor", slotHint = "Hands" },
    [2617] = { name = "+30 Healing Spells", category = "Armor", slotHint = "Hands" },
    [911]  = { name = "Minor Speed Increase", category = "Armor", slotHint = "Feet" },
    [929]  = { name = "+7 Stamina", category = "Armor", slotHint = "Feet / Shield" },
    [930]  = { name = "Mithril Spurs", category = "Armor", slotHint = "Feet" },

    -- Cloak & Shoulders
    [1889] = { name = "+70 Armor", category = "Armor", slotHint = "Back" },
    [1888] = { name = "+5 All Resistances", category = "Armor", slotHint = "Back" },
    [2621] = { name = "Subtlety (2% Reduced Threat)", category = "Armor", slotHint = "Back" },
    [2622] = { name = "+1% Dodge", category = "Armor", slotHint = "Back" },
    [2483] = { name = "+5 Fire Resistance", category = "Armor", slotHint = "Shoulder" },
    [2484] = { name = "+5 Frost Resistance", category = "Armor", slotHint = "Shoulder" },
    [2485] = { name = "+5 Arcane Resistance", category = "Armor", slotHint = "Shoulder" },
    [2486] = { name = "+5 Nature Resistance", category = "Armor", slotHint = "Shoulder" },
    [2487] = { name = "+5 Shadow Resistance", category = "Armor", slotHint = "Shoulder" },
    [2488] = { name = "+5 All Resistances (Shoulder)", category = "Armor", slotHint = "Shoulder" },
}

local DEFAULT_SETTINGS = {
    soundOnFinish = true,
    soundOnTargetMatch = false,
    onlyBuyout = false,
    minQuality = 0,
    minLevel = 0,
    maxLevel = 60,
    maxBuyoutGold = 0,
    sortColumn = "buyout",
    sortAscending = true,
    autoLearnEnchants = true,
    debug = false,
}

Database.BUILTIN_ENCHANTS = BUILTIN_ENCHANTS
Database.DEFAULT_SETTINGS = DEFAULT_SETTINGS

local function normalizeEnchantId(enchantId)
    local id = Compat.SafeNumber(tonumber(enchantId))
    if not id then
        return nil
    end
    id = math.floor(id)
    if id <= 0 then
        return nil
    end
    return id
end

local function sanitizeLearnedTable(tbl)
    if type(tbl) ~= "table" then
        return {}
    end
    local clean = {}
    for rawKey, entry in pairs(tbl) do
        local id = normalizeEnchantId(rawKey)
        if id and type(entry) == "table" then
            local name = Compat.CleanText(entry.name)
            if name ~= "" then
                clean[id] = {
                    name = name,
                    firstSeen = Compat.SafeNumber(entry.firstSeen) or Compat.Now(),
                    lastSeen = Compat.SafeNumber(entry.lastSeen) or Compat.Now(),
                    seenCount = math.max(1, math.floor(Compat.SafeNumber(entry.seenCount) or 1)),
                    source = Compat.SafeString(entry.source) or "tooltip",
                    locale = Compat.SafeString(entry.locale) or Compat.GetLocale(),
                }
            end
        end
    end
    return clean
end

local function sanitizeFavoritesTable(tbl)
    if type(tbl) ~= "table" then
        return {}
    end
    local clean = {}
    for rawKey, enabled in pairs(tbl) do
        local id = normalizeEnchantId(rawKey)
        if id and enabled == true then
            clean[id] = true
        end
    end
    return clean
end

local function sanitizePresets(tbl)
    if type(tbl) ~= "table" then
        return {}
    end
    local clean = {}
    for name, preset in pairs(tbl) do
        local cleanName = Compat.CleanText(name)
        if cleanName ~= "" and type(preset) == "table" then
            clean[cleanName] = preset
        end
    end
    return clean
end

function Database:Init()
    if type(EnchantedGearFinderDB) ~= "table" then
        EnchantedGearFinderDB = {}
    end
    local db = EnchantedGearFinderDB

    db.version = DB_VERSION

    if type(db.settings) ~= "table" then
        db.settings = {}
    end
    for key, defaultValue in pairs(DEFAULT_SETTINGS) do
        if type(db.settings[key]) ~= type(defaultValue) then
            db.settings[key] = defaultValue
        end
    end

    db.learnedEnchants = sanitizeLearnedTable(db.learnedEnchants)
    db.favoriteEnchants = sanitizeFavoritesTable(db.favoriteEnchants)
    db.presets = sanitizePresets(db.presets)

    if type(db.ui) ~= "table" then
        db.ui = {}
    end

    self.db = db
    self.sessionNew = {}
    return db
end

function Database:EnsureInit()
    if not self.db then
        self:Init()
    end
    return self.db
end

function Database:GetSetting(key)
    local db = self:EnsureInit()
    local val = db.settings[key]
    if val == nil then
        return DEFAULT_SETTINGS[key]
    end
    return val
end

function Database:SetSetting(key, value)
    local db = self:EnsureInit()
    local defaultValue = DEFAULT_SETTINGS[key]
    if defaultValue ~= nil and type(value) ~= type(defaultValue) then
        return false
    end
    db.settings[key] = value
    return true
end

function Database:GetBuiltinEnchant(enchantId)
    local id = normalizeEnchantId(enchantId)
    if not id then
        return nil
    end
    return BUILTIN_ENCHANTS[id]
end

function Database:GetLearnedEnchant(enchantId)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    if not id then
        return nil
    end
    return db.learnedEnchants[id]
end

function Database:IsSessionNew(enchantId)
    local id = normalizeEnchantId(enchantId)
    return id ~= nil and self.sessionNew and self.sessionNew[id] == true or false
end

function Database:IsFavoriteEnchant(enchantId)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    return id ~= nil and db.favoriteEnchants[id] == true or false
end

function Database:ToggleFavoriteEnchant(enchantId)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    if not id then
        return false
    end
    if db.favoriteEnchants[id] then
        db.favoriteEnchants[id] = nil
        return false
    end
    db.favoriteEnchants[id] = true
    return true
end

function Database:RecordLearnedEnchant(enchantId, rawName, source)
    local db = self:EnsureInit()
    local id = normalizeEnchantId(enchantId)
    local name = Compat.CleanText(rawName)
    if not id or name == "" then
        return nil, false
    end

    local now = Compat.Now()
    local existing = db.learnedEnchants[id]
    local isBuiltin = BUILTIN_ENCHANTS[id] ~= nil
    local wasNewlyDiscovered = false

    if existing then
        existing.name = name
        existing.lastSeen = now
        existing.seenCount = (Compat.SafeNumber(existing.seenCount) or 0) + 1
        existing.locale = Compat.GetLocale()
        if source then
            existing.source = source
        end
        return existing, false
    end

    local entry = {
        name = name,
        firstSeen = now,
        lastSeen = now,
        seenCount = 1,
        source = source or "tooltip",
        locale = Compat.GetLocale(),
    }
    db.learnedEnchants[id] = entry

    if not isBuiltin then
        self.sessionNew[id] = true
        wasNewlyDiscovered = true
    end

    return entry, wasNewlyDiscovered
end

function Database:GetEnchantInfo(enchantId)
    local id = normalizeEnchantId(enchantId)
    if not id then
        return nil
    end
    local builtin = self:GetBuiltinEnchant(id)
    local learned = self:GetLearnedEnchant(id)
    if not builtin and not learned then
        return nil
    end

    local displayName = (learned and learned.name) or (builtin and builtin.name)
    return {
        id = id,
        name = displayName,
        builtinName = builtin and builtin.name or nil,
        learnedName = learned and learned.name or nil,
        category = builtin and builtin.category or "Discovered",
        slotHint = builtin and builtin.slotHint or nil,
        isBuiltin = builtin ~= nil,
        isLearned = learned ~= nil,
        isCustom = (learned ~= nil) and (builtin == nil),
        isNew = self:IsSessionNew(id),
        isFavorite = self:IsFavoriteEnchant(id),
        seenCount = learned and learned.seenCount or 0,
    }
end

function Database:GetAllEnchants()
    local db = self:EnsureInit()
    local seen = {}
    local list = {}

    for id in pairs(BUILTIN_ENCHANTS) do
        seen[id] = true
        list[#list + 1] = self:GetEnchantInfo(id)
    end
    for id in pairs(db.learnedEnchants) do
        if not seen[id] then
            seen[id] = true
            list[#list + 1] = self:GetEnchantInfo(id)
        end
    end

    table.sort(list, function(a, b)
        if a.isFavorite ~= b.isFavorite then
            return a.isFavorite == true
        end
        if a.isNew ~= b.isNew then
            return a.isNew == true
        end
        local an, bn = a.name:lower(), b.name:lower()
        if an ~= bn then
            return an < bn
        end
        return a.id < b.id
    end)

    return list
end

function Database:GetCatalogStats()
    local db = self:EnsureInit()
    local builtinCount = 0
    local learnedCount = 0
    local customLearnedCount = 0
    local sessionNewCount = 0
    local favoriteCount = 0
    local presetCount = 0

    for _ in pairs(BUILTIN_ENCHANTS) do
        builtinCount = builtinCount + 1
    end
    for id in pairs(db.learnedEnchants) do
        learnedCount = learnedCount + 1
        if not BUILTIN_ENCHANTS[id] then
            customLearnedCount = customLearnedCount + 1
        end
    end
    for _ in pairs(self.sessionNew or {}) do
        sessionNewCount = sessionNewCount + 1
    end
    for _ in pairs(db.favoriteEnchants) do
        favoriteCount = favoriteCount + 1
    end
    for _ in pairs(db.presets) do
        presetCount = presetCount + 1
    end

    return {
        builtinCount = builtinCount,
        learnedCount = learnedCount,
        customLearnedCount = customLearnedCount,
        totalUniqueCount = builtinCount + customLearnedCount,
        sessionNewCount = sessionNewCount,
        favoriteCount = favoriteCount,
        presetCount = presetCount,
    }
end

function Database:SavePreset(name, filters)
    local db = self:EnsureInit()
    local cleanName = Compat.CleanText(name)
    if cleanName == "" or type(filters) ~= "table" then
        return false
    end

    local enchantIds = {}
    if type(filters.enchantIds) == "table" then
        for rawId, enabled in pairs(filters.enchantIds) do
            local id = normalizeEnchantId(rawId)
            if id and enabled then
                enchantIds[id] = true
            end
        end
    end

    db.presets[cleanName] = {
        name = cleanName,
        savedAt = Compat.Now(),
        anyEnchant = filters.anyEnchant == true,
        enchantIds = enchantIds,
        textQuery = Compat.CleanText(filters.textQuery or ""),
        classFilter = filters.classFilter,
        subClassFilter = filters.subClassFilter,
        slotFilter = filters.slotFilter,
        minLevel = Compat.SafeNumber(filters.minLevel) or 0,
        maxLevel = Compat.SafeNumber(filters.maxLevel) or 60,
        minQuality = Compat.SafeNumber(filters.minQuality) or 0,
        maxBuyoutGold = Compat.SafeNumber(filters.maxBuyoutGold) or 0,
        onlyBuyout = filters.onlyBuyout == true,
    }
    return true
end

function Database:DeletePreset(name)
    local db = self:EnsureInit()
    local cleanName = Compat.CleanText(name)
    if cleanName == "" or not db.presets[cleanName] then
        return false
    end
    db.presets[cleanName] = nil
    return true
end

function Database:GetPreset(name)
    local db = self:EnsureInit()
    local cleanName = Compat.CleanText(name)
    return db.presets[cleanName]
end

function Database:GetPresets()
    local db = self:EnsureInit()
    local list = {}
    for _, preset in pairs(db.presets) do
        list[#list + 1] = preset
    end
    table.sort(list, function(a, b)
        return (a.name or ""):lower() < (b.name or ""):lower()
    end)
    return list
end

function Database:ResetLearnedCache()
    local db = self:EnsureInit()
    db.learnedEnchants = {}
    self.sessionNew = {}
end

function Database:ResetUI()
    local db = self:EnsureInit()
    db.ui = {}
end
