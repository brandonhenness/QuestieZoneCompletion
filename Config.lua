local _, ns = ...

local Config = {}
ns.Config = Config

local defaults = {
    schemaVersion = 7,
    visible = true,
    collapsed = false,
    scale = 1,
    syncTextSize = true,
    textSize = 12,
    opacity = 0.85,
    hideComplete = false,
    progressMode = "available",
    attachToTracker = true,
    trackerPlacement = "embedded",
    sectionScope = "all",
    showOverall = true,
    chainTab = true,
    chainTags = true,
    x = -300,
    y = 100,
}

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function bounded(value, fallback, minimum, maximum)
    if not finite(value) then return fallback end
    return math.max(minimum, math.min(maximum, value))
end

local function textSize(value)
    return math.floor(bounded(value, defaults.textSize, 8, 32) + 0.5)
end

function Config.GetTextSize(nativeSize, fallback)
    if ns.settings and ns.settings.syncTextSize == false then
        return textSize(ns.settings.textSize)
    end
    return bounded(nativeSize, bounded(fallback, defaults.textSize, 6, 32), 6, 32)
end

-- Keep only the filter switches. Search text, zones, log contents and history
-- belong to a single browsing session.
function Config.ChainFilters(source)
    local filters = {}
    if type(source) ~= "table" then return filters end
    for _, key in ipairs({"near", "chains", "unfinished"}) do
        if source[key] == true then filters[key] = true end
    end
    if source.gear == true then
        filters.gear = true
    elseif type(source.gear) == "table" then
        for i = 2, 4 do
            if source.gear[i] == true then
                filters.gear = filters.gear or {}
                filters.gear[i] = true
            end
        end
    end
    return filters
end

function Config.Initialize(saved)
    local source = type(saved) == "table" and saved or {}
    local settings = {}
    for key, value in pairs(defaults) do
        settings[key] = value
        if type(value) == "boolean" and type(source[key]) == "boolean" then
            settings[key] = source[key]
        end
    end
    settings.scale = bounded(source.scale, defaults.scale, 0.6, 1.8)
    settings.textSize = textSize(source.textSize)
    settings.chainFilters = Config.ChainFilters(source.chainFilters)
    settings.opacity = bounded(source.opacity, defaults.opacity, 0, 1)
    settings.x = bounded(source.x, defaults.x, -10000, 10000)
    settings.y = bounded(source.y, defaults.y, -10000, 10000)
    if source.progressMode == "available" or source.progressMode == "total" then
        settings.progressMode = source.progressMode
    end
    if source.trackerPlacement == "embedded" or source.trackerPlacement == "above" then
        settings.trackerPlacement = source.trackerPlacement
    end
    if source.sectionScope == "current" or source.sectionScope == "all" then
        settings.sectionScope = source.sectionScope
    end
    -- Apply the new display defaults once. Independent placement and its saved
    -- position stay independent; subsequent reloads retain schema-7 choices.
    if not finite(source.schemaVersion) or source.schemaVersion % 1 ~= 0 or source.schemaVersion < 7 then
        settings.sectionScope, settings.showOverall = defaults.sectionScope, defaults.showOverall
        if settings.attachToTracker then settings.trackerPlacement = "embedded" end
    end
    -- Version 1's opt-in scope and lock state are deliberately retired. Existing
    -- display preferences and position survive; progress is shown after migration.
    return settings
end

local nativeSettings, nativeGetters, nativeValues = {}, {}, {}
local category
local registrationStarted = false
local registrationError
local refreshing = false

function Config.RefreshControls()
    if refreshing then return end
    refreshing = true
    for key, setting in pairs(nativeSettings) do
        local value = nativeGetters[key]()
        if value ~= nativeValues[key] then
            nativeValues[key] = value
            setting:NotifyUpdate()
        end
    end
    if Config.RefreshDaylight then pcall(Config.RefreshDaylight) end
    refreshing = false
end

local function apply()
    if ns.UI then ns.UI:ApplySettings() end
    if ns.ChainDock then ns.ChainDock:ApplySettings() end
    Config.RefreshControls()
end

local TEXT_SYNC_POPUP = "QUESTIE_ZONE_COMPLETION_DISABLE_TEXT_SYNC"
local pendingTextSync
local textSyncRecommendation = "For the best match, change Zone name text size in Questie > Tracker settings instead."

local function daylightSelected()
    local integration = ns.DaylightIntegration
    if integration and type(integration.IsSelected) == "function" then
        local ok, selected = pcall(integration.IsSelected, integration)
        return ok and selected == true
    end
    return false
end

local function trackerTextRecommendation()
    if daylightSelected() then
        return textSyncRecommendation .. "\n\nDaylightUI currently supplies the synced zone text size. Change DaylightUI's text settings instead."
    end
    return textSyncRecommendation
end

local function cancelTextSyncWarning()
    local pending = pendingTextSync
    pendingTextSync = nil
    if pending and type(StaticPopup_Hide) == "function" then
        pcall(StaticPopup_Hide, TEXT_SYNC_POPUP, pending)
    end
end

local function consumeTextSyncWarning(data)
    if not data or pendingTextSync ~= data then return false end
    pendingTextSync = nil
    return ns.settings == data.settings and ns.settings.syncTextSize == true
end

local textSyncDialog = {
    text = textSyncRecommendation .. "\n\nDisable sync and use a custom text size?",
    button1 = "Use custom size",
    button2 = "Keep syncing",
    button3 = "Questie settings",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnAccept = function(_, data)
        if not consumeTextSyncWarning(data) then return end
        ns.settings.syncTextSize = false
        -- The original setter has returned. Both menus need the confirmed value.
        apply()
        ns:RequestRefresh()
    end,
    OnCancel = function(_, data)
        if pendingTextSync == data then pendingTextSync = nil end
    end,
    OnHide = function(_, data)
        if pendingTextSync == data then pendingTextSync = nil end
    end,
    OnAlt = function(_, data)
        if not consumeTextSyncWarning(data) then return end
        local adapter = ns.Adapter
        if not adapter or type(adapter.OpenTrackerSettings) ~= "function" then
            ns:Print("Open Options > AddOns > Questie > Tracker to change Zone name text size.")
            return
        end
        local ok, opened, reason = pcall(adapter.OpenTrackerSettings, adapter)
        if not ok or opened ~= true then
            ns:Print(ok and reason or "Questie's tracker settings could not be opened. Use Options > AddOns > Questie > Tracker.")
        end
    end,
}

local function requestCustomTextSize()
    if pendingTextSync then return end
    local recommendation = trackerTextRecommendation()
    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function"
        or type(StaticPopup_Hide) ~= "function" then
        ns:Print(recommendation .. " The text-size warning is unavailable; syncing remains enabled.")
        return
    end
    if StaticPopupDialogs[TEXT_SYNC_POPUP] and StaticPopupDialogs[TEXT_SYNC_POPUP] ~= textSyncDialog then
        ns:Print("The text-size warning could not be registered; syncing remains enabled. " .. recommendation)
        return
    end
    textSyncDialog.text = recommendation .. "\n\nDisable sync and use a custom text size?"
    StaticPopupDialogs[TEXT_SYNC_POPUP] = textSyncDialog
    local data = {settings = ns.settings}
    pendingTextSync = data
    local ok, dialog = pcall(StaticPopup_Show, TEXT_SYNC_POPUP, nil, nil, data)
    if not ok or not dialog then
        if pendingTextSync == data then cancelTextSyncWarning() end
        ns:Print("The text-size warning could not be shown; syncing remains enabled. " .. recommendation)
    end
end

function Config.Reset()
    cancelTextSyncWarning()
    for key in pairs(ns.settings) do ns.settings[key] = nil end
    for key, value in pairs(defaults) do ns.settings[key] = value end
    ns.settings.chainFilters = {}
    apply()
    ns:RequestRefresh()
end

function Config.ToggleCollapsed()
    ns.settings.collapsed = not ns.settings.collapsed
    apply()
end

-- Both settings hosts bind to these same per-character values. Neither needs
-- the other menu to have registered, nor a copy of the settings in a profile.
local function display()
    if not ns.settings.attachToTracker then return "standalone" end
    return ns.settings.trackerPlacement == "above" and "above" or "embedded"
end

local function displayChoices()
    local tracker = daylightSelected() and "DaylightUI" or "Questie"
    return {
        {"embedded", "Inside " .. tracker, "Put progress inside the active quest tracker."},
        {"above", "Above " .. tracker, "Keep progress above the active quest tracker."},
        {"standalone", "Separate window", "Use this character's independently positioned display."},
    }
end

local function option(key, label, desc, spec)
    spec = spec or {}
    spec.key, spec.label, spec.desc = key, label, desc
    spec.default = key == "display" and defaults.trackerPlacement or defaults[key]
    spec.get = key == "display" and display or function() return ns.settings[key] end
    function spec.set(value, source)
        if type(value) ~= type(spec.default) then return false end
        if spec.choices then
            local valid = false
            for _, choice in ipairs(spec.choices()) do
                if value == choice[1] then valid = true; break end
            end
            if not valid then return false end
        elseif key == "textSize" then
            value = textSize(value)
        elseif spec.min then
            value = bounded(value, spec.default, spec.min, spec.max)
        end
        if spec.get() == value then return false end
        if key == "syncTextSize" and value == false then
            requestCustomTextSize()
            return false
        elseif key == "display" then
            -- Commit the compound choice before any repaint or settings callback.
            ns.settings.attachToTracker = value ~= "standalone"
            if value ~= "standalone" then ns.settings.trackerPlacement = value end
        else
            ns.settings[key] = value
        end
        -- Blizzard already notifies its own control. Repeating that notification
        -- would play its checkbox sound twice.
        if source == "blizzard" then nativeValues[key] = spec.get() end
        apply()
        ns:RequestRefresh()
        return true
    end
    return spec
end

Config.groups = {
    {label = "Display", items = {
        option("visible", "Show progress", "Show quest progress in the chosen display."),
        option("showOverall", "Show overall progress",
            "Count each eligible quest once across all Questie categories for this character. Excludes repeatable, unobtainable and unconfirmed alternative quests."),
        option("display", "Display",
            "Use DaylightUI's tracker when active, otherwise Questie's. Use /dui unlock for DaylightUI or Ctrl-drag for Questie and the separate window.",
            {choices = displayChoices}),
    }},
    {label = "Quest progress", items = {
        option("progressMode", "Quest count",
            "Count completed, in-progress and available quests. Choose All eligible quests to include quests with unmet requirements.",
            {choices = function() return {
                {"available", "Available quests", "Completed, in-progress and available quests. Excludes unmet requirements."},
                {"total", "All eligible quests", "Also include quests with unmet requirements."},
            } end}),
        option("sectionScope", "Progress bars",
            "Choose which headings get bars inside the active tracker. Each bar counts the full group, including quests outside your log.",
            {choices = function() return {
                {"current", "Current zone", "Show progress beneath the current zone's heading when present."},
                {"all", "All tracked categories", "Show progress for tracked zones, dungeons and profession categories with known Questie groups."},
            } end}),
        option("hideComplete", "Hide completed bars",
            "Hide each bar when every quest included by Quest count is completed."),
    }},
    {label = "Appearance", items = {
        option("syncTextSize", "Sync text size with tracker",
            "Match the active tracker's zone-name size for counts and percentages. Turn off to choose a custom text size."),
        option("textSize", "Text size", "Choose the text size in points when sync is off.",
            {min = 8, max = 32, step = 1, format = function(value) return string.format("%d pt", value) end,
             parent = "syncTextSize", enabled = function() return ns.settings.syncTextSize == false end}),
        option("scale", "Scale", "Adjust progress display size in the separate window or active quest tracker.",
            {min = 0.6, max = 1.8, step = 0.05, unit = "x", format = function(value) return string.format("%.2fx", value) end}),
        option("opacity", "Background opacity",
            "Adjust the Separate window background opacity. Attached displays follow the active tracker's background.",
            {min = 0, max = 1, step = 0.05, unit = "%", shown = function() return not ns.settings.attachToTracker end,
             format = function(value) return string.format("%d%%", math.floor(value * 100 + 0.5)) end}),
    }},
    {label = "Quest chains", items = {
        option("chainTab", "Show Quest Chain tab",
            "Browse quest chains beside the windowed world map. This replaces QuestChain's docked map panel while enabled."),
        option("chainTags", "Show chain steps in the quest log",
            "Show chain progress in the quest log or DaylightUI Journal. If QuestChain is running, it handles the Blizzard log."),
    }},
    {label = "Actions", items = {
        {label = "Display defaults", text = "Reset", action = Config.Reset, confirm = true,
            desc = "Restore this character's display, progress mode and position defaults."},
        {label = "Quest data", text = "Refresh", action = function() ns:RequestRefresh() end,
            desc = "Refresh this zone's quest progress from Questie."},
    }},
}

local function nativeControl(spec)
    local key = spec.key
    local kind = spec.choices and Settings.VarType.String or spec.min and Settings.VarType.Number or Settings.VarType.Boolean
    local setting = Settings.RegisterProxySetting(category, "QuestieZoneCompletion_" .. key,
        kind, spec.label, spec.default, spec.get, function(value) spec.set(value, "blizzard") end)
    nativeSettings[key], nativeGetters[key], nativeValues[key] = setting, spec.get, spec.get()
    if spec.choices then
        return Settings.CreateDropdown(category, setting, function()
            local options = Settings.CreateControlTextContainer()
            for _, choice in ipairs(spec.choices()) do options:Add(unpack(choice)) end
            return options:GetData()
        end, spec.desc)
    elseif spec.min then
        local options = Settings.CreateSliderOptions(spec.min, spec.max, spec.step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, spec.format)
        return Settings.CreateSlider(category, setting, options, spec.desc)
    end
    return Settings.CreateCheckbox(category, setting, spec.desc)
end

local function addNativeControl(layout, controls, spec)
    if spec.action then
        if type(CreateSettingsButtonInitializer) == "function" then
            layout:AddInitializer(CreateSettingsButtonInitializer(spec.label, spec.text, spec.action, spec.desc, true))
        end
        return
    end
    local control = nativeControl(spec)
    controls[spec.key] = control
    if spec.parent then control:SetParentInitializer(controls[spec.parent], spec.enabled) end
    if spec.shown and control then
        if type(control.AddShownPredicate) == "function" then
            control:AddShownPredicate(spec.shown)
        elseif type(control.AddModifyPredicate) == "function" then
            control:AddModifyPredicate(spec.shown)
        end
    end
end

function Config.RegisterSettings()
    if registrationStarted then return category ~= nil and not registrationError, registrationError end
    local required = { "RegisterVerticalLayoutCategory", "RegisterAddOnCategory", "RegisterProxySetting",
        "CreateCheckbox", "CreateSlider", "CreateSliderOptions", "CreateDropdown", "CreateControlTextContainer" }
    if type(Settings) ~= "table" or type(Settings.VarType) ~= "table" then
        return false, "Blizzard's AddOns settings are unavailable in this client."
    end
    for _, name in ipairs(required) do
        if type(Settings[name]) ~= "function" then
            return false, "Blizzard's AddOns settings are unavailable in this client."
        end
    end
    if not MinimalSliderWithSteppersMixin or not MinimalSliderWithSteppersMixin.Label then
        return false, "Blizzard's slider controls are unavailable in this client."
    end
    registrationStarted = true
    local ok, err = pcall(function()
        -- Verified in Forever's Blizzard_Settings_Shared implementation. Blizzard
        -- owns the category, generated controls, layout and Settings search results.
        local layout
        category, layout = Settings.RegisterVerticalLayoutCategory("Questie Zone Completion")
        local controls = {}
        for _, group in ipairs(Config.groups) do
            for _, spec in ipairs(group.items) do addNativeControl(layout, controls, spec) end
        end
        Settings.RegisterAddOnCategory(category)
    end)
    if not ok then
        Config.lastError = tostring(err)
        registrationError = "Questie Zone Completion could not register its AddOns settings. Reload after updating the addon."
        return false, registrationError
    end
    return true
end

function Config.Open()
    if InCombatLockdown() then
        ns:Print("Open AddOns settings after combat.")
        return false
    end
    local ok, message = Config.RegisterSettings()
    if not ok then ns:Print(message); return false end
    if type(Settings.OpenToCategory) ~= "function" then
        ns:Print("Open Options > AddOns > Questie Zone Completion to change settings.")
        return false
    end
    Settings.OpenToCategory(category:GetID())
    return true
end

local function switch(value)
    if value == "on" then return true end
    if value == "off" then return false end
end

function Config.HandleCommand(message)
    local command, argument = string.match(string.lower(message or ""), "^%s*(%S*)%s*(.-)%s*$")
    local changed = false
    local function set(key, value)
        if ns.settings[key] ~= value then ns.settings[key], changed = value, true end
    end
    if command == "config" then
        Config.Open()
        return
    elseif command == "reset" then
        Config.Reset()
        ns:Print("Display settings reset.")
        return
    elseif command == "refresh" then
        ns:RequestRefresh()
        return
    elseif command == "chain" and argument == "" then
        if ns.ChainDock then ns.ChainDock:Toggle() end
        return
    elseif command == "chain" or command == "tags" then
        local value = switch(argument)
        if value == nil then ns:Print("Use /qzc " .. command .. " on or off."); return end
        set(command == "chain" and "chainTab" or "chainTags", value)
    elseif command == "open" then
        local ok, reason = ns.Adapter:OpenJourney()
        if not ok then ns:Print(reason or "Questie Journey is unavailable.") end
        return
    elseif command == "" or command == "toggle" then
        set("visible", not ns.settings.visible)
    elseif command == "show" then
        set("visible", true)
    elseif command == "hide" then
        set("visible", false)
    elseif command == "scale" or command == "opacity" then
        local value = tonumber(argument)
        local minimum = command == "scale" and 0.6 or 0
        local maximum = command == "scale" and 1.8 or 1
        if not finite(value) or value < minimum or value > maximum then
            ns:Print(string.format("Use /qzc %s %.1f to %.1f.", command, minimum, maximum))
            return
        end
        set(command, value)
    elseif command == "complete" or command == "attach" or command == "overall" then
        local value = switch(argument)
        if value == nil then ns:Print("Use /qzc " .. command .. " on or off."); return end
        local key = command == "complete" and "hideComplete" or command == "overall" and "showOverall" or "attachToTracker"
        set(key, value)
    elseif command == "mode" then
        if argument ~= "total" and argument ~= "available" then
            ns:Print("Use /qzc mode total or available.")
            return
        end
        set("progressMode", argument)
    elseif command == "placement" then
        if argument ~= "embedded" and argument ~= "above" then
            ns:Print("Use /qzc placement embedded or above.")
            return
        end
        set("trackerPlacement", argument)
    elseif command == "sections" then
        if argument ~= "current" and argument ~= "all" then
            ns:Print("Use /qzc sections current or all.")
            return
        end
        set("sectionScope", argument)
    else
        ns:Print("/qzc [show | hide | config | reset | refresh | open | chain]")
        ns:Print("/qzc chain on/off or /qzc tags on/off")
        ns:Print("/qzc scale 0.6-1.8; opacity 0-1; complete on/off; attach on/off; mode total/available")
        ns:Print("/qzc placement embedded/above; sections current/all; overall on/off")
        return
    end
    if not changed then return end
    apply()
    ns:RequestRefresh()
end
