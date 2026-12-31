return function(test, equal)
    local modules = {}
    for _, name in ipairs({"Config", "ChainData", "ChainModel", "ChainBrowse", "ChainDetails", "ChainPage"}) do
        modules[#modules + 1] = assert(loadfile(name .. ".lua"))
    end

    local function fixture(spoken, navigation)
        local s = {selected = 3909, complete = {[3844] = true, [3845] = true, [3908] = true}, timers = {}}
        local env = setmetatable({}, {__index = _G})
        local function noop() end
        local widget = {SetAllPoints = noop, SetTextColor = noop, SetShadowColor = noop, SetJustifyH = noop,
            SetWordWrap = noop, SetFrameLevel = noop, SetNormalTexture = noop, SetTexCoord = noop,
            SetScrollChild = noop, EnableMouseWheel = noop, SetOrientation = noop, SetThumbTexture = noop,
            SetVertexColor = noop, SetColorTexture = noop, SetFontObject = noop, SetTextInsets = noop,
            SetAutoFocus = noop, SetMaxLetters = noop, ClearFocus = noop, SetHighlightTexture = noop,
            SetDesaturated = noop, SetMinMaxValues = noop, SetValue = noop, ClearAllPoints = noop, SetFont = noop,
            EnableMouse = noop, SetAlpha = noop, SetSpacing = noop}
        local function frame(parent)
            return setmetatable({parent = parent, shown = true, width = 348, height = 419,
                text = "", scripts = {}, offset = 0}, {__index = widget})
        end
        function widget:GetParent() return self.parent end
        function widget:SetPoint(...) self.point = {...} end
        function widget:GetFrameLevel() return 2 end
        function widget:SetSize(w, h) self.width, self.height = w, h end
        function widget:SetWidth(w) self.width = w end
        function widget:SetHeight(h) self.height = h end
        function widget:GetWidth() return self.width end
        function widget:GetHeight() return self.height end
        function widget:GetStringWidth() return #self.text * 6 end
        function widget:GetStringHeight() return math.ceil(#self.text * 6 / self.width) * 14 end
        function widget:GetVerticalScroll() return self.offset end
        function widget:SetVerticalScroll(value) self.offset = value end
        function widget:GetText() return self.text end
        function widget:SetText(text) self.text = text end
        function widget:SetTexture(path) self.texture = path end
        function widget:CreateTexture() return frame(self) end
        widget.CreateFontString, widget.GetThumbTexture = widget.CreateTexture, widget.CreateTexture
        function widget:SetShown(on) self.shown = on end
        function widget:SetEnabled(on) self.enabled = on end
        function widget:IsShown() return self.shown end
        function widget:Hide() self.shown = false end
        function widget:Show() self.shown = true end
        function widget:SetScript(event, func) self.scripts[event] = func end
        widget.HookScript = widget.SetScript
        function widget:GetScript(name) return self.scripts[name] end
        function widget:SetAttribute(key, value) self[key] = value end
        function widget:RegisterForClicks(click) self.registered = click end
        function widget:click()
            for _, script in ipairs({"OnMouseDown", "PreClick", "OnClick", "PostClick"}) do
                if self.scripts[script] then self.scripts[script](self, "LeftButton") end
            end
        end
        env._G = env
        env.CreateFrame = function(_, _, parent, template)
            local f = frame(parent)
            f.template = template
            if template == "SearchBoxTemplate" then f.Instructions = frame(f) end
            if navigation and template == "InsecureActionButtonTemplate" then
                f:SetScript("OnClick", function(b)
                    equal(b.registered, "LeftButtonUp")
                    equal(b.useOnKeyDown, false)
                    if b.type1 == "click" and b.clickbutton1 then
                        local id = b.clickbutton1.questID
                        s.native, s.selected = id, id
                        s.log:Select(id)
                    end
                end)
            end
            return f
        end
        env.GetTime = function() return 42 end
        env.GameTooltip = {
            SetOwner = function(_, owner) s.owner = owner end,
            IsOwned = function(_, owner) return s.owner == owner end,
            SetText = function(_, text) s.tip = text end,
            AddLine = function(_, text) s.hint = text end,
            Show = noop,
            Hide = function() s.owner = nil end,
        }
        env.C_Timer = {After = function(_, fn) s.timers[#s.timers + 1] = fn end}
        env.QuestTitleFont = {GetFont = function() return "Quest.ttf" end}
        env.GetRealZoneText = function() return "Feralas" end
        env.UnitLevel = function() return 52 end
        env.UnitClass = function() return "Rogue", "ROGUE", 4 end
        env.UnitRace = function() return "Human", "Human", 1 end
        env.UnitFactionGroup = function() return "Alliance" end
        env.IsShiftKeyDown = function() return false end
        env.C_QuestLog = {
            GetNumQuestLogEntries = function() return 1 end,
            GetInfo = function() return {title = "The Videre Elixir", questID = 3909} end,
            IsComplete = function() return s.ready end,
            IsQuestFlaggedCompleted = function(id) return s.complete[id] end,
        }
        if spoken then
            env.SpokenPlaces = {Art = {
                Atlas = function(t, atlas) t.texture = atlas; s[atlas] = true; return true end,
                NineSlice = function(_, atlas) s[atlas] = true end,
                Info = function() return {width = 657, rightTexCoord = 0.64, bottomTexCoord = 0.68} end,
            }}
            env.Spoken = {CreateRoundButton = function(_, parent, kind, _, icon)
                local b = frame(parent)
                b.kind, b.glyph = kind, b:CreateTexture()
                b.glyph:SetTexture(icon)
                return b
            end}
            env.SpokenTextView = {AddScrollBar = function()
                return {UpdateScrollBar = noop, SetThumbColor = function(_, r) s.thumb = r end}
            end}
        end
        local ns = {Adapter = {QuestParty = noop}, ChainLog = {Selection = function() return s.selected end}}
        for _, module in ipairs(modules) do setfenv(module, env)("QuestieZoneCompletion", ns) end
        ns.settings = ns.Config.Initialize()
        ns.ChainModel.init()
        if navigation then
            s.env = env
            env.QuestMapFrame = frame()
            env.IsShiftKeyDown = function() return s.shift end
            env.InCombatLockdown = function() return s.combat end
            env.ChatEdit_InsertLink = function(value) s.link = value end
            env.C_QuestLog.GetSelectedQuest = function() return s.selected end
            env.C_QuestLog.SetSelectedQuest = function(id) s.selection = id end
            env.C_QuestLog.GetLogIndexForQuestID = function(id) if id == 3909 and not s.removed then return 1 end end
            env.QuestLogQuests_GetQuestButton = function(id)
                s.titleRequests = (s.titleRequests or 0) + 1
                return {questID = id}
            end
            env.GetQuestUiMapID = function(id) if id == 3909 then return 1444 end end
            env.C_Map = {
                GetMapChildrenInfo = function()
                    return {{mapID = 123, name = "Winterspring"}, {mapID = 1448, name = "Felwood"}}
                end,
                OpenWorldMap = function(id) s.area = id end,
            }
            setfenv(assert(loadfile("ChainLog.lua")), env)("QuestieZoneCompletion", ns)
            s.log = ns.ChainLog
        end
        local page = ns.ChainPage.Create(frame(frame()))
        page:Show(348)
        function s:find(key, value)
            for _, row in ipairs(page.rows) do
                if row.shown and row.line[key] == value then return row end
            end
            error("Missing visible row " .. key .. " " .. tostring(value))
        end
        function s:query(text)
            page.search:SetText(text)
            page.search.scripts.OnTextChanged(page.search, true)
            while #self.timers > 0 do table.remove(self.timers, 1)() end
        end
        return s, page
    end

    test("a chain step delegates just one click to its live title and keeps the inline details", function()
        local s, page = fixture(true, true)
        local row = s:find("id", 3909)
        row:click()
        equal(s.native, 3909)
        equal(s.selection, 3909)
        equal(s.area, 1444)
        equal(row.clickbutton1, nil)
        equal(page.view.expanded, 3909)
        page:Update(3909)
        equal(page.view.expanded, 3909)
        s.native = nil
        s:find("id", 3912):click()
        equal(s.native, nil)
        equal(s.titleRequests, 1)
        equal(page.view.expanded, 3912)
        equal(s.log:Selection(), 3909)
    end)

    test("a direct quest has Back to My quests, and a heading click resolves the rebuilt title after map navigation", function()
        local s, page = fixture(false, true)
        local old, current = {questID = 3909}, {questID = 3909}
        local active = old
        s.env.QuestLogQuests_GetQuestButton = function() return active end
        s.env.C_Map.OpenWorldMap = function(map)
            s.selectionAtMove, s.area = s.selection, map
            old.questID, active = 3912, current
        end
        page.titleHit:click()
        equal(s.selectionAtMove, 3909)
        equal(s.area, 1444)
        equal(s.native, 3909)
        equal(page.view.expanded, 3909)
        assert(page.back.enabled)
        page.back:click()
        equal(page.title.text, "My quests")
        equal(page.titleHit.id, nil)
        assert(page.back.shown and not page.back.enabled)
        s:find("id", 3909):click()
        equal(page.view.id, 3909)
        page.back:click()
        equal(page.title.text, "My quests")
    end)

    test("A Sampling of Putrescence navigates to Felwood before acceptance and opens the log after acceptance", function()
        local s, p = fixture(true, true)
        local id = 86577
        s.selected = id
        p:Update(id)
        equal(p.title.text, "A Sampling of Putrescence")
        local row = s:find("id", id)
        equal(row.state, "available")
        row:click()
        equal(s.area, 1448)
        equal(s.native, nil)
        equal(s.selection, nil)
        equal(p.view.expanded, id)
        assert(p.back.shown and p.back.enabled)
        -- The by-ID check already sees acceptance while the list still has its old contents.
        s.env.C_QuestLog.IsOnQuest = function(q) return q == id end
        s.env.GetQuestUiMapID = function(q) if q == id then return 1448 end end
        p:Update()
        equal(s:find("id", id).state, "inlog")
        s.area = nil
        p.titleHit:click()
        equal(s.area, 1448)
        equal(s.native, id)
        equal(s.selection, id)
        equal(p.view.expanded, id)
        p.back:click()
        equal(p.title.text, "My quests")
    end)

    test("the native quest detail strip holds plain Back opposite Spoken's round buttons", function()
        local s, p = fixture(true)
        assert(s["questlog-reward-top-frame"])
        equal(p.toolbar.parent, p.frame)
        equal(p.toolbar.height, 52)
        equal(p.back.parent, p.toolbar)
        equal(p.back.template, "UIPanelButtonTemplate")
        equal(p.back.text, "Back")
        equal(p.back.width, 90)
        equal(p.back.height, 22)
        equal(p.back.point[1], "LEFT")
        equal(p.back.point[4], 11)
        equal(p.back.point[5], 4)
        assert(p.back.shown and p.back.enabled)
        equal(p.browse.parent, p.toolbar)
        equal(p.tips.parent, p.toolbar)
        equal(p.browse.kind, "icon")
        equal(p.tips.kind, "icon")
        equal(p.tips.point[1], "RIGHT")
        equal(p.tips.point[4], -11)
        equal(p.tips.point[5], p.back.point[5])
        equal(p.browse.point[2], p.tips)
        equal(p.browse.point[3], "LEFT")
        equal(p.browse.point[4], -4)
        equal(p.title.point[2], p.toolbar)
        equal(p.title.point[3], "BOTTOMRIGHT")
        equal(p.scroll.point[2], p.toolbar)
        local listY = p.scroll.point[5]
        equal(p.browse.glyph.texture, "common-search-magnifyingglass")
        p.browse:click()
        equal(p.controls.point[5], listY)
        equal(p.scroll.point[2], p.controls)
        equal(p.scroll.point[3], "BOTTOMLEFT")
        assert(p.scroll.point[5] < 0)
        assert(p.back.shown and p.browse.glyph.texture:find("Book"))
        p.zones:click()
        assert(p.browse.glyph.texture:find("ReadyCheck"))
        p.back:click()
        assert(p.controls.shown and p.browse.glyph.texture:find("Book"))
        p.back:click()
        equal(p.browse.glyph.texture, "common-search-magnifyingglass")
        equal(p.scroll.point[5], listY)
        assert(p.back.shown and p.back.enabled)
        p.back:click()
        equal(p.title.text, "My quests")
        assert(p.back.shown and not p.back.enabled)
    end)

    test("Tips click replaces hover with a scrollable guide and restores the expanded step", function()
        local s, p = fixture()
        assert(p.browse.glyph.texture:find("Spyglass"))
        s:find("id", 3909):click()
        local before = p.scroll.offset
        p.scroll:SetHeight(130)
        p.tips.scripts.OnEnter(p.tips)
        equal(s.tip, "Quest chain tips")
        equal(s.owner, p.tips)
        p.tips:click()
        equal(s.owner, nil)
        equal(p.title.text, "Quest Chain tips")
        assert(p.guide.shown and p.guide.text:find("Shift%-click") and p.back.shown)
        assert(not p.controls.shown and p.browse.shown)
        for _, row in ipairs(p.rows) do equal(row.shown, false) end
        p:Scroll(80)
        p:Update()
        equal(p.scroll.offset, 80)
        p.browse:click()
        assert(p.controls.shown and not p.guide.shown)
        p.back:click()
        equal(p.scroll.offset, 80)
        equal(p.guide.shown, true)
        p.tips:click()
        equal(p.scroll.offset, before)
        equal(p.view.expanded, 3909)
        assert(not p.guide.shown and p.browse.shown and p.back.enabled)
        local guide = p.guide
        p.tips:click()
        equal(p.guide, guide)
        p.back:click()
        equal(p.view.expanded, 3909)
        equal(#p.history, 0)
    end)

    test("Tips preserves queries, filter selections and the open picker even across a reopen", function()
        local s, p = fixture(true)
        p.browse:click()
        s:query("videre")
        p.filters[3]:click()
        p.gear:click()
        s:find("rarity", 2):click()
        p.tips:click()
        p:Hide()
        p:Show(420)
        equal(p.view.tips, true)
        p.back:click()
        equal(p.view.picker, "gear")
        equal(p.view.options.gear[2], true)
        p.browse:click()
        equal(p.search.text, "videre")
        equal(p.view.options.chains, true)
        p.tips:click()
        p:Update(3912)
        equal(p.view.id, 3912)
        assert(not p.guide.shown and p.back.enabled)
    end)

    test("a pending search cannot reset a scrolled list after a quick visit to Tips", function()
        local s, p = fixture()
        p.browse:click()
        p:Scroll(80)
        equal(p.scroll.offset, 80)
        p.search:SetText("a")
        p.search.scripts.OnTextChanged(p.search, true)
        p.tips:click()
        p.back:click()
        equal(p.view.options.query, "a")
        table.remove(s.timers, 1)()
        equal(p.scroll.offset, 80)
    end)

    test("a log quest opened from a search preserves the query and Back history", function()
        local s, page = fixture(false, true)
        s.selected = 3912
        page:Update(3912)
        page.browse:click()
        s:query("videre")
        s:find("id", 3909):click()
        equal(s.native, 3909)
        page:Update(3909)
        equal(page.view.expanded, 3909)
        page.back:click()
        equal(page.view.options.query, "videre")
    end)

    test("a reward icon forwards the same quest click as the row and keeps Shift-click for the item", function()
        local s, page = fixture(false, true)
        s.selected = 9
        s.env.C_QuestLog.GetInfo = function() return {title = "The Killing Fields", questID = 9} end
        s.env.C_QuestLog.GetLogIndexForQuestID = function(q) if q == 9 then return 1 end end
        s.env.GetQuestUiMapID = function() return 1436 end
        page:Update(9)
        local item = s:find("id", 9).loot
        assert(item.shown)
        item:click()
        equal(s.native, 9)
        equal(s.area, 1436)
        s.native, s.area, s.shift = nil, nil, true
        s.env.C_Item = {GetItemInfo = function() return "Reward", "reward-link" end}
        s:find("id", 9).loot:click()
        equal(s.native, nil)
        equal(s.area, nil)
        equal(s.link, "reward-link")
    end)

    test("shift, combat, removed quests and recycled rows cannot open the wrong log entry", function()
        local s, page = fixture(false, true)
        local row = s:find("id", 3909)
        s.shift = true
        row:click()
        assert(s.link and s.link:find("Videre"))
        equal(page.view.expanded, nil)
        s.shift, s.combat = false, true
        row:click()
        equal(page.view.expanded, 3909)
        s.combat, s.removed = false, true
        row = s:find("id", 3909)
        row:click()
        equal(s.area, 123)
        s.removed = false
        row = s:find("id", 3909)
        row.pressed = 3912
        row.scripts.PreClick(row, "LeftButton")
        row.scripts.PostClick(row, "LeftButton")
        equal(s.titleRequests, nil)
        equal(s.native, nil)
    end)

    test("Spoken parchment shows the selected fourth step, accurate totals, helper link and return", function()
        local s, page = fixture(true)
        assert(s.QuestDetailsBackgrounds and s["questlog-frame"] and s["questlog-frame-filigree"] and s["spellbook-divider"])
        equal(s.thumb, 0.25)
        equal(page.title.text, "The Videre Elixir")
        equal(page.sub.text, "3 of 13 complete  •  10 left")
        assert(page.lines[1].name:find("45450 XP") and page.lines[1].name:find("75s"))
        local current = s:find("id", 3909)
        equal(current.name.text, "4.  The Videre Elixir")
        equal(current.active.shown, true)
        equal(current.note.text, "In your quest log")
        s.ready = true
        page:Update()
        equal(current.note.text, "Ready to turn in")
        page:Scroll(5000)
        local helper = s:find("id", 4041)
        assert(helper.note.text:find("Helper quest"))
        helper:click()
        equal(page.view.expanded, 4041)
        page.back:click()
        equal(page.view.id, 3909)
        assert(page.scroll.offset > 0)
    end)

    test("row expansion reflows the scroll list and changing selected quests clears a stale card", function()
        local s, page = fixture()
        local height = page.child.height
        s:find("id", 3909):click()
        assert(page.child.height > height)
        equal(page.view.expanded, 3909)
        s:find("id", 3909):click()
        equal(page.child.height, height)
        s:find("id", 3912):click()
        s.selected = 999999
        page:Update()
        equal(page.view.expanded, nil)
        equal(page.title.text, "Unknown quest")
        page:Hide()
        s.selected = nil
        page:Show(348)
        equal(page.title.text, "My quests")
        s:find("id", 3909):click()
        equal(page.view.id, 3909)
    end)

    test("expanded steps keep status in the row as a quest progresses to completion", function()
        local s, p = fixture()
        s:find("id", 3909):click()
        equal(s:find("id", 3909).note.text, "In your quest log")
        s.ready = true
        p:Update()
        equal(s:find("id", 3909).note.text, "Ready to turn in")
        s.complete[3909] = true
        p:Update()
        equal(s:find("id", 3909).note.text, "Completed")
    end)

    test("Tanaris rows drop duplicate zones and align rewards while mixed results keep their locations", function()
        local s, p = fixture(true, true)
        s.env.GetRealZoneText = function() return "Tanaris" end
        p.browse:click()
        equal(p.sub.text, "Tanaris  •  38 results")
        local compact = p.resultHeight
        local chain, reward = s:find("id", 1690), s:find("id", 3520)
        assert(not chain.item and reward.item)
        equal(chain.right.point[2], reward.right.point[2])
        equal(chain.note.text, "0/2")
        equal(chain.note.point[1], "RIGHT")
        equal(chain.name.point[3], 0)
        assert(not chain.stripe.shown and reward.stripe.shown)
        for _, row in ipairs(p.rows) do
            if row.shown then
                assert(not row.note.text:find("Tanaris"))
                equal(row.height, compact)
            end
        end
        p:Scroll(999999)
        s:find("id", p.results[#p.results].id)
        s:query("Wastewander Justice")
        assert(p.resultHeight > compact and p.scroll.offset == 0)
        local mixed = s:find("id", 1690)
        assert(mixed.note.text:find("Tanaris") and mixed.note.text:find("0/2 complete"))
        equal(mixed.note.point[1], "LEFT")
        s:query("")
        equal(p.resultHeight, compact)
        p:Pin(nil, "The Deadmines")
        assert(p.resultHeight > compact)
        equal(s:find("id", 168).note.text, "Stormwind City")
        p:Back()
        equal(p.resultHeight, compact)
        p:Back()
        for _, row in ipairs(p.rows) do assert(not row.shown or not row.stripe.shown) end
    end)

    test("Browse keeps all three checkboxes visible and labels fixed across toggles and widths", function()
        local s, p = fixture(true)
        p.browse:click()
        assert(s["questlog-icon-ticksquare"] and s["questlog-icon-checkmark-yellow"])
        equal(#p.filters, 3)
        equal(p.zones.template, "UIPanelButtonTemplate")
        equal(p.gear.template, "UIPanelButtonTemplate")
        equal(p.zones.text, "Zones")
        equal(p.gear.text, "Gear")
        equal(p.search.template, "SearchBoxTemplate")
        equal(p.search.Instructions.text, "Search quests or zones")
        equal(p.search.point[1], "TOPRIGHT")
        equal(p.search:GetParent(), p.controls)
        equal(p.zones:GetParent(), p.toolbar)
        equal(p.gear:GetParent(), p.toolbar)
        equal(p.zones.point[2], p.gear)
        equal(p.gear.point[2], p.browse)
        for i, key in ipairs({"near", "unfinished", "chains"}) do
            local b = p.filters[i]
            local label, box = b.text.text, b.box
            assert(box.shown and not box.tick.shown)
            b:click()
            assert(p.view.options[key] and box.tick.shown)
            equal(b.text.text, label)
            b:click()
            assert(not p.view.options[key] and box.shown and not box.tick.shown)
            equal(b.box, box)
        end
        for _, width in ipairs({328, 348, 508}) do
            p:Show(width)
            local used = 8
            for _, b in ipairs(p.filters) do
                assert(b.text:GetStringWidth() + 24 <= b.width)
                used = used + b.width
            end
            assert(used <= width - 44)
        end
        p.filters[2]:click()
        p.browse:click()
        p.browse:click()
        assert(p.filters[2].box.tick.shown and p.view.options.unfinished)
    end)

    test("Zones and Gear show empty and selected boxes without leaving marks on recycled quest rows", function()
        local s, p = fixture()
        p.browse:click()
        assert(p.gear.shown and p.zones.shown)
        s:query("videre")
        equal(p.view.options.query, "videre")
        -- Blizzard clears the template by calling SetText, not by typing.
        p.search:SetText("")
        p.search.scripts.OnTextChanged(p.search, false)
        table.remove(s.timers, 1)()
        equal(p.view.options.query, "")
        p.zones:click()
        assert(not p.gear.shown and not p.zones.shown)
        equal(p.view.picker, "zones")
        local area = p.results[1].name
        local zone = s:find("zone", area)
        assert(zone.box.shown and not zone.box.tick.shown)
        zone:click()
        assert(s:find("zone", area).box.tick.shown)
        p.back:click()
        p.gear:click()
        equal(p.view.picker, "gear")
        local rare = s:find("rarity", 3)
        assert(rare.box.shown and not rare.box.tick.shown)
        rare:click()
        equal(s:find("rarity", 3).box.tick.shown, true)
        p.browse:click()
        assert(p.gear.text:find("ReadyCheck"))
        p.back:click()
        assert(not p.gear.shown and not p.zones.shown)
        for _, row in ipairs(p.rows) do
            assert(not row.shown or not row.box or not row.box.shown)
        end
    end)

    test("global search and rarity filters preserve the browse history without allocating thousands of frames", function()
        local s, page = fixture()
        page.browse:click()
        equal(page.view.options.zones.Feralas, true)
        page.zones:click()
        s:find("action", "all"):click()
        page.browse:click()
        assert(#page.results > 1000)
        page:Scroll(999999)
        assert(#page.rows < 25)
        local last = page.results[#page.results]
        s:find("id", last.id)
        s:query("videre")
        page.filters[3]:click()
        equal(#page.results, 1)
        s:find("id", 3909):click()
        equal(page.view.id, 3909)
        page.back:click()
        equal(page.search.text, "videre")
        equal(page.view.options.chains, true)
        page.gear:click()
        s:find("rarity", 2):click()
        s:find("rarity", 3):click()
        page.browse:click()
        assert(page.view.options.gear[2] and page.view.options.gear[3])
        s:query("nothing like this [")
        equal(#page.results, 0)
        s:find("action", "reset"):click()
        assert(#page.results > 1000)
        page.browse:click()
        equal(page.view.id, 3909)
    end)

    test("map pins open quest details and dungeon lists without losing the previous log entry", function()
        local _, page = fixture()
        page:Pin(3912)
        equal(page.view.expanded, 3912)
        page:Pin(nil, "The Deadmines")
        assert(page.view.options.zones["The Deadmines"])
        assert(#page.results > 0)
        page.back:click()
        equal(page.view.expanded, 3912)
        page.back:click()
        equal(page.view.id, 3909)
    end)

    test("focus follows explicit picks while preserving search, pin expansion and hidden state on refresh", function()
        local s, page = fixture()
        page.browse:click()
        s:query("videre")
        s.selected = 4041 -- incidental selection from a log refresh
        page:Update()
        page:Hide()
        page:Show(348)
        equal(page.view.options.query, "videre")
        s.selected = 3912
        page:Update(3912)
        equal(page.view.id, 3912)
        page:Pin(3909)
        s.selected = 3909
        page:Update(3909)
        page:Update()
        equal(page.view.expanded, 3909)
        s.selected = 3912
        page:Update(3912)
        equal(page.view.id, 3912)
        equal(page.view.expanded, nil)
        equal(#page.history, 0)
        page:Hide()
        s.selected = 3909
        page:Show(348)
        equal(page.view.id, 3909)
    end)
end
