local ADDON_NAME, addon = ...

-- ============================================================================
-- Shared Toggles & Slash Commands
-- ============================================================================

function addon.ToggleTrackingEnabled()
    if not addon.settings then
        return
    end
    addon.settings.enabled = (addon.settings.enabled == false)
    addon.UpdateMinimapAppearance()
    addon.RefreshOptionsUI()
    addon.RefreshUI()
    if addon.settings.enabled then
        addon.Print("Activity tracking resumed.")
    else
        addon.Print("Activity tracking paused.")
    end
end

function addon.ToggleTestPreview()
    addon.isTestPreviewActive = not addon.isTestPreviewActive
    if addon.isTestPreviewActive then
        addon.Print("Test preview enabled (6 sample characters, saved data untouched).")
        addon.ShowMainWindow()
    else
        addon.Print("Test preview disabled (showing live data).")
        addon.RefreshUI()
    end
end

local function PrintSlashHelp()
    addon.Print("Commands:")
    addon.Print("  /pts - Toggle the PlayTimeStats window")
    addon.Print("  /pts settings - Open Blizzard Settings")
    addon.Print("  /pts sync - Request official /played from server")
    addon.Print("  /pts pause - Pause or resume activity tracking")
    addon.Print("  /pts test - Toggle multi-character showcase preview")
end

local function HandleSlashCommand(msg)
    local cmd = string.lower(string.match(msg or "", "^%s*(%S*)") or "")
    if cmd == "" or cmd == "show" or cmd == "toggle" then
        addon.ToggleMainWindow()
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        addon:OpenSettings()
    elseif cmd == "sync" or cmd == "played" then
        addon.RequestPlayedNow(true)
    elseif cmd == "pause" or cmd == "resume" then
        addon.ToggleTrackingEnabled()
    elseif cmd == "test" or cmd == "preview" then
        addon.ToggleTestPreview()
    else
        PrintSlashHelp()
    end
end

-- ============================================================================
-- Bootstrap Lifecycle
-- ============================================================================

local bootFrame = CreateFrame("Frame")
bootFrame:RegisterEvent("ADDON_LOADED")
bootFrame:RegisterEvent("PLAYER_LOGIN")
bootFrame:RegisterEvent("UI_SCALE_CHANGED")
bootFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")

bootFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then
            return
        end
        addon.InitDatabase()
        addon.InitOptions()
        SLASH_PLAYTIMESTATS1 = "/pts"
        SLASH_PLAYTIMESTATS2 = "/playtimestats"
        SlashCmdList["PLAYTIMESTATS"] = HandleSlashCommand
    elseif event == "PLAYER_LOGIN" then
        addon.UpdateCurrentCharacterMeta()
        addon.InitTracker()
        addon.InitMinimap()
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        addon.UpdateMinimapButtonPosition()
    end
end)
