return function(test, equal)
    local function withCore(callback, options)
        options = options or {}
        local names = {"CreateFrame", "C_Timer", "QuestieZoneCompletionDB", "SlashCmdList",
            "SLASH_QUESTIEZONECOMPLETION1", "print", "QuestieZoneCompletion", "C_AddOns", "InCombatLockdown"}
        local old = {}
        for _, name in ipairs(names) do old[name] = _G[name] end
        local state = {
            time = 0, timers = {}, timerSequence = 0, timerCalls = {}, events = {}, messages = {},
            snapshots = 0, connects = 0, registrations = 0, initialized = 0, created = 0, applied = 0,
            rendered = 0, nativeRegistrations = 0, layoutObservers = 0, status = options.status or "ready",
            overallRequests = 0, overallCancels = 0, overallCallbacks = {}, overallModes = {},
        }
        function state:Advance(target)
            local executed = 0
            while true do
                local nextIndex, nextTimer
                for index, timer in ipairs(self.timers) do
                    if timer.at <= target and (not nextTimer or timer.at < nextTimer.at
                        or (timer.at == nextTimer.at and timer.sequence < nextTimer.sequence)) then
                        nextIndex, nextTimer = index, timer
                    end
                end
                if not nextTimer then break end
                table.remove(self.timers, nextIndex)
                self.time = nextTimer.at
                nextTimer.callback()
                executed = executed + 1
                if executed > 1000 then error("Timer loop did not become idle") end
            end
            self.time = target
        end
        function state:Pending(delay)
            local count = 0
            for _, timer in ipairs(self.timers) do
                if not delay or timer.delay == delay then count = count + 1 end
            end
            return count
        end
        local frame = {}
        function frame:SetScript(name, script) self[name] = script end
        function frame:RegisterEvent(name) state.events[name] = true end
        function state:Event(name, argument) frame.OnEvent(frame, name, argument) end
        _G.CreateFrame = function() return frame end
        _G.C_Timer = {After = function(delay, task)
            state.timerSequence = state.timerSequence + 1
            state.timerCalls[delay] = (state.timerCalls[delay] or 0) + 1
            state.timers[#state.timers + 1] = {
                delay = delay, at = state.time + delay, callback = task, sequence = state.timerSequence,
            }
        end}
        _G.print = function(message) state.messages[#state.messages + 1] = message end
        _G.QuestieZoneCompletionDB = options.saved
        _G.SlashCmdList = {}
        local ns = {}
        ns.Config = {
            Initialize = function(saved)
                state.initialized = state.initialized + 1
                state.savedInput = saved
                return {visible = true, progressMode = options.progressMode or "total"}
            end,
            HandleCommand = function(message) state.command = message end,
            RegisterSettings = function()
                state.nativeRegistrations = state.nativeRegistrations + 1
                return true
            end,
        }
        ns.UI = {
            Create = function() state.created = state.created + 1 end,
            ApplySettings = function() state.applied = state.applied + 1 end,
            Render = function(_, progress, sections, overall)
                state.rendered = state.rendered + 1
                state.lastRendered = progress
                state.lastSections = sections
                state.lastOverall = overall
            end,
        }
        ns.Adapter = {
            ObserveTrackerLayout = function(_, callback)
                if not state.onTrackerLayout then
                    state.layoutObservers = state.layoutObservers + 1
                    state.onTrackerLayout = callback
                end
                return true
            end,
            Connect = function(_, onReady, onUpdate)
                state.connects = state.connects + 1
                if options.connectFailure then return false, "Dependency unavailable." end
                -- Like the real adapter, repeated attempts reuse its one callback registration.
                if state.registrations == 0 then
                    state.registrations = 1
                    state.onReady, state.onUpdate = onReady, onUpdate
                end
                return true
            end,
            Snapshot = function()
                state.snapshots = state.snapshots + 1
                return {status = state.status, message = "Dependency unavailable."}
            end,
        }
        ns.ZoneProgress = {Calculate = function(snapshot, mode)
            state.calculatedMode = mode
            return {status = snapshot.status, marker = state.snapshots}
        end}
        ns.OverallProgress = {
            Request = function(_, mode, onResult)
                state.overallRequests = state.overallRequests + 1
                state.overallModes[#state.overallModes + 1] = mode
                state.overallCallbacks[#state.overallCallbacks + 1] = onResult
            end,
            Cancel = function() state.overallCancels = state.overallCancels + 1 end,
        }
        assert(loadfile("Core.lua"))("QuestieZoneCompletion", ns)
        local ok, reason = pcall(callback, ns, state)
        for _, name in ipairs(names) do _G[name] = old[name] end
        if not ok then error(reason, 0) end
    end

    test("core initializes SavedVariables and slash routing once at its own load event", function()
        local saved = {scale = 1.25}
        withCore(function(ns, state)
            ns:RequestRefresh()
            state:Event("ADDON_LOADED", "UnrelatedAddon")
            equal(state.initialized, 0)
            equal(state:Pending(), 0)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            equal(state.initialized, 1)
            equal(state.savedInput, saved)
            equal(ns.settings, QuestieZoneCompletionDB)
            equal(ns.settings.progressMode, "available")
            equal(state.created, 1)
            equal(state.applied, 1)
            equal(state.nativeRegistrations, 1)
            equal(SLASH_QUESTIEZONECOMPLETION1, "/qzc")
            SlashCmdList.QUESTIEZONECOMPLETION("mode total")
            equal(state.command, "mode total")
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            equal(state.initialized, 1)
            equal(state.nativeRegistrations, 1)
            state:Advance(0.35)
            equal(state.calculatedMode, "available")
            equal(ns.progress, state.lastRendered)
        end, {saved = saved, progressMode = "available"})
    end)

    test("core coalesces event bursts without extending the fixed refresh deadline", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            for _ = 1, 50 do
                state:Event("ZONE_CHANGED")
                ns:RequestRefresh()
                state.onUpdate()
            end
            equal(state:Pending(0.35), 1)
            equal(state.snapshots, 0)
            state:Advance(0.34)
            state:Event("ZONE_CHANGED_NEW_AREA")
            state:Advance(0.35)
            equal(state.snapshots, 1)
            equal(state:Pending(), 0)
            state:Event("QUEST_ACCEPTED", 123)
            state:Advance(0.70)
            equal(state.snapshots, 2)
            state:Advance(100)
            equal(state.snapshots, 2)
            equal(state:Pending(), 0)
        end)
    end)

    test("tracker formatting bursts repaint the widget without rescanning quest data", function()
        withCore(function(ns, state)
            ns:RequestLayoutRefresh()
            equal(state:Pending(), 0)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            state:Advance(0.35)
            equal(state.snapshots, 1)
            equal(state.applied, 1)
            for _ = 1, 100 do state.onTrackerLayout() end
            equal(state:Pending(0.1), 1)
            state:Advance(0.44)
            equal(state.applied, 1)
            state:Advance(0.45)
            equal(state.applied, 2)
            equal(state.snapshots, 1)
            state:Advance(100)
            equal(state:Pending(), 0)
            equal(state.snapshots, 1)
            state:Event("PLAYER_ENTERING_WORLD")
            equal(state.layoutObservers, 1)
        end)
    end)

    test("leaving combat promptly reapplies postponed embedded geometry", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            state:Advance(0.35)
            local applied = state.applied
            state:Event("PLAYER_REGEN_ENABLED")
            equal(state:Pending(0.1), 1)
            state:Advance(0.45)
            equal(state.applied, applied + 1)
            equal(state.snapshots, 1)
        end)
    end)

    test("core counts each requested full group once per data refresh and reuses it on layout", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            ns.settings.attachToTracker, ns.settings.trackerPlacement, ns.settings.sectionScope = true, "embedded", "all"
            local groups = 0
            ns.Adapter.Snapshot = function() return {status = "ready", zoneId = 12} end
            ns.Adapter.GetTrackerSections = function()
                return {{groupId = 12, groupName = "Barrens"}, {groupId = -304, groupName = "Cooking"},
                    {groupId = -304, groupName = "Cooking alias"}, {key = "Unknown"}}
            end
            ns.Adapter.GetGroupSnapshot = function(_, groupId, name)
                groups = groups + 1
                equal(groupId, -304)
                return {status = "ready", zoneId = groupId, zoneName = name}
            end
            ns.ZoneProgress.Calculate = function(snapshot) return snapshot end
            state:Advance(0.35)
            equal(groups, 1)
            equal(ns.sectionProgress[12], ns.progress)
            equal(ns.sectionProgress[-304].zoneName, "Cooking")
            equal(state.lastSections, ns.sectionProgress)
            ns:RequestLayoutRefresh()
            state:Advance(0.45)
            equal(groups, 1)
            ns.settings.sectionScope = "current"
            ns:RequestRefresh()
            state:Advance(0.8)
            equal(groups, 1)
            equal(ns.sectionProgress[-304], nil)
        end)
    end)

    test("DaylightUI sections use shared Questie group snapshots instead of hidden native rows", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            ns.settings.attachToTracker, ns.settings.trackerPlacement, ns.settings.sectionScope = true, "embedded", "all"
            local selected, nativeReads, groups = true, 0, 0
            ns.DaylightIntegration = {
                IsSelected = function() return selected end,
                GetSections = function() return {{groupId = -304, groupName = "Cooking"},
                    {groupId = -304, groupName = "Alias"}, {key = "Unknown"}} end,
            }
            ns.Adapter.GetTrackerSections = function() nativeReads = nativeReads + 1; return {} end
            ns.Adapter.GetGroupSnapshot = function(_, id, name)
                groups = groups + 1
                equal(id, -304)
                return {status = "ready", zoneId = id, zoneName = name}
            end
            ns.ZoneProgress.Calculate = function(snapshot) return snapshot end
            state:Advance(0.35)
            equal(groups, 1)
            equal(nativeReads, 0)
            equal(state.lastSections[-304].zoneName, "Cooking")
            ns:RequestLayoutRefresh()
            state:Advance(0.45)
            equal(groups, 1)
            selected = false
            ns:RequestRefresh(false)
            state:Advance(0.8)
            equal(nativeReads, 1)
            equal(state.lastSections[-304], nil)
        end)
    end)

    test("late DaylightUI core loads settings once and a later Quests module reconnects the tracker", function()
        withCore(function(ns, state)
            local ready, loads, connections, requested, shared = false, 0, 0
            _G.C_AddOns = {
                IsAddOnLoaded = function(name) return name == "DaylightUI", ready end,
                LoadAddOn = function(name)
                    loads, requested, shared = loads + 1, name, QuestieZoneCompletion
                    ns.DaylightIntegration = {Connect = function() connections = connections + 1 end}
                    state:Event("ADDON_LOADED", name)
                    return true
                end,
            }
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            equal(loads, 0, "DaylightUI is still loading")
            ready = true
            state:Event("ADDON_LOADED", "DaylightUI")
            equal(loads, 1)
            equal(requested, "QuestieZoneCompletion_DaylightUI")
            equal(shared, ns)
            equal(connections > 0, true)
            local before = connections
            state:Event("ADDON_LOADED", "DaylightUI_Quests")
            equal(connections > before, true)
            state:Event("PLAYER_ENTERING_WORLD")
            equal(loads, 1)
            equal(#state.messages, 0)
        end)
    end)

    test("DaylightUI settings wait out combat while Blizzard settings and progress remain available", function()
        withCore(function(ns, state)
            local combat, loads, connections = true, 0, 0
            _G.InCombatLockdown = function() return combat end
            _G.C_AddOns = {
                IsAddOnLoaded = function(name) return name == "DaylightUI" end,
                LoadAddOn = function(name)
                    loads = loads + 1
                    ns.DaylightIntegration = {Connect = function() connections = connections + 1 end}
                    state:Event("ADDON_LOADED", name)
                    return true
                end,
            }
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            state:Event("PLAYER_ENTERING_WORLD")
            state:Advance(0.35)
            equal(state.nativeRegistrations, 1)
            equal(state.rendered, 1)
            equal(loads, 0)
            combat = false
            state:Event("PLAYER_REGEN_ENABLED")
            equal(loads, 1)
            equal(connections > 0, true)
            state:Event("PLAYER_REGEN_ENABLED")
            state:Event("PLAYER_ENTERING_WORLD")
            equal(loads, 1)
            equal(#state.messages, 0)
        end)
    end)

    test("disabled DaylightUI companions stay silent and broken installs warn once without blocking startup", function()
        for _, reason in ipairs({"DISABLED", "MISSING", "ERROR"}) do
            withCore(function(_, state)
                local loads = 0
                _G.C_AddOns = {
                    IsAddOnLoaded = function(name) return name == "DaylightUI" end,
                    LoadAddOn = function()
                        loads = loads + 1
                        if reason == "ERROR" then error("companion load failed") end
                        return nil, reason
                    end,
                }
                state:Event("ADDON_LOADED", "QuestieZoneCompletion")
                state:Event("ADDON_LOADED", "DaylightUI_Quests")
                state:Event("PLAYER_ENTERING_WORLD")
                state:Advance(0.35)
                equal(loads, 1)
                equal(#state.messages, reason == "DISABLED" and 0 or 1)
                equal(state.nativeRegistrations, 1)
                equal(state.rendered, 1)
            end)
        end
    end)

    test("a missing DaylightUI core or failed lookup leaves the companion unloaded", function()
        for _, unavailable in ipairs({"ABSENT", "ERROR"}) do
            withCore(function(_, state)
                local loads = 0
                _G.C_AddOns = {
                    IsAddOnLoaded = function()
                        if unavailable == "ERROR" then error("host unavailable") end
                        return false, false
                    end,
                    LoadAddOn = function() loads = loads + 1 end,
                }
                state:Event("ADDON_LOADED", "QuestieZoneCompletion")
                state:Event("PLAYER_ENTERING_WORLD")
                state:Advance(0.35)
                equal(loads, 0)
                equal(#state.messages, 0)
                equal(state.nativeRegistrations, 1)
                equal(state.rendered, 1)
            end)
        end
    end)

    test("overall work is opt-in and completed results repaint without rescanning", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            state:Advance(0.35)
            equal(state.overallRequests, 0)
            ns.settings.showOverall = true
            ns:RequestRefresh()
            equal(ns.overallProgress.status, "calculating")
            state:Advance(0.7)
            equal(state.overallRequests, 1)
            equal(state.lastOverall.status, "calculating")
            local result = {status = "ready", zoneName = "All known quests", completed = 40, total = 100, percent = 40}
            state.overallCallbacks[1](result)
            equal(ns.overallProgress, result)
            local snapshots = state.snapshots
            state:Advance(0.8)
            equal(state.overallRequests, 1)
            equal(state.snapshots, snapshots)
            ns:RequestLayoutRefresh()
            state:Advance(1)
            equal(state.overallRequests, 1)
        end)
    end)

    test("dirty quest events cancel before debounce and stale totals cannot publish", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            ns.settings.showOverall = true
            state:Advance(0.35)
            equal(state.overallRequests, 1)
            local stale = state.overallCallbacks[1]
            state:Event("QUEST_ACCEPTED", 101)
            equal(state.overallCancels, 1)
            equal(ns.overallProgress.status, "calculating")
            state:Event("QUEST_ACCEPTED", 102)
            stale({status = "ready", completed = 999})
            equal(ns.overallProgress.status, "calculating")
            state:Advance(0.7)
            equal(state.overallRequests, 2)
            stale({status = "ready", completed = 999})
            equal(ns.overallProgress.status, "calculating")
            state.overallCallbacks[2]({status = "ready", completed = 10})
            equal(ns.overallProgress.completed, 10)
        end)
    end)

    test("verified objective and location updates do not starve an overall batch", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            ns.settings.showOverall = true
            ns.Adapter.IsObjectiveOnlyUpdate = function(_, index, reason) return index == 1 and reason == "objective" end
            state:Advance(0.35)
            for _ = 1, 10 do state.onUpdate(101, 1, "objective") end
            state:Event("ZONE_CHANGED")
            state:Event("PLAYER_REGEN_ENABLED")
            state:Advance(0.7)
            equal(state.overallRequests, 1)
            equal(state.overallCancels, 0)
            state.overallCallbacks[1]({status = "ready", completed = 10})
            equal(ns.overallProgress.completed, 10)
            state.onUpdate(101, nil, "accepted")
            equal(ns.overallProgress.status, "calculating")
            state:Advance(1.05)
            equal(state.overallRequests, 2)
        end)
    end)

    test("disabling or hiding overall progress cancels work and rejects its callback", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            ns.settings.showOverall = true
            state:Advance(0.35)
            local stale = state.overallCallbacks[1]
            ns.settings.showOverall = false
            ns:RequestRefresh()
            equal(state.overallCancels, 1)
            equal(ns.overallProgress, nil)
            stale({status = "ready"})
            equal(ns.overallProgress, nil)
            state:Advance(0.7)
            equal(state.overallRequests, 1)
            ns.settings.showOverall = true
            ns:RequestRefresh()
            state:Advance(1.05)
            equal(state.overallRequests, 2)
            ns.settings.visible = false
            ns:RequestRefresh()
            equal(state.overallCancels, 2)
            state.overallCallbacks[2]({status = "ready"})
            equal(ns.overallProgress, nil)
            state:Advance(1.4)
            equal(state.overallRequests, 2)
        end)
    end)

    test("overall requests are shared by local refreshes and follow the selected quest-count basis", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            ns.settings.showOverall, ns.settings.progressMode = true, "available"
            state:Advance(0.35)
            equal(state.overallRequests, 1)
            equal(state.overallModes[1], "available")
            ns:RequestRefresh(false)
            ns:RequestRefresh(false)
            state:Advance(0.7)
            equal(state.overallRequests, 1)
            state.overallCallbacks[1]({status = "ready", completed = 5})
            ns:RequestRefresh(false)
            state:Advance(1.05)
            equal(ns.overallProgress.completed, 5)
            equal(state.overallRequests, 1)
        end)
    end)

    test("changing quest-count mode cancels stale overall totals and recalculates the selected basis", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            ns.settings.showOverall, ns.settings.progressMode = true, "available"
            state:Advance(0.35)
            local stale = state.overallCallbacks[1]
            equal(state.overallModes[1], "available")
            ns.settings.progressMode = "total"
            ns:RequestRefresh()
            equal(state.overallCancels, 1)
            equal(ns.overallProgress.mode, "total")
            stale({status = "ready", mode = "available", completed = 50, total = 100})
            equal(ns.overallProgress.status, "calculating")
            state:Advance(0.7)
            equal(state.overallModes[2], "total")
            state.overallCallbacks[2]({status = "ready", mode = "total", completed = 50, total = 200})
            equal(ns.overallProgress.total, 200)
            ns.settings.progressMode = "available"
            -- Even a layout-driven caller cannot reuse the old basis.
            ns:RequestRefresh(false)
            state:Advance(1.05)
            equal(state.overallModes[3], "available")
        end)
    end)

    test("core reconnects on dependency and world events without duplicating initialization", function()
        withCore(function(_, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            state:Event("PLAYER_ENTERING_WORLD")
            state:Event("ADDON_LOADED", "QuestieDB")
            state:Event("ADDON_LOADED", "Questie")
            state:Event("PLAYER_ENTERING_WORLD")
            equal(state.connects, 5)
            equal(state.registrations, 1)
            equal(state.initialized, 1)
            equal(state.created, 1)
            state:Advance(0.35)
            state.onReady()
            state.onUpdate()
            equal(state:Pending(0.35), 1)
            state:Advance(0.70)
            equal(state.snapshots, 2)
        end)
    end)

    test("core bounds startup retries and public readiness resumes an idle addon", function()
        withCore(function(_, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            state:Advance(100)
            equal(state.timerCalls[2], 5)
            equal(state.snapshots, 6)
            equal(state:Pending(), 0)
            state.status = "ready"
            state.onReady()
            state:Advance(100.35)
            equal(state.snapshots, 7)
            equal(state.lastRendered.status, "ready")
            equal(state:Pending(), 0)
        end, {status = "waiting"})
    end)

    test("core schedules one bounded eligibility settle pass for turn-in bursts", function()
        withCore(function(ns, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            state:Advance(0.35)
            for _ = 1, 30 do
                state:Event("QUEST_REMOVED", 123)
                state:Event("QUEST_TURNED_IN", 123)
            end
            equal(state:Pending(0.35), 1)
            equal(state:Pending(2), 1)
            equal(ns.settlePending, true)
            state:Advance(10)
            equal(state.snapshots, 3)
            equal(state.timerCalls[2], 1)
            equal(ns.settlePending, false)
            equal(state:Pending(), 0)
            state:Event("QUEST_TURNED_IN", 456)
            equal(state:Pending(2), 1)
        end)
    end)

    test("core deduplicates warnings and relies on callbacks instead of idle scans", function()
        withCore(function(_, state)
            state:Event("ADDON_LOADED", "QuestieZoneCompletion")
            equal(state.events.QUEST_LOG_UPDATE, nil)
            equal(state.events.ZONE_CHANGED, true)
            equal(state.events.QUEST_ACCEPTED, true)
            equal(state.events.QUEST_TURNED_IN, true)
            equal(state.events.PLAYER_LEVEL_UP, true)
            equal(state.events.SKILL_LINES_CHANGED, true)
            equal(state.events.UPDATE_FACTION, true)
            state:Advance(0.35)
            state:Event("PLAYER_ENTERING_WORLD")
            state:Advance(0.70)
            equal(#state.messages, 1)
            state:Advance(100)
            equal(state.snapshots, 2)
            equal(state:Pending(), 0)
        end, {status = "unavailable", connectFailure = true})
    end)
end
