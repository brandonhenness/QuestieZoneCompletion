return function(test, equal)
    local function withDaylight(callback, settings)
        local names = {"DaylightUI", "QuestieZoneCompletion", "CreateFrame", "C_Timer", "GameTooltip", "InCombatLockdown"}
        local old = {}
        for _, name in ipairs(names) do old[name] = _G[name] end
        local env = {timers = {}, events = {}, handles = {}, hooks = 0, queues = 0, requests = 0,
            repaints = 0, selected = true, enabled = true, combat = false, resolves = 0,
            groups = {{name = "The Barrens", quests = {{id = 1}, {id = 2}}}, {name = "Cooking", quests = {{id = 3}}}},
            ids = {[1] = 17, [2] = 17, [3] = -304}, opens = 0, rows = {}, nativeWrites = 0}
        local function object(parent)
            local f = {parent = parent, shown = true, scripts = {}, width = 240, height = 20, scale = 1}
            function f:SetSize(w, h) self:SetWidth(w); self:SetHeight(h) end
            function f:SetWidth(w) if self.native then env.nativeWrites = env.nativeWrites + 1 end; self.width = w end
            function f:SetHeight(h) if self.native then env.nativeWrites = env.nativeWrites + 1 end; self.height = h end
            function f:GetWidth() return self.width end
            function f:GetHeight() return self.height end
            function f:SetScale(value) if self.native then env.nativeWrites = env.nativeWrites + 1 end; self.scale = value end
            function f:GetScale() return self.scale end
            function f:GetEffectiveScale() return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end
            function f:IsShown() return self.shown end
            function f:SetPoint(...) if self.native then env.nativeWrites = env.nativeWrites + 1 end; self.point = {...} end
            function f:ClearAllPoints() if self.native then env.nativeWrites = env.nativeWrites + 1 end; self.point = nil end
            function f:SetAllPoints() end
            function f:SetFont(...) self.font = {...} end
            function f:GetFont() return unpack(self.font or {"Native.ttf", 12, ""}) end
            function f:SetWordWrap(value) self.wordWrap = value end
            function f:SetJustifyH() end
            function f:SetTextColor(...) self.color = {...} end
            function f:SetText(value) self.text = value end
            function f:GetStringWidth() return #(self.text or "") * ((self.font and self.font[2]) or 10) / 2 end
            function f:GetUnboundedStringWidth() return self:GetStringWidth() end
            function f:GetStringHeight()
                local lines = self.wordWrap and math.max(1, math.ceil(self:GetStringWidth() / self.width)) or 1
                return (((self.font and self.font[2]) or 10) + 3) * lines
            end
            function f:SetColorTexture(...) self.color = {...} end
            function f:CreateFontString() return object(self) end
            function f:CreateTexture() return object(self) end
            function f:RegisterForClicks(...) self.clicks = {...} end
            function f:RegisterEvent(name) self.events = self.events or {}; self.events[name] = true end
            function f:EnableMouse(value) self.mouse = value end
            function f:SetScript(name, fn) self.scripts[name] = fn end
            function f:SetShown(value) self.shown = value end
            function f:Show() self.shown = true end
            function f:Hide() self.shown = false end
            function f:GetOwner() return self.owner end
            function f:SetOwner(value) self.owner, self.lines = value, {} end
            function f:AddLine(value) self.lines[#self.lines + 1] = value end
            return f
        end
        _G.CreateFrame = function(_, _, parent) return object(parent) end
        _G.InCombatLockdown = function() return env.combat end
        _G.GameTooltip = object()
        _G.C_Timer = {After = function(delay, fn) env.timers[#env.timers + 1] = {delay = delay, fn = fn} end}
        local ns = {settings = {visible = true, attachToTracker = true, trackerPlacement = "embedded",
            showOverall = false, hideComplete = false, sectionScope = "all", progressMode = "available", scale = 1,
            syncTextSize = true, textSize = 12}}
        for key, value in pairs(settings or {}) do ns.settings[key] = value end
        assert(loadfile("Config.lua"))("QuestieZoneCompletion", ns)
        function ns:RequestRefresh(value) env.requests = env.requests + 1; env.requestValue = value end
        function ns:RequestLayoutRefresh() env.repaints = env.repaints + 1 end
        function ns:Print(message) env.message = message end
        ns.Adapter = {
            ResolveQuestGroup = function(_, ids)
                env.resolves = env.resolves + 1
                local found
                for _, id in ipairs(ids) do
                    local mapped = env.ids[id]
                    if not mapped or found and found ~= mapped then return end
                    found = mapped
                end
                return found
            end,
            OpenJourney = function() env.opens = env.opens + 1; return true end,
        }
        local native = {Layout = {TITLE_X = 18, ZONE_TOP = 2}, Rows = {}, Tracker = {built = true}}
        local mod = {enabled = true, ns = native}
        local tracker = native.Tracker
        tracker.holder, tracker.view, tracker.content = object(), object(), object()
        tracker.holder.native, tracker.view.native, tracker.content.native = true, true, true
        tracker.Wanted = function() return env.selected end
        tracker.Look = function() return {width = env.width or 240, s = env.sizes or {zone = 12, objective = 10}} end
        tracker.Queue = function(a, b) env.queues = env.queues + 1; env.queueArgs = {a, b} end
        tracker.Measure = function(text, size, width)
            if env.measure then return env.measure(text, size, width) end
            return env.measureHeight or 14
        end
        local function originalBuild(snap)
            local list, y = {}, 0
            local function add(kind, key, label, h)
                list[#list + 1] = {kind = kind, key = key, id = key, label = label, h = h, y = y}
                y = y + h
            end
            if not env.noHeader then add("header", "section:quests", "Quests", 32); list[#list].folded = env.foldMain end
            if not env.foldMain then
                for _, g in ipairs(snap.groups) do
                    if not env.flat then
                        add("zone", "zone:" .. g.name, g.name, env.zoneHeight or 20)
                        list[#list].folded = env.folded == g.name
                    end
                    if env.folded ~= g.name then
                        y = y + 3
                        add("quest", "quest:" .. g.quests[1].id, nil, 28)
                    end
                end
            end
            return list, y, env.readyIDs
        end
        native.Layout.Build = originalBuild
        env.originalBuild = originalBuild
        native.Rows.Paint = function(row, b)
            row.native = false -- The native renderer, rather than our module, owns this write.
            row:SetHeight(b.h)
            row.native = true
            row.block = b
            return "native-return"
        end
        native.Rows.Free = function(row) row.block = nil; row.shown = false end
        local api = {major = 1, minor = 17}
        api.IsModuleEnabled = function() return env.enabled end
        api.GetSetting = function() return env.selected end
        api.Font = function() return "DaylightFont.ttf" end
        api.Colors = function() return {LABEL = {0.7, 0.8, 0.9}, TEXT = {0.9, 0.9, 0.9}} end
        local me = {}
        local function install(tbl, name, fn, wrap)
            if env.refuse == name then return false end
            local prior = tbl[name]
            local handle = {tbl = tbl, name = name, prior = prior}
            if wrap then tbl[name] = function(...) return fn(prior, ...) end
            else tbl[name] = function(...) local result = prior(...); fn(...); return result end end
            env.handles[#env.handles + 1] = handle
            env.hooks = env.hooks + 1
            return handle
        end
        me.Wrap = function(tbl, name, fn) return install(tbl, name, fn, true) end
        me.Hook = function(tbl, name, fn) return install(tbl, name, fn, false) end
        me.Unhook = function(handle) handle.tbl[handle.name] = handle.prior; handle.removed = true end
        me.On = function(event, fn) env.events[event] = fn; return {event = event} end
        api.Off = function(handle) env.events[handle.event] = nil end
        api.For = function(owner) env.owner = owner; return me end
        _G.DaylightUI = {API = api, GetModule = function() return mod end}
        _G.QuestieZoneCompletion = ns
        env.api, env.mod, env.native, env.ns, env.object = api, mod, native, ns, object
        function env:flush()
            local timers = self.timers; self.timers = {}
            for _, timer in ipairs(timers) do timer.fn() end
        end
        function env:draw()
            local snap = {groups = self.groups}
            tracker.lastSnap = snap
            local blocks, height, third = native.Layout.Build(snap, {width = self.width or 240, sizes = self.sizes or {zone = 12, objective = 10}},
                tracker.Measure)
            local present = {}
            for _, b in ipairs(blocks) do
                local row = self.rows[b.key]
                if not row then
                    row = object(tracker.content)
                    row.label = object(row); row.label:SetText(b.label or "")
                    row.native = true
                    self.rows[b.key] = row
                end
                present[b.key] = true
                native.Rows.Paint(row, b, tracker.Look(), {inPlace = self.inPlace})
                row.y = b.y
            end
            for key, row in pairs(self.rows) do if not present[key] then native.Rows.Free(row); self.rows[key] = nil end end
            self.blocks, self.height, self.third = blocks, height, third
            tracker.shown = blocks
            return blocks
        end
        function env:render(current, section, overall) return ns.DaylightIntegration:Render(current, section, overall) end
        function env:view(key) return ns.DaylightIntegration.views[self.rows[key]] end
        assert(loadfile("QuestieZoneCompletion_DaylightUI/DaylightIntegration.lua"))("QuestieZoneCompletion_DaylightUI", {})
        local ok, reason = pcall(callback, ns.DaylightIntegration, env, ns)
        for _, name in ipairs(names) do _G[name] = old[name] end
        if not ok then error(reason, 0) end
    end

    local function progress(id, completed)
        return {status = "ready", zoneId = id, zoneName = id == 17 and "The Barrens" or "Cooking", mode = "available",
            completed = completed or 2, total = 10, percent = (completed or 2) * 10, unknown = 0,
            inProgress = 1, available = 7, missingRequirements = 90}
    end

    test("Daylight companion uses main namespace and hooks once", function()
        withDaylight(function(i, e)
            equal(i:Connect(), true)
            equal(i:Connect(), true)
            equal(e.hooks, 3)
            equal(e.owner, "QuestieZoneCompletion_DaylightUI")
            equal(e.ns.DaylightIntegration, i)
        end)
    end)

    test("Daylight layout reserves real headings and preserves return values and native gaps", function()
        withDaylight(function(i, e)
            e.readyIDs = {[1] = true}
            e:render(progress(17), {[17] = progress(17), [-304] = progress(-304)})
            e:draw()
            equal(e.blocks[1].h, 32)
            equal(e.blocks[2].h, 27)
            equal(e.blocks[3].y, 62)
            equal(e.blocks[4].y, 90)
            equal(e.height, 148)
            equal(e.third, e.readyIDs)
            equal(e.nativeWrites, 0, "integration must not resize or reposition native frames")
            equal(#i:GetSections(), 2)
            equal(i:GetSections()[2].groupId, -304)
        end)
    end)

    test("Daylight scope current extends only matching tracked category", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17), [-304] = progress(-304)})
            e:draw()
            equal(e.blocks[2].h, 27)
            equal(e.blocks[4].h, 20)
            e:render(progress(1637), {[17] = progress(17), [-304] = progress(-304)})
            e:draw()
            equal(e.blocks[2].h, 20)
            equal(e.height, 134)
            equal(e:view("zone:The Barrens").frame.shown, false)
        end, {sectionScope = "current"})
    end)

    test("Daylight ambiguous groups and unknown categories do not fabricate progress", function()
        withDaylight(function(i, e)
            e.ids[2] = 12
            e.ids[3] = nil
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            equal(#i:GetSections(), 0)
            equal(e.blocks[2].qzc, nil)
            equal(#i:GetSections(), 0)
            equal(e.height, 134)
        end)
    end)

    test("Daylight collapsed zones preserve native count and bar space", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17), [-304] = progress(-304)})
            e:draw()
            local view = e:view("zone:The Barrens")
            e.folded = "The Barrens"
            e:draw()
            equal(e.blocks[2].folded, true)
            equal(e.blocks[2].h, 20)
            equal(view.frame.shown, false)
            e.folded = nil
            e:draw()
            equal(view.frame.shown, true)
        end)
    end)

    test("Daylight overall occupies existing pinned header after native controls", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            equal(e.blocks[1].key, "section:quests")
            equal(e.blocks[1].h, 54)
            equal(e.blocks[2].y, 54)
            local view = e:view("section:quests")
            equal(view.overall, true)
            equal(view.frame.point[5], -32)
            equal(view.title.text, "Overall progress")
            equal(view.title.font[1], "Native.ttf")
            equal(e.nativeWrites, 0)
            e.foldMain = true
            e:draw()
            equal(#e.blocks, 1)
            equal(e.height, 32)
            equal(view.frame.shown, false)
        end, {showOverall = true})
    end)

    test("Daylight hidden empty and flat native layouts receive no synthetic categories", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e.flat = true
            e:draw()
            equal(#e.blocks, 3)
            equal(e.blocks[2].kind, "quest")
            equal(e.blocks[2].qzc, nil)
            e.groups, e.noHeader = {}, true
            e:draw()
            equal(#e.blocks, 0)
            equal(e.height, 0)
        end, {showOverall = true})
    end)

    test("Daylight unavailable overall has no invented percentage or colored fill", function()
        withDaylight(function(i, e)
            e:render(progress(17), {}, {status = "calculating", mode = "available"})
            e:draw()
            local view = e:view("section:quests")
            equal(view.count.text, "Calculating...")
            equal(view.segments.completed.shown, false)
            equal(view.segments.available.width, 0)
            e:render(progress(17), {}, {status = "incomplete", completed = 2, total = 0, percent = 100, unknown = 2})
            e:draw()
            equal(view.count.text, "\226\128\148")
            equal(view.segments.completed.width, 0)
        end, {showOverall = true})
    end)

    test("Daylight available basis excludes locked future segment", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            local view = e:view("zone:The Barrens")
            equal(view.segments.missingRequirements.width, 0)
            equal(view.segments.missingRequirements.shown, false)
            equal(view.bar.height, 4)
            equal(view.bar.width, 204)
            equal(view.count.text, "2 / 10  20%")
        end)
    end)

    test("Daylight hide complete applies independently to overall and categories", function()
        withDaylight(function(i, e)
            e:render(progress(17, 10), {[17] = progress(17, 10), [-304] = progress(-304)}, progress(0))
            e:draw()
            equal(e.blocks[1].h, 54)
            equal(e.blocks[2].h, 20)
            equal(e.blocks[4].h, 27)
            e:render(progress(17), {[17] = progress(17)}, progress(0, 10))
            e:draw()
            equal(e.blocks[1].h, 32)
            equal(e.blocks[2].h, 27)
        end, {showOverall = true, hideComplete = true})
    end)

    test("Daylight pooled header repaint and free hide original addon children", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            local row, view = e.rows["zone:The Barrens"], e:view("zone:The Barrens")
            equal(view.frame.shown, true)
            e.native.Rows.Free(row)
            equal(view.frame.shown, false)
            local result = e.native.Rows.Paint(row, {key = "zone:Other", kind = "zone", h = 20}, e.native.Tracker.Look())
            equal(result, "native-return")
            equal(view.frame.shown, false)
        end)
    end)

    test("Daylight current untracked leaves native other category bars intact", function()
        withDaylight(function(i, e)
            local org = progress(1637); org.zoneName = "Orgrimmar"
            e:render(org, {[17] = progress(17), [-304] = progress(-304)})
            e:draw()
            equal(e.blocks[2].h, 27)
            equal(e.blocks[4].h, 27)
            equal(i.above, nil)
            equal(e.rows["zone:Orgrimmar"], nil)
        end)
    end)

    test("Daylight data requests coalesce and repeated renders do not queue native loops", function()
        withDaylight(function(i, e)
            e:render(progress(17), {})
            e:draw()
            e:draw()
            equal(#e.timers, 1)
            e:flush()
            equal(e.requests, 1)
            equal(e.requestValue, false)
            e:draw()
            e:flush()
            equal(e.requests, 1)
            local queues = e.queues
            e:render(progress(17), {})
            equal(e.queues, queues)
            e:render(progress(17), {[17] = progress(17)})
            equal(e.queues, queues + 1)
            equal(e.queueArgs[1], false)
            equal(e.queueArgs[2], false)
        end)
    end)

    test("Daylight combat and category drag freeze extension geometry until native settles", function()
        withDaylight(function(i, e, ns)
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            equal(e.blocks[1].h, 32)
            e.combat = true
            ns.settings.showOverall = true
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            equal(e.blocks[1].h, 32)
            equal(e.blocks[2].h, 27)
            e.combat = false
            e.native.Tracker.zoneDrag = {order = {}}
            e:draw()
            equal(e.blocks[1].h, 32)
            e.native.Tracker.zoneDrag = nil
            e:draw()
            equal(e.blocks[1].h, 54)
        end)
    end)

    test("Daylight in-place native paints leave own geometry untouched", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            local view = e:view("zone:The Barrens")
            local width = view.bar.width
            e.inPlace, e.width = true, 360
            e:render(progress(17, 3), {[17] = progress(17, 3)})
            e:draw()
            equal(view.bar.width, width)
            equal(view.count.text, "3 / 10  30%")
            e.inPlace = false
            e:draw()
            equal(view.bar.width, 324)
        end)
    end)

    test("Daylight above mode follows real view and leaves native layout unmodified", function()
        withDaylight(function(i, e)
            equal(e:render(progress(17), {[17] = progress(17)}, progress(0)), true)
            e:draw()
            equal(e.height, 134)
            equal(i.above.parent, e.native.Tracker.holder)
            equal(i.above.point[2], e.native.Tracker.view)
            equal(i.above.height, 44)
            equal(i.aboveViews[1].title.text, "Overall progress")
            equal(i.aboveViews[2].title.text, "The Barrens")
            equal(e.nativeWrites, 0)
        end, {trackerPlacement = "above", showOverall = true})
    end)

    test("Daylight separate mode clears previous slots without hiding native tracker", function()
        withDaylight(function(i, e, ns)
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            local view = e:view("zone:The Barrens")
            ns.settings.attachToTracker = false
            equal(e:render(progress(17), {[17] = progress(17)}, progress(0)), false)
            e:draw()
            equal(view.frame.shown, false)
            equal(e.height, 134)
            equal(e.native.Tracker.holder.shown, true)
        end, {showOverall = true})
    end)

    test("Daylight provider selection rejects disabled and Questie choice", function()
        withDaylight(function(i, e)
            equal(i:IsSelected(), true)
            e.selected = false
            equal(i:IsSelected(), false)
            equal(e:render(progress(17), {}), false)
            e.selected, e.enabled = true, false
            equal(i:IsSelected(), false)
        end)
    end)

    test("Daylight unsupported API owns chosen attached display quietly without mutation", function()
        withDaylight(function(i, e)
            e.api.major = 2
            equal(i:Connect(), false)
            equal(i:IsSelected(), true)
            equal(e:render(progress(17), {[17] = progress(17)}), true)
            e:draw()
            equal(e.hooks, 0)
            equal(e.height, 134)
        end)
    end)

    test("Daylight partial hook refusal rolls back native functions", function()
        withDaylight(function(i, e)
            e.refuse = "Paint"
            equal(i:Connect(), false)
            equal(e.native.Layout.Build, e.originalBuild)
            equal(e.handles[1].removed, true)
            e.refuse = nil
            equal(i:Connect(), true)
            equal(e:render(progress(17), {}), true)
        end)
    end)

    test("Daylight style and setting events repaint through coalesced root paths", function()
        withDaylight(function(i, e)
            i:Connect()
            e.events.StyleChanged()
            equal(e.repaints, 1)
            e.events.SettingChanged("Quests", "width", 300)
            e.events.SettingChanged("InfoPanel", "map.size", 300)
            e:flush()
            equal(e.requests, 1)
            e.events.SettingChanged("Chat", "font", 20)
            e:flush()
            equal(e.requests, 1)
            i:Disconnect()
            equal(e.events.StyleChanged, nil)
            equal(e.native.Layout.Build, e.originalBuild)
        end)
    end)

    test("Daylight bar tooltip explains scope and Journey click respects combat", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            local view = e:view("section:quests")
            view.frame.scripts.OnEnter()
            equal(GameTooltip.text, "Overall progress")
            equal(GameTooltip.lines[1], "Across all Questie categories for this character.")
            view.frame.scripts.OnClick()
            equal(e.opens, 1)
            e.combat = true
            view.frame.scripts.OnClick()
            equal(e.opens, 1)
            equal(e.message, "Open Questie Journey after combat.")
        end, {showOverall = true})
    end)

    test("Daylight config boolean swaps still schedule changed overall geometry", function()
        withDaylight(function(i, e, ns)
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            local before = e.queues
            ns.settings.hideComplete, ns.settings.showOverall = false, true
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            equal(e.queues, before + 1)
            e:draw()
            equal(e.blocks[1].h, 54)
        end, {hideComplete = true, showOverall = false})
    end)

    test("Daylight malformed snapshot and secret or invalid quest ids are ignored", function()
        withDaylight(function(i, e)
            local resolved
            e.ns.Adapter.ResolveQuestGroup = function(_, ids) resolved = ids; return #ids > 0 and 17 or nil end
            DaylightUI.IsSecret = function(value) return value == 999 end
            i:Collect({groups = false})
            equal(#i.sections, 0)
            i:Collect({})
            equal(#i.sections, 0)
            i:Collect({groups = {false, {name = "Bad", quests = false}, {name = "The Barrens", quests = {
                false, {id = 999}, {id = math.huge}, {id = -1}, {id = 1.5}, {id = 1}}}}})
            equal(#resolved, 1)
            equal(resolved[1], 1)
            equal(#i.sections, 1)
        end)
    end)

    test("Daylight own labels follow Quests font slot and global outline settings", function()
        withDaylight(function(i, e)
            e.native.MEDIA = {font = "quests.font"}
            DaylightUI.Style = {DressText = function(label, size, opts)
                label.slot = opts and opts.slot
                label:SetFont("CustomQuests.ttf", size * 1.25, "THICKOUTLINE")
            end}
            e.api.Colors = function() return {VALUE = {0.3, 0.4, 0.5}, TEXT = {1, 1, 1}} end
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            local view = e:view("zone:The Barrens")
            equal(view.count.slot, "quests.font")
            equal(view.count.font[1], "CustomQuests.ttf")
            equal(view.count.font[3], "THICKOUTLINE")
            equal(view.count.color[1], 0.3)
            view.bar.scripts.OnClick()
            equal(e.opens, 1)
        end)
    end)

    test("Daylight above summary hides when native view is hidden", function()
        withDaylight(function(i, e)
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            equal(i.above.shown, true)
            e.native.Tracker.view.shown = false
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            equal(i.above.shown, false)
            equal(e.native.Tracker.holder.shown, true)
        end, {trackerPlacement = "above", showOverall = true})
    end)

    test("Daylight summary reservation follows actual scaled font measurements", function()
        withDaylight(function(i, e)
            e.measureHeight = 30
            DaylightUI.Style = {DressText = function(label, size) label:SetFont("Large.ttf", size * 2, "") end}
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            equal(e.blocks[1].qzc.extraHeight, 70)
            equal(e.blocks[1].h, 102)
            local view = e:view("section:quests")
            equal(view.title.height, 30)
            equal(view.count.shown, true)
            equal(view.count.point[5], -33)
            equal(view.bar.point[5], -63)
            equal(view.bar.height, 4)
        end, {showOverall = true})
    end)

    for _, scale in ipairs({0.6, 1, 1.8}) do
        test("Daylight inside scale " .. scale .. " changes own text and bars within native width", function()
            withDaylight(function(i, e)
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                local zone, overall = e:view("zone:The Barrens"), e:view("section:quests")
                equal(zone.frame:GetScale(), scale)
                equal(overall.frame:GetScale(), scale)
                equal(math.abs(zone.bar.width * scale - 204) < 0.001, true, "native section content width")
                equal(math.abs(overall.bar.width * scale - 204) < 0.001, true, "native summary content width")
                equal(zone.count.font[2] * zone.frame:GetScale(), 12 * scale, "effective own zone-name count size")
                equal(zone.bar.height * zone.frame:GetScale(), 4 * scale, "effective own bar thickness")
                equal(e.blocks[1].qzc.scale, scale)
                local summaryHeight = (scale == 1.8 and 40 or 22) * scale
                equal(math.abs(e.blocks[1].qzc.extraHeight - summaryHeight) < 0.001, true)
                equal(math.abs(overall.frame.point[4] * scale - 18) < 0.001, true, "native left edge")
                equal(math.abs(overall.frame.point[5] * scale + 32) < 0.001, true, "native summary top edge")
                local top = 2 - zone.bar.point[5] * scale
                equal(top >= 20 - 0.001, true, "bar must stay below native heading")
                equal(top >= 2 + 15 * scale - 0.001, true, "bar must stay below scaled zone-name count")
                equal(math.abs(top + 7 * scale - e.blocks[2].h) < 0.001, true, "reserved row bottom")
                equal(e.rows["zone:The Barrens"].label:GetFont(), "Native.ttf")
                equal(e.nativeWrites, 0, "native frames must keep their scale and geometry")
            end, {showOverall = true, scale = scale})
        end)

        test("Daylight above scale " .. scale .. " stacks normalized own summaries", function()
            withDaylight(function(i, e)
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                equal(e.height, 134, "above must not reserve native rows")
                equal(i.above.width, 240)
                local summaryHeight = (scale == 1.8 and 40 or 22) * scale
                equal(math.abs(i.above.height - 2 * summaryHeight) < 0.001, true)
                for _, view in ipairs(i.aboveViews) do
                    equal(view.frame:GetScale(), scale)
                    equal(math.abs(view.frame.width * scale - 240) < 0.001, true)
                    equal(view.title.font[2] * scale, 12 * scale)
                    equal(view.bar.height * scale, 4 * scale)
                end
                equal(math.abs(i.aboveViews[2].frame.point[5] * scale + summaryHeight) < 0.001, true, "second row top")
                equal(i.above:GetScale(), 1, "scale only our child views once")
                equal(e.nativeWrites, 0)
            end, {trackerPlacement = "above", showOverall = true, scale = scale})
        end)
    end

    test("Daylight scale invalidates render key and count fit uses physical text width", function()
        withDaylight(function(i, e, ns)
            e.width = 180
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            local zone = e:view("zone:The Barrens")
            equal(zone.count.shown, true)
            local queues = e.queues
            ns.settings.scale = 1.8
            e:render(progress(17), {[17] = progress(17)})
            equal(e.queues, queues + 1)
            e:draw()
            equal(zone.count.shown, true)
            equal(e.blocks[2].qzc.countBelow, true, "larger synced counts get their own row instead of disappearing")
            equal(zone.count.point[5] < 0, true)
            equal(e.blocks[2].qzc.scale, 1.8)
            equal(math.abs(zone.bar.width * zone.frame:GetScale() - 144) < 0.001, true)
            ns.settings.scale = 0.6
            e:render(progress(17), {[17] = progress(17)})
            e:draw()
            equal(zone.count.shown, true)
            equal(e.nativeWrites, 0)
        end)
    end)

    for _, placement in ipairs({"embedded", "above"}) do
        test("Daylight " .. placement .. " synced counts follow zone-name size independently of objectives", function()
            withDaylight(function(i, e, ns)
                e.width = 560
                e.sizes = {zone = 14, objective = 8}
                DaylightUI.Style = {DressText = function(label, size)
                    label:SetFont("ZoneScaled.ttf", size * 1.5, "OUTLINE")
                end}
                e.measure = function(_, size) return size * 1.5 + 3 end
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                local zone = placement == "above" and i.aboveViews[2] or e:view("zone:The Barrens")
                local overall = placement == "above" and i.aboveViews[1] or e:view("section:quests")
                equal(zone.count.font[2], 21, "zone size receives global font scaling once")
                equal(overall.count.font[2], 21)
                equal(overall.title.font[2], 21)
                local reserved = placement == "above" and i.above.height or e.blocks[1].qzc.extraHeight
                e.sizes.objective = 26
                e.events.SettingChanged("Quests")
                e:flush()
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                equal(zone.count.font[2], 21, "objective-only changes do not resize progress numbers")
                equal(overall.count.font[2], 21)
                equal(placement == "above" and i.above.height or e.blocks[1].qzc.extraHeight, reserved)
                e.sizes.zone = 18
                e.events.StyleChanged()
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                equal(zone.count.font[2], 27)
                equal(overall.count.font[2], 27)
                equal(overall.title.font[2], 27)
                if placement == "embedded" then
                    equal(e.blocks[1].qzc.titleSize, 18)
                    equal(e.blocks[1].qzc.bodySize, 18)
                    equal(e.blocks[2].qzc.bodySize, 18)
                end
                equal(ns.settings.textSize, 12, "sync does not rewrite the independent manual size")
                equal(e.nativeWrites, 0)
            end, {showOverall = true, trackerPlacement = placement})
        end)

        test("Daylight " .. placement .. " missing zone size never falls back to objective size", function()
            withDaylight(function(i, e, ns)
                e.width = 560
                for _, invalid in ipairs({false, "large", 0, 0 / 0, math.huge}) do
                    e.sizes = {zone = invalid, objective = 26}
                    e:render(progress(17), {[17] = progress(17)}, progress(0))
                    e:draw()
                    local zone = placement == "above" and i.aboveViews[2] or e:view("zone:The Barrens")
                    local overall = placement == "above" and i.aboveViews[1] or e:view("section:quests")
                    equal(zone.count.font[2], 12)
                    equal(overall.count.font[2], 12)
                end
                ns.settings.syncTextSize, ns.settings.textSize = false, 28
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                local zone = placement == "above" and i.aboveViews[2] or e:view("zone:The Barrens")
                equal(zone.count.font[2], 28)
                equal(e.nativeWrites, 0)
            end, {showOverall = true, trackerPlacement = placement})
        end)

        test("Daylight " .. placement .. " synced text follows native changes and retains manual size", function()
            withDaylight(function(i, e, ns)
                ns.settings.textSize = 25
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                local zone = placement == "above" and i.aboveViews[2] or e:view("zone:The Barrens")
                local overall = placement == "above" and i.aboveViews[1] or e:view("section:quests")
                equal(zone.count.font[2], 12)
                equal(overall.title.font[2], 12)
                e.sizes = {zone = 22, objective = 18}
                e.events.SettingChanged("Quests")
                e:flush()
                local queued = e.queues
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                equal(e.queues, queued + 1)
                e:draw()
                equal(zone.count.font[2], 22)
                equal(overall.title.font[2], 22)
                if placement == "embedded" then
                    equal(e.blocks[1].qzc.titleSize, 22)
                    equal(e.blocks[2].qzc.bodySize, 22)
                end
                equal(ns.settings.textSize, 25)
                equal(e.nativeWrites, 0)
            end, {showOverall = true, trackerPlacement = placement})
        end)
    end

    test("Daylight manual size and sync changes invalidate layouts without a quest update", function()
        withDaylight(function(i, e, ns)
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            local zone = e:view("zone:The Barrens")
            local queued = e.queues
            ns.settings.syncTextSize, ns.settings.textSize = false, 20
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            equal(e.queues, queued + 1)
            e:draw()
            equal(zone.count.font[2], 20)
            equal(e.blocks[2].qzc.bodySize, 20)
            e.sizes = {zone = 16, objective = 18}
            e:draw()
            equal(zone.count.font[2], 20, "native size must not override manual preference")
            queued = e.queues
            ns.settings.textSize = 27
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            equal(e.queues, queued + 1)
            e:draw()
            equal(zone.count.font[2], 27)
            ns.settings.syncTextSize = true
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            equal(zone.count.font[2], 16)
            ns.settings.syncTextSize = false
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            equal(zone.count.font[2], 27)
            equal(ns.settings.textSize, 27)
            equal(e.nativeWrites, 0)
        end, {showOverall = true})
    end)

    for _, placement in ipairs({"embedded", "above"}) do
        test("Daylight " .. placement .. " large manual counts stay visible on their own reserved row", function()
            for _, size in ipairs({24, 32}) do
                for _, scale in ipairs({0.6, 1, 1.8}) do
                    withDaylight(function(i, e)
                        e.width = 240
                        DaylightUI.Style = {DressText = function(label, nominal)
                            label:SetFont("LargeManual.ttf", nominal * 1.5, "OUTLINE")
                        end}
                        e.measure = function(text, nominal, width)
                            return (nominal * 1.5 + 3)
                                * math.max(1, math.ceil(#text * nominal * 1.5 * 0.5 / width))
                        end
                        e:render(progress(17), {[17] = progress(17)}, progress(0))
                        e:draw()
                        local views
                        if placement == "above" then
                            views = i.aboveViews
                            equal(e.height, 134, "above fallback must not resize native rows")
                        else
                            views = {e:view("zone:The Barrens"), e:view("section:quests")}
                            equal(e.blocks[1].qzc.countBelow, true)
                            equal(e.blocks[2].qzc.countBelow, true)
                            equal(2 - views[1].count.point[5] * scale > 20, true, "count must start below the native heading")
                        end
                        for _, view in ipairs(views) do
                            equal(view.count.shown, true)
                            equal(view.count.text, "2 / 10  20%")
                            equal(view.count.font[2], size * 1.5)
                            equal(view.count.wordWrap, true)
                            equal(view.count.height >= view.count:GetStringHeight() - 0.001, true, "reserve every count line")
                            equal(-view.bar.point[5] >= -view.count.point[5] + view.count:GetStringHeight() - 0.001,
                                true, "wrapped text must finish above the bar")
                            equal(math.abs(view.count.width * scale - (placement == "above" and 240 or 204)) < 0.001,
                                true, "bound count width to tracker content")
                        end
                        equal(e.rows["zone:The Barrens"].label:GetFont(), "Native.ttf")
                        equal(e.nativeWrites, 0)
                    end, {trackerPlacement = placement, showOverall = true, syncTextSize = false, textSize = size, scale = scale})
                end
            end
        end)
    end

    for _, scale in ipairs({0.6, 1, 1.8}) do
        for _, placement in ipairs({"embedded", "above"}) do
            test("Daylight " .. placement .. " manual text at scale " .. scale .. " is measured and globally scaled once", function()
                withDaylight(function(i, e)
                    e.width = 1200 -- Keep these scale-only assertions in the inline layout.
                    e.native.MEDIA = {font = "quests.font"}
                    DaylightUI.Style = {DressText = function(label, size, opts)
                        label.slot = opts and opts.slot
                        label:SetFont("ManualDaylight.ttf", size * 1.5, "THICKOUTLINE")
                    end}
                    local measured = {}
                    e.measure = function(text, size, width)
                        measured[#measured + 1] = size
                        return (size * 1.5 + 3) * math.max(1, math.ceil(#text * size * 1.5 * 0.5 / width))
                    end
                    e:render(progress(17), {[17] = progress(17)}, progress(0))
                    e:draw()
                    local zone, overall
                    if placement == "above" then
                        overall, zone = i.aboveViews[1], i.aboveViews[2]
                        equal(math.abs(i.above.height - 2 * 46 * scale) < 0.001, true)
                        equal(e.height, 134, "above text must not reserve native rows")
                    else
                        zone, overall = e:view("zone:The Barrens"), e:view("section:quests")
                        equal(math.abs(e.blocks[1].qzc.extraHeight - 46 * scale) < 0.001, true)
                        local barTop = 2 - zone.bar.point[5] * scale
                        equal(barTop >= 2 + 39 * scale - 0.001, true, "large count must clear bar")
                        equal(barTop >= 20 - 0.001, true, "native heading must clear bar")
                        equal(math.abs(e.blocks[2].h - barTop - 7 * scale) < 0.001, true)
                    end
                    for _, view in ipairs({zone, overall}) do
                        equal(view.count.font[2], 36)
                        equal(view.count.font[1], "ManualDaylight.ttf")
                        equal(view.count.font[3], "THICKOUTLINE")
                        equal(view.count.slot, "quests.font")
                        equal(math.abs(view.count.font[2] * view.frame:GetScale() - 36 * scale) < 0.001, true)
                        equal(view.count.height >= 39 - 0.001, true)
                    end
                    for _, size in ipairs(measured) do equal(size, 24, "native measure receives nominal font size") end
                    equal(e.rows["zone:The Barrens"].label:GetFont(), "Native.ttf")
                    equal(e.nativeWrites, 0)
                end, {trackerPlacement = placement, showOverall = true, scale = scale, syncTextSize = false, textSize = 24})
            end)
        end
    end

    test("Daylight scale reserves wrapped summary and tall counts with doubled native font size", function()
        withDaylight(function(i, e)
            DaylightUI.Style = {DressText = function(label, size) label:SetFont("Large.ttf", size * 2, "OUTLINE") end}
            local measured = {}
            e.measure = function(text, size, width)
                measured[#measured + 1] = {text = text, size = size, width = width}
                return (size * 2 + 3) * math.max(1, math.ceil(#text * size / width))
            end
            e.zoneHeight = 32
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            local zone, overall = e:view("zone:The Barrens"), e:view("section:quests")
            local titleHeight = (12 * 2 + 3) * 2
            local countTop = titleHeight + 3
            equal(math.abs(overall.frame:GetHeight() * 1.8 - (countTop + titleHeight + 7) * 1.8) < 0.001, true)
            equal(math.abs(-overall.bar.point[5] * 1.8 - (countTop + titleHeight) * 1.8) < 0.001, true)
            equal(math.abs(overall.title.height * 1.8 - titleHeight * 1.8) < 0.001, true)
            equal(overall.count.shown, true, "larger synced counts receive their own row")
            equal(overall.count.point[5], -countTop)
            equal(zone.count.font[2], 24, "preserve native dressed zone-name font before child scaling")
            equal(2 - zone.bar.point[5] * 1.8 >= 2 + 27 * 1.8 - 0.001, true, "bar must clear scaled native-font count")
            equal(math.abs(measured[1].width - 204 / 1.8) < 0.001, true, "measure normalized summary width")
            equal(e.nativeWrites, 0)
        end, {scale = 1.8, showOverall = true})
    end)

    test("Daylight above scale measures wrapped titles in the native font before scaling once", function()
        withDaylight(function(i, e)
            DaylightUI.Style = {DressText = function(label, size) label:SetFont("Large.ttf", size * 2, "THICKOUTLINE") end}
            local widths = {}
            e.measure = function(text, size, width)
                widths[#widths + 1] = width
                return (size * 2 + 3) * math.max(1, math.ceil(#text * size / width))
            end
            e:render(progress(17), {[17] = progress(17)}, progress(0))
            e:draw()
            equal(math.abs(i.above.width - 240) < 0.001, true)
            equal(math.abs(i.above.height - (54 + 3 + 27 + 7) * 1.8 * 2) < 0.001, true)
            for _, view in ipairs(i.aboveViews) do
                equal(view.frame:GetScale(), 1.8)
                equal(view.title.font[2], 24)
                equal(view.title.font[3], "THICKOUTLINE")
                equal(-view.bar.point[5] >= 54 - 0.001, true)
            end
            equal(math.abs(widths[1] - 240 / 1.8) < 0.001, true)
            equal(e.nativeWrites, 0)
        end, {scale = 1.8, trackerPlacement = "above", showOverall = true})
    end)

    for _, mode in ipairs({"combat", "drag"}) do
        test("Daylight " .. mode .. " freezes inside scale and text size during full native paints", function()
            withDaylight(function(i, e, ns)
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                local zone, overall = e:view("zone:The Barrens"), e:view("section:quests")
                local oldWidth, oldHeight = zone.frame.width, overall.frame.height
                if mode == "combat" then e.combat = true else e.native.Tracker.zoneDrag = {} end
                ns.settings.scale = 1.8
                ns.settings.syncTextSize, ns.settings.textSize = false, 24
                e:render(progress(17, 3), {[17] = progress(17, 3)}, progress(0, 3))
                e.inPlace = false
                e:draw()
                equal(zone.frame:GetScale(), 1)
                equal(overall.frame:GetScale(), 1)
                equal(zone.frame.width, oldWidth)
                equal(overall.frame.height, oldHeight)
                equal(e.blocks[1].qzc.scale, 1)
                equal(e.blocks[1].qzc.bodySize, 12)
                equal(e.blocks[1].qzc.countBelow, false)
                equal(e.blocks[1].qzc.extraHeight, 22)
                equal(zone.count.font[2], 12)
                equal(overall.title.font[2], 12)
                equal(zone.count.point[5], 0)
                equal(zone.count.text, "3 / 10  30%")
                e.combat, e.native.Tracker.zoneDrag = false, nil
                e:draw()
                equal(zone.frame:GetScale(), 1.8)
                equal(overall.frame:GetScale(), 1.8)
                equal(e.blocks[1].qzc.scale, 1.8)
                equal(e.blocks[1].qzc.bodySize, 24)
                equal(e.blocks[1].qzc.countBelow, true)
                equal(e.blocks[2].qzc.countBelow, true)
                equal(zone.count.font[2], 24)
                equal(overall.title.font[2], 24)
                equal(zone.count.point[5] < 0, true)
                equal(zone.count.shown, true)
                equal(e.nativeWrites, 0)
            end, {showOverall = true})
        end)

        test("Daylight " .. mode .. " freezes above scale and text size until native settles", function()
            withDaylight(function(i, e, ns)
                e:render(progress(17), {[17] = progress(17)}, progress(0))
                e:draw()
                local oldHeight = i.above.height
                if mode == "combat" then e.combat = true else e.native.Tracker.zoneDrag = {} end
                ns.settings.scale = 1.8
                ns.settings.syncTextSize, ns.settings.textSize = false, 24
                e:render(progress(17, 3), {[17] = progress(17, 3)}, progress(0, 3))
                e:draw()
                equal(i.aboveViews[1].frame:GetScale(), 1)
                equal(i.aboveViews[1].count.font[2], 12)
                equal(i.aboveViews[1].count.point[5], 0)
                equal(i.above.height, oldHeight)
                equal(i.aboveViews[1].count.text, "3 / 10  30%")
                e.combat, e.native.Tracker.zoneDrag = false, nil
                local repaints = e.repaints
                e:draw()
                equal(e.repaints, repaints + 1, "native settled layout requests one above repaint")
                e:draw()
                equal(e.repaints, repaints + 1)
                e:render(progress(17, 3), {[17] = progress(17, 3)}, progress(0, 3))
                equal(i.aboveViews[1].frame:GetScale(), 1.8)
                equal(i.aboveViews[1].count.font[2], 24)
                equal(i.aboveViews[1].count.point[5] < 0, true)
                equal(i.aboveViews[1].count.shown, true)
                equal(math.abs(i.above.height - 230.4) < 0.001, true)
                equal(e.nativeWrites, 0)
            end, {trackerPlacement = "above", showOverall = true})
        end)
    end
end
