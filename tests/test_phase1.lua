-- Offline unit tests for EnchantedGearFinder Phase 1
-- Runs under Lua 5.1 / LuaJIT / Lupa with mocked WoW Forever 16001 APIs.

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("ASSERTION FAILED (%s): expected %s, got %s",
            tostring(message or ""), tostring(expected), tostring(actual)), 2)
    end
end

local function assertTrue(value, message)
    if not value then
        error("ASSERTION FAILED (" .. tostring(message or "") .. "): expected truthy value, got " .. tostring(value), 2)
    end
end

local function assertFalse(value, message)
    if value then
        error("ASSERTION FAILED (" .. tostring(message or "") .. "): expected falsy value, got " .. tostring(value), 2)
    end
end

-- Mock WoW 16001 globals
local secretSentinel = {}
_G.issecretvalue = function(v)
    return v == secretSentinel
end

_G.GetLocale = function() return "enUS" end
_G.GetTime = function() return 1000.5 end
_G.GetBuildInfo = function() return "1.60.1", "70938", "Dec 2026", 16001 end
_G.time = os.time
_G.ENCHANTED_TOOLTIP_LINE = "Enchanted: %s"
_G.ITEM_SPELL_TRIGGER_ONEQUIP = "Equip:"
_G.ITEM_SPELL_TRIGGER_ONUSE = "Use:"
_G.ITEM_SPELL_TRIGGER_ONPROC = "Chance on hit:"
_G.ITEM_CREATED_BY = "<Made by %s>"
_G.Enum = {
    TooltipDataLineType = {
        None = 0,
        ItemEnchantmentPermanent = 15,
    },
}

local requestedItemIds = {}
_G.C_Item = {
    RequestLoadItemDataByID = function(id)
        requestedItemIds[id] = true
    end,
}

local mockTooltips = {}
_G.C_TooltipInfo = {
    GetHyperlink = function(link)
        return mockTooltips[link]
    end,
}

local chatLog = {}
_G.DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, text)
        chatLog[#chatLog + 1] = text
    end,
}

_G.EnchantedGearFinderDB = nil

-- Load addon files in exact TOC order using shared private namespace (addonName, ns)
local ns = {}
local function loadAddonFile(path)
    local chunk, err = loadfile(path)
    if not chunk then
        error("Syntax/load error in " .. path .. ": " .. tostring(err))
    end
    chunk("EnchantedGearFinder", ns)
end

local root = arg and arg[1] or "EnchantedGearFinder"
loadAddonFile(root .. "/Compat.lua")
loadAddonFile(root .. "/Database.lua")
loadAddonFile(root .. "/EnchantParser.lua")
loadAddonFile(root .. "/Core.lua")

local Compat = ns.Compat
local Database = ns.Database
local Parser = ns.EnchantParser

local passed = 0
local function runTest(name, fn)
    fn()
    passed = passed + 1
    print("[PASS] " .. name)
end

-- 1. Compat & Secret Value Guards
runTest("Compat secret value guards", function()
    assertFalse(Compat.IsReadable(secretSentinel), "secret sentinel must be unreadable")
    assertTrue(Compat.IsReadable("ok"), "normal string is readable")
    assertEqual(Compat.SafeString(secretSentinel), nil, "SafeString blocks secret")
    assertEqual(Compat.SafeNumber(secretSentinel), nil, "SafeNumber blocks secret")
    assertEqual(Compat.SafeNumber(0/0), nil, "SafeNumber blocks NaN")
    assertEqual(Compat.CleanText("|cff00ff00Enchanted: +15 Agility|r"), "Enchanted: +15 Agility", "CleanText strips color")
    assertEqual(Compat.FormatMoney(123456), "12g 34s 56c", "FormatMoney copper to g/s/c")
    assertEqual(Compat.FormatMoney(0), "--", "FormatMoney zero")
end)

-- 2. ItemLink / EnchantId Fast Path & Full Parsing
runTest("ItemLink enchantId fast path rejects unenchanted and non-items", function()
    assertEqual(Parser:GetEnchantId("|cffa335ee|Hitem:19019::::::::60:::::::|h[Thunderfury]|h|r"), nil, "empty enchant")
    assertEqual(Parser:GetEnchantId("|cffa335ee|Hitem:19019:0:0:0:0:0:0:0:60|h[Thunderfury]|h|r"), nil, "zero enchant")
    assertEqual(Parser:GetEnchantId("|cff0070dd|Hbattlepet:123:1:3|h[Pet]|h|r"), nil, "battlepet rejected")
    assertEqual(Parser:GetEnchantId(secretSentinel), nil, "secret link rejected")
    assertEqual(Parser:GetEnchantId(nil), nil, "nil link rejected")
end)

runTest("ItemLink enchantId extracts positive enchantIds", function()
    local link = "|cffa335ee|Hitem:19019:1900:0:0:0:0:0:0:60:::::::|h[Thunderfury]|h|r"
    assertEqual(Parser:GetEnchantId(link), 1900, "Crusader enchantId")
    assertTrue(Parser:IsEnchanted(link), "IsEnchanted true")
    local parsed = Parser:ParseItemString(link)
    assertEqual(parsed.itemId, 19019, "itemId")
    assertEqual(parsed.enchantId, 1900, "enchantId")

    local rawItemStr = "item:12640:2504:::::-14:0:60"
    assertEqual(Parser:GetEnchantId(rawItemStr), 2504, "raw itemString enchantId")
    local parsedRaw = Parser:ParseItemString(rawItemStr)
    assertEqual(parsedRaw.itemId, 12640, "raw itemId")
    assertEqual(parsedRaw.suffixId, -14, "negative suffixId preserved")
end)

-- 3. Tooltip Extraction (Type, Prefix, Green Line + False-Positive Filtering)
runTest("Tooltip extraction prioritizes ItemEnchantmentPermanent type", function()
    local data = {
        lines = {
            { leftText = "Uncommon Sword of the Monkey", leftColor = { r = 0.12, g = 1, b = 0 } },
            { leftText = "<Made by Blacksmith>", leftColor = { r = 0, g = 1, b = 0 } },
            { leftText = "Equip: Increases attack power by 20.", leftColor = { r = 0, g = 1, b = 0 } },
            { leftText = "Enchanted: Crusader", leftColor = { r = 0, g = 1, b = 0 }, type = 15 },
        },
    }
    local name, count, method = Parser:ExtractFromTooltipData(data)
    assertEqual(name, "Crusader", "stripped Enchanted prefix")
    assertEqual(count, 4, "line count")
    assertEqual(method, "tooltip_type", "matched by type")
end)

runTest("Tooltip extraction ignores green Equip/Use/Set/Crafter and picks real green enchant", function()
    local data = {
        lines = {
            { leftText = "Green Uncommon Blade", leftColor = { r = 0.12, g = 1, b = 0 } },
            { leftText = "+12 Stamina", leftColor = { r = 1, g = 1, b = 1 } },
            { leftText = "<Made by Thrall>", leftColor = { r = 0, g = 1, b = 0 } },
            { leftText = "Equip: Improves your chance to hit by 1%.", leftColor = { r = 0, g = 1, b = 0 } },
            { leftText = "Use: Restores 200 health.", leftColor = { r = 0, g = 1, b = 0 } },
            { leftText = "(2) Set: +15 Spell Power.", leftColor = { r = 0, g = 1, b = 0 } },
            { leftText = "Forever Arcanite Blade Oil (+25 Spell Power)", leftColor = { r = 0, g = 1, b = 0 } },
        },
    }
    local name, _, method = Parser:ExtractFromTooltipData(data)
    assertEqual(name, "Forever Arcanite Blade Oil (+25 Spell Power)", "custom green enchant extracted")
    assertEqual(method, "tooltip_green", "matched by green heuristic")
end)

runTest("Tooltip extraction handles ptBR Encantado prefix", function()
    local data = {
        lines = {
            { leftText = "Botas Raras", leftColor = { r = 0, g = 0.44, b = 0.87 } },
            { leftText = "Encantado: Aumento Menor de Velocidade", leftColor = { r = 0, g = 1, b = 0 } },
        },
    }
    local name, _, method = Parser:ExtractFromTooltipData(data)
    assertEqual(name, "Aumento Menor de Velocidade", "ptBR prefix extracted")
    assertEqual(method, "tooltip_prefix", "matched by prefix")
end)

-- 4. Two-Layer Resolution & Automatic Learning of Custom WoW Forever Enchants
runTest("Resolve falls back to builtin table when tooltip is uncached", function()
    local link = "|cff0070dd|Hitem:13049:1900:::::::60|h[Deanship Claymore]|h|r"
    mockTooltips[link] = nil
    local res = Parser:Resolve(link)
    assertTrue(res ~= nil, "resolved builtin")
    assertEqual(res.enchantId, 1900, "id")
    assertEqual(res.name, "Crusader", "builtin name")
    assertEqual(res.source, "builtin", "source builtin")
    assertFalse(res.pending, "not pending")
end)

runTest("Resolve learns custom WoW Forever enchant from tooltip and marks NEW", function()
    local customLink = "|cffa335ee|Hitem:250101:259999:::::::60|h[Forever Blade]|h|r"
    mockTooltips[customLink] = {
        lines = {
            { leftText = "Forever Blade", leftColor = { r = 0.64, g = 0.21, b = 0.93 } },
            { leftText = "Enchanted: +20 Forever Frostburn", leftColor = { r = 0, g = 1, b = 0 }, type = 15 },
        },
    }
    local res = Parser:Resolve(customLink)
    assertEqual(res.enchantId, 259999, "custom enchantId")
    assertEqual(res.name, "+20 Forever Frostburn", "custom name")
    assertEqual(res.source, "tooltip", "first read from tooltip")
    assertTrue(res.isNew, "marked NEW in session")
    assertTrue(res.isCustom, "marked custom")

    -- Second resolution hits learned cache without needing tooltip again
    mockTooltips[customLink] = nil
    local res2 = Parser:Resolve(customLink)
    assertEqual(res2.name, "+20 Forever Frostburn", "persisted name")
    assertEqual(res2.source, "learned", "served from learned SavedVariables")
    assertTrue(res2.isNew, "remains session-new")
end)

runTest("Resolve marks uncached unknown enchant as pending and requests load", function()
    local unknownLink = "|cff0070dd|Hitem:250555:258888:::::::60|h[Mystery Helm]|h|r"
    mockTooltips[unknownLink] = nil
    local res = Parser:Resolve(unknownLink)
    assertTrue(res.pending, "pending true")
    assertEqual(res.source, "pending", "pending source")
    assertTrue(requestedItemIds[250555], "requested item load")

    local finalRes = Parser:Resolve(unknownLink, { finalPass = true })
    assertFalse(finalRes.pending, "final pass not pending")
    assertEqual(finalRes.name, "Enchant #258888", "fallback label")
end)

-- 5. Filter Matching, Favorites, Presets & Slash Commands
runTest("MatchesFilter supports anyEnchant, multi-select IDs, and partial text", function()
    local resolved = { enchantId = 1900, name = "Cruzado", builtinName = "Crusader" }
    assertTrue(Parser:MatchesFilter(resolved, { anyEnchant = true }), "anyEnchant")
    assertTrue(Parser:MatchesFilter(resolved, { anyEnchant = false, selectedEnchantIds = { [1900] = true } }), "selected ID")
    assertFalse(Parser:MatchesFilter(resolved, { anyEnchant = false, selectedEnchantIds = { [803] = true } }), "non-matching ID")
    assertTrue(Parser:MatchesFilter(resolved, { anyEnchant = true, textQuery = "crusad" }), "matches builtin alias")
    assertTrue(Parser:MatchesFilter(resolved, { anyEnchant = true, textQuery = "cruz" }), "matches localized name")
    assertFalse(Parser:MatchesFilter(resolved, { anyEnchant = true, textQuery = "fiery" }), "rejects non-matching text")
end)

runTest("Database favorites, presets, and catalog ordering", function()
    assertTrue(Database:ToggleFavoriteEnchant(259999), "favorite enabled")
    assertTrue(Database:IsFavoriteEnchant(259999), "is favorite")
    local all = Database:GetAllEnchants()
    assertEqual(all[1].id, 259999, "favorite sorted to top")

    assertTrue(Database:SavePreset("Twink 19 Weapons", {
        anyEnchant = false,
        enchantIds = { [1900] = true, [803] = true },
        classFilter = 2,
        minLevel = 1,
        maxLevel = 19,
        maxBuyoutGold = 50,
        onlyBuyout = true,
    }), "save preset")
    local preset = Database:GetPreset("Twink 19 Weapons")
    assertTrue(preset ~= nil, "preset persisted")
    assertEqual(preset.maxLevel, 19, "preset maxLevel")
    assertTrue(preset.enchantIds[1900], "preset enchantId")

    local stats = Database:GetCatalogStats()
    assertTrue(stats.builtinCount >= 40, "builtin enchants populated")
    assertEqual(stats.customLearnedCount, 1, "1 custom learned")
    assertEqual(stats.presetCount, 1, "1 preset")
end)

runTest("Slash command /egf test preserves hyperlinks and prints result", function()
    chatLog = {}
    local link = "|cffa335ee|Hitem:19019:1900:::::::60|h[Thunderfury]|h|r"
    ns.HandleSlashCommand("test " .. link)
    assertTrue(#chatLog >= 1, "printed chat output")
    assertTrue(chatLog[1]:find("1900", 1, true) ~= nil, "output contains enchantId 1900")
    assertTrue(chatLog[1]:find("Crusader", 1, true) ~= nil, "output contains Crusader")
end)

-- 6. Hidden GameTooltip fallback & %1$s template & SavedVariables sanitization
runTest("Hidden GameTooltip fallback works when C_TooltipInfo is unavailable", function()
    local savedTooltipInfo = _G.C_TooltipInfo
    _G.C_TooltipInfo = nil
    _G.WorldFrame = {}

    local mockLines = {
        { text = "Arcanite Reaper", r = 0, g = 0.44, b = 0.87 },
        { text = "Two-Hand", r = 1, g = 1, b = 1 },
        { text = "+9 Weapon Damage", r = 0, g = 1, b = 0 },
    }
    _G.CreateFrame = function(_, frameName)
        for i, line in ipairs(mockLines) do
            _G[frameName .. "TextLeft" .. i] = {
                GetText = function() return line.text end,
                GetTextColor = function() return line.r, line.g, line.b end,
            }
        end
        return {
            SetOwner = function() end,
            ClearLines = function() end,
            SetHyperlink = function() end,
            NumLines = function() return #mockLines end,
        }
    end

    local link = "|cff0070dd|Hitem:12784:257777:::::::60|h[Arcanite Reaper]|h|r"
    local res = Parser:Resolve(link)
    assertEqual(res.name, "+9 Weapon Damage", "hidden tooltip extracted green enchant")
    assertEqual(res.method, "hidden_tooltip_green", "method indicates hidden tooltip")
    assertTrue(res.isNew, "learned custom enchant via hidden tooltip")

    _G.C_TooltipInfo = savedTooltipInfo
    _G.CreateFrame = nil
end)

runTest("Localized %1$s ENCHANTED_TOOLTIP_LINE template works", function()
    local prev = _G.ENCHANTED_TOOLTIP_LINE
    _G.ENCHANTED_TOOLTIP_LINE = "Verzaubert (%1$s)"
    Parser:ResetPatternCaches()
    assertEqual(Parser:MatchEnchantPrefix("Verzaubert (+15 Beweglichkeit)"), "+15 Beweglichkeit", "positional %1$s extracted")
    _G.ENCHANTED_TOOLTIP_LINE = prev
    Parser:ResetPatternCaches()
end)

-- 7. Zero Global Pollution Check
runTest("Zero unexpected globals leaked", function()
    assertEqual(_G.Compat, nil, "no global Compat")
    assertEqual(_G.Database, nil, "no global Database")
    assertEqual(_G.EnchantParser, nil, "no global EnchantParser")
    assertTrue(type(_G.EnchantedGearFinderDB) == "table", "SavedVariables table created")
end)

print(string.format("\nALL %d PHASE 1 TESTS PASSED.", passed))
