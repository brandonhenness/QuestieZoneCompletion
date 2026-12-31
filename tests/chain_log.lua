return function(test, equal)
    local function fixture(focus, native)
        local s = {visible = true, timers = {}, hooks = {}, updates = 0, pins = 0, invalidations = 0, resets = 0}
        s.char, s.tracker, s.native = {TrackerFocus = focus}, {FocusQuest = function() end}, native
        local function frame(parent)
            local f = {visible = true}
            function f:IsVisible() return self.visible end
            function f:IsShown() return self.visible end
            function f:GetParent() return parent end
            function f:HookScript(event, fn)
                assert(not self[event], "hooked twice: " .. event)
                self[event] = fn
            end
            return f
        end
        s.frame, s.map = frame, frame()
        s.quests = frame(s.map)
        s.details, s.scroll = frame(s.quests), frame(s.quests)
        s.quests.DetailsFrame = s.details
        s.row = frame(s.scroll)
        s.row.questID = 3909
        s.row.Text = {
            width = 200,
            GetStringWidth = function() return 120 end,
            GetWidth = function(self) return self.width end,
            IsTruncated = function(self) return self.truncated end,
            SetText = function() error("must not rewrite the title") end,
        }
        function s.row:CreateFontString()
            assert(not s.label, "label leaked on pooled row")
            local f = frame(self)
            function f:SetTextColor() end
            function f:SetText(text) self.text = text end
            function f:GetStringWidth() return 30 end
            function f:SetPoint(_, owner, _, x) self.owner, self.x = owner, x end
            function f:Show() self.visible = true end
            function f:Hide() self.visible = false end
            s.label = f
            return f
        end
        s.scroll.titleFramePool = {EnumerateActive = function() return pairs({[s.row] = true}) end}
        local tip = {}
        function tip:IsOwned(row) return self.owner == row end
        function tip:SetOwner(row) self.owner = row end
        function tip:SetText(text) self.text = text end
        function tip:AddLine(line) self.line = line end
        function tip:Show() self.shown = true end
        function tip:Hide() self.shown = false end
        local page = {}
        function page:Update(id) s.updates, s.pick = s.updates + 1, id end
        function page:Pin(id, dungeon) s.pins, s.pick, s.dungeon = s.pins + 1, id, dungeon end
        local function noRedraw() error("must not call a hooked function") end
        local env = setmetatable({
            WorldMapFrame = s.map, QuestMapFrame = s.quests, QuestScrollFrame = s.scroll,
            GameTooltip = tip, QuestChain = false, QuestLogQuests_Update = noRedraw,
            QuestMapFrame_ShowQuestDetails = noRedraw, QuestMapFrame_CloseQuestDetails = noRedraw,
            QuestLog_SetSelection = noRedraw,
            Questie = {db = {char = s.char}},
            QuestieLoader = {_modules = {TrackerUtils = s.tracker}},
            C_SuperTrack = native ~= nil and {
                GetSuperTrackedQuestID = function() return s.native end,
                IsSuperTrackingQuest = function() return not s.waypoint end,
            },
            hooksecurefunc = function(name, fn, method)
                if method then
                    equal(name, s.tracker)
                    name, fn = fn, method
                end
                assert(not s.hooks[name], "duplicate secure hook")
                s.hooks[name] = fn
            end,
            CreateFrame = function()
                assert(not s.events, "duplicate event receiver")
                local f = {registered = {}}
                function f:SetScript(name, fn) self[name] = fn end
                function f:RegisterEvent(name) self.registered[name] = true end
                s.events = f
                return f
            end,
            C_Timer = {After = function(_, fn) table.insert(s.timers, fn) end},
            GetCursorPosition = function() return s.x or 100, 200 end,
            GetMouseFoci = function() return {s.focus} end,
            IsModifierKeyDown = function() return s.modified end,
        }, {__index = _G})
        env._G = env
        local ns = {
            settings = {chainTags = true},
            ChainDetails = {showArea = function(id, entry)
                s.area, s.active = id, entry
                if s.move then s.move() end
            end},
            ChainModel = {
                logEntry = function(id, entry)
                    local api = env.C_QuestLog
                    if not api or not api.GetLogIndexForQuestID then return entry end
                    local index = api.GetLogIndexForQuestID(id)
                    if index then return {index = index} end
                end,
                DB = {[3909] = {"The Videre Elixir"}, [3912] = {"Meet at the Grave"}, [4041] = {"Helper"}},
                K = {NAME = 1},
                chainOf = function(id) return {list = id == 4041 and {4041} or {3908, 3909, 3912}} end,
                selectedQuest = function() return 3912 end,
                invalidate = function() s.resets = s.resets + 1 end,
            },
            ChainBrowse = {
                instanceName = function(name) if name == "Deadmines" then return "The Deadmines" end end,
                invalidate = function() s.invalidations = s.invalidations + 1 end,
            },
        }
        setfenv(assert(loadfile("QuestieAdapter.lua")), env)("QuestieZoneCompletion", ns)
        setfenv(assert(loadfile("ChainLog.lua")), env)("QuestieZoneCompletion", ns)
        s.log, s.settings, s.env = ns.ChainLog, ns.settings, env
        function s:connect()
            self.log:Connect(self.map, function() if self.visible then return page end end)
        end
        function s:fire(name, key)
            assert(self.events.registered[name], "missing event " .. name)
            self.events:OnEvent(name, key)
        end
        function s:track(id)
            self.native = id
            self:fire("SUPER_TRACKING_CHANGED")
        end
        function s:flush()
            local timers = self.timers
            self.timers = {}
            for _, fn in ipairs(timers) do fn() end
        end
        s:connect()
        s:flush()
        return s
    end

    test("a folded zone is reopened before rechecking the native title by quest ID", function()
        local s = fixture()
        s.settings.chainTab = true
        local button = {}
        local title = {questID = 3909}
        function button:SetAttribute(key, value) self[key] = value end
        s.quests.visible = false
        function s.map:SetQuestLogPanelShown(on) s.quests.visible = on end
        function s.scroll:ExpandHeaderForQuest(id)
            equal(s.quests.visible, true)
            s.expanded = id
        end
        s.env.C_QuestLog = {
            GetLogIndexForQuestID = function() return 8 end,
            SetSelectedQuest = function(id) s.selection = id end,
        }
        s.move = function()
            equal(s.selection, 3909)
            equal(s.expanded, nil)
            s.moved = true
        end
        s.env.QuestLogQuests_GetQuestButton = function(id)
            equal(id, 3909)
            assert(s.moved)
            if s.expanded then return title end
        end
        equal(s.log:OpenQuest(button, 3909), true)
        equal(s.selection, 3909)
        equal(s.expanded, 3909)
        equal(s.area, 3909)
        equal(s.active.index, 8)
        equal(button.clickbutton1, title)
        s.hooks.QuestMapFrame_ShowQuestDetails(3909)
        s.log:Opened(3909)
        s:flush()
        equal(s.pick, nil)
        equal(s.log:Selection(), 3909)
    end)

    test("native routing rejects recycled and restricted titles and doesn't toggle tracking", function()
        local s = fixture()
        s.settings.chainTab = true
        local button, header, title = {}, {}, {questID = 4041}
        function button:SetAttribute(key, value) self[key] = value end
        s.env.QuestLogQuests_GetQuestButton = function() return title end
        s.env.QuestObjectiveTracker = {GetExistingBlock = function(_, id)
            equal(id, 3909)
            return {HeaderButton = header}
        end}
        s.log:OpenQuest(button, 3909, {})
        equal(button.clickbutton1, header)
        button.clickbutton1 = nil
        title.questID, title.HasAccessConstraints = 3909, function() return true end
        s.env.IsModifiedClick = function(key) return key == "QUESTWATCHTOGGLE" end
        s.log:OpenQuest(button, 3909, {})
        equal(button.clickbutton1, nil)
        s.env.InputUtil = {IsGamepadUIEnabled = function() return true end}
        s.area = nil
        s.log:OpenQuest(button, 3909, {})
        equal(s.area, 3909)
        equal(button.clickbutton1, nil)
    end)

    test("chain hooks follow the visible details, coalesce selection updates and attach once", function()
        local s = fixture()
        s.details.questID = 3909
        equal(s.log:Selection(), 3909)
        s.details.visible = false
        equal(s.log:Selection(), 3912)
        s.env.QuestMapFrame_OpenToQuestDetails = function() end
        s:connect()
        s.hooks.QuestMapFrame_OpenToQuestDetails(3912)
        s.hooks.QuestMapFrame_ShowQuestDetails(3909)
        s:fire("QUEST_LOG_UPDATE")
        s.hooks.QuestLog_SetSelection()
        equal(s.updates, 0)
        s:flush()
        equal(s.updates, 1)
        equal(s.pick, 3909)
        s.hooks.QuestMapFrame_ShowQuestDetails(3912)
        s.visible = false
        s:flush()
        equal(s.updates, 1)
        s:fire("QUEST_TURNED_IN", 3909)
        s:fire("UPDATE_FACTION")
        s:fire("PLAYER_LEVEL_UP")
        equal(s.invalidations, 3)
        equal(s.resets, 2)
        equal(#s.timers, 0)
    end)

    test("Questie focus wins over stale details until another log pick, even with the panel closed", function()
        local s = fixture(3909)
        equal(s.log:Selection(), 3909)
        s:connect()
        s.details.questID = 3909
        s.hooks.QuestMapFrame_ShowQuestDetails(3909)
        s.hooks.FocusQuest(s.tracker, 4041) -- failed focus
        equal(s.log:Selection(), 3909)
        s.char.TrackerFocus = 3912
        s.hooks.FocusQuest(s.tracker, 3912)
        s.hooks.QuestMapFrame_ShowQuestDetails(3909) -- QuestMapFrame_UpdateAll
        s:fire("QUEST_LOG_UPDATE")
        s:flush()
        equal(s.pick, 3912)
        s.details:OnShow()
        s:fire("QUEST_LOG_UPDATE")
        s:flush()
        equal(s.pick, nil)
        equal(s.log:Selection(), 3912)
        s.details.visible = false
        s.details:OnHide() -- Back, then click the old quest again
        s.details.visible = true
        s.hooks.QuestMapFrame_ShowQuestDetails(3909)
        s:flush()
        equal(s.log:Selection(), 3909)
        s.visible = false
        s.char.TrackerFocus = 4041
        s.hooks.FocusQuest(s.tracker, 4041)
        equal(#s.timers, 0)
        s.visible = true
        equal(s.log:Selection(), 4041)
        s:fire("QUEST_REMOVED", 4041)
        equal(s.log:Selection(), 3909)
    end)

    test("hiding the map preserves an open detail page until the log actually closes it", function()
        local s = fixture(nil, 0)
        s.details.questID = 3909
        s.hooks.QuestMapFrame_ShowQuestDetails(3909)
        s:flush()
        s.map.visible, s.visible = false, false
        s.details:OnHide() -- parent hidden, details still shown
        s:track(3912)
        s:flush()
        s.map.visible, s.visible = true, true
        s.details:OnShow()
        s.hooks.QuestMapFrame_ShowQuestDetails(3909)
        s:flush()
        equal(s.log:Selection(), 3912)
        s.hooks.QuestMapFrame_CloseQuestDetails()
        s.hooks.QuestMapFrame_ShowQuestDetails(3909)
        s:flush()
        equal(s.pick, 3909)
    end)

    test("native focus coalesces with Questie, ignores waypoints and follows changes without Questie", function()
        local s = fixture(3909, 3912)
        equal(s.log:Selection(), 3912)
        s:track(0)
        s.char.TrackerFocus = 4041
        s:track(4041)
        s.hooks.FocusQuest(s.tracker, 4041)
        s:flush()
        equal(s.updates, 1)
        equal(s.pick, 4041)
        s:track(4041)
        s.waypoint = true
        s:track(3909)
        s.waypoint = false
        s:track(0)
        s:track(nil)
        s:flush()
        equal(s.updates, 1)
        equal(s.log:Selection(), 4041)
        s:track(3909)
        s:track(0) -- automatic tracking immediately cleared on accept
        s:flush()
        equal(s.pick, nil)
        equal(s.log:Selection(), 4041)
        s.env.Questie, s.env.QuestieLoader = nil, nil
        s.visible = false
        s:connect()
        s:track(3912)
        s:flush()
        s.visible = true
        equal(s.log:Selection(), 3912)
        s:track(3909)
        s.hooks.QuestMapFrame_ShowQuestDetails(4041)
        s:flush()
        equal(s.pick, 4041)
        s:track(3909) -- duplicate native notification after a deliberate log click
        s:flush()
        equal(s.log:Selection(), 4041)
        s:track(999999)
        s:flush()
        equal(s.pick, 999999)
    end)

    test("quest steps respect Spoken's space, tooltip ownership and recycled log rows", function()
        local s = fixture()
        local tip = s.env.GameTooltip
        equal(s.label.text, "2/3")
        equal(s.label.owner, s.row.Text)
        equal(s.label.x, 125)
        s.row:OnEnter()
        equal(tip.text, "The Videre Elixir")
        equal(tip.line, "Part 2/3 of a quest chain")
        tip.owner = s.map
        s.row:OnLeave()
        equal(tip.shown, true)
        s.row.Text.width = 145
        s.log:Tags()
        equal(s.label.visible, false)
        s.row.Text.width, s.row.Text.truncated = 200, true
        s.log:Tags()
        equal(s.label.visible, false)
        s.row.Text.truncated, s.row.questID = false, 3912
        s.hooks.QuestLogQuests_Update()
        s:flush()
        equal(s.label.visible, true)
        equal(s.label.text, "3/3")
        s.row:OnEnter()
        equal(tip.text, "Meet at the Grave")
        s.row:OnLeave()
        equal(tip.shown, false)
        -- The pool can reassign the row before the deferred redraw runs.
        s.row.questID = 999999
        s.row:OnEnter()
        equal(tip.shown, false)
        s.row.questID = 4041
        s.log:Tags()
        equal(s.label.visible, false)
        s.row:OnEnter()
        equal(tip.shown, false)
    end)

    test("step labels yield to standalone QuestChain and respect the character setting", function()
        local s = fixture()
        s.env.QuestChain = {}
        s.log:Tags()
        equal(s.label.visible, false)
        s.row:OnEnter()
        equal(s.env.GameTooltip.owner, nil)
        s.env.QuestChain, s.settings.chainTags = nil, false
        s.log:Tags()
        equal(s.label.visible, false)
        s.settings.chainTags = true
        s.log:Tags()
        equal(s.label.visible, true)
    end)

    test("map clicks select quest or dungeon pins only while the chain page is open", function()
        local s = fixture()
        local pin = s.frame(s.map)
        pin.UiMapID, pin.data = 42, {Id = 999, questId = "3909"}
        local function click(target, button, dx)
            s.focus, s.x = target, 100
            s:fire("GLOBAL_MOUSE_DOWN", button or "LeftButton")
            s.x = s.x + (dx or 0)
            s:fire("GLOBAL_MOUSE_UP", button or "LeftButton")
            s:flush()
        end
        click(s.frame(pin))
        equal(s.pick, 3909)
        click(pin, "RightButton")
        click(pin, nil, 20)
        click(s.row)
        s.modified = true
        click(pin)
        s.modified, pin.miniMapIcon = false, true
        click(pin)
        pin.miniMapIcon, pin.data.Type = false, "manual"
        click(pin)
        equal(s.pins, 1)
        local native = s.frame(s.map)
        native.questID = 3912
        click(native)
        equal(s.pick, 3912)
        local dungeon = s.frame(s.map)
        dungeon.pinTemplate, dungeon.name = "DungeonEntrancePinTemplate", "Deadmines"
        click(dungeon)
        equal(s.dungeon, "The Deadmines")
        s.visible = false
        click(native)
        equal(s.pins, 3)
    end)

    test("party progress reads only visible online members from Questie's existing logs", function()
        local ns, modules = {}, {}
        local env = setmetatable({
            IsInGroup = function() return true end,
            UnitInParty = function(name) return name ~= "Left" and name ~= "Rae" end,
            UnitInRaid = function(name) return name == "Rae" end,
            UnitIsUnit = function(name, unit) return name == "Self" and unit == "player" end,
            UnitIsConnected = function(name) return name ~= "Offline" end,
            QuestieLoader = {_modules = modules, ImportModule = function() error("unexpected import") end},
        }, {__index = _G})
        setfenv(assert(loadfile("QuestieAdapter.lua")), env)("QuestieZoneCompletion", ns)
        equal(ns.Adapter:QuestParty(3909), nil)
        local players = {
            Rae = {{finished = true}, {finished = false}}, Bo = {{finished = true}},
            Left = {}, Offline = {}, Hidden = {}, Self = {}, Invalid = "stale",
        }
        modules.QuestieComms = {remoteQuestLogs = {[3909] = players}}
        modules.CommsVisibility = {ShouldShowPartyObjective = function(self, name, id)
            equal(self, modules.CommsVisibility)
            equal(id, 3909)
            return name ~= "Hidden"
        end}
        local lines = ns.Adapter:QuestParty(3909)
        equal(#lines, 2)
        equal(lines[1], "Bo is ready to turn in.")
        equal(lines[2], "Rae is on this quest.")
        equal(players.Rae[2].finished, false)
        equal(ns.Adapter:QuestParty(3912), nil)
        env.IsInGroup = function() return false end
        equal(ns.Adapter:QuestParty(3909), nil)
    end)
end
