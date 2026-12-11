local addonName, ns = ...

local Compat = ns.Compat
local Database = ns.Database

ns.NAME = addonName or "EnchantedGearFinder"
ns.VERSION = "1.2.0"
ns.PREFIX = "|cff33ff99[EGF]|r "

local eventHandlers = {}
local eventFrame = nil

function ns:Print(msg)
    local text = ns.PREFIX .. tostring(msg or "")
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text)
    elseif print then
        print(text)
    end
end

function ns:Debug(msg)
    if Database and Database:GetSetting("debug") then
        ns:Print("|cffaaaaaa[DEBUG]|r " .. tostring(msg or ""))
    end
end

function ns:RegisterEventHandler(event, key, handler)
    if type(event) ~= "string" or type(key) ~= "string" or type(handler) ~= "function" then
        return
    end
    if not eventHandlers[event] then
        eventHandlers[event] = {}
        if eventFrame then
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
    end
    eventHandlers[event][key] = handler
end

function ns:UnregisterEventHandler(event, key)
    if eventHandlers[event] then
        eventHandlers[event][key] = nil
    end
end

local function dispatchEvent(event, ...)
    local bucket = eventHandlers[event]
    if not bucket then
        return
    end
    for key, handler in pairs(bucket) do
        local ok, err = pcall(handler, ...)
        if not ok then
            ns:Print("|cffff5555Event handler error (" .. tostring(event) .. "/" .. tostring(key) .. "):|r " .. tostring(err))
        end
    end
end

local function handleSlashCommand(rawInput)
    local input = Compat.CleanText(rawInput or "")
    local cmd, rest = input:match("^(%S+)%s*(.*)$")
    cmd = (cmd or ""):lower()
    rest = rest or ""

    if cmd == "" then
        if ns.UI and type(ns.UI.Toggle) == "function" then
            ns.UI:Toggle()
            return
        end
        cmd = "help"
    end

    if cmd == "help" or cmd == "?" then
        ns:Print("Enchanted Gear Finder v" .. ns.VERSION .. " — Commands:")
        ns:Print("  |cffffd100/egf|r — Open/toggle the Enchanted tab in the Auction House")
        ns:Print("  |cffffd100/egf config [option on|off]|r — Open settings or toggle sound, matchsound, autolearn, onlybuyout, debug")
        ns:Print("  |cffffd100/egf theme [classic|obsidian|arcane|parchment]|r — Switch UI theme live")
        ns:Print("  |cffffd100/egf mode [turbo|live]|r — Switch scan mode (Turbo Full AH ~3s vs Live Filtered)")
        ns:Print("  |cffffd100/egf preset [name]|r — List or load a saved search preset")
        ns:Print("  |cffffd100/egf scan [all|weapons|armor]|r — Start scan in the Auction House")
        ns:Print("  |cffffd100/egf pause|r / |cffffd100/egf resume|r / |cffffd100/egf stop|r — Control active scan")
        ns:Print("  |cffffd100/egf results [limit]|r — Print enchanted results from the last scan")
        ns:Print("  |cffffd100/egf test <itemLink>|r — Test enchantId + tooltip parser (Shift+Click an item)")
        ns:Print("  |cffffd100/egf testid <enchantId>|r — Look up an enchantId in the catalog")
        ns:Print("  |cffffd100/egf catalog [query]|r — Show catalog stats and search known/learned enchants")
        ns:Print("  |cffffd100/egf status|r — Show client build, APIs, scanner state, and modules")
        ns:Print("  |cffffd100/egf diag|r — Inspect live Turbo/Cache replicate buffer diagnostics")
        ns:Print("  |cffffd100/egf debug|r — Toggle debug chat logging")
        ns:Print("  |cffffd100/egf reset confirm|r — Clear learned custom enchant cache")
        ns:Print("  |cffffd100/egf resetui|r — Reset UI scroll/popups")
        return
    end

    if cmd == "theme" then
        local key = rest:lower()
        if key == "" then
            ns:Print("Current theme: |cffffd100" .. tostring(Database:GetSetting("theme")) .. "|r — Available: classic, obsidian, arcane, parchment")
            return
        end
        if ns.UI then
            local ok, err = ns.UI:SetTheme(key)
            if ok then
                ns:Print("UI theme switched to: |cff33ff99" .. ns.UI.THEMES[key].name .. "|r")
            else
                ns:Print("|cffff8888" .. tostring(err) .. "|r (Options: classic, obsidian, arcane, parchment)")
            end
        end
        return
    end

    if cmd == "mode" then
        local mode = rest:lower()
        if mode ~= "turbo" and mode ~= "live" then
            ns:Print("Current scan mode: |cffffd100" .. tostring(Database:GetSetting("scanMode")) .. "|r — Use /egf mode turbo or /egf mode live")
            return
        end
        Database:SetSetting("scanMode", mode)
        if ns.UI then
            ns.UI:RefreshFilterControls()
        end
        ns:Print("Scan mode set to: |cff33ff99" .. mode .. "|r")
        return
    end

    if cmd == "config" or cmd == "options" or cmd == "settings" then
        local optKey, optVal = rest:match("^(%S+)%s*(.*)$")
        optKey = (optKey or ""):lower()
        optVal = (optVal or ""):lower()

        local boolMap = {
            sound = "soundOnFinish",
            matchsound = "soundOnTargetMatch",
            autolearn = "autoLearnEnchants",
            autocapture = "autoCaptureReplicate",
            debug = "debug",
            onlybuyout = "onlyBuyout",
        }

        if optKey == "" then
            ns:Print("Current settings (use |cffffd100/egf config <option> on|off|r):")
            ns:Print(string.format(
                "  theme: %s | mode: %s | sound: %s | matchsound: %s",
                tostring(Database:GetSetting("theme")),
                tostring(Database:GetSetting("scanMode")),
                Database:GetSetting("soundOnFinish") and "|cff00ff00ON|r" or "|cffff6666OFF|r",
                Database:GetSetting("soundOnTargetMatch") and "|cff00ff00ON|r" or "|cffff6666OFF|r"
            ))
            ns:Print(string.format(
                "  autolearn: %s | onlybuyout: %s | debug: %s",
                Database:GetSetting("autoLearnEnchants") and "|cff00ff00ON|r" or "|cffff6666OFF|r",
                Database:GetSetting("onlyBuyout") and "|cff00ff00ON|r" or "|cffff6666OFF|r",
                Database:GetSetting("debug") and "|cff00ff00ON|r" or "|cffff6666OFF|r"
            ))
            if ns.UI and Compat.IsAHOpen() then
                ns.UI:SelectTab()
                ns.UI:OpenSettings()
            end
            return
        end

        local settingName = boolMap[optKey]
        if not settingName then
            ns:Print("Unknown option '" .. optKey .. "'. Valid options: sound, matchsound, autolearn, onlybuyout, debug.")
            return
        end

        local newVal
        if optVal == "on" or optVal == "true" or optVal == "1" or optVal == "yes" then
            newVal = true
        elseif optVal == "off" or optVal == "false" or optVal == "0" or optVal == "no" then
            newVal = false
        else
            newVal = not Database:GetSetting(settingName)
        end

        Database:SetSetting(settingName, newVal)
        if settingName == "onlyBuyout" and ns.UI then
            ns.UI:SetOnlyBuyout(newVal)
        elseif ns.UI then
            ns.UI:RefreshFilterControls()
            if ns.UI.settingsDialog and ns.UI.settingsDialog:IsShown() then
                ns.UI:RefreshSettingsDialog()
            end
        end
        ns:Print("Setting |cffffd100" .. optKey .. "|r set to: " .. (newVal and "|cff00ff00ON|r" or "|cffff6666OFF|r"))
        return
    end

    if cmd == "preset" or cmd == "presets" then
        if rest == "" then
            local presets = Database:GetPresets()
            if #presets == 0 then
                ns:Print("No presets saved yet. Configure filters in the Enchanted AH tab and click 'Save'.")
                return
            end
            ns:Print(string.format("Saved presets (%d) — load with |cffffd100/egf preset <name>|r:", #presets))
            for _, p in ipairs(presets) do
                ns:Print("  - |cff33ff99" .. p.name .. "|r")
            end
            return
        end
        if ns.UI then
            local ok, err = ns.UI:LoadPreset(rest)
            if ok then
                ns:Print("Loaded preset: |cff33ff99" .. rest .. "|r")
            else
                ns:Print("|cffff8888" .. tostring(err) .. "|r")
            end
        end
        return
    end

    if cmd == "scan" then
        if not ns.Scanner then
            ns:Print("Scanner module not loaded.")
            return
        end
        local modeArg = rest:lower()
        local filter = { anyEnchant = true }
        local reqMode = nil
        if modeArg == "weapons" or modeArg == "weapon" then
            filter.classFilter = ns.Scanner.CLASS_WEAPON
            reqMode = ns.Scanner.MODE.LIVE
        elseif modeArg == "armor" then
            filter.classFilter = ns.Scanner.CLASS_ARMOR
            reqMode = ns.Scanner.MODE.LIVE
        elseif modeArg == "turbo" then
            reqMode = ns.Scanner.MODE.TURBO
        elseif modeArg == "live" then
            reqMode = ns.Scanner.MODE.LIVE
        end
        local ok, reason = ns.Scanner:Start(filter, reqMode)
        if ok then
            ns:Print("Scan started (" .. tostring(ns.Scanner.activeMode) .. ").")
        else
            ns:Print("|cffff8888Could not start scan:|r " .. tostring(reason))
        end
        return
    end

    if cmd == "pause" then
        if ns.Scanner and ns.Scanner:Pause() then
            ns:Print("Scan paused. Use |cffffd100/egf resume|r to continue.")
        else
            ns:Print("No active scan to pause.")
        end
        return
    end

    if cmd == "resume" then
        if ns.Scanner then
            local ok, reason = ns.Scanner:Resume()
            if ok then
                ns:Print("Scan resumed.")
            else
                ns:Print("|cffff8888" .. tostring(reason) .. "|r")
            end
        end
        return
    end

    if cmd == "stop" or cmd == "cancel" then
        if ns.Scanner and ns.Scanner:Cancel() then
            ns:Print("Scan cancelled.")
        else
            ns:Print("No scan in progress.")
        end
        return
    end

    if cmd == "results" then
        if not ns.Scanner then
            ns:Print("Scanner module not loaded.")
            return
        end
        local limit = tonumber(rest) or 15
        local list = ns.Scanner:FilterResults({ anyEnchant = true }, "buyout", true)
        ns:Print(string.format("Enchanted results found: %d (showing up to %d):", #list, limit))
        for i = 1, math.min(#list, limit) do
            local row = list[i]
            local priceText = row.hasBuyout and Compat.FormatMoney(row.buyoutAmount, true)
                or ("Bid " .. Compat.FormatMoney(row.bidAmount, true))
            ns:Print(string.format(
                "  %d. %s | |cff00ff00%s|r | %s",
                i,
                row.itemLink or row.itemName,
                row.enchantName or ("Enchant #" .. tostring(row.enchantId)),
                priceText
            ))
        end
        return
    end

    if cmd == "status" then
        local info = Compat.GetBuildInfoSummary()
        local stats = Database:GetCatalogStats()
        ns:Print(string.format(
            "Client %s (build %s, Interface %d, %s) | C_AuctionHouse=%s | C_TooltipInfo=%s",
            info.version, info.build, info.interface, info.locale,
            tostring(info.hasModernAH), tostring(info.hasTooltipInfo)
        ))
        ns:Print(string.format(
            "Catalog: %d total (%d built-in, %d custom learned, %d new this session, %d favorites, %d presets)",
            stats.totalUniqueCount, stats.builtinCount, stats.customLearnedCount,
            stats.sessionNewCount, stats.favoriteCount, stats.presetCount
        ))
        ns:Print(string.format(
            "Modules: Parser=%s | Scanner=%s (%s, mode=%s) | UI=%s (theme=%s)",
            tostring(ns.EnchantParser ~= nil),
            tostring(ns.Scanner ~= nil),
            ns.Scanner and tostring(ns.Scanner.state) or "N/A",
            tostring(Database:GetSetting("scanMode")),
            tostring(ns.UI ~= nil),
            tostring(Database:GetSetting("theme"))
        ))
        return
    end

    if cmd == "diag" or cmd == "diagnose" then
        if not ns.Scanner or type(ns.Scanner.DiagnoseReplicateBuffer) ~= "function" then
            ns:Print("Scanner diagnostics unavailable.")
            return
        end
        local limit = tonumber(rest) or 2000
        local d = ns.Scanner:DiagnoseReplicateBuffer(limit)
        ns:Print(string.format(
            "Replicate Diag: supported=%s | AHReady=%s | cooldown=%ds | bufferTotal=%d (sampled=%d)",
            tostring(d.supported), tostring(d.isSystemReady), d.cooldown or 0, d.total or 0, d.sampled or 0
        ))
        ns:Print(string.format(
            "  ValidItems=%d | Gear=%d | hasAllInfo=%d (gear=%d) | linksNonNil=%d (gear=%d) | enchanted=%d",
            d.validItemId or 0, d.gear or 0, d.hasAllInfo or 0, d.gearHasAllInfo or 0,
            d.linksNonNil or 0, d.gearLinksNonNil or 0, d.enchanted or 0
        ))
        if d.sampleEnchantedLink then
            ns:Print("  Sample enchanted link: " .. d.sampleEnchantedLink)
        elseif d.sampleGearLink then
            ns:Print("  Sample gear link (no enchant): " .. d.sampleGearLink)
        end
        return
    end

    if cmd == "debug" then
        local nextState = not Database:GetSetting("debug")
        Database:SetSetting("debug", nextState)
        ns:Print("Debug mode: " .. (nextState and "|cff00ff00ON|r" or "|cffff6666OFF|r"))
        return
    end

    if cmd == "test" then
        local rawArg = (rawInput or ""):match("^%s*%S+%s*(.-)%s*$") or ""
        if rawArg == "" then
            ns:Print("Usage: /egf test <Shift+Click an item or item:itemID:enchantID>")
            return
        end
        if not ns.EnchantParser then
            ns:Print("EnchantParser not loaded.")
            return
        end
        local parsed = ns.EnchantParser:ParseItemString(rawArg)
        if not parsed then
            ns:Print("Could not parse a valid itemString from: " .. Compat.CleanText(rawArg))
            return
        end
        if parsed.enchantId <= 0 then
            ns:Print(string.format("Item %d parsed: |cffff8888NOT enchanted|r (enchantId = 0).", parsed.itemId))
            return
        end
        local resolved = ns.EnchantParser:Resolve(rawArg, { forceTooltip = true })
        if not resolved then
            ns:Print(string.format("Item %d (enchantId=%d): unresolved.", parsed.itemId, parsed.enchantId))
            return
        end
        ns:Print(string.format(
            "Item %d | enchantId=|cffffd100%d|r | Enchantment: |cff00ff00%s|r | source=%s%s%s",
            parsed.itemId,
            resolved.enchantId,
            resolved.name,
            tostring(resolved.source),
            resolved.method and (" (" .. tostring(resolved.method) .. ")") or "",
            resolved.isNew and " |cff00ffff[NEW]|r" or ""
        ))
        if resolved.builtinName and resolved.builtinName ~= resolved.name then
            ns:Print("  Built-in catalog name: " .. resolved.builtinName)
        end
        return
    end

    if cmd == "testid" then
        local id = tonumber(rest)
        if not id or id <= 0 then
            ns:Print("Usage: /egf testid <enchantId> (e.g. /egf testid 7662)")
            return
        end
        local entry = Database:GetEnchantInfo(id)
        if not entry then
            ns:Print("EnchantId " .. tostring(math.floor(id)) .. " is not in the catalog yet (will be auto-learned from tooltip when seen).")
            return
        end
        ns:Print(string.format(
            "EnchantId %d: |cff00ff00%s|r (recipe=%s, builtIn=%s, learned=%s, seen=%dx%s)",
            entry.id, entry.name, tostring(entry.recipeName or "-"), tostring(entry.isBuiltin),
            tostring(entry.isLearned), entry.seenCount, entry.isNew and ", NEW" or ""
        ))
        return
    end

    if cmd == "catalog" then
        local stats = Database:GetCatalogStats()
        ns:Print(string.format(
            "Catalog: %d enchants (%d built-in Classic/Forever + %d custom learned; %d new this session).",
            stats.totalUniqueCount, stats.builtinCount, stats.customLearnedCount, stats.sessionNewCount
        ))
        local query = rest:lower()
        local all = Database:GetAllEnchants()
        local shown = 0
        local maxShow = 15
        for _, entry in ipairs(all) do
            local matches = (query == "")
                or entry.name:lower():find(query, 1, true)
                or (entry.builtinName and entry.builtinName:lower():find(query, 1, true))
                or (entry.recipeName and entry.recipeName:lower():find(query, 1, true))
                or tostring(entry.id) == query
            if matches then
                shown = shown + 1
                if shown <= maxShow then
                    local tags = {}
                    if entry.isFavorite then tags[#tags + 1] = "|cffffd100*|r" end
                    if entry.isNew then tags[#tags + 1] = "|cff00ffffNEW|r" end
                    if entry.isCustom then tags[#tags + 1] = "custom" end
                    local tagStr = #tags > 0 and (" [" .. table.concat(tags, ",") .. "]") or ""
                    ns:Print(string.format("  [%d] |cff00ff00%s|r%s", entry.id, entry.name, tagStr))
                end
            end
        end
        if shown > maxShow then
            ns:Print(string.format("  ... and %d more matches. Refine with /egf catalog <text>.", shown - maxShow))
        elseif shown == 0 then
            ns:Print("  No enchant found matching '" .. rest .. "'.")
        end
        return
    end

    if cmd == "reset" then
        if rest:lower() == "confirm" then
            Database:ResetLearnedCache()
            ns:Print("Learned custom enchant cache cleared.")
        else
            ns:Print("To confirm clearing learned custom enchants, run: |cffffd100/egf reset confirm|r")
        end
        return
    end

    if cmd == "resetui" then
        Database:ResetUI()
        if ns.UI and type(ns.UI.ResetPosition) == "function" then
            ns.UI:ResetPosition()
        end
        ns:Print("UI layout and popups reset.")
        return
    end

    ns:Print("Unknown command: '" .. cmd .. "'. Run |cffffd100/egf help|r.")
end

local function initBootstrap()
    if type(CreateFrame) ~= "function" then
        Database:Init()
        return
    end

    eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("ADDON_LOADED")
    eventFrame:RegisterEvent("PLAYER_LOGIN")
    eventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
    eventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
    eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")

    for event in pairs(eventHandlers) do
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end

    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "ADDON_LOADED" then
            local loadedName = ...
            if loadedName == ns.NAME then
                Database:Init()
                ns:Debug("Database initialized.")
            end
        elseif event == "PLAYER_LOGIN" then
            Database:EnsureInit()
            if ns.Scanner and type(ns.Scanner.AttachHooks) == "function" then
                ns.Scanner:AttachHooks()
            end
            if ns.UI and type(ns.UI.Init) == "function" then
                ns.UI:Init()
            end
            ns:Debug("Enchanted Gear Finder loaded (v" .. ns.VERSION .. ").")
        end
        dispatchEvent(event, ...)
    end)

    SLASH_ENCHANTEDGEARFINDER1 = "/egf"
    SLASH_ENCHANTEDGEARFINDER2 = "/enchantfinder"
    if SlashCmdList then
        SlashCmdList.ENCHANTEDGEARFINDER = handleSlashCommand
    end
end

ns.HandleSlashCommand = handleSlashCommand
initBootstrap()
