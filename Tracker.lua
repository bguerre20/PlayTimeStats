local _, addon = ...

local trackerFrame = CreateFrame("Frame")
local ticker
local isRestrictedPvP = false
local isTradeSkillOpen = false
local isAuctionOpen = false
local craftGraceUntil = 0
local lastActivityTime = 0
local moveRunSeconds = 0
local sessionSeconds = 0
local hasAutoRequestedPlayed = false

local function GetSafeInstanceState()
    if type(IsInInstance) ~= "function" then
        return false, "none"
    end
    local ok, inInstance, instanceType = pcall(IsInInstance)
    if not ok then
        return false, "none"
    end
    local safeIn = addon.SafeBool(inInstance, false)
    local safeType = addon.SafeString(instanceType, "none")
    if safeIn and (not safeType or safeType == "none") and type(GetInstanceInfo) == "function" then
        local okInfo, _, infoType = pcall(GetInstanceInfo)
        if okInfo then
            safeType = addon.SafeString(infoType, "none")
        end
    end
    return safeIn, safeType
end

local function RefreshInstanceRestrictions()
    local inInstance, instanceType = GetSafeInstanceState()
    isRestrictedPvP = inInstance and (instanceType == "pvp" or instanceType == "arena")
    return inInstance, instanceType
end

local function TouchActivity()
    lastActivityTime = GetTime()
end

function addon.IsRestrictedPvP()
    return isRestrictedPvP
end

function addon.GetSessionSeconds()
    return sessionSeconds
end

function addon.RequestPlayedNow(isManual)
    if isRestrictedPvP then
        if isManual then
            addon.Print("Playtime sync is paused inside battlegrounds and arenas.")
        end
        return false
    end
    if type(RequestTimePlayed) == "function" then
        addon.SafeCall(RequestTimePlayed)
        return true
    end
    return false
end

local function IsAuctionHouseVisible()
    if AuctionHouseFrame and AuctionHouseFrame.IsShown then
        if addon.SafeBool(addon.SafeCall(AuctionHouseFrame.IsShown, AuctionHouseFrame), false) then
            return true
        end
    end
    if AuctionFrame and AuctionFrame.IsShown then
        if addon.SafeBool(addon.SafeCall(AuctionFrame.IsShown, AuctionFrame), false) then
            return true
        end
    end
    return isAuctionOpen
end

local function OnSecondTick()
    if not addon.settings or addon.settings.enabled == false then
        return
    end
    local inInstance, instanceType = RefreshInstanceRestrictions()
    if isRestrictedPvP then
        return
    end

    local now = GetTime()
    local speed = addon.SafeNumber(addon.SafeCall(GetUnitSpeed, "player"), 0) or 0
    local inCombat = addon.SafeBool(addon.SafeCall(UnitAffectingCombat, "player"), false)
    local onTaxi = addon.SafeBool(addon.SafeCall(UnitOnTaxi, "player"), false)
    local mounted = addon.SafeBool(addon.SafeCall(IsMounted), false)
    local isAFK = addon.SafeBool(addon.SafeCall(UnitIsAFK, "player"), false)
    local isResting = addon.SafeBool(addon.SafeCall(IsResting), false)
    local isDead = addon.SafeBool(addon.SafeCall(UnitIsDeadOrGhost, "player"), false)
    local inGroup = addon.SafeBool(addon.SafeCall(IsInGroup), false)
        or addon.SafeBool(addon.SafeCall(IsInRaid), false)
    local isAuction = IsAuctionHouseVisible()

    local tradeReady = isTradeSkillOpen
    if not tradeReady and C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady then
        tradeReady = addon.SafeBool(addon.SafeCall(C_TradeSkillUI.IsTradeSkillReady), false)
    end
    local isCrafting = tradeReady or (now < craftGraceUntil)

    if inCombat or speed > 0 or isCrafting or onTaxi then
        lastActivityTime = now
    end

    local threshold = tonumber(addon.settings.idleThresholdSec) or 120
    local isSoftIdle = (threshold > 0) and ((now - lastActivityTime) >= threshold)
    local isIdle = isAFK or isSoftIdle
    local isActive = not isIdle

    if not inInstance and not inCombat and speed > 0 then
        moveRunSeconds = moveRunSeconds + 1
    else
        moveRunSeconds = 0
    end

    local isTravel = onTaxi or (mounted and speed > 0) or (moveRunSeconds >= 3)
    local isRaid = inInstance and (instanceType == "raid")
    local isDungeon = inInstance and (instanceType == "party")

    addon.AddActivityTick(1, isActive, {
        combat = inCombat,
        raid = isRaid,
        dungeon = isDungeon,
        grouped = inGroup,
        solo = not inGroup,
        rested = isResting,
        travel = isTravel,
        crafting = isCrafting,
        auction = isAuction,
        dead = isDead,
    })

    sessionSeconds = sessionSeconds + 1

    if addon.RefreshUI and addon.mainFrame and addon.mainFrame:IsShown() then
        addon.RefreshUI()
    end
end

local function OnTrackerEvent(_, event, arg1, arg2)
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        isAuctionOpen = false
        isTradeSkillOpen = false
        RefreshInstanceRestrictions()
        addon.UpdateCurrentCharacterMeta()
        TouchActivity()
        if event == "PLAYER_ENTERING_WORLD" and not hasAutoRequestedPlayed then
            hasAutoRequestedPlayed = true
            if addon.settings and addon.settings.autoRequestPlayed and not isRestrictedPvP then
                C_Timer.After(2.0, function()
                    if not isRestrictedPvP then
                        addon.RequestPlayedNow(false)
                    end
                end)
            end
        end
        return
    end

    if event == "PLAYER_LOGOUT" then
        addon.FlushLogoutPlayedEstimate()
        return
    end

    if event == "TIME_PLAYED_MSG" then
        local totalPlayed = addon.SafeNumber(arg1, nil)
        local levelPlayed = addon.SafeNumber(arg2, nil)
        if totalPlayed then
            addon.RecordPlayedSync(totalPlayed, levelPlayed)
            if addon.RefreshUI and addon.mainFrame and addon.mainFrame:IsShown() then
                addon.RefreshUI()
            end
        end
        return
    end

    if event == "PLAYER_LEVEL_UP" then
        local newLevel = addon.SafeNumber(arg1, nil)
        local rec = addon.UpdateCurrentCharacterMeta()
        if rec and newLevel and newLevel > 0 then
            rec.level = newLevel
            rec.levelPlayed = 0
        end
        TouchActivity()
        return
    end

    if isRestrictedPvP then
        return
    end

    if event == "PLAYER_FLAGS_CHANGED" then
        local unit = addon.SafeString(arg1, nil)
        if unit == "player" then
            local isAFK = addon.SafeBool(addon.SafeCall(UnitIsAFK, "player"), false)
            if not isAFK then
                TouchActivity()
            end
        end
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        TouchActivity()
    elseif event == "TRADE_SKILL_SHOW" then
        isTradeSkillOpen = true
        TouchActivity()
    elseif event == "TRADE_SKILL_CLOSE" then
        isTradeSkillOpen = false
        craftGraceUntil = GetTime() + 1.0
    elseif event == "AUCTION_HOUSE_SHOW" then
        isAuctionOpen = true
        TouchActivity()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        isAuctionOpen = false
    elseif event == "UNIT_SPELLCAST_START"
        or event == "UNIT_SPELLCAST_SUCCEEDED"
        or event == "UNIT_SPELLCAST_CHANNEL_START"
    then
        local unit = addon.SafeString(arg1, nil)
        if unit == "player" then
            TouchActivity()
            local tradeOpen = isTradeSkillOpen
            if not tradeOpen and C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady then
                tradeOpen = addon.SafeBool(addon.SafeCall(C_TradeSkillUI.IsTradeSkillReady), false)
            end
            if tradeOpen then
                craftGraceUntil = GetTime() + 3.0
            end
        end
    elseif event == "LOOT_OPENED"
        or event == "MERCHANT_SHOW"
        or event == "QUEST_ACCEPTED"
        or event == "QUEST_TURNED_IN"
        or event == "MAIL_SHOW"
        or event == "BANKFRAME_OPENED"
    then
        TouchActivity()
    end
end

function addon.InitTracker()
    lastActivityTime = GetTime()
    RefreshInstanceRestrictions()

    local events = {
        "PLAYER_ENTERING_WORLD",
        "ZONE_CHANGED_NEW_AREA",
        "PLAYER_LOGOUT",
        "TIME_PLAYED_MSG",
        "PLAYER_LEVEL_UP",
        "PLAYER_FLAGS_CHANGED",
        "PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED",
        "TRADE_SKILL_SHOW",
        "TRADE_SKILL_CLOSE",
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_SUCCEEDED",
        "UNIT_SPELLCAST_CHANNEL_START",
        "LOOT_OPENED",
        "MERCHANT_SHOW",
        "QUEST_ACCEPTED",
        "QUEST_TURNED_IN",
        "MAIL_SHOW",
        "AUCTION_HOUSE_SHOW",
        "AUCTION_HOUSE_CLOSED",
        "BANKFRAME_OPENED",
    }
    for _, ev in ipairs(events) do
        pcall(trackerFrame.RegisterEvent, trackerFrame, ev)
    end
    trackerFrame:SetScript("OnEvent", OnTrackerEvent)

    if not ticker and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(1, OnSecondTick)
    end
end
