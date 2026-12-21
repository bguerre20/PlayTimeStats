local _, addon = ...

local DEFAULT_SETTINGS = {
    enabled = true,
    showMinimap = true,
    minimapAngle = 220,
    autoRequestPlayed = true,
    includeUntrackedInCharts = false,
    idleThresholdSec = 120,
    sortBy = "totalPlayed",
    sortAsc = false,
    debugMode = false,
}

local function CopyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = {}
            end
            CopyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

local function NormalizeTracked(tbl)
    if type(tbl) ~= "table" then
        tbl = {}
    end
    tbl.active = tonumber(tbl.active) or 0
    tbl.idle = tonumber(tbl.idle) or 0
    tbl.travel = tonumber(tbl.travel) or 0
    tbl.crafting = tonumber(tbl.crafting) or 0
    tbl.dungeon = tonumber(tbl.dungeon) or 0
    tbl.raid = tonumber(tbl.raid) or 0
    return tbl
end

local function NormalizeCharacter(rec, fallbackName, fallbackRealm)
    if type(rec) ~= "table" then
        rec = {}
    end
    rec.name = addon.SafeString(rec.name, fallbackName or "Unknown")
    rec.realm = addon.SafeString(rec.realm, fallbackRealm or "Unknown")
    rec.classFile = addon.SafeString(rec.classFile, "WARRIOR")
    rec.className = addon.SafeString(rec.className, "Warrior")
    rec.level = tonumber(rec.level) or 1
    rec.totalPlayed = tonumber(rec.totalPlayed) or 0
    rec.levelPlayed = tonumber(rec.levelPlayed) or 0
    rec.lastPlayedSync = tonumber(rec.lastPlayedSync) or 0
    rec.lastSeen = tonumber(rec.lastSeen) or 0
    rec.tracked = NormalizeTracked(rec.tracked)
    if type(rec.daily) ~= "table" then
        rec.daily = {}
    end
    return rec
end

local function PruneDailyHistory(dailyTable)
    if type(dailyTable) ~= "table" then
        return
    end
    local keys = {}
    for k in pairs(dailyTable) do
        if type(k) == "string" then
            table.insert(keys, k)
        end
    end
    if #keys <= addon.MAX_DAILY_DAYS then
        return
    end
    table.sort(keys)
    local removeCount = #keys - addon.MAX_DAILY_DAYS
    for i = 1, removeCount do
        dailyTable[keys[i]] = nil
    end
end

function addon.GetCurrentCharKey()
    local name = addon.SafeString(UnitName("player"), nil)
    if not name or name == "" then
        return nil
    end
    local realm
    if GetNormalizedRealmName then
        realm = addon.SafeString(GetNormalizedRealmName(), nil)
    end
    if not realm or realm == "" then
        realm = addon.SafeString(GetRealmName(), "Unknown")
    end
    return name .. "-" .. realm, name, realm
end

function addon.InitDatabase()
    if type(PlayTimeStatsDB) ~= "table" then
        PlayTimeStatsDB = {}
    end
    local db = PlayTimeStatsDB

    if type(db.schemaVersion) ~= "number" then
        db.schemaVersion = addon.SCHEMA_VERSION
    end
    if type(db.settings) ~= "table" then
        db.settings = {}
    end
    CopyDefaults(db.settings, DEFAULT_SETTINGS)

    if type(db.characters) ~= "table" then
        db.characters = {}
    end
    for key, rec in pairs(db.characters) do
        local namePart, realmPart = string.match(key, "^(.-)%-(.+)$")
        db.characters[key] = NormalizeCharacter(rec, namePart, realmPart)
    end

    db.schemaVersion = addon.SCHEMA_VERSION
    addon.db = db
    addon.settings = db.settings
end

function addon.GetOrCreateCharacter(charKey, name, realm)
    if not addon.db or not charKey then
        return nil
    end
    local rec = addon.db.characters[charKey]
    if not rec then
        rec = NormalizeCharacter({}, name, realm)
        addon.db.characters[charKey] = rec
    end
    return rec
end

function addon.UpdateCurrentCharacterMeta()
    local charKey, name, realm = addon.GetCurrentCharKey()
    if not charKey then
        return nil
    end
    local rec = addon.GetOrCreateCharacter(charKey, name, realm)
    if not rec then
        return nil
    end
    local localizedClass, classFile = UnitClass("player")
    local level = addon.SafeNumber(UnitLevel("player"), rec.level)
    rec.name = name
    rec.realm = realm
    rec.classFile = addon.SafeString(classFile, rec.classFile)
    rec.className = addon.SafeString(localizedClass, rec.className)
    if level and level > 0 then
        rec.level = level
    end
    rec.lastSeen = time()
    addon.currentCharKey = charKey
    return rec
end

function addon.RecordPlayedSync(totalPlayed, levelPlayed)
    local rec = addon.UpdateCurrentCharacterMeta()
    if not rec then
        return
    end
    local total = addon.SafeNumber(totalPlayed, nil)
    local levelTime = addon.SafeNumber(levelPlayed, nil)
    if total and total >= 0 then
        rec.totalPlayed = total
    end
    if levelTime and levelTime >= 0 then
        rec.levelPlayed = levelTime
    end
    local now = time()
    rec.lastPlayedSync = now
    rec.lastSeen = now
end

function addon.AddActivityTick(dt, isActive, flags)
    local seconds = tonumber(dt) or 0
    if seconds <= 0 or not addon.db then
        return
    end
    local charKey = addon.currentCharKey or addon.GetCurrentCharKey()
    if not charKey then
        return
    end
    local rec = addon.db.characters[charKey]
    if not rec then
        rec = addon.UpdateCurrentCharacterMeta()
    end
    if not rec then
        return
    end

    local t = rec.tracked
    if isActive then
        t.active = t.active + seconds
    else
        t.idle = t.idle + seconds
    end

    if flags then
        if flags.raid then
            t.raid = t.raid + seconds
        end
        if flags.dungeon then
            t.dungeon = t.dungeon + seconds
        end
        if flags.travel then
            t.travel = t.travel + seconds
        end
        if flags.crafting then
            t.crafting = t.crafting + seconds
        end
    end

    local today = addon.GetDateKey()
    local dayBucket = rec.daily[today]
    if type(dayBucket) ~= "table" then
        dayBucket = { active = 0, idle = 0 }
        rec.daily[today] = dayBucket
        PruneDailyHistory(rec.daily)
    end
    if isActive then
        dayBucket.active = (dayBucket.active or 0) + seconds
    else
        dayBucket.idle = (dayBucket.idle or 0) + seconds
    end

    rec.lastSeen = time()
end

function addon.FlushLogoutPlayedEstimate()
    if not addon.db or not addon.currentCharKey then
        return
    end
    local rec = addon.db.characters[addon.currentCharKey]
    if not rec then
        return
    end
    local now = time()
    if rec.lastPlayedSync and rec.lastPlayedSync > 0 and now > rec.lastPlayedSync then
        local delta = now - rec.lastPlayedSync
        rec.totalPlayed = rec.totalPlayed + delta
        rec.levelPlayed = rec.levelPlayed + delta
        rec.lastPlayedSync = now
    end
    rec.lastSeen = now
end

function addon.RemoveCharacter(charKey)
    if not addon.db or not charKey then
        return false
    end
    if charKey == addon.currentCharKey then
        return false
    end
    if addon.db.characters[charKey] then
        addon.db.characters[charKey] = nil
        return true
    end
    return false
end

function addon.ResetCurrentCharacter()
    if not addon.db or not addon.currentCharKey then
        return
    end
    local rec = addon.db.characters[addon.currentCharKey]
    if not rec then
        return
    end
    rec.tracked = NormalizeTracked({})
    rec.daily = {}
end

function addon.ResetAllData()
    if not addon.db then
        return
    end
    wipe(addon.db.characters)
    addon.UpdateCurrentCharacterMeta()
end

-- ============================================================================
-- Read / Projection Helpers (Live DB or /pts test Showcase)
-- ============================================================================

function addon.GetActiveCharactersMap()
    if addon.isTestPreviewActive and addon.GetTestFixtures then
        return addon.GetTestFixtures(), true
    end
    if addon.db and addon.db.characters then
        return addon.db.characters, false
    end
    return {}, false
end

function addon.GetTrackedTotal(rec)
    if not rec or not rec.tracked then
        return 0
    end
    return (rec.tracked.active or 0) + (rec.tracked.idle or 0)
end

function addon.GetEffectivePlayed(rec, charKey, isPreview)
    if not rec then
        return 0, 0
    end
    local total = rec.totalPlayed or 0
    local levelTime = rec.levelPlayed or 0
    local trackedTotal = addon.GetTrackedTotal(rec)
    if not isPreview and charKey and charKey == addon.currentCharKey then
        local now = time()
        if rec.lastPlayedSync and rec.lastPlayedSync > 0 and now > rec.lastPlayedSync then
            local delta = now - rec.lastPlayedSync
            total = total + delta
            levelTime = levelTime + delta
        end
    end
    if total < trackedTotal then
        total = trackedTotal
    end
    return total, levelTime
end

function addon.GetCharacterMetrics(rec, charKey, isPreview)
    local totalPlayed, levelPlayed = addon.GetEffectivePlayed(rec, charKey, isPreview)
    local tracked = rec.tracked or {}
    local active = tracked.active or 0
    local idle = tracked.idle or 0
    local trackedTotal = active + idle
    local untracked = math.max(0, totalPlayed - trackedTotal)
    local activePct = (trackedTotal > 0) and ((active / trackedTotal) * 100) or 0
    return {
        key = charKey,
        rec = rec,
        name = rec.name or "Unknown",
        realm = rec.realm or "",
        classFile = rec.classFile or "WARRIOR",
        className = rec.className or "Warrior",
        level = rec.level or 1,
        totalPlayed = totalPlayed,
        levelPlayed = levelPlayed,
        trackedTotal = trackedTotal,
        untracked = untracked,
        active = active,
        idle = idle,
        activePct = activePct,
        raid = tracked.raid or 0,
        dungeon = tracked.dungeon or 0,
        travel = tracked.travel or 0,
        crafting = tracked.crafting or 0,
        lastSeen = rec.lastSeen or 0,
        isCurrent = (not isPreview) and (charKey == addon.currentCharKey),
    }
end

function addon.GetAccountSummary()
    local charMap, isPreview = addon.GetActiveCharactersMap()
    local list = {}
    local summary = {
        isPreview = isPreview,
        charCount = 0,
        totalPlayed = 0,
        trackedTotal = 0,
        untracked = 0,
        active = 0,
        idle = 0,
        raid = 0,
        dungeon = 0,
        travel = 0,
        crafting = 0,
        maxCharPlayed = 0,
        characters = list,
    }

    for charKey, rec in pairs(charMap) do
        local m = addon.GetCharacterMetrics(rec, charKey, isPreview)
        summary.charCount = summary.charCount + 1
        summary.totalPlayed = summary.totalPlayed + m.totalPlayed
        summary.trackedTotal = summary.trackedTotal + m.trackedTotal
        summary.untracked = summary.untracked + m.untracked
        summary.active = summary.active + m.active
        summary.idle = summary.idle + m.idle
        summary.raid = summary.raid + m.raid
        summary.dungeon = summary.dungeon + m.dungeon
        summary.travel = summary.travel + m.travel
        summary.crafting = summary.crafting + m.crafting
        if m.totalPlayed > summary.maxCharPlayed then
            summary.maxCharPlayed = m.totalPlayed
        end
        table.insert(list, m)
    end

    local sortBy = (addon.settings and addon.settings.sortBy) or "totalPlayed"
    local sortAsc = (addon.settings and addon.settings.sortAsc) == true

    table.sort(list, function(a, b)
        local va, vb
        if sortBy == "name" then
            va = string.lower(a.name)
            vb = string.lower(b.name)
        elseif sortBy == "level" then
            va = a.level
            vb = b.level
        elseif sortBy == "activePct" then
            va = a.activePct
            vb = b.activePct
        else
            va = a.totalPlayed
            vb = b.totalPlayed
        end
        if va == vb then
            return string.lower(a.name) < string.lower(b.name)
        end
        if sortAsc then
            return va < vb
        end
        return va > vb
    end)

    return summary
end

function addon.GetLast7Days(rec)
    local days = {}
    local now = time()
    local daily = (rec and rec.daily) or {}
    local total7 = 0
    for offset = 6, 0, -1 do
        local ts = now - (offset * 86400)
        local key = addon.GetDateKey(ts)
        local bucket = daily[key]
        local active = (bucket and bucket.active) or 0
        local idle = (bucket and bucket.idle) or 0
        local total = active + idle
        total7 = total7 + total
        table.insert(days, {
            dateKey = key,
            weekday = addon.GetWeekdayShort(ts),
            active = active,
            idle = idle,
            total = total,
        })
    end
    return days, total7
end
