-- Adapted 2026-12-30 from the browse and dungeon rules in Tom's QuestChain 1.0.7
-- https://www.curseforge.com/wow/addons/questchain (GPL-3.0, see LICENSE).
local _, ns = ...
local M = ns.ChainModel
local Info, DB, K = M.Info, M.DB, M.K
local B = {}
ns.ChainBrowse = B

-- Entrance pins, instance names and the quest database use different names.
local aliases = {
    ["Stormwind Stockade"] = "The Stockade", ["Stormwind Stockades"] = "The Stockade",
    ["The Temple of Atal'Hakkar"] = "Sunken Temple", ["Temple of Atal'Hakkar"] = "Sunken Temple",
    ["Ahn'Qiraj Temple"] = "Temple of Ahn'Qiraj",
}
local instances

function B.instanceName(name)
    if type(name) ~= "string" or name == "" then return end
    if ns.ChainData.status ~= "ready" then return end
    if not instances then
        instances = {}
        for _, entry in pairs(Info.DUNGEON) do instances[entry[1]] = true end
        for entry in pairs(M.Entrance) do instances[entry] = true end
    end
    name = name:gsub("%s+%-%s+.*$", "")
    name = aliases[name] or name
    if instances[name] then return name end
    if instances["The " .. name] then return "The " .. name end
    local short = name:gsub("^The ", "")
    if instances[short] then return short end
end

function B.currentZone()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    if IsInInstance and IsInInstance() then
        return B.instanceName(zone) or (GetInstanceInfo and B.instanceName(GetInstanceInfo())) or zone
    end
    return zone
end

-- Look up the zones of *all* steps so a chain can move with the player. Only
-- compute progress for the requested areas until the full zone picker is used.
local starts, areas, dungeons, text
local function index()
    if starts then return end
    starts, areas, dungeons, text = {}, {}, {}, {}
    local function add(groups, name, id)
        if not name or name == "" then return end
        groups[name] = groups[name] or {}
        groups[name][id] = true
    end
    for id, quest in pairs(DB) do
        if not ns.ChainData.Hidden[id] and M.usable(id) then
            if Info.isStart(id) then starts[id] = true end
            local zone = quest[K.ZONE] or ""
            local entrance = M.Entrance[zone]
            local dungeon = Info.DUNGEON[id] and Info.DUNGEON[id][1]
            add(areas, entrance and entrance[1] or zone, id)
            if entrance then add(dungeons, aliases[zone] or zone, id) end
            if dungeon then add(dungeons, aliases[dungeon] or dungeon, id) end
            text[id] = (quest[K.NAME] .. "\n" .. zone):lower()
        end
    end
    -- Some Spire and Depths quests are filed under the mountain itself.
    for id in pairs(dungeons["Blackrock Mountain"] or {}) do
        add(dungeons, "Blackrock Spire", id)
        add(dungeons, "Blackrock Depths", id)
    end
end

-- The same progress is used by zone counts, filters and search. Quest log
-- membership and player level are cheap to compare, even with a fresh table.
-- The host invalidates on turn-ins, skill, reputation and spell changes.
local cache
function B.invalidate()
    cache = nil
end

local function sameLog(inLog)
    for id in pairs(inLog) do if not cache.ids[id] then return false end end
    for id in pairs(cache.ids) do if not inLog[id] then return false end end
    return true
end

local function snapshot(inLog)
    index()
    local level = UnitLevel("player") or 1
    if not cache or cache.level ~= level or not sameLog(inLog) then
        cache = {ids = {}, level = level, rows = {}}
        for id in pairs(inLog) do cache.ids[id] = true end
    end
    return cache
end

local function row(id, inLog)
    if not cache.rows[id] then
        local info = Info.chainInfo(id, inLog, cache.level)
        cache.rows[id] = {id = id, info = info, zone = Info.chainZone(id, info)}
    end
    return cache.rows[id]
end

local function root(id)
    return M.chainOf(id).list[1] or id
end

-- A chain can visit the same dungeon more than once. List it once, under
-- the step in the log when possible, with its actual pickup zone alongside.
local function dungeonRows(steps, inLog, found)
    for id in pairs(steps) do
        local first = root(id)
        local entry = row(first, inLog)
        if entry.info.logged then
            -- Parallel objectives can put another step before the logged
            -- dungeon quest (e.g. Red Silk Bandanas before VanCleef).
            for _, step in ipairs(entry.info.c.list) do
                if inLog[step] then
                    entry = row(step, inLog)
                    if steps[step] then break end
                end
            end
        end
        found[first] = entry
    end
end

local function dungeonName(name)
    -- The temple entrance uses the full name, the database uses the shorter one.
    local instance = B.instanceName(name) or name
    if dungeons[instance] then return instance end
    return instance == "Temple of Ahn'Qiraj" and "Ahn'Qiraj" or instance
end

local function matches(query, inLog, found)
    local positions = {}
    for id, words in pairs(text) do
        if words:find(query, 1, true) then
            local list = M.chainOf(id).list
            local first = list[1] or id
            for i, step in ipairs(list) do
                if step == id and (not positions[first] or i < positions[first]) then
                    positions[first], found[first] = i, row(id, inLog)
                end
            end
        end
    end
    for name, steps in pairs(dungeons) do
        if name:lower():find(query, 1, true) then dungeonRows(steps, inLog, found) end
    end
end

local function hasGear(list, gear)
    local function wanted(items)
        if not items then return false end
        for _, id in ipairs(items) do
            if M.itemScore(id) and (gear == true or gear[M.ITEMS[id][K.I_QUALITY]]) then return true end
        end
    end
    for _, id in ipairs(list) do
        local q = DB[id]
        if wanted(q[K.CHOICE]) or wanted(q[K.GIVEN]) or wanted(q[K.POSSIBLE]) then return true end
    end
end

local function include(info, opts)
    if opts.unfinished and info.finished then return false end
    if opts.chains and #info.c.list < 2 then return false end
    if opts.near and not info.finished and not info.logged then
        if Info.isGrey(info.nextLevel, cache.level) or info.nextLevel > cache.level + 4 then return false end
    end
    return not opts.gear or hasGear(info.c.list, opts.gear)
end

local function selectionKey(value)
    if type(value) ~= "table" then return tostring(value) end
    local selected = {}
    for key, enabled in pairs(value) do
        if enabled then selected[#selected + 1] = key end
    end
    table.sort(selected)
    return table.concat(selected, "\t")
end

function B.search(opts, inLog)
    if ns.ChainData.status ~= "ready" then return {} end
    opts, inLog = opts or {}, inLog or M.questsInLog()
    local state = snapshot(inLog)
    local query = (opts.query or ""):lower():match("^%s*(.-)%s*$")
    -- A scroll or a layout change can request the same list repeatedly.
    -- Filter sets are mutable, so compare their contents, not their identity.
    local key = table.concat({query, selectionKey(opts.zones), selectionKey(opts.gear),
        tostring(opts.near), tostring(opts.unfinished), tostring(opts.chains)}, "\n")
    if state.key == key then return state.results end
    local found, pickedDungeon = {}, false
    if query ~= "" then
        matches(query, inLog, found)
    elseif opts.zones then
        for name, selected in pairs(opts.zones) do
            if selected then
                for id in pairs(areas[name] or {}) do
                    -- Several alternative starters can share a later pickup.
                    for _, first in ipairs(M.chainOf(id).list) do
                        if starts[first] then
                            local entry = row(first, inLog)
                            if entry.zone == name then found[first] = entry end
                        end
                    end
                end
            end
        end
        for name, selected in pairs(opts.zones) do
            local steps = dungeons[dungeonName(name)]
            if selected and steps then
                pickedDungeon = true
                dungeonRows(steps, inLog, found)
            end
        end
    else
        for id in pairs(starts) do found[id] = row(id, inLog) end
    end
    local results = {}
    for _, entry in pairs(found) do
        if include(entry.info, opts) then results[#results + 1] = entry end
    end
    table.sort(results, function(a, b)
        local x, y = a.info, b.info
        if pickedDungeon and x.logged ~= y.logged then return x.logged end
        if x.finished ~= y.finished then return not x.finished end
        if x.takeNow ~= y.takeNow then return x.takeNow end
        if x.canDo ~= y.canDo then return x.canDo end
        if x.nextLevel ~= y.nextLevel then return x.nextLevel < y.nextLevel end
        local left, right = DB[a.id][K.NAME], DB[b.id][K.NAME]
        if left ~= right then return left < right end
        return a.id < b.id
    end)
    -- Keep the starter's sort position and progress, but open the logged
    -- step shown by the status icon. Search hits and dungeon-specific
    -- logged steps already point at the intended quest. Never edit the cache.
    if query == "" and next(inLog) then
        for i, entry in ipairs(results) do
            local step = entry.info.nextStep
            if inLog[step] and not inLog[entry.id] then
                results[i] = {id = step, info = entry.info, zone = entry.zone}
            end
        end
    end
    state.key, state.results = key, results
    return results
end

function B.zones(inLog)
    if ns.ChainData.status ~= "ready" then return {} end
    inLog = inLog or M.questsInLog()
    local state = snapshot(inLog)
    if state.zones then return state.zones end
    local byName, zones = {}, {}
    local function tally(name, entry)
        if not name or name == "" then return end
        local z = byName[name]
        if not z then
            z = {name = name, count = 0, dungeon = dungeons[name] ~= nil}
            byName[name], zones[#zones + 1] = z, z
        end
        local info = entry.info
        -- Report levels for pickups when there are any. A zone with none
        -- still has a useful level range for planning the next trip.
        if info.takeNow then
            if z.count == 0 then z.low, z.high, z.mobLow, z.mobHigh = nil, nil, nil, nil end
            z.count = z.count + 1
        elseif z.count > 0 then
            return
        end
        local level = info.nextLevel
        if level > 0 then
            z.low, z.high = math.min(z.low or level, level), math.max(z.high or level, level)
        end
        local mob = ns.ChainData:encounters(info.nextStep)
        if mob then
            z.mobLow, z.mobHigh = math.min(z.mobLow or mob[1], mob[1]), math.max(z.mobHigh or mob[2], mob[2])
        end
    end
    for id in pairs(starts) do
        local entry = row(id, inLog)
        tally(entry.zone, entry)
    end
    for name, steps in pairs(dungeons) do
        local found = {}
        dungeonRows(steps, inLog, found)
        for _, entry in pairs(found) do
            if entry.zone ~= name then tally(name, entry) end
        end
    end
    table.sort(zones, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    state.zones = zones
    return zones
end
