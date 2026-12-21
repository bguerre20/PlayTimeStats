local _, addon = ...

local optionsPanel
local checkboxes = {}
local idleButtons = {}

local function RegisterResetPopups()
    if not StaticPopupDialogs["PLAYTIMESTATS_RESET_CHAR"] then
        StaticPopupDialogs["PLAYTIMESTATS_RESET_CHAR"] = {
            text = "Reset tracked activity stats for your current character?\n\nOfficial /played sync will remain intact.",
            button1 = "Reset",
            button2 = "Cancel",
            OnAccept = function()
                addon.ResetCurrentCharacter()
                addon.Print("Reset tracked stats for current character.")
                addon.RefreshUI()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end

    if not StaticPopupDialogs["PLAYTIMESTATS_RESET_ALL"] then
        StaticPopupDialogs["PLAYTIMESTATS_RESET_ALL"] = {
            text = "Reset all PlayTimeStats data across every character?\n\nThis cannot be undone.",
            button1 = "Reset All",
            button2 = "Cancel",
            OnAccept = function()
                addon.ResetAllData()
                addon.Print("Reset all saved character playtime data.")
                addon.RefreshUI()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end
end

local function CreateOptionCheckbox(parent, name, label, subtext, yOff, onToggle)
    local cb = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, yOff)

    local text = cb.Text or _G[name .. "Text"]
    if text then
        text:SetText(label)
        text:SetFontObject("GameFontHighlight")
    end

    if subtext and subtext ~= "" then
        local desc = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        desc:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 26, 2)
        desc:SetWidth(520)
        desc:SetJustifyH("LEFT")
        desc:SetText(subtext)
    end

    cb:SetScript("OnClick", function(selfBtn)
        local checked = selfBtn:GetChecked() and true or false
        PlaySound(checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        if onToggle then
            onToggle(checked)
        end
    end)

    return cb
end

local function RefreshOptionControls()
    if not addon.settings then
        return
    end
    if checkboxes.enabled then
        checkboxes.enabled:SetChecked(addon.settings.enabled ~= false)
    end
    if checkboxes.showMinimap then
        checkboxes.showMinimap:SetChecked(addon.settings.showMinimap ~= false)
    end
    if checkboxes.autoRequestPlayed then
        checkboxes.autoRequestPlayed:SetChecked(addon.settings.autoRequestPlayed ~= false)
    end
    if checkboxes.includeUntracked then
        checkboxes.includeUntracked:SetChecked(addon.settings.includeUntrackedInCharts == true)
    end
    if checkboxes.debugMode then
        checkboxes.debugMode:SetChecked(addon.settings.debugMode == true)
    end

    local currentThreshold = tonumber(addon.settings.idleThresholdSec) or 120
    for _, btn in ipairs(idleButtons) do
        local isSelected = (btn.presetValue == currentThreshold)
        local fs = btn:GetFontString()
        if fs then
            if isSelected then
                fs:SetTextColor(1.0, 0.82, 0.0)
            else
                fs:SetTextColor(0.90, 0.88, 0.84)
            end
        end
    end
end

function addon.RefreshOptionsUI()
    RefreshOptionControls()
end

function addon:RegisterSettingsPanel(panel)
    panel.name = panel.name or addon.TITLE
    self.optionsPanel = panel

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        if category and category.GetID then
            self.settingsCategoryID = category:GetID()
        else
            self.settingsCategoryID = panel.name
        end
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
        self.settingsCategoryID = panel.name
    end
end

function addon:OpenSettings()
    if InCombatLockdown and InCombatLockdown() then
        addon.Print("Cannot open Settings while in combat.")
        return false
    end

    if Settings and Settings.OpenToCategory and self.settingsCategoryID then
        Settings.OpenToCategory(self.settingsCategoryID)
        return true
    end

    if InterfaceOptionsFrame_OpenToCategory and self.optionsPanel then
        InterfaceOptionsFrame_OpenToCategory(self.optionsPanel)
        InterfaceOptionsFrame_OpenToCategory(self.optionsPanel)
        return true
    end

    return false
end

function addon.InitOptions()
    if optionsPanel then
        return optionsPanel
    end
    RegisterResetPopups()

    local panel = CreateFrame("Frame", "PlayTimeStatsOptionsPanel")
    panel.name = addon.TITLE

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText(addon.TITLE)

    local version = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("LEFT", title, "RIGHT", 8, -1)
    version:SetText("v" .. addon.GetAddonVersion())

    local subtitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetWidth(540)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetTextColor(0.80, 0.76, 0.68)
    subtitle:SetText(
        "Tracks account-wide /played totals, Active vs. Idle split, and 10 activity categories "
        .. "(Combat, Raid, Dungeon, Solo/Grouped, City, Travel, Crafting, Auctioning, Dead)."
    )

    checkboxes.enabled = CreateOptionCheckbox(
        panel,
        "PlayTimeStatsOptEnabled",
        "Enable activity tracking",
        "Pauses automatically inside battlegrounds and arenas.",
        -68,
        function(checked)
            addon.settings.enabled = checked
            addon.UpdateMinimapAppearance()
            addon.RefreshUI()
        end
    )

    checkboxes.showMinimap = CreateOptionCheckbox(
        panel,
        "PlayTimeStatsOptMinimap",
        "Show minimap button",
        "Left-Click opens Stats, Right-Click opens Settings, Shift+Left-Click pauses tracking.",
        -114,
        function(checked)
            addon.settings.showMinimap = checked
            addon.UpdateMinimapVisibility()
        end
    )

    checkboxes.autoRequestPlayed = CreateOptionCheckbox(
        panel,
        "PlayTimeStatsOptAutoPlayed",
        "Auto-request /played on login",
        "Blizzard prints the standard /played line once on login so chat stays taint-free.",
        -160,
        function(checked)
            addon.settings.autoRequestPlayed = checked
        end
    )

    checkboxes.includeUntracked = CreateOptionCheckbox(
        panel,
        "PlayTimeStatsOptUntracked",
        "Include untracked pre-addon /played in charts",
        "Adds a third slice to Engagement donut charts for /played time logged before installing PlayTimeStats.",
        -206,
        function(checked)
            addon.settings.includeUntrackedInCharts = checked
            addon.RefreshUI()
        end
    )

    local idleHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    idleHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -264)
    idleHeader:SetText("Soft-idle timeout")

    local idleDesc = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    idleDesc:SetPoint("TOPLEFT", idleHeader, "BOTTOMLEFT", 0, -4)
    idleDesc:SetWidth(520)
    idleDesc:SetJustifyH("LEFT")
    idleDesc:SetText("Count time as Idle immediately on /afk, or after standing still out of combat and casting:")

    wipe(idleButtons)
    local btnX = 18
    for _, preset in ipairs(addon.IDLE_PRESETS) do
        local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        btn:SetSize((preset.value == 0) and 86 or 58, 22)
        btn:SetPoint("TOPLEFT", panel, "TOPLEFT", btnX, -304)
        btn:SetText(preset.label)
        btn.presetValue = preset.value
        btn:SetScript("OnClick", function()
            addon.settings.idleThresholdSec = preset.value
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            RefreshOptionControls()
        end)
        table.insert(idleButtons, btn)
        btnX = btnX + btn:GetWidth() + 6
    end

    checkboxes.debugMode = CreateOptionCheckbox(
        panel,
        "PlayTimeStatsOptDebug",
        "Debug mode",
        "Surface raw Lua errors instead of suppressing restricted API failures silently.",
        -344,
        function(checked)
            addon.settings.debugMode = checked
        end
    )

    local actionHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    actionHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -400)
    actionHeader:SetText("Actions and Data")

    local openBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openBtn:SetSize(110, 24)
    openBtn:SetPoint("TOPLEFT", actionHeader, "BOTTOMLEFT", 0, -8)
    openBtn:SetText("Open Stats")
    openBtn:SetScript("OnClick", function()
        addon.ShowMainWindow()
    end)

    local previewBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    previewBtn:SetSize(136, 24)
    previewBtn:SetPoint("LEFT", openBtn, "RIGHT", 8, 0)
    previewBtn:SetText("Toggle Test Preview")
    previewBtn:SetScript("OnClick", function()
        addon.ToggleTestPreview()
    end)

    local resetCharBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetCharBtn:SetSize(156, 24)
    resetCharBtn:SetPoint("TOPLEFT", openBtn, "BOTTOMLEFT", 0, -8)
    resetCharBtn:SetText("Reset Current Character")
    resetCharBtn:SetScript("OnClick", function()
        StaticPopup_Show("PLAYTIMESTATS_RESET_CHAR")
    end)

    local resetAllBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetAllBtn:SetSize(118, 24)
    resetAllBtn:SetPoint("LEFT", resetCharBtn, "RIGHT", 8, 0)
    resetAllBtn:SetText("Reset All Data")
    resetAllBtn:SetScript("OnClick", function()
        StaticPopup_Show("PLAYTIMESTATS_RESET_ALL")
    end)

    panel:SetScript("OnShow", RefreshOptionControls)

    optionsPanel = panel
    addon:RegisterSettingsPanel(panel)
    return panel
end
