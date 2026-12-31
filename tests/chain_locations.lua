return function(test, equal)
    local function fresh()
        local ns, data = {}, {
            Entrance = {}, Dungeon = {}, ItemStart = {}, Mobs = {}, Drops = {},
            RaidZones = {[77] = true},
        }
        local areas = {[1] = "Village", [2] = "Forêt", [77] = "Le donjon"}
        local env = setmetatable({
            UnitFactionGroup = function() return "Horde" end,
            C_Map = {GetAreaInfo = function(id) return areas[id] end},
            QuestieLoader = {_modules = {
                QuestieDB = {GetItemDroprate = function(item, npc)
                    if item == 43 and npc == 4 then return {12.5, "questie"} end
                    if item == 43 and npc == 6 then return {64, "wowhead"} end
                end},
            }},
        }, {__index = _G})
        setfenv(assert(loadfile("ChainLocations.lua")), env)("QuestieZoneCompletion", ns)
        local dungeon = {"The Dungeon", {78}, 2, {{2, 70, 40}}}
        local function values(t) return function(key) return t[key] end end
        local lib = {
            Support = {Get = function(key)
                if key == "ZoneDB" then return {private = {dungeons = {[77] = dungeon}}} end
            end},
            Quest = {
                zoneOrSort = values({[1] = 77, [2] = 2, [3] = -200}),
                startedBy = values({[1] = {{1, 2}}, [2] = {nil, nil, {42}}, [3] = {nil, {3}}}),
                finishedBy = values({[1] = {nil, {3}}}),
                objectives = values({[2] = {{{5}}, nil, {{43}}}, [3] = {{{7}}}}),
            },
            Npc = {
                name = values({"Alliance", "Horde"}),
                friendlyToFaction = values({"A", "H"}),
                zoneID = values({1, 1, 1, 2, 1, 2}),
                spawns = values({[2] = {[1] = {{-1, -1}, {15, 60}}}}),
                minLevel = values({[3] = 60, [4] = 11, [5] = 8, [6] = 10, [7] = 9999}),
                maxLevel = values({[3] = 61, [4] = 12, [5] = 9, [6] = 11, [7] = 9999}),
                rank = values({[4] = 2, [5] = 4}),
            },
            Object = {
                name = values({[3] = "Chest"}),
                zoneID = values({[3] = 78}),
                spawns = values({[3] = {[78] = {{-1, -1}}}}),
            },
            Item = {name = values({[42] = "Letter"}), npcDrops = values({[43] = {3, 4, 6}})},
        }
        return ns.ChainLocations.new(lib, data), data, lib
    end

    test("live pickups choose the character's faction and keep instance entrances separate", function()
        local locations, data, lib = fresh()
        local q = {}
        data.Dungeon[1] = {"Outdated hint"}
        data.Dungeon[2] = {"The Dungeon"}
        locations:fill(1, q)
        equal(q[7], "Horde")
        equal(q[8], "Village")
        equal(q[9], 15)
        equal(q[10], 60)
        equal(q[11], "Chest")
        equal(q[20], false)
        equal(q[21], false)
        equal(q[22], "Le donjon")
        equal(data.Dungeon[1][1], "Le donjon")
        equal(data.Dungeon[1][2], true)
        locations:fill(2, {})
        equal(data.Dungeon[2][1], "Le donjon")
        equal(data.Entrance["Le donjon"][1], "Forêt")
        equal(data.Entrance["Le donjon"][2], 70)
        equal(lib.Support.Get("ZoneDB").private.dungeons[77][1], "The Dungeon")
        equal(lib.Quest.startedBy(1)[1][1], 1)
    end)

    test("item starts, localized areas and lazy drop ranges come from provider records", function()
        local locations, data, lib = fresh()
        local q = {}
        locations:fill(2, q)
        locations:finish()
        equal(data.ItemStart[2], "Letter")
        equal(q[7], "")
        equal(q[8], "Forêt")
        equal(q[9], false)
        equal(data.Mobs[2], nil)
        locations:details(2)
        equal(data.Mobs[2][1], 8)
        equal(data.Mobs[2][2], 12)
        equal(data.Mobs[2][3], true)
        equal(data.Drops[2][1], 12.5)
        equal(data.Drops[2][2], 64)
        equal(#lib.Item.npcDrops(43), 3)
        locations:details(3)
        equal(data.Mobs[3], nil)
        locations:fill(3, q)
        equal(q[7], "Chest")
        equal(q[8], "Le donjon")
        equal(q[10], false)
    end)
end
