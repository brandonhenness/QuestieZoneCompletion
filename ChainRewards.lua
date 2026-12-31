-- QuestieDB supplies base XP, localized item names and item -> quest links.
-- It doesn't distinguish a choice from a guaranteed item, so only group
-- known rewards. An extra link is still useful for browsing and comparing.
local _, ns = ...
local extra = ns.ChainSupplement
local Rewards = {}
Rewards.__index = Rewards
ns.ChainRewards = Rewards

local weapons = {
    [0] = "Axe", "Axe", "Bow", "Gun", "Mace", "Mace", "Polearm", "Sword", "Sword",
    [10] = "Staff", [13] = "Fist Weapon", [15] = "Dagger", [16] = "Thrown",
    [18] = "Crossbow", [19] = "Wand",
}
local armor = {[0] = "Miscellaneous", "Cloth", "Leather", "Mail", "Plate", [6] = "Shield"}
local slots = {
    INVTYPE_2HWEAPON = "Two-Hand", INVTYPE_FINGER = "Finger", INVTYPE_NECK = "Neck",
    INVTYPE_CLOAK = "Back", INVTYPE_TRINKET = "Trinket",
}
local statKeys = {
    STRENGTH = "str", AGILITY = "agi", STAMINA = "sta", INTELLECT = "int", SPIRIT = "spi",
    ATTACK_POWER = "ap", SPELL_POWER = "sp", SPELL_HEALING_DONE = "heal", MANA_REGENERATION = "mp5",
    DEFENSE_SKILL_RATING = "def", DODGE_RATING = "dodge", BLOCK_RATING = "block",
    CRIT_RATING = "crit", HIT_RATING = "hit",
}

-- The gear weights use stable identifiers even when the client localizes
-- item types. Preserve supplemental class restrictions and any missing stats.
local function readGear(id, row, class, sub)
    local get = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not get then return end
    local name, link, quality, _, level, _, kind, _, slot, _, _, classID, subID = get(id)
    if not name then return end
    class, sub = classID or class, subID or sub
    row[1], row[2], row[11] = name, quality or row[2], level or row[11]
    if not extra.items[id] then
        row[3] = kind or ""
        row[4] = class == 2 and "W" or class == 4 and "A" or "O"
        row[5] = (class == 2 and weapons or armor)[sub] or ""
        row[6] = slots[slot] or slot or ""
    end
    local stats = C_Item and C_Item.GetItemStats or GetItemStats
    local values = stats and link and stats(link)
    if type(values) == "table" then
        row[7] = values.RESISTANCE0_NAME or values.ITEM_MOD_ARMOR_SHORT or row[7]
        row[8] = values.ITEM_MOD_DAMAGE_PER_SECOND_SHORT or row[8]
        local merged = {}
        for key, value in pairs(row[9]) do merged[key] = value end
        for key, stat in pairs(statKeys) do
            merged[stat] = values["ITEM_MOD_" .. key .. "_SHORT"] or merged[stat]
        end
        row[9] = merged
    end
    return true
end

-- Only request uncached equipment with no supplemental stats, and only
-- after the player has looked at a quest or run a search which needs it.
-- Large searches can touch hundreds of items. Spread those requests out
-- and coalesce redraws so a completed batch doesn't restart the search.
local function itemCache(api)
    local pending, running, dirty, scheduled = {}, false, false, false
    local function refresh()
        if running or scheduled or not dirty then return end
        scheduled = true
        C_Timer.After(0.25, function()
            scheduled = false
            if running then return end
            dirty = false
            if ns.ChainDock and ns.ChainDock.RefreshData then ns.ChainDock:RefreshData() end
        end)
    end
    local function loadBatch()
        for _ = 1, math.min(12, #pending) do
            local job = table.remove(pending)
            local item = Item:CreateFromItemID(job[1])
            if item and item.ContinueOnItemLoad then
                item:ContinueOnItemLoad(function()
                    if readGear(unpack(job)) then dirty = true; refresh() end
                end)
            end
        end
        running = #pending > 0
        if running then C_Timer.After(0.1, loadBatch) else refresh() end
    end
    local function field(id, key)
        if api.Get then return api.Get(id, key) end
        if api[key] then return api[key](id) end
    end
    return function(cache, id)
        local e = extra.items[id] or {}
        local row = {field(id, "name"), e[1] or 1, e[2] or "", e[3] or "O", e[4] or "",
            e[5] or "", e[6] or 0, e[7] or 0, e[8] or {}, e[9] or 0, field(id, "requiredLevel") or 0}
        cache[id] = row
        local class = field(id, "class")
        if class == 2 or class == 4 then
            local sub = field(id, "subClass")
            if C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(id) then
                readGear(id, row, class, sub)
            elseif not extra.items[id] and Item and Item.CreateFromItemID and C_Timer and C_Timer.After then
                pending[#pending + 1] = {id, row, class, sub}
                if not running then running = true; C_Timer.After(0, loadBatch) end
            end
        end
        return row
    end
end

local function contains(list, id)
    if not list then return false end
    for _, value in ipairs(list) do if value == id then return true end end
    return false
end

function Rewards.new(lib, data)
    local api = lib.Item or {}
    local xp = lib.Support and lib.Support.Get and lib.Support.Get("QuestXP")
    data.Items = setmetatable(data.Items or {}, {__index = itemCache(api)})
    return setmetatable({
        api = api, xp = xp and xp.db or {}, possible = {}, cursor = 1,
        ids = api.GetAllIds and api.GetAllIds() or {},
    }, Rewards)
end

-- GetAllIds and returned fields belong to QuestieDB. Do not mutate them.
-- Walk the item IDs once in the same bounded batches as the quest index.
function Rewards:scan(limit)
    local last = math.min(#self.ids, self.cursor + limit - 1)
    local start = debugprofilestop and debugprofilestop()
    for i = self.cursor, last do
        local item = self.ids[i]
        local quests
        -- This untranslated field is read once. Where QuestieDB exposes its
        -- correction overlay, avoid retaining a decoded row for every item
        -- just to learn most have no reward links. Always honor corrections.
        if self.api.GetRaw and type(self.api.overlay) == "table" and not self.api.overlay[item] then
            quests = self.api.GetRaw(item, "questRewards")
        elseif self.api.questRewards then quests = self.api.questRewards(item)
        elseif self.api.Get then quests = self.api.Get(item, "questRewards") end
        for _, id in ipairs(quests or {}) do
            if not contains(extra.choice[id], item) and not contains(extra.given[id], item) then
                local list = self.possible[id] or {}
                if list[#list] ~= item then list[#list + 1] = item end
                self.possible[id] = list
            end
        end
        self.cursor = i + 1
        if start and i % 32 == 0 and debugprofilestop() - start >= 2 then break end
    end
    return self.cursor > #self.ids
end

function Rewards:fill(id, q)
    local xp = self.xp[id]
    q[16] = xp and xp[2] or extra.xp[id] or 0
    q[17] = extra.money[id] or 0
    q[18], q[19], q[23] = extra.choice[id], extra.given[id], self.possible[id]
end

-- A quest can be accepted or abandoned long after indexing. Only query
-- Blizzard for the quests whose money is being shown now.
function Rewards.money(id)
    if GetQuestLogRewardMoney and C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) then
        return GetQuestLogRewardMoney(id) or extra.money[id] or 0
    end
    return extra.money[id] or 0
end
