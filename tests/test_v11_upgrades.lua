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
    [250200] = { classID = 4, subClassID = 0, equipLoc = "INVTYPE_NECK", icon = 133294 },
    [250300] = { classID = 4, subClassID = 0, equipLoc = "INVTYPE_TRINKET", icon = 133442 },
}

_G.C_Item = {
    GetItemInfoInstant = function(id)
        local d = mockInstant[id]
        if not d then return id end
        return id, "Equipment", "", d.equipLoc, d.icon, d.classID, d.subClassID
    end,
    GetItemInfo = function() return nil end,
    RequestLoadItemDataByID = function() end,
}

_G.C_AuctionHouse = {
    GetAuctionItemSubClasses = function(classID)
        if classID == 2 then return { 0, 7, 10, 15 } end
        if classID == 4 then return { 0, 1, 2, 3, 4, 6 } end
        return {}
    end,
    IsThrottledMessageSystemReady = function() return true end,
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
        return row and row.link or nil
    end,
    GetReplicateItemInfo = function(idx)
        local row = replicateItems[idx + 1]
        if not row then return nil end
        return row.name, row.icon, 1, row.quality, true, row.level, 0,
            row.minBid, 100, row.buyout, row.bid, nil, nil, row.owner, row.owner, 0, row.itemId, true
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

    -- If on cooldown and buffer is empty, auto-falls back to Fast Live Scan!
    replicateItems = {}
    assertTrue(Scanner:Start({ anyEnchant = true }, Scanner.MODE.TURBO), "fallback to live started")
    assertEqual(Scanner.activeMode, Scanner.MODE.LIVE, "automatically fell back to LIVE mode")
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

print(string.format("\nALL %d V1.1.0 UPGRADE TESTS PASSED.", passed))
