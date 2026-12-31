-- Run from a trusted DaylightUI checkout with Lua 5.1, passing the path to
-- QuestieZoneCompletion as the first argument. Pass "quests" as the second
-- argument for the pre-login path with both the core and Quests module.
local root = assert(arg[1], "Pass the QuestieZoneCompletion repository root")
local quests = arg[2] == "quests"
package.path = "tests/?.lua;" .. package.path
local stub = require("stub")

-- The WoW client forwards extra arguments to xpcall's protected function.
local protected = xpcall
function xpcall(fn, handler, ...)
    local args, n = {...}, select("#", ...)
    return protected(function() return fn(unpack(args, 1, n)) end, handler)
end

local dui = stub.Load({quests = quests, login = not quests, before = function()
    -- The stub's optional widget API database may be absent or incomplete.
    if stub.realMethods and not stub.realMethods.SetMovable then stub.realMethods = nil end
    if quests then require("questworld").world({quests = {}})() end
end})

local addon, companion = "QuestieZoneCompletion", "QuestieZoneCompletion_DaylightUI"
local folder = root .. "/" .. companion .. "/"
local metadata = {}
for line in io.lines(folder .. companion .. ".toc") do
    local field, value = line:match("^##%s*([^:]+):%s*(.-)%s*$")
    if field then metadata[field] = value end
end
assert(metadata.LoadOnDemand == "1" and metadata.Dependencies == addon .. ", DaylightUI")
stub.addonMeta[companion] = metadata
for _, name in ipairs({"DaylightUI", addon, companion}) do
    stub.installedAddOns[name], stub.loadedAddOns[name] = true, true
end

local ns, refreshes = {}, 0
function ns:RequestRefresh() refreshes = refreshes + 1 end
function ns:Print(message) error(message) end
for _, file in ipairs({"Config", "QuestieAdapter", "ChainHints", "ChainSupplement", "ChainRewards",
    "ChainLocations", "ChainData", "ChainModel", "ChainBrowse",
    "ChainDetails", "ChainPage", "ChainLog", "ChainDock"}) do
    assert(loadfile(root .. "/" .. file .. ".lua"))(addon, ns)
end
ns.settings = ns.Config.Initialize()
if quests then
    local lib, loader = dofile(root .. "/tests/chain_fixture.lua")()
    QuestieLoader = loader
    assert(ns.ChainData:initialize(lib, true))
end
_G[addon] = ns
local private = {}
assert(loadfile(folder .. "DaylightIntegration.lua"))(companion, private)
assert(loadfile(folder .. "DaylightSettings.lua"))(companion, private)
assert(loadfile(folder .. "DaylightJournal.lua"))(companion, private)
assert(loadfile(folder .. "DaylightStyle.lua"))(companion, private)
assert(ns.DaylightIntegration:Connect() == quests)
if quests then
    stub.FireEvent("PLAYER_LOGIN")
    dui.Fade.SkipIntro()
end
assert(dui.loggedIn)
dui:Set("general", "motion", false)
stub.RunTimers()
assert(ns.DaylightIntegration:IsSelected() == quests)
assert(ns.DaylightJournal:IsActive() == quests)
assert(not not ns.DaylightStyle:Enabled() == quests)
if quests then
    local native = dui:GetModule("Quests").ns
    local q = {id = 3909, title = "The Videre Elixir"}
    local keys, labels = native.Journal.MenuKeys(q)
    native.Clicks.PluginRows(q, keys, labels)
    local key = "plugin:" .. companion .. ":showChain"
    assert(labels[key] == "Show Quest Chain")
    dui:Set("Quests", "journal", false)
    assert(not ns.DaylightStyle:Enabled())
    dui:Set("Quests", "journal", true)
    assert(ns.DaylightStyle:Enabled())
end

local options, panel = dui.Options, dui.OptionsPanel
local plugin = assert(dui.Plugins.list[companion], "No plugin listing")
assert(plugin.title == "Questie Zone Completion" and plugin.addon == companion)
assert(not plugin.off and not plugin.untagged and not plugin.unfiled)
panel.Show("plugins")
local open, listings = nil, 0
for _, card in ipairs(panel.PageFrame().cards) do
    assert(card.group.label ~= companion, "Duplicate tracker listing")
    if card.group.label == plugin.title then
        listings = listings + 1
        for _, row in ipairs(card.rows) do
            if row.item.text == "Open" and row:IsShown() then open = row.control end
        end
    end
end
assert(listings == 1, "Expected a single Questie Zone Completion entry")
assert(open, "Missing Open button"):Click()
assert(panel.Current() == companion .. ".progress")
local page = assert(options.GetPage(panel.Current()))
assert(page.section == plugin.section and #options.ValidatePage(page) == 0)
local rows = {}
for _, card in ipairs(panel.PageFrame().cards) do
    for _, row in ipairs(card.rows) do rows[row.item.label] = row end
end
for _, group in ipairs(ns.Config.groups) do
    for _, spec in ipairs(group.items) do
        local row = assert(rows[spec.label], "Missing " .. spec.label)
        if spec.get then
            assert(options.Get(page, row.item) == spec.get())
            assert(options.Default(page, row.item) == spec.default)
        end
    end
end

-- Drive the real host widgets. A slash command should update the open page,
-- and the Display dropdown must also redraw its dependent opacity slider.
local visible, display, opacity = rows["Show progress"], rows.Display, rows["Background opacity"]
visible.control:Click()
assert(not ns.settings.visible and not visible.control.on)
ns.Config.HandleCommand("show")
stub.RunTimers()
assert(visible.control.on and not opacity:IsShown())
local choices, order = display.item.choices()
assert(choices.embedded == (quests and "Inside DaylightUI" or "Inside Questie") and order[3] == "standalone")
display.control:Click()
dui.Widgets.MenuRow(3):Click()
stub.RunTimers()
assert(not ns.settings.attachToTracker and opacity:IsShown())
local box = opacity.control.box
box:SetText("45%")
box:GetScript("OnEnterPressed")(box)
stub.RunTimers()
assert(ns.settings.opacity == 0.45 and box:GetText() == "45%")
rows["Quest count"].control:Click()
dui.Widgets.MenuRow(2):Click()
stub.RunTimers()
assert(ns.settings.progressMode == "total")
assert(rows["Quest count"].reset:IsShown())
rows["Quest count"].reset:Click()
stub.RunTimers()
assert(ns.settings.progressMode == "available" and not rows["Quest count"].reset:IsShown())

-- The upstream stub records a popup but doesn't return a dialog handle.
local show = StaticPopup_Show
function StaticPopup_Show(...)
    show(...)
    return stub.popup
end
function StaticPopup_Hide() stub.popup = nil end
local sync, size = rows["Sync text size with tracker"], rows["Text size"]
assert(sync.control.on and size.disabled)
sync.control:Click()
assert(stub.popup and sync.control.on and size.disabled)
StaticPopupDialogs[stub.popup.which].OnCancel(nil, stub.popup.data)
stub.popup = nil
sync.control:Click()
assert(stub.popup and sync.control.on and size.disabled)
StaticPopupDialogs[stub.popup.which].OnAccept(nil, stub.popup.data)
stub.RunTimers()
assert(not sync.control.on and not size.disabled)
local slider = size.control.slider
slider:GetScript("OnValueChanged")(slider, 19)
assert(ns.Config.GetTextSize(12) == 19)
options.ResetPage(page)
stub.RunTimers()
assert(sync.control.on and size.disabled and ns.settings.textSize == 12)
assert(ns.settings.attachToTracker and not opacity:IsShown() and ns.settings.opacity == 0.85)
local before = refreshes
rows["Quest data"].control:Click()
assert(refreshes == before + 1)
ns.settings.x = 77
local reset = rows["Display defaults"].control
reset:Click()
assert(ns.settings.x == 77, "Reset needs confirmation")
stub.Advance(0.5)
reset:Click()
assert(ns.settings.x == ns.Config.Initialize().x)
assert(not stub.ChatContains("Options ("))
assert(not stub.errors[1], stub.errors[1])
print(("DaylightUI API %d.%d (%s) plugin listing, navigation, controls and reset passed"):format(
    dui.API.major, dui.API.minor, quests and "Quests" or "core only"))
