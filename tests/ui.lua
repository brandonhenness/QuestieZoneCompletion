return function(test, equal)
    local function withUI(callback, initialSettings)
        local names = {"CreateFrame", "UIParent", "GameTooltip", "GetTime", "InCombatLockdown", "IsShiftKeyDown", "IsControlKeyDown", "hooksecurefunc"}
        local old = {}
        for _, name in ipairs(names) do old[name] = _G[name] end
        local now, combat, shift, ctrl = 20, false, false, false
        local function object(parent)
            local item = {scripts = {}, shown = true, scale = 1, width = 1920, height = 1080, parent = parent}
            function item:SetSize(w, h) self.width, self.height = w, h end
            function item:SetWidth(w) self.width = w end
            function item:SetHeight(h) self.height = h end
            function item:GetWidth() return self.width end
            function item:GetHeight() return self.height end
            function item:SetScale(value) self.scale = value end
            function item:GetScale() return self.scale end
            function item:GetEffectiveScale() return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end
            function item:GetCenter() return self.centerX or 960, self.centerY or 540 end
            function item:GetTop() return 1000 end
            function item:GetBottom() return 1000 - self.height end
            function item:SetParent(value) self.parent = value end
            function item:GetParent() return self.parent end
            function item:SetPoint(...) self.point = {...} end
            function item:GetNumPoints() return self.point and 1 or 0 end
            function item:GetPoint() return unpack(self.point) end
            function item:ClearAllPoints() self.point = nil end
            function item:SetAllPoints() end
            function item:SetText(text) self.text = text end
            function item:SetTextColor(...) self.color = {...} end
            function item:SetFont(...) self.font = {...} end
            function item:SetJustifyH() end
            function item:SetWordWrap(value) self.wordWrap = value end
            function item:SetMaxLines(value) self.maxLines = value end
            function item:GetUnboundedStringWidth() return #(self.text or "") * ((self.font and self.font[2]) or 12) * 0.6 end
            function item:GetStringHeight()
                local size = self.font and self.font[2] or 12
                local lines = self.wordWrap and math.max(1, math.ceil(self:GetUnboundedStringWidth() / math.max(1, self.width))) or 1
                return size * lines
            end
            function item:SetFrameStrata() end
            function item:SetMovable() end
            function item:SetClampedToScreen(value) self.clamped = value end
            function item:EnableMouse() end
            function item:RegisterForDrag() end
            function item:RegisterForClicks() end
            function item:SetBackdrop(value) self.backdrop = value end
            function item:SetBackdropColor(...) self.backdropColor = {...} end
            function item:SetBackdropBorderColor(...) self.borderColor = {...} end
            function item:SetScript(name, script) self.scripts[name] = script end
            function item:CreateFontString() return object(self) end
            function item:CreateTexture() return object(self) end
            function item:SetColorTexture(...) self.color = {...} end
            function item:SetTexture(value) self.texturePath = value end
            function item:SetShown(value) self.shown = value end
            function item:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
            function item:Hide() self.shown = false end
            function item:Show() self.shown = true end
            function item:StartMoving() self.moving = true end
            function item:StopMovingOrSizing() self.moving = false end
            return item
        end
        _G.CreateFrame = function(_, _, parent) return object(parent) end
        _G.UIParent = object()
        _G.GameTooltip = object()
        function GameTooltip:GetOwner() return self.owner end
        function GameTooltip:SetOwner(owner) self.owner, self.lines = owner, {} end
        function GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
        _G.GetTime = function() return now end
        _G.InCombatLockdown = function() return combat end
        _G.IsShiftKeyDown = function() return shift end
        _G.IsControlKeyDown = function() return ctrl end
        local ns = {messages = {}, opens = 0, settingsOpens = 0, trackerStarts = 0, trackerStops = 0}
        function ns:Print(message) self.messages[#self.messages + 1] = message end
        local style = {width = 304, leftInset = 14, rightInset = 30, headerFont = "QuestieHeader.ttf",
            font = "QuestieBody.ttf", headerFontSize = 14, fontSize = 12, outline = "OUTLINE", headerOutline = "THICKOUTLINE",
            zoneFont = "QuestieZone.ttf", zoneFontSize = 14, zoneOutline = "OUTLINE", zoneColor = {0.75, 0.75, 0.75},
            sectionLeftInset = 10, sectionRightInset = 34,
            headerColor = {1, 0.82, 0}, textColor = {0.9, 0.9, 0.9}, backdropEnabled = false, borderEnabled = false}
        ns.Adapter = {
            OpenJourney = function() ns.opens = ns.opens + 1; return true end,
            GetTrackerStyle = function() return style end,
            GetTrackerIcon = function() return ns.icon end,
            StartTrackerDrag = function()
                ns.trackerStarts = ns.trackerStarts + 1
                if ns.dragFailure then return false, "Tracker cannot move." end
                ns.movingTracker = ns.Adapter:GetTrackerAnchor()
                ns.movingTracker:StartMoving()
                return true
            end,
            StopTrackerDrag = function()
                ns.trackerStops = ns.trackerStops + 1
                ns.movingTracker:StopMovingOrSizing()
                return true
            end,
        }
        assert(loadfile("Config.lua"))("QuestieZoneCompletion", ns)
        local settings = {schemaVersion = 7, showOverall = false, sectionScope = "current", attachToTracker = false}
        for key, value in pairs(initialSettings or {}) do settings[key] = value end
        ns.settings = ns.Config.Initialize(settings)
        ns.Config.Open = function() ns.settingsOpens = ns.settingsOpens + 1 end
        assert(loadfile("UI.lua"))("QuestieZoneCompletion", ns)
        ns.UI:Create()
        local ok, reason = pcall(callback, ns, {
            combat = function(value) combat = value end,
            shift = function(value) shift = value end,
            ctrl = function(value) ctrl = value end,
            time = function(value) now = value end,
            object = object,
            style = style,
        })
        for _, name in ipairs(names) do _G[name] = old[name] end
        if not ok then error(reason, 0) end
    end

    local function progress(mode)
        return {status = "ready", mode = mode or "total", zoneName = "The Barrens", zoneId = 17, completed = 15,
            inProgress = 22, available = 13, missingRequirements = 50, total = mode == "available" and 50 or 100,
            percent = mode == "available" and 30 or 15, unknown = 0, breadcrumbs = 4,
            excluded = 10, repeatable = 8, alternatives = 0, unobtainable = 2}
    end

    local function overallProgress()
        return {status = "ready", mode = "total", zoneName = "All known quests", completed = 180,
            inProgress = 20, available = 40, missingRequirements = 60, total = 300,
            percent = 60, unknown = 0, excluded = 12, repeatable = 8, alternatives = 1, unobtainable = 3}
    end

    local function cardRectangle(item, card)
        if item == card then return {x = 0, y = 0, w = card:GetWidth(), h = card:GetHeight()} end
        local point = assert(item.point, "card region has no anchor")
        local explicit = type(point[2]) == "table"
        local parent = explicit and point[2] or item:GetParent()
        local relative = cardRectangle(parent, card)
        local ownAnchor, relativeAnchor = point[1], explicit and point[3] or point[1]
        local dx, dy = explicit and point[4] or point[2], explicit and point[5] or point[3]
        local function horizontal(anchor)
            return anchor:find("RIGHT", 1, true) and 1 or anchor:find("LEFT", 1, true) and 0 or 0.5
        end
        local function vertical(anchor)
            return anchor:find("BOTTOM", 1, true) and 1 or anchor:find("TOP", 1, true) and 0 or 0.5
        end
        local w, h = item:GetWidth(), item:GetHeight()
        return {x = relative.x + relative.w * horizontal(relativeAnchor) + (dx or 0) - w * horizontal(ownAnchor),
            y = relative.y + relative.h * vertical(relativeAnchor) - (dy or 0) - h * vertical(ownAnchor), w = w, h = h}
    end

    local function assertCardBounds(frame, equal)
        local regions = {frame.header, frame.header.label, frame.settingsButton, frame.settingsButton.glyph}
        if frame.title.shown then
            for _, item in ipairs({frame.title, frame.count, frame.percent, frame.bar}) do regions[#regions + 1] = item end
        end
        if frame.overall.frame.shown then
            regions[#regions + 1] = frame.overall.frame
            for _, item in ipairs({frame.overall.title, frame.overall.count, frame.overall.percent, frame.overall.bar}) do
                regions[#regions + 1] = item
            end
        end
        for _, item in ipairs(regions) do
            local rect = cardRectangle(item, frame)
            equal(rect.x >= 12 - 0.001 and rect.y >= 12 - 0.001, true, "card text and bars need top/left padding")
            equal(rect.x + rect.w <= frame:GetWidth() - 12 + 0.001, true, "card region exceeds right padding")
            equal(rect.y + rect.h <= frame:GetHeight() - 12 + 0.001, true, "card region exceeds bottom padding")
        end
    end

    test("widget displays four progress segments with no on-screen legend", function()
        withUI(function(ns)
            ns.UI:Render(progress())
            local frame = ns.UI.frame
            equal(frame.count.text, "15 / 100 completed")
            equal(frame.percent.text, "15%")
            equal(frame.legend, nil)
            equal(frame.bar.segments.completed.width, frame.bar:GetWidth() * 15 / 100)
            equal(frame.bar.segments.inProgress.width, frame.bar:GetWidth() * 22 / 100)
            equal(frame.bar.segments.available.width, frame.bar:GetWidth() * 13 / 100)
            equal(frame.bar.segments.missingRequirements.width, frame.bar:GetWidth() * 50 / 100)
            equal(frame.unlocked, nil)
            equal(frame.scripts.OnUpdate, nil)
        end)
    end)

    test("short tooltip provides colored counts while available mode excludes missing from the bar", function()
        withUI(function(ns)
            ns.UI:Render(progress("available"))
            local frame = ns.UI.frame
            equal(frame.count.text, "15 / 50 completed")
            equal(frame.percent.text, "30%")
            equal(frame.bar.segments.missingRequirements.shown, false)
            equal(frame.legend, nil)
            equal(frame.bar.segments.completed.width, frame.bar:GetWidth() * 15 / 50)
            frame.scripts.OnEnter()
            local tooltip = table.concat(GameTooltip.lines, "\n")
            equal(tooltip:find("Missing requirements: 50", 1, true) ~= nil, true)
            equal(tooltip:find("missing requirements excluded", 1, true) ~= nil, true)
            equal(tooltip:find("unobtainable", 1, true), nil)
            equal(tooltip:find("breadcrumb", 1, true), nil)
            equal(tooltip:find("Ctrl-drag", 1, true), nil)
            equal(#GameTooltip.lines, 6)
            equal(tooltip:find("coverage", 1, true), nil)
        end)
    end)

    test("unknown empty and dependency states show no fabricated percentage or hiding", function()
        withUI(function(ns)
            ns.settings.hideComplete = true
            local data = progress()
            data.status, data.unknown = "incomplete", 1
            ns.UI:Render(data)
            equal(ns.UI.frame.percent.text, "\226\128\148")
            equal(ns.UI.frame.bar.segments.completed.shown, false)
            equal(ns.UI.frame.shown, true)
            ns.UI:Render({status = "waiting", completed = 0, total = 0})
            equal(ns.UI.frame.count.text, "\226\128\148")
            ns.UI:Render({status = "ready", completed = 0, total = 0, percent = 100})
            equal(ns.UI.frame.percent.text, "\226\128\148")
            equal(ns.UI.frame.shown, true)
        end)
    end)

    test("hide complete respects selected denominator and never rounds unfinished data to 100", function()
        withUI(function(ns)
            ns.settings.hideComplete = true
            local data = progress("available")
            data.completed, data.inProgress, data.available, data.percent = 50, 0, 0, 100
            ns.UI:Render(data)
            equal(ns.UI.frame.shown, false)
            data.completed, data.available, data.percent = 49, 1, 99.9
            ns.UI:Render(data)
            equal(ns.UI.frame.shown, true)
            equal(ns.UI.frame.percent.text, "99%")
        end)
    end)

    test("widget click blocks combat and Ctrl clicks and reports failed Journey navigation", function()
        withUI(function(ns, control)
            ns.UI.frame.scripts.OnClick()
            equal(ns.opens, 1)
            control.ctrl(true)
            ns.UI.frame.scripts.OnClick()
            equal(ns.opens, 1)
            control.ctrl(false)
            control.combat(true)
            ns.UI.frame.scripts.OnClick()
            equal(ns.opens, 1)
            equal(ns.messages[1], "Open Questie Journey after combat.")
            control.combat(false)
            ns.Adapter.OpenJourney = function() return false, "Journey changed." end
            ns.UI.frame.scripts.OnClick()
            equal(ns.messages[2], "Journey changed.")
        end)
    end)

    test("ordinary and Shift dragging cannot move widget and Ctrl-drag saves scaled position", function()
        withUI(function(ns, control)
            local frame = ns.UI.frame
            ns.settings.scale = 1.5
            ns.UI:ApplySettings()
            frame.scripts.OnDragStart(frame)
            equal(frame.moving, nil)
            frame.scripts.OnDragStop(frame)
            frame.scripts.OnClick()
            equal(ns.opens, 0)
            control.shift(true)
            frame.scripts.OnDragStart(frame)
            equal(frame.moving, nil)
            frame.scripts.OnDragStop(frame)
            control.shift(false)
            frame.centerX, frame.centerY = 800, 400
            control.ctrl(true)
            frame.scripts.OnDragStart(frame)
            equal(frame.moving, true)
            frame.scripts.OnDragStop(frame)
            equal(frame.moving, false)
            equal(ns.settings.x, 240)
            equal(ns.settings.y, 60)
            equal(frame.point[4], 160)
            equal(frame.point[5], 40)
            control.ctrl(false)
            frame.scripts.OnClick()
            equal(ns.opens, 0)
            control.time(21)
            frame.scripts.OnClick()
            equal(ns.opens, 1)
        end)
    end)

    test("attachment inherits tracker motion visibility and scale without modifying scripts", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.UI:ApplySettings()
            local frame = ns.UI.frame
            equal(ns.UI.attached, true)
            equal(frame:GetParent(), tracker)
            equal(frame.point[1], "BOTTOMLEFT")
            equal(frame.point[2], tracker)
            equal(frame.point[3], "TOPLEFT")
            tracker.scale = 1.3
            equal(frame:GetEffectiveScale(), 1.3)
            tracker:Hide()
            equal(frame:IsVisible(), false)
            tracker:Show()
            equal(frame:IsVisible(), true)
            equal(next(tracker.scripts), nil)
            equal(tracker.point, nil)
        end)
    end)

    test("attached Ctrl-drag moves Questie without detaching or changing standalone position", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            tracker.scale = 2
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.UI:ApplySettings()
            local frame = ns.UI.frame
            frame.centerX, frame.centerY = 800, 400
            local oldX, oldY = ns.settings.x, ns.settings.y
            control.ctrl(true)
            frame.scripts.OnDragStart(frame)
            equal(ns.settings.attachToTracker, true)
            equal(ns.UI.attached, true)
            equal(frame:GetParent(), tracker)
            equal(ns.settings.x, oldX)
            equal(ns.settings.y, oldY)
            equal(tracker.moving, true)
            equal(frame.moving, nil)
            equal(ns.trackerStarts, 1)
            frame.point = {"moving"}
            ns.UI:Render(progress())
            equal(frame.point[1], "moving")
            control.ctrl(false)
            frame.scripts.OnDragStop(frame)
            equal(ns.trackerStops, 1)
            equal(tracker.moving, false)
            equal(ns.settings.attachToTracker, true)
            equal(ns.settings.x, oldX)
            equal(ns.settings.y, oldY)
        end)
    end)

    test("separate card keeps themed fonts with its own padded width and charcoal background", function()
        withUI(function(ns, control)
            local frame = ns.UI.frame
            ns.UI:Render(progress())
            equal(frame:GetWidth(), 280)
            equal(frame:GetHeight(), 93)
            equal(frame.header.label.font[1], "QuestieHeader.ttf")
            equal(frame.header.label.font[2], 14)
            equal(frame.header.label.font[3], "THICKOUTLINE")
            equal(frame.title.font[1], "QuestieZone.ttf")
            equal(frame.count.font[1], "QuestieBody.ttf")
            equal(frame.count.font[2], 12)
            equal(frame.count.font[3], "OUTLINE")
            equal(frame.header.label.color[2], 0.82)
            equal(frame.count.color[1], 0.9)
            equal(frame.title.point[4], 12)
            equal(frame.percent.point[4], -12)
            equal(frame.backdrop.bgFile, "Interface\\Tooltips\\UI-Tooltip-Background")
            equal(frame.backdropColor[4], 0.85)
            control.style.width = 360
            control.style.backdropEnabled, control.style.borderEnabled = true, true
            control.style.backdropColor, control.style.borderColor = {0.2, 0.3, 0.4, 0.6}, {1, 1, 1, 0.8}
            ns.settings.opacity = 0.5
            ns.UI:Render(progress())
            equal(frame:GetWidth(), 280)
            equal(frame.bar:GetWidth(), 256)
            equal(frame.backdrop.bgFile, "Interface\\Tooltips\\UI-Tooltip-Background")
            equal(frame.backdrop.edgeSize, 8)
            equal(frame.backdropColor[1], 0.10)
            equal(frame.backdropColor[4], 0.5)
            equal(frame.borderColor[4], 0.65 * 0.5)
            control.style.width = 25
            ns.UI:Render(progress())
            equal(frame:GetWidth(), 280)
            equal(frame.bar.point[4] + frame.bar:GetWidth() <= frame:GetWidth() - 12, true)
        end)
    end)

    test("separate opacity works with Questie backgrounds disabled and does not inherit its fade", function()
        withUI(function(ns, control)
            local frame = ns.UI.frame
            for _, enabled in ipairs({false, true}) do
                control.style.backdropEnabled = enabled
                for _, nativeAlpha in ipairs({0, 0.2, 1}) do
                    control.style.backdropColor = {0.2, 0.3, 0.4, nativeAlpha}
                    for _, opacity in ipairs({0, 0.25, 1}) do
                        ns.settings.opacity = opacity
                        ns.UI:Render(progress())
                        equal(frame.backdrop.bgFile, "Interface\\Tooltips\\UI-Tooltip-Background")
                        equal(frame.backdropColor[1], 0.10)
                        equal(frame.backdropColor[2], 0.11)
                        equal(frame.backdropColor[3], 0.13)
                        equal(frame.backdropColor[4], opacity)
                        equal(frame.borderColor[4], 0.65 * opacity)
                        equal(ns.settings.opacity, opacity)
                    end
                end
            end
        end)
    end)

    test("separate current-only card keeps every visible region inside its padded backdrop", function()
        withUI(function(ns)
            ns.UI:Render(progress("available"))
            local frame = ns.UI.frame
            assertCardBounds(frame, equal)
            local title, count, percent, bar = cardRectangle(frame.title, frame), cardRectangle(frame.count, frame),
                cardRectangle(frame.percent, frame), cardRectangle(frame.bar, frame)
            equal(count.y >= title.y + title.h, true)
            equal(percent.y, count.y)
            equal(count.x + count.w < percent.x, true)
            equal(bar.y > count.y + count.h, true)
            equal(bar.y + bar.h, frame:GetHeight() - 12)
            equal(bar.h, 4)
            equal(frame.overall.frame.shown, false)
            equal(frame.header.label:GetUnboundedStringWidth() <= frame.header:GetWidth(), true)
        end)
    end)

    test("separate stacked summaries have matching rows and a clear gap", function()
        withUI(function(ns)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            local frame, overall = ns.UI.frame, ns.UI.frame.overall
            assertCardBounds(frame, equal)
            local overallTitle, overallCount = cardRectangle(overall.title, frame), cardRectangle(overall.count, frame)
            local overallBar, currentTitle = cardRectangle(overall.bar, frame), cardRectangle(frame.title, frame)
            equal(overall.layout.embedded, false)
            equal(overallCount.y > overallTitle.y + overallTitle.h, true, "summary count belongs beneath its title")
            equal(currentTitle.y - overallBar.y - overallBar.h, 14)
            equal(overall.bar:GetWidth(), frame.bar:GetWidth())
            equal(overall.bar:GetHeight(), frame.bar:GetHeight())
            equal(cardRectangle(overall.percent, frame).x, cardRectangle(frame.percent, frame).x,
                "equal percent strings share the card's right edge")
        end)
    end)

    test("separate completion hiding reclaims unused sections without moving the surviving block", function()
        withUI(function(ns)
            ns.settings.showOverall, ns.settings.hideComplete = true, true
            local current, overall = progress("available"), overallProgress()
            current.completed, current.percent = current.total, 100
            ns.UI:Render(current, nil, overall)
            local frame = ns.UI.frame
            assertCardBounds(frame, equal)
            local firstY, oneHeight = cardRectangle(frame.overall.title, frame).y, frame:GetHeight()
            equal(frame.title.shown, false)
            overall.completed, overall.percent = overall.total, 100
            ns.UI:Render(progress("available"), nil, overall)
            assertCardBounds(frame, equal)
            equal(frame:GetHeight(), oneHeight)
            equal(cardRectangle(frame.title, frame).y, firstY)
            equal(frame.overall.frame.shown, false)
            ns.UI:Render(current, nil, overall)
            equal(frame.shown, false)
        end)
    end)

    test("separate collapsed card contains only its padded actionable header", function()
        withUI(function(ns)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            local frame = ns.UI.frame
            local expandedHeight = frame:GetHeight()
            frame.header.scripts.OnClick()
            assertCardBounds(frame, equal)
            equal(frame:GetHeight(), frame.layout.headerHeight + 24)
            equal(frame:GetHeight() < expandedHeight, true)
            equal(frame.title.shown, false)
            equal(frame.overall.frame.shown, false)
            frame.settingsButton.scripts.OnClick()
            equal(ns.settingsOpens, 1)
            equal(ns.settings.collapsed, true)
            frame.header.scripts.OnClick()
            assertCardBounds(frame, equal)
            equal(frame:GetHeight(), expandedHeight)
        end)
    end)

    test("separate large fonts and long titles stay bounded while scale moves the whole card", function()
        withUI(function(ns, control)
            control.style.headerFontSize, control.style.fontSize, control.style.zoneFontSize = 64, 64, 64
            ns.settings.showOverall = true
            local data = progress("available")
            data.zoneName = string.rep("A long localized zone title ", 8)
            data.completed, data.total = 12345, 67890
            local logicalWidth, logicalHeight
            for _, scale in ipairs({0.6, 1, 1.8}) do
                ns.settings.scale = scale
                control.style.width = scale * 1000
                ns.UI:Render(data, nil, overallProgress())
                local frame = ns.UI.frame
                assertCardBounds(frame, equal)
                equal(frame.header.label.font[2], 32)
                equal(frame.title.font[2], 32)
                equal(frame.count.font[2], 32)
                equal(frame.title.wordWrap, false)
                equal(frame.title.maxLines, 1)
                equal(frame.count.text, "12345 / 67890")
                equal(frame.header.label:GetUnboundedStringWidth() <= frame.header:GetWidth(), true)
                equal(frame:GetWidth() > 280, true, "large themed header needs room")
                equal(frame:GetScale(), scale)
                if logicalWidth then equal(frame:GetWidth(), logicalWidth); equal(frame:GetHeight(), logicalHeight) end
                logicalWidth, logicalHeight = frame:GetWidth(), frame:GetHeight()
                local x, y = ns.settings.x, ns.settings.y
                frame.header.scripts.OnClick()
                assertCardBounds(frame, equal)
                equal(frame:GetWidth(), logicalWidth, "collapse keeps the large-font card width")
                equal(ns.settings.x, x)
                equal(ns.settings.y, y)
                frame.header.scripts.OnClick()
                equal(frame:GetWidth(), logicalWidth)
                equal(frame:GetHeight(), logicalHeight)
            end
        end)
    end)

    test("separate summary anchors recover after switching through Above Questie", function()
        withUI(function(ns, control)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.UI:ApplySettings()
            equal(ns.UI.frame.overall.layout.embedded, true)
            equal(ns.UI.frame.overall.count.point[1], "TOPRIGHT")
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(ns.UI.frame.overall.layout.embedded, false)
            equal(ns.UI.frame.overall.count.point[1], "TOPLEFT")
            assertCardBounds(ns.UI.frame, equal)
        end)
    end)

    test("above Questie mirrors its live background and border independently of separate opacity", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.settings.opacity = 1
            ns.UI:Render(progress())
            local frame = ns.UI.frame
            equal(frame.backdrop, nil)
            control.style.backdropEnabled, control.style.borderEnabled = true, true
            control.style.backdropColor = {0.2, 0.3, 0.4, 0.6}
            control.style.borderColor = {1, 0.8, 0.4, 0.8}
            ns.settings.opacity = 0
            ns.UI:ApplySettings()
            equal(frame.backdropColor[1], 0.2)
            equal(frame.backdropColor[4], 0.6)
            equal(frame.borderColor[4], 0.8)
            ns.settings.opacity = 1
            ns.UI:ApplySettings()
            equal(frame.backdropColor[4], 0.6)
            control.style.backdropColor[4], control.style.borderColor[4] = 0.05, 0.1
            ns.UI:ApplySettings()
            equal(frame.backdropColor[4], 0.05)
            equal(frame.borderColor[4], 0.1)
            equal(tracker.backdrop, nil)
        end)
    end)

    test("opacity styling follows the selected placement immediately across separate inside and above", function()
        withUI(function(ns, control)
            ns.settings.opacity = 0.4
            ns.UI:Render(progress())
            equal(ns.UI.frame.backdropColor[4], 0.4)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.Adapter.GetTrackerIntegration = function() return nil end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "embedded"
            ns.UI:ApplySettings()
            equal(ns.UI.frame.backdrop, nil)
            ns.settings.trackerPlacement = "above"
            ns.UI:ApplySettings()
            equal(ns.UI.frame.backdrop, nil)
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(ns.UI.frame.backdrop.bgFile, "Interface\\Tooltips\\UI-Tooltip-Background")
            equal(ns.UI.frame.backdropColor[4], 0.4)
        end)
    end)

    test("failed attached movement and combat do not detach or begin an independent drag", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.UI:ApplySettings()
            local frame = ns.UI.frame
            control.ctrl(true)
            ns.dragFailure = true
            frame.scripts.OnDragStart(frame)
            equal(ns.messages[1], "Tracker cannot move.")
            equal(frame.moving, nil)
            equal(ns.settings.attachToTracker, true)
            frame.scripts.OnDragStop(frame)
            equal(ns.trackerStops, 0)
            control.combat(true)
            frame.scripts.OnDragStart(frame)
            equal(ns.messages[2], "Move the tracker after combat.")
            equal(ns.trackerStarts, 1)
            equal(ns.settings.attachToTracker, true)
        end)
    end)

    test("hiding a dragged section finishes the delegated tracker movement", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.UI:ApplySettings()
            control.ctrl(true)
            ns.UI.frame.scripts.OnDragStart(ns.UI.frame)
            ns.UI.frame.scripts.OnHide()
            equal(ns.trackerStops, 1)
            equal(tracker.moving, false)
            ns.UI.frame.scripts.OnDragStop(ns.UI.frame)
            equal(ns.trackerStops, 1)
        end)
    end)

    test("narrow tracker drops completed and keeps count and percent on one line", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            local data = progress("available")
            data.completed, data.total, data.percent = 17, 52, 100 * 17 / 52
            control.style.width = 180
            ns.UI:Render(data)
            local frame = ns.UI.frame
            equal(frame.count.text, "17 / 52")
            equal(frame.percent.text, "32%")
            equal(frame.count.wordWrap, false)
            equal(frame.percent.wordWrap, false)
            equal(frame.count:GetHeight(), 14)
            equal(frame.percent:GetHeight(), 14)
            equal(frame.count:GetWidth() + frame.percent:GetWidth() + 8, frame.layout.innerWidth)
            control.style.width = 350
            ns.UI:Render(data)
            equal(frame.count.text, "17 / 52 completed")
            -- A large font changes measured width even without another resize.
            control.style.fontSize = 26
            ns.UI:Render(data)
            equal(frame.count.text, "17 / 52")
            equal(frame.count:GetHeight(), 28)
        end)
    end)

    test("header minimizes only the body and preserves collapse through layout refreshes", function()
        withUI(function(ns)
            ns.UI:Render(progress())
            local frame = ns.UI.frame
            equal(frame.header.label.text, "Zone Completion")
            frame.header.scripts.OnClick()
            equal(ns.settings.collapsed, true)
            equal(frame.header.label.text, "Zone Completion +")
            equal(frame:GetHeight(), 40)
            equal(frame.shown, true)
            equal(frame.header.shown, true)
            equal(frame.settingsButton.shown, true)
            equal(frame.title.shown, false)
            equal(frame.count.shown, false)
            equal(frame.percent.shown, false)
            equal(frame.bar.shown, false)
            ns.UI:Render(progress("available"))
            equal(frame.bar.shown, false)
            equal(ns.settings.collapsed, true)
            equal(ns.opens, 0)
            frame.header.scripts.OnClick()
            equal(ns.settings.collapsed, false)
            equal(frame.bar.shown, true)
            equal(frame.title.shown, true)
            equal(frame:GetHeight(), 93)
        end)
    end)

    test("question mark opens only settings and preserves tiny child tooltips", function()
        withUI(function(ns)
            local frame = ns.UI.frame
            ns.UI:Render(progress())
            equal(frame.settingsButton.glyph.text, "?")
            equal(frame.settingsButton.glyph.shown, true)
            ns.icon = "Interface/AddOns/Questie/Icons/complete.blp"
            ns.UI:Render(progress())
            equal(frame.settingsButton.texture.texturePath, ns.icon)
            equal(frame.settingsButton.texture.shown, true)
            equal(frame.settingsButton.glyph.shown, false)
            frame.settingsButton.scripts.OnClick()
            equal(ns.settingsOpens, 1)
            equal(ns.opens, 0)
            equal(ns.settings.collapsed, false)
            frame.settingsButton.scripts.OnEnter(frame.settingsButton)
            equal(GameTooltip.text, "Open settings")
            equal(#GameTooltip.lines, 0)
            ns.UI:Render(progress("available"))
            equal(GameTooltip.text, "Open settings")
            equal(#GameTooltip.lines, 0)
            frame.header.scripts.OnEnter(frame.header)
            equal(GameTooltip.text, "Zone Completion")
            equal(#GameTooltip.lines, 2)
        end)
    end)

    test("header and settings share attached Ctrl-drag without accidental click actions", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.UI:ApplySettings()
            local frame = ns.UI.frame
            control.ctrl(true)
            frame.header.scripts.OnDragStart(frame.header)
            equal(tracker.moving, true)
            equal(frame.header.moving, nil)
            control.ctrl(false)
            frame.header.scripts.OnDragStop(frame.header)
            frame.header.scripts.OnClick()
            equal(ns.settings.collapsed, false)
            equal(ns.settings.attachToTracker, true)
            equal(ns.trackerStops, 1)
            control.time(21)
            control.ctrl(true)
            frame.settingsButton.scripts.OnDragStart(frame.settingsButton)
            equal(tracker.moving, true)
            equal(frame.settingsButton.moving, nil)
            control.ctrl(false)
            frame.settingsButton.scripts.OnDragStop(frame.settingsButton)
            frame.settingsButton.scripts.OnClick()
            equal(ns.settingsOpens, 0)
            equal(ns.opens, 0)
            equal(ns.trackerStops, 2)
        end)
    end)

    test("header control clicks do not change collapse or settings during a Ctrl gesture", function()
        withUI(function(ns, control)
            local frame = ns.UI.frame
            control.ctrl(true)
            frame.header.scripts.OnClick()
            frame.settingsButton.scripts.OnClick()
            equal(ns.settings.collapsed, false)
            equal(ns.settingsOpens, 0)
            control.ctrl(false)
            control.combat(true)
            frame.header.scripts.OnClick()
            equal(ns.settings.collapsed, false)
        end)
    end)

    local function embeddedFixture(ns, control)
        ns.settings.attachToTracker = true
        local tracker = control.object(UIParent)
        tracker:SetWidth(control.style.width)
        ns.Adapter.GetTrackerAnchor = function() return tracker end
        ns.Adapter.GetTrackerIntegration = function() return {baseFrame = tracker} end
        local integration = {expanded = true, attachments = 0, detachments = 0}
        function integration:Attach(widget, height)
            self.attachments = self.attachments + 1
            if self.reject then return false end
            self.active, self.reserved = true, height
            widget:SetParent(tracker)
            widget:ClearAllPoints()
            widget:SetPoint("TOPLEFT", tracker, "TOPLEFT", 0, -30)
            return true
        end
        function integration:Detach()
            if self.active then self.detachments = self.detachments + 1 end
            self.active = false
        end
        function integration:ShouldShow() return self.active and self.expanded end
        ns.TrackerIntegration = integration
        return tracker, integration
    end

    local function nativeSectionsFixture(ns, control)
        local tracker, fallback = embeddedFixture(ns, control)
        local integration = {sections = {}, draws = {}, refreshes = 0, clears = 0}
        function integration:Refresh(current, data, renderer)
            self.refreshes = self.refreshes + 1
            local matched, count = false, 0
            self.draws = {}
            for _, section in ipairs(self.sections) do
                if section.groupId == current.zoneId then matched = true end
                local value = data[section.groupId] or (section.groupId == current.zoneId and current)
                if value then
                    local widget, extra = renderer(section, value)
                    widget:Show()
                    self.draws[#self.draws + 1] = {widget = widget, extra = extra, section = section}
                    count = count + 1
                end
            end
            return matched, count
        end
        function integration:Clear()
            self.clears = self.clears + 1
            for _, draw in ipairs(self.draws) do draw.widget:Hide() end
            self.draws = {}
        end
        local function section(groupId, name, width)
            local line = control.object(tracker)
            line:SetSize(width or 260, 18)
            line.mode, line.expandZone = "zone", {zoneId = name}
            line.label = control.object(line)
            line.label:SetFont("QuestieZone.ttf", 12, "")
            line.label:SetText(name)
            line.label:SetHeight(14)
            line.scripts.OnClick = function() end
            return {key = name, groupId = groupId, groupName = name, line = line}
        end
        ns.SectionIntegration = integration
        return tracker, fallback, integration, section
    end

    test("every progress bar uses live tracker width despite stale native header widths after reset", function()
        withUI(function(ns, control)
            local tracker, _, integration, makeSection = nativeSectionsFixture(ns, control)
            local cooking = makeSection(-304, "Cooking", 159)
            local barrens = makeSection(17, "The Barrens", 159)
            local thunder = makeSection(1638, "Thunder Bluff", 319)
            integration.sections = {cooking, barrens, thunder}
            ns.settings.sectionScope, ns.settings.showOverall = "all", true
            local cookingData = progress("available")
            cookingData.zoneId, cookingData.zoneName = -304, "Cooking"
            local thunderData = progress("available")
            thunderData.zoneId, thunderData.zoneName = 1638, "Thunder Bluff"
            local sections = {[-304] = cookingData, [17] = progress("available"), [1638] = thunderData}
            for _, width in ipairs({363, 204, 484, 204}) do
                control.style.width = width
                tracker:SetWidth(width)
                ns.UI:Render(progress("available"), sections, overallProgress())
                equal(ns.UI.frame.overall.bar:GetWidth(), width - 44)
                for _, section in ipairs(integration.sections) do
                    equal(ns.UI.sectionViews[section.line].bar:GetWidth(), width - 44)
                end
            end
            -- Our presentation does not rewrite Questie's cached row geometry.
            equal(cooking.line:GetWidth(), 159)
            equal(thunder.line:GetWidth(), 319)
        end)
    end)

    test("native resize and its settle window defer UI geometry while refreshing values", function()
        withUI(function(ns, control)
            local tracker, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            integration.sections = {current}
            ns.settings.showOverall = true
            local active, settling = false, false
            local topReads, sectionReads = 0, 0
            ns.Adapter.IsTrackerInteracting = function() return active end
            function top:IsInteracting() topReads = topReads + 1; return settling end
            function integration:IsInteracting() sectionReads = sectionReads + 1; return false end
            ns.UI:Render(progress("available"), nil, overallProgress())
            local frame, view = ns.UI.frame, ns.UI.sectionViews[current.line]
            local attachments, refreshes = top.attachments, integration.refreshes
            local beforeTopReads, beforeSectionReads = topReads, sectionReads
            local oldWidth, oldBarWidth = frame:GetWidth(), view.bar:GetWidth()
            active = true
            tracker:SetSize(404, 500)
            control.style.width = 404
            ns.settings.scale = 1.5
            local updated = overallProgress()
            updated.completed, updated.percent = 210, 70
            ns.UI:Render(progress("available"), nil, updated)
            equal(frame.overall.count.text, "210 / 300")
            equal(frame:GetScale(), 1)
            equal(frame:GetWidth(), oldWidth)
            equal(view.bar:GetWidth(), oldBarWidth)
            equal(top.attachments, attachments)
            equal(integration.refreshes, refreshes)
            equal(topReads, beforeTopReads + 1)
            equal(sectionReads, beforeSectionReads + 1)
            equal(tracker:GetHeight(), 500)
            active, settling = false, true
            ns.UI:ApplySettings()
            equal(top.attachments, attachments)
            equal(integration.refreshes, refreshes)
            equal(frame:GetScale(), 1)
            settling = false
            ns.UI:ApplySettings()
            equal(frame:GetScale(), 1.5)
            equal(top.attachments, attachments + 1)
            equal(integration.refreshes, refreshes + 1)
            equal(frame:GetWidth() * 1.5, 404)
            equal(math.abs(view.bar:GetWidth() * view.frame:GetScale() - 360) < 0.01, true)
            equal(math.abs(frame.overall.bar:GetWidth() * frame:GetScale() - 360) < 0.01, true)
            equal(tracker:GetHeight(), 500)
        end)
    end)

    test("a separate display remains independent of native tracker resize gestures", function()
        withUI(function(ns)
            ns.settings.attachToTracker = false
            ns.Adapter.IsTrackerInteracting = function() return true end
            ns.settings.scale = 1.4
            ns.UI:ApplySettings()
            equal(ns.UI.frame:GetParent(), UIParent)
            equal(ns.UI.frame:GetScale(), 1.4)
            equal(ns.UI.attached, false)
        end)
    end)

    test("native section progress replaces the extra header and summary while retaining heading clicks", function()
        withUI(function(ns, control)
            local tracker, fallback, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            integration.sections = {current}
            ns.SectionIntegration = nil
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            equal(fallback.active, true)
            ns.SectionIntegration = integration
            ns.settings.showOverall = false
            ns.settings.collapsed = true
            local originalClick = current.line.scripts.OnClick
            ns.UI:Render(progress("available"))
            local view = ns.UI.sectionViews[current.line]
            equal(ns.UI.currentSectionMatched, true)
            equal(ns.UI.frame.shown, false)
            equal(ns.UI.frame.header.shown, false)
            equal(ns.UI.frame.settingsButton.shown, false)
            equal(fallback.active, false)
            equal(view.frame:GetParent(), current.line)
            equal(view.count.text, "15 / 50  30%")
            equal(view.count.shown, true)
            equal(view.bar:GetWidth(), 260)
            equal(view.bar:GetHeight(), 4)
            equal(view.bar.segments.completed.width, 78)
            equal(view.title, nil)
            equal(integration.draws[1].extra, 9)
            equal(current.line.scripts.OnClick, originalClick)
            equal(ns.settings.collapsed, true)
            view.bar.scripts.OnEnter()
            equal(GameTooltip.text, "The Barrens")
            control.ctrl(true)
            view.bar.scripts.OnDragStart()
            equal(tracker.moving, true)
            control.ctrl(false)
            view.bar.scripts.OnDragStop()
            equal(tracker.moving, false)
            view.bar.scripts.OnClick()
            equal(ns.opens, 0)
        end)
    end)

    test("other tracked section bars remain without creating an untracked current-zone summary", function()
        withUI(function(ns, control)
            local _, fallback, integration, makeSection = nativeSectionsFixture(ns, control)
            local cooking = makeSection(-304, "Cooking")
            integration.sections = {cooking}
            ns.settings.sectionScope = "all"
            local data = progress("available")
            data.zoneId, data.zoneName = -304, "Cooking"
            data.completed, data.inProgress, data.available, data.total, data.percent = 2, 1, 5, 8, 25
            ns.UI:Render(progress("available"), {[-304] = data})
            local view = ns.UI.sectionViews[cooking.line]
            equal(ns.UI.currentSectionMatched, false)
            equal(ns.UI.frame.shown, false)
            equal(ns.UI.frame.header.shown, false)
            equal(ns.UI.frame.settingsButton.shown, false)
            equal(ns.UI.frame.title.text, "The Barrens")
            equal(ns.UI.frame.title.shown, false)
            equal(ns.UI.frame.count.shown, false)
            equal(ns.UI.frame.bar.shown, false)
            equal(ns.UI.frame:GetHeight(), 0)
            equal(fallback.active, false)
            equal(view.count.text, "2 / 8  25%")
            equal(view.bar.segments.completed.width, 65)
            view.bar.scripts.OnEnter()
            equal(GameTooltip.text, "Cooking")
            equal(table.concat(GameTooltip.lines, "\n"):find("Completed: 2", 1, true) ~= nil, true)
            equal(ns.UI.frame.title.text, "The Barrens")
        end)
    end)

    test("Inside Questie shows tracked Cooking and Barrens progress while leaving untracked Orgrimmar out", function()
        withUI(function(ns, control)
            local tracker, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local cooking, barrens = makeSection(-304, "Cooking"), makeSection(17, "The Barrens")
            integration.sections = {cooking, barrens}
            ns.settings.sectionScope = "all"
            local org, cookingData = progress("available"), progress("available")
            org.zoneId, org.zoneName = 1637, "Orgrimmar"
            cookingData.zoneId, cookingData.zoneName = -304, "Cooking"
            cookingData.completed, cookingData.inProgress, cookingData.available, cookingData.total, cookingData.percent = 2, 1, 5, 8, 25
            ns.sectionProgress = {[1637] = org, [17] = progress("available"), [-304] = cookingData}
            for _ = 1, 3 do ns.UI:Render(org, ns.sectionProgress) end
            local frame, cookingView, barrensView = ns.UI.frame, ns.UI.sectionViews[cooking.line], ns.UI.sectionViews[barrens.line]
            equal(frame.shown, false)
            equal(frame.title.shown, false)
            equal(frame.count.shown, false)
            equal(frame.bar.shown, false)
            equal(frame:GetHeight(), 0)
            equal(top.active, false)
            equal(top.attachments, 0)
            equal(cookingView.frame.shown, true)
            equal(barrensView.frame.shown, true)
            equal(cookingView.count.text, "2 / 8  25%")
            ns.settings.showOverall = true
            ns.UI:Render(org, ns.sectionProgress, overallProgress())
            equal(frame.shown, true)
            equal(frame.overall.frame.shown, true)
            equal(frame.title.shown, false)
            equal(frame:GetHeight(), 23)
            equal(top.reserved, 23)
            ns.settings.showOverall = false
            ns.UI:ApplySettings()
            equal(frame.shown, false)
            equal(frame:GetHeight(), 0)
            equal(top.active, false)
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(frame:GetParent(), UIParent)
            equal(frame.title.shown, true)
            equal(frame.title.text, "Orgrimmar")
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.UI:ApplySettings()
            equal(frame:GetParent(), tracker)
            equal(frame.title.shown, true)
            equal(frame.title.text, "Orgrimmar")
            ns.settings.trackerPlacement = "embedded"
            ns.UI:ApplySettings()
            equal(frame.shown, false)
            equal(frame:GetHeight(), 0)
            equal(cookingView.frame.shown, true)
            equal(barrensView.frame.shown, true)
            local trackedOrg = makeSection(1637, "Orgrimmar")
            integration.sections = {cooking, barrens, trackedOrg}
            ns.UI:ApplySettings()
            equal(ns.UI.currentSectionMatched, true)
            equal(ns.UI.sectionViews[trackedOrg.line].frame.shown, true)
            equal(frame.shown, false)
            equal(top.active, false)
            equal(ns.settings.sectionScope, "all")
        end)
    end)

    test("an available tracker never fabricates a zone section when its extension is unavailable", function()
        withUI(function(ns, control)
            local tracker, top = embeddedFixture(ns, control)
            local org = progress("available")
            org.zoneId, org.zoneName = 1637, "Orgrimmar"
            ns.Adapter.GetTrackerIntegration = function() return nil end
            ns.UI:Render(org)
            equal(ns.UI.frame.shown, false)
            equal(ns.UI.frame.title.shown, false)
            equal(ns.UI.frame:GetHeight(), 0)
            equal(top.active, false)
            ns.settings.showOverall = true
            top.reject = true
            ns.UI:Render(org, nil, overallProgress())
            equal(ns.UI.frame.shown, true)
            equal(ns.UI.frame.overall.frame.shown, true)
            equal(ns.UI.frame.title.shown, false)
            equal(ns.UI.frame:GetParent(), tracker)
            ns.settings.showOverall = false
            ns.Adapter.GetTrackerAnchor = function() return nil end
            ns.UI:ApplySettings()
            equal(ns.UI.frame.shown, false)
            equal(ns.settings.attachToTracker, true)
            equal(ns.settings.trackerPlacement, "embedded")
        end)
    end)

    test("native section counts use a reserved row beneath long headings even when collapsed", function()
        withUI(function(ns, control)
            local _, _, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "A very long native zone heading", 100)
            integration.sections = {current}
            ns.UI:Render(progress())
            local view = ns.UI.sectionViews[current.line]
            equal(view.count.shown, true)
            equal(-view.count.point[5] >= current.line.label:GetHeight(), true)
            equal(view.bar.shown, true)
            equal(ns.UI.frame.shown, false)
            view.bar.scripts.OnEnter()
            equal(table.concat(GameTooltip.lines, "\n"):find("Completed: 15", 1, true) ~= nil, true)
            current.collapsed = true
            ns.UI:Render(progress())
            equal(integration.draws[1].extra > 0, true)
            equal(view.frame.shown, true)
            equal(view.bar.shown, false)
            equal(ns.UI.frame.shown, false)
        end)
    end)

    test("leaving native section placement restores the standalone header and saved collapse preference", function()
        withUI(function(ns, control)
            local _, _, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            integration.sections = {current}
            ns.settings.collapsed = true
            ns.UI:Render(progress())
            local view = ns.UI.sectionViews[current.line]
            equal(view.bar.shown, true)
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(integration.clears, 1)
            equal(view.frame.shown, false)
            equal(ns.UI.frame:GetParent(), UIParent)
            equal(ns.UI.frame.header.shown, true)
            equal(ns.UI.frame.settingsButton.shown, true)
            equal(ns.UI.frame.bar.shown, false)
            equal(ns.settings.collapsed, true)
        end)
    end)

    test("native section combat data updates retain widget scale and postpone section layout", function()
        withUI(function(ns, control)
            local _, _, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            integration.sections = {current}
            ns.UI:Render(progress("available"))
            local view = ns.UI.sectionViews[current.line]
            local calls = integration.refreshes
            control.combat(true)
            ns.settings.scale = 1.5
            local data = progress("available")
            data.completed, data.percent = 20, 40
            ns.UI:Render(data, {[17] = data})
            equal(view.count.text, "20 / 50  40%")
            equal(view.frame:GetScale(), 1)
            equal(integration.refreshes, calls)
            control.combat(false)
            ns.UI:ApplySettings()
            equal(view.frame:GetScale(), 1.5)
            equal(view.bar:GetWidth() * view.frame:GetScale(), current.line:GetWidth())
            equal(integration.draws[1].extra, 11)
        end)
    end)

    test("overall progress is optional and can share embedded space with native current-zone bars", function()
        withUI(function(ns, control)
            local _, fallback, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            integration.sections = {current}
            ns.UI:Render(progress("available"), nil, overallProgress())
            equal(ns.UI.frame.overall.frame.shown, false)
            equal(ns.UI.frame.shown, false)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            local frame, view = ns.UI.frame, ns.UI.sectionViews[current.line]
            equal(frame.shown, true)
            equal(frame.header.shown, false)
            equal(frame.settingsButton.shown, false)
            equal(frame.title.shown, false)
            equal(frame.overall.frame.shown, true)
            equal(frame.overall.title.text, "Overall progress")
            equal(frame.overall.count.text, "180 / 300")
            equal(frame.overall.percent.text, "60%")
            equal(frame.overall.bar.segments.missingRequirements.width, 52)
            equal(frame.overall.bar.segments.missingRequirements.shown, true)
            equal(view.count.text, "15 / 50  30%")
            equal(view.frame.shown, true)
            equal(frame:GetHeight(), 23)
            equal(fallback.reserved, 23)
            fallback.expanded = false
            ns.UI:Render(progress("available"))
            equal(frame.overall.frame:IsVisible(), false)
            fallback.expanded = true
            ns.UI:Render(progress("available"))
            equal(frame.overall.frame:IsVisible(), true)
            frame.overall.frame.scripts.OnEnter(frame.overall.frame)
            equal(GameTooltip.text, "Overall progress")
            local tooltip = table.concat(GameTooltip.lines, "\n")
            equal(tooltip:find("all Questie categories", 1, true) ~= nil, true)
            equal(tooltip:find("Each quest counted once", 1, true) ~= nil, true)
            equal(tooltip:find("Includes quests with missing requirements", 1, true) ~= nil, true)
            equal(tooltip:find("Completed: 180", 1, true) ~= nil, true)
            ns.settings.showOverall = false
            ns.UI:ApplySettings()
            equal(frame.overall.frame.shown, false)
            equal(frame.shown, false)
            equal(fallback.active, false)
            equal(view.frame.shown, true)
        end)
    end)

    test("overall is the only top summary when the current zone has no tracked heading", function()
        withUI(function(ns, control)
            local _, fallback = embeddedFixture(ns, control)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            local frame = ns.UI.frame
            equal(frame.overall.frame.point[5], 0)
            equal(frame.overall.frame:GetHeight(), 23)
            equal(frame:GetHeight(), 23)
            equal(fallback.reserved, 23)
            equal(frame.title.shown, false)
            equal(frame.count.shown, false)
            equal(frame.bar.shown, false)
            equal(frame.overall.frame.shown, true)
            equal(frame.header.shown, false)
            equal(frame.overall.count.point[2], frame.overall.percent)
            equal(frame.overall.title:GetWidth() + frame.overall.count:GetWidth()
                + frame.overall.percent:GetWidth() + 16, frame.overall.layout.innerWidth)
            frame.overall.frame.scripts.OnClick()
            equal(ns.opens, 1)
            control.style.width = 80
            ns.UI:Render(progress("available"), nil, overallProgress())
            equal(frame.overall.title:GetWidth(), frame.overall.layout.innerWidth)
            equal(frame.overall.count.shown, true)
            equal(frame.overall.percent.shown, true)
            equal(frame.overall.layout.stacked, true)
            equal(-frame.overall.bar.point[3] >= -frame.overall.percent.point[3]
                + frame.overall.count:GetHeight(), true)
        end)
    end)

    test("embedded overall heading and bar match native section typography and physical bounds", function()
        withUI(function(ns, control)
            local tracker, fallback, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            current.line:SetPoint("TOPLEFT", tracker, "TOPLEFT", 10, 0)
            current.line.label:SetFont(control.style.zoneFont, control.style.zoneFontSize, control.style.zoneOutline)
            current.line.label:SetTextColor(unpack(control.style.zoneColor))
            integration.sections = {current}
            ns.settings.showOverall, ns.settings.scale = true, 1.5
            ns.UI:Render(progress("available"), nil, overallProgress())
            local frame, native = ns.UI.frame, ns.UI.sectionViews[current.line]
            local overall = frame.overall
            equal(overall.title.text, "Overall progress")
            equal(overall.title.font[1], current.line.label.font[1])
            equal(overall.title.font[2] * frame:GetScale(), current.line.label.font[2])
            equal(overall.title.font[3], current.line.label.font[3])
            equal(overall.title.color[1], current.line.label.color[1])
            equal(overall.count.font[2] * frame:GetScale(), native.count.font[2] * native.frame:GetScale())
            equal(overall.bar.point[2] * frame:GetScale(), current.line.point[4])
            equal(overall.bar:GetWidth() * frame:GetScale(), native.bar:GetWidth() * native.frame:GetScale())
            equal(overall.bar:GetHeight() * frame:GetScale(), native.bar:GetHeight() * native.frame:GetScale())
            equal(overall.bar.point[3] * frame:GetScale(), native.bar.point[5] * native.frame:GetScale())
            equal(math.abs(fallback.reserved + 4 - current.line.label:GetHeight() - 4
                - integration.draws[1].extra) < 0.000001, true)
            equal(overall.count.shown, true)
            control.style.width = 180
            current.line:SetWidth(136)
            ns.UI:Render(progress("available"), nil, overallProgress())
            equal(overall.count.shown, true)
            equal(overall.percent.shown, true)
            equal(overall.layout.stacked, true)
            equal(overall.title:GetWidth(), overall.layout.innerWidth)
            equal(overall.bar:GetWidth() * frame:GetScale(), native.bar:GetWidth() * native.frame:GetScale())
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(frame.header.shown, true)
            equal(frame.header.label.font[1], control.style.headerFont)
            equal(frame.header.label.color[2], control.style.headerColor[2])
            equal(overall.title.font[1], control.style.zoneFont)
            equal(overall.bar:GetHeight(), 4)
        end)
    end)

    test("overall Available basis excludes the red segment and explains the selected denominator", function()
        withUI(function(ns, control)
            embeddedFixture(ns, control)
            ns.settings.showOverall, ns.settings.progressMode = true, "available"
            local data = overallProgress()
            data.mode, data.total, data.percent = "available", 240, 75
            ns.UI:Render(progress("available"), nil, data)
            local overall = ns.UI.frame.overall
            equal(overall.count.text, "180 / 240")
            equal(overall.percent.text, "75%")
            equal(overall.bar.segments.completed.width, 195)
            equal(overall.bar.segments.missingRequirements.width, 0)
            equal(overall.bar.segments.missingRequirements.shown, false)
            overall.frame.scripts.OnEnter(overall.frame)
            local tooltip = table.concat(GameTooltip.lines, "\n")
            equal(tooltip:find("missing requirements excluded", 1, true) ~= nil, true)
            equal(tooltip:find("Includes quests with missing requirements", 1, true), nil)
            data.mode, data.total, data.percent = "total", 300, 60
            ns.UI:Render(progress("total"), nil, data)
            equal(overall.count.text, "180 / 300")
            equal(overall.bar.segments.missingRequirements.shown, true)
            equal(table.concat(GameTooltip.lines, "\n"):find("Includes quests with missing requirements", 1, true) ~= nil, true)
        end)
    end)

    test("layout data and hover repaints never notify native setting controls", function()
        withUI(function(ns)
            local notifications = 0
            ns.Config.RefreshControls = function() notifications = notifications + 1 end
            for _ = 1, 20 do
                ns.UI:ApplySettings()
                ns.UI:Render(progress("available"))
                ns.UI.frame.scripts.OnEnter(ns.UI.frame)
                ns.UI.frame.scripts.OnLeave(ns.UI.frame)
            end
            equal(notifications, 0)
            ns.Config.ToggleCollapsed()
            equal(notifications, 1)
            ns.UI:ApplySettings()
            equal(notifications, 1)
        end)
    end)

    test("overall loading incomplete and unavailable states never reuse zone percentages", function()
        withUI(function(ns, control)
            embeddedFixture(ns, control)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"))
            local overall = ns.UI.frame.overall
            equal(overall.count.text, "Calculating...")
            equal(overall.percent.text, "\226\128\148")
            equal(overall.bar.segments.completed.shown, false)
            overall.frame.scripts.OnEnter(overall.frame)
            local tooltip = table.concat(GameTooltip.lines, "\n")
            equal(tooltip:find("Completed: 15", 1, true), nil)
            equal(tooltip:find("Calculating all known quests", 1, true) ~= nil, true)
            ns.UI:Render(progress("available"), nil, {status = "calculating", completed = 40,
                total = 100, percent = 40, unknown = 0, message = "Checking known quests..."})
            equal(overall.count.text, "Calculating...")
            equal(overall.percent.text, "\226\128\148")
            equal(table.concat(GameTooltip.lines, "\n"):find("Completed: 40", 1, true), nil)
            ns.overallProgress = overallProgress()
            ns.UI:ApplySettings()
            equal(overall.count.text, "180 / 300")
            equal(overall.percent.text, "60%")
            local incomplete = overallProgress()
            incomplete.status, incomplete.unknown, incomplete.message = "incomplete", 2, "Two quest records are incomplete."
            ns.UI:Render(progress("available"), nil, incomplete)
            equal(overall.count.text, "180 / \226\128\148")
            equal(overall.percent.text, "\226\128\148")
            equal(overall.bar.segments.completed.shown, false)
            equal(table.concat(GameTooltip.lines, "\n"):find(incomplete.message, 1, true) ~= nil, true)
            ns.UI:Render(progress("available"), nil, {status = "unavailable", message = "Questie is unavailable."})
            equal(overall.count.text, "\226\128\148")
            equal(overall.percent.text, "\226\128\148")
            equal(overall.frame.shown, true)
        end)
    end)

    test("overall is available standalone and honors saved collapse and independent completion hiding", function()
        withUI(function(ns)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            local frame = ns.UI.frame
            equal(frame:GetParent(), UIParent)
            equal(frame:GetHeight(), 150)
            equal(frame.overall.frame.point[5], -38)
            equal(frame.title.point[5], -95)
            equal(frame.header.shown, true)
            frame.header.scripts.OnClick()
            equal(frame:GetHeight(), 40)
            equal(frame.overall.frame.shown, false)
            equal(frame.title.shown, false)
            frame.header.scripts.OnClick()
            equal(frame:GetHeight(), 150)
            ns.settings.hideComplete = true
            local completeCurrent = progress("available")
            completeCurrent.completed, completeCurrent.percent = completeCurrent.total, 100
            ns.UI:Render(completeCurrent, nil, overallProgress())
            equal(frame.shown, true)
            equal(frame.title.shown, false)
            equal(frame.overall.frame.shown, true)
            equal(frame:GetHeight(), 93)
            local completeOverall = overallProgress()
            completeOverall.completed, completeOverall.percent = completeOverall.total, 100
            ns.UI:Render(progress("available"), nil, completeOverall)
            equal(frame.shown, true)
            equal(frame.title.shown, true)
            equal(frame.overall.frame.shown, false)
            equal(frame:GetHeight(), 93)
            ns.UI:Render(completeCurrent, nil, completeOverall)
            equal(frame.shown, false)
            completeOverall.status, completeOverall.unknown = "incomplete", 1
            ns.UI:Render(completeCurrent, nil, completeOverall)
            equal(frame.shown, true)
            equal(frame.overall.frame.shown, true)
            equal(frame.overall.percent.text, "\226\128\148")
        end)
    end)

    test("overall summary changes defer native geometry during combat", function()
        withUI(function(ns, control)
            local _, fallback, integration, makeSection = nativeSectionsFixture(ns, control)
            integration.sections = {makeSection(17, "The Barrens")}
            ns.UI:Render(progress("available"))
            local frame, calls = ns.UI.frame, fallback.attachments
            control.combat(true)
            ns.settings.showOverall = true
            ns.UI:Render(progress("available"), nil, overallProgress())
            equal(frame.overall.frame.shown, false)
            equal(fallback.attachments, calls)
            control.combat(false)
            ns.UI:ApplySettings()
            equal(frame.overall.frame.shown, true)
            equal(fallback.active, true)
            local reserved, width, height = fallback.reserved, frame:GetWidth(), frame:GetHeight()
            calls = fallback.attachments
            control.combat(true)
            ns.settings.scale = 1.5
            local updated = overallProgress()
            updated.completed, updated.percent = 210, 70
            ns.UI:Render(progress("available"), nil, updated)
            equal(frame.overall.count.text, "210 / 300")
            equal(frame.overall.percent.text, "70%")
            equal(frame:GetScale(), 1)
            equal(frame:GetWidth(), width)
            equal(frame:GetHeight(), height)
            equal(fallback.reserved, reserved)
            equal(fallback.attachments, calls)
            ns.settings.showOverall = false
            ns.UI:ApplySettings()
            equal(frame.overall.frame.shown, false)
            equal(fallback.active, true)
            control.combat(false)
            ns.UI:ApplySettings()
            equal(fallback.active, false)
        end)
    end)

    test("real native section extension restores rows without inventing a current-zone summary", function()
        withUI(function(ns, control)
            local tracker, fallback, _, makeSection = nativeSectionsFixture(ns, control)
            local current, cooking = makeSection(17, "The Barrens"), makeSection(-304, "Cooking")
            local questFrame = control.object(tracker)
            questFrame.ScrollChildFrame = control.object(questFrame)
            current.line:SetParent(questFrame.ScrollChildFrame)
            cooking.line:SetParent(questFrame.ScrollChildFrame)
            local currentQuest, cookingQuest = control.object(questFrame.ScrollChildFrame), control.object(questFrame.ScrollChildFrame)
            currentQuest.mode, cookingQuest.mode = "quest", "quest"
            currentQuest.label, cookingQuest.label = control.object(currentQuest), control.object(cookingQuest)
            currentQuest:SetHeight(50)
            cookingQuest:SetHeight(50)
            local rows = {cooking.line, cookingQuest, current.line, currentQuest}
            local entries = {cooking, current}
            local context = {baseFrame = tracker, questFrame = questFrame, base = {},
                profile = {TrackerHeight = 1000, trackerHeightRatio = 0.5},
                char = {isTrackerExpanded = true, collapsedZones = {}}, section = {}, tracker = {}, pool = {}}
            context.pool.GetFirstLine = function() return rows[1] end
            context.pool.GetCurrentLine = function() return rows[#rows] end
            context.pool.ResetLinesForChange = function()
                current.line.mode, cooking.line.mode = nil, nil
                current.line:SetHeight(18)
                cooking.line:SetHeight(18)
            end
            context.section.Draw = function() end
            context.tracker.UpdateFormatting = function() end
            context.tracker.UpdateHeight = function()
                local height = 0
                for _, row in ipairs(rows) do height = height + row:GetHeight() end
                tracker:SetHeight(height + 40)
                questFrame:SetHeight(height)
                questFrame.ScrollChildFrame:SetHeight(height)
            end
            context.tracker.UpdateHeight()
            hooksecurefunc = function(owner, name, callback)
                local original = owner[name]
                owner[name] = function(...) original(...); callback(...) end
            end
            ns.Adapter.GetTrackerSectionContext = function() return context end
            ns.Adapter.GetTrackerSections = function() return entries end
            assert(loadfile("SectionIntegration.lua"))("QuestieZoneCompletion", ns)
            local data = progress("available")
            local cookingData = progress("available")
            cookingData.zoneId, cookingData.zoneName = -304, "Cooking"
            cookingData.completed, cookingData.inProgress, cookingData.available, cookingData.total, cookingData.percent = 2, 1, 5, 8, 25
            ns.sectionProgress = {[17] = data, [-304] = cookingData}
            ns.UI:Render(data, ns.sectionProgress)
            local currentView = ns.UI.sectionViews[current.line]
            equal(current.line:GetHeight(), 27)
            equal(cooking.line:GetHeight(), 18)
            equal(currentView.frame.shown, true)
            equal(ns.UI.sectionViews[cooking.line], nil)
            equal(ns.UI.frame.shown, false)
            equal(questFrame.ScrollChildFrame:GetHeight(), 145)
            ns.settings.visible = false
            ns.UI:ApplySettings()
            equal(current.line:GetHeight(), 18)
            equal(currentView.frame.shown, false)
            equal(questFrame.ScrollChildFrame:GetHeight(), 136)
            ns.settings.visible = true
            ns.UI:ApplySettings()
            equal(current.line:GetHeight(), 27)
            equal(currentView.frame.shown, true)
            ns.settings.sectionScope = "all"
            ns.UI:ApplySettings()
            local cookingView = ns.UI.sectionViews[cooking.line]
            equal(cooking.line:GetHeight(), 27)
            equal(cookingView.count.text, "2 / 8  25%")
            equal(questFrame.ScrollChildFrame:GetHeight(), 154)
            ns.settings.showOverall = true
            ns.UI:Render(data, ns.sectionProgress, overallProgress())
            equal(ns.UI.frame.overall.frame.shown, true)
            equal(ns.UI.frame.title.shown, false)
            equal(ns.UI.frame:GetHeight(), 23)
            equal(currentView.frame.shown, true)
            equal(cookingView.frame.shown, true)
            context.pool.ResetLinesForChange()
            equal(currentView.frame.shown, false)
            equal(cookingView.frame.shown, false)
            cooking.line.mode = "zone"
            rows, entries = {cooking.line, cookingQuest}, {cooking}
            context.section.Draw()
            ns.UI:Render(data, ns.sectionProgress)
            equal(cooking.line:GetHeight(), 27)
            equal(cookingView.frame.shown, true)
            equal(currentView.frame.shown, false)
            equal(ns.UI.frame.shown, true)
            equal(ns.UI.frame.header.shown, false)
            equal(ns.UI.frame.overall.frame.shown, true)
            equal(ns.UI.frame.title.shown, false)
            equal(ns.UI.frame:GetHeight(), 23)
            equal(fallback.active, true)
            context.char.collapsedZones.Cooking = true
            ns.UI:Render(data, ns.sectionProgress)
            equal(cooking.line:GetHeight(), 18)
            equal(cookingView.frame.shown, true)
            equal(cookingView.bar.shown, false)
            equal(ns.UI.frame.shown, true)
            ns.settings.showOverall = false
            ns.UI:ApplySettings()
            equal(ns.UI.frame.shown, false)
            equal(ns.UI.frame:GetHeight(), 0)
            equal(fallback.active, false)
            equal(cookingView.frame.shown, true)
        end)
    end)

    test("real runtime extension reserves only overall space when the zone is not tracked", function()
        withUI(function(ns, control)
            ns.settings.attachToTracker = true
            local tracker = control.object(UIParent)
            tracker:SetSize(control.style.width, 260)
            local header, quests = control.object(tracker), control.object(tracker)
            header:SetHeight(20)
            quests:SetHeight(220)
            quests.ScrollChildFrame = control.object(quests)
            quests.ScrollChildFrame:SetHeight(500)
            local context = {baseFrame = tracker, headerFrame = header, questFrame = quests,
                base = {}, profile = {trackerHeaderEnabled = true, TrackerHeight = 1000},
                char = {isTrackerExpanded = true}, tracker = {}, quest = {}, header = {},
                hasQuests = function() return true end}
            context.quest.PositionTrackedQuestsFrame = function()
                quests:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
            end
            context.tracker.UpdateHeight = function()
                tracker:SetHeight(context.char.isTrackerExpanded and 260 or 17)
                quests:SetHeight(context.char.isTrackerExpanded and 220 or 17)
            end
            context.tracker.UpdateWidth = function() end
            context.tracker.UpdateFormatting = function() end
            context.header.Update = function() end
            context.quest.PositionTrackedQuestsFrame()
            hooksecurefunc = function(owner, name, callback)
                local original = owner[name]
                owner[name] = function(...) original(...); callback(...) end
            end
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.Adapter.GetTrackerIntegration = function() return context end
            assert(loadfile("TrackerIntegration.lua"))("QuestieZoneCompletion", ns)
            -- A previous layout may still own its old zone+overall reservation.
            equal(ns.TrackerIntegration:Attach(ns.UI.frame, 50), true)
            equal(tracker:GetHeight(), 314)
            ns.UI:Render(progress())
            local frame = ns.UI.frame
            equal(ns.UI.embedded, true)
            equal(frame.shown, false)
            equal(frame:GetHeight(), 0)
            equal(tracker:GetHeight(), 260)
            equal(quests.point[5], 0)
            equal(quests.ScrollChildFrame:GetHeight(), 500)
            ns.settings.showOverall = true
            ns.UI:Render(progress(), nil, overallProgress())
            equal(frame:GetParent(), tracker)
            equal(frame.point[2], header)
            equal(frame:GetHeight(), 23)
            equal(tracker:GetHeight(), 287)
            equal(quests:GetHeight(), 220)
            equal(quests.point[5], -27)
            equal(quests.ScrollChildFrame:GetHeight(), 500)
            for _ = 1, 4 do ns.UI:Render(progress()) end
            equal(tracker:GetHeight(), 287)
            tracker:Hide()
            equal(frame:IsVisible(), false)
            tracker:Show()
            ns.settings.showOverall = false
            ns.UI:ApplySettings()
            equal(tracker:GetHeight(), 260)
            equal(quests.point[5], 0)
            equal(frame.shown, false)
            equal(frame:GetHeight(), 0)
            frame.header.scripts.OnClick()
            equal(tracker:GetHeight(), 260)
            equal(quests.point[5], 0)
            equal(frame.header.shown, false)
            equal(frame.settingsButton.shown, false)
            ns.settings.showOverall = true
            ns.UI:Render(progress(), nil, overallProgress())
            context.char.isTrackerExpanded = false
            context.tracker:UpdateHeight()
            ns.UI:Render(progress())
            equal(frame.shown, false)
            equal(tracker:GetHeight(), 17)
            equal(ns.settings.collapsed, false)
            context.char.isTrackerExpanded = true
            context.tracker:UpdateHeight()
            ns.UI:Render(progress())
            equal(frame.shown, true)
            equal(tracker:GetHeight(), 287)
            ns.settings.visible = false
            ns.UI:ApplySettings()
            equal(frame.shown, false)
            equal(tracker:GetHeight(), 260)
            equal(quests:GetHeight(), 220)
            equal(quests.point[5], 0)
        end)
    end)

    test("embedded UI fits scaled tracker width and shares its native backdrop", function()
        withUI(function(ns, control)
            local tracker, integration = embeddedFixture(ns, control)
            ns.settings.scale = 1.5
            ns.settings.showOverall = true
            control.style.backdropEnabled, control.style.borderEnabled = true, true
            ns.UI:Render(progress(), nil, overallProgress())
            local frame = ns.UI.frame
            equal(ns.UI.embedded, true)
            equal(ns.UI.attached, true)
            equal(frame:GetParent(), tracker)
            equal(frame.clamped, false)
            equal(frame:GetWidth() * frame:GetScale(), tracker:GetWidth())
            equal(integration.reserved, frame:GetHeight() * 1.5)
            equal(frame.backdrop, nil)
            equal(frame.overall.bar:GetWidth() + frame.overall.bar.point[2] <= frame:GetWidth(), true)
            local fullHeight = integration.reserved
            frame.header.scripts.OnClick()
            equal(ns.settings.collapsed, false)
            equal(integration.reserved, fullHeight)
            equal(frame.header.shown, false)
            equal(frame.settingsButton.shown, false)
            ns.settings.collapsed = true
            ns.UI:ApplySettings()
            equal(frame.overall.frame.shown, true)
            equal(frame.bar.shown, false)
            equal(integration.reserved, fullHeight)
            integration.expanded = false
            ns.UI:Render(progress())
            equal(frame.shown, false)
            equal(integration.active, true)
            integration.expanded = true
            ns.UI:Render(progress())
            equal(frame.shown, true)
            equal(ns.settings.collapsed, true)
        end)
    end)

    test("embedding rejection uses above placement and hiding releases reserved space", function()
        withUI(function(ns, control)
            local tracker, integration = embeddedFixture(ns, control)
            ns.settings.showOverall = true
            integration.reject = true
            ns.UI:Render(progress(), nil, overallProgress())
            equal(ns.UI.embedded, false)
            equal(ns.UI.attached, true)
            equal(ns.UI.frame.clamped, true)
            equal(ns.UI.frame.point[3], "TOPLEFT")
            equal(ns.UI.frame.title.shown, false)
            equal(ns.settings.trackerPlacement, "embedded")
            integration.reject = false
            ns.UI:Render(progress())
            equal(ns.UI.embedded, true)
            ns.settings.visible = false
            ns.UI:ApplySettings()
            equal(integration.active, false)
            equal(integration.detachments, 1)
            equal(ns.UI.frame.shown, false)
            ns.settings.visible = true
            ns.UI:ApplySettings()
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(integration.active, false)
            equal(ns.UI.attached, false)
            equal(ns.UI.frame:GetParent(), UIParent)
            ns.settings.attachToTracker = true
            ns.settings.trackerPlacement = "above"
            ns.UI:ApplySettings()
            equal(ns.UI.embedded, false)
            equal(ns.UI.frame:GetParent(), tracker)
            equal(ns.UI.frame.title.shown, true)
        end)
    end)

    test("overall hide-complete releases embedded space and incomplete data restores it", function()
        withUI(function(ns, control)
            local _, integration = embeddedFixture(ns, control)
            ns.settings.hideComplete, ns.settings.showOverall = true, true
            ns.UI:Render(progress("available"), nil, overallProgress())
            local data = overallProgress()
            data.completed, data.inProgress, data.available, data.missingRequirements, data.percent = 300, 0, 0, 0, 100
            ns.UI:Render(progress("available"), nil, data)
            equal(integration.active, false)
            equal(ns.UI.frame.shown, false)
            data.status, data.unknown = "incomplete", 1
            ns.UI:Render(progress("available"), nil, data)
            equal(integration.active, true)
            equal(ns.UI.frame.shown, true)
        end)
    end)

    test("embedded combat refresh updates progress while postponing scale and placement changes", function()
        withUI(function(ns, control)
            local _, integration = embeddedFixture(ns, control)
            ns.settings.showOverall = true
            ns.UI:Render(progress(), nil, overallProgress())
            local frame, calls = ns.UI.frame, integration.attachments
            local width, height = frame:GetWidth(), frame:GetHeight()
            control.combat(true)
            ns.settings.scale, ns.settings.attachToTracker = 1.5, false
            ns.UI:ApplySettings()
            local data = overallProgress()
            data.completed, data.percent = 210, 70
            ns.UI:Render(progress("available"), nil, data)
            equal(frame.overall.count.text, "210 / 300")
            equal(frame:GetScale(), 1)
            equal(frame:GetWidth(), width)
            equal(frame:GetHeight(), height)
            equal(integration.attachments, calls)
            equal(integration.active, true)
            control.combat(false)
            ns.UI:ApplySettings()
            equal(integration.active, false)
            equal(frame:GetScale(), 1.5)
            equal(frame:GetParent(), UIParent)
        end)
    end)

    test("DaylightUI ownership hides the old Questie views and hands current data to its renderer", function()
        withUI(function(ns, control)
            local _, top, sections, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            sections.sections = {current}
            ns.settings.showOverall = true
            local data = progress()
            ns.UI:Render(data, {[17] = data}, overallProgress())
            local view = ns.UI.sectionViews[current.line]
            view.bar.scripts.OnEnter()
            local selected, renders = true, 0
            ns.DaylightIntegration = {Render = function(_, received, groups, overall)
                renders = renders + 1
                equal(received, data)
                equal(groups[17], data)
                equal(overall.completed, 180)
                return selected and ns.settings.attachToTracker
            end}
            ns.UI:ApplySettings()
            equal(renders, 1)
            equal(ns.UI.frame:IsVisible(), false)
            equal(view.frame:IsVisible(), false)
            equal(GameTooltip.shown, false)
            equal(top.active, false)
            equal(ns.UI.attached, false)
            selected = false
            ns.UI:ApplySettings()
            equal(ns.UI.frame:IsVisible(), true)
            equal(view.frame:IsVisible(), true)
            equal(top.active, true)
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(ns.UI.frame:GetParent(), UIParent)
            equal(ns.UI.frame:IsVisible(), true)
        end)
    end)

    test("a selected loading DaylightUI tracker never exposes the old standalone fallback", function()
        withUI(function(ns)
            ns.settings.attachToTracker, ns.settings.showOverall = true, true
            ns.DaylightIntegration = {Render = function() return true end}
            ns.Adapter.GetTrackerAnchor = function() error("Selected provider must own tracker discovery") end
            ns.UI:Render({status = "waiting"}, {}, {status = "calculating"})
            equal(ns.UI.frame:IsVisible(), false)
            ns.UI:Render(progress(), {}, overallProgress())
            equal(ns.UI.frame:IsVisible(), false)
        end)
    end)

    test("attached displays wait for the tracker without using or changing standalone position", function()
        withUI(function(ns)
            ns.Adapter.GetTrackerAnchor = function() return nil end
            ns.settings.attachToTracker = true
            ns.settings.x, ns.settings.y = 10000, -10000
            for _, placement in ipairs({"embedded", "above"}) do
                ns.settings.trackerPlacement = placement
                for _, showOverall in ipairs({false, true}) do
                    ns.settings.showOverall = showOverall
                    ns.UI:Render({status = "waiting", message = "Waiting for Questie"}, {},
                        {status = "calculating"})
                    equal(ns.UI.frame:IsVisible(), false)
                    ns.UI:Render(progress(), {}, overallProgress())
                    equal(ns.UI.frame:IsVisible(), false)
                    equal(ns.settings.x, 10000)
                    equal(ns.settings.y, -10000)
                    equal(ns.settings.attachToTracker, true)
                    equal(ns.settings.trackerPlacement, placement)
                end
            end
            equal(ns.UI.frame.scripts.OnUpdate, nil)
        end)
    end)

    test("attached startup stays hidden until a ready tracker and inherits its visibility", function()
        for _, placement in ipairs({"embedded", "above"}) do
            for _, showOverall in ipairs({false, true}) do
                withUI(function(ns, control)
                    equal(ns.UI.frame:IsVisible(), false)
                    local tracker, top, sections, makeSection = nativeSectionsFixture(ns, control)
                    local current = makeSection(17, "The Barrens")
                    sections.sections = {current}
                    local available = false
                    ns.Adapter.GetTrackerAnchor = function() return available and tracker or nil end
                    ns.UI:Render({status = "waiting"}, {}, {status = "calculating"})
                    ns.UI:Render(progress(), {[17] = progress()}, overallProgress())
                    equal(ns.UI.frame:IsVisible(), false)
                    equal(sections.refreshes, 0)
                    equal(top.attachments, 0)
                    available = true
                    tracker:Hide()
                    ns.UI:ApplySettings()
                    if placement == "above" or showOverall then equal(ns.UI.frame:GetParent(), tracker) end
                    equal(ns.UI.frame:IsVisible(), false)
                    equal(tracker.shown, false)
                    tracker:Show()
                    if placement == "embedded" then
                        equal(ns.UI.sectionViews[current.line].frame:IsVisible(), true)
                        equal(ns.UI.frame.title.shown, false)
                        equal(ns.UI.frame:IsVisible(), showOverall)
                    else
                        equal(ns.UI.frame:IsVisible(), true)
                        equal(ns.UI.frame.title.text, "The Barrens")
                    end
                    equal(ns.UI.frame.overall.frame.shown, showOverall)
                    equal(ns.settings.attachToTracker, true)
                    equal(ns.settings.trackerPlacement, placement)
                end, {attachToTracker = true, trackerPlacement = placement, showOverall = showOverall})
            end
        end
    end)

    test("tracker loss hides existing progress and tooltip without native combat layout writes", function()
        withUI(function(ns, control)
            local tracker, top, sections, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            sections.sections = {current}
            ns.settings.showOverall = true
            ns.UI:Render(progress(), {[17] = progress()}, overallProgress())
            local view = ns.UI.sectionViews[current.line]
            view.bar.scripts.OnEnter()
            local attachments, refreshes = top.attachments, sections.refreshes
            ns.Adapter.GetTrackerAnchor = function() return nil end
            control.combat(true)
            local updated = overallProgress()
            updated.completed, updated.percent = 210, 70
            ns.UI:Render(progress(), {[17] = progress()}, updated)
            equal(ns.UI.frame:IsVisible(), false)
            equal(view.frame:IsVisible(), false)
            equal(GameTooltip.shown, false)
            equal(top.attachments, attachments)
            equal(sections.refreshes, refreshes)
            control.combat(false)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.UI:ApplySettings()
            equal(ns.UI.frame:IsVisible(), true)
            equal(view.frame:IsVisible(), true)
            equal(ns.UI.frame.overall.count.text, "210 / 300")
        end)
    end)

    test("same-size sync toggles preserve the inline overall row and reservation", function()
        for _, placement in ipairs({"embedded", "above"}) do
            for _, scale in ipairs({0.6, 1, 1.8}) do
                withUI(function(ns, control)
                    control.style.width = 284
                    control.style.headerFontSize, control.style.zoneFontSize, control.style.fontSize = 12, 12, 12
                    local _, top = embeddedFixture(ns, control)
                    ns.settings.trackerPlacement, ns.settings.showOverall = placement, true
                    ns.settings.scale, ns.settings.textSize = scale, 12
                    local overallData = overallProgress()
                    overallData.completed, overallData.total, overallData.percent = 255, 581, 43
                    ns.UI:Render(progress(), nil, overallData)
                    local frame, overall = ns.UI.frame, ns.UI.frame.overall
                    local height, overallHeight, reserved = frame:GetHeight(), overall.frame:GetHeight(), top.reserved
                    local barY, percentY = overall.bar.point[3], overall.percent.point[3]
                    equal(overall.layout.stacked, false)
                    equal(overall.percent.point[3], 0)
                    for _, sync in ipairs({false, true, false, true}) do
                        ns.settings.syncTextSize = sync
                        ns.UI:ApplySettings()
                        equal(overall.layout.stacked, false, "the sync source must not select another row")
                        equal(overall.count.text, "255 / 581")
                        equal(overall.percent.text, "43%")
                        equal(overall.count.shown, true)
                        equal(overall.percent.shown, true)
                        equal(overall.percent.point[3], percentY)
                        equal(overall.count.point[2], overall.percent)
                        equal(overall.count.point[5], 0)
                        equal(math.abs(overall.bar.point[3] - barY) < 0.000001, true)
                        equal(math.abs(frame:GetHeight() - height) < 0.000001, true)
                        equal(math.abs(overall.frame:GetHeight() - overallHeight) < 0.000001, true)
                        if reserved then equal(math.abs(top.reserved - reserved) < 0.000001, true) end
                    end
                end)
            end
        end
    end)

    test("manual overall rows follow available width and return inline after widening", function()
        for _, placement in ipairs({"embedded", "above"}) do
            for _, scale in ipairs({0.6, 1, 1.8}) do
                withUI(function(ns, control)
                    control.style.width = 500
                    local tracker = embeddedFixture(ns, control)
                    ns.settings.trackerPlacement, ns.settings.showOverall = placement, true
                    ns.settings.syncTextSize, ns.settings.textSize, ns.settings.scale = false, 24, scale
                    ns.UI:Render(progress(), nil, overallProgress())
                    local overall = ns.UI.frame.overall
                    equal(overall.layout.stacked, false, "a wide tracker has room for 24-point values")
                    local inlineHeight = overall.frame:GetHeight()
                    for _, width in ipairs({284, 500, 284, 500}) do
                        control.style.width = width
                        tracker:SetWidth(width)
                        ns.UI:ApplySettings()
                        local stacked = width == 284
                        equal(overall.layout.stacked, stacked)
                        equal(overall.count.shown, true)
                        equal(overall.percent.shown, true)
                        equal(overall.percent.point[3] < 0, stacked)
                        equal(overall.frame:GetHeight() > inlineHeight + 0.001, stacked)
                        if stacked then
                            equal(-overall.percent.point[3] >= overall.title:GetHeight(), true)
                            equal(-overall.bar.point[3] >= -overall.percent.point[3] + overall.count:GetHeight(), true)
                        else
                            equal(math.abs(overall.frame:GetHeight() - inlineHeight) < 0.000001, true)
                        end
                    end
                end)
            end
        end
    end)

    test("overall row fit uses the latest totals and percentage without a font change", function()
        for _, placement in ipairs({"embedded", "above"}) do
            withUI(function(ns, control)
                control.style.width = 284
                embeddedFixture(ns, control)
                ns.settings.trackerPlacement, ns.settings.showOverall = placement, true
                ns.settings.syncTextSize, ns.settings.textSize = false, 12
                local small, large = overallProgress(), overallProgress()
                small.completed, small.total, small.percent = 255, 581, 43
                large.completed, large.total, large.percent = 12345, 23456, 52
                ns.UI:Render(progress(), nil, small)
                local overall = ns.UI.frame.overall
                local inlineHeight = overall.frame:GetHeight()
                equal(overall.layout.stacked, false)
                for _, value in ipairs({large, small, large, small}) do
                    ns.UI:Render(progress(), nil, value)
                    equal(overall.layout.stacked, value == large)
                    equal(overall.count.text, value == large and "12345 / 23456" or "255 / 581")
                    equal(overall.percent.text, value == large and "52%" or "43%")
                    equal(overall.count.font[2], 12)
                    equal(overall.percent.point[3] < 0, value == large)
                    equal(overall.frame:GetHeight() > inlineHeight, value == large)
                end
            end)
        end
    end)

    test("overall row fit uses measured font widths rather than the selected point size", function()
        for _, placement in ipairs({"embedded", "above"}) do
            withUI(function(ns, control)
                control.style.width = 284
                embeddedFixture(ns, control)
                ns.settings.trackerPlacement, ns.settings.showOverall = placement, true
                ns.settings.syncTextSize, ns.settings.textSize = false, 32
                local overall = ns.UI.frame.overall
                local widths = {title = 90, count = 60, percent = 20}
                function overall.title:GetUnboundedStringWidth() return widths.title end
                function overall.count:GetUnboundedStringWidth() return widths.count end
                function overall.percent:GetUnboundedStringWidth() return widths.percent end
                ns.UI:Render(progress(), nil, overallProgress())
                equal(overall.layout.stacked, false, "a narrow custom font can fit even at 32 points")
                local inlineHeight = overall.frame:GetHeight()
                widths.title = 180
                ns.UI:ApplySettings()
                equal(overall.layout.stacked, true, "a wider font needs another row at the same point size")
                equal(overall.count.font[2], 32)
                equal(overall.frame:GetHeight() > inlineHeight, true)
                widths.title = 90
                ns.UI:ApplySettings()
                equal(overall.layout.stacked, false)
                equal(overall.frame:GetHeight(), inlineHeight)
            end)
        end
    end)

    test("overall fit changes wait until combat or tracker resize settling ends", function()
        for _, pause in ipairs({"combat", "resize"}) do
            withUI(function(ns, control)
                control.style.width = 500
                local tracker, top = embeddedFixture(ns, control)
                ns.settings.showOverall, ns.settings.syncTextSize, ns.settings.textSize = true, false, 24
                local active, settling = false, false
                ns.Adapter.IsTrackerInteracting = function() return active end
                function top:IsInteracting() return settling end
                ns.UI:Render(progress(), nil, overallProgress())
                local frame, overall = ns.UI.frame, ns.UI.frame.overall
                local oldHeight, oldReserved, oldWidth = frame:GetHeight(), top.reserved, frame:GetWidth()
                local oldBarY = overall.bar.point[3]
                equal(overall.layout.stacked, false)
                if pause == "combat" then control.combat(true) else active = true end
                control.style.width = 284
                tracker:SetWidth(284)
                local updated = overallProgress()
                updated.completed, updated.percent = 210, 70
                ns.UI:Render(progress(), nil, updated)
                equal(overall.count.text, "210 / 300")
                equal(overall.layout.stacked, false)
                equal(overall.bar.point[3], oldBarY)
                equal(frame:GetWidth(), oldWidth)
                equal(frame:GetHeight(), oldHeight)
                equal(top.reserved, oldReserved)
                if pause == "combat" then
                    control.combat(false)
                else
                    active, settling = false, true
                    ns.UI:ApplySettings()
                    equal(overall.layout.stacked, false)
                    equal(frame:GetHeight(), oldHeight)
                    equal(top.reserved, oldReserved)
                    settling = false
                end
                ns.UI:ApplySettings()
                equal(overall.layout.stacked, true)
                equal(overall.percent.point[3] < 0, true)
                equal(top.reserved > oldReserved, true)
                control.style.width = 500
                tracker:SetWidth(500)
                ns.UI:ApplySettings()
                equal(overall.layout.stacked, false)
                equal(math.abs(top.reserved - oldReserved) < 0.000001, true)
            end)
        end
    end)

    test("separate summary keeps its count row when equal-size sync is toggled", function()
        withUI(function(ns, control)
            control.style.headerFontSize, control.style.zoneFontSize, control.style.fontSize = 12, 12, 12
            ns.settings.showOverall, ns.settings.textSize = true, 12
            ns.UI:Render(progress(), nil, overallProgress())
            local frame, overall = ns.UI.frame, ns.UI.frame.overall
            local height, overallHeight, countY, barY = frame:GetHeight(), overall.frame:GetHeight(),
                overall.count.point[5], overall.bar.point[5]
            equal(countY < 0, true, "the separate card has a dedicated count row")
            for _, sync in ipairs({false, true, false, true}) do
                ns.settings.syncTextSize = sync
                ns.UI:ApplySettings()
                equal(overall.layout.separate, true)
                equal(overall.count.point[5], countY)
                equal(overall.bar.point[5], barY)
                equal(overall.frame:GetHeight(), overallHeight)
                equal(frame:GetHeight(), height)
                assertCardBounds(frame, equal)
            end
        end)
    end)

    test("synced text follows each live Questie font role and manual text ignores later changes", function()
        withUI(function(ns, control)
            ns.settings.showOverall = true
            ns.UI:Render(progress(), nil, overallProgress())
            local frame = ns.UI.frame
            equal(ns.settings.syncTextSize, true)
            control.style.headerFontSize, control.style.zoneFontSize, control.style.fontSize = 22, 19, 17
            ns.UI:ApplySettings()
            equal(frame.header.label.font[2], 22)
            equal(frame.title.font[2], 19)
            equal(frame.count.font[2], 17)
            equal(frame.overall.title.font[2], 19)
            equal(frame.overall.percent.font[2], 17)
            ns.settings.syncTextSize, ns.settings.textSize = false, 24
            ns.UI:ApplySettings()
            local manualHeight = frame:GetHeight()
            for _, label in ipairs({frame.header.label, frame.title, frame.count, frame.percent,
                frame.overall.title, frame.overall.count, frame.overall.percent}) do equal(label.font[2], 24) end
            assertCardBounds(frame, equal)
            control.style.headerFontSize, control.style.zoneFontSize, control.style.fontSize = 9, 10, 8
            ns.UI:ApplySettings()
            equal(frame.count.font[2], 24)
            equal(frame:GetHeight(), manualHeight)
            ns.settings.syncTextSize = true
            ns.UI:ApplySettings()
            equal(frame.header.label.font[2], 9)
            equal(frame.title.font[2], 10)
            equal(frame.count.font[2], 8)
            equal(ns.settings.textSize, 24, "sync preserves the independent manual choice")
        end)
    end)

    test("manual card text stays within its padded layout at both slider limits and display scales", function()
        withUI(function(ns)
            ns.settings.syncTextSize, ns.settings.showOverall = false, true
            for _, size in ipairs({8, 20, 32}) do
                for _, scale in ipairs({0.6, 1, 1.8}) do
                    ns.settings.textSize, ns.settings.scale = size, scale
                    ns.UI:Render(progress(), nil, overallProgress())
                    local frame = ns.UI.frame
                    equal(frame.count.font[2], size)
                    equal(frame:GetScale(), scale)
                    assertCardBounds(frame, equal)
                    local count, bar = cardRectangle(frame.count, frame), cardRectangle(frame.bar, frame)
                    equal(bar.y > count.y + count.h, true)
                    ns.settings.collapsed = true
                    ns.UI:ApplySettings()
                    assertCardBounds(frame, equal)
                    equal(frame:GetHeight(), frame.layout.headerHeight + 24)
                    ns.settings.collapsed = false
                end
            end
        end)
    end)

    test("above Questie applies manual text size without changing the tracker font profile", function()
        withUI(function(ns, control)
            local tracker = control.object(UIParent)
            ns.Adapter.GetTrackerAnchor = function() return tracker end
            ns.settings.attachToTracker, ns.settings.trackerPlacement = true, "above"
            ns.settings.syncTextSize, ns.settings.textSize, ns.settings.showOverall = false, 26, true
            ns.UI:Render(progress(), nil, overallProgress())
            local frame = ns.UI.frame
            equal(frame.header.label.font[2], 26)
            equal(frame.count.font[2], 26)
            equal(frame.overall.title.font[2], 26)
            equal(-frame.bar.point[3] > -frame.count.point[3] + frame.count.font[2], true)
            equal(-frame.overall.bar.point[3] > frame.overall.percent.font[2], true)
            equal(control.style.fontSize, 12)
            equal(control.style.headerFontSize, 14)
        end)
    end)

    test("large embedded counts reserve space above bars without restyling native headings", function()
        withUI(function(ns, control)
            local _, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "Barrens")
            current.line.label:SetFont("Native.ttf", 12, "OUTLINE")
            integration.sections = {current}
            ns.settings.showOverall, ns.settings.syncTextSize, ns.settings.textSize = true, false, 24
            control.style.width = 500
            for _, scale in ipairs({0.6, 1, 1.8}) do
                ns.settings.scale = scale
                ns.UI:Render(progress(), nil, overallProgress())
                local frame, view = ns.UI.frame, ns.UI.sectionViews[current.line]
                equal(math.abs(view.count.font[2] * scale - 24) < 0.000001, true)
                equal(math.abs(frame.overall.title.font[2] * scale - 24) < 0.000001, true)
                equal(view.count.shown, true)
                equal(current.line.label.font[2], 12)
                equal(current.line.label:GetHeight(), 14)
                equal(-view.bar.point[5] >= view.count:GetHeight(), true)
                equal(integration.draws[1].extra > 2 + 4 * scale + 3, true)
                equal(math.abs(view.bar:GetWidth() * scale - 456) < 0.000001, true)
                equal(-frame.overall.bar.point[3] >= frame.overall.percent:GetHeight(), true)
                equal(top.reserved >= frame.overall.percent:GetHeight() * scale, true)
            end
            current.collapsed = true
            ns.UI:ApplySettings()
            equal(ns.UI.sectionViews[current.line].bar.shown, false)
            equal(integration.draws[1].extra, 12, "collapsed counts retain only their extra text height")
        end)
    end)

    test("large manual counts use their own row in an ordinary narrow tracker", function()
        withUI(function(ns, control)
            local _, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "A long localized zone heading")
            integration.sections = {current}
            ns.settings.showOverall, ns.settings.syncTextSize = true, false
            for _, size in ipairs({24, 32}) do
                for _, scale in ipairs({0.6, 1, 1.8}) do
                    ns.settings.textSize, ns.settings.scale = size, scale
                    ns.UI:Render(progress(), nil, overallProgress())
                    local frame, view = ns.UI.frame, ns.UI.sectionViews[current.line]
                    equal(view.count.shown, true, "enlarging text must not hide the progress numbers")
                    equal(view.count:GetWidth() * scale <= 260, true)
                    local countTop = -view.count.point[5] * scale
                    local countBottom = countTop + view.count:GetHeight() * scale
                    equal(countTop >= current.line.label:GetHeight() + 2, true)
                    equal(-view.bar.point[5] * scale >= countBottom, true)
                    equal(current.line.label:GetHeight() + integration.draws[1].extra >= countBottom, true)
                    equal(frame.overall.count.shown, true)
                    equal(frame.overall.percent.shown, true)
                    equal(frame.overall.title:GetWidth(), frame.overall.layout.innerWidth)
                    equal(-frame.overall.percent.point[3] >= frame.overall.title:GetHeight(), true)
                    equal(-frame.overall.bar.point[3] >= -frame.overall.percent.point[3]
                        + frame.overall.percent:GetHeight(), true)
                    equal(top.reserved >= frame.overall.frame:GetHeight() * scale, true)
                end
            end
            current.collapsed = true
            ns.UI:ApplySettings()
            local view = ns.UI.sectionViews[current.line]
            equal(view.count.shown, true)
            equal(view.bar.shown, false)
            equal(integration.draws[1].extra > 0, true, "a collapsed category still reserves its visible count row")
            ns.settings.syncTextSize = true
            ns.UI:ApplySettings()
            equal(view.count.shown, true, "synced values remain visible beneath a long heading")
            equal(integration.draws[1].extra > 0, true)
        end)
    end)

    test("manual maximum-size counts wrap inside reserved rows instead of clipping large totals", function()
        withUI(function(ns, control)
            local tracker, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "A long zone name")
            integration.sections = {current}
            control.style.width = 284
            tracker:SetWidth(284)
            ns.settings.showOverall, ns.settings.syncTextSize, ns.settings.textSize = true, false, 32
            local data, overall = progress(), overallProgress()
            data.completed, data.total, data.percent = 12345, 23456, 52
            overall.completed, overall.total, overall.percent = 12345, 23456, 52
            ns.UI:Render(data, nil, overall)
            local frame, view = ns.UI.frame, ns.UI.sectionViews[current.line]
            equal(view.count.text, "12345 / 23456  52%")
            equal(view.count.wordWrap, true)
            equal(view.count:GetStringHeight() > 32, true)
            equal(view.count:GetHeight() >= view.count:GetStringHeight(), true)
            equal(-view.bar.point[5] >= -view.count.point[5] + view.count:GetHeight(), true)
            equal(frame.overall.count.text, "12345 / 23456")
            equal(frame.overall.count:GetHeight() >= frame.overall.count:GetStringHeight(), true)
            equal(-frame.overall.bar.point[3] >= -frame.overall.percent.point[3]
                + frame.overall.count:GetHeight(), true)
            equal(top.reserved >= frame.overall.frame:GetHeight(), true)
            ns.settings.trackerPlacement = "above"
            ns.UI:Render(data, nil, overall)
            equal(frame.count.text, "12345 / 23456")
            equal(frame.count:GetHeight() >= frame.count:GetStringHeight(), true)
            equal(-frame.bar.point[3] >= -frame.count.point[3] + frame.count:GetHeight(), true)
            equal(frame.overall.count:GetHeight() >= frame.overall.count:GetStringHeight(), true)
            equal(-frame.overall.bar.point[3] >= -frame.overall.percent.point[3]
                + frame.overall.count:GetHeight(), true)
        end)
    end)

    test("manual startup measures the calculating overall text before its first snapshot", function()
        for _, placement in ipairs({"embedded", "above", "standalone"}) do
            withUI(function(ns, control)
                if placement ~= "standalone" then
                    embeddedFixture(ns, control)
                    ns.settings.trackerPlacement = placement
                end
                ns.UI:Render(progress())
                local overall = ns.UI.frame.overall
                equal(overall.count.text, "Calculating...")
                equal(overall.count:GetHeight() >= overall.count:GetStringHeight(), true)
                if placement ~= "standalone" then
                    equal(overall.count:GetStringHeight() > overall.count.font[2], true)
                    equal(-overall.bar.point[3] >= -overall.percent.point[3] + overall.count:GetHeight(), true)
                end
            end, {syncTextSize = false, textSize = 32, showOverall = true})
        end
    end)

    test("large synced zone-sized progress stays visible and matches the manual layout", function()
        withUI(function(ns, control)
            local tracker, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "The Barrens")
            current.line.label:SetFont("QuestieZone.ttf", 32, "OUTLINE")
            current.line.label:SetHeight(34)
            integration.sections = {current}
            control.style.width = 284
            tracker:SetWidth(284)
            -- This is the adapter's resolved style contract: both roles use
            -- the actual native zone-name size, independently of objectives.
            control.style.zoneFontSize, control.style.fontSize = 32, 32
            ns.settings.showOverall, ns.settings.textSize = true, 32
            local overallData = overallProgress()
            overallData.completed, overallData.total, overallData.percent = 12345, 23456, 52
            for _, scale in ipairs({0.6, 1, 1.8}) do
                ns.settings.scale, ns.settings.syncTextSize = scale, true
                ns.UI:Render(progress(), nil, overallData)
                local overall, view = ns.UI.frame.overall, ns.UI.sectionViews[current.line]
                local reserved, extra = top.reserved, integration.draws[1].extra
                local overallBarY, sectionBarY = overall.bar.point[3], view.bar.point[5]
                equal(math.abs(overall.count.font[2] * scale - 32) < 0.000001, true)
                equal(math.abs(view.count.font[2] * scale - 32) < 0.000001, true)
                equal(overall.count.shown, true)
                equal(overall.percent.shown, true)
                equal(view.count.shown, true)
                equal(overall.count.wordWrap, true)
                equal(overall.count:GetHeight() >= overall.count:GetStringHeight(), true)
                equal(-overallBarY >= -overall.percent.point[3] + overall.count:GetHeight(), true)
                equal(-sectionBarY >= -view.count.point[5] + view.count:GetHeight(), true)
                ns.settings.syncTextSize = false
                ns.UI:ApplySettings()
                equal(top.reserved, reserved, "equal-sized font sources keep the same measured reservation")
                equal(integration.draws[1].extra, extra)
                equal(overall.bar.point[3], overallBarY)
                equal(view.bar.point[5], sectionBarY)
            end
        end)
    end)

    test("progress text larger than a supplied title size clears the embedded overall bar", function()
        withUI(function(ns, control)
            local _, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "Barrens")
            integration.sections = {current}
            control.style.fontSize, control.style.zoneFontSize, control.style.width = 26, 12, 500
            ns.settings.showOverall = true
            ns.UI:Render(progress(), nil, overallProgress())
            local frame, view = ns.UI.frame, ns.UI.sectionViews[current.line]
            equal(frame.overall.title.font[2], 12)
            equal(frame.overall.percent.font[2], 26)
            equal(-frame.overall.bar.point[3] >= frame.overall.percent:GetHeight(), true)
            equal(-view.bar.point[5] >= view.count:GetHeight(), true)
            equal(top.reserved > 26, true)
        end)
    end)

    test("text size changes defer embedded fonts and reservations during combat and tracker resizing", function()
        withUI(function(ns, control)
            local _, top, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "Barrens")
            integration.sections = {current}
            ns.settings.showOverall = true
            ns.UI:Render(progress(), nil, overallProgress())
            local frame, view = ns.UI.frame, ns.UI.sectionViews[current.line]
            local height, extra = top.reserved, integration.draws[1].extra
            ns.settings.syncTextSize, ns.settings.textSize = false, 28
            control.combat(true)
            local updated = progress()
            updated.completed, updated.percent = 20, 20
            ns.UI:Render(updated, nil, overallProgress())
            equal(view.count.font[2], 12)
            equal(view.count.text, "20 / 100  20%")
            equal(frame.overall.percent.font[2], 12)
            equal(frame.overall.count.wordWrap, false, "combat retains the established text layout")
            equal(top.reserved, height)
            equal(integration.draws[1].extra, extra)
            control.combat(false)
            ns.Adapter.IsTrackerInteracting = function() return true end
            ns.UI:ApplySettings()
            equal(view.count.font[2], 12)
            equal(top.reserved, height)
            ns.Adapter.IsTrackerInteracting = function() return false end
            ns.UI:ApplySettings()
            equal(view.count.font[2], 28)
            equal(frame.overall.percent.font[2], 28)
            equal(frame.overall.count.wordWrap, true)
            equal(top.reserved > height, true)
            equal(integration.draws[1].extra > extra, true)
            control.combat(true)
            ns.settings.syncTextSize = true
            ns.UI:ApplySettings()
            equal(frame.overall.count.wordWrap, true)
            equal(frame.overall.percent.font[2], 28)
            control.combat(false)
            ns.UI:ApplySettings()
            equal(frame.overall.count.wordWrap, false)
            equal(frame.overall.percent.font[2], 12)
        end)
    end)

    test("explicit separate placement can show progress while Questie is still loading", function()
        withUI(function(ns)
            ns.Adapter.GetTrackerAnchor = function() return nil end
            ns.settings.showOverall = true
            ns.UI:Render({status = "waiting"}, {}, {status = "calculating"})
            equal(ns.UI.frame:IsVisible(), true)
            equal(ns.UI.frame:GetParent(), UIParent)
            equal(ns.UI.frame.overall.frame.shown, true)
            ns.settings.attachToTracker = true
            ns.UI:ApplySettings()
            equal(ns.UI.frame:IsVisible(), false)
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(ns.UI.frame:IsVisible(), true)
            ns.settings.visible = false
            ns.UI:ApplySettings()
            equal(ns.UI.frame:IsVisible(), false)
        end)
    end)
end
