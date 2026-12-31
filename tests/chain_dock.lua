return function(test, equal)
    local function noop() end
    local Frame = {RegisterEvent = noop, EnableMouse = noop, SetTexture = noop, SetChecked = noop,
        SetFrameStrata = noop, SetFrameLevel = noop, SetNormalFontObject = noop, SetHighlightFontObject = noop}
    Frame.__index = Frame
    local function frame(parent)
        return setmetatable({parent = parent, children = {}, points = {}, shown = true,
            width = 800, height = 540, scale = 1, alpha = 1}, Frame)
    end
    function Frame:GetParent() return self.parent end
    function Frame:SetParent(parent) self.parent = parent end
    function Frame:GetChildren() return unpack(self.children) end
    function Frame:GetWidth() return self.width end
    function Frame:SetWidth(width) self.width = width end
    function Frame:SetSize(w, h) self.width, self.height = w, h end
    function Frame:SetText(value) self.text = value end
    function Frame:GetHeight() return self.height end
    function Frame:GetLeft() return self.left end
    function Frame:GetBottom() return self.bottom end
    function Frame:GetRight() return self.right or 800 end
    function Frame:GetTop() return 600 end
    function Frame:GetFrameLevel() return 5 end
    function Frame:GetFrameStrata() return "HIGH" end
    function Frame:GetEffectiveScale() return self.scale end
    function Frame:SetScale(scale) self.scale = scale end
    function Frame:GetAlpha() return self.alpha end
    function Frame:SetAlpha(alpha) self.alpha = alpha end
    function Frame:SetTitle(title) self.title = title end
    function Frame:IsMaximized() return self.maximized end
    function Frame:SetCustomOnMouseUpHandler(fn) self.click = fn end
    function Frame:ClearAllPoints() self.points = {} end
    function Frame:SetPoint(...) self.points[#self.points + 1] = {...} end
    function Frame:GetPoint(i) return unpack(self.points[i]) end
    function Frame:SetScript(name, fn) self[name] = fn end
    function Frame:HookScript(name, fn)
        assert(not self[name], "duplicate hook " .. name)
        self[name] = fn
    end
    function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function Frame:SetShown(value)
        if self.shown == value then return end
        self.shown = value
        local handler = self[value and "OnShow" or "OnHide"]
        if handler then handler(self) end
    end
    function Frame:Show() self:SetShown(true) end
    function Frame:Hide() self:SetShown(false) end

    local function fresh(spoken)
        local ns = {settings = {chainTab = true}, ChainModel = {init = noop}, ChainLog = {Tags = noop}}
        local map, ui, timers = frame(), frame(), {}
        ui.right = 1920
        local env = setmetatable({WorldMapFrame = map, UIParent = ui, QuestMapFrame = frame(map), tabs = {},
            GameTooltip = {IsOwned = noop}, C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end}},
            {__index = _G})
        env._G, map.BorderFrame = env, frame(map)
        function env.GetCVar() return env.gamepad and "1" or "0" end
        function env.hooksecurefunc(owner, method, after)
            local original = owner[method]
            owner[method] = function(...)
                original(...)
                after(...)
            end
        end
        function env.CreateFrame(_, name, parent, template)
            local f = frame(parent)
            if name then
                assert(not env[name], "duplicate control " .. name)
                env[name] = f
            end
            if not parent then env.events = f end
            if template == "LargeSideTabButtonTemplate" then
                f.Icon, f.width, f.height = frame(), 48, 50
                if name == "QuestieZoneCompletionChainTab" then env.tab = f end
                env.tabs[#env.tabs + 1] = f
            end
            if template == "DefaultPanelFlatTemplate" then env.panel = f end
            if template == "UIPanelCloseButtonDefaultAnchors" then env.close = f end
            return f
        end
        function env.flush()
            for _ = 1, 8 do
                if #timers == 0 then return end
                table.remove(timers, 1)()
            end
            error("dock layout never settled")
        end
        function ns.ChainLog:Connect(host, activePage)
            equal(host, map)
            env.activePage = activePage
        end
        function ns.ChainLog:Select(id) env.selected = id end
        ns.ChainPage = {Create = function()
            return {Show = function(_, width) env.contentWidth = width end,
                Update = function(self, id) self.selected, self.view = id, {id = id} end,
                Hide = function() env.contentWidth = nil end}
        end}
        if spoken then
            local story, toggle = frame(map), frame(map)
            env.SpokenPlacesPanel, env.SpokenPlacesPanelToggle = story, toggle
            story.width, map.children = 388, {story, toggle}
            toggle.left, toggle.bottom, toggle.width, toggle.height = 800, 520, 48, 50
            toggle:Hide()
            env.SpokenPlaces = {collapsed = false}
            function env.SpokenPlaces:Set(key, value)
                if key == "mapPanelCollapsed" then self.collapsed = value end
            end
            function env.SpokenPlaces:RefreshPanel()
                -- Spoken measures direct map children before changing visibility.
                local reach = 0
                for _, button in ipairs(env.tabs) do
                    if button:GetParent() == map and button:IsVisible() then
                        reach = math.max(reach, button:GetWidth())
                    end
                end
                story.gap = reach + 2
                toggle:SetShown(not self.disabled and self.collapsed)
                story:SetShown(not self.disabled and not self.collapsed)
            end
            function env.SpokenPlaces:SetMapPanelCollapsed(value)
                self:Set("mapPanelCollapsed", value)
                self:RefreshPanel()
            end
            function env.SpokenPlaces:Get() return not self.disabled end
            function env.SpokenPlaces:SetMapPanelShown(value)
                self.disabled = not value
                if value then self:Set("mapPanelCollapsed", false) end
            end
        end
        setfenv(assert(loadfile("ChainDock.lua")), env)("QuestieZoneCompletion", ns)
        ns.ChainDock:Initialize()
        env.events:OnEvent("PLAYER_LOGIN")
        env.flush()
        return env, ns.ChainDock, ns.settings, ns
    end

    local function checkTab(tab, anchor, offset)
        assert(tab:IsVisible())
        equal(tab.points[1][1], "TOPLEFT")
        equal(tab.points[1][2], anchor)
        equal(tab.points[1][3], "TOPRIGHT")
        equal(tab.points[1][4], 0)
        equal(tab.points[1][5], -offset)
    end

    test("inactive tabs follow the outer panel edge and return to the log after either close", function()
        local env = fresh(true)
        local tab, border = env.tab, env.WorldMapFrame.BorderFrame
        equal(tab.tooltipText, "Show Quest Chain")
        checkTab(tab, env.SpokenPlacesPanel, 30)
        equal(tab:GetParent(), env.SpokenPlacesPanel)
        equal(env.SpokenPlacesPanelToggle.shown, false)
        env.SpokenPlaces:SetMapPanelCollapsed(true)
        env.flush()
        checkTab(tab, border, 30)
        equal(tab:GetParent(), env.WorldMapFrame)
        equal(env.SpokenPlacesPanelToggle.shown, true)
        tab:click("RightButton", true)
        tab:click("LeftButton", false)
        equal(env.panel, nil)
        tab:click("LeftButton", true)
        env.flush()
        equal(env.SpokenPlacesPanel.shown, false)
        equal(tab.shown, false)
        equal(env.SpokenPlacesPanelToggle.shown, false)
        equal(env.panel.title, "Quest Chain")
        equal(env.panel.width, 388)
        equal(env.panel.points[1][2], border)
        equal(env.panel.points[1][4], 2)
        equal(env.panel.points[2][3], "BOTTOMRIGHT")
        equal(env.contentWidth, 376)
        equal(type(env.activePage()), "table")
        local story = env.QuestieZoneCompletionStoryTab
        equal(story.tooltipText, "Show Place Story")
        checkTab(story, env.panel, 30)
        equal(story:GetParent(), env.panel)
        env.SpokenPlaces:RefreshPanel()
        env.flush()
        equal(env.SpokenPlacesPanelToggle.shown, false)
        equal(env.panel.points[1][4], 2)
        story:click("LeftButton", true)
        env.flush()
        equal(env.panel.shown, false)
        equal(env.contentWidth, nil)
        equal(story.shown, false)
        equal(env.SpokenPlacesPanelToggle.shown, false)
        checkTab(tab, env.SpokenPlacesPanel, 30)
        tab:click("LeftButton", true)
        env.flush()
        equal(env.panel.shown, true)
        equal(env.SpokenPlacesPanel.shown, false)
        env.close:OnClick()
        env.flush()
        checkTab(tab, border, 30)
        equal(env.SpokenPlacesPanelToggle.shown, true)
        equal(story.shown, false)
        equal(#env.tabs, 2)
    end)

    test("disabling the integration releases Spoken's tab without altering its narrow panel", function()
        local env, dock, settings = fresh(true)
        env.SpokenPlacesPanel.width = 220
        env.SpokenPlacesPanel:OnSizeChanged()
        env.flush()
        checkTab(env.tab, env.SpokenPlacesPanel, 30)
        env.tab:click("LeftButton", true)
        env.flush()
        equal(env.panel.width, 340)
        settings.chainTab = false
        dock:ApplySettings()
        env.flush()
        equal(env.SpokenPlacesPanelToggle.shown, true)
        equal(env.tab.shown, false)
        equal(env.QuestieZoneCompletionStoryTab.shown, false)
        env.SpokenPlaces:SetMapPanelCollapsed(false)
        env.flush()
        equal(env.tab:IsVisible(), false)
        equal(env.SpokenPlacesPanel.width, 220)
    end)

    test("switching Journal styles preserves the chain session, tabs and cached frames", function()
        local env, dock, _, ns = fresh(true)
        local style = {active = false, count = 0}
        function style:Enabled() return self.active end
        function style:Panel(host, close)
            self.count = self.count + 1
            self.host, self.close = host, close
        end
        function style:Paint(host, page)
            equal(host, self.host)
            self.content = page
        end
        ns.DaylightStyle = style
        dock:ShowQuest(3909)
        env.flush()
        local first = env.activePage()
        equal(env.selected, 3909)
        equal(style.count, 0)
        first.view, first.history, first.selected = {options = {query = "videre"}, offset = 130}, {{id = 3909}}, 3909
        style.active = true
        dock:RefreshStyle()
        env.flush()
        equal(style.count, 1)
        equal(env.panel:IsVisible(), false)
        equal(env.activePage(), style.content)
        equal(env.activePage().view.options.query, "videre")
        equal(env.activePage().view.offset, 130)
        equal(env.activePage().history, first.history)
        equal(style.host.points[1][4], 2)
        checkTab(env.QuestieZoneCompletionStoryTab, style.host, 30)
        dock:ShowQuest(3912)
        equal(env.selected, 3912)
        equal(env.activePage(), style.content)
        style.active = false
        dock:RefreshStyle()
        env.flush()
        equal(env.activePage(), first)
        equal(first.selected, 3912)
        equal(style.host:IsVisible(), false)
        checkTab(env.QuestieZoneCompletionStoryTab, env.panel, 30)
        style.active = true
        dock:RefreshStyle()
        env.flush()
        equal(style.count, 1)
        style.close()
        env.flush()
        equal(env.activePage(), false)
        checkTab(env.tab, env.WorldMapFrame.BorderFrame, 30)
    end)

    test("closing Quest Chain respects Spoken Places being disabled mid-session", function()
        local env, dock = fresh(true)
        dock:Toggle()
        env.flush()
        env.SpokenPlaces:SetMapPanelShown(false)
        env.SpokenPlaces:RefreshPanel()
        env.flush()
        equal(env.QuestieZoneCompletionStoryTab:IsVisible(), false)
        env.close:OnClick()
        env.flush()
        equal(env.SpokenPlacesPanelToggle.shown, false)
        equal(env.tab.shown, true)
    end)

    local function register(env, dock, label)
        local panel = frame(env.WorldMapFrame)
        panel:Hide()
        local spec = {
            frame = panel, label = label, icon = 123,
            open = function() panel:Show() end,
            close = function() panel:Hide() end,
            available = function() return not panel.disabled end,
        }
        equal(dock:RegisterPanel(spec), true)
        equal(dock:RegisterPanel(spec), false)
        env.flush()
        return panel, env.tabs[#env.tabs]
    end

    test("Spoken opens at its final position with all outer tabs in place before the first timer", function()
        local env, dock = fresh(true)
        local spoken, story = env.SpokenPlaces, env.SpokenPlacesPanel
        local _, journal = register(env, dock, "Journal")
        spoken:SetMapPanelCollapsed(true)
        env.flush()
        checkTab(env.tab, env.WorldMapFrame.BorderFrame, 30)
        checkTab(journal, env.WorldMapFrame.BorderFrame, 83)
        spoken:SetMapPanelCollapsed(false)
        equal(story.gap, 2)
        checkTab(env.tab, story, 30)
        checkTab(journal, story, 83)
        env.flush()
        equal(story.gap, 2)
        spoken:SetMapPanelShown(false)
        spoken:RefreshPanel()
        env.flush()
        spoken:SetMapPanelShown(true)
        spoken:RefreshPanel()
        equal(story.gap, 2)
        checkTab(env.tab, story, 30)
        env.flush()
        equal(story.gap, 2)
    end)

    test("the map tab survives a Spoken open request that never shows a panel", function()
        local env = fresh(true)
        local spoken, border = env.SpokenPlaces, env.WorldMapFrame.BorderFrame
        spoken:SetMapPanelCollapsed(true)
        env.flush()
        spoken:Set("panelWidth", 360)
        checkTab(env.tab, border, 30)
        spoken:Set("mapPanelCollapsed", false)
        equal(env.tab:IsVisible(), false)
        env.flush()
        checkTab(env.tab, border, 30)
    end)

    test("registered panels share a column and can switch to any other panel in one click", function()
        local env, dock = fresh(true)
        local third, a = register(env, dock, "Journal")
        local fourth, b = register(env, dock, "Notes")
        equal(a.tooltipText, "Show Journal")
        checkTab(env.tab, env.SpokenPlacesPanel, 30)
        checkTab(a, env.SpokenPlacesPanel, 83)
        checkTab(b, env.SpokenPlacesPanel, 136)
        a:click("LeftButton", true)
        env.flush()
        local story = env.QuestieZoneCompletionStoryTab
        equal(a:IsVisible(), false)
        equal(env.SpokenPlacesPanel:IsVisible(), false)
        equal(env.SpokenPlacesPanelToggle:IsVisible(), false)
        checkTab(env.tab, third, 30)
        checkTab(b, third, 83)
        checkTab(story, third, 136)
        b:click("LeftButton", true)
        env.flush()
        equal(third:IsVisible(), false)
        checkTab(a, fourth, 83)
        env.tab:click("LeftButton", true)
        env.flush()
        equal(fourth:IsVisible(), false)
        checkTab(a, env.panel, 30)
        checkTab(b, env.panel, 83)
        checkTab(story, env.panel, 136)
        third:Show() -- The addon opened from its own control.
        env.flush()
        equal(env.panel:IsVisible(), false)
        fourth.disabled = true
        dock:Layout()
        equal(b:IsVisible(), false)
        checkTab(story, third, 83)
        story:click("LeftButton", true)
        env.flush()
        equal(third:IsVisible(), false)
        checkTab(a, env.SpokenPlacesPanel, 83)
        env.SpokenPlaces:SetMapPanelCollapsed(true)
        env.flush()
        checkTab(a, env.WorldMapFrame.BorderFrame, 83)
        equal(env.SpokenPlacesPanelToggle:IsVisible(), true)
        equal(#env.tabs, 4)
    end)

    test("a crowded column fits the panel and returns to full size on resize", function()
        local env, dock = fresh(true)
        for i = 1, 12 do register(env, dock, "Panel " .. i) end
        local bottom = 0
        for _, tab in ipairs(env.tabs) do
            local top = -tab.points[1][5] * tab.scale
            assert(top >= bottom)
            bottom = top + tab.height * tab.scale
        end
        assert(bottom <= env.SpokenPlacesPanel.height)
        env.SpokenPlacesPanel.height = 900
        env.SpokenPlacesPanel:OnSizeChanged()
        env.flush()
        equal(env.tab.scale, 1)
    end)

    test("when the screen ends at the panel, the tabs fit along its free lower edge", function()
        local env, dock = fresh(true)
        local story = env.SpokenPlacesPanel
        story.right, story.bottom = 1900, 100
        local _, other = register(env, dock, "Journal")
        equal(env.tab.points[1][1], "TOPRIGHT")
        equal(env.tab.points[1][2], story)
        equal(env.tab.points[1][3], "BOTTOMRIGHT")
        equal(other.points[1][4], -51)
        story.right = 1800
        story:OnSizeChanged()
        env.flush()
        checkTab(env.tab, story, 30)
        checkTab(other, story, 83)
    end)

    test("map close, maximize and close button hide the dock without Spoken", function()
        local env, dock = fresh()
        local map = env.WorldMapFrame
        dock:Toggle()
        env.flush()
        equal(env.panel.points[1][4], 2)
        equal(env.panel.parent, map)
        map.maximized = true
        map:OnSizeChanged()
        env.flush()
        equal(env.panel.shown, false)
        equal(env.tab.shown, false)
        map.maximized = false
        map:OnSizeChanged()
        env.flush()
        equal(env.panel.shown, true)
        env.close:OnClick()
        equal(env.panel.shown, false)
        equal(env.tab.shown, true)
        map:Hide()
        equal(env.tab.shown, false)
    end)

    test("a changing side tab column prompts one Spoken remeasurement per move", function()
        local env, dock = fresh(true)
        env.SpokenPlaces:SetMapPanelCollapsed(true)
        env.flush()
        local other, scans = frame(env.QuestMapFrame), 0
        other.left, other.bottom, other.width, other.height = 800, 520, 48, 50
        env.QuestMapFrame.children = {other}
        env.SpokenPlaces.RefreshPanel = function() scans = scans + 1 end
        env.QuestMapFrame:OnShow()
        env.flush()
        equal(env.tab.points[1][5], -83)
        equal(scans, 1)
        dock:Layout()
        equal(scans, 1)
        env.QuestMapFrame:Hide()
        env.flush()
        equal(env.tab.points[1][5], -30)
        equal(scans, 2)
    end)

    test("an independent map tab keeps its own click and anchoring when it shows or hides", function()
        local env, dock = fresh()
        local map = env.WorldMapFrame
        local other = env.CreateFrame("Frame", "Other", map, "LargeSideTabButtonTemplate")
        other.left, other.bottom = 800, 520
        other:SetPoint("TOPLEFT", map.BorderFrame, "TOPRIGHT", 0, -30)
        other:SetCustomOnMouseUpHandler(noop)
        other:Hide()
        map.children = {other}
        env.events:OnEvent("ADDON_LOADED", "Other")
        env.flush()
        other:Show()
        env.flush()
        checkTab(env.tab, map.BorderFrame, 83)
        dock:Toggle()
        env.flush()
        equal(env.panel.points[1][4], 50)
        checkTab(other, map.BorderFrame, 30)
        equal(other:GetParent(), map)
        equal(other.click, noop)
        other:Hide()
        env.flush()
        equal(env.panel.points[1][4], 2)
    end)

    test("gamepad dock remains outside the map navigation tree and follows scale and fade", function()
        local env, dock = fresh(true)
        local map = env.WorldMapFrame
        env.gamepad, map.scale = true, 0.8
        env.events:OnEvent("CVAR_UPDATE", "InputDeviceInterfaceStyle")
        env.flush()
        equal(env.tab.parent, env.UIParent)
        checkTab(env.tab, env.SpokenPlacesPanel, 30)
        dock:Toggle()
        env.flush()
        equal(env.panel.parent, env.UIParent)
        equal(env.panel.scale, 0.8)
        equal(env.QuestieZoneCompletionStoryTab.parent, env.UIParent)
        checkTab(env.QuestieZoneCompletionStoryTab, env.panel, 30)
        map.alpha = 0.4
        env.panel:OnUpdate()
        equal(env.panel.alpha, 0.4)
        map:Hide()
        equal(env.panel.shown, false)
        equal(env.QuestieZoneCompletionStoryTab.shown, false)
    end)

    test("standalone QuestChain yields only its default map dock while integration is enabled", function()
        local env, dock, settings = fresh()
        local other = frame()
        env.QuestChainPanel = other
        env.QuestChainSettings = {}
        other:SetPoint("TOPLEFT", env.WorldMapFrame, "TOPRIGHT", 2, 0)
        env.events:OnEvent("ADDON_LOADED", "QuestChain")
        env.flush()
        equal(other.shown, false)
        other:Show()
        equal(other.shown, false)
        env.QuestChainSettings.offset = {x = 250, y = 50}
        other:Show()
        equal(other.shown, true)
        env.QuestChainSettings.offset = nil
        other:Hide()
        env.QuestChain = {refresh = function() other:Show() end}
        settings.chainTab = false
        dock:ApplySettings()
        equal(env.tab.shown, false)
        equal(other.shown, true)
        equal(env.QuestChainSettings.hidden, nil)
    end)
end
