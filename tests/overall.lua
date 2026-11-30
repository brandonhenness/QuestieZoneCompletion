return function(test, equal)
    local function withOverall(size, callback)
        local oldTimer = C_Timer
        local env = {ids = {}, token = {}, records = {}, queue = {}, batches = {}, results = {}, reads = 0}
        for id = 1, size do
            env.ids[id] = id
            env.records[id] = {id = id, eligible = true, completed = id % 2 == 0, inProgress = id % 2 ~= 0}
        end
        C_Timer = {After = function(delay, work) env.queue[#env.queue + 1] = {delay = delay, callback = work} end}
        local ns = {Adapter = {}}
        ns.Adapter.GetKnownQuestIds = function()
            env.reads = env.reads + 1
            if env.failure then return nil, env.failure end
            return env.ids, env.token
        end
        ns.Adapter.GetQuestSnapshot = function(_, ids, name)
            local copied, quests = {}, {}
            for index, id in ipairs(ids) do copied[index], quests[index] = id, env.records[id] end
            env.batches[#env.batches + 1] = copied
            if env.onBatch then env.onBatch(#env.batches) end
            if env.batchFailure then return env.batchFailure end
            if env.omitRecord then table.remove(quests) end
            return {status = "ready", zoneName = name, quests = quests}
        end
        assert(loadfile("ZoneProgress.lua"))("QuestieZoneCompletion", ns)
        assert(loadfile("OverallProgress.lua"))("QuestieZoneCompletion", ns)
        function env:receive(result) self.results[#self.results + 1] = result end
        function env:request(mode) return ns.OverallProgress:Request(mode or "total", function(result) self:receive(result) end) end
        function env:tick()
            local timer = table.remove(self.queue, 1)
            if timer then timer.callback() end
            return timer
        end
        function env:flush()
            local limit = 100
            while #self.queue > 0 and limit > 0 do self:tick(); limit = limit - 1 end
            if #self.queue > 0 then error("Overall work did not finish") end
        end
        local ok, err = pcall(callback, ns, env)
        C_Timer = oldTimer
        if not ok then error(err, 0) end
    end

    test("overall work yields between bounded batches and publishes one summed count", function()
        withOverall(250, function(ns, env)
            equal(env:request(), true)
            equal(#env.batches, 0)
            equal(#env.queue, 1)
            equal(env.queue[1].delay > 0, true)
            env:tick()
            equal(#env.batches[1], 100)
            equal(#env.results, 0)
            equal(#env.queue, 1)
            env:flush()
            equal(#env.batches, 3)
            equal(#env.batches[3], 50)
            equal(#env.results, 1)
            local result = env.results[1]
            equal(result.status, "ready")
            equal(result.completed, 125)
            equal(result.total, 250)
            equal(result.percent, 50)
            equal(result.knownQuests, 250)
            equal(result.scope, "overall")
            equal(ns.OverallProgress.result, result)
            equal(#env.queue, 0)
        end)
    end)

    test("overall denominators combine counts rather than averaging batch percentages", function()
        withOverall(101, function(ns, env)
            for id = 1, 100 do env.records[id].completed = true end
            env.records[101].completed = false
            env:request()
            env:flush()
            equal(env.results[1].completed, 100)
            equal(env.results[1].total, 101)
            equal(env.results[1].percent, 100 * 100 / 101)
        end)
    end)

    test("overall supports total scope independently from currently available mode", function()
        withOverall(3, function(ns, env)
            env.records[1] = {id = 1, eligible = true, completed = true}
            env.records[2] = {id = 2, eligible = true, completed = false, missingRequirements = true}
            env.records[3] = {id = 3, eligible = true, completed = false}
            env:request("total")
            env:flush()
            equal(env.results[1].total, 3)
            equal(env.results[1].missingRequirements, 1)
            env:request("available")
            env:flush()
            equal(env.results[2].total, 2)
            equal(env.results[2].completed, 1)
            equal(env.results[2].percent, 50)
        end)
    end)

    test("overall strict unknown data suppresses a precise percentage across all batches", function()
        withOverall(201, function(ns, env)
            env.records[201] = {id = 201, unknown = true}
            env:request()
            env:flush()
            equal(env.results[1].status, "incomplete")
            equal(env.results[1].unknown, 1)
            equal(env.results[1].percent, nil)
            equal(env.results[1].processedQuests, 201)
        end)
    end)

    test("overall exclusions do not turn an empty batch into global incomplete data", function()
        withOverall(101, function(ns, env)
            for id = 1, 100 do env.records[id] = {id = id, repeatable = true} end
            env.records[101] = {id = 101, eligible = true, completed = true}
            env:request()
            env:flush()
            equal(env.results[1].status, "ready")
            equal(env.results[1].total, 1)
            equal(env.results[1].completed, 1)
            equal(env.results[1].repeatable, 100)
            equal(env.results[1].percent, 100)
        end)
    end)

    test("overall rapid requests share a pending timer and keep only the latest callback", function()
        withOverall(150, function(ns, env)
            local stale = 0
            for _ = 1, 10 do ns.OverallProgress:Request("total", function() stale = stale + 1 end) end
            env:request("available")
            equal(#env.queue, 1)
            env:flush()
            equal(stale, 0)
            equal(#env.results, 1)
            equal(env.results[1].mode, "available")
            equal(#env.batches, 2)
        end)
    end)

    test("overall cancellation before startup performs no classification or idle polling", function()
        withOverall(250, function(ns, env)
            env:request()
            ns.OverallProgress:Cancel()
            env:flush()
            equal(#env.batches, 0)
            equal(#env.results, 0)
            equal(env.reads, 0)
            equal(#env.queue, 0)
            equal(ns.OverallProgress.result, nil)
        end)
    end)

    test("overall cancellation during work discards all partial progress", function()
        withOverall(250, function(ns, env)
            env:request()
            env:tick()
            equal(#env.batches, 1)
            ns.OverallProgress:Cancel()
            env:flush()
            equal(#env.batches, 1)
            equal(#env.results, 0)
            equal(#env.queue, 0)
        end)
    end)

    test("overall character-state invalidation restarts all batches with fresh completion flags", function()
        withOverall(250, function(ns, env)
            env:request()
            env:tick()
            ns.OverallProgress:Cancel()
            for _, record in ipairs(env.records) do record.completed = true end
            env:request()
            equal(#env.queue, 1)
            env:flush()
            equal(#env.results, 1)
            equal(env.results[1].completed, 250)
            equal(env.results[1].percent, 100)
            equal(#env.batches, 4)
        end)
    end)

    test("overall reentrant invalidation cannot publish a just-finished stale batch", function()
        withOverall(50, function(ns, env)
            env.onBatch = function()
                env.onBatch = nil
                ns.OverallProgress:Cancel()
                for _, record in ipairs(env.records) do record.completed = true end
                env:request()
            end
            env:request()
            env:flush()
            equal(#env.results, 1)
            equal(env.results[1].completed, 50)
            equal(#env.batches, 2)
        end)
    end)

    test("overall Journey-map replacement restarts the union without mixing old counts", function()
        withOverall(250, function(ns, env)
            env:request()
            env:tick()
            env.ids, env.token = {2, 4}, {}
            env:flush()
            equal(#env.results, 1)
            equal(env.results[1].knownQuests, 2)
            equal(env.results[1].completed, 2)
            equal(env.results[1].total, 2)
        end)
    end)

    test("overall source replacement within final classification cannot publish its stale union", function()
        withOverall(2, function(ns, env)
            env.onBatch = function()
                env.onBatch = nil
                env.ids, env.token = {2}, {}
            end
            env:request()
            env:flush()
            equal(#env.results, 1)
            equal(env.results[1].knownQuests, 1)
            equal(env.results[1].completed, 1)
        end)
    end)

    test("overall repeatedly changing source finishes honestly rather than polling forever", function()
        withOverall(1, function(ns, env)
            env.onBatch = function() env.token = {} end
            env:request()
            env:flush()
            equal(#env.results, 1)
            equal(env.results[1].status, "incomplete")
            equal(env.results[1].percent, nil)
            equal(#env.batches, 4)
            equal(#env.queue, 0)
        end)
    end)

    test("overall unavailable later batch cannot expose a partial denominator", function()
        withOverall(250, function(ns, env)
            env:request()
            env:tick()
            env.batchFailure = {status = "unavailable", message = "Data changed"}
            env:flush()
            equal(#env.results, 1)
            equal(env.results[1].status, "unavailable")
            equal(env.results[1].total, nil)
            equal(env.results[1].completed, nil)
            equal(env.results[1].percent, nil)
        end)
    end)

    test("overall missing batch members cannot silently shrink the denominator", function()
        withOverall(10, function(ns, env)
            env.omitRecord = true
            env:request()
            env:flush()
            equal(env.results[1].status, "incomplete")
            equal(env.results[1].total, nil)
            equal(env.results[1].percent, nil)
        end)
    end)

    test("overall empty known data never reports complete or schedules idle work", function()
        withOverall(0, function(ns, env)
            env:request()
            env:flush()
            equal(#env.batches, 0)
            equal(env.results[1].status, "incomplete")
            equal(env.results[1].total, 0)
            equal(env.results[1].percent, nil)
            equal(#env.queue, 0)
        end)
    end)

    test("overall dependency failure and throwing result callbacks remain contained", function()
        withOverall(10, function(ns, env)
            env.failure = {status = "waiting", message = "Not ready"}
            env:request()
            env:flush()
            equal(env.results[1].status, "waiting")
            equal(#env.batches, 0)
            env.failure = nil
            ns.OverallProgress:Request("total", function() error("consumer changed") end)
            env:flush()
            equal(type(ns.OverallProgress.lastError), "string")
            equal(#env.queue, 0)
        end)
    end)

    test("overall throwing data providers finish unavailable without idle retries", function()
        withOverall(10, function(ns, env)
            ns.Adapter.GetQuestSnapshot = function() error("changed Questie reader") end
            env:request()
            env:flush()
            equal(env.results[1].status, "unavailable")
            equal(env.results[1].total, nil)
            equal(env.results[1].percent, nil)
            equal(#env.queue, 0)
        end)
    end)

    test("overall stale provider exceptions cannot fail a replacement request", function()
        withOverall(10, function(ns, env)
            local original = ns.Adapter.GetQuestSnapshot
            ns.Adapter.GetQuestSnapshot = function(...)
                ns.Adapter.GetQuestSnapshot = original
                env:request()
                error("stale request failed during replacement")
            end
            env:request()
            env:flush()
            equal(#env.results, 1)
            equal(env.results[1].status, "ready")
            equal(env.results[1].total, 10)
        end)
    end)

    test("overall missing or failing timer reports scheduling unavailability once", function()
        withOverall(10, function(ns, env)
            C_Timer = nil
            env:request()
            equal(#env.results, 1)
            equal(env.results[1].status, "unavailable")
            C_Timer = {After = function() error("timer unavailable") end}
            env:request()
            equal(#env.results, 2)
            equal(env.results[2].status, "unavailable")
            equal(#env.batches, 0)
        end)
    end)
end
