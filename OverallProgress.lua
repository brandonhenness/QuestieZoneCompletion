local _, ns = ...

local Overall = {}
ns.OverallProgress = Overall

local NAME, BATCH_SIZE, DELAY = "All known quests", 100, 0.01
local fields = {"completed", "total", "unknown", "excluded", "inProgress", "available", "missingRequirements",
    "zoneTotal", "repeatable", "alternatives", "unobtainable", "breadcrumbs"}
local latest, work, pending
local serial = 0
local step, schedule

local function failure(status, message, mode)
    return ns.ZoneProgress.Calculate({status = status, message = message, zoneName = NAME}, mode)
end

local function publish(request, result)
    if latest ~= request then return end
    latest, work = nil, nil
    result.scope = "overall"
    Overall.result = result
    local ok, err = pcall(request.callback, result)
    if not ok then Overall.lastError = tostring(err) end
end

schedule = function()
    if pending or not latest then return end
    if not C_Timer or type(C_Timer.After) ~= "function" then
        publish(latest, failure("unavailable", "Quest progress scheduling is unavailable.", latest.mode))
        return
    end
    pending = true
    local queuedFor = latest
    local ok, err = pcall(C_Timer.After, DELAY, function()
        pending = false
        local running = latest
        local ran, message = pcall(step)
        if not ran and latest and latest == running then
            Overall.lastError = tostring(message)
            publish(latest, failure("unavailable", "Overall Questie progress could not be read.", latest.mode))
        elseif not ran and latest then
            schedule()
        end
    end)
    if not ok then
        pending = false
        Overall.lastError = tostring(err)
        if latest == queuedFor then
            publish(latest, failure("unavailable", "Quest progress scheduling is unavailable.", latest.mode))
        elseif latest then
            schedule()
        end
    end
end

local function source(request)
    local ids, token = ns.Adapter:GetKnownQuestIds()
    if latest ~= request then return nil end
    if not ids then
        local snapshot = type(token) == "table" and token or {status = "unavailable", message = "Questie's known quests are unavailable."}
        publish(request, failure(snapshot.status or "unavailable", snapshot.message, request.mode))
        return nil
    end
    if type(ids) ~= "table" or token == nil then error("Questie membership contract changed") end
    return ids, token
end

local function restart(request)
    work = nil
    request.restarts = request.restarts + 1
    if request.restarts > 3 then
        publish(request, failure("incomplete", "Questie data changed while overall progress was being calculated.", request.mode))
    else
        schedule()
    end
end

local function complete(request, state)
    local result = state.result
    result.knownQuests, result.processedQuests = #state.ids, #state.ids
    if result.unknown > 0 or result.total == 0 then
        result.status = "incomplete"
        result.message = result.unknown > 0 and "Some known Questie entries could not be classified."
            or "Questie has no eligible known quests."
    else
        result.status = "ready"
        result.percent = 100 * result.completed / result.total
    end
    publish(request, result)
end

step = function()
    local request = latest
    if not request then return end
    local ids, token = source(request)
    if not ids or latest ~= request then return end
    if work and (work.ids ~= ids or work.token ~= token) then restart(request); return end
    if not work then
        local result = {status = "ready", zoneName = NAME, mode = request.mode}
        for _, name in ipairs(fields) do result[name] = 0 end
        work = {ids = ids, token = token, index = 1, result = result}
    end
    local state, chunk, expected = work, {}, {}
    for index = state.index, math.min(#ids, state.index + BATCH_SIZE - 1) do
        local id = ids[index]
        if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 or expected[id] then error("Malformed known quest IDs") end
        chunk[#chunk + 1], expected[id] = id, true
    end
    if #chunk == 0 then complete(request, state); return end
    local snapshot = ns.Adapter:GetQuestSnapshot(chunk, NAME)
    if latest ~= request then schedule(); return end
    if type(snapshot) ~= "table" or snapshot.status ~= "ready" then
        publish(request, failure(type(snapshot) == "table" and snapshot.status or "unavailable",
            type(snapshot) == "table" and snapshot.message or "Questie's quest batch is unavailable.", request.mode))
        return
    end
    local seen, count = {}, 0
    for _, record in ipairs(snapshot.quests or {}) do
        if not expected[record.id] or seen[record.id] then error("Questie returned unexpected overall quests") end
        seen[record.id], count = true, count + 1
    end
    if count ~= #chunk then
        publish(request, failure("incomplete", "Questie's overall quest data is incomplete.", request.mode))
        return
    end
    local currentIds, currentToken = source(request)
    if not currentIds or latest ~= request then return end
    if currentIds ~= ids or currentToken ~= token then restart(request); return end
    local result = ns.ZoneProgress.Calculate(snapshot, request.mode)
    for _, name in ipairs(fields) do state.result[name] = state.result[name] + result[name] end
    state.index = state.index + #chunk
    if state.index > #ids then complete(request, state) else schedule() end
end

function Overall:Request(mode, callback)
    if type(callback) ~= "function" then return false end
    serial = serial + 1
    latest = {serial = serial, mode = mode == "available" and "available" or "total", callback = callback, restarts = 0}
    work, self.result = nil, nil
    schedule()
    return true
end

function Overall:Cancel()
    serial = serial + 1
    latest, work, self.result = nil, nil, nil
    -- C_Timer.After has no cancellation handle. Its one already-queued callback
    -- becomes a no-op; later requests can reuse that slot without timer storms.
end
