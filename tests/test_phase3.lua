-- Offline unit tests for EnchantedGearFinder Phase 3 (UI.lua)
-- Runs under real Lua 5.1 (Lupa) with mocked WoW 16001 Frame/Widget/AuctionHouse APIs.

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

-- Mock WoW Widget / Frame system
local createdFrameCount = 0
local shiftDown = false
local ctrlDown = false
local chatLinked = nil
local dressedUp = nil
local tooltipLines = {}
local tooltipHyperlink = nil
local displayModeHooks = {}

local function makeMockFontString()
    local fs = { _text = "", _color = { 1, 1, 1, 1 }, _shown = true }
    function fs:SetFont() end
    function fs:SetTextColor(r, g, b, a) self._color = { r, g, b, a } end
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

local function makeMockFrame(frameType, name, parent, template)
    createdFrameCount = createdFrameCount + 1
    local f = {
        _type = frameType,
        _name = name,
        _parent = parent,
        _template = template,
        _shown = true,
        _enabled = true,
        _scripts = {},
        _text = "",
        _value = 0,
        _min = 0,
        _max = 1,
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
    function f:SetMinMaxValues(mn, mx) self._min, self._max = mn, mx end
    function f:SetValue(v)
        self._value = v
        if self._scripts.OnValueChanged then
            self._scripts.OnValueChanged(self, v)
        end
    end
    function f:GetValue() return self._value end
    function f:SetFont() end
    function f:SetTextColor() end
    function f:SetTextInsets() end
    function f:SetAutoFocus() end
    function f:SetFocus() end
    function f:ClearFocus() end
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
    function f:SetShown(v)
        if v then self:Show() else self:Hide() end
    end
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
_G.IsShiftKeyDown = function() return shiftDown end
_G.IsControlKeyDown = function() return ctrlDown end
_G.ChatEdit_InsertLink = function(link) chatLinked = link end
_G.DressUpItemLink = function(link) dressedUp = link end
_G.issecretvalue = function() return false end
_G.GetLocale = function() return "enUS" end
_G.GetTime = function() return 2000 end
_G.time = os.time
_G.GetBuildInfo = function() return "1.60.1", "70938", "Dec 2026", 16001 end
_G.InCombatLockdown = function() return false end
_G.C_Timer = { After = function(_, fn) fn() end }
_G.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
_G.SlashCmdList = {}

_G.GameTooltip = {
    SetOwner = function() tooltipLines = {}; tooltipHyperlink = nil end,
    SetHyperlink = function(_, link) tooltipHyperlink = link end,
    SetText = function(_, t) tooltipLines[#tooltipLines + 1] = t end,
    AddLine = function(_, t) tooltipLines[#tooltipLines + 1] = t end,
    Show = function() end,
    Hide = function() end,
}

_G.AuctionHouseFrame = makeMockFrame("Frame", "AuctionHouseFrame")
_G.AuctionHouseFrame.Tabs = { makeMockFrame("Button", "BuyTab") }
function _G.AuctionHouseFrame:SetDisplayMode(mode)
    for _, fn in ipairs(displayModeHooks) do
        fn(self, mode)
    end
end
function _G.AuctionHouseFrame:SetTitle() end

_G.hooksecurefunc = function(tbl, method, fn)
    if tbl == _G.AuctionHouseFrame and method == "SetDisplayMode" then
        displayModeHooks[#displayModeHooks + 1] = fn
    end
end

local createdTabs = {}
local selectedTabID = nil
local mockLibAHTab = {
    DoesIDExist = function(_, id) return createdTabs[id] ~= nil end,
    CreateTab = function(_, id, frame, label, header)
        createdTabs[id] = { frame = frame, label = label, header = header }
    end,
    SetSelected = function(_, id)
        selectedTabID = id
        if createdTabs[id] then
            createdTabs[id].frame:Show()
        end
    end,
}
_G.LibStub = function(name)
    if name == "LibAHTab-1-0" then
        return mockLibAHTab
    end
    return nil
end

_G.C_AuctionHouse = {
    GetAuctionItemSubClasses = function(classID)
        if classID == 2 then return { 0, 7, 15 } end
        if classID == 4 then return { 1, 2, 3, 4, 6 } end
        return {}
    end,
}

-- Load all Phase 3 addon modules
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

local UI = ns.UI
local Scanner = ns.Scanner
local Database = ns.Database

local passed = 0
local function runTest(name, fn)
    fn()
    passed = passed + 1
    print("[PASS] " .. name)
end

-- Test 1: LibAHTab attachment & opening via SelectTab
runTest("UI attaches seamlessly via LibAHTab-1-0 and shows panel on SelectTab", function()
    UI:AttachToAuctionHouse()
    assertTrue(createdTabs["EnchantedGearFinderTab"] ~= nil, "tab registered with LibAHTab")
    assertEqual(createdTabs["EnchantedGearFinderTab"].label, "Enchanted", "tab label")
    assertTrue(UI:SelectTab(), "SelectTab succeeds when AH open")
    assertEqual(selectedTabID, "EnchantedGearFinderTab", "LibAHTab selected")
    assertTrue(UI.panel:IsShown(), "panel shown")
end)

-- Test 2: Recycled row pool creates ZERO new frames during data updates and scrolling
runTest("Results table recycles 11 rows with zero frame allocations on updates and scroll", function()
    local rows = {}
    for i = 1, 25 do
        rows[i] = {
            auctionID = 1000 + i,
            itemID = 19000 + i,
            itemLink = "|cff0070dd|Hitem:" .. (19000 + i) .. ":1900:::::::60|h[Blade " .. i .. "]|h|r",
            itemName = "Blade " .. string.format("%02d", i),
            icon = 135340,
            quality = (i % 4) + 1,
            reqLevel = 20 + i,
            classID = (i % 2 == 0) and 4 or 2,
            subClassID = (i % 2 == 0) and 4 or 7,
            equipLoc = (i % 2 == 0) and "INVTYPE_CHEST" or "INVTYPE_WEAPON",
            slotLabel = (i % 2 == 0) and "Chest" or "One-Hand",
            enchantId = (i % 3 == 0) and 803 or 1900,
            enchantName = (i % 3 == 0) and "Fiery Weapon" or "Crusader",
            enchantSource = "tooltip",
            enchantIsNew = (i == 1),
            bidAmount = i * 5000,
            buyoutAmount = i * 10000,
            hasBuyout = true,
        }
    end
    Scanner.results = rows

    local framesBefore = createdFrameCount
    UI:ApplyFilters()
    assertEqual(#UI.filteredRows, 25, "25 filtered rows")
    assertEqual(#UI.rows, 16, "16 pooled row frames")
    assertTrue(UI.rows[1]:IsShown(), "first row visible")
    assertTrue(UI.rows[1].enchantText:GetText():find("[NEW]", 1, true) ~= nil, "NEW badge shown on row 1")

    -- Scroll down via slider and verify zero frames created
    UI.scrollSlider:SetValue(5)
    assertEqual(UI.scrollOffset, 5, "scrollOffset updated")
    assertEqual(UI.rows[1].rowData.auctionID, 1006, "row 1 now displays 6th item")
    assertEqual(createdFrameCount, framesBefore, "zero new frames allocated on filter/scroll")
end)

-- Test 3: Enchantment multi-selector, favorites, free text, and equipment filters
runTest("Enchant multi-selector, favorites, free text, and class/subtype/slot filters re-filter locally", function()
    UI:OpenEnchantPicker(UI.enchantBtn)
    assertTrue(UI.enchantPicker:IsShown(), "enchant picker opened")

    -- Toggle specific enchant 803 (Fiery Weapon)
    UI:ToggleEnchantSelection(803)
    assertFalse(UI.filters.anyEnchant, "anyEnchant turned off")
    assertEqual(#UI.filteredRows, 8, "only Fiery Weapon rows (multiples of 3 from 1..25 = 8)")

    -- Add second enchant 1900 (Crusader) -> multi-select!
    UI:ToggleEnchantSelection(1900)
    assertEqual(UI:GetSelectedEnchantCount(), 2, "2 enchants selected")
    assertEqual(#UI.filteredRows, 25, "both Fiery and Crusader match")

    -- Free text filter narrows instantly
    UI.textSearchBox:SetText("fiery")
    assertEqual(#UI.filteredRows, 8, "free text filters to Fiery")

    -- Combine with Weapons class filter
    UI:SetClassFilter(Scanner.CLASS_WEAPON)
    assertTrue(UI.subClassBtn:IsEnabled(), "subtype button enabled when Weapons selected")
    assertEqual(#UI.filteredRows, 4, "4 Fiery weapons")

    -- Reset clears back to all 25
    UI:ResetFilters()
    assertTrue(UI.filters.anyEnchant, "anyEnchant restored")
    assertFalse(UI.subClassBtn:IsEnabled(), "subtype disabled for All equipment")
    assertEqual(#UI.filteredRows, 25, "all 25 restored")
end)

-- Test 4: Column sorting & direction toggle
runTest("Clicking column headers sorts results and persists sort state", function()
    UI:SetSort("item")
    assertEqual(UI.sortColumn, "item", "sort column item")
    assertTrue(UI.sortAscending, "ascending first")
    assertEqual(UI.filteredRows[1].itemName, "Blade 01", "Blade 01 first asc")

    UI:SetSort("item")
    assertFalse(UI.sortAscending, "toggled descending")
    assertEqual(UI.filteredRows[1].itemName, "Blade 25", "Blade 25 first desc")
    assertEqual(Database:GetSetting("sortColumn"), "item", "sort column saved")
    assertEqual(Database:GetSetting("sortAscending"), false, "sort dir saved")
end)

-- Test 5: Hover tooltip, Shift+Click chat link, Ctrl+Click Dressing Room, normal selection
runTest("Row hover tooltip, Shift+Click, Ctrl+Click, and normal selection work", function()
    local rowFrame = UI.rows[1]
    local targetData = rowFrame.rowData

    -- Hover tooltip
    rowFrame:GetScript("OnEnter")(rowFrame)
    assertEqual(tooltipHyperlink, targetData.itemLink, "tooltip hyperlink set")
    assertTrue(#tooltipLines >= 3, "EGF tooltip summary appended")

    -- Shift+Click
    shiftDown = true
    rowFrame:Click()
    shiftDown = false
    assertEqual(chatLinked, targetData.itemLink, "Shift+Click linked in chat")

    -- Ctrl+Click
    ctrlDown = true
    rowFrame:Click()
    ctrlDown = false
    assertEqual(dressedUp, targetData.itemLink, "Ctrl+Click opened Dressing Room")

    -- Normal Click selects row and updates footer
    rowFrame:Click()
    assertEqual(UI.selectedRow.auctionID, targetData.auctionID, "row selected")
    assertTrue(UI.footerInfo:GetText():find(targetData.itemName, 1, true) ~= nil, "footer shows selected item")
end)

-- Test 6: Progress bar & scan control button states
runTest("Progress bar reflects IDLE, SCANNING, PAUSED, and DONE states", function()
    UI:RenderProgress({ state = Scanner.STATE.SCANNING, mode = Scanner.MODE.LIVE, percent = 0.5, groupsProcessed = 10, totalGroups = 20, listingsInspected = 150, enchantedFound = 4, etaSeconds = 12 })
    assertFalse(UI.startBtn:IsEnabled(), "Start disabled while scanning")
    assertTrue(UI.pauseBtn:IsEnabled(), "Pause enabled while scanning")
    assertEqual(UI.pauseBtn.label:GetText(), "Pause", "Pause label")
    assertTrue(UI.cancelBtn:IsEnabled(), "Cancel enabled while scanning")
    assertEqual(UI.progressBar:GetValue(), 0.5, "progress value 0.5")

    UI:RenderProgress({ state = Scanner.STATE.PAUSED, mode = Scanner.MODE.LIVE, percent = 0.5, groupsProcessed = 10, totalGroups = 20, listingsInspected = 150, enchantedFound = 4 })
    assertEqual(UI.pauseBtn.label:GetText(), "Resume", "Resume label when paused")

    UI:RenderProgress({ state = Scanner.STATE.DONE, mode = Scanner.MODE.LIVE, percent = 1, message = "Done" })
    assertTrue(UI.startBtn:IsEnabled(), "Start re-enabled when DONE")
    assertFalse(UI.pauseBtn:IsEnabled(), "Pause disabled when DONE")
    assertEqual(UI.progressBar:GetValue(), 1, "progress 100%")
end)

-- Test 7: Standalone fallback tab when LibStub is unavailable
runTest("Standalone tab fallback works without LibAHTab and hides on SetDisplayMode", function()
    UI.tabAttached = false
    UI.libAHTab = nil
    UI.standaloneTab = nil
    local savedLibStub = _G.LibStub
    _G.LibStub = nil

    UI:AttachToAuctionHouse()
    assertTrue(UI.standaloneTab ~= nil, "standalone tab created")
    UI:SelectTab()
    assertTrue(UI.panel:IsShown(), "panel shown via standalone tab")

    -- Switching back to native Blizzard Buy tab hides our panel
    _G.AuctionHouseFrame:SetDisplayMode({ "Buy" })
    assertFalse(UI.panel:IsShown(), "panel hidden on SetDisplayMode")

    _G.LibStub = savedLibStub
end)

-- Test 8: Zero global pollution
runTest("Zero unexpected globals leaked", function()
    assertEqual(_G.UI, nil, "no global UI")
    assertEqual(_G.Scanner, nil, "no global Scanner")
    assertEqual(_G.Database, nil, "no global Database")
    assertEqual(_G.EnchantParser, nil, "no global EnchantParser")
    assertEqual(_G.Compat, nil, "no global Compat")
end)

print(string.format("\nALL %d PHASE 3 TESTS PASSED.", passed))
