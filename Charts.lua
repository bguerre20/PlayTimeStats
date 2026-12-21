local _, addon = ...

local TWO_PI = math.pi * 2

local function SetColorWithBoost(tex, rgb, boost, alpha)
    local b = boost or 0
    local r = math.min(1, (rgb[1] or 0.7) + b)
    local g = math.min(1, (rgb[2] or 0.7) + b)
    local bl = math.min(1, (rgb[3] or 0.7) + b)
    tex:SetColorTexture(r, g, bl, alpha or 1)
end

local function ApplyPixelSnap(tex)
    if tex.SetSnapToPixelGrid then
        tex:SetSnapToPixelGrid(false)
    end
    if tex.SetTexelSnappingBias then
        tex:SetTexelSnappingBias(0)
    end
end

-- Crisp 1px 4-edge outset border around any rectangular Texture (zero corner overlap)
function addon.CreateEdgeBorder(parent, target, rgb, alpha, layer, sublevel)
    local drawLayer = layer or "ARTWORK"
    local drawSub = sublevel or 2
    local c = rgb or addon.COLORS.borderBronze
    local a = alpha or 0.85

    local top = parent:CreateTexture(nil, drawLayer, nil, drawSub)
    top:SetHeight(1)
    top:SetPoint("BOTTOMLEFT", target, "TOPLEFT", -1, 0)
    top:SetPoint("BOTTOMRIGHT", target, "TOPRIGHT", 1, 0)

    local bottom = parent:CreateTexture(nil, drawLayer, nil, drawSub)
    bottom:SetHeight(1)
    bottom:SetPoint("TOPLEFT", target, "BOTTOMLEFT", -1, 0)
    bottom:SetPoint("TOPRIGHT", target, "BOTTOMRIGHT", 1, 0)

    local left = parent:CreateTexture(nil, drawLayer, nil, drawSub)
    left:SetWidth(1)
    left:SetPoint("TOPRIGHT", target, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMRIGHT", target, "BOTTOMLEFT", 0, 0)

    local right = parent:CreateTexture(nil, drawLayer, nil, drawSub)
    right:SetWidth(1)
    right:SetPoint("TOPLEFT", target, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMLEFT", target, "BOTTOMRIGHT", 0, 0)

    local edges = { top, bottom, left, right }
    for _, edge in ipairs(edges) do
        ApplyPixelSnap(edge)
        edge:SetColorTexture(c[1], c[2], c[3], a)
    end

    local border = {
        top = top,
        bottom = bottom,
        left = left,
        right = right,
        edges = edges,
    }

    function border.SetColor(selfBorder, colorTbl, newAlpha)
        local col = colorTbl or addon.COLORS.borderBronze
        local al = newAlpha or a
        for _, edge in ipairs(selfBorder.edges) do
            edge:SetColorTexture(col[1], col[2], col[3], al)
        end
    end

    function border.SetShown(selfBorder, shown, hideBottom)
        for _, edge in ipairs(selfBorder.edges) do
            if hideBottom and edge == selfBorder.bottom then
                edge:Hide()
            else
                edge:SetShown(shown)
            end
        end
    end

    return border
end

-- ============================================================================
-- 1. Tufte Part-to-Whole Donut Chart (Native SetVertexOffset Radial Wedges)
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
    local innerRatio = opts.innerRatio or 0.58
    local maxSegments = opts.segments or 90
    local outerR = diameter * 0.5
    local innerR = outerR * innerRatio
    local legendWidth = opts.legendWidth or 146

    local widget = CreateFrame("Frame", nil, parent)
    widget:SetSize(diameter + 12 + legendWidth, diameter + 10)

    local ringFrame = CreateFrame("Frame", nil, widget)
    ringFrame:SetSize(diameter, diameter)
    ringFrame:SetPoint("LEFT", widget, "LEFT", 0, 0)
    ringFrame:EnableMouse(true)

    local borderSegments = {}
    local segments = {}
    for i = 1, maxSegments do
        local btex = ringFrame:CreateTexture(nil, "BORDER")
        btex:SetSize(2, 2)
        btex:SetPoint("CENTER", ringFrame, "CENTER", 0, 0)
        btex:SetColorTexture(addon.COLORS.borderRing[1], addon.COLORS.borderRing[2], addon.COLORS.borderRing[3], 1.0)
        btex:Hide()
        borderSegments[i] = btex

        local tex = ringFrame:CreateTexture(nil, "ARTWORK")
        tex:SetSize(2, 2)
        tex:SetPoint("CENTER", ringFrame, "CENTER", 0, 0)
        tex:SetColorTexture(0.25, 0.22, 0.18, 1.0)
        tex:Hide()
        segments[i] = tex
    end

    local centerPrimary = ringFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    centerPrimary:SetPoint("CENTER", ringFrame, "CENTER", 0, 6)
    centerPrimary:SetTextColor(1.0, 0.82, 0.0)
    centerPrimary:SetText("--")

    local centerSecondary = ringFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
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

        local swatch = row:CreateTexture(nil, "ARTWORK", nil, 0)
        swatch:SetSize(9, 9)
        swatch:SetPoint("LEFT", row, "LEFT", 4, 0)
        swatch:SetColorTexture(0.5, 0.5, 0.5, 1)
        row.swatch = swatch
        row.swatchBorder = addon.CreateEdgeBorder(row, swatch, addon.COLORS.borderBronze, 0.85, "ARTWORK", 2)

        local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("LEFT", swatch, "RIGHT", 6, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetWidth(60)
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
    widget.borderSegments = borderSegments
    widget.segments = segments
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
        for i = 1, maxSegments do
            local seg = segments[i]
            local bseg = borderSegments[i]
            if seg.sliceIndex and widget.slices[seg.sliceIndex] then
                local s = widget.slices[seg.sliceIndex]
                local isHovered = (idx == seg.sliceIndex)
                local boost = isHovered and 0.14 or 0
                SetColorWithBoost(seg, s.color, boost, 1.0)
                local bc = isHovered and addon.COLORS.borderRingHover or addon.COLORS.borderRing
                bseg:SetColorTexture(bc[1], bc[2], bc[3], 1.0)
            end
        end
        for i, row in ipairs(legendRows) do
            if row:IsShown() then
                local isHovered = (idx == i)
                row.hl:SetShown(isHovered)
                if row.swatchBorder then
                    local bc = isHovered and addon.COLORS.borderBronzeHover or addon.COLORS.borderBronze
                    row.swatchBorder:SetColor(bc, isHovered and 1.0 or 0.85)
                end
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
            if r < (innerR - 4) or r > (outerR + 4) then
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

        local total = 0
        for _, s in ipairs(rawSlices or {}) do
            if (s.value or 0) > 0 then
                total = total + s.value
            end
        end

        for i = 1, maxSegments do
            segments[i].sliceIndex = nil
            segments[i]:Hide()
            borderSegments[i]:Hide()
        end

        local ringPad = 1.25
        local bInnerR = math.max(2, innerR - ringPad)
        local bOuterR = outerR + ringPad

        if total <= 0 then
            -- Render subtle empty ring track with muted bronze inner/outer borders
            local step = TWO_PI / maxSegments
            local emptyBorder = addon.COLORS.borderRingEmpty
            for i = 1, maxSegments do
                local a0 = (i - 1) * step
                local a1 = (i * step) + 0.005
                local bseg = borderSegments[i]
                PositionWedge(bseg, bInnerR, bOuterR, a0, a1)
                bseg:SetColorTexture(emptyBorder[1], emptyBorder[2], emptyBorder[3], 1.0)
                bseg:Show()

                local seg = segments[i]
                PositionWedge(seg, innerR, outerR, a0, a1)
                seg:SetColorTexture(0.14, 0.12, 0.10, 1.0)
                seg:Show()
            end
            centerPrimary:SetText("--")
            centerSecondary:SetText(emptyText or "No data")
            for i, row in ipairs(legendRows) do
                local s = rawSlices and rawSlices[i]
                if s then
                    row.swatch:SetColorTexture(s.color[1], s.color[2], s.color[3], 0.65)
                    row.swatchBorder:SetColor(addon.COLORS.borderBronze, 0.50)
                    row.swatchBorder:SetShown(true)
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

        local gapRad = (#activeSlices > 1) and 0.032 or 0
        local cursor = 0
        local segIdx = 1
        local ringColor = addon.COLORS.borderRing

        for idx, s in ipairs(activeSlices) do
            local frac = s.value / total
            local span = frac * TWO_PI
            local startA = cursor + (gapRad * 0.5)
            local endA = cursor + span - (gapRad * 0.5)
            local borderStartA = cursor
            local borderEndA = cursor + span
            if endA <= startA then
                startA = cursor
                endA = cursor + math.max(span, 0.03)
                borderStartA = startA
                borderEndA = endA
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
            local borderStep = (borderEndA - borderStartA) / segCount
            for j = 1, segCount do
                if segIdx > maxSegments then
                    break
                end
                local ba0 = borderStartA + ((j - 1) * borderStep)
                local ba1 = borderStartA + (j * borderStep) + 0.005
                local bseg = borderSegments[segIdx]
                PositionWedge(bseg, bInnerR, bOuterR, ba0, ba1)
                bseg:SetColorTexture(ringColor[1], ringColor[2], ringColor[3], 1.0)
                bseg:Show()

                local a0 = startA + ((j - 1) * subStep)
                local a1 = startA + (j * subStep)
                if j < segCount then
                    a1 = a1 + 0.005
                end
                local seg = segments[segIdx]
                PositionWedge(seg, innerR, outerR, a0, a1)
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
                row.swatch:SetColorTexture(s.color[1], s.color[2], s.color[3], 1)
                row.swatchBorder:SetColor(addon.COLORS.borderBronze, 0.85)
                row.swatchBorder:SetShown(true)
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
-- 2. Tufte Zero-Baseline Horizontal Bar Chart
-- ============================================================================

function addon.CreateHorizontalBarChart(parent, opts)
    opts = opts or {}
    local totalWidth = opts.width or 320
    local maxRows = opts.maxRows or 4
    local rowHeight = opts.rowHeight or 28
    local barHeight = opts.barHeight or 12
    local labelW = opts.labelWidth or 62
    local valueW = opts.valueWidth or 88
    local barAreaW = math.max(80, totalWidth - labelW - valueW - 14)

    local chartHeight = (maxRows * rowHeight) + 20
    local widget = CreateFrame("Frame", nil, parent)
    widget:SetSize(totalWidth, chartHeight)

    -- Faint Tufte vertical reference ticks (0%, 50%, 100% of current honest scale)
    local guideFracs = { 0, 0.5, 1.0 }
    local tickLabels = {}
    local barAreaLeft = labelW + 6
    local barBodyH = maxRows * rowHeight

    for i, frac in ipairs(guideFracs) do
        local xOff = barAreaLeft + (barAreaW * frac)
        local line = widget:CreateTexture(nil, "BACKGROUND")
        line:SetSize(1, barBodyH + 2)
        line:SetPoint("TOPLEFT", widget, "TOPLEFT", xOff, -2)
        line:SetColorTexture(0.85, 0.72, 0.45, (i == 1) and 0.28 or 0.11)

        local tick = widget:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        tick:SetPoint("TOP", line, "BOTTOM", 0, -2)
        tick:SetTextColor(0.60, 0.56, 0.50)
        tick:SetText("0%")
        tickLabels[i] = tick
    end

    local rows = {}
    for i = 1, maxRows do
        local row = CreateFrame("Button", nil, widget)
        row:SetSize(totalWidth, rowHeight)
        row:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, -((i - 1) * rowHeight))

        local hl = row:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints(row)
        hl:SetColorTexture(0.85, 0.65, 0.35, 0.11)
        hl:Hide()
        row.hl = hl

        local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", row, "LEFT", 2, 0)
        label:SetWidth(labelW)
        label:SetJustifyH("LEFT")
        row.label = label

        local track = row:CreateTexture(nil, "BORDER", nil, 0)
        track:SetSize(barAreaW, barHeight)
        track:SetPoint("LEFT", row, "LEFT", barAreaLeft, 0)
        track:SetColorTexture(0.10, 0.08, 0.06, 0.65)
        row.track = track
        row.trackBorder = addon.CreateEdgeBorder(row, track, addon.COLORS.borderBronze, 0.36, "ARTWORK", 1)

        local fill = row:CreateTexture(nil, "ARTWORK", nil, 0)
        fill:SetHeight(barHeight)
        fill:SetPoint("LEFT", track, "LEFT", 0, 0)
        fill:SetWidth(1)
        fill:SetColorTexture(0.5, 0.5, 0.5, 0.95)
        fill:Hide()
        row.fill = fill
        row.fillBorder = addon.CreateEdgeBorder(row, fill, addon.COLORS.borderBronze, 0.88, "ARTWORK", 2)
        row.fillBorder:SetShown(false)

        local valText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        valText:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        valText:SetWidth(valueW)
        valText:SetJustifyH("RIGHT")
        valText:SetTextColor(0.92, 0.88, 0.80)
        row.valText = valText

        row:SetScript("OnEnter", function(selfBtn)
            local item = selfBtn.itemData
            if not item then
                return
            end
            selfBtn.hl:Show()
            if item.value > 0 then
                SetColorWithBoost(selfBtn.fill, item.color, 0.12, 1.0)
                selfBtn.fillBorder:SetColor(addon.COLORS.borderBronzeHover, 1.0)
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
            selfBtn.hl:Hide()
            local item = selfBtn.itemData
            if item and item.value > 0 then
                SetColorWithBoost(selfBtn.fill, item.color, 0, 0.95)
                selfBtn.fillBorder:SetColor(addon.COLORS.borderBronze, 0.88)
            end
            GameTooltip:Hide()
        end)

        rows[i] = row
    end

    widget.rows = rows
    widget.tickLabels = tickLabels

    function widget.SetData(_, items, trackedDenom)
        local denom = math.max(tonumber(trackedDenom) or 0, 0)
        local maxPct = 0
        for _, item in ipairs(items or {}) do
            local pct = (denom > 0) and ((item.value / denom) * 100) or 0
            if pct > maxPct then
                maxPct = pct
            end
        end

        -- Honest, rounded zero-baseline upper bound (20%, 40%, 60%, 80%, or 100%)
        local scaleCapPct
        if maxPct <= 0 then
            scaleCapPct = 100
        elseif maxPct <= 18 then
            scaleCapPct = 20
        elseif maxPct <= 36 then
            scaleCapPct = 40
        elseif maxPct <= 55 then
            scaleCapPct = 60
        elseif maxPct <= 75 then
            scaleCapPct = 80
        else
            scaleCapPct = 100
        end

        tickLabels[1]:SetText("0%")
        tickLabels[2]:SetText(string.format("%d%%", math.floor(scaleCapPct * 0.5)))
        tickLabels[3]:SetText(string.format("%d%%", scaleCapPct))

        for i = 1, maxRows do
            local row = rows[i]
            local item = items and items[i]
            if item then
                local pct = (denom > 0) and ((item.value / denom) * 100) or 0
                local pctText = addon.FormatPercent(item.value, denom)
                item.pctText = pctText
                row.itemData = item
                row.label:SetText(item.label)
                row.valText:SetText(string.format("%s · %s", addon.FormatHoursCompact(item.value), pctText))

                if item.value > 0 and denom > 0 then
                    local frac = math.min(1, pct / scaleCapPct)
                    row.fill:SetWidth(math.max(2, barAreaW * frac))
                    SetColorWithBoost(row.fill, item.color, 0, 0.95)
                    row.fill:Show()
                    row.fillBorder:SetColor(addon.COLORS.borderBronze, 0.88)
                    row.fillBorder:SetShown(true)
                else
                    row.fill:Hide()
                    row.fillBorder:SetShown(false)
                end
                row:Show()
            else
                row.itemData = nil
                row:Hide()
            end
        end
    end

    return widget
end

-- ============================================================================
-- 3. Tufte 7-Day Daily Stacked Sparkbars
-- ============================================================================

function addon.CreateDailySparkbars(parent, opts)
    opts = opts or {}
    local totalWidth = opts.width or 396
    local totalHeight = opts.height or 108
    local plotH = totalHeight - 32
    local colCount = 7
    local slotW = math.floor(totalWidth / colCount)
    local barW = math.min(28, slotW - 18)

    local widget = CreateFrame("Frame", nil, parent)
    widget:SetSize(totalWidth, totalHeight)

    -- Thin Tufte baseline rule
    local baseline = widget:CreateTexture(nil, "BORDER")
    baseline:SetSize(totalWidth - 12, 1)
    baseline:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", 6, 18)
    baseline:SetColorTexture(0.85, 0.65, 0.35, 0.32)

    local cols = {}
    for i = 1, colCount do
        local col = CreateFrame("Button", nil, widget)
        col:SetSize(slotW, totalHeight)
        col:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", (i - 1) * slotW, 0)

        local hl = col:CreateTexture(nil, "BACKGROUND")
        hl:SetSize(barW + 10, plotH + 6)
        hl:SetPoint("BOTTOM", col, "BOTTOM", 0, 19)
        hl:SetColorTexture(0.85, 0.65, 0.35, 0.12)
        hl:Hide()
        col.hl = hl

        local activeBar = col:CreateTexture(nil, "ARTWORK", nil, 0)
        activeBar:SetWidth(barW)
        activeBar:SetPoint("BOTTOM", col, "BOTTOM", 0, 19)
        SetColorWithBoost(activeBar, addon.COLORS.active, 0, 0.95)
        activeBar:Hide()
        col.activeBar = activeBar
        col.activeBorder = addon.CreateEdgeBorder(col, activeBar, addon.COLORS.borderBronze, 0.88, "ARTWORK", 2)
        col.activeBorder:SetShown(false)

        local idleBar = col:CreateTexture(nil, "ARTWORK", nil, 0)
        idleBar:SetWidth(barW)
        idleBar:SetPoint("BOTTOM", activeBar, "TOP", 0, 1)
        SetColorWithBoost(idleBar, addon.COLORS.idle, 0, 0.92)
        idleBar:Hide()
        col.idleBar = idleBar
        col.idleBorder = addon.CreateEdgeBorder(col, idleBar, addon.COLORS.borderBronze, 0.88, "ARTWORK", 2)
        col.idleBorder:SetShown(false)

        local topLabel = col:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        topLabel:SetPoint("BOTTOM", col, "BOTTOM", 0, 22)
        topLabel:SetTextColor(0.90, 0.84, 0.72)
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
            if selfBtn.activeBar:IsShown() then
                SetColorWithBoost(selfBtn.activeBar, addon.COLORS.active, 0.10, 1.0)
                selfBtn.activeBorder:SetColor(addon.COLORS.borderBronzeHover, 1.0)
            end
            if selfBtn.idleBar:IsShown() then
                SetColorWithBoost(selfBtn.idleBar, addon.COLORS.idle, 0.10, 1.0)
                selfBtn.idleBorder:SetColor(addon.COLORS.borderBronzeHover, 1.0)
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
            if selfBtn.activeBar:IsShown() then
                SetColorWithBoost(selfBtn.activeBar, addon.COLORS.active, 0, 0.95)
                selfBtn.activeBorder:SetColor(addon.COLORS.borderBronze, 0.88)
            end
            if selfBtn.idleBar:IsShown() then
                SetColorWithBoost(selfBtn.idleBar, addon.COLORS.idle, 0, 0.92)
                selfBtn.idleBorder:SetColor(addon.COLORS.borderBronze, 0.88)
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
                    local totalPx = math.max(3, math.floor(((d.total / maxTotal) * plotH) + 0.5))
                    local activePx = math.floor(((d.active / d.total) * totalPx) + 0.5)
                    local idlePx = totalPx - activePx

                    if activePx > 0 then
                        col.activeBar:SetHeight(activePx)
                        SetColorWithBoost(col.activeBar, addon.COLORS.active, 0, 0.95)
                        col.activeBar:Show()
                        col.activeBorder:SetColor(addon.COLORS.borderBronze, 0.88)
                        col.activeBorder:SetShown(true)
                    else
                        col.activeBar:Hide()
                        col.activeBorder:SetShown(false)
                    end

                    if idlePx > 0 then
                        col.idleBar:ClearAllPoints()
                        if activePx > 0 then
                            col.idleBar:SetPoint("BOTTOM", col.activeBar, "TOP", 0, 1)
                        else
                            col.idleBar:SetPoint("BOTTOM", col, "BOTTOM", 0, 19)
                        end
                        col.idleBar:SetHeight(idlePx)
                        SetColorWithBoost(col.idleBar, addon.COLORS.idle, 0, 0.92)
                        col.idleBar:Show()
                        col.idleBorder:SetColor(addon.COLORS.borderBronze, 0.88)
                        col.idleBorder:SetShown(true, activePx > 0)
                    else
                        col.idleBar:Hide()
                        col.idleBorder:SetShown(false)
                    end

                    -- Direct Tufte annotation on peak day (and Today if distinct & non-zero)
                    if i == peakIdx or (i == colCount and d.total > 0) then
                        local topAnchor = (idlePx > 0) and col.idleBar or col.activeBar
                        col.topLabel:ClearAllPoints()
                        col.topLabel:SetPoint("BOTTOM", topAnchor, "TOP", 0, 3)
                        col.topLabel:SetText(addon.FormatHoursCompact(d.total))
                        col.topLabel:Show()
                    else
                        col.topLabel:Hide()
                    end
                else
                    col.activeBar:Hide()
                    col.activeBorder:SetShown(false)
                    col.idleBar:Hide()
                    col.idleBorder:SetShown(false)
                    col.topLabel:Hide()
                end
            else
                col.activeBar:Hide()
                col.activeBorder:SetShown(false)
                col.idleBar:Hide()
                col.idleBorder:SetShown(false)
                col.topLabel:Hide()
            end
        end
    end

    return widget
end
