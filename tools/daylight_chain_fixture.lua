-- Run from the root of an unmodified DaylightUI checkout, with QZC path as arg[1].
local root = assert(arg[1]):gsub("\\","/")
package.path = "tests/?.lua;" .. package.path
local stub = require("stub")
local protected = xpcall
function xpcall(fn, handler, ...)
    local args, n = {...}, select("#", ...)
    return protected(function() return fn(unpack(args, 1, n)) end, handler)
end
local world
local dui = stub.Load({quests=true,login=false,before=function()
    if stub.realMethods and not stub.realMethods.SetMovable then stub.realMethods = nil end
    world = require("questworld")
    world.world({zone="Feralas",map=true,quests={
        world.quest(3909,"The Videre Elixir",{zone="Feralas",level=52}),
        world.quest(3912,"Meet at the Grave",{zone="Feralas",level=52}),
    }})()
end})
local addon, companion = "QuestieZoneCompletion", "QuestieZoneCompletion_DaylightUI"
local folder = root .. "/" .. companion .. "/"
local metadata = {}
for line in io.lines(folder .. companion .. ".toc") do
    local field, value = line:match("^##%s*([^:]+):%s*(.-)%s*$")
    if field then metadata[field] = value end
end
stub.addonMeta[companion] = metadata
for _, name in ipairs({"DaylightUI", addon, companion}) do
    stub.installedAddOns[name], stub.loadedAddOns[name] = true, true
end
local done = {[3844]=true,[3845]=true,[3908]=true}
C_QuestLog.IsQuestFlaggedCompleted=function(id) return done[id] end
function UnitLevel() return 52 end
function UnitClass() return "Rogue","ROGUE",4 end
function UnitRace() return "Human","Human",1 end
function UnitFactionGroup() return "Alliance" end
if not GetCVar then function GetCVar() return "0" end end
if not IsShiftKeyDown then function IsShiftKeyDown() return false end end
-- The WoW Slider:SetThumbTexture and constrained height are not modeled by stub.
local create = CreateFrame
function CreateFrame(kind, ...)
    local f = create(kind, ...)
    if select(3,...)=="LargeSideTabButtonTemplate" then
        f.Icon=f:CreateTexture()
        f:SetSize(48,48)
        function f:SetCustomOnMouseUpHandler(cb) self.press=cb end
    elseif select(3,...)=="SearchBoxTemplate" then
        f.Instructions=f:CreateFontString()
    end
    if kind=="Slider" then
        local thumb
        function f:SetThumbTexture(id)
            thumb = thumb or self:CreateTexture()
            thumb:SetTexture(id)
        end
        function f:GetThumbTexture() return thumb end
    end
    return f
end
WorldMapFrame:SetSize(1000,620)
WorldMapFrame.BorderFrame=false
WorldMapFrame.MiniBorderFrame=false
QuestMapFrame.DetailsFrame=CreateFrame("Frame",nil,QuestMapFrame)
QuestMapFrame.DetailsFrame:Hide()
WorldMapFrame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",10,-20)
local function noop() end
local ns = {Adapter={QuestParty=noop,TrackerFocus=noop,ObserveTrackerFocus=noop},RequestRefresh=noop}
function ns:Print(msg) error(msg) end
for _, name in ipairs({"Config","ChainHints","ChainSupplement","ChainRewards","ChainLocations",
    "ChainData","ChainModel","ChainBrowse","ChainDetails","ChainPage","ChainLog","ChainDock"}) do
    assert(loadfile(root.."/"..name..".lua"))(addon,ns)
end
local lib, loader = dofile(root .. "/tests/chain_fixture.lua")(nil, nil, nil, 1024)
QuestieLoader = loader
assert(ns.ChainData:initialize(lib, true))
ns.settings = ns.Config.Initialize()
_G[addon] = ns
local styled, plain
local createPage = ns.ChainPage.Create
ns.ChainPage.Create = function(frame, style)
    local page = createPage(frame, style)
    page.scroll:SetHeight(419)
    if style then styled=page else plain=page end
    return page
end
ns.ChainDock:Initialize()
local private = {}
for _, name in ipairs({"DaylightIntegration","DaylightSettings","DaylightJournal","DaylightStyle"}) do
    assert(loadfile(folder..name..".lua"))(companion,private)
end
local function flush()
    stub.RunTimers()
    assert(not stub.errors[1], stub.errors[1])
end
stub.FireEvent("PLAYER_LOGIN")
dui.Fade.SkipIntro()
dui:Set("general","motion",false)
dui:Set("Quests","journal",true)
flush()
world.ShowLog(true)
flush()
stub.measure=function(fs)
    local s = fs:GetText():gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    return #s*7, math.max(1,math.ceil(#s*7/math.max(1,fs:GetWidth() or 400)))*14
end
assert(ns.DaylightStyle:Enabled(), "Style not enabled")
local journal = dui:GetModule("Quests").ns.Journal
assert(ns.DaylightJournal:Visible(),"Journal hidden")
journal.ShowQuest(3909, true)
flush()
assert(ns.ChainLog:Selection()==3909,"Journal focus")
ns.ChainDock:Toggle()
flush()
local p = assert(styled, "No theme")
assert(p.visible and p.frame:IsVisible() and not plain)
local function eq(actual,expected,key)
    if actual~=expected then error((key or "value").." expected "..tostring(expected)..", got "..tostring(actual),2) end
end
local function find(k,v)
    for _, row in ipairs(p.rows) do
        if row:IsShown() and row.line[k]==v then return row end
    end
    error("No displayed row for "..k.."="..tostring(v))
end
local function click(b)
    assert(b:IsVisible(),"Widget hidden")
    b:Click()
    flush()
end
local function typeText(s)
    p.search:SetFocus()
    p.search:SetText(s)
    p.search:GetScript("OnTextChanged")(p.search,true)
    flush()
    eq(p.view.options.query,s,"query")
end
eq(ns.DaylightStyle.caption:GetText(),"Quest Chain")
eq(p.title:GetText(),"The Videre Elixir")
assert(p.sub:GetText():match("^3 of 13 complete"))
assert(find("id",3909).active:IsShown())
local panel = p.frame:GetParent()
assert(dui.Style.GetShell(panel),"Missing themed skin")
local function colorMatch(font,expected)
    local r,g,b = font:GetTextColor()
    assert(r==expected[1] and g==expected[2] and b==expected[3], "Unexpected font color")
end
colorMatch(p.title,dui.API.Colors().TITLE or dui.API.Colors().VALUE)
colorMatch(p.sub,dui.API.Colors().LABEL)
colorMatch(find("id",3909).name,{dui.API.Accent()})
colorMatch(find("id",3908).name,dui.API.Colors().GOOD)
assert(p.search.isSearch and p.search.hint and p.search.clear)
eq(p.search.hint:GetText(),"Quests or zones")
eq(p.browse.glyph:GetTexture(),dui.API.Media("ui-search.png"))
eq(p.tips.glyph:GetTexture(),dui.API.Media("ui-micro-help.png"))
eq(p.toolbar:GetParent(),p.frame)
eq(p.back:GetParent(),p.toolbar)
eq(p.browse:GetParent(),p.toolbar)
eq(p.tips:GetParent(),p.toolbar)
eq(p.back.text:GetText(),BACK or "Back")
assert(p.back:IsVisible() and p.back:IsEnabled())
click(p.back)
eq(p.title:GetText(),"My quests")
assert(p.back:IsShown() and not p.back:IsEnabled())
click(find("id",3909))
eq(p.view.id,3909)
click(p.titleHit)
eq(p.view.expanded,3909)
local function cardIn(page)
    for _, child in ipairs({page.child:GetChildren()}) do
        if child.labels and child.buttons and child:IsVisible() then return child end
    end
    error("No expanded detail card")
end
local details = cardIn(p)
colorMatch(details.labels.body,dui.API.Colors().TEXT)
assert(details.labels.Rewards:GetText():find(ns.DaylightStyle.headingCode,1,true))
assert(details.labels.Locations:IsVisible() and details.labels.rewards:IsVisible())
colorMatch(details.buttons[1].label,dui.API.Colors().TEXT)
assert(details.buttons[1].label:GetText():find(ns.DaylightStyle.linkCode,1,true))
dui:Set("Quests","journal",false)
flush()
local paper = cardIn(plain)
assert(paper ~= details and not details:IsVisible())
eq(plain.search.Instructions:GetText(),"Search quests or zones")
assert(paper.buttons[1].label:GetText():find("|cff801f0a",1,true))
dui:Set("Quests","journal",true)
flush()
assert(cardIn(p)==details and not paper:IsVisible())
eq(p.view.expanded,3909)
click(p.tips)
eq(p.title:GetText(),"Quest Chain tips")
assert(p.guide:IsVisible() and p.back:IsVisible() and not details:IsVisible())
colorMatch(p.guide,dui.API.Colors().TEXT)
dui:Set("Quests","journal",false)
flush()
assert(plain.guide:IsVisible() and plain.back:IsVisible())
dui:Set("Quests","journal",true)
flush()
assert(p.guide:IsVisible())
click(p.back)
assert(not p.guide:IsVisible() and cardIn(p)==details)
click(p.browse)
eq(p.view.options.zones.Feralas,true)
eq(p.gear:GetParent(),p.toolbar)
eq(p.zones:GetParent(),p.toolbar)
assert(p.gear:IsVisible() and p.zones:IsVisible())
eq(p.gear.text:GetText(),"Gear")
eq(p.zones.text:GetText(),"Zones")
eq(#p.filters,3)
for _, b in ipairs(p.filters) do
    assert(b.box:IsVisible() and not b.box.tick:IsShown())
    eq(b.box.tick:GetTexture(),dui.API.Media("ui-check.png"))
end
eq(p.browse.glyph:GetTexture(),dui.API.Media("ui-micro-quests.png"))
click(p.zones)
assert(not p.gear:IsVisible() and not p.zones:IsVisible())
eq(p.browse.glyph:GetTexture(),dui.API.Media("ui-check.png"))
click(p.tips)
click(p.tips)
eq(p.view.picker,"zones")
click(find("action","all"))
click(p.browse)
assert(#p.results>1000)
p:Scroll(999999)
assert(#p.rows<25)
find("id",p.results[#p.results].id)
typeText("videre")
click(p.filters[3])
eq(p.filters[3].active,true,"Active button")
assert(p.filters[3].box.tick:IsVisible())
eq(#p.results,1)
click(find("id",3909))
eq(p.view.id,3909)
click(p.back)
eq(p.search:GetText(),"videre")
eq(p.view.options.chains,true)
click(p.gear)
assert(not find("rarity",2).box.tick:IsShown())
click(find("rarity",2))
assert(find("rarity",2).box.tick:IsVisible())
click(find("rarity",3))
click(p.browse)
assert(p.view.options.gear[2] and p.view.options.gear[3])
assert(p.gear.active)
typeText("nothing like this [")
eq(#p.results,0)
click(find("action","reset"))
assert(not p.gear.active and not p.filters[3].box.tick:IsShown())
assert(#p.results>1000)
typeText("videre")
click(p.search.clear)
eq(p.view.options.query,"")
assert(#p.results>1000)
typeText("videre")
dui:Set("Quests","journalOpacity",0.74)
dui.NotifyStyleChanged()
flush()
assert(p.visible and p.search:GetText()=="videre")
eq(dui.Style.GetShell(panel).opts.bgAlpha,0.74,"Opacity")
dui:Set("Quests","journal",false)
flush()
assert(plain and plain.visible and not p.visible,"No return to parchment")
eq(plain.search:GetText(),"videre")
dui:Set("Quests","journal",true)
flush()
assert(p.visible and not plain.visible)
eq(p.search:GetText(),"videre")
journal.ShowQuest(3912,true)
flush()
eq(p.view.id,3912,"Focused second quest")
journal.ShowList(true)
flush()
local row
for _,b in ipairs(journal.frame.list.stack.pieces) do
    if b.quest and b.quest.id==3909 then row=b; break end
end
assert(row,"Missing quest row")
-- The headless widget model cannot derive the title width from two anchors.
row.title:SetWidth(250)
ns.ChainLog:Tags()
local count = 0
for _, region in ipairs({row:GetRegions()}) do
    if region:IsObjectType("FontString") and region:IsShown() and region:GetText() == "4/13" then
        count = count + 1
    end
end
eq(count,1,"chain step labels")
local keys, labels = journal.MenuKeys(row.quest)
dui:GetModule("Quests").ns.Clicks.PluginRows(row.quest,keys,labels)
local index
for i,key in ipairs(keys) do if labels[key]=="Show Quest Chain" then index=i end end
assert(index,"No Show Quest Chain menu action")
row:Click("RightButton")
click(dui.Widgets.MenuRow(index))
flush()
eq(p.view.id,3909)
-- The explicit menu choice must override even a saved search on this quest.
click(p.browse)
ns.ChainDock:Toggle()
flush()
assert(not p.visible)
row:Click("RightButton")
click(dui.Widgets.MenuRow(index))
eq(p.view.id,3909)
world.ShowLog(false)
flush()
assert(not panel:IsVisible())
local stale=p.visible
ns.ChainLog:Select(3912)
flush()
world.ShowLog(true)
flush()
eq(p.view.id,3912)
assert(not stale,"Panel never cleared its open flag")
-- Click back from the chain into the journal, including a collapsed quest log.
GetQuestUiMapID = function(id) return id == 3909 and 1444 or 1452 end
function WorldMapFrame:SetQuestLogPanelShown(shown) QuestMapFrame:SetShown(shown) end
for _, id in ipairs({3909,3912}) do
    if id == 3912 then
        QuestMapFrame:Hide()
        journal.Follow()
        flush()
    end
    p:Scroll(0)
    click(find("id",id))
    journal.Follow()
    flush()
    assert(QuestMapFrame:IsShown())
    eq(journal.S.page,"quest")
    eq(journal.S.quest,id)
    eq(WorldMapFrame.mapID,GetQuestUiMapID(id))
    eq(p.view.expanded,id)
end
print(("DaylightUI %d.%d full themed page, journal focus, filters, search, history, styles and map close passed"):format(dui.API.major,dui.API.minor))
