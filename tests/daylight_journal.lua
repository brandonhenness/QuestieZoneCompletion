return function(test, equal)
    local owner = "QuestieZoneCompletion_DaylightUI"
    local function fixture(options)
        local s = options or {}
        local hooks, labels, timers = {}, {}, {}
        local function noop() end
        local function frame()
            return {shown = true, IsShown = function(self) return self.shown end,
                IsVisible = function(self) return self.shown end, HookScript = noop, RegisterEvent = noop,
                SetScript = function(self, name, fn) self[name] = fn end}
        end
        local row, journal = frame(), {S = {page = "list"}, frame = frame()}
        row.quest, row.tag, row.party = {id = 3909}, frame(), frame()
        row.prog = {value = "0/1"}
        row.title = {width = 155, GetStringWidth = function() return 120 end,
            GetWidth = function(self) return self.width end, IsTruncated = function(self) return self.truncated end}
        local stack = {pieces = {{zone = "Feralas"}, row}}
        journal.frame.list = {stack = stack}
        journal.FillList, journal.Apply, journal.Tip = noop, noop, noop
        function journal.ShowQuest(id)
            if id == 3909 or id == 3912 then journal.S.page, journal.S.quest = "quest", id end
        end
        function journal.OpenTo(id)
            s.mapQuest = id
            if journal.frame:IsVisible() then journal.ShowQuest(id, true)
            else s.pending = id end
        end
        local me = {}
        function me.Hook(tbl, key, fn)
            equal(tbl, journal)
            assert(not hooks[key], "duplicate hook")
            if key == s.reject then return false end
            local original = tbl[key]
            hooks[key] = original
            tbl[key] = function(...) original(...); fn(...) end
            return key
        end
        function me.Unhook(key) journal[key], hooks[key] = hooks[key], nil end
        local mod = {ns = {Journal = journal}}
        local api = {major = 1, minor = 17,
            For = function(name) equal(name, owner); return me end,
            IsModuleEnabled = function(name) equal(name, "Quests"); return not s.disabled end,
            GetSetting = function(_, path) equal(path, "journal"); return not s.off end,
        }
        function api.Text(parent, size)
            equal(parent, row)
            equal(size, "small")
            local label = frame()
            label.SetTextColor, label.ClearAllPoints = noop, noop
            function label:GetStringWidth() return 30 end
            function label:SetPoint(_, anchor, point, x) self.anchor, self.point, self.x = anchor, point, x end
            function label:SetText(value) self.value = value end
            function label:Hide() self.shown = false end
            function label:Show() self.shown = true end
            labels[#labels + 1] = label
            return label
        end
        local tip = {IsOwned = function(_, b) return b == row and not s.foreign end,
            AddLine = function(self, line) self.line = line end, Show = noop}
        local ns = {settings = {chainTab = true, chainTags = true},
            ChainModel = {DB = {[3909] = true, [3912] = true, [101] = true},
                selectedQuest = function() return 101 end,
                chainOf = function(id) return {list = id == 101 and {101} or {3908, 3909, 3912}} end},
            Adapter = {TrackerFocus = noop, ObserveTrackerFocus = noop},
            ChainDock = {RefreshStyle = function() s.styles = (s.styles or 0) + 1 end}}
        local details, map = frame(), frame()
        details.questID, details.GetAlpha = 101, function() return 0 end
        local env = setmetatable({
            QuestieZoneCompletion = ns, QuestChain = {}, WorldMapFrame = map,
            QuestMapFrame = {DetailsFrame = details}, QuestMapFrame_ShowQuestDetails = noop,
            GameTooltip = tip, DaylightUI = {API = api, Plugins = {list = {[owner] = {off = s.pluginOff}}},
                GetModule = function() if not s.missing then return mod end end},
            CreateFrame = function() s.events = frame(); return s.events end,
            hooksecurefunc = function(name, cb) equal(name, "QuestMapFrame_ShowQuestDetails"); s.redraw = cb end,
            C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end},
            InCombatLockdown = function() return s.combat end,
            issecretvalue = function(value) return value == 777 end,
        }, {__index = _G})
        env._G = env
        local page = {Update = function(_, id) s.pick = id end}
        setfenv(assert(loadfile("ChainLog.lua")), env)("QuestieZoneCompletion", ns)
        ns.ChainLog:Connect(map, function() if not s.closed then return page end end)
        setfenv(assert(loadfile(owner .. "/DaylightJournal.lua")), env)(owner)
        function s:flush() while #timers > 0 do table.remove(timers, 1)() end end
        s:flush()
        s.row, s.stack, s.tip, s.labels, s.hooks = row, stack, tip, labels, hooks
        s.integration, s.log, s.settings = ns.DaylightJournal, ns.ChainLog, ns.settings
        return s, journal
    end

    test("Daylight journal follows successful quest opens without relying on the tracker or veiled log", function()
        local s, j = fixture()
        equal(s.integration:IsActive(), true)
        equal(s.log:Selection(), nil)
        s.redraw(101)
        equal(s.log:Selection(), nil)
        j.ShowQuest(3909)
        s:flush()
        equal(s.pick, 3909)
        j.ShowQuest(9999) -- unavailable
        s.redraw(101)
        j.FillList()
        s:flush()
        equal(s.log:Selection(), 3909)
        s.closed = true
        j.ShowQuest(3912, true)
        equal(s.log:Selection(), 3912)
        s.settings.chainTab = false
        j.ShowQuest(3909)
        equal(s.log:Selection(), 3912)
        j.frame.shown = false
        equal(s.integration:Visible(), false)
        equal(s.integration:IsActive(), true)
        s.off = true
        j.Apply()
        equal(s.integration:IsActive(), false)
        equal(s.styles, 2)
    end)

    test("Chain clicks open the Daylight journal and map even while the quest log is expanding", function()
        local s, j = fixture()
        equal(s.integration:OpenQuest(3909), true)
        equal(s.mapQuest, 3909)
        equal(j.S.quest, 3909)
        equal(s.integration:OpenQuest(9999), false)
        j.frame.shown = false
        equal(s.integration:OpenQuest(3912), true)
        equal(s.mapQuest, 3912)
        equal(s.pending, 3912)
        equal(j.S.quest, 3909)
        j.frame.shown = true
        j.ShowQuest(s.pending, true)
        equal(j.S.quest, 3912)
    end)

    test("Daylight quest routing skips invalid IDs, combat and disabled or incompatible journals", function()
        for _, options in ipairs({{disabled = true}, {pluginOff = true}, {off = true}, {combat = true}}) do
            local s = fixture(options)
            equal(s.integration:OpenQuest(3909), false)
            equal(s.mapQuest, nil)
        end
        local s, j = fixture()
        for _, id in ipairs({0, -1, 1.5, "3912", 777}) do equal(s.integration:OpenQuest(id), false) end
        equal(s.mapQuest, nil)
        for _, route in ipairs({false, function() error("unsupported") end, function() return false end}) do
            j.OpenTo = route
            equal(s.integration:OpenQuest(3909), false)
        end
    end)

    test("Daylight steps respect badges, reserved title room, tooltip ownership and pooled rows", function()
        local s, j = fixture()
        local label, row = s.labels[1], s.row
        equal(label.value, "2/3")
        equal(label.anchor, row.tag)
        equal(label.point, "RIGHT")
        equal(label.x, 5)
        -- Available title width already excludes tag, party and progress.
        row.title.width = 154
        j.FillList()
        equal(label.shown, false)
        j.Tip(row)
        equal(s.tip.line, "Part 2/3 of a quest chain")
        s.tip.line, s.foreign = nil, true
        j.Tip(row)
        equal(s.tip.line, nil)
        row.title.width, row.tag.shown, row.quest.id = 200, false, 3912
        j.FillList()
        equal(label.shown, true)
        equal(label.value, "3/3")
        equal(label.anchor, row.title)
        equal(label.x, 125)
        equal(row.prog.value, "0/1")
        row.title.truncated = true
        j.FillList()
        equal(label.shown, false)
        row.title.truncated, row.quest.id = false, 101
        j.FillList()
        equal(label.shown, false)
        row.quest.id = 3909
        s.settings.chainTags = false
        s.log:Tags()
        equal(label.shown, false)
        s.settings.chainTags, s.settings.chainTab = true, false
        s.log:Tags()
        equal(label.shown, true)
        s.stack.pieces = {}
        j.FillList()
        equal(label.shown, false)
        equal(#s.labels, 1)
    end)

    test("Daylight journal handles delayed loading, disabled modules and rejected plugin hooks", function()
        for _, options in ipairs({{disabled = true}, {pluginOff = true}, {reject = "Tip"}}) do
            local s = fixture(options)
            equal(next(s.hooks), nil)
            equal(s.integration:IsActive(), false)
            equal(s.log:Selection(), 101)
        end
        local s, j = fixture({missing = true})
        equal(s.integration:IsActive(), false)
        s.missing = false
        j.ShowQuest(3909)
        s.events:OnEvent("ADDON_LOADED", "DaylightUI_Quests")
        s.events:OnEvent("PLAYER_LOGIN")
        equal(s.integration:IsActive(), true)
        equal(s.styles, 1)
        equal(s.log:Selection(), 3909)
        for _, id in ipairs({0, -1, 1.5, "3912", 777}) do s.log:Select(id) end
        equal(s.log:Selection(), 3909)
    end)
end
