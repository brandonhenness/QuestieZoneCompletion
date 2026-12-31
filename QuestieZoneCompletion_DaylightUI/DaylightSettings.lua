-- Use the tracker hook owner for the listing too, so General > Plugins shows
-- one card. The settings page only needs DaylightUI core.
local owner = ...
local ns, dui = _G.QuestieZoneCompletion, _G.DaylightUI
local config = ns and ns.Config
local api = type(dui) == "table" and dui.API
if not config or config.RefreshDaylight or type(api) ~= "table" or api.major ~= 1
    or type(dui.RegisterPlugin) ~= "function" or type(dui.RegisterModule) ~= "function" then return end

local function row(spec)
    if spec.action then
        return {type = "button", label = spec.label, desc = spec.desc, text = spec.text,
            func = spec.action, confirm = spec.confirm}
    end
    -- Keyless rows delegate reads, writes and individual resets to the same
    -- character settings as Blizzard's menu, independent of DaylightUI profiles.
    local item = {type = "toggle", label = spec.label, desc = spec.desc, get = spec.get,
        set = spec.set, default = function() return spec.default end}
    if spec.choices then
        item.type = "dropdown"
        item.choices = function()
            local values, order = {}, {}
            for index, choice in ipairs(spec.choices()) do
                values[choice[1]], order[index] = choice[2], choice[1]
            end
            return values, order
        end
    elseif spec.min then
        item.type, item.min, item.max, item.step, item.unit = "slider", spec.min, spec.max, spec.step, spec.unit
    end
    if spec.enabled then item.disabled = function() return not spec.enabled() end end
    if spec.shown then item.hidden = function() return not spec.shown() end end
    return item
end

-- External setters bypass DaylightUI's SettingChanged event. Refresh the open
-- panel (including search results) once for a batch of changes or a page reset.
local queued = false
local function refreshPanel()
    local panel = dui.OptionsPanel
    if panel and panel.IsShown and panel.IsShown() and panel.Refresh then panel.Refresh() end
end

local function requestRefresh()
    local panel = dui.OptionsPanel
    if queued or not panel or not panel.IsShown or not panel.IsShown() then return end
    if not C_Timer or not C_Timer.After then return refreshPanel() end
    queued = true
    C_Timer.After(0, function()
        queued = false
        pcall(refreshPanel)
    end)
end

local function register()
    local groups = {}
    for _, group in ipairs(config.groups) do
        local items = {}
        for _, spec in ipairs(group.items) do items[#items + 1] = row(spec) end
        groups[#groups + 1] = {label = group.label, items = items}
    end
    local icon
    if type(api.Media) == "function" then
        local ok, value = pcall(api.Media, "quest-ready.png")
        if ok then icon = value end
    end
    local title = "Questie Zone Completion"
    local plugin = dui:RegisterPlugin(owner, {
        addon = owner, title = title, short = "Zones", needs = {1, 1}, color = "FFD24A", icon = icon,
        blurb = "Track zone completion, browse quest chains and show chain steps in the quest log.",
    })
    if plugin and plugin.off then return end
    dui:RegisterModule(owner, {plugin = owner, label = title, options = {pages = {
        {id = "progress", label = "Zone completion", groups = groups,
            desc = "These settings apply to this character and are shared with WoW's AddOns menu."},
    }}})
    config.RefreshDaylight = requestRefresh
end

-- A changed options API must not break the tracker or Blizzard's settings.
local ok, err = pcall(register)
if not ok then
    config.daylightError = tostring(err)
    ns:Print("DaylightUI could not load the settings page. Use /qzc config to change settings.")
end
