local _, ns = ...

local UI = {}
ns.UI = UI

local DASH = "\226\128\148"
local frame, lastProgress, lastSections, lastOverall
local sectionViews = setmetatable({}, {__mode = "k"})
UI.sectionViews = sectionViews
local suppressClickUntil, dragging, ignoredDrag = 0, false, false
local tooltipKind
local colors = {
    completed = {0.25, 0.72, 0.40},
    inProgress = {0.96, 0.72, 0.22},
    available = {0.40, 0.49, 0.59},
    missingRequirements = {0.63, 0.31, 0.32},
}

local function integer(value)
    return type(value) == "number" and value >= 0 and value < math.huge and value == value and math.floor(value) or 0
end

local function hasProgress(progress)
    return progress.status == "ready" and type(progress.percent) == "number"
        and progress.percent >= 0 and progress.percent <= 100
        and integer(progress.unknown) == 0 and integer(progress.total) > 0
end

local function font(parent, template, point, x, y)
    local result = parent:CreateFontString(nil, "OVERLAY", template)
    result:SetPoint(point, x, y)
    result:SetJustifyH("LEFT")
    return result
end

local function measuredWidth(label)
    if label.GetUnboundedStringWidth then return label:GetUnboundedStringWidth() end
    if label.GetStringWidth then return label:GetStringWidth() end
end

local function summaryText(progress, overall)
    progress = progress or (overall and {status = "calculating"} or {})
    if hasProgress(progress) then
        return string.format("%d / %d", integer(progress.completed), integer(progress.total)),
            string.format("%d%%", math.floor(progress.percent))
    end
    if overall and (progress.status == "calculating" or progress.status == "waiting") then
        return "Calculating...", DASH
    end
    local hasCount = progress.completed ~= nil and progress.status ~= "waiting" and progress.status ~= "unavailable"
        and progress.status ~= "calculating"
    return hasCount and string.format("%d / %s", integer(progress.completed), DASH) or DASH, DASH
end

local function measureCountHeight(target, progress, width, size, overall)
    local text, percent = summaryText(progress, overall)
    target.percent:SetText(percent)
    local percentWidth = math.min(width, math.max(1, measuredWidth(target.percent) or size * 3))
    local availableWidth = math.max(1, width - percentWidth - 8)
    target.count:SetWidth(availableWidth)
    target.count:SetWordWrap(true)
    target.count:SetText(text)
    target.count:SetHeight(0)
    local naturalWidth = measuredWidth(target.count)
    return math.max(size, target.count:GetStringHeight()), not naturalWidth or naturalWidth > availableWidth
end

local function applySeparateStyle(style)
    local padding, headerGap, sectionGap = 12, 10, 14
    local headerFont = style.headerFont or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local bodyFont, titleFont = style.font or headerFont, style.zoneFont or style.font or headerFont
    local headerSize = ns.Config.GetTextSize(style.headerFontSize, 12)
    local bodySize = ns.Config.GetTextSize(style.fontSize, 10)
    local titleSize = ns.Config.GetTextSize(style.zoneFontSize, bodySize)
    local headerHeight, titleHeight, countHeight = headerSize + 2, titleSize + 2, bodySize + 2
    frame.header.label:SetFont(headerFont, headerSize, style.headerOutline or style.outline or "")
    -- Both header states share one width, so collapsing a large-font card does
    -- not move its clamped screen position.
    frame.header.label:SetText("Zone Completion +")
    local headerTextWidth = measuredWidth(frame.header.label) or headerSize * 10
    frame.header.label:SetText(ns.settings.collapsed and "Zone Completion +" or "Zone Completion")
    local width = math.max(280, math.ceil(padding * 2 + headerSize + 8 + headerTextWidth))
    local innerWidth = width - padding * 2
    local expanded = not ns.settings.collapsed
    local currentVisible, overallVisible = expanded and UI.showCurrentSummary, expanded and UI.showOverallSummary
    local countWrap, overallWrap = false, false
    for _, target in ipairs({frame, frame.overall}) do
        target.count:SetFont(bodyFont, bodySize, style.outline or "")
        target.percent:SetFont(bodyFont, bodySize, style.outline or "")
    end
    if currentVisible then
        local height
        height, countWrap = measureCountHeight(frame, lastProgress, innerWidth, bodySize)
        countHeight = math.max(countHeight, height + 2)
    end
    if overallVisible then
        local height
        height, overallWrap = measureCountHeight(frame.overall, lastOverall, innerWidth, bodySize, true)
        countHeight = math.max(countHeight, height + 2)
    end
    local countY, barY = titleHeight + 3, titleHeight + 3 + countHeight + 6
    local sectionHeight = barY + 4
    local bodyCount = (currentVisible and 1 or 0) + (overallVisible and 1 or 0)
    local bodyY = padding + headerHeight + headerGap
    local height = padding * 2 + headerHeight
    if bodyCount > 0 then height = height + headerGap + bodyCount * sectionHeight + (bodyCount - 1) * sectionGap end
    frame.layout = {innerWidth = innerWidth, bodySize = bodySize, embedded = false, separate = true,
        manual = ns.settings.syncTextSize == false,
        wrapCounts = countWrap or ns.settings.syncTextSize == false,
        padding = padding, headerHeight = headerHeight, sectionHeight = sectionHeight}
    frame:SetSize(width, height)
    frame.header:Show()
    frame.settingsButton:Show()
    frame.settingsButton:ClearAllPoints()
    frame.settingsButton:SetPoint("TOPLEFT", frame, "TOPLEFT", padding, -padding)
    frame.settingsButton:SetSize(headerSize, headerHeight)
    frame.settingsButton.glyph:SetFont(headerFont, headerSize, style.headerOutline or style.outline or "")
    frame.settingsButton.glyph:SetSize(headerSize, headerHeight)
    frame.settingsButton.glyph:SetTextColor(1, 0.82, 0)
    local icon = ns.Adapter.GetTrackerIcon and ns.Adapter:GetTrackerIcon()
    frame.settingsButton.texture:SetShown(icon ~= nil)
    frame.settingsButton.glyph:SetShown(icon == nil)
    if icon then frame.settingsButton.texture:SetTexture(icon) end
    frame.header:ClearAllPoints()
    frame.header:SetPoint("TOPLEFT", frame, "TOPLEFT", padding + headerSize + 8, -padding)
    frame.header:SetSize(innerWidth - headerSize - 8, headerHeight)
    frame.header.label:SetWidth(frame.header:GetWidth())
    frame.header.label:SetHeight(headerHeight)
    frame.header.label:SetTextColor(1, 0.82, 0)
    local textColor = style.textColor or {1, 1, 1}
    local function summary(target, parent, left, top)
        target.title:SetFont(titleFont, titleSize, style.zoneOutline or style.outline or "")
        target.title:SetTextColor(textColor[1], textColor[2], textColor[3])
        target.title:ClearAllPoints()
        target.title:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -top)
        target.title:SetSize(innerWidth, titleHeight)
        if target.title.SetMaxLines then target.title:SetMaxLines(1) end
        for _, label in ipairs({target.count, target.percent}) do
            label:SetFont(bodyFont, bodySize, style.outline or "")
            label:SetTextColor(textColor[1], textColor[2], textColor[3])
            label:SetHeight(countHeight)
            label:ClearAllPoints()
        end
        target.count:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -(top + countY))
        target.percent:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -left, -(top + countY))
        target.bar:ClearAllPoints()
        target.bar:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -(top + barY))
        target.bar:SetSize(innerWidth, 4)
        for _, segment in pairs(target.bar.segments) do segment:SetHeight(4) end
    end
    local overall = frame.overall
    overall.layout = {innerWidth = innerWidth, bodySize = bodySize, embedded = false, separate = true,
        manual = ns.settings.syncTextSize == false, wrapCounts = overallWrap or ns.settings.syncTextSize == false}
    overall.frame:ClearAllPoints()
    overall.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", padding, -bodyY)
    overall.frame:SetSize(innerWidth, sectionHeight)
    summary(overall, overall.frame, 0, 0)
    local currentY = bodyY + (overallVisible and (sectionHeight + sectionGap) or 0)
    summary(frame, frame, padding, currentY)
    frame:SetBackdrop({bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 8,
        insets = {left = 2, right = 2, top = 2, bottom = 2}})
    frame:SetBackdropColor(0.10, 0.11, 0.13, ns.settings.opacity)
    frame:SetBackdropBorderColor(0.30, 0.32, 0.36, 0.65 * ns.settings.opacity)
end

local function applyStyle(embedded)
    if dragging then return end
    local style = ns.Adapter.GetTrackerStyle and ns.Adapter:GetTrackerStyle() or {}
    style = style or {}
    if not ns.settings.attachToTracker then applySeparateStyle(style); return end
    local headerFont = style.headerFont or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local bodyFont = style.font or headerFont
    local headerSize = ns.Config.GetTextSize(style.headerFontSize, 12)
    local bodySize = ns.Config.GetTextSize(style.fontSize, 10)
    local scale = embedded and ns.settings.scale or 1
    local zoneSize = ns.Config.GetTextSize(style.zoneFontSize, bodySize)
    local rowSize = math.max(zoneSize, bodySize)
    local titleFont = embedded and (style.zoneFont or bodyFont) or bodyFont
    local titleSize = embedded and zoneSize / scale or bodySize
    local textSize = bodySize / scale
    -- Embedded width is in widget units; its relative scale must not make the
    -- section wider than the tracker that contains it.
    local width = embedded and (style.width or 284) / ns.settings.scale or math.max(180, style.width or 284)
    local left = math.min(width / 4, math.max(0, embedded and (style.sectionLeftInset or 10) / scale or style.leftInset or 14))
    local right = math.min(width / 4, math.max(0, embedded and (style.sectionRightInset or 34) / scale or style.rightInset or 30))
    if embedded then
        left, right = math.max(0, (style.sectionLeftInset or 10) / scale), math.max(0, (style.sectionRightInset or 34) / scale)
    end
    -- Questie's header uses a 6px icon inset, independently of body margins.
    local headerLeft = 6
    local innerWidth = math.max(embedded and 1 or 80, width - left - right)
    local countHeight, overallCountHeight = textSize + 2 / scale, textSize + 2 / scale
    for _, target in ipairs({frame, frame.overall}) do
        target.count:SetFont(bodyFont, textSize, style.outline or "")
        target.percent:SetFont(bodyFont, textSize, style.outline or "")
    end
    local countWrap, overallWrap
    countHeight, countWrap = measureCountHeight(frame, lastProgress, innerWidth, textSize)
    overallCountHeight, overallWrap = measureCountHeight(frame.overall, lastOverall, innerWidth, textSize, true)
    countHeight, overallCountHeight = countHeight + 2 / scale, overallCountHeight + 2 / scale
    local headerHeight = embedded and 0 or headerSize + 4
    local bodyOrigin = embedded and 0 or headerHeight + 2
    -- Turning sync off only selects a font size. Keep the summary inline when
    -- its actual heading and values fit; reserve another row only on overflow.
    local overall = frame.overall
    overall.title:SetFont(titleFont, titleSize, embedded and (style.zoneOutline or style.outline or "") or style.outline or "")
    overall.title:SetText("Overall progress")
    local titleWidth, countWidth, percentWidth = measuredWidth(overall.title),
        measuredWidth(overall.count), measuredWidth(overall.percent)
    local stacked = not (titleWidth and countWidth and percentWidth)
        or titleWidth + countWidth + percentWidth + 16 > innerWidth
    local overallCountY = stacked and zoneSize + 4 or 0
    local overallBarY = stacked and overallCountY + overallCountHeight * scale
        or math.max(rowSize + 2, overallCountHeight * scale)
    local overallHeight = (embedded or stacked) and (overallBarY + 3) / scale + 4
        or math.max(bodySize + 13, overallCountHeight + 11)
    local expanded = embedded or not ns.settings.collapsed
    local overallVisible = UI.showOverallSummary and expanded
    local currentVisible = UI.showCurrentSummary ~= false and expanded
    local prefix = overallVisible and (overallHeight + (currentVisible and (embedded and 4 / scale or 6) or 0)) or 0
    local zoneY = bodyOrigin + prefix
    local countY = embedded and zoneY or zoneY + bodySize + 3
    local barY = embedded and zoneY + (rowSize + 2) / scale or countY + countHeight + 2
    frame.layout = {innerWidth = innerWidth, bodySize = textSize, embedded = embedded and true or false,
        manual = ns.settings.syncTextSize == false,
        wrapCounts = countWrap or ns.settings.syncTextSize == false,
        nativeHeading = embedded and true or false}
    local contentHeight = currentVisible and (embedded and zoneY + overallHeight or barY + 8)
        or overallVisible and bodyOrigin + overallHeight or headerHeight
    frame:SetSize(width, contentHeight)
    frame.header:SetShown(not embedded)
    frame.settingsButton:SetShown(not embedded)
    frame.header:ClearAllPoints()
    frame.header:SetPoint("TOPLEFT", frame.settingsButton, "TOPRIGHT", 2, 0)
    frame.header:SetSize(math.max(embedded and 1 or 30, width - headerLeft - headerSize - 2 - right), headerHeight)
    frame.header.label:SetFont(headerFont, headerSize, style.headerOutline or style.outline or "")
    frame.header.label:SetWidth(frame.header:GetWidth())
    frame.settingsButton:ClearAllPoints()
    frame.settingsButton:SetPoint("TOPLEFT", headerLeft, 0)
    frame.settingsButton:SetSize(headerSize, headerSize)
    frame.settingsButton.glyph:SetFont(headerFont, headerSize, style.headerOutline or style.outline or "")
    local icon = ns.Adapter.GetTrackerIcon and ns.Adapter:GetTrackerIcon()
    frame.settingsButton.texture:SetShown(icon ~= nil)
    frame.settingsButton.glyph:SetShown(icon == nil)
    if icon ~= nil then frame.settingsButton.texture:SetTexture(icon) end
    frame.title:SetFont(titleFont, titleSize, embedded and (style.zoneOutline or style.outline or "") or style.outline or "")
    frame.count:SetFont(bodyFont, textSize, style.outline or "")
    frame.percent:SetFont(bodyFont, textSize, style.outline or "")
    local headerColor, textColor = style.headerColor or {1, 0.82, 0}, style.textColor or {1, 1, 1}
    frame.header.label:SetTextColor(headerColor[1], headerColor[2], headerColor[3])
    frame.settingsButton.glyph:SetTextColor(headerColor[1], headerColor[2], headerColor[3])
    local titleColor = embedded and (style.zoneColor or {0.753, 0.753, 0.753}) or textColor
    frame.title:SetTextColor(titleColor[1], titleColor[2], titleColor[3])
    frame.count:SetTextColor(textColor[1], textColor[2], textColor[3])
    frame.percent:SetTextColor(textColor[1], textColor[2], textColor[3])
    frame.title:ClearAllPoints()
    frame.title:SetPoint("TOPLEFT", left, -zoneY)
    frame.title:SetWidth(innerWidth)
    frame.title:SetHeight(titleSize + 2 / scale)
    frame.count:ClearAllPoints()
    frame.count:SetPoint("TOPLEFT", left, -countY)
    frame.count:SetHeight(countHeight)
    frame.percent:ClearAllPoints()
    frame.percent:SetPoint("TOPRIGHT", -right, -countY)
    frame.percent:SetHeight(textSize + 2 / scale)
    frame.bar:ClearAllPoints()
    frame.bar:SetPoint("TOPLEFT", left, -barY)
    frame.bar:SetSize(innerWidth, embedded and 4 or 5)
    for _, segment in pairs(frame.bar.segments) do segment:SetHeight(embedded and 4 or 5) end
    overall.frame:ClearAllPoints()
    overall.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -bodyOrigin)
    overall.frame:SetSize(width, overallHeight)
    overall.layout = {innerWidth = innerWidth, bodySize = textSize, embedded = true,
        nativeHeading = embedded and not stacked or false, stacked = stacked,
        manual = ns.settings.syncTextSize == false, wrapCounts = overallWrap or ns.settings.syncTextSize == false}
    for _, label in ipairs({overall.title, overall.count, overall.percent}) do
        label:SetFont(bodyFont, textSize, style.outline or "")
        label:SetTextColor(textColor[1], textColor[2], textColor[3])
        label:SetHeight(textSize + 2 / scale)
    end
    overall.count:SetHeight(overallCountHeight)
    overall.title:SetFont(titleFont, titleSize, embedded and (style.zoneOutline or style.outline or "") or style.outline or "")
    overall.title:SetTextColor(titleColor[1], titleColor[2], titleColor[3])
    overall.title:SetHeight(titleSize + 2 / scale)
    overall.title:ClearAllPoints()
    overall.title:SetPoint("TOPLEFT", left, 0)
    overall.title:SetWidth(innerWidth)
    overall.percent:ClearAllPoints()
    overall.percent:SetPoint("TOPRIGHT", -right, -overallCountY / scale)
    overall.bar:ClearAllPoints()
    overall.bar:SetPoint("TOPLEFT", left, -((embedded or stacked) and overallBarY / scale or overallCountHeight + 3))
    overall.bar:SetSize(innerWidth, embedded and 4 or 5)
    for _, segment in pairs(overall.bar.segments) do segment:SetHeight(embedded and 4 or 5) end
    local separate = not ns.settings.attachToTracker
    local background = not embedded and (separate or style.backdropEnabled)
    local borderEnabled = not embedded and style.borderEnabled
    if background or borderEnabled then
        frame:SetBackdrop({
            bgFile = background and "Interface\\Buttons\\WHITE8X8" or nil,
            edgeFile = borderEnabled and "Interface\\Tooltips\\UI-Tooltip-Border" or nil,
            tile = true, edgeSize = 16,
            insets = {left = 4, right = 4, top = 4, bottom = 4},
        })
        local bg = separate and {0, 0, 0} or style.backdropColor or {0, 0, 0, 1}
        local border = style.borderColor or {1, 1, 1, 1}
        local alpha = separate and ns.settings.opacity or (bg[4] or 1)
        frame:SetBackdropColor(bg[1], bg[2], bg[3], background and alpha or 0)
        frame:SetBackdropBorderColor(border[1], border[2], border[3], borderEnabled and (border[4] or 1) or 0)
    else
        frame:SetBackdrop(nil)
    end
end

local function savePosition()
    local x, y = frame:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if x and y and parentX and parentY then
        local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        ns.settings.x, ns.settings.y = x * ratio - parentX, y * ratio - parentY
    end
end

local function anchorStandalone()
    if frame:GetParent() ~= UIParent then frame:SetParent(UIParent) end
    local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local limitX = math.max(0, (UIParent:GetWidth() - frame:GetWidth() * ratio) / 2)
    local limitY = math.max(0, (UIParent:GetHeight() - frame:GetHeight() * ratio) / 2)
    ns.settings.x = math.max(-limitX, math.min(limitX, ns.settings.x))
    ns.settings.y = math.max(-limitY, math.min(limitY, ns.settings.y))
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", ns.settings.x / ratio, ns.settings.y / ratio)
    UI.attached = false
end

local function updateAnchor(anchor, embed)
    if dragging then return end
    local integration = ns.TrackerIntegration
    if embed and integration:Attach(frame, frame:GetHeight() * ns.settings.scale) then
        UI.attached, UI.embedded = true, true
        frame:SetClampedToScreen(false)
        return
    end
    if integration then integration:Detach() end
    UI.embedded = false
    frame:SetClampedToScreen(true)
    -- A changed internal tracker contract or a tiny viewport may reject embedding.
    -- Reapply the ordinary display geometry before using the external fallback.
    if embed then applyStyle(false) end
    if anchor then
        -- Parenting only our frame inherits the tracker's visibility, alpha and scale.
        -- Relative anchoring follows movement without touching Questie's scripts or state.
        if frame:GetParent() ~= anchor then frame:SetParent(anchor) end
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 0)
        UI.attached = true
    else
        anchorStandalone()
    end
end

local function showTooltip(owner, kind, sectionProgress)
    owner, kind = owner or frame, kind or "progress"
    tooltipKind = kind
    local progress = sectionProgress
    if not progress then
        progress = kind == "overall" and (lastOverall or {status = "calculating", message = "Calculating all known quests...",
            mode = ns.settings.progressMode})
            or lastProgress or {}
    end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    if kind == "settings" then
        GameTooltip:SetText("Open settings", 1, 0.82, 0)
    elseif kind == "header" then
        GameTooltip:SetText("Zone Completion", 1, 0.82, 0)
        GameTooltip:AddLine(ns.settings.collapsed and "Click to expand." or "Click to minimize.", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("Ctrl-drag to move.", 0.65, 0.85, 1)
    else
        GameTooltip:SetText(kind == "overall" and "Overall progress" or progress.zoneName or "Questie Zone Completion", 1, 0.82, 0)
        if kind == "overall" then
            GameTooltip:AddLine("Across all Questie categories for this character.", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("Each quest counted once; repeatable and unobtainable quests excluded.", 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(progress.mode == "available" and "Available quests; missing requirements excluded."
                or "Includes quests with missing requirements.", 0.8, 0.8, 0.8)
        end
        if progress.completed ~= nil and progress.status ~= "waiting" and progress.status ~= "unavailable"
            and progress.status ~= "calculating" then
            for _, entry in ipairs({
                {"completed", "Completed"}, {"inProgress", "In progress"},
                {"available", "Available"}, {"missingRequirements", "Missing requirements"},
            }) do
                local key, label = entry[1], entry[2]
                local color = colors[key]
                GameTooltip:AddLine(string.format("%s: %d", label, integer(progress[key])),
                    math.min(1, color[1] + 0.22), math.min(1, color[2] + 0.22), math.min(1, color[3] + 0.22))
            end
            if kind ~= "overall" then
                GameTooltip:AddLine(progress.mode == "available" and "Available quests; missing requirements excluded." or "All eligible quests in this group.",
                    0.8, 0.8, 0.8)
            end
        end
        if progress.status ~= "ready" and progress.message and progress.message ~= "" then
            GameTooltip:AddLine(progress.message, 1, 0.8, 0.35, true)
        end
        GameTooltip:AddLine("Click: Quests by Zone.", 0.65, 0.85, 1)
    end
    GameTooltip:Show()
end

local function updateCount(progress, ready, target)
    target = target or frame
    local percent = ready and string.format("%d%%", math.floor(progress.percent)) or DASH
    target.percent:SetText(percent)
    local layout = target.layout or {innerWidth = 240, bodySize = 10}
    local percentWidth = measuredWidth(target.percent) or layout.bodySize * 3
    percentWidth = math.min(layout.innerWidth, math.max(1, percentWidth))
    target.percent:SetWidth(percentWidth)
    local availableWidth = math.max(1, layout.innerWidth - percentWidth - 8)
    target.count:SetWidth(availableWidth)
    local compact = summaryText(progress, target == frame.overall)
    local manual = layout.manual == true
    target.count:SetWordWrap(layout.wrapCounts == true)
    local full = ready and not layout.embedded and not manual and compact .. " completed" or compact
    target.count:SetText(full)
    local naturalWidth = measuredWidth(target.count)
    if naturalWidth == nil or naturalWidth > availableWidth then target.count:SetText(compact) end
    if layout.embedded then
        local countLimit = (manual or layout.stacked) and availableWidth or math.max(1, layout.innerWidth - percentWidth - 17)
        local countWidth = math.min(availableWidth, countLimit, math.max(1, measuredWidth(target.count) or layout.bodySize * 5))
        target.count:SetWidth(countWidth)
        target.count:ClearAllPoints()
        target.count:SetPoint("TOPRIGHT", target.percent, "TOPLEFT", -8, 0)
        target.title:SetWidth(layout.stacked and layout.innerWidth
            or math.max(1, layout.innerWidth - countWidth - percentWidth - 16))
        local titleWidth = measuredWidth(target.title)
        local fits = not layout.nativeHeading or (titleWidth and naturalWidth
            and titleWidth + naturalWidth + percentWidth + 16 <= layout.innerWidth)
        layout.countFits = fits and true or false
        target.count:SetShown(layout.countFits)
        target.percent:SetShown(layout.countFits)
        if not layout.countFits then target.title:SetWidth(layout.innerWidth) end
    end
end

local function stopDrag(reapply)
    local kind = dragging
    if not kind then return end
    dragging = false
    if kind == "tracker" then
        local ok, reason = ns.Adapter:StopTrackerDrag()
        if not ok then ns:Print(reason or "Questie's tracker could not finish moving.") end
    else
        frame:StopMovingOrSizing()
        savePosition()
    end
    suppressClickUntil = GetTime() + 0.2
    if reapply ~= false then UI:ApplySettings() end
end

local function drawSegments(progress, ready, target)
    local offset, total = 0, integer(progress.total)
    local bar = target or frame.bar
    local width = bar:GetWidth()
    for _, key in ipairs({"completed", "inProgress", "available", "missingRequirements"}) do
        local segment = bar.segments[key]
        local count = integer(progress[key])
        if key == "missingRequirements" and progress.mode == "available" then count = 0 end
        local segmentWidth = ready and math.min(width - offset, width * count / total) or 0
        segment:ClearAllPoints()
        segment:SetPoint("LEFT", bar, "LEFT", offset, 0)
        segment:SetWidth(math.max(0, segmentWidth))
        segment:SetShown(segmentWidth > 0)
        offset = offset + segmentWidth
    end
end

local function createBar(parent, kind)
    local bar = CreateFrame(kind or "Frame", nil, parent)
    bar.segments = {}
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0.12, 0.12, 0.13, 0.65)
    for _, key in ipairs({"completed", "inProgress", "available", "missingRequirements"}) do
        local color = colors[key]
        local segment = bar:CreateTexture(nil, "ARTWORK")
        segment:SetColorTexture(color[1], color[2], color[3], 1)
        bar.segments[key] = segment
    end
    return bar
end

local function sectionCount(progress)
    if hasProgress(progress) then
        return string.format("%d / %d  %d%%", integer(progress.completed), integer(progress.total), math.floor(progress.percent))
    end
    if progress.completed ~= nil and progress.status ~= "waiting" and progress.status ~= "unavailable" then
        return string.format("%d / %s", integer(progress.completed), DASH)
    end
    return DASH
end

local function updateSectionValues(view, progress)
    view.progress = progress
    view.count:SetText(sectionCount(progress))
    drawSegments(progress, hasProgress(progress), view.bar)
    if GameTooltip:GetOwner() == view.bar then showTooltip(view.bar, "progress", progress) end
end

local function trackerInteracting()
    local active = ns.Adapter.IsTrackerInteracting and ns.Adapter:IsTrackerInteracting() or false
    for _, integration in ipairs({ns.TrackerIntegration or {}, ns.SectionIntegration or {}}) do
        -- Both integrations need to observe the active phase as well as the
        -- falling edge, even when the raw native flags already say to pause.
        if integration.IsInteracting and integration:IsInteracting() then active = true end
    end
    return active
end

local function renderSection(section, progress)
    local line = section.line
    local view = sectionViews[line]
    if not view then
        local container = CreateFrame("Frame", nil, line)
        container:Hide()
        view = {frame = container}
        sectionViews[line] = view
        view.count = font(container, "GameFontHighlightSmall", "TOPRIGHT", 0, 0)
        view.count:SetWordWrap(false)
        view.bar = createBar(container, "Button")
        view.bar:EnableMouse(true)
        view.bar:RegisterForDrag("LeftButton")
        view.bar:RegisterForClicks("LeftButtonUp")
        view.bar:SetScript("OnEnter", function()
            if ns.Adapter.SetTrackerHover then ns.Adapter:SetTrackerHover(true) end
            showTooltip(view.bar, "progress", view.progress)
        end)
        view.bar:SetScript("OnLeave", function()
            if ns.Adapter.SetTrackerHover then ns.Adapter:SetTrackerHover(false) end
            tooltipKind = nil
            GameTooltip:Hide()
        end)
        view.bar:SetScript("OnClick", function()
            if GetTime() < suppressClickUntil or IsControlKeyDown() then return end
            if InCombatLockdown() then ns:Print("Open Questie Journey after combat."); return end
            local ok, reason = ns.Adapter:OpenJourney()
            if not ok then ns:Print(reason or "Questie Journey is unavailable.") end
        end)
        view.bar:SetScript("OnDragStart", function() if UI.StartDrag then UI.StartDrag() end end)
        view.bar:SetScript("OnDragStop", function() if UI.EndDrag then UI.EndDrag() end end)
        view.bar:SetScript("OnHide", function()
            if GameTooltip:GetOwner() == view.bar then
                tooltipKind = nil
                GameTooltip:Hide()
            end
            stopDrag(false)
        end)
    end
    view.section = section
    local style = ns.Adapter.GetTrackerStyle and ns.Adapter:GetTrackerStyle() or {}
    style = style or {}
    local scale = ns.settings.scale
    local bodySize = ns.Config.GetTextSize(style.fontSize, 10)
    local path = style.font or style.headerFont or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    -- Native header rows retain their draw-time widths; earlier rows can be
    -- narrower than the final tracker. Our bars share the live content width.
    local contentWidth = style.contentWidth
    if not contentWidth and style.width then
        contentWidth = style.width - (style.leftInset or 14) - (style.rightInset or 30)
    end
    local width = math.max(1, contentWidth or line:GetWidth())
    view.count:SetFont(path, bodySize / scale, style.outline or "")
    view.count:SetText(sectionCount(progress))
    local countWidth = measuredWidth(view.count) or bodySize * 8 / scale
    local headingWidth = line.label and measuredWidth(line.label) or width
    local fits = (headingWidth or width) + countWidth * scale + 12 <= width
    local labelHeight = line.label and line.label.GetHeight and line.label:GetHeight() or bodySize + 2
    local stacked = not fits
    local countTop = stacked and labelHeight + 2 or 0
    local countHeight = bodySize + 2
    view.count:SetWordWrap(stacked)
    if stacked then
        view.count:SetWidth(width / scale)
        view.count:SetHeight(0)
        countHeight = math.max(bodySize, view.count:GetStringHeight() * scale) + 2
    end
    -- Our counts can be taller than Questie's untouched heading. Reserve that
    -- difference before placing the bar so a large manual/objective font cannot
    -- cover the next quest row, including when the native section is collapsed.
    local rowHeight = math.max(labelHeight, countTop + countHeight)
    local textExtra = rowHeight - labelHeight
    local extra = textExtra + 2 + 4 * scale + 3
    view.frame:SetScale(scale)
    view.frame:SetParent(line)
    view.frame:ClearAllPoints()
    view.frame:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    view.frame:SetSize(width / scale, (labelHeight + extra) / scale)
    local color = style.textColor or {1, 1, 1}
    view.count:SetTextColor(color[1], color[2], color[3])
    view.count:ClearAllPoints()
    view.count:SetPoint("TOPRIGHT", view.frame, "TOPRIGHT", 0, -countTop / scale)
    view.count:SetHeight((stacked and countHeight or rowHeight + 2) / scale)
    view.bar:ClearAllPoints()
    view.bar:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -(rowHeight + 2) / scale)
    view.bar:SetSize(width / scale, 4)
    for _, segment in pairs(view.bar.segments) do segment:SetHeight(4) end
    updateSectionValues(view, progress)
    view.count:SetWidth(math.min(countWidth, width / scale))
    view.count:SetShown(fits or stacked)
    view.bar:SetShown(not section.collapsed)
    return view.frame, section.collapsed and textExtra or extra
end

function UI:Create()
    if frame then return end
    frame = CreateFrame("Button", "QuestieZoneCompletionWidget", UIParent, "BackdropTemplate")
    self.frame = frame
    frame:Hide()
    frame:SetSize(284, 60)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame.header = CreateFrame("Button", nil, frame)
    frame.header.label = font(frame.header, "GameFontNormal", "TOPLEFT", 0, 0)
    frame.header.label:SetWordWrap(false)
    frame.settingsButton = CreateFrame("Button", nil, frame)
    frame.settingsButton.texture = frame.settingsButton:CreateTexture(nil, "ARTWORK")
    frame.settingsButton.texture:SetAllPoints()
    frame.settingsButton.glyph = font(frame.settingsButton, "GameFontNormal", "CENTER", 0, 0)
    frame.settingsButton.glyph:SetText("?")
    frame.title = font(frame, "GameFontHighlightSmall", "TOPLEFT", 14, -20)
    frame.title:SetWordWrap(false)
    frame.count = font(frame, "GameFontHighlightSmall", "TOPLEFT", 14, -35)
    frame.count:SetWordWrap(false)
    frame.percent = font(frame, "GameFontHighlightSmall", "TOPRIGHT", -30, -35)
    frame.percent:SetWordWrap(false)
    frame.bar = CreateFrame("Frame", nil, frame)
    frame.bar:SetSize(240, 5)
    frame.bar.segments = {}
    local track = frame.bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0.12, 0.12, 0.13, 0.65)
    for _, key in ipairs({"completed", "inProgress", "available", "missingRequirements"}) do
        local color = colors[key]
        local segment = frame.bar:CreateTexture(nil, "ARTWORK")
        segment:SetColorTexture(color[1], color[2], color[3], 1)
        segment:SetHeight(5)
        frame.bar.segments[key] = segment
    end
    local overall = {frame = CreateFrame("Button", nil, frame)}
    frame.overall = overall
    overall.frame:Hide()
    overall.title = font(overall.frame, "GameFontHighlightSmall", "TOPLEFT", 14, 0)
    overall.count = font(overall.frame, "GameFontHighlightSmall", "TOPRIGHT", -30, 0)
    overall.percent = font(overall.frame, "GameFontHighlightSmall", "TOPRIGHT", -30, 0)
    for _, label in ipairs({overall.title, overall.count, overall.percent}) do label:SetWordWrap(false) end
    overall.bar = createBar(overall.frame)
    for _, segment in pairs(overall.bar.segments) do segment:SetHeight(5) end

    local function clickAllowed()
        return GetTime() >= suppressClickUntil and not IsControlKeyDown()
    end
    local function startDrag()
        if not IsControlKeyDown() then ignoredDrag = true; return end
        ignoredDrag = false
        GameTooltip:Hide()
        if InCombatLockdown() then
            ignoredDrag = true
            ns:Print("Move the tracker after combat.")
            return
        end
        if UI.attached then
            if type(ns.Adapter.StartTrackerDrag) ~= "function" or type(ns.Adapter.StopTrackerDrag) ~= "function" then
                ignoredDrag = true
                ns:Print("Questie's tracker movement is unavailable. Update both addons.")
                return
            end
            local ok, reason = ns.Adapter:StartTrackerDrag()
            if not ok then
                ignoredDrag = true
                ns:Print(reason or "Questie's tracker cannot move right now.")
                return
            end
            dragging = "tracker"
        else
            dragging = "widget"
            frame:StartMoving()
        end
        suppressClickUntil = math.huge
    end
    local function endDrag()
        if ignoredDrag then
            ignoredDrag = false
            suppressClickUntil = GetTime() + 0.2
            return
        end
        stopDrag()
    end
    self.StartDrag, self.EndDrag = startDrag, endDrag
    for _, region in ipairs({frame, frame.header, frame.settingsButton, overall.frame}) do
        region:EnableMouse(true)
        region:RegisterForDrag("LeftButton")
        region:RegisterForClicks("LeftButtonUp")
        region:SetScript("OnDragStart", startDrag)
        region:SetScript("OnDragStop", endDrag)
        local kind = region == overall.frame and "overall" or region == frame and "progress"
            or (region == frame.header and "header" or "settings")
        region:SetScript("OnEnter", function(self)
            if UI.attached and ns.Adapter.SetTrackerHover then ns.Adapter:SetTrackerHover(true) end
            UI:Render(lastProgress)
            showTooltip(self or region, kind)
        end)
        region:SetScript("OnLeave", function()
            if UI.attached and ns.Adapter.SetTrackerHover then ns.Adapter:SetTrackerHover(false) end
            tooltipKind = nil
            GameTooltip:Hide()
        end)
    end
    local function openJourney()
        if not clickAllowed() then return end
        if InCombatLockdown() then
            ns:Print("Open Questie Journey after combat.")
            return
        end
        local ok, reason = ns.Adapter:OpenJourney()
        if not ok then ns:Print(reason or "Questie Journey is unavailable.") end
    end
    frame:SetScript("OnClick", openJourney)
    overall.frame:SetScript("OnClick", openJourney)
    frame.header:SetScript("OnClick", function()
        if UI.embedded then return end
        if not clickAllowed() or InCombatLockdown() then return end
        ns.Config.ToggleCollapsed()
    end)
    frame.settingsButton:SetScript("OnClick", function()
        if clickAllowed() then ns.Config.Open() end
    end)
    frame:SetScript("OnHide", function()
        if UI.attached and ns.Adapter.SetTrackerHover then ns.Adapter:SetTrackerHover(false) end
        stopDrag(false)
    end)
    self:ApplySettings()
end

function UI:ApplySettings()
    if not frame then return end
    self:Render(lastProgress)
end

local function hideDisplay()
    frame:Hide()
    local owner = GameTooltip:GetOwner()
    local ownsTooltip = owner == frame or owner == frame.header or owner == frame.settingsButton
        or owner == frame.overall.frame
    for _, view in pairs(sectionViews) do
        view.frame:Hide()
        ownsTooltip = ownsTooltip or owner == view.bar
    end
    if ownsTooltip then
        tooltipKind = nil
        GameTooltip:Hide()
    end
end

function UI:Render(progress, sections, overall)
    lastProgress = progress or lastProgress or {status = "waiting", message = "Waiting for Questie"}
    lastSections = sections or ns.sectionProgress or lastSections or {}
    lastOverall = ns.settings.showOverall and (overall or ns.overallProgress or lastOverall) or nil
    if not frame then return end
    if ns.DaylightIntegration and ns.DaylightIntegration:Render(lastProgress, lastSections, lastOverall) then
        if ns.SectionIntegration then ns.SectionIntegration:Clear() end
        if ns.TrackerIntegration then ns.TrackerIntegration:Detach() end
        hideDisplay()
        self.attached, self.embedded, self.sectionsEmbedded = false, false, false
        return
    end
    progress = lastProgress
    local anchor = ns.settings.attachToTracker and ns.Adapter.GetTrackerAnchor and ns.Adapter:GetTrackerAnchor()
    if ns.settings.attachToTracker and not anchor then
        -- Attached placement waits for Questie's ready, initialized tracker.
        -- Do not briefly show or reposition a separate window during startup.
        hideDisplay()
        return
    end
    local ready = hasProgress(progress)
    local hideComplete = ns.settings.hideComplete and ready and integer(progress.completed) == integer(progress.total)
    local visible = ns.settings.visible and not hideComplete
    local overallProgress = lastOverall or {status = "calculating", message = "Calculating all known quests...", mode = ns.settings.progressMode}
    local overallReady = hasProgress(overallProgress)
    local overallComplete = ns.settings.hideComplete and overallReady
        and integer(overallProgress.completed) == integer(overallProgress.total)
    local overallVisible = ns.settings.visible and ns.settings.showOverall and not overallComplete
    local insideTracker = anchor and ns.settings.trackerPlacement == "embedded"
    local nativeInteraction = (self.attached or self.sectionsEmbedded or anchor) and trackerInteracting()
    local paused = nativeInteraction or ((self.embedded or self.sectionsEmbedded) and InCombatLockdown())
    -- Questie owns its native resize/move loop, including the deferred update
    -- after release. Only repaint values while it or combat holds geometry.
    if not dragging and not paused then
        frame:SetScale(ns.settings.scale)
        local sectionMode = ns.settings.visible and insideTracker
            and ns.SectionIntegration and ns.Adapter.GetTrackerIntegration and ns.Adapter:GetTrackerIntegration()
        local matched, count = false, 0
        if sectionMode then
            matched, count = ns.SectionIntegration:Refresh(progress, lastSections, renderSection)
        elseif ns.SectionIntegration then
            ns.SectionIntegration:Clear()
        end
        self.currentSectionMatched, self.sectionCount = matched, count
        self.sectionsEmbedded = matched or (count or 0) > 0
        -- Inside Questie, zone/category progress belongs only to its real
        -- tracked headings. A separate display can still summarize the zone.
        self.showCurrentSummary, self.showOverallSummary = visible and not insideTracker, overallVisible
        local summaries = self.showCurrentSummary or self.showOverallSummary
        local embed = summaries and insideTracker
            and ns.TrackerIntegration and ns.Adapter.GetTrackerIntegration and ns.Adapter:GetTrackerIntegration()
        if insideTracker and not summaries then
            if ns.TrackerIntegration then ns.TrackerIntegration:Detach() end
            self.attached, self.embedded = true, true
            frame:SetClampedToScreen(false)
            applyStyle(true)
        else
            applyStyle(embed)
            updateAnchor(anchor, embed)
        end
    elseif paused then
        for _, view in pairs(sectionViews) do
            local data = lastSections[view.section.groupId]
                or (view.section.groupId == progress.zoneId and progress)
            if data then updateSectionValues(view, data) end
            if not ns.settings.visible or (data and ns.settings.hideComplete and hasProgress(data)
                and integer(data.completed) == integer(data.total)) then view.frame:Hide() end
        end
    end
    frame.title:SetText(progress.zoneName or "Questie Zone Completion")
    updateCount(progress, ready)
    drawSegments(progress, ready)
    frame.header.label:SetText(ns.settings.collapsed and "Zone Completion +" or "Zone Completion")
    frame.overall.title:SetText("Overall progress")
    updateCount(overallProgress, overallReady, frame.overall)
    drawSegments(overallProgress, overallReady, frame.overall.bar)
    local expanded = self.embedded or not ns.settings.collapsed
    local showCurrent = self.showCurrentSummary and visible and not insideTracker
    local showOverall = self.showOverallSummary and overallVisible
    frame.title:SetShown(expanded and showCurrent)
    frame.count:SetShown(expanded and showCurrent and frame.layout.countFits ~= false)
    frame.percent:SetShown(expanded and showCurrent and frame.layout.countFits ~= false)
    frame.bar:SetShown(expanded and showCurrent)
    frame.overall.frame:SetShown(expanded and showOverall)
    frame:SetShown((showCurrent or showOverall) and (not self.embedded or ns.TrackerIntegration:ShouldShow()))
    local owner = GameTooltip:GetOwner()
    if tooltipKind and (owner == frame or owner == frame.header or owner == frame.settingsButton) then
        showTooltip(owner, tooltipKind)
    elseif owner == frame.overall.frame then
        if showOverall and expanded then showTooltip(owner, "overall", overallProgress) else GameTooltip:Hide() end
    end
end
