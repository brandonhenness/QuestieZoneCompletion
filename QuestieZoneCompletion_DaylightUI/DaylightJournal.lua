-- DaylightUI draws its own journal over Blizzard's log. Its tracker can be
-- switched off independently, and journal clicks leave C_QuestLog untouched.
local owner = ...
local ns, dui = _G.QuestieZoneCompletion, _G.DaylightUI
local api = type(dui) == "table" and dui.API
if not ns or not ns.ChainLog or type(api) ~= "table" or api.major ~= 1
    or type(api.For) ~= "function" or type(api.GetSetting) ~= "function"
    or type(api.IsModuleEnabled) ~= "function" or type(dui.GetModule) ~= "function" then return end

local Journal, labels = {}, {}
ns.DaylightJournal = Journal
local native

local function enabled()
    local plugins = dui.Plugins and dui.Plugins.list
    local plugin = plugins and plugins[owner]
    if plugin and plugin.off then return false end
    local ok, active = pcall(api.IsModuleEnabled, "Quests")
    return ok and active == true
end

function Journal:IsActive()
    if not native or not enabled() then return false end
    local ok, active = pcall(api.GetSetting, "Quests", "journal")
    return ok and active == true
end

function Journal:Visible()
    local frame = native and native.frame
    return frame and frame.IsVisible and frame:IsVisible() and self:IsActive() or false
end

local function positive(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) == "number" and value > 0 then return value end
end

-- Use the same route as DaylightUI's tracker. OpenTo turns the map to the
-- quest and queues the details page if the log is still opening.
function Journal:OpenQuest(id)
    if not positive(id) or id % 1 ~= 0 or not self:IsActive() or type(native.OpenTo) ~= "function"
        or (InCombatLockdown and InCombatLockdown()) then return false end
    local ok, result = pcall(native.OpenTo, id)
    if not ok or result == false then return false end
    if not self:Visible() then return true end
    return native.S.page == "quest" and positive(native.S.quest) == id
end

local function selected(id)
    local state = native.S
    if positive(id) and Journal:Visible() and state.page == "quest" and positive(state.quest) == id then
        ns.ChainLog:Select(id)
    end
end

local function step(row)
    if not ns.settings.chainTags or type(row.quest) ~= "table" then return end
    local id = positive(row.quest.id)
    if id then return ns.ChainLog:Step(id) end
end

local function tag(row)
    local title = row.title
    if type(title) ~= "table" or not title.GetStringWidth or not title.GetWidth
        or not row.IsShown or not row:IsShown() then return end
    local value = step(row)
    if not value or (title.IsTruncated and title:IsTruncated()) then return end
    local label = labels[row]
    if not label then
        label = api.Text(row, "small", "LEFT")
        if not label then return end
        labels[row] = label
    end
    local dim = native.DIM
    if type(dim) == "table" and dim[3] then label:SetTextColor(dim[1], dim[2], dim[3])
    else label:SetTextColor(0.70, 0.70, 0.70) end
    label:SetText(value)
    -- DaylightUI limits the title's width to leave space for its type badge,
    -- party mark and progress. Put the step after the badge, within that budget.
    local text, width, suffix = positive(title:GetStringWidth()), positive(title:GetWidth()), positive(label:GetStringWidth())
    if not text or not width or not suffix or text + 5 + suffix > width then return label:Hide() end
    label:ClearAllPoints()
    if row.tag and row.tag.IsShown and row.tag:IsShown() then label:SetPoint("LEFT", row.tag, "RIGHT", 5, 0)
    else label:SetPoint("LEFT", title, "LEFT", text + 5, 0) end
    label:Show()
end

-- Unlike Blizzard's title pool, these rows are never tagged by QuestChain.
function Journal:Tags()
    for _, label in pairs(labels) do label:Hide() end
    if not self:Visible() then return false end
    local list = native.frame.list
    local stack = list and list.stack
    local pieces = stack and stack.pieces
    if ns.settings.chainTags and native.S.page == "list" and type(pieces) == "table"
        and type(api.Text) == "function" then
        for _, row in ipairs(pieces) do
            if type(row) == "table" and row.quest then tag(row) end
        end
    end
    return true
end

local function tip(row)
    if not Journal:Visible() or not GameTooltip or not GameTooltip.IsOwned or not GameTooltip:IsOwned(row) then return end
    local value = step(row)
    if value then
        GameTooltip:AddLine("Part " .. value .. " of a quest chain", 0.6, 0.8, 1)
        GameTooltip:Show()
    end
end

local function applied()
    ns.ChainLog:Tags()
    if ns.ChainDock and ns.ChainDock.RefreshStyle then ns.ChainDock:RefreshStyle() end
end

local function connect()
    if native or not enabled() then return end
    local ok, mod = pcall(dui.GetModule, dui, "Quests")
    if not ok or type(mod) ~= "table" then return end
    local journal = mod and mod.ns and mod.ns.Journal
    if type(journal) ~= "table" or type(journal.S) ~= "table" then return end
    local found, me = pcall(api.For, owner)
    if not found or type(me) ~= "table" or type(me.Hook) ~= "function" or type(me.Unhook) ~= "function" then return end
    local handles = {}
    for name, callback in pairs({
        ShowQuest = selected, FillList = function() Journal:Tags() end, Apply = applied, Tip = tip,
    }) do
        local handle = type(journal[name]) == "function" and me.Hook(journal, name, callback)
        if not handle then
            for _, h in ipairs(handles) do me.Unhook(h) end
            return
        end
        handles[#handles + 1] = handle
    end
    native = journal
    selected(journal.S.quest)
    applied()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, addon)
    if event == "PLAYER_LOGIN" or addon == "DaylightUI_Quests" then connect() end
end)
connect()
