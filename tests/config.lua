return function(test, equal)
    local function fresh(saved)
        local ns = {messages = {}, refreshes = 0, applications = 0, opens = 0}
        function ns:Print(message) self.messages[#self.messages + 1] = message end
        function ns:RequestRefresh() self.refreshes = self.refreshes + 1 end
        ns.UI = {ApplySettings = function() ns.applications = ns.applications + 1 end}
        ns.Adapter = {OpenJourney = function() ns.opens = ns.opens + 1; return true end}
        assert(loadfile("Config.lua"))("QuestieZoneCompletion", ns)
        ns.settings = ns.Config.Initialize(saved)
        return ns
    end

    local function withNative(callback)
        local oldSettings, oldSlider, oldButton, oldCombat = Settings, MinimalSliderWithSteppersMixin,
            CreateSettingsButtonInitializer, InCombatLockdown
        local oldDialogs, oldPopupShow, oldPopupHide = StaticPopupDialogs, StaticPopup_Show, StaticPopup_Hide
        local native = {registered = 0, categories = 0, proxies = {}, controls = {}, opened = {}, initializers = {},
            notices = 0, sounds = 0, layout = {}, displayed = {}, repairs = 0, dependencyUpdates = 0,
            popupShows = 0, popupHides = 0}
        local function initializer(data)
            data.predicates, data.modifyPredicates = {}, {}
            function data:AddShownPredicate(predicate) self.predicates[#self.predicates + 1] = predicate end
            function data:AddModifyPredicate(predicate) self.modifyPredicates[#self.modifyPredicates + 1] = predicate end
            function data:SetParentInitializer(parent, predicate)
                self.parentInitializer = parent
                if predicate then self:AddModifyPredicate(predicate) end
            end
            function data:EvaluateModifyPredicates()
                for _, predicate in ipairs(self.modifyPredicates) do if not predicate() then return false end end
                return true
            end
            function data:EvaluateState() self.enabled = self:EvaluateModifyPredicates() end
            function data:ShouldShow()
                for _, predicate in ipairs(self.predicates) do if not predicate() then return false end end
                return true
            end
            return data
        end
        function native:Display()
            self.displayed = {}
            for _, control in ipairs(self.layout) do
                control:EvaluateState()
                if control:ShouldShow() then self.displayed[#self.displayed + 1] = control end
            end
        end
        function native:RepairDisplay()
            if not self.isOpen then return end
            self.repairs = self.repairs + 1
            self:Display()
        end
        function native:IsDisplayed(control)
            for _, entry in ipairs(self.displayed) do if entry == control then return true end end
            return false
        end
        Settings = {VarType = {Boolean = "boolean", String = "string", Number = "number"}}
        function Settings.RegisterVerticalLayoutCategory(name)
            native.categories = native.categories + 1
            native.name = name
            return {GetID = function() return 1042 end}, {
                AddInitializer = function(_, value)
                    native.initializers[#native.initializers + 1] = value
                    native.layout[#native.layout + 1] = value
                end,
            }
        end
        function Settings.RegisterAddOnCategory() native.registered = native.registered + 1 end
        function Settings.RegisterProxySetting(_, variable, kind, title, default, getter, setter)
            equal(type(default), kind)
            local setting = {kind = kind, title = title, default = default, get = getter, set = setter}
            function setting:TriggerValueChanged()
                -- Forever's checkbox control plays its on/off sound whenever
                -- notified, including an unchanged value (SetValue -> PlaySound).
                if self.kind == "boolean" then native.sounds = native.sounds + 1 end
                if native.reenter then self.set(self.get()) end
                -- SettingsListElement's parent-value callback re-evaluates a
                -- child's enabled state independently of list visibility.
                for _, control in ipairs(native.controls) do
                    if control.parentInitializer and control.parentInitializer.setting == self then
                        control:EvaluateState()
                        native.dependencyUpdates = native.dependencyUpdates + 1
                    end
                end
                -- SettingsPanel's registered callback repairs the visible list
                -- after either a native SetValue or an external NotifyUpdate.
                native:RepairDisplay()
            end
            function setting:SetValue(value)
                if self.get() ~= value then self.set(value) end
                self:TriggerValueChanged()
            end
            function setting:NotifyUpdate()
                native.notices = native.notices + 1
                self:TriggerValueChanged()
            end
            native.proxies[variable] = setting
            return setting
        end
        for _, kind in ipairs({"Checkbox", "Dropdown", "Slider"}) do
            Settings["Create" .. kind] = function(_, setting, options, tooltip)
                local control = initializer({kind = kind, setting = setting, options = options, tooltip = tooltip})
                native.controls[#native.controls + 1] = control
                native.layout[#native.layout + 1] = control
                return control
            end
        end
        function Settings.CreateSliderOptions(minimum, maximum, step)
            return {minimum = minimum, maximum = maximum, step = step, labels = {},
                SetLabelFormatter = function(self, position, formatter) self.labels[position] = formatter end}
        end
        function Settings.CreateControlTextContainer()
            local container = {values = {}}
            function container:Add(value, title, tooltip)
                self.values[#self.values + 1] = {value = value, title = title, tooltip = tooltip}
            end
            function container:GetData() return self.values end
            return container
        end
        function Settings.OpenToCategory(id)
            native.opened[#native.opened + 1] = id
            native.isOpen = true
            native:Display()
        end
        CreateSettingsButtonInitializer = function(name, text, click, tooltip, searchable)
            return initializer({name = name, text = text, click = click, tooltip = tooltip, searchable = searchable})
        end
        MinimalSliderWithSteppersMixin = {Label = {Right = 2}}
        InCombatLockdown = function() return false end
        StaticPopupDialogs = {}
        StaticPopup_Show = function(which, _, _, data)
            native.popupShows = native.popupShows + 1
            if native.popupError then error("Popup is unavailable") end
            if native.noPopupSlot then
                local info = StaticPopupDialogs[which]
                if info.OnCancel then info.OnCancel(nil, data) end
                return nil
            end
            native.popup = {which = which, data = data, shown = true}
            if native.popupErrorAfterShow then error("Popup hook failed after showing") end
            return native.popup
        end
        StaticPopup_Hide = function(which, data)
            local frame = native.popup
            if not frame or frame.which ~= which or data and frame.data ~= data then return end
            native.popupHides = native.popupHides + 1
            frame.shown = false
            native.popup = nil
            local info = StaticPopupDialogs[which]
            if info.OnHide then info.OnHide(frame, frame.data) end
        end
        function native:ChoosePopup(button)
            local frame = assert(self.popup, "No popup is shown")
            local info = StaticPopupDialogs[frame.which]
            -- The pinned native compatibility protocol invokes the callback
            -- before hiding for all three numbered buttons.
            if button == 1 then info.OnAccept(frame, frame.data)
            elseif button == 2 then info.OnCancel(frame, frame.data, "clicked")
            elseif button == 3 then info.OnAlt(frame, frame.data, "clicked")
            else error("Unknown popup button") end
            StaticPopup_Hide(frame.which, frame.data)
        end
        function native:EscapePopup()
            local frame = assert(self.popup, "No popup is shown")
            local info = StaticPopupDialogs[frame.which]
            equal(info.hideOnEscape, true)
            info.OnCancel(frame, frame.data, "clicked")
            StaticPopup_Hide(frame.which, frame.data)
        end
        local ok, err = pcall(callback, native)
        Settings, MinimalSliderWithSteppersMixin, CreateSettingsButtonInitializer, InCombatLockdown =
            oldSettings, oldSlider, oldButton, oldCombat
        StaticPopupDialogs, StaticPopup_Show, StaticPopup_Hide = oldDialogs, oldPopupShow, oldPopupHide
        if not ok then error(err) end
    end

    test("settings migrate old scope and lock preferences while preserving display choices", function()
        local saved = {schemaVersion = 1, visible = false, locked = false, knownScope = false,
            hideComplete = true, scale = 1.4, opacity = 0.5, x = 25, y = 60}
        local ns = fresh(saved)
        equal(ns.settings.schemaVersion, 7)
        equal(ns.settings.trackerPlacement, "embedded")
        equal(ns.settings.sectionScope, "all")
        equal(ns.settings.showOverall, true)
        equal(ns.settings.collapsed, false)
        equal(ns.settings.progressMode, "available")
        equal(ns.settings.attachToTracker, true)
        equal(ns.settings.knownScope, nil)
        equal(ns.settings.locked, nil)
        equal(ns.settings.visible, false)
        equal(ns.settings.hideComplete, true)
        equal(ns.settings.scale, 1.4)
        equal(ns.settings.opacity, 0.5)
        equal(ns.settings.x, 25)
        equal(ns.settings.y, 60)
        equal(saved.knownScope, false)
        equal(saved.schemaVersion, 1)
    end)

    test("minimized state persists and toggling only repaints the current settings", function()
        local ns = fresh({schemaVersion = 3, collapsed = true, x = 35, progressMode = "available"})
        local settings = ns.settings
        equal(settings.collapsed, true)
        ns.Config.ToggleCollapsed()
        equal(settings.collapsed, false)
        equal(ns.settings, settings)
        equal(settings.x, 35)
        equal(settings.progressMode, "available")
        equal(ns.applications, 1)
        equal(ns.refreshes, 0)
        ns.Config.ToggleCollapsed()
        equal(settings.collapsed, true)
        ns.Config.Reset()
        equal(settings.collapsed, false)
    end)

    test("settings sanitize corrupt saves and accept only valid progress modes", function()
        local ns = fresh({scale = math.huge, opacity = 0 / 0, x = 20000, y = -20000,
            visible = 0, attachToTracker = true, progressMode = "available"})
        equal(ns.settings.scale, 1)
        equal(ns.settings.opacity, 0.85)
        equal(ns.settings.x, 10000)
        equal(ns.settings.y, -10000)
        equal(ns.settings.visible, true)
        equal(ns.settings.attachToTracker, true)
        equal(ns.settings.progressMode, "available")
        ns = fresh("invalid")
        equal(ns.settings.visible, true)
        equal(ns.settings.progressMode, "available")
        equal(fresh({progressMode = "unknown"}).settings.progressMode, "available")
        ns = fresh({progressMode = "total", attachToTracker = false})
        equal(ns.settings.progressMode, "total")
        equal(ns.settings.attachToTracker, false)
    end)

    test("tracker migration preserves independent placement and moves old attached displays inside", function()
        local ns = fresh({schemaVersion = 3, attachToTracker = false, scale = 1.4,
            collapsed = true, progressMode = "total", x = 42})
        equal(ns.settings.schemaVersion, 7)
        equal(ns.settings.trackerPlacement, "embedded")
        equal(ns.settings.attachToTracker, false)
        equal(ns.settings.scale, 1.4)
        equal(ns.settings.collapsed, true)
        equal(ns.settings.progressMode, "total")
        equal(ns.settings.x, 42)
        equal(fresh({trackerPlacement = "above"}).settings.trackerPlacement, "embedded")
        equal(fresh({schemaVersion = 6, attachToTracker = true, trackerPlacement = "above"}).settings.trackerPlacement, "embedded")
        equal(fresh({trackerPlacement = "unknown"}).settings.trackerPlacement, "embedded")
        ns.Config.HandleCommand("placement above")
        equal(ns.settings.trackerPlacement, "above")
        equal(ns.settings.attachToTracker, false)
        ns.Config.HandleCommand("placement embedded")
        equal(ns.settings.trackerPlacement, "embedded")
        equal(ns.applications, 2)
        ns.Config.HandleCommand("placement invalid")
        equal(ns.applications, 2)
        ns.Config.Reset()
        equal(ns.settings.trackerPlacement, "embedded")
    end)

    test("section scope migration preserves preferences and rejects unknown saved values", function()
        local saved = {schemaVersion = 4, trackerPlacement = "above", attachToTracker = false,
            collapsed = true, progressMode = "total", scale = 1.4, x = 42, sectionScope = "all"}
        local ns = fresh(saved)
        equal(ns.settings.schemaVersion, 7)
        equal(ns.settings.sectionScope, "all")
        equal(ns.settings.trackerPlacement, "above")
        equal(ns.settings.attachToTracker, false)
        equal(ns.settings.collapsed, true)
        equal(ns.settings.progressMode, "total")
        equal(ns.settings.scale, 1.4)
        equal(ns.settings.x, 42)
        equal(saved.schemaVersion, 4)
        equal(fresh({sectionScope = "unknown"}).settings.sectionScope, "all")
        equal(fresh({sectionScope = false}).settings.sectionScope, "all")
        equal(fresh().settings.sectionScope, "all")
        ns.Config.Reset()
        equal(ns.settings.sectionScope, "all")
    end)

    test("overall migration defaults on and preserves schema seven explicit booleans", function()
        local source = {schemaVersion = 5, showOverall = true, progressMode = "available", sectionScope = "all",
            trackerPlacement = "above", attachToTracker = false, collapsed = true, x = 42, scale = 1.4}
        local ns = fresh(source)
        equal(ns.settings.schemaVersion, 7)
        equal(ns.settings.showOverall, true)
        equal(ns.settings.progressMode, "available")
        equal(ns.settings.sectionScope, "all")
        equal(ns.settings.trackerPlacement, "above")
        equal(ns.settings.attachToTracker, false)
        equal(ns.settings.collapsed, true)
        equal(ns.settings.x, 42)
        equal(ns.settings.scale, 1.4)
        equal(source.schemaVersion, 5)
        equal(fresh({showOverall = false}).settings.showOverall, true)
        equal(fresh({schemaVersion = 7, showOverall = false}).settings.showOverall, false)
        equal(fresh({showOverall = "true"}).settings.showOverall, true)
        equal(fresh({showOverall = 1}).settings.showOverall, true)
        equal(fresh().settings.showOverall, true)
    end)

    test("new defaults migrate once without moving a saved separate window", function()
        local saved = {schemaVersion = 6, attachToTracker = false, trackerPlacement = "above",
            sectionScope = "current", showOverall = false, progressMode = "total", visible = false,
            hideComplete = true, collapsed = true, scale = 1.25, opacity = 0.4, x = 27, y = -80}
        local migrated = fresh(saved).settings
        equal(migrated.schemaVersion, 7)
        equal(migrated.attachToTracker, false)
        equal(migrated.trackerPlacement, "above")
        equal(migrated.sectionScope, "all")
        equal(migrated.showOverall, true)
        for _, key in ipairs({"progressMode", "visible", "hideComplete", "collapsed", "scale", "opacity", "x", "y"}) do
            equal(migrated[key], saved[key])
        end
        equal(saved.sectionScope, "current")
        equal(saved.showOverall, false)
        equal(saved.schemaVersion, 6)
        migrated.attachToTracker, migrated.trackerPlacement = true, "above"
        migrated.sectionScope, migrated.showOverall = "current", false
        local reloaded = fresh(migrated).settings
        equal(reloaded.attachToTracker, true)
        equal(reloaded.trackerPlacement, "above")
        equal(reloaded.sectionScope, "current")
        equal(reloaded.showOverall, false)
        migrated.schemaVersion = 8
        equal(fresh(migrated).settings.showOverall, false)
        equal(fresh(migrated).settings.sectionScope, "current")
    end)

    test("text-size defaults preserve schema-seven display choices and sanitize corrupt saves", function()
        local saved = {schemaVersion = 7, sectionScope = "current", showOverall = false,
            attachToTracker = false, trackerPlacement = "above", scale = 1.4, x = 42, opacity = 0.3}
        local ns = fresh(saved)
        equal(ns.settings.syncTextSize, true)
        equal(ns.settings.textSize, 12)
        for key, value in pairs(saved) do equal(ns.settings[key], value) end
        equal(saved.syncTextSize, nil)
        equal(saved.textSize, nil)
        for _, entry in ipairs({{value = -30, expected = 8}, {value = 100, expected = 32},
            {value = 19.4, expected = 19}, {value = 19.6, expected = 20},
            {value = 0 / 0, expected = 12}, {value = math.huge, expected = 12},
            {value = -math.huge, expected = 12}, {value = "20", expected = 12},
            {value = false, expected = 12}, {expected = 12}}) do
            local settings = fresh({syncTextSize = false, textSize = entry.value}).settings
            equal(settings.syncTextSize, false)
            equal(settings.textSize, entry.expected)
        end
        equal(fresh({syncTextSize = "false"}).settings.syncTextSize, true)
        equal(fresh({syncTextSize = 0}).settings.syncTextSize, true)
    end)

    test("text-size resolution follows live native sizes only while synchronization is enabled", function()
        local ns = fresh({syncTextSize = true, textSize = 23})
        equal(ns.Config.GetTextSize(10, 14), 10)
        equal(ns.Config.GetTextSize(22, 14), 22)
        equal(ns.Config.GetTextSize(64, 14), 32)
        equal(ns.Config.GetTextSize(2, 14), 6)
        equal(ns.Config.GetTextSize(nil, 14), 14)
        equal(ns.Config.GetTextSize(0 / 0, 14), 14)
        equal(ns.Config.GetTextSize(math.huge, 14), 14)
        equal(ns.Config.GetTextSize("18", false), 12)
        equal(ns.Config.GetTextSize(nil, -20), 6)
        equal(ns.Config.GetTextSize(nil, math.huge), 12)
        ns.settings.syncTextSize = false
        equal(ns.Config.GetTextSize(10, 14), 23)
        equal(ns.Config.GetTextSize(22, 14), 23)
        ns.settings.textSize = 22.6
        equal(ns.Config.GetTextSize(10), 23)
        ns.settings.textSize = 0 / 0
        equal(ns.Config.GetTextSize(10), 12)
        ns.settings.textSize = 23
        ns.settings.syncTextSize = true
        equal(ns.Config.GetTextSize(17), 17)
        equal(ns.settings.textSize, 23)
        ns.settings = nil
        equal(ns.Config.GetTextSize(17), 17)
        equal(ns.Config.GetTextSize(), 12)
    end)

    test("chain tab, tags and browse filters persist independently of the progress bars", function()
        local ns = fresh({chainFilters = {query = "private", near = true, chains = 1,
            gear = {[1] = true, [3] = true, [4] = "yes"}}})
        local filters = ns.settings.chainFilters
        equal(filters.query, nil)
        equal(filters.near, true)
        equal(filters.chains, nil)
        equal(filters.gear[1], nil)
        equal(filters.gear[3], true)
        equal(filters.gear[4], nil)
        local toggles, changes = 0, 0
        ns.ChainDock = {Toggle = function() toggles = toggles + 1 end,
            ApplySettings = function() changes = changes + 1 end}
        ns.Config.HandleCommand("chain")
        ns.Config.HandleCommand("chain off")
        ns.Config.HandleCommand("tags off")
        ns.Config.HandleCommand("tags bad")
        equal(toggles, 1)
        equal(changes, 2)
        local saved = fresh(ns.settings).settings
        equal(saved.chainTab, false)
        equal(saved.chainTags, false)
        equal(saved.visible, true)
        equal(saved.chainFilters.gear[3], true)
        ns.Config.Reset()
        equal(ns.settings.chainTab, true)
        equal(ns.settings.chainTags, true)
        equal(next(ns.settings.chainFilters), nil)
    end)

    test("overall slash control accepts only on off and preserves section and progress modes", function()
        local ns = fresh({schemaVersion = 7, showOverall = false, progressMode = "available",
            sectionScope = "all", attachToTracker = false})
        ns.Config.HandleCommand("  OVERALL ON ")
        equal(ns.settings.showOverall, true)
        ns.Config.HandleCommand("overall off")
        equal(ns.settings.showOverall, false)
        for _, command in ipairs({"overall", "overall true", "overall on extra"}) do
            ns.Config.HandleCommand(command)
        end
        equal(ns.settings.showOverall, false)
        equal(ns.settings.sectionScope, "all")
        equal(ns.settings.progressMode, "available")
        equal(ns.settings.attachToTracker, false)
        equal(ns.applications, 2)
        equal(ns.refreshes, 2)
    end)

    test("section scope slash controls apply valid values without changing placement", function()
        local ns = fresh({schemaVersion = 7, sectionScope = "current", trackerPlacement = "above", attachToTracker = false})
        ns.Config.HandleCommand("sections all")
        equal(ns.settings.sectionScope, "all")
        ns.Config.HandleCommand("  SECTIONS CURRENT  ")
        equal(ns.settings.sectionScope, "current")
        equal(ns.settings.trackerPlacement, "above")
        equal(ns.settings.attachToTracker, false)
        equal(ns.applications, 2)
        equal(ns.refreshes, 2)
        for _, value in ipairs({"sections", "sections unknown", "sections all extra"}) do
            ns.Config.HandleCommand(value)
        end
        equal(ns.settings.sectionScope, "current")
        equal(ns.applications, 2)
        equal(ns.refreshes, 2)
    end)

    test("reset preserves the SavedVariables reference and restores progress and position defaults", function()
        local ns = fresh({visible = false, scale = 1.8, progressMode = "total", attachToTracker = false, x = 20,
            sectionScope = "all", showOverall = true})
        local saved = ns.settings
        ns.settings.legacy = true
        ns.Config.Reset()
        equal(ns.settings, saved)
        equal(saved.visible, true)
        equal(saved.scale, 1)
        equal(saved.progressMode, "available")
        equal(saved.attachToTracker, true)
        equal(saved.sectionScope, "all")
        equal(saved.showOverall, true)
        equal(saved.x, -300)
        equal(saved.legacy, nil)
        equal(ns.applications, 1)
        equal(ns.refreshes, 1)
    end)

    test("slash controls expose progress basis and tracker attachment without lock or scope settings", function()
        local ns = fresh()
        local command = ns.Config.HandleCommand
        command("  HIDE  ")
        equal(ns.settings.visible, false)
        command("")
        equal(ns.settings.visible, true)
        command("scale 1.25")
        equal(ns.settings.scale, 1.25)
        command("opacity 0")
        equal(ns.settings.opacity, 0)
        command("mode available")
        equal(ns.settings.progressMode, "available")
        command("complete on")
        equal(ns.settings.hideComplete, true)
        command("attach on")
        equal(ns.settings.attachToTracker, true)
        command("mode total")
        equal(ns.settings.progressMode, "total")
        equal(ns.refreshes, 6)
        equal(ns.applications, 6)
    end)

    test("invalid slash values and retired commands do not mutate settings", function()
        local ns = fresh()
        for _, message in ipairs({"scale bad", "scale 2", "opacity -1", "mode maybe", "complete", "attach", "lock", "scope on"}) do
            ns.Config.HandleCommand(message)
        end
        equal(ns.settings.scale, 1)
        equal(ns.settings.opacity, 0.85)
        equal(ns.settings.progressMode, "available")
        equal(ns.settings.hideComplete, false)
        equal(ns.settings.attachToTracker, true)
        equal(ns.settings.locked, nil)
        equal(ns.settings.knownScope, nil)
        equal(ns.applications, 0)
        equal(ns.refreshes, 0)
    end)

    test("open command surfaces Journey failures and refresh requests a read", function()
        local ns = fresh()
        ns.Adapter.OpenJourney = function() return false, "Wait for Questie." end
        ns.Config.HandleCommand("open")
        equal(ns.messages[1], "Wait for Questie.")
        ns.Config.HandleCommand("refresh")
        equal(ns.refreshes, 1)
    end)

    test("native Settings register one generated AddOns category and no custom window", function()
        withNative(function(native)
            local ns = fresh()
            equal(ns.Config.RegisterSettings(), true)
            equal(ns.Config.RegisterSettings(), true)
            equal(native.categories, 1)
            equal(native.registered, 1)
            equal(native.name, "Questie Zone Completion")
            equal(#native.controls, 12)
            equal(native.controls[11].setting.title, "Show Quest Chain tab")
            equal(native.controls[12].setting.title, "Show chain steps in the quest log")
            equal(#native.initializers, 2)
            equal(ns.Config.ToggleWindow, nil)
            equal(native.proxies.QuestieZoneCompletion_locked, nil)
            equal(native.proxies.QuestieZoneCompletion_knownScope, nil)
            equal(native.proxies.QuestieZoneCompletion_attachToTracker, nil)
            equal(native.proxies.QuestieZoneCompletion_trackerPlacement, nil)
            equal(native.controls[1].setting.title, "Show progress")
            local overall = native.controls[2]
            equal(overall.kind, "Checkbox")
            equal(overall.setting.title, "Show overall progress")
            equal(overall.setting.default, true)
            local display = native.controls[3]
            equal(display.setting.title, "Display")
            equal(display.options()[1].title, "Inside Questie")
            equal(display.options()[2].title, "Above Questie")
            equal(display.options()[3].title, "Separate window")
            ns.DaylightIntegration = {IsSelected = function() return true end}
            equal(display.options()[1].title, "Inside DaylightUI")
            equal(display.options()[2].title, "Above DaylightUI")
            equal(display.options()[1].value, "embedded")
            local dropdown = native.controls[4]
            equal(dropdown.kind, "Dropdown")
            equal(dropdown.setting.title, "Quest count")
            local options = dropdown.options()
            equal(options[1].value, "available")
            equal(options[2].value, "total")
            equal(options[2].title, "All eligible quests")
            local sections = native.controls[5]
            equal(sections.kind, "Dropdown")
            equal(sections.setting.title, "Progress bars")
            equal(sections.options()[1].value, "current")
            equal(sections.options()[1].title, "Current zone")
            equal(sections.options()[2].value, "all")
            equal(sections.options()[2].title, "All tracked categories")
            equal(native.controls[7].setting.title, "Sync text size with tracker")
            equal(native.controls[8].setting.title, "Text size")
            equal(string.find(native.controls[9].tooltip, "active quest tracker", 1, true) ~= nil, true)
            equal(string.find(native.controls[10].tooltip, "Separate window", 1, true) ~= nil, true)
            equal(string.find(native.controls[10].tooltip, "follow the active tracker's background", 1, true) ~= nil, true)
        end)
    end)

    test("native text slider stays visible and follows its inverse sync dependency immediately", function()
        withNative(function(native)
            local ns = fresh({schemaVersion = 7, textSize = 24})
            equal(ns.Config.Open(), true)
            local checkbox, slider = native.controls[7], native.controls[8]
            local sync = native.proxies.QuestieZoneCompletion_syncTextSize
            local size = native.proxies.QuestieZoneCompletion_textSize
            equal(checkbox.kind, "Checkbox")
            equal(checkbox.setting.default, true)
            equal(slider.kind, "Slider")
            equal(slider.parentInitializer, checkbox)
            equal(slider.options.minimum, 8)
            equal(slider.options.maximum, 32)
            equal(slider.options.step, 1)
            equal(slider.options.labels[MinimalSliderWithSteppersMixin.Label.Right](24), "24 pt")
            equal(native:IsDisplayed(slider), true)
            equal(slider.enabled, false)
            equal(size.get(), 24)
            sync:SetValue(false)
            equal(slider.enabled, false, "pending confirmation keeps the manual slider disabled")
            equal(sync.get(), true)
            native:ChoosePopup(1)
            equal(slider.enabled, true)
            equal(native:IsDisplayed(slider), true)
            equal(size.get(), 24)
            equal(ns.Config.GetTextSize(10), 24)
            size:SetValue(23)
            equal(ns.Config.GetTextSize(10), 23)
            sync:SetValue(true)
            equal(slider.enabled, false)
            equal(size.get(), 23)
            equal(ns.Config.GetTextSize(10), 10)
            sync:SetValue(false)
            equal(slider.enabled, false)
            native:ChoosePopup(1)
            equal(slider.enabled, true)
            equal(size.get(), 23)
            equal(native.dependencyUpdates, 5)
            equal(native.notices, 2, "one deferred notification per confirmed disable")
            equal(native.sounds, 5)
            equal(ns.applications, 4)
            equal(ns.refreshes, 4)
            ns.settings.syncTextSize = true
            ns.Config.RefreshControls()
            equal(slider.enabled, false)
            equal(size.get(), 23)
            equal(native.dependencyUpdates, 6)
            equal(native.notices, 3)
            equal(native.sounds, 6)
            for _ = 1, 4 do ns.Config.RefreshControls() end
            equal(native.dependencyUpdates, 6)
            equal(native.notices, 3)
            equal(native.sounds, 6)
        end)
    end)

    test("disabling text sync waits for the recommended native warning and commits once", function()
        withNative(function(native)
            local ns = fresh({schemaVersion = 7, textSize = 23, attachToTracker = false, x = 41, progressMode = "total"})
            ns.Config.Open()
            local sync, slider = native.proxies.QuestieZoneCompletion_syncTextSize, native.controls[8]
            sync:SetValue(false)
            local frame = assert(native.popup)
            local info = StaticPopupDialogs[frame.which]
            equal(info.text:find("For the best match", 1, true) ~= nil, true)
            equal(info.text:find("Zone name text size in Questie > Tracker settings", 1, true) ~= nil, true)
            equal(info.button1, "Use custom size")
            equal(info.button2, "Keep syncing")
            equal(info.button3, "Questie settings")
            equal(info.timeout, 0)
            equal(info.whileDead, true)
            equal(sync.get(), true)
            equal(slider.enabled, false)
            equal(ns.applications, 0)
            equal(ns.refreshes, 0)
            sync:SetValue(false)
            sync.set(false)
            equal(native.popupShows, 1, "one outstanding warning for repeated requests")
            native.reenter = true
            native:ChoosePopup(1)
            equal(sync.get(), false)
            equal(slider.enabled, true)
            equal(ns.settings.textSize, 23)
            equal(ns.settings.attachToTracker, false)
            equal(ns.settings.x, 41)
            equal(ns.settings.progressMode, "total")
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            equal(native.notices, 1, "deferred commit notifies native controls once")
            info.OnAccept(frame, frame.data)
            info.OnAlt(frame, frame.data)
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            equal(native.notices, 1)
            sync:SetValue(true)
            equal(sync.get(), true)
            equal(slider.enabled, false)
            equal(native.popupShows, 1, "enabling sync is direct")
        end)
    end)

    test("text-size warning qualifies active DaylightUI and resets copy for other tracker choices", function()
        withNative(function(native)
            local ns = fresh()
            local active, failed = true, false
            ns.DaylightIntegration = {IsSelected = function(self)
                equal(self, ns.DaylightIntegration)
                if failed then error("Tracker selector changed") end
                return active
            end}
            ns.Config.Open()
            local sync = native.proxies.QuestieZoneCompletion_syncTextSize
            sync:SetValue(false)
            local info = StaticPopupDialogs[native.popup.which]
            equal(info.text:find("DaylightUI currently supplies the synced zone text size", 1, true) ~= nil, true)
            equal(info.text:find("Change DaylightUI's text settings instead", 1, true) ~= nil, true)
            equal(info.button3, "Questie settings")
            native:ChoosePopup(2)
            active = false
            sync:SetValue(false)
            equal(info.text:find("DaylightUI", 1, true), nil, "the previous request's qualifier must not leak")
            native:ChoosePopup(2)
            active, failed = true, true
            sync:SetValue(false)
            equal(info.text:find("DaylightUI", 1, true), nil, "selector failures use the Questie recommendation")
            native:ChoosePopup(2)
            failed = false
            local popupShow = StaticPopup_Show
            StaticPopup_Show = nil
            sync:SetValue(false)
            equal(sync.get(), true)
            equal(ns.messages[#ns.messages]:find("Change DaylightUI's text settings instead", 1, true) ~= nil, true)
            active = false
            sync:SetValue(false)
            equal(ns.messages[#ns.messages]:find("DaylightUI", 1, true), nil)
            StaticPopup_Show = popupShow
        end)
    end)

    test("cancel Escape and popup hiding keep text sync enabled and ignore stale acceptance", function()
        for _, dismissal in ipairs({"button", "escape", "hide"}) do
            withNative(function(native)
                local ns = fresh({textSize = 25})
                ns.Config.Open()
                local sync, slider = native.proxies.QuestieZoneCompletion_syncTextSize, native.controls[8]
                sync:SetValue(false)
                local frame = assert(native.popup)
                local info = StaticPopupDialogs[frame.which]
                if dismissal == "button" then native:ChoosePopup(2)
                elseif dismissal == "escape" then native:EscapePopup()
                else
                    -- Native CancelAndHideDialog can run OnHide before OnCancel.
                    StaticPopup_Hide(frame.which, frame.data)
                    info.OnCancel(frame, frame.data, "override")
                end
                equal(native.popup, nil)
                equal(sync.get(), true)
                equal(slider.enabled, false)
                equal(ns.settings.textSize, 25)
                equal(ns.applications, 0)
                equal(ns.refreshes, 0)
                equal(native.notices, 0)
                info.OnAccept(frame, frame.data)
                equal(sync.get(), true)
                sync:SetValue(false)
                equal(native.popupShows, 2, "dismissal releases the pending request")
                info.OnCancel(frame, frame.data, "stale")
                native:ChoosePopup(1)
                equal(sync.get(), false, "an old cancellation cannot cancel the new request")
                equal(ns.applications, 1)
                equal(ns.refreshes, 1)
            end)
        end
    end)

    test("warning offers exact Questie tracker settings without disabling sync", function()
        withNative(function(native)
            local ns = fresh({textSize = 22})
            local calls = 0
            ns.Adapter.OpenTrackerSettings = function(self)
                equal(self, ns.Adapter)
                equal(ns.settings.syncTextSize, true)
                calls = calls + 1
                return true
            end
            ns.Config.Open()
            local sync, slider = native.proxies.QuestieZoneCompletion_syncTextSize, native.controls[8]
            sync:SetValue(false)
            local frame = native.popup
            native:ChoosePopup(3)
            equal(calls, 1)
            equal(sync.get(), true)
            equal(slider.enabled, false)
            equal(ns.settings.textSize, 22)
            equal(ns.applications, 0)
            equal(ns.refreshes, 0)
            equal(#ns.messages, 0)
            StaticPopupDialogs[frame.which].OnAlt(frame, frame.data)
            equal(calls, 1)
        end)
    end)

    test("Questie settings choice handles missing failed and combat-blocked navigation safely", function()
        for _, failure in ipairs({"missing", "failed", "throw", "combat"}) do
            withNative(function(native)
                local ns = fresh({textSize = 27})
                local calls = 0
                if failure ~= "missing" then
                    ns.Adapter.OpenTrackerSettings = function()
                        calls = calls + 1
                        if failure == "throw" then error("Changed Questie interface") end
                        if InCombatLockdown() then return false, "Open Questie tracker settings after combat." end
                        return false, "Questie's tracker settings are not ready."
                    end
                end
                ns.Config.Open()
                local sync = native.proxies.QuestieZoneCompletion_syncTextSize
                sync:SetValue(false)
                if failure == "combat" then InCombatLockdown = function() return true end end
                native:ChoosePopup(3)
                equal(calls, failure == "missing" and 0 or 1)
                equal(sync.get(), true)
                equal(native.controls[8].enabled, false)
                equal(ns.settings.textSize, 27)
                equal(ns.applications, 0)
                equal(ns.refreshes, 0)
                equal(#ns.messages, 1)
                if failure == "combat" then
                    equal(ns.messages[1], "Open Questie tracker settings after combat.")
                else
                    equal(ns.messages[1]:find("Questie", 1, true) ~= nil, true)
                end
                equal(native.popup, nil)
            end)
        end
    end)

    test("unavailable native warning never silently disables text sync", function()
        for _, failure in ipairs({"registry", "show", "hide", "no-slot", "throw", "shown-throw", "conflict"}) do
            withNative(function(native)
                local ns = fresh({textSize = 26})
                ns.Config.Open()
                local dialogs, show, hide = StaticPopupDialogs, StaticPopup_Show, StaticPopup_Hide
                if failure == "registry" then StaticPopupDialogs = nil
                elseif failure == "show" then StaticPopup_Show = nil
                elseif failure == "hide" then StaticPopup_Hide = nil
                elseif failure == "no-slot" then native.noPopupSlot = true
                elseif failure == "throw" then native.popupError = true
                elseif failure == "shown-throw" then native.popupErrorAfterShow = true
                else dialogs.QUESTIE_ZONE_COMPLETION_DISABLE_TEXT_SYNC = {} end
                local sync = native.proxies.QuestieZoneCompletion_syncTextSize
                sync:SetValue(false)
                equal(sync.get(), true)
                equal(native.controls[8].enabled, false)
                equal(ns.settings.textSize, 26)
                equal(ns.applications, 0)
                equal(ns.refreshes, 0)
                equal(native.popup, nil)
                equal(#ns.messages, 1)
                equal(ns.messages[1]:find("syncing remains enabled", 1, true) ~= nil, true)
                StaticPopupDialogs, StaticPopup_Show, StaticPopup_Hide = dialogs, show, hide
                dialogs.QUESTIE_ZONE_COMPLETION_DISABLE_TEXT_SYNC = nil
                native.noPopupSlot, native.popupError, native.popupErrorAfterShow = false, false, false
                sync:SetValue(false)
                native:ChoosePopup(1)
                equal(sync.get(), false, "a failed show cannot leave a stuck pending confirmation")
            end)
        end
    end)

    test("reset invalidates a pending text-size warning before its stale callbacks run", function()
        withNative(function(native)
            local ns = fresh({schemaVersion = 7, textSize = 28, x = 33})
            ns.Config.Open()
            local sync = native.proxies.QuestieZoneCompletion_syncTextSize
            sync:SetValue(false)
            local frame = assert(native.popup)
            local info = StaticPopupDialogs[frame.which]
            ns.Config.Reset()
            equal(native.popup, nil)
            equal(native.popupHides, 1)
            equal(sync.get(), true)
            equal(ns.settings.textSize, 12)
            equal(native.controls[8].enabled, false)
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            info.OnAccept(frame, frame.data)
            info.OnAlt(frame, frame.data)
            equal(sync.get(), true)
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            sync:SetValue(false)
            info.OnAccept(frame, frame.data)
            equal(sync.get(), true)
            native:ChoosePopup(1)
            equal(sync.get(), false)
            equal(ns.settings.textSize, 12)
        end)
    end)

    test("startup saved manual choices enabling sync and refreshes never prompt", function()
        withNative(function(native)
            local ns = fresh({syncTextSize = false, textSize = 21})
            ns.Config.Open()
            equal(native.popupShows, 0)
            equal(native.controls[8].enabled, true)
            local sync = native.proxies.QuestieZoneCompletion_syncTextSize
            native.reenter = true
            sync:SetValue(true)
            sync.set(true)
            ns.Config.RefreshControls()
            ns.Config.Reset()
            ns.Config.RefreshControls()
            equal(native.popupShows, 0)
            equal(sync.get(), true)
            sync:SetValue(false)
            equal(native.popupShows, 1)
            ns.Config.RefreshControls()
            equal(native.popupShows, 1)
            equal(native.controls[8].enabled, false)
        end)
    end)

    test("replacing the settings table invalidates a deferred text-sync choice", function()
        withNative(function(native)
            local ns = fresh({textSize = 30})
            ns.Config.Open()
            local sync = native.proxies.QuestieZoneCompletion_syncTextSize
            sync:SetValue(false)
            local frame = assert(native.popup)
            ns.settings = ns.Config.Initialize({textSize = 16})
            native:ChoosePopup(1)
            equal(sync.get(), true)
            equal(ns.settings.textSize, 16)
            equal(ns.applications, 0)
            equal(ns.refreshes, 0)
            StaticPopupDialogs[frame.which].OnAccept(frame, frame.data)
            sync:SetValue(false)
            native:ChoosePopup(1)
            equal(sync.get(), false)
            equal(ns.settings.textSize, 16)
        end)
    end)

    test("native manual text-size writes sanitize values and reset restores synchronized defaults", function()
        withNative(function(native)
            local ns = fresh({syncTextSize = false, textSize = 20})
            ns.Config.Open()
            local size = native.proxies.QuestieZoneCompletion_textSize
            local sync = native.proxies.QuestieZoneCompletion_syncTextSize
            local slider = native.controls[8]
            equal(slider.enabled, true)
            for _, entry in ipairs({{value = -10, expected = 8}, {value = 80, expected = 32},
                {value = 20.6, expected = 21}, {value = math.huge, expected = 12},
                {value = 20, expected = 20}, {value = 0 / 0, expected = 12}}) do
                size.set(entry.value)
                equal(ns.settings.textSize, entry.expected)
                equal(ns.Config.GetTextSize(10), entry.expected)
            end
            local applications, refreshes = ns.applications, ns.refreshes
            for _, value in ipairs({"22", false, {}}) do size.set(value) end
            size.set(nil)
            for _, value in ipairs({"false", 0, {}}) do sync.set(value) end
            sync.set(nil)
            equal(ns.settings.syncTextSize, false)
            equal(ns.settings.textSize, 12)
            equal(ns.applications, applications)
            equal(ns.refreshes, refreshes)
            size.set(23)
            ns.Config.Reset()
            equal(sync.get(), true)
            equal(size.get(), 12)
            equal(slider.enabled, false)
            equal(native:IsDisplayed(slider), true)
            equal(native.sounds, 1)
            equal(fresh(ns.settings).settings.syncTextSize, true)
            equal(fresh(ns.settings).settings.textSize, 12)
        end)
    end)

    test("native Display changes remove the opacity row without gaps or extra setting notifications", function()
        for _, daylight in ipairs({false, true}) do
            withNative(function(native)
                local ns = fresh({schemaVersion = 7, opacity = 0.35})
                ns.DaylightIntegration = {IsSelected = function() return daylight end}
                equal(ns.Config.Open(), true)
                local display = native.proxies.QuestieZoneCompletion_display
                local opacity = native.controls[10]
                equal(opacity:ShouldShow(), false)
                equal(native:IsDisplayed(opacity), false)
                equal(#native.displayed, 13)
                equal(native.displayed[10], native.controls[11])
                for _, mode in ipairs({"standalone", "above", "standalone", "embedded", "standalone", "above", "embedded"}) do
                    display:SetValue(mode)
                    local separate = mode == "standalone"
                    equal(opacity:ShouldShow(), separate)
                    equal(native:IsDisplayed(opacity), separate)
                    equal(#native.displayed, separate and 14 or 13)
                    equal(native.displayed[10], separate and opacity or native.controls[11])
                    equal(ns.settings.opacity, 0.35)
                end
                equal(ns.applications, 7)
                equal(ns.refreshes, 7)
                equal(native.repairs, 7)
                equal(native.notices, 0)
                equal(native.sounds, 0)
                for _ = 1, 5 do ns.Config.RefreshControls() end
                equal(native.repairs, 7)
                equal(native.notices, 0)
                equal(native.sounds, 0)
            end)
        end
    end)

    test("slash placement changes preserve hidden opacity and repair the open native list immediately", function()
        withNative(function(native)
            local ns = fresh({schemaVersion = 7, attachToTracker = false, trackerPlacement = "above", opacity = 0.35})
            ns.Config.Open()
            native.reenter = true
            local opacity = native.controls[10]
            equal(native:IsDisplayed(opacity), true)
            ns.Config.HandleCommand("placement embedded")
            equal(native:IsDisplayed(opacity), true)
            equal(native.notices, 0)
            ns.Config.HandleCommand("attach on")
            equal(native:IsDisplayed(opacity), false)
            equal(native.repairs, 1)
            ns.Config.HandleCommand("placement above")
            equal(native:IsDisplayed(opacity), false)
            equal(native.repairs, 2)
            ns.Config.HandleCommand("opacity 0.45")
            equal(native:IsDisplayed(opacity), false)
            equal(ns.settings.opacity, 0.45)
            ns.Config.HandleCommand("attach off")
            equal(native:IsDisplayed(opacity), true)
            equal(native.proxies.QuestieZoneCompletion_opacity.get(), 0.45)
            equal(native.repairs, 4)
            equal(native.notices, 4)
            equal(native.sounds, 0)
            local applications, refreshes = ns.applications, ns.refreshes
            for _ = 1, 4 do
                ns.Config.HandleCommand("attach off")
                ns.Config.HandleCommand("opacity 0.45")
                ns.Config.RefreshControls()
            end
            equal(ns.applications, applications)
            equal(ns.refreshes, refreshes)
            equal(native.repairs, 4)
            equal(native.notices, 4)
            equal(native.sounds, 0)
        end)
    end)

    test("reset removes separate opacity controls and reopening evaluates saved display without synchronization sounds", function()
        withNative(function(native)
            local ns = fresh({schemaVersion = 7, attachToTracker = false, opacity = 0.4})
            ns.Config.Open()
            local opacity = native.controls[10]
            equal(native:IsDisplayed(opacity), true)
            native.initializers[1].click()
            equal(native:IsDisplayed(opacity), false)
            equal(#native.displayed, 13)
            equal(ns.settings.opacity, 0.85)
            equal(native.notices, 2)
            equal(native.sounds, 0)
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            native.isOpen = false
            ns.Config.HandleCommand("attach off")
            ns.Config.HandleCommand("opacity 0.25")
            ns.Config.Open()
            equal(native:IsDisplayed(opacity), true)
            equal(ns.settings.opacity, 0.25)
            equal(native.notices, 4)
            equal(native.sounds, 0)
            ns.Config.HandleCommand("reset")
            equal(native:IsDisplayed(opacity), false)
            equal(ns.settings.opacity, 0.85)
            equal(native.notices, 6)
            equal(native.sounds, 0)
        end)
    end)

    test("native overall preference validates booleans and follows reset", function()
        withNative(function(native)
            local ns = fresh()
            equal(ns.Config.RegisterSettings(), true)
            local overall = native.proxies.QuestieZoneCompletion_showOverall
            equal(overall.get(), true)
            overall.set(false)
            equal(overall.get(), false)
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            overall.set("on")
            overall.set(1)
            overall.set(nil)
            equal(overall.get(), false)
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            ns.Config.Reset()
            equal(overall.get(), true)
            equal(ns.applications, 2)
            equal(ns.refreshes, 2)
        end)
    end)

    test("compound Display choices commit a consistent placement before repaint", function()
        withNative(function(native)
            local ns = fresh({x = 45, y = 60})
            ns.Config.RegisterSettings()
            local display, observed = native.proxies.QuestieZoneCompletion_display, {}
            ns.UI.ApplySettings = function()
                ns.applications = ns.applications + 1
                observed[#observed + 1] = {ns.settings.attachToTracker, ns.settings.trackerPlacement}
            end
            equal(display.get(), "embedded")
            display.set("standalone")
            equal(display.get(), "standalone")
            equal(observed[1][1], false)
            equal(observed[1][2], "embedded")
            equal(ns.settings.x, 45)
            equal(ns.settings.y, 60)
            display.set("above")
            equal(display.get(), "above")
            equal(observed[2][1], true)
            equal(observed[2][2], "above")
            display.set("embedded")
            equal(display.get(), "embedded")
            equal(observed[3][1], true)
            equal(observed[3][2], "embedded")
            display.set("embedded")
            display.set("invalid")
            display.set(false)
            equal(ns.applications, 3)
            equal(ns.refreshes, 3)
            equal(native.notices, 0)
            ns.Config.HandleCommand("attach off")
            equal(display.get(), "standalone")
            equal(native.notices, 1)
            equal(native.sounds, 0)
        end)
    end)

    test("unchanged native settings and slash commands do not refresh quest data", function()
        withNative(function(native)
            local ns = fresh()
            ns.Config.RegisterSettings()
            for _, setting in pairs(native.proxies) do setting.set(setting.get()) end
            for _, command in ipairs({"show", "attach on", "placement embedded", "sections all", "overall on",
                "mode available", "scale 1", "opacity 0.85"}) do ns.Config.HandleCommand(command) end
            for _ = 1, 4 do ns.Config.RefreshControls() end
            equal(ns.applications, 0)
            equal(ns.refreshes, 0)
            equal(native.notices, 0)
            equal(native.sounds, 0)
        end)
    end)

    test("settings synchronization notifies only changed values without replaying native checkbox sounds", function()
        withNative(function(native)
            local ns = fresh()
            ns.Config.RegisterSettings()
            native.reenter = true
            ns.settings.visible = false
            ns.Config.RefreshControls()
            equal(native.notices, 1)
            equal(native.sounds, 1)
            equal(ns.applications, 0)
            equal(ns.refreshes, 0)
            for _ = 1, 4 do ns.Config.RefreshControls() end
            equal(native.notices, 1)
            equal(native.sounds, 1)
            ns.Config.HandleCommand("show")
            equal(native.notices, 2)
            equal(native.sounds, 2)
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            local overall = native.proxies.QuestieZoneCompletion_showOverall
            overall.set(false)
            equal(ns.settings.showOverall, false)
            equal(native.notices, 2)
            equal(native.sounds, 2)
            overall.set(false)
            ns.Config.RefreshControls()
            equal(ns.applications, 2)
            equal(ns.refreshes, 2)
            equal(native.notices, 2)
            equal(native.sounds, 2)
        end)
    end)

    test("native section scope proxy validates before mutating or refreshing", function()
        withNative(function(native)
            local ns = fresh()
            equal(ns.Config.RegisterSettings(), true)
            local scope = native.proxies.QuestieZoneCompletion_sectionScope
            equal(scope.get(), "all")
            scope.set("current")
            equal(scope.get(), "current")
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            scope.set("unknown")
            scope.set(false)
            equal(scope.get(), "current")
            equal(ns.applications, 1)
            equal(ns.refreshes, 1)
            ns.settings.sectionScope = "all"
            equal(scope.get(), "all")
        end)
    end)

    test("native proxy setters persist and apply changes and getters follow external changes", function()
        withNative(function(native)
            local ns = fresh()
            ns.Config.RegisterSettings()
            native.proxies.QuestieZoneCompletion_progressMode.set("total")
            equal(ns.settings.progressMode, "total")
            native.proxies.QuestieZoneCompletion_display.set("standalone")
            equal(ns.settings.attachToTracker, false)
            native.proxies.QuestieZoneCompletion_scale.set(1.5)
            equal(ns.settings.scale, 1.5)
            equal(ns.refreshes, 3)
            equal(ns.applications, 3)
            native.proxies.QuestieZoneCompletion_display.set("above")
            equal(ns.settings.trackerPlacement, "above")
            native.proxies.QuestieZoneCompletion_display.set("invalid")
            equal(ns.settings.trackerPlacement, "above")
            ns.settings.visible = false
            equal(native.proxies.QuestieZoneCompletion_visible.get(), false)
            ns.Config.RefreshControls()
            equal(native.notices > 0, true)
            native.initializers[1].click()
            equal(ns.settings.visible, true)
            equal(ns.settings.progressMode, "available")
            equal(ns.settings.attachToTracker, true)
            native.initializers[2].click()
            equal(ns.settings.trackerPlacement, "embedded")
            equal(ns.refreshes, 6)
        end)
    end)

    local companion = "QuestieZoneCompletion_DaylightUI"
    local function daylightHost(ns)
        local host = {API = {major = 1, minor = 17}, plugins = 0, modules = 0, rows = {}, shown = true, redraws = 0}
        function host:RegisterPlugin(name, spec)
            self.plugins, self.owner, self.plugin = self.plugins + 1, name, spec
        end
        function host:RegisterModule(name, spec)
            self.modules, self.moduleName, self.module = self.modules + 1, name, spec
            self.page = spec.options.pages[1]
            for _, group in ipairs(self.page.groups) do
                for _, row in ipairs(group.items) do self.rows[row.label] = row end
            end
        end
        host.OptionsPanel = {
            IsShown = function() return host.shown end,
            Refresh = function() host.redraws = host.redraws + 1 end,
        }
        local timers = {}
        local env = setmetatable({QuestieZoneCompletion = ns, DaylightUI = host,
            C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end}}, {__index = _G})
        env._G = env
        function host:flush()
            local pending = timers
            timers = {}
            for _, fn in ipairs(pending) do fn() end
        end
        function host:load()
            local chunk = assert(loadfile(companion .. "/DaylightSettings.lua"))
            setfenv(chunk, env)(companion, {})
            return self.rows
        end
        return host
    end

    test("DaylightUI core registers one settings page independently of Quests and Blizzard registration", function()
        local ns = fresh({schemaVersion = 7, progressMode = "total", scale = 1.25})
        local host = daylightHost(ns)
        host.API.Media = function() error("missing optional icon") end
        local rows = host:load()
        host:load()
        equal(host.plugins, 1)
        equal(host.modules, 1)
        equal(host.owner, companion)
        equal(host.plugin.addon, companion)
        equal(host.plugin.title, "Questie Zone Completion")
        equal(host.moduleName, companion)
        equal(host.module.plugin, host.owner)
        equal(host.module.defaults, nil)
        equal(host.page.id, "progress")
        equal(rows["Quest count"].get(), "total")
        equal(rows["Quest count"].default(), "available")
        equal(rows.Scale.get(), 1.25)
        equal(rows.Scale.set(1.5), true)
        equal(ns.settings.scale, 1.5)
        equal(ns.refreshes, 1)
        equal(#ns.messages, 0)
    end)

    test("DaylightUI controls mirror every native label, choice, range, default and action", function()
        withNative(function(native)
            local ns = fresh()
            ns.Config.RegisterSettings()
            local rows = daylightHost(ns):load()
            for _, control in ipairs(native.controls) do
                local setting = control.setting
                local row = assert(rows[setting.title], setting.title)
                equal(row.key, nil, "no DaylightUI profile key")
                equal(row.default(), setting.default)
                equal(row.get(), setting.get())
                if control.kind == "Slider" then
                    equal(row.type, "slider")
                    equal(row.min, control.options.minimum)
                    equal(row.max, control.options.maximum)
                    equal(row.step, control.options.step)
                elseif control.kind == "Dropdown" then
                    equal(row.type, "dropdown")
                    local values, order = row.choices()
                    for i, choice in ipairs(control.options()) do
                        equal(order[i], choice.value)
                        equal(values[choice.value], choice.title)
                    end
                else
                    equal(row.type, "toggle")
                end
            end
            equal(rows.Scale.unit, "x")
            equal(rows["Background opacity"].unit, "%")
            for _, button in ipairs(native.initializers) do
                equal(rows[button.name].func, button.click)
                equal(rows[button.name].text, button.text)
            end
            equal(rows["Display defaults"].confirm, true)
            ns.DaylightIntegration = {IsSelected = function() return true end}
            local choices = rows.Display.choices()
            equal(choices.embedded, "Inside DaylightUI")
            equal(choices.above, "Above DaylightUI")
        end)
    end)

    test("DaylightUI and native edits, slash commands and reset update one character and both open menus", function()
        withNative(function(native)
            local ns = fresh({schemaVersion = 7, x = 39})
            local character, host = ns.settings, daylightHost(ns)
            local rows = host:load()
            ns.Config.Open()
            native.reenter = true
            equal(rows["Background opacity"].hidden(), true)
            rows.Display.set("standalone")
            equal(native.proxies.QuestieZoneCompletion_display.get(), "standalone")
            equal(native:IsDisplayed(native.controls[10]), true)
            equal(rows["Background opacity"].hidden(), false)
            rows["Show progress"].set(false)
            equal(native.notices, 2)
            equal(native.sounds, 1)
            equal(rows.Display.set("other"), false)
            equal(rows["Show progress"].set(false), false)
            equal(rows["Quest count"].set("other"), false)
            equal(ns.refreshes, 2)
            host:flush()
            equal(host.redraws, 1)
            native.proxies.QuestieZoneCompletion_progressMode:SetValue("total")
            equal(rows["Quest count"].get(), "total")
            equal(native.notices, 2)
            ns.Config.HandleCommand("attach on")
            equal(rows["Background opacity"].hidden(), true)
            host:flush()
            equal(host.redraws, 2)
            rows["Display defaults"].func()
            equal(rows["Show progress"].get(), true)
            equal(rows["Quest count"].get(), "available")
            equal(ns.settings, character)
            equal(character.x, -300)
            rows["Quest data"].func()
            equal(ns.refreshes, 6)
            host.shown = false
            host:flush()
            equal(host.redraws, 2)
        end)
    end)

    test("DaylightUI sync warning keeps both sliders disabled until custom size is confirmed", function()
        withNative(function(native)
            local ns = fresh({textSize = 19})
            ns.Config.Open()
            local host = daylightHost(ns)
            local rows = host:load()
            local sync, size = rows["Sync text size with tracker"], rows["Text size"]
            for _, button in ipairs({2, 3, 1}) do
                equal(sync.set(false), false)
                equal(sync.get(), true)
                equal(size.disabled(), true)
                equal(native.controls[8].enabled, false)
                native:ChoosePopup(button)
                host:flush()
                equal(sync.get(), button ~= 1)
                equal(size.disabled(), button ~= 1)
                equal(native.controls[8].enabled, button == 1)
            end
            equal(host.redraws, 1)
            equal(native.notices, 1)
            equal(ns.Config.GetTextSize(11), 19)
            size.set(24)
            equal(native.controls[8].setting.get(), 24)
            native.controls[7].setting:SetValue(true)
            equal(size.disabled(), true)
            equal(size.get(), 24)
            equal(ns.Config.GetTextSize(11), 11)
        end)
    end)

    test("unsupported DaylightUI APIs and registration or redraw errors leave native settings usable", function()
        withNative(function()
            for _, failure in ipairs({"version", "missing", "plugin", "module", "redraw"}) do
                local ns = fresh()
                local host = daylightHost(ns)
                local function broken() error("incompatible host") end
                if failure == "version" then host.API.major = 2
                elseif failure == "missing" then host.RegisterModule = nil
                elseif failure == "plugin" then host.RegisterPlugin = broken
                elseif failure == "module" then host.RegisterModule = broken
                else host.OptionsPanel.Refresh = broken end
                host:load()
                equal(host.modules, failure == "redraw" and 1 or 0)
                equal(ns.Config.Open(), true)
                ns.Config.HandleCommand("hide")
                host:flush()
                equal(ns.settings.visible, false)
                equal(ns.refreshes, 1)
            end
        end)
    end)

    test("config command opens the native category and refuses opening it during combat", function()
        withNative(function(native)
            local ns = fresh()
            ns.Config.HandleCommand("config")
            equal(#native.opened, 1)
            equal(native.opened[1], 1042)
            InCombatLockdown = function() return true end
            equal(ns.Config.Open(), false)
            equal(#native.opened, 1)
            equal(ns.messages[1], "Open AddOns settings after combat.")
        end)
    end)

    test("unavailable native Settings degrade to clear guidance without creating a custom window", function()
        withNative(function()
            local ns = fresh()
            Settings = nil
            equal(ns.Config.RegisterSettings(), false)
            equal(ns.Config.Open(), false)
            equal(#ns.messages, 1)
            equal(string.find(ns.messages[1], "AddOns settings", 1, true) ~= nil, true)
        end)
    end)
end
