local addonName, ns = ...
-- Shared with the optional DaylightUI companion; quest data stays in this addon.
_G.QuestieZoneCompletion = ns
local frame = CreateFrame("Frame")
local pending, layoutPending, initialized, startupRetries = false, false, false, 0
local overallDirty, overallRunning, overallGeneration = true, false, 0
local overallMode
local warned = {}

function ns:Print(message)
    print("|cffffd100Questie Zone Completion:|r " .. tostring(message))
end

local function warnOnce(message)
    if not warned[message] then
        warned[message] = true
        ns:Print(message)
    end
end

local function wantsOverall()
    return ns.settings and ns.settings.showOverall == true and ns.settings.visible ~= false
end

local function progressMode()
    return ns.settings and ns.settings.progressMode == "available" and "available" or "total"
end

local function calculating()
    return {status = "calculating", zoneName = "Overall progress", mode = progressMode(),
        message = "Calculating quest progress."}
end

function ns:InvalidateOverall()
    overallGeneration = overallGeneration + 1
    overallDirty = true
    if self.OverallProgress and overallRunning then self.OverallProgress:Cancel() end
    overallRunning = false
    if wantsOverall() then
        local repaint = not self.overallProgress or self.overallProgress.status ~= "calculating"
        self.overallProgress = calculating()
        if repaint then self:RequestLayoutRefresh() end
    else
        self.overallProgress = nil
    end
end

local function refreshOverall()
    if not wantsOverall() then
        if overallRunning and ns.OverallProgress then ns.OverallProgress:Cancel() end
        overallRunning, overallDirty, ns.overallProgress = false, true, nil
        return
    end
    local mode = progressMode()
    if overallMode and overallMode ~= mode then ns:InvalidateOverall() end
    if not overallDirty then return end
    overallDirty = false
    overallMode = mode
    ns.overallProgress = calculating()
    if not ns.OverallProgress then
        ns.overallProgress = {status = "unavailable", zoneName = "Overall progress", mode = mode,
            message = "Overall quest progress is unavailable. Update the addon and restart WoW."}
        return
    end
    local generation = overallGeneration
    overallRunning = true
    -- One quest-count setting applies to every bar. A mode change invalidates
    -- both an old result and any in-flight calculation before it can publish.
    ns.OverallProgress:Request(mode, function(progress)
        if generation ~= overallGeneration or mode ~= progressMode() or not wantsOverall() then return end
        overallRunning = false
        ns.overallProgress = progress
        ns:RequestLayoutRefresh()
    end)
end

function ns:Refresh()
    local snapshot = self.Adapter:Snapshot()
    self.progress = self.ZoneProgress.Calculate(snapshot, self.settings.progressMode)
    self.sectionProgress = {}
    if self.progress.zoneId then self.sectionProgress[self.progress.zoneId] = self.progress end
    if self.settings.attachToTracker and self.settings.trackerPlacement ~= "above" and self.settings.sectionScope == "all"
        and self.Adapter.GetGroupSnapshot then
        local sections
        if self.DaylightIntegration and self.DaylightIntegration:IsSelected() then
            sections = self.DaylightIntegration:GetSections()
        elseif self.Adapter.GetTrackerSections then
            sections = self.Adapter:GetTrackerSections()
        end
        for _, section in ipairs(sections or {}) do
            if section.groupId and not self.sectionProgress[section.groupId] then
                local group = self.Adapter:GetGroupSnapshot(section.groupId, section.groupName)
                self.sectionProgress[section.groupId] = self.ZoneProgress.Calculate(group, self.settings.progressMode)
            end
        end
    end
    refreshOverall()
    self.UI:Render(self.progress, self.sectionProgress, self.overallProgress)
    if snapshot.status == "unavailable" then warnOnce(snapshot.message) end
    -- Bounded startup recovery for temporarily unavailable initialization; public on-ready
    -- handles arbitrarily long valid startups without a permanent polling loop.
    if snapshot.status == "waiting" and startupRetries < 5 then
        startupRetries = startupRetries + 1
        C_Timer.After(2, function() self:RequestRefresh() end)
    end
end

function ns:RequestLayoutRefresh()
    if not initialized or layoutPending then return end
    layoutPending = true
    -- Tracker formatting/resize notifications only repaint our widget, not the quest index.
    C_Timer.After(0.1, function()
        layoutPending = false
        ns.UI:ApplySettings()
    end)
end

local function observeTracker()
    if ns.DaylightIntegration then ns.DaylightIntegration:Connect() end
    if ns.Adapter.ObserveTrackerLayout then
        ns.Adapter:ObserveTrackerLayout(function() ns:RequestLayoutRefresh() end)
    end
end

local daylightRequested, daylightDeferred = false, false
local function loadDaylightSupport()
    local addons = C_AddOns
    if daylightRequested or ns.DaylightIntegration or not addons or type(addons.IsAddOnLoaded) ~= "function"
        or type(addons.LoadAddOn) ~= "function" then return end
    -- The settings page needs only DaylightUI core. Tracker hooks can connect
    -- later if the optional Quests module loads. Ignore a core still loading.
    local checked, present, ready = pcall(addons.IsAddOnLoaded, "DaylightUI")
    if not checked or not present or ready == false then return end
    daylightDeferred = InCombatLockdown and InCombatLockdown()
    if daylightDeferred then return end

    -- LoadAddOn may dispatch ADDON_LOADED synchronously. A disabled or missing
    -- companion also needs no further attempts until the next UI reload.
    daylightRequested = true
    local ok, loaded, reason = pcall(addons.LoadAddOn, "QuestieZoneCompletion_DaylightUI")
    if (not ok or not loaded) and reason ~= "DISABLED" then
        warnOnce("DaylightUI support could not load. Reinstall both Questie Zone Completion folders, then reload.")
    end
end

local function connect()
    loadDaylightSupport()
    local ok, message = ns.Adapter:Connect(function()
        if ns.ChainData then ns.ChainData:connect() end
        observeTracker()
        ns:RequestRefresh()
    end, function(_, objectiveIndex, reason)
        local objectiveOnly = ns.Adapter.IsObjectiveOnlyUpdate
            and ns.Adapter:IsObjectiveOnlyUpdate(objectiveIndex, reason)
        ns:RequestRefresh(not objectiveOnly)
    end)
    if not ok then warnOnce(message) end
    observeTracker()
end

function ns:RequestRefresh(overallChanged)
    if not initialized then return end
    -- Invalidate before the debounce guard: a running batch must never publish
    -- mixed quest state while an already-pending refresh is settling.
    if overallChanged ~= false then self:InvalidateOverall() end
    if pending then return end
    pending = true
    -- Fixed-window coalescing cannot starve under a continuous stream of quest events.
    C_Timer.After(0.35, function()
        pending = false
        ns:Refresh()
    end)
end

local events = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
    "PLAYER_LEVEL_UP", "UPDATE_FACTION", "SKILL_LINES_CHANGED", "SPELLS_CHANGED",
    "PLAYER_REGEN_ENABLED",
}

frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == addonName and not initialized then
            QuestieZoneCompletionDB = ns.Config.Initialize(QuestieZoneCompletionDB)
            ns.settings = QuestieZoneCompletionDB
            initialized = true
            if ns.ChainDock then ns.ChainDock:Initialize() end
            ns.UI:Create()
            ns.UI:ApplySettings()
            local registered, message = ns.Config.RegisterSettings()
            if not registered then warnOnce(message) end
            SLASH_QUESTIEZONECOMPLETION1 = "/qzc"
            SlashCmdList.QUESTIEZONECOMPLETION = function(message) ns.Config.HandleCommand(message) end
            for _, gameEvent in ipairs(events) do frame:RegisterEvent(gameEvent) end
            connect()
            ns:RequestRefresh()
        elseif initialized and (name == "Questie" or name == "QuestieDB" or name == "DaylightUI"
            or name == "DaylightUI_Quests" or name == "QuestieZoneCompletion_DaylightUI") then
            connect()
            ns:RequestRefresh()
        end
    elseif initialized then
        local overallChanged = event ~= "ZONE_CHANGED" and event ~= "ZONE_CHANGED_INDOORS"
            and event ~= "ZONE_CHANGED_NEW_AREA" and event ~= "PLAYER_REGEN_ENABLED"
        ns:RequestRefresh(overallChanged)
        if event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" then
            -- Forever can deliver turn-in events late. A second bounded read lets
            -- Questie's asynchronously maintained eligibility settle.
            if not ns.settlePending then
                ns.settlePending = true
                C_Timer.After(2, function()
                    ns.settlePending = false
                    ns:RequestRefresh()
                end)
            end
        elseif event == "PLAYER_ENTERING_WORLD" then
            connect()
        elseif event == "PLAYER_REGEN_ENABLED" then
            if daylightDeferred then
                daylightDeferred = false
                loadDaylightSupport()
            end
            -- Embedded geometry and scale changes wait until Questie's combat
            -- restrictions have ended; this does not need a quest-data scan.
            ns:RequestLayoutRefresh()
        end
    end
end)
frame:RegisterEvent("ADDON_LOADED")
