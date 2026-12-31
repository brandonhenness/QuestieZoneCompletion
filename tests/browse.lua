return function(test, equal)
    local function fresh()
        local ns, state = {}, {level = 26, done = {}, zone = "Duskwood"}
        local env = setmetatable({
            UnitFactionGroup = function() return "Alliance" end,
            UnitClass = function() return "Mage", "MAGE", 8 end,
            UnitRace = function() return "Human", "Human", 1 end,
            UnitLevel = function() return state.level end,
            GetRealZoneText = function() return state.zone end,
            IsInInstance = function() return state.inside end,
            GetQuestDifficultyColor = false,
            C_QuestLog = {IsQuestFlaggedCompleted = function(id) return state.done[id] end},
        }, {__index = _G})
        for _, file in ipairs({"ChainData", "ChainModel", "ChainBrowse"}) do
            setfenv(assert(loadfile(file .. ".lua")), env)("QuestieZoneCompletion", ns)
        end
        ns.ChainModel.init()
        return ns.ChainBrowse, state
    end

    local function find(rows, id)
        for _, row in ipairs(rows) do if row.id == id then return row end end
    end

    test("chain search finds later steps globally and separates duplicate titles", function()
        local B, state = fresh()
        state.done = {[3844] = true, [3845] = true, [3908] = true}
        local log = {[3909] = {}}
        local opts = {query = "  ViDeRe ", zones = {Duskwood = true}}
        local rows = B.search(opts, log)
        equal(find(rows, 4041).zone, "Feralas")
        opts.chains = true
        rows = B.search(opts, log)
        equal(#rows, 1)
        equal(rows[1].id, 3909)
        equal(rows[1].info.done, 3)
        equal(rows[1].info.logged, true)
        equal(#B.search({query = "[.*"}, log), 0)
        equal(find(B.search({query = "Westfall"}, log), 9).id, 9)
    end)

    test("zone and all-zone results open the logged step without changing explicit search hits", function()
        local B, state = fresh()
        state.done = {[3844] = true, [3845] = true, [3908] = true}
        local log = {[3909] = {complete = true}}
        local opts = {zones = {Winterspring = true}, query = "  ", near = true, chains = true, unfinished = true}
        local rows = B.search(opts, log)
        local current = find(rows, 3909)
        equal(current.zone, "Winterspring")
        equal(current.info.nextStep, 3909)
        equal(current.info.done, 3)
        equal(current.info.steps, 13)
        equal(current.info.c.list[1], 3844)
        equal(find(rows, 3844), nil)
        equal(B.search(opts, log), rows)
        local all = B.search({}, log)
        equal(find(all, 3909).info, current.info)
        equal(find(all, 3844), nil)
        local starter = B.search({query = "It's a Secret to Everybody"}, log)
        equal(find(starter, 3844).info, current.info)
        equal(find(starter, 3909), nil)
        equal(find(B.search({query = "Meet at the Grave"}, log), 3912).id, 3912)
        equal(find(B.search({zones = opts.zones}, {}), 3844).info.logged, false)
    end)

    test("a chain follows its next pickup between zones without duplicate rows", function()
        local B, state = fresh()
        equal(B.currentZone(), "Duskwood")
        local one = {zones = {[B.currentZone()] = true}}
        local initial = B.search(one, {})
        equal(find(initial, 66).zone, "Duskwood")
        equal(B.search(one, {}), initial)
        state.done = {[66] = true, [67] = true}
        B.invalidate()
        equal(find(B.search(one, {}), 66), nil)
        one.zones.Westfall = true
        local rows = B.search(one, {})
        equal(find(rows, 66).zone, "Westfall")
        equal(find(rows, 66).info.nextStep, 68)
        equal(find(rows, 5).zone, "Duskwood")
        equal(find(rows, 9).zone, "Westfall")
        local count = 0
        for _, entry in ipairs(rows) do if entry.id == 66 then count = count + 1 end end
        equal(count, 1)
    end)

    test("chain filters honor class gear on later steps, rarity, level, log and completion", function()
        local B, state = fresh()
        local opts = {query = "Stalvan", gear = true, near = true}
        equal(#B.search(opts, {}), 1)
        opts.gear = {[3] = true, [4] = true}
        equal(#B.search(opts, {}), 0)
        opts.gear[2] = true
        equal(B.search(opts, {})[1].id, 66)
        state.level = 60
        equal(#B.search(opts, {}), 0)
        equal(#B.search(opts, {[66] = {}}), 1)
        state.done[9] = true
        equal(#B.search({query = "The Killing Fields", unfinished = true}, {}), 0)
        equal(B.search({query = "The Killing Fields"}, {})[1].info.finished, true)
    end)

    test("dungeons include outside starters and prioritize the logged quest on a branch", function()
        local B, state = fresh()
        state.inside, state.zone = true, "Deadmines"
        equal(B.currentZone(), "The Deadmines")
        equal(B.instanceName("Dire Maul - East"), "Dire Maul")
        equal(B.instanceName("Stormwind Stockades"), "The Stockade")
        equal(B.instanceName("Duskwood"), nil)
        equal(#B.search({zones = {["Ahn'Qiraj Temple"] = true}}, {}) > 0, true)
        local opts = {zones = {[B.currentZone()] = true}}
        equal(find(B.search(opts, {}), 65).zone, "Westfall")
        local rows = B.search(opts, {[166] = {}})
        equal(rows[1].id, 166)
        equal(find(rows, 65), nil)
        equal(find(rows, 167).zone, "Stormwind City")
    end)

    test("zone counts agree with pickup rows and reuse unchanged progress", function()
        local B = fresh()
        local zones = B.zones({})
        equal(B.zones({}), zones)
        local seen = {}
        for i, zone in ipairs(zones) do
            if i > 1 then equal(zones[i - 1].count >= zone.count, true) end
            local count = 0
            for _, entry in ipairs(B.search({zones = {[zone.name] = true}}, {})) do
                if entry.info.takeNow then count = count + 1 end
            end
            equal(zone.count, count, zone.name)
            seen[zone.name] = zone
        end
        equal(seen["The Deadmines"].dungeon, true)
        equal(seen.Duskwood.dungeon, false)
        equal(seen.Duskwood.low <= seen.Duskwood.high, true)
        equal(seen.Duskwood.mobLow <= seen.Duskwood.mobHigh, true)
        equal(B.zones({[66] = {}}) == zones, false)
    end)
end
