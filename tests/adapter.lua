return function(test, equal)
    -- Controlled upstream contracts, not a second implementation of Questie's rules.
    -- Category labels deliberately carry no usable English counts.
    local function fresh()
        local ns = {}
        assert(loadfile("ZoneProgress.lua"))("QuestieZoneCompletion", ns)
        assert(loadfile("QuestieAdapter.lua"))("QuestieZoneCompletion", ns)
        local fixture = {
            ns = ns, records = {}, completed = {}, active = {}, quests = {}, imports = 0,
            zone = 12, parent = {}, readyRegistrations = 0, updateRegistrations = 0,
            readyCalls = 0, updateCalls = 0, toggles = 0, shown = false, tabSelections = {},
        }
        local tree, byCategory = {}, {}
        for _, category in ipairs({"b", "a", "r", "c", "p", "u", "h"}) do
            local group = {value = category, text = "localized label [garbage]", children = {}}
            tree[#tree + 1], byCategory[category] = group, group
        end
        fixture.tree, fixture.byCategory = tree, byCategory
        local states = {WRONG_RACE = 1, WRONG_CLASS = 2, BLACKLISTED = 3, AVAILABLE = 4,
            EXCLUSIVE_BREADCRUMB = 5}
        local db = {QuestPointers = {}, DoableStates = states}
        fixture.db = db
        db.QueryQuestSingle = function(id, key)
            local record = fixture.records[id]
            if key == "name" then return record and record.name end
            if key == "breadcrumbForQuestId" then return record and record.breadcrumbForQuestId end
            error("Unexpected field query: " .. tostring(key))
        end
        db.IsRepeatable = function(id) return fixture.records[id].repeatable == true end
        db.IsDailyQuest = function(id) return fixture.records[id].daily == true end
        db.IsWeeklyQuest = function(id) return fixture.records[id].weekly == true end
        db.IsMonthlyQuest = function(id) return fixture.records[id].monthly == true end
        db.IsDoableVerbose = function(id)
            return "localized explanation", false, fixture.records[id].reason
        end
        db.IsComplete = function() error("Objective readiness cannot prove historical completion") end
        local journey = {zoneMap = {[12] = fixture.quests}, private = {questsByZone = {}}}
        fixture.journey = journey
        function journey.private.questsByZone:CategorizeQuests(quests)
            equal(quests, fixture.quests)
            return fixture.tree
        end
        function journey:IsShown() return fixture.shown end
        function journey:ToggleJourneyWindow()
            fixture.toggles = fixture.toggles + 1
            fixture.shown = not fixture.shown
        end
        journey.tabGroup = {
            tablist = {{value = "journey"}, {value = "zone"}, {value = "faction"}},
            localstatus = {selected = "journey"},
            SelectTab = function(self, value)
                equal(fixture.shown, true, "SelectTab runs after Journey is opened")
                fixture.tabSelections[#fixture.tabSelections + 1] = value
                self.localstatus.selected = value
                -- This models the existing Questie OnGroupSelected callback.
                journey.private.lastOpenWindow = value
            end,
        }
        local modules = {
            QuestieJourney = journey, QuestieDB = db,
            QuestiePlayer = {GetCurrentZoneId = function() return fixture.zone end},
            ZoneDB = {GetParentZoneId = function(_, id) return fixture.parent[id] end},
        }
        fixture.modules = modules
        QuestieLoader = {_modules = modules, ImportModule = function(_, name)
            fixture.imports = fixture.imports + 1
            return modules[name]
        end}
        Questie = {API = {isReady = true}, db = {char = {complete = {}}},
            icons = {complete = "Interface\\Addons\\Questie\\Icons\\complete.blp"}}
        Questie.API.RegisterOnReady = function(callback)
            fixture.readyRegistrations = fixture.readyRegistrations + 1
            if Questie.API.isReady then callback() else fixture.onReady = callback end
        end
        Questie.API.RegisterForQuestUpdates = function(callback)
            fixture.updateRegistrations = fixture.updateRegistrations + 1
            fixture.onUpdate = callback
        end
        LibQuestieDB = {RequireContract = function(required)
            equal(required, 4)
            return fixture.contract ~= false
        end}
        GetRealZoneText = function() return "Elwynn Forest" end
        C_QuestLog = {
            IsOnQuest = function(id)
                if fixture.nilActive then return nil end
                return fixture.active[id] == true
            end,
            IsQuestFlaggedCompleted = function(id)
                if fixture.nilCompletion then return nil end
                if fixture.completionError then error("Completion data temporarily inaccessible") end
                return fixture.completed[id] == true
            end,
            IsQuestFlaggedCompletedOnAccount = function() error("Account completion is outside scope") end,
        }
        InCombatLockdown = function() return fixture.combat == true end
        IsControlKeyDown = function() return fixture.control ~= false end
        LibStub, hooksecurefunc = nil, nil
        function fixture:tracker()
            local frame = {
                GetObjectType = function() return "Frame" end,
                IsShown = function() return true end,
                GetEffectiveScale = function() return 1 end,
                GetWidth = function() return 320 end,
                GetBackdropColor = function() return 0.1, 0.2, 0.3, 0.6 end,
                GetBackdropBorderColor = function() return 1, 1, 1, 0.6 end,
            }
            local base = {IsInitialized = true, baseFrame = frame, isMoving = false, isSizing = false}
            self.dragStarts, self.dragStops = 0, 0
            base.OnDragStart = function(received, button)
                equal(received, frame)
                equal(button, "LeftButton")
                self.dragStarts = self.dragStarts + 1
                if self.rejectStart then return nil end
                base.isMoving, frame.isMoving = true, true
                return true
            end
            base.OnDragStop = function(received, button)
                equal(received, frame)
                equal(button, "LeftButton")
                self.dragStops = self.dragStops + 1
                base.isMoving, frame.isMoving = false, false
                self.nativePositionSaved = true
            end
            self.modules.QuestieTracker = {started = true, Update = function() end,
                UpdateFormatting = function() end, UpdateWidth = function() end}
            base.Update = function() end
            self.modules.TrackerBaseFrame = base
            Questie.db.profile = {trackerEnabled = true, trackerLocked = true}
            return frame, base
        end
        function fixture:sectionTracker(lines)
            self:tracker()
            self.lines, self.log, self.untracked = lines or {}, {}, {}
            self.modules.QuestieTracker.UpdateHeight = function() end
            self.modules.QuestieTracker.IsTrackedByQuestie = function(id) return not self.untracked[id] end
            self.modules.TrackerHeaderFrame = {headerFrame = {}}
            self.modules.TrackerQuestFrame = {questFrame = {ScrollChildFrame = {}}, PositionTrackedQuestsFrame = function() end}
            self.modules.TrackerUtils = {HasQuest = function() return true end,
                GetQuestGroupName = function(quest) return quest.nativeGroup end}
            self.modules.TrackerLinePool = {
                GetHighestIndex = function() return #self.lines end,
                GetLine = function(index) return self.lines[index] end,
                ResetLinesForChange = function() end,
            }
            self.modules.QuestSection = {Draw = function() end}
            self.modules.LineBuilder = {AddHeader = function() end}
            self.modules.TrackerLayout = {}
            self.modules.TrackerData = {GetQuests = function() return self.log end}
            Questie.db.char.isTrackerExpanded = true
            Questie.db.char.collapsedZones = {}
            Questie.db.profile.trackerSortObjectives = "byZone"
        end
        function fixture:add(id, categories, record)
            record = record or {}
            if record.name == nil then record.name = "Quest " .. id end
            self.records[id], self.quests[id], db.QuestPointers[id] = record, true, true
            for category in string.gmatch(categories or "", ".") do
                local group = assert(self.byCategory[category], "Unknown fixture category")
                group.children[#group.children + 1] = {value = id}
            end
            return self
        end
        function fixture:progress(mode)
            return ns.ZoneProgress.Calculate(ns.Adapter:Snapshot(), mode)
        end
        function fixture:connect()
            return ns.Adapter:Connect(function() self.readyCalls = self.readyCalls + 1 end,
                function() self.updateCalls = self.updateCalls + 1 end)
        end
        function fixture:acceptQuestSets()
            self.journey.private.questsByZone.CategorizeQuests = function(_, members)
                local result = {}
                for _, category in ipairs(self.tree) do
                    local group = {value = category.value, children = {}}
                    for _, child in ipairs(category.children) do
                        if members[child.value] then group.children[#group.children + 1] = child end
                    end
                    result[#result + 1] = group
                end
                return result
            end
        end
        function fixture:modern()
            self.journey.private = nil
            self.categories, self.unlisted, self.classified = {}, {}, {}
            self.modules.JourneyQuestCategories = {
                IsListed = function(id) return db.QuestPointers[id] ~= nil and not self.unlisted[id] end,
                Get = function(id)
                    self.classified[id] = (self.classified[id] or 0) + 1
                    return self.categories[id]
                end,
                Collect = function() error("UI classification must not run or yield") end,
            }
            return self
        end
        return fixture
    end

    local function withTrackerSettings(callback)
        local oldSettings, oldPanel, oldCanvas = Settings, SettingsPanel, QuestieOptionsTab_Blizz_tracker
        local f = fresh()
        local options = {opened = {}, layouts = {}, categories = {}, roots = {}}
        local function category(id, children)
            local result = {children = children or {}}
            function result:GetID() return id end
            function result:GetSubcategories() return self.children end
            function result:GetName() error("Category names must not determine navigation") end
            options.categories[id] = result
            return result
        end
        options.category = category
        options.canvas = {tab = {key = "tracker"}}
        options.tracker = category(817)
        options.other = category(818)
        options.root = category(810, {options.other, options.tracker})
        options.roots = {options.root}
        options.layouts[options.tracker] = {GetFrame = function() return options.canvas end}
        options.layouts[options.other] = {GetFrame = function() return {} end}
        options.engine = {tabs = {tracker = {}}}
        f.modules.QuestieOptionsEngine = options.engine
        QuestieOptionsTab_Blizz_tracker = options.canvas
        Settings = {
            GetCategory = function(id) return options.categories[id] end,
            OpenToCategory = function(id) options.opened[#options.opened + 1] = id end,
        }
        SettingsPanel = {
            GetAllCategories = function() return options.roots end,
            GetLayout = function(_, value) return options.layouts[value] end,
        }
        local ok, err = pcall(callback, f, options)
        Settings, SettingsPanel, QuestieOptionsTab_Blizz_tracker = oldSettings, oldPanel, oldCanvas
        if not ok then error(err, 0) end
    end

    test("Questie 12.19 per-quest categories restore counts and percentages without the old zone tree", function()
        local f = fresh():modern()
        for id = 101, 108 do f:add(id) end
        f.categories = {[101] = "completed", [102] = "log", [103] = "available", [104] = "later",
            [105] = "repeatable", [106] = "unobtainable", [107] = "completed", [108] = "completed"}
        f.completed[101], f.active[102], f.active[108] = true, true, true
        f.records[105].repeatable = true
        local total = f:progress("total")
        equal(total.status, "ready")
        equal(total.completed, 1)
        equal(total.inProgress, 2)
        equal(total.available, 1)
        equal(total.missingRequirements, 1)
        equal(total.repeatable, 1)
        equal(total.unobtainable, 1)
        equal(total.alternatives, 1)
        equal(total.total, 5)
        equal(total.percent, 20)
        local available = f:progress("available")
        equal(available.total, 4)
        equal(available.percent, 25)
        equal(f.ns.Adapter:GetGroupSnapshot(12, "Category").status, "ready")
        local batch = f.ns.ZoneProgress.Calculate(f.ns.Adapter:GetQuestSnapshot({101, 102, 103, 104, 105, 106, 107, 108}), "total")
        equal(batch.status, "ready")
        equal(batch.percent, total.percent)
        equal(batch.total, total.total)
    end)

    test("modern hidden and breadcrumb quests keep their primary category without duplicate counts", function()
        local f = fresh():modern()
        f:add(101, "", {breadcrumbForQuestId = 102}):add(102)
        f.categories = {[101] = "available", [102] = "completed"}
        f.completed[102] = true
        Questie.db.char.hidden = {[101] = true, [102] = true}
        local result = f:progress()
        equal(result.status, "ready")
        equal(result.breadcrumbs, 1)
        equal(result.total, 2)
        equal(result.percent, 50)
    end)

    test("modern listing exclusions follow Journey while absent pointers remain unknown", function()
        local f = fresh():modern()
        f:add(101):add(102)
        f.categories[101], f.unlisted[102] = "available", true
        local result = f:progress()
        equal(result.status, "ready")
        equal(result.total, 1)
        equal(result.excluded, 1)
        equal(f.classified[102], nil)
        f.db.QuestPointers[102] = nil
        result = f:progress()
        equal(result.status, "incomplete")
        equal(result.unknown, 1)
        equal(result.percent, nil)
    end)

    test("modern categories never use Questie history or objective readiness as completion", function()
        local f = fresh():modern()
        f:add(101):add(102)
        f.categories = {[101] = "log", [102] = "available"}
        Questie.db.char.complete[101] = true
        f.active[101] = true
        local result = f:progress()
        equal(result.status, "ready")
        equal(result.completed, 0)
        equal(result.inProgress, 1)
        equal(result.percent, 0)
        f.completed[101] = true
        equal(f:progress().percent, 50)
        equal(f:progress().inProgress, 0)
    end)

    test("modern reset quests stay excluded in every category", function()
        local f = fresh():modern()
        f:add(101):add(102, "", {daily = true}):add(103, "", {weekly = true}):add(104, "", {monthly = true})
        f.categories = {[101] = "available", [102] = "completed", [103] = "log", [104] = "later"}
        local result = f:progress()
        equal(result.status, "ready")
        equal(result.total, 1)
        equal(result.repeatable, 3)
    end)

    test("modern absent categories retain verified omissions and suppress unknown percentages", function()
        local f = fresh():modern()
        f:add(101):add(102, "", {reason = f.db.DoableStates.WRONG_CLASS}):add(103)
        f.categories[101] = "available"
        local result = f:progress()
        equal(result.status, "incomplete")
        equal(result.excluded, 1)
        equal(result.unknown, 1)
        equal(result.percent, nil)
    end)

    test("changed modern interfaces cannot fall through to stale legacy categories", function()
        for _, mutate in ipairs({
            function(f) f.modules.JourneyQuestCategories.Get = nil end,
            function(f) f.modules.JourneyQuestCategories.IsListed = nil end,
            function(f) f.modules.JourneyQuestCategories.IsListed = function() return nil end end,
            function(f) f.modules.JourneyQuestCategories.Get = function() return "new-category" end end,
            function(f) f.modules.JourneyQuestCategories.Get = function() error("Changed contract") end end,
        }) do
            local f = fresh()
            local legacy = f.journey.private
            f:modern()
            f.journey.private = legacy
            f:add(101, "a")
            mutate(f)
            equal(f:progress().status, "unavailable")
            equal(f:progress().percent, nil)
        end
    end)

    test("adapter counts character-confirmed completions and future requirements", function()
        local f = fresh()
        f:add(101, "a"):add(102, "c"):add(103, "p"):add(104, "u")
        f.completed[102] = true
        local progress = f:progress()
        equal(progress.status, "ready")
        equal(progress.completed, 1)
        equal(progress.total, 3)
        equal(progress.excluded, 1)
        equal(progress.missingRequirements, 1)
        equal(progress.percent, 100 / 3)
        equal(progress.mode, "total")
    end)

    test("active objective-ready quest and saved Questie history do not imply turn-in", function()
        local f = fresh()
        f:add(101, "a")
        Questie.db.char.complete[101] = true
        local progress = f:progress()
        equal(progress.completed, 0)
        equal(progress.total, 1)
        equal(progress.percent, 0)
    end)

    test("Journey exclusive and virtual completions are excluded without character flags", function()
        local f = fresh()
        f:add(101, "c"):add(102, "a")
        local progress = f:progress()
        equal(progress.completed, 0)
        equal(progress.total, 1)
        equal(progress.alternatives, 1)
        equal(progress.excluded, 1)
    end)

    test("breadcrumb and hidden overlays never duplicate the denominator", function()
        local f = fresh()
        f:add(101, "abh"):add(102, "cbh")
        f.completed[102] = true
        local progress = f:progress()
        equal(progress.total, 2)
        equal(progress.completed, 1)
        equal(progress.percent, 50)
        equal(#f.quests, 0) -- The source is an ID set, never rewritten as an array.
        equal(f.quests[101], true)
        equal(#f.byCategory.b.children, 2)
    end)

    test("repeatables and daily weekly monthly resets are excluded independently", function()
        local f = fresh()
        f:add(101, "r", {repeatable = true}):add(102, "c", {daily = true})
        f:add(103, "a", {weekly = true}):add(104, "p", {monthly = true}):add(105, "a")
        f.completed[102] = true
        local progress = f:progress()
        equal(progress.status, "ready")
        equal(progress.total, 1)
        equal(progress.completed, 0)
        equal(progress.repeatable, 4)
        equal(progress.excluded, 4)
    end)

    test("missing pointers and names prevent a scoped percentage", function()
        local f = fresh()
        f:add(101, "a"):add(102, "a"):add(103, "a")
        f.db.QuestPointers[102] = nil
        f.records[103].name = nil
        local progress = f:progress()
        equal(progress.status, "incomplete")
        equal(progress.total, 1)
        equal(progress.unknown, 2)
        equal(progress.percent, nil)
    end)

    test("unclassified and overlay-only entries stay unknown", function()
        local f = fresh()
        f:add(101, "a"):add(102, "b"):add(103, "h", {reason = f.db.DoableStates.EXCLUSIVE_BREADCRUMB})
        local progress = f:progress()
        equal(progress.status, "incomplete")
        equal(progress.unknown, 2)
        equal(progress.total, 1)
        equal(progress.percent, nil)
    end)

    test("verified race class and blacklist omissions are accounted exclusions", function()
        local f = fresh()
        local states = f.db.DoableStates
        f:add(101, "a"):add(102, "", {reason = states.WRONG_RACE})
        f:add(103, "", {reason = states.WRONG_CLASS}):add(104, "", {reason = states.BLACKLISTED})
        local progress = f:progress()
        equal(progress.status, "ready")
        equal(progress.excluded, 3)
        equal(progress.unknown, 0)
        equal(progress.total, 1)
    end)

    test("unrecognized or absent reason never masquerades as an exclusion", function()
        local f = fresh()
        f:add(101, "a"):add(102, "", {reason = 9876}):add(103, "")
        local progress = f:progress()
        equal(progress.status, "incomplete")
        equal(progress.unknown, 2)
        equal(progress.percent, nil)
    end)

    test("null current map and absent zone group do not imply completion", function()
        local f = fresh()
        f:add(101, "a")
        f.zone = nil
        local progress = f:progress()
        equal(progress.status, "incomplete")
        equal(progress.total, nil)
        equal(progress.percent, nil)
        f.zone = 999
        equal(f:progress().status, "incomplete")
    end)

    test("subzone maps through Questie's parent to the existing Journey set", function()
        local f = fresh()
        f:add(101, "a")
        f.zone, f.parent[123] = 123, 12
        local snapshot = f.ns.Adapter:Snapshot()
        equal(snapshot.status, "ready")
        equal(snapshot.zoneId, 12)
        equal(f:progress().total, 1)
    end)

    test("empty and wholly excluded groups never report 100 percent", function()
        local f = fresh()
        equal(f:progress().status, "incomplete")
        f:add(101, "u")
        local progress = f:progress()
        equal(progress.status, "incomplete")
        equal(progress.percent, nil)
        equal(progress.total, 0)
    end)

    test("default mode shows progress without an opt-in setting", function()
        local f = fresh()
        f:add(101, "c")
        f.completed[101] = true
        local progress = f:progress()
        equal(progress.status, "ready")
        equal(progress.completed, 1)
        equal(progress.total, 1)
        equal(progress.percent, 100)
        equal(progress.message, nil)
    end)

    test("nonboolean completion data and completion errors degrade safely", function()
        local f = fresh()
        f:add(101, "a")
        f.nilCompletion = true
        equal(f:progress().status, "incomplete")
        equal(f:progress().unknown, 1)
        f.nilCompletion, f.completionError = false, true
        equal(f:progress().status, "unavailable")
        equal(type(f.ns.Adapter.lastError), "string")
    end)

    test("new malformed or missing Journey categories disable exact counts", function()
        local mutations = {
            function(f) f.tree[1].value = "new-category" end,
            function(f) f.tree[2].children = false end,
            function(f) table.remove(f.tree, 3) end,
            function(f) f.tree = nil end,
            function(f) f.byCategory.a.children[1].value = 999 end,
        }
        for _, mutate in ipairs(mutations) do
            local f = fresh()
            f:add(101, "a")
            mutate(f)
            equal(f:progress().status, "unavailable")
        end
    end)

    test("contradictory primary categories cannot establish a precise total", function()
        local f = fresh()
        f:add(101, "au")
        local progress = f:progress()
        assert(progress.status == "incomplete" or progress.status == "unavailable")
        equal(progress.percent, nil)
    end)

    test("missing internal module fails without importing or creating that module", function()
        local f = fresh()
        f:add(101, "a")
        f.modules.QuestieJourney = nil
        equal(f:progress().status, "unavailable")
        equal(f.modules.QuestieJourney, nil)
        equal(f.imports, 0)
    end)

    test("changed internal API and reset flag contracts fail safely", function()
        local f = fresh()
        f:add(101, "a")
        f.db.IsDoableVerbose = nil
        equal(f:progress().status, "unavailable")
        f = fresh()
        f:add(101, "a")
        f.db.IsDailyQuest = function() return nil end
        equal(f:progress().status, "incomplete")
        equal(f:progress().unknown, 1)
    end)

    test("active quests split Journey available without being added twice", function()
        local f = fresh()
        f:add(101, "ab"):add(102, "a"):add(103, "c"):add(104, "p"):add(105, "u")
        f.completed[103], f.active[101], f.active[9999] = true, true, true
        local progress = f:progress()
        equal(progress.zoneTotal, 4)
        equal(progress.completed, 1)
        equal(progress.inProgress, 1)
        equal(progress.available, 1)
        equal(progress.missingRequirements, 1)
        equal(progress.breadcrumbs, 1)
        equal(progress.unobtainable, 1)
        equal(progress.percent, 25)
        progress = f:progress("available")
        equal(progress.total, 3)
        equal(progress.percent, 100 / 3)
    end)

    test("confirmed completion wins when a quest briefly remains in the log", function()
        local f = fresh()
        f:add(101, "a")
        f.completed[101], f.active[101] = true, true
        local progress = f:progress()
        equal(progress.completed, 1)
        equal(progress.inProgress, 0)
        equal(progress.available, 0)
    end)

    test("inaccessible quest-log membership cannot fabricate segment counts", function()
        local f = fresh()
        f:add(101, "a")
        f.nilActive = true
        equal(f:progress().status, "incomplete")
        equal(f:progress().unknown, 1)
        C_QuestLog.IsOnQuest = nil
        equal(f:progress().status, "unavailable")
    end)

    test("tracker attachment returns only the initialized enabled Questie frame", function()
        local f = fresh()
        local anchor = {
            GetObjectType = function() return "Frame" end,
            IsShown = function() return true end,
            GetEffectiveScale = function() return 1 end,
        }
        Questie.db.profile = {trackerEnabled = true}
        f.modules.QuestieTracker = {started = true}
        f.modules.TrackerBaseFrame = {IsInitialized = true, baseFrame = anchor}
        equal(f.ns.Adapter:GetTrackerAnchor(), anchor)
        Questie.db.profile.trackerEnabled = false
        equal(f.ns.Adapter:GetTrackerAnchor(), nil)
        Questie.db.profile.trackerEnabled = true
        f.modules.QuestieTracker.started = false
        equal(f.ns.Adapter:GetTrackerAnchor(), nil)
        f.modules.QuestieTracker.started = true
        f.modules.TrackerBaseFrame.baseFrame = {}
        equal(f.ns.Adapter:GetTrackerAnchor(), nil)
        f.modules.TrackerBaseFrame = nil
        equal(f.ns.Adapter:GetTrackerAnchor(), nil)
        equal(f.modules.TrackerBaseFrame, nil)
    end)

    test("embedding discovery requires complete initialized tracker surfaces without creating modules", function()
        local f = fresh()
        local frame, base = f:tracker()
        local before = f.imports
        equal(f.ns.Adapter:GetTrackerIntegration(), nil)
        equal(f.modules.TrackerHeaderFrame, nil)
        local header, quest = {}, {ScrollChildFrame = {}}
        f.modules.TrackerHeaderFrame = {headerFrame = header}
        f.modules.TrackerQuestFrame = {questFrame = quest, PositionTrackedQuestsFrame = function() end}
        f.modules.TrackerUtils = {HasQuest = function() return true end}
        f.modules.QuestieTracker.UpdateHeight = function() end
        Questie.db.char.isTrackerExpanded = true
        local context = f.ns.Adapter:GetTrackerIntegration()
        equal(context.baseFrame, frame)
        equal(context.base, base)
        equal(context.headerFrame, header)
        equal(context.questFrame, quest)
        equal(context.profile, Questie.db.profile)
        equal(context.char, Questie.db.char)
        equal(context.hasQuests(), true)
        equal(f.imports > before, true)
        f.modules.QuestieTracker.UpdateHeight = nil
        equal(f.ns.Adapter:GetTrackerIntegration(), nil)
        equal(f.ns.Adapter:GetTrackerAnchor(), frame)
        f.modules.QuestieTracker.UpdateHeight = function() end
        Questie.db.char.isTrackerExpanded = nil
        equal(f.ns.Adapter:GetTrackerIntegration(), nil)
        Questie.db.char.isTrackerExpanded = false
        equal(f.ns.Adapter:GetTrackerIntegration().char.isTrackerExpanded, false)
        Questie.API.isReady = false
        equal(f.ns.Adapter:GetTrackerIntegration(), nil)
    end)

    test("section discovery maps native header members to full Journey groups including professions", function()
        local f = fresh()
        local cooking = {mode = "zone", expandZone = {zoneId = "Localized Cooking"}}
        local barrens = {mode = "zone", expandZone = {zoneId = "Native Barrens alias"}}
        f:sectionTracker({cooking, {mode = "quest", Quest = {Id = 201}},
            {mode = "objective", Quest = {Id = 201}}, barrens, {mode = "quest", Quest = {Id = 101}}})
        f.journey.zoneMap = {[12] = {[101] = true, [102] = true}, [-304] = {[201] = true, [202] = true}}
        local sections = f.ns.Adapter:GetTrackerSections()
        equal(#sections, 2)
        equal(sections[1].line, cooking)
        equal(sections[1].groupId, -304)
        equal(sections[1].groupName, "Localized Cooking")
        equal(#sections[1].questIds, 1)
        equal(sections[2].groupId, 12)
        equal(sections[2].key, "Native Barrens alias")
        equal(sections[2].index, 4)
    end)

    test("modern independent sorting preserves Fishing and Riverglades section discovery after migration", function()
        local f = fresh()
        local fishing = {mode = "zone", expandZone = {zoneId = "Fishing"}}
        local riverglades = {mode = "zone", expandZone = {zoneId = "Riverglades"}}
        f:sectionTracker({fishing, {mode = "quest", Quest = {Id = 101}},
            riverglades, {mode = "quest", Quest = {Id = 201}}})
        f.journey.zoneMap = {[-101] = {[101] = true}, [16591] = {[201] = true}}
        Questie.db.profile.trackerSortObjectives = nil
        local calls = 0
        f.modules.Sorter = {GetSorts = function()
            calls = calls + 1
            return {compare = function() end}, {order = function() end}
        end}
        local sections = f.ns.Adapter:GetTrackerSections()
        equal(calls, 1)
        equal(#sections, 2)
        equal(sections[1].line, fishing)
        equal(sections[1].groupId, -101)
        equal(sections[2].line, riverglades)
        equal(sections[2].groupId, 16591)
        equal(Questie.db.profile.trackerSortObjectives, nil)
    end)

    test("modern zone grouping follows the selected sorter independently of quest order and profile changes", function()
        local f = fresh()
        f:sectionTracker({{mode = "zone", expandZone = {zoneId = "Riverglades"}},
            {mode = "quest", Quest = {Id = 201}}})
        f.journey.zoneMap = {[16591] = {[201] = true}}
        f.modules.Sorter = {GetSorts = function()
            local profile = Questie.db.profile
            local zones = profile.trackerZoneSort ~= "none" and {order = function() end} or nil
            return profile.trackerQuestSort and {compare = function() end} or nil, zones
        end}
        for _, sort in ipairs({"alphabetical", "proximity", "futureGroupedSort"}) do
            for _, reversed in ipairs({false, true}) do
                Questie.db.profile = {trackerEnabled = true, trackerZoneSort = sort,
                    trackerZoneSortReversed = reversed, trackerQuestSort = "complete", trackerQuestSortReversed = not reversed}
                equal(#f.ns.Adapter:GetTrackerSections(), 1)
                Questie.db.profile.trackerQuestSort = nil
                equal(#f.ns.Adapter:GetTrackerSections(), 1)
            end
        end
        Questie.db.profile.trackerZoneSort = "none"
        equal(#f.ns.Adapter:GetTrackerSections(), 0)
        Questie.db.profile.trackerZoneSort = "alphabetical"
        equal(#f.ns.Adapter:GetTrackerSections(), 1)
    end)

    test("modern aggregate headings never fall back to a stale legacy zone sort", function()
        local f = fresh()
        f:sectionTracker({{mode = "zone", expandZone = {zoneId = "Quests"}},
            {mode = "quest", Quest = {Id = 101}}})
        f.journey.zoneMap = {[12] = {[101] = true}}
        equal(Questie.db.profile.trackerSortObjectives, "byZone")
        f.modules.Sorter = {GetSorts = function() return {compare = function() end}, nil end}
        equal(#f.ns.Adapter:GetTrackerSections(), 0)
        f.modules.Sorter.GetSorts = function() return nil, {order = function() end} end
        equal(#f.ns.Adapter:GetTrackerSections(), 1)
        f.modules.Sorter.GetSorts = function() return nil, nil end
        equal(#f.ns.Adapter:GetTrackerSections(), 0)
    end)

    test("throwing or malformed modern sort definitions cannot expose incorrect section totals", function()
        local f = fresh()
        f:sectionTracker({{mode = "zone", expandZone = {zoneId = "Riverglades"}},
            {mode = "quest", Quest = {Id = 201}}})
        f.journey.zoneMap = {[16591] = {[201] = true}}
        f.modules.Sorter = {GetSorts = function() error("sort API unavailable") end}
        equal(#f.ns.Adapter:GetTrackerSections(), 0)
        equal(type(f.ns.Adapter.trackerError), "string")
        for _, definition in ipairs({false, "alphabetical", {}, {order = true}}) do
            f.modules.Sorter.GetSorts = function() return nil, definition end
            equal(#f.ns.Adapter:GetTrackerSections(), 0)
        end
    end)

    test("legacy zone sorting remains supported when the older Sorter module has no GetSorts", function()
        local f = fresh()
        f:sectionTracker({{mode = "zone", expandZone = {zoneId = "Fishing"}},
            {mode = "quest", Quest = {Id = 101}}})
        f.journey.zoneMap = {[-101] = {[101] = true}}
        f.modules.Sorter = {byZone = function() end}
        for _, sort in ipairs({"byZone", "byZonePlayerProximity", "byZonePlayerProximityReversed"}) do
            Questie.db.profile.trackerSortObjectives = sort
            equal(#f.ns.Adapter:GetTrackerSections(), 1)
            equal(f.ns.Adapter:GetTrackerSections()[1].groupId, -101)
        end
        Questie.db.profile.trackerSortObjectives = "byLevel"
        equal(#f.ns.Adapter:GetTrackerSections(), 0)
        equal(f.modules.Sorter.GetSorts, nil)
    end)

    test("external tracker groups resolve by Questie membership without native tracker frames", function()
        local f = fresh()
        f.journey.zoneMap = {[-304] = {[201] = true, [202] = true},
            [12] = {[101] = true, [301] = true}, [17] = {[301] = true}}
        equal(f.ns.Adapter:ResolveQuestGroup({201, 202, 201}), -304)
        equal(f.ns.Adapter:ResolveQuestGroup({101, 301}), 12)
        equal(f.ns.Adapter:ResolveQuestGroup({301}), nil)
        equal(f.ns.Adapter:ResolveQuestGroup({101, 201}), nil)
        equal(f.ns.Adapter:ResolveQuestGroup({101, 999}), nil)
        equal(f.modules.TrackerBaseFrame, nil)
        f.journey.zoneMap = {[17] = {[201] = true, [202] = true}}
        equal(f.ns.Adapter:ResolveQuestGroup({201, 202}), 17)
    end)

    test("external group resolution rejects unavailable malformed and secret quest IDs", function()
        local f = fresh()
        equal(f.ns.Adapter:ResolveQuestGroup({}), nil)
        equal(f.ns.Adapter:ResolveQuestGroup("Cooking"), nil)
        equal(f.ns.Adapter:ResolveQuestGroup({101, 0}), nil)
        equal(f.ns.Adapter:ResolveQuestGroup({101, 1.5}), nil)
        equal(f.ns.Adapter:ResolveQuestGroup({101, "secret"}), nil)
        local prior = _G.issecretvalue
        _G.issecretvalue = function(value) return value == 101 end
        local ok, value = pcall(f.ns.Adapter.ResolveQuestGroup, f.ns.Adapter, {101})
        _G.issecretvalue = prior
        equal(ok, true)
        equal(value, nil)
        Questie.API.isReady = false
        equal(f.ns.Adapter:ResolveQuestGroup({101}), nil)
        Questie.API.isReady = true
        f.modules.QuestieJourney = nil
        equal(f.ns.Adapter:ResolveQuestGroup({101}), nil)
    end)

    test("collapsed section recovers tracked members through Questie's native grouping", function()
        local f = fresh()
        f:sectionTracker({{mode = "zone", expandZone = {zoneId = "Cooking"}}})
        Questie.db.char.collapsedZones.Cooking = true
        f.log = {[201] = {Id = 201, nativeGroup = "Cooking"}, [301] = {Id = 301, nativeGroup = "Cooking"}}
        f.untracked[301] = true
        f.journey.zoneMap = {[-304] = {[201] = true}, [12] = {[301] = true}}
        local section = f.ns.Adapter:GetTrackerSections()[1]
        equal(section.collapsed, true)
        equal(section.groupId, -304)
        equal(#section.questIds, 1)
        equal(section.questIds[1], 201)
    end)

    test("mixed ambiguous unknown and synthetic headings never invent a group total", function()
        local f = fresh()
        f:sectionTracker({{mode = "zone", expandZone = {zoneId = "Mixed"}},
            {mode = "quest", Quest = {Id = 101}}, {mode = "quest", Quest = {Id = 201}},
            {mode = "zone", expandZone = {zoneId = "Ambiguous"}}, {mode = "quest", Quest = {Id = 301}},
            {mode = "zone", expandZone = {zoneId = "Unknown"}}, {mode = "quest", Quest = {Id = 999}},
            {mode = "zone", expandZone = {zoneId = "Achievements"}}, {mode = "achieve", Quest = {Id = 101}}})
        f.journey.zoneMap = {[12] = {[101] = true, [301] = true}, [-304] = {[201] = true, [301] = true}}
        local sections = f.ns.Adapter:GetTrackerSections()
        equal(#sections, 4)
        for _, section in ipairs(sections) do equal(section.groupId, nil) end
        Questie.db.profile.trackerSortObjectives = "byLevel"
        equal(#f.ns.Adapter:GetTrackerSections(), 0)
    end)

    test("section matching follows Journey redirects and refreshes the index when its map changes", function()
        local f = fresh()
        f:sectionTracker({{mode = "zone", expandZone = {zoneId = "Native title"}},
            {mode = "quest", Quest = {Id = 101}}})
        f.journey.zoneMap = {[141] = {[101] = true}}
        equal(f.ns.Adapter:GetTrackerSections()[1].groupId, 141)
        f.journey.zoneMap = {[12] = {[101] = true}}
        equal(f.ns.Adapter:GetTrackerSections()[1].groupId, 12)
        f.modules.TrackerUtils.GetQuestGroupName = nil
        equal(#f.ns.Adapter:GetTrackerSections(), 0)
        equal(f.modules.TrackerUtils.GetQuestGroupName, nil)
    end)

    test("group snapshots count a whole profession category and preserve its signed identity", function()
        local f = fresh()
        f:add(201, "a"):add(202, "c")
        f.completed[202] = true
        local group = {[201] = true, [202] = true}
        f.journey.zoneMap[-304] = group
        f.journey.private.questsByZone.CategorizeQuests = function(_, members)
            equal(members, group)
            return f.tree
        end
        local snapshot = f.ns.Adapter:GetGroupSnapshot(-304, "Cooking")
        local progress = f.ns.ZoneProgress.Calculate(snapshot, "available")
        equal(progress.zoneId, -304)
        equal(progress.zoneName, "Cooking")
        equal(progress.total, 2)
        equal(progress.completed, 1)
        equal(progress.percent, 50)
        equal(f.ns.Adapter:GetGroupSnapshot(0, "Invalid").status, "unavailable")
    end)

    test("attached Ctrl-drag delegates movement and persistence to Questie's own handlers", function()
        local f = fresh()
        local frame, base = f:tracker()
        local saved = {"original"}
        Questie.db.profile.TrackerLocation = saved
        equal(f.ns.Adapter:StartTrackerDrag(), true)
        equal(base.isMoving, true)
        equal(f.dragStarts, 1)
        equal(Questie.db.profile.TrackerLocation, saved)
        equal(f.ns.Adapter:StopTrackerDrag(), true)
        equal(base.isMoving, false)
        equal(frame.isMoving, false)
        equal(f.dragStops, 1)
        equal(f.nativePositionSaved, true)
        equal(Questie.db.profile.TrackerLocation, saved) -- Only the native handler may persist it.
        equal(f.ns.Adapter:StopTrackerDrag(), true)
        equal(f.dragStops, 1)
    end)

    test("tracker movement rejects missing Ctrl combat rejected starts and unrelated drags", function()
        local f = fresh()
        local _, base = f:tracker()
        f.control = false
        equal(f.ns.Adapter:StartTrackerDrag(), false)
        equal(f.dragStarts, 0)
        f.control, f.combat = true, true
        equal(f.ns.Adapter:StartTrackerDrag(), false)
        equal(f.dragStarts, 0)
        f.combat, f.rejectStart = false, true
        equal(f.ns.Adapter:StartTrackerDrag(), false)
        equal(f.dragStarts, 1)
        equal(f.ns.Adapter.trackerDrag, nil)
        equal(f.dragStops, 0)
        f.rejectStart, base.isMoving = false, true
        equal(f.ns.Adapter:StartTrackerDrag(), false)
        equal(f.dragStops, 0)
        equal(base.isMoving, true)
    end)

    test("tracker stop uses captured handler despite modifier combat readiness or module changes", function()
        local f = fresh()
        local _, base = f:tracker()
        equal(f.ns.Adapter:StartTrackerDrag(), true)
        base.OnDragStop = function() error("Replacement handler must not run") end
        f.modules.TrackerBaseFrame = {}
        Questie.API.isReady = false
        f.combat, f.control = true, false
        equal(f.ns.Adapter:StopTrackerDrag(), true)
        equal(f.dragStops, 1)
        equal(base.isMoving, false)
    end)

    test("Questie may finish a Ctrl drag first without a second save on mouse release", function()
        local f = fresh()
        local frame, base = f:tracker()
        equal(f.ns.Adapter:StartTrackerDrag(), true)
        base.OnDragStop(frame, "LeftButton")
        equal(f.dragStops, 1)
        equal(f.ns.Adapter:StopTrackerDrag(), true)
        equal(f.ns.Adapter.trackerDrag, nil)
        equal(f.dragStops, 1)
    end)

    test("tracker start errors clean up only movement started by that attempt", function()
        local f = fresh()
        local frame, base = f:tracker()
        base.OnDragStart = function()
            base.isMoving, frame.isMoving = true, true
            error("Native handler failed after beginning")
        end
        equal(f.ns.Adapter:StartTrackerDrag(), false)
        equal(f.dragStops, 1)
        equal(base.isMoving, false)
        equal(f.ns.Adapter.trackerDrag, nil)
    end)

    test("tracker styling copies rendered font colors size and current background settings", function()
        local f = fresh()
        f:tracker()
        local profile = Questie.db.profile
        profile.trackerBackdropEnabled, profile.trackerBorderEnabled = true, true
        profile.trackerFontSizeHeader, profile.trackerFontSizeObjective = 14, 11
        profile.trackerFontObjective, profile.trackerFontOutline = "Custom body", "OUTLINE"
        local label = {
            GetFont = function() return "Fonts/CustomHeader.ttf", 16, "THICKOUTLINE" end,
            GetTextColor = function() return 0.9, 0.8, 0.1 end,
        }
        f.modules.TrackerHeaderFrame = {headerFrame = {trackedQuests = {label = label}}}
        f.modules.TrackerLayout = {MARGIN_LEFT = 18, MARGIN_RIGHT = 28}
        LibStub = function(name, silent)
            equal(name, "LibSharedMedia-3.0")
            equal(silent, true)
            return {Fetch = function(_, kind, name)
                equal(kind, "font")
                equal(name, "Custom body")
                return "Fonts/CustomBody.ttf"
            end}
        end
        local style = f.ns.Adapter:GetTrackerStyle()
        equal(style.width, 320)
        equal(style.leftInset, 18)
        equal(style.rightInset, 28)
        equal(style.headerFont, "Fonts/CustomHeader.ttf")
        equal(style.headerFontSize, 16)
        equal(style.headerOutline, "THICKOUTLINE")
        equal(style.font, "Fonts/CustomBody.ttf")
        equal(style.fontSize, 12)
        equal(style.outline, "OUTLINE")
        equal(style.headerColor[1], 0.9)
        equal(style.backdropColor[4], 0.6)
        equal(style.borderColor[4], 0.6)
        style.headerColor[1] = 0
        equal(f.ns.Adapter:GetTrackerStyle().headerColor[1], 0.9)
        profile.trackerBackdropEnabled = false
        style = f.ns.Adapter:GetTrackerStyle()
        equal(style.backdropEnabled, false)
        equal(style.backdropColor[4], 0)
        equal(style.borderColor[4], 0)
    end)

    test("native section styling matches rendered zone typography inline color and row geometry", function()
        local f = fresh()
        f:tracker()
        Questie.db.profile.trackerFontSizeZone = 12
        local line = {mode = "zone", label = {
            GetFont = function() return "Fonts/NativeZone.ttf", 14, "THICKOUTLINE" end,
            GetTextColor = function() return 1, 1, 1 end,
            GetText = function() return "|cFFC0C0C0Localized zone|r" end,
        }, GetPoint = function() return "TOPLEFT", {}, "TOPLEFT", 10, 0 end,
            GetWidth = function() return 276 end}
        f.modules.TrackerLinePool = {GetFirstLine = function() return line end}
        local style = f.ns.Adapter:GetTrackerStyle()
        equal(style.zoneFont, "Fonts/NativeZone.ttf")
        equal(style.zoneFontSize, 14)
        equal(style.fontSize, 14)
        equal(style.zoneOutline, "THICKOUTLINE")
        equal(style.zoneColor[1], 192 / 255)
        equal(style.zoneColor[2], 192 / 255)
        equal(style.sectionLeftInset, 10)
        equal(style.sectionRightInset, 34)
        style.zoneColor[1] = 0
        equal(f.ns.Adapter:GetTrackerStyle().zoneColor[1], 192 / 255)
    end)

    test("native section styling follows configured fonts and shared content margins", function()
        local f = fresh()
        f:tracker()
        local profile = Questie.db.profile
        profile.trackerFontZone, profile.trackerFontSizeZone, profile.trackerFontOutline = "Native zone", 15, "OUTLINE"
        local line = {mode = "zone", GetPoint = function() return "TOPLEFT", {}, "TOPLEFT", 12, 0 end,
            GetWidth = function() return 260 end}
        f.modules.TrackerLinePool = {GetLine = function(index) equal(index, 1); return line end}
        LibStub = function()
            return {Fetch = function(_, kind, name)
                if name == "Native zone" then return "Fonts/ProfileZone.ttf" end
            end}
        end
        local style = f.ns.Adapter:GetTrackerStyle()
        equal(style.zoneFont, "Fonts/ProfileZone.ttf")
        equal(style.zoneFontSize, 15)
        equal(style.fontSize, 15)
        equal(style.zoneOutline, "OUTLINE")
        equal(style.sectionLeftInset, 12)
        equal(style.sectionRightInset, 32)
        equal(style.contentWidth, 276)
    end)

    test("progress body size follows zone names independently of objective text size", function()
        local f = fresh()
        f:tracker()
        local profile = Questie.db.profile
        profile.trackerFontSizeZone, profile.trackerFontSizeObjective = 17, 9
        local style = f.ns.Adapter:GetTrackerStyle()
        equal(style.fontSize, 17)
        equal(style.zoneFontSize, 17)
        profile.trackerFontSizeObjective = 26
        equal(f.ns.Adapter:GetTrackerStyle().fontSize, 17)
        profile.trackerFontSizeZone = 22
        style = f.ns.Adapter:GetTrackerStyle()
        equal(style.fontSize, 22)
        equal(style.zoneFontSize, 22)
        profile.trackerFontSizeZone = false
        equal(f.ns.Adapter:GetTrackerStyle().fontSize, 12)
    end)

    test("resolved rendered zone font size also drives progress values after native updates", function()
        local f = fresh()
        f:tracker()
        local rendered = 14
        Questie.db.profile.trackerFontSizeZone, Questie.db.profile.trackerFontSizeObjective = 26, 8
        f.modules.TrackerLinePool = {GetFirstLine = function()
            return {mode = "zone", label = {GetFont = function() return "Zone.ttf", rendered, "OUTLINE" end}}
        end}
        local style = f.ns.Adapter:GetTrackerStyle()
        equal(style.zoneFontSize, 14)
        equal(style.fontSize, 14)
        rendered = 20
        style = f.ns.Adapter:GetTrackerStyle()
        equal(style.zoneFontSize, 20)
        equal(style.fontSize, 20)
        Questie.db.profile.trackerFontSizeObjective = 30
        equal(f.ns.Adapter:GetTrackerStyle().fontSize, 20)
    end)

    test("stale early header widths cannot change live progress width after resize or reset", function()
        local f = fresh()
        local frame = f:tracker()
        local liveWidth = 363
        frame.GetWidth = function() return liveWidth end
        local stale = {mode = "zone", GetPoint = function() return "TOPLEFT", {}, "TOPLEFT", 10, 0 end,
            GetWidth = function() return 159 end}
        f.modules.TrackerLinePool = {GetFirstLine = function() return stale end}
        local style = f.ns.Adapter:GetTrackerStyle()
        equal(style.contentWidth, 319)
        equal(style.sectionRightInset, 34)
        liveWidth = 204
        stale.GetWidth = function() return 319 end
        style = f.ns.Adapter:GetTrackerStyle()
        equal(style.contentWidth, 160)
        equal(style.sectionRightInset, 34)
        liveWidth = 484
        equal(f.ns.Adapter:GetTrackerStyle().contentWidth, 440)
    end)

    test("native interaction detection reads module and frame flags without importing modules", function()
        local f = fresh()
        local frame, base = f:tracker()
        local imports = f.imports
        equal(f.ns.Adapter:IsTrackerInteracting(), false)
        base.isSizing = true
        equal(f.ns.Adapter:IsTrackerInteracting(), true)
        base.isSizing, frame.isMoving = false, true
        equal(f.ns.Adapter:IsTrackerInteracting(), true)
        frame.isMoving = false
        equal(f.ns.Adapter:IsTrackerInteracting(), false)
        equal(f.imports, imports)
        f.modules.TrackerBaseFrame = nil
        equal(f.ns.Adapter:IsTrackerInteracting(), false)
        equal(f.modules.TrackerBaseFrame, nil)
    end)

    test("optional missing or failing section measurements preserve safe tracker styling", function()
        local f = fresh()
        f:tracker()
        f.modules.TrackerLinePool = {GetFirstLine = function() error("pool not initialized") end}
        local style = f.ns.Adapter:GetTrackerStyle()
        equal(style.sectionLeftInset, 10)
        equal(style.sectionRightInset, 34)
        equal(style.zoneFontSize, 12)
        f.modules.TrackerLinePool.GetFirstLine = function()
            return {mode = "zone", GetPoint = function() error("changed point contract") end,
                GetWidth = function() return 10000 end, label = {GetFont = function() error("font unavailable") end}}
        end
        style = f.ns.Adapter:GetTrackerStyle()
        equal(style.sectionLeftInset, 10)
        equal(style.sectionRightInset, 34)
        equal(style.zoneFontSize, 12)
    end)

    test("layout observers register once and never propagate a callback failure into Questie", function()
        local f = fresh()
        local frame = f:tracker()
        frame.SetBackdropColor = function() end
        frame.SetBackdropBorderColor = function() end
        local hooks, calls = {}, 0
        hooksecurefunc = function(object, key, callback)
            hooks[#hooks + 1] = {object, key, callback}
        end
        equal(f.ns.Adapter:ObserveTrackerLayout(function() calls = calls + 1 end), true)
        equal(#hooks, 6)
        equal(f.ns.Adapter:ObserveTrackerLayout(function() error("Duplicate listener") end), true)
        equal(#hooks, 6)
        hooks[1][3]()
        equal(calls, 1)
        equal(hooks[5][1], frame)
        equal(hooks[5][2], "SetBackdropColor")
        hooks[5][3]()
        equal(calls, 2)
        f = fresh()
        f:tracker()
        hooks = {}
        hooksecurefunc = function(object, key, callback) hooks[#hooks + 1] = callback end
        equal(f.ns.Adapter:ObserveTrackerLayout(function() error("Layout temporarily unavailable") end), true)
        equal(pcall(hooks[1]), true)
        equal(type(f.ns.Adapter.trackerError), "string")
    end)

    test("tracker hover delegates to the existing Questie fader without changing settings", function()
        local f = fresh()
        f:tracker()
        local entered, left = 0, 0
        f.modules.TrackerFadeTicker = {
            Unfade = function() entered = entered + 1 end,
            Fade = function() left = left + 1 end,
        }
        f.ns.Adapter:SetTrackerHover(true)
        f.ns.Adapter:SetTrackerHover(false)
        equal(entered, 1)
        equal(left, 1)
        Questie.db.profile.trackerEnabled = false
        f.ns.Adapter:SetTrackerHover(true)
        equal(entered, 1)
    end)

    test("public callbacks bind once and already-ready registration is synchronous", function()
        local f = fresh()
        equal(f:connect(), true)
        equal(f.readyCalls, 1)
        equal(f:connect(), true)
        equal(f.readyRegistrations, 1)
        equal(f.updateRegistrations, 1)
        f.onUpdate(101, 2, "QUEST_UPDATED")
        equal(f.updateCalls, 1)
    end)

    test("not-ready startup waits for public readiness without reading Journey", function()
        local f = fresh()
        Questie.API.isReady = false
        equal(f:connect(), true)
        equal(f.readyCalls, 0)
        equal(f.ns.Adapter:Snapshot().status, "waiting")
        equal(f.imports, 0)
        Questie.API.isReady = true
        f.onReady()
        equal(f.readyCalls, 1)
    end)

    test("missing dependencies changed public APIs and unsupported contracts report failure", function()
        local f = fresh()
        Questie = nil
        equal(f:connect(), false)
        equal(f.ns.Adapter:Snapshot().status, "unavailable")
        f = fresh()
        Questie.API.RegisterForQuestUpdates = nil
        equal(f:connect(), false)
        f = fresh()
        f.contract = false
        equal(f:connect(), false)
        equal(f.ns.Adapter:Snapshot().status, "unavailable")
        equal(f.readyRegistrations, 0)
        equal(f.updateRegistrations, 0)
    end)

    test("throwing database contract or callback registration does not escape", function()
        local f = fresh()
        LibQuestieDB.RequireContract = function() error("Provider unavailable") end
        equal(f:connect(), false)
        equal(f.ns.Adapter:Snapshot().status, "unavailable")
        f = fresh()
        Questie.API.RegisterForQuestUpdates = function() error("Changed callback contract") end
        equal(f:connect(), false)
        equal(type(f.ns.Adapter.lastError), "string")
    end)

    test("tracker settings opens the registered Tracker canvas by identity and exact category ID", function()
        withTrackerSettings(function(f, options)
            equal(f.ns.Adapter:OpenTrackerSettings(), true)
            equal(f.ns.Adapter:OpenTrackerSettings(), true)
            equal(#options.opened, 2)
            equal(options.opened[1], 817)
            equal(options.opened[2], 817)
            equal(f.toggles, 0)
            equal(f.modules.QuestieOptionsEngine, options.engine)
            equal(#options.roots, 1)
            equal(#options.root.children, 2)
        end)
    end)

    test("tracker settings refuses missing or incompatible native options without opening another page", function()
        for _, mutate in ipairs({
            function(f) f.modules.QuestieOptionsEngine = nil end,
            function(_, o) o.engine.tabs.tracker = nil end,
            function() QuestieOptionsTab_Blizz_tracker = nil end,
            function(_, o) o.canvas.tab.key = "general" end,
            function() Settings = nil end,
            function() Settings.OpenToCategory = nil end,
            function() Settings.GetCategory = nil end,
            function() SettingsPanel = nil end,
            function() SettingsPanel.GetAllCategories = nil end,
            function() SettingsPanel.GetLayout = nil end,
            function(_, o) o.roots = nil end,
            function(_, o) o.layouts[o.tracker] = nil end,
            function(_, o) o.root.GetSubcategories = function() return nil end end,
            function(_, o) o.tracker.GetID = nil end,
            function(_, o) o.tracker.GetID = function() return 0 end end,
            function(_, o) o.tracker.GetID = function() return 1.5 end end,
            function(_, o) o.tracker.GetID = function() return math.huge end end,
            function(_, o) o.tracker.GetID = function() return "817" end end,
            function() Settings.GetCategory = function() return {} end end,
        }) do
            withTrackerSettings(function(f, options)
                mutate(f, options)
                local ok, reason = f.ns.Adapter:OpenTrackerSettings()
                equal(ok, false)
                equal(type(reason), "string")
                equal(#options.opened, 0)
                equal(f.toggles, 0)
            end)
        end
    end)

    test("tracker category traversal handles duplicate roots and cycles without mutating native lists", function()
        withTrackerSettings(function(f, options)
            options.root.children[3] = options.root
            options.roots[2] = options.tracker
            equal(f.ns.Adapter:OpenTrackerSettings(), true)
            equal(#options.opened, 1)
            equal(options.opened[1], 817)
            equal(#options.roots, 2)
            equal(#options.root.children, 3)
        end)
    end)

    test("tracker settings refuses ambiguous or stale canvas registrations", function()
        withTrackerSettings(function(f, options)
            options.layouts[options.other] = {GetFrame = function() return options.canvas end}
            equal(f.ns.Adapter:OpenTrackerSettings(), false)
            equal(#options.opened, 0)
        end)
        withTrackerSettings(function(f, options)
            QuestieOptionsTab_Blizz_tracker = {tab = {key = "tracker"}}
            equal(f.ns.Adapter:OpenTrackerSettings(), false)
            equal(#options.opened, 0)
        end)
    end)

    test("tracker settings contains native lookup and opening failures", function()
        for _, mutate in ipairs({
            function() QuestieLoader.ImportModule = function() error("Module lookup failed") end end,
            function() SettingsPanel.GetAllCategories = function() error("Category lookup failed") end end,
            function() SettingsPanel.GetLayout = function() error("Layout lookup failed") end end,
            function(_, o) o.tracker.GetID = function() error("Category ID unavailable") end end,
            function() Settings.GetCategory = function() error("Registry unavailable") end end,
            function() Settings.OpenToCategory = function() error("Native options opening failed") end end,
        }) do
            withTrackerSettings(function(f, options)
                mutate(f, options)
                local ok, reason = f.ns.Adapter:OpenTrackerSettings()
                equal(ok, false)
                equal(type(reason), "string")
                equal(type(f.ns.Adapter.lastError), "string")
                equal(f.toggles, 0)
            end)
        end
    end)

    test("tracker settings refuses combat and Questie initialization before native lookups", function()
        withTrackerSettings(function(f, options)
            f.combat = true
            local ok, reason = f.ns.Adapter:OpenTrackerSettings()
            equal(ok, false)
            equal(reason, "Open Questie tracker settings after combat.")
            equal(f.imports, 0)
            equal(#options.opened, 0)
            f.combat = false
            Questie.API.isReady = false
            equal(f.ns.Adapter:OpenTrackerSettings(), false)
            equal(f.imports, 0)
            equal(#options.opened, 0)
            Questie = nil
            equal(f.ns.Adapter:OpenTrackerSettings(), false)
            equal(f.imports, 0)
        end)
    end)

    test("Journey opens once and selects Quests by Zone without overwriting its zone selection", function()
        local f = fresh()
        f.journey.private.lastZoneSelection = {2, 12, "a\001101"}
        local selection = f.journey.private.lastZoneSelection
        equal(f.ns.Adapter:OpenJourney(), true)
        equal(f.ns.Adapter:OpenJourney(), true)
        equal(f.toggles, 1)
        equal(f.shown, true)
        equal(#f.tabSelections, 2)
        equal(f.tabSelections[1], "zone")
        equal(f.journey.tabGroup.localstatus.selected, "zone")
        equal(f.journey.private.lastOpenWindow, "zone")
        equal(f.journey.private.lastZoneSelection, selection)
        equal(selection[3], "a\001101")
    end)

    test("already-open Journey always switches back to Quests by Zone without closing", function()
        local f = fresh()
        f.shown = true
        f.journey.tabGroup.localstatus.selected = "faction"
        f.journey.private.lastOpenWindow = "faction"
        equal(f.ns.Adapter:OpenJourney(), true)
        equal(f.journey.tabGroup.localstatus.selected, "zone")
        f.journey.tabGroup.localstatus.selected = "journey"
        equal(f.ns.Adapter:OpenJourney(), true)
        equal(f.journey.tabGroup.localstatus.selected, "zone")
        equal(f.toggles, 0)
        equal(f.shown, true)
    end)

    test("missing disabled or changed zone-tab interfaces do not open an unrelated Journey view", function()
        for _, mutate in ipairs({
            function(f) f.journey.tabGroup = nil end,
            function(f) f.journey.tabGroup.SelectTab = nil end,
            function(f) f.journey.tabGroup.tablist = nil end,
            function(f) f.journey.tabGroup.tablist = {{value = "journey"}} end,
            function(f) f.journey.tabGroup.tablist[2].disabled = true end,
        }) do
            local f = fresh()
            mutate(f)
            equal(f.ns.Adapter:OpenJourney(), false)
            equal(f.toggles, 0)
            equal(f.shown, false)
            equal(#f.tabSelections, 0)
        end
    end)

    test("zone navigation reports blocked opening failed selection and callback errors", function()
        local f = fresh()
        f.journey.ToggleJourneyWindow = function() end
        equal(f.ns.Adapter:OpenJourney(), false)
        equal(#f.tabSelections, 0)
        f = fresh()
        f.journey.tabGroup.SelectTab = function() end
        equal(f.ns.Adapter:OpenJourney(), false)
        f = fresh()
        f.journey.tabGroup.SelectTab = function() error("Changed zone callback") end
        equal(f.ns.Adapter:OpenJourney(), false)
        equal(type(f.ns.Adapter.lastError), "string")
    end)

    test("tracker question-mark icon reuses Questie's own validated texture without assets", function()
        local f = fresh()
        equal(f.ns.Adapter:GetTrackerIcon(), "Interface\\Addons\\Questie\\Icons\\complete.blp")
        Questie.icons.complete = 123456
        equal(f.ns.Adapter:GetTrackerIcon(), 123456)
        for _, invalid in ipairs({"", "   ", 0, -1, 1.5, math.huge, {}, false}) do
            Questie.icons.complete = invalid
            equal(f.ns.Adapter:GetTrackerIcon(), nil)
        end
        Questie.icons = nil
        equal(f.ns.Adapter:GetTrackerIcon(), nil)
        Questie = nil
        equal(f.ns.Adapter:GetTrackerIcon(), nil)
    end)

    test("Journey navigation refuses combat and unavailable initialization", function()
        local f = fresh()
        f.combat = true
        equal(f.ns.Adapter:OpenJourney(), false)
        equal(f.toggles, 0)
        equal(f.imports, 0)
        f.combat = false
        Questie.API.isReady = false
        equal(f.ns.Adapter:OpenJourney(), false)
        equal(f.toggles, 0)
        Questie.API.isReady = true
        f.journey.ToggleJourneyWindow = function() error("Upstream UI changed") end
        equal(f.ns.Adapter:OpenJourney(), false)
        equal(type(f.ns.Adapter.lastError), "string")
    end)

    test("overall membership union deduplicates overlapping zones and profession categories", function()
        local f = fresh()
        f.journey.zoneMap = {[12] = {[101] = true, [102] = true}, [-304] = {[102] = true, [103] = true}}
        local ids, source = f.ns.Adapter:GetKnownQuestIds()
        equal(#ids, 3)
        equal(ids[1], 101)
        equal(ids[2], 102)
        equal(ids[3], 103)
        equal(source, f.journey.zoneMap)
        equal(f.ns.Adapter:GetKnownQuestIds(), ids)
        f.journey.zoneMap = {[141] = {[103] = true}}
        local replacement, newSource = f.ns.Adapter:GetKnownQuestIds()
        equal(#replacement, 1)
        equal(replacement[1], 103)
        equal(newSource == source, false)
    end)

    test("overall malformed membership cannot silently produce an exact union", function()
        local f = fresh()
        for _, map in ipairs({{[12] = {["invalid"] = true}}, {[12] = {[101] = false}},
            {[12] = {[1.5] = true}}, {[12] = "missing members"}, {["bad category"] = {[101] = true}}}) do
            f.journey.zoneMap = map
            local ids, state = f.ns.Adapter:GetKnownQuestIds()
            equal(ids, nil)
            equal(state.status, "incomplete")
        end
    end)

    test("overall membership respects readiness missing modules and empty known data", function()
        local f = fresh()
        Questie.API.isReady = false
        local ids, state = f.ns.Adapter:GetKnownQuestIds()
        equal(ids, nil)
        equal(state.status, "waiting")
        equal(f.imports, 0)
        Questie.API.isReady = true
        f.journey.zoneMap = {}
        equal(#f.ns.Adapter:GetKnownQuestIds(), 0)
        f.modules.QuestieJourney = nil
        ids, state = f.ns.Adapter:GetKnownQuestIds()
        equal(ids, nil)
        equal(state.status, "unavailable")
    end)

    test("arbitrary quest batches share current-zone eligibility and confirmed history rules", function()
        local f = fresh()
        f:add(101, "a"):add(102, "c"):add(103, "p"):add(104, "r", {repeatable = true})
            :add(105, "a", {daily = true}):add(106, "u"):add(107, "c")
        f.completed[102], f.active[101] = true, true
        local zone = f:progress("total")
        f:acceptQuestSets()
        f.modules.QuestiePlayer, f.modules.ZoneDB = nil, nil
        local batch = f.ns.Adapter:GetQuestSnapshot({101, 102, 103, 104, 105, 106, 107, 102}, "All known quests")
        local result = f.ns.ZoneProgress.Calculate(batch, "total")
        equal(#batch.quests, 7)
        equal(result.zoneName, "All known quests")
        for _, field in ipairs({"completed", "total", "inProgress", "available", "missingRequirements", "repeatable", "alternatives", "unobtainable"}) do
            equal(result[field], zone[field], field)
        end
        equal(result.completed, 1)
        equal(result.inProgress, 1)
        equal(result.total, 3)
    end)

    test("overall unknown pointers remain unknown and malformed batch lists fail safely", function()
        local f = fresh()
        f:add(101, "a")
        f:acceptQuestSets()
        local result = f.ns.ZoneProgress.Calculate(f.ns.Adapter:GetQuestSnapshot({101, 999}), "total")
        equal(result.status, "incomplete")
        equal(result.unknown, 1)
        equal(result.percent, nil)
        equal(f.ns.Adapter:GetQuestSnapshot({101, "bad"}).status, "unavailable")
        equal(f.ns.Adapter:GetQuestSnapshot({[2] = 101}).status, "unavailable")
    end)

    test("only verified objective updates can leave overall historical counts cached", function()
        local f = fresh()
        Questie.API.Enums = {QuestUpdateTriggerReason = {QUEST_UPDATED = 37, QUEST_ACCEPTED = 38}}
        equal(f.ns.Adapter:IsObjectiveOnlyUpdate(1, 37), true)
        equal(f.ns.Adapter:IsObjectiveOnlyUpdate(nil, 37), false)
        equal(f.ns.Adapter:IsObjectiveOnlyUpdate(0, 37), false)
        equal(f.ns.Adapter:IsObjectiveOnlyUpdate(1, 38), false)
        equal(f.ns.Adapter:IsObjectiveOnlyUpdate(1, 2), false)
        Questie.API.Enums.QuestUpdateTriggerReason.QUEST_UPDATED = false
        equal(f.ns.Adapter:IsObjectiveOnlyUpdate(1, false), false)
        Questie.API.Enums = nil
        equal(f.ns.Adapter:IsObjectiveOnlyUpdate(1, 37), false)
    end)
end
