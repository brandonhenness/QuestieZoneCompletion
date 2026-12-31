-- Observe the log after Blizzard lays out the rows. Only a user's explicit
-- quest click should change the selection or navigate the map.
local _, ns = ...
local M, B = ns.ChainModel, ns.ChainBrowse
local Log = {}
ns.ChainLog = Log
local events, currentPage, observedDetails
local labels, hooked = {}, {}
local lastPick, tracked, pendingFocus, shownQuest

local function superTrackedQuest()
    if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        local id = C_SuperTrack.GetSuperTrackedQuestID()
        if type(id) == "number" and id > 0 then return id end
    end
end

function Log:Selection()
    -- The tracker can focus a different quest while Blizzard's details still
    -- show the previous one. Keep the latest pick even when the page is closed.
    if pendingFocus or lastPick then return pendingFocus or lastPick end
    if ns.DaylightJournal and ns.DaylightJournal:Visible() then return end
    local details = QuestMapFrame and QuestMapFrame.DetailsFrame
    if details and details:IsVisible() and type(details.questID) == "number" and details.questID > 0 then
        return details.questID
    end
    return M.selectedQuest()
end

function Log:Step(id)
    if not M.DB[id] then return end
    local list = M.chainOf(id).list
    if #list > 1 then
        for index, quest in ipairs(list) do
            if id == quest then return index .. "/" .. #list end
        end
    end
end

local function tag(button)
    local text = button.Text
    if not text or not text.GetStringWidth or not button:IsShown() then return end
    local number = Log:Step(button.questID)
    if not number then return end
    local label = labels[button]
    if not label then
        label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        labels[button] = label
        label:SetTextColor(0.70, 0.70, 0.70)
        button:HookScript("OnEnter", function(self)
            local value = labels[self].value
            if not value or labels[self].questID ~= self.questID or not ns.settings.chainTags or QuestChain then return end
            if not GameTooltip:IsOwned(self) then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(M.DB[self.questID][M.K.NAME])
            end
            GameTooltip:AddLine("Part " .. value .. " of a quest chain", 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        button:HookScript("OnLeave", function(self)
            if labels[self].value and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
    end
    label.value, label.questID = number, button.questID
    label:SetText(number)
    local x = text:GetStringWidth() + 5
    -- Don't wrap a long title or crowd Spoken's play button and the checkbox.
    if x + label:GetStringWidth() <= text:GetWidth() and not (text.IsTruncated and text:IsTruncated()) then
        label:SetPoint("LEFT", text, "LEFT", x, 0)
        label:Show()
    end
end

function Log:Tags()
    for _, label in pairs(labels) do label.value = nil; label:Hide() end
    if ns.DaylightJournal and ns.DaylightJournal:Tags() then return end
    if not ns.settings.chainTags or QuestChain or not QuestScrollFrame or not QuestScrollFrame:IsVisible() then return end
    local pool = QuestScrollFrame.titleFramePool
    if pool and pool.EnumerateActive then
        for row in pool:EnumerateActive() do tag(row) end
    end
end

-- Map pin conventions adapted from Tom's QuestChain 1.0.7 (GPL-3.0),
-- 2026-12-30. Observe clicks only while our page is open, never consume them.
local function pin(focus)
    local id, dungeon
    while type(focus) == "table" and focus.GetParent do
        if focus == QuestMapFrame then return end
        if focus == WorldMapFrame then return id, dungeon end
        local data = rawget(focus, "data")
        if type(data) == "table" and rawget(focus, "UiMapID") then
            if rawget(focus, "miniMapIcon") or data.Type == "manual" then return end
            id = id or tonumber(data.questId or data.Id)
        else
            id = id or tonumber(rawget(focus, "questID"))
        end
        local journal = rawget(focus, "journalInstanceID")
        if journal or rawget(focus, "pinTemplate") == "DungeonEntrancePinTemplate" then
            dungeon = B.instanceName(rawget(focus, "name") or (journal and EJ_GetInstanceInfo and EJ_GetInstanceInfo(journal)))
        end
        focus = focus:GetParent()
    end
end

local down, x, y
local function mouse(event, button)
    if button ~= "LeftButton" then return end
    local start = down
    down = nil
    if not currentPage() or IsModifierKeyDown() then return end
    local foci = GetMouseFoci and GetMouseFoci()
    local focus = foci and foci[1] or (GetMouseFocus and GetMouseFocus())
    if event == "GLOBAL_MOUSE_DOWN" then
        down = focus
        x, y = GetCursorPosition()
    elseif focus and focus == start then
        local px, py = GetCursorPosition()
        if math.abs(x - px) + math.abs(y - py) > 6 then return end
        local id, dungeon = pin(focus)
        if M.DB[id] or dungeon then
            C_Timer.After(0, function()
                local page = currentPage()
                if page then page:Pin(id, dungeon) end
            end)
        end
    end
end

local pending, selected, tagsPending
local function update(id)
    local open = currentPage and currentPage()
    if type(id) == "number" and id > 0 then
        lastPick, pendingFocus, selected = id, nil, open and id or nil
    end
    if pending or not (open or pendingFocus) then return end
    pending = true
    C_Timer.After(0.08, function()
        -- Questie can clear Blizzard's automatic focus during QUEST_ACCEPTED.
        -- Only follow a native focus that survived the event burst.
        if pendingFocus then lastPick, selected, pendingFocus = pendingFocus, pendingFocus, nil end
        local page, pick = currentPage(), selected
        pending, selected = false, nil
        if page then page:Update(pick) end
    end)
end

-- An alternate journal may deliberately leave Blizzard's selection untouched.
function Log:Select(id)
    if ns.settings.chainTab and not (issecretvalue and issecretvalue(id))
        and type(id) == "number" and id > 0 and id % 1 == 0 then update(id) end
end

local function usableButton(button)
    if not button or (button.HasAccessConstraints and button:HasAccessConstraints()) then return end
    local scripted = Enum and Enum.ForbiddenAspect and Enum.ForbiddenAspect.ScriptedInput
    if scripted and button.HasAnyForbiddenAspects and button:HasAnyForbiddenAspects(scripted) then return end
    return button
end

local function titleFor(id)
    if not QuestLogQuests_GetQuestButton or not QuestMapFrame or not QuestMapFrame:IsShown() then return end
    local title = QuestLogQuests_GetQuestButton(id)
    if title and title.questID == id then return usableButton(title) end
end

local function trackerTitle(id)
    if IsModifiedClick and IsModifiedClick("QUESTWATCHTOGGLE") then return end
    for _, tracker in ipairs({QuestObjectiveTracker or false, CampaignQuestObjectiveTracker or false}) do
        if tracker and tracker.GetExistingBlock then
            local block = tracker:GetExistingBlock(id)
            local header = block and usableButton(block.HeaderButton)
            if header then return header end
        end
    end
end

-- Called from the actual row's PreClick. Let the client forward the click
-- to its own title. Calling QuestMapFrame_ShowQuestDetails directly from
-- addon Lua can taint subsequent world map interactions on Forever.
function Log:OpenQuest(button, id, entry)
    if not ns.settings.chainTab or not M.DB[id] or (InCombatLockdown and InCombatLockdown()) then return end
    local journal = ns.DaylightJournal
    local daylight = journal and journal:IsActive()
    entry = M.logEntry(id, entry)
    if not entry or (not daylight and InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()) then
        ns.ChainDetails.showArea(id, entry)
        return
    end
    local map = WorldMapFrame
    if QuestMapFrame and not QuestMapFrame:IsShown() and map and map.SetQuestLogPanelShown then
        map:SetQuestLogPanelShown(true)
        local toggle = map.SidePanelToggle
        if type(toggle) == "table" and toggle.Refresh then toggle:Refresh() end
    end
    if daylight then
        ns.ChainDetails.clearPreview()
        if journal:OpenQuest(id) then return true end
        ns.ChainDetails.showArea(id, entry)
        return
    end
    -- Opening the zone rebuilds the title pool and resets collapsed headers.
    -- Resolve by ID afterwards, even if a previous title appeared usable.
    if C_QuestLog and C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(id) end
    ns.ChainDetails.showArea(id, entry)
    if not button then return end
    local target = titleFor(id)
    if not target and QuestScrollFrame and QuestScrollFrame.ExpandHeaderForQuest then
        QuestScrollFrame:ExpandHeaderForQuest(id)
        target = titleFor(id)
    end
    target = target or trackerTitle(id)
    if target then
        button:SetAttribute("clickbutton1", target)
        return true
    end
end

-- Consume the log's echo of our click. The chain page already handled it,
-- including the expanded step and any previous search in its Back history.
function Log:Opened(id)
    lastPick, pendingFocus, selected = id, nil, nil
end

-- QuestMapFrame_UpdateAll calls ShowQuestDetails again on ordinary log
-- refreshes. Only a new detail page (or reopening one after Back) is a pick.
local function showDetails(id)
    -- DaylightUI leaves Blizzard's hidden details running under the journal.
    if ns.DaylightJournal and ns.DaylightJournal:Visible() then return end
    if shownQuest == id then return update() end
    shownQuest = id
    update(id)
end

local function tagsSoon()
    if tagsPending or not WorldMapFrame:IsVisible() then return end
    tagsPending = true
    C_Timer.After(0, function()
        tagsPending = false
        Log:Tags()
    end)
end

local function onEvent(_, event, key)
    if event == "GLOBAL_MOUSE_DOWN" or event == "GLOBAL_MOUSE_UP" then return mouse(event, key) end
    if event == "SUPER_TRACKING_CHANGED" then
        local id = superTrackedQuest()
        if id and C_SuperTrack.IsSuperTrackingQuest and not C_SuperTrack.IsSuperTrackingQuest() then return end
        if id ~= tracked then
            tracked, pendingFocus = id, id
            if id then update() end
        end
        return
    end
    if event == "QUEST_REMOVED" then
        if lastPick == key then lastPick, selected = nil, nil end
        if pendingFocus == key then pendingFocus = nil end
    end
    if event == "PLAYER_LEVEL_UP" or event == "UPDATE_FACTION" then M.invalidate() end
    if event ~= "QUEST_LOG_UPDATE" and event ~= "GROUP_ROSTER_UPDATE" then B.invalidate() end
    if event == "QUEST_LOG_UPDATE" then tagsSoon() end
    update()
end

function Log:Connect(map, getPage)
    currentPage = getPage
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", onEvent)
        if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
            tracked = superTrackedQuest()
            events:RegisterEvent("SUPER_TRACKING_CHANGED")
        end
        lastPick = lastPick or tracked or ns.Adapter:TrackerFocus()
        for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED",
            "PLAYER_LEVEL_UP", "UPDATE_FACTION", "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "ZONE_CHANGED_NEW_AREA",
            "GROUP_ROSTER_UPDATE", "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP"}) do
            events:RegisterEvent(event)
        end
        map:HookScript("OnShow", tagsSoon)
        tagsSoon()
    end
    ns.Adapter:ObserveTrackerFocus(update)
    local details = QuestMapFrame and QuestMapFrame.DetailsFrame
    if details and details ~= observedDetails then
        observedDetails = details
        shownQuest = details:IsShown() and details.questID or nil
        details:HookScript("OnShow", function() update() end)
        details:HookScript("OnHide", function(self)
            -- A hidden parent can leave the same details page open.
            if not self:IsShown() then shownQuest = nil end
            tagsSoon()
        end)
    end
    for name, callback in pairs({
        QuestLogQuests_Update = tagsSoon,
        QuestMapFrame_ShowQuestDetails = showDetails,
        QuestMapFrame_OpenToQuestDetails = update,
        QuestMapFrame_CloseQuestDetails = function() shownQuest = nil end,
        QuestLog_SetSelection = function() update() end,
    }) do
        if not hooked[name] and type(_G[name]) == "function" then
            hooksecurefunc(name, callback)
            hooked[name] = true
        end
    end
end
