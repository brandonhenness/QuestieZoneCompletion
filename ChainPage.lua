local _, ns = ...
local M, B, D = ns.ChainModel, ns.ChainBrowse, ns.ChainDetails
local K, DB = M.K, M.DB
local Page = {}
Page.__index = Page
ns.ChainPage = Page
local COMPACT_HEIGHT, DETAIL_HEIGHT = 30, 39

local INK, LINK, GREEN = {0.25, 0.16, 0.08}, {0.5, 0.12, 0.04}, {0.14, 0.32, 0.08}
local icons = {
    done = [[Interface\RaidFrame\ReadyCheck-Ready]],
    turnin = [[Interface\GossipFrame\ActiveQuestIcon]],
    inlog = [[Interface\GossipFrame\IncompleteQuestIcon]],
    available = [[Interface\GossipFrame\AvailableQuestIcon]],
    locked = [[Interface\GossipFrame\AvailableQuestIcon]],
    lowlevel = [[Interface\RaidFrame\ReadyCheck-Waiting]],
    closed = [[Interface\RaidFrame\ReadyCheck-NotReady]],
}
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t "
local BROWSE = {key = "browse", title = "Browse quests", hint = "Search by quest or zone and filter rewards.",
    icon = [[Interface\Icons\INV_Misc_Spyglass_03]], atlas = "common-search-magnifyingglass"}
local LOG = {key = "log", title = "My log", hint = "Return to your selected quest.", icon = [[Interface\Icons\INV_Misc_Book_11]]}
local DONE = {key = "done", title = "Done", hint = "Show quests matching these filters.", icon = icons.done}
local TIPS = {key = "tips", title = "Quest chain tips", hint = "Open the guide.", icon = [[Interface\Icons\INV_Misc_QuestionMark]]}

local function font(parent, face, color)
    local fs = parent:CreateFontString(nil, "ARTWORK", face or "GameFontNormal")
    fs:SetTextColor(unpack(color or INK))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    if face ~= "QuestTitleFont" then fs:SetShadowColor(0, 0, 0, 0) end
    return fs
end

local function tip(button, heading, body)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText(heading)
    if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function leave(button)
    D.leave()
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

local function paint(texture, name, size)
    local art = SpokenPlaces and SpokenPlaces.Art
    if art and art.Atlas and art.Atlas(texture, name, size) then return true end
    if texture.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) then
        texture:SetAtlas(name, size)
        return true
    end
end

-- Use the quest log's tracking box without its own mouse hit insets. The
-- whole filter label or picker row owns the click, including the box.
local function showCheck(button, style, checked)
    local box = button.box
    if not box then
        box = CreateFrame("Frame", nil, button)
        button.box = box
        box:SetSize(14, 14)
        box:SetPoint("LEFT", 4, 0)
        local square = box:CreateTexture(nil, "BACKGROUND")
        local tick = box:CreateTexture(nil, "ARTWORK")
        box.tick = tick
        if style then
            style:Checkbox(box, square, tick)
        else
            if not paint(square, "questlog-icon-ticksquare", true) then
                square:SetTexture([[Interface\Buttons\UI-CheckBox-Up]])
                square:SetSize(21, 21)
            end
            square:SetPoint("CENTER")
            if paint(tick, "questlog-icon-checkmark-yellow", true) then
                tick:SetPoint("CENTER", 1, 1)
            else
                tick:SetTexture([[Interface\Buttons\UI-CheckBox-Check]])
                tick:SetSize(21, 21)
                tick:SetPoint("CENTER")
            end
        end
    end
    box.tick:SetShown(not not checked)
    box:Show()
end

local function setAction(button, action, style)
    if button.action == action then return end
    button.action = action
    local glyph = button.glyph
    local themed = style and style:ActionIcon(action.key)
    if themed then
        glyph:SetTexture(themed)
        return
    end
    if action.atlas and paint(glyph, action.atlas, false) then return end
    glyph:SetTexture(action.icon)
    glyph:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function round(style, parent, action, click)
    local b
    if style then
        b = style:Button(parent, "", 23)
    elseif Spoken and Spoken.CreateRoundButton then
        b = Spoken:CreateRoundButton(parent, "icon", nil, action.icon)
    end
    if not b then
        b = CreateFrame("Button", nil, parent)
        b:SetSize(23, 23)
        b:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]], "ADD")
    end
    if not b.glyph then
        local size = style and 17 or 21
        b.glyph = b:CreateTexture(nil, "ARTWORK")
        b.glyph:SetSize(size, size)
        b.glyph:SetPoint("CENTER")
    end
    setAction(b, action, style)
    b:SetFrameLevel(parent:GetFrameLevel() + 2)
    b:HookScript("OnEnter", function(self) tip(self, self.action.title, self.hint or self.action.hint) end)
    b:HookScript("OnLeave", leave)
    b:HookScript("OnHide", leave)
    b:SetScript("OnClick", function(self) leave(self); click() end)
    return b
end

-- Match QuestMapFrame.DetailsFrame.BackFrame inside the parchment. The
-- native strip includes a shadow below the buttons and spans the page.
local function toolbar(self)
    local bar = CreateFrame("Frame", nil, self.frame)
    self.toolbar = bar
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(52)
    local label = BACK or "Back"
    if self.style then
        self.back = self.style:Button(bar, label, 90)
    else
        local strip = bar:CreateTexture(nil, "BORDER")
        if not paint(strip, "questlog-reward-top-frame", true) then
            strip:SetColorTexture(0.23, 0.13, 0.07, 1)
            strip:SetHeight(43)
        end
        strip:SetPoint("TOPLEFT")
        strip:SetPoint("TOPRIGHT")
        self.back = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
        self.back:SetSize(90, 22)
        self.back:SetText(label)
    end
    self.back:SetPoint("LEFT", bar, "LEFT", 11, 4)
    self.back:SetScript("OnClick", function()
        if not self.style and PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        self:Back()
    end)
    self.tips = round(self.style, bar, TIPS, function()
        if self.view.tips then self:Back() else self:Push({tips = true}) end
    end)
    self.tips:SetPoint("RIGHT", bar, "RIGHT", -11, 4)
    self.browse = round(self.style, bar, BROWSE, function() self:Browse() end)
    self.browse:SetPoint("RIGHT", self.tips, "LEFT", -4, 0)
end

local function parchment(self)
    local parent = self.frame
    local bg = parent:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    if not paint(bg, "QuestDetailsBackgrounds") then bg:SetColorTexture(0.86, 0.68, 0.43, 1) end
    local rim = CreateFrame("Frame", nil, parent)
    rim:SetPoint("TOPLEFT", -2, 3)
    rim:SetPoint("BOTTOMRIGHT", 2, -3)
    rim:SetFrameLevel(parent:GetFrameLevel() + 12)
    local art = SpokenPlaces and SpokenPlaces.Art
    if art and art.NineSlice then
        art.NineSlice(rim, "questlog-frame", "OVERLAY")
    else
        local border = rim:CreateTexture(nil, "OVERLAY")
        border:SetAllPoints()
        paint(border, "questlog-frame")
    end
    local plate = parent:CreateTexture(nil, "BORDER")
    if paint(plate, "spellbook-list-backplate") then
        plate:SetPoint("TOPLEFT", self.toolbar, "BOTTOMLEFT", 0, 9)
        plate:SetSize(260, 80)
        plate:SetAlpha(0.55)
        local source = art and art.Info and art.Info("spellbook-list-backplate")
        if source then
            plate:SetTexCoord(source.rightTexCoord * 40 / 300, source.rightTexCoord, 0, source.bottomTexCoord)
        end
    end
    local crest = rim:CreateTexture(nil, "OVERLAY", nil, 1)
    if paint(crest, "questlog-frame-filigree", true) then crest:SetPoint("TOP", 0, 1) end
    local rule = parent:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT", self.toolbar, "BOTTOMLEFT", 16, -45)
    rule:SetPoint("TOPRIGHT", self.toolbar, "BOTTOMRIGHT", -24, -45)
    if paint(rule, "spellbook-divider") then
        rule:SetHeight(11)
        local info = art and art.Info and art.Info("spellbook-divider")
        if info and info.width and info.rightTexCoord and info.bottomTexCoord then
            local function fit(_, w)
                rule:SetTexCoord(0, info.rightTexCoord * math.max(0, w - 40) / info.width, 0, info.bottomTexCoord)
            end
            parent:HookScript("OnSizeChanged", fit)
            fit(parent, parent:GetWidth())
        end
    else
        rule:SetColorTexture(0.36, 0.16, 0.07, 0.5)
        rule:SetHeight(1)
    end
end

local function scrollArea(self)
    local scroll = CreateFrame("ScrollFrame", nil, self.frame)
    local child = CreateFrame("Frame", nil, scroll)
    scroll:SetPoint("BOTTOMRIGHT", -22, 21)
    child:SetSize(280, 1)
    scroll:SetScrollChild(child)
    self.scroll, self.child = scroll, child
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        self:Scroll(scroll:GetVerticalScroll() - delta * 62)
    end)
    scroll:SetScript("OnVerticalScroll", function(_, offset)
        if self.slider then self.slider:SetValue(offset) end
        self:DrawRows()
    end)
    scroll:HookScript("OnSizeChanged", function() self:DrawRows() end)
    if not self.style and SpokenTextView and SpokenTextView.AddScrollBar then
        self.bar = SpokenTextView.AddScrollBar(scroll, child, self.frame)
        if self.bar.SetThumbColor then self.bar:SetThumbColor(unpack(INK)) end
    else
        local slider = CreateFrame("Slider", nil, self.frame)
        slider:SetPoint("TOPRIGHT", scroll, "TOPRIGHT")
        slider:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT")
        slider:SetWidth(8)
        slider:SetOrientation("VERTICAL")
        slider:SetThumbTexture([[Interface\Buttons\WHITE8X8]])
        slider:GetThumbTexture():SetSize(7, 26)
        slider:GetThumbTexture():SetVertexColor(0.35, 0.17, 0.05, 0.8)
        local track = slider:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints()
        if self.style then track:SetColorTexture(1, 1, 1, 0.08)
        else track:SetColorTexture(0.25, 0.12, 0.03, 0.18) end
        slider:SetScript("OnValueChanged", function(_, value)
            if math.abs(scroll:GetVerticalScroll() - value) > 0.1 then scroll:SetVerticalScroll(value) end
        end)
        self.slider = slider
    end
end

function Page:Scroll(value)
    local limit = math.max(0, self.child:GetHeight() - self.scroll:GetHeight())
    if self.slider then
        self.slider:SetMinMaxValues(0, limit)
        self.slider:SetShown(limit > 1)
    end
    self.scroll:SetVerticalScroll(math.max(0, math.min(value, limit)))
    self:DrawRows()
end

local function bindRow(self, row, itemOwner)
    -- Keep the template's OnClick. Its out-of-combat action can invoke the
    -- real log button without protecting the scrolling list or its parents.
    local forward = row.GetScript and row:GetScript("OnClick") and row.SetAttribute
    if forward then
        row:RegisterForClicks("LeftButtonUp")
        row:SetAttribute("useOnKeyDown", false)
        row:SetAttribute("type1", "click")
    end
    local source = itemOwner or row
    row:SetScript("OnMouseDown", function(b) b.pressed = source.id or false end)
    local function before(b, mouse)
        local pressed = b.pressed
        b.pressed, b.clicked, b.opened = nil, nil, nil
        if forward then b:SetAttribute("clickbutton1", nil) end
        local id = source.id
        if mouse ~= "LeftButton" or (pressed ~= nil and pressed ~= (id or false)) then return end
        if IsShiftKeyDown() and (itemOwner or id) then
            if itemOwner then D.linkItem(source.item) else D.linkQuest(id) end
            return
        end
        b.clicked = source.line
        if id and ns.ChainLog.OpenQuest then
            b.opened = ns.ChainLog:OpenQuest(forward and b, id, self.log[id])
        end
    end
    local function after(b)
        if forward then b:SetAttribute("clickbutton1", nil) end
        local line, opened = b.clicked, b.opened
        b.clicked, b.opened = nil, nil
        if not line or not self.visible then return end
        if opened then
            ns.ChainLog:Opened(line.id)
            self.selected, self.pinTime = line.id, nil
            if not line.jump then self.view.id = line.id end
        end
        self:Click(b, line)
    end
    if forward then
        row:SetScript("PreClick", before)
        row:SetScript("PostClick", after)
    else
        row:SetScript("OnClick", function(b, mouse)
            before(b, mouse or "LeftButton")
            after(b)
        end)
    end
end

local function newRow(self)
    local row = CreateFrame("Button", nil, self.child, "InsecureActionButtonTemplate")
    local wash = row:CreateTexture(nil, "HIGHLIGHT")
    wash:SetColorTexture(0.48, 0.23, 0.05, 0.13)
    wash:SetAllPoints()
    row.active = row:CreateTexture(nil, "BACKGROUND")
    row.active:SetColorTexture(0.50, 0.19, 0.03, 0.16)
    row.active:SetAllPoints()
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    if self.style then row.stripe:SetColorTexture(1, 1, 1, 0.035)
    else row.stripe:SetColorTexture(0.36, 0.16, 0.07, 0.065) end
    row.stripe:SetAllPoints()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(17, 17)
    row.icon:SetPoint("LEFT", 1, 0)
    if self.style then
        row.wash = wash
        self.style:Row(row)
    else
        row.name = font(row)
        row.note = font(row, "GameFontNormalSmall")
        row.right = font(row, "GameFontNormalSmall")
        row.right:SetJustifyH("RIGHT")
    end
    local loot = CreateFrame("Button", nil, row, "InsecureActionButtonTemplate")
    row.loot = loot
    loot:SetPoint("RIGHT", -2, 0)
    loot:SetSize(19, 19)
    loot:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]], "ADD")
    loot:SetScript("OnEnter", function(b) D.showItem(b, row.item, row.id) end)
    loot:SetScript("OnLeave", leave)
    loot:SetScript("OnHide", leave)
    bindRow(self, loot, row)
    bindRow(self, row)
    row:SetScript("OnEnter", function(b)
        if b.id then
            local hint = b.jump and "Click to open this chain. Shift-click to link in chat." or nil
            D.hover(b, b.id, b.state, self.log, hint, ns.Adapter:QuestParty(b.id))
        elseif b.hint then
            tip(b, b.name:GetText(), b.hint)
        end
    end)
    row:SetScript("OnLeave", leave)
    row:SetScript("OnHide", leave)
    return row
end

local function zoneLine(self, zone)
    local span = zone.low and ("Level %d–%d"):format(zone.low, zone.high) or "Unknown level"
    if zone.mobLow then span = span .. ("  •  Mobs %d–%d"):format(zone.mobLow, zone.mobHigh) end
    local zones = self.view.options.zones
    return {zone = zone.name, name = zone.name, note = span,
        selected = zones and zones[zone.name], right = zone.count .. " ready",
        hint = "Select one or more zones. Ready counts known pickups that still award experience."}
end

local function resultLine(self, result, index)
    local info, id = result.info, result.id
    local progress = info.steps > 1 and (info.done .. "/" .. info.steps) or nil
    local note
    if not self.compact then
        note = result.zone
        if progress then
            note = (note and note ~= "" and note .. "  •  " or "") .. progress .. " complete"
            progress = nil
        end
    end
    local state = M.questState(id, self.log)
    return {id = id, jump = true, note = note, progress = progress, result = index, item = info.c.best, state = state,
        icon = info.finished and "done" or M.questState(info.nextStep, self.log)}
end

local function setRow(self, row, line, top, height)
    local id, state = line.id, line.state
    local q = DB[id]
    local mark = line.icon or state
    local item = line.item or (q and M.bestFor(id))
    local selected = line.selected or (id and id == self.view.id and not line.jump)
    local name = line.name or q[K.NAME]
    local right = line.right or (q and q[K.LEVEL] > 0 and ("[%d]"):format(q[K.LEVEL])) or ""
    local x = icons[mark] and 21 or 4
    if line.zone or line.rarity then
        showCheck(row, self.style, line.selected)
        x = 23
    elseif row.box then
        row.box:Hide()
    end
    if id and ns.Adapter:QuestParty(id) then
        name = "|TInterface\\FriendsFrame\\UI-Toast-FriendOnlineIcon:13:13|t " .. name
    end
    row.id, row.item, row.state, row.jump, row.hint = id, item, state, line.jump, line.hint
    row.line = line
    row:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -top)
    row:SetSize(self.width, height)
    row.active:SetShown(selected and true or false)
    row.stripe:SetShown(line.result ~= nil and line.result % 2 == 0)
    row.icon:SetShown(icons[mark] ~= nil)
    if icons[mark] then
        row.icon:SetTexture(icons[mark])
        row.icon:SetDesaturated(mark == "locked")
    end
    row.loot:SetShown(item ~= nil)
    if item then row.loot:SetNormalTexture(D.itemIcon(item)) end
    row.right:SetText(right)
    -- Keep levels aligned even when only some quests have a reward icon.
    local inset = (line.result or item) and 26 or 3
    row.right:SetPoint("RIGHT", -inset, 0)
    local levelWidth = math.max(line.progress and 26 or 0, row.right:GetStringWidth())
    local room = self.width - x - inset - levelWidth - 5
    row.note:ClearAllPoints()
    if line.progress then
        local progressWidth = 36
        row.note:SetPoint("RIGHT", -inset - levelWidth - 6, 0)
        row.note:SetJustifyH("RIGHT")
        row.note:SetWidth(progressWidth)
        room = room - progressWidth - 6
    else
        row.note:SetPoint("LEFT", x, -8)
        row.note:SetJustifyH("LEFT")
        row.note:SetWidth(math.max(1, room))
    end
    row.note:SetText(line.progress or line.note or "")
    row.name:SetPoint("LEFT", x, line.note and 7 or 0)
    row.name:SetWidth(math.max(1, room))
    row.name:SetText(name)
    local palette = self.style
    local color = (line.action or selected) and (palette and palette.link or LINK)
        or mark == "done" and (palette and palette.green or GREEN) or (palette and palette.ink or INK)
    row.name:SetTextColor(unpack(color))
    row:Show()
end

-- Browse can return thousands of results. Only the visible rows own frames,
-- including while dragging Spoken's scroll thumb.
function Page:DrawRows()
    if not self.visible or self.drawing or not self.lines then return end
    local start = self.scroll:GetVerticalScroll()
    local last, used = start + self.scroll:GetHeight(), 0
    local function draw(line, top, height)
        used = used + 1
        local row = self.rows[used] or newRow(self)
        self.rows[used] = row
        setRow(self, row, line, top, height)
    end
    for _, line in ipairs(self.lines) do
        if line.top > last then break end
        if line.top + line.height >= start then draw(line, line.top, line.height) end
    end
    if self.results then
        local h = self.resultHeight
        local first = math.max(1, math.floor((start - self.top) / h) + 1)
        local limit = math.min(#self.results, math.ceil((last - self.top) / h))
        local format = self.view.picker == "zones" and zoneLine or resultLine
        for i = first, limit do draw(format(self, self.results[i], i), self.top + (i - 1) * h, h) end
    end
    for i = used + 1, #self.rows do self.rows[i]:Hide() end
end

local function add(self, line, h)
    line.top, line.height = self.top, h or (line.note and DETAIL_HEIGHT or 25)
    self.top = self.top + line.height
    self.lines[#self.lines + 1] = line
end

local function heading(self, title, subtitle)
    self.title:SetText(title)
    self.sub:SetText(subtitle)
end

local function summary(self, list, soft)
    local done, count, xp, copper, best, score = 0, 0, 0, 0, nil, 0
    local low, high, elite
    local states = {}
    for _, id in ipairs(list) do
        local q, state = DB[id], M.questState(id, self.log)
        states[id] = state
        if not soft[id] and state ~= "closed" then
            count = count + 1
            if state == "done" then
                done = done + 1
            else
                xp = xp + (q[K.XP] or 0)
                copper = copper + math.max(0, ns.ChainRewards.money(id))
                local item = M.bestFor(id)
                if item and M.itemScore(item) > score then best, score = item, M.itemScore(item) end
                local mobs = ns.ChainData:encounters(id)
                if mobs then
                    low, high = math.min(low or mobs[1], mobs[1]), math.max(high or mobs[2], mobs[2])
                    elite = elite or mobs[3]
                end
            end
        end
    end
    local caption = ("%d of %d complete  •  %d left"):format(done, count, count - done)
    if count == 0 then caption = "Unavailable to this character"
    elseif count == 1 then caption = done == 1 and "Quest complete" or "Standalone quest" end
    heading(self, DB[self.view.id][K.NAME], caption)
    local parts = {}
    if xp > 0 then parts[#parts + 1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp) .. " XP" end
    if copper > 0 then parts[#parts + 1] = M.money(copper):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    local mobs = low and ("Mobs " .. low .. (low < high and "–" .. high or "") .. (elite and "  •  Elite" or ""))
    if #parts > 0 or mobs then
        add(self, {name = #parts > 0 and table.concat(parts, "    ") or mobs,
            note = #parts > 0 and mobs or nil, right = "Remaining"})
    end
    if best then add(self, {name = "Class pick   " .. D.itemName(best, self.changed), item = best}) end
    if #self.lines > 0 then self.top = self.top + 6 end
    return states
end

local related = {helper = "Helper quest", leads = "Next chain", needs = "Requires another chain"}
local function drawChain(self)
    local view = self.view
    -- The log's title list can still be loading when a quest is focused.
    if not self.log[view.id] then self.log[view.id] = M.logEntry(view.id) end
    local list, soft, _, hidden, unlocks = M.buildChain(view.id, self.log)
    local states = summary(self, list, soft)
    if next(hidden) then
        add(self, {name = view.leads and "− Hide optional lead-ins" or "+ Show optional lead-ins", action = "leads"})
    end
    local step = 0
    for _, id in ipairs(list) do
        if view.leads or not hidden[id] then
            local state = states[id]
            if not soft[id] and state ~= "closed" then step = step + 1 end
            local number = soft[id] and "Optional  " or state == "closed" and "" or (step .. ".  ")
            local note = state == "lowlevel" and ("Requires level " .. M.Info.minText(id))
                or state == "closed" and "Unavailable"
                or state == "turnin" and "Ready to turn in"
                or (state == "inlog" and (self.log[id].failed and "Failed" or "In your quest log"))
            if id == view.id then self.focus = self.top end
            if id == view.expanded then
                self.expandedTop = self.top
                if state == "done" then note = "Completed" end
            end
            add(self, {id = id, name = number .. DB[id][K.NAME], state = state, note = note})
            if id == view.expanded then
                self.top = self.top + D.expand(self.child, self.top, self.width, id, state, self.log, self.changed, self.style) + 4
            end
        end
    end
    if #unlocks > 0 then
        self.top = self.top + 8
        local label = #unlocks == 1 and unlocks[1].kind == "helper" and "Related quest" or "Unlocks"
        add(self, {name = label})
        for _, entry in ipairs(unlocks) do
            local q = DB[entry.id]
            local note = related[entry.kind]
            if entry.kind == "helper" and q[K.GIVER] ~= "" then note = note .. "  •  " .. q[K.GIVER] end
            add(self, {id = entry.id, note = note, jump = true, state = M.questState(entry.id, self.log)})
        end
    end
end

local function drawLog(self)
    local ids = {}
    for id in pairs(self.log) do if DB[id] then ids[#ids + 1] = id end end
    table.sort(ids, function(a, b) return self.log[a].index < self.log[b].index end)
    heading(self, "My quests", "Choose a quest to view its chain")
    if #ids == 0 then
        add(self, {name = "No known quests in your log."})
        add(self, {name = "Browse quests by zone", action = "browse"})
    end
    for _, id in ipairs(ids) do
        local steps = #M.chainOf(id).list
        add(self, {id = id, state = M.questState(id, self.log), jump = true,
            note = steps > 1 and steps .. " steps" or "Standalone quest"})
    end
end

local function drawTips(self)
    heading(self, "Quest Chain tips", "Click Back or Tips again to return")
    local style = self.style
    if not self.guide then
        self.guide = style and style:DetailLabel(self.child) or font(self.child)
        self.guide:SetWordWrap(true)
        self.guide:SetPoint("TOPLEFT", 4, -4)
    end
    local section = style and style.headingCode or "|cff801f0a"
    local guide = self.guide
    guide:SetWidth(self.width - 8)
    guide:SetTextColor(unpack(style and style.ink or INK))
    guide:SetText(table.concat({
        section .. "Follow a quest|r\n"
            .. "Click a step to see its details and map. Accepted quests also open in your log. Click a location to set a waypoint.",
        section .. "Read the chain|r\n"
            .. "Green checks mark completed steps. A gold question mark means you can turn the quest in. Hover a gray exclamation mark to see what you need.",
        section .. "Browse quests|r\n"
            .. "Use Zones or Gear in the toolbar, then click the check mark to return. The three checkboxes filter results immediately. Search looks in all zones. A fraction beside a quest shows completed steps in its chain.",
        section .. "Compare rewards|r\n"
            .. "Hover an item for stats. Hold Shift to compare gear. Shift-click a quest or item to link it in chat.",
        section .. "Explore the map|r\n"
            .. "Click a quest or dungeon pin to inspect it. Use Back to return to your previous view.",
    }, "\n\n"))
    guide:Show()
    self.top = guide:GetStringHeight() + 8
end

local function zoneTitle(zones)
    if not zones then return "All zones" end
    local name, n = nil, 0
    for z in pairs(zones) do name, n = z, n + 1 end
    if n == 1 then return name, true end
    return n .. " zones"
end

local filterSpecs = {
    {"near", "Near level", "Hide quests far above your level or too low to award XP."},
    {"unfinished", "Unfinished", "Hide completed chains and quests."},
    {"chains", "Chains", "Only show chains with multiple steps."},
}
local rarities = {"Uncommon", "Rare", "Epic"}

local function drawBrowse(self)
    local v, options = self.view, self.view.options
    self.resultHeight, self.compact = DETAIL_HEIGHT, false
    if v.picker == "zones" then
        heading(self, "Zones & dungeons", "Select zones, then click the check mark")
        add(self, {name = "All zones", action = "all", selected = not options.zones})
        add(self, {name = "Current zone   " .. B.currentZone(), action = "here"})
        self.results = B.zones(self.log)
    elseif v.picker == "gear" then
        heading(self, "Gear rewards", "Filter by rarity for your class")
        add(self, {name = "No gear filter", action = "any", selected = not options.gear})
        add(self, {name = "Any usable gear", action = "gear", selected = options.gear == true})
        for i, name in ipairs(rarities) do
            add(self, {name = name, rarity = i + 1, selected = type(options.gear) == "table" and options.gear[i + 1]})
        end
    else
        self.results = B.search(options, self.log)
        local n = #self.results
        local area, single = zoneTitle(options.zones)
        if options.query:find("%S") then area, single = "All zones", false end
        -- A dungeon can have pickups in several different zones. Only drop
        -- the second line when the heading covers every pickup in the list.
        if single then
            self.compact = true
            for _, result in ipairs(self.results) do
                if result.zone ~= area then self.compact = false break end
            end
            if self.compact then self.resultHeight = COMPACT_HEIGHT end
        end
        heading(self, "Browse quests", area .. "  •  " .. n .. (n == 1 and " result" or " results"))
        if n == 0 then
            add(self, {name = "No matches. Try another zone or filter."})
            add(self, {name = "Clear filters and search all zones", action = "reset"})
        end
    end
end

function Page:Render(offset)
    if not self.visible then return end
    self.drawing = true
    D.hide()
    local v = self.view
    local status = ns.ChainData.status
    local searching = status == "ready" and v.options and not v.picker
    self.controls:SetShown(not not searching)
    self.zones:SetShown(not not searching)
    self.gear:SetShown(not not searching)
    local canGoBack = v.id ~= nil or v.picker ~= nil or #self.history > 0
    if self.style and self.back.SetOff then self.back.SetOff(not canGoBack)
    else self.back:SetEnabled(canGoBack) end
    local id = DB[v.id] and v.id
    self.titleHit.id = id
    self.titleHit.line = id and {id = id, heading = true}
    setAction(self.browse, v.picker and DONE or v.options and LOG or BROWSE, self.style)
    self.tips.hint = v.tips and "Close the guide." or nil
    if searching then
        self.scroll:SetPoint("TOPLEFT", self.controls, "BOTTOMLEFT", 0, -7)
        if self.search:GetText() ~= v.options.query then self.search:SetText(v.options.query) end
        if self.gear.SetActive then self.gear.SetActive(not not v.options.gear)
        elseif not self.style then self.gear:SetText(v.options.gear and CHECK .. "Gear" or "Gear") end
        -- The control bar extends 16px beyond the list. Leave 4px between filters.
        local slot = math.floor((self.width + 16 - 4 * (#filterSpecs - 1)) / #filterSpecs)
        for i, spec in ipairs(filterSpecs) do
            local button, on = self.filters[i], v.options[spec[1]]
            button:SetWidth(slot)
            showCheck(button, self.style, on)
            if button.SetActive then button.SetActive(not not on) end
        end
    else
        self.scroll:SetPoint("TOPLEFT", self.toolbar, "BOTTOMLEFT", 22, -59)
        self.pendingSearch = nil
        self.search:ClearFocus()
    end
    self.lines, self.results, self.top, self.focus, self.expandedTop = {}, nil, 0, nil, nil
    if self.guide and not v.tips then self.guide:Hide() end
    if not v.tips then self.log = M.questsInLog() end
    if v.tips then
        drawTips(self)
    elseif status == "unavailable" then
        heading(self, "Quest Chain", "Quest data unavailable")
        add(self, {name = "Enable or update Questie and QuestieDB, then reload."})
    elseif status ~= "ready" then
        heading(self, "Quest Chain", "Loading quest data from QuestieDB…")
    elseif v.options then
        drawBrowse(self)
    elseif not v.id then
        drawLog(self)
    elseif not DB[v.id] then
        heading(self, "Unknown quest", "Quest #" .. v.id)
        add(self, {name = "No chain data for this quest yet."})
        add(self, {name = "Browse other quests", action = "browse"})
    else
        drawChain(self)
    end
    self.child:SetWidth(self.width)
    self.child:SetHeight(self.top + (self.results and #self.results * self.resultHeight or 0) + 5)
    if self.bar then self.bar:UpdateScrollBar() end
    self.drawing = false
    if not offset and self.expandedTop then offset = self.expandedTop end
    if not offset and self.focus and self.focus > self.scroll:GetHeight() - 42 then offset = self.focus - 65 end
    self:Scroll(offset or 0)
end

local function currentZones()
    local zone = B.currentZone()
    return zone ~= "" and {[zone] = true} or nil
end

local function browseView(zones)
    local options = ns.Config.ChainFilters(ns.settings.chainFilters)
    options.query, options.zones = "", zones
    return {options = options}
end

function Page:Push(view)
    self.view.offset = self.scroll:GetVerticalScroll()
    self.history[#self.history + 1] = self.view
    if #self.history > 20 then table.remove(self.history, 1) end
    self.view = view
    self:Render()
end

function Page:Back()
    D.clearPreview()
    if self.view.picker then
        self.view.picker = nil
        self:Render()
        return
    end
    -- A quest opened directly from the tracker or log has no page history.
    -- Its parent is the list of this character's quests.
    local previous = table.remove(self.history) or (self.view.id and {})
    if previous then
        self.view = previous
        self:Render(previous.offset)
    end
end

function Page:Browse()
    if self.view.picker then
        self:Back()
    elseif self.view.options then
        self.view, self.history = {id = self.selected}, {}
        self:Render()
    else
        self:Push(browseView(currentZones()))
    end
end

function Page:Pin(id, dungeon)
    -- Switching zones can briefly change the client's log selection.
    self.selected, self.pinTime = ns.ChainLog:Selection(), GetTime()
    if dungeon then self:Push(browseView({[dungeon] = true}))
    elseif DB[id] then self:Push({id = id, expanded = id}) end
end

local function toggleKey(keys, key)
    if type(keys) ~= "table" then keys = {} end
    keys[key] = not keys[key] or nil
    if next(keys) then return keys end
end

function Page:Click(row, clicked)
    leave(row)
    local v, line, offset = self.view, clicked or row.line, self.scroll:GetVerticalScroll()
    local options = v.options
    if line.jump then return self:Push({id = line.id, expanded = line.id})
    elseif line.id then
        if v.expanded == line.id and not line.heading then v.expanded = nil else v.expanded = line.id end
        self:Render(offset)
        if self.expandedTop then self:Scroll(self.expandedTop) end
        return
    elseif line.action == "browse" then return self:Browse()
    elseif line.action == "leads" then v.leads, v.expanded = not v.leads, nil
    elseif line.action == "reset" then v.options = {query = ""}
    elseif line.zone or line.action == "here" or line.action == "all" then
        if line.zone then options.zones = toggleKey(options.zones, line.zone)
        elseif line.action == "here" then options.zones = currentZones()
        else options.zones = nil end
        options.query = ""
    elseif line.action == "any" then options.gear = nil
    elseif line.action == "gear" then options.gear = true
    elseif line.rarity then options.gear = toggleKey(options.gear, line.rarity)
    else return end
    if options then ns.settings.chainFilters = ns.Config.ChainFilters(v.options) end
    self:Render(offset)
end

function Page:Update(pick)
    if not self.visible then return end
    local id = pick or ns.ChainLog:Selection()
    -- Keep an expanded pin through its own map updates, but a deliberate
    -- focus on a different quest should take effect immediately.
    if (not pick and (self.view.options or #self.history > 0))
        or (self.pinTime and GetTime() - self.pinTime < 0.3 and (not pick or pick == self.view.id)) then
        self.selected = id
    elseif id and (id ~= self.selected or pick and self.view.id ~= id) then
        self.selected, self.view, self.history = id, {id = id}, {}
        self:Render()
        return
    end
    self:Render(self.scroll:GetVerticalScroll())
end

function Page:Show(width)
    local changed = self.width ~= width - 60
    self.width = width - 60
    if not self.visible then
        self.visible = true
        local id = ns.ChainLog:Selection()
        if not self.view or id ~= self.selected then
            self.selected, self.history, self.view = id, {}, {id = id}
        end
        self:Render(self.view.offset)
    elseif changed then
        self:Render(self.scroll:GetVerticalScroll())
    end
end

function Page:Hide()
    if not self.visible then return end
    self.view.offset = self.scroll:GetVerticalScroll()
    self.visible = false
    self.pendingSearch = nil
    self.search:ClearFocus()
    D.leave()
    D.hide()
    D.clearPreview()
end

local function searchBox(self, bar)
    local hint = "Search quests or zones"
    local function changed(value)
        if self.drawing or not self.visible or not self.view.options then return end
        local options = self.view.options
        if options.query == value then return end
        options.query = value
        local function refresh()
            if self.pendingSearch ~= refresh then return end
            self.pendingSearch = nil
            if self.visible and self.view.options == options and options.query == value then self:Render(0) end
        end
        self.pendingSearch = refresh
        C_Timer.After(0.18, refresh)
    end
    if self.style then return self.style:Search(bar, "Quests or zones", changed) end
    local input = CreateFrame("EditBox", nil, bar, "SearchBoxTemplate")
    input:SetMaxLetters(90)
    if input.Instructions then input.Instructions:SetText(hint) end
    -- The template also fires this for its clear button (userInput=false).
    input:HookScript("OnTextChanged", function(b) changed(b:GetText() or "") end)
    return input
end

local function controlTip(button, title, hint)
    button:HookScript("OnEnter", function(b) tip(b, title, hint) end)
    button:HookScript("OnLeave", leave)
    button:HookScript("OnHide", leave)
end

local function pickerButton(self, key, label, hint)
    local button
    if self.style then
        button = self.style:Button(self.toolbar, label, 64)
    else
        button = CreateFrame("Button", nil, self.toolbar, "UIPanelButtonTemplate")
        button:SetSize(64, 22)
        button:SetText(label)
    end
    controlTip(button, label, hint)
    button:SetScript("OnClick", function()
        self.view.picker = key
        self:Render(0)
    end)
    return button
end

local function controls(self)
    local bar = CreateFrame("Frame", nil, self.frame)
    self.controls = bar
    bar:SetPoint("TOPLEFT", self.toolbar, "BOTTOMLEFT", 22, -59)
    bar:SetPoint("TOPRIGHT", self.toolbar, "BOTTOMRIGHT", -22, -59)
    bar:SetHeight(54)
    self.gear = pickerButton(self, "gear", "Gear", "Choose gear rarities for your class.")
    self.gear:SetPoint("RIGHT", self.browse, "LEFT", -9, 0)
    self.zones = pickerButton(self, "zones", "Zones", "Choose one or more zones or dungeons.")
    self.zones:SetPoint("RIGHT", self.gear, "LEFT", -4, 0)
    local input = searchBox(self, bar)
    self.search = input
    -- Blizzard's search border extends five pixels left of the edit box.
    input:SetPoint("TOPLEFT", self.style and 0 or 5, 0)
    input:SetPoint("TOPRIGHT")
    input:SetHeight(self.style and 22 or 20)
    self.filters = {}
    local previous
    for i, spec in ipairs(filterSpecs) do
        local key, label, hint = unpack(spec)
        local button
        if self.style then
            button = self.style:Button(bar, label, 90)
            button.text:ClearAllPoints()
            button.text:SetJustifyH("LEFT")
        else
            button = CreateFrame("Button", nil, bar)
            button:SetHeight(22)
            button.text = font(button, "GameFontNormalSmall")
            button.text:SetText(label)
            local highlight = button:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetColorTexture(0.48, 0.23, 0.05, 0.13)
            highlight:SetAllPoints()
        end
        button.text:SetPoint("LEFT", 22, 0)
        button.text:SetPoint("RIGHT", -2, 0)
        button.text:SetWordWrap(false)
        controlTip(button, label, hint)
        button:SetScript("OnClick", function()
            local opts = self.view.options
            opts[key] = not opts[key]
            ns.settings.chainFilters = ns.Config.ChainFilters(opts)
            self:Render(0)
        end)
        if previous then button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
        else button:SetPoint("BOTTOMLEFT", 0, 3) end
        previous, self.filters[i] = button, button
    end
    local rule = bar:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)
    if self.style then rule:SetColorTexture(1, 1, 1, 0.12)
    else rule:SetColorTexture(0.36, 0.16, 0.07, 0.35) end
end

function Page.Create(frame, style)
    local self = setmetatable({frame = frame, rows = {}, style = style}, Page)
    self.changed = function() if self.visible then self:Render(self.scroll:GetVerticalScroll()) end end
    toolbar(self)
    if style then
        style:Heading(self)
    else
        parchment(self)
        self.title = font(frame, QuestTitleFont and "QuestTitleFont" or "GameFontNormalLarge")
        if QuestTitleFont then self.title:SetFont(QuestTitleFont:GetFont(), 20, "") end
        self.sub = font(frame)
    end
    self.title:SetPoint("TOPLEFT", self.toolbar, "BOTTOMLEFT", 22, 0)
    self.title:SetPoint("TOPRIGHT", self.toolbar, "BOTTOMRIGHT", -22, 0)
    local titleHit = CreateFrame("Button", nil, frame, "InsecureActionButtonTemplate")
    self.titleHit = titleHit
    titleHit:SetAllPoints(self.title)
    titleHit:EnableMouse(true)
    bindRow(self, titleHit)
    titleHit:SetScript("OnEnter", function(hit)
        if hit.id then
            tip(hit, self.title:GetText(), self.log[hit.id] and "Click to open the quest in your log and on the map."
                or "Click to show the starting location on the map.")
        elseif self.title:IsTruncated() then
            tip(hit, self.title:GetText())
        end
    end)
    titleHit:SetScript("OnLeave", leave)
    titleHit:SetScript("OnHide", leave)
    self.sub:SetPoint("TOPLEFT", self.toolbar, "BOTTOMLEFT", 22, -24)
    self.sub:SetPoint("TOPRIGHT", self.toolbar, "BOTTOMRIGHT", -22, -24)
    controls(self)
    scrollArea(self)
    return self
end
