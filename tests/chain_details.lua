return function(test, equal)
    local function fixture()
        local ns, frames = {}, {}
        local env = setmetatable({}, { __index = _G })
        local function noop() end
        local widget = {
            SetColorTexture = noop, SetAllPoints = noop, SetJustifyH = noop, SetWordWrap = noop,
            SetTextColor = noop, SetShadowColor = noop, ClearAllPoints = noop,
        }
        local function object(parent)
            return setmetatable({ parent = parent, scripts = {} }, { __index = widget })
        end
        function widget:CreateTexture()
            self.art = object(self)
            return self.art
        end
        function widget:CreateFontString() return object(self) end
        function widget:SetScript(key, callback) self.scripts[key] = callback end
        widget.HookScript = widget.SetScript
        function widget:RegisterEvent(event) self.event = event end
        function widget:UnregisterEvent() self.event = nil end
        function widget:GetParent() return self.parent end
        function widget:SetParent(value) self.parent = value end
        function widget:SetPoint(...) self.point = {...} end
        function widget:SetSize(w, h) self.width, self.height = w, h end
        function widget:SetAlpha(a) self.alpha = a end
        function widget:SetScale(s) self.scale = s end
        function widget:SetTexture(t) self.texture = t end
        function widget:SetBlendMode(mode) self.blendMode = mode end
        function widget:SetFrameLevel(level) self.level = level end
        function widget:GetLeft() return 1000 end
        function widget:SetHeight(h) self.height = h end
        function widget:GetHeight() return self.height end
        function widget:SetWidth(w) self.width = w end
        function widget:GetWidth() return self.width end
        function widget:SetText(text) self.text = text end
        function widget:SetSpacing(value) self.spacing = value end
        function widget:GetStringHeight() return math.ceil(#self.text * 6 / self.width) * 14 end
        function widget:Show() self.shown = true end
        function widget:Hide()
            self.shown = false
            if self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function widget:SetOwner(owner) self.owner, self.lines = owner, {} end
        function widget:IsOwned(owner) return self.owner == owner end
        function widget:SetItemByID(id) self.id = id end
        function widget:AddLine(line) self.lines[#self.lines + 1] = line end
        function widget:AddDoubleLine(a, b) self:AddLine(a .. " " .. b) end
        env.CreateFrame = function(_, _, parent)
            local frame = object(parent)
            frames[#frames + 1] = frame
            return frame
        end
        env.GameTooltip = object()
        env.UnitLevel = function() return 52 end
        env.UnitRace = function() return "Human", "Human", 1 end
        env.UnitClass = function() return "Rogue", "ROGUE", 4 end
        env.UnitFactionGroup = function() return "Alliance" end
        env.IsShiftKeyDown = function() return env.shift end
        env.C_QuestLog = {
            IsQuestFlaggedCompleted = function() return false end,
            GetQuestObjectives = function() return {{ text = "0/1 Videre Elixir" }} end,
        }
        for _, name in ipairs({"ChainData", "ChainModel", "ChainDetails"}) do
            setfenv(assert(loadfile(name .. ".lua")), env)("QuestieZoneCompletion", ns)
        end
        ns.ChainModel.init()
        return ns.ChainDetails, env, frames, ns.ChainModel, ns
    end

    test("Chain tooltips distinguish namesakes, show progress, group and gear without hiding other tips", function()
        local D, env = fixture()
        local owner, log = {}, {[3909] = {index = 1}}
        D.hover(owner, 3909, "inlog", log, "Inspect this step", {"A friend is on this step"})
        local tip = env.GameTooltip
        local first = table.concat(tip.lines, "\n")
        for _, line in ipairs({"0/1 Videre Elixir", "Gregan Brewspewer", "5100 XP", "A friend", "Inspect this step"}) do
            assert(first:find(line, 1, true), line)
        end
        D.hover(owner, 4041, "available", log)
        assert(table.concat(tip.lines, "\n"):find("Videre Elixir Quest", 1, true))
        D.hover(owner, 9, "available", log)
        local rewards = table.concat(tip.lines, "\n")
        assert(rewards:find("Choose one") and rewards:find("Harvester's Pants") and rewards:find("Suggested for your class"))
        tip:SetOwner({})
        D.leave()
        equal(tip.shown, true)
    end)

    test("Chain details reuse one card, measure wrapped ink, hide unused controls and clear unknown quests", function()
        local D, _, frames = fixture()
        local parent = {}
        D.expand(parent, 45, 300, 9, "available", {})
        local card = frames[1]
        assert(card.buttons[4].shown and card.buttons[2].label.text:find("Choose one"))
        local count = #frames
        local h = D.expand(parent, 83, 172, 3909, "inlog", {[3909] = {index = 1}})
        equal(#frames, count)
        equal(card.point[5], -83)
        equal(card.height, h)
        assert(h >= card.labels.body:GetStringHeight() + card.buttons[1]:GetHeight())
        assert(not card.labels.body.text:find("|cff") and card.buttons[1].label.text:find("Donova Snowden"))
        equal(card.buttons[2].shown, false)
        equal(D.expand(parent, 0, 172, 999999, "unknown", {}), 0)
        equal(card.shown, false)
    end)

    test("Aquementas separates live objectives, prose, locations and XP even when the card wraps", function()
        local D, env, frames = fixture()
        env.C_QuestLog.GetQuestObjectives = function(id)
            equal(id, 4005)
            return {{text = "0/1 Silver Totem of Aquementas"}}
        end
        local parent, log = {}, {[4005] = {index = 1}}
        local wide = D.expand(parent, 0, 448, 4005, "inlog", log)
        local card = frames[1]
        local labels, body = card.labels, card.labels.body
        local narrow = D.expand(parent, 0, 268, 4005, "inlog", log)
        assert(narrow > wide and body == card.labels.body)
        equal(body.spacing, 2)
        equal(labels.progress.text, "0/1 Silver Totem of Aquementas")
        assert(body.text:find("Take the Book of Aquor", 1, true))
        equal(labels.rewards.text, "5450 XP")
        assert(not labels.notice)
        local bottom, count = 0, 0
        for _, element in ipairs({labels.Objectives, labels.progress, labels.Description, body,
                labels.facts, labels.Locations, card.buttons[1], card.buttons[2], labels.Rewards, labels.rewards}) do
            assert(element.shown)
            local top = -element.point[5]
            local height = element.label and element:GetHeight() or element:GetStringHeight()
            if element.label then assert(top >= bottom)
            else assert(top >= bottom + 4) end
            bottom, count = top + height, count + 1
        end
        equal(count, 10)
        assert(narrow > bottom)
        D.expand(parent, 0, 268, 4005, "done", {})
        assert(labels.Objective.shown and not labels.Description.shown)
        assert(not labels.Objectives.shown and not labels.progress.shown)
        assert(labels.Rewards.shown and labels.rewards.shown)
    end)

    test("items without XP or money keep their heading and empty quests leave no blank panel", function()
        local D, _, frames = fixture()
        local parent = {}
        D.expand(parent, 0, 288, 16, "done", {})
        local card = frames[1]
        assert(card.labels.Rewards.shown and not card.labels.rewards)
        assert(not card.labels.Objective and not card.labels.Description)
        local item
        for _, button in ipairs(card.buttons) do
            if button.itemID then item = button break end
        end
        assert(item and item.shown and item.point[5] < card.labels.Rewards.point[5])
        equal(D.expand(parent, 0, 288, 7421, "done", {}), 0)
        assert(not card.shown and not card.labels.Rewards.shown and not item.shown)
    end)

    test("reusing the expanded card keeps warnings separate and hides unused sections", function()
        local D, _, frames = fixture()
        D.expand({}, 0, 288, 3909, "locked", {})
        local labels = frames[1].labels
        assert(labels.notice.text:find("Needs") and labels.requirements.text:find("ReadyCheck"))
        assert(labels.Requirements.shown and labels.facts.shown)
        D.expand({}, 0, 288, 3909, "inlog", {[3909] = {failed = true}})
        assert(labels.notice.shown and labels.notice.text:find("Abandon"))
        assert(not labels.Requirements.shown and not labels.requirements.shown)
        D.expand({}, 0, 288, 3909, "turnin", {[3909] = {complete = true}})
        assert(not labels.notice.shown and not labels.facts.shown)
        assert(labels.progress.shown and labels.Rewards.shown)
    end)

    test("chain previews leave waypoints untouched and prefer a live objective over the giver", function()
        local D, env = fixture()
        local map, objective = nil, 42
        env.GetQuestUiMapID = function(id) equal(id, 3909); return objective end
        env.C_QuestLog.GetNextWaypoint = function() return 73, 0.12, 0.23 end
        env.C_Map = {
            OpenWorldMap = function(id) map = id end,
            GetMapChildrenInfo = function() return {{name = "Winterspring", mapID = 99}} end,
            SetUserWaypoint = function() error("unexpected user waypoint") end,
        }
        D.showArea(3909, {})
        equal(map, 42)
        objective = 0
        D.showArea(3909, {})
        equal(map, 73)
        D.showArea(3909)
        equal(map, 99)
    end)

    test("a Felwood pickup flashes the actual giver on a zoomed map, without replacing a waypoint", function()
        local D, env, frames, _, ns = fixture()
        local map, requested, waypoint, center = 1448
        local canvas = {
            GetWidth = function() return 500 end, GetHeight = function() return 330 end,
            GetFrameLevel = function() return 20 end, GetEffectiveScale = function() return 2 end,
        }
        env.WorldMapFrame = {
            GetMapID = function() return map end, GetCanvas = function() return canvas end,
            GetEffectiveScale = function() return 1 end,
        }
        env.C_Map = {
            GetMapChildrenInfo = function() return {} end,
            OpenWorldMap = function(id) requested = id end,
            SetUserWaypoint = function() waypoint = true end,
        }
        env.QuestieLoader = {_modules = {ZoneDB = {
            GetAreaIdByName = function(_, name) if name == "Felwood" then return 361 end end,
            GetUiMapIdByAreaId = function(_, area) if area == 361 then return 1448 end end,
        }}}
        setfenv(assert(loadfile("QuestieAdapter.lua")), env)("QuestieZoneCompletion", ns)
        assert(D.showArea(86577))
        equal(requested, 1448)
        local pin = frames[1]
        assert(pin.shown and pin.parent == canvas)
        equal(pin.art.texture, [[Interface\Minimap\Ping\ping5]])
        equal(pin.art.blendMode, "ADD")
        equal(pin.label.text, "Kelek Skykeeper")
        equal(pin.scale, 0.5)
        assert(math.abs(pin.point[4] - 511.4) < 0.01 and math.abs(pin.point[5] + 539.55) < 0.01)
        pin.scripts.OnUpdate(pin, 5)
        equal(pin.shown, false)
        env.OpenMapAPI = {
            IsStitched = function() return true end,
            WorldFromMap = function(id, x, y) if id == 1448 then return x, y end end,
            ShowWorld = function(x, y) center = {x, y} end,
            ArtTopLevel = function() return 2300 end,
        }
        D.showArea(86577)
        equal(center[1], 51.14 / 100)
        equal(center[2], 81.75 / 100)
        assert(pin.level > 2300 and pin.shown and #frames == 1)
        D.clearPreview()
        assert(not pin.shown and not waypoint)
    end)

    test("empty map data is retryable and a missing Blizzard objective falls back to Questie", function()
        local D, env, _, _, ns = fixture()
        local ready, area, tracked
        env.C_Map = {
            GetMapChildrenInfo = function() if ready then return {{mapID=1448, name="Felwood"}} end end,
            OpenWorldMap = function(map) area = map end,
        }
        env.QuestieLoader = {_modules = {TrackerUtils = {ShowQuestOnMap = function(id) tracked = id; return true end}}}
        setfenv(assert(loadfile("QuestieAdapter.lua")), env)("QuestieZoneCompletion", ns)
        D.showArea(86577)
        equal(area, nil)
        ready = true
        D.showArea(86577)
        equal(area, 1448)
        equal(tracked, nil)
        env.GetQuestUiMapID = function() return 0 end
        assert(D.showArea(86577, {}))
        equal(tracked, 86577)
    end)

    test("Chain locations route to TomTom or a native dungeon entrance waypoint only on click", function()
        local D, env, frames = fixture()
        local current, added, native, tracked, calls
        env.C_Map = {
            GetMapChildrenInfo = function()
                calls = (calls or 0) + 1
                return {{name = "Winterspring", mapID = 1}, {name = "Searing Gorge", mapID = 2}}
            end,
            SetUserWaypoint = function(point) native = point return true end,
        }
        env.WorldMapFrame = { SetMapID = function(_, map) current = map end }
        env.TomTom = { AddWaypoint = function(_, ...) added = {...} return added end }
        env.UiMapPoint = { CreateFromCoordinates = function(...) return {...} end }
        env.C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) tracked = v end }
        D.expand({}, 0, 300, 3909, "done", {})
        equal(calls, nil)
        local link = frames[1].buttons[1]
        link.scripts.OnClick(link)
        equal(current, 1)
        equal(added[2], 31.27 / 100)
        equal(added[3], 45.16 / 100)
        equal(added[4].title, "Donova Snowden")
        equal(native, nil)
        env.TomTom = false
        D.expand({}, 0, 300, 3982, "done", {})
        link.scripts.OnClick(link)
        equal(current, 2)
        equal(native[1], 2)
        equal(native[2], 34.8 / 100)
        equal(native[3], 85.3 / 100)
        equal(tracked, true)
        equal(calls, 1)
    end)

    test("Chain links reject mismatched log IDs and load uncached item links on demand", function()
        local D, env = fixture()
        local inserted, ready, loaded
        env.ChatEdit_InsertLink = function(text) inserted = text return true end
        env.C_QuestLog.GetQuestLink = function() return "|Hquest:4041:52|h" end
        D.linkQuest(3909)
        equal(inserted, "[[52] The Videre Elixir (3909)]")
        D.linkQuest(4041)
        equal(inserted, "|Hquest:4041:52|h")
        env.C_Item = { GetItemInfo = function() if loaded then return "Videre Elixir", "|Hitem:11243|h" end end }
        env.Item = { CreateFromItemID = function()
            return { ContinueOnItemLoad = function(_, callback) ready = callback end }
        end }
        D.linkItem(11243)
        equal(inserted, "|Hquest:4041:52|h")
        loaded = true
        ready()
        equal(inserted, "|Hitem:11243|h")
    end)

    test("Chain gear previews yield to equipment comparison and clear modifier listeners", function()
        local D, env, frames = fixture()
        local owner, compare = {}
        env.GameTooltip_ShowCompareItem = function(tip) compare = tip.id end
        D.showItem(owner, 6076, 6)
        local events = frames[1]
        equal(events.event, "MODIFIER_STATE_CHANGED")
        equal(frames[2].shown, true)
        env.shift = true
        events.scripts.OnEvent(events, events.event, "LSHIFT")
        equal(frames[2].shown, false)
        equal(compare, 6076)
        D.leave()
        equal(events.event, nil)
        equal(env.GameTooltip.shown, false)
    end)
end
