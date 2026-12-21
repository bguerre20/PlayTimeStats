local _, addon = ...

local LIST_ROW_HEIGHT = 24
local LIST_VISIBLE_ROWS = 7

local selectedCharKey = nil
local currentCharList = {}
local mainFrame

local function ApplyWellBackdrop(frame, bgAlpha)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -3)
    bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
    bg:SetColorTexture(0.06, 0.05, 0.04, bgAlpha or 0.72)
    return bg
end

local function CreateHeaderStrip(parent, height)
    local strip = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    strip:SetHeight(height)
    strip:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    strip:SetBackdropColor(0.08, 0.06, 0.04, 0.85)
    strip:SetBackdropBorderColor(0.76, 0.58, 0.35, 0.90)
    return strip
end

local function BuildEngagementSlices(active, idle, untracked)
    local slices = {
        {
            key = "active",
            label = addon.CATEGORY_META.active.label,
            value = active,
            color = addon.CATEGORY_META.active.color,
            desc = addon.CATEGORY_META.active.desc,
        },
        {
            key = "idle",
            label = addon.CATEGORY_META.idle.label,
            value = idle,
            color = addon.CATEGORY_META.idle.color,
            desc = addon.CATEGORY_META.idle.desc,
        },
    }
    if addon.settings and addon.settings.includeUntrackedInCharts and untracked > 0 then
        table.insert(slices, {
            key = "untracked",
            label = addon.CATEGORY_META.untracked.label,
            value = untracked,
            color = addon.CATEGORY_META.untracked.color,
            desc = addon.CATEGORY_META.untracked.desc,
        })
    end
    return slices
end

local function BuildSortedActivityRows(source)
    local rows = {}
    for _, key in ipairs(addon.ACTIVITY_KEYS) do
        local meta = addon.CATEGORY_META[key]
        table.insert(rows, {
            key = key,
            label = meta.label,
            value = source[key] or 0,
            color = meta.color,
            desc = meta.desc,
        })
    end
    table.sort(rows, function(a, b)
        if a.value == b.value then
            return a.label < b.label
        end
        return a.value > b.value
    end)
    return rows
end

local function SetWindowTitle(frame, text)
    if frame.SetTitle then
        frame:SetTitle(text)
    elseif frame.TitleContainer and frame.TitleContainer.TitleText then
        frame.TitleContainer.TitleText:SetText(text)
    elseif frame.TitleText then
        frame.TitleText:SetText(text)
    end
end

local function SetWindowPortrait(frame, iconPath)
    local portrait = (frame.PortraitContainer and frame.PortraitContainer.portrait) or frame.portrait
    if portrait then
        if SetPortraitToTexture then
            SetPortraitToTexture(portrait, iconPath)
        else
            portrait:SetTexture(iconPath)
        end
    end
end

local function SaveWindowPosition(frame)
    if not addon.db or not frame or not UIParent then
        return
    end
    local left = frame:GetLeft()
    local top = frame:GetTop()
    local uiTop = UIParent:GetTop()
    if left and top and uiTop then
        addon.db.windowPos = {
            x = left,
            y = top - uiTop,
        }
    end
    frame:SetUserPlaced(false)
end

local function RestoreWindowPosition(frame)
    frame:SetDontSavePosition(true)
    frame:SetUserPlaced(false)
    local pos = addon.db and addon.db.windowPos
    frame:ClearAllPoints()
    if pos and type(pos.x) == "number" and type(pos.y) == "number" then
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", pos.x, pos.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
end

local function RegisterDeletePopup()
    if StaticPopupDialogs["PLAYTIMESTATS_REMOVE_CHAR"] then
        return
    end
    StaticPopupDialogs["PLAYTIMESTATS_REMOVE_CHAR"] = {
        text = "Remove %s from PlayTimeStats?\n\nThis clears all saved playtime stats for that character.",
        button1 = "Remove",
        button2 = "Cancel",
        OnAccept = function(_, data)
            if data and data.charKey and addon.RemoveCharacter(data.charKey) then
                addon.Print("Removed " .. (data.label or data.charKey) .. ".")
                selectedCharKey = nil
                addon.RefreshUI()
            end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
end

-- ============================================================================
-- Scrollable Character List Update
-- ============================================================================

local function UpdateCharacterListScroll()
    if not mainFrame or not mainFrame.scrollFrame then
        return
    end
    local total = #currentCharList
    local offset = FauxScrollFrame_GetOffset(mainFrame.scrollFrame)
    FauxScrollFrame_Update(mainFrame.scrollFrame, total, LIST_VISIBLE_ROWS, LIST_ROW_HEIGHT)

    local maxPlayed = mainFrame.maxCharPlayed or 1
    if maxPlayed <= 0 then
        maxPlayed = 1
    end

    for i = 1, LIST_VISIBLE_ROWS do
        local row = mainFrame.listRows[i]
        local idx = offset + i
        local m = currentCharList[idx]
        if m then
            row.charKey = m.key
            row.metrics = m

            local cr, cg, cb = addon.GetClassColor(m.classFile)
            local nameDisplay = m.name
            if m.isCurrent then
                nameDisplay = nameDisplay .. " |cff888888(You)|r"
            end
            row.nameText:SetText(nameDisplay)
            row.nameText:SetTextColor(cr, cg, cb)

            row.lvlText:SetText(tostring(m.level))

            -- Honest zero-baseline inline Damage-Meter style proportional bar
            local barMaxW = row.barTrack:GetWidth()
            if m.totalPlayed > 0 then
                local frac = math.min(1, m.totalPlayed / maxPlayed)
                row.barFill:SetWidth(math.max(4, barMaxW * frac))
                row.barFill:SetVertexColor(cr, cg, cb, 0.94)
                row.barFill:Show()
                row.barFillCap:SetShown(frac < 0.99)
            else
                row.barFill:Hide()
                row.barFillCap:Hide()
            end
            row.barBorder:SetTint(addon.COLORS.borderTint, 1.0)

            row.playedText:SetText(addon.FormatDuration(m.totalPlayed))

            if m.trackedTotal > 0 then
                row.activeText:SetText(addon.FormatPercent(m.active, m.trackedTotal))
                row.activeText:SetTextColor(
                    addon.COLORS.active[1], addon.COLORS.active[2], addon.COLORS.active[3]
                )
            else
                row.activeText:SetText("--")
                row.activeText:SetTextColor(0.55, 0.52, 0.48)
            end

            row.stripe:SetShown((idx % 2) == 0)
            row:Show()
        else
            row.charKey = nil
            row.metrics = nil
            row:Hide()
        end
    end
end

-- ============================================================================
-- Sort Header State
-- ============================================================================

local function UpdateSortHeaders()
    if not mainFrame or not mainFrame.sortButtons then
        return
    end
    local sortBy = (addon.settings and addon.settings.sortBy) or "totalPlayed"
    local sortAsc = (addon.settings and addon.settings.sortAsc) == true
    local arrow = sortAsc and " ^" or " v"

    for _, btn in ipairs(mainFrame.sortButtons) do
        if btn.sortKey == sortBy then
            btn.label:SetText(btn.baseLabel .. arrow)
            btn.label:SetTextColor(1.0, 0.82, 0.0)
        else
            btn.label:SetText(btn.baseLabel)
            btn.label:SetTextColor(0.85, 0.65, 0.35)
        end
    end
end

-- ============================================================================
-- View Builders
-- ============================================================================

local function BuildOverviewPage(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -62)
    page:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 12)

    -- 1. KPI Summary Strip (height 46)
    local kpiStrip = CreateHeaderStrip(page, 46)
    kpiStrip:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    kpiStrip:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)

    local kpiDefs = {
        { key = "totalPlayed", label = "Total /played", color = addon.COLORS.gold, width = 122 },
        { key = "trackedTotal", label = "Tracked Time", color = addon.COLORS.bronze, width = 112 },
        { key = "activeRatio", label = "Active Ratio", color = addon.COLORS.active, width = 94 },
        { key = "charCount", label = "Characters", color = addon.COLORS.text, width = 76 },
    }
    page.kpiValues = {}
    local kpiX = 12
    for _, def in ipairs(kpiDefs) do
        local val = kpiStrip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        val:SetPoint("TOPLEFT", kpiStrip, "TOPLEFT", kpiX, -8)
        val:SetWidth(def.width)
        val:SetJustifyH("LEFT")
        val:SetTextColor(def.color[1], def.color[2], def.color[3])
        val:SetText("--")

        local cap = kpiStrip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        cap:SetPoint("TOPLEFT", val, "BOTTOMLEFT", 0, -2)
        cap:SetWidth(def.width)
        cap:SetJustifyH("LEFT")
        cap:SetText(def.label)

        page.kpiValues[def.key] = val
        kpiX = kpiX + def.width + 6
    end

    local settingsBtn = CreateFrame("Button", nil, kpiStrip, "UIPanelButtonTemplate")
    settingsBtn:SetSize(74, 22)
    settingsBtn:SetPoint("RIGHT", kpiStrip, "RIGHT", -10, 0)
    settingsBtn:SetText("Settings")
    settingsBtn:SetScript("OnClick", function()
        if addon.OpenSettings then
            addon:OpenSettings()
        end
    end)

    local syncBtn = CreateFrame("Button", nil, kpiStrip, "UIPanelButtonTemplate")
    syncBtn:SetSize(92, 22)
    syncBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -6, 0)
    syncBtn:SetText("Sync /played")
    syncBtn:SetScript("OnClick", function()
        if addon.RequestPlayedNow then
            if addon.RequestPlayedNow(true) then
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            end
        end
    end)

    -- 2. Charts Row (y = -52, height 174)
    local donutWell = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
    donutWell:SetSize(286, 174)
    donutWell:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -52)
    ApplyWellBackdrop(donutWell, 0.74)

    local donutTitle = donutWell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    donutTitle:SetPoint("TOPLEFT", donutWell, "TOPLEFT", 10, -8)
    donutTitle:SetTextColor(0.85, 0.65, 0.35)
    donutTitle:SetText("Account Engagement")

    local donutNote = donutWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    donutNote:SetPoint("TOPRIGHT", donutWell, "TOPRIGHT", -10, -9)
    donutNote:SetText("Active vs Idle")
    page.donutNote = donutNote

    local accountDonut = addon.CreateDonutChart(donutWell, {
        diameter = 104,
        innerRatio = 0.58,
        segments = 90,
        legendWidth = 148,
    })
    accountDonut:SetPoint("TOPLEFT", donutWell, "TOPLEFT", 12, -32)
    page.accountDonut = accountDonut

    local trackedFoot = donutWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    trackedFoot:SetPoint("BOTTOMLEFT", donutWell, "BOTTOMLEFT", 10, 7)
    trackedFoot:SetPoint("BOTTOMRIGHT", donutWell, "BOTTOMRIGHT", -10, 7)
    trackedFoot:SetJustifyH("LEFT")
    page.trackedFoot = trackedFoot

    local barWell = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
    barWell:SetSize(342, 174)
    barWell:SetPoint("TOPLEFT", donutWell, "TOPRIGHT", 8, 0)
    ApplyWellBackdrop(barWell, 0.74)

    local barTitle = barWell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    barTitle:SetPoint("TOPLEFT", barWell, "TOPLEFT", 10, -8)
    barTitle:SetTextColor(0.85, 0.65, 0.35)
    barTitle:SetText("Activity Breakdown")

    local barNote = barWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    barNote:SetPoint("TOPRIGHT", barWell, "TOPRIGHT", -10, -9)
    barNote:SetText("Scroll for all 10")

    local accountBars = addon.CreateHorizontalBarChart(barWell, {
        width = 322,
        visibleRows = 4,
        rowHeight = 29,
        barHeight = 22,
        scrollable = true,
        scrollName = "PlayTimeStatsOverviewBarsScrollFrame",
    })
    accountBars:SetPoint("TOPLEFT", barWell, "TOPLEFT", 10, -28)
    page.accountBars = accountBars

    -- 3. Scrollable Character List (y = -232, height 204)
    local listWell = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
    listWell:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -232)
    listWell:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    ApplyWellBackdrop(listWell, 0.78)

    local headerBg = listWell:CreateTexture(nil, "BORDER")
    headerBg:SetPoint("TOPLEFT", listWell, "TOPLEFT", 3, -3)
    headerBg:SetPoint("TOPRIGHT", listWell, "TOPRIGHT", -3, -3)
    headerBg:SetHeight(22)
    headerBg:SetColorTexture(0.14, 0.10, 0.06, 0.85)

    local sortDefs = {
        { key = "name", label = "Character", x = 10, w = 152, align = "LEFT" },
        { key = "level", label = "Lvl", x = 166, w = 36, align = "CENTER" },
        { key = "totalPlayed", label = "Total /played", x = 406, w = 110, align = "RIGHT" },
        { key = "activePct", label = "Active", x = 524, w = 68, align = "RIGHT" },
    }
    mainFrame.sortButtons = {}
    for _, def in ipairs(sortDefs) do
        local btn = CreateFrame("Button", nil, listWell)
        btn:SetSize(def.w, 20)
        btn:SetPoint("TOPLEFT", listWell, "TOPLEFT", def.x, -4)
        btn.sortKey = def.key
        btn.baseLabel = def.label

        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetAllPoints(btn)
        fs:SetJustifyH(def.align)
        btn.label = fs

        btn:SetScript("OnClick", function()
            if not addon.settings then
                return
            end
            if addon.settings.sortBy == def.key then
                addon.settings.sortAsc = not addon.settings.sortAsc
            else
                addon.settings.sortBy = def.key
                addon.settings.sortAsc = (def.key == "name")
            end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            addon.RefreshUI()
        end)
        table.insert(mainFrame.sortButtons, btn)
    end

    local barHeader = listWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    barHeader:SetPoint("TOPLEFT", listWell, "TOPLEFT", 210, -8)
    barHeader:SetWidth(184)
    barHeader:SetJustifyH("LEFT")
    barHeader:SetText("Relative Playtime (Click row for charts)")

    local scrollFrame = CreateFrame("ScrollFrame", "PlayTimeStatsCharScrollFrame", listWell, "FauxScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", listWell, "TOPLEFT", 4, -27)
    scrollFrame:SetPoint("BOTTOMRIGHT", listWell, "BOTTOMRIGHT", -28, 6)
    scrollFrame:SetScript("OnVerticalScroll", function(selfScroll, offset)
        FauxScrollFrame_OnVerticalScroll(selfScroll, offset, LIST_ROW_HEIGHT, UpdateCharacterListScroll)
    end)
    mainFrame.scrollFrame = scrollFrame

    mainFrame.listRows = {}
    for i = 1, LIST_VISIBLE_ROWS do
        local row = CreateFrame("Button", nil, listWell)
        row:SetSize(600, LIST_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", listWell, "TOPLEFT", 6, -27 - ((i - 1) * LIST_ROW_HEIGHT))

        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints(row)
        stripe:SetColorTexture(1, 1, 1, 0.03)
        row.stripe = stripe

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(row)
        hl:SetColorTexture(0.85, 0.65, 0.35, 0.16)

        local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("LEFT", row, "LEFT", 6, 0)
        nameText:SetWidth(152)
        nameText:SetJustifyH("LEFT")
        nameText:SetWordWrap(false)
        row.nameText = nameText

        local lvlText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lvlText:SetPoint("LEFT", row, "LEFT", 160, 0)
        lvlText:SetWidth(36)
        lvlText:SetJustifyH("CENTER")
        row.lvlText = lvlText

        local barBox = CreateFrame("Frame", nil, row)
        barBox:SetSize(184, 16)
        barBox:SetPoint("LEFT", row, "LEFT", 204, 0)
        row.barBox = barBox

        local barTrack = barBox:CreateTexture(nil, "BORDER", nil, 0)
        barTrack:SetPoint("TOPLEFT", barBox, "TOPLEFT", 2, -2)
        barTrack:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -2, 2)
        barTrack:SetColorTexture(0.08, 0.07, 0.06, 0.90)
        row.barTrack = barTrack

        local barFill = barBox:CreateTexture(nil, "ARTWORK", nil, 0)
        barFill:SetPoint("TOPLEFT", barTrack, "TOPLEFT", 0, 0)
        barFill:SetPoint("BOTTOMLEFT", barTrack, "BOTTOMLEFT", 0, 0)
        barFill:SetWidth(4)
        barFill:SetTexture(addon.BAR_TEXTURE_PATH)
        barFill:SetVertexColor(0.5, 0.5, 0.5, 0.94)
        barFill:Hide()
        row.barFill = barFill

        local barFillCap = barBox:CreateTexture(nil, "ARTWORK", nil, 1)
        barFillCap:SetWidth(1)
        barFillCap:SetPoint("TOPRIGHT", barFill, "TOPRIGHT", 0, 0)
        barFillCap:SetPoint("BOTTOMRIGHT", barFill, "BOTTOMRIGHT", 0, 0)
        barFillCap:SetColorTexture(1.0, 0.96, 0.88, 0.30)
        barFillCap:Hide()
        row.barFillCap = barFillCap

        row.barBorder = addon.CreateNotchedBorder(barBox, barBox, 6.5, "OVERLAY", 2)

        local playedText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        playedText:SetPoint("LEFT", row, "LEFT", 398, 0)
        playedText:SetWidth(112)
        playedText:SetJustifyH("RIGHT")
        playedText:SetTextColor(0.94, 0.90, 0.82)
        row.playedText = playedText

        local activeText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        activeText:SetPoint("LEFT", row, "LEFT", 518, 0)
        activeText:SetWidth(68)
        activeText:SetJustifyH("RIGHT")
        row.activeText = activeText

        row:SetScript("OnClick", function(selfBtn)
            if selfBtn.charKey then
                selectedCharKey = selfBtn.charKey
                PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
                addon.RefreshUI()
            end
        end)

        row:SetScript("OnEnter", function(selfBtn)
            local m = selfBtn.metrics
            if not m then
                return
            end
            selfBtn.barBorder:SetTint(addon.COLORS.borderTintHover, 1.0)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            local cr, cg, cb = addon.GetClassColor(m.classFile)
            GameTooltip:AddLine(string.format("%s - %s", m.name, m.realm), cr, cg, cb)
            GameTooltip:AddLine(string.format("Level %d %s", m.level, m.className), 0.9, 0.9, 0.9)
            GameTooltip:AddLine("Total /played: " .. addon.FormatDuration(m.totalPlayed), 1.0, 0.82, 0.0)
            GameTooltip:AddLine("Tracked: " .. addon.FormatDuration(m.trackedTotal), 0.85, 0.65, 0.35)
            GameTooltip:AddLine("Last seen: " .. addon.FormatLastSeen(m.lastSeen), 0.7, 0.7, 0.7)
            GameTooltip:AddLine("Click to open character breakdown", 0.5, 0.9, 0.5)
            GameTooltip:Show()
        end)

        row:SetScript("OnLeave", function(selfBtn)
            selfBtn.barBorder:SetTint(addon.COLORS.borderTint, 1.0)
            GameTooltip:Hide()
        end)

        mainFrame.listRows[i] = row
    end

    return page
end

local function BuildDetailPage(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -62)
    page:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 12)
    page:Hide()

    -- 1. Header Strip (height 50)
    local headerStrip = CreateHeaderStrip(page, 50)
    headerStrip:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    headerStrip:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)

    local backBtn = CreateFrame("Button", nil, headerStrip, "UIPanelButtonTemplate")
    backBtn:SetSize(72, 24)
    backBtn:SetPoint("LEFT", headerStrip, "LEFT", 10, 0)
    backBtn:SetText("< Back")
    backBtn:SetScript("OnClick", function()
        selectedCharKey = nil
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        addon.RefreshUI()
    end)

    local nameText = headerStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    nameText:SetPoint("TOPLEFT", backBtn, "TOPRIGHT", 12, 6)
    nameText:SetJustifyH("LEFT")
    page.nameText = nameText

    local metaText = headerStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    metaText:SetPoint("LEFT", nameText, "RIGHT", 8, -1)
    metaText:SetTextColor(0.80, 0.76, 0.68)
    page.metaText = metaText

    local subLine = headerStrip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    subLine:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 0, -2)
    subLine:SetWidth(448)
    subLine:SetJustifyH("LEFT")
    subLine:SetWordWrap(false)
    page.subLine = subLine

    local removeBtn = CreateFrame("Button", nil, headerStrip, "UIPanelButtonTemplate")
    removeBtn:SetSize(70, 22)
    removeBtn:SetPoint("RIGHT", headerStrip, "RIGHT", -10, 0)
    removeBtn:SetText("Remove")
    removeBtn:SetScript("OnClick", function()
        if not selectedCharKey or addon.isTestPreviewActive then
            return
        end
        if selectedCharKey == addon.currentCharKey then
            addon.Print("Cannot remove the currently logged-in character.")
            return
        end
        local rec = addon.db and addon.db.characters and addon.db.characters[selectedCharKey]
        local label = rec and (rec.name .. "-" .. rec.realm) or selectedCharKey
        StaticPopup_Show("PLAYTIMESTATS_REMOVE_CHAR", label, nil, {
            charKey = selectedCharKey,
            label = label,
        })
    end)
    page.removeBtn = removeBtn

    -- 2. Middle Charts Row (y = -58, height 198)
    local donutWell = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
    donutWell:SetSize(286, 198)
    donutWell:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -58)
    ApplyWellBackdrop(donutWell, 0.74)

    local donutTitle = donutWell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    donutTitle:SetPoint("TOPLEFT", donutWell, "TOPLEFT", 10, -8)
    donutTitle:SetTextColor(0.85, 0.65, 0.35)
    donutTitle:SetText("Engagement Split")

    local donutTag = donutWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    donutTag:SetPoint("TOPRIGHT", donutWell, "TOPRIGHT", -10, -9)
    donutTag:SetText("Active vs Idle")
    page.donutTag = donutTag

    local detailDonut = addon.CreateDonutChart(donutWell, {
        diameter = 114,
        innerRatio = 0.58,
        segments = 90,
        legendWidth = 144,
    })
    detailDonut:SetPoint("TOPLEFT", donutWell, "TOPLEFT", 10, -34)
    page.detailDonut = detailDonut

    local detailTrackedNote = donutWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    detailTrackedNote:SetPoint("BOTTOMLEFT", donutWell, "BOTTOMLEFT", 10, 8)
    detailTrackedNote:SetPoint("BOTTOMRIGHT", donutWell, "BOTTOMRIGHT", -10, 8)
    detailTrackedNote:SetJustifyH("LEFT")
    page.detailTrackedNote = detailTrackedNote

    local barWell = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
    barWell:SetSize(342, 198)
    barWell:SetPoint("TOPLEFT", donutWell, "TOPRIGHT", 8, 0)
    ApplyWellBackdrop(barWell, 0.74)

    local barTitle = barWell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    barTitle:SetPoint("TOPLEFT", barWell, "TOPLEFT", 10, -8)
    barTitle:SetTextColor(0.85, 0.65, 0.35)
    barTitle:SetText("Activity Breakdown")

    local barNote = barWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    barNote:SetPoint("TOPRIGHT", barWell, "TOPRIGHT", -10, -9)
    barNote:SetText("Scroll for all 10")

    local detailBars = addon.CreateHorizontalBarChart(barWell, {
        width = 322,
        visibleRows = 5,
        rowHeight = 28,
        barHeight = 22,
        scrollable = true,
        scrollName = "PlayTimeStatsDetailBarsScrollFrame",
    })
    detailBars:SetPoint("TOPLEFT", barWell, "TOPLEFT", 10, -28)
    page.detailBars = detailBars

    -- 3. Bottom 7-Day Activity Strip (y = -264, height 172)
    local dailyWell = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
    dailyWell:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -264)
    dailyWell:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    ApplyWellBackdrop(dailyWell, 0.76)

    local dailyTitle = dailyWell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dailyTitle:SetPoint("TOPLEFT", dailyWell, "TOPLEFT", 12, -10)
    dailyTitle:SetTextColor(0.85, 0.65, 0.35)
    dailyTitle:SetText("Last 7 Days Playtime")

    -- Inline mini swatch legend (sculpted notched swatches matching Damage-Meter bars)
    local idleSwatch = addon.CreateFramedSwatch(dailyWell, 12)
    idleSwatch:SetPoint("TOPRIGHT", dailyWell, "TOPRIGHT", -240, -10)
    idleSwatch:SetSwatchColor(addon.COLORS.idle, 1.0)

    local idleLbl = dailyWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    idleLbl:SetPoint("LEFT", idleSwatch, "RIGHT", 5, 0)
    idleLbl:SetText("Idle")

    local activeSwatch = addon.CreateFramedSwatch(dailyWell, 12)
    activeSwatch:SetPoint("RIGHT", idleSwatch, "LEFT", -46, 0)
    activeSwatch:SetSwatchColor(addon.COLORS.active, 1.0)

    local activeLbl = dailyWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    activeLbl:SetPoint("LEFT", activeSwatch, "RIGHT", 5, 0)
    activeLbl:SetText("Active")

    local sparkbars = addon.CreateDailySparkbars(dailyWell, {
        width = 406,
        height = 128,
    })
    sparkbars:SetPoint("BOTTOMLEFT", dailyWell, "BOTTOMLEFT", 10, 8)
    page.sparkbars = sparkbars

    local divider = dailyWell:CreateTexture(nil, "BORDER")
    divider:SetSize(1, 134)
    divider:SetPoint("LEFT", dailyWell, "LEFT", 428, -8)
    divider:SetColorTexture(0.85, 0.65, 0.35, 0.28)

    local statDefs = {
        { key = "weekTotal", label = "7-Day Total" },
        { key = "dailyAvg", label = "Daily Average" },
        { key = "session", label = "Current Session" },
        { key = "lastSeen", label = "Last Seen" },
        { key = "untracked", label = "Pre-Addon /played" },
    }
    page.sideStats = {}
    for i, def in ipairs(statDefs) do
        local yOff = -32 - ((i - 1) * 25)
        local lbl = dailyWell:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        lbl:SetPoint("TOPLEFT", dailyWell, "TOPLEFT", 442, yOff)
        lbl:SetText(def.label)

        local val = dailyWell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        val:SetPoint("TOPRIGHT", dailyWell, "TOPRIGHT", -14, yOff)
        val:SetJustifyH("RIGHT")
        val:SetText("--")
        page.sideStats[def.key] = val
    end

    return page
end

-- ============================================================================
-- Main Frame Creation & Refresh
-- ============================================================================

function addon.CreateMainWindow()
    if mainFrame then
        return mainFrame
    end
    RegisterDeletePopup()

    local frame = CreateFrame("Frame", "PlayTimeStatsFrame", UIParent, "ButtonFrameTemplate")
    frame:SetSize(660, 510)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetFrameStrata("MEDIUM")
    frame:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        SaveWindowPosition(selfFrame)
    end)
    frame:SetScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
        addon.RefreshUI()
    end)
    frame:SetScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE)
    end)

    if ButtonFrameTemplate_HideAttic then
        pcall(ButtonFrameTemplate_HideAttic, frame)
    end

    SetWindowTitle(frame, addon.TITLE)
    SetWindowPortrait(frame, addon.ICON_PATH)
    RestoreWindowPosition(frame)

    table.insert(UISpecialFrames, "PlayTimeStatsFrame")

    mainFrame = frame
    addon.mainFrame = frame

    frame.overviewPage = BuildOverviewPage(frame)
    frame.detailPage = BuildDetailPage(frame)

    frame:Hide()
    return frame
end

function addon.RefreshUI()
    if not mainFrame or not mainFrame:IsShown() then
        return
    end

    local summary = addon.GetAccountSummary()
    local titleStr = addon.TITLE
    if summary.isPreview then
        titleStr = addon.TITLE .. " |cffffd100[Test Preview]|r"
    elseif addon.settings and addon.settings.enabled == false then
        titleStr = addon.TITLE .. " |cff888888[Paused]|r"
    end
    SetWindowTitle(mainFrame, titleStr)

    -- Check if selected character still exists in active dataset
    local selectedMetrics = nil
    if selectedCharKey then
        for _, m in ipairs(summary.characters) do
            if m.key == selectedCharKey then
                selectedMetrics = m
                break
            end
        end
        if not selectedMetrics then
            selectedCharKey = nil
        end
    end

    if selectedMetrics then
        mainFrame.overviewPage:Hide()
        mainFrame.detailPage:Show()

        local dp = mainFrame.detailPage
        local cr, cg, cb = addon.GetClassColor(selectedMetrics.classFile)
        dp.nameText:SetText(selectedMetrics.name)
        dp.nameText:SetTextColor(cr, cg, cb)
        dp.metaText:SetText(string.format("Lv %d %s · %s", selectedMetrics.level, selectedMetrics.className, selectedMetrics.realm))
        dp.subLine:SetText(string.format(
            "Total /played: %s   |   This Level: %s",
            addon.FormatDuration(selectedMetrics.totalPlayed),
            addon.FormatDuration(selectedMetrics.levelPlayed)
        ))

        local canRemove = (not summary.isPreview) and (not selectedMetrics.isCurrent)
        dp.removeBtn:SetEnabled(canRemove)

        local includeUntracked = addon.settings and addon.settings.includeUntrackedInCharts
        dp.donutTag:SetText(includeUntracked and "All /played" or "Active vs Idle")
        local slices = BuildEngagementSlices(selectedMetrics.active, selectedMetrics.idle, selectedMetrics.untracked)
        local primaryCenter = (selectedMetrics.trackedTotal > 0)
            and addon.FormatPercent(selectedMetrics.active, selectedMetrics.trackedTotal)
            or "--"
        dp.detailDonut:SetData(slices, primaryCenter, "Active", "No data")
        dp.detailTrackedNote:SetText(string.format(
            "Tracked: %s of %s total (%s)",
            addon.FormatHoursCompact(selectedMetrics.trackedTotal),
            addon.FormatHoursCompact(selectedMetrics.totalPlayed),
            addon.FormatPercent(selectedMetrics.trackedTotal, selectedMetrics.totalPlayed)
        ))

        dp.detailBars:SetData(BuildSortedActivityRows(selectedMetrics), selectedMetrics.trackedTotal)

        local days, total7 = addon.GetLast7Days(selectedMetrics.rec)
        dp.sparkbars:SetData(days)
        dp.sideStats.weekTotal:SetText(addon.FormatDuration(total7))
        dp.sideStats.dailyAvg:SetText(addon.FormatHoursCompact(total7 / 7) .. " / day")
        if selectedMetrics.isCurrent then
            dp.sideStats.session:SetText(addon.FormatDuration(addon.GetSessionSeconds()))
        else
            dp.sideStats.session:SetText(summary.isPreview and "Preview" or "Offline")
        end
        dp.sideStats.lastSeen:SetText(addon.FormatLastSeen(selectedMetrics.lastSeen))
        dp.sideStats.untracked:SetText(addon.FormatDuration(selectedMetrics.untracked))
    else
        mainFrame.detailPage:Hide()
        mainFrame.overviewPage:Show()

        local op = mainFrame.overviewPage
        op.kpiValues.totalPlayed:SetText(addon.FormatDuration(summary.totalPlayed))
        op.kpiValues.trackedTotal:SetText(addon.FormatDuration(summary.trackedTotal))
        if summary.trackedTotal > 0 then
            op.kpiValues.activeRatio:SetText(addon.FormatPercent(summary.active, summary.trackedTotal))
        else
            op.kpiValues.activeRatio:SetText("--")
        end
        op.kpiValues.charCount:SetText(tostring(summary.charCount))

        local includeUntracked = addon.settings and addon.settings.includeUntrackedInCharts
        op.donutNote:SetText(includeUntracked and "All /played" or "Active vs Idle")
        local slices = BuildEngagementSlices(summary.active, summary.idle, summary.untracked)
        local primaryCenter = (summary.trackedTotal > 0)
            and addon.FormatPercent(summary.active, summary.trackedTotal)
            or "--"
        op.accountDonut:SetData(slices, primaryCenter, "Active", "No data")
        op.trackedFoot:SetText(string.format(
            "Tracked: %s of %s total",
            addon.FormatHoursCompact(summary.trackedTotal),
            addon.FormatHoursCompact(summary.totalPlayed)
        ))

        op.accountBars:SetData(BuildSortedActivityRows(summary), summary.trackedTotal)

        currentCharList = summary.characters
        mainFrame.maxCharPlayed = summary.maxCharPlayed
        UpdateSortHeaders()
        UpdateCharacterListScroll()
    end
end

function addon.ToggleMainWindow()
    local frame = addon.CreateMainWindow()
    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
    end
end

function addon.ShowMainWindow()
    local frame = addon.CreateMainWindow()
    if not frame:IsShown() then
        frame:Show()
    else
        addon.RefreshUI()
    end
end
