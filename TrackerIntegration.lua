local _, ns = ...

-- Questie owns the tracker. Reserve space around its existing quest viewport;
-- never insert a pooled quest row or replace one of its layout functions.
local Integration = {}
ns.TrackerIntegration = Integration

local GAP = 4
local active, busy
local hooks = setmetatable({}, {__mode = "k"})

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function sameHeight(left, right)
    return finite(left) and finite(right) and math.abs(left - right) < 0.01
end

local function inCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown()
end

local function changing(ctx)
    local base, frame = ctx and ctx.base, ctx and ctx.baseFrame
    return (base and (base.isSizing == true or base.isMoving == true))
        or (frame and (frame.isSizing == true or frame.isMoving == true)) or false
end

local function interacting(state)
    return state and (state.settling or changing(state.context)) or false
end

local function points(frame)
    local result = {}
    for index = 1, frame:GetNumPoints() do result[index] = {frame:GetPoint(index)} end
    return result
end

local function samePoints(left, right)
    if #left ~= #right then return false end
    for index, point in ipairs(left) do
        for field = 1, 5 do
            if point[field] ~= right[index][field]
                and not (field >= 4 and sameHeight(point[field], right[index][field])) then return false end
        end
    end
    return true
end

local function setPoints(frame, anchors)
    frame:ClearAllPoints()
    for _, point in ipairs(anchors) do frame:SetPoint(unpack(point)) end
end

local function readContext()
    if not ns.Adapter or type(ns.Adapter.GetTrackerIntegration) ~= "function" then return nil end
    local ok, result = pcall(ns.Adapter.GetTrackerIntegration, ns.Adapter)
    if not ok or type(result) ~= "table" then return nil end
    local required = {
        {result.baseFrame, {"GetHeight", "SetHeight"}},
        {result.headerFrame, {"GetHeight"}},
        {result.questFrame, {"GetHeight", "SetHeight", "GetNumPoints", "GetPoint", "ClearAllPoints", "SetPoint"}},
    }
    for _, entry in ipairs(required) do
        if not entry[1] then return nil end
        for _, name in ipairs(entry[2]) do
            if type(entry[1][name]) ~= "function" then return nil end
        end
    end
    if not result.questFrame.ScrollChildFrame or type(result.profile) ~= "table" or type(result.char) ~= "table"
        or type(result.hasQuests) ~= "function" or type(result.tracker) ~= "table"
        or type(result.quest) ~= "table" or type(result.header) ~= "table" then return nil end
    return result
end

local function context()
    local ok, result = pcall(readContext)
    return ok and result or nil
end

local function sameContext(left, right)
    return left and right and left.baseFrame == right.baseFrame and left.headerFrame == right.headerFrame
        and left.questFrame == right.questFrame and left.tracker == right.tracker and left.quest == right.quest
end

local function restore(state)
    local applied, pending = state.applied, state.pending
    if not applied and not pending then return end
    local ctx = state.context
    -- Do not undo a later position/size supplied by another addon.
    local firstError
    local function attempt(callback)
        local ok, err = pcall(callback)
        if not ok then firstError = firstError or tostring(err) end
    end
    attempt(function()
        local current = points(ctx.questFrame)
        if (applied and samePoints(current, applied.points)) or (pending and samePoints(current, pending.points))
            or (pending and pending.anchorsTouched and #current == 0) then
            setPoints(ctx.questFrame, state.native.points)
        end
    end)
    attempt(function()
        local current = ctx.baseFrame:GetHeight()
        if (applied and sameHeight(current, applied.baseHeight)) or (pending and sameHeight(current, pending.baseHeight)) then
            ctx.baseFrame:SetHeight(state.native.baseHeight)
        end
    end)
    attempt(function()
        local current = ctx.questFrame:GetHeight()
        if (applied and sameHeight(current, applied.questHeight)) or (pending and sameHeight(current, pending.questHeight)) then
            ctx.questFrame:SetHeight(state.native.questHeight)
        end
    end)
    state.applied, state.pending = nil, nil
    if firstError then error(firstError, 0) end
end

local function requestLayout()
    if type(ns.RequestLayoutRefresh) == "function" then pcall(ns.RequestLayoutRefresh, ns) end
end

local function settle(state)
    state.gestureSerial = (state.gestureSerial or 0) + 1
    local serial = state.gestureSerial
    state.settling = true
    local function finished()
        if active ~= state or state.gestureSerial ~= serial or changing(state.context) then return end
        state.settling = false
        requestLayout()
    end
    -- Questie queues its final redraw 0.12 seconds after persisting movement.
    -- Let that native update finish before resampling our reservation once.
    if C_Timer and type(C_Timer.After) == "function" then
        local ok = pcall(C_Timer.After, 0.2, finished)
        if not ok then state.settling = false; requestLayout() end
    else
        state.settling = false
        requestLayout()
    end
end

local function release()
    if not active then return end
    local previous = active
    -- An incompatible frame can also fail during cleanup. Release ownership
    -- first so a post-hook never gets stuck recursively repairing that frame.
    active = nil
    local ok, err = pcall(restore, previous)
    if not ok then Integration.lastError = tostring(err) end
end

local function apply(state)
    local ctx = context()
    if not sameContext(state.context, ctx) then return false end
    state.context = ctx -- AceDB may have replaced the profile table.
    -- Native resize ticks persist the current frame dimensions before drawing.
    -- Writing even an old correct height here can become its next saved size.
    if interacting(state) then return true end
    if not inCombat() and state.widget:GetParent() ~= ctx.baseFrame then state.widget:SetParent(ctx.baseFrame) end
    if ctx.char.isTrackerExpanded ~= true then
        if not inCombat() then restore(state) end
        state.widget:Hide()
        return true
    end
    if inCombat() then return true end

    local hasQuests = ctx.hasQuests() and true or false
    local headerShown = ctx.profile.trackerHeaderEnabled or (ctx.profile.alwaysShowTracker and not hasQuests)
    local baseHeight, questHeight = state.native.baseHeight, state.native.questHeight
    if not finite(baseHeight) or not finite(questHeight) or baseHeight <= 0 or questHeight < 0 then return false end
    if not hasQuests then
        -- With no rows Questie skips UpdateHeight. Keep its visibility policy,
        -- but do not preserve an obsolete viewport from the previous quest log.
        baseHeight = (headerShown and ctx.headerFrame:GetHeight() or 0) + 20
        questHeight = 0
    end
    local limit = ctx.profile.TrackerHeight
    if not finite(limit) or limit <= 0 then
        local screenHeight = type(GetScreenHeight) == "function" and GetScreenHeight() or nil
        local ratio = ctx.profile.trackerHeightRatio
        if not finite(screenHeight) or screenHeight <= 0 or not finite(ratio) or ratio <= 0 then return false end
        limit = screenHeight * ratio
    end
    local reserve = state.height + GAP
    local growth = math.min(reserve, math.max(0, limit - baseHeight))
    local viewport = questHeight - (reserve - growth)
    if hasQuests and viewport < 1 then return false end
    if not hasQuests and growth < reserve then return false end

    local nativePoint = state.native.points[1]
    if #state.native.points ~= 1 or not nativePoint then return false end
    local bottom = nativePoint[1] == "BOTTOMLEFT"
    if not bottom and nativePoint[1] ~= "TOPLEFT" then return false end
    if not finite(nativePoint[4]) or not finite(nativePoint[5]) then return false end
    local adjusted = {nativePoint[1], nativePoint[2], nativePoint[3], nativePoint[4],
        nativePoint[5] + (bottom and reserve or -reserve)}

    -- Anchor to Questie's own native content origin, so headerless and bottom
    -- layouts follow exactly the same direction as the quest viewport.
    local scale = type(state.widget.GetScale) == "function" and state.widget:GetScale() or 1
    if not finite(scale) or scale <= 0 then return false end
    state.widget:ClearAllPoints()
    if bottom then
        state.widget:SetPoint("BOTTOMLEFT", nativePoint[2], nativePoint[3], nativePoint[4] / scale, nativePoint[5] / scale)
    else
        state.widget:SetPoint("TOPLEFT", nativePoint[2], nativePoint[3], nativePoint[4] / scale, nativePoint[5] / scale)
    end
    -- Record both old and intended geometry before the first native frame
    -- mutation so a failure partway through can undo whichever writes landed.
    state.pending = {points = {adjusted}, baseHeight = baseHeight + growth, questHeight = math.max(1, viewport)}
    state.pending.anchorsTouched = true
    setPoints(ctx.questFrame, state.pending.points)
    ctx.baseFrame:SetHeight(state.pending.baseHeight)
    ctx.questFrame:SetHeight(state.pending.questHeight)
    state.applied, state.pending = state.pending, nil
    state.widget:Show()
    return true
end

local function observed(kind, owner, _, button)
    if not active or busy then return end
    local state = active
    if owner ~= state.context.tracker and owner ~= state.context.quest and owner ~= state.context.header
        and owner ~= state.context.base then return end
    if kind == "start" then
        if changing(state.context) then
            state.gestureSerial = (state.gestureSerial or 0) + 1
        elseif button == "RightButton" then
            settle(state) -- Native sizer reset has no isSizing phase.
        end
        return
    elseif kind == "stop" then
        if not changing(state.context) then settle(state) end
        return
    end
    busy = true
    local ok, supported = pcall(function()
        if kind == "position" then state.native.points = points(state.context.questFrame) end
        if kind == "height" then
            state.native.baseHeight = state.context.baseFrame:GetHeight()
            state.native.questHeight = state.context.questFrame:GetHeight()
        end
        return apply(state)
    end)
    if not ok or not supported then
        Integration.lastError = not ok and tostring(supported) or "Questie's tracker layout is unavailable."
        if not inCombat() and not interacting(state) then
            release()
            pcall(state.widget.Hide, state.widget)
        end
        requestLayout()
    end
    busy = false
end

local function observe(ctx)
    if type(hooksecurefunc) ~= "function" then return false end
    local targets = {
        {ctx.quest, "PositionTrackedQuestsFrame", "position"},
        {ctx.tracker, "UpdateHeight", "height"},
        {ctx.tracker, "UpdateWidth", "layout"},
        {ctx.tracker, "UpdateFormatting", "layout"},
        {ctx.header, "Update", "layout"},
    }
    if ctx.base then
        for _, name in ipairs({"OnResizeStart", "OnDragStart", "OnResizeStop", "OnDragStop"}) do
            if type(ctx.base[name]) == "function" then
                targets[#targets + 1] = {ctx.base, name, name:find("Start") and "start" or "stop"}
            end
        end
    end
    for _, entry in ipairs(targets) do
        local owner, name, kind = entry[1], entry[2], entry[3] or "layout"
        if type(owner[name]) ~= "function" then return false end
        hooks[owner] = hooks[owner] or {}
        if not hooks[owner][name] then
            local ok = pcall(hooksecurefunc, owner, name, function(...) observed(kind, owner, ...) end)
            if not ok then return false end
            hooks[owner][name] = true
        end
    end
    -- Native frames store drag/resize function references during Initialize,
    -- before this addon installs table observers. Observe those scripts too.
    local scripts = {
        {ctx.baseFrame, "OnMouseDown", "start"}, {ctx.baseFrame, "OnMouseUp", "stop"},
        {ctx.baseFrame.sizer, "OnMouseDown", "start"}, {ctx.baseFrame.sizer, "OnMouseUp", "stop"},
        {ctx.questFrame, "OnDragStart", "start"}, {ctx.questFrame, "OnDragStop", "stop"},
        {ctx.headerFrame.trackedQuests, "OnDragStart", "start"}, {ctx.headerFrame.trackedQuests, "OnDragStop", "stop"},
        {ctx.headerFrame.questieIcon, "OnDragStart", "start"}, {ctx.headerFrame.questieIcon, "OnDragStop", "stop"},
    }
    for _, entry in ipairs(scripts) do
        local frame, name, kind = entry[1], entry[2], entry[3]
        if frame and type(frame.HookScript) == "function" then
            hooks[frame] = hooks[frame] or {}
            if not hooks[frame]["script:" .. name] then
                local ok = pcall(frame.HookScript, frame, name, function(...) observed(kind, ctx.base, ...) end)
                if not ok then return false end
                hooks[frame]["script:" .. name] = true
            end
        end
    end
    return true
end

function Integration:Attach(widget, height)
    if inCombat() then return active and active.widget == widget or false end
    if interacting(active) then return active.widget == widget end
    local ctx = context()
    if changing(ctx) then return false end
    if not ctx or not finite(height) or height <= 0 or height > 1024 then
        release()
        return false
    end
    for _, name in ipairs({"GetParent", "SetParent", "GetWidth", "ClearAllPoints", "SetPoint", "Show", "Hide"}) do
        if not widget or type(widget[name]) ~= "function" then release(); return false end
    end
    local measured, width = pcall(widget.GetWidth, widget)
    if not measured or not finite(width) or width <= 0 or (width < 80 and ctx.char.isTrackerExpanded == true) then
        release()
        return false
    end
    if active and (active.widget ~= widget or not sameContext(active.context, ctx)) then release() end
    if not observe(ctx) then release(); return false end
    if not active then
        local captured, native = pcall(function()
            return {points = points(ctx.questFrame), baseHeight = ctx.baseFrame:GetHeight(), questHeight = ctx.questFrame:GetHeight()}
        end)
        if not captured then self.lastError = tostring(native); return false end
        active = {widget = widget, context = ctx, native = native}
    end
    active.height = height
    busy = true
    local ok, supported = pcall(apply, active)
    if not ok or not supported then
        self.lastError = not ok and tostring(supported) or "Questie's tracker has insufficient space for progress."
        release()
    end
    busy = false
    return ok and supported or false
end

function Integration:Detach()
    if inCombat() or interacting(active) then return false end
    busy = true
    release()
    busy = false
    return true
end

function Integration:IsInteracting()
    return interacting(active) or changing(context())
end

function Integration:ShouldShow()
    if not active then return false end
    local ctx = context()
    return sameContext(active.context, ctx) and ctx.char.isTrackerExpanded == true or false
end
