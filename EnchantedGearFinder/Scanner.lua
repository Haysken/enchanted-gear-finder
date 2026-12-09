local _, ns = ...

local Compat = ns.Compat
local Database = ns.Database
local EnchantParser = ns.EnchantParser

local Scanner = {}
ns.Scanner = Scanner

local type = type
local pairs = pairs
local ipairs = ipairs
local tonumber = tonumber
local tostring = tostring
local pcall = pcall
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_ceil = math.ceil
local math_huge = math.huge
local string_format = string.format

Scanner.STATE = {
    IDLE = "IDLE",
    SCANNING = "SCANNING",
    PAUSED = "PAUSED",
    DONE = "DONE",
}

Scanner.CLASS_WEAPON = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
Scanner.CLASS_ARMOR = (Enum and Enum.ItemClass and Enum.ItemClass.Armor) or 4

-- Conservative throttle parameters for WoW Forever 16001 C_AuctionHouse.
local REQUEST_LIMIT = 75
local REQUEST_WINDOW = 60.5
local RESPONSE_TIMEOUT = 25.0
local KEY_CACHE_TIMEOUT = 3.0
local LISTING_RETRY_TIMEOUT = 1.5
local TICK_INTERVAL = 0.05
local MAX_EMPTY_RETRIES = 2
local MAX_STALLED_PAGES = 2
local MAX_REQUEST_RETRIES = 2
local BROWSE_BATCH_SIZE = 100
local LISTING_BATCH_SIZE = 40
local MATCH_SOUND_COOLDOWN = 2.0

-- Verified InventoryType IDs for WoW Forever 16001 C_AuctionHouse.SendBrowseQuery itemClassFilters.
local SLOT_DEFINITIONS = {
    { key = "INVTYPE_HEAD",           types = { 1 },      label = "Head",              defaultClass = 4 },
    { key = "INVTYPE_NECK",           types = { 2 },      label = "Neck",              defaultClass = 4 },
    { key = "INVTYPE_SHOULDER",       types = { 3 },      label = "Shoulder",          defaultClass = 4 },
    { key = "INVTYPE_CLOAK",          types = { 16 },     label = "Back",              defaultClass = 4 },
    { key = "INVTYPE_CHEST",          types = { 5, 20 },  label = "Chest",             defaultClass = 4 },
    { key = "INVTYPE_WRIST",          types = { 9 },      label = "Wrist",             defaultClass = 4 },
    { key = "INVTYPE_HAND",           types = { 10 },     label = "Hands",             defaultClass = 4 },
    { key = "INVTYPE_WAIST",          types = { 6 },      label = "Waist",             defaultClass = 4 },
    { key = "INVTYPE_LEGS",           types = { 7 },      label = "Legs",              defaultClass = 4 },
    { key = "INVTYPE_FEET",           types = { 8 },      label = "Feet",              defaultClass = 4 },
    { key = "INVTYPE_FINGER",         types = { 11 },     label = "Finger",            defaultClass = 4 },
    { key = "INVTYPE_TRINKET",        types = { 12 },     label = "Trinket",           defaultClass = 4 },
    { key = "INVTYPE_SHIELD",         types = { 14 },     label = "Shield",            defaultClass = 4 },
    { key = "INVTYPE_HOLDABLE",       types = { 23 },     label = "Held In Off-Hand",  defaultClass = 4 },
    { key = "INVTYPE_WEAPON",         types = { 13 },     label = "One-Hand",          defaultClass = 2 },
    { key = "INVTYPE_WEAPONMAINHAND", types = { 21 },     label = "Main Hand",         defaultClass = 2 },
    { key = "INVTYPE_WEAPONOFFHAND",  types = { 22 },     label = "Off Hand",          defaultClass = 2 },
    { key = "INVTYPE_2HWEAPON",       types = { 17 },     label = "Two-Hand",          defaultClass = 2 },
    { key = "INVTYPE_RANGED",         types = { 15, 26 }, label = "Ranged",            defaultClass = 2 },
    { key = "INVTYPE_THROWN",         types = { 25 },     label = "Thrown",            defaultClass = 2 },
    { key = "INVTYPE_RELIC",          types = { 28 },     label = "Relic",             defaultClass = 4 },
}

local SLOT_BY_KEY = {}
for _, def in ipairs(SLOT_DEFINITIONS) do
    SLOT_BY_KEY[def.key] = def
end

local FALLBACK_WEAPON_SUBCLASSES = {
    { id = 0,  label = "One-Handed Axes" },
    { id = 1,  label = "Two-Handed Axes" },
    { id = 2,  label = "Bows" },
    { id = 3,  label = "Guns" },
    { id = 4,  label = "One-Handed Maces" },
    { id = 5,  label = "Two-Handed Maces" },
    { id = 6,  label = "Polearms" },
    { id = 7,  label = "One-Handed Swords" },
    { id = 8,  label = "Two-Handed Swords" },
    { id = 10, label = "Staves" },
    { id = 13, label = "Fist Weapons" },
    { id = 15, label = "Daggers" },
    { id = 16, label = "Thrown" },
    { id = 18, label = "Crossbows" },
    { id = 19, label = "Wands" },
    { id = 20, label = "Fishing Poles" },
}

local FALLBACK_ARMOR_SUBCLASSES = {
    { id = 1, label = "Cloth" },
    { id = 2, label = "Leather" },
    { id = 3, label = "Mail" },
    { id = 4, label = "Plate" },
    { id = 6, label = "Shields" },
    { id = 0, label = "Miscellaneous" },
}

local AH_MUTATING_QUERIES = {
    "SendBrowseQuery",
    "RequestMoreBrowseResults",
    "SendSearchQuery",
    "SendSellSearchQuery",
    "RequestMoreItemSearchResults",
    "RequestMoreCommoditySearchResults",
    "ReplicateItems",
    "SearchForFavorites",
    "SearchForItemKeys",
    "RefreshItemSearchResults",
    "RefreshCommoditySearchResults",
}

local REQUIRED_AH_METHODS = {
    "SendBrowseQuery",
    "GetBrowseResults",
    "HasFullBrowseResults",
    "RequestMoreBrowseResults",
    "SendSearchQuery",
    "GetItemKeyInfo",
    "HasSearchResults",
    "GetNumItemSearchResults",
    "GetItemSearchResultInfo",
    "HasFullItemSearchResults",
    "RequestMoreItemSearchResults",
    "IsThrottledMessageSystemReady",
}

local function isInteger(value)
    local num = Compat.SafeNumber(value)
    return num ~= nil and num == math_floor(num)
end

function Scanner.NormalizeEquipLoc(equipLoc)
    local loc = Compat.SafeString(equipLoc)
    if not loc or loc == "" then
        return ""
    end
    if loc == "INVTYPE_ROBE" then
        return "INVTYPE_CHEST"
    end
    if loc == "INVTYPE_RANGEDRIGHT" then
        return "INVTYPE_RANGED"
    end
    return loc
end

function Scanner.GetSlotLabel(equipLoc)
    local loc = Scanner.NormalizeEquipLoc(equipLoc)
    if loc == "" then
        return ""
    end
    local localized = _G and Compat.SafeString(_G[loc])
    if localized and localized ~= "" then
        return localized
    end
    local def = SLOT_BY_KEY[loc]
    if def then
        return def.label
    end
    return loc
end

function Scanner.GetSlotOptions()
    local list = {}
    for _, def in ipairs(SLOT_DEFINITIONS) do
        list[#list + 1] = {
            key = def.key,
            label = Scanner.GetSlotLabel(def.key),
            defaultClass = def.defaultClass,
        }
    end
    return list
end

local function buildSubClassOptions(classID, fallbackList)
    local fallbackMap = {}
    for _, entry in ipairs(fallbackList) do
        fallbackMap[entry.id] = entry.label
    end

    local rawSubClasses = C_AuctionHouse and Compat.SafeTable(Compat.SafeCall(C_AuctionHouse.GetAuctionItemSubClasses, classID))
    local ids = {}
    if rawSubClasses and #rawSubClasses > 0 then
        for _, id in ipairs(rawSubClasses) do
            if isInteger(id) then
                ids[#ids + 1] = id
            end
        end
    else
        for _, entry in ipairs(fallbackList) do
            ids[#ids + 1] = entry.id
        end
    end

    local options = {}
    local seen = {}
    for _, id in ipairs(ids) do
        if not seen[id] then
            seen[id] = true
            local label = Compat.GetItemSubClassInfo(classID, id) or fallbackMap[id]
            if label and label ~= "" then
                options[#options + 1] = {
                    classID = classID,
                    subClassID = id,
                    label = label,
                }
            end
        end
    end
    return options
end

function Scanner.GetWeaponSubClasses()
    return buildSubClassOptions(Scanner.CLASS_WEAPON, FALLBACK_WEAPON_SUBCLASSES)
end

function Scanner.GetArmorSubClasses()
    return buildSubClassOptions(Scanner.CLASS_ARMOR, FALLBACK_ARMOR_SUBCLASSES)
end

function Scanner.ItemKeyToString(itemKey)
    local key = Compat.SafeTable(itemKey)
    if not key or not isInteger(key.itemID) or key.itemID <= 0 then
        return nil
    end
    local itemLevel = key.itemLevel or 0
    local itemSuffix = key.itemSuffix or 0
    local speciesID = key.battlePetSpeciesID or 0
    if not (isInteger(itemLevel) and isInteger(itemSuffix) and isInteger(speciesID)) then
        return nil
    end
    return string_format("%d:%d:%d:%d", key.itemID, itemLevel, itemSuffix, speciesID)
end

function Scanner.CopyItemKey(itemKey)
    if not Scanner.ItemKeyToString(itemKey) then
        return nil
    end
    return {
        itemID = itemKey.itemID,
        itemLevel = itemKey.itemLevel or 0,
        itemSuffix = itemKey.itemSuffix or 0,
        battlePetSpeciesID = itemKey.battlePetSpeciesID or 0,
    }
end

local function buildQualityFilters(minQuality)
    local q = Compat.SafeNumber(minQuality) or 0
    if q <= 0 then
        return {}
    end
    local ahFilter = Enum and Enum.AuctionHouseFilter
    if not ahFilter then
        return {}
    end
    local map = {
        [0] = ahFilter.PoorQuality,
        [1] = ahFilter.CommonQuality,
        [2] = ahFilter.UncommonQuality,
        [3] = ahFilter.RareQuality,
        [4] = ahFilter.EpicQuality,
        [5] = ahFilter.LegendaryQuality,
    }
    local filters = {}
    for level = math_floor(q), 5 do
        if map[level] ~= nil then
            filters[#filters + 1] = map[level]
        end
    end
    return filters
end

-- Builds a server-optimized C_AuctionHouse.SendBrowseQuery payload.
-- Always restricts to Equipment (Weapons=2 / Armor=4) so consumables & trade goods are skipped on the server.
function Scanner.BuildBrowseQuery(filterConfig)
    local cfg = type(filterConfig) == "table" and filterConfig or {}

    local classFilter = cfg.classFilter
    if classFilter == "weapon" then
        classFilter = Scanner.CLASS_WEAPON
    elseif classFilter == "armor" then
        classFilter = Scanner.CLASS_ARMOR
    elseif classFilter ~= nil and classFilter ~= "" then
        classFilter = Compat.SafeNumber(tonumber(classFilter))
    else
        classFilter = nil
    end

    local subClassFilter = nil
    if cfg.subClassFilter ~= nil and cfg.subClassFilter ~= "" then
        subClassFilter = Compat.SafeNumber(tonumber(cfg.subClassFilter))
    end

    local slotKey = Scanner.NormalizeEquipLoc(cfg.slotFilter)
    local slotDef = slotKey ~= "" and SLOT_BY_KEY[slotKey] or nil

    local baseClasses = {}
    if classFilter == Scanner.CLASS_WEAPON or classFilter == Scanner.CLASS_ARMOR then
        local entry = { classID = classFilter }
        if subClassFilter ~= nil then
            entry.subClassID = subClassFilter
        end
        baseClasses[1] = entry
    elseif slotDef then
        baseClasses[1] = { classID = slotDef.defaultClass }
    else
        baseClasses[1] = { classID = Scanner.CLASS_WEAPON }
        baseClasses[2] = { classID = Scanner.CLASS_ARMOR }
    end

    local itemClassFilters = {}
    if slotDef and slotDef.types then
        for _, base in ipairs(baseClasses) do
            for _, invType in ipairs(slotDef.types) do
                local f = { classID = base.classID, inventoryType = invType }
                if base.subClassID ~= nil then
                    f.subClassID = base.subClassID
                end
                itemClassFilters[#itemClassFilters + 1] = f
            end
        end
    else
        itemClassFilters = baseClasses
    end

    local minLevel = math_max(0, math_floor(Compat.SafeNumber(tonumber(cfg.minLevel)) or 0))
    local maxLevel = math_max(0, math_floor(Compat.SafeNumber(tonumber(cfg.maxLevel)) or 0))
    if maxLevel > 0 and minLevel > maxLevel then
        minLevel = maxLevel
    end

    local query = {
        searchString = "",
        sorts = {},
        filters = buildQualityFilters(cfg.minQuality),
        itemClassFilters = itemClassFilters,
    }
    if minLevel > 0 then
        query.minLevel = minLevel
    end
    if maxLevel > 0 then
        query.maxLevel = maxLevel
    end

    return query
end

-- Runtime state initialization
Scanner.state = Scanner.STATE.IDLE
Scanner.subPhase = nil
Scanner.generation = 0
Scanner.requestTimes = {}
Scanner.listeners = {}
Scanner.results = {}
Scanner.resultsByAuctionID = {}
Scanner.seenAuctionIDs = {}
Scanner.pendingHydrationByItemID = {}
Scanner.statusMessage = "Pronto para escanear."
Scanner.stats = {
    browsePages = 0,
    browseTotalGroups = 0,
    groupsProcessed = 0,
    groupsSkippedCommodity = 0,
    groupsUnresolved = 0,
    listingsInspected = 0,
    enchantedFound = 0,
    targetMatchesFound = 0,
    startedAt = 0,
    finishedAt = 0,
}

function Scanner:IsSupported()
    if not C_AuctionHouse then
        return false, "API C_AuctionHouse não disponível neste cliente."
    end
    for _, method in ipairs(REQUIRED_AH_METHODS) do
        if type(C_AuctionHouse[method]) ~= "function" then
            return false, "Método ausente em C_AuctionHouse: " .. method
        end
    end
    return true
end

function Scanner:AddListener(key, fn)
    if type(key) == "string" and type(fn) == "function" then
        self.listeners[key] = fn
    end
end

function Scanner:RemoveListener(key)
    self.listeners[key] = nil
end

function Scanner:Emit(eventType, payload)
    for key, fn in pairs(self.listeners) do
        local ok, err = pcall(fn, eventType, payload)
        if not ok then
            ns:Debug("Erro no listener do Scanner (" .. tostring(key) .. "): " .. tostring(err))
        end
    end
end

function Scanner:SetStatus(message)
    self.statusMessage = tostring(message or "")
    self:Emit("PROGRESS", self:GetProgress())
end

function Scanner:PruneRequestWindow()
    local now = Compat.GetTime()
    local recent = {}
    for _, ts in ipairs(self.requestTimes) do
        if now - ts < REQUEST_WINDOW then
            recent[#recent + 1] = ts
        end
    end
    self.requestTimes = recent
    return recent
end

function Scanner:RecordRequest()
    local recent = self:PruneRequestWindow()
    recent[#recent + 1] = Compat.GetTime()
    self.requestTimes = recent
end

function Scanner:CanSendNow()
    local recent = self:PruneRequestWindow()
    if #recent >= REQUEST_LIMIT then
        return false, "rate_limit"
    end
    if not (C_AuctionHouse and type(C_AuctionHouse.IsThrottledMessageSystemReady) == "function") then
        return false, "no_api"
    end
    if C_AuctionHouse.IsThrottledMessageSystemReady() ~= true then
        return false, "throttled"
    end
    return true, nil
end

function Scanner:GetThrottleWaitSeconds()
    local recent = self:PruneRequestWindow()
    if #recent >= REQUEST_LIMIT and recent[1] then
        return math_max(0, math_ceil(recent[1] + REQUEST_WINDOW - Compat.GetTime()))
    end
    return 0
end

function Scanner:GetProgress()
    local st = self.stats
    local totalGroups = st.browseTotalGroups or 0
    local processed = st.groupsProcessed or 0
    local percent = 0
    if self.state == Scanner.STATE.DONE then
        percent = 1
    elseif totalGroups > 0 then
        -- Reserve first 10% for browse phase and remaining 90% for item groups.
        local browseDone = self.browseFull == true
        local base = browseDone and 0.10 or 0.05
        percent = math_min(0.99, base + 0.90 * (processed / totalGroups))
    elseif self.state == Scanner.STATE.SCANNING then
        percent = 0.03
    end

    local etaSeconds = nil
    if self.state == Scanner.STATE.SCANNING and totalGroups > 0 and processed > 0 and self.itemsStartedAt then
        local elapsed = math_max(0.1, Compat.GetTime() - self.itemsStartedAt)
        local remaining = math_max(0, totalGroups - processed)
        local secPerGroup = math_max(REQUEST_WINDOW / REQUEST_LIMIT, elapsed / processed)
        etaSeconds = math_ceil(math_max(remaining * secPerGroup, self:GetThrottleWaitSeconds()))
    end

    return {
        state = self.state,
        subPhase = self.subPhase,
        browsePages = st.browsePages,
        totalGroups = totalGroups,
        groupsProcessed = processed,
        groupsSkippedCommodity = st.groupsSkippedCommodity,
        groupsUnresolved = st.groupsUnresolved,
        listingsInspected = st.listingsInspected,
        enchantedFound = st.enchantedFound,
        targetMatchesFound = st.targetMatchesFound,
        percent = percent,
        etaSeconds = etaSeconds,
        throttleWait = self:GetThrottleWaitSeconds(),
        message = self.statusMessage,
    }
end

function Scanner:GetResults()
    return self.results
end

function Scanner:ClearResults()
    self.results = {}
    self.resultsByAuctionID = {}
    self.seenAuctionIDs = {}
    self.pendingHydrationByItemID = {}
    self.stats.enchantedFound = 0
    self.stats.targetMatchesFound = 0
    self:Emit("RESULTS_CHANGED", self.results)
end

local function resetRunState(self)
    self.browseKeys = {}
    self.browseKeySeen = {}
    self.browseReadIndex = 1
    self.browseFull = false
    self.rawBrowse = nil
    self.lastBrowseCount = -1
    self.browseStalled = 0

    self.groupIndex = 0
    self.currentKey = nil
    self.currentKeyStr = nil
    self.currentKeyInfo = nil
    self.keyCacheDeadline = nil

    self.itemCount = 0
    self.itemFull = false
    self.lastItemCount = -1
    self.itemStalled = 0
    self.emptyRetries = 0
    self.itemReadIndex = 1
    self.pendingListings = {}
    self.nextPendingListings = {}
    self.listingRetryDeadline = nil

    self.awaiting = nil
    self.requestRetries = 0
    self.responseDeadline = nil
    self.itemsStartedAt = nil
    self.lastMatchSoundAt = -100
end

function Scanner:CanStart()
    if Compat.InCombat() then
        return false, "Scan disponível apenas fora de combate."
    end
    if not Compat.IsAHOpen() then
        return false, "Abra a Auction House para iniciar o scan."
    end
    local ok, reason = self:IsSupported()
    if not ok then
        return false, reason
    end
    if self.state == Scanner.STATE.SCANNING then
        return false, "Um scan já está em andamento."
    end
    return true, nil
end

function Scanner:AttachHooks()
    if self.hooksAttached then
        return
    end
    self.hooksAttached = true

    if C_AuctionHouse and type(hooksecurefunc) == "function" then
        for _, method in ipairs(AH_MUTATING_QUERIES) do
            if type(C_AuctionHouse[method]) == "function" then
                hooksecurefunc(C_AuctionHouse, method, function()
                    self:RecordRequest()
                    if self.state == Scanner.STATE.SCANNING and not self.isSending then
                        local gen = self.generation
                        Compat.After(0, function()
                            if self.state == Scanner.STATE.SCANNING and self.generation == gen then
                                self:Pause("Scan pausado: outra busca foi iniciada na AH.")
                            end
                        end)
                    end
                end)
            end
        end
    end

    if ns.RegisterEventHandler then
        local events = {
            "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
            "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
            "AUCTION_HOUSE_BROWSE_FAILURE",
            "ITEM_SEARCH_RESULTS_UPDATED",
            "ITEM_SEARCH_RESULTS_ADDED",
            "ITEM_KEY_ITEM_INFO_RECEIVED",
            "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
            "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
            "AUCTION_HOUSE_CLOSED",
            "PLAYER_REGEN_DISABLED",
            "PLAYER_ENTERING_WORLD",
            "GET_ITEM_INFO_RECEIVED",
        }
        for _, ev in ipairs(events) do
            ns:RegisterEventHandler(ev, "Scanner", function(...)
                self:OnEvent(ev, ...)
            end)
        end
    end
end

function Scanner:ScheduleTick()
    local gen = self.generation
    Compat.After(TICK_INTERVAL, function()
        if self.state ~= Scanner.STATE.SCANNING or self.generation ~= gen then
            return
        end
        self:Tick()
        if self.state == Scanner.STATE.SCANNING and self.generation == gen then
            self:ScheduleTick()
        end
    end)
end

function Scanner:Start(filterConfig)
    local ready, reason = self:CanStart()
    if not ready then
        self:SetStatus(reason)
        return false, reason
    end

    self:AttachHooks()
    self.generation = self.generation + 1
    self.filterConfig = Compat.CopyShallow(filterConfig or {})
    self.browseQuery = Scanner.BuildBrowseQuery(self.filterConfig)

    resetRunState(self)
    self.results = {}
    self.resultsByAuctionID = {}
    self.seenAuctionIDs = {}
    self.pendingHydrationByItemID = {}
    self.stats = {
        browsePages = 0,
        browseTotalGroups = 0,
        groupsProcessed = 0,
        groupsSkippedCommodity = 0,
        groupsUnresolved = 0,
        listingsInspected = 0,
        enchantedFound = 0,
        targetMatchesFound = 0,
        startedAt = Compat.GetTime(),
        finishedAt = 0,
    }

    self.state = Scanner.STATE.SCANNING
    self.subPhase = "BROWSE_SEND"
    self:Emit("STATE_CHANGED", self.state)
    self:Emit("RESULTS_CHANGED", self.results)
    self:SetStatus("Consultando grupos de equipamentos na AH...")

    self:Tick()
    if self.state == Scanner.STATE.SCANNING then
        self:ScheduleTick()
    end
    return true
end

function Scanner:Pause(reason)
    if self.state ~= Scanner.STATE.SCANNING then
        return false
    end
    self.generation = self.generation + 1
    self.state = Scanner.STATE.PAUSED

    -- If paused while waiting for a server response, rewind to send state so Resume retries cleanly.
    if self.subPhase == "BROWSE_WAIT" then
        self.subPhase = self.stats.browsePages > 0 and "BROWSE_MORE_SEND" or "BROWSE_SEND"
        self.awaiting = nil
    elseif self.subPhase == "ITEM_WAIT" then
        self.subPhase = self.itemCount > 0 and "ITEM_MORE_SEND" or "ITEM_SEND"
        self.awaiting = nil
    end

    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus(reason or "Scan pausado.")
    return true
end

function Scanner:Resume()
    if self.state ~= Scanner.STATE.PAUSED then
        return false, "O scan não está pausado."
    end
    if Compat.InCombat() then
        return false, "Não é possível retomar durante combate."
    end
    if not Compat.IsAHOpen() then
        return false, "Abra a Auction House para retomar o scan."
    end

    self.generation = self.generation + 1
    self.state = Scanner.STATE.SCANNING
    self.requestRetries = 0
    if not self.subPhase then
        self.subPhase = "BROWSE_SEND"
    end

    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus("Retomando scan...")
    self:Tick()
    if self.state == Scanner.STATE.SCANNING then
        self:ScheduleTick()
    end
    return true
end

function Scanner:Cancel(reason)
    if self.state == Scanner.STATE.IDLE and not self.awaiting then
        return false
    end
    self.generation = self.generation + 1
    self.state = Scanner.STATE.IDLE
    self.subPhase = nil
    self.awaiting = nil
    self.stats.finishedAt = Compat.GetTime()
    self:FinalizePendingHydrations()
    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus(reason or string_format(
        "Scan cancelado (%d encantados encontrados até aqui).",
        self.stats.enchantedFound
    ))
    return true
end

function Scanner:Finish(customMessage)
    self.generation = self.generation + 1
    self.state = Scanner.STATE.DONE
    self.subPhase = nil
    self.awaiting = nil
    self.stats.finishedAt = Compat.GetTime()
    self:FinalizePendingHydrations()

    local msg = customMessage or string_format(
        "Scan concluído: %d grupos, %d leilões analisados, %d encantados encontrados.",
        self.stats.groupsProcessed,
        self.stats.listingsInspected,
        self.stats.enchantedFound
    )
    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus(msg)
    self:Emit("RESULTS_CHANGED", self.results)

    if Database and Database:GetSetting("soundOnFinish") then
        Compat.PlayAlertSound("finish")
    end
end

function Scanner:FinalizePendingHydrations()
    for itemID, rows in pairs(self.pendingHydrationByItemID) do
        for _, row in ipairs(rows) do
            self:HydrateRow(row, true)
        end
        self.pendingHydrationByItemID[itemID] = nil
    end
end

function Scanner:HydrateRow(row, finalPass)
    if type(row) ~= "table" then
        return false
    end

    local changed = false
    local name, _, quality, _, reqLevel, _, subType, _, equipLoc, icon, _, classID, subClassID =
        Compat.GetItemInfo(row.itemLink)

    local safeName = Compat.SafeString(name)
    if safeName and safeName ~= "" then
        if row.itemName ~= safeName then
            row.itemName = safeName
            changed = true
        end
        row.quality = Compat.SafeNumber(quality) or row.quality or 1
        row.reqLevel = Compat.SafeNumber(reqLevel) or row.reqLevel or 0
        row.subTypeName = Compat.SafeString(subType) or row.subTypeName or ""
        local normLoc = Scanner.NormalizeEquipLoc(equipLoc)
        if normLoc ~= "" then
            row.equipLoc = normLoc
            row.slotLabel = Scanner.GetSlotLabel(normLoc)
        end
        row.icon = Compat.SafeNumber(icon) or row.icon
        row.classID = Compat.SafeNumber(classID) or row.classID
        row.subClassID = Compat.SafeNumber(subClassID) or row.subClassID
        row.hydrated = true
    else
        local _, _, _, instEquipLoc, instIcon, instClass, instSubClass = Compat.GetItemInfoInstant(row.itemID)
        row.icon = row.icon or Compat.SafeNumber(instIcon)
        row.classID = row.classID or Compat.SafeNumber(instClass)
        row.subClassID = row.subClassID or Compat.SafeNumber(instSubClass)
        local normLoc = Scanner.NormalizeEquipLoc(instEquipLoc)
        if row.equipLoc == "" and normLoc ~= "" then
            row.equipLoc = normLoc
            row.slotLabel = Scanner.GetSlotLabel(normLoc)
        end
        if not finalPass then
            Compat.RequestLoadItemDataByID(row.itemID)
        end
    end

    if row.enchantPending or finalPass then
        local resolved = EnchantParser:Resolve(row.itemLink, { finalPass = finalPass == true })
        if resolved then
            if row.enchantName ~= resolved.name or row.enchantPending ~= (resolved.pending == true) then
                changed = true
            end
            row.enchantName = resolved.name
            row.enchantBuiltinName = resolved.builtinName
            row.enchantSource = resolved.source
            row.enchantIsNew = resolved.isNew == true
            row.enchantIsCustom = resolved.isCustom == true
            row.enchantPending = resolved.pending == true
        end
    end

    return changed
end

function Scanner:OnItemInfoReceived(itemID, success)
    local id = Compat.SafeNumber(itemID)
    if not id or not self.pendingHydrationByItemID[id] then
        return
    end
    local rows = self.pendingHydrationByItemID[id]
    local stillPending = {}
    local anyChanged = false

    for _, row in ipairs(rows) do
        local changed = self:HydrateRow(row, success == false)
        if changed then
            anyChanged = true
        end
        if not row.hydrated or row.enchantPending then
            stillPending[#stillPending + 1] = row
        end
    end

    if #stillPending > 0 then
        self.pendingHydrationByItemID[id] = stillPending
    else
        self.pendingHydrationByItemID[id] = nil
    end

    if anyChanged then
        self:Emit("RESULTS_CHANGED", self.results)
    end
end

function Scanner:QueueHydration(row)
    local list = self.pendingHydrationByItemID[row.itemID]
    if not list then
        list = {}
        self.pendingHydrationByItemID[row.itemID] = list
    end
    list[#list + 1] = row
    Compat.RequestLoadItemDataByID(row.itemID)
end

function Scanner:SendQuery(action)
    local okReady, why = self:CanSendNow()
    if not okReady then
        if why == "rate_limit" then
            local wait = self:GetThrottleWaitSeconds()
            self:SetStatus(string_format(
                "Aguardando limite seguro da AH (%ds) — %d/%d grupos | %d encantados",
                wait, self.stats.groupsProcessed, self.stats.browseTotalGroups, self.stats.enchantedFound
            ))
        end
        return false
    end

    self.isSending = true
    local ok, ret
    if action == "browse" then
        self.awaiting = { kind = "browse" }
        self.subPhase = "BROWSE_WAIT"
        self.responseDeadline = Compat.GetTime() + RESPONSE_TIMEOUT
        ok, ret = pcall(C_AuctionHouse.SendBrowseQuery, self.browseQuery)
    elseif action == "browseMore" then
        self.awaiting = { kind = "browse" }
        self.subPhase = "BROWSE_WAIT"
        self.responseDeadline = Compat.GetTime() + RESPONSE_TIMEOUT
        ok, ret = pcall(C_AuctionHouse.RequestMoreBrowseResults)
    elseif action == "itemSearch" then
        self.awaiting = { kind = "item", keyStr = self.currentKeyStr }
        self.subPhase = "ITEM_WAIT"
        self.responseDeadline = Compat.GetTime() + RESPONSE_TIMEOUT
        ok, ret = pcall(
            C_AuctionHouse.SendSearchQuery,
            self.currentKey,
            {},
            true,
            self.browseQuery.minLevel,
            self.browseQuery.maxLevel
        )
    elseif action == "itemMore" then
        self.awaiting = { kind = "item", keyStr = self.currentKeyStr }
        self.subPhase = "ITEM_WAIT"
        self.responseDeadline = Compat.GetTime() + RESPONSE_TIMEOUT
        ok, ret = pcall(C_AuctionHouse.RequestMoreItemSearchResults, self.currentKey)
    end
    self.isSending = false

    -- If hooksecurefunc wasn't attached (e.g. offline test runtime), still record the request timestamp.
    if not self.hooksAttached or type(hooksecurefunc) ~= "function" then
        self:RecordRequest()
    end

    if not ok then
        self.awaiting = nil
        self:Cancel("Erro ao enviar consulta para a AH: " .. tostring(ret))
        return false
    end

    -- In modern AH API, RequestMore* returns true when data is already cached client-side without firing a network wait.
    if ret == true and (action == "browseMore" or action == "itemMore") then
        local gen = self.generation
        local key = self.currentKey
        Compat.After(0, function()
            if self.state == Scanner.STATE.SCANNING and self.generation == gen then
                if action == "browseMore" then
                    self:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
                else
                    self:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key)
                end
            end
        end)
    end

    return true
end

function Scanner:AdvanceNextGroup(unresolved)
    self.itemsStartedAt = self.itemsStartedAt or Compat.GetTime()
    if unresolved then
        self.stats.groupsUnresolved = self.stats.groupsUnresolved + 1
    end
    if self.currentKey then
        self.stats.groupsProcessed = self.stats.groupsProcessed + 1
    end

    self.groupIndex = self.groupIndex + 1
    local nextKey = self.browseKeys[self.groupIndex]
    if not nextKey then
        self.currentKey = nil
        self.currentKeyStr = nil
        self:Finish()
        return
    end

    self.currentKey = nextKey
    self.currentKeyStr = Scanner.ItemKeyToString(nextKey)
    self.currentKeyInfo = nil
    self.keyCacheDeadline = Compat.GetTime() + KEY_CACHE_TIMEOUT
    self.itemCount = 0
    self.itemFull = false
    self.lastItemCount = -1
    self.itemStalled = 0
    self.emptyRetries = 0
    self.requestRetries = 0
    self.itemReadIndex = 1
    self.pendingListings = {}
    self.nextPendingListings = {}
    self.subPhase = "ITEM_KEY_CACHE"

    self:SetStatus(string_format(
        "Escaneando grupo %d/%d | %d leilões analisados | %d encantados",
        self.stats.groupsProcessed,
        self.stats.browseTotalGroups,
        self.stats.listingsInspected,
        self.stats.enchantedFound
    ))
end

function Scanner:ProcessBrowseBatch()
    local data = self.rawBrowse
    if not data then
        self:AdvanceNextGroup(false)
        return
    end

    local last = math_min(#data, self.browseReadIndex + BROWSE_BATCH_SIZE - 1)
    for i = self.browseReadIndex, last do
        local rec = Compat.SafeTable(data[i])
        local key = rec and Scanner.CopyItemKey(rec.itemKey)
        local keyStr = key and Scanner.ItemKeyToString(key)
        if key and keyStr and key.battlePetSpeciesID == 0 and not self.browseKeySeen[keyStr] then
            -- Double-check instant classID if cached to avoid ever inspecting non-equipment.
            local _, _, _, _, _, instClass = Compat.GetItemInfoInstant(key.itemID)
            local classNum = Compat.SafeNumber(instClass)
            if not classNum or classNum == Scanner.CLASS_WEAPON or classNum == Scanner.CLASS_ARMOR then
                self.browseKeySeen[keyStr] = true
                self.browseKeys[#self.browseKeys + 1] = key
            end
        end
    end

    self.browseReadIndex = last + 1
    self.stats.browseTotalGroups = #self.browseKeys

    if last < #data then
        return
    end

    self.rawBrowse = nil
    if self.browseFull then
        if #self.browseKeys == 0 then
            self:Finish("Nenhum equipamento encontrado na AH para os filtros selecionados.")
            return
        end
        self.groupIndex = 0
        self.currentKey = nil
        self:AdvanceNextGroup(false)
    else
        self.subPhase = "BROWSE_MORE_SEND"
        self:SetStatus(string_format(
            "Carregando páginas da AH (página %d, %d grupos de equipamentos)...",
            self.stats.browsePages,
            self.stats.browseTotalGroups
        ))
    end
end

function Scanner:InspectListing(index, isFinalPass)
    local info = Compat.SafeTable(Compat.SafeCall(C_AuctionHouse.GetItemSearchResultInfo, self.currentKey, index))
    if not info then
        return "pending"
    end

    local auctionID = Compat.SafeNumber(info.auctionID)
    if not auctionID or auctionID <= 0 then
        return "pending"
    end

    if self.seenAuctionIDs[auctionID] then
        return "done"
    end

    local itemLink = Compat.SafeString(info.itemLink)
    if not itemLink or itemLink == "" then
        return "pending"
    end

    -- HOT PATH: Zero-allocation enchantId check. Immediately discard all unenchanted items!
    self.seenAuctionIDs[auctionID] = true
    self.stats.listingsInspected = self.stats.listingsInspected + 1
    local enchantId = EnchantParser:GetEnchantId(itemLink)
    if not enchantId then
        return "done"
    end

    local resolved = EnchantParser:Resolve(itemLink, { finalPass = isFinalPass == true })
    if not resolved then
        return "done"
    end

    local buyoutAmount = Compat.SafeNumber(info.buyoutAmount) or 0
    local bidAmount = Compat.SafeNumber(info.bidAmount) or Compat.SafeNumber(info.minBid) or 0
    local minBid = Compat.SafeNumber(info.minBid) or 0
    local timeLeft = Compat.SafeNumber(info.timeLeft) or 0
    local containsOwner = Compat.SafeBoolean(info.containsOwnerItem) == true

    local keyInfo = self.currentKeyInfo
    local fallbackName = (keyInfo and Compat.SafeString(keyInfo.itemName)) or ("Item #" .. tostring(self.currentKey.itemID))
    local fallbackIcon = keyInfo and Compat.SafeNumber(keyInfo.iconFileID) or nil
    local fallbackQuality = keyInfo and Compat.SafeNumber(keyInfo.quality) or 1

    local row = {
        auctionID = auctionID,
        itemKey = Scanner.CopyItemKey(self.currentKey),
        itemID = self.currentKey.itemID,
        itemLink = itemLink,
        itemName = fallbackName,
        icon = fallbackIcon,
        quality = fallbackQuality,
        reqLevel = 0,
        classID = nil,
        subClassID = nil,
        subTypeName = "",
        equipLoc = "",
        slotLabel = "",
        enchantId = resolved.enchantId,
        enchantName = resolved.name,
        enchantBuiltinName = resolved.builtinName,
        enchantSource = resolved.source,
        enchantIsNew = resolved.isNew == true,
        enchantIsCustom = resolved.isCustom == true,
        enchantPending = resolved.pending == true,
        bidAmount = bidAmount,
        minBid = minBid,
        buyoutAmount = buyoutAmount,
        hasBuyout = buyoutAmount > 0,
        timeLeft = timeLeft,
        containsOwnerItem = containsOwner,
        seenAt = Compat.Now(),
        hydrated = false,
    }

    self:HydrateRow(row, isFinalPass)
    if not row.hydrated or row.enchantPending then
        self:QueueHydration(row)
    end

    self.resultsByAuctionID[auctionID] = row
    self.results[#self.results + 1] = row
    self.stats.enchantedFound = #self.results

    local matchesActive = self:RowMatchesFilter(row, self.filterConfig)
    if matchesActive then
        self.stats.targetMatchesFound = self.stats.targetMatchesFound + 1
        if Database and Database:GetSetting("soundOnTargetMatch") then
            local now = Compat.GetTime()
            if now - (self.lastMatchSoundAt or -100) >= MATCH_SOUND_COOLDOWN then
                self.lastMatchSoundAt = now
                Compat.PlayAlertSound("match")
            end
        end
    end

    self:Emit("ENCHANTED_FOUND", row)
    return "done"
end

function Scanner:ProcessItemBatch()
    local firstPass = self.subPhase == "ITEM_READ"
    local total = firstPass and self.itemCount or #self.pendingListings
    local finalPass = self.listingRetryDeadline and Compat.GetTime() >= self.listingRetryDeadline

    local last = math_min(total, self.itemReadIndex + LISTING_BATCH_SIZE - 1)
    local foundBefore = self.stats.enchantedFound

    for i = self.itemReadIndex, last do
        local actualIndex = firstPass and i or self.pendingListings[i]
        local status = self:InspectListing(actualIndex, finalPass)
        if self.state ~= Scanner.STATE.SCANNING then
            return
        end
        if status == "pending" and not finalPass then
            self.nextPendingListings[#self.nextPendingListings + 1] = actualIndex
        end
    end

    self.itemReadIndex = last + 1
    if self.stats.enchantedFound > foundBefore then
        self:Emit("RESULTS_CHANGED", self.results)
    end

    if last < total then
        return
    end

    self.pendingListings = self.nextPendingListings
    self.nextPendingListings = {}
    self.itemReadIndex = 1

    if #self.pendingListings > 0 and not finalPass then
        self.subPhase = "ITEM_RETRY"
        return
    end

    if self.itemFull then
        self:AdvanceNextGroup(false)
    else
        self.subPhase = "ITEM_MORE_SEND"
    end
end

function Scanner:Tick()
    if self.state ~= Scanner.STATE.SCANNING then
        return
    end

    if Compat.InCombat() then
        self:Cancel("Scan interrompido: combate iniciado.")
        return
    end
    if not Compat.IsAHOpen() then
        self:Cancel("Scan interrompido: Auction House fechada.")
        return
    end

    -- Process cheap local transitions (such as skipping commodities) in a single tick
    -- without waiting extra timer intervals, stopping at any network wait or throttle.
    for _ = 1, 16 do
        if self.state ~= Scanner.STATE.SCANNING then
            return
        end
        local phase = self.subPhase
        local keyBefore = self.currentKeyStr

        if phase == "BROWSE_SEND" then
            self:SendQuery("browse")
            return
        elseif phase == "BROWSE_MORE_SEND" then
            self:SendQuery("browseMore")
            return
        elseif phase == "BROWSE_READ" then
            self:ProcessBrowseBatch()
            return
        elseif phase == "ITEM_KEY_CACHE" then
            local info = Compat.SafeTable(Compat.SafeCall(C_AuctionHouse.GetItemKeyInfo, self.currentKey))
            if info then
                local isComm = Compat.SafeBoolean(info.isCommodity)
                if isComm == true then
                    self.stats.groupsSkippedCommodity = self.stats.groupsSkippedCommodity + 1
                    self:AdvanceNextGroup(false)
                elseif isComm == false then
                    self.currentKeyInfo = info
                    self.subPhase = "ITEM_SEND"
                    self:SendQuery("itemSearch")
                    return
                else
                    return
                end
            elseif self.keyCacheDeadline and Compat.GetTime() >= self.keyCacheDeadline then
                -- Timeout waiting for GetItemKeyInfo; skip unresolved group safely without stalling.
                self:AdvanceNextGroup(true)
            else
                return
            end
        elseif phase == "ITEM_SEND" then
            self:SendQuery("itemSearch")
            return
        elseif phase == "ITEM_MORE_SEND" then
            self:SendQuery("itemMore")
            return
        elseif phase == "ITEM_READ" or phase == "ITEM_RETRY" then
            self:ProcessItemBatch()
            return
        elseif phase == "BROWSE_WAIT" or phase == "ITEM_WAIT" then
            if self.responseDeadline and Compat.GetTime() >= self.responseDeadline then
                self.awaiting = nil
                self.requestRetries = (self.requestRetries or 0) + 1
                if self.requestRetries <= MAX_REQUEST_RETRIES then
                    self.subPhase = (phase == "BROWSE_WAIT")
                        and (self.stats.browsePages > 0 and "BROWSE_MORE_SEND" or "BROWSE_SEND")
                        or (self.itemCount > 0 and "ITEM_MORE_SEND" or "ITEM_SEND")
                else
                    if phase == "BROWSE_WAIT" then
                        self:Cancel("Tempo esgotado aguardando resposta da AH.")
                    else
                        self:AdvanceNextGroup(true)
                    end
                end
            else
                return
            end
        else
            return
        end

        if self.subPhase == phase and self.currentKeyStr == keyBefore then
            return
        end
    end
end

function Scanner:OnEvent(event, arg1, arg2)
    if event == "GET_ITEM_INFO_RECEIVED" then
        self:OnItemInfoReceived(arg1, arg2)
        return
    end

    if event == "AUCTION_HOUSE_CLOSED" then
        if self.state == Scanner.STATE.SCANNING or self.state == Scanner.STATE.PAUSED then
            self:Cancel("Scan interrompido: Auction House fechada.")
        end
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        if self.state == Scanner.STATE.SCANNING then
            self:Cancel("Scan interrompido: combate iniciado.")
        end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        if self.state == Scanner.STATE.SCANNING or self.state == Scanner.STATE.PAUSED then
            self:Cancel("Scan interrompido: troca de zona/mundo.")
        end
        return
    end

    if self.state ~= Scanner.STATE.SCANNING then
        return
    end

    if event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
        if self.subPhase == "ITEM_KEY_CACHE" and self.currentKey and Compat.SafeNumber(arg1) == self.currentKey.itemID then
            self:Tick()
        end
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if self.subPhase == "BROWSE_SEND" or self.subPhase == "BROWSE_MORE_SEND"
            or self.subPhase == "ITEM_SEND" or self.subPhase == "ITEM_MORE_SEND" then
            self:Tick()
        end
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" or event == "AUCTION_HOUSE_BROWSE_FAILURE" then
        if self.subPhase == "BROWSE_WAIT" or self.subPhase == "ITEM_WAIT" then
            self.awaiting = nil
            self.requestRetries = (self.requestRetries or 0) + 1
            if self.requestRetries <= MAX_REQUEST_RETRIES then
                self.subPhase = (self.subPhase == "BROWSE_WAIT")
                    and (self.stats.browsePages > 0 and "BROWSE_MORE_SEND" or "BROWSE_SEND")
                    or (self.itemCount > 0 and "ITEM_MORE_SEND" or "ITEM_SEND")
            elseif self.subPhase == "BROWSE_WAIT" then
                self:Cancel("A AH recusou a consulta de browse. Tente refinar os filtros.")
            else
                self:AdvanceNextGroup(true)
            end
        end
        return
    end

    if (event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
        and self.subPhase == "BROWSE_WAIT" and self.awaiting and self.awaiting.kind == "browse" then
        local data = Compat.SafeTable(Compat.SafeCall(C_AuctionHouse.GetBrowseResults))
        local full = Compat.SafeBoolean(Compat.SafeCall(C_AuctionHouse.HasFullBrowseResults))
        if not data or full == nil then
            return
        end
        self.awaiting = nil
        self.requestRetries = 0
        self.stats.browsePages = self.stats.browsePages + 1

        if not full and #data <= self.lastBrowseCount then
            self.browseStalled = self.browseStalled + 1
        else
            self.browseStalled = 0
        end
        self.lastBrowseCount = #data

        if self.browseStalled > MAX_STALLED_PAGES then
            self.browseFull = true
        else
            self.browseFull = full
        end

        self.rawBrowse = data
        self.browseReadIndex = math_max(1, self.browseReadIndex)
        self.subPhase = "BROWSE_READ"
        self:ProcessBrowseBatch()
        return
    end

    if (event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED")
        and self.subPhase == "ITEM_WAIT" and self.awaiting and self.awaiting.kind == "item" then
        local eventKeyStr = Scanner.ItemKeyToString(arg1)
        if eventKeyStr ~= self.awaiting.keyStr then
            return
        end

        local hasResults = Compat.SafeBoolean(Compat.SafeCall(C_AuctionHouse.HasSearchResults, self.currentKey))
        local count = Compat.SafeNumber(Compat.SafeCall(C_AuctionHouse.GetNumItemSearchResults, self.currentKey))
        local full = Compat.SafeBoolean(Compat.SafeCall(C_AuctionHouse.HasFullItemSearchResults, self.currentKey))
        if not count or count < 0 or full == nil then
            return
        end

        if hasResults ~= true or (count == 0 and not full) then
            self.awaiting = nil
            self.emptyRetries = self.emptyRetries + 1
            if self.emptyRetries > MAX_EMPTY_RETRIES then
                self:AdvanceNextGroup(true)
            else
                self.subPhase = "ITEM_SEND"
            end
            return
        end

        self.awaiting = nil
        self.requestRetries = 0
        if not full and count <= self.lastItemCount then
            self.itemStalled = self.itemStalled + 1
        else
            self.itemStalled = 0
        end
        self.lastItemCount = count

        if self.itemStalled > MAX_STALLED_PAGES then
            self.itemFull = true
        else
            self.itemFull = full
        end

        local prevCount = self.itemCount
        self.itemCount = count
        self.itemReadIndex = prevCount + 1
        self.pendingListings = {}
        self.nextPendingListings = {}
        self.listingRetryDeadline = Compat.GetTime() + LISTING_RETRY_TIMEOUT
        self.subPhase = "ITEM_READ"
        self:ProcessItemBatch()
    end
end

-- Instant local re-filtering & sorting over already-scanned enchanted results (zero AH queries).
function Scanner:RowMatchesFilter(row, filterConfig)
    if type(row) ~= "table" or not row.enchantId or row.enchantId <= 0 then
        return false
    end
    local cfg = type(filterConfig) == "table" and filterConfig or {}

    -- 1. Enchant filter (anyEnchant / selectedEnchantIds / textQuery)
    local resolved = {
        enchantId = row.enchantId,
        name = row.enchantName,
        builtinName = row.enchantBuiltinName,
    }
    if not EnchantParser:MatchesFilter(resolved, cfg) then
        return false
    end

    -- 2. Equipment class / subclass / slot
    local classFilter = cfg.classFilter
    if classFilter == "weapon" then
        classFilter = Scanner.CLASS_WEAPON
    elseif classFilter == "armor" then
        classFilter = Scanner.CLASS_ARMOR
    elseif classFilter ~= nil and classFilter ~= "" then
        classFilter = Compat.SafeNumber(tonumber(classFilter))
    else
        classFilter = nil
    end

    if classFilter and row.classID and row.classID ~= classFilter then
        return false
    end

    if cfg.subClassFilter ~= nil and cfg.subClassFilter ~= "" then
        local sub = Compat.SafeNumber(tonumber(cfg.subClassFilter))
        if sub and row.subClassID ~= nil and row.subClassID ~= sub then
            return false
        end
    end

    local slotKey = Scanner.NormalizeEquipLoc(cfg.slotFilter)
    if slotKey ~= "" and row.equipLoc ~= "" and Scanner.NormalizeEquipLoc(row.equipLoc) ~= slotKey then
        return false
    end

    -- 3. Auxiliary filters: level range, minimum quality, buyout-only, max buyout gold, optional item name
    local minLevel = Compat.SafeNumber(tonumber(cfg.minLevel)) or 0
    local maxLevel = Compat.SafeNumber(tonumber(cfg.maxLevel)) or 0
    if minLevel > 0 and (row.reqLevel or 0) < minLevel then
        return false
    end
    if maxLevel > 0 and (row.reqLevel or 0) > maxLevel then
        return false
    end

    local minQuality = Compat.SafeNumber(tonumber(cfg.minQuality)) or 0
    if minQuality > 0 and (row.quality or 0) < minQuality then
        return false
    end

    if cfg.onlyBuyout == true and not row.hasBuyout then
        return false
    end

    local maxBuyoutGold = Compat.SafeNumber(tonumber(cfg.maxBuyoutGold)) or 0
    if maxBuyoutGold > 0 then
        local maxCopper = maxBuyoutGold * 10000
        if not row.hasBuyout or row.buyoutAmount > maxCopper then
            return false
        end
    end

    local itemQuery = Compat.CleanText(cfg.itemNameQuery or ""):lower()
    if itemQuery ~= "" then
        local itemName = (row.itemName or ""):lower()
        if not itemName:find(itemQuery, 1, true) then
            return false
        end
    end

    return true
end

function Scanner:FilterResults(filterConfig, sortColumn, sortAscending)
    local filtered = {}
    for _, row in ipairs(self.results) do
        if self:RowMatchesFilter(row, filterConfig) then
            filtered[#filtered + 1] = row
        end
    end

    local col = sortColumn or (Database and Database:GetSetting("sortColumn")) or "buyout"
    local asc = sortAscending
    if asc == nil then
        asc = Database and Database:GetSetting("sortAscending")
        if asc == nil then
            asc = true
        end
    end

    table.sort(filtered, function(a, b)
        local av, bv
        if col == "item" then
            av, bv = (a.itemName or ""):lower(), (b.itemName or ""):lower()
        elseif col == "enchant" then
            av, bv = (a.enchantName or ""):lower(), (b.enchantName or ""):lower()
        elseif col == "slot" then
            av, bv = (a.slotLabel or ""):lower(), (b.slotLabel or ""):lower()
        elseif col == "level" then
            av, bv = a.reqLevel or 0, b.reqLevel or 0
        elseif col == "bid" then
            local aHas = a.bidAmount and a.bidAmount > 0
            local bHas = b.bidAmount and b.bidAmount > 0
            if aHas ~= bHas then
                return aHas == true
            end
            av, bv = a.bidAmount or 0, b.bidAmount or 0
        elseif col == "quality" then
            av, bv = a.quality or 0, b.quality or 0
        else
            -- Default: buyout (items without buyout always stay at the bottom regardless of direction)
            if a.hasBuyout ~= b.hasBuyout then
                return a.hasBuyout == true
            end
            av, bv = a.buyoutAmount or 0, b.buyoutAmount or 0
        end

        if av ~= bv then
            if asc then
                return av < bv
            else
                return av > bv
            end
        end
        return (a.auctionID or 0) < (b.auctionID or 0)
    end)

    return filtered
end
