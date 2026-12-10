local _, ns = ...

local Compat = ns.Compat
local Database = ns.Database

local EnchantParser = {}
ns.EnchantParser = EnchantParser

local tonumber = tonumber
local tostring = tostring
local type = type
local ipairs = ipairs
local pairs = pairs
local math_floor = math.floor

local cachedEnchantPatterns = nil
local cachedNonEnchantPrefixes = nil
local cachedCreatedByPattern = nil

local function buildPercentSPattern(template)
    local text = Compat.SafeString(template)
    if not text or text == "" then
        return nil
    end
    local escaped = Compat.EscapePattern(text)
    local pattern = escaped:gsub("%%%%s", "(.+)")
    pattern = pattern:gsub("%%%%1%%%$s", "(.+)")
    if pattern == escaped then
        return nil
    end
    return "^" .. pattern .. "$"
end

local function getEnchantLinePatterns()
    if cachedEnchantPatterns then
        return cachedEnchantPatterns
    end
    local patterns = {}
    local seen = {}
    local function add(pattern)
        if pattern and not seen[pattern] then
            seen[pattern] = true
            patterns[#patterns + 1] = pattern
        end
    end

    if _G and _G.ENCHANTED_TOOLTIP_LINE then
        add(buildPercentSPattern(_G.ENCHANTED_TOOLTIP_LINE))
    end
    add("^Enchanted:%s*(.+)$")
    add("^Encantado:%s*(.+)$")
    add("^Encantamiento:%s*(.+)$")
    add("^Verzaubert:%s*(.+)$")
    add("^Enchanté%s*:%s*(.+)$")

    cachedEnchantPatterns = patterns
    return patterns
end

local function getNonEnchantPrefixes()
    if cachedNonEnchantPrefixes then
        return cachedNonEnchantPrefixes
    end
    local prefixes = {}
    local seen = {}
    local function add(prefix)
        local clean = Compat.CleanText(prefix):lower()
        if clean ~= "" and not seen[clean] then
            seen[clean] = true
            prefixes[#prefixes + 1] = clean
        end
    end

    if _G then
        add(_G.ITEM_SPELL_TRIGGER_ONEQUIP)
        add(_G.ITEM_SPELL_TRIGGER_ONUSE)
        add(_G.ITEM_SPELL_TRIGGER_ONPROC)
        add(_G.ITEM_SOCKET_BONUS and _G.ITEM_SOCKET_BONUS:gsub("%%s", ""))
        add(_G.ITEM_SET_BONUS and _G.ITEM_SET_BONUS:gsub("%%s", ""))
        add(_G.ITEM_SET_BONUS_GRAY and _G.ITEM_SET_BONUS_GRAY:gsub("%%s", ""))
    end

    -- Static multilingual fallbacks for Classic/Forever enUS & ptBR clients.
    add("equip:")
    add("use:")
    add("chance on hit:")
    add("set:")
    add("socket bonus:")
    add("equipado:")
    add("uso:")
    add("chance ao acertar:")
    add("conjunto:")
    add("bônus de engaste:")
    add("bonus de engaste:")
    add("requires ")
    add("requer ")
    add("classes:")
    add("races:")
    add("raças:")
    add("already known")
    add("já conhecido")
    add("right click")
    add("clique com o botão direito")
    add("sell price:")
    add("preço de venda:")
    add("durability ")
    add("durabilidade ")
    add("item level ")
    add("nível do item ")
    add("made by ")
    add("criado por ")

    cachedNonEnchantPrefixes = prefixes
    return prefixes
end

local function getCreatedByPattern()
    if cachedCreatedByPattern ~= nil then
        return cachedCreatedByPattern or nil
    end
    local pat = _G and _G.ITEM_CREATED_BY and buildPercentSPattern(Compat.CleanText(_G.ITEM_CREATED_BY)) or nil
    cachedCreatedByPattern = pat or false
    return pat
end

function EnchantParser:ResetPatternCaches()
    cachedEnchantPatterns = nil
    cachedNonEnchantPrefixes = nil
    cachedCreatedByPattern = nil
end

function EnchantParser:StripEnchantPrefix(rawText)
    local clean = Compat.CleanText(rawText)
    if clean == "" then
        return ""
    end
    for _, pattern in ipairs(getEnchantLinePatterns()) do
        local extracted = clean:match(pattern)
        if extracted and extracted ~= "" then
            return Compat.CleanText(extracted)
        end
    end
    return clean
end

function EnchantParser:MatchEnchantPrefix(rawText)
    local clean = Compat.CleanText(rawText)
    if clean == "" then
        return nil
    end
    for _, pattern in ipairs(getEnchantLinePatterns()) do
        local extracted = clean:match(pattern)
        if extracted and extracted ~= "" then
            return Compat.CleanText(extracted)
        end
    end
    return nil
end

function EnchantParser:IsGreenColor(r, g, b)
    r = Compat.SafeNumber(r)
    g = Compat.SafeNumber(g)
    b = Compat.SafeNumber(b)
    if not r or not g or not b then
        return false
    end
    -- Standard WoW enchant green is (0, 1, 0); allow slight client/theme variance.
    return r <= 0.20 and g >= 0.80 and b <= 0.20
end

function EnchantParser:IsNonEnchantGreenLine(rawText)
    local clean = Compat.CleanText(rawText)
    if clean == "" then
        return true
    end
    local lower = clean:lower()

    -- Crafted-by lines (e.g. "<Made by Thrall>") are rendered in green.
    if clean:match("^<.+>$") then
        return true
    end
    local createdPat = getCreatedByPattern()
    if createdPat and clean:match(createdPat) then
        return true
    end

    -- Flavor quotes or set piece counters like "Tier Set (2/8)".
    if clean:sub(1, 1) == '"' or clean:match("%(%d+/%d+%)$") then
        return true
    end

    -- Set bonus lines like "(2) Set: ..." or "(4) Conjunto: ...".
    if lower:match("^%(%d+%)%s+") then
        return true
    end

    -- Temporary weapon enhancements with explicit remaining duration.
    if lower:match("%(%d+%s*min%)%s*$") or lower:match("%(%d+%s*sec%)%s*$") or lower:match("%(%d+%s*hr%)%s*$") then
        return true
    end

    for _, prefix in ipairs(getNonEnchantPrefixes()) do
        if lower:sub(1, #prefix) == prefix then
            return true
        end
    end

    return false
end

-- Fast zero-table-allocation path for hot AH scan loops.
function EnchantParser:GetEnchantId(itemLink)
    local link = Compat.SafeString(itemLink)
    if not link or link == "" then
        return nil
    end
    local enchantStr = link:match("item:%d+:(%d*)")
    if not enchantStr or enchantStr == "" then
        return nil
    end
    local enchantId = tonumber(enchantStr)
    if not enchantId or enchantId <= 0 then
        return nil
    end
    return math_floor(enchantId)
end

function EnchantParser:IsEnchanted(itemLink)
    return self:GetEnchantId(itemLink) ~= nil
end

function EnchantParser:ExtractItemString(itemLink)
    local link = Compat.SafeString(itemLink)
    if not link or link == "" then
        return nil
    end
    return link:match("(item:[^|%s]+)")
end

function EnchantParser:ParseItemString(itemLink)
    local itemString = self:ExtractItemString(itemLink)
    if not itemString then
        return nil
    end

    local fields = {}
    for part in (itemString .. ":"):gmatch("(.-):") do
        fields[#fields + 1] = part
    end

    if fields[1] ~= "item" then
        return nil
    end

    local itemId = tonumber(fields[2])
    if not itemId or itemId <= 0 then
        return nil
    end

    local enchantId = tonumber(fields[3]) or 0
    if enchantId < 0 then
        enchantId = 0
    end

    return {
        itemString = itemString,
        itemId = math_floor(itemId),
        enchantId = math_floor(enchantId),
        suffixId = tonumber(fields[8]) or 0,
        numBonusIds = tonumber(fields[14]) or 0,
    }
end

local function extractColorFromLine(line)
    if type(line) ~= "table" then
        return nil, nil, nil
    end
    if line.r ~= nil or line.g ~= nil or line.b ~= nil then
        return Compat.SafeNumber(line.r), Compat.SafeNumber(line.g), Compat.SafeNumber(line.b)
    end
    local color = Compat.SafeTable(line.leftColor)
    if not color then
        return nil, nil, nil
    end
    if type(color.GetRGB) == "function" then
        local r, g, b = Compat.SafeCall(color.GetRGB, color)
        if r and g and b then
            return Compat.SafeNumber(r), Compat.SafeNumber(g), Compat.SafeNumber(b)
        end
    end
    return Compat.SafeNumber(color.r), Compat.SafeNumber(color.g), Compat.SafeNumber(color.b)
end

-- Pure function over normalized line objects: { text, r, g, b, type }.
function EnchantParser:ExtractFromTooltipLines(lines)
    if type(lines) ~= "table" or #lines == 0 then
        return nil, nil
    end

    local permType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemEnchantmentPermanent or nil

    -- Pass 1: Exact Blizzard tooltip line type (ItemEnchantmentPermanent).
    if permType ~= nil then
        for index = 1, #lines do
            local line = lines[index]
            if type(line) == "table" and Compat.SafeNumber(line.type) == permType then
                local text = self:StripEnchantPrefix(line.text)
                if text ~= "" then
                    return text, "tooltip_type"
                end
            end
        end
    end

    -- Pass 2: Explicit localized ENCHANTED_TOOLTIP_LINE prefix (e.g. "Enchanted: ...").
    for index = 1, #lines do
        local line = lines[index]
        if type(line) == "table" then
            local extracted = self:MatchEnchantPrefix(line.text)
            if extracted and extracted ~= "" then
                return extracted, "tooltip_prefix"
            end
        end
    end

    -- Pass 3: Bright green non-excluded line starting from line 2 (skip item title on line 1).
    for index = 2, #lines do
        local line = lines[index]
        if type(line) == "table" then
            local r, g, b = extractColorFromLine(line)
            if self:IsGreenColor(r, g, b) then
                local clean = Compat.CleanText(line.text)
                if clean ~= "" and not self:IsNonEnchantGreenLine(clean) then
                    return clean, "tooltip_green"
                end
            end
        end
    end

    return nil, nil
end

function EnchantParser:ExtractFromTooltipData(tooltipData)
    local data = Compat.SafeTable(tooltipData)
    if not data then
        return nil, 0, nil
    end
    local rawLines = Compat.SafeTable(data.lines)
    if not rawLines or #rawLines == 0 then
        return nil, 0, nil
    end

    local normalized = {}
    for index = 1, #rawLines do
        local line = Compat.SafeTable(rawLines[index])
        if line then
            local text = Compat.SafeString(line.leftText)
            if text and text ~= "" then
                local r, g, b = extractColorFromLine(line)
                normalized[#normalized + 1] = {
                    text = text,
                    r = r,
                    g = g,
                    b = b,
                    type = Compat.SafeNumber(line.type),
                }
            end
        end
    end

    if #normalized == 0 then
        return nil, 0, nil
    end

    local enchantName, method = self:ExtractFromTooltipLines(normalized)
    return enchantName, #normalized, method
end

function EnchantParser:ScanTooltipForEnchant(itemLink)
    -- Layer 2A: Modern C_TooltipInfo.GetHyperlink (16001 primary).
    local tooltipData = Compat.GetTooltipHyperlinkData(itemLink)
    if tooltipData then
        local enchantName, lineCount, method = self:ExtractFromTooltipData(tooltipData)
        if enchantName then
            return enchantName, lineCount, method
        end
        if lineCount > 0 then
            return nil, lineCount, nil
        end
    end

    -- Layer 2B: Hidden GameTooltip fallback.
    local hiddenLines = Compat.ScanHiddenTooltipLines(itemLink)
    if type(hiddenLines) == "table" and #hiddenLines > 0 then
        local enchantName, method = self:ExtractFromTooltipLines(hiddenLines)
        return enchantName, #hiddenLines, method and ("hidden_" .. method) or nil
    end

    return nil, 0, nil
end

function EnchantParser:Resolve(itemLink, options)
    options = options or {}

    local enchantId = self:GetEnchantId(itemLink)
    if not enchantId then
        return nil
    end

    local builtin = Database:GetBuiltinEnchant(enchantId)
    local learned = Database:GetLearnedEnchant(enchantId)

    -- Fast return if we already observed this enchant live on the client.
    if learned and not options.forceTooltip then
        return {
            enchantId = enchantId,
            name = learned.name,
            builtinName = builtin and builtin.name or nil,
            recipeName = builtin and builtin.recipe or nil,
            source = "learned",
            method = learned.source,
            isNew = Database:IsSessionNew(enchantId),
            isCustom = builtin == nil,
            pending = false,
        }
    end

    -- Layer 2: Scan tooltip to capture exact live wording and learn custom Forever enchants.
    local scannedName, lineCount, method = self:ScanTooltipForEnchant(itemLink)
    if scannedName and scannedName ~= "" then
        local wasNew = false
        if not options.skipLearn and Database:GetSetting("autoLearnEnchants") then
            local _, newlyDiscovered = Database:RecordLearnedEnchant(enchantId, scannedName, method or "tooltip")
            wasNew = newlyDiscovered == true
        end
        return {
            enchantId = enchantId,
            name = scannedName,
            builtinName = builtin and builtin.name or nil,
            recipeName = builtin and builtin.recipe or nil,
            source = "tooltip",
            method = method,
            isNew = wasNew or Database:IsSessionNew(enchantId),
            isCustom = builtin == nil,
            pending = false,
        }
    end

    -- Layer 1 fallback: Built-in Classic/Forever catalog resolves even if tooltip wasn't cached yet.
    if builtin then
        return {
            enchantId = enchantId,
            name = builtin.name,
            builtinName = builtin.name,
            recipeName = builtin.recipe,
            source = "builtin",
            method = "builtin_table",
            isNew = false,
            isCustom = false,
            pending = false,
        }
    end

    -- Uncached unknown/custom enchant: request item load and mark pending unless final pass.
    if lineCount == 0 then
        local parsed = self:ParseItemString(itemLink)
        if parsed and parsed.itemId then
            Compat.RequestLoadItemDataByID(parsed.itemId)
        end
        if not options.finalPass then
            return {
                enchantId = enchantId,
                name = "Enchant #" .. tostring(enchantId),
                builtinName = nil,
                source = "pending",
                method = nil,
                isNew = false,
                isCustom = true,
                pending = true,
            }
        end
    end

    return {
        enchantId = enchantId,
        name = "Enchant #" .. tostring(enchantId),
        builtinName = nil,
        source = "unknown",
        method = nil,
        isNew = false,
        isCustom = true,
        pending = false,
    }
end

function EnchantParser:MatchesFilter(resolved, filter)
    if type(resolved) ~= "table" or not resolved.enchantId then
        return false
    end
    if type(filter) ~= "table" then
        return true
    end

    -- 1. Check specific enchant selection (unless "anyEnchant" is active or selection is empty).
    local hasSelectedIds = false
    if not filter.anyEnchant and type(filter.selectedEnchantIds) == "table" then
        for _, enabled in pairs(filter.selectedEnchantIds) do
            if enabled then
                hasSelectedIds = true
                break
            end
        end
    end

    if hasSelectedIds and not filter.selectedEnchantIds[resolved.enchantId] then
        return false
    end

    -- 2. Check optional partial text query against live name, builtin alias, recipe name, and enchantId.
    local query = Compat.CleanText(filter.textQuery or ""):lower()
    if query ~= "" then
        local nameMatch = resolved.name and resolved.name:lower():find(query, 1, true) ~= nil
        local builtinMatch = resolved.builtinName and resolved.builtinName:lower():find(query, 1, true) ~= nil
        local recipeMatch = resolved.recipeName and resolved.recipeName:lower():find(query, 1, true) ~= nil
        local idMatch = tostring(resolved.enchantId):find(query, 1, true) ~= nil
        if not (nameMatch or builtinMatch or recipeMatch or idMatch) then
            return false
        end
    end

    return true
end
