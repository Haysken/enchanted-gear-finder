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

local VISIBLE_ROWS = 11
local ROW_HEIGHT = 27
local PICKER_VISIBLE_ROWS = 11
local PICKER_ROW_HEIGHT = 24
local TAB_ID = "EnchantedGearFinderTab"

local BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
}

local PALETTE = {
    bg          = { 0.075, 0.082, 0.095, 0.98 },
    panel       = { 0.115, 0.125, 0.145, 1.00 },
    panelAlt    = { 0.095, 0.104, 0.122, 1.00 },
    input       = { 0.065, 0.072, 0.085, 1.00 },
    border      = { 0.220, 0.245, 0.285, 1.00 },
    borderFocus = { 0.200, 0.820, 0.560, 1.00 },
    text        = { 0.930, 0.945, 0.965, 1.00 },
    muted       = { 0.620, 0.665, 0.725, 1.00 },
    accent      = { 0.180, 0.780, 0.520, 1.00 },
    accentDark  = { 0.110, 0.420, 0.290, 1.00 },
    enchant     = { 0.180, 1.000, 0.360, 1.00 },
    badgeNew    = { 0.200, 0.880, 0.960, 1.00 },
    gold        = { 1.000, 0.820, 0.200, 1.00 },
    danger      = { 0.850, 0.300, 0.300, 1.00 },
    rowHover    = { 1.000, 1.000, 1.000, 0.055 },
    rowSelect   = { 0.140, 0.340, 0.260, 0.45 },
    rowStripe   = { 1.000, 1.000, 1.000, 0.022 },
    disabled    = { 0.440, 0.460, 0.500, 1.00 },
}

local QUALITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 1.00, 1.00, 1.00 },
    [2] = { 0.12, 1.00, 0.00 },
    [3] = { 0.00, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 },
    [5] = { 1.00, 0.50, 0.00 },
}

local COLUMNS = {
    { key = "item",    label = "ITEM",         x = 6,   width = 250, justify = "LEFT"  },
    { key = "enchant", label = "ENCANTAMENTO", x = 262, width = 190, justify = "LEFT"  },
    { key = "slot",    label = "SLOT",         x = 458, width = 88,  justify = "LEFT"  },
    { key = "level",   label = "NVL",          x = 550, width = 34,  justify = "RIGHT" },
    { key = "bid",     label = "BID",          x = 590, width = 94,  justify = "RIGHT" },
    { key = "buyout",  label = "BUYOUT",       x = 690, width = 100, justify = "RIGHT" },
}

local QUALITY_OPTIONS = {
    { value = 0, label = "Todas raridades" },
    { value = 2, label = "|cff1eff00Incomum+|r" },
    { value = 3, label = "|cff0070ddRaro+|r" },
    { value = 4, label = "|cffa335eeÉpico+|r" },
}

-- Active UI filter & view state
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
UI.sortColumn = "buyout"
UI.sortAscending = true
UI.scrollOffset = 0
UI.filteredRows = {}
UI.selectedRow = nil
UI.initialized = false
UI.tabAttached = false
UI.panel = nil
UI.rows = {}
UI.headers = {}
UI.picker = nil
UI.enchantPicker = nil
UI.buyDialog = nil
UI.presetDialog = nil

local function applyBackdrop(frame, bgColor, borderColor)
    if type(frame.SetBackdrop) == "function" then
        frame:SetBackdrop(BACKDROP)
        local bg = bgColor or PALETTE.panel
        local bd = borderColor or PALETTE.border
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
        frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
    end
end

local function createText(parent, text, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local fontPath = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if type(fs.SetFont) == "function" then
        pcall(fs.SetFont, fs, fontPath, size or 11, "")
    end
    local c = color or PALETTE.text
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
    return fs
end

local function createButton(parent, labelText, width, height, onClick, style)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    btn._style = style or "normal"
    btn._enabled = true

    btn.label = createText(btn, labelText or "", 11, PALETTE.text, "CENTER")
    btn.label:SetPoint("LEFT", btn, "LEFT", 6, 0)
    btn.label:SetPoint("RIGHT", btn, "RIGHT", -6, 0)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    if type(hl.SetColorTexture) == "function" then
        hl:SetColorTexture(1, 1, 1, 0.08)
    end
    if type(btn.SetHighlightTexture) == "function" then
        btn:SetHighlightTexture(hl)
    end

    function btn:SetButtonText(txt)
        self.label:SetText(txt or "")
    end

    function btn:Paint(enabled)
        self._enabled = enabled ~= false
        if type(self.SetEnabled) == "function" then
            self:SetEnabled(self._enabled)
        end
        if not self._enabled then
            applyBackdrop(self, PALETTE.panelAlt, PALETTE.border)
            self.label:SetTextColor(PALETTE.disabled[1], PALETTE.disabled[2], PALETTE.disabled[3], 1)
        elseif self._style == "primary" then
            applyBackdrop(self, PALETTE.accentDark, PALETTE.accent)
            self.label:SetTextColor(1, 1, 1, 1)
        elseif self._style == "danger" then
            applyBackdrop(self, { 0.34, 0.13, 0.13, 1 }, PALETTE.danger)
            self.label:SetTextColor(1, 0.88, 0.88, 1)
        else
            applyBackdrop(self, PALETTE.panel, PALETTE.border)
            self.label:SetTextColor(PALETTE.text[1], PALETTE.text[2], PALETTE.text[3], 1)
        end
    end

    btn:Paint(true)
    if onClick then
        btn:SetScript("OnClick", onClick)
    end
    return btn
end

local function createInput(parent, width, height, placeholder)
    local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    box:SetSize(width, height)
    applyBackdrop(box, PALETTE.input, PALETTE.border)
    local fontPath = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if type(box.SetFont) == "function" then
        pcall(box.SetFont, box, fontPath, 11, "")
    end
    if type(box.SetTextColor) == "function" then
        box:SetTextColor(PALETTE.text[1], PALETTE.text[2], PALETTE.text[3], 1)
    end
    if type(box.SetTextInsets) == "function" then
        box:SetTextInsets(6, 6, 0, 0)
    end
    if type(box.SetAutoFocus) == "function" then
        box:SetAutoFocus(false)
    end
    box.placeholder = createText(box, placeholder or "", 11, PALETTE.muted, "LEFT")
    box.placeholder:SetPoint("LEFT", box, "LEFT", 7, 0)
    box.placeholder:SetPoint("RIGHT", box, "RIGHT", -6, 0)

    box:SetScript("OnEditFocusGained", function(self)
        applyBackdrop(self, PALETTE.input, PALETTE.borderFocus)
    end)
    box:SetScript("OnEditFocusLost", function(self)
        applyBackdrop(self, PALETTE.input, PALETTE.border)
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    return box
end

local function createCheckbox(parent, labelText, width, onToggle)
    local cb = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    cb:SetSize(16, 16)
    applyBackdrop(cb, PALETTE.input, PALETTE.border)
    cb._checked = false

    local mark = cb:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("TOPLEFT", cb, "TOPLEFT", 3, -3)
    mark:SetPoint("BOTTOMRIGHT", cb, "BOTTOMRIGHT", -3, 3)
    if type(mark.SetColorTexture) == "function" then
        mark:SetColorTexture(PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3], 1)
    end
    mark:Hide()
    cb.mark = mark

    cb.label = createText(cb, labelText or "", 10, PALETTE.text, "LEFT")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 5, 0)
    if width then
        cb.label:SetWidth(math_max(20, width - 21))
    end
    if type(cb.SetHitRectInsets) == "function" then
        cb:SetHitRectInsets(0, -(math_max(0, (width or 80) - 16)), -2, -2)
    end

    function cb:SetCheckedState(val)
        self._checked = val == true
        if type(self.SetChecked) == "function" then
            self:SetChecked(self._checked)
        end
        self.mark:SetShown(self._checked)
        applyBackdrop(self, PALETTE.input, self._checked and PALETTE.accent or PALETTE.border)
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
    if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
        local c = ITEM_QUALITY_COLORS[q]
        return c.r or 1, c.g or 1, c.b or 1
    end
    local fallback = QUALITY_COLORS[q] or QUALITY_COLORS[1]
    return fallback[1], fallback[2], fallback[3]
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
        return "Qualquer encantamento"
    end
    local ids = {}
    for id, enabled in pairs(self.filters.selectedEnchantIds) do
        if enabled then
            ids[#ids + 1] = id
        end
    end
    if #ids == 0 then
        return "Qualquer encantamento"
    end
    if #ids == 1 then
        local info = Database:GetEnchantInfo(ids[1])
        return info and info.name or ("Enchant #" .. tostring(ids[1]))
    end
    return string_format("%d encantamentos selecionados", #ids)
end

function UI:GetClassLabel()
    if self.filters.classFilter == Scanner.CLASS_WEAPON then
        return "Armas"
    elseif self.filters.classFilter == Scanner.CLASS_ARMOR then
        return "Armaduras"
    end
    return "Todos equipamentos"
end

function UI:GetSubClassLabel()
    if self.filters.subClassFilter == "" or self.filters.subClassFilter == nil then
        return "Todos subtipos"
    end
    local list = (self.filters.classFilter == Scanner.CLASS_WEAPON)
        and Scanner.GetWeaponSubClasses()
        or Scanner.GetArmorSubClasses()
    for _, opt in ipairs(list) do
        if opt.subClassID == self.filters.subClassFilter then
            return opt.label
        end
    end
    return "Subtipo #" .. tostring(self.filters.subClassFilter)
end

function UI:GetSlotButtonLabel()
    if not self.filters.slotFilter or self.filters.slotFilter == "" then
        return "Todos os slots"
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
    return "Todas raridades"
end

function UI:GetPresetButtonLabel()
    if self.activePresetName and Database:GetPreset(self.activePresetName) then
        return "Preset: " .. self.activePresetName
    end
    local count = #Database:GetPresets()
    if count > 0 then
        return string_format("Presets (%d)", count)
    end
    return "Presets (0)"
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
    end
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

function UI:LoadPreset(name)
    local preset = Database:GetPreset(name)
    if not preset then
        return false, "Preset não encontrado."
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
        return false, "Informe um nome para o preset."
    end
    local ok = Database:SavePreset(clean, self:GetActiveFilterConfig())
    if ok then
        self.activePresetName = clean
        self:RefreshFilterControls()
        ns:Print("Preset salvo: |cff33ff99" .. clean .. "|r")
        return true
    end
    return false, "Não foi possível salvar o preset."
end

function UI:DeleteActivePreset()
    if not self.activePresetName then
        return false
    end
    local deleted = self.activePresetName
    if Database:DeletePreset(deleted) then
        self.activePresetName = nil
        self:RefreshFilterControls()
        ns:Print("Preset removido: " .. deleted)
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

    local maxOffset = math_max(0, #self.filteredRows - VISIBLE_ROWS)
    self.scrollOffset = math_max(0, math_min(self.scrollOffset, maxOffset))

    -- Keep selection valid if the selected auction still exists in filtered rows.
    if self.selectedRow then
        local stillPresent = false
        for _, row in ipairs(self.filteredRows) do
            if row.auctionID == self.selectedRow.auctionID then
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
    if self.soundCheck then
        self.soundCheck:SetCheckedState(Database:GetSetting("soundOnFinish") == true)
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
    for _, header in ipairs(self.headers) do
        local suffix = ""
        if header._colKey == self.sortColumn then
            suffix = self.sortAscending and " ^" or " v"
            header.label:SetTextColor(PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3], 1)
        else
            header.label:SetTextColor(PALETTE.muted[1], PALETTE.muted[2], PALETTE.muted[3], 1)
        end
        header.label:SetText(header._baseLabel .. suffix)
    end
end

function UI:RenderProgress(progress)
    if not self.panel then
        return
    end
    local p = progress or Scanner:GetProgress()
    local isScanning = p.state == Scanner.STATE.SCANNING
    local isPaused = p.state == Scanner.STATE.PAUSED

    if self.startBtn then
        self.startBtn:Paint(not isScanning)
    end
    if self.pauseBtn then
        self.pauseBtn:SetButtonText(isPaused and "Retomar" or "Pausar")
        self.pauseBtn:Paint(isScanning or isPaused)
    end
    if self.cancelBtn then
        self.cancelBtn:Paint(isScanning or isPaused)
    end

    if self.progressBar then
        self.progressBar:SetValue(p.percent or 0)
        if p.state == Scanner.STATE.DONE then
            self.progressBar:SetStatusBarColor(PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3], 0.85)
        elseif isPaused then
            self.progressBar:SetStatusBarColor(0.85, 0.68, 0.22, 0.85)
        else
            self.progressBar:SetStatusBarColor(0.16, 0.64, 0.45, 0.85)
        end
    end

    if self.progressText then
        local summary
        if isScanning or isPaused then
            local prefix = isPaused and "[PAUSADO] " or ""
            summary = string_format(
                "%sGrupos %d/%d | %d leilões | %d encantados%s",
                prefix,
                p.groupsProcessed or 0,
                p.totalGroups or 0,
                p.listingsInspected or 0,
                p.enchantedFound or 0,
                isScanning and formatETA(p.etaSeconds) or ""
            )
            if p.throttleWait and p.throttleWait > 0 and isScanning then
                summary = summary .. string_format(" (throttle %ds)", p.throttleWait)
            end
        else
            summary = p.message or "Pronto para escanear."
        end
        self.progressText:SetText(summary)
    end
end

function UI:RenderRows()
    if not self.panel then
        return
    end
    local total = #self.filteredRows
    local maxOffset = math_max(0, total - VISIBLE_ROWS)
    self.scrollOffset = math_max(0, math_min(self.scrollOffset, maxOffset))

    for i = 1, VISIBLE_ROWS do
        local rowFrame = self.rows[i]
        local data = self.filteredRows[self.scrollOffset + i]
        rowFrame.rowData = data

        if data then
            local r, g, b = getQualityRGB(data.quality)
            if rowFrame.icon then
                rowFrame.icon:SetTexture(data.icon or 134400)
            end
            local displayName = data.itemName or ("Item #" .. tostring(data.itemID))
            if data.purchased then
                rowFrame.itemText:SetText("|cff888888[COMPRADO] " .. displayName .. "|r")
                rowFrame.itemText:SetTextColor(0.55, 0.55, 0.55, 1)
            else
                rowFrame.itemText:SetText(displayName)
                rowFrame.itemText:SetTextColor(r, g, b, 1)
            end

            local enchantLabel = data.enchantName or ("Enchant #" .. tostring(data.enchantId))
            if data.enchantIsNew then
                enchantLabel = "|cff33e0f5[NEW]|r " .. enchantLabel
            end
            rowFrame.enchantText:SetText(enchantLabel)

            rowFrame.slotText:SetText(data.slotLabel ~= "" and data.slotLabel or (data.subTypeName or "--"))
            rowFrame.levelText:SetText(data.reqLevel and data.reqLevel > 0 and tostring(data.reqLevel) or "--")
            rowFrame.bidText:SetText(data.bidAmount and data.bidAmount > 0 and Compat.FormatMoney(data.bidAmount, true) or "--")
            rowFrame.buyoutText:SetText(data.hasBuyout and Compat.FormatMoney(data.buyoutAmount, true) or "|cff777777--|r")

            local isSelected = self.selectedRow and self.selectedRow.auctionID == data.auctionID
            if rowFrame.selectedBg then
                rowFrame.selectedBg:SetShown(isSelected == true)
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
                    "Nenhum dos %d itens encantados encontrados corresponde aos filtros atuais.",
                    allCount
                ))
            elseif Scanner.state == Scanner.STATE.SCANNING then
                self.emptyText:SetText("Escaneando a Auction House em busca de equipamentos encantados...")
            else
                self.emptyText:SetText("Clique em 'Iniciar Scan' para procurar equipamentos encantados na Auction House.")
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
    if type(row) ~= "table" or not row.auctionID then
        return false, "Selecione um item na tabela primeiro."
    end
    if row.purchased then
        return false, "Este leilão já foi comprado nesta sessão."
    end
    if row.containsOwnerItem then
        return false, "Este leilão pertence a você."
    end
    if not row.hasBuyout or not row.buyoutAmount or row.buyoutAmount <= 0 then
        return false, "Este leilão aceita apenas lance (sem Buyout)."
    end
    if Compat.InCombat() then
        return false, "Compra indisponível durante combate."
    end
    if not Compat.IsAHOpen() then
        return false, "Abra a Auction House para comprar."
    end
    if not (C_AuctionHouse and type(C_AuctionHouse.PlaceBid) == "function") then
        return false, "API C_AuctionHouse.PlaceBid indisponível."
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
        return false, "Nenhum item selecionado."
    end
    if not Compat.IsAHOpen() or not AuctionHouseFrame then
        return false, "Abra a Auction House primeiro."
    end
    if Scanner.state == Scanner.STATE.SCANNING then
        Scanner:Pause("Scan pausado ao inspecionar item na AH.")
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
        ns:Print("|cffff6666Não foi possível abrir o item na AH:|r " .. tostring(err))
        return false, tostring(err)
    end
    ns:Print("AuctionHouseFrame:SelectBrowseResult indisponível neste cliente.")
    return false, "SelectBrowseResult indisponível."
end

function UI:EnsureBuyDialog()
    if self.buyDialog then
        return self.buyDialog
    end

    local dlg = CreateFrame("Frame", "EnchantedGearFinderBuyDialog", self.panel or UIParent, "BackdropTemplate")
    dlg:SetSize(410, 188)
    dlg:SetPoint("CENTER", self.panel or UIParent, "CENTER", 0, 20)
    dlg:SetFrameStrata("DIALOG")
    dlg:EnableMouse(true)
    dlg:SetClampedToScreen(true)
    applyBackdrop(dlg, PALETTE.bg, PALETTE.accent)

    local title = createText(dlg, "CONFIRMAR COMPRA (BUYOUT)", 12, PALETTE.accent, "LEFT")
    title:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -12)

    dlg.icon = dlg:CreateTexture(nil, "ARTWORK")
    dlg.icon:SetSize(34, 34)
    dlg.icon:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -38)

    dlg.itemName = createText(dlg, "", 13, PALETTE.text, "LEFT")
    dlg.itemName:SetPoint("TOPLEFT", dlg.icon, "TOPRIGHT", 10, -1)
    dlg.itemName:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)

    dlg.enchantLine = createText(dlg, "", 11, PALETTE.enchant, "LEFT")
    dlg.enchantLine:SetPoint("TOPLEFT", dlg.itemName, "BOTTOMLEFT", 0, -4)
    dlg.enchantLine:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)

    dlg.priceLine = createText(dlg, "", 12, PALETTE.gold, "LEFT")
    dlg.priceLine:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -84)
    dlg.priceLine:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)

    dlg.statusLine = createText(dlg, "", 10, PALETTE.muted, "LEFT")
    dlg.statusLine:SetPoint("TOPLEFT", dlg, "TOPLEFT", 14, -106)
    dlg.statusLine:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)
    if type(dlg.statusLine.SetWordWrap) == "function" then
        dlg.statusLine:SetWordWrap(true)
    end

    dlg.confirmBtn = createButton(dlg, "Confirmar Compra", 136, 26, function()
        UI:ConfirmBuyout()
    end, "primary")
    dlg.confirmBtn:SetPoint("BOTTOMRIGHT", dlg, "BOTTOMRIGHT", -14, 14)

    dlg.cancelBtn = createButton(dlg, "Cancelar", 92, 26, function()
        dlg:Hide()
    end)
    dlg.cancelBtn:SetPoint("RIGHT", dlg.confirmBtn, "LEFT", -8, 0)

    dlg.inspectBtn = createButton(dlg, "Ver na AH", 84, 26, function()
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
    dlg._row = row

    local r, g, b = getQualityRGB(row.quality)
    dlg.icon:SetTexture(row.icon or 134400)
    dlg.itemName:SetText(row.itemName or ("Item #" .. tostring(row.itemID)))
    dlg.itemName:SetTextColor(r, g, b, 1)
    dlg.enchantLine:SetText("Encantamento: " .. (row.enchantName or ("Enchant #" .. tostring(row.enchantId))))
    dlg.priceLine:SetText("Valor exato do Buyout: " .. Compat.FormatMoney(row.buyoutAmount, true))

    local check = self:RevalidateAuction(row)
    if check == "verified" then
        dlg.statusLine:SetText("Leilão verificado no cache atual da AH (ID #" .. tostring(row.auctionID) .. ").")
        dlg.statusLine:SetTextColor(PALETTE.enchant[1], PALETTE.enchant[2], PALETTE.enchant[3], 1)
        dlg.confirmBtn:Paint(true)
    elseif check == "changed" then
        dlg.statusLine:SetText("Atenção: este leilão foi vendido ou teve o preço alterado no cache atual. Use 'Ver na AH' ou reescaneie.")
        dlg.statusLine:SetTextColor(PALETTE.danger[1], PALETTE.danger[2], PALETTE.danger[3], 1)
        dlg.confirmBtn:Paint(false)
    else
        dlg.statusLine:SetText("O servidor valida o ID e preço exato no momento da compra. Use 'Ver na AH' se quiser inspecionar antes.")
        dlg.statusLine:SetTextColor(PALETTE.muted[1], PALETTE.muted[2], PALETTE.muted[3], 1)
        dlg.confirmBtn:Paint(true)
    end

    dlg:Show()
    return true
end

function UI:ConfirmBuyout()
    local dlg = self.buyDialog
    local row = dlg and dlg._row
    if not row then
        return false
    end
    local canBuy, reason = self:CanBuyRow(row)
    if not canBuy then
        ns:Print("|cffff8888Compra cancelada:|r " .. tostring(reason))
        dlg:Hide()
        return false, reason
    end
    if self:RevalidateAuction(row) == "changed" then
        ns:Print("|cffff8888Compra bloqueada:|r o leilão mudou ou já foi vendido.")
        dlg:Hide()
        return false, "changed"
    end

    local ok, err = pcall(C_AuctionHouse.PlaceBid, row.auctionID, row.buyoutAmount)
    dlg:Hide()
    if not ok then
        ns:Print("|cffff5555Falha ao enviar compra:|r " .. tostring(err))
        return false, tostring(err)
    end

    row.purchased = true
    ns:Print(string_format(
        "Compra enviada: %s |cff00ff00[%s]|r por %s",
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
    dlg:SetPoint("CENTER", self.panel or UIParent, "CENTER", 0, 30)
    dlg:SetFrameStrata("DIALOG")
    dlg:EnableMouse(true)
    dlg:SetClampedToScreen(true)
    applyBackdrop(dlg, PALETTE.bg, PALETTE.accent)

    local title = createText(dlg, "SALVAR PRESET DE BUSCA", 11, PALETTE.accent, "LEFT")
    title:SetPoint("TOPLEFT", dlg, "TOPLEFT", 12, -12)

    dlg.nameBox = createInput(dlg, 296, 26, "Ex.: Twink 19 Crusader")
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

    dlg.saveBtn = createButton(dlg, "Salvar", 86, 24, doSave, "primary")
    dlg.saveBtn:SetPoint("BOTTOMRIGHT", dlg, "BOTTOMRIGHT", -12, 12)

    dlg.cancelBtn = createButton(dlg, "Cancelar", 80, 24, function()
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

function UI:RenderFooter()
    if not self.panel or not self.footerInfo then
        return
    end
    local shown = #self.filteredRows
    local total = #Scanner:GetResults()
    if self.selectedRow then
        local row = self.selectedRow
        local price = row.hasBuyout and ("Buyout: " .. Compat.FormatMoney(row.buyoutAmount, true))
            or ("Bid: " .. Compat.FormatMoney(row.bidAmount, true))
        self.footerInfo:SetText(string_format(
            "%s  |cff00ff00[%s]|r  -  %s",
            row.itemName or ("Item #" .. tostring(row.itemID)),
            row.enchantName or ("Enchant #" .. tostring(row.enchantId)),
            price
        ))
    else
        self.footerInfo:SetText(string_format(
            "Exibindo %d de %d itens encantados  |cff8899aa(Shift+Click: chat | Ctrl+Click: provar)|r",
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
    applyBackdrop(menu, PALETTE.panel, PALETTE.accent)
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
            hl:SetColorTexture(1, 1, 1, 0.08)
        end
        b.label = createText(b, "", 11, PALETTE.text, "LEFT")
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
                local c = active and PALETTE.accent or PALETTE.text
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
    applyBackdrop(menu, PALETTE.panel, PALETTE.accent)
    menu:SetFrameStrata("TOOLTIP")
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    menu:SetClampedToScreen(true)
    menu:SetSize(310, 344)

    menu.search = createInput(menu, 294, 24, "Buscar encantamento ou ID...")
    menu.search:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -8)

    menu.rows = {}
    for i = 1, PICKER_VISIBLE_ROWS do
        local row = CreateFrame("Button", nil, menu)
        row:SetSize(294, PICKER_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -(38 + (i - 1) * PICKER_ROW_HEIGHT))

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        if type(hl.SetColorTexture) == "function" then
            hl:SetColorTexture(1, 1, 1, 0.08)
        end

        row.check = row:CreateTexture(nil, "ARTWORK")
        row.check:SetSize(4, PICKER_ROW_HEIGHT - 6)
        row.check:SetPoint("LEFT", row, "LEFT", 2, 0)
        if type(row.check.SetColorTexture) == "function" then
            row.check:SetColorTexture(PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3], 1)
        end

        row.favBtn = CreateFrame("Button", nil, row)
        row.favBtn:SetSize(20, PICKER_ROW_HEIGHT)
        row.favBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        row.favLabel = createText(row.favBtn, "*", 13, PALETTE.muted, "CENTER")
        row.favLabel:SetAllPoints()
        row.favBtn:SetScript("OnClick", function()
            if row._entry and row._entry.id then
                Database:ToggleFavoriteEnchant(row._entry.id)
                menu:Refresh()
            end
        end)

        row.label = createText(row, "", 11, PALETTE.text, "LEFT")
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

    menu.countLabel = createText(menu, "", 10, PALETTE.muted, "LEFT")
    menu.countLabel:SetPoint("BOTTOMLEFT", menu, "BOTTOMLEFT", 10, 12)

    menu.doneBtn = createButton(menu, "Fechar", 68, 22, function()
        menu:Hide()
    end, "primary")
    menu.doneBtn:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -8, 8)

    function menu:Refresh()
        local query = Compat.CleanText(self.search:GetText() or ""):lower()
        local items = {
            { id = nil, label = "Qualquer encantamento", isAny = true },
        }
        for _, entry in ipairs(Database:GetAllEnchants()) do
            local match = (query == "")
                or entry.name:lower():find(query, 1, true)
                or (entry.builtinName and entry.builtinName:lower():find(query, 1, true))
                or tostring(entry.id):find(query, 1, true)
            if match then
                local text = entry.name
                if entry.isNew then
                    text = "|cff33e0f5[NEW]|r " .. text
                elseif entry.isCustom then
                    text = "|cff99ccff[Custom]|r " .. text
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
                row.check:SetShown(selected == true)
                local c = selected and PALETTE.enchant or PALETTE.text
                row.label:SetTextColor(c[1], c[2], c[3], 1)

                if item.isAny then
                    row.favBtn:Hide()
                else
                    row.favBtn:Show()
                    if item.isFavorite then
                        row.favLabel:SetTextColor(PALETTE.gold[1], PALETTE.gold[2], PALETTE.gold[3], 1)
                    else
                        row.favLabel:SetTextColor(PALETTE.muted[1], PALETTE.muted[2], PALETTE.muted[3], 0.55)
                    end
                end
                row:Show()
            else
                row:Hide()
            end
        end

        local selCount = UI:GetSelectedEnchantCount()
        self.countLabel:SetText(string_format(
            "%d selecionados | %d no catálogo",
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

    local parent = parentFrame or AuctionHouseFrame or UIParent
    local panel = CreateFrame("Frame", "EnchantedGearFinderPanel", parent, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -28)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -8, 8)
    applyBackdrop(panel, PALETTE.bg, PALETTE.border)
    panel:EnableMouse(true)
    panel:Hide()
    self.panel = panel

    -- Top Filter & Control Container
    local topBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    topBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -8)
    topBox:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, -8)
    topBox:SetHeight(104)
    applyBackdrop(topBox, PALETTE.panelAlt, PALETTE.border)
    self.topBox = topBox

    -- Row 1: Enchant picker + Free text + Class + SubClass + Slot
    local l1 = createText(topBox, "ENCANTAMENTO", 9, PALETTE.muted, "LEFT")
    l1:SetPoint("TOPLEFT", topBox, "TOPLEFT", 10, -6)

    self.enchantBtn = createButton(topBox, "Qualquer encantamento", 205, 24, function(btn)
        UI:OpenEnchantPicker(btn)
    end)
    self.enchantBtn:SetPoint("TOPLEFT", topBox, "TOPLEFT", 10, -18)
    self.enchantBtn.label:SetJustifyH("LEFT")

    local l2 = createText(topBox, "TEXTO LIVRE", 9, PALETTE.muted, "LEFT")
    l2:SetPoint("TOPLEFT", topBox, "TOPLEFT", 221, -6)

    self.textSearchBox = createInput(topBox, 160, 24, "Ex.: Agility, Spell...")
    self.textSearchBox:SetPoint("TOPLEFT", topBox, "TOPLEFT", 221, -18)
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

    local l3 = createText(topBox, "CATEGORIA", 9, PALETTE.muted, "LEFT")
    l3:SetPoint("TOPLEFT", topBox, "TOPLEFT", 387, -6)

    self.classBtn = createButton(topBox, "Todos equipamentos", 126, 24, function(btn)
        UI:OpenSimplePicker(btn, {
            { value = "", label = "Todos equipamentos" },
            { value = Scanner.CLASS_WEAPON, label = "Armas" },
            { value = Scanner.CLASS_ARMOR, label = "Armaduras" },
        }, UI.filters.classFilter, function(val)
            UI:SetClassFilter(val)
        end)
    end)
    self.classBtn:SetPoint("TOPLEFT", topBox, "TOPLEFT", 387, -18)
    self.classBtn.label:SetJustifyH("LEFT")

    local l4 = createText(topBox, "SUBTIPO", 9, PALETTE.muted, "LEFT")
    l4:SetPoint("TOPLEFT", topBox, "TOPLEFT", 519, -6)

    self.subClassBtn = createButton(topBox, "Todos subtipos", 132, 24, function(btn)
        local opts = { { value = "", label = "Todos subtipos" } }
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
    self.subClassBtn:SetPoint("TOPLEFT", topBox, "TOPLEFT", 519, -18)
    self.subClassBtn.label:SetJustifyH("LEFT")

    local l5 = createText(topBox, "SLOT", 9, PALETTE.muted, "LEFT")
    l5:SetPoint("TOPLEFT", topBox, "TOPLEFT", 657, -6)

    self.slotBtn = createButton(topBox, "Todos os slots", 132, 24, function(btn)
        local opts = { { value = "", label = "Todos os slots" } }
        for _, slot in ipairs(Scanner.GetSlotOptions()) do
            opts[#opts + 1] = { value = slot.key, label = slot.label }
        end
        UI:OpenSimplePicker(btn, opts, UI.filters.slotFilter, function(val)
            UI:SetSlotFilter(val)
        end)
    end)
    self.slotBtn:SetPoint("TOPLEFT", topBox, "TOPLEFT", 657, -18)
    self.slotBtn.label:SetJustifyH("LEFT")

    -- Row 2: Auxiliary Filters + Sound Toggle + Presets Bar
    local auxRow = CreateFrame("Frame", nil, topBox)
    auxRow:SetPoint("TOPLEFT", topBox, "TOPLEFT", 10, -46)
    auxRow:SetPoint("TOPRIGHT", topBox, "TOPRIGHT", -10, -46)
    auxRow:SetHeight(24)
    self.auxRow = auxRow

    local lvlLabel = createText(auxRow, "Nvl:", 10, PALETTE.muted, "LEFT")
    lvlLabel:SetPoint("LEFT", auxRow, "LEFT", 0, 0)

    self.minLevelBox = createInput(auxRow, 34, 22, "Min")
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

    local dash = createText(auxRow, "-", 10, PALETTE.muted, "CENTER")
    dash:SetPoint("LEFT", self.minLevelBox, "RIGHT", 2, 0)

    self.maxLevelBox = createInput(auxRow, 34, 22, "60")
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

    self.qualityBtn = createButton(auxRow, "Todas raridades", 102, 22, function(btn)
        UI:OpenSimplePicker(btn, QUALITY_OPTIONS, UI.filters.minQuality, function(val)
            UI:SetMinQuality(val)
        end)
    end)
    self.qualityBtn:SetPoint("LEFT", self.maxLevelBox, "RIGHT", 6, 0)
    self.qualityBtn.label:SetJustifyH("LEFT")

    local goldLabel = createText(auxRow, "Max G:", 10, PALETTE.muted, "LEFT")
    goldLabel:SetPoint("LEFT", self.qualityBtn, "RIGHT", 8, 0)

    self.maxGoldBox = createInput(auxRow, 52, 22, "Sem lim.")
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

    self.onlyBuyoutCheck = createCheckbox(auxRow, "Só Buyout", 82, function(checked)
        UI:SetOnlyBuyout(checked)
    end)
    self.onlyBuyoutCheck:SetPoint("LEFT", self.maxGoldBox, "RIGHT", 8, 0)

    self.soundCheck = createCheckbox(auxRow, "Som", 48, function(checked)
        Database:SetSetting("soundOnFinish", checked)
    end)
    self.soundCheck:SetPoint("LEFT", self.onlyBuyoutCheck, "RIGHT", 70, 0)
    attachSimpleTooltip(self.soundCheck, "Alerta Sonoro", "Toca um som discreto ao finalizar o scan. Use /egf config para ativar também alerta imediato por match.")

    -- Presets Controls (anchored cleanly on the right side of auxRow)
    self.deletePresetBtn = createButton(auxRow, "Excluir", 56, 22, function()
        UI:DeleteActivePreset()
    end, "danger")
    self.deletePresetBtn:SetPoint("RIGHT", auxRow, "RIGHT", 0, 0)

    self.savePresetBtn = createButton(auxRow, "Salvar", 56, 22, function()
        UI:OpenPresetSaveDialog()
    end)
    self.savePresetBtn:SetPoint("RIGHT", self.deletePresetBtn, "LEFT", -4, 0)

    self.presetBtn = createButton(auxRow, "Presets (0)", 142, 22, function(btn)
        local presets = Database:GetPresets()
        if #presets == 0 then
            ns:Print("Nenhum preset salvo ainda. Configure os filtros e clique em 'Salvar'.")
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

    -- Row 3: Scan Controls + Progress Bar
    self.startBtn = createButton(topBox, "Iniciar Scan", 94, 24, function()
        UI:ClosePopups()
        Scanner:Start(UI:GetActiveFilterConfig())
    end, "primary")
    self.startBtn:SetPoint("BOTTOMLEFT", topBox, "BOTTOMLEFT", 10, 7)

    self.pauseBtn = createButton(topBox, "Pausar", 72, 24, function()
        if Scanner.state == Scanner.STATE.PAUSED then
            Scanner:Resume()
        else
            Scanner:Pause()
        end
    end)
    self.pauseBtn:SetPoint("LEFT", self.startBtn, "RIGHT", 6, 0)

    self.cancelBtn = createButton(topBox, "Cancelar", 72, 24, function()
        Scanner:Cancel()
    end, "danger")
    self.cancelBtn:SetPoint("LEFT", self.pauseBtn, "RIGHT", 6, 0)

    self.clearBtn = createButton(topBox, "Limpar", 58, 24, function()
        UI:ResetFilters()
    end)
    self.clearBtn:SetPoint("LEFT", self.cancelBtn, "RIGHT", 6, 0)

    local barBg = CreateFrame("Frame", nil, topBox, "BackdropTemplate")
    barBg:SetPoint("LEFT", self.clearBtn, "RIGHT", 10, 0)
    barBg:SetPoint("RIGHT", topBox, "RIGHT", -10, 0)
    barBg:SetHeight(24)
    applyBackdrop(barBg, PALETTE.input, PALETTE.border)

    local bar = CreateFrame("StatusBar", nil, barBg)
    bar:SetPoint("TOPLEFT", barBg, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", barBg, "BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetStatusBarColor(0.16, 0.64, 0.45, 0.85)
    self.progressBar = bar

    self.progressText = createText(bar, "Pronto para escanear.", 11, PALETTE.text, "CENTER")
    self.progressText:SetPoint("LEFT", bar, "LEFT", 6, 0)
    self.progressText:SetPoint("RIGHT", bar, "RIGHT", -6, 0)

    -- Table Container
    local tableBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    tableBox:SetPoint("TOPLEFT", topBox, "BOTTOMLEFT", 0, -6)
    tableBox:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)
    applyBackdrop(tableBox, PALETTE.panelAlt, PALETTE.border)
    self.tableBox = tableBox

    -- Sortable Table Header
    local headerBar = CreateFrame("Frame", nil, tableBox, "BackdropTemplate")
    headerBar:SetPoint("TOPLEFT", tableBox, "TOPLEFT", 0, 0)
    headerBar:SetPoint("TOPRIGHT", tableBox, "TOPRIGHT", 0, 0)
    headerBar:SetHeight(24)
    applyBackdrop(headerBar, PALETTE.panel, PALETTE.border)

    self.headers = {}
    for _, col in ipairs(COLUMNS) do
        local h = CreateFrame("Button", nil, headerBar)
        h:SetPoint("TOPLEFT", headerBar, "TOPLEFT", col.x, 0)
        h:SetSize(col.width, 24)
        h._colKey = col.key
        h._baseLabel = col.label
        h.label = createText(h, col.label, 10, PALETTE.muted, col.justify)
        h.label:SetPoint("LEFT", h, "LEFT", 2, 0)
        h.label:SetPoint("RIGHT", h, "RIGHT", -2, 0)
        h:SetScript("OnClick", function()
            UI:SetSort(col.key)
        end)
        self.headers[#self.headers + 1] = h
    end

    -- Recycled Row Pool (ZERO frame allocation inside scan/scroll loops)
    local listArea = CreateFrame("Frame", nil, tableBox)
    listArea:SetPoint("TOPLEFT", headerBar, "BOTTOMLEFT", 0, -2)
    listArea:SetPoint("BOTTOMRIGHT", tableBox, "BOTTOMRIGHT", -16, 2)
    listArea:EnableMouseWheel(true)
    listArea:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = math_max(0, #UI.filteredRows - VISIBLE_ROWS)
        UI.scrollOffset = math_max(0, math_min(UI.scrollOffset - delta * 2, maxOff))
        UI:RenderRows()
    end)

    self.rows = {}
    for i = 1, VISIBLE_ROWS do
        local r = CreateFrame("Button", nil, listArea)
        r:SetPoint("TOPLEFT", listArea, "TOPLEFT", 2, -((i - 1) * ROW_HEIGHT))
        r:SetPoint("TOPRIGHT", listArea, "TOPRIGHT", -2, -((i - 1) * ROW_HEIGHT))
        r:SetHeight(ROW_HEIGHT)

        r.stripeBg = r:CreateTexture(nil, "BACKGROUND")
        r.stripeBg:SetAllPoints()
        if type(r.stripeBg.SetColorTexture) == "function" then
            r.stripeBg:SetColorTexture(PALETTE.rowStripe[1], PALETTE.rowStripe[2], PALETTE.rowStripe[3], PALETTE.rowStripe[4])
        end

        r.selectedBg = r:CreateTexture(nil, "BORDER")
        r.selectedBg:SetAllPoints()
        if type(r.selectedBg.SetColorTexture) == "function" then
            r.selectedBg:SetColorTexture(PALETTE.rowSelect[1], PALETTE.rowSelect[2], PALETTE.rowSelect[3], PALETTE.rowSelect[4])
        end
        r.selectedBg:Hide()

        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        if type(hl.SetColorTexture) == "function" then
            hl:SetColorTexture(PALETTE.rowHover[1], PALETTE.rowHover[2], PALETTE.rowHover[3], PALETTE.rowHover[4])
        end

        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(20, 20)
        r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)

        r.itemText = createText(r, "", 11, PALETTE.text, "LEFT")
        r.itemText:SetPoint("LEFT", r, "LEFT", 30, 0)
        r.itemText:SetWidth(224)

        r.enchantText = createText(r, "", 11, PALETTE.enchant, "LEFT")
        r.enchantText:SetPoint("LEFT", r, "LEFT", 260, 0)
        r.enchantText:SetWidth(190)

        r.slotText = createText(r, "", 10, PALETTE.muted, "LEFT")
        r.slotText:SetPoint("LEFT", r, "LEFT", 456, 0)
        r.slotText:SetWidth(88)

        r.levelText = createText(r, "", 11, PALETTE.muted, "RIGHT")
        r.levelText:SetPoint("LEFT", r, "LEFT", 548, 0)
        r.levelText:SetWidth(34)

        r.bidText = createText(r, "", 11, PALETTE.text, "RIGHT")
        r.bidText:SetPoint("LEFT", r, "LEFT", 588, 0)
        r.bidText:SetWidth(94)

        r.buyoutText = createText(r, "", 11, PALETTE.text, "RIGHT")
        r.buyoutText:SetPoint("LEFT", r, "LEFT", 688, 0)
        r.buyoutText:SetWidth(100)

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
            GameTooltip:AddLine("EGF — Encantamento: " .. (data.enchantName or ("#" .. tostring(data.enchantId))), 0.18, 1.0, 0.36)
            GameTooltip:AddLine(string_format("EnchantID: %d (%s)", data.enchantId or 0, tostring(data.enchantSource or "")), 0.62, 0.68, 0.76)
            if data.hasBuyout then
                GameTooltip:AddLine("Buyout: " .. Compat.FormatMoney(data.buyoutAmount), 1, 0.85, 0.25)
            end
            if data.bidAmount and data.bidAmount > 0 then
                GameTooltip:AddLine("Bid: " .. Compat.FormatMoney(data.bidAmount), 0.75, 0.82, 0.90)
            end
            GameTooltip:AddLine("Shift+Click: Link no chat | Ctrl+Click: Provar", 0.55, 0.62, 0.70)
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

    self.emptyText = createText(listArea, "", 12, PALETTE.muted, "CENTER")
    self.emptyText:SetPoint("CENTER", listArea, "CENTER", 0, 0)
    self.emptyText:SetWidth(520)

    -- Scrollbar Slider
    local slider = CreateFrame("Slider", nil, tableBox, "BackdropTemplate")
    slider:SetPoint("TOPRIGHT", headerBar, "BOTTOMRIGHT", -2, -4)
    slider:SetPoint("BOTTOMRIGHT", tableBox, "BOTTOMRIGHT", -2, 4)
    slider:SetWidth(12)
    slider:SetOrientation("VERTICAL")
    applyBackdrop(slider, PALETTE.input, PALETTE.border)
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 28)
    if type(thumb.SetColorTexture) == "function" then
        thumb:SetColorTexture(PALETTE.accent[1], PALETTE.accent[2], PALETTE.accent[3], 0.75)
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

    -- Bottom Footer Bar
    local footer = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    footer:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 8, 8)
    footer:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    footer:SetHeight(32)
    applyBackdrop(footer, PALETTE.panel, PALETTE.border)
    self.footer = footer

    self.footerInfo = createText(footer, "", 11, PALETTE.text, "LEFT")
    self.footerInfo:SetPoint("LEFT", footer, "LEFT", 10, 0)
    self.footerInfo:SetPoint("RIGHT", footer, "RIGHT", -262, 0)

    self.buyBtn = createButton(footer, "Comprar Buyout", 122, 22, function()
        if UI.selectedRow then
            UI:OpenBuyConfirmation(UI.selectedRow)
        end
    end, "primary")
    self.buyBtn:SetPoint("RIGHT", footer, "RIGHT", -8, 0)
    if type(self.buyBtn.SetMotionScriptsWhileDisabled) == "function" then
        self.buyBtn:SetMotionScriptsWhileDisabled(true)
    end
    attachSimpleTooltip(self.buyBtn, "Comprar Direto (Buyout)", function(btn)
        if btn._disabledReason then
            return btn._disabledReason
        end
        return "Abre diálogo de confirmação com validação do leilão antes de enviar a compra."
    end)

    self.selectInAHBtn = createButton(footer, "Selecionar na AH", 120, 22, function()
        if UI.selectedRow then
            UI:SelectRowInAH(UI.selectedRow)
        end
    end)
    self.selectInAHBtn:SetPoint("RIGHT", self.buyBtn, "LEFT", -6, 0)
    attachSimpleTooltip(self.selectInAHBtn, "Selecionar na AH", "Abre este item diretamente na aba de busca nativa da Auction House.")

    panel:SetScript("OnHide", function()
        UI:ClosePopups(true)
        if UI.textSearchBox then
            UI.textSearchBox:ClearFocus()
        end
        if UI.minLevelBox then UI.minLevelBox:ClearFocus() end
        if UI.maxLevelBox then UI.maxLevelBox:ClearFocus() end
        if UI.maxGoldBox then UI.maxGoldBox:ClearFocus() end
    end)

    -- Dismiss open dropdowns cleanly when clicking outside them.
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

    -- Prefer LibAHTab-1-0 when loaded (seamless coexistence with Auctionator tabs).
    local libAHTab = LibStub and LibStub("LibAHTab-1-0", true)
    if libAHTab and type(libAHTab.CreateTab) == "function" then
        if not libAHTab:DoesIDExist(TAB_ID) then
            libAHTab:CreateTab(TAB_ID, panel, "Enchanted", "Enchanted Gear Finder")
        end
        self.libAHTab = libAHTab
        return
    end

    -- Standalone fallback tab directly on AuctionHouseFrame (zero external dependencies).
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
        ns:Print("Abra a Auction House para acessar a aba Enchanted Gear Finder.")
        return false
    end
    self:AttachToAuctionHouse()

    if self.libAHTab and type(self.libAHTab.SetSelected) == "function" then
        self.libAHTab:SetSelected(TAB_ID)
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
    self:ClosePopups()
    self.scrollOffset = 0
    if self.panel then
        self:RenderRows()
    end
end

function UI:Init()
    if self.initialized then
        return
    end
    self.initialized = true

    Scanner:AddListener("UI", function(eventType, payload)
        if eventType == "STATE_CHANGED" or eventType == "PROGRESS" then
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
