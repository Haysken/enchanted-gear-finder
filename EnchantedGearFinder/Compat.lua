local addonName, ns = ...

local Compat = {}
ns.Compat = Compat

local type = type
local pcall = pcall
local tostring = tostring
local tonumber = tonumber
local unpack = unpack or table.unpack
local math_floor = math.floor
local math_huge = math.huge
local string_format = string.format

local scanTooltip = nil
local SCAN_TOOLTIP_NAME = "EnchantedGearFinderScanTooltip"

function Compat.IsReadable(value)
    if issecretvalue and issecretvalue(value) then
        return false
    end
    return true
end

function Compat.SafeNumber(value)
    if not Compat.IsReadable(value) or type(value) ~= "number" then
        return nil
    end
    if value ~= value or value == math_huge or value == -math_huge then
        return nil
    end
    return value
end

function Compat.SafeString(value)
    if not Compat.IsReadable(value) or type(value) ~= "string" then
        return nil
    end
    return value
end

function Compat.SafeTable(value)
    if not Compat.IsReadable(value) or type(value) ~= "table" then
        return nil
    end
    return value
end

function Compat.SafeBoolean(value)
    if not Compat.IsReadable(value) or type(value) ~= "boolean" then
        return nil
    end
    return value
end

function Compat.SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12, r13, r14, r15, r16, r17, r18, r19, r20 = pcall(fn, ...)
    if ok then
        return r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12, r13, r14, r15, r16, r17, r18, r19, r20
    end
    return nil
end

function Compat.CleanText(value)
    local text = Compat.SafeString(value)
    if not text then
        return ""
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("|T.-|t", "")
    text = text:gsub("|A.-|a", "")
    text = text:gsub("|H.-|h(.-)|h", "%1")
    text = text:gsub("%s+", " ")
    text = text:gsub("^%s+", "")
    text = text:gsub("%s+$", "")
    return text
end

function Compat.EscapePattern(str)
    local text = Compat.SafeString(str) or ""
    return (text:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

function Compat.InCombat()
    return InCombatLockdown and InCombatLockdown() == true or false
end

function Compat.Now()
    return time and time() or 0
end

function Compat.GetTime()
    return GetTime and GetTime() or 0
end

function Compat.GetLocale()
    return (GetLocale and Compat.SafeString(GetLocale())) or "enUS"
end

function Compat.GetBuildInfoSummary()
    local version, build, buildDate, interfaceVersion = Compat.SafeCall(GetBuildInfo)
    return {
        version = Compat.SafeString(version) or "unknown",
        build = Compat.SafeString(build) or "unknown",
        buildDate = Compat.SafeString(buildDate) or "unknown",
        interface = Compat.SafeNumber(interfaceVersion) or 0,
        locale = Compat.GetLocale(),
        hasModernAH = C_AuctionHouse ~= nil and type(C_AuctionHouse.SendBrowseQuery) == "function",
        hasTooltipInfo = C_TooltipInfo ~= nil and type(C_TooltipInfo.GetHyperlink) == "function",
    }
end

function Compat.GetItemInfo(item)
    if C_Item and type(C_Item.GetItemInfo) == "function" then
        return Compat.SafeCall(C_Item.GetItemInfo, item)
    end
    if type(GetItemInfo) == "function" then
        return Compat.SafeCall(GetItemInfo, item)
    end
    return nil
end

function Compat.GetItemInfoInstant(item)
    if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        return Compat.SafeCall(C_Item.GetItemInfoInstant, item)
    end
    if type(GetItemInfoInstant) == "function" then
        return Compat.SafeCall(GetItemInfoInstant, item)
    end
    return nil
end

function Compat.RequestLoadItemDataByID(itemID)
    local id = Compat.SafeNumber(tonumber(itemID))
    if not id or id <= 0 then
        return false
    end
    if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        Compat.SafeCall(C_Item.RequestLoadItemDataByID, id)
        return true
    end
    return false
end

function Compat.GetItemSubClassInfo(classID, subClassID)
    if C_Item and type(C_Item.GetItemSubClassInfo) == "function" then
        return Compat.SafeString(Compat.SafeCall(C_Item.GetItemSubClassInfo, classID, subClassID))
    end
    if type(GetItemSubClassInfo) == "function" then
        return Compat.SafeString(Compat.SafeCall(GetItemSubClassInfo, classID, subClassID))
    end
    return nil
end

function Compat.GetTooltipHyperlinkData(itemLink)
    local link = Compat.SafeString(itemLink)
    if not link or link == "" then
        return nil
    end
    if not (C_TooltipInfo and type(C_TooltipInfo.GetHyperlink) == "function") then
        return nil
    end
    local data = Compat.SafeCall(C_TooltipInfo.GetHyperlink, link)
    return Compat.SafeTable(data)
end

function Compat.GetScanTooltip()
    if scanTooltip then
        return scanTooltip
    end
    if type(CreateFrame) ~= "function" then
        return nil
    end
    scanTooltip = CreateFrame("GameTooltip", SCAN_TOOLTIP_NAME, nil, "GameTooltipTemplate")
    if scanTooltip and WorldFrame then
        scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    return scanTooltip
end

function Compat.ScanHiddenTooltipLines(itemLink)
    local link = Compat.SafeString(itemLink)
    if not link or link == "" then
        return nil
    end
    local tip = Compat.GetScanTooltip()
    if not tip or type(tip.ClearLines) ~= "function" or type(tip.SetHyperlink) ~= "function" then
        return nil
    end

    if WorldFrame then
        tip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    tip:ClearLines()

    local ok = pcall(tip.SetHyperlink, tip, link)
    if not ok then
        tip:ClearLines()
        return nil
    end

    local numLines = Compat.SafeNumber(Compat.SafeCall(tip.NumLines, tip)) or 0
    if numLines <= 0 then
        tip:ClearLines()
        return {}
    end

    local lines = {}
    for index = 1, numLines do
        local fontString = _G[SCAN_TOOLTIP_NAME .. "TextLeft" .. index]
        if fontString then
            local rawText = Compat.SafeString(Compat.SafeCall(fontString.GetText, fontString))
            if rawText and rawText ~= "" then
                local r, g, b = Compat.SafeCall(fontString.GetTextColor, fontString)
                lines[#lines + 1] = {
                    text = rawText,
                    r = Compat.SafeNumber(r) or 1,
                    g = Compat.SafeNumber(g) or 1,
                    b = Compat.SafeNumber(b) or 1,
                }
            end
        end
    end

    tip:ClearLines()
    return lines
end

function Compat.FormatMoney(copper, colored)
    local amount = Compat.SafeNumber(copper)
    if not amount or amount <= 0 then
        return "--"
    end
    amount = math_floor(amount + 0.5)
    local gold = math_floor(amount / 10000)
    local silver = math_floor(amount / 100) % 100
    local remCopper = amount % 100

    if colored then
        local parts = {}
        if gold > 0 then
            parts[#parts + 1] = string_format("|cffffd700%dg|r", gold)
        end
        if gold > 0 or silver > 0 then
            parts[#parts + 1] = string_format("|cffc7c7cf%ds|r", silver)
        end
        parts[#parts + 1] = string_format("|cffeda55f%dc|r", remCopper)
        return table.concat(parts, " ")
    end

    if gold > 0 then
        return string_format("%dg %ds %dc", gold, silver, remCopper)
    elseif silver > 0 then
        return string_format("%ds %dc", silver, remCopper)
    end
    return string_format("%dc", remCopper)
end

function Compat.CopyShallow(source)
    local result = {}
    if type(source) ~= "table" then
        return result
    end
    for k, v in pairs(source) do
        result[k] = v
    end
    return result
end

function Compat.IsAHOpen()
    local frame = AuctionHouseFrame or AuctionFrame
    if not frame or type(frame.IsShown) ~= "function" then
        return false
    end
    return Compat.SafeCall(frame.IsShown, frame) == true
end

function Compat.After(delay, callback)
    if type(callback) ~= "function" then
        return
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(delay or 0, callback)
    end
end

function Compat.PlayAlertSound(kind)
    if type(PlaySound) ~= "function" then
        return
    end
    local soundId
    if SOUNDKIT then
        if kind == "match" then
            soundId = SOUNDKIT.AUCTION_WINDOW_OPEN or SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.READY_CHECK
        else
            soundId = SOUNDKIT.READY_CHECK or SOUNDKIT.IG_QUEST_LIST_COMPLETE
        end
    end
    if soundId then
        pcall(PlaySound, soundId, "Master")
    end
end

ns._addonName = addonName
