return function(test, equal)
    local function withSections(callback)
        local names = {"hooksecurefunc", "InCombatLockdown", "GetScreenHeight", "C_Timer"}
        local old = {}
        for _, name in ipairs(names) do old[name] = _G[name] end
        local env = {combat = false, calls = 0, requests = 0, repaints = 0, extra = 9, views = {},
            time = 0, timers = {}, renderers = 0, autoWidth = 284,
            specs = {{mode = "zone", key = "Elwynn", id = 12, height = 16}, {mode = "quest", height = 32},
                {mode = "zone", key = "Cooking", id = -304, height = 16}, {mode = "quest", height = 32}}}
        local function frame(height)
            local object = {height = height, anchors = {}, shown = true, scale = 1, width = 284, scripts = {}, posts = {}}
            function object:GetHeight() return self.height end
            function object:SetHeight(value) self.height = value end
            function object:GetWidth() return self.width end
            function object:SetWidth(value) self.width = value end
            function object:GetParent() return self.parent end
            function object:SetParent(value) self.parent = value end
            function object:GetScale() return self.scale end
            function object:GetNumPoints() return #self.anchors end
            function object:GetPoint(index) return unpack(self.anchors[index]) end
            function object:ClearAllPoints() self.anchors = {} end
            function object:SetPoint(...)
                local point = {...}
                for index, previous in ipairs(self.anchors) do
                    if previous[1] == point[1] then self.anchors[index] = point; return end
                end
                self.anchors[#self.anchors + 1] = point
            end
            function object:Show() self.shown = true end
            function object:Hide() self.shown = false end
            function object:SetScript(name, callback) self.scripts[name] = callback end
            function object:HookScript(name, callback)
                self.posts[name] = self.posts[name] or {}
                self.posts[name][#self.posts[name] + 1] = callback
            end
            function object:Fire(name, ...)
                if self.scripts[name] then self.scripts[name](self, ...) end
                for _, callback in ipairs(self.posts[name] or {}) do callback(self, ...) end
            end
            return object
        end
        local rows, active = {}, 0
        local ctx = {pool = {}, section = {}, tracker = {}, header = {}, quest = {}, base = {},
            baseFrame = frame(1), headerFrame = frame(20), questFrame = frame(1),
            profile = {trackerHeaderEnabled = true, alwaysShowTracker = true, TrackerWidth = 0, TrackerHeight = 500, trackerHeightRatio = 0.5},
            char = {isTrackerExpanded = true, collapsedZones = {}}}
        ctx.questFrame.ScrollChildFrame = frame(1)
        ctx.hasQuests = function() return active > 0 end
        ctx.pool.GetCurrentLine = function() return rows[active] end
        ctx.pool.GetFirstLine = function() return active > 0 and rows[1] or nil end
        ctx.pool.ResetLinesForChange = function()
            for _, row in ipairs(rows) do row.mode = nil end
            active = 0
        end
        ctx.section.Draw = function()
            for index, spec in ipairs(env.specs) do
                local row = rows[index]
                if not row then
                    row = frame(spec.height)
                    row.label = {GetStringHeight = function() return 12 end}
                    row.index = index
                    function row:GetTop()
                        local y = 500
                        for earlier = 1, self.index - 1 do y = y - rows[earlier]:GetHeight() end
                        return y
                    end
                    function row:GetBottom() return self:GetTop() - self:GetHeight() end
                    rows[index] = row
                end
                row.mode, row.groupId, row.key = spec.mode, spec.id, spec.key
                row.expandZone = {zoneId = spec.key}
                row:SetHeight(spec.height)
                row:Show()
            end
            active = #env.specs
        end
        ctx.quest.PositionTrackedQuestsFrame = function()
            ctx.questFrame:SetPoint("TOPLEFT", ctx.headerFrame, "BOTTOMLEFT", 0, 0)
        end
        ctx.header.Update = function() end
        ctx.tracker.UpdateWidth = function()
            local width = ctx.profile.TrackerWidth > 0 and ctx.profile.TrackerWidth or env.autoWidth
            ctx.baseFrame:SetWidth(width)
            ctx.questFrame:SetWidth(width)
            ctx.questFrame.ScrollChildFrame:SetWidth(width)
        end
        ctx.tracker.UpdateHeight = function()
            env.calls = env.calls + 1
            if not ctx.char.isTrackerExpanded then
                ctx.baseFrame:SetHeight(17)
                ctx.questFrame:SetHeight(17)
                ctx.questFrame.ScrollChildFrame:SetHeight(17)
                return
            end
            local last, total = rows[active], 0
            if not last then error("native height requires visible rows") end
            last:SetHeight(last.label:GetStringHeight())
            for index = 1, active do total = total + rows[index]:GetHeight() end
            total = total + (last.mode == "zone" and 0 or 3)
            ctx.questFrame.ScrollChildFrame:SetHeight(total)
            local limit = ctx.profile.TrackerHeight > 0 and ctx.profile.TrackerHeight or 1000 * ctx.profile.trackerHeightRatio
            ctx.baseFrame:SetHeight(ctx.base.isSizing and limit or math.min(limit, total + 40))
            ctx.questFrame:SetHeight(ctx.baseFrame:GetHeight() - 40)
        end
        ctx.tracker.UpdateFormatting = function()
            ctx.header:Update()
            if active > 0 then ctx.tracker:UpdateHeight() end
        end
        local function afterNativeStop()
            C_Timer.After(0.12, function()
                ctx.tracker:UpdateWidth()
                env:redraw()
            end)
        end
        ctx.base.OnResizeStart = function(_, button)
            if button == "RightButton" then
                ctx.profile.TrackerWidth, ctx.profile.TrackerHeight = 0, 0
            else
                ctx.base.isSizing, ctx.baseFrame.isSizing = true, true
            end
        end
        ctx.base.OnResizeStop = function()
            ctx.base.isSizing, ctx.baseFrame.isSizing = false, false
            afterNativeStop()
        end
        ctx.base.Update = function() end
        ctx.base.OnDragStart = function()
            ctx.base.isMoving, ctx.baseFrame.isMoving = true, true
            ctx.base:Update()
        end
        ctx.base.OnDragStop = function()
            ctx.base.isMoving, ctx.baseFrame.isMoving = false, false
            afterNativeStop()
        end
        ctx.baseFrame.sizer = frame(10)
        -- Questie captures these original functions before companion hooks exist.
        ctx.baseFrame.sizer:SetScript("OnMouseDown", ctx.base.OnResizeStart)
        ctx.baseFrame.sizer:SetScript("OnMouseUp", ctx.base.OnResizeStop)
        ctx.baseFrame:SetScript("OnMouseDown", ctx.base.OnDragStart)
        ctx.baseFrame:SetScript("OnMouseUp", ctx.base.OnDragStop)
        ctx.headerFrame.trackedQuests, ctx.headerFrame.questieIcon = frame(10), frame(10)
        for _, control in ipairs({ctx.questFrame, ctx.headerFrame.trackedQuests, ctx.headerFrame.questieIcon}) do
            control:SetScript("OnDragStart", ctx.base.OnDragStart)
            control:SetScript("OnDragStop", ctx.base.OnDragStop)
        end
        env.capturedDragStart, env.capturedDragStop = ctx.base.OnDragStart, ctx.base.OnDragStop
        ctx.quest.PositionTrackedQuestsFrame()
        ctx.section.Draw()
        ctx.tracker:UpdateFormatting()
        env.nativeChild, env.nativeBase = ctx.questFrame.ScrollChildFrame.height, ctx.baseFrame.height
        _G.InCombatLockdown = function() return env.combat end
        _G.GetScreenHeight = function() return 1000 end
        _G.C_Timer = {After = function(delay, callback)
            env.timers[#env.timers + 1] = {at = env.time + delay, callback = callback}
        end}
        function env:advance(target)
            local executions = 0
            while true do
                local index, pending
                for candidate, timer in ipairs(self.timers) do
                    if timer.at <= target and (not pending or timer.at < pending.at) then index, pending = candidate, timer end
                end
                if not pending then break end
                table.remove(self.timers, index)
                self.time = pending.at
                pending.callback()
                executions = executions + 1
                if executions > 100 then error("resize recovery did not settle") end
            end
            self.time = target
        end
        _G.hooksecurefunc = function(owner, name, callback)
            local original = owner[name]
            owner[name] = function(...)
                local results = {original(...)}
                callback(...)
                return unpack(results)
            end
        end
        local ns = {settings = {visible = true, attachToTracker = true, trackerPlacement = "embedded", sectionScope = "current"}, Adapter = {}}
        function ns:RequestRefresh() env.requests = env.requests + 1 end
        function ns:RequestLayoutRefresh() env.repaints = env.repaints + 1 end
        ns.Adapter.GetTrackerSectionContext = function() if not env.unavailable then return ctx end end
        ns.Adapter.GetTrackerIntegration = ns.Adapter.GetTrackerSectionContext
        ns.Adapter.GetTrackerSections = function()
            if env.unsupportedSort then return {} end
            local result = {}
            for index = 1, active do
                local line = rows[index]
                if line.mode == "zone" then
                    result[#result + 1] = {key = line.key, line = line, groupId = line.groupId, groupName = line.key}
                end
            end
            return result
        end
        env.current = {zoneId = 12, status = "ready", completed = 3, total = 6, unknown = 0, percent = 50}
        env.progress = {[-304] = {zoneId = -304, status = "ready", completed = 1, total = 4, unknown = 0, percent = 25}}
        env.renderer = function(section, progress)
            if env.throwRenderer then error("changed renderer") end
            env.renderers = env.renderers + 1
            local view = env.views[section.line]
            if not view then view = frame(9); env.views[section.line] = view end
            view.progress, view.collapsed = progress, section.collapsed
            view.width = ctx.baseFrame:GetWidth() - 44
            return view, section.collapsed and 0 or env.extra
        end
        env.frame, env.rows, env.context = frame, rows, ctx
        assert(loadfile("TrackerIntegration.lua"))("QuestieZoneCompletion", ns)
        assert(loadfile("SectionIntegration.lua"))("QuestieZoneCompletion", ns)
        function env:refresh()
            return ns.SectionIntegration:Refresh(self.current, self.progress, self.renderer)
        end
        function env:redraw()
            ctx.pool.ResetLinesForChange()
            ctx.section.Draw()
            ctx.tracker:UpdateFormatting()
        end
        local ok, err = pcall(callback, ns, ctx, env)
        for _, name in ipairs(names) do _G[name] = old[name] end
        if not ok then error(err, 0) end
    end

    test("native section current scope extends only the matched header", function()
        withSections(function(ns, ctx, env)
            local matched, count = env:refresh()
            equal(matched, true)
            equal(count, 1)
            equal(env.rows[1].height, 25)
            equal(env.rows[3].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild + 9)
            equal(ctx.baseFrame.height, env.nativeBase + 9)
            equal(env.views[env.rows[1]].progress, env.current)
        end)
    end)

    test("native section all scope includes signed profession groups", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope = "all"
            local matched, count = env:refresh()
            equal(matched, true)
            equal(count, 2)
            equal(env.rows[3].height, 25)
            equal(env.views[env.rows[3]].progress, env.progress[-304])
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild + 18)
        end)
    end)

    test("native sections keep height caps while increasing scroll content", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope = "all"
            ctx.profile.TrackerHeight = env.nativeBase
            equal(env:refresh(), true)
            equal(ctx.baseFrame.height, env.nativeBase)
            equal(ctx.questFrame.height, env.nativeChild)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild + 18)
        end)
    end)

    test("native section redraw and repaint do not add reservation twice", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope = "all"
            env:refresh()
            for _ = 1, 4 do
                env:refresh()
                ctx.tracker:UpdateFormatting()
                env:redraw()
            end
            equal(env.rows[1].height, 25)
            equal(env.rows[3].height, 25)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild + 18)
            equal(ctx.baseFrame.height, env.nativeBase + 18)
        end)
    end)

    test("native section cache misses request data once without fabricating counts", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope, env.progress = "all", {}
            local _, count = env:refresh()
            equal(count, 1)
            equal(env.requests, 1)
            env:refresh()
            env:redraw()
            equal(env.requests, 1)
            env.progress[-304] = {status = "incomplete", total = nil}
            _, count = env:refresh()
            equal(count, 2)
            equal(env.views[env.rows[3]].progress.status, "incomplete")
        end)
    end)

    test("native section missed data can be requested again after the group disappears", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope, env.progress = "all", {}
            env:refresh()
            equal(env.requests, 1)
            env.unsupportedSort = true
            env:refresh()
            env.unsupportedSort = false
            env:refresh()
            equal(env.requests, 2)
            env:refresh()
            equal(env.requests, 2)
        end)
    end)

    test("native section ambiguous grouping cannot match or display progress", function()
        withSections(function(ns, ctx, env)
            env.rows[1].groupId = nil
            local matched, count = env:refresh()
            equal(matched, false)
            equal(count, 0)
            equal(env.rows[1].height, 16)
            equal(env.requests, 0)
        end)
    end)

    test("native section hide complete keeps native match and restores then revives its view", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            local widget = env.views[env.rows[1]]
            ns.settings.hideComplete, env.current.completed = true, 6
            local matched, count = env:refresh()
            equal(matched, true)
            equal(count, 0)
            equal(widget.shown, false)
            equal(env.rows[1].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
            env.current.completed = 3
            env:refresh()
            equal(widget.shown, true)
            equal(env.rows[1].height, 25)
        end)
    end)

    test("native collapsed section keeps adjacent count without extra row space", function()
        withSections(function(ns, ctx, env)
            ctx.char.collapsedZones.Elwynn = true
            local matched, count = env:refresh()
            equal(matched, true)
            equal(count, 1)
            equal(env.rows[1].height, 16)
            equal(env.views[env.rows[1]].collapsed, true)
            equal(env.views[env.rows[1]].shown, true)
        end)
    end)

    test("native final header correction is included exactly once in scrolling", function()
        withSections(function(ns, ctx, env)
            env.specs = {{mode = "zone", key = "Elwynn", id = 12, height = 16}}
            env:redraw()
            equal(env.rows[1].height, 12)
            equal(env:refresh(), true)
            equal(env.rows[1].height, 21)
            equal(ctx.questFrame.ScrollChildFrame.height, 21)
            equal(ctx.baseFrame.height, 61)
            equal(ctx.questFrame.height, 21)
            for _ = 1, 3 do ctx.tracker:UpdateFormatting(); env:refresh() end
            equal(env.rows[1].height, 21)
            equal(ctx.questFrame.ScrollChildFrame.height, 21)
            equal(ctx.baseFrame.height, 61)
        end)
    end)

    test("native final header at height cap extends content without extending viewport", function()
        withSections(function(ns, ctx, env)
            env.specs = {{mode = "zone", key = "Elwynn", id = 12, height = 16}}
            env:redraw()
            ctx.profile.TrackerHeight = 52
            env:refresh()
            equal(ctx.baseFrame.height, 52)
            equal(ctx.questFrame.height, 12)
            equal(ctx.questFrame.ScrollChildFrame.height, 21)
        end)
    end)

    test("native reset hides old views before pooled rows become objectives", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            local widget = env.views[env.rows[1]]
            ctx.pool.ResetLinesForChange()
            equal(widget.shown, false)
            env.specs = {{mode = "objective", height = 32}}
            ctx.section.Draw()
            ctx.tracker:UpdateFormatting()
            env:refresh()
            equal(widget.shown, false)
            equal(env.rows[1].height, 12)
            equal(env.rows[1].mode, "objective")
        end)
    end)

    test("native section changed bar size uses the original header baseline", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            env.extra = 13
            env:refresh()
            equal(env.rows[1].height, 29)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild + 13)
            equal(ns.SectionIntegration:Clear(), true)
            equal(env.rows[1].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
        end)
    end)

    test("native section fractional height rounding does not accumulate across repaint", function()
        withSections(function(ns, ctx, env)
            local original = env.rows[1].SetHeight
            env.rows[1].SetHeight = function(self, height)
                original(self, math.floor(height * 1000 + 0.5) / 1000)
            end
            env.extra = 9.333333333
            for _ = 1, 5 do env:refresh() end
            equal(env.rows[1].height, 25.333)
            equal(ns.SectionIntegration:Clear(), true)
            equal(env.rows[1].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
        end)
    end)

    test("native unsupported sorting releases existing section reservation", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            env.unsupportedSort = true
            local matched, count = env:refresh()
            equal(matched, false)
            equal(count, 0)
            equal(env.rows[1].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
        end)
    end)

    test("native sections coexist with compact current-zone fallback without accumulated height", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope, env.current.zoneId = "all", 99
            env.progress[12] = {zoneId = 12, status = "ready", completed = 3, total = 6}
            local matched, count = env:refresh()
            equal(matched, false)
            equal(count, 2)
            local compact = env.frame(60)
            equal(ns.TrackerIntegration:Attach(compact, 60), true)
            local expected = env.nativeBase + 18 + 64
            equal(ctx.baseFrame.height, expected)
            for _ = 1, 3 do
                env:redraw()
                env:refresh()
                ns.TrackerIntegration:Attach(compact, 60)
            end
            equal(ctx.baseFrame.height, expected)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild + 18)
            ns.settings.sectionScope = "current"
            env:refresh()
            ns.TrackerIntegration:Attach(compact, 60)
            equal(ctx.baseFrame.height, env.nativeBase + 64)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
        end)
    end)

    test("native sections combat changes wait for safe post-combat reflow", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            ns.settings.visible, env.combat = false, true
            env:refresh()
            equal(ns.SectionIntegration:Clear(), false)
            equal(env.rows[1].height, 25)
            env.combat = false
            env:refresh()
            equal(env.rows[1].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
        end)
    end)

    test("native resize ticker owns manual dimensions until captured sizer stop has settled", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope = "all"
            env:refresh()
            local renderers, repaints = env.renderers, env.repaints
            local sizer = ctx.baseFrame.sizer
            equal(sizer.scripts.OnMouseDown == ctx.base.OnResizeStart, false)
            sizer:Fire("OnMouseDown", "LeftButton")
            equal(ns.SectionIntegration:IsInteracting(), true)
            ctx.baseFrame:SetWidth(420)
            ctx.baseFrame:SetHeight(360)
            env.extra = 13
            local calls = env.calls
            env:refresh()
            equal(ns.SectionIntegration:Clear(), false)
            equal(env.calls, calls)
            equal(env.renderers, renderers)
            equal(ctx.baseFrame.height, 360)
            for _, dimensions in ipairs({{420, 360}, {500, 400}}) do
                ctx.baseFrame:SetWidth(dimensions[1])
                ctx.baseFrame:SetHeight(dimensions[2])
                -- The native .12s ticker saves the live mouse size before Update.
                ctx.profile.TrackerWidth, ctx.profile.TrackerHeight = ctx.baseFrame.width, ctx.baseFrame.height
                env:redraw()
                calls = env.calls
                for _ = 1, 3 do env:refresh() end
                equal(env.calls, calls)
                equal(env.renderers, renderers)
                equal(ctx.baseFrame.width, dimensions[1])
                equal(ctx.baseFrame.height, dimensions[2])
                equal(ctx.profile.TrackerWidth, dimensions[1])
                equal(ctx.profile.TrackerHeight, dimensions[2])
                equal(env.rows[1].height, 16)
                equal(env.views[env.rows[1]].shown, false)
            end
            sizer:Fire("OnMouseUp", "LeftButton")
            equal(ns.SectionIntegration:IsInteracting(), true)
            env:advance(0.12)
            env:refresh()
            equal(env.renderers, renderers)
            equal(ctx.baseFrame.width, 500)
            equal(ctx.profile.TrackerHeight, 400)
            equal(env.repaints, repaints)
            env:advance(0.2)
            equal(ns.SectionIntegration:IsInteracting(), false)
            equal(env.repaints, repaints + 1)
            env:refresh()
            equal(env.renderers, renderers + 2)
            equal(env.rows[1].height, 29)
            equal(env.views[env.rows[1]].shown, true)
            equal(env.views[env.rows[1]].width, 456)
            equal(ctx.baseFrame.width, 500)
            equal(ctx.profile.TrackerWidth, 500)
            equal(ctx.profile.TrackerHeight, 400)
            equal(#sizer.posts.OnMouseDown, 1)
            equal(#sizer.posts.OnMouseUp, 1)
            env:advance(10)
            equal(env.repaints, repaints + 1)
            equal(#env.timers, 0)
        end)
    end)

    test("final header correction never writes scroll or frame heights during native sizing", function()
        withSections(function(ns, ctx, env)
            env.specs = {{mode = "zone", key = "Elwynn", id = 12, height = 16}}
            env:redraw()
            env:refresh()
            equal(env.rows[1].height, 21)
            ctx.base.OnResizeStart(ctx.baseFrame.sizer, "LeftButton")
            ctx.baseFrame:SetHeight(300)
            ctx.profile.TrackerHeight = 300
            env:redraw()
            equal(env.rows[1].height, 12)
            equal(ctx.questFrame.ScrollChildFrame.height, 12)
            equal(ctx.baseFrame.height, 300)
            local calls = env.calls
            env:refresh()
            equal(env.calls, calls)
            equal(ctx.baseFrame.height, 300)
            ctx.base.OnResizeStop(ctx.baseFrame.sizer, "LeftButton")
            env:advance(0.2)
            env:refresh()
            equal(env.rows[1].height, 21)
            equal(ctx.questFrame.ScrollChildFrame.height, 21)
            equal(ctx.baseFrame.height, 61)
            equal(ctx.profile.TrackerHeight, 300)
            for _ = 1, 3 do ctx.tracker:UpdateFormatting(); env:refresh() end
            equal(ctx.baseFrame.height, 61)
        end)
    end)

    test("right-click size reset waits for native automatic width without changing pooled row widths", function()
        withSections(function(ns, ctx, env)
            ns.settings.sectionScope = "all"
            ctx.profile.TrackerWidth = 200
            ctx.baseFrame:SetWidth(200)
            env.rows[1]:SetWidth(156)
            env:refresh()
            local renderers, repaints = env.renderers, env.repaints
            equal(env.views[env.rows[1]].width, 156)
            env.autoWidth = 420
            ctx.baseFrame.sizer:Fire("OnMouseDown", "RightButton")
            equal(ctx.base.isSizing == true, false)
            equal(ns.SectionIntegration:IsInteracting(), true)
            env:refresh()
            equal(env.renderers, renderers)
            ctx.baseFrame.sizer:Fire("OnMouseUp", "RightButton")
            env:advance(0.12)
            env:refresh()
            equal(ctx.baseFrame.width, 420)
            equal(env.renderers, renderers)
            equal(env.rows[1].width, 156)
            env:advance(0.2)
            equal(ns.SectionIntegration:IsInteracting(), false)
            equal(env.repaints, repaints + 1)
            env:refresh()
            equal(env.views[env.rows[1]].width, 376)
            equal(env.views[env.rows[3]].width, 376)
            equal(env.rows[1].width, 156)
            equal(ctx.profile.TrackerWidth, 0)
            equal(ctx.profile.TrackerHeight, 0)
            env:advance(10)
            equal(env.repaints, repaints + 1)
        end)
    end)

    test("captured native header and pooled-row drags settle even without an overall widget", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            equal(ns.TrackerIntegration:ShouldShow(), false)
            local heading, renderers, calls = ctx.headerFrame.trackedQuests, env.renderers, env.calls
            equal(heading.scripts.OnDragStart == ctx.base.OnDragStart, false)
            heading:Fire("OnDragStart", "LeftButton")
            env.extra = 13
            env:refresh()
            equal(env.renderers, renderers)
            equal(env.calls, calls)
            equal(ns.SectionIntegration:Clear(), false)
            heading:Fire("OnDragStop", "LeftButton")
            equal(ns.SectionIntegration:IsInteracting(), true)
            env:advance(0.12)
            env:refresh()
            equal(env.renderers, renderers)
            env:advance(0.2)
            env:refresh()
            equal(env.rows[1].height, 29)
            equal(ns.SectionIntegration:IsInteracting(), false)
            -- Individual quest rows also capture originals; their start calls
            -- Base.Update, which remembers the gesture without touching rows.
            local questRow = env.frame(12)
            questRow:SetScript("OnDragStart", env.capturedDragStart)
            questRow:SetScript("OnDragStop", env.capturedDragStop)
            questRow:Fire("OnDragStart", "LeftButton")
            questRow:Fire("OnDragStop", "LeftButton")
            equal(ns.SectionIntegration:IsInteracting(), true)
            env:advance(0.4)
            env:refresh()
            equal(ns.SectionIntegration:IsInteracting(), false)
            equal(env.rows[1].height, 29)
            local repaints = env.repaints
            env:advance(10)
            equal(env.repaints, repaints)
            equal(#env.timers, 0)
        end)
    end)

    test("native section changed frame setters roll back partial extension", function()
        withSections(function(ns, ctx, env)
            local original, attempts = env.rows[1].SetHeight, 0
            env.rows[1].SetHeight = function(self, height)
                attempts = attempts + 1
                original(self, height)
                if attempts == 1 then error("changed header setter") end
            end
            local ok, matched = pcall(env.refresh, env)
            equal(ok, true)
            equal(matched, false)
            equal(env.rows[1].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
            equal(type(ns.SectionIntegration.lastError), "string")
            equal(env:refresh(), true)
        end)
    end)

    test("native section renderer errors cannot escape the Questie draw callback", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            env.throwRenderer = true
            ctx.pool.ResetLinesForChange()
            equal(pcall(ctx.section.Draw), true)
            equal(env.views[env.rows[1]].shown, false)
            env.throwRenderer = false
            ctx.tracker:UpdateFormatting()
            equal(env:refresh(), true)
        end)
    end)

    test("native section unavailable context restores stored frame geometry", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            env.unavailable = true
            equal(env:refresh(), false)
            equal(env.rows[1].height, 16)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
            equal(env.views[env.rows[1]].shown, false)
        end)
    end)

    test("native section capability loss in a hook defers safe total-height repair", function()
        withSections(function(ns, ctx, env)
            env:refresh()
            env.unavailable = true
            equal(pcall(ctx.tracker.UpdateFormatting, ctx.tracker), true)
            equal(env.rows[1].height, 16)
            equal(env:refresh(), false)
            equal(ctx.questFrame.ScrollChildFrame.height, env.nativeChild)
            equal(ctx.baseFrame.height, env.nativeBase)
            equal(ctx.questFrame.height, env.nativeChild)
        end)
    end)
end
