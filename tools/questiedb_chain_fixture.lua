-- From a QuestieDB checkout, pass the QZC root and installed Forever QuestieDB
-- directory. This runs the actual packaged DB through QuestieDB's WoW emulator.
local root, folder, faction = assert(arg[1]), assert(arg[2]), arg[3] or "Alliance"
local client = dofile("emulator/client.lua")
local metadata = dofile("emulator/metadata.lua")
local horde = faction == "Horde"
client.install({expansion = "Forever", faction = faction, raceId = horde and 2 or 1,
    raceName = horde and "Orc" or "Human", raceFile = horde and "Orc" or "Human"})
local toc = folder .. "/QuestieDB_Forever.toc"
local _, header = metadata.load(toc, "QuestieDB")
local lib = metadata.loadAddon(toc, "QuestieDB", folder)

-- The client, rather than the database, supplies area names and player state.
local areas = {[357] = "Feralas", [361] = "Felwood", [490] = "Un'Goro Crater", [618] = "Winterspring"}
C_Map = {GetAreaInfo = function(area) return areas[area] or ("Area " .. area) end}
C_QuestLog = {IsQuestFlaggedCompleted = function() return false end}
Questie = {API = {isReady = true}}
local tasks, ticks = {}, 0
C_Timer.After = function(_, callback) tasks[#tasks+1] = callback end
local addon, ns = "QuestieZoneCompletion", {}
for line in io.lines(root .. "/" .. addon .. ".toc") do
    local file = line:match("^(Chain%w+%.lua)%s*$")
    if file and file ~= "ChainDock.lua" and file ~= "ChainLog.lua" and file ~= "ChainPage.lua" then
        assert(loadfile(root .. "/" .. file))(addon, ns)
    end
end
local data, model, browse = ns.ChainData, ns.ChainModel, ns.ChainBrowse
model.init()
while #tasks > 0 do
    assert(next(data.DB) == nil, "published an incomplete database")
    table.remove(tasks, 1)()
    ticks = ticks + 1
    assert(ticks < 5000, "indexing stalled")
end
assert(data.status == "ready", data.error or data.status)
local total, missing, longest, possible = 0, 0, 0, 0
for _, id in ipairs(lib.Quest.GetAllIds()) do
    local name, q = lib.Quest.name(id), data.DB[id]
    if not name or name == "" then
        assert(not q)
        missing = missing + 1
    else
        assert(q and q[model.K.NAME] == name, id)
        total = total + 1
        local list, seen = model.buildChain(id, {}), {}
        for _, step in ipairs(list) do
            assert(data.DB[step] and not seen[step], id)
            seen[step] = true
        end
        assert(seen[id], id)
        longest = math.max(longest, #list)
        data:details(id)
        data:encounters(id)
        model.Info.repText(id)
        model.Req.list(id, {})
        model.bestFor(id)
        possible = possible + #(q[model.K.POSSIBLE] or {})
    end
end
local chain, _, _, _, related = model.buildChain(3909, {})
assert(#chain == 13 and chain[4] == 3909 and chain[11] == 4005 and chain[13] == 3962)
assert(related[1].kind == "helper" and related[1].id == 4041)
assert(data.DB[4005][model.K.ZONE] == "Felwood" and data.DB[4005][model.K.FZONE] == "Un'Goro Crater")
assert(#browse.search({query = "To Serve The Draenei"}, {}) > 0)
assert(#browse.zones({}) > 0 and #browse.search({gear = true}, {}) > 0)
print(("QuestieDB %s, %s: %d named quests, %d unnamed, %d possible reward links, longest chain %d, %d ticks")
    :format(header.Version, faction, total, missing, possible, longest, ticks))
