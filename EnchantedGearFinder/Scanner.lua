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
local string_format = string.format

Scanner.STATE = {
    IDLE = "IDLE",
    SCANNING = "SCANNING",
    PAUSED = "PAUSED",
    DONE = "DONE",
}

Scanner.MODE = {
    TURBO = "turbo",
    LIVE = "live",
}

Scanner.CLASS_WEAPON = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
Scanner.CLASS_ARMOR = (Enum and Enum.ItemClass and Enum.ItemClass.Armor) or 4

-- Performance & throttle parameters tuned for WoW Forever 16001 C_AuctionHouse.
local REQUEST_LIMIT = 82
local REQUEST_WINDOW = 60.2
local REPLICATE_COOLDOWN = 905 -- 15m 5s safe server cooldown buffer
local REPLICATE_BATCH_SIZE = 500
local REPLICATE_SEND_TIMEOUT = 6.0
local REPLICATE_WAIT_TIMEOUT = 12.0
local REPLICATE_ITEM_LOAD_TIMEOUT = 6.0
local REPLICATE_ITEM_LOAD_IDLE_TIMEOUT = 2.5
local REPLICATE_ITEM_LOAD_MAX_TIMEOUT = 15.0
local REPLICATE_REQUEUE_INTERVAL = 0.45
local MAX_REPLICATE_DROP_RETRIES = 4
local REPLICATE_DROP_BACKOFF = 0.40
local RESPONSE_TIMEOUT = 25.0
local KEY_CACHE_TIMEOUT = 3.0
local LISTING_RETRY_TIMEOUT = 1.2
local TICK_INTERVAL = 0.04
local PREWARM_AHEAD = 12
local MAX_EMPTY_RETRIES = 2
local MAX_STALLED_PAGES = 2
local MAX_REQUEST_RETRIES = 2
local BROWSE_BATCH_SIZE = 150
local LISTING_BATCH_SIZE = 60
local MATCH_SOUND_COOLDOWN = 2.0

-- Equipment slots that cannot receive permanent enchants in Classic/Forever (skipped in Live browse unless explicitly chosen).
-- Note: INVTYPE_NECK IS enchantable in WoW Forever (Necklace enchants) and is intentionally NOT skipped!
local UNENCHANTABLE_SLOTS = {
    INVTYPE_TRINKET = true,
    INVTYPE_BODY = true,
    INVTYPE_TABARD = true,
    INVTYPE_BAG = true,
    INVTYPE_QUIVER = true,
    INVTYPE_AMMO = true,
    INVTYPE_NON_EQUIP_IGNORE = true,
}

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
    local def = SLOT_BY_KEY[loc]
    if def then
        return def.label
    end
    local localized = _G and Compat.SafeString(_G[loc])
    if localized and localized ~= "" then
        return localized
    end
    return loc
end

function Scanner.GetSlotOptions()
    local list = {}
    for _, def in ipairs(SLOT_DEFINITIONS) do
        list[#list + 1] = {
            key = def.key,
            label = def.label,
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
            local label = fallbackMap[id] or Compat.GetItemSubClassInfo(classID, id)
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
Scanner.activeMode = Scanner.MODE.TURBO
Scanner.subPhase = nil
Scanner.generation = 0
Scanner.requestTimes = {}
Scanner.listeners = {}
Scanner.results = {}
Scanner.resultsByAuctionID = {}
Scanner.seenAuctionIDs = {}
Scanner.pendingHydrationByItemID = {}
Scanner.liveVerifyRequest = nil
Scanner.replicateBufferFreshAt = 0
Scanner.statusMessage = "Ready to scan."
Scanner.stats = {
    browsePages = 0,
    browseTotalGroups = 0,
    groupsProcessed = 0,
    groupsSkippedCommodity = 0,
    groupsSkippedPruned = 0,
    groupsUnresolved = 0,
    replicateTotal = 0,
    replicateCursor = 0,
    replicateGearCount = 0,
    replicateLinksRead = 0,
    replicatePendingLoad = 0,
    replicateLinksMissing = 0,
    listingsInspected = 0,
    enchantedFound = 0,
    targetMatchesFound = 0,
    startedAt = 0,
    finishedAt = 0,
}

function Scanner:IsSupported()
    if not C_AuctionHouse then
        return false, "C_AuctionHouse API is not available on this client."
    end
    for _, method in ipairs(REQUIRED_AH_METHODS) do
        if type(C_AuctionHouse[method]) ~= "function" then
            return false, "Missing C_AuctionHouse method: " .. method
        end
    end
    return true
end

function Scanner:IsReplicateSupported()
    return C_AuctionHouse ~= nil
        and type(C_AuctionHouse.ReplicateItems) == "function"
        and type(C_AuctionHouse.GetNumReplicateItems) == "function"
        and type(C_AuctionHouse.GetReplicateItemInfo) == "function"
        and type(C_AuctionHouse.GetReplicateItemLink) == "function"
end

function Scanner:GetReplicateCooldownRemaining()
    local now = Compat.Now()
    local lastOwn = Database and Compat.SafeNumber(Database:GetSetting("lastReplicateAt")) or 0
    local lastAuctionator = 0
    if Auctionator and Auctionator.SavedState then
        lastAuctionator = Compat.SafeNumber(Auctionator.SavedState.TimeOfLastReplicateScan) or 0
    end
    local latest = math_max(lastOwn, lastAuctionator)
    if latest <= 0 or latest > now then
        return 0
    end
    local elapsed = now - latest
    if elapsed >= REPLICATE_COOLDOWN then
        return 0
    end
    return math_ceil(REPLICATE_COOLDOWN - elapsed)
end

function Scanner:HasCachedReplicateBuffer()
    if not self:IsReplicateSupported() then
        return false, 0
    end
    local count = Compat.SafeNumber(Compat.SafeCall(C_AuctionHouse.GetNumReplicateItems)) or 0
    if count <= 0 then
        return false, 0
    end
    -- Verify the buffer actually holds readable itemIDs (probe up to 3 indices to survive index-0 glitches).
    local probes = { 0 }
    if count > 2 then
        probes[2] = math_floor(count / 2)
    end
    if count > 1 then
        probes[#probes + 1] = count - 1
    end
    for _, pIdx in ipairs(probes) do
        local _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, sampleItemId =
            Compat.SafeCall(C_AuctionHouse.GetReplicateItemInfo, pIdx)
        local safeId = Compat.SafeNumber(sampleItemId)
        if safeId and safeId > 0 then
            return true, count
        end
    end
    return false, 0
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
            ns:Debug("Scanner listener error (" .. tostring(key) .. "): " .. tostring(err))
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
    elseif self.activeMode == Scanner.MODE.TURBO then
        if self.subPhase == "REPLICATE_WAIT_ITEMS" then
            local totalPend = math_max(1, self.replicatePendingTotal or 1)
            local donePend = math_max(0, totalPend - (self.replicatePendingUniqueCount or 0))
            percent = math_min(0.99, 0.70 + 0.29 * (donePend / totalPend))
        elseif st.replicateTotal > 0 then
            percent = math_min(0.70, 0.15 + 0.55 * (st.replicateCursor / st.replicateTotal))
        elseif self.state == Scanner.STATE.SCANNING then
            percent = 0.10
        end
    elseif totalGroups > 0 then
        local browseDone = self.browseFull == true
        local base = browseDone and 0.10 or 0.05
        percent = math_min(0.99, base + 0.90 * (processed / totalGroups))
    elseif self.state == Scanner.STATE.SCANNING then
        percent = 0.03
    end

    local etaSeconds = nil
    if self.state == Scanner.STATE.SCANNING and self.activeMode == Scanner.MODE.LIVE
        and totalGroups > 0 and processed > 0 and self.itemsStartedAt then
        local elapsed = math_max(0.1, Compat.GetTime() - self.itemsStartedAt)
        local remaining = math_max(0, totalGroups - processed)
        local secPerGroup = math_max(REQUEST_WINDOW / REQUEST_LIMIT, elapsed / processed)
        etaSeconds = math_ceil(math_max(remaining * secPerGroup, self:GetThrottleWaitSeconds()))
    end

    local waitElapsed = 0
    if self.subPhase == "REPLICATE_WAIT" and self.replicateRequestSentAt then
        waitElapsed = math_max(0, math_floor(Compat.GetTime() - self.replicateRequestSentAt))
    end

    return {
        state = self.state,
        mode = self.activeMode,
        subPhase = self.subPhase,
        browsePages = st.browsePages,
        totalGroups = totalGroups,
        groupsProcessed = processed,
        groupsSkippedCommodity = st.groupsSkippedCommodity,
        groupsSkippedPruned = st.groupsSkippedPruned,
        groupsUnresolved = st.groupsUnresolved,
        replicateTotal = st.replicateTotal,
        replicateCursor = st.replicateCursor,
        replicateGearCount = st.replicateGearCount or 0,
        replicateLinksRead = st.replicateLinksRead or 0,
        replicatePendingUniqueCount = self.replicatePendingUniqueCount or 0,
        replicateFromCache = self.replicateFromCache == true,
        replicateWaitElapsed = waitElapsed,
        listingsInspected = st.listingsInspected,
        enchantedFound = st.enchantedFound,
        targetMatchesFound = st.targetMatchesFound,
        percent = percent,
        etaSeconds = etaSeconds,
        throttleWait = self:GetThrottleWaitSeconds(),
        replicateCooldown = self:GetReplicateCooldownRemaining(),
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

    self.replicateTotal = 0
    self.replicateCursor = 0
    self.replicateSyntheticID = 0
    self.replicateFromCache = false
    self.replicatePendingByItemID = {}
    self.replicatePendingUniqueCount = 0
    self.replicatePendingTotal = 0
    self.replicateSeenIndices = {}
    self.replicateLoadDeadline = nil
    self.replicateLoadMaxDeadline = nil
    self.replicateLastRequeueAt = 0
    self.replicateSendDeadline = nil
    self.replicateRequestSentAt = nil
    self.replicateRetryAfter = 0
    self.replicateDropRetries = 0
    self.replicateTriedCacheFallback = false
    self._lastReplicateWaitSec = -1

    self.awaiting = nil
    self.requestRetries = 0
    self.responseDeadline = nil
    self.itemsStartedAt = nil
    self.lastMatchSoundAt = -100
end

function Scanner:CanStart()
    if Compat.InCombat() then
        return false, "Scanning is only available out of combat."
    end
    if not Compat.IsAHOpen() then
        return false, "Open the Auction House to start scanning."
    end
    local ok, reason = self:IsSupported()
    if not ok then
        return false, reason
    end
    if self.state == Scanner.STATE.SCANNING then
        return false, "A scan is already in progress."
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
                        -- Turbo/Cache mode uses the separate ReplicateItems channel and local buffer;
                        -- external browse/search calls (e.g. Auctionator summary auto-scan) NEVER corrupt it!
                        if self.activeMode == Scanner.MODE.TURBO then
                            if method == "ReplicateItems"
                                and (self.subPhase == "REPLICATE_SEND" or self.subPhase == "REPLICATE_WAIT") then
                                self.subPhase = "REPLICATE_WAIT"
                                self.replicateRequestSentAt = Compat.GetTime()
                                self.responseDeadline = Compat.GetTime() + REPLICATE_WAIT_TIMEOUT
                            end
                            return
                        end
                        local gen = self.generation
                        Compat.After(0, function()
                            if self.state == Scanner.STATE.SCANNING and self.generation == gen then
                                if self.activeMode == Scanner.MODE.TURBO then
                                    return
                                end
                                self:Pause("Scan paused: another Auction House search started.")
                            end
                        end)
                    end
                end)
            end
        end
    end

    if ns.RegisterEventHandler then
        local events = {
            "REPLICATE_ITEM_LIST_UPDATE",
            "ITEM_DATA_LOAD_RESULT",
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

function Scanner:ScheduleTick(delay)
    local gen = self.generation
    Compat.After(delay or TICK_INTERVAL, function()
        if self.state ~= Scanner.STATE.SCANNING or self.generation ~= gen then
            return
        end
        self:Tick()
        if self.state == Scanner.STATE.SCANNING and self.generation == gen then
            local nextDelay = (self.subPhase == "REPLICATE_READ") and 0.01 or TICK_INTERVAL
            self:ScheduleTick(nextDelay)
        end
    end)
end

function Scanner:FallbackToLiveFromReplicate(reason)
    if self.state ~= Scanner.STATE.SCANNING then
        return false
    end
    self.activeMode = Scanner.MODE.LIVE
    self.replicateFromCache = false
    self.replicatePendingByItemID = {}
    self.replicatePendingUniqueCount = 0
    self.replicatePendingTotal = 0
    self.replicateLoadDeadline = nil
    self.replicateLoadMaxDeadline = nil
    self.replicateSendDeadline = nil
    self.replicateRequestSentAt = nil
    self.subPhase = "BROWSE_SEND"
    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus(reason or "Switching to Fast Live Scan...")
    self:Tick()
    return true
end

function Scanner:TrySendReplicate(forceSend)
    if self.state ~= Scanner.STATE.SCANNING or self.subPhase ~= "REPLICATE_SEND" then
        return false
    end
    if not self:IsReplicateSupported() then
        return self:FallbackToLiveFromReplicate("Turbo Scan API unavailable — running Fast Live Scan...")
    end

    local now = Compat.GetTime()
    if not forceSend and self.replicateRetryAfter and now < self.replicateRetryAfter then
        return false
    end

    local isReady = true
    if C_AuctionHouse and type(C_AuctionHouse.IsThrottledMessageSystemReady) == "function" then
        isReady = (Compat.SafeCall(C_AuctionHouse.IsThrottledMessageSystemReady) == true)
    end
    if not isReady and not forceSend then
        self:SetStatus("Turbo Scan: waiting for Auction House ready...")
        return false
    end

    self.subPhase = "REPLICATE_WAIT"
    self.replicateRequestSentAt = now
    self.responseDeadline = now + REPLICATE_WAIT_TIMEOUT
    self:SetStatus("Turbo Scan: requesting full AH snapshot...")

    -- Note: do NOT stamp lastReplicateAt here! Only stamp when REPLICATE_ITEM_LIST_UPDATE actually arrives,
    -- so a dropped/throttled call never creates a fake 15-minute cooldown.
    self.isSending = true
    local ok, err = pcall(C_AuctionHouse.ReplicateItems)
    self.isSending = false
    if not ok then
        self:FallbackToLiveFromReplicate("Turbo Scan request failed (" .. tostring(err) .. ") — running Fast Live Scan...")
        return false
    end
    return true
end

function Scanner:BeginReplicateRead(totalCount, fromCache)
    if self.state ~= Scanner.STATE.SCANNING then
        return false
    end
    local count = Compat.SafeNumber(totalCount) or 0
    self.activeMode = Scanner.MODE.TURBO
    self.replicateFromCache = fromCache == true
    self.replicateTotal = count
    self.replicateCursor = 0
    self.replicatePendingByItemID = {}
    self.replicatePendingUniqueCount = 0
    self.replicatePendingTotal = 0
    self.replicateSeenIndices = {}
    self.replicateLoadDeadline = nil
    self.replicateLoadMaxDeadline = nil
    self.replicateLastRequeueAt = 0
    self.stats.replicateTotal = count
    self.stats.replicateCursor = 0
    self.stats.replicateGearCount = 0
    self.stats.replicateLinksRead = 0
    self.stats.replicatePendingLoad = 0
    self.stats.replicateLinksMissing = 0
    self.stats.listingsInspected = 0
    self.subPhase = "REPLICATE_READ"

    local tag = self.replicateFromCache and "Cache Snapshot" or "Turbo Scan"
    self:SetStatus(string_format("%s: inspecting %d auctions...", tag, count))
    self:ProcessReplicateBatch()
    return true
end

-- Starts either a Turbo Full Snapshot scan (ReplicateItems, ~2-5s for the entire AH)
-- or a Live 2-Stage Filtered scan (SendBrowseQuery + SendSearchQuery, zero 15m cooldown).
function Scanner:Start(filterConfig, requestedMode)
    local ready, reason = self:CanStart()
    if not ready then
        self:SetStatus(reason)
        return false, reason
    end

    self:AttachHooks()
    self.generation = self.generation + 1
    self.filterConfig = Compat.CopyShallow(filterConfig or {})
    self.browseQuery = Scanner.BuildBrowseQuery(self.filterConfig)

    local desiredMode = requestedMode or (Database and Database:GetSetting("scanMode")) or Scanner.MODE.TURBO
    if desiredMode ~= Scanner.MODE.LIVE then
        desiredMode = Scanner.MODE.TURBO
    end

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
        groupsSkippedPruned = 0,
        groupsUnresolved = 0,
        replicateTotal = 0,
        replicateCursor = 0,
        replicateGearCount = 0,
        replicateLinksRead = 0,
        replicatePendingLoad = 0,
        replicateLinksMissing = 0,
        listingsInspected = 0,
        enchantedFound = 0,
        targetMatchesFound = 0,
        startedAt = Compat.GetTime(),
        finishedAt = 0,
    }

    self.state = Scanner.STATE.SCANNING
    self:Emit("RESULTS_CHANGED", self.results)

    if desiredMode == Scanner.MODE.TURBO and self:IsReplicateSupported() then
        local cooldown = self:GetReplicateCooldownRemaining()
        local hasBuffer, bufCount = self:HasCachedReplicateBuffer()

        if cooldown == 0 then
            self.activeMode = Scanner.MODE.TURBO
            self.replicateFromCache = false
            self.subPhase = "REPLICATE_SEND"
            self.replicateSendDeadline = Compat.GetTime() + REPLICATE_SEND_TIMEOUT
            self:Emit("STATE_CHANGED", self.state)
            self:TrySendReplicate(false)
            if self.state == Scanner.STATE.SCANNING then
                self:ScheduleTick(TICK_INTERVAL)
            end
            return true
        elseif hasBuffer and bufCount > 0 then
            -- Fast reuse of existing in-memory client replicate buffer with async gear link loading!
            self.activeMode = Scanner.MODE.TURBO
            self:Emit("STATE_CHANGED", self.state)
            self:BeginReplicateRead(bufCount, true)
            if self.state == Scanner.STATE.SCANNING then
                self:ScheduleTick(self.subPhase == "REPLICATE_READ" and 0.01 or TICK_INTERVAL)
            end
            return true
        else
            -- On cooldown with no in-memory buffer -> seamlessly fall back to Fast Live Scan.
            self.activeMode = Scanner.MODE.LIVE
            self.subPhase = "BROWSE_SEND"
            self:Emit("STATE_CHANGED", self.state)
            self:SetStatus(string_format(
                "Turbo cooldown (%dm%02ds, no cache) — running Fast Live Scan...",
                math_floor(cooldown / 60), cooldown % 60
            ))
            self:Tick()
            if self.state == Scanner.STATE.SCANNING then
                self:ScheduleTick(TICK_INTERVAL)
            end
            return true
        end
    end

    -- Fast Live 2-Stage Filtered Scan
    self.activeMode = Scanner.MODE.LIVE
    self.subPhase = "BROWSE_SEND"
    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus("Live Scan: querying equipment groups...")
    self:Tick()
    if self.state == Scanner.STATE.SCANNING then
        self:ScheduleTick(TICK_INTERVAL)
    end
    return true
end

function Scanner:Pause(reason)
    if self.state ~= Scanner.STATE.SCANNING then
        return false
    end
    self.generation = self.generation + 1
    self.state = Scanner.STATE.PAUSED

    if self.subPhase == "BROWSE_WAIT" then
        self.subPhase = self.stats.browsePages > 0 and "BROWSE_MORE_SEND" or "BROWSE_SEND"
        self.awaiting = nil
    elseif self.subPhase == "ITEM_WAIT" then
        self.subPhase = self.itemCount > 0 and "ITEM_MORE_SEND" or "ITEM_SEND"
        self.awaiting = nil
    end

    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus(reason or "Scan paused.")
    return true
end

function Scanner:Resume()
    if self.state ~= Scanner.STATE.PAUSED then
        return false, "Scan is not paused."
    end
    if Compat.InCombat() then
        return false, "Cannot resume during combat."
    end
    if not Compat.IsAHOpen() then
        return false, "Open the Auction House to resume."
    end

    self.generation = self.generation + 1
    self.state = Scanner.STATE.SCANNING
    self.requestRetries = 0
    if not self.subPhase then
        self.subPhase = (self.activeMode == Scanner.MODE.TURBO) and "REPLICATE_READ" or "BROWSE_SEND"
    elseif self.subPhase == "REPLICATE_WAIT_ITEMS" then
        local now = Compat.GetTime()
        self.replicateLoadDeadline = now + REPLICATE_ITEM_LOAD_TIMEOUT
        self.replicateLoadMaxDeadline = now + REPLICATE_ITEM_LOAD_MAX_TIMEOUT
    elseif self.subPhase == "REPLICATE_WAIT" then
        local now = Compat.GetTime()
        self.replicateRequestSentAt = now
        self.responseDeadline = now + REPLICATE_WAIT_TIMEOUT
    end

    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus("Resuming scan...")
    self:Tick()
    if self.state == Scanner.STATE.SCANNING then
        self:ScheduleTick(self.subPhase == "REPLICATE_READ" and 0.01 or TICK_INTERVAL)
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
        "Scan cancelled (%d enchanted items found).",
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

    local elapsed = math_max(0.1, self.stats.finishedAt - (self.stats.startedAt or self.stats.finishedAt))
    local msg = customMessage
    if not msg then
        if self.activeMode == Scanner.MODE.TURBO then
            local tag = self.replicateFromCache and "Cache Snapshot" or "Turbo Scan"
            msg = string_format(
                "%s done in %.1fs: %d auctions (%d gear), %d enchanted found.",
                tag,
                elapsed,
                self.stats.listingsInspected,
                self.stats.replicateGearCount or 0,
                self.stats.enchantedFound
            )
        else
            msg = string_format(
                "Live Scan done in %.1fs: %d groups, %d auctions inspected, %d enchanted found.",
                elapsed, self.stats.groupsProcessed, self.stats.listingsInspected, self.stats.enchantedFound
            )
        end
    end

    self:Emit("STATE_CHANGED", self.state)
    self:SetStatus(msg)
    self:Emit("RESULTS_CHANGED", self.results)

    if Database and Database:GetSetting("soundOnFinish") then
        Compat.PlayAlertSound("finish")
    end
end

-- Live on-demand verification for Turbo Snapshot rows (fetches live auctionID via 1 fast SendSearchQuery).
function Scanner:FetchLiveAuctionForRow(row, callback)
    if type(row) ~= "table" or not row.itemKey or type(callback) ~= "function" then
        return false
    end
    if not Compat.IsAHOpen() or Compat.InCombat() then
        callback("error", "Auction House must be open and out of combat.")
        return false
    end
    if self.state == Scanner.STATE.SCANNING then
        self:Pause("Scan paused to verify auction for buyout.")
    end

    self:AttachHooks()
    local keyStr = Scanner.ItemKeyToString(row.itemKey)
    self.liveVerifyRequest = {
        row = row,
        keyStr = keyStr,
        callback = callback,
        expiresAt = Compat.GetTime() + 8.0,
    }

    -- Prime key info and send single targeted item search
    Compat.SafeCall(C_AuctionHouse.GetItemKeyInfo, row.itemKey)
    self.isSending = true
    local ok, err = pcall(C_AuctionHouse.SendSearchQuery, row.itemKey, {}, true)
    self.isSending = false
    if not ok then
        self.liveVerifyRequest = nil
        callback("error", tostring(err))
        return false
    end

    local reqRef = self.liveVerifyRequest
    Compat.After(8.0, function()
        if self.liveVerifyRequest == reqRef then
            self.liveVerifyRequest = nil
            callback("timeout", "Timed out verifying live auction. Try 'Open in AH'.")
        end
    end)
    return true
end

function Scanner:HandleLiveVerifyEvent(eventItemKey)
    local req = self.liveVerifyRequest
    if not req then
        return false
    end
    if Scanner.ItemKeyToString(eventItemKey) ~= req.keyStr then
        return false
    end

    local count = Compat.SafeNumber(Compat.SafeCall(C_AuctionHouse.GetNumItemSearchResults, req.row.itemKey)) or 0
    local foundAuctionID = nil
    local fallbackMatchID = nil

    for i = 1, count do
        local info = Compat.SafeTable(Compat.SafeCall(C_AuctionHouse.GetItemSearchResultInfo, req.row.itemKey, i))
        if info then
            local aid = Compat.SafeNumber(info.auctionID)
            local link = Compat.SafeString(info.itemLink)
            local buyout = Compat.SafeNumber(info.buyoutAmount) or 0
            local owned = Compat.SafeBoolean(info.containsOwnerItem) == true
            if aid and aid > 0 and not owned and buyout == req.row.buyoutAmount then
                if link == req.row.itemLink then
                    foundAuctionID = aid
                    break
                elseif link and EnchantParser:GetEnchantId(link) == req.row.enchantId then
                    fallbackMatchID = aid
                end
            end
        end
    end

    self.liveVerifyRequest = nil
    local finalID = foundAuctionID or fallbackMatchID
    if finalID then
        req.row.auctionID = finalID
        req.row.liveVerified = true
        req.callback("verified", req.row)
    else
        req.callback("changed", "Auction was sold or its price changed.")
    end
    return true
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
            row.enchantRecipeName = resolved.recipeName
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

-- Inspects a single ReplicateItems index (0-based).
-- In WoW 16001, GetReplicateItemInfo(idx) returns 18 values where #16=saleStatus, #17=itemId, #18=hasAllInfo.
-- When hasAllInfo is false (uncached item), GetReplicateItemLink(idx) returns nil until
-- C_Item.RequestLoadItemDataByID(itemId) completes and fires ITEM_DATA_LOAD_RESULT.
function Scanner:InspectReplicateIndex(idx, playerName, allowQueue)
    if self.replicateSeenIndices[idx] then
        return "done"
    end

    local name, texture, _, qualityID, _, level, _, minBid, _, buyoutPrice, bidAmount,
        _, _, owner, _, saleStatus, itemId, hasAllInfo = Compat.SafeCall(C_AuctionHouse.GetReplicateItemInfo, idx)

    local safeItemId = Compat.SafeNumber(itemId)
    if not safeItemId or safeItemId <= 0 then
        self.replicateSeenIndices[idx] = true
        return "skip"
    end
    if Compat.SafeNumber(saleStatus) == 1 then
        self.replicateSeenIndices[idx] = true
        return "skip"
    end
    if C_Item and type(C_Item.DoesItemExistByID) == "function"
        and Compat.SafeCall(C_Item.DoesItemExistByID, safeItemId) == false then
        self.replicateSeenIndices[idx] = true
        return "skip"
    end

    -- Synchronous DBC filter: immediately discard ~85%+ of AH (herbs, ores, potions, recipes, etc.)
    -- so we NEVER request async item loads for non-equipment!
    local _, _, _, instEquipLoc, instIcon, instClass, instSubClass = Compat.GetItemInfoInstant(safeItemId)
    local classNum = Compat.SafeNumber(instClass)
    if classNum and classNum ~= Scanner.CLASS_WEAPON and classNum ~= Scanner.CLASS_ARMOR then
        self.replicateSeenIndices[idx] = true
        return "skip"
    end

    if allowQueue then
        self.stats.replicateGearCount = self.stats.replicateGearCount + 1
    end

    local link = Compat.SafeString(Compat.SafeCall(C_AuctionHouse.GetReplicateItemLink, idx))
    local infoReady = (Compat.SafeBoolean(hasAllInfo) == true)

    -- If item data isn't loaded yet (hasAllInfo ~= true) or link is nil/empty, queue async load!
    if allowQueue and (not infoReady or not link or link == "") then
        local bucket = self.replicatePendingByItemID[safeItemId]
        local isNewItem = (bucket == nil)
        if isNewItem then
            bucket = {}
            self.replicatePendingByItemID[safeItemId] = bucket
            self.replicatePendingUniqueCount = self.replicatePendingUniqueCount + 1
            self.replicatePendingTotal = self.replicatePendingTotal + 1
        end
        bucket[#bucket + 1] = idx
        self.stats.replicatePendingLoad = self.stats.replicatePendingLoad + 1
        -- Call RequestLoadItemDataByID AFTER appending idx, in case WoW fires ITEM_DATA_LOAD_RESULT synchronously!
        if isNewItem then
            Compat.RequestLoadItemDataByID(safeItemId)
        end
        return "queued"
    end

    self.replicateSeenIndices[idx] = true

    if not link or link == "" then
        self.stats.replicateLinksMissing = self.stats.replicateLinksMissing + 1
        return "missing"
    end

    self.stats.replicateLinksRead = self.stats.replicateLinksRead + 1

    -- HOT PATH: Zero-allocation enchantId regex discards unenchanted gear instantly!
    local enchantId = EnchantParser:GetEnchantId(link)
    if not enchantId then
        return "done"
    end

    local resolved = EnchantParser:Resolve(link, { finalPass = false })
    if not resolved then
        return "done"
    end

    local parsed = EnchantParser:ParseItemString(link)
    self.replicateSyntheticID = self.replicateSyntheticID + 1
    local rowKeyID = -self.replicateSyntheticID
    local safeBuyout = Compat.SafeNumber(buyoutPrice) or 0
    local safeBid = Compat.SafeNumber(bidAmount) or 0
    local safeMinBid = Compat.SafeNumber(minBid) or 0
    if safeBid <= 0 then
        safeBid = safeMinBid
    end
    local safeOwner = Compat.SafeString(owner)
    local isOwn = (playerName ~= nil and safeOwner ~= nil and safeOwner == playerName)
    local timeLeft = C_AuctionHouse.GetReplicateItemTimeLeft
        and (Compat.SafeNumber(Compat.SafeCall(C_AuctionHouse.GetReplicateItemTimeLeft, idx)) or 0)
        or 0

    local itemKey = {
        itemID = safeItemId,
        itemLevel = 0,
        itemSuffix = (parsed and parsed.suffixId) or 0,
        battlePetSpeciesID = 0,
    }

    local normLoc = Scanner.NormalizeEquipLoc(instEquipLoc)
    local row = {
        rowID = rowKeyID,
        auctionID = nil, -- Fetched live on-demand if user clicks Buyout
        fromReplicate = true,
        replicateIndex = idx,
        itemKey = itemKey,
        itemID = safeItemId,
        itemLink = link,
        itemName = Compat.SafeString(name) or ("Item #" .. tostring(safeItemId)),
        icon = Compat.SafeNumber(texture) or Compat.SafeNumber(instIcon),
        quality = Compat.SafeNumber(qualityID) or 1,
        reqLevel = Compat.SafeNumber(level) or 0,
        classID = classNum,
        subClassID = Compat.SafeNumber(instSubClass),
        subTypeName = "",
        equipLoc = normLoc,
        slotLabel = Scanner.GetSlotLabel(normLoc),
        enchantId = resolved.enchantId,
        enchantName = resolved.name,
        enchantBuiltinName = resolved.builtinName,
        enchantRecipeName = resolved.recipeName,
        enchantSource = resolved.source,
        enchantIsNew = resolved.isNew == true,
        enchantIsCustom = resolved.isCustom == true,
        enchantPending = resolved.pending == true,
        bidAmount = safeBid,
        minBid = safeMinBid,
        buyoutAmount = safeBuyout,
        hasBuyout = safeBuyout > 0,
        timeLeft = timeLeft,
        containsOwnerItem = isOwn,
        seenAt = Compat.Now(),
        hydrated = false,
    }

    self:HydrateRow(row, false)
    if not row.hydrated or row.enchantPending then
        self:QueueHydration(row)
    end

    self.results[#self.results + 1] = row
    self.stats.enchantedFound = #self.results

    if self:RowMatchesFilter(row, self.filterConfig) then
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
    return "enchanted"
end

function Scanner:CompleteReplicateScan()
    if self.state ~= Scanner.STATE.SCANNING then
        return
    end
    -- Detect stale/unreadable replicate buffer (0 gear links returned out of real gear entries)
    -- instead of falsely claiming 0 enchanted items!
    if (self.stats.replicateGearCount or 0) > 0 and (self.stats.replicateLinksRead or 0) == 0 then
        local reason = self.replicateFromCache
            and "Cached AH snapshot had unreadable item links — switching to Fast Live Scan..."
            or "Turbo snapshot returned 0 readable gear links — switching to Fast Live Scan..."
        ns:Debug("Replicate links unreadable (gear=" .. tostring(self.stats.replicateGearCount)
            .. ", missing=" .. tostring(self.stats.replicateLinksMissing) .. "); falling back to Live Scan.")
        self:FallbackToLiveFromReplicate(reason)
        return
    end
    self:Finish()
end

function Scanner:OnReplicateItemLoaded(itemID, success, authoritative)
    if self.state ~= Scanner.STATE.SCANNING then
        return
    end
    local id = Compat.SafeNumber(itemID)
    if not id or not self.replicatePendingByItemID or not self.replicatePendingByItemID[id] then
        return
    end

    local indices = self.replicatePendingByItemID[id]
    local playerName = UnitName and Compat.SafeString(Compat.SafeCall(UnitName, "player")) or nil
    local foundBefore = self.stats.enchantedFound

    if authoritative or success == false then
        self.replicatePendingByItemID[id] = nil
        self.replicatePendingUniqueCount = math_max(0, (self.replicatePendingUniqueCount or 1) - 1)
        for _, idx in ipairs(indices) do
            self:InspectReplicateIndex(idx, playerName, false)
        end
    else
        -- Opportunistic GET_ITEM_INFO_RECEIVED: finalize indices whose links are already readable;
        -- keep any still-nil links waiting for ITEM_DATA_LOAD_RESULT.
        local stillPending = {}
        for _, idx in ipairs(indices) do
            local link = Compat.SafeString(Compat.SafeCall(C_AuctionHouse.GetReplicateItemLink, idx))
            if link and link ~= "" then
                self:InspectReplicateIndex(idx, playerName, false)
            else
                stillPending[#stillPending + 1] = idx
            end
        end
        if #stillPending > 0 then
            self.replicatePendingByItemID[id] = stillPending
        else
            self.replicatePendingByItemID[id] = nil
            self.replicatePendingUniqueCount = math_max(0, (self.replicatePendingUniqueCount or 1) - 1)
        end
    end

    if self.stats.enchantedFound > foundBefore then
        self:Emit("RESULTS_CHANGED", self.results)
    end

    if self.subPhase == "REPLICATE_WAIT_ITEMS" then
        if self.replicatePendingUniqueCount <= 0 then
            self:CompleteReplicateScan()
        else
            -- Extend idle timeout while items are actively streaming in (up to max deadline).
            local now = Compat.GetTime()
            if self.replicateLoadMaxDeadline then
                self.replicateLoadDeadline = math_min(
                    self.replicateLoadMaxDeadline,
                    math_max(self.replicateLoadDeadline or now, now + REPLICATE_ITEM_LOAD_IDLE_TIMEOUT)
                )
            end
            local tag = self.replicateFromCache and "Cache Snapshot" or "Turbo Scan"
            self:SetStatus(string_format(
                "%s: loading %d gear items | %d enchanted",
                tag, self.replicatePendingUniqueCount, self.stats.enchantedFound
            ))
        end
    end
end

function Scanner:FinishReplicatePendingSweep()
    if self.state ~= Scanner.STATE.SCANNING then
        return
    end
    local playerName = UnitName and Compat.SafeString(Compat.SafeCall(UnitName, "player")) or nil
    local foundBefore = self.stats.enchantedFound

    for itemID, indices in pairs(self.replicatePendingByItemID) do
        for _, idx in ipairs(indices) do
            self:InspectReplicateIndex(idx, playerName, false)
        end
        self.replicatePendingByItemID[itemID] = nil
    end
    self.replicatePendingUniqueCount = 0

    if self.stats.enchantedFound > foundBefore then
        self:Emit("RESULTS_CHANGED", self.results)
    end
    self:CompleteReplicateScan()
end

-- Fast batch processor for Turbo ReplicateItems snapshot (500 auctions per frame + async gear loading!)
function Scanner:ProcessReplicateBatch()
    if self.state ~= Scanner.STATE.SCANNING or self.subPhase ~= "REPLICATE_READ" then
        return
    end

    local total = self.replicateTotal or 0
    if total <= 0 then
        self:Finish("Turbo Scan complete: 0 auctions returned by the Auction House.")
        return
    end

    local startIdx = self.replicateCursor
    local endIdx = math_min(total - 1, startIdx + REPLICATE_BATCH_SIZE - 1)
    local foundBefore = self.stats.enchantedFound
    local playerName = UnitName and Compat.SafeString(Compat.SafeCall(UnitName, "player")) or nil

    for idx = startIdx, endIdx do
        self.stats.listingsInspected = self.stats.listingsInspected + 1
        self:InspectReplicateIndex(idx, playerName, true)
    end

    self.replicateCursor = endIdx + 1
    self.stats.replicateCursor = self.replicateCursor

    if self.stats.enchantedFound > foundBefore then
        self:Emit("RESULTS_CHANGED", self.results)
    end

    local tag = self.replicateFromCache and "Cache Snapshot" or "Turbo Scan"
    self:SetStatus(string_format(
        "%s: %d / %d auctions | %d enchanted",
        tag, self.replicateCursor, total, self.stats.enchantedFound
    ))

    if self.replicateCursor >= total then
        if (self.replicatePendingUniqueCount or 0) > 0 then
            local now = Compat.GetTime()
            self.subPhase = "REPLICATE_WAIT_ITEMS"
            self.replicateLoadDeadline = now + REPLICATE_ITEM_LOAD_TIMEOUT
            self.replicateLoadMaxDeadline = now + REPLICATE_ITEM_LOAD_MAX_TIMEOUT
            self.replicateLastRequeueAt = now
            self:SetStatus(string_format(
                "%s: loading %d gear items | %d enchanted",
                tag, self.replicatePendingUniqueCount, self.stats.enchantedFound
            ))
        else
            self:CompleteReplicateScan()
        end
    end
end

-- Live diagnostic helper for `/egf diag`: samples evenly across the client's replicate buffer.
function Scanner:DiagnoseReplicateBuffer(maxSample)
    local out = {
        supported = self:IsReplicateSupported(),
        total = 0,
        sampled = 0,
        validItemId = 0,
        gear = 0,
        hasAllInfo = 0,
        gearHasAllInfo = 0,
        linksNonNil = 0,
        gearLinksNonNil = 0,
        enchanted = 0,
        cooldown = self:GetReplicateCooldownRemaining(),
        isSystemReady = false,
        freshAt = self.replicateBufferFreshAt or 0,
        sampleEnchantedLink = nil,
        sampleGearLink = nil,
    }
    if C_AuctionHouse and type(C_AuctionHouse.IsThrottledMessageSystemReady) == "function" then
        out.isSystemReady = (Compat.SafeCall(C_AuctionHouse.IsThrottledMessageSystemReady) == true)
    end
    if not out.supported then
        return out
    end

    local total = Compat.SafeNumber(Compat.SafeCall(C_AuctionHouse.GetNumReplicateItems)) or 0
    out.total = total
    if total <= 0 then
        return out
    end

    local limit = math_max(1, tonumber(maxSample) or 2000)
    local step = math_max(1, math_floor(total / limit))
    for idx = 0, total - 1, step do
        out.sampled = out.sampled + 1
        local _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, saleStatus, itemId, hasAllInfo =
            Compat.SafeCall(C_AuctionHouse.GetReplicateItemInfo, idx)
        local safeId = Compat.SafeNumber(itemId)
        local ready = (Compat.SafeBoolean(hasAllInfo) == true)
        local link = Compat.SafeString(Compat.SafeCall(C_AuctionHouse.GetReplicateItemLink, idx))

        if ready then
            out.hasAllInfo = out.hasAllInfo + 1
        end
        if link and link ~= "" then
            out.linksNonNil = out.linksNonNil + 1
        end
        if safeId and safeId > 0 and Compat.SafeNumber(saleStatus) ~= 1 then
            out.validItemId = out.validItemId + 1
            local _, _, _, _, _, instClass = Compat.GetItemInfoInstant(safeId)
            local classNum = Compat.SafeNumber(instClass)
            if not classNum or classNum == Scanner.CLASS_WEAPON or classNum == Scanner.CLASS_ARMOR then
                out.gear = out.gear + 1
                if ready then
                    out.gearHasAllInfo = out.gearHasAllInfo + 1
                end
                if link and link ~= "" then
                    out.gearLinksNonNil = out.gearLinksNonNil + 1
                    if not out.sampleGearLink then
                        out.sampleGearLink = link
                    end
                    if EnchantParser:GetEnchantId(link) then
                        out.enchanted = out.enchanted + 1
                        if not out.sampleEnchantedLink then
                            out.sampleEnchantedLink = link
                        end
                    end
                end
            end
        end
    end

    return out
end

function Scanner:PrewarmUpcomingKeys()
    if not (C_AuctionHouse and type(C_AuctionHouse.GetItemKeyInfo) == "function") then
        return
    end
    local maxIdx = math_min(#self.browseKeys, self.groupIndex + PREWARM_AHEAD)
    for idx = self.groupIndex + 1, maxIdx do
        local key = self.browseKeys[idx]
        if key then
            Compat.SafeCall(C_AuctionHouse.GetItemKeyInfo, key)
        end
    end
end

function Scanner:SendQuery(action)
    local okReady, why = self:CanSendNow()
    if not okReady then
        if why == "rate_limit" then
            local wait = self:GetThrottleWaitSeconds()
            self:SetStatus(string_format(
                "Waiting for AH throttle (%ds) — Groups %d/%d | %d enchanted",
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

    if not self.hooksAttached or type(hooksecurefunc) ~= "function" then
        self:RecordRequest()
    end

    if not ok then
        self.awaiting = nil
        self:Cancel("Auction House query error: " .. tostring(ret))
        return false
    end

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

    -- Pre-warm upcoming item keys in Blizzard's cache so we avoid cache stalls!
    self:PrewarmUpcomingKeys()

    self:SetStatus(string_format(
        "Live Scan: group %d/%d | %d auctions | %d enchanted",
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

    local maxBuyoutGold = Compat.SafeNumber(tonumber(self.filterConfig and self.filterConfig.maxBuyoutGold)) or 0
    local maxCopper = maxBuyoutGold > 0 and (maxBuyoutGold * 10000) or 0
    local explicitSlot = Scanner.NormalizeEquipLoc(self.filterConfig and self.filterConfig.slotFilter)

    local last = math_min(#data, self.browseReadIndex + BROWSE_BATCH_SIZE - 1)
    for i = self.browseReadIndex, last do
        local rec = Compat.SafeTable(data[i])
        local key = rec and Scanner.CopyItemKey(rec.itemKey)
        local keyStr = key and Scanner.ItemKeyToString(key)
        if key and keyStr and key.battlePetSpeciesID == 0 and not self.browseKeySeen[keyStr] then
            -- Speed pruning 1: If user set maxBuyoutGold, skip groups whose cheapest price already exceeds it!
            local minPrice = Compat.SafeNumber(rec.minPrice)
            local prunedByPrice = (maxCopper > 0 and minPrice and minPrice > maxCopper)

            -- Speed pruning 2: Skip non-equipment or un-enchantable slots (e.g. Trinkets/Shirts/Tabards).
            local _, _, _, instEquipLoc, _, instClass = Compat.GetItemInfoInstant(key.itemID)
            local classNum = Compat.SafeNumber(instClass)
            local normLoc = Scanner.NormalizeEquipLoc(instEquipLoc)
            local validClass = (not classNum or classNum == Scanner.CLASS_WEAPON or classNum == Scanner.CLASS_ARMOR)
            local prunedBySlot = (explicitSlot == "" and normLoc ~= "" and UNENCHANTABLE_SLOTS[normLoc] == true)

            if prunedByPrice or prunedBySlot then
                self.browseKeySeen[keyStr] = true
                self.stats.groupsSkippedPruned = self.stats.groupsSkippedPruned + 1
            elseif validClass then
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
            self:Finish("No enchantable equipment matched the selected filters.")
            return
        end
        self.groupIndex = 0
        self.currentKey = nil
        self:AdvanceNextGroup(false)
        -- Dispatch immediately without waiting for next timer tick!
        local gen = self.generation
        Compat.After(0, function()
            if self.state == Scanner.STATE.SCANNING and self.generation == gen then
                self:Tick()
            end
        end)
    else
        self.subPhase = "BROWSE_MORE_SEND"
        self:SetStatus(string_format(
            "Loading browse pages (page %d, %d equipment groups)...",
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

    -- HOT PATH: Zero-allocation enchantId check immediately discards unenchanted items!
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
        rowID = auctionID,
        auctionID = auctionID,
        fromReplicate = false,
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
        enchantRecipeName = resolved.recipeName,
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
        -- Trigger next group immediately on next micro-frame instead of waiting for 40ms poll tick.
        local gen = self.generation
        Compat.After(0, function()
            if self.state == Scanner.STATE.SCANNING and self.generation == gen then
                self:Tick()
            end
        end)
    else
        self.subPhase = "ITEM_MORE_SEND"
    end
end

function Scanner:Tick()
    if self.state ~= Scanner.STATE.SCANNING then
        return
    end

    if Compat.InCombat() then
        self:Cancel("Scan interrupted: entered combat.")
        return
    end
    if not Compat.IsAHOpen() then
        self:Cancel("Scan interrupted: Auction House closed.")
        return
    end

    for _ = 1, 20 do
        if self.state ~= Scanner.STATE.SCANNING then
            return
        end
        local phase = self.subPhase
        local keyBefore = self.currentKeyStr

        if phase == "REPLICATE_SEND" then
            local sent = self:TrySendReplicate(false)
            if not sent and self.state == Scanner.STATE.SCANNING and self.subPhase == "REPLICATE_SEND" then
                if self.replicateSendDeadline and Compat.GetTime() >= self.replicateSendDeadline then
                    self:TrySendReplicate(true)
                end
            end
            return
        elseif phase == "REPLICATE_READ" then
            self:ProcessReplicateBatch()
            return
        elseif phase == "REPLICATE_WAIT_ITEMS" then
            if (self.replicatePendingUniqueCount or 0) <= 0 then
                self:CompleteReplicateScan()
                return
            end
            local now = Compat.GetTime()
            if self.replicateLoadDeadline and now >= self.replicateLoadDeadline then
                self:FinishReplicatePendingSweep()
                return
            end
            if now - (self.replicateLastRequeueAt or 0) >= REPLICATE_REQUEUE_INTERVAL then
                self.replicateLastRequeueAt = now
                for itemID in pairs(self.replicatePendingByItemID) do
                    Compat.RequestLoadItemDataByID(itemID)
                end
            end
            return
        elseif phase == "REPLICATE_WAIT" then
            local now = Compat.GetTime()
            if self.responseDeadline and now >= self.responseDeadline then
                -- If ReplicateItems timed out (e.g. another addon used the shared 15m server cooldown),
                -- try any populated in-memory buffer first; otherwise fall back cleanly to Fast Live Scan!
                if not self.replicateTriedCacheFallback then
                    local hasBuf, bufCount = self:HasCachedReplicateBuffer()
                    if hasBuf and bufCount > 0 then
                        self.replicateTriedCacheFallback = true
                        self:BeginReplicateRead(bufCount, true)
                        return
                    end
                end
                self:FallbackToLiveFromReplicate("Turbo snapshot timed out (shared 15m server cooldown may be active) — running Fast Live Scan...")
            else
                local elapsedSec = self.replicateRequestSentAt and math_max(0, math_floor(now - self.replicateRequestSentAt)) or 0
                if elapsedSec ~= self._lastReplicateWaitSec then
                    self._lastReplicateWaitSec = elapsedSec
                    self:Emit("PROGRESS", self:GetProgress())
                end
            end
            return
        elseif phase == "BROWSE_SEND" then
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
                        self:Cancel("Timed out waiting for Auction House response.")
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
    if event == "ITEM_DATA_LOAD_RESULT" then
        if self.state == Scanner.STATE.SCANNING then
            self:OnReplicateItemLoaded(arg1, arg2, true)
        end
        self:OnItemInfoReceived(arg1, arg2)
        return
    end

    if event == "GET_ITEM_INFO_RECEIVED" then
        if self.state == Scanner.STATE.SCANNING then
            self:OnReplicateItemLoaded(arg1, arg2, false)
        end
        self:OnItemInfoReceived(arg1, arg2)
        return
    end

    if event == "AUCTION_HOUSE_CLOSED" then
        self.liveVerifyRequest = nil
        if self.state == Scanner.STATE.SCANNING or self.state == Scanner.STATE.PAUSED then
            self:Cancel("Scan interrupted: Auction House closed.")
        end
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        self.liveVerifyRequest = nil
        if self.state == Scanner.STATE.SCANNING then
            self:Cancel("Scan interrupted: entered combat.")
        end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        self.liveVerifyRequest = nil
        if self.state == Scanner.STATE.SCANNING or self.state == Scanner.STATE.PAUSED then
            self:Cancel("Scan interrupted: zone transition.")
        end
        return
    end

    -- Track REPLICATE_ITEM_LIST_UPDATE passively even while IDLE (captures full scans from
    -- Auctionator/TSM/Goblindex too, and only stamps the real 15m cooldown once data actually arrives).
    if event == "REPLICATE_ITEM_LIST_UPDATE" then
        local count = Compat.SafeNumber(Compat.SafeCall(C_AuctionHouse.GetNumReplicateItems)) or 0
        if count <= 0 then
            return
        end
        self.replicateBufferFreshAt = Compat.Now()
        if Database then
            Database:SetSetting("lastReplicateAt", Compat.Now())
        end
        if self.state == Scanner.STATE.SCANNING
            and (self.subPhase == "REPLICATE_WAIT" or self.subPhase == "REPLICATE_SEND") then
            self:BeginReplicateRead(count, false)
        else
            self:Emit("PROGRESS", self:GetProgress())
        end
        return
    end

    if (event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED")
        and self.liveVerifyRequest then
        if self:HandleLiveVerifyEvent(arg1) then
            return
        end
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
        if self.subPhase == "REPLICATE_SEND"
            or self.subPhase == "BROWSE_SEND" or self.subPhase == "BROWSE_MORE_SEND"
            or self.subPhase == "ITEM_SEND" or self.subPhase == "ITEM_MORE_SEND" then
            self:Tick()
        end
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" or event == "AUCTION_HOUSE_BROWSE_FAILURE" then
        if self.subPhase == "REPLICATE_WAIT" then
            -- AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED is global across all addons; ignore browse failures
            -- or late drops (> 1.5s after our ReplicateItems call) that belong to another addon's scan.
            if event == "AUCTION_HOUSE_BROWSE_FAILURE" then
                return
            end
            local sinceSent = Compat.GetTime() - (self.replicateRequestSentAt or 0)
            if sinceSent > 1.5 then
                return
            end
            if (self.replicateDropRetries or 0) < MAX_REPLICATE_DROP_RETRIES then
                self.replicateDropRetries = (self.replicateDropRetries or 0) + 1
                self.subPhase = "REPLICATE_SEND"
                local now = Compat.GetTime()
                self.replicateRetryAfter = now + REPLICATE_DROP_BACKOFF
                self.replicateSendDeadline = now + REPLICATE_SEND_TIMEOUT
                self:SetStatus("Turbo Scan: AH busy, retrying snapshot...")
                return
            end
            if not self.replicateTriedCacheFallback then
                local hasBuf, bufCount = self:HasCachedReplicateBuffer()
                if hasBuf and bufCount > 0 then
                    self.replicateTriedCacheFallback = true
                    self:BeginReplicateRead(bufCount, true)
                    return
                end
            end
            self:FallbackToLiveFromReplicate("Turbo snapshot dropped by AH — running Fast Live Scan...")
            return
        end
        if self.subPhase == "BROWSE_WAIT" or self.subPhase == "ITEM_WAIT" then
            self.awaiting = nil
            self.requestRetries = (self.requestRetries or 0) + 1
            if self.requestRetries <= MAX_REQUEST_RETRIES then
                self.subPhase = (self.subPhase == "BROWSE_WAIT")
                    and (self.stats.browsePages > 0 and "BROWSE_MORE_SEND" or "BROWSE_SEND")
                    or (self.itemCount > 0 and "ITEM_MORE_SEND" or "ITEM_SEND")
            elseif self.subPhase == "BROWSE_WAIT" then
                self:Cancel("Auction House rejected browse query. Narrow filters and retry.")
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

    local resolved = {
        enchantId = row.enchantId,
        name = row.enchantName,
        builtinName = row.enchantBuiltinName,
        recipeName = row.enchantRecipeName,
    }
    if not EnchantParser:MatchesFilter(resolved, cfg) then
        return false
    end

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
        return (a.rowID or a.auctionID or 0) < (b.rowID or b.auctionID or 0)
    end)

    return filtered
end
