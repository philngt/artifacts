-- +1 Samurai Adventure | Anti-AFK + Auto Rebirth | v1.1.0
-- Game: https://www.roblox.com/games/120076752101491
-- Standalone: no downloads, loadstring, HTTP requests, or guessed remotes.
--
-- HOW TO USE
-- Automation starts OFF. Enable Anti-AFK and Rebirth from the panel after Execute.
-- 1. Join the game and run this entire file in your Roblox executor.
-- 2. It tries to find the Rebirth menu opener and reopen the real popup as needed.
-- 3. If it cannot find the opener: close the popup, press "Hoc nut mo", then tap
--    the game's normal Rebirth menu icon once. It learns only after the popup opens.
-- 4. Keep Rebirth: ON. "Mo" chooses the opener event; "Bam" chooses the action event.
--    Try Click / Activated separately if either button does nothing. Drag the header.
-- 5. STOP disconnects this script; executing it again replaces the old instance.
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
    pcall(previous.Stop)
end
local oldGui = playerGui:FindFirstChild(KEY)
if oldGui then oldGui:Destroy() end

local S = {
    Running = true, AntiAFK = CONFIG.AntiAFK, AutoRebirth = CONFIG.AutoRebirth,
    Connections = {}, Mode = "Auto", Attempts = 0, LastInput = nil,
    Target = nil, Bar = nil, AfkBusy = false, Held = false,
    OpenMode = "Auto", OpenPath = rememberedPath, OpenButton = nil,
    OpenInput = nil, OpenNext = "Activated", OpenFailures = 0,
    Learning = false, LearnConnections = {}, LearnEpoch = 0, LearnTicket = 0,
    Epoch = 0, Version = "1.1.0",
}
env[KEY] = S
local gui, status, afkStatus, afkButton, rebirthButton, eventButton, openEventButton, learnButton
local virtualUser
pcall(function() virtualUser = game:GetService("VirtualUser") end)

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(S.Connections, connection)
    return connection
end

local function releaseInput()
    if S.Held and virtualUser then
        local ok = pcall(function()
            virtualUser:Button2Up(Vector2.new(0, 0), S.Camera or CFrame.new())
        end)
        if ok then S.Held = false end
    end
end

S.Stop = function()
    if not S.Running then return end
    S.Running = false
    S.Epoch = S.Epoch + 1
    S.LearnEpoch = S.LearnEpoch + 1
    S.Learning = false
    S.AutoRebirth = false
    S.AntiAFK = false
    releaseInput()
    for _, connection in ipairs(S.Connections) do connection:Disconnect() end
    for _, connection in ipairs(S.LearnConnections) do connection:Disconnect() end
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
local panel = make("Frame", gui, {
    Size = UDim2.fromOffset(272, 282), Position = UDim2.new(0, 12, 0, 40),
    BackgroundColor3 = Color3.fromRGB(24, 27, 36), BorderSizePixel = 0,
    Active = true,
})
make("UICorner", panel, {CornerRadius = UDim.new(0, 10)})
local title = make("TextLabel", panel, {
    Size = UDim2.new(1, -16, 0, 32), Position = UDim2.fromOffset(8, 0),
    Text = "SAMURAI v1.1.0 | Auto Rebirth", Active = true,
    BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold, TextSize = 15,
})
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
learnButton = button("Hoc nut mo", 8, 116, 124)
local stopButton = button("STOP", 140, 116, 124)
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
status = label(158, 72)
afkStatus = label(238, 36)
local function refresh()
    afkButton.Text = "Anti-AFK: " .. (S.AntiAFK and "ON" or "OFF")
    rebirthButton.Text = "Rebirth: " .. (S.AutoRebirth and "ON" or "OFF")
    eventButton.Text = "Bam: " .. S.Mode
    openEventButton.Text = "Mo: " .. S.OpenMode
    learnButton.Text = S.Learning and "Huy hoc" or "Hoc nut mo"
end
local function report(text)
    if S.Running then status.Text = text end
end
refresh()
report(S.AutoRebirth and "Dang tim popup/nut mo Rebirth. Neu chua thay, bam Hoc nut mo."
    or "Rebirth: OFF. Bat ON de bat dau; Hoc nut mo neu can.")
afkStatus.Text = S.AntiAFK and "AFK: cho su kien idle; chua xac nhan hoat dong." or "AFK: OFF"

connect(stopButton.Activated, S.Stop)
connect(gui.Destroying, S.Stop)
connect(afkButton.Activated, function()
    S.AntiAFK = not S.AntiAFK
    if not S.AntiAFK then releaseInput() end
    afkStatus.Text = S.AntiAFK and "AFK: cho su kien idle." or "AFK: OFF"
    refresh()
end)
connect(rebirthButton.Activated, function()
    S.AutoRebirth = not S.AutoRebirth
    S.Epoch = S.Epoch + 1
    S.OpenFailures = 0
    report(S.AutoRebirth and "Dang tim/kiem tra nut Rebirth..." or "Auto Rebirth: OFF")
    refresh()
end)
connect(eventButton.Activated, function()
    S.Mode = ({Auto = "Click", Click = "Activated", Activated = "Auto"})[S.Mode]
    refresh()
end)
connect(openEventButton.Activated, function()
    S.OpenMode = ({Auto = "Click", Click = "Activated", Activated = "Auto"})[S.OpenMode]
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
        local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        local maxX = viewport and math.max(0, viewport.X - 272) or 2000
        local maxY = viewport and math.max(0, viewport.Y - 320) or 2000
        panel.Position = UDim2.fromOffset(
            math.max(0, math.min(maxX, panelStart.X.Offset + delta.X)),
            math.max(0, math.min(maxY, panelStart.Y.Offset + delta.Y)))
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
    for _ = 1, 4 do
        if not node or node == playerGui or node:IsA("ScreenGui") then return nil end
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
    if b.Parent then text = text .. " " .. clean(b.Parent.Name) end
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

local function rememberOpener(b, input)
    S.OpenButton, S.OpenPath = b, objectPath(b)
    S.OpenInput = input or S.OpenInput
    S.OpenFailures = 0
    print("[Samurai v1.1.0] Learned opener: " .. b:GetFullName())
end

local function findOpener()
    local cached = S.OpenButton
    if not cached or not cached:IsDescendantOf(playerGui) then
        cached = resolvePath(S.OpenPath)
        S.OpenButton = cached
    end
    if cached then
        if visible(cached) and not blockedButton(cached) and cached ~= S.Target then return cached end
        return nil, "Nut mo da hoc dang an/khong hop le. Dong menu khac, hoac Hoc nut mo lai."
    end
    -- Without a known popup structure, names alone cannot safely distinguish its
    -- action from the toolbar opener. Use explicit learning in that case.
    local records = actionRecords(false)
    if #records == 0 then return nil, "Chua nhan dien duoc popup. Bam Hoc nut mo, roi bam icon Rebirth." end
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
    return nil, #candidates > 1 and "Nhieu nut mo co the phu hop. Bam Hoc nut mo de chon."
        or "Chua thay nut mo. Bam Hoc nut mo, roi bam icon Rebirth."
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
    local result = {}
    for _, connection in ipairs(getconnections(signal)) do
        if connection.Enabled ~= false and connection.ForeignState ~= true
            and connection.LuaConnection ~= false and type(connection.Function) == "function" then
            table.insert(result, connection)
        end
    end
    return result
end

local function press(buttonObject, mode, input, preferred, epoch)
    if not visible(buttonObject) then return false, "Nut dang an; cho popup mo." end
    local order = mode == "Auto" and (preferred == "MouseButton1Click"
        and {"MouseButton1Click", "Activated"} or {"Activated", "MouseButton1Click"})
        or {mode == "Click" and "MouseButton1Click" or "Activated"}
    for _, name in ipairs(order) do
        local signal = buttonObject[name]
        local handlers = callbacks(signal)
        if #handlers > 0 then
            input = input or S.LastInput
            if name == "Activated" and not input then
                return false, "Cham vao man hinh mot lan de khoi tao input."
            end
            local args = name == "Activated" and {input, 1} or {}
            -- Call one event family only. Do not fire both click and Activated.
            -- Direct calls remain sequential, including callbacks that yield.
            for _, handler in ipairs(handlers) do
                if not S.Running or not S.AutoRebirth or S.Learning or S.Epoch ~= epoch then
                    return false, "Da dung/thay doi che do."
                end
                handler.Function(table.unpack(args))
            end
            return true, name
        end
    end
    return false, "Khong doc duoc callback. Thu Click / Activated."
end

local function cancelLearning()
    S.Learning = false
    S.LearnEpoch = S.LearnEpoch + 1
    S.LearnTicket = S.LearnTicket + 1
    for _, c in ipairs(S.LearnConnections) do c:Disconnect() end
    S.LearnConnections = {}
    if S.Running then refresh() end
end

local function startLearning()
    if S.Learning then cancelLearning(); report("Da huy hoc nut mo."); return end
    S.Epoch = S.Epoch + 1
    S.Learning = true
    S.LearnEpoch = S.LearnEpoch + 1
    local lesson = S.LearnEpoch
    refresh()
    report("Dong popup Rebirth, roi cham icon Rebirth ngoai menu mot lan.")
    local watched = {}
    local function watch(b)
        if not b:IsA("GuiButton") or b:IsDescendantOf(gui) or watched[b] then return end
        watched[b] = true
        -- InputBegan observes the user's real input before Activated. It neither
        -- intercepts the click nor adds a handler to our dispatched event families.
        local c = b.InputBegan:Connect(function(input)
            if not S.Running or not S.Learning or S.LearnEpoch ~= lesson then return end
            if input.UserInputType ~= Enum.UserInputType.Touch
                and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            S.LearnTicket = S.LearnTicket + 1
            local ticket = S.LearnTicket
            if blockedButton(b) or not visible(b) then return end
            local _, count = visibleAction()
            if count > 0 or popupPending(b) then
                report("Hay dong popup truoc, sau do cham icon mo Rebirth.")
                return
            end
            task.spawn(function()
                for _ = 1, math.ceil(CONFIG.OpenWait / 0.15) do
                    task.wait(0.15)
                    if not S.Running or not S.Learning or S.LearnEpoch ~= lesson
                        or S.LearnTicket ~= ticket then return end
                    local r = visibleAction()
                    if r and b:IsDescendantOf(playerGui) and not inPopup(b, {r})
                        and not r.Button:IsDescendantOf(b) and not blockedButton(b) then
                        rememberOpener(b, input)
                        S.OpenNext = "Activated"
                        cancelLearning()
                        report("Da hoc nut mo. Rebirth: ON se tu mo lai popup khi can.")
                        return
                    end
                end
                if S.Running and S.Learning and S.LearnEpoch == lesson and S.LearnTicket == ticket then
                    report("Chua thay popup Rebirth mo. Thu bam dung icon mo Rebirth.")
                end
            end)
        end)
        table.insert(S.LearnConnections, c)
    end
    for _, b in ipairs(playerGui:GetDescendants()) do watch(b) end
    table.insert(S.LearnConnections, playerGui.DescendantAdded:Connect(watch))
end
connect(learnButton.Activated, startLearning)

local function ensureOpen(epoch)
    local r, count = visibleAction()
    if r then return r end
    if count > 1 then report("Nhieu popup Rebirth. Chi de mot popup."); return nil end
    if popupPending(nil) then
        report("Popup da mo; cho thanh Level cap nhat.")
        return nil
    end
    local opener, reason = findOpener()
    if not opener then report(reason); return nil end
    if popupPending(opener) then report("Popup da mo; cho thanh Level cap nhat."); return nil end
    report("Dang mo popup Rebirth...")
    local sent, used = press(opener, S.OpenMode, S.OpenInput, S.OpenNext, epoch)
    if not sent then report(used); return nil end
    for _ = 0, math.ceil(CONFIG.OpenWait / 0.15) do
        if not S.Running or not S.AutoRebirth or S.Learning or S.Epoch ~= epoch then return nil end
        r, count = visibleAction()
        if r then
            rememberOpener(opener, S.OpenInput)
            S.OpenNext = used
            -- Let the game's opener initialize/update its level UI, then reacquire.
            task.wait(0.3)
            if not S.Running or not S.AutoRebirth or S.Learning or S.Epoch ~= epoch then return nil end
            return visibleAction()
        end
        if count > 1 then report("Nhieu popup; tam cho de tranh bam nham."); return nil end
        task.wait(0.15)
    end
    if not S.Running or S.Learning or S.Epoch ~= epoch then return nil end
    if popupPending(opener) then report("Popup da mo; cho thanh Level cap nhat."); return nil end
    -- Retry the alternate event on a LATER cycle, after checking visibility again.
    -- An immediate second click could toggle a slowly opening popup closed.
    S.OpenNext = used == "Activated" and "MouseButton1Click" or "Activated"
    S.OpenFailures = S.OpenFailures + 1
    if S.OpenFailures >= 3 then
        S.AutoRebirth = false
        refresh()
        report("Chua mo duoc popup. Thu doi Mo: Click/Activated, hoac Hoc nut mo; bat ON lai.")
    else
        report("Chua thay popup. Se kiem tra lai; co the doi Mo: Click/Activated.")
    end
    return nil
end

connect(player.Idled, function()
    if not S.Running or not S.AntiAFK or S.AfkBusy then return end
    S.AfkBusy = true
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
    if current < required then
        report("Cho du level: " .. current .. "/" .. required)
        return
    end
    local sent, detail = press(r.Button, S.Mode, S.LastInput, nil, epoch)
    if sent then
        S.Attempts = S.Attempts + 1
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
                report("Da tam dung: " .. tostring(err):sub(1, 120))
                warn("[Samurai Rebirth] " .. tostring(err))
                refresh()
            end
        end
        task.wait(math.max(2, CONFIG.Interval))
    end
end)
