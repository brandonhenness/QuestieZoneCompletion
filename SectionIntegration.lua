local _, ns = ...

-- Extend real Questie headers. Their existing anchor chain moves the quest
-- rows below our bar, so all quest controls and scrolling remain native.
local Integration = {}
ns.SectionIntegration = Integration

local options, currentContext, busy, reflowing, pendingReflow
local correctLastHeader
local records, requested = {}, {}
local hooks = setmetatable({}, {__mode = "k"})
local lastMatched, lastCount = false, 0
local interactionContext, settlingContext
local interactionGeneration = 0

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function sameHeight(left, right)
    return finite(left) and finite(right) and math.abs(left - right) < 0.01
end

local function inCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown()
end

local function request(name)
    if type(ns[name]) == "function" then pcall(ns[name], ns) end
end

local function validGroup(value)
    return finite(value) and value ~= 0 and value % 1 == 0
end

local function context()
    local ok, result = pcall(function()
        if not ns.Adapter or type(ns.Adapter.GetTrackerSectionContext) ~= "function" then return nil end
        local ctx = ns.Adapter:GetTrackerSectionContext()
        if not ctx or type(ctx.profile) ~= "table" or type(ctx.char) ~= "table" then return nil end
        local needed = {
            {ctx.pool, {"ResetLinesForChange", "GetCurrentLine", "GetFirstLine"}},
            {ctx.section, {"Draw"}}, {ctx.tracker, {"UpdateHeight", "UpdateFormatting"}},
            {ctx.baseFrame, {"GetHeight", "SetHeight"}}, {ctx.questFrame, {"GetHeight", "SetHeight"}},
            {ctx.questFrame and ctx.questFrame.ScrollChildFrame, {"GetHeight", "SetHeight"}},
        }
        for _, entry in ipairs(needed) do
            if not entry[1] then return nil end
            for _, name in ipairs(entry[2]) do
                if type(entry[1][name]) ~= "function" then return nil end
            end
        end
        return ctx
    end)
    return ok and result or nil
end

local function sameContext(left, right)
    return left and right and left.pool == right.pool and left.section == right.section
        and left.tracker == right.tracker and left.baseFrame == right.baseFrame and left.questFrame == right.questFrame
end

local function physicalInteraction(ctx)
    if not ctx then return false end
    local base, frame = ctx.base or {}, ctx.baseFrame or {}
    return base.isSizing == true or base.isMoving == true or frame.isSizing == true or frame.isMoving == true
end

local function settle(ctx)
    interactionContext = nil
    settlingContext = ctx
    interactionGeneration = interactionGeneration + 1
    local generation = interactionGeneration
    local function finish()
        if generation ~= interactionGeneration then return end
        settlingContext = nil
        if physicalInteraction(ctx) then
            interactionContext = ctx
            return
        end
        request("RequestLayoutRefresh")
    end
    -- Native stop saves its anchor and queues a full tracker update after .12s.
    -- Let that update finish before an already queued repaint can resize rows.
    if not C_Timer or type(C_Timer.After) ~= "function" or not pcall(C_Timer.After, 0.2, finish) then finish() end
end

local function interacting(ctx)
    if not ctx then return false end
    if physicalInteraction(ctx) then
        if not sameContext(interactionContext, ctx) then
            interactionGeneration = interactionGeneration + 1
            interactionContext, settlingContext = ctx, nil
        end
        return true
    end
    if sameContext(interactionContext, ctx) then settle(ctx) end
    return sameContext(settlingContext, ctx) and true or false
end

local function isOwned(record)
    local line = record.line
    return line.mode == "zone" and line.expandZone and line.expandZone.zoneId == record.key
end

local function hide(record)
    if record.widget and type(record.widget.Hide) == "function" then pcall(record.widget.Hide, record.widget) end
end

local function restore(record)
    hide(record)
    local ok, changed = pcall(function()
        if isOwned(record) then
            local height = record.line:GetHeight()
            if sameHeight(height, record.applied) or sameHeight(height, record.previous) then
                record.line:SetHeight(record.native)
                return not sameHeight(height, record.native)
            end
        end
        return false
    end)
    if not ok then Integration.lastError = tostring(changed) end
    return ok and changed or false
end

local function reflow(ctx)
    if not ctx or inCombat() or interacting(ctx) then return false end
    -- UpdateHeight dereferences both visible endpoints. Never invoke it for an
    -- empty, hidden/reused pool, or during an unfinished native draw.
    local ok, ready = pcall(function()
        if ctx.char.isTrackerExpanded ~= true then return false end
        local first, last = ctx.pool.GetFirstLine(), ctx.pool.GetCurrentLine()
        return first and last and first.mode and last.mode and first.label and last.label
            and type(first.GetTop) == "function" and type(last.GetBottom) == "function"
            and finite(first:GetTop()) and finite(last:GetBottom())
    end)
    if not ok or not ready then return false end
    reflowing = true
    local updated, err = pcall(ctx.tracker.UpdateHeight, ctx.tracker)
    reflowing = false
    if not updated then Integration.lastError = tostring(err) end
    return updated
end

local function clear(recalculate)
    local changed = false
    for _, record in pairs(records) do changed = restore(record) or changed end
    records = {}
    requested = {}
    if changed then pendingReflow = currentContext end
    if recalculate and pendingReflow and reflow(pendingReflow) then pendingReflow = nil end
    lastMatched, lastCount = false, 0
end

local function complete(progress)
    return progress.status == "ready" and finite(progress.completed) and finite(progress.total)
        and progress.total > 0 and progress.completed >= progress.total and (progress.unknown or 0) == 0
end

local function enabled()
    local settings = ns.settings or {}
    return settings.visible and settings.attachToTracker and settings.trackerPlacement == "embedded"
end

local function sections()
    if not ns.Adapter or type(ns.Adapter.GetTrackerSections) ~= "function" then return nil end
    local ok, result = pcall(ns.Adapter.GetTrackerSections, ns.Adapter)
    return ok and type(result) == "table" and result or nil
end

local function layout(ctx, recalculate)
    if interacting(ctx) then return lastMatched, lastCount end
    local entries = sections()
    if not entries then clear(recalculate); return false, 0 end
    local selected, waiting, changed, matched, count = {}, {}, false, false, 0
    local settings = ns.settings
    for _, section in ipairs(entries) do
        local id, line = section.groupId, section.line
        if validGroup(id) and line and line.mode == "zone" and line.expandZone
            and line.expandZone.zoneId == section.key and type(line.GetHeight) == "function" and type(line.SetHeight) == "function" then
            local isCurrent = options.current and options.current.zoneId == id
            matched = matched or isCurrent
            local chosen = isCurrent or settings.sectionScope == "all"
            local progress = isCurrent and options.current or options.progress[id]
            if progress then requested[id] = nil end
            if chosen and not progress then waiting[id] = true end
            if chosen and not progress and not requested[id] then
                requested[id] = true
                request("RequestRefresh")
            end
            if chosen and progress and not (settings.hideComplete and complete(progress)) then
                local record = records[line]
                if record and record.key ~= section.key then restore(record); records[line] = nil; record = nil end
                local currentHeight = line:GetHeight()
                local native = record and sameHeight(currentHeight, record.applied) and record.native or currentHeight
                if not finite(native) or native < 0 then error("Questie's header height is unavailable.") end
                section.collapsed = ctx.char.collapsedZones and ctx.char.collapsedZones[section.key] and true or false
                local widget, extra = options.renderer(section, progress)
                if widget and finite(extra) and extra >= 0 and extra <= 256 then
                    record = record or {line = line, key = section.key, native = native}
                    record.widget, record.native, record.extra = widget, native, extra
                    record.previous, record.applied = currentHeight, native + extra
                    records[line], selected[line] = record, true
                    if not sameHeight(currentHeight, record.applied) then
                        line:SetHeight(record.applied)
                        changed = true
                    end
                    -- The renderer controls bar visibility for collapsed
                    -- native headers; its adjacent count can stay visible.
                    if type(widget.Show) == "function" then widget:Show() end
                    count = count + 1
                end
            end
        end
    end
    for line, record in pairs(records) do
        if not selected[line] then
            changed = restore(record) or changed
            records[line] = nil
        end
    end
    for id in pairs(requested) do
        if not waiting[id] then requested[id] = nil end
    end
    lastMatched, lastCount = matched, count
    if recalculate and (changed or pendingReflow) and reflow(ctx) then pendingReflow = nil end
    return lastMatched, lastCount
end

correctLastHeader = function(ctx)
    if inCombat() or interacting(ctx) or ctx.char.isTrackerExpanded ~= true then return end
    local line = ctx.pool.GetCurrentLine()
    local record = line and records[line]
    if not record or not isOwned(record) or record.extra <= 0 then return end
    -- Questie's UpdateHeight removes every final row's padding, even when that
    -- row is a collapsed zone header. Restore only our extension and add its
    -- missing height to content/viewport once before a compact fallback hook.
    local native = line:GetHeight()
    record.native, record.previous, record.applied = native, native, native + record.extra
    local child, base, viewport = ctx.questFrame.ScrollChildFrame, ctx.baseFrame, ctx.questFrame
    local limit = ctx.profile.TrackerHeight
    if not finite(limit) or limit <= 0 then
        local ratio = ctx.profile.trackerHeightRatio
        local screen = type(GetScreenHeight) == "function" and GetScreenHeight() or nil
        if not finite(screen) or not finite(ratio) or ratio <= 0 then error("Questie's tracker height limit is unavailable.") end
        limit = screen * ratio
    end
    local baseHeight, viewportHeight, childHeight = base:GetHeight(), viewport:GetHeight(), child:GetHeight()
    local growth = math.min(record.extra, math.max(0, limit - baseHeight))
    if ctx.base and ctx.base.isSizing then growth = 0 end
    local changes = {{line, native, record.applied}, {child, childHeight, childHeight + record.extra},
        {base, baseHeight, baseHeight + growth}, {viewport, viewportHeight, viewportHeight + growth}}
    local ok, err = pcall(function()
        for _, change in ipairs(changes) do change[1]:SetHeight(change[3]) end
    end)
    if not ok then
        for _, change in ipairs(changes) do
            pcall(function()
                if sameHeight(change[1]:GetHeight(), change[3]) then change[1]:SetHeight(change[2]) end
            end)
        end
        error(err, 0)
    end
end

local observed
local function observe(ctx)
    if type(hooksecurefunc) ~= "function" then return false end
    local targets = {{ctx.pool, "ResetLinesForChange", "reset"}, {ctx.section, "Draw", "draw"},
        {ctx.tracker, "UpdateHeight", "height"}, {ctx.tracker, "UpdateFormatting", "format"}}
    for _, target in ipairs(targets) do
        local owner, name, kind = target[1], target[2], target[3]
        hooks[owner] = hooks[owner] or {}
        if not hooks[owner][name] then
            local ok = pcall(hooksecurefunc, owner, name, function() observed(kind, owner) end)
            if not ok then return false end
            hooks[owner][name] = true
        end
    end
    -- Questie's frame scripts can retain the original handler references, so
    -- observe the actual sizer scripts as well as direct module calls.
    if type(ctx.base) == "table" then
        for _, name in ipairs({"OnResizeStart", "OnDragStart", "OnResizeStop", "OnDragStop", "Update"}) do
            hooks[ctx.base] = hooks[ctx.base] or {}
            if type(ctx.base[name]) == "function" and not hooks[ctx.base][name] then
                local kind = name
                local ok = pcall(hooksecurefunc, ctx.base, name, function(...) observed(kind, ctx.base, ...) end)
                if ok then hooks[ctx.base][name] = true end
            end
        end
        local scripts = {
            {ctx.baseFrame, "OnMouseDown", "OnDragStart"}, {ctx.baseFrame, "OnMouseUp", "OnDragStop"},
            {ctx.baseFrame.sizer, "OnMouseDown", "OnResizeStart"}, {ctx.baseFrame.sizer, "OnMouseUp", "OnResizeStop"},
            {ctx.questFrame, "OnDragStart", "OnDragStart"}, {ctx.questFrame, "OnDragStop", "OnDragStop"},
            {ctx.headerFrame and ctx.headerFrame.trackedQuests, "OnDragStart", "OnDragStart"},
            {ctx.headerFrame and ctx.headerFrame.trackedQuests, "OnDragStop", "OnDragStop"},
            {ctx.headerFrame and ctx.headerFrame.questieIcon, "OnDragStart", "OnDragStart"},
            {ctx.headerFrame and ctx.headerFrame.questieIcon, "OnDragStop", "OnDragStop"},
        }
        for _, entry in ipairs(scripts) do
            local frame, script, kind = entry[1], entry[2], entry[3]
            if frame and type(frame.HookScript) == "function" then
                hooks[frame] = hooks[frame] or {}
                if not hooks[frame][script] then
                    local ok = pcall(frame.HookScript, frame, script, function(...) observed(kind, ctx.base, ...) end)
                    if ok then hooks[frame][script] = true end
                end
            end
        end
    end
    return true
end

observed = function(kind, owner, _, button)
    if not options or not currentContext then return end
    if owner ~= currentContext.pool and owner ~= currentContext.section and owner ~= currentContext.tracker
        and owner ~= currentContext.base then return end
    if owner == currentContext.base then
        if inCombat() then return end
        if physicalInteraction(currentContext) then
            interacting(currentContext)
        elseif sameContext(interactionContext, currentContext)
            or ((kind == "OnResizeStart" or kind == "OnResizeStop") and button == "RightButton"
                and currentContext.profile.TrackerWidth == 0 and currentContext.profile.TrackerHeight == 0) then
            settle(currentContext)
        end
        return
    end
    if busy then
        if kind == "height" and reflowing then
            local ok, err = pcall(correctLastHeader, currentContext)
            if not ok then
                Integration.lastError = tostring(err)
                clear(false)
                request("RequestLayoutRefresh")
            end
        end
        return
    end
    if inCombat() then return end
    busy = true
    local beforeMatched, beforeCount = lastMatched, lastCount
    local ok, err = pcall(function()
        if kind == "reset" then
            interacting(currentContext)
            -- Native reset has already removed identities. A later draw can
            -- reuse any of these rows as an objective: hide our children now.
            for _, record in pairs(records) do hide(record) end
            records = {}
            pendingReflow = nil
            lastMatched, lastCount = false, 0
            return
        end
        if interacting(currentContext) then return end
        local ctx = context()
        if not sameContext(currentContext, ctx) or not enabled() then clear(false); return end
        currentContext = ctx
        if kind == "height" then
            correctLastHeader(ctx)
        elseif kind == "draw" then
            layout(ctx, false)
        elseif kind == "format" then
            -- Formatting is also used without a new quest draw (font/width
            -- changes). Only request a repaint; never recategorize data here.
            request("RequestLayoutRefresh")
        end
    end)
    if not ok then
        Integration.lastError = tostring(err)
        clear(false)
        request("RequestLayoutRefresh")
    elseif (beforeMatched ~= lastMatched or beforeCount ~= lastCount) and not interacting(currentContext) then
        request("RequestLayoutRefresh")
    end
    busy = false
end

function Integration:Refresh(current, progress, renderer)
    options = {current = current, progress = progress or {}, renderer = renderer}
    if inCombat() then return lastMatched, lastCount end
    local latest = context()
    if interacting(latest or currentContext) then
        if latest and not currentContext then currentContext = latest; pcall(observe, latest) end
        return lastMatched, lastCount
    end
    busy = true
    local ok, matched, count = pcall(function()
        local ctx = context()
        if not enabled() or not ctx or type(renderer) ~= "function" then
            clear(true)
            currentContext = nil
            return false, 0
        end
        if currentContext and not sameContext(currentContext, ctx) then clear(true) end
        currentContext = ctx
        if not observe(ctx) then clear(true); return false, 0 end
        if ctx.char.isTrackerExpanded ~= true then clear(false); return false, 0 end
        return layout(ctx, true)
    end)
    if not ok then
        self.lastError = tostring(matched)
        clear(true)
        matched, count = false, 0
    end
    busy = false
    return matched, count
end

function Integration:Clear()
    if inCombat() or interacting(context() or currentContext) then return false end
    busy = true
    clear(true)
    options, currentContext = nil, nil
    busy = false
    return true
end

function Integration:IsInteracting()
    local ok, result = pcall(function() return interacting(context() or currentContext) end)
    return ok and result or false
end
