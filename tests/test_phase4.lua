-- Offline unit tests for EnchantedGearFinder Phase 4 (Auxiliary Filters, Presets, Safe Buyout, /egf config)
-- Runs under real Lua 5.1 (Lupa) with mocked WoW 16001 Frame/AuctionHouse APIs.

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

local inCombat = false
local ahOpen = true
local placedBids = {}
local selectedBrowseResult = nil
local chatLog = {}
local mockCacheHas = false
local mockCacheRows = {}

local function makeMockFontString()
    local fs = { _text = "", _shown = true }
    function fs:SetFont() end
    function fs:SetTextColor() end
    function fs:SetJustifyH() end
    function fs:SetWordWrap() end
    function fs:SetPoint() end
    function fs:ClearAllPoints() end
    function fs:SetAllPoints() end
    function fs:SetWidth() end
    function fs:SetText(t) self._text = tostring(t or "") end
    function fs:GetText() return self._text end
    function fs:Show() self._shown = true end
    function fs:Hide() self._shown = false end
    function fs:SetShown(v) self._shown = v == true end
    function fs:IsShown() return self._shown end
    return fs
end

local function makeMockTexture()
    local tex = { _shown = true }
    function tex:SetAllPoints() end
    function tex:SetPoint() end
    function tex:ClearAllPoints() end
    function tex:SetSize() end
    function tex:SetColorTexture() end
    function tex:SetTexture() end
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
    }
    function f:SetSize() end
    function f:SetWidth() end
    function f:SetHeight() end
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
    function f:Click()
        if self._scripts.OnClick then self._scripts.OnClick(self) end
    end
    function f:CreateFontString() return makeMockFontString() end
    function f:CreateTexture() return makeMockTexture() end
    return f
end

_G.CreateFrame = makeMockFrame
_G.UIParent = makeMockFrame("Frame", "UIParent")
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.issecretvalue = function() return false end
_G.GetLocale = function() return "enUS" end
_G.GetTime = function() return 3000 end
_G.time = os.time
_G.GetBuildInfo = function() return "1.60.1", "70938", "Dec 2026", 16001 end
_G.InCombatLockdown = function() return inCombat end
_G.C_Timer = { After = function(_, fn) fn() end }
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) chatLog[#chatLog + 1] = msg end }
_G.SlashCmdList = {}
_G.GameTooltip = { SetOwner = function() end, SetText = function() end, AddLine = function() end, Show = function() end, Hide = function() end }

_G.AuctionHouseFrame = makeMockFrame("Frame", "AuctionHouseFrame")
_G.AuctionHouseFrame.IsShown = function() return ahOpen end
_G.AuctionHouseFrame.Tabs = { makeMockFrame("Button", "BuyTab") }
function _G.AuctionHouseFrame:SetDisplayMode() end
function _G.AuctionHouseFrame:SetTitle() end
function _G.AuctionHouseFrame:SelectBrowseResult(rowData)
    selectedBrowseResult = rowData
end

_G.C_AuctionHouse = {
    GetAuctionItemSubClasses = function(classID)
        if classID == 2 then return { 0, 7, 15 } end
        if classID == 4 then return { 1, 2, 3, 4, 6 } end
        return {}
    end,
    HasSearchResults = function() return mockCacheHas end,
    GetNumItemSearchResults = function() return #mockCacheRows end,
    GetItemSearchResultInfo = function(_, idx) return mockCacheRows[idx] end,
    PlaceBid = function(auctionID, amount)
        placedBids[#placedBids + 1] = { auctionID = auctionID, amount = amount }
    end,
}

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
loadAddonFile(root .. "/UI.lua")
loadAddonFile(root .. "/Core.lua")

ns.Database:Init()
ns.UI:Init()
ns.UI:AttachToAuctionHouse()

local UI = ns.UI
local Scanner = ns.Scanner
local Database = ns.Database

local function seedRows()
    Scanner.results = {
        {
            auctionID = 5001,
            itemKey = { itemID = 1482, itemLevel = 24, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemID = 1482,
            itemLink = "|cff0070dd|Hitem:1482:803:::::::19|h[Shadowfang]|h|r",
            itemName = "Shadowfang",
            icon = 135340,
            quality = 3,
            reqLevel = 19,
            classID = 2,
            subClassID = 7,
            equipLoc = "INVTYPE_WEAPON",
            slotLabel = "One-Hand",
            enchantId = 803,
            enchantName = "Fiery Weapon",
            enchantSource = "tooltip",
            bidAmount = 150000,
            buyoutAmount = 250000, -- 25g
            hasBuyout = true,
            containsOwnerItem = false,
        },
        {
            auctionID = 5002,
            itemKey = { itemID = 12640, itemLevel = 62, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemID = 12640,
            itemLink = "|cffa335ee|Hitem:12640:1891:::::::56|h[Lionheart Helm]|h|r",
            itemName = "Lionheart Helm",
            icon = 133131,
            quality = 4,
            reqLevel = 56,
            classID = 4,
            subClassID = 4,
            equipLoc = "INVTYPE_HEAD",
            slotLabel = "Head",
            enchantId = 1891,
            enchantName = "+4 All Stats",
            enchantSource = "tooltip",
            bidAmount = 900000,
            buyoutAmount = 0,
            hasBuyout = false, -- bid-only
            containsOwnerItem = false,
        },
        {
            auctionID = 5003,
            itemKey = { itemID = 13049, itemLevel = 55, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemID = 13049,
            itemLink = "|cff1eff00|Hitem:13049:1900:::::::50|h[Green Crusader Blade]|h|r",
            itemName = "Green Crusader Blade",
            icon = 135340,
            quality = 2,
            reqLevel = 50,
            classID = 2,
            subClassID = 8,
            equipLoc = "INVTYPE_2HWEAPON",
            slotLabel = "Two-Hand",
            enchantId = 1900,
            enchantName = "Crusader",
            enchantSource = "builtin",
            bidAmount = 300000,
            buyoutAmount = 600000, -- 60g
            hasBuyout = true,
            containsOwnerItem = true, -- player's own auction
        },
    }
    UI:ResetFilters()
end

local passed = 0
local function runTest(name, fn)
    inCombat = false
    ahOpen = true
    placedBids = {}
    selectedBrowseResult = nil
    chatLog = {}
    mockCacheHas = false
    mockCacheRows = {}
    seedRows()
    fn()
    passed = passed + 1
    print("[PASS] " .. name)
end

-- Test 1: Auxiliary filters (minLevel, maxLevel, quality, maxGold, onlyBuyout) filter instantly
runTest("Auxiliary filters re-filter results instantly and persist settings", function()
    assertEqual(#UI.filteredRows, 3, "all 3 seeded rows visible initially")

    UI.onlyBuyoutCheck:Click()
    assertEqual(#UI.filteredRows, 2, "onlyBuyout hides bid-only Lionheart Helm")
    assertTrue(Database:GetSetting("onlyBuyout"), "onlyBuyout persisted")

    UI.maxGoldBox:SetText("30")
    assertEqual(#UI.filteredRows, 1, "maxBuyoutGold=30g keeps only Shadowfang (25g)")
    assertEqual(UI.filteredRows[1].auctionID, 5001, "Shadowfang matched")

    UI:ResetFilters()
    UI:SetMinQuality(4)
    assertEqual(#UI.filteredRows, 1, "minQuality=Epic keeps only Lionheart Helm")
    assertEqual(UI.filteredRows[1].auctionID, 5002, "Lionheart Helm matched")

    UI:ResetFilters()
    UI.minLevelBox:SetText("15")
    UI.maxLevelBox:SetText("25")
    assertEqual(#UI.filteredRows, 1, "level 15-25 keeps only Shadowfang")
end)

-- Test 2: Presets save, load (UI + /egf preset), and delete lifecycle
runTest("Presets save, load via UI and /egf preset, and delete cleanly", function()
    UI:ToggleEnchantSelection(803)
    UI:SetClassFilter(Scanner.CLASS_WEAPON)
    UI:SetMinQuality(3)
    UI.maxLevelBox:SetText("19")
    UI.maxGoldBox:SetText("30")
    UI:SetOnlyBuyout(true)

    UI:OpenPresetSaveDialog()
    assertTrue(UI.presetDialog:IsShown(), "preset dialog opened")
    UI.presetDialog.nameBox:SetText("Twink 19 Fiery")
    UI.presetDialog.saveBtn:Click()
    assertFalse(UI.presetDialog:IsShown(), "preset dialog closed after save")
    assertEqual(UI.activePresetName, "Twink 19 Fiery", "active preset name set")
    assertTrue(UI.deletePresetBtn:IsEnabled(), "delete preset enabled")

    -- Reset and reload via /egf preset
    UI:ResetFilters()
    assertEqual(#UI.filteredRows, 3, "all 3 rows after reset")
    assertEqual(UI.activePresetName, nil, "no active preset after reset")

    ns.HandleSlashCommand("preset Twink 19 Fiery")
    assertEqual(UI.activePresetName, "Twink 19 Fiery", "preset loaded via slash")
    assertEqual(UI.filters.maxLevel, 19, "maxLevel restored")
    assertEqual(UI.filters.minQuality, 3, "minQuality restored")
    assertTrue(UI.filters.onlyBuyout, "onlyBuyout restored")
    assertEqual(#UI.filteredRows, 1, "preset filters down to Shadowfang")

    -- Delete preset
    UI.deletePresetBtn:Click()
    assertEqual(Database:GetPreset("Twink 19 Fiery"), nil, "preset deleted from Database")
    assertFalse(UI.deletePresetBtn:IsEnabled(), "delete disabled when no preset active")
end)

-- Test 3: SelectRowInAH pauses active scan and invokes AuctionHouseFrame:SelectBrowseResult
runTest("SelectRowInAH pauses active scan and navigates native AuctionHouseFrame", function()
    Scanner.state = Scanner.STATE.SCANNING
    UI.panel:Show()
    local row = Scanner.results[1]
    assertTrue(UI:SelectRowInAH(row), "SelectRowInAH succeeded")
    assertEqual(Scanner.state, Scanner.STATE.PAUSED, "active scan paused cleanly")
    assertTrue(selectedBrowseResult ~= nil and selectedBrowseResult.itemKey.itemID == 1482, "SelectBrowseResult called with itemKey")
    assertFalse(UI.panel:IsShown(), "EGF panel hidden when jumping to native AH item view")
    Scanner.state = Scanner.STATE.IDLE
end)

-- Test 4: Buyout safety checks (rejects bid-only, own auction, combat)
runTest("CanBuyRow enforces safety against bid-only, owner items, and combat", function()
    local okBidOnly = UI:CanBuyRow(Scanner.results[2])
    assertFalse(okBidOnly, "rejects bid-only auction")

    local okOwner = UI:CanBuyRow(Scanner.results[3])
    assertFalse(okOwner, "rejects player's own auction")

    inCombat = true
    local okCombat = UI:CanBuyRow(Scanner.results[1])
    assertFalse(okCombat, "rejects buying in combat")
    inCombat = false

    assertTrue(UI:CanBuyRow(Scanner.results[1]), "allows valid buyout auction")
end)

-- Test 5: Verified buyout confirmation dialog calls C_AuctionHouse.PlaceBid once and prevents double-buy
runTest("Buyout confirmation verifies auction, calls PlaceBid, and marks row purchased", function()
    local row = Scanner.results[1]
    mockCacheHas = true
    mockCacheRows = {
        { auctionID = 5001, buyoutAmount = 250000, itemLink = row.itemLink },
    }

    assertTrue(UI:OpenBuyConfirmation(row), "buy dialog opened")
    assertTrue(UI.buyDialog:IsShown(), "buyDialog visible")
    assertTrue(UI.buyDialog.confirmBtn:IsEnabled(), "confirm enabled for verified auction")
    assertTrue(UI.buyDialog.statusLine:GetText():find("verified", 1, true) ~= nil, "verified status shown")

    UI.buyDialog.confirmBtn:Click()
    assertFalse(UI.buyDialog:IsShown(), "buyDialog closed after confirm")
    assertEqual(#placedBids, 1, "PlaceBid invoked once")
    assertEqual(placedBids[1].auctionID, 5001, "exact auctionID passed")
    assertEqual(placedBids[1].amount, 250000, "exact buyout copper passed")
    assertTrue(row.purchased, "row flagged purchased")
    assertFalse(UI:CanBuyRow(row), "double-buy prevented after purchase")
end)

-- Test 6: Buyout confirmation blocks purchase if cached auction price changed or disappeared
runTest("Buyout confirmation blocks purchase when cached auction price changed or sold", function()
    local row = Scanner.results[1]
    mockCacheHas = true
    mockCacheRows = {
        { auctionID = 5001, buyoutAmount = 990000, itemLink = row.itemLink }, -- price increased!
    }

    assertTrue(UI:OpenBuyConfirmation(row), "dialog opened with warning")
    assertFalse(UI.buyDialog.confirmBtn:IsEnabled(), "confirm disabled when price changed")
    assertFalse(UI:ConfirmBuyout(), "ConfirmBuyout refuses changed auction")
    assertEqual(#placedBids, 0, "PlaceBid NOT called for changed auction")
end)

-- Test 7: /egf config slash commands toggle settings and sync Settings modal
runTest("Slash command /egf config displays and toggles persisted settings", function()
    UI:OpenSettings()
    ns.HandleSlashCommand("config")
    assertTrue(#chatLog >= 2, "printed config summary")

    ns.HandleSlashCommand("config sound off")
    assertFalse(Database:GetSetting("soundOnFinish"), "soundOnFinish turned off")
    assertFalse(UI.settingsDialog.cbSoundFinish:GetCheckedState(), "sound checkbox synced off in Settings")

    ns.HandleSlashCommand("config matchsound on")
    assertTrue(Database:GetSetting("soundOnTargetMatch"), "soundOnTargetMatch turned on")

    ns.HandleSlashCommand("config autolearn off")
    assertFalse(Database:GetSetting("autoLearnEnchants"), "autoLearnEnchants turned off")

    ns.HandleSlashCommand("config debug on")
    assertTrue(Database:GetSetting("debug"), "debug turned on")
end)

print(string.format("\nALL %d PHASE 4 TESTS PASSED.", passed))
