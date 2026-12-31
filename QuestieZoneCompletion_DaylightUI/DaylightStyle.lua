-- Only the optional companion knows how to draw a DaylightUI window.
-- All navigation, filtering and quest data stay in the shared chain page.
local owner = ...
local ns, dui = _G.QuestieZoneCompletion, _G.DaylightUI
local api = type(dui) == "table" and dui.API
if not ns or not ns.ChainDock or type(api) ~= "table" or api.major ~= 1
    or type(api.For) ~= "function" then return end
local plugin = dui.Plugins and dui.Plugins.list and dui.Plugins.list[owner]
if plugin and plugin.off then return end
local me = api.For(owner)
if type(me) ~= "table" then return end

-- The tracker can use this action even with the stock quest log.
if type(me.AddQuestMenu) == "function" then
    local function available(quest)
        local id = quest and quest.questID
        return ns.settings and ns.settings.chainTab and type(id) == "number"
            and not (issecretvalue and issecretvalue(id)) and ns.ChainModel.DB[id] ~= nil or false
    end
    me.AddQuestMenu("showChain", {
        label = "Show Quest Chain", show = available,
        onClick = function(quest)
            if available(quest) then ns.ChainDock:ShowQuest(quest.questID) end
        end,
    })
end

for _, name in ipairs({"Skin", "Text", "Button", "Input", "Close", "Colors", "Accent"}) do
    if type(api[name]) ~= "function" then return end
end

local Style = {}
ns.DaylightStyle = Style

function Style:Enabled()
    return ns.DaylightJournal and ns.DaylightJournal:IsActive()
end

local function text(parent, size, justify)
    local label = api.Text(parent, size, justify or "LEFT")
    label:SetWordWrap(false)
    return label
end

function Style:Panel(frame, close)
    self.caption = text(frame, "body", "CENTER")
    self.caption:SetPoint("TOP", 0, -9)
    self.caption:SetText("Quest Chain")
    local x = api.Close(frame, close, 22)
    x:SetPoint("TOPRIGHT", -6, -5)
    local edge = frame:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPLEFT", 12, -31)
    edge:SetPoint("TOPRIGHT", -12, -31)
    edge:SetHeight(1)
    edge:SetColorTexture(1, 1, 1, 0.10)
end

function Style:Heading(page)
    page.title = text(page.frame, "title")
    page.sub = text(page.frame, "small")
    local edge = page.toolbar:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("BOTTOMLEFT", 11, 14)
    edge:SetPoint("BOTTOMRIGHT", -11, 14)
    edge:SetHeight(1)
    edge:SetColorTexture(1, 1, 1, 0.10)
    local rule = page.frame:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT", page.toolbar, "BOTTOMLEFT", 22, -49)
    rule:SetPoint("TOPRIGHT", page.toolbar, "BOTTOMRIGHT", -22, -49)
    rule:SetHeight(1)
    rule:SetColorTexture(1, 1, 1, 0.10)
end

function Style:Button(parent, label, width)
    local button = api.Button(parent, label, 22)
    button:SetWidth(width)
    return button
end

local icons = {browse = "ui-search.png", log = "ui-micro-quests.png", done = "ui-check.png", tips = "ui-micro-help.png"}
function Style:ActionIcon(key)
    if api.Media then return api.Media(icons[key]) end
end

function Style:Checkbox(box, square, tick)
    square:SetAllPoints()
    square:SetColorTexture(1, 1, 1, 0.45)
    local fill = box:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.04, 0.04, 0.04, 0.95)
    tick:SetAllPoints()
    tick:SetTexture(self:ActionIcon("done") or [[Interface\RaidFrame\ReadyCheck-Ready]])
end

function Style:Search(parent, hint, change)
    return api.Input(parent, {search = true, hint = hint, onChange = change})
end

function Style:DetailLabel(parent)
    local label = api.Text(parent, "body", "LEFT")
    label:SetWordWrap(true)
    return label
end

local function code(rgb)
    local function byte(v) return math.floor(255 * math.max(0, math.min(1, v)) + 0.5) end
    return ("|cff%02x%02x%02x"):format(byte(rgb[1]), byte(rgb[2]), byte(rgb[3]))
end

local function paintRow(self, row)
    row.wash:SetColorTexture(1, 1, 1, 0.09)
    local c = self.link
    row.active:SetColorTexture(c[1], c[2], c[3], 0.17)
    row.note:SetTextColor(unpack(self.dim))
    row.right:SetTextColor(unpack(self.dim))
end

function Style:Row(row)
    row.name = text(row, "body")
    row.note = text(row, "small")
    row.right = text(row, "small", "RIGHT")
    paintRow(self, row)
end

-- Repaint existing widgets when the player switches profiles or accents.
function Style:Paint(frame, page)
    local opacity = api.GetSetting and api.GetSetting("Quests", "journalOpacity")
    api.Skin(frame, {bgAlpha = type(opacity) == "number" and opacity or 0.94})
    local colors = api.Colors()
    self.ink, self.dim = colors.TEXT, colors.LABEL
    self.link, self.green = {api.Accent()}, colors.GOOD
    self.linkCode, self.headingCode, self.goodCode = code(self.link), code(colors.VALUE), code(self.green)
    self.caption:SetTextColor(unpack(colors.VALUE))
    page.title:SetTextColor(unpack(colors.TITLE or colors.VALUE))
    page.sub:SetTextColor(unpack(self.dim))
    page.slider:GetThumbTexture():SetVertexColor(unpack(self.link))
    for _, row in ipairs(page.rows) do paintRow(self, row) end
end

if type(me.On) == "function" then
    local function refresh() ns.ChainDock:RefreshStyle() end
    me.On("StyleChanged", refresh)
    me.On("SettingChanged", function(scope)
        if scope == "Quests" then refresh() end
    end)
end
ns.ChainDock:RefreshStyle()
