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
            function item:GetUnboundedStringWidth() return #(self.text or "") * ((self.font and self.font[2]) or 12) * 0.6 end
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

    test("widget displays four progress segments with no on-screen legend", function()
        withUI(function(ns)
            ns.UI:Render(progress())
            local frame = ns.UI.frame
            equal(frame.count.text, "15 / 100 completed")
            equal(frame.percent.text, "15%")
            equal(frame.legend, nil)
            equal(frame.bar.segments.completed.width, 39)
            equal(frame.bar.segments.inProgress.width, 57.2)
            equal(frame.bar.segments.available.width, 33.8)
            equal(frame.bar.segments.missingRequirements.width, 130)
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
            equal(frame.bar.segments.completed.width, 78)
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

    test("widget copies Questie typography, width and transparent default instead of a separate card", function()
        withUI(function(ns, control)
            local frame = ns.UI.frame
            ns.UI:Render(progress())
            equal(frame:GetWidth(), 304)
            equal(frame:GetHeight(), 59)
            equal(frame.header.label.font[1], "QuestieHeader.ttf")
            equal(frame.header.label.font[2], 14)
            equal(frame.header.label.font[3], "THICKOUTLINE")
            equal(frame.title.font[1], "QuestieBody.ttf")
            equal(frame.count.font[1], "QuestieBody.ttf")
            equal(frame.count.font[2], 12)
            equal(frame.count.font[3], "OUTLINE")
            equal(frame.header.label.color[2], 0.82)
            equal(frame.count.color[1], 0.9)
            equal(frame.title.point[2], 14)
            equal(frame.percent.point[2], -30)
            equal(frame.backdrop, nil)
            control.style.width = 360
            control.style.backdropEnabled, control.style.borderEnabled = true, true
            control.style.backdropColor, control.style.borderColor = {0.2, 0.3, 0.4, 0.6}, {1, 1, 1, 0.8}
            ns.settings.opacity = 0.5
            ns.UI:Render(progress())
            equal(frame:GetWidth(), 360)
            equal(frame.bar:GetWidth(), 316)
            equal(frame.backdrop.bgFile, "Interface\\Buttons\\WHITE8X8")
            equal(frame.backdrop.edgeSize, 16)
            equal(frame.backdropColor[1], 0.2)
            equal(frame.backdropColor[4], 0.3)
            equal(frame.borderColor[4], 0.8)
            control.style.width = 25
            ns.UI:Render(progress())
            equal(frame:GetWidth(), 180)
            equal(frame.bar.point[2] + frame.bar:GetWidth() <= frame:GetWidth(), true)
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
            equal(frame:GetHeight(), 18)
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
            equal(frame:GetHeight(), 59)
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

    test("native section counts yield to long headings and collapsed sections suppress duplicate summaries", function()
        withUI(function(ns, control)
            local _, _, integration, makeSection = nativeSectionsFixture(ns, control)
            local current = makeSection(17, "A very long native zone heading", 100)
            integration.sections = {current}
            ns.UI:Render(progress())
            local view = ns.UI.sectionViews[current.line]
            equal(view.count.shown, false)
            equal(view.bar.shown, true)
            equal(ns.UI.frame.shown, false)
            view.bar.scripts.OnEnter()
            equal(table.concat(GameTooltip.lines, "\n"):find("Completed: 15", 1, true) ~= nil, true)
            current.collapsed = true
            ns.UI:Render(progress())
            equal(integration.draws[1].extra, 0)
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
            equal(frame.overall.count.shown, false)
            equal(frame.overall.percent.shown, false)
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
            equal(overall.count.shown, false)
            equal(overall.percent.shown, false)
            equal(overall.title:GetWidth(), overall.layout.innerWidth)
            equal(overall.bar:GetWidth() * frame:GetScale(), native.bar:GetWidth() * native.frame:GetScale())
            ns.settings.attachToTracker = false
            ns.UI:ApplySettings()
            equal(frame.header.shown, true)
            equal(frame.header.label.font[1], control.style.headerFont)
            equal(frame.header.label.color[2], control.style.headerColor[2])
            equal(overall.title.font[1], control.style.font)
            equal(overall.bar:GetHeight(), 5)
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
            equal(frame:GetHeight(), 90)
            equal(frame.overall.frame.point[5], -20)
            equal(frame.title.point[3], -51)
            equal(frame.header.shown, true)
            frame.header.scripts.OnClick()
            equal(frame:GetHeight(), 18)
            equal(frame.overall.frame.shown, false)
            equal(frame.title.shown, false)
            frame.header.scripts.OnClick()
            equal(frame:GetHeight(), 90)
            ns.settings.hideComplete = true
            local completeCurrent = progress("available")
            completeCurrent.completed, completeCurrent.percent = completeCurrent.total, 100
            ns.UI:Render(completeCurrent, nil, overallProgress())
            equal(frame.shown, true)
            equal(frame.title.shown, false)
            equal(frame.overall.frame.shown, true)
            equal(frame:GetHeight(), 45)
            local completeOverall = overallProgress()
            completeOverall.completed, completeOverall.percent = completeOverall.total, 100
            ns.UI:Render(progress("available"), nil, completeOverall)
            equal(frame.shown, true)
            equal(frame.title.shown, true)
            equal(frame.overall.frame.shown, false)
            equal(frame:GetHeight(), 59)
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
