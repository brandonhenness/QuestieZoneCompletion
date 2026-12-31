-- Spoken measures the map's immediate children to find sibling tabs.
-- Keep outer tabs under the open panel so they never push that panel away.
local _, ns = ...
local Dock = {}
ns.ChainDock = Dock
local map, panel, page, edge, events
local windows, panelStyle, styleDirty = {}, nil, true
local story, storyTab, legacy, questLog
local heldStoryTab, lastEdge, lastRight, lastY, lastMode, lastOwner
local open, queued, started = false, false, false
local enabled, tagged
local chain = {name = "QuestieZoneCompletionChainTab", label = "Quest Chain",
    icon = [[Interface\Icons\INV_Misc_Book_09]], open = function() Dock:Toggle() end}
local places = {name = "QuestieZoneCompletionStoryTab", label = "Place Story",
    icon = [[Interface\Icons\INV_Misc_Map02]],
    open = function() SpokenPlaces:SetMapPanelCollapsed(false) end,
    close = function()
        if SpokenPlaces and SpokenPlaces.SetMapPanelCollapsed then SpokenPlaces:SetMapPanelCollapsed(true) end
    end}
local panels, owned = {chain, places}, {}
local watched = setmetatable({}, {__mode = "k"})

local function visible(frame)
    return frame and frame:IsVisible()
end

local function available()
    return ns.settings.chainTab and visible(map) and not (map.IsMaximized and map:IsMaximized())
end

local function queue()
    if queued or not started then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        Dock:Layout()
    end)
end

local function close()
    open = false
    Dock:Layout()
end

local function makeTab(entry)
    local tooltip = "Show " .. entry.label
    local ok, button = pcall(CreateFrame, "Frame", entry.name, UIParent, "LargeSideTabButtonTemplate")
    if ok and button and button.Icon and button.SetCustomOnMouseUpHandler then
        button.fillToInterior = true
        button.tooltipText = tooltip
        button.Icon:SetTexture(entry.icon)
        button:SetChecked(false)
        button:EnableMouse(true)
        button:SetCustomOnMouseUpHandler(function(_, key, inside)
            if (not key or key == "LeftButton") and inside ~= false then entry.open() end
        end)
    else
        if ok and button then button:Hide() end
        button = CreateFrame("Button", nil, UIParent)
        button:SetSize(40, 40)
        button:SetNormalTexture(entry.icon)
        button:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]], "ADD")
        local rim = button:CreateTexture(nil, "OVERLAY")
        rim:SetTexture([[Interface\Buttons\UI-Quickslot2]])
        rim:SetSize(74, 74)
        rim:SetPoint("CENTER")
        button:SetScript("OnClick", function() entry.open() end)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", GameTooltip_Hide)
    end
    button:HookScript("OnHide", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:Hide()
    owned[button] = true
    return button
end

local function parchmentPanel()
    local ok, frame = pcall(CreateFrame, "Frame", "QuestieZoneCompletionChainPanel", UIParent, "DefaultPanelFlatTemplate")
    local template = ok and frame and frame.SetTitle
    if template then
        frame:SetTitle("Quest Chain")
    else
        if ok and frame then frame:Hide() end
        frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        frame:SetBackdrop({bgFile = [[Interface\DialogFrame\UI-DialogBox-Background-Dark]],
            edgeFile = [[Interface\DialogFrame\UI-DialogBox-Border]], edgeSize = 24})
        local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -9)
        title:SetText("Quest Chain")
    end
    frame:Hide()
    local x = CreateFrame("Button", nil, frame, template and "UIPanelCloseButtonDefaultAnchors" or "UIPanelCloseButton")
    if not template then x:SetPoint("TOPRIGHT", -3, -3) end
    x:SetScript("OnClick", close)
    return frame
end

local function makePanel(style)
    local frame
    if style then
        frame = CreateFrame("Frame", nil, UIParent)
        frame:Hide()
        style:Panel(frame, close)
    else
        frame = parchmentPanel()
    end
    frame:EnableMouse(true)
    frame:SetWidth(360)
    local paper = CreateFrame("Frame", nil, frame)
    paper:SetPoint("TOPLEFT", 7, -25)
    paper:SetPoint("BOTTOMRIGHT", -5, 6)
    local content = ns.ChainPage.Create(paper, style)
    frame:HookScript("OnHide", function() content:Hide() end)
    return {frame = frame, page = content}
end

-- The two frames have different templates. Build each at most once and
-- transfer the current quest, search, history and scroll position on switch.
local function choosePanel()
    local style = ns.DaylightStyle
    if style and not style:Enabled() then style = nil end
    if panel and panelStyle == style then return end
    local window = windows[style or false]
    if not window then
        window = makePanel(style)
        windows[style or false] = window
    end
    if panel then
        panel:Hide()
        window.page.view, window.page.history = page.view, page.history
        window.page.selected, window.page.pinTime = page.selected, page.pinTime
    end
    panel, page, panelStyle = window.frame, window.page, style
    chain.frame, styleDirty = panel, true
end

function Dock:RefreshStyle()
    styleDirty = true
    queue()
end

local function hideTabs()
    for _, entry in ipairs(panels) do
        if entry.tab then entry.tab:Hide() end
    end
end

local function current()
    for _, entry in ipairs(panels) do
        if entry ~= chain and visible(entry.frame) then return entry end
    end
    if open then return chain end
end

-- A panel can open from its own controls as well as from this column.
local function activate(nextPanel)
    hideTabs()
    open = nextPanel == chain
    for _, entry in ipairs(panels) do
        if entry ~= nextPanel and visible(entry.frame) then entry.close() end
    end
    queue()
end

local layoutTabs
local function observePanel(entry, frame)
    entry.frame = frame
    frame:HookScript("OnShow", function()
        if not started or not available() then return end
        activate(entry)
        if entry == places then
            -- Show the outer tabs in the same frame as Spoken's panel.
            layoutTabs(nil, frame, GetCVar("InputDeviceInterfaceStyle") == "1", 30)
        end
    end)
    frame:HookScript("OnHide", queue)
    frame:HookScript("OnSizeChanged", queue)
end

-- Other addons keep ownership of their panel, anchors and close button.
-- Registration supplies a single native tab for both collapsed and open maps.
function Dock:RegisterPanel(spec)
    if type(spec) ~= "table" or not spec.frame or not spec.frame.HookScript
        or type(spec.label) ~= "string" or not spec.icon or type(spec.open) ~= "function"
        or type(spec.close) ~= "function" or (spec.available and type(spec.available) ~= "function") then
        return false
    end
    for _, entry in ipairs(panels) do
        if entry.frame == spec.frame then return false end
    end
    local entry = {label = spec.label, icon = spec.icon, open = spec.open,
        close = spec.close, available = spec.available}
    table.insert(panels, #panels, entry) -- Spoken's native toggle follows the column.
    observePanel(entry, spec.frame)
    if started and available() and visible(spec.frame) then activate(entry) end
    queue()
    return true
end

function chain.close()
    panel:Hide()
end

function places.available()
    return heldStoryTab and (not SpokenPlaces.Get or SpokenPlaces:Get("showMapPanel"))
        and (not SpokenPlaces.IsPartOn or SpokenPlaces:IsPartOn())
end

-- Spoken redraws its collapsed tab on map changes. Only hide a tab it
-- actually offered, and let Spoken decide whether to restore it on close.
local function holdStoryTab()
    local active = current()
    if available() and active and active ~= places and visible(storyTab)
        and SpokenPlaces and SpokenPlaces.RefreshPanel and SpokenPlaces.SetMapPanelCollapsed then
        heldStoryTab = true
        storyTab:Hide()
    end
end

local function releaseStoryTab()
    if not heldStoryTab then return end
    heldStoryTab = false
    SpokenPlaces:RefreshPanel()
end

local function mapBorder()
    if LeaMapsDB and LeaMapsDB.SimpleMapFrame ~= "Off" and map.ScrollContainer
        and C_AddOns and C_AddOns.IsAddOnLoaded("Leatrix_Maps") then
        edge = edge or CreateFrame("Frame", nil, map)
        edge:ClearAllPoints()
        edge:SetPoint("TOPLEFT", map.ScrollContainer, "TOPLEFT", -6, 23)
        local extra = visible(questLog) and map.questLogWidth or 0
        edge:SetPoint("BOTTOMRIGHT", map.ScrollContainer, "BOTTOMRIGHT", 6 + extra, -6)
        return edge
    end
    if visible(map.MiniBorderFrame) then return map.MiniBorderFrame end
    if visible(map.BorderFrame) then return map.BorderFrame end
    return map
end

-- Reserve room for existing tabs, even if their parent uses a different
-- scale. Only consider small controls hanging from the right edge.
local function column(border, gamepad)
    local right, top = border:GetRight(), border:GetTop()
    local y, reach = 30, 0
    if not right or not top then return y, reach end
    local function measure(child)
        if not child or owned[child] or child == panel then return end
        -- Discover other native buttons even when they first appear hidden.
        -- Never change another addon's anchors, parent or mouse handler.
        if child ~= storyTab and child.Icon and child.SetCustomOnMouseUpHandler and not watched[child] then
            watched[child] = true
            child:HookScript("OnShow", queue)
            child:HookScript("OnHide", queue)
            child:HookScript("OnSizeChanged", queue)
        end
        if not visible(child) then return end
        local left, bottom = child:GetLeft(), child:GetBottom()
        if not left or not bottom then return end
        local scale = child:GetEffectiveScale() / border:GetEffectiveScale()
        local width, height = child:GetWidth() * scale, child:GetHeight() * scale
        local offset, depth = left * scale - right, top - bottom * scale
        if width >= 24 and width <= 100 and height >= 24 and height <= 100
            and math.abs(offset) <= 12 and depth > 0 and depth <= border:GetHeight() + 12 then
            if child ~= storyTab or gamepad then y = math.max(y, depth + 3) end
            reach = math.max(reach, offset + width)
        end
    end
    for _, parent in ipairs({map, questLog or false, map.BorderFrame or false}) do
        if parent then
            for _, child in ipairs({parent:GetChildren()}) do measure(child) end
        end
    end
    -- UIParent children aren't included in Spoken's own map scan.
    if gamepad then measure(storyTab) end
    if visible(storyTab) then reach = math.max(reach, storyTab:GetWidth()) end
    return y, reach
end

local function followAlpha(frame)
    frame:SetAlpha(map:GetAlpha())
end

local function place(frame, gamepad, owner, scale)
    -- Forever gamepad navigation must not encounter addon buttons inside the map.
    local parent = gamepad and UIParent or owner or map
    if frame:GetParent() ~= parent then frame:SetParent(parent) end
    frame:SetScale((scale or 1) * map:GetEffectiveScale() / parent:GetEffectiveScale())
    frame:SetFrameStrata((owner or map):GetFrameStrata())
    frame:SetFrameLevel((owner or map):GetFrameLevel() + (owner and 1 or 10))
    frame:SetAlpha(gamepad and map:GetAlpha() or 1)
    frame:SetScript("OnUpdate", gamepad and followAlpha or nil)
end

-- Leave the separate addon's settings, log tags and dungeon window alone.
-- Suppress just its default map dock while our tab owns the same space.
local function hideDuplicate(frame)
    if available() and not (QuestChainSettings and QuestChainSettings.offset) then
        local _, relative = frame:GetPoint(1)
        if relative == map then frame:Hide() end
    end
end

local function observe()
    if QuestMapFrame and questLog ~= QuestMapFrame then
        questLog = QuestMapFrame
        questLog:HookScript("OnShow", queue)
        questLog:HookScript("OnHide", queue)
    end
    if SpokenPlacesPanelToggle and storyTab ~= SpokenPlacesPanelToggle then
        storyTab = SpokenPlacesPanelToggle
        storyTab:HookScript("OnShow", function()
            holdStoryTab()
            queue()
        end)
        storyTab:HookScript("OnHide", queue)
    end
    if SpokenPlacesPanel and story ~= SpokenPlacesPanel then
        story = SpokenPlacesPanel
        observePanel(places, story)
        -- Spoken sets this flag immediately before measuring map children.
        -- Waiting for OnShow would leave one frame of space for the old tabs.
        if hooksecurefunc and SpokenPlaces and type(SpokenPlaces.Set) == "function" then
            hooksecurefunc(SpokenPlaces, "Set", function(_, key, value)
                if key == "mapPanelCollapsed" and value == false and available() and not current() then
                    hideTabs()
                    queue() -- Restore the column even if Spoken can't open this map.
                end
            end)
        end
        -- While the chain is open both of Spoken's frames are hidden.
        -- Turning Places off then produces no visibility event.
        if hooksecurefunc and SpokenPlaces and SpokenPlaces.SetMapPanelShown then
            hooksecurefunc(SpokenPlaces, "SetMapPanelShown", queue)
        end
    end
    if QuestChainPanel and legacy ~= QuestChainPanel then
        legacy = QuestChainPanel
        legacy:HookScript("OnShow", hideDuplicate)
    end
end

-- If the panel fits but an extra column wouldn't, use the free edge below
-- or above it. Compare map, panel and screen coordinates in map units.
local function tabRow(owner, width)
    if not owner or not owner:GetRight() or not UIParent:GetRight() then return end
    local ui = UIParent:GetEffectiveScale() / map:GetEffectiveScale()
    local k = owner:GetEffectiveScale() / map:GetEffectiveScale()
    local room = UIParent:GetRight() * ui - owner:GetRight() * k
    if room >= width then return end
    local bottom = owner:GetBottom()
    if bottom and bottom * k >= width + 5 then return "TOPRIGHT", "BOTTOMRIGHT", -3 end
    if owner:GetTop() and UIParent:GetTop() * ui - owner:GetTop() * k >= width + 5 then
        return "BOTTOMRIGHT", "TOPRIGHT", 3
    end
end

-- Size the stack as a unit using the actual template dimensions.
layoutTabs = function(border, owner, gamepad, start)
    local tabs, height, width, size = {}, 0, 0, 0
    for _, entry in ipairs(panels) do
        if (not owner or entry.frame ~= owner) and (not entry.available or entry.available()) then
            entry.tab = entry.tab or makeTab(entry)
            tabs[#tabs + 1] = entry.tab
            height = height + entry.tab:GetHeight() + 3
            width = width + entry.tab:GetWidth() + 3
            size = math.max(size, entry.tab:GetWidth(), entry.tab:GetHeight())
        elseif entry.tab then
            entry.tab:Hide()
        end
    end
    if #tabs == 0 then return start end
    local anchor = owner or border
    local ratio = anchor:GetEffectiveScale() / map:GetEffectiveScale()
    local room = anchor:GetHeight() * ratio - start
    if not owner and visible(storyTab) and not gamepad then room = room - storyTab:GetHeight() - 3 end
    local point, relative, gap = tabRow(owner, size)
    local scale = math.min(1, point and anchor:GetWidth() * ratio / width or math.max(1, room) / height)
    local offset = point and 0 or start / scale
    for _, button in ipairs(tabs) do
        button:ClearAllPoints()
        place(button, gamepad, owner, scale)
        if point then
            button:SetPoint(point, anchor, relative, -offset, gap)
            offset = offset + button:GetWidth() + 3
        else
            button:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 0, -offset)
            offset = offset + button:GetHeight() + 3
        end
        button:Show()
    end
    return offset * scale
end

function Dock:Layout()
    if not map then return end
    observe()
    if not available() then
        hideTabs()
        if panel then panel:Hide() end
        if not ns.settings.chainTab then releaseStoryTab() end
        return
    end
    if visible(legacy) then hideDuplicate(legacy) end
    local active = current()
    if active ~= chain then
        open = false
        if panel then panel:Hide() end
    end
    if active and active ~= places then holdStoryTab() else releaseStoryTab() end
    local gamepad = GetCVar("InputDeviceInterfaceStyle") == "1"
    local border = mapBorder()
    local y, reach = column(border, gamepad)
    if active == chain then
        choosePanel()
        place(panel, gamepad)
        local width = math.max(340, math.min(520, story and story:GetWidth() or 360))
        panel:ClearAllPoints()
        panel:SetWidth(width)
        panel:SetPoint("TOPLEFT", border, "TOPRIGHT", reach + 2, 0)
        panel:SetPoint("BOTTOMLEFT", border, "BOTTOMRIGHT", reach + 2, 0)
        if panelStyle and (styleDirty or not visible(panel)) then
            panelStyle:Paint(panel, page)
            if page.visible then page.changed() end
            styleDirty = false
        end
        panel:Show()
        page:Show(width - 12)
    end
    local owner = active and active.frame
    local depth = layoutTabs(border, owner, gamepad, owner and 30 or y)
    -- Spoken can finish its deferred scan before a log resize moves the
    -- column. Remeasure once when its anchors or the input mode change.
    local moved = lastEdge ~= border or lastRight ~= border:GetRight() or lastY ~= depth
        or lastOwner ~= owner or lastMode ~= gamepad
    lastEdge, lastRight, lastY, lastOwner, lastMode = border, border:GetRight(), depth, owner, gamepad
    if moved and story and SpokenPlaces and SpokenPlaces.RefreshPanel then
        SpokenPlaces:RefreshPanel()
        queue() -- Recheck screen clearance after Spoken updates its anchors.
    end
end

function Dock:Toggle()
    if not ns.settings.chainTab then ns:Print("Enable the Quest Chain tab with /qzc chain on."); return end
    if not map then ns:Print("Open your world map to use Quest Chain."); return end
    if visible(panel) then close(); return end
    if not visible(map) and ToggleWorldMap and not InCombatLockdown() then ToggleWorldMap() end
    if not available() then ns:Print("Use Quest Chain with your world map open in windowed mode."); return end
    observe()
    activate(chain)
    self:Layout()
end

-- A quest menu action must leave an already open panel open.
function Dock:ShowQuest(id)
    if not ns.settings.chainTab then return end
    ns.ChainLog:Select(id)
    if not visible(panel) then self:Toggle() end
    -- A saved search can have the same underlying selection as this click.
    if visible(panel) and page.view and page.view.id ~= id then page:Update(id) end
end

function Dock:RefreshData()
    if not started then return end
    ns.ChainModel.invalidate()
    ns.ChainBrowse.invalidate()
    ns.ChainLog:Tags()
    if page and page.visible then page:Update() end
end

function Dock:ApplySettings()
    if not started then return end
    if ns.ChainData then ns.ChainData:connect() end
    if tagged ~= ns.settings.chainTags then
        tagged = ns.settings.chainTags
        ns.ChainLog:Tags()
    end
    if enabled ~= ns.settings.chainTab then
        enabled = ns.settings.chainTab
        if not enabled then open = false end
        self:Layout()
        if not enabled and visible(map) and QuestChain and QuestChain.refresh then
            QuestChain.refresh()
        end
    end
end

local function connect()
    if not started or not WorldMapFrame then return end
    if not map then
        map = WorldMapFrame
        map:HookScript("OnShow", queue)
        map:HookScript("OnSizeChanged", queue)
        map:HookScript("OnDragStop", queue)
        map:HookScript("OnHide", function()
            hideTabs()
            -- A hidden ancestor can suppress the panel's own OnHide.
            if page then page:Hide() end
            if panel then panel:Hide() end
        end)
    end
    observe()
    ns.ChainLog:Connect(map, function() return visible(panel) and page end)
    queue()
end

function Dock:Initialize()
    if events then return end
    events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_LOGIN", "ADDON_LOADED", "CVAR_UPDATE", "PLAYER_ENTERING_WORLD",
        "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, key)
        if event == "PLAYER_LOGIN" then
            enabled, tagged = ns.settings.chainTab, ns.settings.chainTags
            ns.ChainModel.init()
            started = true
            connect()
        elseif event == "CVAR_UPDATE" then
            if key and key:lower() == "inputdeviceinterfacestyle" then queue() end
        elseif event == "PLAYER_ENTERING_WORLD" or not map or key == "Spoken_Places"
            or key == "QuestChain" or key == "Questie" or (key and key:match("^Blizzard_")) then
            connect()
        elseif visible(map) then
            queue()
        end
    end)
end
