-- Steal a Superpower! | Standalone + shared hub adapter | v0.2.0 (experimental)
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
local playerGui = player:WaitForChild('PlayerGui', 20)
if not playerGui then warn('[SASP Hub] PlayerGui unavailable'); return end
local previous = _G.SASPHubState
local previousStop = type(previous) == 'table' and previous.Stop or _G.SASPHubStop
if type(previousStop) == 'function' then
    local ok, result = pcall(previousStop, 'reexecute')
    if not ok or result == false then warn('[SASP Hub] Previous instance could not stop'); return end
end
local old = playerGui:FindFirstChild('SASPSelfContainedHub')
if old then old:Destroy() end
local alive = true
local connections, highlights, rows = {}, {}, {}
local gui, main, status
local enabled = {}
local actions = {'Auto Farm Mobs','Auto Boss','Auto Collect Packs','Auto Open Packs','Auto Train Power','Auto Return Base','Auto Rebirth','Auto Upgrade','ESP','Auto Equip Best Card'}
for _, a in ipairs(actions) do enabled[a] = false end
local cfg = {scanInterval=1.25, farmDistance=7, promptDistance=12, autoReturnSeconds=90}
local lastReturn, lastUse, lastStatus = 0, {}, ''
local S = {Running = true, Version = '0.2.0', Embedded = false, Epoch = 0, Logs = {}, LogLimit = 150,
    LogSequence = 0, StartedAt = os.clock(), ScanCount = 0, LastError = nil}
_G.SASPHubState = S
local function safeText(value, limit)
    local ok, text = pcall(tostring, value)
    text = ok and text:gsub('[%c]', ' ') or '<unreadable>'
    limit = limit or 240
    return #text > limit and (text:sub(1, limit - 3) .. '...') or text
end
local function log(kind, detail)
    S.LogSequence = S.LogSequence + 1
    table.insert(S.Logs, string.format('#%d +%.2fs [%s] %s', S.LogSequence,
        math.max(0, os.clock() - S.StartedAt), safeText(kind, 48), safeText(detail or '')))
    while #S.Logs > S.LogLimit do table.remove(S.Logs, 1) end
end
S.ExportLogs = function()
    local lines = {'SASP diagnostics v' .. S.Version, 'PlaceId=' .. tostring(game.PlaceId),
        'Running=' .. tostring(S.Running) .. ' | Embedded=' .. tostring(S.Embedded),
        'Status=' .. safeText(lastStatus), 'Last error=' .. safeText(S.LastError or '<none>'),
        'fireproximityprompt=' .. tostring(type(fireproximityprompt) == 'function')
            .. ' | firesignal=' .. tostring(type(firesignal) == 'function'),
        'Scans=' .. S.ScanCount .. ' | Events=' .. #S.Logs .. '/' .. S.LogLimit,
        'All gameplay actions are client-side attempts; server outcomes are not confirmed.'}
    for _, action in ipairs(actions) do table.insert(lines, action .. '=' .. tostring(enabled[action])) end
    for _, line in ipairs(S.Logs) do table.insert(lines, line) end
    return table.concat(lines, '\n')
end
local function setStatus(message)
    if lastStatus ~= message then log('status', message) end
    lastStatus = message
    if alive and status and status.Parent then status.Text = message end
end
local function stopAll()
    S.Epoch = S.Epoch + 1
    for name in pairs(enabled) do enabled[name] = false end
    for name, button in pairs(rows) do
        button.Text = 'OFF    ' .. name
        button.BackgroundColor3 = Color3.fromRGB(49, 56, 74)
    end
    local errorMessage
    for obj, highlight in pairs(highlights) do
        local ok, err = pcall(function() highlight:Destroy() end)
        if not ok then errorMessage = safeText(err) end
        highlights[obj] = nil
    end
    setStatus('Stopped all automation')
    log('automation.stop_all', errorMessage or 'all toggles disabled; highlights removed')
    if errorMessage then S.LastError = errorMessage; return false, errorMessage end
    return true
end
local function shutdown(reason)
    if not S.Running then return true end
    alive, S.Running = false, false
    stopAll()
    for _, connection in ipairs(connections) do pcall(function() connection:Disconnect() end) end
    connections = {}
    if gui then pcall(function() gui:Destroy() end) end
    log('session.stop', type(reason) == 'string' and reason or 'stop')
    _G.__SASP_LAST_LOG = S.ExportLogs()
    if _G.SASPHubState == S then _G.SASPHubState = nil end
    if _G.SASPHubStop == shutdown then _G.SASPHubStop = nil end
    return true
end
S.Stop = shutdown
S.StopAll = function()
    if not S.Running then return false, 'Module has stopped. Reload it first.' end
    return stopAll()
end
_G.SASPHubStop = shutdown
log('session.start', 'v' .. S.Version)
local FEATURES = {
    {id='auto-farm-mobs', action='Auto Farm Mobs', label='Auto Farm Mobs', description='Find a nearby NPC and activate the equipped tool.', group='Combat', kind='toggle'},
    {id='auto-boss', action='Auto Boss', label='Auto Boss', description='Prioritize a discovered boss over normal mobs.', group='Combat', kind='toggle'},
    {id='auto-collect-packs', action='Auto Collect Packs', label='Auto Collect Packs', description='Approach a matching pack or loot prompt.', group='Collection', kind='toggle'},
    {id='auto-open-packs', action='Auto Open Packs', label='Auto Open Packs', description='Attempt the discovered prompt or existing game menu action.', group='Collection', kind='toggle'},
    {id='auto-train-power', action='Auto Train Power', label='Auto Train Power', description='Use a discovered training prompt.', group='Progression', kind='toggle'},
    {id='auto-return-base', action='Auto Return Base', label='Auto Return Base', description='Attempt a return every 90 seconds; nearest base is a fallback.', group='Movement', kind='toggle'},
    {id='auto-rebirth', action='Auto Rebirth', label='Auto Rebirth', description='Attempt the existing rebirth prompt or game menu action.', group='Progression', kind='toggle'},
    {id='auto-upgrade', action='Auto Upgrade', label='Auto Upgrade', description='Attempt a discovered upgrade prompt or existing game menu action.', group='Progression', kind='toggle'},
    {id='esp', action='ESP', label='ESP', description='Highlight discovered NPCs, bosses and packs locally.', group='Visuals', kind='toggle'},
    {id='auto-equip-best-card', action='Auto Equip Best Card', label='Auto Equip Best Card', description='Use the game menu’s Equip Best button; no card ranking is performed.', group='Collection', kind='toggle'},
    {id='scan-map', label='Scan map', description='Refresh the bounded map-object cache after zone changes.', group='Map tools', kind='action'},
    {id='teleport-mob', label='Move to nearest mob', description='Attempt one local move to the nearest discovered NPC.', group='Map tools', kind='action'},
    {id='teleport-base', label='Move to base', description='Attempt one local move to a candidate base; ownership is heuristic.', group='Map tools', kind='action'},
}
local byId, idByAction = {}, {}
for _, feature in ipairs(FEATURES) do
    byId[feature.id] = feature
    if feature.action then idByAction[feature.action] = feature.id end
end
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
gui = Instance.new('ScreenGui')
gui.Name = 'SASPSelfContainedHub'; gui.ResetOnSpawn = false
-- CoreGui may be protected; PlayerGui is the safe default.
gui.Parent = playerGui
local function make(class, props, parent)
    local x = Instance.new(class)
    for k,v in pairs(props) do x[k]=v end
    x.Parent = parent
    return x
end
main = make('Frame', {Name='SASPNativePanel',Size=UDim2.fromOffset(312, 470), Position=UDim2.new(0, 12, 0.15, 0), BackgroundColor3=Color3.fromRGB(22,25,36), BorderSizePixel=0, Active=true}, gui)
make('UICorner', {CornerRadius=UDim.new(0,14)}, main)
local top = make('Frame', {Size=UDim2.new(1,0,0,44), BackgroundColor3=Color3.fromRGB(37,42,59), BorderSizePixel=0, Active=true}, main)
make('UICorner',{CornerRadius=UDim.new(0,12)},top)
make('TextLabel',{Size=UDim2.new(1,-94,1,0),Position=UDim2.fromOffset(12,0),BackgroundTransparency=1,Text='SASP v0.2.0  |  Tools',TextColor3=Color3.new(1,1,1),TextSize=17,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left},top)
local minimize = make('TextButton',{Size=UDim2.fromOffset(38,34),Position=UDim2.new(1,-84,0,5),Text='—',TextSize=22,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(65,75,100),BorderSizePixel=0},top)
local close = make('TextButton',{Size=UDim2.fromOffset(38,34),Position=UDim2.new(1,-42,0,5),Text='X',TextSize=16,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(135,52,65),BorderSizePixel=0},top)
for _,b in ipairs({minimize,close}) do make('UICorner',{CornerRadius=UDim.new(0,8)},b) end
status = make('TextLabel',{Position=UDim2.fromOffset(10,51),Size=UDim2.new(1,-20,0,35),BackgroundTransparency=1,Text='Ready: inspect map before enabling',TextWrapped=true,TextColor3=Color3.fromRGB(176,203,223),TextSize=12,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left},main)
local scroll = make('ScrollingFrame',{Position=UDim2.fromOffset(8,87),Size=UDim2.new(1,-16,1,-138),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,BackgroundTransparency=1,BorderSizePixel=0},main)
make('UIListLayout',{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},scroll)
for _, action in ipairs(actions) do
    local b = make('TextButton',{Size=UDim2.new(1,-5,0,37),BackgroundColor3=Color3.fromRGB(49,56,74),TextColor3=Color3.fromRGB(233,238,248),Font=Enum.Font.GothamMedium,TextSize=13,Text='OFF    '..action,BorderSizePixel=0},scroll)
    make('UICorner',{CornerRadius=UDim.new(0,8)},b)
    rows[action]=b
    table.insert(connections,b.MouseButton1Click:Connect(function()
        local ok, reason = S.SetFeature(idByAction[action], not enabled[action])
        if not ok then setStatus(reason) end
    end))
end
local footer=make('Frame',{Position=UDim2.new(0,8,1,-45),Size=UDim2.new(1,-16,0,37),BackgroundTransparency=1},main)
local scanBtn=make('TextButton',{Size=UDim2.new(0.49,0,1,0),Text='SCAN MAP',TextSize=13,Font=Enum.Font.GothamBold,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(66,92,145),BorderSizePixel=0},footer)
local stopBtn=make('TextButton',{Position=UDim2.new(0.51,0,0,0),Size=UDim2.new(0.49,0,1,0),Text='STOP ALL',TextSize=13,Font=Enum.Font.GothamBold,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(135,60,71),BorderSizePixel=0},footer)
make('UICorner',{CornerRadius=UDim.new(0,7)},scanBtn);make('UICorner',{CornerRadius=UDim.new(0,7)},stopBtn)
table.insert(connections,close.MouseButton1Click:Connect(shutdown))
table.insert(connections,stopBtn.MouseButton1Click:Connect(S.StopAll))
table.insert(connections,gui.Destroying:Connect(function() shutdown('gui-destroyed') end))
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
    S.ScanCount = S.ScanCount + 1
    S.LastScanAt = os.clock()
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
local function visibleGameButton(button)
    if button:IsDescendantOf(gui) then return false end
    local node = button
    while node and node ~= playerGui do
        if node.Name == '__ROBLOX_UNIVERSAL_HUB_GUI' or tostring(node.Name):sub(1, 7) == 'AutoHub' then return false end
        if node:IsA('GuiObject') and not node.Visible then return false end
        if node:IsA('ScreenGui') and not node.Enabled then return false end
        node = node.Parent
    end
    return node == playerGui
end
local function findGUIButton(words)
    for _, v in ipairs(playerGui:GetDescendants()) do
        if v:IsA('GuiButton') and visibleGameButton(v)
            and hasTerm(v.Name .. ' ' .. (v:IsA('TextButton') and v.Text or ''), words) then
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
table.insert(connections,scanBtn.MouseButton1Click:Connect(function() S.RunAction('scan-map') end))
-- Teleport is exposed via two deliberate manual actions to prevent unexpected motion.
local mobTP=make('TextButton',{Size=UDim2.new(1,-5,0,37),Text='TP: Nearest Mob',TextSize=13,Font=Enum.Font.GothamMedium,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(57,77,117)},scroll)
local baseTP=make('TextButton',{Size=UDim2.new(1,-5,0,37),Text='TP: Base (heuristic)',TextSize=13,Font=Enum.Font.GothamMedium,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(57,77,117)},scroll)
for _,b in ipairs({mobTP,baseTP}) do make('UICorner',{CornerRadius=UDim.new(0,8)},b) end
table.insert(connections,mobTP.MouseButton1Click:Connect(function() S.RunAction('teleport-mob') end))
table.insert(connections,baseTP.MouseButton1Click:Connect(function() S.RunAction('teleport-base') end))

local function availability(id)
    if not S.Running then return false, 'Module has stopped. Reload it first.' end
    local promptAPI, guiAPI = type(fireproximityprompt) == 'function', type(firesignal) == 'function'
    if (id == 'auto-collect-packs' or id == 'auto-train-power') and not promptAPI then
        return false, 'Executor does not provide fireproximityprompt.'
    end
    if (id == 'auto-open-packs' or id == 'auto-rebirth' or id == 'auto-upgrade') and not (promptAPI or guiAPI) then
        return false, 'Executor needs fireproximityprompt or firesignal for this feature.'
    end
    if id == 'auto-equip-best-card' and not guiAPI then return false, 'Executor does not provide firesignal.' end
    if id == 'teleport-mob' or id == 'teleport-base' then
        local _, root, humanoid = charRoot()
        if not root or not humanoid or humanoid.Health <= 0 then return false, 'Wait for a living character to spawn.' end
    end
    return true
end
S.GetFeatures = function()
    local result = {}
    for _, definition in ipairs(FEATURES) do
        local feature = {}
        for key, value in pairs(definition) do if key ~= 'action' then feature[key] = value end end
        if definition.kind == 'toggle' then feature.enabled = enabled[definition.action] == true end
        feature.available, feature.reason = availability(definition.id)
        table.insert(result, feature)
    end
    return result
end
S.SetFeature = function(id, value)
    if type(value) ~= 'boolean' then return false, 'Feature value must be a boolean.' end
    local feature = byId[id]
    if not feature or feature.kind ~= 'toggle' then return false, 'Unknown toggle: ' .. safeText(id) end
    if not S.Running then return false, 'Module has stopped. Reload it first.' end
    if value then
        local available, reason = availability(id)
        if not available then log('feature.unavailable', id .. ' | ' .. reason); return false, reason end
    end
    enabled[feature.action] = value
    S.Epoch = S.Epoch + 1
    local row = rows[feature.action]
    if row then
        row.Text = (value and 'ON     ' or 'OFF    ') .. feature.action
        row.BackgroundColor3 = value and Color3.fromRGB(32,112,94) or Color3.fromRGB(49,56,74)
    end
    if id == 'esp' and not value then
        for obj, highlight in pairs(highlights) do
            pcall(function() highlight:Destroy() end)
            highlights[obj] = nil
        end
    end
    log('feature.toggle', id .. '=' .. tostring(value))
    setStatus(feature.label .. ': ' .. (value and 'enabled' or 'disabled'))
    return true
end
S.RunAction = function(id)
    local feature = byId[id]
    if not feature or feature.kind ~= 'action' then return false, 'Unknown action: ' .. safeText(id) end
    local available, reason = availability(id)
    if not available then return false, reason end
    local ok, success, message = pcall(function()
        if id == 'scan-map' then
            local result = scan()
            refreshESP()
            return true, result
        elseif id == 'teleport-mob' then
            local target = nearestObject(aliveNPC, math.huge, cache.mobs)
            if not target then return false, 'No mobs found. Scan the map again after zone changes.' end
            local moved = moveNear(target, 5)
            return moved, moved and 'Local move attempted; verify the server result.' or 'Move failed.'
        elseif id == 'teleport-base' then
            local target = closestBase()
            if not target then return false, 'No base found. Scan the map again after zone changes.' end
            local moved = moveNear(target, 5)
            return moved, moved and 'Base move attempted; ownership is heuristic.' or 'Move failed.'
        end
    end)
    if not ok then
        S.LastError = safeText(success)
        log('action.error', id .. ' | ' .. S.LastError)
        setStatus('Action error: ' .. S.LastError)
        return false, S.LastError
    end
    setStatus(message)
    log('action.result', id .. ' | ' .. tostring(success) .. ' | ' .. message)
    return success == true, message
end
S.SetEmbedded = function(value)
    if not S.Running then return false, 'Module has stopped.' end
    if type(value) ~= 'boolean' then return false, 'Embedded value must be a boolean.' end
    S.Embedded = value
    main.Visible = not value
    log('ui.embedded', tostring(value))
    return true
end
S.GetDiagnostics = function()
    local active = 0
    for _, value in pairs(enabled) do if value then active = active + 1 end end
    return {
        status = not S.Running and 'stopped' or active > 0 and 'active' or 'ready',
        detail = lastStatus ~= '' and lastStatus or 'Ready. Features start disabled.',
        metrics = {
            {label='Active features', value=active}, {label='NPCs', value=#cache.mobs},
            {label='Bosses', value=#cache.bosses}, {label='Packs', value=#cache.packs},
            {label='Prompts', value=#cache.prompts}, {label='Bases', value=#cache.bases},
            {label='Map scans', value=S.ScanCount}, {label='Log events', value=#S.Logs},
        },
        warning = 'Experimental name-based discovery. Movement and interactions are attempts; ownership and server outcomes are unverified.',
        lastError = S.LastError,
    }
end

scan();setStatus('Map scanned. Use SCAN MAP after zone changes.')
task.spawn(function()
    while alive and gui.Parent do
        local epoch = S.Epoch
        local function current() return alive and S.Running and S.Epoch == epoch end
        local ok,err=pcall(function()
            if enabled.ESP then refreshESP() end
            if not current() then return end
            if enabled['Auto Boss'] then targetNPC(true)
            elseif enabled['Auto Farm Mobs'] then targetNPC(false) end
            if not current() then return end
            if enabled['Auto Collect Packs'] then interactNamed({'pack','chest','loot','drop','collect','claim'},'collect') end
            if not current() then return end
            if enabled['Auto Open Packs'] then
                interactNamed({'open pack','open','unpack'},'openpack')
                if not current() then return end
                activateGUI({'open pack','open all','reveal all'},'Open Pack GUI')
            end
            if not current() then return end
            if enabled['Auto Train Power'] then interactNamed({'bench','train','training'},'train') end
            if not current() then return end
            if enabled['Auto Rebirth'] then
                interactNamed({'rebirth','prestige'},'rebirth')
                if not current() then return end
                activateGUI({'rebirth'},'Rebirth GUI')
            end
            if not current() then return end
            if enabled['Auto Upgrade'] then
                interactNamed({'upgrade','aura','trail'},'upgrade')
                if not current() then return end
                activateGUI({'upgrade bench','buy upgrade'},'Upgrade GUI')
            end
            if not current() then return end
            if enabled['Auto Equip Best Card'] then activateGUI({'equip best'},'Equip Best GUI') end
            if not current() then return end
            if enabled['Auto Return Base'] and os.clock()-lastReturn>cfg.autoReturnSeconds then
                lastReturn=os.clock();local b=closestBase()
                if b then moveNear(b,5) else setStatus('Return Base: base not identified') end
            end
        end)
        if not ok then S.LastError = safeText(err); log('automation.error', S.LastError); warn('[SASP Hub]',err);setStatus('Loop error: '..S.LastError) end
        task.wait(cfg.scanInterval)
    end
end)
print('[SASP Hub] Loaded. No external script downloads. All toggles OFF by default.')
