-- Offline unit tests for EnchantedGearFinder v1.1.0 Upgrades:
-- 1. Expanded Classic + WoW Forever 1.60.1 Enchant Catalog (+65 SP, +55 SP, Revelation, Recovery, Neck enchants, etc.)
-- 2. Turbo Full-AH Snapshot Scan (C_AuctionHouse.ReplicateItems), cached buffer reuse, cooldown fallback, & live buyout verification
-- 3. Live Scan speed pruning (maxBuyoutGold + un-enchantable slots while keeping Necklaces)
-- 4. Responsive Layout non-overflow guarantee (Buyout stays strictly inside listArea at every width)
-- 5. Gear Icon Settings Modal & Live Switching across all 4 UI Themes (classic, obsidian, arcane, parchment)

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

local simTime = 5000.0
local simUnix = 1796860000
local replicateCalls = 0
local replicateItems = {}
local searchCalls = 0
local mockSearchRows = {}
local placedBids = {}
local mockSystemReady = true
local requestedLoadIDs = {}
local mockPanelWidth = 776
local mockListWidth = 746
local mockListHeight = 320

local function makeMockFontString()
    local fs = { _text = "", _shown = true, _w = 0 }
    function fs:SetFont() end
    function fs:SetTextColor() end
    function fs:SetJustifyH() end
    function fs:SetWordWrap() end
    function fs:SetPoint() end
    function fs:ClearAllPoints() end
    function fs:SetAllPoints() end
    function fs:SetWidth(w) self._w = w end
    function fs:SetText(t) self._text = tostring(t or "") end
    function fs:GetText() return self._text end
    function fs:Show() self._shown = true end
    function fs:Hide() self._shown = false end
    function fs:SetShown(v) self._shown = v == true end
    function fs:IsShown() return self._shown end
    return fs
end

local function makeMockTexture()
    local tex = { _shown = true, _texture = nil }
    function tex:SetAllPoints() end
    function tex:SetPoint() end
    function tex:ClearAllPoints() end
    function tex:SetSize() end
    function tex:SetColorTexture() end
    function tex:SetTexture(t) self._texture = t end
    function tex:Show() self._shown = true end
    function tex:Hide() self._shown = false end
    function tex:SetShown(v) self._shown = v == true end
    function tex:IsShown() return self._shown end
    return tex
end

local function makeMockFrame(frameType, name)
    local f = {
        _type = frameType,
        _name = name,
        _shown = true,
        _enabled = true,
        _checked = false,
        _scripts = {},
        _text = "",
        _value = 0,
        _w = 0,
        _h = 0,
    }
    function f:SetSize(w, h) self._w, self._h = w, h end
    function f:SetWidth(w) self._w = w end
    function f:SetHeight(h) self._h = h end
    function f:GetWidth()
        if self._name == "EnchantedGearFinderPanel" then return mockPanelWidth end
        return self._w
    end
    function f:GetHeight() return self._h end
    function f:SetPoint() end
    function f:ClearAllPoints() end
    function f:SetAllPoints() end
    function f:SetBackdrop() end
    function f:SetBackdropColor() end
    function f:SetBackdropBorderColor() end
    function f:SetFrameStrata() end
    function f:SetClampedToScreen() end
    function f:EnableMouse() end
    function f:EnableMouseWheel() end
    function f:SetHighlightTexture() end
    function f:SetStatusBarTexture() end
    function f:SetStatusBarColor() end
    function f:SetOrientation() end
    function f:SetThumbTexture() end
    function f:SetValueStep() end
    function f:SetMinMaxValues() end
    function f:SetValue(v) self._value = v end
    function f:GetValue() return self._value end
    function f:SetFont() end
    function f:SetTextColor() end
    function f:SetTextInsets() end
    function f:SetAutoFocus() end
    function f:SetFocus() end
    function f:ClearFocus() end
    function f:SetHitRectInsets() end
    function f:SetMotionScriptsWhileDisabled() end
    function f:SetChecked(v) self._checked = v == true end
    function f:GetChecked() return self._checked end
    function f:SetText(t)
        self._text = tostring(t or "")
        if self._type == "EditBox" and self._scripts.OnTextChanged then
            self._scripts.OnTextChanged(self, true)
        end
    end
    function f:GetText() return self._text end
    function f:SetEnabled(v) self._enabled = v == true end
    function f:IsEnabled() return self._enabled end
    function f:Show()
        self._shown = true
        if self._scripts.OnShow then self._scripts.OnShow(self) end
    end
    function f:Hide()
        self._shown = false
        if self._scripts.OnHide then self._scripts.OnHide(self) end
    end
    function f:SetShown(v) if v then self:Show() else self:Hide() end end
    function f:IsShown() return self._shown end
    function f:RegisterEvent() end
    function f:SetScript(ev, fn) self._scripts[ev] = fn end
    function f:GetScript(ev) return self._scripts[ev] end
    function f:Click() if self._scripts.OnClick then self._scripts.OnClick(self) end end
    function f:CreateFontString() return makeMockFontString() end
    function f:CreateTexture() return makeMockTexture() end
    return f
end

_G.CreateFrame = makeMockFrame
_G.UIParent = makeMockFrame("Frame", "UIParent")
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.issecretvalue = function() return false end
_G.GetLocale = function() return "enUS" end
_G.GetTime = function() return simTime end
_G.time = function() return simUnix end
_G.GetBuildInfo = function() return "1.60.1", "70938", "Dec 2026", 16001 end
_G.InCombatLockdown = function() return false end
_G.UnitName = function() return "TestHero" end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
_G.SlashCmdList = {}
_G.GameTooltip = { SetOwner = function() end, SetText = function() end, AddLine = function() end, Show = function() end, Hide = function() end }
_G.hooksecurefunc = function(tbl, name, hookFn)
    local orig = tbl[name]
    tbl[name] = function(...)
        local r1, r2, r3 = orig(...)
        hookFn(...)
        return r1, r2, r3
    end
end

local queuedTimers = {}
_G.C_Timer = {
    After = function(delay, fn)
        queuedTimers[#queuedTimers + 1] = fn
    end,
}
local function drainTimers()
    local guard = 0
    while #queuedTimers > 0 and guard < 40 do
        guard = guard + 1
        local batch = queuedTimers
        queuedTimers = {}
        for _, fn in ipairs(batch) do fn() end
    end
end

_G.AuctionHouseFrame = makeMockFrame("Frame", "AuctionHouseFrame")
_G.AuctionHouseFrame.IsShown = function() return true end
_G.AuctionHouseFrame.Tabs = { makeMockFrame("Button", "BuyTab") }
function _G.AuctionHouseFrame:SetDisplayMode() end
function _G.AuctionHouseFrame:SetTitle() end

local mockInstant = {
    [19019]  = { classID = 2, subClassID = 7, equipLoc = "INVTYPE_WEAPON", icon = 135340 },
    [250100] = { classID = 2, subClassID = 10, equipLoc = "INVTYPE_2HWEAPON", icon = 135145 },
    [250101] = { classID = 2, subClassID = 15, equipLoc = "INVTYPE_WEAPON", icon = 135641 },
    [250102] = { classID = 4, subClassID = 1, equipLoc = "INVTYPE_CHEST", icon = 132644 },
    [250200] = { classID = 4, subClassID = 0, equipLoc = "INVTYPE_NECK", icon = 133294 },
    [250300] = { classID = 4, subClassID = 0, equipLoc = "INVTYPE_TRINKET", icon = 133442 },
    [13464]  = { classID = 7, subClassID = 9, equipLoc = "", icon = 134210 }, -- Golden Sansam (Trade Goods)
}

_G.C_Item = {
    DoesItemExistByID = function(id)
        return id ~= nil and id > 0
    end,
    GetItemInfoInstant = function(id)
        local d = mockInstant[id]
        if not d then return id end
        return id, "Equipment", "", d.equipLoc, d.icon, d.classID, d.subClassID
    end,
    GetItemInfo = function() return nil end,
    RequestLoadItemDataByID = function(id)
        requestedLoadIDs[id] = (requestedLoadIDs[id] or 0) + 1
    end,
}

_G.C_AuctionHouse = {
    GetAuctionItemSubClasses = function(classID)
        if classID == 2 then return { 0, 7, 10, 15 } end
        if classID == 4 then return { 0, 1, 2, 3, 4, 6 } end
        return {}
    end,
    IsThrottledMessageSystemReady = function() return mockSystemReady end,
    SendBrowseQuery = function() end,
    GetBrowseResults = function() return {} end,
    HasFullBrowseResults = function() return true end,
    RequestMoreBrowseResults = function() return false end,
    GetItemKeyInfo = function() return { isCommodity = false } end,
    HasSearchResults = function() return #mockSearchRows > 0 end,
    GetNumItemSearchResults = function() return #mockSearchRows end,
    GetItemSearchResultInfo = function(_, idx) return mockSearchRows[idx] end,
    HasFullItemSearchResults = function() return true end,
    RequestMoreItemSearchResults = function() return false end,
    SendSearchQuery = function(key) searchCalls = searchCalls + 1 end,
    PlaceBid = function(id, amt) placedBids[#placedBids + 1] = { id = id, amt = amt } end,
    ReplicateItems = function() replicateCalls = replicateCalls + 1 end,
    GetNumReplicateItems = function() return #replicateItems end,
    GetReplicateItemLink = function(idx)
        local row = replicateItems[idx + 1]
        if not row or row.forceNilLink == true or (row.hasAllInfo == false and row.linkReadyDespiteInfo ~= true) then
            return nil
        end
        return row.link
    end,
    GetReplicateItemInfo = function(idx)
        local row = replicateItems[idx + 1]
        if not row then return nil end
        local ready = (row.hasAllInfo ~= false)
        return row.name, row.icon, 1, row.quality, true, row.level, 0,
            row.minBid, 100, row.buyout, row.bid, nil, nil, row.owner, row.owner, row.saleStatus or 0, row.itemId, ready
    end,
    GetReplicateItemTimeLeft = function() return 3 end,
}

local ns = {}
local function loadAddonFile(path)
    local chunk, err = loadfile(path)
    if not chunk then error("Load error: " .. tostring(err)) end
    chunk("EnchantedGearFinder", ns)
end
loadAddonFile("EnchantedGearFinder/Compat.lua")
loadAddonFile("EnchantedGearFinder/Database.lua")
loadAddonFile("EnchantedGearFinder/EnchantParser.lua")
loadAddonFile("EnchantedGearFinder/Scanner.lua")
loadAddonFile("EnchantedGearFinder/UI.lua")
loadAddonFile("EnchantedGearFinder/Core.lua")

ns.Database:Init()
ns.UI:Init()
ns.UI:AttachToAuctionHouse()

-- Override listArea GetWidth/GetHeight so UpdateLayout uses realistic dimensions
ns.UI.listArea.GetWidth = function() return mockListWidth end
ns.UI.listArea.GetHeight = function() return mockListHeight end

local Database = ns.Database
local Scanner = ns.Scanner
local UI = ns.UI

local passed = 0
local function runTest(name, fn)
    queuedTimers = {}
    placedBids = {}
    replicateCalls = 0
    searchCalls = 0
    mockSearchRows = {}
    mockSystemReady = true
    requestedLoadIDs = {}
    _G.GoblindexDB = nil
    _G.GoonbergTerminalDB = nil
    Scanner.externalReplicateUnix = 0
    Scanner.externalReplicateRequestedAt = 0
    Scanner.replicateBufferFreshAt = 0
    Scanner.lastCaptureCompletedAt = 0
    Database:ClearSnapshot()
    Scanner:Cancel()
    fn()
    passed = passed + 1
    print("[PASS] " .. name)
end

-- Test 1: Complete WoW Forever 1.60.1 enchant catalog verification
runTest("Catalog includes 180+ Classic & WoW Forever enchants (+65 SP, +55 SP, Revelation, Neck, etc.)", function()
    local stats = Database:GetCatalogStats()
    assertTrue(stats.builtinCount >= 180, "at least 180 built-in enchants, got " .. stats.builtinCount)

    local sp65 = Database:GetEnchantInfo(7662)
    assertTrue(sp65 ~= nil and sp65.name == "+65 Spell Power", "+65 Spell Power (7662) present")
    assertEqual(sp65.recipeName, "Enchant 2H Weapon - Spellblasting", "recipe name searchable")

    local sp55 = Database:GetEnchantInfo(8211)
    assertTrue(sp55 ~= nil and sp55.name == "Spell Power +55", "Spell Power +55 (8211) present")

    local rev = Database:GetEnchantInfo(8217)
    assertTrue(rev ~= nil and rev.name == "Revelation", "Revelation (8217) present")

    local rec = Database:GetEnchantInfo(8721)
    assertTrue(rec ~= nil and rec.name == "Recovery", "Recovery (8721) present")

    local neckSP = Database:GetEnchantInfo(8218)
    assertTrue(neckSP ~= nil and neckSP.name == "+6 Spell Power", "Necklace +6 Spell Power (8218) present")

    local dmg4 = Database:GetEnchantInfo(805)
    assertTrue(dmg4 ~= nil and dmg4.name == "Weapon Damage +4", "Weapon Damage +4 (805) present")

    local scope1 = Database:GetEnchantInfo(30)
    assertTrue(scope1 ~= nil and scope1.name == "Scope (+1 Damage)", "Scope (+1 Damage) (30) present")

    -- Recipe name search matches +65 SP via "spellblasting"
    assertTrue(ns.EnchantParser:MatchesFilter({ enchantId = 7662, name = "+65 Spell Power", recipeName = "Enchant 2H Weapon - Spellblasting" }, { anyEnchant = true, textQuery = "spellblasting" }), "recipe search matches")
end)

-- Test 2: Turbo Snapshot Scan (ReplicateItems) + instant buffer reuse + live buyout verification
runTest("Turbo Snapshot scans 1000 auctions in batches, filters enchanted only, and verifies buyout live", function()
    replicateItems = {}
    -- 998 unenchanted items + 2 enchanted Forever items!
    for i = 1, 998 do
        replicateItems[i] = {
            itemId = 19019, name = "Plain Sword", icon = 135340, quality = 2, level = 50,
            minBid = 10000, bid = 0, buyout = 20000, owner = "SellerA",
            link = "|cff1eff00|Hitem:19019:0:::::::50|h[Plain Sword]|h|r",
        }
    end
    replicateItems[999] = {
        itemId = 250100, name = "Archmage Staff", icon = 135145, quality = 4, level = 60,
        minBid = 500000, bid = 0, buyout = 750000, owner = "WizardSeller",
        link = "|cffa335ee|Hitem:250100:7662:::::::60|h[Archmage Staff]|h|r",
    }
    replicateItems[1000] = {
        itemId = 250200, name = "Forever Amulet", icon = 133294, quality = 3, level = 55,
        minBid = 90000, bid = 0, buyout = 120000, owner = "JewelSeller",
        link = "|cff0070dd|Hitem:250200:8218:::::::55|h[Forever Amulet]|h|r",
    }

    Database:SetSetting("lastReplicateAt", 0)
    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "Turbo scan started")
    assertEqual(replicateCalls, 1, "ReplicateItems called once")
    assertEqual(Scanner.subPhase, "REPLICATE_WAIT", "waiting for REPLICATE_ITEM_LIST_UPDATE")

    Scanner:OnEvent("REPLICATE_ITEM_LIST_UPDATE")
    drainTimers()

    assertEqual(Scanner.state, Scanner.STATE.DONE, "Turbo scan finished DONE")
    assertEqual(Scanner.stats.listingsInspected, 1000, "all 1000 auctions inspected")
    assertEqual(#Scanner:GetResults(), 2, "strictly 2 enchanted items kept")
    assertEqual(Scanner:GetResults()[1].enchantName, "+65 Spell Power", "+65 SP resolved")
    assertEqual(Scanner:GetResults()[2].enchantName, "+6 Spell Power", "Necklace +6 SP resolved")
    assertEqual(Scanner:GetResults()[1].auctionID, nil, "replicate row starts without live auctionID")

    -- Test live on-demand verification when clicking Buyout on Turbo row!
    local staffRow = Scanner:GetResults()[1]
    assertTrue(UI:OpenBuyConfirmation(staffRow), "Buyout modal opened for Turbo row")
    assertFalse(UI.buyDialog.confirmBtn:IsEnabled(), "Confirm disabled while verifying live")
    assertEqual(searchCalls, 1, "triggered single SendSearchQuery for live verification")

    mockSearchRows = {
        { auctionID = 88881, itemLink = staffRow.itemLink, buyoutAmount = 750000, containsOwnerItem = false },
    }
    Scanner:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", staffRow.itemKey)
    assertTrue(UI.buyDialog.confirmBtn:IsEnabled(), "Confirm unlocked once live auction verified")
    assertEqual(staffRow.auctionID, 88881, "live auctionID hydrated onto row")

    UI.buyDialog.confirmBtn:Click()
    assertEqual(#placedBids, 1, "PlaceBid sent once")
    assertEqual(placedBids[1].id, 88881, "exact live auctionID sent")
    assertEqual(placedBids[1].amt, 750000, "exact copper buyout sent")

    -- Second Turbo start within 15m cooldown reuses cached buffer in 0 extra ReplicateItems calls!
    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "cached snapshot reuse started")
    drainTimers()
    assertEqual(replicateCalls, 1, "no second ReplicateItems call during 15m cooldown")
    assertEqual(Scanner.state, Scanner.STATE.DONE, "cached snapshot finished DONE")
    assertEqual(#Scanner:GetResults(), 2, "cached snapshot found both enchanted items")

    -- On cooldown with empty buffer & BROAD filter -> restores persisted snapshot instead of 75m Live trap!
    replicateItems = {}
    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "broad cooldown restores saved snapshot")
    assertEqual(Scanner.activeMode, Scanner.MODE.TURBO, "stayed out of 75-minute Live trap for broad filter")
    assertEqual(Scanner.state, Scanner.STATE.DONE, "restored saved snapshot immediately")
    assertEqual(#Scanner:GetResults(), 2, "both saved enchanted items restored across empty buffer")

    -- On cooldown with empty buffer & NARROW filter (e.g. Slot selected) -> seamlessly runs Fast Live Scan!
    assertTrue(Scanner:Start({ anyEnchant = true, slotFilter = "INVTYPE_2HWEAPON" }, Scanner.MODE.TURBO), "narrow filter live fallback started")
    assertEqual(Scanner.activeMode, Scanner.MODE.LIVE, "narrow filter automatically fell back to Fast Live Scan")
    Scanner:Cancel()
end)

-- Test 3: Live Scan speed pruning skips Trinkets and over-budget groups, keeps Necklaces!
runTest("Live Scan prunes un-enchantable Trinkets & over-budget groups while keeping Necklaces", function()
    Scanner.filterConfig = { maxBuyoutGold = 50, slotFilter = "" }
    Scanner.browseKeys = {}
    Scanner.browseKeySeen = {}
    Scanner.browseReadIndex = 1
    Scanner.browseFull = false
    Scanner.stats.groupsSkippedPruned = 0
    Scanner.rawBrowse = {
        { itemKey = { itemID = 250300, itemLevel = 55, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 100000 }, -- Trinket -> PRUNE
        { itemKey = { itemID = 19019,  itemLevel = 60, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 990000 }, -- 99g > 50g -> PRUNE
        { itemKey = { itemID = 250200, itemLevel = 55, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 200000 }, -- Neck 20g -> KEEP!
    }
    Scanner:ProcessBrowseBatch()
    assertEqual(#Scanner.browseKeys, 1, "only the 20g Necklace kept")
    assertEqual(Scanner.browseKeys[1].itemID, 250200, "Necklace preserved for WoW Forever Neck enchants")
    assertEqual(Scanner.stats.groupsSkippedPruned, 2, "2 groups pruned (Trinket + over-budget sword)")
end)

-- Test 4: Responsive Layout non-overflow mathematical guarantee across narrow, standard & wide widths
runTest("Responsive Layout guarantees Buyout column never overflows right border at any width", function()
    for _, dims in ipairs({ { 720, 690 }, { 776, 746 }, { 860, 830 } }) do
        mockPanelWidth, mockListWidth = dims[1], dims[2]
        UI:UpdateLayout()
        local lay = UI.columnLayout
        assertTrue(lay.buyout.x + lay.buyout.w <= lay.listWidth,
            string.format("Buyout right edge (%d) must fit inside listWidth (%d)", lay.buyout.x + lay.buyout.w, lay.listWidth))
        assertTrue(lay.item.w >= 140 and lay.enchant.w >= 120, "Item & Enchant columns retain readable widths")
    end
end)

-- Test 5: Gear Icon Settings Modal & Live Switching across all 4 UI Themes + /egf theme
runTest("Settings Gear opens Settings modal and switches all 4 UI themes live", function()
    assertTrue(UI.settingsBtn ~= nil and UI.settingsBtn.icon ~= nil, "Settings Gear button with icon exists")
    UI.settingsBtn:Click()
    assertTrue(UI.settingsDialog:IsShown(), "Settings modal opened on gear click")

    for _, key in ipairs({ "classic", "obsidian", "arcane", "parchment" }) do
        UI.settingsDialog.themeButtons[key]:Click()
        assertEqual(UI.activeThemeKey, key, "UI switched live to " .. key)
        assertEqual(Database:GetSetting("theme"), key, "theme persisted: " .. key)
    end

    ns.HandleSlashCommand("theme classic")
    assertEqual(UI.activeThemeKey, "classic", "/egf theme classic works")

    ns.HandleSlashCommand("mode live")
    assertEqual(Database:GetSetting("scanMode"), "live", "/egf mode live works")
    ns.HandleSlashCommand("mode turbo")
    assertEqual(Database:GetSetting("scanMode"), "turbo", "/egf mode turbo works")
end)

-- Test 6: Async ReplicateItems loading when hasAllInfo == false (GetReplicateItemLink initially nil)
runTest("Turbo/Cache asynchronously loads uncached gear via RequestLoadItemDataByID and skips non-gear", function()
    replicateItems = {}
    -- 600 uncached herbs (classID=7 -> must NEVER trigger RequestLoadItemDataByID!)
    for i = 1, 600 do
        replicateItems[#replicateItems + 1] = {
            itemId = 13464, name = "Golden Sansam", icon = 134210, quality = 1, level = 1,
            minBid = 5000, bid = 0, buyout = 6000, owner = "Herbalist",
            hasAllInfo = false,
            link = "|cffffffff|Hitem:13464:0:::::::1|h[Golden Sansam]|h|r",
        }
    end
    -- 200 uncached plain swords (classID=2)
    for i = 1, 200 do
        replicateItems[#replicateItems + 1] = {
            itemId = 19019, name = "Plain Sword", icon = 135340, quality = 2, level = 50,
            minBid = 10000, bid = 0, buyout = 20000, owner = "Smith",
            hasAllInfo = false,
            link = "|cff1eff00|Hitem:19019:0:::::::50|h[Plain Sword]|h|r",
        }
    end
    -- 3 uncached enchanted gear items (initially hasAllInfo=false -> link returns nil!)
    replicateItems[#replicateItems + 1] = {
        itemId = 250100, name = "Archmage Staff", icon = 135145, quality = 4, level = 60,
        minBid = 400000, bid = 0, buyout = 550000, owner = "MageA",
        hasAllInfo = false,
        link = "|cffa335ee|Hitem:250100:7662:::::::60|h[Archmage Staff]|h|r",
    }
    replicateItems[#replicateItems + 1] = {
        itemId = 250101, name = "Forever Spellblade", icon = 135641, quality = 4, level = 60,
        minBid = 300000, bid = 0, buyout = 450000, owner = "MageB",
        hasAllInfo = false,
        link = "|cffa335ee|Hitem:250101:8211:::::::60|h[Forever Spellblade]|h|r",
    }
    replicateItems[#replicateItems + 1] = {
        itemId = 250102, name = "Astral Vestments", icon = 132644, quality = 3, level = 58,
        minBid = 150000, bid = 0, buyout = 200000, owner = "TailorC",
        hasAllInfo = false,
        link = "|cff0070dd|Hitem:250102:8217:::::::58|h[Astral Vestments]|h|r",
    }

    Database:SetSetting("lastReplicateAt", simUnix - 30) -- Simulate Cache mode within 15m cooldown
    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "Cache scan started")
    -- Process all 803 entries across 2 batches (500 + 303)
    for _ = 1, 5 do
        if Scanner.subPhase == "REPLICATE_READ" then
            Scanner:ProcessReplicateBatch()
        end
    end

    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "still scanning while waiting for gear item loads")
    assertEqual(Scanner.subPhase, "REPLICATE_WAIT_ITEMS", "entered REPLICATE_WAIT_ITEMS cleanly")
    assertEqual(requestedLoadIDs[13464], nil, "NEVER requested item data for Trade Goods herbs")
    assertEqual(requestedLoadIDs[19019], 1, "requested plain sword itemID once despite 200 copies")
    assertEqual(requestedLoadIDs[250100], 1, "requested enchanted staff")
    assertEqual(requestedLoadIDs[250101], 1, "requested enchanted spellblade")
    assertEqual(requestedLoadIDs[250102], 1, "requested enchanted chest")

    -- Simulate WoW client finishing async item loads & firing ITEM_DATA_LOAD_RESULT
    for _, row in ipairs(replicateItems) do
        row.hasAllInfo = true
    end
    Scanner:OnEvent("ITEM_DATA_LOAD_RESULT", 19019, true)
    Scanner:OnEvent("ITEM_DATA_LOAD_RESULT", 250100, true)
    Scanner:OnEvent("ITEM_DATA_LOAD_RESULT", 250101, true)
    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "still waiting for last gear item")
    Scanner:OnEvent("ITEM_DATA_LOAD_RESULT", 250102, true)

    assertEqual(Scanner.state, Scanner.STATE.DONE, "finished DONE once all pending gear loaded")
    assertEqual(#Scanner:GetResults(), 3, "all 3 uncached enchanted items discovered!")
    assertEqual(Scanner.stats.replicateGearCount, 203, "tracked 203 gear auctions out of 803 total")
    assertEqual(Scanner.stats.replicateLinksRead, 203, "read all 203 gear links after async load")
end)

-- Test 7: Throttled/Dropped ReplicateItems waits for AH ready, avoids fake 15m cooldown, and recovers
runTest("Throttled and dropped ReplicateItems waits for ready, avoids fake cooldown, and falls back", function()
    replicateItems = {}
    Database:SetSetting("lastReplicateAt", 0)
    mockSystemReady = false

    assertTrue(Scanner:Start({ anyEnchant = true, slotFilter = "INVTYPE_2HWEAPON" }, Scanner.MODE.TURBO), "Turbo scan queued")
    assertEqual(Scanner.subPhase, "REPLICATE_SEND", "waiting in REPLICATE_SEND while AH throttled")
    assertEqual(replicateCalls, 0, "did not call ReplicateItems before system ready")
    assertEqual(Database:GetSetting("lastReplicateAt"), 0, "did NOT stamp fake cooldown before response")

    mockSystemReady = true
    Scanner:OnEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
    assertEqual(replicateCalls, 1, "called ReplicateItems once system became ready")
    assertEqual(Scanner.subPhase, "REPLICATE_WAIT", "now in REPLICATE_WAIT")
    assertEqual(Database:GetSetting("lastReplicateAt"), 0, "still did NOT stamp cooldown before REPLICATE_ITEM_LIST_UPDATE")

    -- Up to 4 immediate drops retry cleanly after short backoff
    for retry = 1, 4 do
        Scanner:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
        assertEqual(Scanner.subPhase, "REPLICATE_SEND", "retrying after drop #" .. retry)
        simTime = simTime + 0.5
        Scanner:Tick()
        assertEqual(replicateCalls, 1 + retry, "retried ReplicateItems #" .. retry)
        assertEqual(Scanner.subPhase, "REPLICATE_WAIT", "back in REPLICATE_WAIT #" .. retry)
    end

    -- 5th drop with empty buffer falls back to Live Scan with NO fake cooldown!
    Scanner:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
    assertEqual(Scanner.activeMode, Scanner.MODE.LIVE, "fell back to LIVE after exhausting retries")
    assertEqual(Database:GetSetting("lastReplicateAt"), 0, "no fake 15m cooldown stamped on dropped call")
    Scanner:Cancel()
end)

-- Test 8: Stale cached buffer with 0 readable gear links auto-falls back + /egf diag reports accurately
runTest("Stale cached buffer with 0 readable gear links auto-falls back to Live Scan & /egf diag works", function()
    replicateItems = {}
    for i = 1, 50 do
        replicateItems[i] = {
            itemId = 19019, name = "Ghost Sword", icon = 135340, quality = 2, level = 50,
            minBid = 10000, bid = 0, buyout = 20000, owner = "Ghost",
            hasAllInfo = false, -- stays false even after ITEM_DATA_LOAD_RESULT -> link always nil!
            link = nil,
        }
    end
    local diag = Scanner:DiagnoseReplicateBuffer(500)
    assertEqual(diag.total, 50, "diag reports total=50")
    assertEqual(diag.gear, 50, "diag reports gear=50")
    assertEqual(diag.gearLinksNonNil, 0, "diag reports 0 readable gear links")
    ns.HandleSlashCommand("diag")

    Database:SetSetting("lastReplicateAt", simUnix - 60)
    assertTrue(Scanner:Start({ anyEnchant = true, slotFilter = "INVTYPE_WEAPON" }, Scanner.MODE.TURBO), "Cache scan started")
    assertEqual(Scanner.subPhase, "REPLICATE_WAIT_ITEMS", "waiting for uncached gear")
    Scanner:OnEvent("ITEM_DATA_LOAD_RESULT", 19019, true)
    -- All 50 gear links were still nil -> must NOT falsely finish with 0 enchanted; narrow filter switches to Live!
    assertEqual(Scanner.activeMode, Scanner.MODE.LIVE, "stale nil-link cache automatically switched to LIVE for narrow filter")
    Scanner:Cancel()
end)

-- Test 9: Clicking Clear resets & persists level/aux filters in Database
runTest("Clear button resets and persists level and auxiliary filters in Database", function()
    Database:SetSetting("minLevel", 1)
    Database:SetSetting("maxLevel", 5)
    Database:SetSetting("onlyBuyout", true)
    UI.filters.minLevel = 1
    UI.filters.maxLevel = 5
    UI.filters.onlyBuyout = true

    UI.clearBtn:Click()
    assertEqual(UI.filters.minLevel, 0, "minLevel cleared in UI")
    assertEqual(UI.filters.maxLevel, 60, "maxLevel reset to 60 in UI")
    assertEqual(UI.filters.onlyBuyout, false, "onlyBuyout cleared in UI")
    assertEqual(Database:GetSetting("minLevel"), 0, "minLevel persisted as 0")
    assertEqual(Database:GetSetting("maxLevel"), 60, "maxLevel persisted as 60")
    assertEqual(Database:GetSetting("onlyBuyout"), false, "onlyBuyout persisted as false")
end)

-- Test 10: Concurrent Auctionator summary auto-scan NEVER pauses or aborts Turbo Scan!
runTest("External Auctionator browse queries during Turbo Scan do NOT pause or abort Turbo", function()
    replicateItems = {
        {
            itemId = 250100, name = "Archmage Staff", icon = 135145, quality = 4, level = 60,
            minBid = 500000, bid = 0, buyout = 700000, owner = "Wizard",
            hasAllInfo = true,
            link = "|cffa335ee|Hitem:250100:7662:::::::60|h[Archmage Staff]|h|r",
        },
    }
    Database:SetSetting("lastReplicateAt", 0)
    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "Turbo started")
    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "Turbo is SCANNING")
    assertEqual(Scanner.subPhase, "REPLICATE_WAIT", "Turbo waiting for REPLICATE_ITEM_LIST_UPDATE")

    -- Simulate Auctionator summary auto-scan firing browse queries & browse failure in background!
    C_AuctionHouse.SendBrowseQuery({ searchString = "", sorts = {}, filters = {}, itemClassFilters = {} })
    C_AuctionHouse.RequestMoreBrowseResults()
    Scanner:OnEvent("AUCTION_HOUSE_BROWSE_FAILURE")
    -- Advance 2.0s and fire a late throttled drop belonging to Auctionator's summary scan
    simTime = simTime + 2.0
    Scanner:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
    drainTimers()

    -- Turbo MUST STILL BE SCANNING (never PAUSED, never switched to LIVE!)
    assertEqual(Scanner.state, Scanner.STATE.SCANNING, "Turbo was NOT paused by Auctionator browse calls")
    assertEqual(Scanner.activeMode, Scanner.MODE.TURBO, "Turbo stayed in TURBO mode")
    assertEqual(Scanner.subPhase, "REPLICATE_WAIT", "still waiting cleanly in REPLICATE_WAIT")

    -- When REPLICATE_ITEM_LIST_UPDATE arrives, Turbo reads and finishes cleanly!
    Scanner:OnEvent("REPLICATE_ITEM_LIST_UPDATE")
    drainTimers()
    assertEqual(Scanner.state, Scanner.STATE.DONE, "Turbo completed DONE cleanly alongside Auctionator")
    assertEqual(#Scanner:GetResults(), 1, "found enchanted staff cleanly")
end)

-- Test 11: Zero-waste fast link check (valid item: link skips RequestLoadItemDataByID; Trinkets skipped!)
runTest("Zero-waste fast link inspection skips async load when item link already exists and skips Trinkets", function()
    replicateItems = {
        -- Unenchanted sword with hasAllInfo=false BUT link ALREADY present -> 0 async requests!
        {
            itemId = 19019, name = "Plain Sword", icon = 135340, quality = 2, level = 50,
            minBid = 10000, bid = 0, buyout = 20000, owner = "Smith",
            hasAllInfo = false, linkReadyDespiteInfo = true,
            link = "|cff1eff00|Hitem:19019:0:::::::50|h[Plain Sword]|h|r",
        },
        -- Uncached Trinket (un-enchantable slot!) with nil link -> must NEVER trigger RequestLoadItemDataByID!
        {
            itemId = 250300, name = "Plain Trinket", icon = 133442, quality = 3, level = 55,
            minBid = 50000, bid = 0, buyout = 90000, owner = "Jewel",
            hasAllInfo = false, forceNilLink = true,
            link = nil,
        },
        -- Enchanted staff with hasAllInfo=false BUT link ALREADY present -> found immediately with 0 wait!
        {
            itemId = 250100, name = "Archmage Staff", icon = 135145, quality = 4, level = 60,
            minBid = 500000, bid = 0, buyout = 750000, owner = "Wizard",
            hasAllInfo = false, linkReadyDespiteInfo = true,
            link = "|cffa335ee|Hitem:250100:7662:::::::60|h[Archmage Staff]|h|r",
        },
    }
    Database:SetSetting("lastReplicateAt", simUnix - 20)
    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "Cache scan started")
    drainTimers()
    assertEqual(Scanner.state, Scanner.STATE.DONE, "finished immediately without entering REPLICATE_WAIT_ITEMS")
    assertEqual(requestedLoadIDs[19019], nil, "did NOT waste RequestLoadItemDataByID on unenchanted sword with link")
    assertEqual(requestedLoadIDs[250300], nil, "did NOT waste RequestLoadItemDataByID on un-enchantable Trinket")
    assertEqual(#Scanner:GetResults(), 1, "found enchanted staff immediately")
end)

-- Test 12: Passive auto-sync captures Goblindex/Auctionator REPLICATE_ITEM_LIST_UPDATE while IDLE!
runTest("Passive auto-capture indexes Goblindex/Auctionator full AH scan silently while IDLE", function()
    replicateItems = {
        {
            itemId = 250101, name = "Forever Spellblade", icon = 135641, quality = 4, level = 60,
            minBid = 300000, bid = 0, buyout = 450000, owner = "MageB",
            hasAllInfo = true,
            link = "|cffa335ee|Hitem:250101:8211:::::::60|h[Forever Spellblade]|h|r",
        },
    }
    Database:SetSetting("lastReplicateAt", 0)
    Database:SetSetting("autoCaptureReplicate", true)
    Scanner:ClearResults()
    assertEqual(Scanner.state, Scanner.STATE.IDLE, "EGF starts IDLE")

    -- Simulate Goblindex finishing its auto-scan while user hasn't clicked Start Scan in EGF yet
    Scanner:OnEvent("REPLICATE_ITEM_LIST_UPDATE")
    drainTimers()

    assertEqual(replicateCalls, 0, "EGF made ZERO extra ReplicateItems calls")
    assertEqual(Scanner.state, Scanner.STATE.DONE, "EGF auto-captured snapshot silently")
    assertEqual(#Scanner:GetResults(), 1, "Enchanted tab is already populated with Spell Power +55!")
    assertEqual(Scanner:GetResults()[1].enchantName, "Spell Power +55", "resolved Spell Power +55")
    assertTrue(Database:GetLastSnapshot() ~= nil and #Database:GetLastSnapshot().rows == 1, "persisted snapshot to SavedVariables")
end)

-- Test 13: Cross-addon GoblindexDB cooldown detection & joining an in-flight external ReplicateItems
runTest("Detects GoblindexDB cooldown and joins in-flight external ReplicateItems without duplicate call", function()
    _G.GoblindexDB = { lastFullScan = simUnix - 120, lastScanRequest = simUnix - 120 }
    Database:SetSetting("lastReplicateAt", 0)
    local cd, src = Scanner:GetReplicateCooldownRemaining()
    assertTrue(cd > 700, "detected GoblindexDB shared 15m cooldown")
    assertEqual(src, "Goblindex", "identified cooldown source as Goblindex")

    -- Now simulate Goblindex JUST calling C_AuctionHouse.ReplicateItems() 1 second ago (in flight!)
    _G.GoblindexDB = nil
    C_AuctionHouse.ReplicateItems() -- external call intercepted by our hook!
    replicateCalls = 0 -- reset counter to confirm EGF does NOT send a duplicate!
    simTime = simTime + 1.0

    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "EGF joined in-flight external replicate")
    assertEqual(replicateCalls, 0, "did NOT send a conflicting duplicate ReplicateItems call")
    assertEqual(Scanner.subPhase, "REPLICATE_WAIT", "riding on Goblindex's in-flight snapshot")

    replicateItems = {
        {
            itemId = 250102, name = "Astral Vestments", icon = 132644, quality = 3, level = 58,
            minBid = 150000, bid = 0, buyout = 200000, owner = "TailorC",
            hasAllInfo = true,
            link = "|cff0070dd|Hitem:250102:8217:::::::58|h[Astral Vestments]|h|r",
        },
    }
    Scanner:OnEvent("REPLICATE_ITEM_LIST_UPDATE")
    drainTimers()
    assertEqual(Scanner.state, Scanner.STATE.DONE, "finished cleanly from joined external replicate")
    assertEqual(#Scanner:GetResults(), 1, "captured Revelation chest")
end)

-- Test 14: Late REPLICATE_ITEM_LIST_UPDATE arriving during Live Scan instantly upgrades to Turbo!
runTest("Late REPLICATE_ITEM_LIST_UPDATE arriving during Live Scan immediately upgrades to Turbo", function()
    Database:SetSetting("lastReplicateAt", 0)
    assertTrue(Scanner:Start({ anyEnchant = true, slotFilter = "INVTYPE_2HWEAPON" }, Scanner.MODE.LIVE), "Live scan started")
    assertEqual(Scanner.activeMode, Scanner.MODE.LIVE, "currently in LIVE mode")

    replicateItems = {
        {
            itemId = 250100, name = "Archmage Staff", icon = 135145, quality = 4, level = 60,
            minBid = 500000, bid = 0, buyout = 700000, owner = "Wizard",
            hasAllInfo = true,
            link = "|cffa335ee|Hitem:250100:7662:::::::60|h[Archmage Staff]|h|r",
        },
    }
    Scanner:OnEvent("REPLICATE_ITEM_LIST_UPDATE")
    drainTimers()
    assertEqual(Scanner.activeMode, Scanner.MODE.TURBO, "upgraded mid-Live scan straight to TURBO")
    assertEqual(Scanner.state, Scanner.STATE.DONE, "finished in 1 batch instead of grinding Live groups")
    assertEqual(#Scanner:GetResults(), 1, "captured enchanted staff")
end)

print(string.format("\nALL %d V1.2.0 UPGRADE & REGRESSION TESTS PASSED.", passed))
