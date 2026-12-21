local ADDON_NAME, addon = ...

local MINIMAP_SHAPES = {
    ROUND = { true, true, true, true },
    SQUARE = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, false, true },
    ["SIDE-RIGHT"] = { true, false, true, false },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

local function GetSavedAngle()
    if addon.settings and type(addon.settings.minimapAngle) == "number" then
        return addon.settings.minimapAngle
    end
    return 220
end

local function SaveAngle(angle)
    if addon.settings then
        addon.settings.minimapAngle = angle
    end
end

function addon.UpdateMinimapButtonPosition()
    local btn = addon.minimapButton
    if not btn or not Minimap or btn:GetParent() ~= Minimap then
        return
    end

    local width = addon.SafeNumber(Minimap:GetWidth(), 140) or 140
    local height = addon.SafeNumber(Minimap:GetHeight(), 140) or 140
    if width <= 0 then width = 140 end
    if height <= 0 then height = 140 end

    local rimOffset = (width >= 180) and 5 or 10
    local rx = (width * 0.5) + rimOffset
    local ry = (height * 0.5) + rimOffset

    local rad = math.rad(GetSavedAngle())
    local cos = math.cos(rad)
    local sin = math.sin(rad)

    local shape = (GetMinimapShape and GetMinimapShape()) or "ROUND"
    local quad = MINIMAP_SHAPES[shape] or MINIMAP_SHAPES.ROUND
    local quadrantIndex = 1
    if cos < 0 then
        quadrantIndex = quadrantIndex + 1
    end
    if sin > 0 then
        quadrantIndex = quadrantIndex + 2
    end

    local x, y
    if quad[quadrantIndex] then
        x = cos * rx
        y = sin * ry
    else
        x = math.max(-rx, math.min(rx, cos * rx * 1.4142))
        y = math.max(-ry, math.min(ry, sin * ry * 1.4142))
    end

    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function addon.UpdateMinimapAppearance()
    local btn = addon.minimapButton
    if not btn then
        return
    end
    local enabled = not (addon.settings and addon.settings.enabled == false)
    if btn.icon then
        btn.icon:SetDesaturated(not enabled)
        btn.icon:SetAlpha(enabled and 1.0 or 0.55)
    end
end

function addon.UpdateMinimapVisibility()
    local btn = addon.minimapButton
    if not btn then
        return
    end
    local show = not (addon.settings and addon.settings.showMinimap == false)
    btn:SetShown(show)
end

function addon.InitMinimap()
    if addon.minimapButton or not Minimap then
        return addon.minimapButton
    end

    local btn = CreateFrame("Button", ADDON_NAME .. "MinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetFixedFrameStrata(true)
    btn:SetFixedFrameLevel(true)
    btn:RegisterForClicks("AnyUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(25, 25)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 0)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = btn:CreateTexture("$parentIcon", "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    icon:SetTexture(addon.ICON_PATH)
    icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
    btn.icon = icon
    btn.Icon = icon

    local mask = btn:CreateMaskTexture()
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("CircleMaskScalable") then
        mask:SetAtlas("CircleMaskScalable", false)
        mask:SetAllPoints(icon)
    else
        mask:SetTexture(
            "Interface\\CharacterFrame\\TempPortraitAlphaMask",
            "CLAMPTOBLACKADDITIVE",
            "CLAMPTOBLACKADDITIVE"
        )
        mask:SetSize(27, 27)
        mask:SetPoint("CENTER", icon, "CENTER", 0, 0)
    end
    icon:AddMaskTexture(mask)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetVertexColor(0.92, 0.76, 0.48)

    btn:SetScript("OnDragStart", function(selfBtn)
        if selfBtn:GetParent() ~= Minimap then
            return
        end
        selfBtn:LockHighlight()
        selfBtn:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            if mx and my and scale and scale > 0 then
                local angle = math.deg(math.atan2((cy / scale) - my, (cx / scale) - mx))
                SaveAngle(angle)
                addon.UpdateMinimapButtonPosition()
            end
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn:SetScript("OnUpdate", nil)
        selfBtn:UnlockHighlight()
    end)

    btn:SetScript("OnClick", function(_, button)
        if button == "LeftButton" then
            if IsShiftKeyDown and IsShiftKeyDown() then
                addon.ToggleTrackingEnabled()
            else
                addon.ToggleMainWindow()
            end
        elseif button == "RightButton" then
            addon:OpenSettings()
        end
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
        GameTooltip:AddLine(addon.TITLE, 1.0, 0.82, 0.0)
        local summary = addon.GetAccountSummary()
        GameTooltip:AddLine("Account /played: " .. addon.FormatDuration(summary.totalPlayed), 0.94, 0.90, 0.82)
        if addon.IsRestrictedPvP and addon.IsRestrictedPvP() then
            GameTooltip:AddLine("Status: Paused (Battleground/Arena)", 0.75, 0.72, 0.66)
        elseif addon.settings and addon.settings.enabled == false then
            GameTooltip:AddLine("Status: Tracking paused", 0.75, 0.72, 0.66)
        else
            GameTooltip:AddLine("Status: Tracking active", 0.44, 0.70, 0.42)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-Click: Open Stats", 1.0, 1.0, 1.0)
        GameTooltip:AddLine("Right-Click: Open Settings", 1.0, 1.0, 1.0)
        GameTooltip:AddLine("Shift+Left-Click: Pause/Resume tracking", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("Drag: Move icon", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    Minimap:HookScript("OnSizeChanged", function()
        addon.UpdateMinimapButtonPosition()
    end)
    hooksecurefunc(Minimap, "SetScale", function()
        addon.UpdateMinimapButtonPosition()
    end)
    if MinimapCluster and MinimapCluster.SetScale then
        hooksecurefunc(MinimapCluster, "SetScale", function()
            addon.UpdateMinimapButtonPosition()
        end)
    end
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Exit", function()
            addon.UpdateMinimapButtonPosition()
        end, btn)
    end

    addon.minimapButton = btn
    addon.UpdateMinimapButtonPosition()
    addon.UpdateMinimapAppearance()
    addon.UpdateMinimapVisibility()
    return btn
end

function PlayTimeStats_OnAddonCompartmentClick(_, buttonName)
    if buttonName == "RightButton" then
        addon:OpenSettings()
    else
        addon.ToggleMainWindow()
    end
end
