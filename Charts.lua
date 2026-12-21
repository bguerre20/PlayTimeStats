local _, addon = ...

local TWO_PI = math.pi * 2
local SLICE_U = 44 / 128
local SLICE_U2 = 1 - SLICE_U

local function SetColorWithBoost(tex, rgb, boost, alpha)
    local b = boost or 0
    local r = math.min(1, (rgb[1] or 0.7) + b)
    local g = math.min(1, (rgb[2] or 0.7) + b)
    local bl = math.min(1, (rgb[3] or 0.7) + b)
    tex:SetColorTexture(r, g, bl, alpha or 1)
end

local function SetVertexColorWithBoost(tex, rgb, boost, alpha)
    local b = boost or 0
    local r = math.min(1, (rgb[1] or 0.7) + b)
    local g = math.min(1, (rgb[2] or 0.7) + b)
    local bl = math.min(1, (rgb[3] or 0.7) + b)
    tex:SetVertexColor(r, g, bl, alpha or 1)
end

-- ============================================================================
-- Shared Sculpted Concave-Notched 9-Slice Metallic Border & Swatch Helpers
-- ============================================================================

function addon.CreateNotchedBorder(parent, target, cornerSize, layer, sublevel)
    local cs = cornerSize or 8
    local drawLayer = layer or "OVERLAY"
    local drawSub = sublevel or 1
    local texPath = addon.NOTCHED_BORDER_PATH
    local tint = addon.COLORS.borderTint

    local function MakePiece(u0, u1, v0, v1)
        local t = parent:CreateTexture(nil, drawLayer, nil, drawSub)
        t:SetTexture(texPath)
        t:SetTexCoord(u0, u1, v0, v1)
        t:SetVertexColor(tint[1], tint[2], tint[3], 1.0)
        return t
    end

    local tl = MakePiece(0, SLICE_U, 0, SLICE_U)
    tl:SetPoint("TOPLEFT", target, "TOPLEFT", 0, 0)

    local tr = MakePiece(SLICE_U2, 1, 0, SLICE_U)
    tr:SetPoint("TOPRIGHT", target, "TOPRIGHT", 0, 0)

    local bl = MakePiece(0, SLICE_U, SLICE_U2, 1)
    bl:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", 0, 0)

    local br = MakePiece(SLICE_U2, 1, SLICE_U2, 1)
    br:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 0, 0)

    local top = MakePiece(SLICE_U, SLICE_U2, 0, SLICE_U)
    top:SetPoint("TOPLEFT", tl, "TOPRIGHT", 0, 0)
    top:SetPoint("TOPRIGHT", tr, "TOPLEFT", 0, 0)

    local bottom = MakePiece(SLICE_U, SLICE_U2, SLICE_U2, 1)
    bottom:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT", 0, 0)

    local left = MakePiece(0, SLICE_U, SLICE_U, SLICE_U2)
    left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", bl, "TOPLEFT", 0, 0)

    local right = MakePiece(SLICE_U2, 1, SLICE_U, SLICE_U2)
    right:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT", 0, 0)

    local pieces = { tl, tr, bl, br, top, bottom, left, right }

    local border = {
        pieces = pieces,
        tl = tl,
        tr = tr,
        bl = bl,
        br = br,
        top = top,
        bottom = bottom,
        left = left,
        right = right,
    }

    function border.SetCornerSize(selfBorder, newSize)
        local s = math.max(3, newSize or 8)
        selfBorder.tl:SetSize(s, s)
        selfBorder.tr:SetSize(s, s)
        selfBorder.bl:SetSize(s, s)
        selfBorder.br:SetSize(s, s)
        selfBorder.top:SetHeight(s)
        selfBorder.bottom:SetHeight(s)
        selfBorder.left:SetWidth(s)
        selfBorder.right:SetWidth(s)
    end

    function border.SetTint(selfBorder, colorTbl, alpha)
        local c = colorTbl or addon.COLORS.borderTint
        local a = alpha or 1.0
        for _, piece in ipairs(selfBorder.pieces) do
            piece:SetVertexColor(c[1], c[2], c[3], a)
        end
    end

    function border.SetShown(selfBorder, shown)
        for _, piece in ipairs(selfBorder.pieces) do
            piece:SetShown(shown)
        end
    end

    border:SetCornerSize(cs)
    return border
end

function addon.CreateFramedSwatch(parent, size)
    local s = size or 12
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(s, s)

    local bg = box:CreateTexture(nil, "BORDER", nil, 0)
    bg:SetPoint("TOPLEFT", box, "TOPLEFT", 1.5, -1.5)
    bg:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1.5, 1.5)
    bg:SetColorTexture(0.08, 0.07, 0.06, 0.90)

    local fill = box:CreateTexture(nil, "ARTWORK", nil, 0)
    fill:SetPoint("TOPLEFT", box, "TOPLEFT", 1.5, -1.5)
    fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1.5, 1.5)
    fill:SetTexture(addon.BAR_TEXTURE_PATH)
    fill:SetVertexColor(0.5, 0.5, 0.5, 1.0)
    box.fill = fill

    box.border = addon.CreateNotchedBorder(box, box, math.max(4, math.floor(s * 0.42)), "OVERLAY", 2)

    function box.SetSwatchColor(selfBox, rgb, alpha)
        SetVertexColorWithBoost(selfBox.fill, rgb, 0, alpha or 1.0)
    end

    return box
end

-- ============================================================================
-- 1. Sculpted Part-to-Whole Donut Chart (Anti-Aliased Bezel + Radial Wedges)
-- ============================================================================

local function PositionWedge(tex, innerR, outerR, a0, a1)
    local s0, c0 = math.sin(a0), math.cos(a0)
    local s1, c1 = math.sin(a1), math.cos(a1)

    local p1x, p1y = outerR * s0, outerR * c0
    local p2x, p2y = innerR * s0, innerR * c0
    local p3x, p3y = outerR * s1, outerR * c1
    local p4x, p4y = innerR * s1, innerR * c1

    -- Base texture is 2x2 centered at (0,0): UL=(-1,1), LL=(-1,-1), UR=(1,1), LR=(1,-1)
    tex:SetVertexOffset(1, p1x + 1, p1y - 1)
    tex:SetVertexOffset(2, p2x + 1, p2y + 1)
    tex:SetVertexOffset(3, p3x - 1, p3y - 1)
    tex:SetVertexOffset(4, p4x - 1, p4y + 1)
end

function addon.CreateDonutChart(parent, opts)
    opts = opts or {}
    local diameter = opts.diameter or 108
    local maxSegments = opts.segments or 90
    local outerR = diameter * 0.5
    -- Wedges tuck cleanly underneath the 256x256 anti-aliased bezel rims (inner ~0.595, outer ~0.890)
    local wedgeInnerR = outerR * 0.55
    local wedgeOuterR = outerR * 0.94
    local hitInnerR = outerR * 0.55
    local hitOuterR = outerR * 0.96
    local legendWidth = opts.legendWidth or 146

    local widget = CreateFrame("Frame", nil, parent)
    widget:SetSize(diameter + 12 + legendWidth, diameter + 10)

    local ringFrame = CreateFrame("Frame", nil, widget)
    ringFrame:SetSize(diameter, diameter)
    ringFrame:SetPoint("LEFT", widget, "LEFT", 0, 0)
    ringFrame:EnableMouse(true)

    -- Dark iron backing ring so slice gaps render as crisp dark gauge dividers
    local backingSegments = {}
    local segments = {}
    for i = 1, maxSegments do
        local btex = ringFrame:CreateTexture(nil, "BORDER", nil, 0)
        btex:SetSize(2, 2)
        btex:SetPoint("CENTER", ringFrame, "CENTER", 0, 0)
        btex:SetColorTexture(0.08, 0.06, 0.05, 1.0)
        btex:Hide()
        backingSegments[i] = btex

        local tex = ringFrame:CreateTexture(nil, "ARTWORK", nil, 0)
        tex:SetSize(2, 2)
        tex:SetPoint("CENTER", ringFrame, "CENTER", 0, 0)
        tex:SetColorTexture(0.25, 0.22, 0.18, 1.0)
        tex:Hide()
        segments[i] = tex
    end

    -- Smooth 256x256 anti-aliased metallic-bronze circular bezel + ring shading + dark medallion
    local bezel = ringFrame:CreateTexture(nil, "OVERLAY", nil, 1)
    bezel:SetAllPoints(ringFrame)
    bezel:SetTexture(addon.DONUT_BEZEL_PATH)
    bezel:SetVertexColor(
        addon.COLORS.bezelTint[1],
        addon.COLORS.bezelTint[2],
        addon.COLORS.bezelTint[3],
        1.0
    )

    local centerPrimary = ringFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    centerPrimary:SetDrawLayer("OVERLAY", 4)
    centerPrimary:SetPoint("CENTER", ringFrame, "CENTER", 0, 6)
    centerPrimary:SetTextColor(1.0, 0.82, 0.0)
    centerPrimary:SetText("--")

    local centerSecondary = ringFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    centerSecondary:SetDrawLayer("OVERLAY", 4)
    centerSecondary:SetPoint("TOP", centerPrimary, "BOTTOM", 0, -1)
    centerSecondary:SetTextColor(0.75, 0.72, 0.66)
    centerSecondary:SetText("No data")

    local legendRows = {}
    local maxLegend = 4
    for i = 1, maxLegend do
        local row = CreateFrame("Button", nil, widget)
        row:SetSize(legendWidth, 24)
        row:SetPoint("TOPLEFT", ringFrame, "TOPRIGHT", 12, -((i - 1) * 26) - 6)

        local hl = row:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints(row)
        hl:SetColorTexture(0.85, 0.65, 0.35, 0.14)
        hl:Hide()
        row.hl = hl

        local swatch = addon.CreateFramedSwatch(row, 12)
        swatch:SetPoint("LEFT", row, "LEFT", 3, 0)
        row.swatch = swatch

        local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("LEFT", swatch, "RIGHT", 6, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetWidth(56)
        row.nameText = nameText

        local valText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        valText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        valText:SetJustifyH("RIGHT")
        valText:SetTextColor(0.92, 0.88, 0.80)
        row.valText = valText

        row:Hide()
        legendRows[i] = row
    end

    widget.ringFrame = ringFrame
    widget.backingSegments = backingSegments
    widget.segments = segments
    widget.bezel = bezel
    widget.legendRows = legendRows
    widget.slices = {}
    widget.hoveredIndex = nil

    local function ShowSliceTooltip(owner, slice)
        if not slice then
            GameTooltip:Hide()
            return
        end
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        local c = slice.color or addon.COLORS.gold
        GameTooltip:AddLine(slice.label, c[1], c[2], c[3])
        GameTooltip:AddLine(
            string.format("%s (%s)", addon.FormatDuration(slice.value), slice.pctText or "0%"),
            1.0, 1.0, 1.0
        )
        if slice.desc and slice.desc ~= "" then
            GameTooltip:AddLine(slice.desc, 0.72, 0.70, 0.65, true)
        end
        GameTooltip:Show()
    end

    local function ApplyHover(idx)
        if widget.hoveredIndex == idx then
            return
        end
        widget.hoveredIndex = idx
        local bt = idx and addon.COLORS.bezelTintHover or addon.COLORS.bezelTint
        bezel:SetVertexColor(bt[1], bt[2], bt[3], 1.0)

        for i = 1, maxSegments do
            local seg = segments[i]
            if seg.sliceIndex and widget.slices[seg.sliceIndex] then
                local s = widget.slices[seg.sliceIndex]
                local boost = (idx == seg.sliceIndex) and 0.13 or 0
                SetColorWithBoost(seg, s.color, boost, 1.0)
            end
        end
        for i, row in ipairs(legendRows) do
            if row:IsShown() then
                local isHovered = (idx == i)
                row.hl:SetShown(isHovered)
                row.swatch.border:SetTint(
                    isHovered and addon.COLORS.borderTintHover or addon.COLORS.borderTint,
                    1.0
                )
            end
        end
    end

    for i, row in ipairs(legendRows) do
        row:SetScript("OnEnter", function(selfBtn)
            local slice = widget.slices[i]
            if slice then
                ApplyHover(i)
                ShowSliceTooltip(selfBtn, slice)
            end
        end)
        row:SetScript("OnLeave", function()
            ApplyHover(nil)
            GameTooltip:Hide()
        end)
    end

    ringFrame:SetScript("OnEnter", function(selfFrame)
        selfFrame:SetScript("OnUpdate", function()
            if #widget.slices == 0 then
                return
            end
            local cx, cy = selfFrame:GetCenter()
            local scale = selfFrame:GetEffectiveScale()
            local mx, my = GetCursorPosition()
            if not (cx and cy and scale and scale > 0) then
                return
            end
            local dx = (mx / scale) - cx
            local dy = (my / scale) - cy
            local r = math.sqrt((dx * dx) + (dy * dy))
            if r < hitInnerR or r > hitOuterR then
                ApplyHover(nil)
                GameTooltip:Hide()
                return
            end
            local ang = math.atan2(dx, dy)
            if ang < 0 then
                ang = ang + TWO_PI
            end
            local found
            for idx, s in ipairs(widget.slices) do
                if ang >= s.startAngle and ang <= s.endAngle then
                    found = idx
                    break
                end
            end
            if found then
                ApplyHover(found)
                ShowSliceTooltip(selfFrame, widget.slices[found])
            else
                ApplyHover(nil)
                GameTooltip:Hide()
            end
        end)
    end)

    ringFrame:SetScript("OnLeave", function(selfFrame)
        selfFrame:SetScript("OnUpdate", nil)
        ApplyHover(nil)
        GameTooltip:Hide()
    end)

    function widget:SetData(rawSlices, primaryText, secondaryText, emptyText)
        self.hoveredIndex = nil
        wipe(self.slices)
        bezel:SetVertexColor(
            addon.COLORS.bezelTint[1],
            addon.COLORS.bezelTint[2],
            addon.COLORS.bezelTint[3],
            1.0
        )

        local total = 0
        for _, s in ipairs(rawSlices or {}) do
            if (s.value or 0) > 0 then
                total = total + s.value
            end
        end

        for i = 1, maxSegments do
            segments[i].sliceIndex = nil
            segments[i]:Hide()
            backingSegments[i]:Hide()
        end

        if total <= 0 then
            -- Render recessed empty gauge track behind the smooth circular bezel
            local step = TWO_PI / maxSegments
            for i = 1, maxSegments do
                local a0 = (i - 1) * step
                local a1 = (i * step) + 0.008
                local seg = segments[i]
                PositionWedge(seg, wedgeInnerR, wedgeOuterR, a0, a1)
                seg:SetColorTexture(0.12, 0.10, 0.09, 1.0)
                seg:Show()
            end
            centerPrimary:SetText("--")
            centerSecondary:SetText(emptyText or "No data")
            for i, row in ipairs(legendRows) do
                local s = rawSlices and rawSlices[i]
                if s then
                    row.swatch:SetSwatchColor(s.color, 0.65)
                    row.swatch.border:SetTint(addon.COLORS.borderTint, 0.70)
                    row.nameText:SetText(s.label)
                    row.valText:SetText("0m")
                    row.hl:Hide()
                    row:Show()
                else
                    row:Hide()
                end
            end
            return
        end

        local activeSlices = {}
        for _, s in ipairs(rawSlices) do
            if (s.value or 0) > 0 then
                table.insert(activeSlices, s)
            end
        end

        local gapRad = (#activeSlices > 1) and 0.036 or 0
        local cursor = 0
        local segIdx = 1

        for idx, s in ipairs(activeSlices) do
            local frac = s.value / total
            local span = frac * TWO_PI
            local startA = cursor + (gapRad * 0.5)
            local endA = cursor + span - (gapRad * 0.5)
            local backStartA = cursor
            local backEndA = cursor + span
            if endA <= startA then
                startA = cursor
                endA = cursor + math.max(span, 0.03)
                backStartA = startA
                backEndA = endA
            end
            local sliceEntry = {
                key = s.key,
                label = s.label,
                value = s.value,
                color = s.color,
                desc = s.desc,
                pctText = addon.FormatPercent(s.value, total),
                startAngle = cursor,
                endAngle = cursor + span,
            }
            self.slices[idx] = sliceEntry

            local segCount = math.max(1, math.floor((frac * maxSegments) + 0.5))
            local remainingSlots = maxSegments - segIdx + 1
            local remainingSlices = #activeSlices - idx
            if segCount > (remainingSlots - remainingSlices) then
                segCount = math.max(1, remainingSlots - remainingSlices)
            end

            local subStep = (endA - startA) / segCount
            local backStep = (backEndA - backStartA) / segCount
            for j = 1, segCount do
                if segIdx > maxSegments then
                    break
                end
                local ba0 = backStartA + ((j - 1) * backStep)
                local ba1 = backStartA + (j * backStep) + 0.008
                local bseg = backingSegments[segIdx]
                PositionWedge(bseg, wedgeInnerR, wedgeOuterR, ba0, ba1)
                bseg:Show()

                local a0 = startA + ((j - 1) * subStep)
                local a1 = startA + (j * subStep)
                if j < segCount then
                    a1 = a1 + 0.008
                end
                local seg = segments[segIdx]
                PositionWedge(seg, wedgeInnerR, wedgeOuterR, a0, a1)
                SetColorWithBoost(seg, s.color, 0, 1.0)
                seg.sliceIndex = idx
                seg:Show()
                segIdx = segIdx + 1
            end
            cursor = cursor + span
        end

        centerPrimary:SetText(primaryText or addon.FormatHoursCompact(total))
        centerSecondary:SetText(secondaryText or "Tracked")

        for i = 1, maxLegend do
            local row = legendRows[i]
            local s = self.slices[i]
            if s then
                row.swatch:SetSwatchColor(s.color, 1.0)
                row.swatch.border:SetTint(addon.COLORS.borderTint, 1.0)
                row.nameText:SetText(s.label)
                row.valText:SetText(string.format("%s (%s)", addon.FormatHoursCompact(s.value), s.pctText))
                row.hl:Hide()
                row:Show()
            else
                row:Hide()
            end
        end
    end

    return widget
end

-- ============================================================================
-- 2. Damage-Meter Style Horizontal Bar Chart (Shaded Fill + Notched Corners)
-- ============================================================================

function addon.CreateHorizontalBarChart(parent, opts)
    opts = opts or {}
    local totalWidth = opts.width or 322
    local visibleRows = opts.visibleRows or opts.maxRows or 4
    local rowHeight = opts.rowHeight or 29
    local barHeight = opts.barHeight or 22
    local scrollable = opts.scrollable == true
    local scrollName = opts.scrollName
    local scrollGutter = scrollable and 24 or 0
    local barOuterW = math.max(90, totalWidth - scrollGutter)
    local barInset = 3
    local barAreaLeft = barInset
    local barAreaW = math.max(80, barOuterW - (barInset * 2))

    local barBodyH = visibleRows * rowHeight
    local chartHeight = barBodyH + 18
    local widget = CreateFrame("Frame", nil, parent)
    widget:SetSize(totalWidth, chartHeight)

    -- Faint vertical reference ticks (0%, 50%, 100% of honest zero-baseline scale)
    local guideFracs = { 0, 0.5, 1.0 }
    local tickLabels = {}

    for i, frac in ipairs(guideFracs) do
        local xOff = barAreaLeft + (barAreaW * frac)
        local line = widget:CreateTexture(nil, "BACKGROUND")
        line:SetSize(1, barBodyH)
        line:SetPoint("TOPLEFT", widget, "TOPLEFT", xOff, 0)
        line:SetColorTexture(0.85, 0.72, 0.45, (i == 2) and 0.14 or 0.10)

        local tick = widget:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        if i == 1 then
            tick:SetPoint("TOPLEFT", widget, "TOPLEFT", barAreaLeft, -barBodyH - 2)
            tick:SetJustifyH("LEFT")
        elseif i == 3 then
            tick:SetPoint("TOPRIGHT", widget, "TOPLEFT", barAreaLeft + barAreaW, -barBodyH - 2)
            tick:SetJustifyH("RIGHT")
        else
            tick:SetPoint("TOP", line, "BOTTOM", 0, -2)
            tick:SetJustifyH("CENTER")
        end
        tick:SetTextColor(0.62, 0.58, 0.52)
        tick:SetText("0%")
        tickLabels[i] = tick
    end

    local currentItems = {}
    local currentDenom = 0
    local currentScaleCapPct = 100
    local rows = {}
    local scrollFrame

    local function RenderVisibleRows()
        local totalCount = #currentItems
        local offset = 0
        if scrollFrame then
            FauxScrollFrame_Update(scrollFrame, totalCount, visibleRows, rowHeight)
            offset = FauxScrollFrame_GetOffset(scrollFrame)
        end

        for i = 1, visibleRows do
            local row = rows[i]
            local item = currentItems[offset + i]
            if item then
                local pct = (currentDenom > 0) and ((item.value / currentDenom) * 100) or 0
                local pctText = addon.FormatPercent(item.value, currentDenom)
                item.pctText = pctText
                row.itemData = item
                row.label:SetText(item.label)
                row.valText:SetText(string.format("%s · %s", addon.FormatHoursCompact(item.value), pctText))
                row.border:SetTint(addon.COLORS.borderTint, 1.0)
                row.hoverSheen:Hide()

                if item.value > 0 and currentDenom > 0 then
                    local frac = math.min(1, pct / currentScaleCapPct)
                    row.fill:SetWidth(math.max(4, barAreaW * frac))
                    SetVertexColorWithBoost(row.fill, item.color, 0, 0.95)
                    row.fill:Show()
                    row.fillCap:SetShown(frac < 0.99)
                else
                    row.fill:Hide()
                    row.fillCap:Hide()
                end
                row:Show()
            else
                row.itemData = nil
                row:Hide()
            end
        end
    end

    local function OnBarMouseWheel(_, delta)
        if not scrollFrame then
            return
        end
        local sb = scrollFrame.ScrollBar or (scrollName and _G[scrollName .. "ScrollBar"])
        if not sb or not sb:IsShown() then
            return
        end
        local minVal, maxVal = sb:GetMinMaxValues()
        local cur = sb:GetValue() or 0
        local nextVal = math.max(minVal or 0, math.min(maxVal or 0, cur - (delta * rowHeight)))
        sb:SetValue(nextVal)
    end

    if scrollable then
        scrollFrame = CreateFrame("ScrollFrame", scrollName, widget, "FauxScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, 0)
        scrollFrame:SetPoint("TOPRIGHT", widget, "TOPRIGHT", -scrollGutter, 0)
        scrollFrame:SetHeight(barBodyH)
        scrollFrame:SetScript("OnVerticalScroll", function(selfScroll, offset)
            FauxScrollFrame_OnVerticalScroll(selfScroll, offset, rowHeight, RenderVisibleRows)
        end)
        widget.scrollFrame = scrollFrame
    end

    for i = 1, visibleRows do
        local row = CreateFrame("Button", nil, widget)
        row:SetSize(barOuterW, rowHeight)
        row:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, -((i - 1) * rowHeight))
        if scrollable then
            row:EnableMouseWheel(true)
            row:SetScript("OnMouseWheel", OnBarMouseWheel)
        end

        local barBox = CreateFrame("Frame", nil, row)
        barBox:SetSize(barOuterW, barHeight)
        barBox:SetPoint("CENTER", row, "CENTER", 0, 0)
        row.barBox = barBox

        local track = barBox:CreateTexture(nil, "BORDER", nil, 0)
        track:SetPoint("TOPLEFT", barBox, "TOPLEFT", barInset, -barInset)
        track:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -barInset, barInset)
        track:SetColorTexture(0.08, 0.07, 0.06, 0.90)
        row.track = track

        local fill = barBox:CreateTexture(nil, "ARTWORK", nil, 0)
        fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
        fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0)
        fill:SetWidth(2)
        fill:SetTexture(addon.BAR_TEXTURE_PATH)
        fill:SetVertexColor(0.5, 0.5, 0.5, 0.95)
        fill:Hide()
        row.fill = fill

        local fillCap = barBox:CreateTexture(nil, "ARTWORK", nil, 1)
        fillCap:SetWidth(1)
        fillCap:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
        fillCap:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
        fillCap:SetColorTexture(1.0, 0.96, 0.88, 0.30)
        fillCap:Hide()
        row.fillCap = fillCap

        local hoverSheen = barBox:CreateTexture(nil, "ARTWORK", nil, 2)
        hoverSheen:SetAllPoints(track)
        hoverSheen:SetColorTexture(1.0, 0.92, 0.72, 0.10)
        hoverSheen:Hide()
        row.hoverSheen = hoverSheen

        local cornerSz = (barHeight >= 23) and 9 or 8
        row.border = addon.CreateNotchedBorder(barBox, barBox, cornerSz, "OVERLAY", 1)

        local label = barBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetDrawLayer("OVERLAY", 4)
        label:SetPoint("LEFT", barBox, "LEFT", 10, 0)
        label:SetWidth(124)
        label:SetJustifyH("LEFT")
        label:SetTextColor(0.98, 0.96, 0.92)
        label:SetShadowOffset(1, -1)
        label:SetShadowColor(0, 0, 0, 0.95)
        row.label = label

        local valText = barBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valText:SetDrawLayer("OVERLAY", 4)
        valText:SetPoint("RIGHT", barBox, "RIGHT", -10, 0)
        valText:SetWidth(116)
        valText:SetJustifyH("RIGHT")
        valText:SetTextColor(1.0, 0.92, 0.74)
        valText:SetShadowOffset(1, -1)
        valText:SetShadowColor(0, 0, 0, 0.95)
        row.valText = valText

        row:SetScript("OnEnter", function(selfBtn)
            local item = selfBtn.itemData
            if not item then
                return
            end
            selfBtn.hoverSheen:Show()
            selfBtn.border:SetTint(addon.COLORS.borderTintHover, 1.0)
            if item.value > 0 then
                SetVertexColorWithBoost(selfBtn.fill, item.color, 0.12, 1.0)
            end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            local c = item.color or addon.COLORS.gold
            GameTooltip:AddLine(item.label, c[1], c[2], c[3])
            GameTooltip:AddLine(
                string.format("%s (%s of tracked time)", addon.FormatDuration(item.value), item.pctText or "0%"),
                1.0, 1.0, 1.0
            )
            if item.desc and item.desc ~= "" then
                GameTooltip:AddLine(item.desc, 0.72, 0.70, 0.65, true)
            end
            GameTooltip:Show()
        end)

        row:SetScript("OnLeave", function(selfBtn)
            selfBtn.hoverSheen:Hide()
            selfBtn.border:SetTint(addon.COLORS.borderTint, 1.0)
            local item = selfBtn.itemData
            if item and item.value > 0 then
                SetVertexColorWithBoost(selfBtn.fill, item.color, 0, 0.95)
            end
            GameTooltip:Hide()
        end)

        rows[i] = row
    end

    widget.rows = rows
    widget.tickLabels = tickLabels

    function widget.SetData(_, items, trackedDenom)
        currentItems = items or {}
        currentDenom = math.max(tonumber(trackedDenom) or 0, 0)
        local maxPct = 0
        for _, item in ipairs(currentItems) do
            local pct = (currentDenom > 0) and ((item.value / currentDenom) * 100) or 0
            if pct > maxPct then
                maxPct = pct
            end
        end

        -- Honest, rounded zero-baseline upper bound across all categories
        if maxPct <= 0 then
            currentScaleCapPct = 100
        elseif maxPct <= 18 then
            currentScaleCapPct = 20
        elseif maxPct <= 36 then
            currentScaleCapPct = 40
        elseif maxPct <= 55 then
            currentScaleCapPct = 60
        elseif maxPct <= 75 then
            currentScaleCapPct = 80
        else
            currentScaleCapPct = 100
        end

        tickLabels[1]:SetText("0%")
        tickLabels[2]:SetText(string.format("%d%%", math.floor(currentScaleCapPct * 0.5)))
        tickLabels[3]:SetText(string.format("%d%%", currentScaleCapPct))

        RenderVisibleRows()
    end

    return widget
end

-- ============================================================================
-- 3. Sculpted 7-Day Daily Stacked Sparkbars (Shaded Fills + Notched Corners)
-- ============================================================================

function addon.CreateDailySparkbars(parent, opts)
    opts = opts or {}
    local totalWidth = opts.width or 406
    local totalHeight = opts.height or 128
    local plotH = totalHeight - 36
    local colCount = 7
    local slotW = math.floor(totalWidth / colCount)
    local barW = math.min(30, slotW - 16)

    local widget = CreateFrame("Frame", nil, parent)
    widget:SetSize(totalWidth, totalHeight)

    -- Thin bronze baseline rule
    local baseline = widget:CreateTexture(nil, "BORDER")
    baseline:SetSize(totalWidth - 12, 1)
    baseline:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", 6, 18)
    baseline:SetColorTexture(0.85, 0.65, 0.35, 0.36)

    local cols = {}
    for i = 1, colCount do
        local col = CreateFrame("Button", nil, widget)
        col:SetSize(slotW, totalHeight)
        col:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", (i - 1) * slotW, 0)

        local hl = col:CreateTexture(nil, "BACKGROUND")
        hl:SetSize(barW + 10, plotH + 8)
        hl:SetPoint("BOTTOM", col, "BOTTOM", 0, 19)
        hl:SetColorTexture(0.85, 0.65, 0.35, 0.12)
        hl:Hide()
        col.hl = hl

        local barBox = CreateFrame("Frame", nil, col)
        barBox:SetWidth(barW)
        barBox:SetHeight(16)
        barBox:SetPoint("BOTTOM", col, "BOTTOM", 0, 19)
        barBox:Hide()
        col.barBox = barBox

        local barBg = barBox:CreateTexture(nil, "BORDER", nil, 0)
        barBg:SetPoint("TOPLEFT", barBox, "TOPLEFT", 2, -2)
        barBg:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -2, 2)
        barBg:SetColorTexture(0.08, 0.07, 0.06, 0.90)

        -- Vertical cylinder shading via 90-degree rotated UI-StatusBar texcoords
        local activeBar = barBox:CreateTexture(nil, "ARTWORK", nil, 0)
        activeBar:SetPoint("BOTTOMLEFT", barBox, "BOTTOMLEFT", 2, 2)
        activeBar:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -2, 2)
        activeBar:SetTexture(addon.BAR_TEXTURE_PATH)
        activeBar:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
        SetVertexColorWithBoost(activeBar, addon.COLORS.active, 0, 0.96)
        activeBar:Hide()
        col.activeBar = activeBar

        local seam = barBox:CreateTexture(nil, "ARTWORK", nil, 1)
        seam:SetHeight(1)
        seam:SetPoint("BOTTOMLEFT", activeBar, "TOPLEFT", 0, 0)
        seam:SetPoint("BOTTOMRIGHT", activeBar, "TOPRIGHT", 0, 0)
        seam:SetColorTexture(0.08, 0.06, 0.05, 0.95)
        seam:Hide()
        col.seam = seam

        local idleBar = barBox:CreateTexture(nil, "ARTWORK", nil, 0)
        idleBar:SetTexture(addon.BAR_TEXTURE_PATH)
        idleBar:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
        SetVertexColorWithBoost(idleBar, addon.COLORS.idle, 0, 0.95)
        idleBar:Hide()
        col.idleBar = idleBar

        col.barBorder = addon.CreateNotchedBorder(barBox, barBox, 7, "OVERLAY", 2)

        local topLabel = col:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        topLabel:SetPoint("BOTTOM", barBox, "TOP", 0, 2)
        topLabel:SetTextColor(0.92, 0.86, 0.74)
        topLabel:SetText("")
        col.topLabel = topLabel

        local dayLabel = col:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        dayLabel:SetPoint("BOTTOM", col, "BOTTOM", 0, 2)
        dayLabel:SetTextColor(0.64, 0.60, 0.54)
        col.dayLabel = dayLabel

        col:SetScript("OnEnter", function(selfBtn)
            local d = selfBtn.dayData
            if not d then
                return
            end
            selfBtn.hl:Show()
            if selfBtn.barBox:IsShown() then
                selfBtn.barBorder:SetTint(addon.COLORS.borderTintHover, 1.0)
                if selfBtn.activeBar:IsShown() then
                    SetVertexColorWithBoost(selfBtn.activeBar, addon.COLORS.active, 0.12, 1.0)
                end
                if selfBtn.idleBar:IsShown() then
                    SetVertexColorWithBoost(selfBtn.idleBar, addon.COLORS.idle, 0.12, 1.0)
                end
            end
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:AddLine(string.format("%s (%s)", d.weekday, d.dateKey), 1.0, 0.82, 0.0)
            GameTooltip:AddLine("Total: " .. addon.FormatDuration(d.total), 1.0, 1.0, 1.0)
            if d.total > 0 then
                GameTooltip:AddLine(
                    string.format("Active: %s (%s)", addon.FormatDuration(d.active), addon.FormatPercent(d.active, d.total)),
                    addon.COLORS.active[1], addon.COLORS.active[2], addon.COLORS.active[3]
                )
                GameTooltip:AddLine(
                    string.format("Idle: %s (%s)", addon.FormatDuration(d.idle), addon.FormatPercent(d.idle, d.total)),
                    addon.COLORS.idle[1], addon.COLORS.idle[2], addon.COLORS.idle[3]
                )
            end
            GameTooltip:Show()
        end)

        col:SetScript("OnLeave", function(selfBtn)
            selfBtn.hl:Hide()
            if selfBtn.barBox:IsShown() then
                selfBtn.barBorder:SetTint(addon.COLORS.borderTint, 1.0)
                if selfBtn.activeBar:IsShown() then
                    SetVertexColorWithBoost(selfBtn.activeBar, addon.COLORS.active, 0, 0.96)
                end
                if selfBtn.idleBar:IsShown() then
                    SetVertexColorWithBoost(selfBtn.idleBar, addon.COLORS.idle, 0, 0.95)
                end
            end
            GameTooltip:Hide()
        end)

        cols[i] = col
    end

    widget.cols = cols

    function widget.SetData(_, days)
        local maxTotal = 0
        local peakIdx = nil
        for i, d in ipairs(days or {}) do
            if d.total > maxTotal then
                maxTotal = d.total
                peakIdx = i
            end
        end

        for i = 1, colCount do
            local col = cols[i]
            local d = days and days[i]
            col.dayData = d
            if d then
                col.dayLabel:SetText((i == colCount) and "Today" or d.weekday)
                if d.total > 0 and maxTotal > 0 then
                    local totalPx = math.max(14, math.floor(((d.total / maxTotal) * plotH) + 0.5))
                    local innerH = math.max(4, totalPx - 4)
                    local activePx = math.floor(((d.active / d.total) * innerH) + 0.5)
                    local idlePx = innerH - activePx
                    if activePx > 0 and idlePx > 0 and innerH >= 4 then
                        if activePx > innerH - 2 then
                            activePx = innerH - 2
                            idlePx = 2
                        end
                    end

                    col.barBox:SetHeight(totalPx)
                    col.barBorder:SetCornerSize(math.min(7, math.floor(totalPx * 0.45)))
                    col.barBorder:SetTint(addon.COLORS.borderTint, 1.0)
                    col.barBox:Show()

                    if activePx > 0 then
                        col.activeBar:SetHeight(activePx)
                        SetVertexColorWithBoost(col.activeBar, addon.COLORS.active, 0, 0.96)
                        col.activeBar:Show()
                    else
                        col.activeBar:Hide()
                    end

                    if idlePx > 0 then
                        col.idleBar:ClearAllPoints()
                        if activePx > 0 then
                            col.seam:Show()
                            col.idleBar:SetPoint("BOTTOMLEFT", col.seam, "TOPLEFT", 0, 0)
                            col.idleBar:SetPoint("BOTTOMRIGHT", col.seam, "TOPRIGHT", 0, 0)
                            col.idleBar:SetPoint("TOP", col.barBox, "TOP", 0, -2)
                        else
                            col.seam:Hide()
                            col.idleBar:SetPoint("BOTTOMLEFT", col.barBox, "BOTTOMLEFT", 2, 2)
                            col.idleBar:SetPoint("BOTTOMRIGHT", col.barBox, "BOTTOMRIGHT", -2, 2)
                            col.idleBar:SetHeight(idlePx)
                        end
                        SetVertexColorWithBoost(col.idleBar, addon.COLORS.idle, 0, 0.95)
                        col.idleBar:Show()
                    else
                        col.seam:Hide()
                        col.idleBar:Hide()
                    end

                    -- Direct Tufte annotation on peak day (and Today if distinct & non-zero)
                    if i == peakIdx or (i == colCount and d.total > 0) then
                        col.topLabel:ClearAllPoints()
                        col.topLabel:SetPoint("BOTTOM", col.barBox, "TOP", 0, 2)
                        col.topLabel:SetText(addon.FormatHoursCompact(d.total))
                        col.topLabel:Show()
                    else
                        col.topLabel:Hide()
                    end
                else
                    col.barBox:Hide()
                    col.activeBar:Hide()
                    col.seam:Hide()
                    col.idleBar:Hide()
                    col.topLabel:Hide()
                end
            else
                col.barBox:Hide()
                col.activeBar:Hide()
                col.seam:Hide()
                col.idleBar:Hide()
                col.topLabel:Hide()
            end
        end
    end

    return widget
end
