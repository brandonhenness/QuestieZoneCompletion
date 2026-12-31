-- QuestieDB returns area IDs and percentage coordinates. Keep both endpoints
-- independent: the quest category can be far from the actual quest giver.
local _, ns = ...
local Locations = {}
ns.ChainLocations = Locations

local function valid(x, y)
    return type(x) == "number" and type(y) == "number"
        and x >= 0 and x <= 100 and y >= 0 and y <= 100 and (x > 0 or y > 0)
end

local function spawn(entity, id)
    local area = entity.zoneID(id)
    local spawns = entity.spawns(id)
    if not spawns then return area end
    if not spawns[area] then
        -- The preferred area may be a parent dungeon. Fall back to a
        -- deterministic actual spawn, keeping the map and coordinates paired.
        local first
        for key in pairs(spawns) do
            if type(key) == "number" and key > 0 and (not first or key < first) then first = key end
        end
        area = first or area
    end
    for _, point in ipairs(spawns[area] or {}) do
        if valid(point[1], point[2]) then return area, point[1], point[2] end
    end
    return area -- Dungeon spawns often use {-1, -1} for an unknown position.
end

-- Questie's entrance table includes battlegrounds and transport maps.
local nonDungeon = { [2597] = true, [3277] = true, [3358] = true, [2257] = true }
local function readDungeons(lib, zones, areaName, entrances)
    local support = lib.Support and lib.Support.Get("ZoneDB")
    local dungeons = zones.GetDungeons and zones:GetDungeons()
        or support and support.private and support.private.dungeons or {}
    local byArea, byName, preferred = {}, {}, {}
    for area, entry in pairs(dungeons) do
        if not nonDungeon[area] then
            local name = zones.GetLocalizedDungeonName and zones:GetLocalizedDungeonName(area)
                or C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area) or entry[1]
            if name == "The Temple of Atal'Hakkar" then name = "Sunken Temple" end
            byArea[area], byName[entry[1]] = name, name
            for _, alt in ipairs(entry[2] or {}) do byArea[alt] = name end
            -- Several wings may share a name. Use the main entrance before
            -- wing-specific entrances, independent of Lua iteration order.
            local point = entry[4] and entry[4][1]
            if point and valid(point[2], point[3]) and (not preferred[name] or area < preferred[name]) then
                local parent = areaName(point[1])
                if parent then
                    entrances[name] = { parent, point[2], point[3] }
                    preferred[name] = area
                end
            end
        end
    end
    return byArea, byName
end

local function chooseNPC(npc, ids, side)
    if not ids or not ids[2] or not side or not npc.friendlyToFaction then return ids and ids[1] end
    local neutral
    for _, id in ipairs(ids) do
        local faction = npc.friendlyToFaction(id)
        if faction == side then return id end
        if faction == "AH" and not neutral then neutral = id end
    end
    return neutral or ids[1]
end

function Locations.new(lib, data)
    local quest, npc, object, item = lib.Quest, lib.Npc, lib.Object, lib.Item
    local modules = QuestieLoader and QuestieLoader._modules or {}
    local zones = modules.ZoneDB or {}
    local dropRate = modules.QuestieDB and modules.QuestieDB.GetItemDroprate
        or modules.DropDB and modules.DropDB.GetItemDroprate
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local side = faction and faction:sub(1, 1)
    local names, npcCache, objectCache = {}, {}, {}
    local function areaName(area)
        if not area or area <= 0 then return end
        if not names[area] then
            names[area] = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area)
                or zones.GetZoneName and zones.GetZoneName(area)
        end
        return names[area]
    end
    local instances, localized = readDungeons(lib, zones, areaName, data.Entrance)

    local function endpoint(sources)
        if not sources then return end
        local entity, cache, id = npc, npcCache, chooseNPC(npc, sources[1], side)
        if not id then entity, cache, id = object, objectCache, sources[2] and sources[2][1] end
        if not id or not entity then return end
        local row = cache[id]
        if not row then
            local area, x, y = spawn(entity, id)
            local zone = instances[area] or areaName(area)
            row = { entity.name(id), zone, zone and x, zone and y }
            cache[id] = row
        end
        return row[1], row[2], row[3], row[4]
    end

    local provider = {}
    function provider:fill(id, q)
        local category = quest.zoneOrSort(id)
        local start = quest.startedBy(id)
        local giver, zone, x, y = endpoint(start)
        local finish, dest, fx, fy = endpoint(quest.finishedBy(id))
        local itemID = start and start[3] and start[3][1]
        if itemID and not giver then data.ItemStart[id] = item.name(itemID) or ("#" .. itemID) end
        q[7], q[8] = giver or "", zone or instances[category] or areaName(category) or ""
        q[9], q[10], q[11] = x or false, y or false, finish or ""
        q[20], q[21], q[22] = fx or false, fy or false, dest or ""

        local instance = instances[category]
        local extra = data.Dungeon[id]
        if instance then
            data.Dungeon[id] = { instance, data.RaidZones and data.RaidZones[category] }
        elseif extra then
            data.Dungeon[id] = { localized[extra[1]] or extra[1], extra[2] }
        end
    end

    function provider:finish()
        npcCache, objectCache = {}, {}
    end

    -- Read targets only when their details are needed. Questie resolves manual
    -- drop corrections and source precedence, just as it does in its tooltips.
    function provider:details(id)
        local targets = quest.objectives(id)
        if not targets then return end
        local low, high, elite, minDrop, maxDrop
        local function include(npcID)
            local min, max = npc.minLevel(npcID), npc.maxLevel(npcID)
            -- QuestieDB can use 0 or 9999 for an unknown creature level.
            if not min or min <= 0 or min == 9999 then return end
            if max == 9999 then max = min end
            low = math.min(low or min, min)
            high = math.max(high or min, max or min, min)
            local rank = npc.rank(npcID)
            if rank == 1 or rank == 2 or rank == 3 then elite = true end
        end
        for _, target in ipairs(targets[1] or {}) do include(target[1]) end
        local area = targets[3] and quest.zoneOrSort(id)
        for _, target in ipairs(targets[3] or {}) do
            local itemID = target[1]
            local sources = item.npcDrops(itemID)
            -- Common trade goods and potions have hundreds of unrelated
            -- world drops. They do not describe the quest's combat difficulty.
            if sources and #sources <= 250 then
                -- A low-level cooking quest can use meat also dropped by
                -- high-level creatures elsewhere. Prefer sources in its area
                -- when possible, falling back for quests that send you away.
                if area and area > 0 and #sources > 1 then
                    local nearby = {}
                    for _, npcID in ipairs(sources) do
                        if npc.zoneID(npcID) == area then nearby[#nearby+1] = npcID end
                    end
                    if #nearby > 0 then sources = nearby end
                end
                for _, npcID in ipairs(sources) do
                    include(npcID)
                    local rate = dropRate and dropRate(itemID, npcID)
                    local value = rate and rate[1]
                    if value and value > 0 and value <= 100 then
                        minDrop = math.min(minDrop or value, value)
                        maxDrop = math.max(maxDrop or value, value)
                    end
                end
            end
        end
        if low then data.Mobs[id] = { low, high, elite } end
        if minDrop then data.Drops[id] = { minDrop, maxDrop } end
    end
    return provider
end
