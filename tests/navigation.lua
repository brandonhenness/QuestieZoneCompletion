return function(test, equal)
    local function fresh()
        local ns, state = {}, {calls = 0, shown = false, combat = false}
        assert(loadfile("QuestieAdapter.lua"))("QuestieZoneCompletion", ns)
        local journey = {}
        function journey.IsShown() return state.shown end
        function journey.OpenTab(key)
            equal(key, "zone") -- Dot call: the modern entry point has no self argument.
            state.calls = state.calls + 1
            if state.fail then error("Journey opening changed") end
            if not state.blocked then state.shown = true end
            return not state.rejected
        end
        local modules = {QuestieJourney = journey}
        QuestieLoader = {_modules = modules, ImportModule = function(_, key) return modules[key] end}
        Questie = {API = {isReady = true}}
        InCombatLockdown = function() return state.combat end
        state.ns, state.journey = ns, journey
        return state
    end

    test("modern Journey opens its zone view without legacy AceGUI tabs", function()
        local state = fresh()
        equal(state.ns.Adapter:OpenJourney(), true)
        equal(state.calls, 1)
        equal(state.shown, true)
        equal(state.journey.tabGroup, nil)
        equal(state.journey.ToggleJourneyWindow, nil)
    end)

    test("modern Journey selects the zone view again while already open", function()
        local state = fresh()
        state.shown = true
        equal(state.ns.Adapter:OpenJourney(), true)
        equal(state.ns.Adapter:OpenJourney(), true)
        equal(state.calls, 2)
        equal(state.shown, true)
    end)

    test("modern Journey reports blocked rejected and changed opening interfaces", function()
        local state = fresh()
        state.blocked = true
        equal(state.ns.Adapter:OpenJourney(), false)
        equal(state.shown, false)
        state = fresh()
        state.rejected = true
        equal(state.ns.Adapter:OpenJourney(), false)
        state = fresh()
        state.fail = true
        equal(state.ns.Adapter:OpenJourney(), false)
        equal(type(state.ns.Adapter.lastError), "string")
        state = fresh()
        state.journey.IsShown = nil
        equal(state.ns.Adapter:OpenJourney(), false)
        equal(state.calls, 0)
    end)

    test("modern Journey does not open during combat or before Questie is ready", function()
        local state = fresh()
        state.combat = true
        equal(state.ns.Adapter:OpenJourney(), false)
        equal(state.calls, 0)
        state.combat = false
        Questie.API.isReady = false
        equal(state.ns.Adapter:OpenJourney(), false)
        equal(state.calls, 0)
    end)
end
