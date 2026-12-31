return function(test, equal)
    local loadChains = dofile("tests/chain_fixture.lua")
    local function character()
        local done = {}
        local env = setmetatable({
            UnitLevel = function() return 50 end,
            UnitRace = function() return "Human", "Human", 1 end,
            UnitClass = function() return "Rogue", "ROGUE", 4 end,
            UnitFactionGroup = function() return "Alliance" end,
            C_QuestLog = {IsQuestFlaggedCompleted = function(id) return done[id] == true end},
        }, {__index = _G})
        return env, done
    end

    local function fresh(customize)
        local ns = {}
        local env, done = character()
        loadChains(ns, env, nil, customize)
        return ns.ChainModel, env, done, ns.ChainData
    end

    local function deferred()
        local env, ns = character(), {}
        env.Questie = {API = {isReady = false}}
        env.timers, env.refreshes = {}, 0
        env.C_Timer = {After = function(_, callback) table.insert(env.timers, callback) end}
        env.GetLibQuestieDB = function(contract, name)
            equal(contract, 4)
            equal(name, "QuestieZoneCompletion")
            return env.LibQuestieDB
        end
        ns.ChainDock = {RefreshData = function() env.refreshes = env.refreshes + 1 end}
        loadChains(ns, env, {"ChainBrowse"}, 1024, true)
        return ns.ChainData, env, ns.ChainBrowse
    end

    test("Quest Chain waits for Questie and publishes one complete index across multiple frames", function()
        local data, env, browse = deferred()
        equal(data.status, "waiting")
        equal(#env.timers, 0)
        equal(env.refreshes, 0)
        env.Questie.API.isReady = true
        data:connect()
        data:connect()
        local ticks = 0
        while #env.timers > 0 do
            equal(#env.timers, 1)
            equal(data.status, "loading")
            equal(next(data.DB), nil)
            equal(#browse.search({}, {}), 0)
            equal(env.refreshes, 0)
            table.remove(env.timers, 1)()
            ticks = ticks + 1
            assert(ticks < 1024, "quest indexing stalled")
        end
        assert(ticks > 1)
        equal(data.status, "ready")
        equal(#browse.search({query = "Extra quest"}, {}), 1024)
        data:connect()
        equal(env.refreshes, 1)
        equal(#env.timers, 0)
    end)

    test("an absent Questie or incompatible QuestieDB is unavailable instead of waiting indefinitely", function()
        for _, missing in ipairs({"Questie", "QuestieDB"}) do
            local data, env, browse = deferred()
            if missing == "Questie" then env.Questie = false
            else
                env.Questie.API.isReady = true
                env.GetLibQuestieDB = function() return nil end
            end
            data:connect()
            equal(data.status, "unavailable", missing)
            equal(#env.timers, 0)
            equal(next(data.DB), nil)
            equal(#browse.search({}, {}), 0)
        end
    end)

    test("a provider error mid-scan cannot expose a partial chain", function()
        local data, env = deferred()
        env.Questie.API.isReady = true
        data:connect()
        equal(data.status, "loading")
        env.LibQuestieDB.Quest.name = function() error("provider failed") end
        table.remove(env.timers, 1)()
        equal(data.status, "unavailable")
        assert(data.error:find("provider failed", 1, true))
        equal(#env.timers, 0)
        equal(next(data.DB), nil)
        equal(env.refreshes, 1)
    end)

    test("The Videre Elixir has 13 ordered steps and a distinct helper quest", function()
        local m, _, done = fresh()
        done[3844], done[3845], done[3908] = true, true, true
        local log = {[3909] = {complete = false}}
        local list, soft, omitted, _, unlocks = m.buildChain(3909, log)
        equal(table.concat(list, ","), "3844,3845,3908,3909,3912,3913,3914,3941,3942,4084,4005,3961,3962")
        equal(omitted, 0)
        equal(next(soft), nil)
        local xp, copper = 0, 0
        for _, id in ipairs(list) do
            if not m.isDone(id) then
                xp = xp + m.DB[id][m.K.XP]
                copper = copper + m.DB[id][m.K.MONEY]
            end
        end
        equal(xp, 45450)
        equal(copper, 7500)
        local info = m.Info.chainInfo(3844, log, 50)
        equal(info.steps, 13)
        equal(info.done, 3)
        equal(info.logged, true)
        equal(info.nextStep, 3909)
        equal(m.Info.chainZone(3844, info), "Winterspring")
        equal(#unlocks, 1)
        equal(unlocks[1].id, 4041)
        equal(unlocks[1].kind, "helper")
        equal(m.DB[4041][m.K.NAME], m.DB[3909][m.K.NAME])
        equal(m.DB[4041][m.K.GIVER], "Gregan Brewspewer")
        equal(m.questState(4041, {}), "locked")
        equal(m.questState(4041, log), "available")
        done[3909] = true
        equal(m.questState(4041, {}), "closed")
        equal(m.Info.chainInfo(3844, {}, 50).nextStep, 3912)
    end)

    test("selected quest and log states use the Forever quest ID and live progress", function()
        local m, env = fresh()
        local api = env.C_QuestLog
        api.GetSelectedQuest = function() return 3909 end
        api.GetNumQuestLogEntries = function() return 3, 2 end
        api.GetInfo = function(i)
            if i == 1 then return {title = "Feralas", isHeader = true, questID = 100} end
            return {title = "Quest", questID = i == 2 and 3909 or 12}
        end
        api.IsFailed = function(id) return id == 12 end
        api.IsComplete = function() return true end
        api.GetQuestObjectives = function() return {{text = "1/1 Videre Elixir", finished = true}} end
        local log = m.questsInLog()
        equal(m.selectedQuest(), 3909)
        equal(log[100], nil)
        equal(log[3909].index, 2)
        equal(m.questState(3909, log), "turnin")
        equal(m.questState(3912, log), "locked")
        assert(m.blockerLine(3912, "locked", log):find("turn in The Videre Elixir", 1, true))
        assert(m.Info.progress(3909, log)[1]:find("1/1 Videre Elixir", 1, true))
        equal(log[12].failed, true)
        equal(log[12].complete, false)
        equal(m.Info.progress(12, log), nil)
        equal(m.Info.logFull(log), false)
        api.GetNumQuestLogEntries = function() return 47, 40 end
        equal(m.Info.logFull(log), true)
    end)

    test("a live lookup refreshes a titleless quest and discards an abandoned snapshot", function()
        local m, env = fresh()
        local api = env.C_QuestLog
        api.GetNumQuestLogEntries = function() return 2, 1 end
        api.GetInfo = function(i)
            if i == 1 then return {isHeader = true, questID = 361} end
            return {questID = 86577, isComplete = i == 3 and 1 or 0}
        end
        local log = m.questsInLog()
        equal(log[361], nil)
        equal(log[86577].index, 2)
        equal(m.questState(86577, log), "inlog")
        equal(m.logEntry(86577, log[86577]), log[86577])
        api.GetLogIndexForQuestID = function(id) if id == 86577 then return 3 end end
        api.IsOnQuest = function() return false end
        local updated = m.logEntry(86577, log[86577])
        equal(updated.index, 3)
        equal(updated.complete, true)
        equal(updated.failed, false)
        api.GetLogIndexForQuestID = function() return 0 end
        equal(m.logEntry(86577, updated), nil)
        api.IsOnQuest = nil
        equal(m.logEntry(86577, updated), nil)
    end)

    test("active quests without a log index use ID-based status and objectives", function()
        local m, env = fresh()
        local api = env.C_QuestLog
        api.GetLogIndexForQuestID = function() return 0 end
        api.IsOnQuest = function(id) return id == 86577 end
        api.IsComplete = function(id) return id == 86577 end
        local log = {[86577] = m.logEntry(86577, {index = 4})}
        equal(log[86577].index, nil)
        equal(m.questState(86577, log), "turnin")
        env.GetNumQuestLeaderBoards = function() error("missing log index") end
        env.GetQuestLogLeaderBoard = function() error("missing log index") end
        equal(m.Info.progress(86577, log), nil)
        api.GetQuestObjectives = function() return {{text = "8/8 Putrescent Bear Organs", finished = true}} end
        assert(m.Info.progress(86577, log)[1]:find("8/8 Putrescent Bear Organs", 1, true))
        api.GetLogIndexForQuestID = nil
        api.IsFailed = function(id) return id == 86577 end
        local failed = m.logEntry(86577)
        equal(failed.failed, true)
        equal(failed.complete, false)
        equal(m.logEntry(3909, failed), nil)
    end)

    test("legacy quest selection skips headers and unknown quest IDs degrade gracefully", function()
        local m, env = fresh()
        env.C_QuestLog = nil
        env.GetQuestLogSelection = function() return 1 end
        env.GetQuestLogTitle = function(i) return "Test", nil, nil, i == 1, nil, 1, nil, 3909 end
        env.GetNumQuestLogEntries = function() return 2 end
        equal(m.selectedQuest(), nil)
        env.GetQuestLogSelection = function() return 2 end
        equal(m.selectedQuest(), 3909)
        equal(m.questsInLog()[3909].complete, true)
        equal(m.questState(999999, {}), "unknown")
        equal(#m.buildChain(999999), 0)
        equal(m.Info.isStart(999999), false)
    end)

    test("optional lead-ins fold on pickup and do not affect progress or the cached shape", function()
        local m, _, done = fresh()
        local list, soft, _, hidden = m.buildChain(13, {})
        equal(table.concat(list, ","), "109,12,13,14")
        equal(soft[109], true)
        equal(hidden[109], nil)
        local _, _, _, folded = m.buildChain(12, {[12] = {}})
        equal(folded[109], true)
        local shape = m.chainOf(12)
        equal(table.concat(shape.list, ","), "12,13,14")
        equal(m.Info.chainInfo(12, {}, 12).takeNow, true)
        done[12] = true
        equal(m.Info.chainInfo(12, {}, 12).nextStep, 13)
        equal(m.chainOf(12), shape)
        done[13], done[14] = true, true
        equal(m.Info.chainInfo(12, {}, 12).finished, true)
        m.invalidate()
        assert(m.chainOf(12) ~= shape)
    end)

    test("separate prerequisite chains converge at an unlock without inflating the step count", function()
        local m, _, done = fresh()
        local list, _, _, _, unlocks = m.buildChain(351)
        equal(table.concat(list, ","), "351,648")
        equal(unlocks[1].id, 3721)
        equal(unlocks[1].kind, "needs")
        done[648], done[836] = true, true
        equal(m.questState(3721, {}), "locked")
        done[2767] = true
        equal(m.questState(3721, {}), "available")
        equal(m.Info.chainInfo(351, {}, 48).takeNow, false)
        assert(m.Info.ITEM[351])
    end)

    test("character masks distinguish faction, class, race and both Skyborne variants", function()
        local m, env, done = fresh()
        equal(m.usable(3102), true)
        equal(m.usable(92597), false)
        equal(m.usable(788), false)
        env.UnitRace = function() return "Skyborne", "Skyborne", 95 end
        m.init()
        equal(m.usable(3102), false)
        equal(m.usable(92597), true)
        env.UnitRace = function() return "Skyborne", "Skyborne", 96 end
        env.UnitFactionGroup = function() return "Horde" end
        m.init()
        equal(m.usable(92514), true)
        equal(m.usable(92597), false)
        equal(m.usable(1502), false)
        env.UnitClass = function() return "Warrior", "WARRIOR", 1 end
        m.init()
        equal(m.usable(1502), true)
        equal(m.questState(1502, {}), "locked")
        done[1819] = true
        equal(m.questState(1502, {}), "available")
    end)

    test("requirements distinguish unknown skills, reputation, level and exclusive choices", function()
        local m, env, done = fresh()
        equal(m.Req.unsure(90, {}), "Cooking 50")
        equal(m.Info.chainInfo(90, {}, 25).takeNow, false)
        env.GetProfessions = function() return 1 end
        env.GetProfessionInfo = function() return "Cooking", nil, 49, nil, nil, nil, 185 end
        equal(m.questState(90, {}), "locked")
        env.GetProfessionInfo = function() return "Cooking", nil, 50, nil, nil, nil, 185 end
        equal(m.questState(90, {}), "available")
        equal(m.questState(282, {[287] = {}}), "closed")
        equal(m.questState(8166, {}), "closed")
        done[1367] = true
        equal(m.questState(1369, {}), "locked")
        env.C_Reputation = {GetFactionDataByID = function() return {name = "Magram", currentStanding = 3000} end}
        equal(m.questState(1369, {}), "available")
        env.UnitLevel = function() return 8 end
        equal(m.questState(12, {}), "lowlevel")
        assert(m.Req.lines(12, "lowlevel", {})[1]:find("Level 9", 1, true))
        equal(m.Info.minText(96337), "48")
    end)

    test("reward hints and encounter details combine QuestieDB with supplemental gear", function()
        local m = fresh()
        equal(m.bestFor(14), 1480)
        assert(m.itemScore(1480) > 0)
        equal(m.ITEMS[1480][m.K.I_NAME], "Fist of the People's Militia")
        equal(m.Info.dropText(208), "90%")
        assert(m.Info.mobLevels(208):find("elite", 1, true))
        assert(m.Info.dungeonTag(96337):find("Alcaz Prison", 1, true))
        assert(m.Info.repText(12):find("Stormwind +100", 1, true))
        equal(m.Entrance["Blackrock Depths"][1], "Searing Gorge")
    end)

    test("the installed database supplies changed text, XP, minimum levels and new steps", function()
        local m, _, _, data = fresh(function(quests, xp)
            quests[3909].name = "Updated title"
            quests[3909].objectivesText = {"First part.", "", "Second part."}
            xp[3909][2] = 6123
            quests[200001] = {name = "A new beginning", preQuestSingle = {3962}, questLevel = 53, requiredLevel = 0}
        end)
        local q = m.DB[3909]
        equal(q[m.K.NAME], "Updated title")
        equal(q[m.K.XP], 6123)
        data:details(3909)
        assert(m.objectiveText(q):find("First part%..+Second part%."))
        equal(m.Info.minText(200001), "about 48")
        local list = m.buildChain(3909, {})
        equal(list[14], 200001)
    end)

    test("supplemental data never restores quests removed from the installed database", function()
        local m = fresh(function(quests)
            quests[9], quests[109], quests[4041] = nil, nil, nil
        end)
        equal(m.DB[9], nil) -- still has reward groups and item links
        equal(m.DB[109], nil) -- still an optional introduction in the hints
        equal(m.DB[4041], nil) -- still listed in the parent's childQuests
        equal(table.concat(m.buildChain(12), ","), "12,13,14")
        local _, _, _, _, unlocks = m.buildChain(3909)
        equal(#unlocks, 0)
    end)

    test("only positive group requirements can credit an exclusive alternative", function()
        local m, _, done = fresh(function(quests)
            quests[9].exclusiveTo = {12}
            quests[16].preQuestGroup = {9}
            quests[56].preQuestGroup = {-9}
        end)
        done[12] = true
        equal(m.questState(16, {}), "available")
        equal(m.questState(56, {}), "locked")
        assert(m.blockerLine(56, "locked", {}):find("The Killing Fields", 1, true))
        done[9] = true
        equal(m.questState(56, {}), "available")
    end)

    test("a QuestieDB closure does not create a prerequisite or an extra chain step", function()
        local m = fresh(function(quests)
            quests[9].nextQuestInChain = 12
        end)
        equal(#m.buildChain(9), 1)
        equal(m.questState(12, {}), "available")
        equal(m.questState(9, {[12] = {}}), "closed")
    end)

    test("every database quest is reachable exactly once including chains longer than 40 steps", function()
        local m, env = fresh(function(quests)
            for id = 200001, 200050 do
                quests[id] = {name = "New quest " .. id, requiredLevel = 10, questLevel = 15,
                    preQuestSingle = id > 200001 and {id - 1} or nil}
            end
        end)
        for _, id in ipairs(env.LibQuestieDB.Quest.GetAllIds()) do
            local list, seen = m.buildChain(id), {}
            for _, step in ipairs(list) do
                assert(m.DB[step] and not seen[step], "Invalid step for quest " .. id)
                seen[step] = true
            end
            assert(seen[id], "Missing selected quest " .. id)
        end
        local chain = m.buildChain(200025)
        equal(#chain, 50)
        equal(chain[1], 200001)
        equal(chain[50], 200050)
    end)
end
