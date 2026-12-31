-- Adapted 2026-12-30 from Tom's QuestChain 1.0.7, QuestChain.lua (GPL-3.0, see LICENSE).
-- https://www.curseforge.com/wow/addons/questchain
-- Questie Zone Completion owns the views and events. This module operates on its private
-- data, separates helper quests from follow-up chains and accepts a shared log snapshot.
local _, ns = ...
local data = ns.ChainData
local M = {}
ns.ChainModel = M

local DB, ITEMS, NEXT, LEAD = data.DB, data.Items, data.Next, data.LeadIn

-- DB row layout
local NAME, LEVEL, MINLEVEL, SIDE, REQ, REQANY, GIVER, ZONE, X, Y, FINISH, CLASSES, RACES,
      BEST, OBJECTIVE, XP, MONEY, CHOICE, GIVEN, FX, FY, FZONE, POSSIBLE =
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23
-- ITEMS row layout
local I_NAME, I_QUALITY, I_SHORT, I_KIND, I_SUB, I_SLOT, I_ARMOR, I_DPS, I_STATS, I_CLASSES, I_REQ =
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11

M.K = {
    NAME = NAME, LEVEL = LEVEL, MINLEVEL = MINLEVEL, SIDE = SIDE, REQ = REQ, REQANY = REQANY,
    GIVER = GIVER, ZONE = ZONE, X = X, Y = Y, FINISH = FINISH, CLASSES = CLASSES, RACES = RACES,
    BEST = BEST, OBJECTIVE = OBJECTIVE, XP = XP, MONEY = MONEY, CHOICE = CHOICE, GIVEN = GIVEN,
    FX = FX, FY = FY, FZONE = FZONE, POSSIBLE = POSSIBLE,
    I_NAME = I_NAME, I_QUALITY = I_QUALITY, I_SHORT = I_SHORT, I_KIND = I_KIND, I_SUB = I_SUB,
    I_SLOT = I_SLOT, I_ARMOR = I_ARMOR, I_DPS = I_DPS, I_STATS = I_STATS, I_CLASSES = I_CLASSES,
    I_REQ = I_REQ,
}
M.DB, M.ITEMS, M.Entrance = DB, ITEMS, data.Entrance

local mySide, myClassMask, myRaceMask

-- Each player mask has exactly one bit set. No 32-bit shifts for Forever's custom races.
local function hasFlag(mask, flag)
    return flag and math.floor(mask / flag) % 2 == 1
end

local LEADS_TO = data.LeadsTo

---------------------------------------------------------------- game state

local function isDone(id)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(id)
    end
    return IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(id)
end

-- The ID can be available before the title has loaded.
local function logLine(i)
    local isHeader, questID, isComplete
    if C_QuestLog and C_QuestLog.GetInfo then
        local info = C_QuestLog.GetInfo(i)
        if not info then return end
        isHeader, questID, isComplete = info.isHeader, info.questID, info.isComplete
    elseif GetQuestLogTitle then
        local _
        _, _, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
    end
    if not isHeader and type(questID) == "number" and questID > 0 then return questID, isComplete end
end

local function numLogEntries()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        return (C_QuestLog.GetNumQuestLogEntries())
    end
    return GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
end

local function logStatus(id, index, isComplete)
    local failed = isComplete == -1
    if not failed and C_QuestLog and C_QuestLog.IsFailed then
        local ok, f = pcall(C_QuestLog.IsFailed, id)
        failed = ok and f == true
    end
    -- Forever omits isComplete from GetInfo.
    if C_QuestLog and C_QuestLog.IsComplete then
        local ok, c = pcall(C_QuestLog.IsComplete, id)
        if ok and c ~= nil then isComplete = c end
    end
    return { index = index, complete = not failed and (isComplete == 1 or isComplete == true), failed = failed }
end

-- A quest can be active without a visible log row, or dropped since the last snapshot.
function M.logEntry(id, fallbackEntry)
    local api = C_QuestLog
    if not api or not (api.GetLogIndexForQuestID or api.IsOnQuest) then return fallbackEntry end
    local index = api.GetLogIndexForQuestID and api.GetLogIndexForQuestID(id)
    if type(index) == "number" and index > 0 then
        local questID, isComplete = logLine(index)
        return logStatus(id, index, questID == id and isComplete)
    end
    if api.IsOnQuest and api.IsOnQuest(id) == true then return logStatus(id) end
end

local function questsInLog()
    local set = {}
    for i = 1, numLogEntries() do
        local id, isComplete = logLine(i)
        if id then set[id] = logStatus(id, i, isComplete) end
    end
    return set
end

local function selectedQuest()
    if C_QuestLog and C_QuestLog.GetSelectedQuest then
        local id = C_QuestLog.GetSelectedQuest()
        if id and id > 0 then return id end
    end
    if GetQuestLogSelection then
        local index = GetQuestLogSelection()
        if index and index > 0 then
            return (logLine(index))
        end
    end
end

local function usable(id)
    local q = DB[id]
    if not q then return false end
    if q[SIDE] and q[SIDE] ~= mySide then return false end
    if q[CLASSES] > 0 and not hasFlag(q[CLASSES], myClassMask) then return false end
    if q[RACES] > 0 and not hasFlag(q[RACES], myRaceMask) then return false end
    return true
end

-- Questie accepts completed exclusive alternatives for group prerequisites.
-- A negative source ID means only that exact quest qualifies.
local function groupDone(id, p)
    if isDone(p) then return p end
    local r, previous = data.Reqs[id], data.Reqs[p]
    if r and r.exact and r.exact[p] then return end
    if previous and previous.excl then
        for _, alt in ipairs(previous.excl) do
            if isDone(alt) then return alt end
        end
    end
end

local function prereqsDone(id)
    local q = DB[id]
    if q[REQ] then
        for _, p in ipairs(q[REQ]) do
            if not groupDone(id, p) then return false end
        end
    end
    if q[REQANY] then
        for _, p in ipairs(q[REQANY]) do
            if isDone(p) then return true end
        end
        return false
    end
    return true
end

-- What still blocks a quest: "Fire Taboo", "one of: A / B".
local function missingText(id, inLog)
    local q, parts = DB[id], {}
    local function name(p) return DB[p] and DB[p][NAME] or ("quest " .. p) end
    local inferred = data.Reqs[id] and data.Reqs[id].inferred
    for _, p in ipairs(q[REQ] or {}) do
        if not groupDone(id, p) then
            local turnIn = inLog[p] and inLog[p].complete and "turn in " or ""
            parts[#parts + 1] = turnIn .. name(p) .. (p == inferred and " (likely)" or "")
        end
    end
    if q[REQANY] then
        local anyDone, names = false, {}
        for _, p in ipairs(q[REQANY]) do
            if isDone(p) then anyDone = true end
            names[#names + 1] = name(p)
        end
        if not anyDone then
            local entry = inLog[q[REQANY][1]]
            local prefix = #names > 1 and "one of: " or (entry and entry.complete and "turn in " or "")
            parts[#parts + 1] = prefix .. table.concat(names, " / ")
        end
    end
    return table.concat(parts, ", ")
end

local Req = { GUESSMIN = data.GuessMin }
do
    local REQS = data.Reqs
    local SKILL_NAMES = {
        [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [182] = "Herbalism",
        [185] = "Cooking", [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting",
        [356] = "Fishing", [393] = "Skinning", [633] = "Lockpicking", [762] = "Riding",
    }
    -- Reputation points from Neutral 0, as Questie stores them.
    local STANDINGS = { { 42000, "Exalted" }, { 21000, "Revered" }, { 9000, "Honored" }, { 3000, "Friendly" },
                        { 0, "Neutral" }, { -3000, "Unfriendly" }, { -6000, "Hostile" }, { -42000, "Hated" } }

    local function standingName(points)
        for _, s in ipairs(STANDINGS) do
            if points >= s[1] then return s[2] end
        end
        return "Hated"
    end

    -- Your rank in a skill line, or nil when the client can't tell.
    local function skillRank(skillID)
        if GetProfessions and GetProfessionInfo then
            local found = false
            for _, idx in pairs({ GetProfessions() }) do
                local _, _, rank, _, _, _, line = GetProfessionInfo(idx)
                if line == skillID then return rank end
                found = true
            end
            if found and SKILL_NAMES[skillID] ~= "Riding" and SKILL_NAMES[skillID] ~= "Lockpicking" then return 0 end
        end
        if GetNumSkillLines and GetSkillLineInfo and SKILL_NAMES[skillID] then
            for i = 1, GetNumSkillLines() do
                local name, isHeader, _, rank = GetSkillLineInfo(i)
                if not isHeader and name == SKILL_NAMES[skillID] then return rank end
            end
            return 0
        end
    end

    -- Factions you start below Neutral with (Questie's list): a faction you haven't met counts as Hated.
    -- Names for factions you may not have met (the client only names the ones in your reputation list).
    local FACTION_NAMES = {
        [21] = "Booty Bay", [47] = "Ironforge", [54] = "Gnomeregan Exiles", [59] = "Thorium Brotherhood", [68] = "Undercity",
        [69] = "Darnassus", [72] = "Stormwind", [76] = "Orgrimmar", [81] = "Thunder Bluff", [87] = "Bloodsail Buccaneers",
        [92] = "Gelkis Clan Centaur", [93] = "Magram Clan Centaur", [270] = "Zandalar Tribe", [349] = "Ravenholdt",
        [369] = "Gadgetzan", [470] = "Ratchet", [509] = "League of Arathor", [510] = "The Defilers", [529] = "Argent Dawn",
        [530] = "Darkspear Trolls", [576] = "Timbermaw Hold", [577] = "Everlook", [589] = "Wintersaber Trainers",
        [609] = "Cenarion Circle", [729] = "Frostwolf Clan", [730] = "Stormpike Guard", [749] = "Hydraxian Waterlords",
        [809] = "Shen'dralar", [889] = "Warsong Outriders", [890] = "Silverwing Sentinels", [909] = "Darkmoon Faire",
        [910] = "Brood of Nozdormu",
    }
    local BELOW_NEUTRAL = { [87] = true, [576] = true, [910] = true, [941] = true, [970] = true, [978] = true,
                            [1015] = true, [1171] = true }

    -- Faction name and your reputation points from Neutral. A faction the client doesn't report (not met yet) counts
    -- as Questie counts it, either Neutral or Hated.
    -- Factions in your reputation list (met), when the client can list them; nil when it can't.
    -- C_Reputation first (Forever's client is retail-derived and may lack the globals), as Questie's compat layer does.
    local function metFactions()
        if Req.met_factions == nil then
            local set, n = {}, 0
            if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
                n = C_Reputation.GetNumFactions() or 0
                for i = 1, n do
                    local d = C_Reputation.GetFactionDataByIndex(i)
                    if d and d.factionID then set[d.factionID] = true end
                end
            elseif GetNumFactions and GetFactionInfo then
                n = GetNumFactions() or 0
                for i = 1, n do
                    local id = select(14, GetFactionInfo(i))
                    if id then set[id] = true end
                end
            end
            Req.met_factions = n > 0 and set or false
        end
        return Req.met_factions or nil
    end

    local function factionInfo(factionID)
        -- Not in your list and nothing earned yet: not met (the ByID calls answer 0 for those too). Collapsed headers
        -- hide their factions from the list, so a non-zero standing counts as met; one met at exactly Neutral 0 under a
        -- collapsed header reads as "not met yet" ("?"), which only costs it its green row.
        local met = metFactions()
        if met and not met[factionID] then
            local name, value
            if C_Reputation and C_Reputation.GetFactionDataByID then
                local d = C_Reputation.GetFactionDataByID(factionID)
                if d then name, value = d.name, d.currentStanding end
            elseif GetFactionInfoByID then
                name, _, _, _, _, value = GetFactionInfoByID(factionID)
            end
            if not value or value == 0 then
                return name or FACTION_NAMES[factionID] or data.FactionNames[factionID],
                    BELOW_NEUTRAL[factionID] and -42000 or 0, true
            end
        end
        if C_Reputation and C_Reputation.GetFactionDataByID then
            local d = C_Reputation.GetFactionDataByID(factionID)
            if d and d.name and d.currentStanding then return d.name, d.currentStanding end
        end
        if GetFactionInfoByID then
            local name, _, _, _, _, value = GetFactionInfoByID(factionID)
            if name and value then return name, value end
        end
        return FACTION_NAMES[factionID] or data.FactionNames[factionID],
            BELOW_NEUTRAL[factionID] and -42000 or 0, true
    end

    -- "(you: Friendly)", or "(not met yet)" when the standing is Questie's default.
    local function yourStanding(points, unmet)
        return unmet and " |cff9d9d9d(not met yet)|r" or (" (you: %s)"):format(standingName(points))
    end

    local function spellName(id)
        if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
        return GetSpellInfo and (GetSpellInfo(id)) or nil
    end

    local function knowsSpell(id)
        if IsPlayerSpell then return IsPlayerSpell(id) and true or false end
        if IsSpellKnown then return IsSpellKnown(id) and true or false end
    end

    local function questName(p) return DB[p] and DB[p][NAME] or ("quest " .. p) end

    -- Every requirement of a quest as { ok = true/false/nil (unknown), text, closed = can never be taken now }.
    function Req.list(id, inLog)
        if not DB[id] then return {} end
        inLog = inLog or questsInLog()
        local q, r, out = DB[id], REQS[id] or {}, {}
        local level = UnitLevel("player") or 1
        -- base: level and prerequisite quests, which the panel already handles as "lowlevel" / "locked"
        local function add(ok, text, closed, base) out[#out + 1] = { ok = ok, text = text, closed = closed, base = base } end
        if (q[MINLEVEL] or 0) > 0 then
            add(level >= q[MINLEVEL], ("Level %d%s"):format(q[MINLEVEL], Req.GUESSMIN[id] and " (a guess)" or ""),
                false, true)
        end
        if r.maxLevel then add(level <= r.maxLevel, ("Level %d or lower"):format(r.maxLevel), level > r.maxLevel) end
        if q[SIDE] and mySide and q[SIDE] ~= mySide then
            add(false, (q[SIDE] == "A" and "Alliance" or "Horde") .. " only", true)
        end
        if q[CLASSES] > 0 and myClassMask then
            local ok = hasFlag(q[CLASSES], myClassMask)
            add(ok, ok and "Your class" or "Other classes only", not ok)
        end
        if q[RACES] > 0 and myRaceMask then
            local ok = hasFlag(q[RACES], myRaceMask)
            add(ok, ok and "Your race" or "Other races only", not ok)
        end
        for _, p in ipairs(q[REQ] or {}) do
            -- Inferred (the quest that sends you to this giver; no source lists it): said so.
            local why = r.inferred == p and (" |cff9d9d9d(likely: it sends you to %s)|r"):format(q[GIVER]) or ""
            local completed = groupDone(id, p)
            add(completed ~= nil, "Done: " .. questName(completed or p) .. why, false, true)
        end
        if q[REQANY] then
            local any, names = false, {}
            for _, p in ipairs(q[REQANY]) do
                any = any or isDone(p)
                names[#names + 1] = questName(p)
            end
            add(any, (#names > 1 and "Done one of: " or "Done: ") .. table.concat(names, " / "), false, true)
        end
        if r.startWith then
            add(isDone(r.startWith) or inLog[r.startWith] ~= nil, "Started: " .. questName(r.startWith))
        end
        if r.skill then
            local name, rank = SKILL_NAMES[r.skill[1]] or ("skill " .. r.skill[1]), skillRank(r.skill[1])
            local you = rank and (" (you: %d)"):format(rank) or ""
            add(rank and rank >= r.skill[2], ("%s %d%s"):format(name, r.skill[2], you))
        end
        if r.specialization or r.ranks then
            local modules = QuestieLoader and QuestieLoader._modules
            local prof = modules and modules.QuestieProfessions
            if r.specialization then
                local ok
                if prof and prof.HasSpecialization then ok = prof.HasSpecialization(r.specialization) end
                add(ok, "Specialization: " .. (spellName(r.specialization) or r.specialization))
            end
            if r.ranks then
                local ok
                if prof and prof.HasProfessionAndRankLevel then
                    local trained, rank, negative = prof:HasProfessionAndRankLevel(r.ranks)
                    if negative then ok = not trained or rank else ok = trained and rank end
                end
                add(ok, "Profession rank requirement")
            end
        end
        if r.rep then
            local name, points, unmet = factionInfo(r.rep[1])
            local you = yourStanding(points, unmet)
            -- Not met: Friendly or better surely isn't reached; Neutral or lower depends on where the faction starts
            -- you, which the client can't always say.
            local ok = points >= r.rep[2]
            if unmet and ok and not BELOW_NEUTRAL[r.rep[1]] then ok = nil end
            if r.repText then you = you .. " |cff9d9d9d(quest text)|r" end
            add(ok, ("%s with %s%s"):format(standingName(r.rep[2]), name or "a faction without a name yet", you))
        end
        if r.maxRep then
            local name, points, unmet = factionInfo(r.maxRep[1])
            local you = yourStanding(points, unmet)
            local ok = points < r.maxRep[2]
            add(ok, ("Below %s with %s%s"):format(standingName(r.maxRep[2]), name or "a faction without a name yet", you), ok == false)
        end
        if r.spell then
            local sid = math.abs(r.spell)
            local known, name = knowsSpell(sid), spellName(sid) or ("spell " .. sid)
            if r.spell > 0 then
                add(known, "Knows " .. name)
            else
                local ok
                if known ~= nil then ok = not known end
                add(ok, "Doesn't know " .. name, known == true)
            end
        end
        if r.excl and #r.excl > 0 then
            local took
            for _, p in ipairs(r.excl) do
                if isDone(p) or inLog[p] then took = p break end
            end
            if took then
                add(false, "You took " .. questName(took) .. " instead", true)
            else
                local names = {}
                for i = 1, math.min(2, #r.excl) do names[i] = questName(r.excl[i]) end
                local more = #r.excl > 2 and (" +%d"):format(#r.excl - 2) or ""
                add(true, "Not taken: " .. table.concat(names, " / ") .. more)
            end
        end
        if r.untilDone then
            local done = isDone(r.untilDone)
            add(not done, "Not done: " .. questName(r.untilDone), done)
        end
        if r.disabledBy then
            local active = inLog[r.disabledBy] ~= nil
            add(not active, "Not in your log: " .. questName(r.disabledBy))
        end
        -- Gone once the quest it leads to is done or taken (breadcrumbs; Questie's next-in-chain).
        for _, p in ipairs(r.closedBy or {}) do
            local done = isDone(p)
            if done or inLog[p] then
                add(false, (done and "You did " or "You're on ") .. questName(p), true)
                out[#out].skipped = not done
                break
            end
        end
        -- Only offered while its parent quest is in your log (STV's Green Hills chapters).
        if r.parent then
            local done = isDone(r.parent)
            add(inLog[r.parent] ~= nil, done and ("Only while on %s (you finished it)"):format(questName(r.parent))
                or (questName(r.parent) .. " in your log"), done)
        end
        return out
    end

    -- Browse can evaluate thousands of quests. Skip text construction for ordinary
    -- quests and check expensive skill, spell and reputation requirements only once.
    -- Prerequisites and minimum level are handled separately by the caller.
    function Req.check(id, inLog)
        if not REQS[id] and usable(id) then return nil, nil, true end
        local met, unknown = true, nil
        for _, c in ipairs(Req.list(id, inLog)) do
            if c.closed then return c.text, c.skipped, false end
            if not c.base then
                if c.ok == false then met = false end
                if c.ok == nil then unknown = unknown or c.text end
            end
        end
        return nil, nil, met, unknown
    end

    function Req.closed(id, inLog)
        local reason, skipped = Req.check(id, inLog)
        return reason, skipped
    end

    function Req.unsure(id, inLog)
        local _, _, _, unknown = Req.check(id, inLog)
        return unknown
    end

    function Req.met(id, inLog)
        local _, _, met = Req.check(id, inLog)
        return met
    end
end

local Info = { MOBS = data.Mobs, SKIP = data.NotLeveling, ITEM = data.ItemStart,
    DROPS = data.Drops, DUNGEON = data.Dungeon, GUESSMIN = Req.GUESSMIN,
    REP = data.Rep, FACTION = data.FactionNames }

-- For new quests with no known minimum use a visible estimate, five levels below their level.
function Info.minText(id)
    return (Info.GUESSMIN[id] and "about %d" or "%d"):format(DB[id][MINLEVEL])
end

-- "|T..|t Dungeon: The Drowned City" (or Raid) for a quest that's for an instance, else nil.
function Info.dungeonTag(id)
    local d = Info.DUNGEON[id]
    if not d then return nil end
    return ("%s|cffffd100%s:|r %s"):format(Info.SWIRL_TAG, d[2] and "Raid" or "Dungeon", d[1])
end

-- "Alliance only" with the side's emblem (and the races, when only some of them can: Compendium of the Fallen),
-- the words the requirement list uses; nil when no side is known (that isn't "both": reviews 2026-11-19), and for the
-- other side's quests, whose requirement list already says it in red.
Info.SIDE_ICON = {
    A = "|TInterface\\TargetingFrame\\UI-PVP-Alliance:%d:%d:0:0:64:64:0:40:0:40|t",
    H = "|TInterface\\TargetingFrame\\UI-PVP-Horde:%d:%d:0:0:64:64:0:40:0:40|t",
}
-- Race bits as QuestieDB stores them (Forever's Skyborne at 32/33).
local racesBySide = {
    A = { { 1, "Human" }, { 4, "Dwarf" }, { 8, "Night Elf" }, { 64, "Gnome" }, { 4294967296, "Skyborne" } },
    H = { { 2, "Orc" }, { 16, "Undead" }, { 32, "Tauren" }, { 128, "Troll" }, { 8589934592, "Skyborne" } },
}
function Info.sideTag(id)
    local q = DB[id]
    local side = q and q[SIDE]
    if not side or side ~= mySide then return nil end
    local text = (side == "A" and "Alliance" or "Horde") .. " only"
    local names = {}
    for _, rb in ipairs(racesBySide[side]) do
        if hasFlag(q[RACES], rb[1]) then names[#names + 1] = rb[2] end
    end
    if #names > 0 and #names < #racesBySide[side] then
        text = text .. ": " .. table.concat(names, ", ")
    end
    return Info.SIDE_ICON[side]:format(14, 14) .. " " .. text
end

-- Use the map entrance atlas when available.
Info.SWIRL = "Interface\\Icons\\Spell_Nature_AstralRecal"
Info.SWIRL_TAG = "|T" .. Info.SWIRL .. ":13|t "
if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Dungeon") then
    Info.SWIRL_TAG = "|A:Dungeon:15:15|a "
end

-- "22%", "32-34%", "<1-7%": the quest items' drop chance from the creatures counted for the mob levels (Questie's
-- drop tables), or nil.
function Info.dropText(id)
    data:encounters(id)
    local d = Info.DROPS[id]
    if not d then return nil end
    local function pct(v) return v < 1 and "<1" or tostring(math.floor(v + 0.5)) end
    local lo, hi = pct(d[1]), pct(d[2])
    return (lo == hi and lo or (lo .. "-" .. hi)) .. "%"
end

-- "|cffffd100Mobs:|r level 30-31", "... level 22-27, elite", or nil when Questie doesn't know the quest's creatures
-- (those you kill, or that drop its items).
function Info.mobLevels(id)
    local m = data:encounters(id)
    if not m then return nil end
    return "|cffffd100Mobs:|r level " .. (m[1] == m[2] and tostring(m[1]) or (m[1] .. "-" .. m[2]))
        .. (m[3] and ", |cffff8080elite (group up)|r" or "")
end

-- "done" | "turnin" | "inlog" | "closed" | "available" | "lowlevel" | "locked"
local function questState(id, inLog)
    inLog = inLog or questsInLog()
    if isDone(id) then return "done" end
    local l = inLog[id]
    if l then return l.complete and "turnin" or "inlog" end
    if not DB[id] then return "unknown" end
    local closed, _, met = Req.check(id, inLog)
    if closed then return "closed" end
    if not met or not prereqsDone(id) then return "locked" end
    if DB[id][MINLEVEL] > (UnitLevel("player") or 1) then return "lowlevel" end
    return "available"
end

---------------------------------------------------------------- text helpers

-- 3500 -> "35s", 12050 -> "1g 20s 50c" (only the parts that aren't zero).
local function money(copper)
    if not copper or copper <= 0 then return nil end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "|cffffd700g|r" end
    if s > 0 then parts[#parts + 1] = s .. "|cffc7c7cfs|r" end
    if c > 0 then parts[#parts + 1] = c .. "|cffeda55fc|r" end
    return table.concat(parts, " ")
end

local function levelTag(level)
    if not level or level <= 0 then return "" end   -- level unknown (new Forever quests the sources haven't filled in)
    local hex = "9d9d9d"
    if GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and c then hex = ("%02x%02x%02x"):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255)) end
    end
    return ("|cff%s[%d]|r"):format(hex, level)
end

local function objectiveText(q)
    local text = q[OBJECTIVE] or ""
    local me = UnitName and UnitName("player")
    if me then text = text:gsub("<[Nn]ame>", me) end
    return text
end

local function place(zone, x, y)
    local s = zone or ""
    if x and y then s = s .. (" (%.0f, %.0f)"):format(x, y) end
    return s
end

---------------------------------------------------------------- best reward for your class

-- What each class can use, and how much it values each stat (rough leveling weights; spec-agnostic).
-- armor: best armor type to wear; upgraded at level 40 by `at40`. weapons: 1 = one-hand only,
-- 2 = one- and two-hand. tank/melee add value for armor / weapon DPS.
local CLASS_GEAR = {
    WARRIOR = { armor = "Mail", at40 = "Plate", shield = true, melee = true, tank = true,
        weapons = { Sword = 2, Mace = 2, Axe = 2, Dagger = 1, ["Fist Weapon"] = 1, Polearm = 2, Staff = 2,
                    Bow = 2, Gun = 2, Crossbow = 2, Thrown = 2 },
        w = { str = 1, sta = 1, agi = 0.6, def = 1, ap = 0.4, hit = 1, crit = 1, dodge = 1, block = 0.5 } },
    PALADIN = { armor = "Mail", at40 = "Plate", shield = true, melee = true, tank = true,
        weapons = { Sword = 2, Mace = 2, Axe = 2, Polearm = 2 },
        w = { str = 1, sta = 1, int = 0.6, spi = 0.2, sp = 0.4, heal = 0.4, ap = 0.4, hit = 1, crit = 1 } },
    HUNTER = { armor = "Leather", at40 = "Mail", melee = true,
        weapons = { Axe = 2, Sword = 2, Dagger = 1, ["Fist Weapon"] = 1, Polearm = 2, Staff = 2,
                    Bow = 2, Gun = 2, Crossbow = 2, Thrown = 2 },
        w = { agi = 1, sta = 0.7, int = 0.4, ap = 0.4, hit = 1, crit = 1 } },
    ROGUE = { armor = "Leather", melee = true,
        weapons = { Dagger = 1, Sword = 1, Mace = 1, ["Fist Weapon"] = 1, Bow = 2, Gun = 2, Crossbow = 2, Thrown = 2 },
        w = { agi = 1, sta = 0.7, str = 0.5, ap = 0.4, hit = 1, crit = 1 } },
    PRIEST = { armor = "Cloth", weapons = { Mace = 1, Dagger = 1, Staff = 2, Wand = 2 },
        w = { int = 1, spi = 0.8, sta = 0.6, sp = 0.9, heal = 0.8, mp5 = 1 } },
    SHAMAN = { armor = "Leather", at40 = "Mail", shield = true, melee = true,
        weapons = { Mace = 2, Axe = 2, Dagger = 1, ["Fist Weapon"] = 1, Staff = 2 },
        w = { int = 0.8, str = 0.7, agi = 0.5, sta = 0.7, sp = 0.6, heal = 0.5, ap = 0.4, mp5 = 1 } },
    MAGE = { armor = "Cloth", weapons = { Dagger = 1, Sword = 1, Staff = 2, Wand = 2 },
        w = { int = 1, sta = 0.6, spi = 0.5, sp = 1 } },
    WARLOCK = { armor = "Cloth", weapons = { Dagger = 1, Sword = 1, Staff = 2, Wand = 2 },
        w = { int = 0.9, sta = 0.8, spi = 0.4, sp = 1 } },
    DRUID = { armor = "Leather", melee = true,
        weapons = { Mace = 2, Dagger = 1, Staff = 2, ["Fist Weapon"] = 1, Polearm = 2 },
        w = { int = 0.7, agi = 0.7, str = 0.6, sta = 0.7, spi = 0.5, sp = 0.5, heal = 0.5 } },
}
local ARMOR_TYPES = { Cloth = true, Leather = true, Mail = true, Plate = true }
local ACCESSORY_SLOTS = { Finger = true, Neck = true, Back = true, Trinket = true }

local myClassFile
local bestCache = {}

-- How good an item is for you (nil: you can't or wouldn't use it).
local function itemScore(itemID)
    local it = ITEMS[itemID]
    local gear = CLASS_GEAR[myClassFile or ""]
    if not it or not gear or it[I_QUALITY] < 2 then return nil end
    if it[I_CLASSES] > 0 and not hasFlag(it[I_CLASSES], myClassMask) then return nil end
    local level = UnitLevel("player") or 1
    local kind, sub, slot = it[I_KIND], it[I_SUB], it[I_SLOT]
    local accessory = ACCESSORY_SLOTS[slot] or sub == "Miscellaneous"
    if kind == "A" and not accessory then
        if sub == "Shield" then
            if not gear.shield then return nil end
        elseif ARMOR_TYPES[sub] then
            -- Wear your best armor type: a level 19 warrior wants mail, not leather.
            local want = (gear.at40 and level >= 40) and gear.at40 or gear.armor
            if sub ~= want then return nil end
        end
    elseif kind == "W" then
        local allowed = gear.weapons[sub]
        if not allowed or (allowed == 1 and slot == "Two-Hand") then return nil end
    elseif kind ~= "A" then
        return nil
    end
    local score = 0
    for stat, value in pairs(it[I_STATS]) do score = score + (gear.w[stat] or 0) * value end
    if accessory and score <= 0 then return nil end
    if kind == "W" and gear.melee and sub ~= "Wand" then score = score + it[I_DPS] * 1.5 end
    if kind == "A" then score = score + it[I_ARMOR] * (gear.tank and 0.04 or 0.01) end
    if score <= 0 then return nil end
    return score
end

-- The reward to take from a quest for your class, or nil when nothing is for you.
local function bestFor(questID)
    local level = UnitLevel("player") or 1
    local key = questID * 100 + level
    local cached = bestCache[key]
    if cached ~= nil then return cached or nil end
    local q, best, bestScore = DB[questID], false, 0
    if q then
        for _, list in ipairs({ q[CHOICE] or {}, q[GIVEN] or {}, q[POSSIBLE] or {} }) do
            for _, itemID in ipairs(list) do
                local sc = itemScore(itemID)
                if sc and sc > bestScore then best, bestScore = itemID, sc end
            end
        end
    end
    bestCache[key] = best
    return best or nil
end

---------------------------------------------------------------- chain building

-- Returns the ordered chain, optional steps, omitted count, folded steps and external unlocks.
-- Our page scrolls, so the complete graph can be shown. Each traversal visits a node once.
local function buildChain(start, inLog, noLeads)
    inLog = inLog or {}
    if not DB[start] then return {}, {}, 0, {}, {} end
    local nodes, soft = {}, {}

    local function add(id)
        -- A live quest takes precedence over a stale eligibility mask.
        if nodes[id] or not DB[id] or (not usable(id) and id ~= start and not inLog[id]) then return false end
        nodes[id] = true
        return true
    end

    local function preds(id)
        local q, out = DB[id], {}
        for _, list in ipairs({ q[REQ] or {}, q[REQANY] or {} }) do
            for _, p in ipairs(list) do out[#out + 1] = p end
        end
        return out
    end

    -- Back to the roots, then forward from every root, so the whole chain shows whichever step is selected.
    local roots, seen = {}, {}
    local function back(id)
        if seen[id] then return end
        seen[id] = true
        local ps = preds(id)
        local any = false
        for _, p in ipairs(ps) do
            if usable(p) then any = true; back(p) end
        end
        if not any then roots[#roots + 1] = id end
    end
    back(start)

    -- Everything this chain reaches, so a quest that also needs a quest outside it (a join of two
    -- chains, e.g. Tharil'zun needs Blackrock Menace and Blackrock Blockade) is an unlock, not a step.
    -- A lone breadcrumb (no prereqs, no follow-ups) stands for the chains it sends you to.
    local alone = #preds(start) == 0 and not NEXT[start]
    local leadOn = not noLeads and alone and LEADS_TO[start] or {}
    local reach, todo = {}, {}
    for id in pairs(seen) do reach[id] = true; todo[#todo + 1] = id end
    for _, root in ipairs(leadOn) do
        if usable(root) and not reach[root] then reach[root] = true; todo[#todo + 1] = root end
    end
    while #todo > 0 do
        for _, n in ipairs(NEXT[table.remove(todo)] or {}) do
            if not reach[n] and usable(n) then reach[n] = true; todo[#todo + 1] = n end
        end
    end
    local unlockKind = {}
    local function isJoin(id)
        if seen[id] then return false end
        for _, p in ipairs(DB[id][REQ] or {}) do
            if usable(p) and not reach[p] then return true end
        end
        return false
    end

    -- Walk on through quests already added (start sits mid-chain), but visit each once.
    local walked = {}
    local function forward(id)
        if walked[id] then return end
        walked[id] = true
        for _, n in ipairs(NEXT[id] or {}) do
            if usable(n) and isJoin(n) then
                unlockKind[n] = "needs"
            elseif nodes[n] or add(n) then
                forward(n)
            end
        end
    end
    add(start)
    for _, r in ipairs(roots) do
        add(r)
        forward(r)
    end
    -- Anything between the roots and start that forward() didn't reach (multi-prereq joins).
    for id in pairs(seen) do add(id) end
    -- A lone breadcrumb: follow it to the chains it sends you to. A chain's last step that leads
    -- on lists the next chain under Unlocks instead.
    for _, root in ipairs(leadOn) do
        if add(root) then forward(root) end
    end
    -- Fold optional lead-ins once their destination quest has started. Browse only needs
    -- the static list and can skip this part, including its completion checks.
    local hidden = {}
    if not noLeads then
        local current = {}
        for id in pairs(nodes) do current[#current + 1] = id end
        for _, id in ipairs(current) do
            if LEAD[id] then
                local started = isDone(id) or inLog[id]
                for _, a in ipairs(LEAD[id]) do
                    if add(a) then
                        soft[a] = true
                        if started then hidden[a] = true end
                    end
                end
            end
        end
    end

    -- A quest offered only while its parent is active (e.g. Gregan's #4041 while
    -- doing Donova's #3909, both called The Videre Elixir) is a helper, not a new chain.
    for id in pairs(nodes) do
        if not soft[id] then
            for _, root in ipairs(LEADS_TO[id] or {}) do
                if not nodes[root] and not unlockKind[root] and usable(root) then
                    local r = data.Reqs[root]
                    unlockKind[root] = r and r.parent == id and "helper" or "leads"
                end
            end
        end
    end
    local unlocks = {}
    for id, kind in pairs(unlockKind) do
        if not nodes[id] then unlocks[#unlocks + 1] = { id = id, kind = kind } end
    end
    table.sort(unlocks, function(a, b)
        if DB[a.id][LEVEL] ~= DB[b.id][LEVEL] then return DB[a.id][LEVEL] < DB[b.id][LEVEL] end
        return a.id < b.id
    end)

    -- Topological order (Kahn), ties broken by level then id.
    local indeg, children = {}, {}
    for id in pairs(nodes) do indeg[id], children[id] = 0, {} end
    for id in pairs(nodes) do
        local ps = preds(id)
        for _, a in ipairs(LEAD[id] or {}) do ps[#ps + 1] = a end
        for _, p in ipairs(ps) do
            if nodes[p] and p ~= id then
                indeg[id] = indeg[id] + 1
                table.insert(children[p], id)
            end
        end
    end
    local ready = {}
    for id in pairs(nodes) do if indeg[id] == 0 then ready[#ready + 1] = id end end
    local function before(a, b)
        if DB[a][LEVEL] ~= DB[b][LEVEL] then return DB[a][LEVEL] < DB[b][LEVEL] end
        return a < b
    end
    local list, placed = {}, {}
    while #ready > 0 do
        table.sort(ready, before)
        local id = table.remove(ready, 1)
        list[#list + 1], placed[id] = id, true
        for _, c in ipairs(children[id]) do
            indeg[c] = indeg[c] - 1
            if indeg[c] == 0 then ready[#ready + 1] = c end
        end
    end
    -- Cycles (bad data): append whatever is left.
    local rest = {}
    for id in pairs(nodes) do if not placed[id] then rest[#rest + 1] = id end end
    table.sort(rest, before)
    for _, id in ipairs(rest) do list[#list + 1] = id end
    return list, soft, 0, hidden, unlocks
end

---------------------------------------------------------------- tooltip

local STATE_TEXT = {
    unknown = "No quest data",
    done = "|cff7fbf7fCompleted|r",
    turnin = "|cffffd100In your log - ready to turn in|r",
    inlog = "|cffffd100Already on this quest|r",
    inchain = "|cffffd100Already on this chain|r",   -- Browse: a later step is in your log or done
    available = "|cff40ff40You can take it now|r",
    lowlevel = "|cffff6060Available at level %s|r",
    locked = "|cff9d9d9dLocked|r",
    closed = "|cffff6060Can't be taken|r",
}


-- Questie's data can miss a requirement (new Forever quests especially): the header says what the ticks are based on.
Req.HEADER = "|cffffd100Requirements|r |cff9d9d9d(from Questie and the quest text)|r"

-- Requirement lines with a tick / cross (/ "?" when the game can't tell), indented under Req.HEADER, for a quest
-- you haven't taken yet; nil for quests done or in your log. The verdict is the state line above them.
function Req.lines(id, state, inLog)
    if state ~= "available" and state ~= "lowlevel" and state ~= "locked" and state ~= "closed" then return nil end
    local out = {}
    for _, c in ipairs(Req.list(id, inLog)) do
        local mark = "|TInterface\\RaidFrame\\ReadyCheck-" .. (c.ok == true and "Ready" or c.ok == false and "NotReady" or "Waiting") .. ":0|t"
        local color = c.ok == true and "bbbbbb" or c.ok == false and "ff8080" or "9d9d9d"
        out[#out + 1] = ("   %s |cff%s%s|r"):format(mark, color, c.text)
    end
    return #out > 0 and out or nil
end

-- One line explaining what a quest is waiting for, or nil; for a closed quest also the bare reason.
local function blockerLine(id, state, inLog)
    local q = DB[id]
    if not q then return end
    local lvl = (UnitLevel("player") or 1) < q[MINLEVEL] and (" (and level %s)"):format(Info.minText(id)) or ""
    if state == "closed" then
        local reason = Req.closed(id, inLog) or ""
        return "|cffff8080Can't take it:|r " .. reason, reason
    elseif state == "locked" then
        local parts = {}
        inLog = inLog or questsInLog()
        local quests = missingText(id, inLog)
        if quests ~= "" then parts[1] = quests end
        for _, c in ipairs(Req.list(id, inLog)) do
            if c.ok == false and not c.base then parts[#parts + 1] = c.text end
        end
        return "|cffff8080Needs:|r " .. table.concat(parts, ", ") .. lvl
    elseif state == "lowlevel" then
        return ("|cffff8080Needs:|r level %s (you're %d)"):format(Info.minText(id), UnitLevel("player") or 1)
    end
end

-- Highest quest level that is grey (no XP worth having) at player level `pl` (Classic rule).
local function greyLevel(pl)
    if pl <= 5 then return 0 end
    if pl <= 39 then return pl - math.floor(pl / 10) - 5 end
    return pl - math.floor(pl / 5) - 1
end

-- Match the client's difficulty colors in both badges and filters.
function Info.isGrey(level, myLevel)
    if not level or level <= 0 then return false end
    if GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and c and c.r then return math.abs(c.r - c.g) < 0.05 and math.abs(c.g - c.b) < 0.05 end
    end
    return level <= greyLevel(myLevel)
end

-- Static chain shape per root (lead-ins left out, and a lead-in doesn't absorb the chain it sends
-- you to: both get their own row); states are worked out on each draw.
local chainCache = {}
local function chainOf(id)
    local c = chainCache[id]
    if not c then
        local list = buildChain(id, {}, true)
        local best, score
        for _, q in ipairs(list) do
            local item = bestFor(q)
            if item and (not best or itemScore(item) > score) then best, score = item, itemScore(item) end
        end
        c = { list = list, best = best }
        chainCache[id] = c
    end
    return c
end

-- A quest Browse lists for its zone: a chain's first quest, or a single quest.
function Info.isStart(id)
    local q = DB[id]
    if not q then return false end
    local step = tonumber(q[NAME]:match("%((%d+)/%d+%)$"))
    -- "(3/9)" without prerequisites is a gap in the data, not a chain start.
    return not q[REQ] and not q[REQANY] and usable(id) and not (step and step > 1)
end

-- Forever's quest log holds 40 quests: when it's full, nothing can be picked up until you drop or turn one in.
Info.LOG_MAX = math.max(40, (C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept
    and C_QuestLog.GetMaxNumQuestsCanAccept()) or 0)   -- Forever: 40; a client constant can be lower (retail 35)
-- "Reputation: Kirin Tor +250, Brotherhood of the Horse +150" (base amounts, before Diplomat and buffs); nil if none.
-- The other side's cities and battleground factions: Questie lists some on one-side quests (State Secrets: Orgrimmar
-- for Alliance; Hilary's Necklace: Stormwind for Horde, a fix Questie applies per side at runtime). Player test.
Info.SIDE_FACTION = { [47] = "A", [54] = "A", [69] = "A", [72] = "A", [930] = "A", [471] = "A", [509] = "A", [730] = "A",
    [890] = "A", [68] = "H", [76] = "H", [81] = "H", [530] = "H", [911] = "H", [510] = "H", [729] = "H", [889] = "H" }

function Info.repText(id)
    data:details(id)
    local r = Info.REP[id]
    if not r then return nil end
    local gains, losses = {}, {}   -- gains first: Strange Alliance read as a Magram quest (player test)
    for i = 1, #r - 1, 2 do
        local fid, v = r[i], r[i + 1]
        local side = Info.SIDE_FACTION[fid]
        if side and side ~= mySide then v = 0 end
        -- The client's name first (localized, "Shen'dralar"); Questie's enum name for ones it doesn't know.
        local name
        do
            local ok, n = pcall(function()
                local d = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(fid)
                if d and d.name then return d.name end
                return GetFactionInfoByID and (GetFactionInfoByID(fid))
            end)
            name = ok and type(n) == "string" and n ~= "" and n or Info.FACTION[fid]
        end
        -- Spillover to capitals comes in quarters (12.5): the game drops the fraction (data audit).
        local amount = type(v) == "number" and math.floor(math.abs(v)) or 0
        if name and amount > 0 then
            if v < 0 then losses[#losses + 1] = ("%s |cffff6060-%d|r"):format(name, amount)
            else gains[#gains + 1] = ("%s +%d"):format(name, amount) end
        end
    end
    for _, l in ipairs(losses) do gains[#gains + 1] = l end
    if #gains == 0 then return nil end
    return "|cffffd100Reputation:|r " .. table.concat(gains, ", ")
end

-- The "on it" line for a quest in your log: its icon and state, or that it failed.
function Info.onItLine(id, state, inLog)
    local e = (inLog or questsInLog())[id]
    if e and e.failed then return "|cffff8080Failed: abandon it and take it again|r" end
    return STATE_TEXT[state]
end

-- Your progress lines from the quest log ("0/1 Zalfan Moonshadow slain"), green when done; nil if not in it.
function Info.progress(id, inLog)
    local e = (inLog or questsInLog())[id]
    if not e or e.failed then return nil end
    local out = {}
    local function add(text, finished)
        if type(text) == "string" and not text:find("^%s*[:%(]") and not text:find("^%s*%d+/%d+%s*$")
            and text:find("%S") then
            out[#out + 1] = (finished and "   |cff40ff40%s|r" or "   |cffffffff%s|r"):format(text)
        end
    end
    local ok, objs = pcall(function() return C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id) end)
    if ok and type(objs) == "table" then
        for _, o in ipairs(objs) do add(o.text, o.finished) end
    end
    if #out == 0 and e.index and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
        for j = 1, GetNumQuestLeaderBoards(e.index) or 0 do
            local text, _, finished = GetQuestLogLeaderBoard(j, e.index)
            add(text, finished)
        end
    end
    return #out > 0 and out or nil
end

function Info.logFull(inLog)
    local n
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then n = select(2, C_QuestLog.GetNumQuestLogEntries()) end
    if not n and GetNumQuestLogEntries then n = select(2, GetNumQuestLogEntries()) end
    if not n then   -- no count from the game: the lines we can see
        n = 0
        for _ in pairs(inLog or questsInLog()) do n = n + 1 end
    end
    return n >= Info.LOG_MAX
end

-- Started chains follow the next pickup location. Instances count toward their entrance zone.
function Info.chainZone(id, inf)
    local z = inf.started and not inf.finished and DB[inf.nextStep][ZONE] or ""
    if z == "" then z = DB[id][ZONE] end
    local e = data.Entrance[z]
    return e and e[1] or z
end

-- Progress of the chain starting at `id`: steps done, whether you're on it, its next step, whether you can take that
-- now (canDo), and takeNow = canDo, not grey and a leveling quest: Browse's green rows and the zone picker's count.
function Info.chainInfo(id, inLog, myLevel)
    if not DB[id] then return nil end
    inLog = inLog or questsInLog()
    myLevel = myLevel or UnitLevel("player") or 1
    local c = chainOf(id)
    local done, started, nextStep, logged, shut = 0, false, nil, false, 0
    local requirementsMet, unknown
    for _, q in ipairs(c.list) do
        if isDone(q) then
            done, started = done + 1, true
        else
            local closed, skipped, met, unsure
            if inLog[q] then
                started, logged = true, true
            else
                closed, skipped, met, unsure = Req.check(q, inLog)
            end
            if closed then
                -- An active follow-up can temporarily prevent taking an earlier step.
                -- Permanently excluded alternatives are not part of the player's total.
                if not skipped then shut = shut + 1 end
            elseif not nextStep then
                nextStep, requirementsMet, unknown = q, met, unsure
            end
        end
    end
    local inf = { c = c, done = done, started = started, logged = logged, finished = nextStep == nil, nextStep = nextStep or id,
                  steps = #c.list - shut }   -- steps on your path: closed ones (the other either/or choice) left out
    local nl = DB[inf.nextStep][LEVEL]
    inf.nextLevel = nl
    -- Strictly true/false: a nil here made the sort below inconsistent (rows out of level order).
    inf.canDo = (requirementsMet and prereqsDone(nextStep) and DB[nextStep][MINLEVEL] <= myLevel) or false
    -- Only count known pickups. Item starts require a drop and a missing giver is unverifiable.
    inf.takeNow = inf.canDo and not inf.logged and not Info.SKIP[inf.nextStep] and not Info.ITEM[inf.nextStep]
        and not unknown
        and (DB[inf.nextStep][GIVER] or "") ~= ""
        and not Info.isGrey(nl, myLevel)
    return inf
end

-- Character-specific shape and gear can be reused across log changes. Refresh them when
-- the player levels up, and refresh the set of known factions on reputation changes.
function M.invalidate()
    chainCache, bestCache = {}, {}
    Req.met_factions = nil
end

function M.init()
    M.invalidate()
    mySide = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local _, classFile, classID = UnitClass("player")
    myClassFile = classFile
    local _, _, raceID = UnitRace("player")
    myClassMask = 2 ^ ((classID or 1) - 1)
    local SKYBORNE = { [95] = 32, [96] = 33 }
    myRaceMask = 2 ^ (SKYBORNE[raceID] or ((raceID or 1) - 1))
    data:connect()
end

M.Info, M.Req, M.STATE_TEXT = Info, Req, STATE_TEXT
M.buildChain, M.chainOf = buildChain, chainOf
M.questsInLog, M.selectedQuest = questsInLog, selectedQuest
M.usable, M.questState, M.isDone = usable, questState, isDone
M.bestFor, M.itemScore = bestFor, itemScore
M.objectiveText, M.blockerLine = objectiveText, blockerLine
M.money, M.levelTag, M.place = money, levelTag, place
