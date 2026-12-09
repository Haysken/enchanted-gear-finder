-- Offline unit tests for EnchantedGearFinder Phase 2 (Scanner.lua)
-- Runs under real Lua 5.1 (Lupa) with mocked WoW Forever 16001 C_AuctionHouse APIs.

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("ASSERTION FAILED (%s): expected %s, got %s",
            tostring(message or ""), tostring(expected), tostring(actual)), 2)
    end
end

local function assertTrue(value, message)
    if not value then
        error("ASSERTION FAILED (" .. tostring(message or "") .. "): expected truthy, got " .. tostring(value), 2)
    end
end

local function assertFalse(value, message)
    if value then
        error("ASSERTION FAILED (" .. tostring(message or "") .. "): expected falsy, got " .. tostring(value), 2)
    end
end

-- Mock time, timers, hooks, combat, AH frame, and WoW 16001 globals
local simTime = 1000.0
local inCombat = false
local ahOpen = true
local throttleReady = true
local soundLog = {}
local chatLog = {}
local timers = {}
local hookRegistry = {}
local requestedItemIDs = {}

_G.issecretvalue = function() return false end
_G.GetLocale = function() return "enUS" end
_G.GetTime = function() return simTime end
_G.time = os.time
_G.GetBuildInfo = function() return "1.60.1", "70938", "Dec 2026", 16001 end
_G.InCombatLockdown = function() return inCombat end
_G.ENCHANTED_TOOLTIP_LINE = "Enchanted: %s"
_G.SOUNDKIT = { READY_CHECK = 8960, AUCTION_WINDOW_OPEN = 5274 }
_G.PlaySound = function(id) soundLog[#soundLog + 1] = id end

_G.C_Timer = {
    After = function(delay, fn)
        timers[#timers + 1] = { runAt = simTime + (delay or 0), fn = fn }
    end,
}

local function flushTimers(advanceSec)
    if advanceSec and advanceSec > 0 then
        simTime = simTime + advanceSec
    end
    local guard = 0
    while guard < 50 do
        guard = guard + 1
        local due = {}
        local keep = {}
        for _, t in ipairs(timers) do
            if t.runAt <= simTime then
                due[#due + 1] = t
            else
                keep[#keep + 1] = t
            end
        end
        timers = keep
        if #due == 0 then
            break
        end
        for _, t in ipairs(due) do
            t.fn()
        end
    end
end

_G.hooksecurefunc = function(tbl, methodName, hookFn)
    local orig = tbl[methodName]
    tbl[methodName] = function(...)
        local r1, r2, r3 = orig(...)
        hookFn(...)
        return r1, r2, r3
    end
    hookRegistry[methodName] = true
end

_G.AuctionHouseFrame = {
    IsShown = function() return ahOpen end,
}

_G.DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, text)
        chatLog[#chatLog + 1] = text
    end,
}

_G.Enum = {
    ItemClass = { Weapon = 2, Armor = 4 },
    TooltipDataLineType = { None = 0, ItemEnchantmentPermanent = 15 },
    AuctionHouseFilter = {
        PoorQuality = 4,
        CommonQuality = 5,
        UncommonQuality = 6,
        RareQuality = 7,
        EpicQuality = 8,
        LegendaryQuality = 9,
    },
}

-- Mock item info & tooltips
local mockItemInfo = {}
local mockItemInstant = {}
local mockTooltips = {}

_G.C_Item = {
    GetItemInfo = function(link)
        local row = mockItemInfo[link]
        if not row then
            return nil
        end
        return row.name, link, row.quality, row.iLvl or 60, row.reqLevel, row.type or "Armor",
            row.subType, 1, row.equipLoc, row.icon, 0, row.classID, row.subClassID
    end,
    GetItemInfoInstant = function(item)
        local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
        local row = mockItemInstant[id]
        if not row then
            return id
        end
        return id, row.type or "Armor", row.subType or "", row.equipLoc or "", row.icon or 134400, row.classID, row.subClassID
    end,
    RequestLoadItemDataByID = function(id)
        requestedItemIDs[id] = true
    end,
    GetItemSubClassInfo = function(classID, subClassID)
        if classID == 2 and subClassID == 7 then return "One-Handed Swords" end
        if classID == 4 and subClassID == 4 then return "Plate" end
        return nil
    end,
}

_G.C_TooltipInfo = {
    GetHyperlink = function(link)
        return mockTooltips[link]
    end,
}

-- Mock C_AuctionHouse state
local ahLog = {}
local mockBrowsePages = {}
local mockBrowsePageIdx = 0
local mockItemKeyInfo = {}
local mockSearchPages = {}
local mockSearchPageIdx = {}

local function keyStr(k)
    return string.format("%d:%d:%d:%d", k.itemID, k.itemLevel or 0, k.itemSuffix or 0, k.battlePetSpeciesID or 0)
end

_G.C_AuctionHouse = {
    GetAuctionItemSubClasses = function(classID)
        if classID == 2 then return { 0, 1, 7, 8, 15 } end
        if classID == 4 then return { 1, 2, 3, 4, 6, 0 } end
        return {}
    end,
    IsThrottledMessageSystemReady = function()
        return throttleReady
    end,
    SendBrowseQuery = function(query)
        ahLog[#ahLog + 1] = { fn = "SendBrowseQuery", query = query }
        mockBrowsePageIdx = 1
    end,
    RequestMoreBrowseResults = function()
        ahLog[#ahLog + 1] = { fn = "RequestMoreBrowseResults" }
        mockBrowsePageIdx = math.min(#mockBrowsePages, mockBrowsePageIdx + 1)
        return false
    end,
    GetBrowseResults = function()
        local combined = {}
        for p = 1, mockBrowsePageIdx do
            for _, rec in ipairs(mockBrowsePages[p] or {}) do
                combined[#combined + 1] = rec
            end
        end
        return combined
    end,
    HasFullBrowseResults = function()
        return mockBrowsePageIdx >= #mockBrowsePages
    end,
    GetItemKeyInfo = function(k)
        return mockItemKeyInfo[keyStr(k)]
    end,
    SendSearchQuery = function(k, sorts, splitOwned, minLevel, maxLevel)
        local ks = keyStr(k)
        ahLog[#ahLog + 1] = { fn = "SendSearchQuery", key = ks, splitOwned = splitOwned }
        mockSearchPageIdx[ks] = 1
    end,
    RequestMoreItemSearchResults = function(k)
        local ks = keyStr(k)
        ahLog[#ahLog + 1] = { fn = "RequestMoreItemSearchResults", key = ks }
        local pages = mockSearchPages[ks] or {}
        mockSearchPageIdx[ks] = math.min(#pages, (mockSearchPageIdx[ks] or 1) + 1)
        return false
    end,
    HasSearchResults = function(k)
        local ks = keyStr(k)
        return mockSearchPages[ks] ~= nil and (mockSearchPageIdx[ks] or 0) >= 1
    end,
    GetNumItemSearchResults = function(k)
        local ks = keyStr(k)
        local pages = mockSearchPages[ks] or {}
        local total = 0
        for p = 1, (mockSearchPageIdx[ks] or 0) do
            total = total + #(pages[p] or {})
        end
        return total
    end,
    HasFullItemSearchResults = function(k)
        local ks = keyStr(k)
        local pages = mockSearchPages[ks] or {}
        return (mockSearchPageIdx[ks] or 0) >= #pages
    end,
    GetItemSearchResultInfo = function(k, index)
        local ks = keyStr(k)
        local pages = mockSearchPages[ks] or {}
        local cursor = 0
        for p = 1, (mockSearchPageIdx[ks] or 0) do
            for _, item in ipairs(pages[p] or {}) do
                cursor = cursor + 1
                if cursor == index then
                    return item
                end
            end
        end
        return nil
    end,
}

-- Load addon files in exact TOC order
local ns = {}
local function loadAddonFile(path)
    local chunk, err = loadfile(path)
    if not chunk then
        error("Syntax/load error in " .. path .. ": " .. tostring(err))
    end
    chunk("EnchantedGearFinder", ns)
end

local root = "EnchantedGearFinder"
loadAddonFile(root .. "/Compat.lua")
loadAddonFile(root .. "/Database.lua")
loadAddonFile(root .. "/EnchantParser.lua")
loadAddonFile(root .. "/Scanner.lua")
loadAddonFile(root .. "/Core.lua")

local Scanner = ns.Scanner
local Database = ns.Database

local passed = 0
local function runTest(name, fn)
    ahLog = {}
    soundLog = {}
    chatLog = {}
    timers = {}
    requestedItemIDs = {}
    throttleReady = true
    ahOpen = true
    inCombat = false
    Scanner:Cancel()
    Scanner:ClearResults()
    Scanner.requestTimes = {}
    fn()
    passed = passed + 1
    print("[PASS] " .. name)
end

-- Test 1: BuildBrowseQuery server-side filters
runTest("BuildBrowseQuery optimizes equipment class, subclass, slot, quality, and level", function()
    local qAll = Scanner.BuildBrowseQuery({})
    assertEqual(#qAll.itemClassFilters, 2, "all equipment restricts to Weapon + Armor")
    assertEqual(qAll.itemClassFilters[1].classID, 2, "Weapon classID")
    assertEqual(qAll.itemClassFilters[2].classID, 4, "Armor classID")

    local qChest = Scanner.BuildBrowseQuery({
        classFilter = 4,
        subClassFilter = 4,
        slotFilter = "INVTYPE_CHEST",
        minLevel = 40,
        maxLevel = 60,
        minQuality = 3,
    })
    assertEqual(#qChest.itemClassFilters, 2, "Chest includes Chest(5) + Robe(20)")
    assertEqual(qChest.itemClassFilters[1].subClassID, 4, "Plate subclass")
    assertEqual(qChest.itemClassFilters[1].inventoryType, 5, "Chest invType")
    assertEqual(qChest.itemClassFilters[2].inventoryType, 20, "Robe invType")
    assertEqual(qChest.minLevel, 40, "minLevel")
    assertEqual(qChest.maxLevel, 60, "maxLevel")
    assertEqual(#qChest.filters, 3, "Rare + Epic + Legendary filters")

    local qCloak = Scanner.BuildBrowseQuery({ slotFilter = "INVTYPE_CLOAK" })
    assertEqual(#qCloak.itemClassFilters, 1, "Cloak single filter")
    assertEqual(qCloak.itemClassFilters[1].classID, 4, "Cloak defaults to Armor")
    assertEqual(qCloak.itemClassFilters[1].inventoryType, 16, "Cloak invType")

    local qClamped = Scanner.BuildBrowseQuery({ minLevel = 55, maxLevel = 30 })
    assertEqual(qClamped.minLevel, 30, "minLevel clamped to maxLevel")
    assertEqual(qClamped.maxLevel, 30, "maxLevel preserved")
end)

-- Test 2: Full 2-stage paginated scan discards unenchanted & commodities, learns custom Forever enchant
runTest("Full 2-stage paginated scan keeps ONLY enchanted gear and learns custom enchants", function()
    local swordKey = { itemID = 19019, itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }
    local herbKey  = { itemID = 13464, itemLevel = 1,  itemSuffix = 0, battlePetSpeciesID = 0 }
    local chestKey = { itemID = 250200, itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }

    mockBrowsePages = {
        { { itemKey = swordKey }, { itemKey = herbKey } },
        { { itemKey = chestKey } },
    }
    mockItemKeyInfo = {
        ["19019:60:0:0"]  = { itemName = "Thunderfury", isCommodity = false, quality = 5, iconFileID = 135340 },
        ["13464:1:0:0"]   = { itemName = "Golden Sansam", isCommodity = true, quality = 1, iconFileID = 134212 },
        ["250200:60:0:0"] = { itemName = "Forever Plate Chest", isCommodity = false, quality = 4, iconFileID = 132624 },
    }
    mockItemInstant = {
        [19019]  = { classID = 2, subClassID = 7, equipLoc = "INVTYPE_WEAPON", icon = 135340 },
        [13464]  = { classID = 4, subClassID = 0 }, -- allow past browse to test isCommodity skip!
        [250200] = { classID = 4, subClassID = 4, equipLoc = "INVTYPE_CHEST", icon = 132624 },
    }

    local swordPlain    = "|cffff8000|Hitem:19019:0:::::::60|h[Thunderfury]|h|r"
    local swordCrusader = "|cffff8000|Hitem:19019:1900:::::::60|h[Thunderfury]|h|r"
    local chestPlain    = "|cffa335ee|Hitem:250200::::::::60|h[Forever Plate Chest]|h|r"
    local chestCustom   = "|cffa335ee|Hitem:250200:259123:::::::60|h[Forever Plate Chest]|h|r"

    mockItemInfo[swordCrusader] = { name = "Thunderfury", quality = 5, reqLevel = 60, subType = "One-Handed Swords", equipLoc = "INVTYPE_WEAPON", icon = 135340, classID = 2, subClassID = 7 }
    mockItemInfo[chestCustom]   = { name = "Forever Plate Chest", quality = 4, reqLevel = 58, subType = "Plate", equipLoc = "INVTYPE_CHEST", icon = 132624, classID = 4, subClassID = 4 }

    mockTooltips[swordCrusader] = {
        lines = {
            { leftText = "Thunderfury", leftColor = { r = 1, g = 0.5, b = 0 } },
            { leftText = "Enchanted: Crusader", leftColor = { r = 0, g = 1, b = 0 }, type = 15 },
        },
    }
    mockTooltips[chestCustom] = {
        lines = {
            { leftText = "Forever Plate Chest", leftColor = { r = 0.64, g = 0.21, b = 0.93 } },
            { leftText = "Enchanted: +12 Forever Resilience", leftColor = { r = 0, g = 1, b = 0 }, type = 15 },
        },
    }

    mockSearchPages = {
        ["19019:60:0:0"] = {
            {
                { auctionID = 101, itemKey = swordKey, itemLink = swordPlain, buyoutAmount = 500000, minBid = 400000 },
            },
            {
                { auctionID = 102, itemKey = swordKey, itemLink = swordCrusader, buyoutAmount = 950000, minBid = 800000 },
            },
        },
        ["250200:60:0:0"] = {
            {
                { auctionID = 201, itemKey = chestKey, itemLink = chestPlain, buyoutAmount = 100000, minBid = 90000 },
                { auctionID = 202, itemKey = chestKey, itemLink = chestCustom, buyoutAmount = 0, minBid = 250000, bidAmount = 250000 },
            },
        },
    }
    mockSearchPageIdx = {}

    local ok = Scanner:Start({ anyEnchant = true })
    assertTrue(ok, "scan started")
    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "state SCANNING")

    -- Browse page 1 arrives -> Scanner requests page 2
    Scanner:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers(0.05)
    assertEqual(Scanner.stats.browsePages, 1, "browse page 1 counted")
    -- Browse page 2 arrives -> advances into swordKey & sends SendSearchQuery
    Scanner:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
    flushTimers(0.05)

    -- Sword page 1 arrives (plain sword discarded) -> requests page 2
    Scanner:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", swordKey)
    flushTimers(0.05)
    -- Sword page 2 arrives (Crusader sword found) -> skips herbKey (commodity) -> sends chestKey search
    Scanner:OnEvent("ITEM_SEARCH_RESULTS_ADDED", swordKey)
    flushTimers(0.05)
    -- Chest page 1 arrives (1 plain discarded, 1 custom Forever enchant found) -> finishes DONE!
    Scanner:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", chestKey)
    flushTimers(0.05)

    assertEqual(Scanner.state, Scanner.STATE.DONE, "scan finished DONE")
    assertEqual(Scanner.stats.groupsSkippedCommodity, 1, "commodity skipped")
    assertEqual(Scanner.stats.listingsInspected, 4, "4 total listings inspected")
    assertEqual(Scanner.stats.enchantedFound, 2, "only 2 enchanted auctions kept")
    assertEqual(#Scanner:GetResults(), 2, "results array has 2 entries")
    assertEqual(Scanner:GetResults()[1].enchantId, 1900, "first is Crusader")
    assertEqual(Scanner:GetResults()[2].enchantId, 259123, "second is custom Forever enchant")
    assertEqual(Scanner:GetResults()[2].enchantName, "+12 Forever Resilience", "custom enchant resolved via tooltip")
    assertTrue(Scanner:GetResults()[2].enchantIsNew, "custom enchant flagged NEW")
    assertTrue(Database:GetLearnedEnchant(259123) ~= nil, "custom enchant persisted in Database")
    assertTrue(#soundLog >= 1, "finish sound played")
end)

-- Test 3: Pause & Resume mid-scan
runTest("Pause and Resume continue cleanly without duplicating auctions", function()
    local key1 = { itemID = 19019, itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }
    local swordCrusader = "|cffff8000|Hitem:19019:1900:::::::60|h[Thunderfury]|h|r"
    mockBrowsePages = { { { itemKey = key1 } } }
    mockItemKeyInfo = { ["19019:60:0:0"] = { itemName = "Thunderfury", isCommodity = false, quality = 5 } }
    mockSearchPages = {
        ["19019:60:0:0"] = {
            { { auctionID = 301, itemKey = key1, itemLink = swordCrusader, buyoutAmount = 500000, minBid = 400000 } },
        },
    }
    mockSearchPageIdx = {}

    assertTrue(Scanner:Start({ anyEnchant = true }), "start ok")
    Scanner:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers(0.05)
    assertEqual(Scanner.subPhase, "ITEM_WAIT", "waiting for item search")

    assertTrue(Scanner:Pause(), "pause ok")
    assertEqual(Scanner.state, Scanner.STATE.PAUSED, "state PAUSED")
    local logCountWhilePaused = #ahLog
    flushTimers(0.5)
    assertEqual(#ahLog, logCountWhilePaused, "zero AH queries sent while paused")

    assertTrue(Scanner:Resume(), "resume ok")
    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "state back to SCANNING")
    Scanner:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key1)
    flushTimers(0.05)

    assertEqual(Scanner.state, Scanner.STATE.DONE, "scan finished after resume")
    assertEqual(#Scanner:GetResults(), 1, "exactly 1 enchanted result")
end)

-- Test 4: External AH search conflict auto-pauses cleanly
runTest("External C_AuctionHouse query pauses active scan gracefully", function()
    local key1 = { itemID = 19019, itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }
    mockBrowsePages = { { { itemKey = key1 } } }
    mockItemKeyInfo = { ["19019:60:0:0"] = { itemName = "Thunderfury", isCommodity = false, quality = 5 } }

    assertTrue(Scanner:Start({ anyEnchant = true }), "start ok")
    -- Simulate Auctionator or user firing another browse query
    C_AuctionHouse.SendBrowseQuery({ searchString = "Copper Ore" })
    flushTimers(0.05)
    assertEqual(Scanner.state, Scanner.STATE.PAUSED, "external search auto-paused scan")
end)

-- Test 5: Uncached item hydration via GET_ITEM_INFO_RECEIVED without blocking scan
runTest("Uncached item hydrates asynchronously on GET_ITEM_INFO_RECEIVED", function()
    local key1 = { itemID = 250999, itemLevel = 55, itemSuffix = 0, battlePetSpeciesID = 0 }
    local link = "|cff0070dd|Hitem:250999:259888:::::::55|h[Uncached Dagger]|h|r"
    mockBrowsePages = { { { itemKey = key1 } } }
    mockItemKeyInfo = { ["250999:55:0:0"] = { itemName = "Uncached Dagger", isCommodity = false, quality = 3 } }
    mockItemInstant[250999] = { classID = 2, subClassID = 15, equipLoc = "INVTYPE_WEAPON", icon = 135641 }
    mockItemInfo[link] = nil
    mockTooltips[link] = nil
    mockSearchPages = {
        ["250999:55:0:0"] = {
            { { auctionID = 401, itemKey = key1, itemLink = link, buyoutAmount = 120000, minBid = 100000 } },
        },
    }
    mockSearchPageIdx = {}

    assertTrue(Scanner:Start({ anyEnchant = true }), "start ok")
    Scanner:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers(0.05)
    Scanner:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key1)
    assertTrue(requestedItemIDs[250999], "requested item data load")

    -- Simulate item finishing download and tooltip becoming available before finalize
    mockItemInfo[link] = { name = "Shadowfang of Forever", quality = 3, reqLevel = 55, subType = "Daggers", equipLoc = "INVTYPE_WEAPON", icon = 135641, classID = 2, subClassID = 15 }
    mockTooltips[link] = {
        lines = {
            { leftText = "Shadowfang of Forever", leftColor = { r = 0, g = 0.44, b = 0.87 } },
            { leftText = "Enchanted: +18 Shadowstrike", leftColor = { r = 0, g = 1, b = 0 }, type = 15 },
        },
    }
    -- Re-run hydration as if GET_ITEM_INFO_RECEIVED fired mid-scan
    local row = Scanner:GetResults()[1]
    row.enchantPending = true
    row.hydrated = false
    Scanner.pendingHydrationByItemID[250999] = { row }
    Scanner:OnEvent("GET_ITEM_INFO_RECEIVED", 250999, true)

    assertEqual(row.itemName, "Shadowfang of Forever", "item name hydrated")
    assertEqual(row.reqLevel, 55, "reqLevel hydrated")
    assertEqual(row.enchantName, "+18 Shadowstrike", "custom enchant hydrated from tooltip")
    assertFalse(row.enchantPending, "no longer pending")
end)

-- Test 6: AH Close & Combat immediately cancel scan with zero errors
runTest("AUCTION_HOUSE_CLOSED and combat immediately stop scan safely", function()
    local key1 = { itemID = 19019, itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }
    mockBrowsePages = { { { itemKey = key1 } } }

    assertTrue(Scanner:Start({ anyEnchant = true }), "start ok")
    ahOpen = false
    Scanner:OnEvent("AUCTION_HOUSE_CLOSED")
    assertEqual(Scanner.state, Scanner.STATE.IDLE, "cancelled on AH close")

    local okClosed, reasonClosed = Scanner:Start({ anyEnchant = true })
    assertFalse(okClosed, "cannot start with AH closed")
    assertTrue(reasonClosed:find("Auction House", 1, true) ~= nil, "clear closed message")

    ahOpen = true
    assertTrue(Scanner:Start({ anyEnchant = true }), "start ok again")
    inCombat = true
    Scanner:OnEvent("PLAYER_REGEN_DISABLED")
    assertEqual(Scanner.state, Scanner.STATE.IDLE, "cancelled on combat")
end)

-- Test 7: Throttling wait & dropped message retry recovery
runTest("Throttled AH system waits cleanly and recovers from dropped message", function()
    local key1 = { itemID = 19019, itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }
    local link = "|cffff8000|Hitem:19019:1900:::::::60|h[Thunderfury]|h|r"
    mockBrowsePages = { { { itemKey = key1 } } }
    mockItemKeyInfo = { ["19019:60:0:0"] = { itemName = "Thunderfury", isCommodity = false, quality = 5 } }
    mockSearchPages = {
        ["19019:60:0:0"] = {
            { { auctionID = 501, itemKey = key1, itemLink = link, buyoutAmount = 300000, minBid = 200000 } },
        },
    }
    mockSearchPageIdx = {}

    throttleReady = false
    assertTrue(Scanner:Start({ anyEnchant = true }), "start ok while throttled")
    assertEqual(#ahLog, 0, "no browse query sent while throttle not ready")

    throttleReady = true
    Scanner:OnEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
    assertEqual(#ahLog, 1, "browse query sent once throttle ready")

    -- Drop the browse message -> Scanner should retry automatically on next tick
    Scanner:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
    flushTimers(0.1)
    assertEqual(#ahLog, 2, "browse query retried after drop")

    Scanner:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers(0.05)
    Scanner:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key1)
    flushTimers(0.05)
    assertEqual(Scanner.state, Scanner.STATE.DONE, "finished cleanly after retry")
end)

-- Test 8: Local instant re-filtering and sorting (bid-only always at bottom for buyout sort)
runTest("FilterResults filters locally and keeps bid-only items at bottom for buyout sort", function()
    Scanner.results = {
        { auctionID = 1, itemName = "Alpha Sword", enchantId = 1900, enchantName = "Crusader", classID = 2, subClassID = 7, equipLoc = "INVTYPE_WEAPON", slotLabel = "One-Hand", reqLevel = 55, quality = 3, bidAmount = 100000, buyoutAmount = 500000, hasBuyout = true },
        { auctionID = 2, itemName = "Beta Chest", enchantId = 1891, enchantName = "+4 All Stats", classID = 4, subClassID = 4, equipLoc = "INVTYPE_CHEST", slotLabel = "Chest", reqLevel = 60, quality = 4, bidAmount = 200000, buyoutAmount = 0, hasBuyout = false },
        { auctionID = 3, itemName = "Gamma Dagger", enchantId = 803, enchantName = "Fiery Weapon", classID = 2, subClassID = 15, equipLoc = "INVTYPE_WEAPON", slotLabel = "One-Hand", reqLevel = 19, quality = 2, bidAmount = 50000, buyoutAmount = 150000, hasBuyout = true },
    }

    local asc = Scanner:FilterResults({ anyEnchant = true }, "buyout", true)
    assertEqual(asc[1].auctionID, 3, "cheapest buyout first (asc)")
    assertEqual(asc[2].auctionID, 1, "higher buyout second (asc)")
    assertEqual(asc[3].auctionID, 2, "bid-only last (asc)")

    local desc = Scanner:FilterResults({ anyEnchant = true }, "buyout", false)
    assertEqual(desc[1].auctionID, 1, "highest buyout first (desc)")
    assertEqual(desc[2].auctionID, 3, "lower buyout second (desc)")
    assertEqual(desc[3].auctionID, 2, "bid-only STILL last (desc)")

    local onlyBuyoutCheap = Scanner:FilterResults({ anyEnchant = true, onlyBuyout = true, maxBuyoutGold = 20 }, "buyout", true)
    assertEqual(#onlyBuyoutCheap, 1, "only buyout <= 20g")
    assertEqual(onlyBuyoutCheap[1].auctionID, 3, "Gamma Dagger (15g)")

    local specificEnchant = Scanner:FilterResults({ anyEnchant = false, selectedEnchantIds = { [1900] = true } }, "item", true)
    assertEqual(#specificEnchant, 1, "only Crusader")
    assertEqual(specificEnchant[1].auctionID, 1, "Alpha Sword")

    local twinkFilter = Scanner:FilterResults({ anyEnchant = true, maxLevel = 19, classFilter = 2 }, "level", true)
    assertEqual(#twinkFilter, 1, "level <= 19 weapons")
    assertEqual(twinkFilter[1].auctionID, 3, "Gamma Dagger")
end)

-- Test 9: Slash commands integration
runTest("Slash commands /egf scan, pause, resume, stop, results work cleanly", function()
    local key1 = { itemID = 19019, itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }
    mockBrowsePages = { { { itemKey = key1 } } }
    ns.HandleSlashCommand("scan weapons")
    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "scan started via /egf scan weapons")
    assertEqual(Scanner.browseQuery.itemClassFilters[1].classID, 2, "weapons filter applied")
    ns.HandleSlashCommand("pause")
    assertEqual(Scanner.state, Scanner.STATE.PAUSED, "paused via /egf pause")
    ns.HandleSlashCommand("resume")
    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "resumed via /egf resume")
    ns.HandleSlashCommand("stop")
    assertEqual(Scanner.state, Scanner.STATE.IDLE, "stopped via /egf stop")
    ns.HandleSlashCommand("results 5")
    assertTrue(#chatLog > 0, "printed results summary")
end)

print(string.format("\nALL %d PHASE 2 TESTS PASSED.", passed))
