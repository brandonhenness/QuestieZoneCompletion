local _, ns = ...
local Adapter = {}
ns.Adapter = Adapter

local function failure(status, message, zoneName)
    return { status = status, message = message, zoneName = zoneName }
end

local function import(name)
    -- ImportModule creates absent modules in some revisions. Inspect the registry first.
    local loader = QuestieLoader
    if type(loader) ~= "table" or type(loader.ImportModule) ~= "function"
        or type(loader._modules) ~= "table" or type(loader._modules[name]) ~= "table" then
        error("Questie module unavailable: " .. name)
    end
    return loader:ImportModule(name)
end

function Adapter:TrackerFocus()
    local char = Questie and Questie.db and Questie.db.char
    local id = char and char.TrackerFocus
    if type(id) == "number" and id > 0 then return id end
end

-- Use Questie's Forever zone overrides even when the client's map tree
-- hasn't populated yet. ZoneDB is initialized after the modules load.
function Adapter:ZoneMapID(name)
    local modules = QuestieLoader and QuestieLoader._modules
    local zones = modules and modules.ZoneDB
    if not zones or not zones.GetAreaIdByName or not zones.GetUiMapIdByAreaId then return end
    local ok, area = pcall(zones.GetAreaIdByName, zones, name)
    if not ok or type(area) ~= "number" or area <= 0 then return end
    local found, id = pcall(zones.GetUiMapIdByAreaId, zones, area)
    if found and type(id) == "number" and id > 0 then return id end
end

-- Questie can locate an objective or finisher when Blizzard has no quest POI.
function Adapter:ShowQuestOnMap(id)
    local modules = QuestieLoader and QuestieLoader._modules
    local tracker = modules and modules.TrackerUtils
    if not tracker or type(tracker.ShowQuestOnMap) ~= "function" then return false end
    local ok, opened = pcall(tracker.ShowQuestOnMap, id)
    return ok and opened == true
end

-- The focus button, tracker menu and Questie.API all use this method. A failed
-- focus attempt leaves TrackerFocus unchanged, so check the result before use.
function Adapter:ObserveTrackerFocus(callback)
    local modules = QuestieLoader and QuestieLoader._modules
    local utils = modules and modules.TrackerUtils
    if type(utils) ~= "table" or utils == self.focusHook or type(utils.FocusQuest) ~= "function" then return end
    local ok, err = pcall(hooksecurefunc, utils, "FocusQuest", function(_, id)
        if not id or id ~= self:TrackerFocus() then return end
        local called, reason = pcall(callback, id)
        if not called then self.trackerError = tostring(reason) end
    end)
    if ok then self.focusHook = utils else self.trackerError = tostring(err) end
end

-- Read only what Questie already shares. Never request or broadcast logs.
function Adapter:QuestParty(id)
    if not IsInGroup or not IsInGroup() then return end
    local modules = QuestieLoader and QuestieLoader._modules
    local comms = modules and modules.QuestieComms
    local logs = comms and comms.remoteQuestLogs
    local players = logs and logs[id]
    if type(players) ~= "table" then return end
    local visibility, lines = modules.CommsVisibility, {}
    for name, objectives in pairs(players) do
        if type(name) == "string" and type(objectives) == "table"
            and (UnitInParty(name) or UnitInRaid(name)) and UnitIsConnected(name)
            and not UnitIsUnit(name, "player")
            and (not visibility or not visibility.ShouldShowPartyObjective
                or visibility:ShouldShowPartyObjective(name, id)) then
            local ready = true
            for _, objective in pairs(objectives) do
                if type(objective) ~= "table" or not objective.finished then ready = false; break end
            end
            lines[#lines + 1] = name .. (ready and " is ready to turn in." or " is on this quest.")
        end
    end
    if #lines > 0 then table.sort(lines); return lines end
end

function Adapter:Connect(onReady, onUpdate)
    if not Questie or not LibQuestieDB then
        return false, "Install and enable compatible Forever versions of Questie and QuestieDB."
    end
    local api = Questie.API
    if type(api) ~= "table" or type(api.RegisterOnReady) ~= "function"
        or type(api.RegisterForQuestUpdates) ~= "function"
        or type(LibQuestieDB.RequireContract) ~= "function" then
        return false, "Questie integration is outdated. Update Questie and QuestieDB, then reload."
    end
    local ok, supported = pcall(LibQuestieDB.RequireContract, 4)
    if not ok or not supported then
        return false, "QuestieDB contract 4 is required. Update QuestieDB, then reload."
    end
    if self.boundAPI == api then
        return true
    end
    -- Public callbacks have no unregister operation. Never append duplicate listeners.
    local registered, err = pcall(function()
        if not self.updateBound then
            api.RegisterForQuestUpdates(onUpdate)
            self.updateBound = true
        end
        api.RegisterOnReady(onReady)
    end)
    if not registered then
        self.lastError = tostring(err)
        return false, "Questie's callback interface changed. Update both addons and reload."
    end
    self.boundAPI = api
    return true
end

function Adapter:IsObjectiveOnlyUpdate(objectiveIndex, reason)
    local enums = Questie and Questie.API and Questie.API.Enums
    local triggers = enums and enums.QuestUpdateTriggerReason
    return type(objectiveIndex) == "number" and objectiveIndex > 0 and objectiveIndex % 1 == 0
        and type(triggers) == "table" and type(triggers.QUEST_UPDATED) == "number"
        and reason == triggers.QUEST_UPDATED or false
end

local function questCategories(journey, db, quests)
    local modules = QuestieLoader._modules
    local classifier = modules.JourneyQuestCategories
    if classifier ~= nil then
        -- Questie 12.19 replaced the private zone tree with per-quest categories.
        -- Read these directly: Collect builds UI nodes and can yield in a thread.
        if type(classifier) ~= "table" or type(classifier.Get) ~= "function"
            or type(classifier.IsListed) ~= "function" then error("Journey classification contract changed") end
        local keys = {log = "a", available = "a", completed = "c", later = "p",
            repeatable = "r", unobtainable = "u"}
        local categories = {}
        for id in pairs(quests) do
            local group = {}
            categories[id] = group
            local listed = classifier.IsListed(id)
            if type(listed) ~= "boolean" then error("Invalid Journey listing state") end
            if not listed then
                group.excluded = true
            else
                local category = classifier.Get(id)
                if category ~= nil then
                    local key = keys[category]
                    if not key then error("Unknown Journey category") end
                    group[key] = true
                end
                -- Breadcrumbs remain ordinary quests in the new classifier.
                local breadcrumb = db.QueryQuestSingle(id, "breadcrumbForQuestId")
                group.b = type(breadcrumb) == "number" and breadcrumb > 0
            end
        end
        return categories
    end
    local byZone = type(journey.private) == "table" and journey.private.questsByZone
    if type(byZone) ~= "table" or type(byZone.CategorizeQuests) ~= "function" then
        error("Journey classification contract changed")
    end
    local tree = byZone:CategorizeQuests(quests)
    if type(tree) ~= "table" then error("Journey returned no categories") end
    local categories, present = {}, {}
    for _, group in ipairs(tree) do
        local key = group.value
        if key ~= "a" and key ~= "c" and key ~= "p" and key ~= "r" and key ~= "u"
            and key ~= "b" and key ~= "h" then
            error("Unknown Journey category")
        end
        if present[key] or type(group.children) ~= "table" then error("Malformed Journey category") end
        present[key] = true
        for _, child in ipairs(group.children) do
            local id = child.value
            if type(id) ~= "number" or not quests[id] then error("Unexpected Journey quest") end
            categories[id] = categories[id] or {}
            categories[id][key] = true
        end
    end
    for _, key in ipairs({ "a", "c", "p", "r", "u", "b" }) do
        if not present[key] then error("Missing Journey category") end
    end
    return categories
end

local function snapshot(groupId, groupName, questSet)
    local zoneName = groupName or GetRealZoneText() or "Unknown zone"
    if not Questie or not LibQuestieDB then
        return failure("unavailable", "Questie and QuestieDB are required.", zoneName)
    end
    if type(LibQuestieDB.RequireContract) ~= "function" or not LibQuestieDB.RequireContract(4) then
        return failure("unavailable", "Update QuestieDB to a version supporting contract 4.", zoneName)
    end
    if not Questie.API or not Questie.API.isReady then
        return failure("waiting", "Waiting for Questie to finish initializing.", zoneName)
    end
    if not C_QuestLog or type(C_QuestLog.IsQuestFlaggedCompleted) ~= "function"
        or type(C_QuestLog.IsOnQuest) ~= "function" then
        return failure("unavailable", "The Forever character quest APIs are unavailable.", zoneName)
    end
    local journey, db = import("QuestieJourney"), import("QuestieDB")
    if type(journey.zoneMap) ~= "table"
        or type(db.QuestPointers) ~= "table" or type(db.QueryQuestSingle) ~= "function"
        or type(db.IsRepeatable) ~= "function" or type(db.IsDoableVerbose) ~= "function"
        or type(db.IsDailyQuest) ~= "function" or type(db.IsWeeklyQuest) ~= "function"
        or type(db.IsMonthlyQuest) ~= "function"
        or type(db.DoableStates) ~= "table" then
        error("Journey classification contract changed")
    end
    local zoneId, quests = groupId, questSet
    if quests == nil then
        local player, zones = import("QuestiePlayer"), import("ZoneDB")
        zoneId = groupId or player:GetCurrentZoneId()
        if not zoneId then return failure("incomplete", "The current zone could not be resolved.", zoneName) end
        -- Journey groups subzones and alternative dungeon areas under their parent area.
        if groupId == nil then zoneId = zones:GetParentZoneId(zoneId) or zoneId end
        quests = journey.zoneMap[zoneId]
    end
    if type(quests) ~= "table" or not next(quests) then
        return failure("incomplete", "Questie has no known quest group for this zone.", zoneName)
    end
    local categories = questCategories(journey, db, quests)
    local result = { status = "ready", zoneName = zoneName, zoneId = zoneId, quests = {} }
    for id in pairs(quests) do
        local record = { id = id }
        result.quests[#result.quests + 1] = record
        local group = categories[id] or {}
        record.breadcrumb = group.b == true
        local primaryCount = 0
        for _, key in ipairs({ "a", "c", "p", "r", "u" }) do
            if group[key] then primaryCount = primaryCount + 1 end
        end
        local name = db.QuestPointers[id] and db.QueryQuestSingle(id, "name")
        if primaryCount > 1 or type(name) ~= "string" or name == "" then
            record.unknown = true
        elseif group.excluded then
            record.eligible = false
        else
            local repeatable = db.IsRepeatable(id)
            local daily, weekly, monthly = db.IsDailyQuest(id), db.IsWeeklyQuest(id), db.IsMonthlyQuest(id)
            if type(repeatable) ~= "boolean" or type(daily) ~= "boolean"
                or type(weekly) ~= "boolean" or type(monthly) ~= "boolean" then
                record.unknown = true
            elseif repeatable or daily or weekly or monthly then
                record.repeatable = true
            elseif group.a or group.c or group.p then
                local completed = C_QuestLog.IsQuestFlaggedCompleted(id)
                local inProgress = C_QuestLog.IsOnQuest(id)
                if type(completed) ~= "boolean" or type(inProgress) ~= "boolean" then
                    record.unknown = true
                elseif group.c and not completed and not inProgress then
                    -- Journey marks exclusive alternatives and some child quests completed.
                    record.alternative = true
                else
                    record.eligible, record.completed = true, completed
                    record.inProgress = not completed and inProgress
                    record.missingRequirements = group.p == true and not completed and not inProgress
                end
            elseif group.u then
                record.eligible, record.unobtainable = false, true
            elseif group.r then
                record.unknown = true -- A non-repeatable in the repeatable group is contradictory.
            else
                local _, _, reason = db.IsDoableVerbose(id, false, true, false)
                local states = db.DoableStates
                if reason ~= nil and (reason == states.WRONG_RACE or reason == states.WRONG_CLASS
                    or reason == states.BLACKLISTED) then
                    record.eligible = false
                else
                    record.unknown = true
                end
            end
        end
    end
    return result
end

function Adapter:Snapshot()
    local ok, result = pcall(snapshot)
    if ok then return result end
    self.lastError = tostring(result)
    return failure("unavailable", "Questie data could not be read. Update both addons, then /qzc refresh.")
end

function Adapter:GetGroupSnapshot(groupId, groupName)
    if type(groupId) ~= "number" or groupId == 0 or groupId % 1 ~= 0 then
        return failure("unavailable", "Questie's quest category could not be resolved.", groupName)
    end
    local ok, result = pcall(snapshot, groupId, groupName)
    if ok then return result end
    self.lastError = tostring(result)
    return failure("unavailable", "Questie's quest category could not be read.", groupName)
end

-- Overall progress enumerates only Journey's already-built membership map.
-- The map is immutable in the inspected Questie; replacement invalidates this
-- structural cache. Character-state events invalidate the separate batch job.
function Adapter:GetKnownQuestIds()
    local ok, ids, source = pcall(function()
        if not Questie or not LibQuestieDB then
            return nil, failure("unavailable", "Questie and QuestieDB are required.", "All known quests")
        end
        if type(LibQuestieDB.RequireContract) ~= "function" or not LibQuestieDB.RequireContract(4) then
            return nil, failure("unavailable", "Update QuestieDB to a version supporting contract 4.", "All known quests")
        end
        if not Questie.API or not Questie.API.isReady then
            return nil, failure("waiting", "Waiting for Questie to finish initializing.", "All known quests")
        end
        local map = import("QuestieJourney").zoneMap
        if type(map) ~= "table" then error("Journey membership map unavailable") end
        if self.knownQuestIndex and self.knownQuestIndex.source == map then
            return self.knownQuestIndex.ids, map
        end
        local seen, result = {}, {}
        for groupId, members in pairs(map) do
            if type(groupId) ~= "number" or groupId == 0 or groupId % 1 ~= 0 or type(members) ~= "table" then
                return nil, failure("incomplete", "Some Questie categories could not be read.", "All known quests")
            end
            for id, included in pairs(members) do
                if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 or included ~= true then
                    return nil, failure("incomplete", "Some Questie memberships could not be read.", "All known quests")
                end
                if not seen[id] then seen[id] = true; result[#result + 1] = id end
            end
        end
        table.sort(result)
        self.knownQuestIndex = {source = map, ids = result}
        return result, map
    end)
    if not ok then
        self.lastError = tostring(ids)
        return nil, failure("unavailable", "Questie's known quests could not be read.", "All known quests")
    end
    return ids, source
end

-- Shares every eligibility/completion decision with the existing zone adapter.
-- A batch is just another read-only quest set passed to Journey's classifier.
function Adapter:GetQuestSnapshot(ids, name)
    name = name or "All known quests"
    local ok, result = pcall(function()
        if type(ids) ~= "table" then error("Expected quest IDs") end
        local quests, length, count = {}, #ids, 0
        for index, id in pairs(ids) do
            if type(index) ~= "number" or index < 1 or index > length or index % 1 ~= 0
                or type(id) ~= "number" or id <= 0 or id % 1 ~= 0 then error("Malformed quest IDs") end
            quests[id], count = true, count + 1
        end
        if count ~= length then error("Sparse quest IDs") end
        return snapshot(nil, name, quests)
    end)
    if ok then return result end
    self.lastError = tostring(result)
    return failure("unavailable", "Questie's quest batch could not be read.", name)
end

-- TrackerBaseFrame owns the unprotected Questie tracker frame in the inspected
-- revision. Return an existing frame only; never force Questie initialization.
function Adapter:GetTrackerAnchor()
    local ok, anchor = pcall(function()
        if not Questie or not Questie.API or not Questie.API.isReady
            or not Questie.db or not Questie.db.profile or not Questie.db.profile.trackerEnabled then
            return nil
        end
        local tracker, base = import("QuestieTracker"), import("TrackerBaseFrame")
        local frame = base.baseFrame
        if tracker.started and base.IsInitialized and frame
            and type(frame.GetEffectiveScale) == "function" and type(frame.IsShown) == "function"
            and type(frame.GetObjectType) == "function" and frame:GetObjectType() == "Frame" then
            return frame
        end
    end)
    if not ok then
        self.trackerError = tostring(anchor)
        return nil
    end
    return anchor
end

function Adapter:IsTrackerInteracting()
    local ok, interacting = pcall(function()
        local modules = QuestieLoader and QuestieLoader._modules
        local base = type(modules) == "table" and modules.TrackerBaseFrame
        if type(base) ~= "table" then return false end
        local frame = base.baseFrame
        return base.isSizing == true or base.isMoving == true
            or (frame and (frame.isSizing == true or frame.isMoving == true)) or false
    end)
    return ok and interacting or false
end

-- Internal tracker surfaces used only by the optional runtime layout extension.
-- Keep discovery here so an upstream change can disable embedding independently
-- of progress data and the existing external attachment.
function Adapter:GetTrackerIntegration()
    local anchor = self:GetTrackerAnchor()
    if not anchor then return nil end
    local ok, context = pcall(function()
        local tracker, base = import("QuestieTracker"), import("TrackerBaseFrame")
        local header, quest, utils = import("TrackerHeaderFrame"), import("TrackerQuestFrame"), import("TrackerUtils")
        local headerFrame, questFrame = header.headerFrame, quest.questFrame
        if type(Questie.db.char) ~= "table" or type(Questie.db.char.isTrackerExpanded) ~= "boolean"
            or not headerFrame or not questFrame or not questFrame.ScrollChildFrame
            or type(utils.HasQuest) ~= "function" then return nil end
        for _, target in ipairs({{tracker, "UpdateHeight"}, {tracker, "UpdateWidth"},
            {tracker, "UpdateFormatting"}, {quest, "PositionTrackedQuestsFrame"}}) do
            if type(target[1][target[2]]) ~= "function" then return nil end
        end
        return {
            baseFrame = anchor, headerFrame = headerFrame, questFrame = questFrame,
            tracker = tracker, base = base, header = header, quest = quest,
            profile = Questie.db.profile, char = Questie.db.char,
            hasQuests = function() return utils.HasQuest() end,
        }
    end)
    if not ok then self.trackerError = tostring(context); return nil end
    return context
end

-- Section rows are an optional, newer tracker surface. Older compatible
-- trackers retain the compact current-zone summary.
function Adapter:GetTrackerSectionContext()
    local context = self:GetTrackerIntegration()
    if not context then return nil end
    local ok, result = pcall(function()
        context.pool, context.section = import("TrackerLinePool"), import("QuestSection")
        context.lineBuilder, context.layout = import("LineBuilder"), import("TrackerLayout")
        context.data, context.utils = import("TrackerData"), import("TrackerUtils")
        local required = {
            {context.pool, "GetHighestIndex"}, {context.pool, "GetLine"},
            {context.pool, "ResetLinesForChange"}, {context.section, "Draw"},
            {context.lineBuilder, "AddHeader"}, {context.data, "GetQuests"},
            {context.utils, "GetQuestGroupName"}, {context.tracker, "IsTrackedByQuestie"},
        }
        for _, target in ipairs(required) do
            if type(target[1][target[2]]) ~= "function" then return nil end
        end
        return context
    end)
    if not ok then self.trackerError = tostring(result); return nil end
    return result
end

local function journeyIndex(adapter, journey)
    local map = journey.zoneMap
    if type(map) ~= "table" then return nil end
    if adapter.groupIndex and adapter.groupIndex.source == map then return adapter.groupIndex.byQuest end
    local byQuest = {}
    -- Index Journey's already-built groups once, never rebuild or query the
    -- quest database on layout refreshes. Multiple memberships remain explicit.
    for groupId, members in pairs(map) do
        if type(groupId) == "number" and groupId ~= 0 and groupId % 1 == 0 and type(members) == "table" then
            for questId, included in pairs(members) do
                if included and type(questId) == "number" and questId > 0 and questId % 1 == 0 then
                    byQuest[questId] = byQuest[questId] or {}
                    byQuest[questId][groupId] = true
                end
            end
        end
    end
    adapter.groupIndex = {source = map, byQuest = byQuest}
    return byQuest
end

local function resolveGroup(ids, byQuest)
    local candidates
    for _, questId in ipairs(ids) do
        local memberships = byQuest[questId]
        if not memberships then return nil end
        if not candidates then
            candidates = {}
            for groupId in pairs(memberships) do candidates[groupId] = true end
        else
            for groupId in pairs(candidates) do
                if not memberships[groupId] then candidates[groupId] = nil end
            end
        end
    end
    if not candidates then return nil end
    local first = next(candidates)
    if first and next(candidates, first) == nil then return first end
end

function Adapter:ResolveQuestGroup(questIds)
    local ok, groupId = pcall(function()
        if not Questie or not Questie.API or not Questie.API.isReady or type(questIds) ~= "table"
            or #questIds == 0 or #questIds > 1000 then return nil end
        local ids, seen = {}, {}
        for _, id in ipairs(questIds) do
            if (issecretvalue and issecretvalue(id)) or type(id) ~= "number" or id <= 0 or id % 1 ~= 0 then return nil end
            if not seen[id] then ids[#ids + 1], seen[id] = id, true end
        end
        local index = journeyIndex(self, import("QuestieJourney"))
        return index and resolveGroup(ids, index) or nil
    end)
    if not ok then self.trackerError = tostring(groupId); return nil end
    return groupId
end

local function hasZoneGroups(context)
    local modules = QuestieLoader and QuestieLoader._modules
    local sorter = type(modules) == "table" and modules.Sorter
    if type(sorter) == "table" and type(sorter.GetSorts) == "function" then
        -- Questie 12.18 separates zone and quest sorting and removes the old
        -- setting. Its active zone definition also rejects generic headings.
        local _, zoneSort = sorter.GetSorts()
        return type(zoneSort) == "table" and type(zoneSort.order) == "function"
    end
    local sort = context.profile.trackerSortObjectives
    return sort == "byZone" or sort == "byZonePlayerProximity" or sort == "byZonePlayerProximityReversed"
end

function Adapter:GetTrackerSections()
    local ok, sections = pcall(function()
        local context = self:GetTrackerSectionContext()
        if not context then return {} end
        if not hasZoneGroups(context) then return {} end
        local index = journeyIndex(self, import("QuestieJourney"))
        if not index then return {} end
        local count = context.pool.GetHighestIndex()
        if type(count) ~= "number" or count < 0 or count > 1000 or count % 1 ~= 0 then return {} end
        local result, current = {}, nil
        for lineIndex = 1, count do
            local line = context.pool.GetLine(lineIndex)
            if line and line.mode == "zone" then
                local key = line.expandZone and line.expandZone.zoneId
                current = nil
                if type(key) == "string" and key ~= "" then
                    current = {key = key, line = line, index = lineIndex, groupName = key,
                        questIds = {}, seen = {}, collapsed = context.char.collapsedZones
                            and context.char.collapsedZones[key] == true or false}
                    result[#result + 1] = current
                end
            elseif current and line and line.mode == "quest" and line.Quest then
                local id = line.Quest.Id
                if type(id) == "number" and id > 0 and id % 1 == 0 and not current.seen[id] then
                    current.seen[id] = true
                    current.questIds[#current.questIds + 1] = id
                end
            end
        end
        local tracked = context.data.GetQuests()
        if type(tracked) ~= "table" then return {} end
        for _, section in ipairs(result) do
            -- Collapsed headers have no title rows. Recover membership from
            -- Questie's cached quests using its own grouping function.
            if section.collapsed and #section.questIds == 0 then
                for _, quest in pairs(tracked) do
                    local id = quest.Id
                    if type(id) == "number" and id > 0 and id % 1 == 0
                        and context.tracker.IsTrackedByQuestie(id)
                        and context.utils.GetQuestGroupName(quest) == section.key and not section.seen[id] then
                        section.seen[id] = true
                        section.questIds[#section.questIds + 1] = id
                    end
                end
            end
            section.groupId = resolveGroup(section.questIds, index)
            section.seen = nil
        end
        return result
    end)
    if not ok then self.trackerError = tostring(sections); return {} end
    return sections
end

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function color(r, g, b, a)
    if not finite(r) or not finite(g) or not finite(b) then return nil end
    local result = { math.max(0, math.min(1, r)), math.max(0, math.min(1, g)), math.max(0, math.min(1, b)) }
    if finite(a) then result[4] = math.max(0, math.min(1, a)) end
    return result
end

function Adapter:GetTrackerStyle()
    local ok, style = pcall(function()
        if not Questie or not Questie.API or not Questie.API.isReady
            or not Questie.db or type(Questie.db.profile) ~= "table" then return nil end
        local profile = Questie.db.profile
        local result = {
            leftInset = 14, rightInset = 30,
            sectionLeftInset = 10, sectionRightInset = 34,
            headerFontSize = finite(profile.trackerFontSizeHeader) and profile.trackerFontSizeHeader > 0
                and profile.trackerFontSizeHeader <= 64 and profile.trackerFontSizeHeader or 12,
            zoneFontSize = finite(profile.trackerFontSizeZone) and profile.trackerFontSizeZone > 0
                and profile.trackerFontSizeZone <= 64 and profile.trackerFontSizeZone or 12,
            outline = type(profile.trackerFontOutline) == "string" and profile.trackerFontOutline or "",
            headerColor = { 1, 0.82, 0 }, textColor = { 1, 1, 1 },
            zoneColor = {192 / 255, 192 / 255, 192 / 255},
            backdropEnabled = profile.trackerBackdropEnabled == true,
            borderEnabled = profile.trackerBackdropEnabled == true and profile.trackerBorderEnabled == true,
            backdropColor = { 0, 0, 0, 0 }, borderColor = { 1, 1, 1, 0 },
        }
        local backdrop = profile.trackerBackdropColor
        if type(backdrop) == "table" then
            result.backdropColor = color(backdrop.r, backdrop.g, backdrop.b, backdrop.a) or result.backdropColor
            result.borderColor[4] = result.backdropColor[4] or 0
        end
        if type(Questie.ColorizeRGB) == "function" then
            result.headerColor = color(Questie:ColorizeRGB("gold")) or result.headerColor
            result.textColor = color(Questie:ColorizeRGB("white")) or result.textColor
        end
        -- Read rendered typography first so custom font files and actual header flags match.
        local modules = QuestieLoader and QuestieLoader._modules
        local pool = type(modules) == "table" and modules.TrackerLinePool
        local first
        if pool then
            local getter = type(pool.GetFirstLine) == "function" and pool.GetFirstLine or pool.GetLine
            if type(getter) == "function" then
                local found, line = pcall(getter, 1)
                if found then first = line end
            end
        end
        local zoneLabel = first and first.mode == "zone" and first.label
        if zoneLabel then
            -- Native headers carry an inline C0C0C0 color, which can override
            -- GetTextColor. Read that prefix without parsing localized names.
            pcall(function()
                if type(zoneLabel.GetFont) == "function" then
                    local path, size, flags = zoneLabel:GetFont()
                    if type(path) == "string" and path ~= "" then result.zoneFont = path end
                    if finite(size) and size > 0 and size <= 64 then result.zoneFontSize = size end
                    if type(flags) == "string" then result.zoneOutline = flags end
                end
                if type(zoneLabel.GetTextColor) == "function" then
                    result.zoneColor = color(zoneLabel:GetTextColor()) or result.zoneColor
                end
                if type(zoneLabel.GetText) == "function" then
                    local value = zoneLabel:GetText()
                    local r, g, b
                    if type(value) == "string" then r, g, b = value:match("^|c%x%x(%x%x)(%x%x)(%x%x)") end
                    if r then result.zoneColor = {tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255} end
                end
            end)
        end
        local header = type(modules) == "table" and modules.TrackerHeaderFrame
        local label = header and header.headerFrame and header.headerFrame.trackedQuests
            and header.headerFrame.trackedQuests.label
        if label and type(label.GetFont) == "function" then
            local path, size, flags = label:GetFont()
            if type(path) == "string" and path ~= "" then result.headerFont = path end
            if finite(size) and size > 0 and size <= 64 then result.headerFontSize = size end
            if type(flags) == "string" then result.headerOutline = flags end
        end
        if label and type(label.GetTextColor) == "function" then
            result.headerColor = color(label:GetTextColor()) or result.headerColor
        end
        -- Questie already loads LibSharedMedia; access that registered library without bundling it.
        if LibStub then
            local found, media = pcall(function() return LibStub("LibSharedMedia-3.0", true) end)
            if found and media and type(media.Fetch) == "function" then
                local fetched, path = pcall(media.Fetch, media, "font", profile.trackerFontObjective, true)
                if fetched and type(path) == "string" and path ~= "" then result.font = path end
                if not result.headerFont then
                    fetched, path = pcall(media.Fetch, media, "font", profile.trackerFontHeader, true)
                    if fetched and type(path) == "string" and path ~= "" then result.headerFont = path end
                end
                if not result.zoneFont and type(profile.trackerFontZone) == "string" and profile.trackerFontZone ~= "" then
                    fetched, path = pcall(media.Fetch, media, "font", profile.trackerFontZone, true)
                    if fetched and type(path) == "string" and path ~= "" then result.zoneFont = path end
                end
            end
        end
        result.font = result.font or result.headerFont
        result.zoneFont = result.zoneFont or result.font
        -- Progress values sit beside native zone names, so their synced size
        -- follows that resolved font rather than Questie's objective text.
        result.fontSize = result.zoneFontSize
        result.zoneOutline = result.zoneOutline or result.outline
        result.headerOutline = result.headerOutline or result.outline
        local layout = type(modules) == "table" and modules.TrackerLayout
        if layout then
            if finite(layout.MARGIN_LEFT) and layout.MARGIN_LEFT >= 0 and layout.MARGIN_LEFT <= 256 then
                result.leftInset = layout.MARGIN_LEFT
            end
            if finite(layout.MARGIN_RIGHT) and layout.MARGIN_RIGHT >= 0 and layout.MARGIN_RIGHT <= 256 then
                result.rightInset = layout.MARGIN_RIGHT
            end
        end
        if first and type(first.GetPoint) == "function" then
            pcall(function()
                local point, _, relativePoint, x = first:GetPoint(1)
                if point == "TOPLEFT" and relativePoint == "TOPLEFT" and finite(x) and x >= 0 and x <= 256 then
                    result.sectionLeftInset = x
                end
            end)
        end
        result.sectionRightInset = math.max(0, result.leftInset + result.rightInset - result.sectionLeftInset)
        local anchor = self:GetTrackerAnchor()
        if anchor then
            if type(anchor.GetWidth) == "function" then
                local width = anchor:GetWidth()
                if finite(width) and width > 0 and width <= 4096 then result.width = width end
            end
            if type(anchor.GetBackdropColor) == "function" then
                result.backdropColor = color(anchor:GetBackdropColor()) or result.backdropColor
            end
            if type(anchor.GetBackdropBorderColor) == "function" then
                result.borderColor = color(anchor:GetBackdropBorderColor()) or result.borderColor
            end
        end
        if result.width then
            -- Questie grows the base while drawing, but does not revisit the
            -- early header widths. Only its final live width and shared margins
            -- define the content width after a resize or reset.
            result.contentWidth = math.max(1, result.width - result.leftInset - result.rightInset)
        end
        if not result.backdropEnabled then result.backdropColor[4] = 0 end
        if not result.borderEnabled then result.borderColor[4] = 0 end
        return result
    end)
    if not ok then self.trackerError = tostring(style); return nil end
    return style
end

-- Use the same handlers Questie installs on its header and quest rows. In particular,
-- OnDragStop queues Questie's own position persistence; do not write TrackerLocation here.
function Adapter:StartTrackerDrag()
    if self.trackerDrag then return false, "Questie's tracker is already moving." end
    if InCombatLockdown() then return false, "Move Questie's tracker after combat." end
    if type(IsControlKeyDown) ~= "function" or not IsControlKeyDown() then
        return false, "Hold Ctrl to move Questie's tracker."
    end
    local frame = self:GetTrackerAnchor()
    if not frame then return false, "Questie's tracker is unavailable." end
    local loaded, base = pcall(import, "TrackerBaseFrame")
    if not loaded or type(base.OnDragStart) ~= "function" or type(base.OnDragStop) ~= "function" then
        return false, "Questie's tracker movement interface changed. Update both addons."
    end
    if base.isMoving ~= false or base.isSizing == true then
        return false, "Questie's tracker is already moving or resizing."
    end
    local stop = base.OnDragStop
    local ok, started = pcall(base.OnDragStart, frame, "LeftButton")
    if not ok or started ~= true or base.isMoving ~= true or base.baseFrame ~= frame then
        -- A changed handler may fail after beginning movement. Clean up only our attempt.
        if base.baseFrame == frame and base.isMoving == true then pcall(stop, frame, "LeftButton") end
        if not ok then self.trackerError = tostring(started) end
        return false, "Questie could not start moving. Release Shift/Alt and close chat, then Ctrl-drag."
    end
    self.trackerDrag = { frame = frame, module = base, stop = stop }
    return true
end

function Adapter:StopTrackerDrag()
    local drag = self.trackerDrag
    if not drag then return true end
    if drag.module.isMoving ~= true then
        -- Questie's modifier handler may finish first when Ctrl is released.
        self.trackerDrag = nil
        return true
    end
    -- Use the captured stop function even if the module registry or Ctrl state changes.
    -- Questie's stop path also deliberately works when combat begins during a drag.
    local ok, err = pcall(drag.stop, drag.frame, "LeftButton")
    if ok and drag.module.isMoving ~= true then
        self.trackerDrag = nil
        return true
    end
    self.trackerError = not ok and tostring(err) or "Questie's movement handler did not finish."
    return false, "Questie could not finish moving its tracker. Release the mouse and reload if it remains stuck."
end

function Adapter:ObserveTrackerLayout(callback)
    if type(callback) ~= "function" or type(hooksecurefunc) ~= "function" then return false end
    local anchor = self:GetTrackerAnchor()
    if not anchor then return false end
    local ok, tracker, base = pcall(function() return import("QuestieTracker"), import("TrackerBaseFrame") end)
    if not ok then self.trackerError = tostring(tracker); return false end
    self.layoutHooks = self.layoutHooks or {}
    local targets = {
        { tracker, "Update" }, { tracker, "UpdateFormatting" }, { tracker, "UpdateWidth" }, { base, "Update" },
        -- Existing Questie hover fading updates these methods. Resample its current
        -- colors through the coalesced layout callback; never run our own fade ticker.
        { anchor, "SetBackdropColor" }, { anchor, "SetBackdropBorderColor" },
    }
    for _, entry in ipairs(targets) do
        local object, name = entry[1], entry[2]
        self.layoutHooks[object] = self.layoutHooks[object] or {}
        if type(object[name]) == "function" and not self.layoutHooks[object][name] then
            local hooked, err = pcall(hooksecurefunc, object, name, function()
                local called, callbackError = pcall(callback)
                if not called then self.trackerError = tostring(callbackError) end
            end)
            if not hooked then self.trackerError = tostring(err); return false end
            self.layoutHooks[object][name] = true
        end
    end
    return true
end

function Adapter:SetTrackerHover(inside)
    if not self:GetTrackerAnchor() then return end
    local ok, err = pcall(function()
        local fade = import("TrackerFadeTicker")
        local handler = inside and fade.Unfade or fade.Fade
        if type(handler) == "function" then handler() end
    end)
    if not ok then self.trackerError = tostring(err) end
end

function Adapter:GetTrackerIcon()
    local icon = type(Questie) == "table" and type(Questie.icons) == "table" and Questie.icons.complete
    if type(icon) == "string" and string.find(icon, "%S") then return icon end
    if finite(icon) and icon > 0 and icon % 1 == 0 then return icon end
end

function Adapter:OpenTrackerSettings()
    if InCombatLockdown() then return false, "Open Questie tracker settings after combat." end
    local ok, message = pcall(function()
        if not Questie or not Questie.API or not Questie.API.isReady then
            return "Questie is not ready yet."
        end
        local engine = import("QuestieOptionsEngine")
        -- Questie's native canvases are named by mode and untranslated tab key.
        -- Discover their registered category by frame identity, never a guessed
        -- numeric ID or a localized 'Tracker' name shared with another addon.
        local canvas = _G.QuestieOptionsTab_Blizz_tracker
        local settings, panel = Settings, SettingsPanel
        if type(engine.tabs) ~= "table" or type(engine.tabs.tracker) ~= "table" or not canvas
            or type(canvas.tab) ~= "table" or canvas.tab.key ~= "tracker"
            or type(settings) ~= "table" or type(settings.OpenToCategory) ~= "function"
            or type(settings.GetCategory) ~= "function" or not panel
            or type(panel.GetAllCategories) ~= "function" or type(panel.GetLayout) ~= "function" then
            return "Questie's Tracker settings are unavailable. Open Options > AddOns > Questie > Tracker."
        end
        local roots = panel:GetAllCategories()
        if type(roots) ~= "table" then return "Questie's Tracker settings are not registered yet." end
        local queue, seen, selected = {}, {}, nil
        for _, category in ipairs(roots) do queue[#queue + 1] = category end
        local index = 1
        while index <= #queue do
            local category = queue[index]
            index = index + 1
            if type(category) == "table" and not seen[category] then
                seen[category] = true
                local layout = panel:GetLayout(category)
                if layout and type(layout.GetFrame) == "function" and layout:GetFrame() == canvas then
                    if selected then return "Questie's Tracker settings category is ambiguous. Reload the UI." end
                    selected = category
                end
                if type(category.GetSubcategories) == "function" then
                    local children = category:GetSubcategories()
                    if type(children) ~= "table" then return "The AddOns settings category interface changed. Reload the UI." end
                    for _, child in ipairs(children) do queue[#queue + 1] = child end
                end
            end
        end
        if not selected or type(selected.GetID) ~= "function" then
            return "Questie's Tracker settings are not registered yet. Open Options > AddOns > Questie > Tracker."
        end
        local id = selected:GetID()
        if not finite(id) or id <= 0 or id % 1 ~= 0 or settings.GetCategory(id) ~= selected then
            return "Questie's Tracker settings category could not be verified. Reload the UI."
        end
        settings.OpenToCategory(id)
    end)
    if not ok then
        self.lastError = tostring(message)
        return false, "Questie's Tracker settings could not be opened. Open Options > AddOns > Questie > Tracker."
    end
    return message == nil, message
end

function Adapter:OpenJourney()
    if InCombatLockdown() then return false, "Open Questie's Journey after combat." end
    local ok, message = pcall(function()
        if not Questie or not Questie.API or not Questie.API.isReady then
            return "Questie is not ready yet."
        end
        local journey = import("QuestieJourney")
        -- Questie 12.19 replaced the AceGUI tabs with a lazy-built window.
        -- Its opening entry point selects the zone view without toggling an
        -- already-open window closed or reaching into that window's state.
        if type(journey.OpenTab) == "function" then
            if type(journey.IsShown) ~= "function" then
                return "Questie's Journey interface changed. Update both addons."
            end
            if journey.OpenTab("zone") ~= true or not journey:IsShown() then
                return "Questie's Journey is not ready yet."
            end
            return
        end
        local tabs = journey.tabGroup
        if type(journey.IsShown) ~= "function" or type(journey.ToggleJourneyWindow) ~= "function"
            or type(tabs) ~= "table" or type(tabs.SelectTab) ~= "function" or type(tabs.tablist) ~= "table" then
            return "Questie's Journey interface changed. Update both addons."
        end
        -- AceGUI SelectTab records even unknown values without firing the selection
        -- callback. Verify the actual tab exists before opening a different view.
        local hasZoneTab = false
        for _, tab in ipairs(tabs.tablist) do
            if type(tab) == "table" and tab.value == "zone" and not tab.disabled then hasZoneTab = true end
        end
        if not hasZoneTab then return "Questie's Quests by Zone tab is unavailable. Update both addons." end
        if not journey:IsShown() then journey:ToggleJourneyWindow() end
        if not journey:IsShown() then return "Questie's Journey is not ready yet." end
        -- The verified tab callback rebuilds Quests by Zone and remembers that view.
        -- Select after opening because ToggleJourneyWindow first restores the old tab.
        tabs:SelectTab("zone")
        local status = tabs.status or tabs.localstatus
        if type(status) ~= "table" or status.selected ~= "zone" then
            return "Questie's Quests by Zone tab could not be selected. Update both addons."
        end
    end)
    if not ok then
        self.lastError = tostring(message)
        return false, "Questie's Quests by Zone could not be opened. Update both addons."
    end
    return message == nil, message
end
