local ADDON_NAME, addon = ...

addon.ADDON_NAME = ADDON_NAME
addon.TITLE = "PlayTimeStats"
addon.ICON_PATH = "Interface\\AddOns\\PlayTimeStats\\Media\\Icon"
addon.NOTCHED_BORDER_PATH = "Interface\\AddOns\\PlayTimeStats\\Media\\NotchedBorder"
addon.DONUT_BEZEL_PATH = "Interface\\AddOns\\PlayTimeStats\\Media\\DonutBezel"
addon.BAR_TEXTURE_PATH = "Interface\\TargetingFrame\\UI-StatusBar"
addon.SCHEMA_VERSION = 1
addon.MAX_DAILY_DAYS = 14

-- Classic Azeroth / Damage-Meter inspired palette (rich emerald Active + sculpted metallic-bronze borders)
addon.COLORS = {
    gold = { 1.0, 0.82, 0.0 },
    bronze = { 0.85, 0.65, 0.35 },
    bronzeDim = { 0.62, 0.48, 0.28 },
    borderTint = { 0.86, 0.82, 0.76 },
    borderTintHover = { 1.0, 0.98, 0.92 },
    bezelTint = { 0.90, 0.87, 0.82 },
    bezelTintHover = { 1.0, 0.98, 0.92 },
    text = { 0.94, 0.91, 0.85 },
    muted = { 0.58, 0.55, 0.50 },
    active = { 0.18, 0.62, 0.36 },
    idle = { 0.36, 0.42, 0.50 },
    untracked = { 0.32, 0.26, 0.21 },
    combat = { 0.84, 0.36, 0.16 },
    raid = { 0.78, 0.25, 0.24 },
    dungeon = { 0.24, 0.50, 0.78 },
    grouped = { 0.60, 0.36, 0.74 },
    solo = { 0.30, 0.62, 0.40 },
    rested = { 0.42, 0.44, 0.78 },
    travel = { 0.84, 0.60, 0.20 },
    crafting = { 0.20, 0.64, 0.58 },
    auction = { 0.86, 0.72, 0.22 },
    dead = { 0.50, 0.46, 0.54 },
}

addon.ACTIVITY_KEYS = {
    "combat",
    "raid",
    "dungeon",
    "grouped",
    "solo",
    "rested",
    "travel",
    "crafting",
    "auction",
    "dead",
}

addon.CATEGORY_META = {
    active = {
        label = "Active",
        color = addon.COLORS.active,
        desc = "Engaged play (moving, combat, casting, crafting, or interacting).",
    },
    idle = {
        label = "Idle",
        color = addon.COLORS.idle,
        desc = "AFK flag or stationary beyond the soft-idle threshold.",
    },
    untracked = {
        label = "Untracked",
        color = addon.COLORS.untracked,
        desc = "Official /played time logged before PlayTimeStats tracking.",
    },
    combat = {
        label = "Combat",
        color = addon.COLORS.combat,
        desc = "Time spent actively in combat.",
    },
    raid = {
        label = "Raid",
        color = addon.COLORS.raid,
        desc = "Time spent inside raid instances.",
    },
    dungeon = {
        label = "Dungeon",
        color = addon.COLORS.dungeon,
        desc = "Time spent inside 5-player dungeons.",
    },
    grouped = {
        label = "Grouped",
        color = addon.COLORS.grouped,
        desc = "Time spent inside a party or raid group.",
    },
    solo = {
        label = "Solo",
        color = addon.COLORS.solo,
        desc = "Time spent outside of any party or raid group.",
    },
    rested = {
        label = "City / Rested",
        color = addon.COLORS.rested,
        desc = "Time spent in major cities, inns, or rested sanctuaries.",
    },
    travel = {
        label = "Travel",
        color = addon.COLORS.travel,
        desc = "Flight paths, mounted riding, or sustained open-world running.",
    },
    crafting = {
        label = "Crafting",
        color = addon.COLORS.crafting,
        desc = "Profession window open or active crafting casts.",
    },
    auction = {
        label = "Auctioning",
        color = addon.COLORS.auction,
        desc = "Time spent browsing or posting at the Auction House.",
    },
    dead = {
        label = "Dead / Corpse",
        color = addon.COLORS.dead,
        desc = "Time spent dead or running back as a ghost.",
    },
}

addon.IDLE_PRESETS = {
    { label = "60s", value = 60 },
    { label = "2m", value = 120 },
    { label = "3m", value = 180 },
    { label = "5m", value = 300 },
    { label = "AFK Only", value = 0 },
}

-- ============================================================================
-- Kit 1: Secret-Value & Safe-Type Guards (WoW Forever 16001)
-- ============================================================================

function addon.CanAccessTable(val)
    if type(val) ~= "table" then
        return false
    end
    if type(canaccesstable) == "function" then
        local ok, accessible = pcall(canaccesstable, val)
        if not ok or not accessible then
            return false
        end
    end
    if type(issecrettable) == "function" then
        local ok, secretTbl = pcall(issecrettable, val)
        if not ok or secretTbl then
            return false
        end
    end
    return true
end

function addon.IsSecretValue(val)
    if val == nil then
        return false
    end
    if type(issecretvalue) == "function" then
        local ok, isSecret = pcall(issecretvalue, val)
        if not ok or isSecret then
            return true
        end
    end
    local valType = type(val)
    if valType == "table" then
        return not addon.CanAccessTable(val)
    end
    local okNil = pcall(function()
        return val == nil
    end)
    if not okNil then
        return true
    end
    if valType == "string" then
        local okStr = pcall(function()
            return string.sub(val, 1, 0) == ""
        end)
        return not okStr
    elseif valType == "number" then
        local okNum = pcall(function()
            return (val + 0) == val
        end)
        return not okNum
    elseif valType == "boolean" then
        local okBool = pcall(function()
            if val then
                return true
            end
            return false
        end)
        return not okBool
    end
    return false
end

function addon.SafeString(val, fallback)
    if type(val) ~= "string" or addon.IsSecretValue(val) then
        return fallback
    end
    return val
end

function addon.SafeNumber(val, fallback)
    if type(val) ~= "number" or addon.IsSecretValue(val) then
        return fallback
    end
    return val
end

function addon.SafeBool(val, fallback)
    if type(val) ~= "boolean" or addon.IsSecretValue(val) then
        return fallback
    end
    return val
end

function addon.SafeCall(func, ...)
    if type(func) ~= "function" then
        return nil
    end
    if addon.settings and addon.settings.debugMode then
        return func(...)
    end
    local ok, result = pcall(func, ...)
    if not ok or addon.IsSecretValue(result) then
        return nil
    end
    return result
end

function addon.GetAddonVersion()
    local ver
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        ver = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
    elseif GetAddOnMetadata then
        ver = GetAddOnMetadata(ADDON_NAME, "Version")
    end
    ver = addon.SafeString(ver, "0.1.0")
    if not ver or ver == "" or string.find(ver, "@", 1, true) then
        return "0.1.0"
    end
    return ver
end

-- ============================================================================
-- Formatting & Visual Helpers
-- ============================================================================

function addon.Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cffd9a659PlayTimeStats:|r " .. tostring(msg))
    end
end

function addon.FormatDuration(seconds)
    local s = math.floor(math.max(0, tonumber(seconds) or 0))
    if s < 60 then
        return string.format("%ds", s)
    end
    local days = math.floor(s / 86400)
    local hours = math.floor((s % 86400) / 3600)
    local mins = math.floor((s % 3600) / 60)
    if days > 0 then
        return string.format("%dd %dh %dm", days, hours, mins)
    elseif hours > 0 then
        return string.format("%dh %dm", hours, mins)
    end
    return string.format("%dm", mins)
end

function addon.FormatHoursCompact(seconds)
    local s = math.max(0, tonumber(seconds) or 0)
    if s == 0 then
        return "0m"
    end
    if s < 60 then
        return string.format("%ds", math.floor(s))
    end
    if s < 3600 then
        return string.format("%dm", math.floor(s / 60))
    end
    local hours = s / 3600
    if hours >= 100 then
        return string.format("%.0fh", hours)
    end
    return string.format("%.1fh", hours)
end

function addon.FormatPercent(part, whole)
    local p = tonumber(part) or 0
    local w = tonumber(whole) or 0
    if w <= 0 or p <= 0 then
        return "0%"
    end
    local pct = (p / w) * 100
    if pct < 0.5 then
        return "<1%"
    end
    return string.format("%d%%", math.floor(pct + 0.5))
end

function addon.FormatLastSeen(epoch)
    local ts = tonumber(epoch) or 0
    if ts <= 0 then
        return "Never"
    end
    local diff = math.max(0, time() - ts)
    if diff < 90 then
        return "Online"
    elseif diff < 3600 then
        return string.format("%dm ago", math.floor(diff / 60))
    elseif diff < 86400 then
        return string.format("%dh ago", math.floor(diff / 3600))
    end
    local days = math.floor(diff / 86400)
    if days == 1 then
        return "1 day ago"
    end
    return string.format("%d days ago", days)
end

function addon.GetDateKey(epoch)
    return date("%Y-%m-%d", epoch or time())
end

function addon.GetWeekdayShort(epoch)
    return date("%a", epoch or time())
end

function addon.GetClassColor(classFile)
    if classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
        local c = RAID_CLASS_COLORS[classFile]
        return c.r, c.g, c.b
    end
    local b = addon.COLORS.bronze
    return b[1], b[2], b[3]
end
