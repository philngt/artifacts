-- +1 Samurai Adventure | Anti-AFK + Auto Rebirth | v1.3.0
-- Game: https://www.roblox.com/games/120076752101491
-- Standalone: no downloads, loadstring, HTTP requests, or guessed remotes.
--
-- HOW TO USE
-- Automation starts OFF. Enable Anti-AFK and Rebirth from the panel after Execute.
-- 1. Join the game and run this entire file in your Roblox executor.
-- 2. It tries to find the Rebirth menu opener and reopen the real popup as needed.
-- 3. If it cannot find the opener: press "Chon nut mo", tap the game's normal
--    Rebirth menu icon on the LEFT, then press "Luu nut mo". The popup may be open.
--    A selection layer captures the tap without intentionally clicking the game.
--    Saving binds the chosen button; it does not claim its callback works yet.
-- 4. Keep Rebirth: ON. "Mo" chooses the opener event; "Bam" chooses the action event.
--    Try Click / Activated separately if either button does nothing. Drag the header.
-- 5. STOP disconnects this script; executing it again replaces the old instance.
-- 6. '-' collapses the panel without stopping automation; '+' expands it.
--    Collapsing cancels an unfinished selection so its input layer cannot block play.
-- 7. 'Copy log' exports recent diagnostic events and a current state snapshot.
-- English UI required. No hidden-button dispatch; unreadable level data pauses work.
-- This version OPENS the popup automatically; it is not a popup-free remote method.
--
-- Requires getconnections, an executor extension (not a regular Roblox API).
-- Anti-AFK requires the executor to allow VirtualUser input. It is best effort.
-- A dispatched callback is NOT proof that the server completed a rebirth.
-- Cannot keep Roblox alive if the cloud-phone provider pauses/stops the app.
-- Reviewed locally with mocks; not tested in a live Roblox/executor session.

local CONFIG = {
    Interval = 3, -- seconds between attempts; minimum 2 seconds
    AntiAFK = false,
    AutoRebirth = false,
    OpenWait = 3, -- seconds to wait for the real popup after calling its opener
}

if game.PlaceId ~= 120076752101491 then
    warn("[Samurai] Hay chay script trong +1 Samurai Adventure, place 120076752101491.")
    return
end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
if not player then return end
local playerGui = player:WaitForChild("PlayerGui", 20)
if not playerGui then warn("[Samurai] Khong tim thay PlayerGui.") return end

local env = _G
if type(getgenv) == "function" then
    local ok, value = pcall(getgenv)
    if ok and type(value) == "table" then env = value end
end
local KEY = "__SAMURAI_AFK_REBIRTH_V1"
local previous = env[KEY]
local rememberedPath = type(previous) == "table" and previous.OpenPath or nil
if type(previous) == "table" and type(previous.Stop) == "function" then
    local ok, result = pcall(previous.Stop, "reexecute")
    if not ok or result == false then
        warn("[Samurai] Previous instance could not stop.")
        return
    end
end
local oldGui = playerGui:FindFirstChild(KEY)
if oldGui then oldGui:Destroy() end

local S = {
    Running = true, AntiAFK = CONFIG.AntiAFK, AutoRebirth = CONFIG.AutoRebirth,
    Connections = {}, Mode = "Auto", Attempts = 0, LastInput = nil,
    Target = nil, Bar = nil, AfkBusy = false, Held = false,
    OpenMode = "Auto", OpenPath = rememberedPath, OpenButton = nil,
    OpenInput = nil, OpenNext = "Activated", OpenFailures = 0,
    Learning = false, LearnConnections = {}, LearnEpoch = 0,
    Pick = nil, PickGesture = nil,
    Epoch = 0, Version = "1.3.0", Embedded = false,
}
env[KEY] = S

-- Bounded, local-only diagnostics. No account data, network calls, or file writes.
S.Logs, S.LogLimit, S.LogSequence = {}, 200, 0
S.LogStarted, S.LogStartedAt = os.clock(), os.date("!%Y-%m-%dT%H:%M:%SZ")
S.DispatchSerial, S.LastPopup = 0, "unknown"
S.Capabilities = {
    getconnections = type(getconnections) == "function",
    setclipboard = type(setclipboard) == "function",
    toclipboard = type(toclipboard) == "function",
}
local logDedup = {}
local function safeText(value, limit)
    local ok, result = pcall(tostring, value)
    if not ok then return "<unreadable>" end
    result = result:gsub("[%c]", " ")
    limit = limit or 240
    return #result > limit and (result:sub(1, limit - 3) .. "...") or result
end
local function pathText(path)
    if type(path) ~= "table" or #path == 0 then return "<unset>" end
    local names = {"PlayerGui"}
    for _, part in ipairs(path) do table.insert(names, safeText(part.Name, 60)) end
    return safeText(table.concat(names, "/"), 240)
end
local function renderDetails(details)
    local keys, values = {}, {}
    for key in pairs(details) do table.insert(keys, key) end
    table.sort(keys)
    for _, key in ipairs(keys) do table.insert(values, key .. "=" .. safeText(details[key])) end
    return table.concat(values, " | ")
end
local function logEvent(kind, details, dedupKey)
    -- Diagnostics must never raise into the AFK, input, or rebirth callback path.
    pcall(function()
        local fields, count = {}, 0
        for key, value in pairs(details or {}) do
            count = count + 1
            if count > 16 then break end
            local t = type(value)
            fields[safeText(key, 48)] = (t == "number" or t == "boolean") and value or safeText(value)
        end
        kind = safeText(kind, 48)
        local detail = renderDetails(fields)
        if dedupKey then
            dedupKey = safeText(dedupKey, 64)
            local signature = kind .. "|" .. detail
            if logDedup[dedupKey] == signature then return end
            logDedup[dedupKey] = signature
        end
        S.LogSequence = S.LogSequence + 1
        table.insert(S.Logs, {
            Seq = S.LogSequence, Time = math.max(0, os.clock() - S.LogStarted),
            Kind = kind, Details = fields,
        })
        while #S.Logs > S.LogLimit do table.remove(S.Logs, 1) end
        if S.RefreshLogCount then pcall(S.RefreshLogCount, #S.Logs) end
        if not S.Running and S.ExportLogs then env.__SAMURAI_LAST_LOG = S.ExportLogs() end
    end)
end
S.LogEvent = logEvent
S.ExportLogs = function()
    local ok, result = pcall(function()
        local lines = {
            "SAMURAI diagnostics v" .. S.Version,
            "Session UTC: " .. S.LogStartedAt,
            "PlaceId: " .. game.PlaceId .. " | elapsed=" .. string.format("%.1fs", os.clock() - S.LogStarted),
            "Running=" .. tostring(S.Running) .. " | AFK=" .. tostring(S.AntiAFK)
                .. " | Rebirth=" .. tostring(S.AutoRebirth) .. " | collapsed=" .. tostring(S.Collapsed or false)
                .. " | selecting=" .. tostring(S.Learning),
            "Modes: open=" .. S.OpenMode .. " | rebirth=" .. S.Mode,
            "Saved opener: " .. pathText(S.OpenPath),
            "Last observed popup: " .. safeText(S.LastPopup) .. " | target=" .. safeText(S.LastTargetPath or "<unset>"),
            "Last read level: " .. (S.LastLevel and (S.LastLevel.Current .. "/" .. S.LastLevel.Required
                .. " | age=" .. string.format("%.1fs", os.clock() - S.LogStarted - S.LastLevel.At)) or "<unreadable>"),
            "Dispatches=" .. S.DispatchSerial .. " | rebirth attempts=" .. S.Attempts
                .. " | opener timeouts=" .. S.OpenFailures,
            "Available APIs: " .. renderDetails(S.Capabilities),
            "Last error: " .. safeText(S.LastError or "<none>"),
            "Recent events: " .. #S.Logs .. "/" .. S.LogLimit .. " (total=" .. S.LogSequence .. ")",
            "Callback dispatch/return is not confirmation of server rebirth.",
        }
        for _, entry in ipairs(S.Logs) do
            table.insert(lines, string.format("#%d +%.2fs [%s] %s", entry.Seq, entry.Time,
                entry.Kind, renderDetails(entry.Details)))
        end
        return table.concat(lines, "\n")
    end)
    return ok and result or ("SAMURAI v" .. S.Version .. " | log export failed: " .. safeText(result))
end
local gui, status, afkStatus, afkButton, rebirthButton, eventButton, openEventButton, learnButton, saveButton
local virtualUser
pcall(function() virtualUser = game:GetService("VirtualUser") end)
S.Capabilities.virtualUser = virtualUser ~= nil
logEvent("session.start", {version = S.Version, placeId = game.PlaceId})

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(S.Connections, connection)
    return connection
end

local function releaseInput()
    if S.Held and virtualUser then
        local ok, err = pcall(function()
            virtualUser:Button2Up(Vector2.new(0, 0), S.Camera or CFrame.new())
        end)
        if ok then S.Held = false end
        if not ok then
            S.LastError = safeText(err)
            S.Capabilities.virtualUser = false
            S.AfkUnavailableReason = "Virtual input release was blocked: " .. S.LastError
        end
        logEvent("afk.release", {released = ok, error = not ok and safeText(err) or "none"})
    end
end

S.Stop = function(reason)
    if not S.Running then return true end
    logEvent("session.stop", {reason = type(reason) == "string" and reason or "stop"})
    S.Running = false
    S.Epoch = S.Epoch + 1
    S.LearnEpoch = S.LearnEpoch + 1
    S.Learning = false
    S.Pick, S.PickGesture = nil, nil
    S.AutoRebirth = false
    S.AntiAFK = false
    releaseInput()
    for _, connection in ipairs(S.Connections) do connection:Disconnect() end
    for _, connection in ipairs(S.LearnConnections) do connection:Disconnect() end
    env.__SAMURAI_LAST_LOG = S.ExportLogs()
    if gui then gui:Destroy() end
    if env[KEY] == S then env[KEY] = nil end
    return true
end

local function make(class, parent, properties)
    local object = Instance.new(class)
    for key, value in pairs(properties or {}) do object[key] = value end
    object.Parent = parent
    return object
end

gui = make("ScreenGui", playerGui, {
    Name = KEY, ResetOnSpawn = false, DisplayOrder = 100,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
-- Select a control without activating it and moving the GUI underneath the touch.
local pickerLayer = make("TextButton", gui, {
    Name = "OpenerPicker", Size = UDim2.new(1, 0, 1, 0),
    Position = UDim2.fromOffset(0, 0), Text = "", BackgroundTransparency = 1,
    BorderSizePixel = 0, AutoButtonColor = false, Active = true,
    Selectable = false, Visible = false, ZIndex = 1,
})
-- Current clients support All; older clients retain GuiButton's default sinking.
S.Capabilities.inputSinkAll = pcall(function() pickerLayer.InputSink = Enum.InputSink.All end)
logEvent("capabilities", S.Capabilities)
local panel = make("Frame", gui, {
    Name = "SamuraiNativePanel",
    Size = UDim2.fromOffset(272, 328), Position = UDim2.new(0, 12, 0, 40),
    BackgroundColor3 = Color3.fromRGB(24, 27, 36), BorderSizePixel = 0,
    Active = true, ZIndex = 2,
})
S.Collapsed = false
make("UICorner", panel, {CornerRadius = UDim.new(0, 10)})
local title = make("TextLabel", panel, {
    Size = UDim2.new(1, -44, 0, 32), Position = UDim2.fromOffset(8, 0),
    Text = "SAMURAI v1.3.0 | Auto Rebirth", Active = true,
    BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
})
local collapseButton = make("TextButton", panel, {
    Name = "CollapseToggle", Text = "-",
    Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -32, 0, 3),
    BackgroundColor3 = Color3.fromRGB(55, 66, 85), BorderSizePixel = 0,
    TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 20,
})
make("UICorner", collapseButton, {CornerRadius = UDim.new(0, 6)})
local function button(text, x, y, width)
    local b = make("TextButton", panel, {
        Text = text, Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(width, 32), BorderSizePixel = 0,
        BackgroundColor3 = Color3.fromRGB(55, 66, 85),
        TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.Gotham, TextSize = 13,
    })
    make("UICorner", b, {CornerRadius = UDim.new(0, 6)})
    return b
end
afkButton = button("", 8, 36, 124)
rebirthButton = button("", 140, 36, 124)
openEventButton = button("Mo: Auto", 8, 76, 124)
eventButton = button("Bam: Auto", 140, 76, 124)
learnButton = button("Chon nut mo", 8, 116, 124)
saveButton = button("Luu nut mo", 140, 116, 124)
local copyLogButton = button("Copy log", 8, 156, 124)
copyLogButton.Name = "CopyLog"
local stopButton = button("STOP", 140, 156, 124)
stopButton.BackgroundColor3 = Color3.fromRGB(145, 47, 62)
local function label(y, height)
    return make("TextLabel", panel, {
        Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, height),
        BackgroundTransparency = 1, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextColor3 = Color3.fromRGB(211, 222, 237),
        Font = Enum.Font.Gotham, TextSize = 12, Text = "",
    })
end
status = label(198, 82)
afkStatus = label(284, 36)
local bodyControls = {
    afkButton, rebirthButton, openEventButton, eventButton,
    learnButton, saveButton, copyLogButton, stopButton, status, afkStatus,
}
local function clampPanelPosition(x, y)
    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    local maxX = viewport and math.max(0, viewport.X - panel.Size.X.Offset) or 2000
    local maxY = viewport and math.max(0, viewport.Y - panel.Size.Y.Offset - 38) or 2000
    panel.Position = UDim2.fromOffset(
        math.max(0, math.min(maxX, x)), math.max(0, math.min(maxY, y)))
end
local function refresh()
    afkButton.Text = "Anti-AFK: " .. (S.AntiAFK and "ON" or "OFF")
    rebirthButton.Text = "Rebirth: " .. (S.AutoRebirth and "ON" or "OFF")
    eventButton.Text = "Bam: " .. S.Mode
    openEventButton.Text = "Mo: " .. S.OpenMode
    learnButton.Text = S.Learning and "Huy chon" or "Chon nut mo"
    pickerLayer.Visible = S.Learning and (S.Embedded or not S.Collapsed)
    title.Text = S.Collapsed and "SAMURAI v1.3.0" or "SAMURAI v1.3.0 | Auto Rebirth"
    collapseButton.Text = S.Collapsed and "+" or "-"
    saveButton.BackgroundColor3 = S.Learning and S.Pick
        and Color3.fromRGB(45, 110, 77) or Color3.fromRGB(55, 66, 85)
end
S.SetCollapsed = function(value)
    if not S.Running then return end
    local collapsed = value == true
    if S.Collapsed == collapsed then return end
    if collapsed and S.Learning then
        -- Never hide the selection controls while leaving their input layer active.
        if type(S.CancelSelection) ~= "function" then return end
        S.CancelSelection("collapse")
    end
    S.Collapsed = collapsed
    panel.Size = collapsed and UDim2.fromOffset(196, 34) or UDim2.fromOffset(272, 328)
    for _, control in ipairs(bodyControls) do control.Visible = not collapsed end
    clampPanelPosition(panel.Position.X.Offset, panel.Position.Y.Offset)
    refresh()
    if type(S.LogEvent) == "function" then
        S.LogEvent("ui.collapse", {collapsed = collapsed})
    end
end
S.RefreshLogCount = function(count)
    if S.Running then
        copyLogButton.Text = "Copy log (" .. math.max(0, math.floor(tonumber(count) or 0)) .. ")"
    end
end
local function report(text)
    if S.Running then
        S.StatusText = text
        status.Text = text
        logEvent("status", {message = text}, "status")
    end
end
S.CopyLogs = function()
    logEvent("log.export", {events = #S.Logs})
    local payload = S.ExportLogs()
    env.__SAMURAI_LAST_LOG = payload
    local tried = {}
    for _, candidate in ipairs({{Name = "setclipboard", Fn = setclipboard}, {Name = "toclipboard", Fn = toclipboard}}) do
        if type(candidate.Fn) == "function" and not tried[candidate.Fn] then
            tried[candidate.Fn] = true
            local ok, err = pcall(candidate.Fn, payload)
            if ok and err ~= false then
                logEvent("log.clipboard", {api = candidate.Name})
                report("Da copy log. Dan vao tin nhan de gui lai khi can kiem tra.")
                return true, payload
            end
            logEvent("log.clipboard_error", {api = candidate.Name, error = ok and "API returned false" or safeText(err)})
            payload = S.ExportLogs()
            env.__SAMURAI_LAST_LOG = payload
        end
    end
    payload = S.ExportLogs()
    env.__SAMURAI_LAST_LOG = payload
    pcall(print, payload)
    report("Clipboard khong ho tro/bi chan. Log da in ra console cua executor.")
    return false, payload
end
refresh()
S.RefreshLogCount(#S.Logs)
report(S.AutoRebirth and "Dang tim popup/nut mo Rebirth. Neu chua thay, bam Chon nut mo."
    or "Rebirth: OFF. Chon nut mo > cham icon Rebirth > Luu nut mo, roi bat ON.")
afkStatus.Text = S.AntiAFK and "AFK: cho su kien idle; chua xac nhan hoat dong." or "AFK: OFF"

connect(stopButton.Activated, S.Stop)
connect(collapseButton.Activated, function() S.SetCollapsed(not S.Collapsed) end)
connect(copyLogButton.Activated, function()
    if type(S.CopyLogs) == "function" then S.CopyLogs() end
end)
connect(gui.Destroying, S.Stop)
connect(afkButton.Activated, function()
    local ok, reason = S.SetFeature("anti-afk", not S.AntiAFK)
    if not ok then report(reason) end
end)
connect(rebirthButton.Activated, function()
    local ok, reason = S.SetFeature("auto-rebirth", not S.AutoRebirth)
    if not ok then report(reason) end
end)
connect(eventButton.Activated, function() S.RunAction("cycle-click-mode") end)
connect(openEventButton.Activated, function() S.RunAction("cycle-open-mode") end)

local dragInput, dragStart, panelStart
connect(title.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragInput, dragStart, panelStart = input, input.Position, panel.Position
    end
end)
connect(UIS.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        S.LastInput = input
    end
end)
connect(UIS.InputChanged, function(input)
    if not dragInput then return end
    if input == dragInput or (dragInput.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement) then
        local delta = input.Position - dragStart
        clampPanelPosition(panelStart.X.Offset + delta.X, panelStart.Y.Offset + delta.Y)
    end
end)
connect(UIS.InputEnded, function(input)
    if input == dragInput then dragInput = nil end
end)

local function clean(text)
    return (text:gsub("<[^>]*>", ""):gsub("^%s+", ""):gsub("%s+$", ""):lower())
end
local function isText(object)
    return object:IsA("TextLabel") or object:IsA("TextButton")
end
local function visible(object)
    if not object:IsDescendantOf(playerGui) then return false end
    local node = object
    while node and node ~= playerGui do
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("ScreenGui") and not node.Enabled then return false end
        node = node.Parent
    end
    return true
end

-- Accept full integer level values only. Never interpret strength suffixes as levels.
local function levels(object)
    if not object or not object.Parent or not isText(object) then return nil end
    local t = clean(object.Text):gsub(",", "")
    local a, b = t:match("^level%s*:?%s*(%d+)%s*/%s*(%d+)%s*$")
    a, b = tonumber(a), tonumber(b)
    if a and b and b > 0 then return a, b end
    return nil
end

local function nearestButton(object)
    local node = object
    while node and node ~= playerGui and not node:IsA("ScreenGui") do
        if node:IsA("GuiButton") then return node end
        node = node.Parent
    end
    return nil
end

local function exactRebirth(buttonObject)
    local matched = false
    local nodes = buttonObject:GetDescendants()
    table.insert(nodes, buttonObject)
    for _, node in ipairs(nodes) do
        if isText(node) and nearestButton(node) == buttonObject then
            local text = clean(node.Text)
            if text == "rebirth" then matched = true end
            if text:find("skip", 1, true) or text:find("robux", 1, true)
                or text:find("auto", 1, true) then return false end
        end
    end
    return matched
end

-- Require a nearby level bar to distinguish the action from the menu opener.
local function nearbyBar(buttonObject, requireVisible)
    local parent = buttonObject.Parent
    for _ = 1, 3 do
        if not parent or parent == playerGui or parent:IsA("ScreenGui") then break end
        for _, node in ipairs(parent:GetDescendants()) do
            if (not requireVisible or visible(node)) and levels(node) then return node, parent end
        end
        parent = parent.Parent
    end
    return nil
end

local function actionRecords(requireVisible)
    local found, seen = {}, {}
    for _, node in ipairs(playerGui:GetDescendants()) do
        if not node:IsDescendantOf(gui) and isText(node)
            and clean(node.Text) == "rebirth" and (not requireVisible or visible(node)) then
            local b = nearestButton(node)
            if b and not seen[b] and exactRebirth(b) then
                seen[b] = true
                local bar, scope = nearbyBar(b, requireVisible)
                if bar then table.insert(found, {Button = b, Bar = bar, Scope = scope}) end
            end
        end
    end
    -- A toolbar button may share a broad ancestor with the popup's level bar.
    -- Prefer the action associated with the more specific container of that bar.
    local localRecords = {}
    for _, r in ipairs(found) do
        local broad = false
        for _, other in ipairs(found) do
            if other ~= r and other.Bar == r.Bar and other.Scope ~= r.Scope
                and other.Scope:IsDescendantOf(r.Scope) then broad = true; break end
        end
        if not broad then table.insert(localRecords, r) end
    end
    return localRecords
end

local function visibleAction()
    local found = actionRecords(true)
    if #found == 1 then
        local r = found[1]
        S.Target, S.Bar, S.PopupScope = r.Button, r.Bar, r.Scope
        return r, 1
    end
    return nil, #found
end

local function blockedButton(b)
    if not b or not b:IsA("GuiButton") or b:IsDescendantOf(gui) then return true end
    local text = clean(b.Name)
    -- A container named AutoLayout does not make its free child a paid Auto button.
    -- Check only this button's own name and the labels it owns.
    local nodes = b:GetDescendants()
    table.insert(nodes, b)
    for _, node in ipairs(nodes) do
        if isText(node) and nearestButton(node) == b then text = text .. " " .. clean(node.Text) end
    end
    for _, word in ipairs({"skip", "robux", "auto", "purchase", "buy", "premium", "gamepass"}) do
        if text:find(word, 1, true) then return true end
    end
    return false
end

local function inPopup(b, records)
    for _, r in ipairs(records) do
        if b == r.Button or b == r.Scope or b:IsDescendantOf(r.Scope) then return true end
    end
    return false
end

local function objectPath(b)
    local result = {}
    while b and b ~= playerGui do
        table.insert(result, 1, {Name = b.Name, ClassName = b.ClassName})
        b = b.Parent
    end
    return b == playerGui and result or nil
end

local function resolvePath(path)
    if type(path) ~= "table" then return nil end
    local node = playerGui
    for _, part in ipairs(path) do
        local match, count = nil, 0
        for _, child in ipairs(node:GetChildren()) do
            if child.Name == part.Name and child.ClassName == part.ClassName then
                match, count = child, count + 1
            end
        end
        if count ~= 1 then return nil end
        node = match
    end
    return node ~= playerGui and node or nil
end

local function rememberOpener(b, input, path)
    S.OpenButton, S.OpenPath = b, path or objectPath(b)
    S.OpenInput = input or S.OpenInput
    S.OpenFailures = 0
    logEvent("opener.bound", {button = pathText(S.OpenPath)}, "opener.bound")
end

local function findOpener()
    local cached = S.OpenButton
    if not cached or not cached:IsDescendantOf(playerGui) then
        cached = resolvePath(S.OpenPath)
        S.OpenButton = cached
    end
    if cached then
        if visible(cached) and not blockedButton(cached) and cached ~= S.Target then return cached end
        return nil, "Nut mo da luu dang an/khong hop le. Dong menu khac, hoac Chon nut mo lai."
    end
    -- Without a known popup structure, names alone cannot safely distinguish its
    -- action from the toolbar opener. Use explicit learning in that case.
    local records = actionRecords(false)
    if #records == 0 then return nil, "Chua nhan dien duoc popup. Bam Chon nut mo > icon Rebirth > Luu nut mo." end
    local names = {
        rebirth = true, rebirthbutton = true, rebirthbtn = true,
        openrebirth = true, rebirthopen = true, rebirthmenu = true,
        rebirthicon = true, openrebirthbutton = true,
    }
    local candidates = {}
    for _, b in ipairs(playerGui:GetDescendants()) do
        if b:IsA("GuiButton") and visible(b) and not blockedButton(b) and not inPopup(b, records) then
            local name = clean(b.Name):gsub("[%s_%-]", "")
            local parentName = b.Parent and clean(b.Parent.Name):gsub("[%s_%-]", "") or ""
            if names[name] or names[parentName] or exactRebirth(b) then
                table.insert(candidates, b)
            end
        end
    end
    if #candidates == 1 then return candidates[1] end
    return nil, #candidates > 1 and "Nhieu nut mo co the phu hop. Bam Chon nut mo de chon."
        or "Chua thay nut mo. Bam Chon nut mo > icon Rebirth > Luu nut mo."
end

local function popupPending(opener)
    if S.Target and visible(S.Target) then return true end
    if S.PopupScope and visible(S.PopupScope) then return true end
    if not opener then return false end
    -- A recreated action may already be visible while its new level label still
    -- says Loading. Do not toggle its popup shut just because parsing must wait.
    for _, node in ipairs(playerGui:GetDescendants()) do
        if isText(node) and not node:IsDescendantOf(gui)
            and clean(node.Text) == "rebirth" and visible(node) then
            local b = nearestButton(node)
            if b and b ~= opener and not blockedButton(b) and exactRebirth(b) then return true end
        end
    end
    return false
end

local function callbacks(signal)
    if type(getconnections) ~= "function" then
        error("Executor thieu getconnections.", 0)
    end
    local result, counts = {}, {total = 0, disabled = 0, foreign = 0, unreadable = 0}
    for _, connection in ipairs(getconnections(signal)) do
        counts.total = counts.total + 1
        if connection.Enabled == false then
            counts.disabled = counts.disabled + 1
        elseif connection.ForeignState == true then
            counts.foreign = counts.foreign + 1
        elseif connection.LuaConnection == false or type(connection.Function) ~= "function" then
            counts.unreadable = counts.unreadable + 1
        else
            table.insert(result, connection)
        end
    end
    return result, counts
end

local function press(buttonObject, mode, input, preferred, epoch, target)
    if not visible(buttonObject) then return false, "Nut dang an; cho popup mo." end
    target = target or "unknown"
    local buttonPath = pathText(objectPath(buttonObject))
    local order = mode == "Auto" and (preferred == "MouseButton1Click"
        and {"MouseButton1Click", "Activated"} or {"Activated", "MouseButton1Click"})
        or {mode == "Click" and "MouseButton1Click" or "Activated"}
    for _, name in ipairs(order) do
        local signal = buttonObject[name]
        local ok, handlers, counts = pcall(callbacks, signal)
        if not ok then
            S.LastError = safeText(handlers)
            logEvent("event.inspect_error", {target = target, button = buttonPath, event = name, error = S.LastError})
            error(handlers, 0)
        end
        logEvent("event.inspect", {
            target = target, button = buttonPath, event = name, total = counts.total,
            callable = #handlers, disabled = counts.disabled, foreign = counts.foreign, unreadable = counts.unreadable,
        }, "inspect:" .. target .. ":" .. name)
        if #handlers > 0 then
            input = input or S.LastInput
            if name == "Activated" and not input then
                return false, "Cham vao man hinh mot lan de khoi tao input."
            end
            local args = name == "Activated" and {input, 1} or {}
            if not S.Running or not S.AutoRebirth or S.Learning or S.Epoch ~= epoch then
                return false, "Da dung/thay doi che do."
            end
            S.DispatchSerial = S.DispatchSerial + 1
            local dispatchId = S.DispatchSerial
            logEvent("button.dispatch", {
                id = dispatchId, target = target, button = buttonPath, event = name, handlers = #handlers,
                input = input and safeText(input.UserInputType, 40) or "none",
            })
            -- Call one event family only. Do not fire both click and Activated.
            -- Direct calls remain sequential, including callbacks that yield.
            for index, handler in ipairs(handlers) do
                if not S.Running or not S.AutoRebirth or S.Learning or S.Epoch ~= epoch then
                    logEvent("button.aborted", {id = dispatchId, target = target, event = name, beforeHandler = index})
                    return false, "Da dung/thay doi che do."
                end
                local called, err = pcall(handler.Function, table.unpack(args))
                if not called then
                    S.LastError = safeText(err)
                    logEvent("callback.error", {
                        id = dispatchId, target = target, button = buttonPath, event = name, index = index, error = S.LastError,
                    })
                    error(err, 0)
                end
            end
            logEvent("button.return", {id = dispatchId, target = target, event = name, result = "callbacks_returned"})
            return true, name
        end
    end
    return false, "Khong doc duoc callback. Thu Click / Activated."
end

local function cancelLearning(reason)
    if S.Learning then logEvent("picker.end", {reason = reason or "cancel", selected = S.Pick ~= nil}) end
    S.Learning = false
    S.LearnEpoch = S.LearnEpoch + 1
    S.Epoch = S.Epoch + 1
    S.Pick, S.PickGesture = nil, nil
    for _, c in ipairs(S.LearnConnections) do c:Disconnect() end
    S.LearnConnections = {}
    if S.Running then refresh() end
end
S.CancelSelection = function(reason)
    if not S.Running or not S.Learning then return end
    cancelLearning(reason)
    report("Da huy chon; nut mo da luu van duoc giu.")
end

local function startLearning()
    if S.Learning then S.CancelSelection("button"); return end
    S.Epoch = S.Epoch + 1
    S.Learning = true
    S.LearnEpoch = S.LearnEpoch + 1
    S.Pick, S.PickGesture = nil, nil
    local lesson = S.LearnEpoch
    logEvent("picker.start", {saved = pathText(S.OpenPath), sinkAll = S.Capabilities.inputSinkAll})
    refresh()
    report("Cham icon Rebirth o menu BEN TRAI, roi bam Luu nut mo. Khong can dong popup. Keo tieu de neu bang che icon.")
    local seenInputs = setmetatable({}, {__mode = "k"})
    local function active()
        return S.Running and S.Learning and S.LearnEpoch == lesson
    end

    local function hitTest(input)
        local ok, objects = pcall(function()
            -- Roblox's BasePlayerGui example passes InputObject.Position directly.
            -- Do not probe a second offset: it could select a neighboring paid icon.
            return playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
        end)
        if not ok or type(objects) ~= "table" then return "unavailable" end
        for _, object in ipairs(objects) do
            if object ~= pickerLayer and visible(object) then
                -- Hit results are front-to-back. Never select through our panel.
                if object:IsDescendantOf(gui) then return "panel" end
                local b = nearestButton(object)
                if b then
                    if blockedButton(b) then return "blocked" end
                    if b == S.Target then return "action" end
                    return "button", b
                end
                if object:IsA("GuiObject") and object.Active then return "unsupported" end
            end
        end
        return "empty"
    end

    local function choose(b, input)
        local path = objectPath(b)
        if not path then return false end
        local name = pathText(path)
        S.Pick = {Button = b, Path = path, Input = input, Name = name}
        refresh()
        local short = #name > 95 and ("..." .. name:sub(-92)) or name
        report("Da chon: " .. short .. "\nBam Luu nut mo. Khong can dong popup.")
        return true
    end

    local function capture(input, processed, source)
        if not active() then return end
        if input.UserInputType ~= Enum.UserInputType.Touch
            and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        -- The shield and UIS can report the same gesture. Its FIRST hit result is
        -- final: never re-test against a popup that appeared later in that gesture.
        if seenInputs[input] then return end
        seenInputs[input] = true
        local kind, b = hitTest(input)
        S.PickGesture = {Input = input, Kind = kind}
        logEvent("picker.hit", {
            source = source, input = safeText(input.UserInputType, 40), processed = processed == true,
            x = input.Position and input.Position.X or "?", y = input.Position and input.Position.Y or "?",
            result = kind, path = b and pathText(objectPath(b)) or "<none>",
        })
        if kind == "button" then
            choose(b, input)
        elseif kind == "blocked" then
            report("Bo qua nut Auto/Skip/mua hang. Cham icon Rebirth o menu ben trai, roi Luu nut mo.")
        elseif kind == "action" then
            report("Day la nut trong popup. Hay chon icon Rebirth o menu ben trai.")
        elseif kind == "unsupported" then
            report("Vung vua cham khong phai GuiButton. Chua chon duoc; cham dung icon Rebirth.")
        elseif kind == "unavailable" then
            report("Khong doc duoc GUI tai diem cham. Bam Huy chon va gui anh thong bao de kiem tra.")
        elseif kind == "empty" then
            report("Chua bat duoc nut. Cham icon Rebirth ben trai; keo bang script ra neu dang che icon.")
        end
        -- Panel hits intentionally leave the current choice and message intact.
    end

    -- gameProcessed is intentionally not filtered: a GUI touch is usually processed.
    table.insert(S.LearnConnections, UIS.InputBegan:Connect(function(input, processed)
        capture(input, processed, "UIS")
    end))
    table.insert(S.LearnConnections, pickerLayer.InputBegan:Connect(function(input)
        capture(input, nil, "layer")
    end))
end
local function saveOpener()
    if not S.Learning or not S.Pick then
        local reason = "Bam Chon nut mo > cham icon Rebirth BEN TRAI > Luu nut mo."
        report(reason)
        return false, reason
    end
    local pick = S.Pick
    local b = pick.Button
    if not b or not b:IsDescendantOf(playerGui) then b = resolvePath(pick.Path) end
    if not b or blockedButton(b) or b == S.Target then
        local reason = "Nut vua chon da thay doi/khong hop le. Cham lai icon Rebirth ben trai."
        report(reason)
        return false, reason
    end
    -- Saving records an explicit user choice, not a closed-to-open transition.
    -- Level parsing and callback compatibility are checked during automation.
    rememberOpener(b, pick.Input, pick.Path)
    logEvent("picker.save", {button = pathText(S.OpenPath), mode = S.OpenMode})
    S.OpenNext = "Activated"
    cancelLearning("save")
    report("Da luu nut mo. Bat Rebirth: ON de chay. Neu chua mo duoc, thu Mo: Click/Activated.")
    return true, "Opener saved. Enable Auto Rebirth when ready."
end
connect(learnButton.Activated, function()
    local ok, reason = S.RunAction(S.Learning and "cancel-picker" or "learn-opener")
    if not ok then report(reason) end
end)
connect(saveButton.Activated, function()
    local ok, reason = S.RunAction("save-opener")
    if not ok then report(reason) end
end)

local function ensureOpen(epoch)
    local r, count = visibleAction()
    if r then S.LastPopup = "visible_readable"; return r end
    if count > 1 then S.LastPopup = "ambiguous"; report("Nhieu popup Rebirth. Chi de mot popup."); return nil end
    if popupPending(nil) then
        S.LastPopup = "visible_waiting_level"
        report("Popup da mo; cho thanh Level cap nhat.")
        return nil
    end
    S.LastPopup = "closed_or_unreadable"
    local opener, reason = findOpener()
    if not opener then report(reason); return nil end
    if popupPending(opener) then S.LastPopup = "visible_waiting_level"; report("Popup da mo; cho thanh Level cap nhat."); return nil end
    S.LastPopup = "opening"
    report("Dang mo popup Rebirth...")
    local sent, used = press(opener, S.OpenMode, S.OpenInput, S.OpenNext, epoch, "opener")
    if not sent then report(used); return nil end
    for _ = 0, math.ceil(CONFIG.OpenWait / 0.15) do
        if not S.Running or not S.AutoRebirth or S.Learning or S.Epoch ~= epoch then return nil end
        r, count = visibleAction()
        if r then
            S.LastPopup = "visible_readable"
            logEvent("popup.opened", {button = pathText(objectPath(opener)), event = used})
            rememberOpener(opener, S.OpenInput)
            S.OpenNext = used
            -- Let the game's opener initialize/update its level UI, then reacquire.
            task.wait(0.3)
            if not S.Running or not S.AutoRebirth or S.Learning or S.Epoch ~= epoch then return nil end
            return visibleAction()
        end
        if count > 1 then S.LastPopup = "ambiguous"; report("Nhieu popup; tam cho de tranh bam nham."); return nil end
        task.wait(0.15)
    end
    if not S.Running or S.Learning or S.Epoch ~= epoch then return nil end
    if popupPending(opener) then S.LastPopup = "visible_waiting_level"; report("Popup da mo; cho thanh Level cap nhat."); return nil end
    -- Retry the alternate event on a LATER cycle, after checking visibility again.
    -- An immediate second click could toggle a slowly opening popup closed.
    S.OpenNext = used == "Activated" and "MouseButton1Click" or "Activated"
    S.OpenFailures = S.OpenFailures + 1
    S.LastPopup = "open_timeout"
    logEvent("popup.timeout", {button = pathText(objectPath(opener)), event = used, failures = S.OpenFailures, waitSeconds = CONFIG.OpenWait})
    if S.OpenFailures >= 3 then
        S.AutoRebirth = false
        logEvent("toggle.rebirth", {enabled = false, reason = "opener_timeouts"})
        refresh()
        report("Chua mo duoc popup. Thu doi Mo: Click/Activated, hoac Chon nut mo; bat ON lai.")
    else
        report("Chua thay popup. Se kiem tra lai; co the doi Mo: Click/Activated.")
    end
    return nil
end

connect(player.Idled, function()
    if not S.Running or not S.AntiAFK or S.AfkBusy then return end
    S.AfkBusy = true
    logEvent("afk.pulse", {phase = "begin"})
    local ok, err = pcall(function()
        assert(virtualUser, "VirtualUser unavailable")
        S.Camera = workspace.CurrentCamera and workspace.CurrentCamera.CFrame or CFrame.new()
        virtualUser:CaptureController()
        S.Held = true
        virtualUser:Button2Down(Vector2.new(0, 0), S.Camera)
        task.wait(0.1)
    end)
    releaseInput()
    S.AfkBusy = false
    logEvent("afk.pulse", {phase = "end", inputReturned = ok, released = not S.Held, error = not ok and safeText(err) or "none"})
    if not ok or S.Held then
        S.AntiAFK = false
        S.Capabilities.virtualUser = false
        S.LastError = not ok and safeText(err) or S.LastError or "Virtual input could not be released."
        S.AfkUnavailableReason = "Virtual input was blocked. Reload after fixing executor support: " .. S.LastError
        logEvent("capability.unavailable", {capability = "virtualUser", reason = S.LastError})
        if S.Running then
            afkStatus.Text = "AFK: input bi chan; da tat tinh nang."
            report(S.AfkUnavailableReason)
            refresh()
        end
        return
    end
    if S.Running and S.AntiAFK then
        afkStatus.Text = ok and not S.Held and "AFK: da gui input; can kiem tra trong game."
            or "AFK: executor chan/khong ho tro input."
        if not ok then warn("[Samurai AFK] " .. tostring(err)) end
    end
end)

local function tickRebirth()
    local epoch = S.Epoch
    local r = ensureOpen(epoch)
    if not r or not S.Running or S.Learning or S.Epoch ~= epoch then return end
    if not visible(r.Button) or not visible(r.Bar) then return end
    local current, required = levels(r.Bar)
    if not current then report("Cho doc duoc Level hien tai/yeu cau."); return end
    S.LastLevel = {Current = current, Required = required, At = os.clock() - S.LogStarted}
    S.LastTargetPath = pathText(objectPath(r.Button))
    logEvent("level.read", {current = current, required = required, button = S.LastTargetPath}, "level.read")
    if current < required then
        report("Cho du level: " .. current .. "/" .. required)
        return
    end
    local sent, detail = press(r.Button, S.Mode, S.LastInput, nil, epoch, "rebirth")
    if sent then
        S.Attempts = S.Attempts + 1
        logEvent("rebirth.attempt", {attempt = S.Attempts, dispatchId = S.DispatchSerial, event = detail, current = current, required = required})
        report("Da goi nut lan " .. S.Attempts .. " (" .. detail .. ").\nKiem tra rebirth trong game.")
    else
        report(detail)
    end
end

-- Shared hub adapter. Plain closure calls; native controls use this same API.
local function featureAvailability(id)
    if not S.Running then return false, "Module has stopped. Reload it first." end
    if id == "auto-rebirth" and type(getconnections) ~= "function" then
        return false, "Executor does not provide getconnections."
    end
    if id == "anti-afk" and not S.Capabilities.virtualUser then
        return false, S.AfkUnavailableReason or "VirtualUser is unavailable in this executor."
    end
    if id == "learn-opener" and type(playerGui.GetGuiObjectsAtPosition) ~= "function" then
        return false, "GUI hit testing is unavailable."
    end
    if id == "save-opener" and not (S.Learning and S.Pick) then
        return false, "Choose a game menu icon first."
    end
    if id == "cancel-picker" and not S.Learning then return false, "No selection is in progress." end
    if id == "clear-opener" and not S.OpenPath then return false, "No saved opener to clear." end
    return true
end

local FEATURES = {
    {id = "auto-rebirth", label = "Auto Rebirth", description = "Open the real popup and check the required level before each attempt.", group = "Automation", kind = "toggle", field = "AutoRebirth"},
    {id = "anti-afk", label = "Anti-AFK", description = "Send a guarded virtual-input pulse when the idle event occurs.", group = "Automation", kind = "toggle", field = "AntiAFK"},
    {id = "learn-opener", label = "Choose opener", description = "Select the game's menu icon without activating it.", group = "Opener setup", kind = "action"},
    {id = "save-opener", label = "Save selection", description = "Keep the selected menu button as the opener.", group = "Opener setup", kind = "action"},
    {id = "cancel-picker", label = "Cancel selection", description = "Exit selection and keep the previous saved opener.", group = "Opener setup", kind = "action"},
    {id = "clear-opener", label = "Clear binding", description = "Forget the saved opener and pause Auto Rebirth.", group = "Opener setup", kind = "action"},
    {id = "cycle-open-mode", label = "Opener event", description = "Cycle Auto, Click and Activated for the menu opener.", group = "Input modes", kind = "action"},
    {id = "cycle-click-mode", label = "Action event", description = "Cycle Auto, Click and Activated for the popup button.", group = "Input modes", kind = "action"},
}

S.GetFeatures = function()
    local result = {}
    for _, definition in ipairs(FEATURES) do
        local feature = {}
        for key, value in pairs(definition) do if key ~= "field" then feature[key] = value end end
        if definition.field then feature.enabled = S[definition.field] == true end
        feature.available, feature.reason = featureAvailability(definition.id)
        if definition.id == "cycle-open-mode" then feature.label = "Opener event: " .. S.OpenMode end
        if definition.id == "cycle-click-mode" then feature.label = "Action event: " .. S.Mode end
        table.insert(result, feature)
    end
    return result
end

S.SetFeature = function(id, value)
    if type(value) ~= "boolean" then return false, "Feature value must be a boolean." end
    if id ~= "anti-afk" and id ~= "auto-rebirth" then return false, "Unknown toggle: " .. safeText(id) end
    if not S.Running then return false, "Module has stopped. Reload it first." end
    if value then
        local available, reason = featureAvailability(id)
        if not available then return false, reason end
    end
    if id == "anti-afk" then
        S.AntiAFK = value
        logEvent("toggle.afk", {enabled = value, source = "feature-api"})
        if not value then releaseInput() end
        afkStatus.Text = value and "AFK: cho su kien idle." or "AFK: OFF"
    else
        S.AutoRebirth = value
        S.Epoch = S.Epoch + 1
        S.OpenFailures = 0
        logEvent("toggle.rebirth", {enabled = value, reason = "feature-api"})
        report(value and "Dang tim/kiem tra nut Rebirth..." or "Auto Rebirth: OFF")
    end
    refresh()
    return true
end

S.RunAction = function(id)
    local known = false
    for _, feature in ipairs(FEATURES) do
        if feature.id == id and feature.kind == "action" then known = true; break end
    end
    if not known then return false, "Unknown action: " .. safeText(id) end
    local available, reason = featureAvailability(id)
    if not available then return false, reason end
    if id == "learn-opener" then
        if not S.Learning then startLearning() end
        return true, "Tap the game menu icon, then choose Save selection."
    elseif id == "save-opener" then
        return saveOpener()
    elseif id == "cancel-picker" then
        S.CancelSelection("feature-api")
        return true, "Selection cancelled. Saved opener kept."
    elseif id == "clear-opener" then
        if S.Learning then cancelLearning("clear-binding") end
        S.OpenPath, S.OpenButton, S.OpenInput = nil, nil, nil
        S.OpenFailures, S.OpenNext = 0, "Activated"
        S.SetFeature("auto-rebirth", false)
        logEvent("opener.clear", {source = "feature-api"})
        report("Da xoa nut mo da luu. Chon nut mo moi truoc khi bat ON.")
        return true, "Saved opener cleared; Auto Rebirth paused."
    elseif id == "cycle-open-mode" then
        S.OpenMode = ({Auto = "Click", Click = "Activated", Activated = "Auto"})[S.OpenMode]
        S.Epoch, S.OpenFailures = S.Epoch + 1, 0
        logEvent("mode.open", {mode = S.OpenMode})
        refresh()
        return true, "Opener event: " .. S.OpenMode
    elseif id == "cycle-click-mode" then
        S.Mode = ({Auto = "Click", Click = "Activated", Activated = "Auto"})[S.Mode]
        S.Epoch = S.Epoch + 1
        logEvent("mode.rebirth", {mode = S.Mode})
        refresh()
        return true, "Action event: " .. S.Mode
    end
end

S.StopAll = function()
    if not S.Running then return false, "Module has stopped." end
    S.AutoRebirth, S.AntiAFK = false, false
    S.Epoch = S.Epoch + 1
    cancelLearning("stop-all")
    releaseInput()
    afkStatus.Text = "AFK: OFF"
    report("Da dung tat ca tinh nang. Co the bat lai trong bang dieu khien.")
    refresh()
    logEvent("automation.stop_all", {heldInput = S.Held})
    if S.Held then return false, "Automation stopped, but the executor did not release held input." end
    return true
end

S.SetEmbedded = function(value)
    if not S.Running then return false, "Module has stopped." end
    if type(value) ~= "boolean" then return false, "Embedded value must be a boolean." end
    S.Embedded = value
    panel.Visible = not value
    refresh()
    logEvent("ui.embedded", {embedded = value})
    return true
end

S.GetDiagnostics = function()
    local state = not S.Running and "stopped" or S.Learning and "selecting"
        or (S.AutoRebirth or S.AntiAFK) and "active" or "ready"
    return {
        status = state,
        detail = S.StatusText or "Ready. Features start disabled.",
        metrics = {
            {label = "Rebirth attempts", value = S.Attempts},
            {label = "Level", value = S.LastLevel and (S.LastLevel.Current .. "/" .. S.LastLevel.Required) or "Unread"},
            {label = "Saved opener", value = S.OpenPath and pathText(S.OpenPath) or "Not selected"},
            {label = "Opener event", value = S.OpenMode},
            {label = "Action event", value = S.Mode},
            {label = "Log events", value = #S.Logs},
        },
        warning = "Experimental. Input dispatch does not confirm a server rebirth; Anti-AFK depends on executor input support.",
        lastError = S.LastError,
    }
end

task.spawn(function()
    while S.Running do
        if S.AutoRebirth and not S.Learning then
            local ok, err = pcall(tickRebirth)
            if not ok and S.Running then
                S.AutoRebirth = false
                S.LastError = safeText(err)
                logEvent("automation.error", {error = S.LastError})
                logEvent("toggle.rebirth", {enabled = false, reason = "error"})
                report("Da tam dung: " .. tostring(err):sub(1, 120))
                warn("[Samurai Rebirth] " .. tostring(err))
                refresh()
            end
        end
        task.wait(math.max(2, CONFIG.Interval))
    end
end)

