-- Quest links, reward previews and location actions adapted from QuestChain
-- 1.0.7 by Tom (ridasak), GPL-3.0, https://www.curseforge.com/wow/addons/questchain
-- Reworked for Questie Zone Completion's scrollable parchment, 2026-12-30.
local _, ns = ...
local M = ns.ChainModel
local K, Info = M.K, M.Info
local D = {}
ns.ChainDetails = D

local function insertLink(link)
    if not link or (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) then return end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

function D.linkQuest(id)
    -- Some versions of GetQuestLink take a log index. Never link another quest.
    for _, getter in pairs({ C_QuestLog and C_QuestLog.GetQuestLink, GetQuestLink }) do
        local ok, link = pcall(getter, id)
        if ok and type(link) == "string" and link:find("|Hquest:" .. id .. ":", 1, true) then
            return insertLink(link)
        end
    end
    local q = M.DB[id]
    if not q then return end
    -- Questie recognizes this text even for a quest outside the player's log.
    local level = q[K.LEVEL] > 0 and ("[%d] "):format(q[K.LEVEL]) or ""
    insertLink(("[%s%s (%d)]"):format(level, q[K.NAME], id))
end

local function itemInfo(id)
    local get = C_Item and C_Item.GetItemInfo or GetItemInfo
    if get then return get(id) end
end

local function whenLoaded(id, callback)
    if Item and Item.CreateFromItemID then
        local item = Item:CreateFromItemID(id)
        if item and item.ContinueOnItemLoad then item:ContinueOnItemLoad(callback) end
    end
end

function D.linkItem(id)
    local _, link = itemInfo(id)
    if link then return insertLink(link) end
    whenLoaded(id, function()
        local _, loaded = itemInfo(id)
        insertLink(loaded)
    end)
end

local requested = {}
function D.itemName(id, onChanged)
    local item = M.ITEMS[id]
    local name = item and item[K.I_NAME] or itemInfo(id)
    if name then return name end
    if onChanged and not requested[id] then
        requested[id] = true
        whenLoaded(id, function()
            if itemInfo(id) then C_Timer.After(0, onChanged) end
        end)
    end
    return "Item #" .. id
end

function D.itemIcon(id)
    local get = C_Item and C_Item.GetItemIconByID or GetItemIcon
    return get and get(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- The tooltip and the expanded step use the same facts. Keep their roles
-- separate so a wrapped paragraph never has to share a line with a label.
local function describe(id, state, inLog)
    ns.ChainData:details(id)
    local q = M.DB[id]
    local data = {objective = M.objectiveText(q), facts = {}, rewards = {}}
    local function fact(text)
        if text and text ~= "" then table.insert(data.facts, text) end
    end
    if state == "turnin" or state == "inlog" then
        data.status = Info.onItLine(id, state, inLog)
        data.progress = Info.progress(id, inLog)
        if inLog and inLog[id] and inLog[id].failed then
            data.notice = "Abandon this quest and take it again."
        end
    elseif state == "done" then
        data.status = "|cff70dc80Completed|r"
    elseif state == "inchain" then
        data.status = "|cffffd100Chain in progress|r"
    elseif state == "available" then
        if Info.logFull(inLog) then
            data.notice = "|cffff8080Your quest log is full.|r"
        elseif M.Req.unsure(id, inLog) then
            data.notice = "Some requirements could not be verified."
        elseif not Info.ITEM[id] and q[K.GIVER] ~= "" then
            data.status = "|cff70dc80Available to pick up|r"
        end
    else
        data.notice = M.blockerLine(id, state, inLog)
    end
    fact(Info.sideTag(id))
    fact(Info.dungeonTag(id))
    if Info.ITEM[id] then
        fact("|cffffd100Use the item|r " .. Info.ITEM[id])
    elseif q[K.GIVER] == "" and state ~= "done" and state ~= "inlog" and state ~= "turnin" then
        fact("Quest giver unknown")
    end
    data.requirements = M.Req.lines(id, state, inLog)
    if state ~= "turnin" then
        fact(Info.mobLevels(id))
        local drop = Info.dropText(id)
        if drop then fact("|cffffd100Drop chance|r  " .. drop) end
    end
    if (q[K.XP] or 0) > 0 then
        data.rewards[1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(q[K.XP]) or q[K.XP]) .. " XP"
    end
    data.rewards[#data.rewards + 1] = M.money(ns.ChainRewards.money(id))
    data.rep = Info.repText(id)
    return data
end

local function eachReward(id, visit)
    local q, best = M.DB[id], M.bestFor(id)
    for _, key in ipairs({ K.CHOICE, K.GIVEN, K.POSSIBLE }) do
        local items = q[key] or {}
        local label = key == K.POSSIBLE and "Possible rewards"
            or key == K.CHOICE and #items > 1 and "Choose one" or "Guaranteed"
        for i, itemID in ipairs(items) do
            local item = M.ITEMS[itemID]
            visit(itemID, i == 1 and label, item and item[K.I_SHORT] or "", best == itemID)
        end
    end
end

local tipOwner, modifiers
local previews = {}
local function hidePreviews()
    for _, tip in ipairs(previews) do tip:Hide() end
    if modifiers then modifiers:UnregisterEvent("MODIFIER_STATE_CHANGED") end
end

function D.leave()
    hidePreviews()
    if tipOwner and GameTooltip:IsOwned(tipOwner) then GameTooltip:Hide() end
    tipOwner = nil
end

local function beginTip(owner)
    hidePreviews()
    tipOwner = owner
    -- The panel normally sits against the right screen edge.
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
end

function D.hover(owner, id, state, inLog, hint, groupLines)
    local q = M.DB[id]
    if not q then return end
    beginTip(owner)
    GameTooltip:AddLine(q[K.NAME] .. "  " .. M.levelTag(q[K.LEVEL]), 1, 0.82, 0, true)
    local data = describe(id, state, inLog)
    local function add(text)
        if text and text ~= "" then GameTooltip:AddLine(text, 1, 1, 1, true) end
    end
    add(data.status or data.notice)
    for _, line in ipairs(data.progress or {}) do add(line) end
    add(data.objective)
    for _, line in ipairs(data.facts) do add(line) end
    if data.requirements then
        add("|cffffd100Requirements|r")
        for _, line in ipairs(data.requirements) do add(line) end
    end
    if #data.rewards > 0 then add("|cffffd100Rewards|r  " .. table.concat(data.rewards, "    ")) end
    add(data.rep)
    eachReward(id, function(itemID, label, stats, best)
        if label then GameTooltip:AddLine(label, 1, 0.82, 0) end
        local item = M.ITEMS[itemID]
        local quality = item and item[K.I_QUALITY]
        local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        local name = D.itemName(itemID) .. (best and " |cffffd100*|r" or "")
        GameTooltip:AddDoubleLine(name, stats, color and color.r or 1, color and color.g or 1,
            color and color.b or 1, 0.8, 0.8, 0.8)
    end)
    if M.bestFor(id) then GameTooltip:AddLine("* Suggested for your class", 1, 0.82, 0) end
    for _, line in ipairs(groupLines or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
    local action = inLog[id] and "Click to open the quest in your log and on the map."
        or "Click to see details and the starting area."
    GameTooltip:AddLine(hint or (action .. " Shift-click to link in chat."), 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
end

-- Preview the rest of a quest's gear only when there's room on the left.
-- While Shift is held, that space belongs to Blizzard's equipment comparison.
local function previewGear(id, first)
    local previous, count = GameTooltip, 0
    eachReward(id, function(itemID)
        local item = M.ITEMS[itemID]
        local kind = item and item[K.I_KIND]
        if itemID == first or (kind ~= "A" and kind ~= "W") or count >= 3
            or (previous:GetLeft() or 0) < 260 then return end
        count = count + 1
        local tip = previews[count]
        if not tip then
            tip = CreateFrame("GameTooltip", "QuestieZoneCompletionItemTip" .. count, UIParent, "GameTooltipTemplate")
            previews[count] = tip
        end
        tip:SetOwner(GameTooltip, "ANCHOR_NONE")
        tip:ClearAllPoints()
        tip:SetPoint("TOPRIGHT", previous, "TOPLEFT", -2, 0)
        tip:SetItemByID(itemID)
        tip:Show()
        previous = tip
    end)
end

function D.showItem(owner, itemID, questID)
    beginTip(owner)
    GameTooltip:SetItemByID(itemID)
    GameTooltip:AddLine("Hold Shift to compare. Shift-click to link in chat.", 0.75, 0.75, 0.75, true)
    GameTooltip:Show()
    if not modifiers then
        modifiers = CreateFrame("Frame")
        GameTooltip:HookScript("OnHide", hidePreviews)
    end
    modifiers:SetScript("OnEvent", function(_, _, key)
        if (key == "LSHIFT" or key == "RSHIFT") and GameTooltip:IsOwned(owner) then
            D.showItem(owner, itemID, questID)
        end
    end)
    modifiers:RegisterEvent("MODIFIER_STATE_CHANGED")
    if IsShiftKeyDown() then
        if GameTooltip_ShowCompareItem then pcall(GameTooltip_ShowCompareItem, GameTooltip) end
    elseif questID and M.DB[questID] then
        previewGear(questID, itemID)
    end
end

-- Prefer the character's installed Forever maps. The first map tree can be
-- empty during load, so leave a missing name retryable on the next click.
local maps = {}
local function mapFor(zone)
    if not zone or zone == "" then return end
    if maps[zone] then return maps[zone] end
    local adapter = ns.Adapter
    if adapter and adapter.ZoneMapID then maps[zone] = adapter:ZoneMapID(zone) end
    if not maps[zone] and C_Map and C_Map.GetMapChildrenInfo then
        local kind = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
        for _, map in ipairs(C_Map.GetMapChildrenInfo(947, kind, true) or {}) do
            if map.name and map.mapID and map.mapID > 0 and not maps[map.name] then maps[map.name] = map.mapID end
        end
    end
    return maps[zone]
end

-- A pickup has no quest-log POI to flash. Mark it briefly, even when the
-- map is already on that zone, without changing the player's waypoint.
local preview
function D.clearPreview()
    if preview then preview:Hide() end
end

local function updatePreview(pin, elapsed)
    pin.age = pin.age + elapsed
    if pin.age >= 5 then pin:Hide(); return end
    local canvas, map = pin:GetParent(), WorldMapFrame:GetMapID()
    local x, y = pin.x, pin.y
    if map ~= pin.map then
        if pin.u and OpenMapAPI and OpenMapAPI.MapFromWorld and OpenMapAPI.IsStitched() then
            x, y = OpenMapAPI.MapFromWorld(map, pin.u, pin.v)
        else
            x = nil
        end
    end
    if not x or not y then
        if pin.age > 0.3 then pin:Hide() else pin:SetAlpha(0) end
        return
    end
    local scale = WorldMapFrame:GetEffectiveScale() / canvas:GetEffectiveScale()
    pin:SetScale(scale)
    pin:SetPoint("CENTER", canvas, "TOPLEFT", x * canvas:GetWidth() / scale, -y * canvas:GetHeight() / scale)
    pin:SetAlpha(math.min(1, 5 - pin.age))
end

local function markPickup(map, x, y, name)
    if type(x) ~= "number" or type(y) ~= "number" then return end
    x, y = x / 100, y / 100
    local api = OpenMapAPI
    local u, v
    if api and api.IsStitched and api.IsStitched() and api.WorldFromMap then
        u, v = api.WorldFromMap(map, x, y)
        if u and v and api.ShowWorld then api.ShowWorld(u, v) end
    end
    local canvas = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
    if not canvas or not WorldMapFrame.GetMapID then return end
    if not preview then
        preview = CreateFrame("Frame", nil, canvas)
        preview:SetSize(42, 42)
        local ring = preview:CreateTexture(nil, "ARTWORK")
        ring:SetTexture([[Interface\Minimap\Ping\ping5]])
        -- The minimap ping is drawn on black. Add only its bright marks to the map.
        ring:SetBlendMode("ADD")
        ring:SetAllPoints()
        preview.label = preview:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        preview.label:SetPoint("BOTTOM", preview, "TOP", 0, -2)
        preview:SetScript("OnUpdate", updatePreview)
    end
    local top = u and api.ArtTopLevel and api.ArtTopLevel() or 0
    local levels = WorldMapFrame.pinFrameLevelsManager
    local poi = type(levels) == "table" and type(levels.definitions) == "table" and levels.definitions.PIN_FRAME_LEVEL_AREA_POI
    local poiLevel = type(poi) == "table" and poi.startLevel or 0
    preview:SetFrameLevel(math.max(canvas:GetFrameLevel() + 100, top + 5, poiLevel + 5))
    preview.label:SetText(name)
    preview.map, preview.x, preview.y, preview.age = map, x, y, 0
    preview.u, preview.v = u, v
    preview:Show()
    updatePreview(preview, 0)
end

local function openMap(map)
    if not map then return false end
    if C_Map and C_Map.OpenWorldMap then
        local ok, result = pcall(C_Map.OpenWorldMap, map)
        return ok and result ~= false
    elseif WorldMapFrame and WorldMapFrame.SetMapID then
        return pcall(WorldMapFrame.SetMapID, WorldMapFrame, map)
    end
    return false
end

-- Looking at a step should not create a waypoint or replace the player's
-- tracked destination. Use the client's quest map for an accepted quest.
function D.showArea(id, entry)
    if InCombatLockdown and InCombatLockdown() then return end
    D.clearPreview()
    local function mapID(fn)
        if not fn then return end
        local ok, value = pcall(fn, id)
        if ok and type(value) == "number" and value > 0 then return value end
    end
    if entry then
        local map = mapID(GetQuestUiMapID) or mapID(C_QuestLog and C_QuestLog.GetNextWaypoint)
        if openMap(map) then return true end
        local adapter = ns.Adapter
        if adapter and adapter.ShowQuestOnMap and adapter:ShowQuestOnMap(id) then return true end
    end
    local q = M.DB[id]
    if not q then return end
    local zone = entry and entry.complete and q[K.FZONE] or q[K.ZONE]
    local entrance = M.Entrance[zone]
    local map = mapFor(entrance and entrance[1] or zone)
    if not openMap(map) then return false end
    if not entry then
        if entrance then markPickup(map, entrance[2], entrance[3], zone)
        else markPickup(map, q[K.X], q[K.Y], q[K.GIVER]) end
    end
    return true
end

local function goTo(button)
    local map, x, y = mapFor(button.zone), button.x, button.y
    if not map then
        print("|cffffd100Questie Zone Completion|r  Couldn't find a map for " .. button.zone .. ".")
        return
    end
    if InCombatLockdown and InCombatLockdown() then return end
    D.clearPreview()
    openMap(map)
    if not x or not y then return end
    x, y = x / 100, y / 100
    if TomTom and TomTom.AddWaypoint then
        local ok, pin = pcall(TomTom.AddWaypoint, TomTom, map, x, y,
            { title = button.target, persistent = false, minimap = true, world = true, crazy = true })
        if ok and pin then return end
    end
    if C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
        and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(map)) then
        local ok, set = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, x, y))
        if ok and set ~= false then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
            return
        end
    end
    print("|cffffd100Questie Zone Completion|r  Can't place a waypoint in " .. button.zone .. ".")
end

local function ink(text)
    -- Strip tooltip colors, keeping texture/atlas markup intact on parchment.
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function label(parent, font, style)
    local text
    if style then
        text = style:DetailLabel(parent)
    else
        text = parent:CreateFontString(nil, "ARTWORK", font)
        if font == "QuestTitleFont" then text:SetFont(QuestTitleFont:GetFont(), 15, "") end
        text:SetTextColor(0.24, 0.14, 0.06)
        text:SetShadowColor(0, 0, 0, 0)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
    end
    text:SetSpacing(2)
    return text
end

local card, cards = nil, {}
local function action(index, y, text, itemID)
    local button = card.buttons[index]
    if not button then
        button = CreateFrame("Button", nil, card)
        card.buttons[index] = button
        local highlight = button:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        if card.style then highlight:SetColorTexture(1, 1, 1, 0.09)
        else highlight:SetColorTexture(0.43, 0.20, 0.04, 0.12) end
        button.label = label(button, "GameFontNormal", card.style)
        button:SetScript("OnEnter", function(self)
            if self.itemID then return D.showItem(self, self.itemID) end
            if not self.zone then return end
            beginTip(self)
            GameTooltip:AddLine(self.target, 1, 0.82, 0)
            GameTooltip:AddLine(M.place(self.zone, self.x, self.y), 1, 1, 1)
            GameTooltip:AddLine(self.x and self.y and "Click to set a waypoint and show the map."
                or "Click to show this zone on the map.", 0.75, 0.75, 0.75, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", D.leave)
        button:SetScript("OnHide", function(self) if self == tipOwner then D.leave() end end)
        button:SetScript("OnClick", function(self)
            if self.itemID then
                if IsShiftKeyDown() then return D.linkItem(self.itemID) end
                local _, link = itemInfo(self.itemID)
                if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
            elseif self.zone then
                goTo(self)
            end
        end)
    end
    button.itemID, button.zone = itemID, nil
    button:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -y)
    button:SetWidth(card:GetWidth() - 16)
    button.label:SetWidth(button:GetWidth() - 6)
    button.label:SetPoint("LEFT", 3, 0)
    if card.style then button.label:SetTextColor(unpack(card.style.ink)) end
    button.label:SetText(text)
    button:SetHeight(math.max(22, button.label:GetStringHeight() + 6))
    button:Show()
    return y + button:GetHeight(), button
end

function D.expand(parent, top, width, id, state, inLog, onChanged, style)
    local q = M.DB[id]
    if not q then D.hide() return 0 end
    card = cards[style or false]
    if not card then
        card = CreateFrame("Frame", nil, parent)
        cards[style or false], card.style = card, style
        card.buttons, card.labels = {}, {}
        local wash = card:CreateTexture(nil, "BACKGROUND")
        wash:SetAllPoints()
        if style then wash:SetColorTexture(1, 1, 1, 0.045)
        else wash:SetColorTexture(0.45, 0.22, 0.05, 0.08) end
    elseif card:GetParent() ~= parent then
        card:SetParent(parent)
    end
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -top)
    card:SetWidth(width)
    for _, text in pairs(card.labels) do text:Hide() end
    local data = describe(id, state, inLog)
    local link = style and style.linkCode or "|cff801f0a"
    local section = style and style.headingCode or "|cff462309"
    local good = style and style.goodCode or "|cff20551c"
    local bodyFont = QuestFont and "QuestFont" or "GameFontNormal"
    local titleFont = QuestTitleFont and "QuestTitleFont" or "GameFontNormalLarge"
    local padding = 10
    local y, n = padding, 0
    -- Reuse a label for each role. Measure after setting the current width
    -- so changes to text, font or window size also move everything below it.
    local function write(key, text, face, gap)
        local fs = card.labels[key]
        if not fs then
            fs = label(card, face, style)
            card.labels[key] = fs
        end
        if y > padding then y = y + gap end
        fs:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -y)
        fs:SetWidth(width - 24)
        if style then fs:SetTextColor(unpack(style.ink)) end
        fs:SetText(text)
        fs:Show()
        y = y + math.ceil(fs:GetStringHeight())
    end
    local function heading(title)
        write(title, section .. title .. "|r", titleFont, 11)
    end
    local function lines(key, values)
        local text = ink(table.concat(values, "\n")):gsub("^ +", ""):gsub("\n +", "\n")
        write(key, text, bodyFont, 4)
    end
    -- The step itself carries the status. Only add information the row
    -- doesn't already give, such as a missing prerequisite or a full log.
    if data.notice then
        write("notice", link .. ink(data.notice) .. "|r", "GameFontNormal", 0)
    elseif state == "available" and data.status then
        write("notice", good .. ink(data.status) .. "|r", "GameFontNormal", 0)
    end
    if data.progress then
        heading("Objectives")
        lines("progress", data.progress)
    end
    if data.objective ~= "" then
        heading(data.progress and "Description" or "Objective")
        write("body", ink(data.objective), bodyFont, 4)
    end
    if #data.facts > 0 then
        write("facts", ink(table.concat(data.facts, "\n")), "GameFontNormalSmall", 6)
    end
    if data.requirements then
        heading("Requirements")
        lines("requirements", data.requirements)
    end
    local function location(kind, npc, zone, x, yCoord)
        if not npc or npc == "" then return end
        if n == 0 then
            heading("Locations")
            y = y + 2
        end
        local entrance = not (x and yCoord) and M.Entrance[zone]
        local text = kind .. "  " .. link .. npc .. "|r  " .. M.place(zone, x, yCoord)
        if entrance then text = text .. " (entrance)" end
        n = n + 1
        local button
        y, button = action(n, y, text)
        if entrance then
            button.target = zone .. " entrance"
            button.zone, button.x, button.y = unpack(entrance)
        else
            button.target, button.zone, button.x, button.y = npc, zone ~= "" and zone or nil, x, yCoord
        end
    end
    local same = q[K.GIVER] == q[K.FINISH] and q[K.ZONE] == q[K.FZONE]
        and q[K.X] == q[K.FX] and q[K.Y] == q[K.FY]
    location(same and "Start and finish" or "Start", q[K.GIVER], q[K.ZONE], q[K.X], q[K.Y])
    if not same then location("Finish", q[K.FINISH], q[K.FZONE], q[K.FX], q[K.FY]) end
    local hasItems = (q[K.CHOICE] and q[K.CHOICE][1]) or (q[K.GIVEN] and q[K.GIVEN][1])
        or (q[K.POSSIBLE] and q[K.POSSIBLE][1])
    if #data.rewards > 0 or data.rep or hasItems then
        heading("Rewards")
        if #data.rewards > 0 then write("rewards", ink(table.concat(data.rewards, "    ")), bodyFont, 4) end
        if data.rep then write("rep", ink(data.rep), "GameFontNormalSmall", 4) end
    end
    eachReward(id, function(itemID, group, stats, best)
        if group then y = y + 4 end
        n = n + 1
        local text = group and (section .. group .. "|r\n") or ""
        text = text .. ("|T%s:18:18|t %s%s|r"):format(D.itemIcon(itemID), link, D.itemName(itemID, onChanged))
        if best then text = text .. "  " .. good .. "Class pick|r" end
        if stats ~= "" then text = text .. "  " .. stats end
        y = action(n, y, text, itemID)
    end)
    for i = n + 1, #card.buttons do card.buttons[i]:Hide() end
    if y == padding then card:Hide() return 0 end
    card:SetHeight(y + padding)
    card:Show()
    return y + padding
end

function D.hide()
    if card then card:Hide() end
end
