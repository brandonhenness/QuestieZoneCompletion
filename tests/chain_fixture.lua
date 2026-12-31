-- Small slices of Forever QuestieDB 1.1.20, using its field names and ID layout.
-- Keep only the fields exercised by these tests. Nothing here ships with the addon.
local modules = {}
local function loadModule(name, env, ns)
    modules[name] = modules[name] or assert(loadfile(name .. ".lua"))
    setfenv(modules[name], env)("QuestieZoneCompletion", ns)
end

local function entity(rows, fields)
    local list, map = {}, {}
    for id in pairs(rows) do list[#list + 1], map[id] = id, true end
    table.sort(list)
    local api = {}
    function api.GetAllIds(hash) return hash and map or list end
    function api.Exists(id) return map[id] == true end
    function api.Get(id, field)
        if rows[id] then return rows[id][field] end
    end
    function api.GetAll(id, fields)
        if not rows[id] then return end
        local t = {n = #fields}
        for i, key in ipairs(fields) do t[i] = api.Get(id, key) end
        return t
    end
    for field in fields:gmatch("%S+") do
        api[field] = function(id) return api.Get(id, field) end
    end
    return api
end

local areas = {
    [10] = "Duskwood", [12] = "Elwynn Forest", [15] = "Dustwallow Marsh",
    [33] = "Stranglethorn Vale", [40] = "Westfall", [44] = "Redridge Mountains",
    [51] = "Searing Gorge", [357] = "Feralas", [361] = "Felwood", [440] = "Tanaris",
    [490] = "Un'Goro Crater", [618] = "Winterspring", [1377] = "Silithus", [1519] = "Stormwind City",
}
local dungeons = {
    [717] = {"The Stockade", nil, 1519, {{1519, 52.41, 70.01}}},
    [1581] = {"The Deadmines", {10029}, 40, {{40, 42.5, 71.7}}},
    [1584] = {"Blackrock Depths", {1585}, 51, {{51, 34.8, 85.3}}},
    [2557] = {"Dire Maul", nil, 357, {{357, 59.2, 45.1}}},
    [3428] = {"Temple of Ahn'Qiraj", {10040, 10041}, 1377, {{1377, 28.6, 92.3}}},
    [16620] = {"Alcaz Prison", nil, 15, {{15, 75.27, 14.09}}},
}
for id, d in pairs(dungeons) do areas[id] = d[1] end

local function spawn(name, area, x, y)
    return {name = name, zoneID = area, spawns = {[area] = {{x, y}}}}
end
local npcs = {
    [48] = {name = "Skeletal Warrior", minLevel = 21, maxLevel = 22},
    [203] = {name = "Skeletal Mage", minLevel = 22, maxLevel = 23},
    [233] = spawn("Farmer Saldean", 40, 56.04, 31.23),
    [234] = spawn("Gryan Stoutmantle", 40, 56.33, 47.52),
    [255] = spawn("Gerard Tiller", 12, 43.1, 85.5),
    [264] = spawn("Commander Althea Ebonlocke", 10, 73.54, 46.82),
    [265] = spawn("Madame Eva", 10, 75.79, 45.32),
    [267] = spawn("Clerk Daltry", 10, 72.54, 46.87),
    [272] = spawn("Chef Grual", 10, 73.75, 43.48),
    [288] = spawn("Jitters", 10, 18.38, 56.37),
    [656] = spawn("Wilder Thistlenettle", 1519, 70.31, 40.82),
    [731] = {name = "King Bangalash", minLevel = 43, maxLevel = 43, rank = 1},
    [7407] = spawn("Chief Engineer Bilgewhizzle", 440, 52.46, 28.51),
    [7775] = spawn("Gregan Brewspewer", 357, 45.12, 25.57),
    [7784] = spawn("Homing Robot OOX-17/TN", 440, 60.23, 64.72),
    [8579] = spawn("Yeh'kinya", 440, 66.99, 22.36),
    [8737] = spawn("Linken", 490, 44.66, 8.1),
    [9020] = spawn("Commander Gor'shak", 1585, -1, -1),
    [9116] = spawn("Eridan Bluewind", 361, 51.35, 81.51),
    [9117] = spawn("J.D. Collie", 490, 41.92, 2.7),
    [9298] = spawn("Donova Snowden", 618, 31.27, 45.16),
    [9299] = spawn("Gaeriyan", 440, 53.92, 23.33),
    [9453] = {name = "Aquementas", minLevel = 54, maxLevel = 54},
    [10920] = spawn("Kelek Skykeeper", 361, 51.14, 81.75),
    [15380] = spawn("Arygos", 3428, -1, -1),
}
npcs[7775].minLevel, npcs[7775].maxLevel = 45, 45
local objects = {
    [3643] = spawn("Old Footlocker", 40, 41.51, 66.73),
    [161505] = spawn("A Wrecked Raft", 490, 63.02, 68.6),
    [161504] = spawn("A Small Pack", 490, 63.11, 69.06),
    [148504] = spawn("A Conspicuous Gravestone", 440, 53.81, 29.06),
}

local function reward(id, name, class, subClass, requiredLevel)
    return {name = name, questRewards = {id}, class = class, subClass = subClass, requiredLevel = requiredLevel or 0}
end
local items = {
    [60] = reward(6, "Layered Tunic", 4, 2),
    [3070] = reward(6, "Ensign Cloak", 4, 1),
    [6076] = reward(6, "Tapered Pants", 4, 1),
    [1561] = reward(9, "Harvester's Robe", 4, 1),
    [3578] = reward(9, "Harvester's Pants", 4, 2),
    [276695] = reward(9, "Harvester's Pestslayer", 2, 2, 8),
    [1480] = reward(14, "Fist of the People's Militia", 2, 4),
    [1566] = reward(14, "Edge of the People's Militia", 2, 8),
    [12296] = reward(14, "Spark of the People's Militia", 2, 19),
    [270006] = reward(14, "Boots of the People's Militia", 4, 2, 9),
    [4536] = reward(16, "Shiny Red Apple", 0, 0, 1),
    [2043] = reward(98, "Ring of Forlorn Spirits", 4, 0),
    [2044] = reward(98, "Crescent of Forlorn Spirits", 2, 0),
    [10749] = reward(3528, "Avenguard Helm", 4, 4),
    [10750] = reward(3528, "Lifeforce Dirk", 2, 15),
    [10751] = reward(3528, "Gemburst Circlet", 4, 1),
    [11243] = reward(4041, "Videre Elixir", 12, 0),
    [20218] = reward(8181, "Faded Hakkari Cloak", 4, 1),
    [20219] = reward(8181, "Tattered Hakkari Cape", 4, 1),
    [3880] = {name = "Head of Bangalash", npcDrops = {731}},
    [8623] = {name = "OOX-17/TN Distress Beacon", startQuest = 351},
    [11522] = {name = "Silver Totem of Aquementas", npcDrops = {9453}},
}
items[11243].npcDrops = {7775}

local function records()
    local quests, xp = {}, {}
    local function quest(id, name, level, min, area, giver, prev, extra)
        local q = extra or {}
        q.name, q.questLevel, q.requiredLevel, q.zoneOrSort = name, level, min, area
        q.requiredRaces, q.requiredClasses = q.requiredRaces or 0, q.requiredClasses or 0
        if giver then
            q.startedBy = type(giver) == "table" and giver or {{giver}}
            q.finishedBy = q.finishedBy or q.startedBy
        end
        if prev then q.preQuestSingle = {prev} end
        quests[id] = q
        return q
    end

    local function linken(id, title, level, giver, prev, baseXP)
        quest(id, title, level, 47, 490, giver, prev)
        xp[id] = {level, baseXP}
    end
    linken(3844, "It's a Secret to Everybody", 52, {[2] = {161505}}, nil, 1250)
    linken(3845, "It's a Secret to Everybody", 52, {[2] = {161504}}, 3844, 5100)
    linken(3908, "It's a Secret to Everybody", 52, 8737, 3845, 5100)
    linken(3909, "The Videre Elixir", 52, 9298, 3908, 5100)
    linken(3912, "Meet at the Grave", 52, 9298, 3909, 5100)
    linken(3913, "A Grave Situation", 52, 9299, 3912, 2550)
    linken(3914, "Linken's Sword", 52, {[2] = {148504}}, 3913, 5100)
    linken(3941, "A Gnome's Assistance", 52, 8737, 3914, 1250)
    linken(3942, "Linken's Memory", 54, 9117, 3941, 5450)
    linken(4084, "Silver Heart", 54, 9116, 3942, 5450)
    linken(4005, "Aquementas", 54, 9116, 4084, 5450)
    linken(3961, "Linken's Adventure", 54, 9117, 4005, 2700)
    linken(3962, "It's Dangerous to Go Alone", 56, 8737, 3961, 7300)
    quests[3909].childQuests = {4041}
    quests[3909].objectives = {[3] = {{11243}}}
    quests[3909].objectivesText = {"Seek out Gregan Brewspewer in northern Feralas. From him, learn how you may acquire the Videre Elixir, then return to Donova Snowden in Winterspring."}
    quests[4005].finishedBy = {{9117}}
    quests[4005].objectives = {[3] = {{11522}}}
    quests[4005].objectivesText = {"Take the Book of Aquor, the Silvery Claws, and the Irontree Heart to Tanaris.", "",
        "Use the Book of Aquor to summon Aquementas.", "", "After you have the completed totem, take it to J.D. Collie in Marshal's Refuge."}
    quest(4041, "The Videre Elixir", 52, 47, 357, 7775, nil, {parentQuest = 3909})

    quest(5, "Jitters' Growling Gut", 20, 17, 10, 288, nil, {finishedBy = {{272}}})
    quest(6, "Bounty on Garrick Padfoot", 5, 2, 9, 823, 18)
    quest(9, "The Killing Fields", 15, 8, 40, 233)
    quest(12, "The People's Militia", 12, 9, 40, 234, nil, {reputationReward = {{72, 100}}})
    quest(13, "The People's Militia", 14, 9, 40, 234, 12)
    quest(14, "The People's Militia", 17, 9, 40, 234, 13)
    quest(109, "Report to Gryan Stoutmantle", 10, 9, 12, 233, nil, {finishedBy = {{234}}})
    quest(16, "Give Gerard a Drink", 1, 1, 12, 255)
    quest(56, "The Night Watch", 24, 18, 10, 264, nil, {objectives = {{{48}, {203}}}})
    quest(90, "Seasoned Wolf Kabobs", 25, 18, 10, 272, nil, {requiredSkill = {185, 50}})
    local stalvan = {66, 67, 68, 69, 70, 72, 74, 75, 78, 79, 80, 97, 98}
    local starts = {265, 267, {[2] = {3643}}, 267, 295, 297, {[2] = {1561}}, 294, 294, 273, 264, 267, 264}
    for i, id in ipairs(stalvan) do
        quest(id, "The Legend of Stalvan", id == 98 and 35 or 28, 22, 10, starts[i], stalvan[i - 1])
    end
    local defias = {65, 132, 135, 141, 142, 155, 166}
    for i, id in ipairs(defias) do
        quest(id, "The Defias Brotherhood", id == 166 and 22 or 18, 14, id == 166 and 1581 or 40, 234, defias[i - 1])
    end
    quest(214, "Red Silk Bandanas", 17, 14, 1581, 820, 155)
    quest(167, "Oh Brother...", 20, 15, 1581, 656)
    quest(168, "Collecting Memories", 18, 14, 1581, 656)
    quest(208, "Big Game Hunter", 43, 28, 33, 715, nil, {preQuestGroup = {188, 193, 197}, objectives = {[3] = {{3880}}}})
    quest(282, "Senir's Observations", 5, 1, 132, 786, 218, {exclusiveTo = {287}})
    quest(351, "Find OOX-17/TN!", 48, 43, 440, {[3] = {8623}}, nil, {finishedBy = {{7784}}})
    quest(648, "Rescue OOX-17/TN!", 48, 43, 440, 7784, 351, {inGroupWith = {836, 2767}})
    quest(836, "Rescue OOX-09/HL!", 48, 43, 47, 7806, 485)
    quest(2767, "Rescue OOX-22/FE!", 45, 40, 357, 7807, 2766)
    quest(3721, "An OOX of Your Own", 50, 45, 33, 7406, nil, {preQuestGroup = {648, 836, 2767}})
    quest(1369, "Broken Tears", 33, 30, 405, 5398, nil, {preQuestSingle = {1367, 1386}, requiredMinRep = {93, 3000}})
    quest(1690, "Wastewander Justice", 43, 40, 440, 7407)
    quest(1691, "More Wastewander Justice", 44, 40, 440, 7407, 1690)
    quest(3520, "Screecher Spirits", 44, 40, 440, 8579)
    quest(3527, "The Prophecy of Mosh'aru", 47, 40, 978, 8579, 3520)
    quest(4787, "The Ancient Egg", 50, 40, 47, 8579, 3527)
    quest(3528, "The God Hakkar", 53, 40, 1417, 8579, 4787)
    quest(5065, "The Lost Tablets of Mosh'aru", 58, 40, 139, 10460, 3528)
    quest(4788, "The Final Tablets", 58, 40, 1583, 10460, 5065)
    quest(8181, "Confront Yeh'kinya", 58, 40, 19, 10460, 4788)
    quest(3982, "What Is Going On?", 54, 48, 1584, 9020, 3981)
    quest(7421, "Darkspear Defense", 60, 55, 2597)
    quest(8166, "The Battle for Arathi Basin!", 45, 40, 3358, 14983, nil, {requiredMaxLevel = 49})
    quest(8789, "Imperial Qiraji Armaments", 60, 60, 3428, 15380)
    quest(86577, "A Sampling of Putrescence", 55, 48, 361, 10920)
    quest(96337, "More Valuable Than Gold", 53, 48, 16620, 264770, 96335)
    quest(3102, "Encrypted Letter", 1, 1, -162, 197, 7, {requiredClasses = 8, requiredRaces = 1})
    quest(92597, "Reading the Leylines", 4, 2, 16593, 251371, 92461, {requiredRaces = 4294967296})
    quest(92514, "Welcome to Shen'dar Village", 6, 4, 16593, 251523, nil, {requiredRaces = 8589934770})
    quest(788, "Cutting Teeth", 2, 1, 363, 3143, nil, {requiredRaces = 8589934770})
    quest(1502, "Thun'grim Firegaze", 10, 10, -81, 5810, nil,
        {requiredRaces = 8589934770, requiredClasses = 1, preQuestSingle = {1498, 1819}})
    return quests, xp
end

local function database(customize)
    local quests, xp = records()
    if type(customize) == "number" then
        -- Fill a long list for virtual scrolling without storing thousands of rows.
        for i = 1, customize do
            quests[200000 + i] = {name = "Extra quest " .. i, questLevel = 52, requiredLevel = 47,
                startedBy = {{7775}}, zoneOrSort = 357}
        end
    elseif customize then
        customize(quests, xp)
    end
    local support = {QuestXP = {db = xp}, ZoneDB = {private = {dungeons = dungeons}}}
    local lib = {
        Quest = entity(quests, [[name startedBy finishedBy requiredLevel questLevel requiredRaces requiredClasses
            objectivesText triggerEnd objectives sourceItemId preQuestGroup preQuestSingle childQuests inGroupWith
            exclusiveTo zoneOrSort requiredSkill requiredMinRep requiredMaxRep requiredSourceItems nextQuestInChain
            questFlags specialFlags parentQuest reputationReward breadcrumbForQuestId breadcrumbs extraObjectives
            requiredSpell requiredSpecialization requiredMaxLevel availableUntilCompleted availableStartingWith
            requiredRanks disabledByQuest]]),
        Npc = entity(npcs, "name zoneID spawns friendlyToFaction minLevel maxLevel rank"),
        Object = entity(objects, "name zoneID spawns"),
        Item = entity(items, "name questRewards class subClass requiredLevel npcDrops"),
        Support = {Get = function(key) return support[key] end},
    }
    local loader = {_modules = {
        ZoneDB = {GetZoneName = function(area) return areas[area] end},
        DropDB = {GetItemDroprate = function(item, npc)
            if item == 3880 and npc == 731 then return {90, "test"} end
        end},
    }}
    return lib, loader
end

-- Stub the same database for the DaylightUI smoke tests, which load their own modules.
return function(ns, env, views, customize, defer)
    if not ns then return database(customize) end
    env.LibQuestieDB, env.QuestieLoader = database(customize)
    env.C_Map = {GetAreaInfo = function(area) return areas[area] end}
    local globals = setmetatable({}, {
        __index = env,
        __newindex = function(_, key) error("Unexpected global write: " .. key) end,
    })
    env._G = env
    for _, name in ipairs({"ChainHints", "ChainSupplement", "ChainRewards", "ChainLocations", "ChainData", "ChainModel"}) do
        loadModule(name, globals, ns)
    end
    for _, name in ipairs(views or {}) do loadModule(name, globals, ns) end
    if not defer then assert(ns.ChainData:initialize(env.LibQuestieDB, true), ns.ChainData.error) end
    ns.ChainModel.init()
end
