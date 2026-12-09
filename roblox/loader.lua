-- Generated Roblox Hub; modules are pinned and bundled locally.
local HUB_VERSION = "v1.0.0"
local HUB_CATALOG = {{["name"] = "+1 Samurai Adventure", ["placeIds"] = {120076752101491}, ["platforms"] = {"Android"}, ["runtime"] = {["environment"] = "executor", ["guiName"] = "__SAMURAI_AFK_REBIRTH_V1", ["hideMethod"] = "CancelSelection", ["key"] = "__SAMURAI_AFK_REBIRTH_V1", ["logMethod"] = "ExportLogs", ["preserveFields"] = {"OpenPath"}, ["runningField"] = "Running", ["stopMethod"] = "Stop"}, ["sha256"] = "176a266a9c851830f20ae00414a3b2ff904e829343e104d9b574b9e110375889", ["slug"] = "one-plus-samurai-adventure", ["sourcePath"] = "games/one-plus-samurai-adventure/versions/v1.2.0/main.lua", ["status"] = "experimental", ["verifiedInGame"] = false, ["version"] = "v1.2.0"}, {["name"] = "Steal a Superpower!", ["placeIds"] = {74183246285569}, ["platforms"] = {"Android"}, ["runtime"] = {["environment"] = "global", ["guiName"] = "SASPSelfContainedHub", ["key"] = "SASPHubStop"}, ["sha256"] = "d2c63f403c5f32e8e71983bffa5fa81c2420f78e30f7af2e7d004d1873e8afb5", ["slug"] = "steal-a-superpower", ["sourcePath"] = "games/steal-a-superpower/versions/v0.1.0/main.lua", ["status"] = "experimental", ["verifiedInGame"] = false, ["version"] = "v0.1.0"}}
local HUB_MODULES = {}
HUB_MODULES["one-plus-samurai-adventure"] = function()
-- +1 Samurai Adventure | Anti-AFK + Auto Rebirth | v1.2.0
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
    pcall(previous.Stop, "reexecute")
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
    Epoch = 0, Version = "1.2.0",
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
        if not ok then S.LastError = safeText(err) end
        logEvent("afk.release", {released = ok, error = not ok and safeText(err) or "none"})
    end
end

S.Stop = function(reason)
    if not S.Running then return end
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
    Size = UDim2.fromOffset(272, 328), Position = UDim2.new(0, 12, 0, 40),
    BackgroundColor3 = Color3.fromRGB(24, 27, 36), BorderSizePixel = 0,
    Active = true, ZIndex = 2,
})
S.Collapsed = false
make("UICorner", panel, {CornerRadius = UDim.new(0, 10)})
local title = make("TextLabel", panel, {
    Size = UDim2.new(1, -44, 0, 32), Position = UDim2.fromOffset(8, 0),
    Text = "SAMURAI v1.2.0 | Auto Rebirth", Active = true,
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
    pickerLayer.Visible = S.Learning and not S.Collapsed
    title.Text = S.Collapsed and "SAMURAI v1.2.0" or "SAMURAI v1.2.0 | Auto Rebirth"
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
    S.AntiAFK = not S.AntiAFK
    logEvent("toggle.afk", {enabled = S.AntiAFK})
    if not S.AntiAFK then releaseInput() end
    afkStatus.Text = S.AntiAFK and "AFK: cho su kien idle." or "AFK: OFF"
    refresh()
end)
connect(rebirthButton.Activated, function()
    S.AutoRebirth = not S.AutoRebirth
    logEvent("toggle.rebirth", {enabled = S.AutoRebirth, reason = "manual"})
    S.Epoch = S.Epoch + 1
    S.OpenFailures = 0
    report(S.AutoRebirth and "Dang tim/kiem tra nut Rebirth..." or "Auto Rebirth: OFF")
    refresh()
end)
connect(eventButton.Activated, function()
    S.Mode = ({Auto = "Click", Click = "Activated", Activated = "Auto"})[S.Mode]
    logEvent("mode.rebirth", {mode = S.Mode})
    refresh()
end)
connect(openEventButton.Activated, function()
    S.OpenMode = ({Auto = "Click", Click = "Activated", Activated = "Auto"})[S.OpenMode]
    logEvent("mode.open", {mode = S.OpenMode})
    S.Epoch = S.Epoch + 1
    S.OpenFailures = 0
    refresh()
end)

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
connect(learnButton.Activated, startLearning)
connect(saveButton.Activated, function()
    if not S.Learning or not S.Pick then
        report("Bam Chon nut mo > cham icon Rebirth BEN TRAI > Luu nut mo.")
        return
    end
    local pick = S.Pick
    local b = pick.Button
    if not b:IsDescendantOf(playerGui) then b = resolvePath(pick.Path) end
    if not b or blockedButton(b) or b == S.Target then
        report("Nut vua chon da thay doi/khong hop le. Cham lai icon Rebirth ben trai.")
        return
    end
    -- Saving records an explicit user choice, not a closed-to-open transition.
    -- Level parsing and callback compatibility are checked during automation.
    rememberOpener(b, pick.Input, pick.Path)
    logEvent("picker.save", {button = pathText(S.OpenPath), mode = S.OpenMode})
    S.OpenNext = "Activated"
    cancelLearning("save")
    report("Da luu nut mo. Bat Rebirth: ON de chay. Neu chua mo duoc, thu Mo: Click/Activated.")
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


end

HUB_MODULES["steal-a-superpower"] = function()
-- Steal a Superpower! | Self-contained Android Hub (experimental)
-- Place ID: 74183246285569. No HTTP, loadstring, or guessed remotes.
-- Client-side heuristics only. Game updates may break features.
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local Workspace = game:GetService('Workspace')
local UserInputService = game:GetService('UserInputService')
local player = Players.LocalPlayer
assert(player, 'LocalPlayer missing')
if game.PlaceId ~= 74183246285569 then
    warn('[SASP Hub] Wrong place ID: ' .. tostring(game.PlaceId))
    return
end
local old = player.PlayerGui:FindFirstChild('SASPSelfContainedHub')
if old then old:Destroy() end
if _G.SASPHubStop then pcall(_G.SASPHubStop) end
local alive = true
local connections, highlights = {}, {}
local enabled = {}
local actions = {'Auto Farm Mobs','Auto Boss','Auto Collect Packs','Auto Open Packs','Auto Train Power','Auto Return Base','Auto Rebirth','Auto Upgrade','ESP','Auto Equip Best Card'}
for _, a in ipairs(actions) do enabled[a] = false end
local cfg = {scanInterval=1.25, farmDistance=7, promptDistance=12, autoReturnSeconds=90}
local lastReturn, lastUse, lastStatus = 0, {}, ''
local function charRoot()
    local c = player.Character
    return c, c and c:FindFirstChild('HumanoidRootPart'), c and c:FindFirstChildOfClass('Humanoid')
end
local function hasTerm(s, terms)
    s = string.lower(tostring(s or ''))
    for _, term in ipairs(terms) do if string.find(s, term, 1, true) then return true end end
    return false
end
local function modelPart(m)
    if not m then return nil end
    if m:IsA('BasePart') then return m end
    if m:IsA('Model') then return m.PrimaryPart or m:FindFirstChild('HumanoidRootPart') or m:FindFirstChildWhichIsA('BasePart', true) end
end
local function nameChain(inst)
    local s = inst.Name
    local p = inst.Parent
    for _ = 1, 2 do if not p or p == Workspace then break end; s = s .. ' ' .. p.Name; p = p.Parent end
    return s
end
local function nearestObject(predicate, maxDistance, list)
    local _, root = charRoot()
    if not root then return nil end
    local best, dist = nil, maxDistance or math.huge
    for _, v in ipairs(list) do
        if v.Parent and predicate(v) then
            local part = modelPart(v)
            if part then
                local d = (part.Position - root.Position).Magnitude
                if d < dist then best, dist = v, d end
            end
        end
    end
    return best, dist
end
local function moveNear(target, above)
    local _, root, humanoid = charRoot()
    local part = modelPart(target)
    if not root or not part or not humanoid or humanoid.Health <= 0 then return false end
    -- Experimental local CFrame movement. Server can reject/correct it.
    root.CFrame = CFrame.new(part.Position + Vector3.new(0, above or 4, 0))
    return true
end
local function throttle(key, delay)
    if os.clock() - (lastUse[key] or -1000) < delay then return false end
    lastUse[key] = os.clock()
    return true
end
local gui = Instance.new('ScreenGui')
gui.Name = 'SASPSelfContainedHub'; gui.ResetOnSpawn = false
-- CoreGui may be protected; PlayerGui is the safe default.
gui.Parent = player:WaitForChild('PlayerGui')
local function make(class, props, parent)
    local x = Instance.new(class)
    for k,v in pairs(props) do x[k]=v end
    x.Parent = parent
    return x
end
local main = make('Frame', {Size=UDim2.fromOffset(312, 470), Position=UDim2.new(0, 12, 0.15, 0), BackgroundColor3=Color3.fromRGB(22,25,36), BorderSizePixel=0, Active=true}, gui)
make('UICorner', {CornerRadius=UDim.new(0,14)}, main)
local top = make('Frame', {Size=UDim2.new(1,0,0,44), BackgroundColor3=Color3.fromRGB(37,42,59), BorderSizePixel=0, Active=true}, main)
make('UICorner',{CornerRadius=UDim.new(0,12)},top)
make('TextLabel',{Size=UDim2.new(1,-94,1,0),Position=UDim2.fromOffset(12,0),BackgroundTransparency=1,Text='SASP  |  Local Hub',TextColor3=Color3.new(1,1,1),TextSize=17,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left},top)
local minimize = make('TextButton',{Size=UDim2.fromOffset(38,34),Position=UDim2.new(1,-84,0,5),Text='—',TextSize=22,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(65,75,100),BorderSizePixel=0},top)
local close = make('TextButton',{Size=UDim2.fromOffset(38,34),Position=UDim2.new(1,-42,0,5),Text='X',TextSize=16,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(135,52,65),BorderSizePixel=0},top)
for _,b in ipairs({minimize,close}) do make('UICorner',{CornerRadius=UDim.new(0,8)},b) end
local status = make('TextLabel',{Position=UDim2.fromOffset(10,51),Size=UDim2.new(1,-20,0,35),BackgroundTransparency=1,Text='Ready: inspect map before enabling',TextWrapped=true,TextColor3=Color3.fromRGB(176,203,223),TextSize=12,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left},main)
local scroll = make('ScrollingFrame',{Position=UDim2.fromOffset(8,87),Size=UDim2.new(1,-16,1,-138),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,BackgroundTransparency=1,BorderSizePixel=0},main)
make('UIListLayout',{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},scroll)
local function setStatus(message)
    lastStatus = message
    if alive and status.Parent then status.Text = message end
end
local rows = {}
for _, action in ipairs(actions) do
    local b = make('TextButton',{Size=UDim2.new(1,-5,0,37),BackgroundColor3=Color3.fromRGB(49,56,74),TextColor3=Color3.fromRGB(233,238,248),Font=Enum.Font.GothamMedium,TextSize=13,Text='OFF    '..action,BorderSizePixel=0},scroll)
    make('UICorner',{CornerRadius=UDim.new(0,8)},b)
    rows[action]=b
    table.insert(connections,b.MouseButton1Click:Connect(function()
        enabled[action] = not enabled[action]
        b.BackgroundColor3 = enabled[action] and Color3.fromRGB(32,112,94) or Color3.fromRGB(49,56,74)
        b.Text = (enabled[action] and 'ON     ' or 'OFF    ')..action
        setStatus(action..': '..(enabled[action] and 'enabled' or 'disabled'))
    end))
end
local footer=make('Frame',{Position=UDim2.new(0,8,1,-45),Size=UDim2.new(1,-16,0,37),BackgroundTransparency=1},main)
local scanBtn=make('TextButton',{Size=UDim2.new(0.49,0,1,0),Text='SCAN MAP',TextSize=13,Font=Enum.Font.GothamBold,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(66,92,145),BorderSizePixel=0},footer)
local stopBtn=make('TextButton',{Position=UDim2.new(0.51,0,0,0),Size=UDim2.new(0.49,0,1,0),Text='STOP ALL',TextSize=13,Font=Enum.Font.GothamBold,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(135,60,71),BorderSizePixel=0},footer)
make('UICorner',{CornerRadius=UDim.new(0,7)},scanBtn);make('UICorner',{CornerRadius=UDim.new(0,7)},stopBtn)
local function stopAll()
    for k,b in pairs(rows) do enabled[k]=false;b.Text='OFF    '..k;b.BackgroundColor3=Color3.fromRGB(49,56,74) end
    for obj,h in pairs(highlights) do pcall(function() h:Destroy() end); highlights[obj]=nil end
    setStatus('Stopped all automation')
end
local function shutdown()
    alive=false;stopAll()
    for _,c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    gui:Destroy()
end
_G.SASPHubStop=shutdown
table.insert(connections,close.MouseButton1Click:Connect(shutdown))
table.insert(connections,stopBtn.MouseButton1Click:Connect(stopAll))
local collapsed=false
table.insert(connections,minimize.MouseButton1Click:Connect(function()
    collapsed=not collapsed;main.Size=UDim2.fromOffset(312,collapsed and 44 or 470)
    status.Visible=not collapsed;scroll.Visible=not collapsed;footer.Visible=not collapsed
end))
-- Mobile drag; works for mouse and touch.
local dragging, dragStart, startPos, dragInput = false,nil,nil,nil
table.insert(connections,top.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging=true;dragStart=input.Position;startPos=main.Position;dragInput=input
    end
end))
table.insert(connections,UserInputService.InputChanged:Connect(function(input)
    if dragging and dragStart and startPos and (input==dragInput or (dragInput and dragInput.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement)) then
        local delta=input.Position-dragStart
        main.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
    end
end))
table.insert(connections,UserInputService.InputEnded:Connect(function(input)
    if input==dragInput then dragging=false;dragInput=nil end
end))
-- Cache only workspace objects; never guesses any remote name or server protocol.
local cache={mobs={},bosses={},packs={},bases={},training={},upgrade={},rebirth={},prompts={}}
local function aliveNPC(m)
    if not m:IsA('Model') or m == player.Character then return false end
    if Players:GetPlayerFromCharacter(m) then return false end
    local h=m:FindFirstChildOfClass('Humanoid')
    return h~=nil and h.Health>0 and modelPart(m)~=nil
end
local function scan()
    for k in pairs(cache) do table.clear(cache[k]) end
    -- Cap to avoid excessive processing on mobile devices.
    local all=Workspace:GetDescendants()
    for i=1,math.min(#all,12000) do
        local v=all[i]
        if v:IsA('Model') and aliveNPC(v) then
            if hasTerm(nameChain(v),{'boss','dominus','king','empyreus'}) then table.insert(cache.bosses,v)
            else table.insert(cache.mobs,v) end
        elseif v:IsA('ProximityPrompt') then
            table.insert(cache.prompts,v)
            local n=nameChain(v)
            local parent=v.Parent
            if hasTerm(n,{'pack','chest','loot','drop','reward'}) and parent then table.insert(cache.packs,parent) end
            if hasTerm(n,{'bench','train','power'}) and parent then table.insert(cache.training,parent) end
            if hasTerm(n,{'upgrade','aura','trail'}) and parent then table.insert(cache.upgrade,parent) end
            if hasTerm(n,{'rebirth','prestige'}) and parent then table.insert(cache.rebirth,parent) end
        elseif v:IsA('BasePart') and hasTerm(nameChain(v),{'base','plot','home'}) then
            table.insert(cache.bases,v)
        elseif v:IsA('BasePart') and hasTerm(nameChain(v),{'pack','chest','loot','drop'}) then
            table.insert(cache.packs,v)
        end
    end
    return string.format('NPC:%d Boss:%d Pack:%d Prompt:%d Base:%d',#cache.mobs,#cache.bosses,#cache.packs,#cache.prompts,#cache.bases)
end
local function safePrompt(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then return false end
    local _,root=charRoot(); local part=prompt.Parent:IsA('Attachment') and prompt.Parent.Parent or modelPart(prompt.Parent)
    if not root or not part or not part:IsA('BasePart') then return false end
    if (part.Position-root.Position).Magnitude > math.min(cfg.promptDistance,prompt.MaxActivationDistance) then return false end
    -- Executor-specific API; not standard Roblox API. Never invoke a guessed RemoteEvent.
    if type(fireproximityprompt)=='function' then
        return pcall(fireproximityprompt,prompt)
    end
    return false
end
local function interactNamed(words, key)
    if not throttle(key,2.5) then return false end
    local _,root=charRoot(); if not root then return false end
    local best,bestDist=nil,math.huge
    for _,p in ipairs(cache.prompts) do
        local part=p.Parent and (p.Parent:IsA('Attachment') and p.Parent.Parent or modelPart(p.Parent))
        if part and part:IsA('BasePart') and hasTerm(nameChain(p)..' '..p.ActionText..' '..p.ObjectText,words) then
            local d=(part.Position-root.Position).Magnitude
            if d<bestDist then best,bestDist=p,d end
        end
    end
    if not best then setStatus(key..': no matching prompt found');return false end
    if bestDist>math.min(best.MaxActivationDistance,cfg.promptDistance) then
        moveNear(best.Parent,3);return false
    end
    local ok=safePrompt(best)
    if not ok then setStatus(key..': Delta prompt API missing/blocked') end
    return ok
end
local function targetNPC(isBoss)
    local target=nearestObject(function(v) return aliveNPC(v) end,math.huge,isBoss and cache.bosses or cache.mobs)
    if not target then setStatus(isBoss and 'Boss: none found' or 'Mob: none found');return end
    local c,root,hum=charRoot();local part=modelPart(target)
    if not root or not hum or not part then return end
    if (root.Position-part.Position).Magnitude>cfg.farmDistance then moveNear(target,5) end
    -- Uses normal equipped-tool activation, not bypassing server damage checks.
    local tool=c and c:FindFirstChildOfClass('Tool')
    if tool and throttle('attack',0.35) then
        pcall(function() tool:Activate() end)
    elseif not tool and throttle('noTool',8) then
        setStatus('Combat: equip an ability/tool manually; no tool found')
    end
end
local function closestBase()
    local _,root=charRoot();if not root then return nil end
    local owned,nearest,dist=nil,nil,math.huge
    for _,v in ipairs(cache.bases) do
        if v.Parent then
            local parent=v.Parent
            local owner=parent:GetAttribute('OwnerUserId') or parent:GetAttribute('UserId') or v:GetAttribute('OwnerUserId')
            if tostring(owner)==tostring(player.UserId) then owned=v;break end
            local d=(v.Position-root.Position).Magnitude
            if d<dist then nearest,dist=v,d end
        end
    end
    return owned or nearest
end
local function findGUIButton(words)
    local pg=player:FindFirstChild('PlayerGui');if not pg then return nil end
    for _,v in ipairs(pg:GetDescendants()) do
        if v:IsA('GuiButton') and v.Visible and hasTerm(v.Name..' '..(v:IsA('TextButton') and v.Text or ''),words) then
            return v
        end
    end
end
local function activateGUI(words, tag)
    if not throttle(tag,5) then return end
    local btn=findGUIButton(words)
    if btn then
        -- Many Roblox executors offer firesignal, but it may not perform server action.
        if type(firesignal)=='function' then
            local ok=pcall(function() firesignal(btn.Activated) end)
            setStatus(ok and (tag..': activation attempted, verify result') or (tag..': signal unsupported'))
        else
            setStatus(tag..': GUI found; tap '..btn.Name..' manually')
        end
    else
        setStatus(tag..': open the matching in-game menu first')
    end
end
local function refreshESP()
    local wanted={}
    for _,list in ipairs({cache.mobs,cache.bosses,cache.packs}) do
        for _,v in ipairs(list) do
            if v.Parent and (v:IsA('Model') or v:IsA('BasePart')) then wanted[v]=true end
        end
    end
    for obj,h in pairs(highlights) do
        if not enabled.ESP or not obj.Parent or not wanted[obj] then h:Destroy();highlights[obj]=nil end
    end
    if not enabled.ESP then return end
    local count=0
    for v in pairs(wanted) do
        count=count+1;if count>90 then break end
        if not highlights[v] then
            local h=Instance.new('Highlight')
            h.Adornee=v;h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
            h.FillTransparency=0.75;h.OutlineTransparency=0.05
            h.FillColor=table.find(cache.bosses,v) and Color3.fromRGB(255,73,73) or (table.find(cache.packs,v) and Color3.fromRGB(255,205,60) or Color3.fromRGB(70,210,160))
            h.Parent=gui;highlights[v]=h
        end
    end
end
table.insert(connections,scanBtn.MouseButton1Click:Connect(function() setStatus(scan());refreshESP() end))
-- Teleport is exposed via two deliberate manual actions to prevent unexpected motion.
local mobTP=make('TextButton',{Size=UDim2.new(1,-5,0,37),Text='TP: Nearest Mob',TextSize=13,Font=Enum.Font.GothamMedium,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(57,77,117)},scroll)
local baseTP=make('TextButton',{Size=UDim2.new(1,-5,0,37),Text='TP: Base (heuristic)',TextSize=13,Font=Enum.Font.GothamMedium,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(57,77,117)},scroll)
for _,b in ipairs({mobTP,baseTP}) do make('UICorner',{CornerRadius=UDim.new(0,8)},b) end
table.insert(connections,mobTP.MouseButton1Click:Connect(function()
    local m=nearestObject(function(v) return aliveNPC(v) end,math.huge,cache.mobs)
    setStatus(m and (moveNear(m,5) and 'Teleport attempted' or 'Teleport failed') or 'No mobs found')
end))
table.insert(connections,baseTP.MouseButton1Click:Connect(function()
    local b=closestBase();setStatus(b and (moveNear(b,5) and 'Base teleport attempted' or 'Teleport failed') or 'Base not found')
end))
scan();setStatus('Map scanned. Use SCAN MAP after zone changes.')
task.spawn(function()
    while alive and gui.Parent do
        local ok,err=pcall(function()
            if enabled.ESP then refreshESP() end
            if enabled['Auto Boss'] then targetNPC(true)
            elseif enabled['Auto Farm Mobs'] then targetNPC(false) end
            if enabled['Auto Collect Packs'] then interactNamed({'pack','chest','loot','drop','collect','claim'},'collect') end
            if enabled['Auto Open Packs'] then
                interactNamed({'open pack','open','unpack'},'openpack')
                activateGUI({'open pack','open all','reveal all'},'Open Pack GUI')
            end
            if enabled['Auto Train Power'] then interactNamed({'bench','train','training'},'train') end
            if enabled['Auto Rebirth'] then interactNamed({'rebirth','prestige'},'rebirth');activateGUI({'rebirth'},'Rebirth GUI') end
            if enabled['Auto Upgrade'] then interactNamed({'upgrade','aura','trail'},'upgrade');activateGUI({'upgrade bench','buy upgrade'},'Upgrade GUI') end
            if enabled['Auto Equip Best Card'] then activateGUI({'equip best'},'Equip Best GUI') end
            if enabled['Auto Return Base'] and os.clock()-lastReturn>cfg.autoReturnSeconds then
                lastReturn=os.clock();local b=closestBase()
                if b then moveNear(b,5) else setStatus('Return Base: base not identified') end
            end
        end)
        if not ok then warn('[SASP Hub]',err);setStatus('Loop error: '..tostring(err):sub(1,75)) end
        task.wait(cfg.scanInterval)
    end
end)
print('[SASP Hub] Loaded. No external script downloads. All toggles OFF by default.')
end

-- Roblox Hub runtime v1.0.0. Build with tools/release.py package-hub.
-- HUB_VERSION, HUB_CATALOG and HUB_MODULES are injected at build time.
-- The resulting bundle contains every pinned module; it makes no HTTP requests.

local HUB_KEY = "__ROBLOX_UNIVERSAL_HUB"
local GUI_KEY = "__ROBLOX_UNIVERSAL_HUB_GUI"
local env = _G
if type(getgenv) == "function" then
    local ok, value = pcall(getgenv)
    if ok and type(value) == "table" then env = value end
end

local previous = env[HUB_KEY]
local saved = type(previous) == "table" and type(previous.Saved) == "table" and previous.Saved or {}
if type(previous) == "table" and type(previous.Stop) == "function" then
    local ok, err = pcall(previous.Stop, "reexecute")
    if not ok or err == false then
        warn("[Roblox Hub] Previous hub could not stop: " .. tostring(err))
        return previous
    end
    if previous.Pending then
        warn("[Roblox Hub] Previous startup is still cancelling. Wait, then execute again.")
        return previous
    end
end

local H = {
    Running = true, Status = "booting", Version = HUB_VERSION,
    Saved = saved, Logs = {}, LogLimit = 150, Sequence = 0,
    Connections = {}, Epoch = 0, Collapsed = false,
    Active = nil, Pending = nil, Catalog = HUB_CATALOG,
}
env[HUB_KEY] = H
local playerGui, gui, panel, body, title, statusLabel, gameLabel, collapseButton
local started = os.clock()

local function text(value, limit)
    local ok, result = pcall(tostring, value)
    result = ok and result:gsub("[%c]", " ") or "<unreadable>"
    limit = limit or 300
    return #result > limit and (result:sub(1, limit - 3) .. "...") or result
end

local function log(kind, detail)
    H.Sequence = H.Sequence + 1
    table.insert(H.Logs, string.format("#%d +%.2fs [%s] %s", H.Sequence,
        math.max(0, os.clock() - started), text(kind, 48), text(detail or "")))
    while #H.Logs > H.LogLimit do table.remove(H.Logs, 1) end
end

local function setStatus(status, message)
    H.Status, H.Message = status, message
    if statusLabel then statusLabel.Text = message end
end

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(H.Connections, connection)
    return connection
end

local function runtimeEnv(entry)
    return entry.runtime.environment == "global" and _G or env
end

local function capture(entry)
    return {
        Entry = entry,
        Raw = runtimeEnv(entry)[entry.runtime.key],
        Gui = playerGui and playerGui:FindFirstChild(entry.runtime.guiName),
    }
end

local function copyData(value, depth)
    local kind = type(value)
    if kind == "string" or kind == "number" or kind == "boolean" then return value end
    if kind ~= "table" or (depth or 0) >= 8 then return nil end
    local result, count = {}, 0
    for key, child in pairs(value) do
        count = count + 1
        if count > 128 then break end
        if type(key) == "string" or type(key) == "number" then
            result[key] = copyData(child, (depth or 0) + 1)
        end
    end
    return result
end

local function remember(handle)
    if not handle or type(handle.Raw) ~= "table" then return end
    local fields = H.Saved[handle.Entry.slug] or {}
    for _, key in ipairs(handle.Entry.runtime.preserveFields or {}) do
        if handle.Raw[key] ~= nil then fields[key] = copyData(handle.Raw[key]) end
    end
    H.Saved[handle.Entry.slug] = fields
end

local function stopHandle(handle, reason)
    if not handle or handle.Stopped then return true end
    remember(handle)
    local runtime = handle.Entry.runtime
    local stop = runtime.stopMethod and type(handle.Raw) == "table"
        and handle.Raw[runtime.stopMethod] or (not runtime.stopMethod and handle.Raw)
    if type(stop) == "function" then
        local ok, err = pcall(stop, reason)
        if not ok or err == false then
            log("module.stop_error", handle.Entry.slug .. " | " .. text(err))
            return false
        end
    end
    if runtime.logMethod and type(handle.Raw) == "table" then
        local export = handle.Raw[runtime.logMethod]
        if type(export) == "function" then
            local ok, output = pcall(export)
            if ok and type(output) == "string" then H.LastModuleLog = output end
        end
    end
    -- Remove a partially created GUI even when initialization never installed Stop.
    if handle.Gui then pcall(function() handle.Gui:Destroy() end) end
    local target = runtimeEnv(handle.Entry)
    if target[runtime.key] == handle.Raw then target[runtime.key] = nil end
    handle.Stopped = true
    log("module.stop", handle.Entry.slug .. " | " .. tostring(reason))
    return true
end

local function validHandle(handle)
    local runtime, raw = handle.Entry.runtime, handle.Raw
    if not handle.Gui or handle.Gui.Parent ~= playerGui then return false end
    if runtime.stopMethod then
        if type(raw) ~= "table" or type(raw[runtime.stopMethod]) ~= "function" then return false end
        if runtime.runningField and raw[runtime.runningField] ~= true then return false end
        return true
    end
    return type(raw) == "function"
end

function H.ExportLogs()
    local lines = {
        "Roblox Hub " .. tostring(H.Version),
        "PlaceId=" .. tostring(game.PlaceId) .. " | GameId=" .. tostring(game.GameId),
        "Status=" .. tostring(H.Status) .. " | Running=" .. tostring(H.Running),
        "Selected=" .. (H.Selected and (H.Selected.slug .. " " .. H.Selected.version) or "none"),
        "getconnections=" .. tostring(type(getconnections) == "function")
            .. " | clipboard=" .. tostring(type(setclipboard) == "function" or type(toclipboard) == "function"),
        "Events=" .. #H.Logs .. "/" .. H.LogLimit .. " | total=" .. H.Sequence,
    }
    for _, line in ipairs(H.Logs) do table.insert(lines, line) end
    local handle = H.Active
    if handle and type(handle.Raw) == "table" and handle.Entry.runtime.logMethod then
        local export = handle.Raw[handle.Entry.runtime.logMethod]
        if type(export) == "function" then
            local ok, result = pcall(export)
            if ok and type(result) == "string" then
                table.insert(lines, "\n--- Active module diagnostics ---\n" .. result)
            end
        end
    elseif H.LastModuleLog then
        table.insert(lines, "\n--- Last module diagnostics ---\n" .. H.LastModuleLog)
    end
    return table.concat(lines, "\n")
end

function H.SetCollapsed(value)
    if not H.Running then return end
    H.Collapsed = value == true
    if panel then panel.Size = UDim2.fromOffset(300, H.Collapsed and 40 or 234) end
    if body then body.Visible = not H.Collapsed end
    if collapseButton then collapseButton.Text = H.Collapsed and "+" or "-" end
end

function H.StopModule(reason)
    H.Epoch = H.Epoch + 1
    local pending = H.Pending
    if pending then
        pending.Cancelled = true
        if pending.Thread and pending.Thread ~= coroutine.running() and type(task.cancel) == "function" then
            local cancelled, result = pcall(task.cancel, pending.Thread)
            if cancelled and result ~= false and H.Pending == pending then H.Pending = nil end
        end
        local partial = capture(pending.Entry)
        if not stopHandle(partial, reason or "stop") then
            H.Active = partial
            setStatus("error", "Khong dung duoc module dang nap. Copy log de xem loi.")
            return false
        end
    end
    if not stopHandle(H.Active, reason or "stop") then
        setStatus("error", "Khong dung duoc module. Copy log de xem loi.")
        return false
    end
    H.Active = nil
    if H.Running then
        setStatus("stopped", "Da dung cong cu. Reload de nap lai.")
        H.SetCollapsed(false)
    end
    return true
end

function H.Stop(reason)
    if not H.Running and not H.Active and not H.Pending then return true end
    local stopped = H.StopModule(reason or "close")
    if not stopped then
        warn("[Roblox Hub] Module cleanup failed; see hub logs.")
        return false
    end
    H.Running = false
    setStatus("stopped", "Hub da dong.")
    log("hub.stop", reason or "close")
    env.__ROBLOX_HUB_LAST_LOG = H.ExportLogs()
    for _, connection in ipairs(H.Connections) do pcall(function() connection:Disconnect() end) end
    H.Connections = {}
    if gui then pcall(function() gui:Destroy() end) end
    -- An initializer may still be yielded when the executor cannot cancel tasks.
    -- Reserve the singleton until it exits so it cannot overwrite a replacement.
    if env[HUB_KEY] == H and not H.Pending then env[HUB_KEY] = nil end
    return true
end

local function selectGame(placeId)
    local selected
    for _, entry in ipairs(HUB_CATALOG) do
        for _, id in ipairs(entry.placeIds) do
            if placeId == id then
                if selected and selected ~= entry then return nil, "ambiguous" end
                selected = entry
            end
        end
    end
    return selected
end

function H.ToggleTools()
    if not H.Running or H.Status == "loading" then return false end
    local handle = H.Active
    if not handle or not validHandle(handle) then
        setStatus("stopped", "Cong cu da dong. Bam Reload de nap lai.")
        return false
    end
    local show = handle.Gui.Enabled == false
    local method = handle.Entry.runtime.hideMethod
    if not show and method and type(handle.Raw) == "table" and type(handle.Raw[method]) == "function" then
        local ok, err = pcall(handle.Raw[method], "hub-hide")
        if not ok then
            log("module.hide_error", err)
            return false
        end
    end
    handle.Gui.Enabled = show
    log("module.visibility", show and "visible" or "hidden; automation unchanged")
    setStatus("loaded", show and "Da hien bang cong cu." or "Da an bang. Cac che do dang bat van chay.")
    return true
end

function H.Load()
    if not H.Running or H.Pending then return false end
    if not H.StopModule("reload") then return false end
    local selected, selectionError = selectGame(game.PlaceId)
    H.Selected = selected
    if not selected then
        setStatus(selectionError and "error" or "unsupported",
            selectionError and "Registry trung PlaceId. Copy log de kiem tra."
                or "Chua ho tro game nay. Copy log de lay ID.")
        if gameLabel then gameLabel.Text = "Game chua duoc dang ky" end
        log("detect." .. (selectionError or "unsupported"), "PlaceId=" .. tostring(game.PlaceId))
        return false
    end
    if gameLabel then gameLabel.Text = selected.name .. "  " .. selected.version end
    log("detect.match", selected.slug .. " | PlaceId=" .. tostring(game.PlaceId))
    local run = HUB_MODULES[selected.slug]
    if type(run) ~= "function" then
        setStatus("error", "Thieu module trong bundle. Copy log de kiem tra.")
        log("module.missing", selected.slug)
        return false
    end
    -- Adopt and clean up a standalone instance before starting this hub's module.
    local stale = capture(selected)
    if (stale.Raw or stale.Gui) and not stopHandle(stale, "hub-adopt") then
        H.Active = stale
        setStatus("error", "Khong dung duoc ban cu. Copy log de kiem tra.")
        return false
    end
    local epoch = H.Epoch
    local pending = {Entry = selected, Thread = coroutine.running(), Epoch = epoch}
    H.Pending = pending
    setStatus("loading", "Dang nap cong cu...")
    log("module.load", selected.slug .. " " .. selected.version)
    local ok, err = pcall(run)
    local handle = capture(selected)
    if H.Pending == pending then H.Pending = nil end
    if not H.Running or pending.Cancelled or H.Epoch ~= epoch then
        -- A Stop may arrive while a module is yielding during initialization.
        local replacement = env[HUB_KEY]
        local ownedByReplacement = replacement ~= H and type(replacement) == "table"
            and replacement.Active and replacement.Active.Raw == handle.Raw
        local stopped = ownedByReplacement or stopHandle(handle, "cancelled-start")
        if not stopped then
            H.Active = handle
            setStatus("error", "Khong dung duoc module da huy. Chay lai de thu don dep.")
        elseif not H.Running and env[HUB_KEY] == H and not H.Pending then
            env[HUB_KEY] = nil
        end
        log("module.cancelled", selected.slug)
        env.__ROBLOX_HUB_LAST_LOG = H.ExportLogs()
        return false
    end
    if not ok or not validHandle(handle) or (stale.Raw and handle.Raw == stale.Raw) then
        if not stopHandle(handle, "failed-start") then H.Active = handle end
        setStatus("error", "Nap cong cu that bai. Copy log de xem chi tiet.")
        log("module.error", not ok and err or "Module returned without a fresh running state and GUI")
        warn("[Roblox Hub] " .. text(not ok and err or "Module did not initialize: " .. selected.slug))
        return false
    end
    local fields = H.Saved[selected.slug]
    if type(fields) == "table" and type(handle.Raw) == "table" then
        for _, key in ipairs(selected.runtime.preserveFields or {}) do
            if fields[key] ~= nil then handle.Raw[key] = copyData(fields[key]) end
        end
    end
    H.Active = handle
    setStatus("loaded", "Da nap. Bat tinh nang trong bang cong cu cua game.")
    if title then title.Text = "Hub | " .. selected.name end
    log("module.ready", selected.slug .. " " .. selected.version .. " | automation defaults unchanged")
    H.SetCollapsed(true)
    return true
end

log("hub.start", "version=" .. tostring(HUB_VERSION) .. " | PlaceId=" .. tostring(game.PlaceId))
local readyAt = os.clock()
while H.Running and not game:IsLoaded() and os.clock() - readyAt < 30 do task.wait(0.1) end
if not H.Running then return H end
if not game:IsLoaded() then
    setStatus("error", "Roblox chua tai xong. Chay lai hub sau.")
    log("hub.timeout", "game load")
    warn("[Roblox Hub] Roblox did not finish loading; execute again when ready.")
    H.Stop("startup-timeout")
    return H
end
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
readyAt = os.clock()
while H.Running and not Players.LocalPlayer and os.clock() - readyAt < 20 do task.wait(0.1) end
if not H.Running then return H end
local player = Players.LocalPlayer
if player then playerGui = player:WaitForChild("PlayerGui", 20) end
if not H.Running then return H end
if not playerGui then
    log("hub.timeout", "LocalPlayer/PlayerGui")
    warn("[Roblox Hub] PlayerGui unavailable; execute again after joining the game.")
    H.Stop("startup-timeout")
    return H
end

local oldGui = playerGui:FindFirstChild(GUI_KEY)
if oldGui then oldGui:Destroy() end

local function make(class, props, parent)
    local object = Instance.new(class)
    for key, value in pairs(props) do object[key] = value end
    object.Parent = parent
    return object
end
local function corner(object, radius)
    make("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
end
local function label(name, value, position, size, parent)
    return make("TextLabel", {
        Name = name, Text = value, Position = position, Size = size,
        BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(218, 225, 240),
        Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
end
local function button(name, value, position, size, parent, callback, color)
    local object = make("TextButton", {
        Name = "AutoHub" .. name, Text = value, Position = position, Size = size,
        BackgroundColor3 = color or Color3.fromRGB(48, 60, 83),
        TextColor3 = Color3.fromRGB(239, 244, 255), BorderSizePixel = 0,
        TextSize = 13, Font = Enum.Font.GothamMedium,
    }, parent)
    corner(object, 7)
    connect(object.MouseButton1Click, callback)
    return object
end

gui = make("ScreenGui", {Name = GUI_KEY, ResetOnSpawn = false, DisplayOrder = 20}, playerGui)
H.Gui = gui
panel = make("Frame", {
    Name = "AutoHubPanel", Size = UDim2.fromOffset(300, 234),
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 60),
    BackgroundColor3 = Color3.fromRGB(20, 26, 39), BorderSizePixel = 0,
}, gui)
corner(panel, 10)
local header = make("Frame", {
    Name = "AutoHubHeader", Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = Color3.fromRGB(30, 43, 64), BorderSizePixel = 0, Active = true,
}, panel)
corner(header, 10)
title = label("AutoHubTitle", "Roblox Hub " .. HUB_VERSION, UDim2.fromOffset(10, 0), UDim2.new(1, -92, 1, 0), header)
title.Font = Enum.Font.GothamBold
title.TextWrapped = false
title.TextTruncate = Enum.TextTruncate.AtEnd
collapseButton = button("Collapse", "-", UDim2.new(1, -77, 0, 5), UDim2.fromOffset(32, 30), header,
    function() H.SetCollapsed(not H.Collapsed) end)
button("Close", "X", UDim2.new(1, -39, 0, 5), UDim2.fromOffset(32, 30), header,
    function() H.Stop("close-button") end, Color3.fromRGB(119, 51, 63))
body = make("Frame", {
    Name = "AutoHubBody", Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 1, -50),
    BackgroundTransparency = 1,
}, panel)
gameLabel = label("AutoHubGame", "Dang nhan dien game...", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 30), body)
gameLabel.Font = Enum.Font.GothamBold
label("AutoHubPlace", "PlaceId: " .. tostring(game.PlaceId), UDim2.fromOffset(0, 30), UDim2.new(1, 0, 0, 24), body)
statusLabel = label("AutoHubStatus", "Dang nap hub...", UDim2.fromOffset(0, 54), UDim2.new(1, 0, 0, 48), body)
button("Visibility", "Tools", UDim2.new(0, 0, 0, 108), UDim2.new(0.32, 0, 0, 32), body, H.ToggleTools)
button("Reload", "Reload", UDim2.new(0.34, 0, 0, 108), UDim2.new(0.32, 0, 0, 32), body, H.Load)
button("Stop", "Stop", UDim2.new(0.68, 0, 0, 108), UDim2.new(0.32, 0, 0, 32), body,
    function() H.StopModule("stop-button") end, Color3.fromRGB(119, 51, 63))
button("CopyLog", "Copy log", UDim2.fromOffset(0, 148), UDim2.new(1, 0, 0, 32), body, function()
    log("log.copy", "requested")
    local output = H.ExportLogs()
    local copied = false
    for _, name in ipairs({"setclipboard", "toclipboard"}) do
        local copy
        if name == "setclipboard" then copy = setclipboard else copy = toclipboard end
        if type(copy) == "function" then
            local ok, result = pcall(copy, output)
            if ok and result ~= false then copied = true; break end
            log("log.clipboard_error", name .. " | " .. text(result))
            output = H.ExportLogs()
        end
    end
    if copied then
        statusLabel.Text = "Da copy log hub va module dang chay."
    else
        env.__ROBLOX_HUB_LAST_LOG = output
        warn(output)
        statusLabel.Text = "Khong co clipboard. Log da luu va in vao console."
    end
end)

-- Touch and mouse drag are confined to this header, and disconnected on shutdown.
local dragInput, dragStart, startPosition
connect(header.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragInput, dragStart, startPosition = input, input.Position, panel.Position
    end
end)
connect(UIS.InputChanged, function(input)
    if not dragInput then return end
    local mouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement
    if input == dragInput or mouse then
        local delta = input.Position - dragStart
        local x = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X,
            startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
        panel.Position = x
    end
end)
connect(UIS.InputEnded, function(input)
    if input == dragInput then dragInput, dragStart, startPosition = nil, nil, nil end
end)
connect(gui.Destroying, function()
    if H.Running then H.Stop("gui-destroyed") end
end)

H.Load()
return H
