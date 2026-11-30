return function(test, equal)
    local function withTracker(callback)
        local old = {hooksecurefunc = hooksecurefunc, InCombatLockdown = InCombatLockdown, GetScreenHeight = GetScreenHeight,
            C_Timer = C_Timer}
        local env = {combat = false, hasQuests = true, nativeBase = 220, nativeQuest = 180, nativeWidth = 284,
            calls = 0, hooks = 0, timers = {}, now = 0, layouts = 0}
        local function frame(height)
            local item = {height = height, width = 284, anchors = {}, shown = true, scale = 1, writes = 0}
            function item:GetHeight() return self.height end
            function item:GetWidth() return self.width end
            function item:SetWidth(value) self.width = value; self.writes = self.writes + 1 end
            function item:SetHeight(value) self.height, self.writes = value, self.writes + 1 end
            function item:GetParent() return self.parent end
            function item:SetParent(value) self.parent = value; self.writes = self.writes + 1 end
            function item:GetNumPoints() return #self.anchors end
            function item:GetPoint(index) return unpack(self.anchors[index]) end
            function item:ClearAllPoints() self.anchors = {}; self.writes = self.writes + 1 end
            function item:SetPoint(...)
                local point = {...}
                for index, previous in ipairs(self.anchors) do
                    if previous[1] == point[1] then self.anchors[index] = point; return end
                end
                self.anchors[#self.anchors + 1] = point
                self.writes = self.writes + 1
            end
            function item:GetScale() return self.scale end
            function item:Show() self.shown = true end
            function item:Hide() self.shown = false end
            item.scripts, item.scriptObservers = {}, {}
            function item:HookScript(name, callback)
                self.scriptObservers[name] = self.scriptObservers[name] or {}
                table.insert(self.scriptObservers[name], callback)
            end
            function item:Fire(name, ...)
                if self.scripts[name] then self.scripts[name](self, ...) end
                for _, callback in ipairs(self.scriptObservers[name] or {}) do callback(self, ...) end
            end
            return item
        end
        local ctx = {baseFrame = frame(220), headerFrame = frame(20), questFrame = frame(180),
            profile = {trackerHeaderEnabled = true, TrackerHeight = 1000, trackerHeightRatio = 0.5},
            char = {isTrackerExpanded = true}, base = {isSizing = false}, tracker = {}, quest = {}, header = {}}
        ctx.questFrame.ScrollChildFrame = frame(400)
        ctx.hasQuests = function() return env.hasQuests end
        ctx.quest.PositionTrackedQuestsFrame = function()
            if ctx.profile.trackerHeaderEnabled or (ctx.profile.alwaysShowTracker and not env.hasQuests) then
                if ctx.profile.moveHeaderToBottom then
                    ctx.questFrame:SetPoint("BOTTOMLEFT", ctx.headerFrame, "TOPLEFT", 0, 4)
                else
                    ctx.questFrame:SetPoint("TOPLEFT", ctx.headerFrame, "BOTTOMLEFT", 0, 0)
                end
            elseif ctx.profile.TrackerLocation and ctx.profile.TrackerLocation[1] == "BOTTOMLEFT" then
                ctx.questFrame:SetPoint("BOTTOMLEFT", ctx.baseFrame, "BOTTOMLEFT", 0, 10)
            else
                ctx.questFrame:SetPoint("TOPLEFT", ctx.baseFrame, "TOPLEFT", 0, -10)
            end
        end
        ctx.header.Update = function() end
        ctx.tracker.UpdateHeight = function()
            env.calls = env.calls + 1
            ctx.baseFrame:SetHeight(ctx.char.isTrackerExpanded and env.nativeBase or 17)
            ctx.questFrame:SetHeight(ctx.char.isTrackerExpanded and env.nativeQuest or 17)
        end
        ctx.tracker.UpdateWidth = function()
            local width = ctx.profile.TrackerWidth and ctx.profile.TrackerWidth > 0 and ctx.profile.TrackerWidth or env.nativeWidth
            ctx.baseFrame:SetWidth(width)
            ctx.questFrame:SetWidth(width)
            ctx.questFrame.ScrollChildFrame:SetWidth(width)
        end
        ctx.tracker.UpdateFormatting = function()
            -- Match the real order: header/quest updates precede height and the
            -- positioning function runs again after the native height update.
            ctx.header:Update()
            ctx.tracker:UpdateWidth()
            ctx.questFrame:ClearAllPoints()
            ctx.quest.PositionTrackedQuestsFrame()
            if env.hasQuests then ctx.tracker:UpdateHeight() end
            ctx.questFrame:ClearAllPoints()
            ctx.quest.PositionTrackedQuestsFrame()
        end
        _G.C_Timer = {After = function(delay, callback)
            env.timers[#env.timers + 1] = {due = env.now + delay, callback = callback}
        end}
        function env:nextTimer()
            local index = 1
            for candidate = 2, #self.timers do
                if self.timers[candidate].due < self.timers[index].due then index = candidate end
            end
            local timer = table.remove(self.timers, index)
            if timer then self.now = timer.due; timer.callback() end
        end
        function env:flush()
            local remaining = 20
            while #self.timers > 0 and remaining > 0 do self:nextTimer(); remaining = remaining - 1 end
            equal(#self.timers, 0, "native resize settles without idle polling")
        end
        ctx.base.OnResizeStart = function(_, button)
            if button == "RightButton" then ctx.profile.TrackerWidth, ctx.profile.TrackerHeight = 0, 0; return end
            ctx.base.isSizing, ctx.baseFrame.isSizing = true, true
        end
        ctx.base.OnResizeStop = function()
            ctx.base.isSizing, ctx.baseFrame.isSizing = false, false
            C_Timer.After(0.12, function() ctx.tracker:UpdateFormatting() end)
        end
        ctx.base.OnDragStart = function() ctx.base.isMoving, ctx.baseFrame.isMoving = true, true end
        ctx.base.OnDragStop = function()
            ctx.base.isMoving, ctx.baseFrame.isMoving = false, false
            C_Timer.After(0.12, function() ctx.tracker:UpdateFormatting() end)
        end
        -- Match Initialize: frames retain the original function references,
        -- so a later table-method hook alone cannot observe their mouse-up.
        ctx.baseFrame.sizer = frame(25)
        ctx.baseFrame.sizer.scripts.OnMouseDown = ctx.base.OnResizeStart
        ctx.baseFrame.sizer.scripts.OnMouseUp = ctx.base.OnResizeStop
        _G.hooksecurefunc = function(owner, name, callback)
            local original = owner[name]
            env.hooks = env.hooks + 1
            owner[name] = function(...)
                local result = {original(...)}
                callback(...)
                return unpack(result)
            end
        end
        _G.InCombatLockdown = function() return env.combat end
        _G.GetScreenHeight = function() return 1000 end
        local ns = {Adapter = {}, refreshes = 0}
        ns.Adapter.GetTrackerIntegration = function()
            if env.unavailable then return nil end
            return ctx
        end
        function ns:RequestLayoutRefresh() self.refreshes = self.refreshes + 1; env.layouts = env.layouts + 1 end
        ctx.quest.PositionTrackedQuestsFrame()
        env.widget = frame(60)
        assert(loadfile("TrackerIntegration.lua"))("QuestieZoneCompletion", ns)
        local ok, err = pcall(callback, ns.TrackerIntegration, ctx, env)
        _G.hooksecurefunc, _G.InCombatLockdown, _G.GetScreenHeight = old.hooksecurefunc, old.InCombatLockdown, old.GetScreenHeight
        _G.C_Timer = old.C_Timer
        if not ok then error(err, 0) end
    end

    test("embedded tracker reserves interior space without changing scroll content", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 284)
            equal(ctx.questFrame:GetHeight(), 180)
            equal(ctx.questFrame.ScrollChildFrame:GetHeight(), 400)
            equal(ctx.questFrame.anchors[1][5], -64)
            equal(env.widget.anchors[1][1], "TOPLEFT")
            equal(env.widget.anchors[1][2], ctx.headerFrame)
            equal(env.widget:GetParent(), ctx.baseFrame)
            equal(integration:ShouldShow(), true)
        end)
    end)

    test("embedded tracker respects manual height cap and preserves scrolling range", function()
        withTracker(function(integration, ctx, env)
            ctx.profile.TrackerHeight = 250
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 250)
            equal(ctx.questFrame:GetHeight(), 146)
            equal(ctx.questFrame.ScrollChildFrame:GetHeight(), 400)
        end)
    end)

    test("embedded tracker respects ratio height cap and defers manual sizing", function()
        withTracker(function(integration, ctx, env)
            ctx.profile.TrackerHeight, ctx.profile.trackerHeightRatio = 0, 0.24
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 240)
            equal(ctx.questFrame:GetHeight(), 136)
            ctx.base.isSizing = true
            ctx.tracker:UpdateHeight()
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 180)
        end)
    end)

    test("embedded tracker repaint and native redraw do not accumulate reservation", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            local installed = env.hooks
            for _ = 1, 6 do
                equal(integration:Attach(env.widget, 60), true)
                ctx.tracker:UpdateFormatting()
            end
            equal(ctx.baseFrame:GetHeight(), 284)
            equal(ctx.questFrame:GetHeight(), 180)
            equal(ctx.questFrame.anchors[1][5], -64)
            equal(env.hooks, installed)
        end)
    end)

    test("embedded tracker changes reservation size from the native baseline", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            env.widget.scale = 1.5
            equal(integration:Attach(env.widget, 90), true)
            equal(ctx.baseFrame:GetHeight(), 314)
            equal(ctx.questFrame:GetHeight(), 180)
            equal(ctx.questFrame.anchors[1][5], -94)
            equal(integration:Detach(), true)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame.anchors[1][5], 0)
        end)
    end)

    test("embedded tracker fractional frame rounding still restores native height", function()
        withTracker(function(integration, ctx, env)
            local original = ctx.baseFrame.SetHeight
            ctx.baseFrame.SetHeight = function(self, height)
                original(self, math.floor(height * 1000 + 0.5) / 1000)
            end
            local originalPoint = ctx.questFrame.SetPoint
            ctx.questFrame.SetPoint = function(self, point, relative, relativePoint, x, y)
                originalPoint(self, point, relative, relativePoint, math.floor(x * 1000 + 0.5) / 1000,
                    math.floor(y * 1000 + 0.5) / 1000)
            end
            equal(integration:Attach(env.widget, 60.333333333), true)
            equal(ctx.baseFrame:GetHeight(), 284.333)
            equal(ctx.questFrame.anchors[1][5], -64.333)
            equal(integration:Detach(), true)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame.anchors[1][5], 0)
        end)
    end)

    test("embedded tracker supports bottom and headerless layout changes", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.profile.moveHeaderToBottom = true
            ctx.tracker:UpdateFormatting()
            equal(ctx.questFrame.anchors[1][1], "BOTTOMLEFT")
            equal(ctx.questFrame.anchors[1][5], 68)
            equal(env.widget.anchors[1][5], 4)
            ctx.profile.trackerHeaderEnabled = false
            ctx.profile.TrackerLocation = {"BOTTOMLEFT"}
            env.widget.scale = 2
            ctx.tracker:UpdateFormatting()
            equal(env.widget.anchors[1][2], ctx.baseFrame)
            equal(env.widget.anchors[1][5], 5)
            equal(ctx.questFrame.anchors[1][5], 74)
            ctx.profile.TrackerLocation = nil
            ctx.tracker:UpdateFormatting()
            equal(env.widget.anchors[1][1], "TOPLEFT")
            equal(env.widget.anchors[1][5], -5)
            equal(ctx.questFrame.anchors[1][5], -74)
        end)
    end)

    test("embedded tracker minimize and realistic reexpand retain attachment", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.char.isTrackerExpanded = false
            ctx.tracker:UpdateFormatting()
            equal(integration:ShouldShow(), false)
            equal(env.widget.shown, false)
            equal(ctx.baseFrame:GetHeight(), 17)
            equal(ctx.questFrame:GetHeight(), 17)
            ctx.char.isTrackerExpanded = true
            ctx.tracker:UpdateFormatting()
            equal(integration:ShouldShow(), true)
            equal(env.widget.shown, true)
            equal(ctx.baseFrame:GetHeight(), 284)
            equal(ctx.questFrame:GetHeight(), 180)
        end)
    end)

    test("embedded tracker with no quests stays compact and respects parent visibility", function()
        withTracker(function(integration, ctx, env)
            env.hasQuests, ctx.profile.alwaysShowTracker, ctx.baseFrame.shown = false, true, false
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 104)
            equal(ctx.questFrame:GetHeight(), 1)
            equal(ctx.baseFrame.shown, false)
            equal(ctx.questFrame.ScrollChildFrame:GetHeight(), 400)
            equal(integration:Detach(), true)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 180)
        end)
    end)

    test("embedded tracker detach restores native layout when adapter disappears", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            env.unavailable = true
            equal(integration:Detach(), true)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 180)
            equal(ctx.questFrame.anchors[1][5], 0)
            equal(env.calls, 0)
            ctx.tracker:UpdateFormatting()
            equal(ctx.baseFrame:GetHeight(), 220)
        end)
    end)

    test("embedded tracker unavailable observed context releases geometry safely", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            env.unavailable = true
            equal(pcall(ctx.header.Update, ctx.header), true)
            equal(integration:ShouldShow(), false)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 180)
            equal(ctx.questFrame.anchors[1][5], 0)
            equal(env.widget.shown, false)
        end)
    end)

    test("embedded tracker detach leaves later external geometry intact", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.baseFrame:SetHeight(310)
            ctx.questFrame:SetHeight(170)
            ctx.questFrame:ClearAllPoints()
            ctx.questFrame:SetPoint("TOPLEFT", ctx.baseFrame, "TOPLEFT", 3, -8)
            equal(integration:Detach(), true)
            equal(ctx.baseFrame:GetHeight(), 310)
            equal(ctx.questFrame:GetHeight(), 170)
            equal(ctx.questFrame.anchors[1][5], -8)
        end)
    end)

    test("embedded tracker insufficient space falls back without leaving layout changes", function()
        withTracker(function(integration, ctx, env)
            ctx.profile.TrackerHeight, env.nativeQuest = 220, 30
            ctx.questFrame:SetHeight(30)
            equal(integration:Attach(env.widget, 60), false)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 30)
            equal(ctx.questFrame.anchors[1][5], 0)
            equal(integration:ShouldShow(), false)
        end)
    end)

    test("embedded tracker combat freezes geometry until safe refresh", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            local writes = ctx.questFrame.writes + ctx.baseFrame.writes + env.widget.writes
            env.combat = true
            equal(integration:Attach(env.widget, 90), true)
            equal(integration:Detach(), false)
            equal(ctx.questFrame.writes + ctx.baseFrame.writes + env.widget.writes, writes)
            env.combat = false
            equal(integration:Attach(env.widget, 90), true)
            equal(ctx.baseFrame:GetHeight(), 314)
            equal(integration:Detach(), true)
            equal(ctx.baseFrame:GetHeight(), 220)
        end)
    end)

    test("embedded tracker rejects missing capabilities without installing hooks", function()
        withTracker(function(integration, ctx, env)
            ctx.questFrame.GetPoint = nil
            equal(integration:Attach(env.widget, 60), false)
            equal(env.hooks, 0)
        end)
    end)

    test("embedded tracker rejects a viewport narrower than its usable UI", function()
        withTracker(function(integration, ctx, env)
            env.widget.width = 79
            equal(integration:Attach(env.widget, 60), false)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(env.hooks, 0)
        end)
    end)

    test("embedded tracker minimized narrow header retains hidden attachment", function()
        withTracker(function(integration, ctx, env)
            env.widget.width, ctx.char.isTrackerExpanded = 79, false
            equal(integration:Attach(env.widget, 60), true)
            equal(integration:ShouldShow(), false)
            equal(env.widget.shown, false)
            equal(env.widget:GetParent(), ctx.baseFrame)
            equal(ctx.baseFrame:GetHeight(), 220)
        end)
    end)

    test("embedded tracker frame failures cannot escape native tracker callbacks", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.baseFrame.SetHeight = function() error("changed frame setter") end
            equal(pcall(ctx.header.Update, ctx.header), true)
            equal(integration:ShouldShow(), false)
            equal(type(integration.lastError), "string")
            -- A later compatible frame can still attach; cleanup reset its guard.
            ctx.baseFrame.SetHeight = function(self, value) self.height = value end
            ctx.baseFrame.height, ctx.questFrame.height = 220, 180
            ctx.questFrame:ClearAllPoints()
            ctx.quest.PositionTrackedQuestsFrame()
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 284)
        end)
    end)

    test("embedded tracker first attachment failure rolls back partial frame writes", function()
        withTracker(function(integration, ctx, env)
            local original, attempts = ctx.baseFrame.SetHeight, 0
            ctx.baseFrame.SetHeight = function(self, value)
                attempts = attempts + 1
                if attempts == 1 then error("temporary frame error") end
                original(self, value)
            end
            equal(integration:Attach(env.widget, 60), false)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 180)
            equal(ctx.questFrame.anchors[1][5], 0)
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 284)
        end)
    end)

    test("embedded tracker changed reservation failure restores old and partial geometry", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            local original, attempts = ctx.questFrame.SetHeight, 0
            ctx.questFrame.SetHeight = function(self, value)
                attempts = attempts + 1
                if attempts == 1 then error("temporary viewport error") end
                original(self, value)
            end
            equal(integration:Attach(env.widget, 90), false)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 180)
            equal(ctx.questFrame.anchors[1][5], 0)
        end)
    end)

    test("embedded tracker initial read errors report unavailable instead of escaping", function()
        withTracker(function(integration, ctx, env)
            ctx.questFrame.GetPoint = function() error("changed frame getter") end
            local ok, attached = pcall(integration.Attach, integration, env.widget, 60)
            equal(ok, true)
            equal(attached, false)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(type(integration.lastError), "string")
        end)
    end)

    test("embedded tracker anchor setter failure restores a cleared native anchor", function()
        withTracker(function(integration, ctx, env)
            local original, attempts = ctx.questFrame.SetPoint, 0
            ctx.questFrame.SetPoint = function(self, ...)
                attempts = attempts + 1
                if attempts == 1 then error("temporary anchor setter error") end
                original(self, ...)
            end
            equal(integration:Attach(env.widget, 60), false)
            equal(ctx.questFrame:GetNumPoints(), 1)
            equal(ctx.questFrame.anchors[1][2], ctx.headerFrame)
            equal(ctx.questFrame.anchors[1][5], 0)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame:GetHeight(), 180)
        end)
    end)

    test("embedded tracker never overwrites the mouse size between native resize ticks", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.baseFrame.sizer:Fire("OnMouseDown", "LeftButton")
            equal(integration:IsInteracting(), true)
            for _, size in ipairs({{330, 350}, {390, 420}, {450, 510}}) do
                -- Native mouse sizing happens before the 0.12-second ticker
                -- reads and persists these dimensions into Questie's profile.
                ctx.baseFrame:SetWidth(size[1])
                ctx.baseFrame:SetHeight(size[2])
                local writes = ctx.baseFrame.writes + ctx.questFrame.writes + env.widget.writes
                ctx.header:Update()
                equal(integration:Attach(env.widget, 60), true)
                equal(ctx.baseFrame:GetHeight(), size[2])
                equal(ctx.baseFrame.writes + ctx.questFrame.writes + env.widget.writes, writes)
                ctx.profile.TrackerWidth, ctx.profile.TrackerHeight = ctx.baseFrame:GetWidth(), ctx.baseFrame:GetHeight()
                env.nativeBase, env.nativeQuest = size[2], size[2] - 40
                ctx.tracker:UpdateFormatting()
                equal(ctx.profile.TrackerWidth, size[1])
                equal(ctx.profile.TrackerHeight, size[2])
                equal(ctx.baseFrame:GetHeight(), size[2])
                equal(ctx.questFrame:GetHeight(), size[2] - 40)
                equal(integration:Detach(), false)
            end
            -- Invoke the captured native handler, not the hooked table method.
            ctx.baseFrame.sizer:Fire("OnMouseUp", "LeftButton")
            equal(integration:IsInteracting(), true)
            equal(integration:Attach(env.widget, 60), true)
            env:nextTimer() -- native final formatting at +0.12
            equal(ctx.baseFrame:GetHeight(), 510)
            equal(ctx.questFrame:GetHeight(), 470)
            equal(env.layouts, 0)
            env:nextTimer() -- one recovery repaint at +0.2
            equal(integration:IsInteracting(), false)
            equal(env.layouts, 1)
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 510)
            equal(ctx.questFrame:GetHeight(), 406)
            equal(ctx.baseFrame:GetWidth(), 450)
            equal(ctx.profile.TrackerHeight, 510)
            equal(integration:Detach(), true)
            equal(ctx.questFrame:GetHeight(), 470)
            equal(ctx.questFrame.anchors[1][5], 0)
            equal(#env.timers, 0)
        end)
    end)

    test("embedded tracker defers movement geometry through the native final redraw", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.base.OnDragStart(ctx.baseFrame, "LeftButton")
            ctx.baseFrame:SetHeight(370)
            local writes = ctx.baseFrame.writes + ctx.questFrame.writes + env.widget.writes
            ctx.header:Update()
            equal(integration:Attach(env.widget, 90), true)
            equal(integration:Detach(), false)
            equal(ctx.baseFrame.writes + ctx.questFrame.writes + env.widget.writes, writes)
            env.nativeBase, env.nativeQuest = 300, 260
            ctx.base.OnDragStop(ctx.baseFrame, "LeftButton")
            equal(integration:IsInteracting(), true)
            env:flush()
            equal(env.layouts, 1)
            equal(ctx.baseFrame:GetHeight(), 300)
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetHeight(), 364)
            equal(ctx.questFrame:GetHeight(), 260)
            equal(integration:Detach(), true)
            equal(ctx.baseFrame:GetHeight(), 300)
        end)
    end)

    test("embedded tracker frame interaction flags also pause initial attachment", function()
        withTracker(function(integration, ctx, env)
            ctx.baseFrame.isSizing = true
            equal(integration:IsInteracting(), true)
            equal(integration:Attach(env.widget, 60), false)
            equal(ctx.baseFrame:GetHeight(), 220)
            equal(ctx.questFrame.anchors[1][5], 0)
            equal(env.hooks, 0)
        end)
    end)

    test("embedded tracker sizer reset waits then uses fresh native width and height", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.profile.TrackerWidth, ctx.profile.TrackerHeight = 190, 220
            ctx.baseFrame.sizer:Fire("OnMouseDown", "RightButton")
            equal(ctx.base.isSizing, false)
            equal(ctx.profile.TrackerWidth, 0)
            equal(ctx.profile.TrackerHeight, 0)
            equal(integration:IsInteracting(), true)
            env.nativeWidth, env.nativeBase, env.nativeQuest = 520, 340, 300
            ctx.baseFrame.sizer:Fire("OnMouseUp", "RightButton")
            env:flush()
            equal(env.layouts, 1)
            equal(ctx.baseFrame:GetWidth(), 520)
            equal(ctx.baseFrame:GetHeight(), 340)
            equal(env.calls, 1)
            equal(integration:Attach(env.widget, 60), true)
            equal(ctx.baseFrame:GetWidth(), 520)
            equal(ctx.baseFrame:GetHeight(), 404)
            equal(ctx.questFrame:GetHeight(), 300)
            equal(env.calls, 1, "repaint does not invoke native height reflow")
        end)
    end)

    test("embedded tracker stale stop timers cannot repaint during a newer drag", function()
        withTracker(function(integration, ctx, env)
            equal(integration:Attach(env.widget, 60), true)
            ctx.baseFrame.sizer:Fire("OnMouseDown", "LeftButton")
            ctx.baseFrame.sizer:Fire("OnMouseUp", "LeftButton")
            env.now = 0.05
            ctx.baseFrame.sizer:Fire("OnMouseDown", "LeftButton")
            env:nextTimer()
            env:nextTimer()
            equal(env.layouts, 0)
            equal(integration:IsInteracting(), true)
            env.now = 0.25
            ctx.baseFrame.sizer:Fire("OnMouseUp", "LeftButton")
            env:flush()
            equal(env.layouts, 1)
            equal(integration:IsInteracting(), false)
        end)
    end)
end
