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
    refreshing = false
end

local function apply()
    if ns.UI then ns.UI:ApplySettings() end
    Config.RefreshControls()
end

local TEXT_SYNC_POPUP = "QUESTIE_ZONE_COMPLETION_DISABLE_TEXT_SYNC"
local pendingTextSync
local textSyncRecommendation = "For the best match, change Zone name text size in Questie > Tracker settings instead."

local function trackerTextRecommendation()
    local integration = ns.DaylightIntegration
    if integration and type(integration.IsSelected) == "function" then
        local ok, selected = pcall(integration.IsSelected, integration)
        if ok and selected == true then
            return textSyncRecommendation .. "\n\nDaylightUI currently supplies the synced zone text size. Change DaylightUI's text settings instead."
        end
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
        -- This is a deferred change, after the initiating native setter returned.
        -- Notify once so the checkbox and its dependent slider update together.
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
    apply()
    ns:RequestRefresh()
end

function Config.ToggleCollapsed()
    ns.settings.collapsed = not ns.settings.collapsed
    apply()
end

local function bindSetting(key, valueType, title, default, getter, change)
    local setting = Settings.RegisterProxySetting(category, "QuestieZoneCompletion_" .. key,
        valueType, title, default, getter, function(value)
            if not change(value) then return end
            -- Blizzard updates the control that invoked this setter itself.
            -- NotifyUpdate would replay its checkbox sound a second time.
            nativeValues[key] = getter()
            apply()
            ns:RequestRefresh()
        end)
    nativeSettings[key], nativeGetters[key], nativeValues[key] = setting, getter, getter()
    return setting
end

local function proxy(key, valueType, title)
    return bindSetting(key, valueType, title, defaults[key], function() return ns.settings[key] end, function(value)
            if type(value) ~= type(defaults[key]) then return end
            if key == "progressMode" and value ~= "total" and value ~= "available" then return end
            if key == "trackerPlacement" and value ~= "embedded" and value ~= "above" then return end
            if key == "sectionScope" and value ~= "current" and value ~= "all" then return end
            if key == "scale" then value = bounded(value, defaults.scale, 0.6, 1.8) end
            if key == "textSize" then value = textSize(value) end
            if key == "opacity" then value = bounded(value, defaults.opacity, 0, 1) end
            if ns.settings[key] == value then return end
            if key == "syncTextSize" and value == false then requestCustomTextSize(); return end
            ns.settings[key] = value
            return true
        end)
end

local function displaySetting()
    local function getter()
        if not ns.settings.attachToTracker then return "standalone" end
        return ns.settings.trackerPlacement == "above" and "above" or "embedded"
    end
    return bindSetting("display", Settings.VarType.String, "Display", "embedded", getter, function(value)
        if value ~= "embedded" and value ~= "above" and value ~= "standalone" then return end
        if getter() == value then return end
        -- Commit the compound choice before any repaint or settings callback.
        ns.settings.attachToTracker = value ~= "standalone"
        if value ~= "standalone" then ns.settings.trackerPlacement = value end
        return true
    end)
end

local function addSlider(key, title, minimum, maximum, step, tooltip, formatter)
    local setting = proxy(key, Settings.VarType.Number, title)
    local options = Settings.CreateSliderOptions(minimum, maximum, step)
    options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
    return Settings.CreateSlider(category, setting, options, tooltip)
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
        Settings.CreateCheckbox(category, proxy("visible", Settings.VarType.Boolean, "Show progress"),
            "Show quest progress in the chosen display.")
        Settings.CreateCheckbox(category, proxy("showOverall", Settings.VarType.Boolean, "Show overall progress"),
            "Show unique eligible known quests across all Questie categories for this character using Quest count. Excludes repeatable, unobtainable and unconfirmed alternative quests; this is not achievement or complete world coverage.")
        Settings.CreateDropdown(category, displaySetting(), function()
            local options = Settings.CreateControlTextContainer()
            local tracker = ns.DaylightIntegration and ns.DaylightIntegration:IsSelected() and "DaylightUI" or "Questie"
            options:Add("embedded", "Inside " .. tracker, "Put progress inside the active quest tracker.")
            options:Add("above", "Above " .. tracker, "Keep progress above the active quest tracker.")
            options:Add("standalone", "Separate window", "Use this character's independently positioned display.")
            return options:GetData()
        end, "Use DaylightUI's tracker when it is active, otherwise Questie's. Move DaylightUI with /dui unlock; hold Ctrl and drag to move Questie or the separate display.")
        local mode = proxy("progressMode", Settings.VarType.String, "Quest count")
        local function modeOptions()
            local options = Settings.CreateControlTextContainer()
            options:Add("available", "Available quests", "Completed, in-progress and available quests; excludes unmet requirements.")
            options:Add("total", "All eligible quests", "Also include quests with unmet requirements.")
            return options:GetData()
        end
        Settings.CreateDropdown(category, mode, modeOptions,
            "Use this quest population for the progress bars. Repeatable and unobtainable quests are excluded in both modes.")
        local sections = proxy("sectionScope", Settings.VarType.String, "Progress bars")
        Settings.CreateDropdown(category, sections, function()
            local options = Settings.CreateControlTextContainer()
            options:Add("current", "Current zone", "Show progress beneath the current zone's heading when present.")
            options:Add("all", "All tracked categories", "Show progress for tracked zones, dungeons and profession categories with known Questie groups.")
            return options:GetData()
        end, "Applies inside the active quest tracker. Counts cover each full known group, including quests outside your quest log.")
        Settings.CreateCheckbox(category, proxy("hideComplete", Settings.VarType.Boolean, "Hide completed bars"),
            "Hide each bar when every quest included by Quest count is completed.")
        local sync = Settings.CreateCheckbox(category,
            proxy("syncTextSize", Settings.VarType.Boolean, "Sync text size with tracker"),
            "Match Questie's zone-name text size for counts and its heading text for titles. Uses DaylightUI's sizes when active. Turn off to choose Text size.")
        local text = addSlider("textSize", "Text size", 8, 32, 1,
            "Choose the size of this addon's text. Turn off Sync text size with tracker to adjust it.",
            function(value) return string.format("%d pt", value) end)
        -- The parent callback re-evaluates the inverse dependency immediately
        -- when the native checkbox changes, without replaying its update sound.
        text:SetParentInitializer(sync, function() return ns.settings.syncTextSize == false end)
        addSlider("scale", "Scale", 0.6, 1.8, 0.05,
            "Adjust progress display size in the separate window or active quest tracker.",
            function(value) return string.format("%.2fx", value) end)
        local opacity = addSlider("opacity", "Background opacity", 0, 1, 0.05,
            "Adjust the Separate window background opacity. Attached displays follow the active tracker's background.",
            function(value) return string.format("%d%%", math.floor(value * 100 + 0.5)) end)
        local function separateWindow() return not ns.settings.attachToTracker end
        if opacity and type(opacity.AddShownPredicate) == "function" then
            -- Forever's Settings list removes hidden initializers and repairs its
            -- layout on native value changes or our changed-value NotifyUpdate.
            opacity:AddShownPredicate(separateWindow)
        elseif opacity and type(opacity.AddModifyPredicate) == "function" then
            opacity:AddModifyPredicate(separateWindow)
        end
        if type(CreateSettingsButtonInitializer) == "function" then
            layout:AddInitializer(CreateSettingsButtonInitializer("Display defaults", "Reset", Config.Reset,
                "Restore this character's display, progress mode and position defaults.", true))
            layout:AddInitializer(CreateSettingsButtonInitializer("Quest data", "Refresh", function() ns:RequestRefresh() end,
                "Refresh this zone's quest progress from Questie.", true))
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
        ns:Print("/qzc [show | hide | config | reset | refresh | open]")
        ns:Print("/qzc scale 0.6-1.8; opacity 0-1; complete on/off; attach on/off; mode total/available")
        ns:Print("/qzc placement embedded/above; sections current/all; overall on/off")
        return
    end
    if not changed then return end
    apply()
    ns:RequestRefresh()
end
