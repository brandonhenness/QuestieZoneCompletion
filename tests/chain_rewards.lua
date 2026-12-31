return function(test, equal)
    local base = {}
    assert(loadfile("ChainSupplement.lua"))("QuestieZoneCompletion", base)
    local function fixture(lib, globals, dock)
        local ns = {ChainSupplement = base.ChainSupplement, ChainDock = dock}
        local env = setmetatable(globals or {}, {__index = _G})
        setfenv(assert(loadfile("ChainRewards.lua")), env)("QuestieZoneCompletion", ns)
        local data = {Items = {}}
        local rewards = ns.ChainRewards.new(lib, data)
        local function row(id)
            local q = {}
            rewards:fill(id, q)
            return q
        end
        return rewards, row, data.Items
    end

    test("QuestieDB base XP wins, including explicit zero, and only missing values use hints", function()
        local xp = {[930001] = {40, 1234}, [7604] = {42, 0}}
        local rewards, row = fixture({Support = {Get = function(name)
            equal(name, "QuestXP")
            return {db = xp}
        end}}, {
            C_QuestLog = {IsOnQuest = function(id) return id == 7 end},
            GetQuestLogRewardMoney = function(id) equal(id, 7); return 31 end,
        })
        equal(rewards:scan(16), true)
        equal(row(930001)[16], 1234)
        equal(row(7604)[16], 0)
        equal(row(7886)[16], 2800)
        equal(row(930002)[16], 0)
        equal(rewards.money(7), 31)
        equal(rewards.money(12), 500)
        equal(row(12)[17], 500)
    end)

    test("bounded item scan respects corrected links and distinguishes unlabeled rewards", function()
        local called, ids = 0, {3578, 11902, 11904, 11905, 900001}
        local links = {[3578] = {9}, [11902] = {3962}, [11904] = {3962}, [11905] = {3962}}
        local rewards, row = fixture({Item = {
            GetAllIds = function() return ids end,
            overlay = {[900001] = {}},
            GetRaw = function(id, key)
                equal(key, "questRewards")
                assert(id ~= 900001)
                called = called + 1
                return links[id]
            end,
            questRewards = function(id)
                equal(id, 900001)
                called = called + 1
                return {930001, 930001}
            end,
        }})
        equal(called, 0)
        equal(rewards:scan(2), false)
        equal(called, 2)
        equal(rewards:scan(3), true)
        equal(rewards:scan(3), true)
        equal(called, 5)
        equal(table.concat(row(9)[18], ","), "3578,1561,276695")
        equal(row(9)[23], nil)
        equal(table.concat(row(3962)[19], ","), "11905")
        equal(table.concat(row(3962)[23], ","), "11902,11904")
        equal(table.concat(row(930001)[23], ","), "900001")
        equal(row(930001)[18], nil)
        equal(row(930001)[19], nil)
    end)

    test("expensive item reads yield at the frame budget and resume with the next item", function()
        local ids, count = {}, 0
        for i = 1, 65 do ids[i] = i end
        local rewards = fixture({Item = {
            GetAllIds = function() return ids end,
            questRewards = function(id) count = count + 1; equal(id, count) end,
        }}, {debugprofilestop = function() return count end})
        equal(rewards:scan(512), false)
        equal(count, 32)
        equal(rewards:scan(512), false)
        equal(count, 64)
        equal(rewards:scan(512), true)
        equal(count, 65)
    end)

    test("item names come from QuestieDB and cached game stats leave supplemental rows unchanged", function()
        local db = {Item = {
            class = function() return 2 end, subClass = function() return 4 end,
            name = function(id) return "Localized " .. id end,
        }}
        local _, _, items = fixture(db)
        equal(items[1480][1], "Localized 1480")
        equal(items[1480][9].str, 2)
        local _, _, cached = fixture(db, {C_Item = {
            IsItemDataCachedByID = function() return true end,
            GetItemInfo = function() return "Game name", "item:1480", 3, 17, 12 end,
            GetItemStats = function(link)
                equal(link, "item:1480")
                return {ITEM_MOD_STRENGTH_SHORT = 9}
            end,
        }})
        equal(cached[1480][2], 3)
        equal(cached[1480][9].str, 9)
        equal(items[1480][9].str, 2)
    end)

    test("new gear loads on demand in small batches and one redraw updates the class picks", function()
        local tasks, loaded, refreshes = {}, 0, 0
        local _, _, items = fixture({Item = {
            class = function() return 2 end, subClass = function() return 8 end,
            name = function() return "New sword" end,
        }}, {
            C_Item = {
                IsItemDataCachedByID = function() return false end,
                GetItemInfo = function(id)
                    return "Sword " .. id, "item:" .. id, 3, 42, 35, "Weapon", "Sword", 1, "INVTYPE_2HWEAPON"
                end,
                GetItemStats = function() return {ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 37} end,
            },
            Item = {CreateFromItemID = function()
                loaded = loaded + 1
                return {ContinueOnItemLoad = function(_, ready) ready() end}
            end},
            C_Timer = {After = function(_, run) tasks[#tasks + 1] = run end},
        }, {RefreshData = function() refreshes = refreshes + 1 end})
        for id = 900001, 900013 do equal(items[id][1], "New sword") end
        equal(loaded, 0)
        tasks[1]()
        equal(loaded, 12)
        tasks[2]()
        equal(loaded, 13)
        tasks[3]()
        equal(refreshes, 1)
        equal(items[900001][4], "W")
        equal(items[900001][5], "Sword")
        equal(items[900001][6], "Two-Hand")
        equal(items[900001][8], 37)
        equal(#tasks, 3)
    end)
end
