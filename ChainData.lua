-- Read the installed QuestieDB after Questie has applied corrections and localization.
-- Only the per-session indexes below belong to us. Never modify a provider's tables.
local addonName, ns = ...
local hints = ns.ChainHints
local data = {
    DB = {}, Items = {}, Next = {}, LeadIn = {}, LeadsTo = {}, Reqs = {}, GuessMin = {},
    Mobs = {}, Drops = {}, NotLeveling = {}, Dungeon = {}, Entrance = {}, Rep = {},
    FactionNames = hints.factions, ItemStart = {}, Hidden = {},
    RaidZones = {[1977]=true, [2159]=true, [2677]=true, [2717]=true, [3428]=true, [3429]=true, [3456]=true},
    status = "waiting",
}
ns.ChainData = data

local function nonzero(value)
    if type(value) == "number" and value ~= 0 then return value end
end

local function contains(list, id)
    for _, other in ipairs(list) do if other == id then return true end end
end

local function append(index, key, value)
    local list = index[key]
    if not list then index[key] = {value}
    elseif not contains(list, value) then list[#list + 1] = value end
end

-- QuestieDB uses the two high bits for Forever's Skyborne. bit.band truncates them.
local alliance, horde = {1, 4, 8, 64, 4294967296}, {2, 16, 32, 128, 8589934592}
local function sideFor(mask)
    if mask == 0 then return false end
    local a, h = false, false
    for _, bit in ipairs(alliance) do
        if math.floor(mask / bit) % 2 == 1 then a = true; break end
    end
    for _, bit in ipairs(horde) do
        if math.floor(mask / bit) % 2 == 1 then h = true; break end
    end
    if a ~= h then return a and "A" or "H" end
    return false
end

local function prerequisiteList(list, id, exact)
    if not list then return end
    local result = {}
    for _, value in ipairs(list) do
        local p = math.abs(value)
        if p > 0 and p ~= id and not contains(result, p) then
            result[#result+1] = p
            if value < 0 and exact then exact[p] = true end
        end
    end
    if #result > 0 then return result end
end

local function restrictions(Q, id, r)
    r.skill = Q.requiredSkill(id)
    r.specialization = nonzero(Q.requiredSpecialization(id))
    r.ranks = Q.requiredRanks(id)
    r.rep = Q.requiredMinRep(id)
    if not r.rep and hints.reputation[id] then
        r.rep, r.repText = hints.reputation[id], true
    end
    r.maxRep = Q.requiredMaxRep(id)
    r.excl = Q.exclusiveTo(id)
    r.spell = nonzero(Q.requiredSpell(id))
    r.maxLevel = nonzero(Q.requiredMaxLevel(id))
    r.untilDone = nonzero(Q.availableUntilCompleted(id))
    r.startWith = nonzero(Q.availableStartingWith(id))
    r.disabledBy = nonzero(Q.disabledByQuest(id))
    r.parent = nonzero(Q.parentQuest(id))
    -- These two fields close an earlier quest on pickup. Neither is a hard
    -- prerequisite. The required edges come from preQuestGroup/preQuestSingle.
    local successor = nonzero(Q.nextQuestInChain(id))
    local destination = nonzero(Q.breadcrumbForQuestId(id))
    if successor then r.closedBy = {successor} end
    if destination and destination ~= successor then
        r.closedBy = r.closedBy or {}
        r.closedBy[#r.closedBy+1] = destination
    end
    return destination
end

local function linkIntro(from, to)
    if from ~= to then
        append(data.LeadIn, to, from)
        append(data.LeadsTo, from, to)
    end
end

local function links(Q, id, q, known)
    local r, exact = {}, {}
    local all = prerequisiteList(Q.preQuestGroup(id), id, exact)
    local any = prerequisiteList(Q.preQuestSingle(id), id)
    if next(exact) then r.exact = exact end
    local destination = restrictions(Q, id, r)
    if r.parent and known[r.parent] then linkIntro(r.parent, id) end
    if destination and known[destination] then linkIntro(id, destination) end
    for _, p in ipairs(Q.breadcrumbs(id) or {}) do
        if known[p] then linkIntro(p, id) end
    end
    local inferred = hints.inferred[id]
    if not all and not any and not r.parent and inferred and known[inferred] then
        all, r.inferred = {inferred}, inferred
    end
    for _, p in ipairs(hints.intros[id] or {}) do
        if known[p] and not r.parent and not nonzero(Q.breadcrumbForQuestId(p))
            and not (all and contains(all, p) or any and contains(any, p)) then
            linkIntro(p, id)
        end
    end
    if next(r) then data.Reqs[id] = r end
    q[5], q[6] = all or false, any or false
    for _, p in ipairs(all or {}) do append(data.Next, p, id) end
    for _, p in ipairs(any or {}) do append(data.Next, p, id) end
end

local function readQuest(job, id)
    local Q = job.Q
    local name = Q.name(id)
    -- A few database-only records have no title. Keep them out of Browse.
    if type(name) ~= "string" or name == "" then return end
    local level, min = math.max(0, Q.questLevel(id) or 0), Q.requiredLevel(id) or 0
    if min <= 0 and level > 5 then min, data.GuessMin[id] = level - 5, true end
    local races = Q.requiredRaces(id) or 0
    -- Preserve ChainModel's row layout without shipping a second quest catalog.
    local q = {name, level, min, sideFor(races), false, false, "", "", false, false, "",
        Q.requiredClasses(id) or 0, races, false, "", 0, 0, false, false, false, false, ""}
    links(Q, id, q, job.known)
    if job.listed and not job.listed(id) then data.Hidden[id] = true end
    if (Q.specialFlags(id) or 0) % 2 == 1 or hints.nonLeveling[id] then data.NotLeveling[id] = true end
    local dungeon = hints.instances[id]
    if dungeon then data.Dungeon[id] = {dungeon, dungeon == "Zul'Gurub"} end
    job.locations:fill(id, q)
    job.rewards:fill(id, q)
    job.rows[id] = q
end

-- Read the longer text and encounter details only for requested quests.
function data:details(id)
    local q = self.DB[id]
    if not q or q.details then return end
    local lines = self.Q.objectivesText(id)
    if lines then q[15] = table.concat(lines, " ") end
    local rep = self.Q.reputationReward(id)
    if rep then
        local flat = {}
        for _, pair in ipairs(rep) do
            flat[#flat+1], flat[#flat+2] = pair[1], pair[2]
        end
        self.Rep[id] = flat
    end
    q.details = true
end

function data:encounters(id)
    local q = self.DB[id]
    if q and not q.encounters then
        self.locations:details(id)
        q.encounters = true
    end
    return self.Mobs[id]
end

local function begin(lib)
    local Q = lib.Quest
    local modules = QuestieLoader and QuestieLoader._modules
    local categories = modules and modules.JourneyQuestCategories
    local ids = Q.GetAllIds()
    assert(#ids > 0, "QuestieDB returned no quests")
    return {Q = Q, ids = ids, known = Q.GetAllIds(true), rows = {}, position = 1,
        listed = categories and categories.IsListed, locations = ns.ChainLocations.new(lib, data),
        rewards = ns.ChainRewards.new(lib, data)}
end

-- Bound both item indexing and quest processing per frame. Do not expose
-- partially built chains to the log, the browser, or DaylightUI.
local function batch(job)
    if not job.scanned then
        job.scanned = job.rewards:scan(512)
        return
    end
    local start = debugprofilestop and debugprofilestop()
    for i = job.position, math.min(#job.ids, job.position + 79) do
        readQuest(job, job.ids[i])
        job.position = i + 1
        if start and i % 8 == 0 and debugprofilestop() - start >= 2 then break end
    end
    if job.position <= #job.ids then return end
    assert(next(job.rows), "QuestieDB returned no named quests")
    job.locations:finish()
    data.Q, data.locations = job.Q, job.locations
    for id, row in pairs(job.rows) do data.DB[id] = row end
    return true
end

local function finish(ok, message)
    data.status = ok and "ready" or "unavailable"
    data.error = message
    if message and ns.Print then ns:Print("Quest Chain could not load QuestieDB. " .. tostring(message)) end
    if ns.ChainDock and ns.ChainDock.RefreshData then ns.ChainDock:RefreshData() end
end

function data:initialize(lib, synchronous)
    if self.status == "ready" then return true end
    if self.status == "loading" then return false end
    self.status = "loading"
    local ok, job = pcall(begin, lib)
    if not ok then finish(false, job); return false end
    local function run()
        repeat
            local success, complete = pcall(batch, job)
            if not success then finish(false, complete); return false end
            if complete then finish(true); return true end
            if not synchronous then C_Timer.After(0, run); return false end
        until false
    end
    return run()
end

local function provider()
    if GetLibQuestieDB then
        return GetLibQuestieDB(4, addonName)
    elseif LibQuestieDB and LibQuestieDB.RequireContract and LibQuestieDB.RequireContract(4) then
        return LibQuestieDB
    end
end

function data:connect()
    if self.status ~= "waiting" then return end
    if ns.settings and not (ns.settings.chainTab or ns.settings.chainTags) then return end
    local api = Questie and Questie.API
    if not api then finish(false); return end
    if not api.isReady then return end
    local ok, lib = pcall(provider)
    if not ok then finish(false, lib); return end
    if not lib then finish(false); return end
    self:initialize(lib)
end
