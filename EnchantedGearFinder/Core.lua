local addonName, ns = ...

local Compat = ns.Compat
local Database = ns.Database

ns.NAME = addonName or "EnchantedGearFinder"
ns.VERSION = "1.0.0"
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
            ns:Print("|cffff5555Erro no handler " .. tostring(event) .. "/" .. tostring(key) .. ":|r " .. tostring(err))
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
        ns:Print("Enchanted Gear Finder v" .. ns.VERSION .. " — Comandos disponíveis:")
        ns:Print("  |cffffd100/egf|r — Abre/alterna a aba Enchanted Gear Finder na Auction House")
        ns:Print("  |cffffd100/egf config [opção on|off]|r — Exibe/ajusta configurações (sound, matchsound, autolearn, debug)")
        ns:Print("  |cffffd100/egf preset [nome]|r — Lista ou carrega um preset salvo")
        ns:Print("  |cffffd100/egf scan [all|weapons|armor]|r — Inicia scan paginado na AH (com a AH aberta)")
        ns:Print("  |cffffd100/egf pause|r / |cffffd100/egf resume|r / |cffffd100/egf stop|r — Controla o scan em andamento")
        ns:Print("  |cffffd100/egf results [limite]|r — Lista os itens encantados encontrados no último scan")
        ns:Print("  |cffffd100/egf test <itemLink>|r — Testa detecção de enchantId + tooltip (use Shift+Click num item)")
        ns:Print("  |cffffd100/egf testid <enchantId>|r — Consulta um enchantId no catálogo")
        ns:Print("  |cffffd100/egf catalog [busca]|r — Lista estatísticas e encantamentos conhecidos/aprendidos")
        ns:Print("  |cffffd100/egf status|r — Mostra informações do cliente, APIs, scanner e módulos")
        ns:Print("  |cffffd100/egf debug|r — Liga/desliga logs de debug")
        ns:Print("  |cffffd100/egf reset confirm|r — Limpa o cache de encantamentos aprendidos")
        ns:Print("  |cffffd100/egf resetui|r — Reseta posição/preferências visuais da janela")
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
            debug = "debug",
            onlybuyout = "onlyBuyout",
        }

        if optKey == "" then
            ns:Print("Configurações atuais (use |cffffd100/egf config <opção> on|off|r):")
            ns:Print(string.format(
                "  sound (fim do scan): %s | matchsound (ao encontrar match): %s",
                Database:GetSetting("soundOnFinish") and "|cff00ff00ON|r" or "|cffff6666OFF|r",
                Database:GetSetting("soundOnTargetMatch") and "|cff00ff00ON|r" or "|cffff6666OFF|r"
            ))
            ns:Print(string.format(
                "  autolearn (encantamentos custom): %s | onlybuyout: %s | debug: %s",
                Database:GetSetting("autoLearnEnchants") and "|cff00ff00ON|r" or "|cffff6666OFF|r",
                Database:GetSetting("onlyBuyout") and "|cff00ff00ON|r" or "|cffff6666OFF|r",
                Database:GetSetting("debug") and "|cff00ff00ON|r" or "|cffff6666OFF|r"
            ))
            if ns.UI and Compat.IsAHOpen() then
                ns.UI:SelectTab()
            end
            return
        end

        local settingName = boolMap[optKey]
        if not settingName then
            ns:Print("Opção inválida '" .. optKey .. "'. Opções: sound, matchsound, autolearn, onlybuyout, debug.")
            return
        end

        local newVal
        if optVal == "on" or optVal == "true" or optVal == "1" or optVal == "sim" then
            newVal = true
        elseif optVal == "off" or optVal == "false" or optVal == "0" or optVal == "nao" or optVal == "não" then
            newVal = false
        else
            newVal = not Database:GetSetting(settingName)
        end

        Database:SetSetting(settingName, newVal)
        if settingName == "onlyBuyout" and ns.UI then
            ns.UI:SetOnlyBuyout(newVal)
        elseif ns.UI then
            ns.UI:RefreshFilterControls()
        end
        ns:Print("Configuração |cffffd100" .. optKey .. "|r definida para: " .. (newVal and "|cff00ff00ON|r" or "|cffff6666OFF|r"))
        return
    end

    if cmd == "preset" or cmd == "presets" then
        if rest == "" then
            local presets = Database:GetPresets()
            if #presets == 0 then
                ns:Print("Nenhum preset salvo. Use a aba Enchanted na AH e clique em 'Salvar' para criar um.")
                return
            end
            ns:Print(string.format("Presets salvos (%d) — carregue com |cffffd100/egf preset <nome>|r:", #presets))
            for _, p in ipairs(presets) do
                ns:Print("  - |cff33ff99" .. p.name .. "|r")
            end
            return
        end
        if ns.UI then
            local ok, err = ns.UI:LoadPreset(rest)
            if ok then
                ns:Print("Preset carregado: |cff33ff99" .. rest .. "|r")
            else
                ns:Print("|cffff8888" .. tostring(err) .. "|r")
            end
        end
        return
    end

    if cmd == "scan" then
        if not ns.Scanner then
            ns:Print("Scanner não carregado.")
            return
        end
        local mode = rest:lower()
        local filter = { anyEnchant = true }
        if mode == "weapons" or mode == "weapon" or mode == "armas" then
            filter.classFilter = ns.Scanner.CLASS_WEAPON
        elseif mode == "armor" or mode == "armaduras" then
            filter.classFilter = ns.Scanner.CLASS_ARMOR
        end
        local ok, reason = ns.Scanner:Start(filter)
        if ok then
            ns:Print("Scan iniciado (" .. (mode ~= "" and mode or "all equipment") .. ").")
        else
            ns:Print("|cffff8888Não foi possível iniciar o scan:|r " .. tostring(reason))
        end
        return
    end

    if cmd == "pause" then
        if ns.Scanner and ns.Scanner:Pause() then
            ns:Print("Scan pausado. Use |cffffd100/egf resume|r para continuar.")
        else
            ns:Print("Nenhum scan ativo para pausar.")
        end
        return
    end

    if cmd == "resume" then
        if ns.Scanner then
            local ok, reason = ns.Scanner:Resume()
            if ok then
                ns:Print("Scan retomado.")
            else
                ns:Print("|cffff8888" .. tostring(reason) .. "|r")
            end
        end
        return
    end

    if cmd == "stop" or cmd == "cancel" then
        if ns.Scanner and ns.Scanner:Cancel() then
            ns:Print("Scan cancelado.")
        else
            ns:Print("Nenhum scan em andamento.")
        end
        return
    end

    if cmd == "results" then
        if not ns.Scanner then
            ns:Print("Scanner não carregado.")
            return
        end
        local limit = tonumber(rest) or 15
        local list = ns.Scanner:FilterResults({ anyEnchant = true }, "buyout", true)
        ns:Print(string.format("Resultados encantados encontrados: %d (mostrando até %d):", #list, limit))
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
            "Cliente %s (build %s, Interface %d, %s) | C_AuctionHouse=%s | C_TooltipInfo=%s",
            info.version, info.build, info.interface, info.locale,
            tostring(info.hasModernAH), tostring(info.hasTooltipInfo)
        ))
        ns:Print(string.format(
            "Catálogo: %d total (%d base, %d custom aprendidos, %d novos na sessão, %d favoritos, %d presets)",
            stats.totalUniqueCount, stats.builtinCount, stats.customLearnedCount,
            stats.sessionNewCount, stats.favoriteCount, stats.presetCount
        ))
        ns:Print(string.format(
            "Módulos: Parser=%s | Scanner=%s (%s) | UI=%s",
            tostring(ns.EnchantParser ~= nil),
            tostring(ns.Scanner ~= nil),
            ns.Scanner and tostring(ns.Scanner.state) or "N/A",
            tostring(ns.UI ~= nil)
        ))
        return
    end

    if cmd == "debug" then
        local nextState = not Database:GetSetting("debug")
        Database:SetSetting("debug", nextState)
        ns:Print("Modo debug: " .. (nextState and "|cff00ff00ATIVADO|r" or "|cffff6666DESATIVADO|r"))
        return
    end

    if cmd == "test" then
        -- Preserve raw hyperlink (Compat.CleanText strips |Hitem:...|h), so extract directly from rawInput!
        local rawArg = (rawInput or ""):match("^%s*%S+%s*(.-)%s*$") or ""
        if rawArg == "" then
            ns:Print("Uso: /egf test <Shift+Click em um item ou item:itemID:enchantID>")
            return
        end
        if not ns.EnchantParser then
            ns:Print("EnchantParser não carregado.")
            return
        end
        local parsed = ns.EnchantParser:ParseItemString(rawArg)
        if not parsed then
            ns:Print("Não foi possível extrair um itemString válido de: " .. Compat.CleanText(rawArg))
            return
        end
        if parsed.enchantId <= 0 then
            ns:Print(string.format("Item %d analisado: |cffff8888SEM encantamento|r (enchantId = 0).", parsed.itemId))
            return
        end
        local resolved = ns.EnchantParser:Resolve(rawArg, { forceTooltip = true })
        if not resolved then
            ns:Print(string.format("Item %d (enchantId=%d): não resolvido.", parsed.itemId, parsed.enchantId))
            return
        end
        ns:Print(string.format(
            "Item %d | enchantId=|cffffd100%d|r | Encantamento: |cff00ff00%s|r | fonte=%s%s%s",
            parsed.itemId,
            resolved.enchantId,
            resolved.name,
            tostring(resolved.source),
            resolved.method and (" (" .. tostring(resolved.method) .. ")") or "",
            resolved.isNew and " |cff00ffff[NEW]|r" or ""
        ))
        if resolved.builtinName and resolved.builtinName ~= resolved.name then
            ns:Print("  Nome base interno: " .. resolved.builtinName)
        end
        return
    end

    if cmd == "testid" then
        local id = tonumber(rest)
        if not id or id <= 0 then
            ns:Print("Uso: /egf testid <numero_do_enchantId> (ex.: /egf testid 1900)")
            return
        end
        local entry = Database:GetEnchantInfo(id)
        if not entry then
            ns:Print("EnchantId " .. tostring(math.floor(id)) .. " não está no catálogo (será aprendido automaticamente via tooltip ao ser visto).")
            return
        end
        ns:Print(string.format(
            "EnchantId %d: |cff00ff00%s|r (base=%s, aprendido=%s, visto=%dx%s)",
            entry.id, entry.name, tostring(entry.isBuiltin), tostring(entry.isLearned),
            entry.seenCount, entry.isNew and ", NEW" or ""
        ))
        return
    end

    if cmd == "catalog" then
        local stats = Database:GetCatalogStats()
        ns:Print(string.format(
            "Catálogo: %d encantamentos (%d base + %d custom aprendidos; %d novos nesta sessão).",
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
            ns:Print(string.format("  ... e mais %d resultados. Refine com /egf catalog <texto>.", shown - maxShow))
        elseif shown == 0 then
            ns:Print("  Nenhum encantamento encontrado para '" .. rest .. "'.")
        end
        return
    end

    if cmd == "reset" then
        if rest:lower() == "confirm" then
            Database:ResetLearnedCache()
            ns:Print("Cache de encantamentos aprendidos limpo com sucesso.")
        else
            ns:Print("Para confirmar limpeza do cache de encantamentos aprendidos, digite: |cffffd100/egf reset confirm|r")
        end
        return
    end

    if cmd == "resetui" then
        Database:ResetUI()
        if ns.UI and type(ns.UI.ResetPosition) == "function" then
            ns.UI:ResetPosition()
        end
        ns:Print("Posição/estado da interface resetados.")
        return
    end

    ns:Print("Comando desconhecido: '" .. cmd .. "'. Use |cffffd100/egf help|r.")
end

local function initBootstrap()
    if type(CreateFrame) ~= "function" then
        -- Offline unit test environment without WoW frame API.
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
                ns:Debug("Database inicializado.")
            end
        elseif event == "PLAYER_LOGIN" then
            Database:EnsureInit()
            if ns.Scanner and type(ns.Scanner.AttachHooks) == "function" then
                ns.Scanner:AttachHooks()
            end
            if ns.UI and type(ns.UI.Init) == "function" then
                ns.UI:Init()
            end
            ns:Debug("Enchanted Gear Finder carregado (v" .. ns.VERSION .. ").")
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
