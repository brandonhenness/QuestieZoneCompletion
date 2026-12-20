local _, addonNamespace = ...
local ns = _G.QuestieZoneCompletion or addonNamespace
if type(ns) ~= "table" then return end

-- The optional companion uses DaylightUI's plugin hooks. Only our children and
-- plain layout results are changed; DaylightUI keeps ownership of its frames.
local Integration = {sections = {}, views = setmetatable({}, {__mode = "k"}), reservations = {}}
ns.DaylightIntegration = Integration

local OWNER = "QuestieZoneCompletion_DaylightUI"
local DASH = "\226\128\148"
local ORDER = {"completed", "inProgress", "available", "missingRequirements"}
local COLORS = {
    completed = {0.25, 0.72, 0.40}, inProgress = {0.96, 0.72, 0.22},
    available = {0.40, 0.49, 0.59}, missingRequirements = {0.63, 0.31, 0.32},
}

local function secret(value)
    local dui = _G.DaylightUI
    local check = type(dui) == "table" and dui.IsSecret or _G.issecretvalue
    return type(check) == "function" and check(value) or false
end

local function number(value)
    return not secret(value) and type(value) == "number" and value == value and value >= 0 and value < math.huge and value or 0
end

local function widgetScale()
    local value = ns.settings and ns.settings.scale
    if secret(value) or type(value) ~= "number" or value ~= value then return 1 end
    return math.max(0.6, math.min(1.8, value))
end

local function textSizes(sizes)
    sizes = type(sizes) == "table" and sizes or {}
    local title = ns.Config.GetTextSize(number(sizes.zone) > 0 and sizes.zone or nil, 12)
    local body = ns.Config.GetTextSize(number(sizes.objective) > 0 and sizes.objective or nil, title)
    return title, body
end

local function ready(p)
    return type(p) == "table" and p.status == "ready" and not secret(p.percent) and type(p.percent) == "number"
        and p.percent >= 0 and p.percent <= 100 and number(p.total) > 0 and number(p.unknown) == 0
end

local function hidden(p)
    return ns.settings.hideComplete and ready(p) and p.percent >= 100
end

local function locked()
    return InCombatLockdown and InCombatLockdown() or false
end

local function module()
    local dui = _G.DaylightUI
    if type(dui) ~= "table" or type(dui.GetModule) ~= "function" then return end
    local ok, mod = pcall(dui.GetModule, dui, "Quests")
    if ok and type(mod) == "table" then return dui, mod, mod.ns end
end

function Integration:IsSelected()
    local dui, mod, native = module()
    if not dui then return false end
    local api = dui.API
    if type(api) == "table" and type(api.IsModuleEnabled) == "function" then
        if not api.IsModuleEnabled("Quests") then return false end
    elseif not mod.enabled then
        return false
    end
    if type(native) == "table" and type(native.Tracker) == "table" and type(native.Tracker.Wanted) == "function" then
        local ok, wanted = pcall(native.Tracker.Wanted)
        return ok and wanted == true
    end
    -- A chosen tracker can still be loading, or use an unsupported API version.
    -- Keep ownership then, so an unrelated Questie pane does not briefly appear.
    return not (type(api) == "table" and type(api.GetSetting) == "function"
        and api.GetSetting("Quests", "tracker") == false)
end

local function requestData()
    if Integration.dataPending then return end
    Integration.dataPending = true
    local function run()
        Integration.dataPending = false
        if ns.RequestRefresh then ns:RequestRefresh(false) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end

local function repaint()
    if ns.RequestLayoutRefresh then ns:RequestLayoutRefresh() end
end

local function signature(p)
    if type(p) ~= "table" then return "nil" end
    local values = {}
    for _, key in ipairs({"status", "zoneId", "zoneName", "mode", "completed", "total", "unknown", "percent",
        "inProgress", "available", "missingRequirements", "message"}) do
        values[#values + 1] = tostring(p[key] or "")
    end
    return table.concat(values, "\031")
end

function Integration:Collect(snap, blocks)
    local sections, byName, seen, stamp = {}, {}, {}, {}
    local adapter = ns.Adapter
    local visible
    if type(blocks) == "table" then
        visible = {}
        for _, block in ipairs(blocks) do
            if type(block) == "table" and block.kind == "zone" then visible[block.label] = true end
        end
    end
    local groups = type(snap) == "table" and type(snap.groups) == "table" and snap.groups or {}
    for _, group in ipairs(groups) do
        if type(group) == "table" and type(group.name) == "string" and not secret(group.name) then
            local ids = {}
            for _, quest in ipairs(type(group.quests) == "table" and group.quests or {}) do
                local id = type(quest) == "table" and quest.id
                if not secret(id) and type(id) == "number" and id > 0 and id < math.huge and id % 1 == 0 then
                    ids[#ids + 1] = id
                end
            end
            local id = adapter and adapter.ResolveQuestGroup and adapter:ResolveQuestGroup(ids)
            if not secret(id) and type(id) == "number" and id ~= 0 and math.abs(id) < math.huge and id % 1 == 0 then
                local record = {groupId = id, groupName = group.name, questIds = ids, key = "zone:" .. tostring(group.name)}
                byName[group.name] = record
                if not visible or visible[group.name] then
                    if not seen[id] then sections[#sections + 1], seen[id] = record, true end
                    stamp[#stamp + 1] = tostring(id) .. ":" .. tostring(group.name)
                end
            end
        end
    end
    table.sort(stamp)
    local key = table.concat(stamp, "\031")
    local changed = self.sectionKey ~= key
    self.sections, self.byName, self.sectionKey = sections, byName, key
    return changed
end

function Integration:GetSections()
    self:Connect()
    local native = self.native
    if self:IsSelected() and native and native.Tracker and native.Tracker.lastSnap then
        self:Collect(native.Tracker.lastSnap, native.Tracker.shown)
    end
    return self.sections
end

local function labelWidth(label)
    if label and label.GetUnboundedStringWidth then return label:GetUnboundedStringWidth() end
    if label and label.GetStringWidth then return label:GetStringWidth() end
end

local function measuredHeight(size, width, measure, text)
    local measured = 0
    if type(measure) == "function" then
        local ok, result = pcall(measure, text, size, width)
        if ok then measured = number(result) end
    end
    return math.ceil(math.max(size + 3, measured))
end

local function summaryHeight(size, width, measure, title, scale, body, count)
    local height = measuredHeight(size, width / scale, measure, title or "Overall progress")
    if body and count then height = math.max(height, measuredHeight(body, width / scale, measure, count)) end
    return (height + 7) * scale
end

local function tooltip(view)
    if not GameTooltip then return end
    local p = view.progress or {}
    GameTooltip:SetOwner(view.frame, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText(view.overall and "Overall progress" or p.zoneName or view.titleText or "Quest progress", 1, 0.82, 0)
    if view.overall then
        GameTooltip:AddLine("Across all Questie categories for this character.", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Each quest counted once; repeatable and unobtainable quests excluded.", 0.8, 0.8, 0.8, true)
    end
    if ready(p) then
        for _, entry in ipairs({{"completed", "Completed"}, {"inProgress", "In progress"},
            {"available", "Available"}, {"missingRequirements", "Missing requirements"}}) do
            GameTooltip:AddLine(string.format("%s: %d", entry[2], number(p[entry[1]])), 0.85, 0.85, 0.85)
        end
    end
    GameTooltip:AddLine(p.mode == "available" and "Available quests; missing requirements excluded."
        or "All eligible quests in this group.", 0.8, 0.8, 0.8)
    if p.status ~= "ready" and p.message then GameTooltip:AddLine(p.message, 1, 0.8, 0.35, true) end
    GameTooltip:AddLine("Click: Quests by Zone.", 0.65, 0.85, 1)
    GameTooltip:AddLine("Move tracker: /dui unlock", 0.65, 0.85, 1)
    GameTooltip:Show()
end

local function createView(parent)
    local f = CreateFrame("Button", nil, parent)
    f:Hide()
    f:RegisterForClicks("LeftButtonUp")
    local view = {frame = f}
    view.title = f:CreateFontString(nil, "OVERLAY")
    view.count = f:CreateFontString(nil, "OVERLAY")
    view.title:SetJustifyH("LEFT")
    view.count:SetJustifyH("RIGHT")
    view.bar = CreateFrame("Button", nil, f)
    view.bar:RegisterForClicks("LeftButtonUp")
    view.track = view.bar:CreateTexture(nil, "BACKGROUND")
    view.track:SetAllPoints()
    view.track:SetColorTexture(0.12, 0.12, 0.13, 0.65)
    view.segments = {}
    for _, key in ipairs(ORDER) do
        local c = COLORS[key]
        local part = view.bar:CreateTexture(nil, "ARTWORK")
        part:SetColorTexture(c[1], c[2], c[3], 1)
        view.segments[key] = part
    end
    f:SetScript("OnEnter", function() tooltip(view) end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    local function openJourney()
        if locked() then
            if ns.Print then ns:Print("Open Questie Journey after combat.") end
            return
        end
        local ok, message = ns.Adapter:OpenJourney()
        if not ok and ns.Print then ns:Print(message or "Questie Journey is unavailable.") end
    end
    f:SetScript("OnClick", openJourney)
    view.bar:SetScript("OnClick", openJourney)
    view.bar:SetScript("OnEnter", function() tooltip(view) end)
    view.bar:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return view
end

local function countText(p)
    return ready(p) and string.format("%d / %d  %d%%", number(p.completed), number(p.total), math.floor(p.percent))
        or p.status == "calculating" and "Calculating..." or DASH
end

local function paintValues(view, p)
    view.progress = p
    view.count:SetText(countText(p))
    local width = view.bar:GetWidth()
    local offset, total = 0, number(p.total)
    for _, key in ipairs(ORDER) do
        local count = key == "missingRequirements" and p.mode == "available" and 0 or number(p[key])
        local part = view.segments[key]
        local w = ready(p) and math.max(0, math.min(width - offset, width * count / total)) or 0
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", view.bar, "TOPLEFT", offset, 0)
        part:SetSize(w, 4)
        part:SetShown(w > 0)
        offset = offset + w
    end
    if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == view.frame then tooltip(view) end
end

local function dress(label, size, source)
    local dui, api = _G.DaylightUI, Integration.api
    local style = dui and dui.Style
    if type(style) == "table" and type(style.DressText) == "function" then
        local media = Integration.native.MEDIA
        style.DressText(label, size, media and media.font and {slot = media.font} or nil)
    else
        local font, sourceSize, flags
        if source and source.GetFont then font, sourceSize, flags = source:GetFont() end
        label:SetFont(font or api.Font and api.Font() or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, flags or "")
    end
end

local function textWidth(text, size)
    if not Integration.ruler then
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:Hide()
        Integration.ruler = frame:CreateFontString(nil, "OVERLAY")
    end
    local ruler = Integration.ruler
    dress(ruler, size)
    ruler:SetText(text)
    return labelWidth(ruler) or math.huge
end

local function countBelow(title, size, body, width, count, scale, nativeHeading)
    if ns.settings.syncTextSize ~= false then return false end
    local titleWidth = textWidth(title, size) * (nativeHeading and 1 or scale)
    return titleWidth + textWidth(count, body) * scale + 10 > width
end

local function summaryLayout(title, size, body, width, measure, count, scale)
    local data = {titleSize = size, bodySize = body, scale = scale}
    data.countBelow = countBelow(title, size, body, width, count, scale)
    if data.countBelow then
        data.countTop = (measuredHeight(size, width / scale, measure, title) + 3) * scale
        data.extraHeight = data.countTop + (measuredHeight(body, width / scale, measure, count) + 7) * scale
    else
        data.extraHeight = summaryHeight(size, width, measure, title, scale, body, count)
    end
    return data
end

local function paintView(view, p, width, height, title, scale, zoneRow, textStyle)
    local api = Integration.api
    local size, body = textStyle.titleSize, textStyle.bodySize
    local palette = api.Colors and api.Colors() or {}
    local color = palette.LABEL or {0.75, 0.75, 0.75}
    local textColor = palette.VALUE or palette.TEXT or {0.9, 0.9, 0.9}
    view.progress, view.titleText = p, title
    local ownWidth, ownHeight = width / scale, height / scale
    view.scale = scale
    view.frame:SetScale(scale)
    view.frame:SetSize(ownWidth, ownHeight)
    dress(view.title, size, view.fontSource)
    dress(view.count, body, view.fontSource)
    view.title:SetTextColor(color[1], color[2], color[3])
    view.count:SetTextColor(textColor[1], textColor[2], textColor[3])
    view.title:SetText(title or "")
    local text = countText(p)
    view.count:SetText(text)
    view.count:ClearAllPoints()
    local countTop = (textStyle.countTop or 0) / scale
    view.count:SetPoint("TOPRIGHT", view.frame, "TOPRIGHT", 0, -countTop)
    view.count:SetWidth(ownWidth)
    view.count:SetHeight(math.max(1, ownHeight - 7 - countTop))
    if view.count.SetWordWrap then view.count:SetWordWrap(textStyle.countBelow == true) end
    view.title:ClearAllPoints()
    view.title:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, 0)
    view.title:SetHeight(math.max(1, textStyle.countBelow and countTop - 3 or ownHeight - 7))
    local countWidth = labelWidth(view.count) or body * #text * 0.6
    local titleWidth = zoneRow and labelWidth(zoneRow.label) or labelWidth(view.title)
    local fits = type(titleWidth) == "number" and (zoneRow and titleWidth or titleWidth * scale) + countWidth * scale + 10 <= width
    view.count:SetShown(textStyle.countBelow or fits)
    view.title:SetShown(not zoneRow)
    view.title:SetWidth(math.max(1, not textStyle.countBelow and fits and ownWidth - countWidth - 10 / scale or ownWidth))
    view.bar:ClearAllPoints()
    view.bar:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -(ownHeight - 7))
    view.bar:SetSize(ownWidth, 4)
    paintValues(view, p)
    view.frame:Show()
end

function Integration:HideViews()
    local owner = GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()
    for _, view in pairs(self.views) do view.frame:Hide() end
    if self.above then self.above:Hide() end
    for _, view in pairs(self.views) do if owner == view.frame then GameTooltip:Hide() end end
    for _, view in ipairs(self.aboveViews or {}) do if owner == view.frame then GameTooltip:Hide() end end
end

function Integration:Paint(row, block, look, options)
    local view = self.views[row]
    local data = block.qzc
    if not self.active or self.placement ~= "embedded" or not data or block.folded then
        if view then view.frame:Hide() end
        return
    end
    -- Native in-place paints are combat deferrals. Keep our established child
    -- geometry too; a newly added slot waits for the native settled layout.
    local p = data.kind == "overall" and self.overall or self.progressByGroup[data.groupId]
    if not p or hidden(p) then if view then view.frame:Hide() end; return end
    if options and options.inPlace or locked() or self.native.Tracker.zoneDrag then
        if view then paintValues(view, p) end
        return
    end
    if not view then view = createView(row); self.views[row] = view end
    view.fontSource = row.label
    local left = number(self.native.Layout.TITLE_X)
    local width = math.max(1, number(look and look.width) - left - 18)
    local scale = data.scale or 1
    view.overall = data.kind == "overall"
    view.frame:ClearAllPoints()
    if view.overall then
        view.frame:SetPoint("TOPLEFT", row, "TOPLEFT", left / scale, -data.baseHeight / scale)
        paintView(view, p, width, data.extraHeight, "Overall progress", scale, nil, data)
    else
        local top = number(self.native.Layout.ZONE_TOP)
        view.frame:SetPoint("TOPLEFT", row, "TOPLEFT", left / scale, -top / scale)
        paintView(view, p, width, data.baseHeight + data.extraHeight - top, "", scale, row, data)
        -- Avoid covering the native zone drag/fold hit target with our child.
        view.frame:EnableMouse(false)
        view.bar:EnableMouse(true)
    end
end

function Integration:Build(original, snap, options, measure)
    local blocks, height, readyIDs = original(snap, options, measure)
    if type(blocks) ~= "table" or type(height) ~= "number" then return blocks, height, readyIDs end
    local changed = self:Collect(snap, blocks)
    if changed and self.active then requestData() end
    local enabled = self.active and self.placement == "embedded" and self:IsSelected()
    local frozen = locked() or self.native.Tracker.zoneDrag ~= nil
    local scale = widgetScale()
    local sizes = options and options.sizes or {}
    local width = math.max(1, (options and number(options.width) or 240) - number(self.native.Layout.TITLE_X) - 18)
    -- Measure and paint the same nominal sizes. Both native Measure and
    -- DressText apply DaylightUI's global text scale themselves.
    local title, body = textSizes(sizes)
    local extra, reservations = 0, {}
    for _, block in ipairs(blocks) do
        local data
        if frozen then
            data = self.reservations[block.key]
        elseif enabled and block.kind == "header" and block.key == "section:quests" and not block.folded and ns.settings.showOverall
            and not hidden(self.overall or {}) then
            data = summaryLayout("Overall progress", title, body, width, measure, countText(self.overall), scale)
            data.kind = "overall"
        elseif enabled and block.kind == "zone" and not block.folded then
            local section = self.byName[block.label]
            local id = section and section.groupId
            if id and (ns.settings.sectionScope == "all" or self.current and id == self.current.zoneId) then
                local progress = self.progressByGroup[id]
                if progress and not hidden(progress) then
                    local top = number(self.native.Layout.ZONE_TOP)
                    local countHeight = measuredHeight(body, width / scale, measure, countText(progress)) * scale
                    local barTop = math.max(block.h, top + countHeight)
                    data = {kind = "zone", groupId = id, scale = scale, titleSize = title, bodySize = body,
                        extraHeight = barTop - block.h + 7 * scale}
                    local nativeSize = number(sizes.zone) > 0 and sizes.zone or 12
                    local style = _G.DaylightUI and _G.DaylightUI.Style
                    local heading = style and type(style.Upper) == "function" and style.Upper(block.label) or block.label
                    if countBelow(heading, nativeSize, body, width, countText(progress), scale, true) then
                        data.countBelow = true
                        data.countTop = block.h - top + 3 * scale
                        data.extraHeight = countHeight + 10 * scale
                    end
                elseif not progress and not self.missing[id] then
                    self.missing[id] = true
                    requestData()
                end
            end
        end
        block.y = block.y + extra
        if data then
            -- Fresh plain descriptors keep native deep equality meaningful and
            -- never put a frame or cyclic state into DaylightUI's layout data.
            local p = data.kind == "overall" and self.overall or self.progressByGroup[data.groupId]
            block.qzc = {kind = data.kind, groupId = data.groupId, baseHeight = block.h,
                extraHeight = data.extraHeight, scale = data.scale or 1,
                titleSize = data.titleSize, bodySize = data.bodySize,
                countBelow = data.countBelow, countTop = data.countTop, values = signature(p)}
            block.h = block.h + data.extraHeight
            extra = extra + data.extraHeight
            reservations[block.key] = {kind = data.kind, groupId = data.groupId, scale = data.scale or 1,
                titleSize = data.titleSize, bodySize = data.bodySize, countBelow = data.countBelow,
                countTop = data.countTop, extraHeight = data.extraHeight}
        end
    end
    if not frozen then self.reservations = reservations end
    if not frozen and self.aboveDeferred then self.aboveDeferred = nil; repaint() end
    return blocks, height + extra, readyIDs
end

function Integration:Queue()
    local tracker = self.native and self.native.Tracker
    if tracker and tracker.built and type(tracker.Queue) == "function" then tracker.Queue(false, false) end
end

function Integration:Connect()
    if not self.eventFrame and CreateFrame then
        local f = CreateFrame("Frame")
        self.eventFrame = f
        for _, event in ipairs({"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED"}) do f:RegisterEvent(event) end
        f:SetScript("OnEvent", function(_, event, addon)
            if event == "ADDON_LOADED" and addon ~= "DaylightUI" and addon ~= "DaylightUI_Quests"
                and addon ~= OWNER then return end
            Integration:Connect()
            if event == "PLAYER_REGEN_ENABLED" then Integration:Queue() end
            requestData()
        end)
    end
    local dui, _, native = module()
    if self.connected and self.native == native then return true end
    local api = dui and dui.API
    if type(api) ~= "table" or api.major ~= 1 or number(api.minor) < 3 or type(api.For) ~= "function"
        or type(native) ~= "table" or type(native.Layout) ~= "table" or type(native.Layout.Build) ~= "function"
        or type(native.Rows) ~= "table" or type(native.Rows.Paint) ~= "function" or type(native.Rows.Free) ~= "function"
        or type(native.Tracker) ~= "table" or type(native.Tracker.Queue) ~= "function" then return false end
    if self.connected then self:Disconnect() end
    local me = api.For(OWNER)
    if type(me) ~= "table" or type(me.Wrap) ~= "function" or type(me.Hook) ~= "function"
        or type(me.Unhook) ~= "function" then return false end
    self.api, self.me, self.native, self.handles = api, me, native, {}
    local handles = self.handles
    handles[1] = me.Wrap(native.Layout, "Build", function(...) return Integration:Build(...) end)
    if handles[1] then handles[2] = me.Hook(native.Rows, "Paint", function(...) Integration:Paint(...) end) end
    if handles[2] then
        handles[3] = me.Hook(native.Rows, "Free", function(row)
            local view = Integration.views[row]
            if view then view.frame:Hide() end
        end)
    end
    if not handles[3] then
        for _, handle in ipairs(handles) do if handle then me.Unhook(handle) end end
        self.handles = nil
        return false
    end
    self.connected, self.missing = true, {}
    self.events = {}
    if type(me.On) == "function" then
        self.events[#self.events + 1] = me.On("StyleChanged", function() Integration.renderKey = nil; repaint() end)
        self.events[#self.events + 1] = me.On("SettingChanged", function(scope)
            if scope == "Quests" or scope == "InfoPanel" then
                Integration.renderKey = nil
                requestData()
            end
        end)
    end
    return true
end

function Integration:Disconnect()
    self:HideViews()
    local tracker = self.native and self.native.Tracker
    if self.me then for _, handle in ipairs(self.handles or {}) do if handle then self.me.Unhook(handle) end end end
    if self.api and self.api.Off then for _, handle in ipairs(self.events or {}) do if handle then self.api.Off(handle) end end end
    self.connected, self.active, self.handles, self.events, self.renderKey = false, false, nil, nil, nil
    self.reservations = {}
    if tracker and tracker.built and not locked() then tracker.Queue(false, false) end
end

function Integration:RenderAbove()
    local tracker = self.native.Tracker
    if not tracker.holder or not tracker.view then return end
    if tracker.view.IsShown and not tracker.view:IsShown() then if self.above then self.above:Hide() end; return end
    local list = {}
    if ns.settings.showOverall and not hidden(self.overall) then list[#list + 1] = {p = self.overall, overall = true} end
    if self.current and not hidden(self.current) then list[#list + 1] = {p = self.current} end
    if #list == 0 then if self.above then self.above:Hide() end; return end
    if not self.above then self.above = CreateFrame("Frame", nil, tracker.holder); self.aboveViews = {} end
    local look = tracker.Look and tracker.Look() or {width = 240, s = {zone = 12, objective = 11}}
    local width, rowHeight, scale = math.max(1, number(look.width)), 0, widgetScale()
    local titleSize, bodySize = textSizes(look.s)
    for _, entry in ipairs(list) do
        entry.textStyle = summaryLayout(entry.overall and "Overall progress" or entry.p.zoneName or "Current zone",
            titleSize, bodySize, width, tracker.Measure, countText(entry.p), scale)
        rowHeight = math.max(rowHeight, entry.textStyle.extraHeight)
    end
    self.above:ClearAllPoints()
    self.above:SetPoint("BOTTOMLEFT", tracker.view, "TOPLEFT", 0, 4)
    self.above:SetSize(width, rowHeight * #list)
    for index, entry in ipairs(list) do
        local view = self.aboveViews[index]
        if not view then view = createView(self.above); self.aboveViews[index] = view end
        view.overall = entry.overall
        view.frame:ClearAllPoints()
        view.frame:SetPoint("TOPLEFT", self.above, "TOPLEFT", 0, -(index - 1) * rowHeight / scale)
        paintView(view, entry.p, width, rowHeight,
            entry.overall and "Overall progress" or entry.p.zoneName or "Current zone", scale, nil, entry.textStyle)
    end
    for index = #list + 1, #self.aboveViews do self.aboveViews[index].frame:Hide() end
    self.above:Show()
end

function Integration:Render(current, sections, overall)
    self:Connect()
    local selected = self:IsSelected()
    local attached = ns.settings and ns.settings.attachToTracker and selected
    local active = attached and ns.settings.visible ~= false and self.connected
    self.current, self.progressByGroup = current, sections or {}
    self.overall = overall or {status = "calculating", mode = ns.settings and ns.settings.progressMode,
        message = "Calculating quest progress."}
    self.active, self.placement = active, ns.settings and ns.settings.trackerPlacement or "embedded"
    for id in pairs(self.missing or {}) do if self.progressByGroup[id] then self.missing[id] = nil end end
    local key = {"active=" .. tostring(active), "placement=" .. tostring(self.placement),
        "scope=" .. tostring(ns.settings and ns.settings.sectionScope), "hideComplete=" .. tostring(ns.settings and ns.settings.hideComplete),
        "showOverall=" .. tostring(ns.settings and ns.settings.showOverall), "scale=" .. tostring(widgetScale()),
        "syncTextSize=" .. tostring(ns.settings and ns.settings.syncTextSize ~= false),
        "textSize=" .. tostring(ns.Config.GetTextSize(nil, 12)),
        "current=" .. signature(current), "overall=" .. signature(self.overall)}
    local groupKeys = {}
    for id, p in pairs(self.progressByGroup) do groupKeys[#groupKeys + 1] = tostring(id) .. ":" .. signature(p) end
    table.sort(groupKeys)
    for _, group in ipairs(groupKeys) do key[#key + 1] = group end
    key = table.concat(key, "\030")
    if not active then self:HideViews()
    elseif self.placement == "above" then
        for _, view in pairs(self.views) do view.frame:Hide() end
        if not locked() and not self.native.Tracker.zoneDrag then
            self.aboveDeferred = nil
            self:RenderAbove()
        else
            self.aboveDeferred = true
            for _, view in ipairs(self.aboveViews or {}) do
                local p = view.overall and self.overall or self.current
                if p then paintValues(view, p) end
            end
        end
    elseif self.above then self.above:Hide() end
    if self.renderKey ~= key then self.renderKey = key; self:Queue() end
    -- Unsupported or not-yet-built native providers still suppress Questie fallback.
    return attached and true or false
end
