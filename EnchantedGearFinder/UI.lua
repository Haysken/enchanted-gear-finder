local _, ns = ...

local Compat = ns.Compat
local Database = ns.Database
local EnchantParser = ns.EnchantParser
local Scanner = ns.Scanner

local UI = {}
ns.UI = UI

local type = type
local pairs = pairs
local ipairs = ipairs
local tonumber = tonumber
local tostring = tostring
local math_max = math.max
local math_min = math.min
local math_floor = math.floor
local string_format = string.format

local MAX_POOLED_ROWS = 16
local DEFAULT_VISIBLE_ROWS = 12
local ROW_HEIGHT = 25
local PICKER_VISIBLE_ROWS = 11
local PICKER_ROW_HEIGHT = 24
local TAB_ID = "EnchantedGearFinderTab"
local GEAR_ICON_TEXTURE = "Interface\\Buttons\\UI-OptionsButton"

local BACKDROP_FLAT = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
}

local BACKDROP_CLASSIC_MODAL = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
}

-- Four distinct UI themes (switchable live via Settings Gear icon, zero /reload required).
UI.THEMES = {
    classic = {
        key = "classic",
        name = "Classic Auction House",
        description = "Authentic WoW Classic wood/stone panels, gold trim & crimson buttons",
        isLight = false,
        bg          = { 0.105, 0.090, 0.070, 0.97 },
        panel       = { 0.160, 0.132, 0.098, 1.00 },
        panelAlt    = { 0.125, 0.104, 0.078, 1.00 },
        input       = { 0.065, 0.055, 0.042, 1.00 },
        border      = { 0.620, 0.495, 0.220, 0.95 },
        borderFocus = { 1.000, 0.820, 0.250, 1.00 },
        text        = { 0.960, 0.935, 0.860, 1.00 },
        headerText  = { 1.000, 0.820, 0.180, 1.00 },
        muted       = { 0.740, 0.665, 0.520, 1.00 },
        accent      = { 0.960, 0.780, 0.220, 1.00 },
        primaryBg   = { 0.480, 0.085, 0.085, 1.00 },
        primaryBdr  = { 0.860, 0.690, 0.240, 1.00 },
        primaryTxt  = { 1.000, 0.880, 0.300, 1.00 },
        buttonBg    = { 0.215, 0.172, 0.122, 1.00 },
        dangerBg    = { 0.360, 0.090, 0.090, 1.00 },
        dangerBdr   = { 0.800, 0.320, 0.280, 1.00 },
        enchant     = { 0.150, 1.000, 0.240, 1.00 },
        gold        = { 1.000, 0.840, 0.220, 1.00 },
        barFill     = { 0.740, 0.560, 0.140, 0.90 },
        barDone     = { 0.200, 0.680, 0.260, 0.90 },
        rowHover    = { 1.000, 0.860, 0.450, 0.090 },
        rowSelect   = { 0.650, 0.480, 0.120, 0.38 },
        rowStripe   = { 1.000, 0.920, 0.750, 0.032 },
        disabled    = { 0.500, 0.450, 0.370, 1.00 },
    },
    obsidian = {
        key = "obsidian",
        name = "Emerald Obsidian",
        description = "Clean modern dark slate with emerald enchant highlights",
        isLight = false,
        bg          = { 0.072, 0.080, 0.094, 0.98 },
        panel       = { 0.115, 0.126, 0.148, 1.00 },
        panelAlt    = { 0.094, 0.104, 0.124, 1.00 },
        input       = { 0.058, 0.064, 0.078, 1.00 },
        border      = { 0.225, 0.255, 0.300, 1.00 },
        borderFocus = { 0.200, 0.840, 0.560, 1.00 },
        text        = { 0.930, 0.945, 0.965, 1.00 },
        headerText  = { 0.680, 0.740, 0.820, 1.00 },
        muted       = { 0.600, 0.655, 0.725, 1.00 },
        accent      = { 0.180, 0.800, 0.530, 1.00 },
        primaryBg   = { 0.105, 0.420, 0.290, 1.00 },
        primaryBdr  = { 0.200, 0.820, 0.560, 1.00 },
        primaryTxt  = { 1.000, 1.000, 1.000, 1.00 },
        buttonBg    = { 0.130, 0.145, 0.172, 1.00 },
        dangerBg    = { 0.340, 0.120, 0.130, 1.00 },
        dangerBdr   = { 0.860, 0.320, 0.340, 1.00 },
        enchant     = { 0.180, 1.000, 0.380, 1.00 },
        gold        = { 1.000, 0.820, 0.220, 1.00 },
        barFill     = { 0.150, 0.620, 0.440, 0.90 },
        barDone     = { 0.180, 0.800, 0.520, 0.90 },
        rowHover    = { 1.000, 1.000, 1.000, 0.055 },
        rowSelect   = { 0.140, 0.360, 0.270, 0.45 },
        rowStripe   = { 1.000, 1.000, 1.000, 0.022 },
        disabled    = { 0.440, 0.470, 0.520, 1.00 },
    },
    arcane = {
        key = "arcane",
        name = "Arcane Sanctum",
        description = "Midnight indigo & enchanting crystal violet accents",
        isLight = false,
        bg          = { 0.070, 0.062, 0.120, 0.98 },
        panel       = { 0.118, 0.102, 0.195, 1.00 },
        panelAlt    = { 0.092, 0.080, 0.155, 1.00 },
        input       = { 0.052, 0.045, 0.095, 1.00 },
        border      = { 0.420, 0.320, 0.680, 0.95 },
        borderFocus = { 0.540, 0.860, 1.000, 1.00 },
        text        = { 0.935, 0.920, 0.985, 1.00 },
        headerText  = { 0.780, 0.680, 1.000, 1.00 },
        muted       = { 0.650, 0.610, 0.780, 1.00 },
        accent      = { 0.620, 0.460, 1.000, 1.00 },
        primaryBg   = { 0.280, 0.180, 0.560, 1.00 },
        primaryBdr  = { 0.660, 0.520, 1.000, 1.00 },
        primaryTxt  = { 0.960, 0.950, 1.000, 1.00 },
        buttonBg    = { 0.145, 0.122, 0.240, 1.00 },
        dangerBg    = { 0.360, 0.110, 0.200, 1.00 },
        dangerBdr   = { 0.880, 0.340, 0.500, 1.00 },
        enchant     = { 0.320, 0.960, 0.760, 1.00 },
        gold        = { 1.000, 0.840, 0.340, 1.00 },
        barFill     = { 0.420, 0.280, 0.820, 0.90 },
        barDone     = { 0.240, 0.760, 0.680, 0.90 },
        rowHover    = { 0.740, 0.640, 1.000, 0.085 },
        rowSelect   = { 0.360, 0.240, 0.640, 0.46 },
        rowStripe   = { 0.820, 0.760, 1.000, 0.028 },
        disabled    = { 0.460, 0.420, 0.580, 1.00 },
    },
    parchment = {
        key = "parchment",
        name = "Warm Parchment",
        description = "Classic quest-ledger parchment with dark ink & forest green enchants",
        isLight = true,
        bg          = { 0.835, 0.775, 0.645, 0.98 },
        panel       = { 0.765, 0.695, 0.555, 1.00 },
        panelAlt    = { 0.875, 0.825, 0.705, 1.00 },
        input       = { 0.945, 0.910, 0.825, 1.00 },
        border      = { 0.420, 0.310, 0.170, 1.00 },
        borderFocus = { 0.640, 0.160, 0.120, 1.00 },
        text        = { 0.120, 0.085, 0.050, 1.00 },
        headerText  = { 0.240, 0.145, 0.060, 1.00 },
        muted       = { 0.360, 0.275, 0.180, 1.00 },
        accent      = { 0.620, 0.150, 0.120, 1.00 },
        primaryBg   = { 0.520, 0.100, 0.100, 1.00 },
        primaryBdr  = { 0.780, 0.600, 0.200, 1.00 },
        primaryTxt  = { 1.000, 0.910, 0.450, 1.00 },
        buttonBg    = { 0.730, 0.650, 0.500, 1.00 },
        dangerBg    = { 0.560, 0.160, 0.160, 1.00 },
        dangerBdr   = { 0.760, 0.240, 0.220, 1.00 },
        enchant     = { 0.030, 0.420, 0.100, 1.00 },
        gold        = { 0.480, 0.320, 0.020, 1.00 },
        barFill     = { 0.580, 0.400, 0.120, 0.88 },
        barDone     = { 0.140, 0.520, 0.200, 0.90 },
        rowHover    = { 0.380, 0.240, 0.080, 0.10 },
        rowSelect   = { 0.580, 0.400, 0.120, 0.28 },
        rowStripe   = { 0.320, 0.220, 0.090, 0.055 },
        disabled    = { 0.500, 0.440, 0.360, 1.00 },
    },
}

UI.THEME_ORDER = { "classic", "obsidian", "arcane", "parchment" }

local QUALITY_COLORS_DARK = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 0.96, 0.96, 0.96 },
    [2] = { 0.12, 1.00, 0.00 },
    [3] = { 0.10, 0.55, 1.00 },
    [4] = { 0.72, 0.32, 1.00 },
    [5] = { 1.00, 0.54, 0.08 },
}

local QUALITY_COLORS_LIGHT = {
    [0] = { 0.40, 0.40, 0.40 },
    [1] = { 0.12, 0.10, 0.08 },
    [2] = { 0.04, 0.45, 0.04 },
    [3] = { 0.00, 0.28, 0.68 },
    [4] = { 0.45, 0.10, 0.68 },
    [5] = { 0.72, 0.30, 0.00 },
}

local QUALITY_OPTIONS = {
    { value = 0, label = "All Rarities" },
    { value = 2, label = "|cff1eff00Uncommon+|r" },
    { value = 3, label = "|cff0070ddRare+|r" },
    { value = 4, label = "|cffa335eeEpic+|r" },
}

local COLUMN_SPECS = {
    { key = "item",    label = "ITEM",        justify = "LEFT"  },
    { key = "enchant", label = "ENCHANTMENT", justify = "LEFT"  },
    { key = "slot",    label = "SLOT",        justify = "LEFT"  },
    { key = "level",   label = "LVL",         justify = "RIGHT" },
    { key = "bid",     label = "BID",         justify = "RIGHT" },
    { key = "buyout",  label = "BUYOUT",      justify = "RIGHT" },
}

-- Active UI state
UI.filters = {
    anyEnchant = true,
    selectedEnchantIds = {},
    textQuery = "",
    classFilter = "",
    subClassFilter = "",
    slotFilter = "",
    minLevel = 0,
    maxLevel = 60,
    minQuality = 0,
    maxBuyoutGold = 0,
    onlyBuyout = false,
}
UI.activePresetName = nil
UI.activeThemeKey = "classic"
UI.sortColumn = "buyout"
UI.sortAscending = true
UI.scrollOffset = 0
UI.visibleRows = DEFAULT_VISIBLE_ROWS
UI.filteredRows = {}
UI.selectedRow = nil
UI.initialized = false
UI.tabAttached = false
UI.panel = nil
UI.rows = {}
UI.headers = {}
UI.columnLayout = {}
UI.themedButtons = {}
UI.themedInputs = {}
UI.themedCheckboxes = {}
UI.themedLabels = {}
UI.picker = nil
UI.enchantPicker = nil
UI.buyDialog = nil
UI.presetDialog = nil
UI.settingsDialog = nil

function UI:GetTheme()
    return UI.THEMES[self.activeThemeKey] or UI.THEMES.classic
end

local function applyBackdrop(frame, bgColor, borderColor)
    if frame and type(frame.SetBackdrop) == "function" then
        frame:SetBackdrop(BACKDROP_FLAT)
        local t = UI:GetTheme()
        local bg = bgColor or t.panel
        local bd = borderColor or t.border
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
        frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
    end
end

local function createText(parent, text, size, colorRole, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local fontPath = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if type(fs.SetFont) == "function" then
        pcall(fs.SetFont, fs, fontPath, size or 11, "")
    end
    fs._colorRole = colorRole or "text"
    local t = UI:GetTheme()
    local c = type(colorRole) == "table" and colorRole or (t[fs._colorRole] or t.text)
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    if justify then
        fs:SetJustifyH(justify)
    end
    if type(fs.SetWordWrap) == "function" then
        fs:SetWordWrap(false)
    end
    if text then
        fs:SetText(text)
    end
    if type(colorRole) ~= "table" then
        UI.themedLabels[#UI.themedLabels + 1] = fs
    end
    return fs
end

local function createButton(parent, labelText, width, height, onClick, style)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    btn._style = style or "normal"
    btn._enabled = true

    btn.label = parent and createText(btn, labelText or "", 11, "text", "CENTER")
    btn.label:SetPoint("LEFT", btn, "LEFT", 5, 0)
    btn.label:SetPoint("RIGHT", btn, "RIGHT", -5, 0)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    if type(hl.SetColorTexture) == "function" then
        hl:SetColorTexture(1, 1, 1, 0.10)
    end
    if type(btn.SetHighlightTexture) == "function" then
        btn:SetHighlightTexture(hl)
    end

    function btn:SetButtonText(txt)
        self.label:SetText(txt or "")
    end

    function btn:Paint(enabled)
        if enabled ~= nil then
            self._enabled = enabled == true
        end
        if type(self.SetEnabled) == "function" then
            self:SetEnabled(self._enabled)
        end
        local t = UI:GetTheme()
        if not self._enabled then
            applyBackdrop(self, t.panelAlt, t.border)
            self.label:SetTextColor(t.disabled[1], t.disabled[2], t.disabled[3], 1)
        elseif self._style == "primary" then
            applyBackdrop(self, t.primaryBg, t.primaryBdr)
            self.label:SetTextColor(t.primaryTxt[1], t.primaryTxt[2], t.primaryTxt[3], 1)
        elseif self._style == "danger" then
            applyBackdrop(self, t.dangerBg, t.dangerBdr)
            self.label:SetTextColor(1, 0.90, 0.90, 1)
        else
            applyBackdrop(self, t.buttonBg, t.border)
            self.label:SetTextColor(t.text[1], t.text[2], t.text[3], 1)
        end
    end

    btn:Paint(true)
    if onClick then
        btn:SetScript("OnClick", onClick)
    end
    UI.themedButtons[#UI.themedButtons + 1] = btn
    return btn
end

local function createInput(parent, width, height, placeholder)
    local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    box:SetSize(width, height)
    local t = UI:GetTheme()
    applyBackdrop(box, t.input, t.border)
    local fontPath = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if type(box.SetFont) == "function" then
        pcall(box.SetFont, box, fontPath, 11, "")
    end
    if type(box.SetTextColor) == "function" then
        box:SetTextColor(t.text[1], t.text[2], t.text[3], 1)
    end
    if type(box.SetTextInsets) == "function" then
        box:SetTextInsets(5, 5, 0, 0)
    end
    if type(box.SetAutoFocus) == "function" then
        box:SetAutoFocus(false)
    end
    box.placeholder = createText(box, placeholder or "", 10, "muted", "LEFT")
    box.placeholder:SetPoint("LEFT", box, "LEFT", 6, 0)
    box.placeholder:SetPoint("RIGHT", box, "RIGHT", -5, 0)

    box:SetScript("OnEditFocusGained", function(self)
        local cur = UI:GetTheme()
        applyBackdrop(self, cur.input, cur.borderFocus)
    end)
    box:SetScript("OnEditFocusLost", function(self)
        local cur = UI:GetTheme()
        applyBackdrop(self, cur.input, cur.border)
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    UI.themedInputs[#UI.themedInputs + 1] = box
    return box
end

local function createCheckbox(parent, labelText, width, onToggle)
    local cb = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    cb:SetSize(15, 15)
    local t = UI:GetTheme()
    applyBackdrop(cb, t.input, t.border)
    cb._checked = false

    local mark = cb:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("TOPLEFT", cb, "TOPLEFT", 3, -3)
    mark:SetPoint("BOTTOMRIGHT", cb, "BOTTOMRIGHT", -3, 3)
    if type(mark.SetColorTexture) == "function" then
        mark:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 1)
    end
    mark:Hide()
    cb.mark = mark

    cb.label = createText(cb, labelText or "", 10, "text", "LEFT")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    if width then
        cb.label:SetWidth(math_max(20, width - 19))
    end
    if type(cb.SetHitRectInsets) == "function" then
        cb:SetHitRectInsets(0, -(math_max(0, (width or 80) - 15)), -2, -2)
    end

    function cb:SetCheckedState(val)
        self._checked = val == true
        if type(self.SetChecked) == "function" then
            self:SetChecked(self._checked)
        end
        local cur = UI:GetTheme()
        if type(self.mark.SetColorTexture) == "function" then
            self.mark:SetColorTexture(cur.accent[1], cur.accent[2], cur.accent[3], 1)
        end
        self.mark:SetShown(self._checked)
        applyBackdrop(self, cur.input, self._checked and cur.accent or cur.border)
    end

    function cb:GetCheckedState()
        return self._checked == true
    end

    cb:SetScript("OnClick", function(selfBtn)
        selfBtn:SetCheckedState(not selfBtn._checked)
        if onToggle then
            onToggle(selfBtn._checked)
        end
    end)

    UI.themedCheckboxes[#UI.themedCheckboxes + 1] = cb
    return cb
end

local function attachSimpleTooltip(widget, title, bodyFn)
    widget:SetScript("OnEnter", function(selfWidget)
        if not GameTooltip or Compat.InCombat() then
            return
        end
        local body = type(bodyFn) == "function" and bodyFn(selfWidget) or bodyFn
        if not title and not body then
            return
        end
        GameTooltip:SetOwner(selfWidget, "ANCHOR_TOP")
        if title then
            GameTooltip:SetText(title, 1, 1, 1)
        end
        if body and body ~= "" then
            GameTooltip:AddLine(body, 0.78, 0.84, 0.90, true)
        end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
end

local function getQualityRGB(quality)
    local q = Compat.SafeNumber(quality) or 1
    local t = UI:GetTheme()
    if t.isLight then
        local c = QUALITY_COLORS_LIGHT[q] or QUALITY_COLORS_LIGHT[1]
        return c[1], c[2], c[3]
    end
    local c = QUALITY_COLORS_DARK[q] or QUALITY_COLORS_DARK[1]
    return c[1], c[2], c[3]
end

local function formatETA(seconds)
    local s = Compat.SafeNumber(seconds)
    if not s or s <= 0 then
        return ""
    end
    if s >= 60 then
        return string_format(" ~%dm%02ds", math_floor(s / 60), s % 60)
    end
    return string_format(" ~%ds", s)
end

local function formatMoneyForTheme(copper)
    local t = UI:GetTheme()
    if t.isLight then
        return Compat.FormatMoney(copper, false)
    end
    return Compat.FormatMoney(copper, true)
end

function UI:GetSelectedEnchantCount()
    if self.filters.anyEnchant then
        return 0
    end
    local count = 0
    for _, enabled in pairs(self.filters.selectedEnchantIds) do
        if enabled then
            count = count + 1
        end
    end
    return count
end

function UI:GetEnchantButtonLabel()
    if self.filters.anyEnchant then
        return "Any Enchantment"
    end
    local ids = {}
    for id, enabled in pairs(self.filters.selectedEnchantIds) do
        if enabled then
            ids[#ids + 1] = id
        end
    end
    if #ids == 0 then
        return "Any Enchantment"
    end
    if #ids == 1 then
        local info = Database:GetEnchantInfo(ids[1])
        return info and info.name or ("Enchant #" .. tostring(ids[1]))
    end
    return string_format("%d Enchants Selected", #ids)
end

function UI:GetClassLabel()
    if self.filters.classFilter == Scanner.CLASS_WEAPON then
        return "Weapons"
    elseif self.filters.classFilter == Scanner.CLASS_ARMOR then
        return "Armor"
    end
    return "All Equipment"
end

function UI:GetSubClassLabel()
    if self.filters.subClassFilter == "" or self.filters.subClassFilter == nil then
        return "All Subtypes"
    end
    local list = (self.filters.classFilter == Scanner.CLASS_WEAPON)
        and Scanner.GetWeaponSubClasses()
        or Scanner.GetArmorSubClasses()
    for _, opt in ipairs(list) do
        if opt.subClassID == self.filters.subClassFilter then
            return opt.label
        end
    end
    return "Subtype #" .. tostring(self.filters.subClassFilter)
end

function UI:GetSlotButtonLabel()
    if not self.filters.slotFilter or self.filters.slotFilter == "" then
        return "All Slots"
    end
    return Scanner.GetSlotLabel(self.filters.slotFilter)
end

function UI:GetQualityLabel()
    local q = Compat.SafeNumber(self.filters.minQuality) or 0
    for _, opt in ipairs(QUALITY_OPTIONS) do
        if opt.value == q then
            return opt.label
        end
    end
    return "All Rarities"
end

function UI:GetPresetButtonLabel()
    if self.activePresetName and Database:GetPreset(self.activePresetName) then
        return "Preset: " .. self.activePresetName
    end
    local count = #Database:GetPresets()
    return string_format("Presets (%d)", count)
end

function UI:GetScanModeLabel()
    local mode = Database:GetSetting("scanMode") or Scanner.MODE.TURBO
    if mode == Scanner.MODE.LIVE then
        return "Mode: Live"
    end
    local cd = Scanner:GetReplicateCooldownRemaining()
    if cd > 0 then
        local hasBuf = Scanner:HasCachedReplicateBuffer()
        if hasBuf then
            return "Mode: Cache"
        end
        return string_format("Turbo %dm", math_floor(cd / 60) + 1)
    end
    return "Mode: Turbo"
end

function UI:GetActiveFilterConfig()
    local selectedCopy = {}
    for id, enabled in pairs(self.filters.selectedEnchantIds) do
        if enabled then
            selectedCopy[id] = true
        end
    end
    return {
        anyEnchant = self.filters.anyEnchant == true,
        selectedEnchantIds = selectedCopy,
        textQuery = self.filters.textQuery or "",
        classFilter = self.filters.classFilter,
        subClassFilter = self.filters.subClassFilter,
        slotFilter = self.filters.slotFilter,
        minLevel = self.filters.minLevel or 0,
        maxLevel = self.filters.maxLevel or 60,
        minQuality = self.filters.minQuality or 0,
        maxBuyoutGold = self.filters.maxBuyoutGold or 0,
        onlyBuyout = self.filters.onlyBuyout == true,
    }
end

function UI:ClosePopups(includeModals)
    if self.picker and self.picker:IsShown() then
        self.picker:Hide()
    end
    if self.enchantPicker and self.enchantPicker:IsShown() then
        self.enchantPicker:Hide()
    end
    if includeModals then
        if self.buyDialog and self.buyDialog:IsShown() then
            self.buyDialog:Hide()
        end
        if self.presetDialog and self.presetDialog:IsShown() then
            self.presetDialog:Hide()
        end
        if self.settingsDialog and self.settingsDialog:IsShown() then
            self.settingsDialog:Hide()
        end
    end
end

function UI:SetTheme(themeKey)
    if not UI.THEMES[themeKey] then
        return false, "Unknown theme: " .. tostring(themeKey)
    end
    self.activeThemeKey = themeKey
    Database:SetSetting("theme", themeKey)
    self:ApplyTheme()
    return true
end

function UI:ApplyTheme()
    local t = self:GetTheme()
    if self.panel then
        applyBackdrop(self.panel, t.bg, t.border)
    end
    if self.headerStrip then
        applyBackdrop(self.headerStrip, t.panel, t.border)
    end
    if self.filterBox then
        applyBackdrop(self.filterBox, t.panelAlt, t.border)
    end
    if self.tableBox then
        applyBackdrop(self.tableBox, t.panelAlt, t.border)
    end
    if self.headerBar then
        applyBackdrop(self.headerBar, t.panel, t.border)
    end
    if self.barBg then
        applyBackdrop(self.barBg, t.input, t.border)
    end
    if self.footer then
        applyBackdrop(self.footer, t.panel, t.border)
    end
    if self.scrollSlider then
        applyBackdrop(self.scrollSlider, t.input, t.border)
        if self.scrollThumb and type(self.scrollThumb.SetColorTexture) == "function" then
            self.scrollThumb:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.80)
        end
    end
    if self.picker then
        applyBackdrop(self.picker, t.panel, t.accent)
    end
    if self.enchantPicker then
        applyBackdrop(self.enchantPicker, t.panel, t.accent)
    end
    if self.buyDialog then
        applyBackdrop(self.buyDialog, t.bg, t.accent)
    end
    if self.presetDialog then
        applyBackdrop(self.presetDialog, t.bg, t.accent)
    end
    if self.settingsDialog then
        applyBackdrop(self.settingsDialog, t.bg, t.accent)
    end

    for _, fs in ipairs(self.themedLabels) do
        local c = t[fs._colorRole] or t.text
        fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    end
    for _, btn in ipairs(self.themedButtons) do
        btn:Paint(btn._enabled)
    end
    for _, box in ipairs(self.themedInputs) do
        applyBackdrop(box, t.input, t.border)
        if type(box.SetTextColor) == "function" then
            box:SetTextColor(t.text[1], t.text[2], t.text[3], 1)
        end
    end
    for _, cb in ipairs(self.themedCheckboxes) do
        cb:SetCheckedState(cb._checked)
    end
    for _, row in ipairs(self.rows) do
        if row.stripeBg and type(row.stripeBg.SetColorTexture) == "function" then
            row.stripeBg:SetColorTexture(t.rowStripe[1], t.rowStripe[2], t.rowStripe[3], t.rowStripe[4])
        end
        if row.selectedBg and type(row.selectedBg.SetColorTexture) == "function" then
            row.selectedBg:SetColorTexture(t.rowSelect[1], t.rowSelect[2], t.rowSelect[3], t.rowSelect[4])
        end
        if row.hoverTex and type(row.hoverTex.SetColorTexture) == "function" then
            row.hoverTex:SetColorTexture(t.rowHover[1], t.rowHover[2], t.rowHover[3], t.rowHover[4])
        end
        if row.enchantText then
            row.enchantText:SetTextColor(t.enchant[1], t.enchant[2], t.enchant[3], 1)
        end
    end

    self:RefreshHeaderIndicators()
    self:RenderProgress()
    self:RenderRows()
    self:RenderFooter()
    if self.settingsDialog and self.settingsDialog:IsShown() then
        self:RefreshSettingsDialog()
    end
end

-- Responsive layout engine: computes exact positions & widths from actual panel size
-- so controls and table prices NEVER overflow the right border of AuctionHouseFrame!
function UI:UpdateLayout()
    if not self.panel then
        return
    end
    local panelW = (type(self.panel.GetWidth) == "function" and Compat.SafeNumber(self.panel:GetWidth())) or 0
    if panelW < 620 then
        panelW = 776
    end

    -- 1. Filter Row 1 (5 proportional controls fitting strictly inside filterBox)
    local filterInnerW = panelW - 28 -- panel padding 12 + filterBox inner margin 16
    local gap = 6
    local usableR1 = filterInnerW - (gap * 4)
    local wEnchant = math_floor(usableR1 * 0.27)
    local wText    = math_floor(usableR1 * 0.19)
    local wCat     = math_floor(usableR1 * 0.17)
    local wSub     = math_floor(usableR1 * 0.19)
    local wSlot    = usableR1 - (wEnchant + wText + wCat + wSub)

    local x1 = 8
    local x2 = x1 + wEnchant + gap
    local x3 = x2 + wText + gap
    local x4 = x3 + wCat + gap
    local x5 = x4 + wSub + gap

    if self.enchantBtn then
        self.lblEnchant:ClearAllPoints(); self.lblEnchant:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x1, -4)
        self.enchantBtn:ClearAllPoints(); self.enchantBtn:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x1, -15)
        self.enchantBtn:SetWidth(wEnchant)

        self.lblText:ClearAllPoints(); self.lblText:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x2, -4)
        self.textSearchBox:ClearAllPoints(); self.textSearchBox:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x2, -15)
        self.textSearchBox:SetWidth(wText)

        self.lblCat:ClearAllPoints(); self.lblCat:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x3, -4)
        self.classBtn:ClearAllPoints(); self.classBtn:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x3, -15)
        self.classBtn:SetWidth(wCat)

        self.lblSub:ClearAllPoints(); self.lblSub:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x4, -4)
        self.subClassBtn:ClearAllPoints(); self.subClassBtn:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x4, -15)
        self.subClassBtn:SetWidth(wSub)

        self.lblSlot:ClearAllPoints(); self.lblSlot:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x5, -4)
        self.slotBtn:ClearAllPoints(); self.slotBtn:SetPoint("TOPLEFT", self.filterBox, "TOPLEFT", x5, -15)
        self.slotBtn:SetWidth(wSlot)
    end

    -- 2. Responsive Table Columns (computed strictly from available list width!)
    local listW = (self.listArea and type(self.listArea.GetWidth) == "function" and Compat.SafeNumber(self.listArea:GetWidth())) or 0
    if listW < 580 then
        listW = panelW - 30 -- tableBox margins (12) + scrollbar gutter (16) + border (2)
    end

    local colGap = 6
    local wBuyout = 90
    local wBid    = 80
    local wLvl    = 28
    local wSlotCol = 78
    local fixedRight = wBuyout + wBid + wLvl + wSlotCol + (colGap * 5) + 8
    local rem = math_max(280, listW - fixedRight)
    local wItem = math_floor(rem * 0.56)
    local wEnch = rem - wItem

    local cxItem    = 4
    local cxEnch    = cxItem + wItem + colGap
    local cxSlot    = cxEnch + wEnch + colGap
    local cxLvl     = cxSlot + wSlotCol + colGap
    local cxBid     = cxLvl + wLvl + colGap
    local cxBuyout  = cxBid + wBid + colGap

    self.columnLayout = {
        listWidth = listW,
        item    = { x = cxItem,   w = wItem },
        enchant = { x = cxEnch,   w = wEnch },
        slot    = { x = cxSlot,   w = wSlotCol },
        level   = { x = cxLvl,    w = wLvl },
        bid     = { x = cxBid,    w = wBid },
        buyout  = { x = cxBuyout, w = wBuyout },
    }

    for _, h in ipairs(self.headers) do
        local spec = self.columnLayout[h._colKey]
        if spec then
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", self.headerBar, "TOPLEFT", spec.x, 0)
            h:SetSize(spec.w, 22)
        end
    end

    -- Compute how many rows fit cleanly in the table height
    local listH = (self.listArea and type(self.listArea.GetHeight) == "function" and Compat.SafeNumber(self.listArea:GetHeight())) or 0
    if listH >= ROW_HEIGHT * 6 then
        self.visibleRows = math_max(8, math_min(MAX_POOLED_ROWS, math_floor(listH / ROW_HEIGHT)))
    else
        self.visibleRows = DEFAULT_VISIBLE_ROWS
    end

    for i = 1, MAX_POOLED_ROWS do
        local r = self.rows[i]
        if r then
            r.icon:ClearAllPoints()
            r.icon:SetPoint("LEFT", r, "LEFT", cxItem + 2, 0)

            r.itemText:ClearAllPoints()
            r.itemText:SetPoint("LEFT", r, "LEFT", cxItem + 24, 0)
            r.itemText:SetWidth(math_max(60, wItem - 26))

            r.enchantText:ClearAllPoints()
            r.enchantText:SetPoint("LEFT", r, "LEFT", cxEnch, 0)
            r.enchantText:SetWidth(wEnch)

            r.slotText:ClearAllPoints()
            r.slotText:SetPoint("LEFT", r, "LEFT", cxSlot, 0)
            r.slotText:SetWidth(wSlotCol)

            r.levelText:ClearAllPoints()
            r.levelText:SetPoint("LEFT", r, "LEFT", cxLvl, 0)
            r.levelText:SetWidth(wLvl)

            r.bidText:ClearAllPoints()
            r.bidText:SetPoint("LEFT", r, "LEFT", cxBid, 0)
            r.bidText:SetWidth(wBid)

            r.buyoutText:ClearAllPoints()
            r.buyoutText:SetPoint("LEFT", r, "LEFT", cxBuyout, 0)
            r.buyoutText:SetWidth(wBuyout)
        end
    end

    self:RenderRows()
end

function UI:SetClassFilter(classVal)
    if self.filters.classFilter ~= classVal then
        self.filters.classFilter = classVal or ""
        self.filters.subClassFilter = ""
    end
    self:RefreshFilterControls()
    self:ApplyFilters()
end

function UI:SetSubClassFilter(subClassVal)
    self.filters.subClassFilter = (subClassVal ~= nil and subClassVal ~= "") and subClassVal or ""
    self:RefreshFilterControls()
    self:ApplyFilters()
end

function UI:SetSlotFilter(slotVal)
    self.filters.slotFilter = slotVal or ""
    self:RefreshFilterControls()
    self:ApplyFilters()
end

function UI:SetMinQuality(qualityVal)
    self.filters.minQuality = Compat.SafeNumber(tonumber(qualityVal)) or 0
    Database:SetSetting("minQuality", self.filters.minQuality)
    self:RefreshFilterControls()
    self:ApplyFilters()
end

function UI:SetOnlyBuyout(enabled)
    self.filters.onlyBuyout = enabled == true
    Database:SetSetting("onlyBuyout", self.filters.onlyBuyout)
    self:RefreshFilterControls()
    self:ApplyFilters()
end

function UI:ToggleScanMode()
    local cur = Database:GetSetting("scanMode") or Scanner.MODE.TURBO
    local nextMode = (cur == Scanner.MODE.TURBO) and Scanner.MODE.LIVE or Scanner.MODE.TURBO
    Database:SetSetting("scanMode", nextMode)
    self:RefreshFilterControls()
    if self.settingsDialog and self.settingsDialog:IsShown() then
        self:RefreshSettingsDialog()
    end
end

function UI:ToggleEnchantSelection(enchantId)
    if not enchantId then
        self.filters.anyEnchant = true
        self.filters.selectedEnchantIds = {}
    else
        self.filters.anyEnchant = false
        if self.filters.selectedEnchantIds[enchantId] then
            self.filters.selectedEnchantIds[enchantId] = nil
        else
            self.filters.selectedEnchantIds[enchantId] = true
        end
        if self:GetSelectedEnchantCount() == 0 then
            self.filters.anyEnchant = true
        end
    end
    self:RefreshFilterControls()
    self:ApplyFilters()
end

function UI:LoadPreset(name)
    local preset = Database:GetPreset(name)
    if not preset then
        return false, "Preset not found."
    end
    self.activePresetName = preset.name
    self.filters.anyEnchant = preset.anyEnchant == true
    self.filters.selectedEnchantIds = {}
    if type(preset.enchantIds) == "table" then
        for id, enabled in pairs(preset.enchantIds) do
            if enabled then
                self.filters.selectedEnchantIds[id] = true
            end
        end
    end
    self.filters.textQuery = preset.textQuery or ""
    self.filters.classFilter = preset.classFilter or ""
    self.filters.subClassFilter = preset.subClassFilter or ""
    self.filters.slotFilter = preset.slotFilter or ""
    self.filters.minLevel = Compat.SafeNumber(preset.minLevel) or 0
    self.filters.maxLevel = Compat.SafeNumber(preset.maxLevel) or 60
    self.filters.minQuality = Compat.SafeNumber(preset.minQuality) or 0
    self.filters.maxBuyoutGold = Compat.SafeNumber(preset.maxBuyoutGold) or 0
    self.filters.onlyBuyout = preset.onlyBuyout == true

    self:SyncInputsFromFilters()
    self:RefreshFilterControls()
    self:ApplyFilters()
    return true
end

function UI:SaveCurrentAsPreset(name)
    local clean = Compat.CleanText(name or "")
    if clean == "" then
        return false, "Enter a preset name."
    end
    local ok = Database:SavePreset(clean, self:GetActiveFilterConfig())
    if ok then
        self.activePresetName = clean
        self:RefreshFilterControls()
        ns:Print("Preset saved: |cff33ff99" .. clean .. "|r")
        return true
    end
    return false, "Could not save preset."
end

function UI:DeleteActivePreset()
    if not self.activePresetName then
        return false
    end
    local deleted = self.activePresetName
    if Database:DeletePreset(deleted) then
        self.activePresetName = nil
        self:RefreshFilterControls()
        ns:Print("Preset deleted: " .. deleted)
        return true
    end
    return false
end

function UI:SyncInputsFromFilters()
    local function setBoxValue(box, text)
        if not box then
            return
        end
        self._syncingInputs = true
        box:SetText(text)
        if box.placeholder then
            box.placeholder:SetShown(text == "")
        end
        self._syncingInputs = false
    end

    setBoxValue(self.textSearchBox, self.filters.textQuery or "")
    setBoxValue(self.minLevelBox, (self.filters.minLevel and self.filters.minLevel > 0) and tostring(self.filters.minLevel) or "")
    setBoxValue(self.maxLevelBox, (self.filters.maxLevel and self.filters.maxLevel > 0) and tostring(self.filters.maxLevel) or "")
    setBoxValue(self.maxGoldBox, (self.filters.maxBuyoutGold and self.filters.maxBuyoutGold > 0) and tostring(self.filters.maxBuyoutGold) or "")
end

function UI:ResetFilters()
    self.activePresetName = nil
    self.filters.anyEnchant = true
    self.filters.selectedEnchantIds = {}
    self.filters.textQuery = ""
    self.filters.classFilter = ""
    self.filters.subClassFilter = ""
    self.filters.slotFilter = ""
    self.filters.minLevel = 0
    self.filters.maxLevel = 60
    self.filters.minQuality = 0
    self.filters.maxBuyoutGold = 0
    self.filters.onlyBuyout = false
    Database:SetSetting("minLevel", 0)
    Database:SetSetting("maxLevel", 60)
    Database:SetSetting("minQuality", 0)
    Database:SetSetting("maxBuyoutGold", 0)
    Database:SetSetting("onlyBuyout", false)
    self:SyncInputsFromFilters()
    self:ClosePopups()
    self:RefreshFilterControls()
    self:ApplyFilters()
end

function UI:SetSort(columnKey)
    if self.sortColumn == columnKey then
        self.sortAscending = not self.sortAscending
    else
        self.sortColumn = columnKey
        self.sortAscending = (columnKey ~= "quality")
    end
    Database:SetSetting("sortColumn", self.sortColumn)
    Database:SetSetting("sortAscending", self.sortAscending)
    self:RefreshHeaderIndicators()
    self:ApplyFilters()
end

function UI:ApplyFilters()
    local cfg = self:GetActiveFilterConfig()
    self.filteredRows = Scanner:FilterResults(cfg, self.sortColumn, self.sortAscending)

    local maxOffset = math_max(0, #self.filteredRows - self.visibleRows)
    self.scrollOffset = math_max(0, math_min(self.scrollOffset, maxOffset))

    if self.selectedRow then
        local targetID = self.selectedRow.rowID or self.selectedRow.auctionID
        local stillPresent = false
        for _, row in ipairs(self.filteredRows) do
            if (row.rowID or row.auctionID) == targetID then
                self.selectedRow = row
                stillPresent = true
                break
            end
        end
        if not stillPresent then
            self.selectedRow = nil
        end
    end

    self:RenderRows()
    self:RenderFooter()
end

function UI:RefreshFilterControls()
    if not self.panel then
        return
    end
    if self.modeBtn then
        self.modeBtn:SetButtonText(self:GetScanModeLabel())
    end
    if self.enchantBtn then
        self.enchantBtn:SetButtonText(self:GetEnchantButtonLabel())
    end
    if self.classBtn then
        self.classBtn:SetButtonText(self:GetClassLabel())
    end
    if self.subClassBtn then
        local hasClass = self.filters.classFilter == Scanner.CLASS_WEAPON
            or self.filters.classFilter == Scanner.CLASS_ARMOR
        self.subClassBtn:SetButtonText(self:GetSubClassLabel())
        self.subClassBtn:Paint(hasClass)
    end
    if self.slotBtn then
        self.slotBtn:SetButtonText(self:GetSlotButtonLabel())
    end
    if self.qualityBtn then
        self.qualityBtn:SetButtonText(self:GetQualityLabel())
    end
    if self.onlyBuyoutCheck then
        self.onlyBuyoutCheck:SetCheckedState(self.filters.onlyBuyout == true)
    end
    if self.presetBtn then
        self.presetBtn:SetButtonText(self:GetPresetButtonLabel())
    end
    if self.deletePresetBtn then
        local canDelete = self.activePresetName ~= nil and Database:GetPreset(self.activePresetName) ~= nil
        self.deletePresetBtn:Paint(canDelete)
    end
end

function UI:RefreshHeaderIndicators()
    local t = self:GetTheme()
    for _, header in ipairs(self.headers) do
        local suffix = ""
        if header._colKey == self.sortColumn then
            suffix = self.sortAscending and " ^" or " v"
            header.label:SetTextColor(t.accent[1], t.accent[2], t.accent[3], 1)
        else
            header.label:SetTextColor(t.headerText[1], t.headerText[2], t.headerText[3], 1)
        end
        header.label:SetText(header._baseLabel .. suffix)
    end
end

function UI:RenderProgress(progress)
    if not self.panel then
        return
    end
    local t = self:GetTheme()
    local p = progress or Scanner:GetProgress()
    local isScanning = p.state == Scanner.STATE.SCANNING
    local isPaused = p.state == Scanner.STATE.PAUSED

    if self.startBtn then
        self.startBtn:Paint(not isScanning)
    end
    if self.modeBtn then
        self.modeBtn:SetButtonText(self:GetScanModeLabel())
        self.modeBtn:Paint(not isScanning)
    end
    if self.pauseBtn then
        self.pauseBtn:SetButtonText(isPaused and "Resume" or "Pause")
        self.pauseBtn:Paint(isScanning or isPaused)
    end
    if self.cancelBtn then
        self.cancelBtn:Paint(isScanning or isPaused)
    end

    if self.progressBar then
        self.progressBar:SetValue(p.percent or 0)
        if p.state == Scanner.STATE.DONE then
            self.progressBar:SetStatusBarColor(t.barDone[1], t.barDone[2], t.barDone[3], t.barDone[4])
        elseif isPaused then
            self.progressBar:SetStatusBarColor(0.84, 0.66, 0.18, 0.88)
        else
            self.progressBar:SetStatusBarColor(t.barFill[1], t.barFill[2], t.barFill[3], t.barFill[4])
        end
    end

    if self.progressText then
        local summary
        if isPaused then
            if p.message and p.message ~= "" then
                summary = "[PAUSED] " .. p.message
            else
                summary = "[PAUSED] Click 'Resume' to continue."
            end
        elseif isScanning then
            if p.mode == Scanner.MODE.TURBO then
                local tag = p.replicateFromCache and "Cache" or "Turbo"
                if p.subPhase == "REPLICATE_WAIT_ITEMS" then
                    summary = string_format(
                        "%s: loading %d gear items | %d enchanted",
                        tag, p.replicatePendingUniqueCount or 0, p.enchantedFound or 0
                    )
                elseif p.subPhase == "REPLICATE_SEND" then
                    summary = "Turbo: waiting for AH ready..."
                elseif (p.replicateTotal or 0) > 0 then
                    summary = string_format(
                        "%s: %d/%d | %d enchanted",
                        tag, p.replicateCursor or 0, p.replicateTotal or 0, p.enchantedFound or 0
                    )
                elseif (p.replicateWaitElapsed or 0) > 0 then
                    summary = string_format(
                        "Turbo: waiting for AH snapshot (%ds / %ds)...",
                        p.replicateWaitElapsed,
                        p.replicateWaitLimit or 30
                    )
                else
                    summary = p.message and p.message ~= "" and p.message or "Turbo: requesting full AH snapshot..."
                end
            else
                summary = string_format(
                    "Groups %d/%d | %d scanned | %d enchanted%s",
                    p.groupsProcessed or 0,
                    p.totalGroups or 0,
                    p.listingsInspected or 0,
                    p.enchantedFound or 0,
                    formatETA(p.etaSeconds)
                )
                if p.throttleWait and p.throttleWait > 0 then
                    summary = summary .. string_format(" (wait %ds)", p.throttleWait)
                end
            end
        else
            summary = p.message or "Ready to scan."
        end
        self.progressText:SetText(summary)
    end
end

function UI:RenderRows()
    if not self.panel then
        return
    end
    local t = self:GetTheme()
    local vis = self.visibleRows or DEFAULT_VISIBLE_ROWS
    local total = #self.filteredRows
    local maxOffset = math_max(0, total - vis)
    self.scrollOffset = math_max(0, math_min(self.scrollOffset, maxOffset))

    local selectedID = self.selectedRow and (self.selectedRow.rowID or self.selectedRow.auctionID) or nil

    for i = 1, MAX_POOLED_ROWS do
        local rowFrame = self.rows[i]
        local data = (i <= vis) and self.filteredRows[self.scrollOffset + i] or nil
        rowFrame.rowData = data

        if data then
            local r, g, b = getQualityRGB(data.quality)
            if rowFrame.icon then
                rowFrame.icon:SetTexture(data.icon or 134400)
            end

            local displayName = data.itemName or ("Item #" .. tostring(data.itemID))
            if data.purchased then
                rowFrame.itemText:SetText("[BOUGHT] " .. displayName)
                rowFrame.itemText:SetTextColor(t.disabled[1], t.disabled[2], t.disabled[3], 1)
            else
                rowFrame.itemText:SetText(displayName)
                rowFrame.itemText:SetTextColor(r, g, b, 1)
            end

            local enchantLabel = data.enchantName or ("Enchant #" .. tostring(data.enchantId))
            if data.enchantIsNew then
                local badge = t.isLight and "|cff006688[NEW]|r " or "|cff33e0f5[NEW]|r "
                enchantLabel = badge .. enchantLabel
            end
            rowFrame.enchantText:SetText(enchantLabel)
            rowFrame.enchantText:SetTextColor(t.enchant[1], t.enchant[2], t.enchant[3], 1)

            rowFrame.slotText:SetText(data.slotLabel ~= "" and data.slotLabel or (data.subTypeName or "--"))
            rowFrame.levelText:SetText(data.reqLevel and data.reqLevel > 0 and tostring(data.reqLevel) or "--")
            rowFrame.bidText:SetText(data.bidAmount and data.bidAmount > 0 and formatMoneyForTheme(data.bidAmount) or "--")
            rowFrame.buyoutText:SetText(data.hasBuyout and formatMoneyForTheme(data.buyoutAmount) or "--")

            local isSelected = selectedID ~= nil and (data.rowID or data.auctionID) == selectedID
            if rowFrame.selectedBg then
                rowFrame.selectedBg:SetShown(isSelected)
            end
            if rowFrame.stripeBg then
                rowFrame.stripeBg:SetShown((i % 2) == 0 and not isSelected)
            end
            rowFrame:Show()
        else
            rowFrame:Hide()
        end
    end

    if self.emptyText then
        if total == 0 then
            local allCount = #Scanner:GetResults()
            if allCount > 0 then
                self.emptyText:SetText(string_format(
                    "None of the %d enchanted items found match your current filters.",
                    allCount
                ))
            elseif Scanner.state == Scanner.STATE.SCANNING then
                self.emptyText:SetText("Scanning the Auction House for enchanted gear...")
            elseif Scanner.state == Scanner.STATE.PAUSED then
                self.emptyText:SetText("Scan paused. Click 'Resume' to continue or 'Start Scan' to restart.")
            else
                self.emptyText:SetText("Click 'Start Scan' to find enchanted weapons & armor (Turbo scans the entire AH in ~3s).")
            end
            self.emptyText:Show()
        else
            self.emptyText:Hide()
        end
    end

    if self.scrollSlider then
        self.scrollSlider:SetMinMaxValues(0, maxOffset)
        self.scrollSlider:SetValue(self.scrollOffset)
        self.scrollSlider:SetShown(maxOffset > 0)
    end
end

function UI:CanBuyRow(row)
    if type(row) ~= "table" or not row.itemKey then
        return false, "Select an item in the table first."
    end
    if row.purchased then
        return false, "This auction was already purchased in this session."
    end
    if row.containsOwnerItem then
        return false, "This auction belongs to you."
    end
    if not row.hasBuyout or not row.buyoutAmount or row.buyoutAmount <= 0 then
        return false, "This auction is bid-only (no buyout price)."
    end
    if Compat.InCombat() then
        return false, "Purchasing is disabled during combat."
    end
    if not Compat.IsAHOpen() then
        return false, "Open the Auction House to purchase."
    end
    if not (C_AuctionHouse and type(C_AuctionHouse.PlaceBid) == "function") then
        return false, "C_AuctionHouse.PlaceBid is unavailable."
    end
    return true, nil
end

function UI:RevalidateAuction(row)
    if type(row) ~= "table" or not row.itemKey or not row.auctionID then
        return "uncached"
    end
    if not (C_AuctionHouse and type(C_AuctionHouse.HasSearchResults) == "function"
        and type(C_AuctionHouse.GetNumItemSearchResults) == "function"
        and type(C_AuctionHouse.GetItemSearchResultInfo) == "function") then
        return "uncached"
    end
    local has = Compat.SafeBoolean(Compat.SafeCall(C_AuctionHouse.HasSearchResults, row.itemKey))
    local count = Compat.SafeNumber(Compat.SafeCall(C_AuctionHouse.GetNumItemSearchResults, row.itemKey)) or 0
    if has ~= true or count <= 0 then
        return "uncached"
    end
    for i = 1, count do
        local info = Compat.SafeTable(Compat.SafeCall(C_AuctionHouse.GetItemSearchResultInfo, row.itemKey, i))
        if info and Compat.SafeNumber(info.auctionID) == row.auctionID then
            local price = Compat.SafeNumber(info.buyoutAmount) or 0
            local link = Compat.SafeString(info.itemLink)
            if price == row.buyoutAmount and (not link or link == row.itemLink) then
                return "verified"
            end
            return "changed"
        end
    end
    return "changed"
end

function UI:SelectRowInAH(row)
    if type(row) ~= "table" or not row.itemKey then
        return false, "No item selected."
    end
    if not Compat.IsAHOpen() or not AuctionHouseFrame then
        return false, "Open the Auction House first."
    end
    if Scanner.state == Scanner.STATE.SCANNING then
        Scanner:Pause("Scan paused to inspect item in the Auction House.")
    end
    self:ClosePopups(true)
    if type(AuctionHouseFrame.SelectBrowseResult) == "function" then
        local ok, err = pcall(AuctionHouseFrame.SelectBrowseResult, AuctionHouseFrame, { itemKey = row.itemKey })
        if ok then
            if self.panel then
                self.panel:Hide()
            end
            return true
        end
        ns:Print("|cffff6666Failed to open item in Auction House:|r " .. tostring(err))
        return false, tostring(err)
    end
    ns:Print("AuctionHouseFrame:SelectBrowseResult is unavailable on this client.")
    return false, "SelectBrowseResult unavailable."
end

function UI:EnsureBuyDialog()
    if self.buyDialog then
        return self.buyDialog
    end

    local dlg = CreateFrame("Frame", "EnchantedGearFinderBuyDialog", self.panel or UIParent, "BackdropTemplate")
    dlg:SetSize(410, 188)
    dlg:SetPoint("CENTER", self.panel or UIParent, "CENTER", 0, 16)
    dlg:SetFrameStrata("DIALOG")
    dlg:EnableMouse(true)
    dlg:SetClampedToScreen(true)
    applyBackdrop(dlg, UI:GetTheme().bg, UI:GetTheme().accent)

    local title = createText(dlg, "CONFIRM BUYOUT PURCHASE", 12, "accent", "LEFT")
    title:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -12)

    dlg.icon = dlg:CreateTexture(nil, "ARTWORK")
    dlg.icon:SetSize(34, 34)
    dlg.icon:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -38)

    dlg.itemName = createText(dlg, "", 13, "text", "LEFT")
    dlg.itemName:SetPoint("TOPLEFT", dlg.icon, "TOPRIGHT", 10, -1)
    dlg.itemName:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)

    dlg.enchantLine = createText(dlg, "", 11, "enchant", "LEFT")
    dlg.enchantLine:SetPoint("TOPLEFT", dlg.itemName, "BOTTOMLEFT", 0, -4)
    dlg.enchantLine:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)

    dlg.priceLine = createText(dlg, "", 12, "gold", "LEFT")
    dlg.priceLine:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -84)
    dlg.priceLine:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)

    dlg.statusLine = createText(dlg, "", 10, "muted", "LEFT")
    dlg.statusLine:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -106)
    dlg.statusLine:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)
    if type(dlg.statusLine.SetWordWrap) == "function" then
        dlg.statusLine:SetWordWrap(true)
    end

    dlg.confirmBtn = createButton(dlg, "Confirm Purchase", 132, 26, function()
        UI:ConfirmBuyout()
    end, "primary")
    dlg.confirmBtn:SetPoint("BOTTOMRIGHT", dlg, "BOTTOMRIGHT", -14, 14)

    dlg.cancelBtn = createButton(dlg, "Cancel", 86, 26, function()
        dlg:Hide()
    end)
    dlg.cancelBtn:SetPoint("RIGHT", dlg.confirmBtn, "LEFT", -8, 0)

    dlg.inspectBtn = createButton(dlg, "Open in AH", 86, 26, function()
        local row = dlg._row
        dlg:Hide()
        if row then
            UI:SelectRowInAH(row)
        end
    end)
    dlg.inspectBtn:SetPoint("BOTTOMLEFT", dlg, "BOTTOMLEFT", 14, 14)

    dlg:SetScript("OnHide", function(selfDlg)
        selfDlg._row = nil
    end)

    dlg:Hide()
    self.buyDialog = dlg
    return dlg
end

function UI:OpenBuyConfirmation(row)
    local canBuy, reason = self:CanBuyRow(row)
    if not canBuy then
        ns:Print("|cffff8888" .. tostring(reason) .. "|r")
        return false, reason
    end
    self:ClosePopups(true)
    local dlg = self:EnsureBuyDialog()
    local t = self:GetTheme()
    dlg._row = row

    local r, g, b = getQualityRGB(row.quality)
    dlg.icon:SetTexture(row.icon or 134400)
    dlg.itemName:SetText(row.itemName or ("Item #" .. tostring(row.itemID)))
    dlg.itemName:SetTextColor(r, g, b, 1)
    dlg.enchantLine:SetText("Enchantment: " .. (row.enchantName or ("Enchant #" .. tostring(row.enchantId))))
    dlg.priceLine:SetText("Exact Buyout Price: " .. formatMoneyForTheme(row.buyoutAmount))

    -- If this row came from a Turbo Snapshot (no live auctionID yet), verify it live in ~0.3s!
    if not row.auctionID then
        dlg.statusLine:SetText("Verifying live auction ID and price with the server...")
        dlg.statusLine:SetTextColor(t.gold[1], t.gold[2], t.gold[3], 1)
        dlg.confirmBtn:Paint(false)
        dlg:Show()

        Scanner:FetchLiveAuctionForRow(row, function(status, info)
            if not dlg:IsShown() or dlg._row ~= row then
                return
            end
            local curT = UI:GetTheme()
            if status == "verified" then
                dlg.statusLine:SetText("Live auction verified (ID #" .. tostring(row.auctionID) .. "). Ready to purchase.")
                dlg.statusLine:SetTextColor(curT.enchant[1], curT.enchant[2], curT.enchant[3], 1)
                dlg.confirmBtn:Paint(true)
            else
                dlg.statusLine:SetText("Unavailable: " .. tostring(info or "Auction sold or price changed.") .. " Use 'Open in AH' to inspect.")
                dlg.statusLine:SetTextColor(0.95, 0.35, 0.35, 1)
                dlg.confirmBtn:Paint(false)
            end
        end)
        return true
    end

    local check = self:RevalidateAuction(row)
    if check == "verified" then
        dlg.statusLine:SetText("Auction verified in current AH cache (ID #" .. tostring(row.auctionID) .. ").")
        dlg.statusLine:SetTextColor(t.enchant[1], t.enchant[2], t.enchant[3], 1)
        dlg.confirmBtn:Paint(true)
    elseif check == "changed" then
        dlg.statusLine:SetText("Warning: this auction was sold or its price changed in the current cache. Use 'Open in AH' or rescan.")
        dlg.statusLine:SetTextColor(0.95, 0.35, 0.35, 1)
        dlg.confirmBtn:Paint(false)
    else
        dlg.statusLine:SetText("The server validates exact auction ID and price atomically on purchase. Use 'Open in AH' to inspect first.")
        dlg.statusLine:SetTextColor(t.muted[1], t.muted[2], t.muted[3], 1)
        dlg.confirmBtn:Paint(true)
    end

    dlg:Show()
    return true
end

function UI:ConfirmBuyout()
    local dlg = self.buyDialog
    local row = dlg and dlg._row
    if not row or not row.auctionID then
        return false
    end
    local canBuy, reason = self:CanBuyRow(row)
    if not canBuy then
        ns:Print("|cffff8888Purchase cancelled:|r " .. tostring(reason))
        dlg:Hide()
        return false, reason
    end
    if self:RevalidateAuction(row) == "changed" then
        ns:Print("|cffff8888Purchase blocked:|r auction changed or already sold.")
        dlg:Hide()
        return false, "changed"
    end

    local ok, err = pcall(C_AuctionHouse.PlaceBid, row.auctionID, row.buyoutAmount)
    dlg:Hide()
    if not ok then
        ns:Print("|cffff5555Buyout failed:|r " .. tostring(err))
        return false, tostring(err)
    end

    row.purchased = true
    ns:Print(string_format(
        "Purchase sent: %s |cff00ff00[%s]|r for %s",
        row.itemLink or row.itemName or ("Item #" .. tostring(row.itemID)),
        row.enchantName or ("Enchant #" .. tostring(row.enchantId)),
        Compat.FormatMoney(row.buyoutAmount, true)
    ))
    self:RenderRows()
    self:RenderFooter()
    return true
end

function UI:EnsurePresetDialog()
    if self.presetDialog then
        return self.presetDialog
    end
    local dlg = CreateFrame("Frame", "EnchantedGearFinderPresetDialog", self.panel or UIParent, "BackdropTemplate")
    dlg:SetSize(320, 118)
    dlg:SetPoint("CENTER", self.panel or UIParent, "CENTER", 0, 24)
    dlg:SetFrameStrata("DIALOG")
    dlg:EnableMouse(true)
    dlg:SetClampedToScreen(true)
    applyBackdrop(dlg, UI:GetTheme().bg, UI:GetTheme().accent)

    local title = createText(dlg, "SAVE SEARCH PRESET", 11, "accent", "LEFT")
    title:SetPoint("TOPLEFT", dlg, "TOPLEFT", 12, -12)

    dlg.nameBox = createInput(dlg, 296, 26, "e.g. Twink 19 Crusader")
    dlg.nameBox:SetPoint("TOPLEFT", dlg, "TOPLEFT", 12, -36)
    dlg.nameBox:SetScript("OnTextChanged", function(selfBox)
        selfBox.placeholder:SetShown((selfBox:GetText() or "") == "")
    end)

    local function doSave()
        local ok, err = UI:SaveCurrentAsPreset(dlg.nameBox:GetText())
        if ok then
            dlg:Hide()
        elseif err then
            ns:Print("|cffff8888" .. tostring(err) .. "|r")
        end
    end

    dlg.nameBox:SetScript("OnEnterPressed", doSave)
    dlg.nameBox:SetScript("OnEscapePressed", function()
        dlg:Hide()
    end)

    dlg.saveBtn = createButton(dlg, "Save", 82, 24, doSave, "primary")
    dlg.saveBtn:SetPoint("BOTTOMRIGHT", dlg, "BOTTOMRIGHT", -12, 12)

    dlg.cancelBtn = createButton(dlg, "Cancel", 78, 24, function()
        dlg:Hide()
    end)
    dlg.cancelBtn:SetPoint("RIGHT", dlg.saveBtn, "LEFT", -8, 0)

    dlg:SetScript("OnHide", function()
        dlg.nameBox:ClearFocus()
    end)

    dlg:Hide()
    self.presetDialog = dlg
    return dlg
end

function UI:OpenPresetSaveDialog()
    self:ClosePopups(true)
    local dlg = self:EnsurePresetDialog()
    local initial = self.activePresetName or ""
    dlg.nameBox:SetText(initial)
    dlg.nameBox.placeholder:SetShown(initial == "")
    dlg:Show()
    dlg.nameBox:SetFocus()
end

-- Dedicated Settings Modal (opened via the small Gear Icon in the header or /egf config)
function UI:EnsureSettingsDialog()
    if self.settingsDialog then
        return self.settingsDialog
    end

    local dlg = CreateFrame("Frame", "EnchantedGearFinderSettingsDialog", self.panel or UIParent, "BackdropTemplate")
    dlg:SetSize(430, 390)
    dlg:SetPoint("CENTER", self.panel or UIParent, "CENTER", 0, 8)
    dlg:SetFrameStrata("DIALOG")
    dlg:EnableMouse(true)
    dlg:SetClampedToScreen(true)
    applyBackdrop(dlg, UI:GetTheme().bg, UI:GetTheme().accent)

    local title = createText(dlg, "ENCHANTED GEAR FINDER — SETTINGS", 12, "accent", "LEFT")
    title:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -12)

    local closeX = createButton(dlg, "X", 24, 22, function()
        dlg:Hide()
    end)
    closeX:SetPoint("TOPRIGHT", dlg, "TOPRIGHT", -10, -8)

    -- Section 1: UI Themes
    local themeHdr = createText(dlg, "UI THEME (INSTANT SWITCH)", 10, "headerText", "LEFT")
    themeHdr:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -38)

    dlg.themeButtons = {}
    for idx, key in ipairs(UI.THEME_ORDER) do
        local theme = UI.THEMES[key]
        local col = (idx - 1) % 2
        local row = math_floor((idx - 1) / 2)
        local btn = createButton(dlg, theme.name, 196, 30, function()
            UI:SetTheme(key)
        end)
        btn:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14 + col * 206, -(54 + row * 36))
        btn._themeKey = key
        attachSimpleTooltip(btn, theme.name, theme.description)
        dlg.themeButtons[key] = btn
    end

    -- Section 2: Scan Speed Mode
    local scanHdr = createText(dlg, "SCAN METHOD", 10, "headerText", "LEFT")
    scanHdr:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -134)

    dlg.turboBtn = createButton(dlg, "Turbo Snapshot (~3s Full AH)", 196, 26, function()
        Database:SetSetting("scanMode", Scanner.MODE.TURBO)
        UI:RefreshFilterControls()
        UI:RefreshSettingsDialog()
    end)
    dlg.turboBtn:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -150)
    attachSimpleTooltip(dlg.turboBtn, "Turbo Full Snapshot", "Uses C_AuctionHouse.ReplicateItems() to scan the entire AH in ~2-4 seconds (15m server cooldown; automatically reuses cached buffer or falls back to Live).")

    dlg.liveBtn = createButton(dlg, "Live Filtered Scan (No CD)", 196, 26, function()
        Database:SetSetting("scanMode", Scanner.MODE.LIVE)
        UI:RefreshFilterControls()
        UI:RefreshSettingsDialog()
    end)
    dlg.liveBtn:SetPoint("TOPLEFT", dlg, "TOPLEFT", 220, -150)
    attachSimpleTooltip(dlg.liveBtn, "Live Filtered Scan", "Paginated 2-stage live scan filtered by category, slot, level & max buyout with zero 15-minute cooldown.")

    dlg.cooldownText = createText(dlg, "", 10, "muted", "LEFT")
    dlg.cooldownText:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -181)
    dlg.cooldownText:SetWidth(400)

    -- Section 3: Preferences
    local prefHdr = createText(dlg, "OPTIONS", 10, "headerText", "LEFT")
    prefHdr:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -204)

    dlg.cbSoundFinish = createCheckbox(dlg, "Play sound alert when scan finishes", 340, function(val)
        Database:SetSetting("soundOnFinish", val)
    end)
    dlg.cbSoundFinish:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -222)

    dlg.cbSoundMatch = createCheckbox(dlg, "Play sound alert when a matching enchant is found", 360, function(val)
        Database:SetSetting("soundOnTargetMatch", val)
    end)
    dlg.cbSoundMatch:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -244)

    dlg.cbAutoLearn = createCheckbox(dlg, "Auto-learn custom WoW Forever enchants from tooltips", 360, function(val)
        Database:SetSetting("autoLearnEnchants", val)
    end)
    dlg.cbAutoLearn:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -266)

    dlg.cbAutoCapture = createCheckbox(dlg, "Auto-sync full AH scans from Goblindex / Auctionator", 370, function(val)
        Database:SetSetting("autoCaptureReplicate", val)
    end)
    dlg.cbAutoCapture:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -288)

    dlg.cbDebug = createCheckbox(dlg, "Enable debug logging in chat", 320, function(val)
        Database:SetSetting("debug", val)
    end)
    dlg.cbDebug:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -310)

    dlg.catalogInfo = createText(dlg, "", 10, "muted", "LEFT")
    dlg.catalogInfo:SetPoint("BOTTOMLEFT", dlg, "BOTTOMLEFT", 14, 46)
    dlg.catalogInfo:SetWidth(400)

    dlg.clearCacheBtn = createButton(dlg, "Clear Learned Cache", 148, 24, function()
        Database:ResetLearnedCache()
        ns:Print("Learned custom enchants cache cleared.")
        UI:RefreshSettingsDialog()
    end, "danger")
    dlg.clearCacheBtn:SetPoint("BOTTOMLEFT", dlg, "BOTTOMLEFT", 14, 12)

    dlg.doneBtn = createButton(dlg, "Close", 86, 24, function()
        dlg:Hide()
    end, "primary")
    dlg.doneBtn:SetPoint("BOTTOMRIGHT", dlg, "BOTTOMRIGHT", -14, 12)

    dlg:Hide()
    self.settingsDialog = dlg
    return dlg
end

function UI:RefreshSettingsDialog()
    local dlg = self.settingsDialog
    if not dlg then
        return
    end
    for key, btn in pairs(dlg.themeButtons) do
        local isCurrent = (key == self.activeThemeKey)
        btn._style = isCurrent and "primary" or "normal"
        btn:SetButtonText((isCurrent and "* " or "") .. UI.THEMES[key].name)
        btn:Paint(true)
    end

    local mode = Database:GetSetting("scanMode") or Scanner.MODE.TURBO
    dlg.turboBtn._style = (mode == Scanner.MODE.TURBO) and "primary" or "normal"
    dlg.turboBtn:Paint(true)
    dlg.liveBtn._style = (mode == Scanner.MODE.LIVE) and "primary" or "normal"
    dlg.liveBtn:Paint(true)

    local cd, cdSource = Scanner:GetReplicateCooldownRemaining()
    local hasBuf, bufCount = Scanner:HasCachedReplicateBuffer()
    if cd > 0 then
        local srcTag = (cdSource and cdSource ~= "own") and (" via " .. tostring(cdSource)) or ""
        local extra = hasBuf and string_format(" | Cache ready (%d auctions)", bufCount) or ""
        dlg.cooldownText:SetText(string_format("Turbo cooldown: %dm %02ds%s%s", math_floor(cd / 60), cd % 60, srcTag, extra))
    else
        dlg.cooldownText:SetText("Turbo Snapshot status: Ready (scans full AH in ~1-3s once received).")
    end

    dlg.cbSoundFinish:SetCheckedState(Database:GetSetting("soundOnFinish") == true)
    dlg.cbSoundMatch:SetCheckedState(Database:GetSetting("soundOnTargetMatch") == true)
    dlg.cbAutoLearn:SetCheckedState(Database:GetSetting("autoLearnEnchants") == true)
    if dlg.cbAutoCapture then
        dlg.cbAutoCapture:SetCheckedState(Database:GetSetting("autoCaptureReplicate") ~= false)
    end
    dlg.cbDebug:SetCheckedState(Database:GetSetting("debug") == true)

    local st = Database:GetCatalogStats()
    dlg.catalogInfo:SetText(string_format(
        "Enchant Catalog: %d total (%d built-in Classic/Forever + %d custom learned, %d presets)",
        st.totalUniqueCount, st.builtinCount, st.customLearnedCount, st.presetCount
    ))
end

function UI:OpenSettings()
    self:ClosePopups(true)
    local dlg = self:EnsureSettingsDialog()
    self:RefreshSettingsDialog()
    dlg:Show()
end

function UI:RenderFooter()
    if not self.panel or not self.footerInfo then
        return
    end
    local shown = #self.filteredRows
    local total = #Scanner:GetResults()
    if self.selectedRow then
        local row = self.selectedRow
        local price = row.hasBuyout and ("Buyout: " .. formatMoneyForTheme(row.buyoutAmount))
            or ("Bid: " .. formatMoneyForTheme(row.bidAmount))
        self.footerInfo:SetText(string_format(
            "%s [%s] — %s",
            row.itemName or ("Item #" .. tostring(row.itemID)),
            row.enchantName or ("Enchant #" .. tostring(row.enchantId)),
            price
        ))
    else
        self.footerInfo:SetText(string_format(
            "Showing %d of %d enchanted items  (Shift+Click: link | Ctrl+Click: dress up)",
            shown, total
        ))
    end

    if self.selectInAHBtn then
        local canSelect = self.selectedRow ~= nil and Compat.IsAHOpen()
        self.selectInAHBtn:Paint(canSelect)
    end
    if self.buyBtn then
        local canBuy, reason = self:CanBuyRow(self.selectedRow)
        self.buyBtn:Paint(canBuy)
        self.buyBtn._disabledReason = not canBuy and reason or nil
    end
end

function UI:EnsureSimplePicker()
    if self.picker then
        return self.picker
    end
    local menu = CreateFrame("Frame", nil, self.panel, "BackdropTemplate")
    applyBackdrop(menu, UI:GetTheme().panel, UI:GetTheme().accent)
    menu:SetFrameStrata("TOOLTIP")
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    menu:SetClampedToScreen(true)
    menu:SetSize(210, PICKER_VISIBLE_ROWS * PICKER_ROW_HEIGHT + 16)

    menu.rows = {}
    for i = 1, PICKER_VISIBLE_ROWS do
        local b = CreateFrame("Button", nil, menu)
        b:SetSize(198, PICKER_ROW_HEIGHT)
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -(8 + (i - 1) * PICKER_ROW_HEIGHT))
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        if type(hl.SetColorTexture) == "function" then
            hl:SetColorTexture(1, 1, 1, 0.10)
        end
        b.label = createText(b, "", 11, "text", "LEFT")
        b.label:SetPoint("LEFT", b, "LEFT", 6, 0)
        b.label:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b:SetScript("OnClick", function(selfBtn)
            if selfBtn._opt and menu._onSelect then
                menu._onSelect(selfBtn._opt.value)
                menu:Hide()
            end
        end)
        menu.rows[i] = b
    end

    function menu:Refresh()
        local t = UI:GetTheme()
        local opts = self._options or {}
        local maxOff = math_max(0, #opts - PICKER_VISIBLE_ROWS)
        self._offset = math_max(0, math_min(self._offset or 0, maxOff))
        local visibleCount = math_min(PICKER_VISIBLE_ROWS, #opts)
        self:SetHeight(math_max(36, visibleCount * PICKER_ROW_HEIGHT + 16))
        for i = 1, PICKER_VISIBLE_ROWS do
            local b = self.rows[i]
            local opt = opts[self._offset + i]
            b._opt = opt
            if opt then
                b.label:SetText(opt.label)
                local active = (opt.value == self._currentValue)
                local c = active and t.accent or t.text
                b.label:SetTextColor(c[1], c[2], c[3], 1)
                b:Show()
            else
                b:Hide()
            end
        end
    end

    menu:SetScript("OnMouseWheel", function(selfMenu, delta)
        selfMenu._offset = (selfMenu._offset or 0) - delta * 2
        selfMenu:Refresh()
    end)

    menu:Hide()
    self.picker = menu
    return menu
end

function UI:OpenSimplePicker(anchor, options, currentValue, onSelect)
    if self.picker and self.picker:IsShown() and self.picker._anchor == anchor then
        self.picker:Hide()
        return
    end
    self:ClosePopups()
    local menu = self:EnsureSimplePicker()
    applyBackdrop(menu, UI:GetTheme().panel, UI:GetTheme().accent)
    menu._anchor = anchor
    menu._options = options
    menu._currentValue = currentValue
    menu._onSelect = onSelect
    menu._offset = 0
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    menu:Refresh()
    menu:Show()
end

function UI:EnsureEnchantPicker()
    if self.enchantPicker then
        return self.enchantPicker
    end

    local menu = CreateFrame("Frame", nil, self.panel, "BackdropTemplate")
    applyBackdrop(menu, UI:GetTheme().panel, UI:GetTheme().accent)
    menu:SetFrameStrata("TOOLTIP")
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    menu:SetClampedToScreen(true)
    menu:SetSize(340, 344)

    menu.search = createInput(menu, 324, 24, "Search enchant, stat, recipe, or ID...")
    menu.search:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -8)

    menu.rows = {}
    for i = 1, PICKER_VISIBLE_ROWS do
        local row = CreateFrame("Button", nil, menu)
        row:SetSize(324, PICKER_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -(38 + (i - 1) * PICKER_ROW_HEIGHT))

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        if type(hl.SetColorTexture) == "function" then
            hl:SetColorTexture(1, 1, 1, 0.10)
        end

        row.check = row:CreateTexture(nil, "ARTWORK")
        row.check:SetSize(4, PICKER_ROW_HEIGHT - 6)
        row.check:SetPoint("LEFT", row, "LEFT", 2, 0)

        row.favBtn = CreateFrame("Button", nil, row)
        row.favBtn:SetSize(20, PICKER_ROW_HEIGHT)
        row.favBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        row.favLabel = createText(row.favBtn, "*", 13, "muted", "CENTER")
        row.favLabel:SetAllPoints()
        row.favBtn:SetScript("OnClick", function()
            if row._entry and row._entry.id then
                Database:ToggleFavoriteEnchant(row._entry.id)
                menu:Refresh()
            end
        end)

        row.label = createText(row, "", 11, "text", "LEFT")
        row.label:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.label:SetPoint("RIGHT", row.favBtn, "LEFT", -4, 0)

        row:SetScript("OnClick", function(selfRow)
            if not selfRow._entry then
                return
            end
            UI:ToggleEnchantSelection(selfRow._entry.id)
            menu:Refresh()
        end)

        menu.rows[i] = row
    end

    menu.countLabel = createText(menu, "", 10, "muted", "LEFT")
    menu.countLabel:SetPoint("BOTTOMLEFT", menu, "BOTTOMLEFT", 10, 12)

    menu.doneBtn = createButton(menu, "Done", 68, 22, function()
        menu:Hide()
    end, "primary")
    menu.doneBtn:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -8, 8)

    function menu:Refresh()
        local t = UI:GetTheme()
        local query = Compat.CleanText(self.search:GetText() or ""):lower()
        local items = {
            { id = nil, label = "Any Enchantment", isAny = true },
        }
        for _, entry in ipairs(Database:GetAllEnchants()) do
            local match = (query == "")
                or entry.name:lower():find(query, 1, true)
                or (entry.builtinName and entry.builtinName:lower():find(query, 1, true))
                or (entry.recipeName and entry.recipeName:lower():find(query, 1, true))
                or (entry.slotHint and entry.slotHint:lower():find(query, 1, true))
                or tostring(entry.id):find(query, 1, true)
            if match then
                local text = entry.name
                if entry.slotHint and entry.slotHint ~= "" then
                    text = text .. "  (" .. entry.slotHint .. ")"
                end
                if entry.isNew then
                    local tag = t.isLight and "|cff006688[NEW]|r " or "|cff33e0f5[NEW]|r "
                    text = tag .. text
                elseif entry.isCustom then
                    text = "|cff77aaff[Custom]|r " .. text
                end
                items[#items + 1] = {
                    id = entry.id,
                    label = text,
                    isFavorite = entry.isFavorite,
                    entry = entry,
                }
            end
        end

        local maxOff = math_max(0, #items - PICKER_VISIBLE_ROWS)
        self._offset = math_max(0, math_min(self._offset or 0, maxOff))

        for i = 1, PICKER_VISIBLE_ROWS do
            local row = self.rows[i]
            local item = items[self._offset + i]
            row._entry = item
            if item then
                row.label:SetText(item.label)
                local selected = item.isAny and UI.filters.anyEnchant
                    or (not item.isAny and not UI.filters.anyEnchant and UI.filters.selectedEnchantIds[item.id] == true)
                if type(row.check.SetColorTexture) == "function" then
                    row.check:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 1)
                end
                row.check:SetShown(selected == true)
                local c = selected and t.enchant or t.text
                row.label:SetTextColor(c[1], c[2], c[3], 1)

                if item.isAny then
                    row.favBtn:Hide()
                else
                    row.favBtn:Show()
                    if item.isFavorite then
                        row.favLabel:SetTextColor(t.gold[1], t.gold[2], t.gold[3], 1)
                    else
                        row.favLabel:SetTextColor(t.muted[1], t.muted[2], t.muted[3], 0.55)
                    end
                end
                row:Show()
            else
                row:Hide()
            end
        end

        local selCount = UI:GetSelectedEnchantCount()
        self.countLabel:SetText(string_format(
            "%d selected | %d in catalog",
            selCount, #items - 1
        ))
    end

    menu.search:SetScript("OnTextChanged", function(selfBox)
        selfBox.placeholder:SetShown((selfBox:GetText() or "") == "")
        menu._offset = 0
        menu:Refresh()
    end)
    menu.search:SetScript("OnEscapePressed", function()
        menu:Hide()
    end)
    menu:SetScript("OnMouseWheel", function(selfMenu, delta)
        selfMenu._offset = (selfMenu._offset or 0) - delta * 2
        selfMenu:Refresh()
    end)
    menu:SetScript("OnHide", function()
        menu.search:ClearFocus()
    end)

    menu:Hide()
    self.enchantPicker = menu
    return menu
end

function UI:OpenEnchantPicker(anchor)
    if self.enchantPicker and self.enchantPicker:IsShown() then
        self.enchantPicker:Hide()
        return
    end
    self:ClosePopups()
    local menu = self:EnsureEnchantPicker()
    applyBackdrop(menu, UI:GetTheme().panel, UI:GetTheme().accent)
    menu._offset = 0
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    menu.search:SetText("")
    menu.search.placeholder:Show()
    menu:Refresh()
    menu:Show()
    menu.search:SetFocus()
end

function UI:CreatePanel(parentFrame)
    if self.panel then
        return self.panel
    end

    self.activeThemeKey = Database:GetSetting("theme") or "classic"
    if not UI.THEMES[self.activeThemeKey] then
        self.activeThemeKey = "classic"
    end
    local t = self:GetTheme()

    local parent = parentFrame or AuctionHouseFrame or UIParent
    local panel = CreateFrame("Frame", "EnchantedGearFinderPanel", parent, "BackdropTemplate")
    -- Anchor cleanly inside AuctionHouseFrame (clears title bar at top and MoneyFrame at bottom!)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -22)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -4, 28)
    applyBackdrop(panel, t.bg, t.border)
    panel:EnableMouse(true)
    panel:Hide()
    self.panel = panel

    -- 1. Top Control Strip (starts at x=64 so it NEVER overlaps the circular Auctioneer portrait!)
    local headerStrip = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    headerStrip:SetPoint("TOPLEFT", panel, "TOPLEFT", 64, -3)
    headerStrip:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -3)
    headerStrip:SetHeight(32)
    applyBackdrop(headerStrip, t.panel, t.border)
    self.headerStrip = headerStrip

    self.modeBtn = createButton(headerStrip, "Mode: Turbo", 88, 22, function()
        UI:ToggleScanMode()
    end)
    self.modeBtn:SetPoint("LEFT", headerStrip, "LEFT", 6, 0)
    attachSimpleTooltip(self.modeBtn, "Switch Scan Mode", "Turbo Snapshot scans the entire AH in ~2-4s (15m server cooldown). Live Scan queries filtered groups anytime with no cooldown.")

    self.startBtn = createButton(headerStrip, "Start Scan", 80, 22, function()
        UI:ClosePopups()
        Scanner:Start(UI:GetActiveFilterConfig())
    end, "primary")
    self.startBtn:SetPoint("LEFT", self.modeBtn, "RIGHT", 4, 0)

    self.pauseBtn = createButton(headerStrip, "Pause", 56, 22, function()
        if Scanner.state == Scanner.STATE.PAUSED then
            Scanner:Resume()
        else
            Scanner:Pause()
        end
    end)
    self.pauseBtn:SetPoint("LEFT", self.startBtn, "RIGHT", 4, 0)

    self.cancelBtn = createButton(headerStrip, "Cancel", 56, 22, function()
        Scanner:Cancel()
    end, "danger")
    self.cancelBtn:SetPoint("LEFT", self.pauseBtn, "RIGHT", 4, 0)

    -- Small Gear Icon Button -> Addon Settings (Themes, Scan Mode, Audio & Catalog)
    local gearBtn = createButton(headerStrip, "", 24, 22, function()
        UI:OpenSettings()
    end)
    gearBtn:SetPoint("RIGHT", headerStrip, "RIGHT", -5, 0)
    local gearIcon = gearBtn:CreateTexture(nil, "ARTWORK")
    gearIcon:SetSize(15, 15)
    gearIcon:SetPoint("CENTER", gearBtn, "CENTER", 0, 0)
    gearIcon:SetTexture(GEAR_ICON_TEXTURE)
    gearBtn.icon = gearIcon
    attachSimpleTooltip(gearBtn, "Addon Settings", "Choose UI theme (Classic AH, Emerald Obsidian, Arcane Sanctum, Warm Parchment), scan speed mode, and alerts.")
    self.settingsBtn = gearBtn

    -- Flexible Progress Bar filling between Cancel and Settings Gear
    local barBg = CreateFrame("Frame", nil, headerStrip, "BackdropTemplate")
    barBg:SetPoint("LEFT", self.cancelBtn, "RIGHT", 6, 0)
    barBg:SetPoint("RIGHT", gearBtn, "LEFT", -6, 0)
    barBg:SetHeight(22)
    applyBackdrop(barBg, t.input, t.border)
    self.barBg = barBg

    local bar = CreateFrame("StatusBar", nil, barBg)
    bar:SetPoint("TOPLEFT", barBg, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", barBg, "BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetStatusBarColor(t.barFill[1], t.barFill[2], t.barFill[3], t.barFill[4])
    self.progressBar = bar

    self.progressText = createText(bar, "Ready to scan.", 10, "text", "CENTER")
    self.progressText:SetPoint("LEFT", bar, "LEFT", 4, 0)
    self.progressText:SetPoint("RIGHT", bar, "RIGHT", -4, 0)

    -- 2. Filter & Presets Bar (starts at y=-38, completely below the portrait, full width!)
    local filterBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    filterBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -38)
    filterBox:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -38)
    filterBox:SetHeight(66)
    applyBackdrop(filterBox, t.panelAlt, t.border)
    self.filterBox = filterBox

    -- Filter Row 1 (sized dynamically by UI:UpdateLayout())
    self.lblEnchant = createText(filterBox, "ENCHANTMENT", 9, "muted", "LEFT")
    self.enchantBtn = createButton(filterBox, "Any Enchantment", 180, 22, function(btn)
        UI:OpenEnchantPicker(btn)
    end)
    self.enchantBtn.label:SetJustifyH("LEFT")

    self.lblText = createText(filterBox, "SEARCH TEXT", 9, "muted", "LEFT")
    self.textSearchBox = createInput(filterBox, 130, 22, "Spell Power, Agility...")
    self.textSearchBox:SetScript("OnTextChanged", function(selfBox, userInput)
        selfBox.placeholder:SetShown((selfBox:GetText() or "") == "")
        if userInput == false or UI._syncingInputs then
            return
        end
        UI.filters.textQuery = selfBox:GetText() or ""
        UI:ApplyFilters()
    end)
    self.textSearchBox:SetScript("OnEnterPressed", function(selfBox)
        selfBox:ClearFocus()
        UI:ApplyFilters()
    end)

    self.lblCat = createText(filterBox, "CATEGORY", 9, "muted", "LEFT")
    self.classBtn = createButton(filterBox, "All Equipment", 116, 22, function(btn)
        UI:OpenSimplePicker(btn, {
            { value = "", label = "All Equipment" },
            { value = Scanner.CLASS_WEAPON, label = "Weapons" },
            { value = Scanner.CLASS_ARMOR, label = "Armor" },
        }, UI.filters.classFilter, function(val)
            UI:SetClassFilter(val)
        end)
    end)
    self.classBtn.label:SetJustifyH("LEFT")

    self.lblSub = createText(filterBox, "SUBTYPE", 9, "muted", "LEFT")
    self.subClassBtn = createButton(filterBox, "All Subtypes", 124, 22, function(btn)
        local opts = { { value = "", label = "All Subtypes" } }
        local list = (UI.filters.classFilter == Scanner.CLASS_WEAPON)
            and Scanner.GetWeaponSubClasses()
            or Scanner.GetArmorSubClasses()
        for _, sub in ipairs(list) do
            opts[#opts + 1] = { value = sub.subClassID, label = sub.label }
        end
        UI:OpenSimplePicker(btn, opts, UI.filters.subClassFilter, function(val)
            UI:SetSubClassFilter(val)
        end)
    end)
    self.subClassBtn.label:SetJustifyH("LEFT")

    self.lblSlot = createText(filterBox, "SLOT", 9, "muted", "LEFT")
    self.slotBtn = createButton(filterBox, "All Slots", 116, 22, function(btn)
        local opts = { { value = "", label = "All Slots" } }
        for _, slot in ipairs(Scanner.GetSlotOptions()) do
            opts[#opts + 1] = { value = slot.key, label = slot.label }
        end
        UI:OpenSimplePicker(btn, opts, UI.filters.slotFilter, function(val)
            UI:SetSlotFilter(val)
        end)
    end)
    self.slotBtn.label:SetJustifyH("LEFT")

    -- Filter Row 2: Auxiliary Filters (left) + Presets & Clear (right)
    local auxRow = CreateFrame("Frame", nil, filterBox)
    auxRow:SetPoint("BOTTOMLEFT", filterBox, "BOTTOMLEFT", 8, 5)
    auxRow:SetPoint("BOTTOMRIGHT", filterBox, "BOTTOMRIGHT", -8, 5)
    auxRow:SetHeight(22)
    self.auxRow = auxRow

    local lvlLabel = createText(auxRow, "Lvl:", 10, "muted", "LEFT")
    lvlLabel:SetPoint("LEFT", auxRow, "LEFT", 0, 0)

    self.minLevelBox = createInput(auxRow, 34, 20, "1")
    self.minLevelBox:SetPoint("LEFT", auxRow, "LEFT", 24, 0)
    self.minLevelBox:SetScript("OnTextChanged", function(selfBox, userInput)
        selfBox.placeholder:SetShown((selfBox:GetText() or "") == "")
        if userInput == false or UI._syncingInputs then
            return
        end
        local val = math_max(0, math_floor(tonumber(selfBox:GetText()) or 0))
        UI.filters.minLevel = val
        Database:SetSetting("minLevel", val)
        UI:ApplyFilters()
    end)

    local dash = createText(auxRow, "-", 10, "muted", "CENTER")
    dash:SetPoint("LEFT", self.minLevelBox, "RIGHT", 2, 0)

    self.maxLevelBox = createInput(auxRow, 34, 20, "60")
    self.maxLevelBox:SetPoint("LEFT", dash, "RIGHT", 2, 0)
    self.maxLevelBox:SetScript("OnTextChanged", function(selfBox, userInput)
        selfBox.placeholder:SetShown((selfBox:GetText() or "") == "")
        if userInput == false or UI._syncingInputs then
            return
        end
        local val = math_max(0, math_floor(tonumber(selfBox:GetText()) or 0))
        UI.filters.maxLevel = val
        Database:SetSetting("maxLevel", val)
        UI:ApplyFilters()
    end)

    self.qualityBtn = createButton(auxRow, "All Rarities", 88, 20, function(btn)
        UI:OpenSimplePicker(btn, QUALITY_OPTIONS, UI.filters.minQuality, function(val)
            UI:SetMinQuality(val)
        end)
    end)
    self.qualityBtn:SetPoint("LEFT", self.maxLevelBox, "RIGHT", 6, 0)
    self.qualityBtn.label:SetJustifyH("LEFT")

    local goldLabel = createText(auxRow, "Max G:", 10, "muted", "LEFT")
    goldLabel:SetPoint("LEFT", self.qualityBtn, "RIGHT", 8, 0)

    self.maxGoldBox = createInput(auxRow, 46, 20, "Any")
    self.maxGoldBox:SetPoint("LEFT", goldLabel, "RIGHT", 4, 0)
    self.maxGoldBox:SetScript("OnTextChanged", function(selfBox, userInput)
        selfBox.placeholder:SetShown((selfBox:GetText() or "") == "")
        if userInput == false or UI._syncingInputs then
            return
        end
        local val = math_max(0, tonumber(selfBox:GetText()) or 0)
        UI.filters.maxBuyoutGold = val
        Database:SetSetting("maxBuyoutGold", val)
        UI:ApplyFilters()
    end)

    self.onlyBuyoutCheck = createCheckbox(auxRow, "Buyout Only", 96, function(checked)
        UI:SetOnlyBuyout(checked)
    end)
    self.onlyBuyoutCheck:SetPoint("LEFT", self.maxGoldBox, "RIGHT", 8, 0)

    -- Right-anchored Presets & Clear controls
    self.clearBtn = createButton(auxRow, "Clear", 48, 20, function()
        UI:ResetFilters()
    end)
    self.clearBtn:SetPoint("RIGHT", auxRow, "RIGHT", 0, 0)

    self.deletePresetBtn = createButton(auxRow, "Del", 38, 20, function()
        UI:DeleteActivePreset()
    end, "danger")
    self.deletePresetBtn:SetPoint("RIGHT", self.clearBtn, "LEFT", -4, 0)

    self.savePresetBtn = createButton(auxRow, "Save", 46, 20, function()
        UI:OpenPresetSaveDialog()
    end)
    self.savePresetBtn:SetPoint("RIGHT", self.deletePresetBtn, "LEFT", -4, 0)

    self.presetBtn = createButton(auxRow, "Presets (0)", 118, 20, function(btn)
        local presets = Database:GetPresets()
        if #presets == 0 then
            ns:Print("No presets saved yet. Configure filters and click 'Save'.")
            return
        end
        local opts = {}
        for _, p in ipairs(presets) do
            opts[#opts + 1] = { value = p.name, label = p.name }
        end
        UI:OpenSimplePicker(btn, opts, UI.activePresetName, function(name)
            UI:LoadPreset(name)
        end)
    end)
    self.presetBtn:SetPoint("RIGHT", self.savePresetBtn, "LEFT", -4, 0)
    self.presetBtn.label:SetJustifyH("LEFT")

    -- 3. Sortable Virtualized Results Table
    local tableBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    tableBox:SetPoint("TOPLEFT", filterBox, "BOTTOMLEFT", 0, -4)
    tableBox:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -6, 36)
    applyBackdrop(tableBox, t.panelAlt, t.border)
    self.tableBox = tableBox

    local headerBar = CreateFrame("Frame", nil, tableBox, "BackdropTemplate")
    headerBar:SetPoint("TOPLEFT", tableBox, "TOPLEFT", 0, 0)
    headerBar:SetPoint("TOPRIGHT", tableBox, "TOPRIGHT", 0, 0)
    headerBar:SetHeight(22)
    applyBackdrop(headerBar, t.panel, t.border)
    self.headerBar = headerBar

    self.headers = {}
    for _, col in ipairs(COLUMN_SPECS) do
        local h = CreateFrame("Button", nil, headerBar)
        h._colKey = col.key
        h._baseLabel = col.label
        h.label = createText(h, col.label, 10, "headerText", col.justify)
        h.label:SetPoint("LEFT", h, "LEFT", 2, 0)
        h.label:SetPoint("RIGHT", h, "RIGHT", -2, 0)
        h:SetScript("OnClick", function()
            UI:SetSort(col.key)
        end)
        self.headers[#self.headers + 1] = h
    end

    local listArea = CreateFrame("Frame", nil, tableBox)
    listArea:SetPoint("TOPLEFT", headerBar, "BOTTOMLEFT", 0, -2)
    listArea:SetPoint("BOTTOMRIGHT", tableBox, "BOTTOMRIGHT", -16, 2)
    listArea:EnableMouseWheel(true)
    listArea:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = math_max(0, #UI.filteredRows - (UI.visibleRows or DEFAULT_VISIBLE_ROWS))
        UI.scrollOffset = math_max(0, math_min(UI.scrollOffset - delta * 2, maxOff))
        UI:RenderRows()
    end)
    self.listArea = listArea

    -- Recycled Row Pool (ZERO frame creation during scan or scrolling!)
    self.rows = {}
    for i = 1, MAX_POOLED_ROWS do
        local r = CreateFrame("Button", nil, listArea)
        r:SetPoint("TOPLEFT", listArea, "TOPLEFT", 0, -((i - 1) * ROW_HEIGHT))
        r:SetPoint("TOPRIGHT", listArea, "TOPRIGHT", 0, -((i - 1) * ROW_HEIGHT))
        r:SetHeight(ROW_HEIGHT)

        r.stripeBg = r:CreateTexture(nil, "BACKGROUND")
        r.stripeBg:SetAllPoints()
        if type(r.stripeBg.SetColorTexture) == "function" then
            r.stripeBg:SetColorTexture(t.rowStripe[1], t.rowStripe[2], t.rowStripe[3], t.rowStripe[4])
        end

        r.selectedBg = r:CreateTexture(nil, "BORDER")
        r.selectedBg:SetAllPoints()
        if type(r.selectedBg.SetColorTexture) == "function" then
            r.selectedBg:SetColorTexture(t.rowSelect[1], t.rowSelect[2], t.rowSelect[3], t.rowSelect[4])
        end
        r.selectedBg:Hide()

        r.hoverTex = r:CreateTexture(nil, "HIGHLIGHT")
        r.hoverTex:SetAllPoints()
        if type(r.hoverTex.SetColorTexture) == "function" then
            r.hoverTex:SetColorTexture(t.rowHover[1], t.rowHover[2], t.rowHover[3], t.rowHover[4])
        end

        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)

        r.itemText = createText(r, "", 11, "text", "LEFT")
        r.enchantText = createText(r, "", 11, "enchant", "LEFT")
        r.slotText = createText(r, "", 10, "muted", "LEFT")
        r.levelText = createText(r, "", 10, "muted", "RIGHT")
        r.bidText = createText(r, "", 10, "text", "RIGHT")
        r.buyoutText = createText(r, "", 10, "text", "RIGHT")

        r:SetScript("OnClick", function(selfRow)
            local data = selfRow.rowData
            if not data then
                return
            end
            if IsShiftKeyDown and IsShiftKeyDown() and data.itemLink then
                if ChatEdit_InsertLink then
                    ChatEdit_InsertLink(data.itemLink)
                    return
                end
            elseif IsControlKeyDown and IsControlKeyDown() and data.itemLink then
                if DressUpItemLink then
                    DressUpItemLink(data.itemLink)
                    return
                end
            end
            UI.selectedRow = data
            UI:ClosePopups()
            UI:RenderRows()
            UI:RenderFooter()
        end)

        r:SetScript("OnEnter", function(selfRow)
            local data = selfRow.rowData
            if not data or not GameTooltip or Compat.InCombat() then
                return
            end
            GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
            if data.itemLink then
                Compat.SafeCall(GameTooltip.SetHyperlink, GameTooltip, data.itemLink)
            else
                GameTooltip:SetText(data.itemName or "Item")
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("EGF — Enchantment: " .. (data.enchantName or ("#" .. tostring(data.enchantId))), 0.18, 1.0, 0.36)
            GameTooltip:AddLine(string_format("EnchantID: %d (%s)", data.enchantId or 0, tostring(data.enchantSource or "")), 0.65, 0.72, 0.80)
            if data.hasBuyout then
                GameTooltip:AddLine("Buyout: " .. Compat.FormatMoney(data.buyoutAmount), 1, 0.85, 0.25)
            end
            if data.bidAmount and data.bidAmount > 0 then
                GameTooltip:AddLine("Bid: " .. Compat.FormatMoney(data.bidAmount), 0.75, 0.82, 0.90)
            end
            GameTooltip:AddLine("Shift+Click: Link in chat | Ctrl+Click: Dressing Room", 0.55, 0.62, 0.70)
            GameTooltip:Show()
        end)

        r:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)

        r:Hide()
        self.rows[i] = r
    end

    self.emptyText = createText(listArea, "", 12, "muted", "CENTER")
    self.emptyText:SetPoint("CENTER", listArea, "CENTER", 0, 0)
    self.emptyText:SetWidth(480)
    if type(self.emptyText.SetWordWrap) == "function" then
        self.emptyText:SetWordWrap(true)
    end

    local slider = CreateFrame("Slider", nil, tableBox, "BackdropTemplate")
    slider:SetPoint("TOPRIGHT", headerBar, "BOTTOMRIGHT", -2, -3)
    slider:SetPoint("BOTTOMRIGHT", tableBox, "BOTTOMRIGHT", -2, 3)
    slider:SetWidth(12)
    slider:SetOrientation("VERTICAL")
    applyBackdrop(slider, t.input, t.border)
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 26)
    if type(thumb.SetColorTexture) == "function" then
        thumb:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.80)
    end
    slider:SetThumbTexture(thumb)
    slider:SetMinMaxValues(0, 0)
    slider:SetValueStep(1)
    slider:SetValue(0)
    slider:SetScript("OnValueChanged", function(_, value)
        local off = math_floor((value or 0) + 0.5)
        if off ~= UI.scrollOffset then
            UI.scrollOffset = off
            UI:RenderRows()
        end
    end)
    slider:Hide()
    self.scrollSlider = slider
    self.scrollThumb = thumb

    -- 4. Bottom Action Footer (cleanly above Blizzard's MoneyFrame)
    local footer = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    footer:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 6, 4)
    footer:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -6, 4)
    footer:SetHeight(28)
    applyBackdrop(footer, t.panel, t.border)
    self.footer = footer

    self.footerInfo = createText(footer, "", 10, "text", "LEFT")
    self.footerInfo:SetPoint("LEFT", footer, "LEFT", 8, 0)
    self.footerInfo:SetPoint("RIGHT", footer, "RIGHT", -202, 0)

    self.buyBtn = createButton(footer, "Buyout", 90, 20, function()
        if UI.selectedRow then
            UI:OpenBuyConfirmation(UI.selectedRow)
        end
    end, "primary")
    self.buyBtn:SetPoint("RIGHT", footer, "RIGHT", -6, 0)
    if type(self.buyBtn.SetMotionScriptsWhileDisabled) == "function" then
        self.buyBtn:SetMotionScriptsWhileDisabled(true)
    end
    attachSimpleTooltip(self.buyBtn, "Direct Buyout", function(btn)
        if btn._disabledReason then
            return btn._disabledReason
        end
        return "Opens a confirmation dialog with live auction verification before purchasing."
    end)

    self.selectInAHBtn = createButton(footer, "Open in AH", 94, 20, function()
        if UI.selectedRow then
            UI:SelectRowInAH(UI.selectedRow)
        end
    end)
    self.selectInAHBtn:SetPoint("RIGHT", self.buyBtn, "LEFT", -6, 0)
    attachSimpleTooltip(self.selectInAHBtn, "Open in Auction House", "Jumps directly to this item inside the native Auction House Buy view.")

    panel:SetScript("OnShow", function()
        UI:UpdateLayout()
        UI:RefreshFilterControls()
        UI:RenderProgress()
    end)
    panel:SetScript("OnSizeChanged", function()
        UI:UpdateLayout()
    end)
    panel:SetScript("OnHide", function()
        UI:ClosePopups(true)
        if UI.textSearchBox then UI.textSearchBox:ClearFocus() end
        if UI.minLevelBox then UI.minLevelBox:ClearFocus() end
        if UI.maxLevelBox then UI.maxLevelBox:ClearFocus() end
        if UI.maxGoldBox then UI.maxGoldBox:ClearFocus() end
    end)

    -- Outside-click popup dismissal
    local dismissWatcher = CreateFrame("Frame", nil, panel)
    local function isOver(frame)
        if not frame or not frame:IsShown() then
            return false
        end
        if type(MouseIsOver) == "function" then
            return Compat.SafeCall(MouseIsOver, frame) == true
        end
        if type(frame.IsMouseOver) == "function" then
            return Compat.SafeCall(frame.IsMouseOver, frame) == true
        end
        return false
    end
    local okReg = pcall(dismissWatcher.RegisterEvent, dismissWatcher, "GLOBAL_MOUSE_DOWN")
    if okReg then
        dismissWatcher:SetScript("OnEvent", function()
            if not panel:IsShown() then
                return
            end
            if UI.picker and UI.picker:IsShown()
                and not isOver(UI.picker) and not isOver(UI.picker._anchor) then
                UI.picker:Hide()
            end
            if UI.enchantPicker and UI.enchantPicker:IsShown()
                and not isOver(UI.enchantPicker) and not isOver(UI.enchantBtn) then
                UI.enchantPicker:Hide()
            end
        end)
    end

    self.sortColumn = Database:GetSetting("sortColumn") or "buyout"
    self.sortAscending = Database:GetSetting("sortAscending")
    if self.sortAscending == nil then
        self.sortAscending = true
    end
    self.filters.minLevel = Database:GetSetting("minLevel") or 0
    self.filters.maxLevel = Database:GetSetting("maxLevel") or 60
    self.filters.minQuality = Database:GetSetting("minQuality") or 0
    self.filters.maxBuyoutGold = Database:GetSetting("maxBuyoutGold") or 0
    self.filters.onlyBuyout = Database:GetSetting("onlyBuyout") == true

    self:SyncInputsFromFilters()
    self:UpdateLayout()
    self:RefreshFilterControls()
    self:RefreshHeaderIndicators()
    self:RenderProgress()
    self:ApplyFilters()

    return panel
end

function UI:AttachToAuctionHouse()
    if self.tabAttached or not AuctionHouseFrame then
        return
    end
    local panel = self:CreatePanel(AuctionHouseFrame)
    self.tabAttached = true

    local libAHTab = LibStub and LibStub("LibAHTab-1-0", true)
    if libAHTab and type(libAHTab.CreateTab) == "function" then
        if not libAHTab:DoesIDExist(TAB_ID) then
            libAHTab:CreateTab(TAB_ID, panel, "Enchanted", "Enchanted Gear Finder")
        end
        self.libAHTab = libAHTab
        return
    end

    local tab = CreateFrame("Button", "EnchantedGearFinderAHTab", AuctionHouseFrame, "AuctionHouseFrameDisplayModeTabTemplate")
    if not tab then
        tab = createButton(AuctionHouseFrame, "Enchanted", 92, 24)
        tab:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -32, 24)
    else
        tab:SetText("Enchanted")
        if PanelTemplates_TabResize then
            PanelTemplates_TabResize(tab, 20, nil, 70)
        end
        local tabs = AuctionHouseFrame.Tabs
        if type(tabs) == "table" and #tabs > 0 then
            tab:SetPoint("TOPLEFT", tabs[#tabs], "TOPRIGHT", 3, 0)
        else
            tab:SetPoint("BOTTOMLEFT", AuctionHouseFrame, "BOTTOMLEFT", 15, -30)
        end
        if PanelTemplates_DeselectTab then
            PanelTemplates_DeselectTab(tab)
        end
    end

    tab:SetScript("OnClick", function()
        UI:SelectTab()
    end)
    self.standaloneTab = tab

    if type(hooksecurefunc) == "function" and type(AuctionHouseFrame.SetDisplayMode) == "function" then
        hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function(_, mode)
            if type(mode) == "table" and #mode > 0 then
                panel:Hide()
                if UI.standaloneTab and PanelTemplates_DeselectTab then
                    PanelTemplates_DeselectTab(UI.standaloneTab)
                end
            end
        end)
    end
end

function UI:SelectTab()
    if not AuctionHouseFrame or not Compat.IsAHOpen() then
        ns:Print("Open the Auction House to access the Enchanted Gear Finder tab.")
        return false
    end
    self:AttachToAuctionHouse()

    if self.libAHTab and type(self.libAHTab.SetSelected) == "function" then
        self.libAHTab:SetSelected(TAB_ID)
        self:UpdateLayout()
        return true
    end

    if type(AuctionHouseFrame.SetDisplayMode) == "function" then
        AuctionHouseFrame:SetDisplayMode({})
        AuctionHouseFrame.displayMode = nil
    end
    if type(AuctionHouseFrame.Tabs) == "table" and PanelTemplates_DeselectTab then
        for _, t in ipairs(AuctionHouseFrame.Tabs) do
            PanelTemplates_DeselectTab(t)
        end
    end
    if self.standaloneTab and PanelTemplates_SelectTab then
        PanelTemplates_SelectTab(self.standaloneTab)
    end
    if type(AuctionHouseFrame.SetTitle) == "function" then
        AuctionHouseFrame:SetTitle("Enchanted Gear Finder")
    end
    if self.panel then
        self.panel:Show()
        self:UpdateLayout()
    end
    return true
end

function UI:Toggle()
    if self.panel and self.panel:IsShown() then
        self.panel:Hide()
        return
    end
    self:SelectTab()
end

function UI:ResetPosition()
    self:ClosePopups(true)
    self.scrollOffset = 0
    if self.panel then
        self:UpdateLayout()
    end
end

function UI:Init()
    if self.initialized then
        return
    end
    self.initialized = true

    Scanner:AddListener("UI", function(eventType)
        if eventType == "STATE_CHANGED" then
            UI:RenderProgress()
            UI:RenderRows()
        elseif eventType == "PROGRESS" then
            UI:RenderProgress()
        elseif eventType == "RESULTS_CHANGED" then
            UI:ApplyFilters()
            if UI.enchantPicker and UI.enchantPicker:IsShown() then
                UI.enchantPicker:Refresh()
            end
        end
    end)

    if ns.RegisterEventHandler then
        ns:RegisterEventHandler("AUCTION_HOUSE_SHOW", "UI", function()
            Compat.After(0, function()
                UI:AttachToAuctionHouse()
                UI:UpdateLayout()
                UI:RenderProgress()
            end)
        end)
        ns:RegisterEventHandler("AUCTION_HOUSE_CLOSED", "UI", function()
            UI:ClosePopups(true)
            if UI.panel then
                UI.panel:Hide()
            end
        end)
        ns:RegisterEventHandler("PLAYER_REGEN_DISABLED", "UI", function()
            UI:ClosePopups(true)
            UI:RenderFooter()
        end)
    end
end
