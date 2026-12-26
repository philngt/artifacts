-- Generated Roblox Hub; modules are pinned and bundled locally.
local HUB_VERSION = "v2.17.3"
local HUB_CATALOG = {{["name"] = "+1 Samurai Adventure", ["placeIds"] = {120076752101491}, ["platforms"] = {"Android"}, ["runtime"] = {["environment"] = "executor", ["guiName"] = "__SAMURAI_AFK_REBIRTH_V1", ["hideMethod"] = "CancelSelection", ["key"] = "__SAMURAI_AFK_REBIRTH_V1", ["logMethod"] = "ExportLogs", ["preserveFields"] = {"OpenPath", "LearnedProfile"}, ["runningField"] = "Running", ["stopMethod"] = "Stop"}, ["sha256"] = "5024394a0ee27ebaf0597c90cf767cd739512a79eafb492a7ea92b8272617c6d", ["sharedVersion"] = "v1.8.0", ["slug"] = "one-plus-samurai-adventure", ["sourcePath"] = "games/one-plus-samurai-adventure/versions/v1.18.3/main.lua", ["status"] = "experimental", ["verifiedInGame"] = false, ["version"] = "v1.18.3"}, {["name"] = "Steal a Superpower!", ["placeIds"] = {74183246285569}, ["platforms"] = {"Android"}, ["runtime"] = {["environment"] = "global", ["guiName"] = "SASPSelfContainedHub", ["key"] = "SASPHubState", ["logMethod"] = "ExportLogs", ["runningField"] = "Running", ["stopMethod"] = "Stop"}, ["sha256"] = "d36bc830905101f0fa753e50ed77a3f87a357d824071078126d04128865ff545", ["slug"] = "steal-a-superpower", ["sourcePath"] = "games/steal-a-superpower/versions/v0.2.0/main.lua", ["status"] = "experimental", ["verifiedInGame"] = false, ["version"] = "v0.2.0"}}
local HUB_MODULES = {}
-- Hub shared tools v1.8.0. The packager embeds this factory once.
-- All delivery is opt-in. Only the Telegram transport can read credentials.
local function createHubTools(player, playerGui, env, options)
    local opts = options or {}
    local S = {Running = true, ForceLandscape = false, AutoRelocate = false, AntiAFK = false, AfkEpoch = 0, AfkPulses = 0, AfkIdleSignals = 0,
        Held = false, Connections = {}, Capabilities = {}, RecordEvents = false,
        InteractionEvents = {}, InteractionSequence = 0, EventLimit = 100, LogStarted = os.clock()}
    local CONFIG = {AfkInterval = 75, AfkMinimumGap = 5}
    local UIS = game:GetService("UserInputService")
    local httpService, virtualUser
    pcall(function() httpService = game:GetService("HttpService") end)
    pcall(function() virtualUser = game:GetService("VirtualUser") end)
    S.Capabilities.virtualUser = virtualUser ~= nil
    local function connect(signal, fn)
        table.insert(S.Connections, signal:Connect(fn))
    end
    local function telegram()
        local token, chat, enabled, generation = nil, nil, false, 0
        local queue, last, sent, running, nextAt = {}, {}, 0, false, 0
        local reportPending, reportStatus, reportNext = false, nil, 0
        local demo = __HUB_SIMULATOR == true
        local status = demo and "Mô phỏng · không gửi ra ngoài" or "Chưa cấu hình"
        local function transport()
            if type(request) == "function" then return request end
            if type(http_request) == "function" then return http_request end
            if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
        end
        local function supported()
            return demo or (transport() ~= nil and httpService ~= nil and type(httpService.JSONEncode) == "function"
                and type(httpService.JSONDecode) == "function")
        end
        local unavailable = "Executor cần hỗ trợ request và JSON để gửi Telegram."
        local T = {}
        function T.Status()
            return {configured = token ~= nil, enabled = enabled, demo = demo, available = supported(),
                reportPending = reportPending, reportStatus = reportStatus,
                sent = sent, pending = #queue + (running and 1 or 0), status = status}
        end
        -- Reconfiguration, Stop All and closing invalidate queued work and
        -- late responses. An HTTP request already in flight cannot be recalled.
        function T.Disable()
            enabled, generation, queue, last, running = false, generation + 1, {}, {}, false
            reportPending, reportStatus, reportNext = false, nil, 0
            status = token and "Đã lưu trong phiên · gửi sự kiện đang tắt" or "Chưa cấu hình"
        end
        function T.Clear()
            token, chat, sent = nil, nil, 0
            T.Disable()
        end
        function T.Save(key, dest)
            -- A failed replacement must never leave the old recipient active.
            T.Clear()
            if not supported() then return false, unavailable end
            if demo then
                key, dest = "demo", "local"
            else
                key = tostring(key or ""):match("^%s*(.-)%s*$")
                dest = tostring(dest or ""):match("^%s*(.-)%s*$")
                local secret = key:match("^%d+:([%w_%-]+)$")
                if not secret or #secret < 20 or #key > 128 then return false, "Bot Token không hợp lệ." end
                if not ((dest:match("^%-?[1-9]%d*$") and #dest <= 17)
                    or (dest:match("^@[%a][%w_]+$") and #dest >= 6 and #dest <= 33)) then
                    return false, "Nhập Chat ID dạng số hoặc @username của kênh."
                end
            end
            token, chat = key, dest
            status = demo and "Đã cấu hình mẫu · chỉ mô phỏng" or "Đã lưu trong phiên · bấm Gửi thử để kiểm tra."
            return true, status
        end
        function T.Enable(value)
            if not value then T.Disable(); return true end
            if not token then return false, "Mở Cấu hình Telegram và lưu trước khi bật." end
            if not supported() then return false, unavailable end
            enabled = true
            status = demo and "Đang mô phỏng thông báo" or "Đang nhận sự kiện"
            return true
        end
        local function documentBody(item)
            -- In-memory upload. The filename and caption contain no player or chat identifiers.
            local boundary = "RobloxHubForm_" .. item.stamp .. "_" .. tostring(sent + 1)
            while item.json:find(boundary, 1, true) do boundary = boundary .. "x" end
            local filename = "hub-events-" .. tostring(game.PlaceId) .. "-" .. item.stamp .. ".json"
            local caption = (opts.gameName or "Place " .. tostring(game.PlaceId))
                .. " · " .. item.count .. " sự kiện · " .. (opts.hubVersion or "Roblox Hub")
            local separator = "--" .. boundary
            local body = table.concat({
                separator, 'Content-Disposition: form-data; name="chat_id"', "", chat,
                separator, 'Content-Disposition: form-data; name="caption"', "", caption,
                separator, 'Content-Disposition: form-data; name="document"; filename="' .. filename .. '"',
                "Content-Type: application/json", "", item.json, separator .. "--", "",
            }, "\r\n")
            return "multipart/form-data; boundary=" .. boundary, body
        end
        local function deliver(item)
            if demo then
                return true, item.json and "Mô phỏng gửi JSON · không gửi ra ngoài" or "Mô phỏng thành công · không gửi ra ngoài"
            end
            local call = transport()
            if not call then return false, unavailable end
            local method, contentType, payload
            if item.json then
                method = "sendDocument"
                contentType, payload = documentBody(item)
            else
                method = "sendMessage"
                contentType, payload = "application/json", httpService:JSONEncode({chat_id = chat, text = item.text})
            end
            -- Never surface an HTTP exception, URL or response body. Some
            -- executors include the entire request in their error messages.
            local response = call({
                Url = "https://api.telegram.org/bot" .. token .. "/" .. method,
                Method = "POST", Headers = {["Content-Type"] = contentType},
                Body = payload, Timeout = 10,
            })
            if type(response) ~= "table" then return false, "Không nhận được phản hồi từ Telegram." end
            local code = tonumber(response.StatusCode or response.Status)
            if code == 401 or code == 404 then return false, "Kiểm tra lại Bot Token." end
            if code == 400 or code == 403 then return false, "Kiểm tra Chat ID, quyền gửi và lệnh /start." end
            if code == 429 then return false, "Telegram giới hạn tần suất. Thử lại sau." end
            if code ~= 200 or response.Success == false then return false, "Telegram chưa xác nhận tin nhắn." end
            local body = httpService:JSONDecode(response.Body)
            if type(body) ~= "table" or body.ok ~= true then return false, "Telegram từ chối tin nhắn." end
            return true, item.json and ("Telegram đã nhận JSON · " .. item.count .. " sự kiện.") or "Telegram đã nhận tin nhắn."
        end
        local function failed(reason)
            local hadReport = reportPending
            T.Disable()
            status = reason
            if hadReport then reportStatus = "Chưa xác nhận gửi JSON. " .. reason end
        end
        local function send(item)
            if not token or (not item.json and not item.test and not enabled) then return false, "Hãy lưu cấu hình trước." end
            if not supported() then return false, unavailable end
            local now = os.clock()
            if item.test and running then return false, "Đang gửi. Hãy đợi kết quả." end
            if #queue >= 10 then return false, "Hàng chờ Telegram đã đầy. Thử lại sau." end
            for previous, at in pairs(last) do
                if now - at >= 15 then last[previous] = nil end
            end
            if item.json then
                if reportPending or now < reportNext then return false, "Vui lòng đợi trước khi gửi lại JSON." end
                reportPending, reportStatus, reportNext = true, "Đang chờ gửi báo cáo JSON…", now + 2
            elseif not item.test then
                if last[item.text] then return false end
                last[item.text] = now
            end
            table.insert(queue, item)
            if running then return true end
            local ticket = generation
            running, status = true, "Đang gửi…"
            task.spawn(function()
                while ticket == generation and #queue > 0 do
                    local item = table.remove(queue, 1)
                    if nextAt > os.clock() then task.wait(nextAt - os.clock()) end
                    if ticket ~= generation then return end
                    nextAt = os.clock() + 2
                    if item.json then reportStatus = "Đang gửi báo cáo JSON…" end
                    local waiting = true
                    if not demo then
                        task.delay(12, function()
                            if waiting and ticket == generation then
                                failed("Telegram phản hồi quá lâu. Đã tắt gửi.")
                            end
                        end)
                    end
                    local ok, success, detail = pcall(deliver, item)
                    waiting = false
                    if ticket ~= generation then return end
                    if not ok or not success then
                        failed(ok and detail or "Không thể gửi Telegram. Kiểm tra kết nối và quyền HTTP.")
                        return
                    end
                    sent, status = sent + 1, detail
                    if item.json then reportPending, reportStatus = false, detail end
                end
                if ticket == generation then running = false end
            end)
            return true
        end
        function T.Test() return send({text="Roblox Hub · Tin nhắn thử kết nối Telegram.", test=true}) end
        function T.Report(json, count)
            local ok, reason = send({json=json, count=count, stamp=os.date("!%Y%m%d-%H%M%SZ")})
            return ok, reason or reportStatus
        end
        function T.Notify(message)
            if enabled then send({text="Roblox Hub · " .. (opts.gameName or "Place " .. tostring(game.PlaceId)) .. "\n" .. message}) end
        end
        return T
    end
    S.Telegram = opts.telegram or telegram()
    local function safeText(value, limit)
        local ok, result = pcall(tostring, value)
        if not ok then return "<unreadable>" end
        result = result:gsub("[%c]", " ")
        result = result:gsub("%d+:[%w_%-]+", function(candidate)
            return #candidate >= 22 and "<redacted>" or candidate
        end)
        for _, private in ipairs({player.Name or "", player.DisplayName or "", tostring(player.UserId or "")}) do
            if #private >= 3 then result = result:gsub(private:gsub("([^%w])", "%%%1"), "<account>") end
        end
        result = result:gsub("[%w%.%+_%-]+@[%w%.%-]+%.[%a]+", "<redacted>")
        limit = limit or 240
        if #result <= limit then return result end
        -- Limits are bytes, but a report string must end on a complete UTF-8 codepoint.
        local cut = math.max(0, limit - 3)
        local first = cut
        while first > 0 do
            local byte = result:byte(first)
            if byte < 128 or byte >= 192 then break end
            first = first - 1
        end
        if first > 0 then
            local byte = result:byte(first)
            local width = byte < 128 and 1 or byte < 224 and 2 or byte < 240 and 3 or 4
            if first + width - 1 > cut then cut = first - 1 end
        else
            cut = 0
        end
        return result:sub(1, cut) .. "..."
    end
    local function serializable(value, depth)
        local kind = type(value)
        if kind == "string" then return safeText(value, 300) end
        if kind == "number" or kind == "boolean" then return value end
        if kind ~= "table" or (depth or 0) > 8 then return nil end
        local result, count = {}, 0
        for key, child in pairs(value) do
            count = count + 1
            if count > 128 then break end
            if type(key) == "string" or type(key) == "number" then result[key] = serializable(child, (depth or 0) + 1) end
        end
        return result
    end

    S.SafeText, S.Serializable = safeText, serializable
    local function logEvent(kind, data)
        if opts.log then
            local parts = {}
            for k, v in pairs(data or {}) do table.insert(parts, k .. "=" .. safeText(v, 100)) end
            table.sort(parts)
            opts.log(kind, table.concat(parts, " | "))
        end
        if S.OnLog then pcall(S.OnLog, kind, data) end
    end
    function S.Record(kind, details)
        if not S.Running or not S.RecordEvents then return end
        S.InteractionSequence = S.InteractionSequence + 1
        local event = {seq=S.InteractionSequence, time=math.max(0, os.clock() - S.LogStarted),
            kind=safeText(kind, 64), details=serializable(details or {})}
        table.insert(S.InteractionEvents, event)
        if #S.InteractionEvents > S.EventLimit then table.remove(S.InteractionEvents, 1) end
    end
    -- The anchor is private to this instance. Reports and event messages
    -- expose only the phase, relative distance and completed returns.
    local Relocate = {}
    do
        local ARRIVE, STALL, RETRY, WARMUP = .15, 1.35, 2.5, 5
        local radius, entered = 0, S.LogStarted
        local lastScene, lastMap, nextMapRead = nil, nil, 0
        local BIND = "__RobloxHub_Relocate"
        local active, trip
        local function character()
            local model = player.Character
            local humanoid = model and model:FindFirstChildOfClass("Humanoid")
            local root = model and model:FindFirstChild("HumanoidRootPart")
            if root and humanoid and humanoid.Health > 0 then return humanoid, root end
        end
        local function status(s, phase, reason)
            if s.phase == phase and s.reason == reason then return end
            s.phase, s.reason = phase, reason
            if s == trip then return end
            S.Record("relocate.state", {phase=phase, reason=reason, returns=s.returns, radius=radius})
        end
        local function release(s)
            local owner = s.owner
            s.owner = nil
            if owner then
                pcall(function() owner:Move(Vector3.new(0, 0, 0), false) end)
                if s == trip then return end
                S.RelocateReleasedAt = os.clock()
                if S.RelocateReleased then S.RelocateReleased() end
            end
        end
        local function cancelRoute(s)
            s.pending, s.waypoints, s.best, s.retryAt, s.stalledAt = nil, nil, nil, nil, nil
        end
        local function interrupt(s, phase, reason)
            release(s)
            cancelRoute(s)
            s.humanoid, s.distance, s.correcting = nil, nil, false
            status(s, phase, reason)
        end
        local function stop(reason)
            local s = active
            if not s then return end
            active, S.AutoRelocate = nil, false
            if s.bound then pcall(function() s.run:UnbindFromRenderStep(BIND) end) end
            interrupt(s, "off", reason)
            s.anchor = nil
            if S.RelocateCancel then S.RelocateCancel() end
        end

        -- Walk directly when possible. Ask for a path only on a different
        -- level or after stalled progress. No yielding inside render callbacks.
        local function route(s, start, now)
            release(s)
            cancelRoute(s)
            local token, anchor = {}, s.anchor
            s.pending, s.deadline = token, now + 6
            status(s, "returning", "planning")
            task.spawn(function()
                local path
                local ok, nodes = pcall(function()
                    path = game:GetService("PathfindingService"):CreatePath({AgentCanJump=true, WaypointSpacing=4})
                    path:ComputeAsync(start, anchor)
                    if path.Status == Enum.PathStatus.Success then return path:GetWaypoints() end
                end)
                if path then pcall(function() path:Destroy() end) end
                if s.pending ~= token or (active ~= s and trip ~= s) then return end
                s.pending = nil
                if not ok or type(nodes) ~= "table" or #nodes < 2 then
                    s.retryAt = os.clock() + RETRY
                    status(s, "blocked", "no-path")
                    return
                end
                -- The first waypoint describes the starting position.
                s.waypoints, s.index, s.jump = nodes, 2, nil
                status(s, "returning", "path")
            end)
        end

        local function steer(s, humanoid, pos, now, dt)
            if s.pending then
                if now >= s.deadline then
                    s.pending, s.retryAt = nil, now + RETRY
                    status(s, "blocked", "path-timeout")
                end
                return
            end
            if s.retryAt then
                if now < s.retryAt then return end
                s.retryAt = nil -- a previously blocked route might now be clear
            end
            local target = s.anchor
            while s.waypoints do
                local node = s.waypoints[s.index]
                if not node then
                    s.waypoints, s.best = nil, nil
                    break
                end
                local p = node.Position
                local near = (p.X-pos.X)^2 + (p.Z-pos.Z)^2 <= 1.5^2
                if node.Action == Enum.PathWaypointAction.Jump and s.jump ~= s.index then
                    humanoid.Jump, s.jump = true, s.index
                end
                if not near then target = p; break end
                s.index, s.best = s.index + 1, nil
            end
            local dx, dz = target.X-pos.X, target.Z-pos.Z
            local distance = math.sqrt(dx*dx + dz*dz)
            if not s.best or distance < s.best - .25 then
                s.best, s.stalledAt = distance, now + STALL
            end
            if now >= s.stalledAt or (not s.waypoints and math.abs(target.Y-pos.Y) > 3 and distance < 2) then
                if s.lastPlan and now < s.lastPlan + RETRY then
                    release(s)
                    cancelRoute(s)
                    s.retryAt = s.lastPlan + RETRY
                    status(s, "blocked", "waiting-for-path")
                else
                    s.lastPlan = now
                    route(s, pos, now)
                end
                return
            end
            if distance < .01 then release(s); return end
            status(s, "returning", s.waypoints and "path" or "direct")
            if s ~= trip and not s.owner and S.RelocateMoving then S.RelocateMoving() end
            s.owner = humanoid
            -- Ease off when one full-speed frame could overshoot the target.
            local stride = math.max(0, humanoid.WalkSpeed or 16) * math.min(dt or .05, .2)
            local divisor = math.max(distance, stride)
            humanoid:Move(Vector3.new(dx/divisor, 0, dz/divisor), false)
        end
        -- Modules that own a temporary destination drive the same walker
        -- while RelocatePause is active. Never replace a user anchor, change
        -- its radius, or fire Auto Fight restoration for a module walk.
        function S.CancelWalk()
            if not trip then return end
            release(trip)
            cancelRoute(trip)
            trip = nil
        end
        function S.WalkStep(goal, dt)
            local humanoid, root = character()
            if not S.Running or not humanoid or humanoid.Sit or humanoid.PlatformStand
                or root.Anchored or (active and active.owner) then
                S.CancelWalk()
                return false
            end
            if trip and (trip.humanoid ~= humanoid or trip.anchor ~= goal) then S.CancelWalk() end
            local delta = goal - root.Position
            if delta.X^2 + delta.Z^2 <= ARRIVE^2 and math.abs(delta.Y) <= 3 then
                S.CancelWalk()
                return humanoid.FloorMaterial ~= Enum.Material.Air
            end
            trip = trip or {anchor=goal, humanoid=humanoid}
            steer(trip, humanoid, root.Position, os.clock(), dt)
            return false
        end
        -- Track the map clock independently of the switch. A respawn in the
        -- same map does not reset the clock. Ignore missing labels during HUD rebuilds.
        local function syncMap(now, force)
            if not force and now < nextMapRead then return end
            nextMapRead = now + .1
            local scene, map
            if S.RelocateContext then
                scene, map = S.RelocateContext()
            else
                scene, map = "world", player:GetAttribute("CurrentMap") or player:GetAttribute("CurrentWorld")
            end
            local changed = lastScene and (scene ~= lastScene or map and lastMap and map ~= lastMap)
            if scene ~= lastScene then lastMap = nil end
            lastScene, lastMap = scene, map or lastMap
            if not changed then return end
            entered = now
            if active then
                interrupt(active, "warming-up", "map-entry")
                active.anchor, active.lastPlan = nil, nil
                if S.RelocateCancel then S.RelocateCancel() end
            end
        end
        task.spawn(function()
            while S.Running do
                if not active then pcall(syncMap, os.clock(), true) end
                task.wait(.5)
            end
        end)
        local function capture(s, pos, now)
            if now + 1e-6 < entered + WARMUP then
                status(s, "warming-up", "map-entry")
                return false
            end
            s.anchor, s.distance = Vector3.new(pos.X, pos.Y, pos.Z), 0
            status(s, "anchored", "in-range")
            return true
        end
        local function tick(s, dt)
            local now = os.clock()
            if s.nextRead and now < s.nextRead then return end
            s.nextRead = nil
            syncMap(now)
            local pause = S.RelocatePause and S.RelocatePause()
            local humanoid, root = character()
            if pause or not humanoid or humanoid.Sit or humanoid.PlatformStand or root.Anchored then
                local why = pause or (humanoid and "immobile" or "respawning")
                interrupt(s, pause and "paused" or "waiting", why)
                s.nextRead = now + .1
                return
            end
            if s.humanoid ~= humanoid then
                release(s)
                cancelRoute(s)
                s.humanoid, s.lastPlan, s.correcting = humanoid, nil, false
            end
            local pos = root.Position
            if not s.anchor then
                if humanoid.FloorMaterial == Enum.Material.Air then return end
                if not capture(s, pos, now) then return end
            end
            local delta = s.anchor - pos
            s.distance = math.sqrt(delta.X^2 + delta.Z^2)
            -- Radius is measured on the ground. Keep pathfinding for a different floor.
            local differentFloor = math.abs(delta.Y) > 3
            if not s.correcting and s.distance <= math.max(radius, ARRIVE)
                and humanoid.FloorMaterial == Enum.Material.Air then
                s.nextRead = now + .1
                return
            end
            if not differentFloor and (s.distance <= ARRIVE or (not s.correcting and s.distance <= radius)) then
                if s.correcting then
                    release(s)
                    cancelRoute(s)
                    s.returns, s.correcting, s.lastPlan = s.returns+1, false, nil
                end
                status(s, "anchored", "in-range")
                s.nextRead = now + .1
                return
            end
            s.correcting = true
            steer(s, humanoid, pos, now, dt)
        end
        function Relocate.set(value)
            if not value then stop("disabled"); return true end
            if active then return true end -- enabling twice never recaptures
            local humanoid, root = character()
            if not humanoid then return false, "Chưa có nhân vật để neo. Hãy thử lại khi hồi sinh." end
            local now = os.clock()
            syncMap(now, true)
            local s = {returns=0}
            active, S.AutoRelocate = s, true
            if not (S.RelocatePause and S.RelocatePause()) and humanoid.FloorMaterial ~= Enum.Material.Air then
                capture(s, root.Position, now)
            else
                status(s, "waiting", "map-entry")
            end
            local function step(dt)
                if not S.Running or active ~= s then return end
                local ok = pcall(tick, s, dt)
                if not ok and active == s then
                    stop("movement-error")
                    logEvent("relocate.error", {reason="movement-error"})
                end
            end
            -- Apply only during a correction, after player input.
            s.bound = pcall(function()
                s.run = game:GetService("RunService")
                s.run:BindToRenderStep(BIND, 190, step)
            end)
            if not s.bound then
                task.spawn(function()
                    while active == s and S.Running do
                        step()
                        task.wait(.05)
                    end
                end)
            end
            return true
        end
        function Relocate.cycle()
            radius = (radius + 5) % 25
            if active then
                -- A wider radius may already contain the avatar. Never re-anchor.
                if active.correcting and active.distance and active.distance <= radius then
                    interrupt(active, "anchored", "radius-changed")
                end
                active.nextRead = nil
            end
            S.Record("relocate.radius", {radius=radius})
            return true, "Bán kính Auto Relocate · " .. radius .. " studs"
        end
        function S.RelocateReport()
            local s = active
            if not s then return {enabled=false, phase="off", returns=0, radius=radius} end
            return {enabled=true, phase=s.phase, reason=s.reason, returns=s.returns, radius=radius,
                remaining=s.phase == "warming-up" and math.max(0, math.ceil(entered + WARMUP - os.clock())) or nil,
                distance=s.distance and math.floor(s.distance*10+.5)/10 or nil}
        end
        function S.RelocateSummary()
            local s = active
            if not s then return "Neo sau 5 giây đầu mỗi map. Vượt bán kính sẽ quay về tâm." end
            if s.phase == "warming-up" then return "Đặt neo sau " .. S.RelocateReport().remaining .. " giây" end
            if s.phase == "paused" then return "Tạm nghỉ · " .. s.reason end
            if s.phase == "waiting" then return "Giữ điểm neo · Chờ nhân vật di chuyển được" end
            if s.phase == "blocked" then return "Chưa tìm được đường · Sẽ thử lại" end
            if s.reason == "planning" then return "Đang tìm đường về điểm neo" end
            if s.phase == "returning" then return string.format("Đang quay về · Còn %.1f studs", s.distance) end
            return "Đã neo · " .. s.returns .. " lần quay về"
        end
    end


    -- ScreenOrientation is a preference. The cloud device can accept the
    -- property write while keeping its actual Roblox viewport in portrait.
    local Landscape = {}
    do
        local active, restore
        local supported, target = pcall(function() return Enum.ScreenOrientation.LandscapeRight end)
        local function read(key)
            local ok, value = pcall(function() return playerGui[key] end)
            if ok then return value end
        end
        local function name(value)
            return value and tostring(value):match("([%w_]+)$") or "Unknown"
        end
        local function write(mode)
            local ok = pcall(function() playerGui.ScreenOrientation = mode end)
            return ok and read("ScreenOrientation") == mode
        end
        local function dimensions()
            local camera = workspace.CurrentCamera
            local size = camera and camera.ViewportSize
            return size and math.floor(size.X) or 0, size and math.floor(size.Y) or 0
        end
        function Landscape.available()
            if supported and target and read("ScreenOrientation") ~= nil then return true end
            return false, "Thiết bị chưa hỗ trợ đổi hướng màn hình Roblox."
        end
        local function maintain(s)
            while true do
                task.wait(0.5)
                if not S.Running or active ~= s then return end
                local w, h = dimensions()
                local now = os.clock()
                if w > h then
                    s.portraitAt, s.retries = nil, 0
                elseif w > 0 and h > w then
                    s.portraitAt = s.portraitAt or now
                end
                -- Correct a game override even if the display is still wide.
                -- A host that stays vertical gets only two extra requests
                -- per transition, without toggling through portrait.
                local changed = read("ScreenOrientation") ~= target
                local retry = s.portraitAt and s.retries < 2 and now - s.portraitAt >= (s.retries + 1) * 2
                if now >= s.nextWrite and (changed or retry) then
                    if retry then s.retries = s.retries + 1 end
                    s.failed = not write(target)
                    s.nextWrite = now + (s.failed and 5 or 1)
                end
            end
        end
        function Landscape.set(value)
            if value then
                if active then return true end
                local prior = read("ScreenOrientation")
                if prior == nil or not write(target) then
                    return false, "Roblox chưa nhận yêu cầu xoay ngang."
                end
                restore = restore or prior
                active = {retries=0, nextWrite=os.clock() + 0.5}
                S.ForceLandscape = true
                task.spawn(maintain, active)
            else
                if not active and not restore then return true end
                -- Invalidate the worker before restoring the exact old mode.
                active, S.ForceLandscape = nil, false
                if restore and read("ScreenOrientation") ~= restore and not write(restore) then
                    logEvent("landscape.restore_failed", {mode=name(restore)})
                    return false, "Đã dừng khóa ngang. Roblox chưa khôi phục hướng cũ."
                end
                restore = nil
            end
            S.Record("toggle.landscape", {enabled=value})
            return true
        end
        function S.LandscapeReport()
            local w, h = dimensions()
            local requested = read("ScreenOrientation")
            local phase = "off"
            if active then
                if active.failed or requested ~= target then phase = "retrying"
                elseif w > h and h > 0 then phase = "landscape"
                elseif h > w and w > 0 then phase = "portrait"
                else phase = "waiting" end
            elseif restore then phase = "restore-failed" end
            return {enabled=S.ForceLandscape, phase=phase, requested=name(requested),
                current=name(read("CurrentScreenOrientation")), width=w, height=h}
        end
        function S.LandscapeSummary()
            if not active then
                if restore then return "Đã tắt khóa ngang. Chưa khôi phục được hướng cũ." end
                return "Giữ màn hình ngang. Tắt để trở về chế độ ban đầu."
            end
            local d = S.LandscapeReport()
            if d.phase == "retrying" then return "Đang yêu cầu Roblox đặt lại màn hình ngang." end
            if d.phase == "waiting" then return "Đang chờ kích thước màn hình." end
            local size = d.width .. " × " .. d.height
            if d.phase == "landscape" then return "Đang hiển thị ngang · " .. size end
            return "Đã yêu cầu xoay ngang. Khung hình vẫn dọc · " .. size
        end
    end

    -- Only observe a pointer over a game button. No textbox contents, button
    -- captions, key codes, coordinates, chat or arbitrary account data.
    local function observe(input)
        if not S.RecordEvents or not S.Running or S.HandlesInput then return end
        local kind = input.UserInputType
        if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end
        if UIS:GetFocusedTextBox() then return end
        for _, object in ipairs(playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)) do
            local button, path, node = nil, {}, object
            while node and node ~= playerGui do
                if node:IsA("TextBox") or node.Name == opts.guiName or node.Name == "TouchGui"
                    or node.Name == "__ROBLOX_UNIVERSAL_HUB_GUI" then return end
                local name = tostring(node.Name)
                if safeText(name, 64) ~= name or not name:match("^[%w_%- ]+$") then return end
                for _, word in ipairs({"chat","account","login","token","credential","password","secret","email","input"}) do
                    if name:lower():find(word, 1, true) then return end
                end
                if not button and node:IsA("GuiButton") then button = node end
                if button then table.insert(path, 1, name) end
                node = node.Parent
            end
            if button then
                S.Record("interaction.begin", {inputType=tostring(kind), buttonClass=button.ClassName,
                    path="PlayerGui/" .. table.concat(path,"/")})
                return
            end
            if object:IsA("GuiObject") and object.Active then return end
        end
    end
    connect(UIS.InputBegan, function(input) pcall(observe, input) end)

    local function afkAge()
        return S.AfkLastAt and math.max(0, math.floor(os.clock() - S.AfkLastAt))
    end
    local function afkRemaining()
        return S.AntiAFK and S.AfkNextAt and math.max(0, math.ceil(S.AfkNextAt - os.clock())) or nil
    end
    local function afkSummary()
        local age = afkAge()
        return "Đã gửi " .. S.AfkPulses .. " lần" .. (age and " · gần nhất " .. age .. "s trước" or "")
    end
    local function afkDetail()
        local remaining = afkRemaining()
        local nextText = S.AfkBusy and "Đang gửi…" or remaining and ("Lần tới sau " .. remaining .. "s") or "OFF"
        if S.AfkIdleWarning then nextText = "Roblox vẫn báo AFK. Xem log." end
        return afkSummary() .. ". " .. nextText
    end
    local function releaseInput()
        if S.Held and virtualUser then
            local ok, err = pcall(function()
                local result = virtualUser:Button2Up(Vector2.new(0, 0), S.Camera or CFrame.new())
                assert(result ~= false, "VirtualUser Button2Up rejected")
            end)
            if ok then S.Held, S.AfkReleasedAt = false, os.clock() end
            if not ok then
                S.LastError = safeText(err)
                S.AntiAFK, S.AfkNextAt = false, nil
                S.Capabilities.virtualUser = false
                S.AfkUnavailableReason = "Virtual input release was blocked: " .. S.LastError
            end
            logEvent("afk.release", {released = ok, error = not ok and safeText(err) or "none"})
        end
    end

    local function setAfkEnabled(value)
        if value ~= S.AntiAFK then
            S.AfkEpoch = S.AfkEpoch + 1
            S.AntiAFK, S.AfkDeferred = value, nil
            S.AfkNextAt = value and os.clock() + CONFIG.AfkInterval or nil
            S.AfkIdleWarning = false
        end
        if not value then releaseInput() end
    end

    -- Arm the normal 75-second timer once per new instance. Loading does
    -- not send input, record events or switch any other automation on.
    setAfkEnabled(S.Capabilities.virtualUser)

    -- The timer and Idled use the same lock, deadline and cancellation generation.
    -- Only a completed local down/up pair counts. A delayed device sends a single
    -- pulse on resume, never a burst of attempts for missed deadlines.
    local function pulseAfk(source)
        if not S.Running or not S.AntiAFK or S.AfkBusy then return end
        local started, epoch = os.clock(), S.AfkEpoch
        if S.AfkLastStarted and started - S.AfkLastStarted < CONFIG.AfkMinimumGap then return end
        -- Let a short game action finish. Fold timer and idle requests into
        -- one deadline, with the same cancellation and minimum-gap checks.
        if S.InputPauseUntil and started < S.InputPauseUntil then
            S.AfkNextAt, S.AfkDeferred = S.InputPauseUntil, source
            return
        end
        source, S.AfkDeferred = S.AfkDeferred or source, nil
        S.AfkBusy = true
        S.AfkLastStarted, S.AfkNextAt = started, started + CONFIG.AfkInterval
        logEvent("afk.pulse", {phase = "begin", source = source, intervalSeconds = CONFIG.AfkInterval})
        local ok, err = pcall(function()
            assert(virtualUser, "VirtualUser unavailable")
            S.Camera = workspace.CurrentCamera and workspace.CurrentCamera.CFrame or CFrame.new()
            local captured = virtualUser:CaptureController()
            assert(captured ~= false, "VirtualUser CaptureController rejected")
            if not S.Running or not S.AntiAFK or S.AfkEpoch ~= epoch then return end
            S.Held = true
            local pressed = virtualUser:Button2Down(Vector2.new(0, 0), S.Camera)
            assert(pressed ~= false, "VirtualUser Button2Down rejected")
            task.wait(0.1)
        end)
        releaseInput()
        S.AfkBusy = false
        if S.AfkEpoch ~= epoch or not S.Running then
            logEvent("afk.cancelled", {source = source, released = not S.Held})
            return
        end
        if not ok or S.Held then
            S.AntiAFK, S.AfkNextAt = false, nil
            S.Capabilities.virtualUser = false
            S.LastError = not ok and safeText(err) or S.LastError or "Virtual input could not be released."
            S.AfkUnavailableReason = "Đã tắt Anti-AFK do lỗi VirtualUser. " .. S.LastError
            logEvent("afk.pulse", {phase = "end", source = source, inputReturned = ok, released = not S.Held, error = S.LastError})
            logEvent("capability.unavailable", {capability = "virtualUser", reason = S.LastError})
            S.Telegram.Notify("Anti-AFK đã dừng do lỗi VirtualUser.")
            if S.OnAfk then S.OnAfk() end
            return
        end
        S.AfkPulses = S.AfkPulses + 1
        S.AfkLastAt, S.AfkLastSource, S.AfkLastUTC = started, source, os.date("!%Y-%m-%dT%H:%M:%SZ")
        logEvent("afk.pulse", {phase = "end", source = source, inputReturned = true, released = true,
            pulses = S.AfkPulses, error = "none", resetConfirmed = false})
        S.Record("afk.pulse", {source = source, pulses = S.AfkPulses})
        if S.OnAfk then S.OnAfk() end
    end

    connect(player.Idled, function(seconds)
        if not S.Running or not S.AntiAFK then return end
        S.AfkIdleSignals = S.AfkIdleSignals + 1
        S.AfkIdleSeconds = type(seconds) == "number" and math.floor(seconds) or nil
        -- A reported idle period spanning our last input is useful evidence if
        -- the client silently ignores VirtualUser. It is not proof of a disconnect.
        S.AfkIdleWarning = S.AfkIdleSeconds ~= nil and S.AfkLastAt ~= nil
            and S.AfkIdleSeconds > os.clock() - S.AfkLastAt + CONFIG.AfkMinimumGap
        logEvent("afk.idle", {idleSeconds = S.AfkIdleSeconds, idleAfterInput = S.AfkIdleWarning,
            busy = S.AfkBusy, secondsSincePulse = afkAge()})
        pulseAfk("idle")
    end)

    -- One worker per shared instance, independent of egg/rebirth waits. Repeated toggles
    -- only move the deadline. Stop works without an executor-specific task.cancel.
    task.spawn(function()
        while S.Running do
            if S.AntiAFK and S.AfkNextAt then
                if os.clock() >= S.AfkNextAt then pulseAfk("timer") end
                if S.Running and S.AntiAFK and S.OnAfk then S.OnAfk() end
            end
            task.wait(S.AfkNextAt and math.max(0.05, math.min(1, S.AfkNextAt - os.clock())) or 1)
        end
    end)


    S.AfkDetail, S.AfkSummary = afkDetail, afkSummary
    function S.AfkLog()
        return "Anti-AFK interval=" .. CONFIG.AfkInterval .. "s | pulses=" .. S.AfkPulses
            .. " | last=" .. (S.AfkLastUTC or "none") .. " | source=" .. (S.AfkLastSource or "none")
            .. " | secondsAgo=" .. tostring(afkAge() or "-") .. " | nextSeconds=" .. tostring(afkRemaining() or "-")
            .. "\nIdle signals=" .. S.AfkIdleSignals .. " | lastIdleSeconds=" .. tostring(S.AfkIdleSeconds or "-")
            .. " | idleAfterInput=" .. tostring(S.AfkIdleWarning == true) .. " | Roblox reset unconfirmed"
    end
    function S.ExportEventReport()
        if not httpService or type(httpService.JSONEncode) ~= "function" then return nil, "Thiếu JSONEncode." end
        local state, profile
        if S.ReportData then state, profile = S.ReportData() end
        state = state or {}
        state.recording, state.antiAfk = S.RecordEvents, S.AntiAFK
        state.antiAfkIntervalSeconds, state.antiAfkPulses = CONFIG.AfkInterval, S.AfkPulses
        state.antiAfkLastUTC, state.antiAfkLastSource = S.AfkLastUTC, S.AfkLastSource
        state.antiAfkLastSecondsAgo, state.antiAfkNextSeconds = afkAge(), afkRemaining()
        state.antiAfkIdleSignals, state.antiAfkLastIdleSeconds = S.AfkIdleSignals, S.AfkIdleSeconds
        state.antiAfkIdleAfterInput, state.antiAfkError = S.AfkIdleWarning == true, S.AfkUnavailableReason
        state.autoRelocate, state.relocate = S.AutoRelocate, S.RelocateReport()
        state.forceLandscape, state.landscape = S.ForceLandscape, S.LandscapeReport()
        state.telegram = S.Telegram.Status()
        local data = {schemaVersion=1, placeId=game.PlaceId, hubVersion=opts.hubVersion,
            moduleVersion=opts.moduleVersion or S.ModuleVersion, module=opts.slug, state=serializable(state),
            profile=serializable(profile), recentEvents=serializable(S.InteractionEvents)}
        local ok, result = pcall(httpService.JSONEncode, httpService, data)
        if not ok then return nil, "Không thể tạo báo cáo JSON." end
        return result
    end

    local function copyReport()
        local output, reason = S.ExportEventReport()
        if not output then return false, reason end
        env.__ROBLOX_HUB_LAST_EVENT_REPORT = output
        if S.OnExport then S.OnExport(output) end
        local tried = {}
        for _, candidate in ipairs({setclipboard or false, toclipboard or false}) do
            if type(candidate) == "function" and not tried[candidate] then
                tried[candidate] = true
                local ok, result = pcall(candidate, output)
                if ok and result ~= false then return true, "Đã sao chép báo cáo sự kiện." end
            end
        end
        pcall(print, output)
        return false, "Clipboard không khả dụng. Báo cáo đã in ra console."
    end
    local definitions = {
        {"anti-afk", "Anti-AFK", "toggle", "Gửi thao tác mỗi 75 giây và khi Roblox báo AFK."},
        {"telegram-settings", "Cấu hình Telegram", "action", "Lưu Bot Token, Chat ID và gửi thử trong phiên này."},
        {"telegram-events", "Gửi sự kiện Telegram", "toggle", "Thông báo trạng thái tự động và lỗi. Không gửi log thô."},
        {"record-events", "Record events", "toggle", "Ghi thao tác nút và sự kiện cục bộ. Không ghi nội dung nhập.", "Phát triển"},
        {"copy-event-report", "Copy event report", "action", "Sao chép báo cáo JSON của phiên hiện tại.", "Phát triển"},
        {"telegram-report", "Gửi báo cáo Telegram", "action", "Gửi một file JSON của phiên tới chat đã lưu.", "Phát triển"},
        {"clear-event-log", "Clear event log", "action", "Xóa lịch sử ghi nhận. Giữ cấu hình và nút đã học.", "Phát triển"},
        {"auto-relocate", "Auto Relocate", "toggle", ""},
        {"force-landscape", "Force Landscape", "toggle", ""},
    }
    local ids = {}
    for _, row in ipairs(definitions) do
        if opts.settings or not row[1]:match("^telegram") then ids[row[1]] = row[3] end
    end
    ids["relocate-radius"] = "action"
    function S.Owns(id) return ids[id] ~= nil end
    local function availability(id)
        if not S.Running then return false, "Công cụ đã dừng." end
        if id == "force-landscape" then
            return Landscape.available()
        elseif id == "anti-afk" and not S.Capabilities.virtualUser then
            return false, S.AfkUnavailableReason or "Executor không hỗ trợ VirtualUser."
        elseif (id == "copy-event-report" or id == "telegram-report") and (not httpService or type(httpService.JSONEncode) ~= "function") then
            return false, "Executor không hỗ trợ JSONEncode."
        elseif id == "telegram-events" or id == "telegram-report" then
            local t = S.Telegram.Status()
            if not t.available then return false, "Executor cần hỗ trợ request và JSON." end
            if not t.configured then return false, "Mở Cấu hình Telegram để lưu thông tin trước." end
            if id == "telegram-report" and t.reportPending then return false, t.reportStatus end
        end
        return true
    end
    function S.GetFeatures()
        local list, t = {}, S.Telegram.Status()
        for _, row in ipairs(definitions) do
            local id = row[1]
            if ids[id] then
                local available, reason = availability(id)
                local active = id == "force-landscape" and S.ForceLandscape or id == "auto-relocate" and S.AutoRelocate
                    or id == "anti-afk" and S.AntiAFK or id == "record-events" and S.RecordEvents
                    or id == "telegram-events" and t.enabled or false
                local detail = row[4]
                if id == "auto-relocate" then detail = S.RelocateSummary() end
                if id == "force-landscape" then detail = S.LandscapeSummary() end
                if id == "anti-afk" and active then detail = afkDetail() end
                if id == "telegram-settings" and (t.demo or t.configured) then detail = t.status end
                if id == "telegram-report" then
                    detail = t.reportStatus or ((t.demo and "Mô phỏng gửi" or "Gửi") .. " file JSON tới chat đã lưu · "
                        .. #S.InteractionEvents .. " sự kiện và trạng thái phiên.")
                end
                if id == "telegram-events" and active then
                    detail = (t.demo and "Mô phỏng · " or "") .. "Đã gửi " .. t.sent .. " · đang chờ " .. t.pending
                end
                local feature = {id=id, label=row[2], kind=row[3], group=row[5] or "Dùng chung", scope="shared",
                    description=detail, available=available, reason=reason or "", enabled=active, passive=id=="record-events"}
                if id == "auto-relocate" then
                    local radius = S.RelocateReport().radius
                    feature.configureWhileOff = true
                    feature.inlineActions = {{id="relocate-radius", kind="action", scope="shared", available=available,
                        label="Bán kính · " .. radius .. " studs", shortLabel="R " .. radius}}
                end
                table.insert(list, feature)
            end
        end
        return list
    end
    function S.SetFeature(id, value)
        if not S.Running or ids[id] ~= "toggle" or type(value) ~= "boolean" then return false end
        if value then
            local available, reason = availability(id)
            if not available then return false, reason end
        end
        if id == "force-landscape" then
            return Landscape.set(value)
        elseif id == "auto-relocate" then
            return Relocate.set(value)
        elseif id == "anti-afk" then
            setAfkEnabled(value)
            if S.Held and not value then return false, "Không thể nhả thao tác VirtualUser." end
            S.Record("toggle.afk", {enabled=value})
            S.Telegram.Notify("Anti-AFK " .. (value and "ON" or "OFF"))
            if S.OnAfk then S.OnAfk() end
        elseif id == "record-events" then
            S.RecordEvents = value
            if S.OnRecording then S.OnRecording(value) end
            if value then S.Record("recorder.enabled", {reason="explicit-toggle"}) end
        elseif id == "telegram-events" then
            return S.Telegram.Enable(value)
        end
        return true
    end
    function S.RunAction(id)
        if not S.Running or ids[id] ~= "action" then return false end
        if id == "relocate-radius" then return Relocate.cycle() end
        if id == "copy-event-report" then return copyReport() end
        if id == "telegram-report" then
            local ready, reason = availability(id)
            if not ready then return false, reason end
            -- Freeze the same filtered data as Copy at click time. Do not
            -- invoke clipboard, console or the module's local export hook.
            local ok, json = pcall(S.ExportEventReport)
            if not ok or type(json) ~= "string" or json == "" then return false, "Không thể tạo báo cáo JSON." end
            return S.Telegram.Report(json, #S.InteractionEvents)
        end
        if id == "telegram-settings" then return opts.settings() end
        if id == "clear-event-log" then
            if S.OnClear then S.OnClear() end
            if opts.clear then opts.clear() end
            S.InteractionEvents = {}
            env.__ROBLOX_HUB_LAST_EVENT_REPORT = nil
            S.Record("recorder.cleared", {reason="explicit-clear"})
            return true, "Đã xóa lịch sử sự kiện."
        end
    end
    function S.StopAll(shuttingDown)
        S.InputPauseUntil = nil
        S.CancelWalk()
        Relocate.set(false)
        local restored, restoreError = Landscape.set(false)
        S.Telegram.Disable()
        setAfkEnabled(false)
        S.RecordEvents = false
        if S.OnRecording then pcall(S.OnRecording, false) end
        if S.OnAfk then pcall(S.OnAfk) end
        if S.Held then return false, "Không thể nhả thao tác VirtualUser." end
        -- Keep the original mode for another Stop All attempt. If Roblox
        -- withdrew write access, the error must not trap an old hub on exit.
        if not restored and not shuttingDown then return false, restoreError end
        return true
    end
    function S.Stop(keepConfig)
        local ok, reason = S.StopAll(true)
        if not keepConfig then S.Telegram.Clear() end
        if not ok then return false, reason end
        S.Running = false
        for _, conn in ipairs(S.Connections) do conn:Disconnect() end
        S.Connections = {}
        S.RelocatePause, S.RelocateContext = nil, nil
        S.RelocateMoving, S.RelocateReleased, S.RelocateCancel = nil, nil, nil
        S.OnLog, S.OnAfk, S.OnRecording, S.OnClear, S.ReportData, S.OnExport = nil,nil,nil,nil,nil,nil
        return true
    end
    return S
end

-- Standalone builds use a private instance. A hub wrapper shadows this local.
local HUB_TOOLS

HUB_MODULES["one-plus-samurai-adventure"] = function(HUB_TOOLS)
-- +1 Samurai Adventure | Rebirth, Anti-AFK, Open 3, Auto Farm, Auto World Boss, Auto Rush, Auto Retry and Auto Skill | v1.18.3
-- Game: https://www.roblox.com/games/120076752101491
-- Build the standalone module with tools/release.py to include the shared factory.
-- The hub passes its own instance. Telegram delivery requires explicit opt-in.
--
-- HOW TO USE
-- Run through Roblox Hub for all shared controls. Only Anti-AFK
-- starts ON when VirtualUser is available. Recording requires opt-in.
-- The embedded hub offers guided setup and compacts its board while the user
-- touches the real game icon. Natural learning and explicit manual selection
-- both finish with a separate Enable action; saving an icon never enables auto.
-- Known Rebirth controls can be recognized from the existing popup structure.
-- Only the Rebirth icon's own 100% badge authorizes opening and confirming.
-- Level readings are optional diagnostics. Retry the original free control
-- after 1 s, then 2 s, then every 3 s while the same full popup is valid.
-- Auto mode tries another available event or a hit-tested click on the
-- same free button. Never send a second action in the same attempt.
-- Remember Auto Fight for this cycle only; restore it after a progress reset.
-- For an unknown icon, enable recording in the setup guide, then click the
-- game's Rebirth menu once while its popup is closed. A unique visible popup
-- with a free action teaches that opener automatically.
-- Advanced Choose/Save remains available when passive learning cannot confirm
-- the transition. It selects a binding without claiming that its callback works.
-- Enable Auto Rebirth as wanted. Auto Open 3 requires a visible enabled
-- exact Open 3 button inside an egg popup and attempts at least 1.5 seconds apart.
-- Enable Auto World Boss in the overworld to save a session-only return point.
-- Follow the live boss and face it while in melee range. Leave is observed, never pressed.
-- Auto Skill uses the visible Technique control when its cooldown expires.
-- Auto Retry presses the observed Raid results button once without waiting for the countdown.
-- Auto Relocate remembers Auto Fight before walking back to its anchor.
-- Auto Farm watches for 60s without progress during Auto Fight.
-- Request one character reset, then verify the chosen Auto Fight state.
-- The native panel keeps the existing AFK/Rebirth/manual-picker controls; the
-- shared hub exposes recording, Open 3 and JSON event-report controls as well.
-- Collapse keeps recording/automation states. Stop All disables every feature,
-- including Anti-AFK. Reload restores the startup defaults and preserves
-- the saved opener path/profile. Stop removes owned UI and disconnects listeners.
-- Copy log includes bounded local evidence. Copy event report exports JSON;
-- A manual Hub action can send the filtered session report as a JSON file.
-- English UI and executor getconnections support are required for automation.
-- Anti-AFK sends a short VirtualUser input every 75s and on Player.Idled.
-- Auto Rush separately watches short-lived SamuraiStationRush x2/x3 bubbles.
-- A completed input pair does not prove Roblox reset its inactivity timer.
-- Anti-AFK requires permitted VirtualUser input. Callbacks and UI changes never
-- establish server rebirth, hatch or reward success. A stopped cloud-phone app
-- cannot be kept running by this script. Live Roblox/Delta validation is pending.

local CONFIG = {
    RebirthRescan = 3, RebirthMinGap = 2, RebirthRetryDelays = {1, 2, 3},
    RetryValidation = 0.25, FastResetWindow = 5,
    AutoRebirth = false, InputSettle = 0.10, InputHold = 0.15, StillSpeed = 0.5,
    OpenWait = 3, -- bounded popup observation window
    RebirthWait = 24, FightWait = 12, FightSettle = 1.5,
    OpenCooldown = 15, ErrorBackoff = 6, MaxBackoff = 30,
    EggInterval = 1.5, EggBackoff = 6,
    MaxVisibleButtons = 4096,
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
local rememberedProfile = type(previous) == "table" and previous.LearnedProfile or nil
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
    Running = true, AutoRebirth = CONFIG.AutoRebirth,
    Connections = {}, Mode = "Auto", Attempts = 0, LastInput = nil,
    RebirthPace = {resets = 0}, NextRebirthAt = 0,
    Target = nil, Bar = nil,
    OpenMode = "Auto", OpenPath = rememberedPath, OpenButton = nil,
    OpenInput = nil, OpenNext = "Activated", OpenFailures = 0,
    Learning = false, LearnConnections = {}, LearnEpoch = 0,
    Pick = nil, PickGesture = nil,
    Epoch = 0, Version = "1.18.3", Embedded = false,
    ObserverEpoch = 0, ObserverState = "disabled", ObserverReason = "Passive recording is OFF.",
    Observation = nil,
    LearnedProfile = rememberedProfile, ObserverCallbacks = setmetatable({}, {__mode = "k"}),
    Guidance = nil, GuidanceSequence = 0,
    DispatchDepth = 0, DispatchUntil = 0,
    Rush = {}, RushUntil = 0,
    AutoOpenThree = false, AutoOpen3 = false, EggEpoch = 0, EggNextAt = 0, EggAttempts = 0, EggCycles = 0,
    EggStatus = "OFF",
    AutoRush = false, RushEpoch = 0, AutoSkill = false, SkillEpoch = 0,
    AutoWorldBoss = false, BossBusy = false,
    WorldBoss = {phase="off", joins=0, casts=0, returns=0, closeAttempts=0},
    Skill = {status="off", attempts=0},
    AutoRetry = false, RetryEpoch = 0, Retry = {status="off", attempts=0},
    AutoRespawn = false, RespawnBusy = false, RespawnFight = "on", RespawnAttempts = 0,
    RespawnState = "off", RespawnReason = "disabled", RespawnRecoveries = 0,
}
env[KEY] = S
local Respawn, Recovery, Actions = {}, {}, {}
local tools = HUB_TOOLS or createHubTools(player, playerGui, env, {moduleVersion=S.Version})
function tools.RelocatePause()
    if S.BossBusy then return "Auto World Boss" end
    if Actions.onResults then return "Kết quả" end
    if S.RespawnBusy then return "Auto Farm" end
    if tools.InputPauseUntil and os.clock() < tools.InputPauseUntil then return "Rebirth" end
end
tools.HandlesInput = true -- Samurai correlates the gesture with its Rebirth popup.
local safeText, serializable = tools.SafeText, tools.Serializable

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
tools.OnLog = logEvent
S.ExportLogs = function()
    local ok, result = pcall(function()
        local lines = {
            "SAMURAI diagnostics v" .. S.Version,
            "Session UTC: " .. S.LogStartedAt,
            "PlaceId: " .. game.PlaceId .. " | elapsed=" .. string.format("%.1fs", os.clock() - S.LogStarted),
            "Running=" .. tostring(S.Running) .. " | AFK=" .. tostring(tools.AntiAFK)
                .. " | Rebirth=" .. tostring(S.AutoRebirth) .. " | collapsed=" .. tostring(S.Collapsed or false)
                .. " | selecting=" .. tostring(S.Learning),
            tools.AfkLog(),
            "Auto Rush=" .. tostring(S.AutoRush) .. " | " .. (Actions.rushSummary and Actions.rushSummary() or ""),
            "Auto Farm=" .. S.RespawnState .. " | reason=" .. S.RespawnReason .. " | recoveries=" .. S.RespawnRecoveries
                .. " | map=" .. safeText(S.RespawnMap or "-") .. " | Auto Fight=" .. (S.RespawnAuto or "-"),
            "Auto World Boss=" .. S.WorldBoss.phase .. " | joins=" .. S.WorldBoss.joins
                .. " | casts=" .. S.WorldBoss.casts .. " | returns=" .. S.WorldBoss.returns,
            "Auto Retry=" .. S.Retry.status .. " | attempts=" .. S.Retry.attempts,
            "Auto Skill=" .. S.Skill.status .. " | attempts=" .. S.Skill.attempts,
            "Observer=" .. S.ObserverState .. " | recording=" .. tostring(tools.RecordEvents) .. " | pending=" .. tostring(S.Observation ~= nil),
            "Observer reason: " .. safeText(S.ObserverReason),
            "Onboarding: " .. (S.Guidance and safeText(S.Guidance.Step or "starting") or "inactive"),
            "Profile origin: " .. (S.LearnedProfile and safeText(S.LearnedProfile.origin) or "none"),
            "Egg Open 3=" .. tostring(S.AutoOpenThree) .. " | attempts=" .. S.EggAttempts .. " | observed UI cycles=" .. S.EggCycles,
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
        table.insert(lines, "Interaction evidence (local UI observations; no server success claim):")
        for _, entry in ipairs(tools.InteractionEvents) do
            table.insert(lines, string.format("#%d +%.2fs [%s] %s", entry.seq, entry.time, entry.kind, renderDetails(entry.details)))
        end
        return table.concat(lines, "\n")
    end)
    return ok and result or ("SAMURAI v" .. S.Version .. " | log export failed: " .. safeText(result))
end
local gui, status, afkStatus, afkButton, rebirthButton, eventButton, openEventButton, learnButton, saveButton
S.Capabilities.virtualUser = tools.Capabilities.virtualUser
logEvent("session.start", {version = S.Version, placeId = game.PlaceId})

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(S.Connections, connection)
    return connection
end

-- At most one temporary listener per Rebirth. It must not accumulate in
-- S.Connections or survive Stop, even if the game callback is still yielding.
local function disconnectReset()
    local connection = S.ResetListener
    S.ResetListener = nil
    if connection then connection:Disconnect() end
end

-- Separate user intent from a UI operation whose outcome is still unknown.
-- Only explicit cancellation may discard a pending confirmation.
function Recovery.cancel()
    disconnectReset()
    if Recovery.clearTouch then Recovery.clearTouch() end
    Recovery.verifiedReach = nil
    Recovery.deferred, tools.InputPauseUntil = nil, nil
    if Recovery.down then Recovery.releaseInput() end
    Recovery.pending, Recovery.status, Recovery.retryAt = nil, nil, nil
    Recovery.backoff, Recovery.opening, S.OpenSnapshot = nil, nil, nil
end

S.Stop = function(reason)
    if not S.Running then return true end
    Recovery.cancel()
    if S.CancelGuidance then S.CancelGuidance("module-stop") end
    if S.CancelObservation then S.CancelObservation("module-stop") end
    S.AutoOpenThree, S.AutoOpen3 = false, false
    if Actions.setRush then Actions.setRush(false) end
    if Actions.setSkill then Actions.setSkill(false) end
    if Actions.setBoss then Actions.setBoss(false) end
    if Actions.setRetry then Actions.setRetry(false) end
    if tools.RelocateCancel then tools.RelocateCancel() end
    if Respawn.set then Respawn.set(false) end
    S.ObserverState = "stopped"
    S.EggEpoch = S.EggEpoch + 1
    logEvent("session.stop", {reason = type(reason) == "string" and reason or "stop"})
    S.Running = false
    S.Epoch = S.Epoch + 1
    S.LearnEpoch = S.LearnEpoch + 1
    S.Learning = false
    S.Pick, S.PickGesture = nil, nil
    S.AutoRebirth = false
    if not HUB_TOOLS then tools.Stop() end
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
    Size = UDim2.fromOffset(272, 364), Position = UDim2.new(0, 12, 0, 40),
    BackgroundColor3 = Color3.fromRGB(24, 27, 36), BorderSizePixel = 0,
    Active = true, ZIndex = 2,
})
S.Collapsed = false
make("UICorner", panel, {CornerRadius = UDim.new(0, 10)})
local title = make("TextLabel", panel, {
    Size = UDim2.new(1, -44, 0, 32), Position = UDim2.fromOffset(8, 0),
    Text = "SAMURAI v1.18.3 | Auto Rebirth", Active = true,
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
local rushButton = button("", 8, 196, 124)
local skillButton = button("", 140, 196, 124)
local bossButton = button("", 8, 236, 256)
bossButton.Name = "AutoWorldBoss"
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
status = label(274, 46)
afkStatus = label(320, 36)
local bodyControls = {
    afkButton, rebirthButton, openEventButton, eventButton,
    learnButton, saveButton, copyLogButton, stopButton, rushButton, skillButton, bossButton, status, afkStatus,
}
local function clampPanelPosition(x, y)
    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    local maxX = viewport and math.max(0, viewport.X - panel.Size.X.Offset) or 2000
    local maxY = viewport and math.max(0, viewport.Y - panel.Size.Y.Offset - 38) or 2000
    panel.Position = UDim2.fromOffset(
        math.max(0, math.min(maxX, x)), math.max(0, math.min(maxY, y)))
end
local function refresh()
    afkButton.Text = "Anti-AFK: " .. (tools.AntiAFK and "ON" or "OFF")
    rushButton.Text = "Auto Rush: " .. (S.AutoRush and "ON" or "OFF")
    bossButton.Text = "Auto World Boss · " .. (S.AutoWorldBoss and Actions.bossSummary() or "OFF")
    skillButton.Text = "Auto Skill: " .. (S.AutoSkill and "ON" or "OFF")
    rebirthButton.Text = "Rebirth: " .. (S.AutoRebirth and "ON" or "OFF")
    eventButton.Text = "Bam: " .. S.Mode
    openEventButton.Text = "Mo: " .. S.OpenMode
    learnButton.Text = S.Learning and "Huy chon" or "Chon nut mo"
    pickerLayer.Visible = S.Learning and (S.Embedded or not S.Collapsed)
    title.Text = S.Collapsed and "SAMURAI v1.18.3" or "SAMURAI v1.18.3 | Auto Rebirth"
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
    panel.Size = collapsed and UDim2.fromOffset(196, 34) or UDim2.fromOffset(272, 364)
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
report(S.AutoRebirth and "Dang tim popup/nut mo Rebirth. Bam icon binh thuong neu can hoc."
    or "Rebirth: OFF. Recorder: OFF.")
afkStatus.Text = tools.AntiAFK and tools.AfkDetail() or "AFK: OFF"

connect(stopButton.Activated, S.Stop)
connect(collapseButton.Activated, function() S.SetCollapsed(not S.Collapsed) end)
connect(copyLogButton.Activated, function()
    if type(S.CopyLogs) == "function" then S.CopyLogs() end
end)
connect(gui.Destroying, S.Stop)
connect(afkButton.Activated, function()
    local ok, reason = S.SetFeature("anti-afk", not tools.AntiAFK)
    if not ok then report(reason) end
end)
connect(rushButton.Activated, function()
    local ok, reason = S.SetFeature("auto-rush", not S.AutoRush)
    if not ok then report(reason) end
end)
connect(skillButton.Activated, function()
    local ok, reason = S.SetFeature("auto-skill", not S.AutoSkill)
    if not ok then report(reason) end
end)
connect(bossButton.Activated, function()
    local ok, reason = S.SetFeature("auto-world-boss", not S.AutoWorldBoss)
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
local function ownedNode(node)
    return node == gui or node.Name == "__ROBLOX_UNIVERSAL_HUB_GUI"
        or tostring(node.Name):sub(1, 7) == "AutoHub"
end
local function ownedUI(node)
    while node and node ~= playerGui do
        if ownedNode(node) then return true end
        node = node.Parent
    end
    return false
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
    if ownedUI(buttonObject) then return false end
    local matched, ownedText = false, clean(buttonObject.Name)
    local nodes = buttonObject:GetDescendants()
    table.insert(nodes, buttonObject)
    for _, node in ipairs(nodes) do
        if isText(node) and nearestButton(node) == buttonObject then
            local text = clean(node.Text)
            if text == "rebirth" then matched = true end
            ownedText = ownedText .. " " .. text
        end
    end
    -- The confirmation is subject to the same owned paid/auto metadata guard
    -- as the opener. A separate paid sibling does not taint a free control.
    for _, word in ipairs({"skip", "robux", "r$", "auto", "purchase", "buy", "premium", "gamepass", "shop", "store"}) do
        if ownedText:find(word, 1, true) then return false end
    end
    return matched
end

-- Use names and classes together. A duplicate at any level invalidates the
-- lookup, even when one of the matching buttons would otherwise be usable.
local function resolvePath(path, root)
    if type(path) ~= "table" then return nil end
    local node = root or playerGui
    for _, part in ipairs(path) do
        local match
        for _, child in ipairs(node:GetChildren()) do
            if child.Name == part.Name and child.ClassName == part.ClassName then
                if match then return nil end
                match = child
            end
        end
        if not match then return nil end
        node = match
    end
    return node ~= playerGui and node or nil
end
-- Reject name collisions even across different classes.
local function oneChild(parent, name)
    local found
    for _, child in ipairs(parent:GetChildren()) do
        if child.Name == name then
            if found then return nil, "ambiguous" end
            found = child
        end
    end
    return found
end

local function hudReach()
    local hud = oneChild(playerGui, "SamuraiHud")
    local left = hud and hud:IsA("ScreenGui") and oneChild(hud, "Left")
    local icon = left and left:IsA("Frame") and oneChild(left, "Rebirth")
    local reach = icon and icon:IsA("GuiButton") and oneChild(icon, "Reach")
    return reach and reach:IsA("GuiButton") and reach or nil
end
local POPUP_CONTENT = {
    {Name = "SamuraiRebirth", ClassName = "ScreenGui"}, {Name = "Scene", ClassName = "Frame"},
    {Name = "Body", ClassName = "Frame"}, {Name = "Panel", ClassName = "Frame"},
    {Name = "Content", ClassName = "Frame"},
}
local function enabledButton(b)
    if not b or not visible(b) or b.Active == false then return false end
    local ok, interactable = pcall(function() return b.Interactable end)
    return not ok or interactable ~= false
end

-- The title and the touch target can belong to different layers of the
-- same free control. Never borrow a label or a callback from its siblings.
local function freeControl(content, requireVisible)
    local wrapper = oneChild(content, "Rebirth")
    if not wrapper or not (wrapper:IsA("GuiButton") or wrapper:IsA("Frame")) then return end
    local reach, duplicate = oneChild(wrapper, "Reach")
    if duplicate or (reach and not reach:IsA("GuiButton")) then return end
    local matched = false
    local nodes = wrapper:GetDescendants()
    table.insert(nodes, wrapper)
    for _, node in ipairs(nodes) do
        if node:IsA("TextBox") or (node:IsA("GuiButton") and node ~= wrapper and node ~= reach) then return end
        if isText(node) then
            local label = clean(node.Text)
            if label == "rebirth" then
                if not requireVisible or visible(node) then matched = true end
            elseif label ~= "" and label ~= "button" then
                return
            end
        end
    end
    if not matched then return end
    local button = wrapper:IsA("GuiButton") and wrapper or reach
    if not button or (requireVisible and not visible(button)) then return end
    return button, reach
end

-- Optional diagnostic only. Do not wait for the panel to render Level.
local function popupGauge(content)
    local gauge = oneChild(content, "Gauge")
    local holder = gauge and oneChild(gauge, "Level")
    if not holder or isText(holder) then return holder end
    local label
    for _, node in ipairs(holder:GetDescendants()) do
        if isText(node) then
            if label then return end
            label = node
        end
    end
    return label
end

local function actionRecords(requireVisible)
    if playerGui:FindFirstChild("SamuraiRebirth") or hudReach() then
        local content = playerGui
        for _, part in ipairs(POPUP_CONTENT) do
            local child, duplicate = oneChild(content, part.Name)
            if duplicate or (child and child.ClassName ~= part.ClassName) then
                return {}, "ambiguous-popup"
            end
            if not child then return {}, "missing-panel" end
            content = child
        end
        local action, reach = freeControl(content, requireVisible)
        if not action then return {}, "invalid-action" end
        local bar = popupGauge(content)
        -- A nested title on Reach is part of this same action. A second
        -- Rebirth button elsewhere in the panel still blocks dispatch.
        for _, node in ipairs(content.Parent:GetDescendants()) do
            if node ~= action and node ~= reach and node:IsA("GuiButton")
                and (not requireVisible or visible(node)) and exactRebirth(node) then
                return {{Button = action, Bar = bar, Scope = content}, {Button = node, Bar = bar, Scope = content}}
            end
        end
        return {{Button = action, Reach = reach, Bar = bar, Scope = content}}
    end
    -- A menu icon can have the same title as the action. Restrict the
    -- legacy search to a nearby popup, never to the entire game screen.
    local found, seen = {}, {}
    for _, node in ipairs(playerGui:GetDescendants()) do
        if isText(node) and clean(node.Text) == "rebirth" and not ownedUI(node)
            and (not requireVisible or visible(node)) then
            local b = nearestButton(node)
            if b and not seen[b] and exactRebirth(b) then
                seen[b] = true
                local scope = b.Parent
                for _ = 1, 3 do
                    if not scope or scope == playerGui or scope:IsA("ScreenGui") then break end
                    local bar = oneChild(scope, "LevelBar")
                    if bar or scope.Name == "Popup" or scope.Name == "RebirthPopup" then
                        table.insert(found, {Button = b, Bar = bar, Scope = scope})
                        break
                    end
                    scope = scope.Parent
                end
            end
        end
    end
    return found
end

local rememberPopupContext
local function visibleAction()
    local found = actionRecords(true)
    if #found == 1 then
        local r = found[1]
        S.Target, S.Bar, S.PopupScope = r.Button, r.Bar, r.Scope
        if rememberPopupContext then rememberPopupContext(r) end
        return r, 1
    end
    return nil, #found
end

local function blockedButton(b)
    if not b or not b:IsA("GuiButton") or ownedUI(b) then return true end
    local text = clean(b.Name)
    -- A container named AutoLayout does not make its free child a paid Auto button.
    -- Check only this button's own name and the labels it owns.
    local nodes = b:GetDescendants()
    table.insert(nodes, b)
    for _, node in ipairs(nodes) do
        if isText(node) and nearestButton(node) == b then text = text .. " " .. clean(node.Text) end
    end
    for _, word in ipairs({"skip", "robux", "r$", "auto", "purchase", "buy", "premium", "gamepass", "shop", "store"}) do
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

-- Reject both the price-bearing wrapper and its otherwise empty hit target.
-- Popup controls (notably Close/Reach) and Roblox's thumbstick are never openers.
local function blockedOpener(b)
    if blockedButton(b) then return true end
    local root = b
    while root.Parent and root.Parent ~= playerGui do root = root.Parent end
    if root.Name == "SamuraiRebirth" or root.Name == "TouchGui" then return true end
    if b.Name == "Reach" and b.Parent and b.Parent:IsA("GuiButton") and blockedButton(b.Parent) then return true end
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

local function safeObjectPath(object)
    local path = objectPath(object)
    if not path or #path > 32 then return nil end
    for _, part in ipairs(path) do
        if safeText(part.Name, 300) ~= part.Name then return nil end
    end
    return serializable(path)
end

local function appendPathKey(prefix, node)
    -- Unambiguous even when names contain path separators.
    return prefix .. #node.Name .. ":" .. node.Name .. #node.ClassName .. ":" .. node.ClassName
end
local function objectPathKey(object)
    local path = objectPath(object)
    if not path or #path > 32 then return nil end
    local key = ""
    for _, part in ipairs(path) do key = appendPathKey(key, part) end
    return key
end

rememberPopupContext = function(record)
    local actionPath, levelPath, popupPath = safeObjectPath(record.Button), safeObjectPath(record.Bar), safeObjectPath(record.Scope)
    if not actionPath or not popupPath then return end
    S.ValidatedActionPath = actionPath
    if type(S.LearnedProfile) == "table" then
        S.LearnedProfile.actionPath, S.LearnedProfile.levelPath, S.LearnedProfile.popupPath = actionPath, levelPath, popupPath
    end
end

local function rememberOpener(b, input, path)
    S.OpenButton, S.OpenPath = b, path or objectPath(b)
    S.OpenInput = input or S.OpenInput
    S.OpenFailures = 0
    logEvent("opener.bound", {button = pathText(S.OpenPath)}, "opener.bound")
end

local OPENER_NAMES = {
    rebirth = true, rebirthbutton = true, rebirthbtn = true,
    openrebirth = true, rebirthopen = true, rebirthmenu = true,
    rebirthicon = true, openrebirthbutton = true,
}
function Recovery.learnHint()
    if tools.RecordEvents then return "Chạm icon Rebirth một lần để học nút mở khi popup xuất hiện." end
    if S.Embedded then return "Mở Thiết lập Auto Rebirth để bật ghi nhận hoặc chọn icon thủ công." end
    return "Bấm Chon nut mo, chạm icon Rebirth rồi bấm Luu nut mo."
end
local function findOpener()
    local path = S.OpenPath
    if type(path) ~= "table" then
        -- This HUD nests an empty touch target inside another TextButton.
        -- Never send a fallback click to its parent or to a random "Reach".
        -- Recognition alone does not authorize opening a lazy popup.
        if playerGui:FindFirstChild("SamuraiHud") then
            local reach = hudReach()
            if enabledButton(reach) and not blockedOpener(reach)
                and #actionRecords(false) <= 1 then return reach end
            return nil, "Khong xac dinh duoc duy nhat icon Rebirth dang hoat dong."
        end
        -- Preserve the known structural route. An existing popup and one
        -- semantic Rebirth opener are required; unknown icons are never probed.
        local records = actionRecords(false)
        local names = OPENER_NAMES
        local candidates = {}
        if #records == 1 then
            for _, candidate in ipairs(playerGui:GetDescendants()) do
                if candidate:IsA("GuiButton") and visible(candidate) and candidate.Active ~= false
                    and not blockedOpener(candidate) and not inPopup(candidate, records) then
                    local name = clean(candidate.Name):gsub("[%s_%-]", "")
                    local parentName = candidate.Parent and clean(candidate.Parent.Name):gsub("[%s_%-]", "") or ""
                    local candidatePath = objectPath(candidate)
                    local ok, interactable = pcall(function() return candidate.Interactable end)
                    if (names[name] or names[parentName] or exactRebirth(candidate))
                        and (not ok or interactable ~= false) and resolvePath(candidatePath) == candidate then
                        table.insert(candidates, candidate)
                    end
                end
            end
        end
        if #candidates == 1 then return candidates[1] end
        if #records > 1 or #candidates > 1 then
            return nil, "Có nhiều popup hoặc nút Rebirth. " .. Recovery.learnHint()
        end
        return nil, Recovery.learnHint()
    end
    -- Re-resolve every time: a cached live Instance must not bypass unique path checks.
    local cached = resolvePath(path)
    if not cached or blockedOpener(cached) or not enabledButton(cached) or cached == S.Target then
        S.OpenButton = nil
        return nil, "Nút đã lưu không còn hợp lệ hoặc bị trùng. " .. Recovery.learnHint()
    end
    local profile = S.LearnedProfile
    if profile and (profile.schemaVersion ~= 1 or profile.placeId ~= game.PlaceId) then
        return nil, "Profile khong phu hop game hien tai. Xoa binding va hoc lai."
    end
    if S.AppliedProfile ~= profile and profile and type(profile.evidence) == "table" then
        local family = profile.evidence.event
        if family == "MouseButton1Click" or family == "Activated" then S.OpenNext = family end
        S.AppliedProfile = profile
    end
    S.OpenButton = cached
    return cached
end

local function awaitingKnownStructure()
    -- A known semantic control may exist before its popup has loaded.
    -- Keep the old waiting loop in that case. This is not an opener binding and
    -- grants no dispatch: ensureOpen still uses findOpener's complete structure.
    if S.OpenPath or playerGui:FindFirstChild("SamuraiHud") or #actionRecords(false) > 0 then return false end
    local count = 0
    for _, candidate in ipairs(playerGui:GetDescendants()) do
        if candidate:IsA("GuiButton") and visible(candidate) and candidate.Active ~= false
            and not blockedOpener(candidate) then
            local name = clean(candidate.Name):gsub("[%s_%-]", "")
            local parentName = candidate.Parent and clean(candidate.Parent.Name):gsub("[%s_%-]", "") or ""
            local ok, interactable = pcall(function() return candidate.Interactable end)
            if (OPENER_NAMES[name] or OPENER_NAMES[parentName]) and (not ok or interactable ~= false) then
                count = count + 1
            end
        end
    end
    return count == 1
end

local function popupPending(opener)
    -- The panel may appear before the free action is fully rendered.
    local content = resolvePath(POPUP_CONTENT)
    if content and visible(content) then return true end
    local function knownVisible(buttonObject)
        return buttonObject and buttonObject ~= opener and buttonObject:IsA("GuiButton")
            and visible(buttonObject) and not blockedButton(buttonObject)
    end
    if knownVisible(S.Target) then return true end
    if S.ValidatedActionPath and knownVisible(resolvePath(S.ValidatedActionPath)) then return true end
    local profile = S.LearnedProfile
    if type(profile) == "table" and type(profile.actionPath) == "table"
        and knownVisible(resolvePath(profile.actionPath)) then return true end
    -- A menu label or shared visible container is not proof of an open popup.
    -- Only a previously validated confirmation may pause us while it loads.
    return false
end

local function callbacks(signal)
    if type(getconnections) ~= "function" then
        error("Executor thieu getconnections.", 0)
    end
    local result, counts = {}, {total = 0, disabled = 0, foreign = 0, unreadable = 0, observer = 0}
    for _, connection in ipairs(getconnections(signal)) do
        counts.total = counts.total + 1
        if S.ObserverCallbacks[connection.Function] then
            counts.observer = counts.observer + 1
        elseif connection.Enabled == false or connection.Connected == false then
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

local function press(buttonObject, mode, input, preferred, epoch, target, guard, onDispatch)
    if not enabledButton(buttonObject) then return false, "Nut dang an hoac chua san sang." end
    target = target or "unknown"
    local function permitted()
        if not S.Running or S.Learning or S.Observation then return false end
        if S.Guidance and not S.Guidance.Enabled then return false end
        if guard then return guard() end
        if S.RespawnBusy or S.BossBusy then return false end
        if target == "egg-open-three" then return S.AutoOpenThree and S.EggEpoch == epoch end
        return S.AutoRebirth and S.Epoch == epoch
    end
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
            callable = #handlers, disabled = counts.disabled, foreign = counts.foreign, unreadable = counts.unreadable, observer = counts.observer,
        }, "inspect:" .. target .. ":" .. name)
        if #handlers > 0 then
            input = input or S.LastInput
            if name == "Activated" and not input then
                return false, "Cham vao man hinh mot lan de khoi tao input."
            end
            local args = name == "Activated" and {input, 1} or {}
            if not permitted() then
                return false, "Da dung/thay doi che do."
            end
            S.DispatchSerial = S.DispatchSerial + 1
            local dispatchId = S.DispatchSerial
            -- The first callback can apply the action, yield or throw. Mark the
            -- request as pending before calling it, never on mere inspection.
            if onDispatch then onDispatch(dispatchId, name) end
            logEvent("button.dispatch", {
                id = dispatchId, target = target, button = buttonPath, event = name, handlers = #handlers,
                input = input and safeText(input.UserInputType, 40) or "none",
            })
            -- Call one event family only. Do not fire both click and Activated.
            -- Direct calls remain sequential, including callbacks that yield.
            for index, handler in ipairs(handlers) do
                if not permitted() then
                    logEvent("button.aborted", {id = dispatchId, target = target, event = name, beforeHandler = index})
                    return false, "Da dung/thay doi che do."
                end
                if not guard then S.DispatchDepth = S.DispatchDepth + 1 end
                local called, err = pcall(handler.Function, table.unpack(args))
                if not guard then S.DispatchDepth = math.max(0, S.DispatchDepth - 1) end
                -- Only a Rebirth dispatch might produce a late Rebirth popup.
                -- A 3s guard renewed by every 1.5s egg would block all learning.
                if not guard and target ~= "egg-open-three" then S.DispatchUntil = os.clock() + CONFIG.OpenWait end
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
    if S.Guidance and S.CancelGuidance then return S.CancelGuidance(reason or "selection-cancelled") end
    if not S.Running or not S.Learning then return end
    cancelLearning(reason)
    report("Da huy chon; nut mo da luu van duoc giu.")
end

local function startLearning()
    if S.CancelObservation then S.CancelObservation("advanced-picker") end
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
                    if b == S.Target then return "action" end
                    if blockedOpener(b) then return "blocked" end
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
    if not b or resolvePath(pick.Path) ~= b or blockedOpener(b) or b == S.Target then
        local reason = "Nut vua chon da thay doi/khong hop le. Cham lai icon Rebirth ben trai."
        report(reason)
        return false, reason
    end
    -- Saving records an explicit user choice, not a closed-to-open transition.
    -- Progress and callback compatibility are checked during automation.
    rememberOpener(b, pick.Input, pick.Path)
    S.LearnedProfile = {schemaVersion = 1, origin = "manual", placeId = game.PlaceId,
        moduleVersion = S.Version, path = serializable(S.OpenPath), evidence = {event = "explicit-selection", buttonClass = b.ClassName}}
    S.ObserverState, S.ObserverReason = "learned", "Advanced manual binding saved."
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

local function interaction(kind, details)
    tools.Record(kind, details)
    logEvent(kind, details or {})
end
S.RecordInteraction = interaction

function Recovery.wait(reason, message, cooldown)
    local now = os.clock()
    Recovery.retryAt = cooldown and now + cooldown or nil
    local status = {reason = reason, message = message, sinceSeconds = now - S.LogStarted,
        retryAfterSeconds = cooldown}
    Recovery.status = status
    interaction("rebirth.recovery", status)
    report(message)
end

local function ensureOpen(epoch, snapshot)
    local r, count = visibleAction()
    if r then S.LastPopup = "visible-action"; return r end
    if count > 1 then S.LastPopup = "ambiguous"; report("Nhieu popup Rebirth. Chi de mot popup."); return nil end
    if popupPending(nil) then
        S.LastPopup = "visible_waiting_action"
        report("Popup đã mở. Chờ nút Rebirth miễn phí.")
        return nil
    end
    S.LastPopup = "closed"
    local opener, reason = findOpener()
    if not opener then S.RebirthGate.reason = "missing-opener"; report(reason); return nil end
    -- A badge belongs to this exact icon, never to another saved binding.
    if snapshot.badge and opener ~= snapshot.badge and opener ~= snapshot.badge.Parent then
        S.RebirthGate.reason = "opener-mismatch"
        report("Icon đã lưu khác icon Rebirth 100%. Hãy chọn lại icon.")
        return nil
    end
    if popupPending(opener) then S.LastPopup = "visible_waiting_action"; report("Popup đã mở. Chờ nút Rebirth miễn phí."); return nil end
    S.LastPopup = "opening"
    report("Dang mo popup Rebirth...")
    local sent, used = press(opener, S.OpenMode, S.OpenInput, S.OpenNext, epoch, "opener")
    if not sent then S.RebirthGate.reason = "opener-not-dispatched"; report(used); return nil end
    -- A delayed popup may arrive after this poll's open timeout. Preserve
    -- the pre-open state only for that action, epoch and next retry window.
    snapshot.expires = os.clock() + CONFIG.OpenWait + CONFIG.RebirthRescan + 1
    S.OpenSnapshot = snapshot
    for _ = 0, math.ceil(CONFIG.OpenWait / 0.15) do
        if not S.Running or not S.AutoRebirth or S.Learning or S.Observation or S.Epoch ~= epoch then return nil end
        r, count = visibleAction()
        if r then
            S.LastPopup = "visible-action"
            logEvent("popup.opened", {button = pathText(objectPath(opener)), event = used})
            rememberOpener(opener, S.OpenInput)
            S.OpenNext = used
            -- Let the panel finish opening, then reacquire its free action.
            task.wait(0.1)
            if not S.Running or not S.AutoRebirth or S.Learning or S.Observation or S.Epoch ~= epoch then return nil end
            return visibleAction()
        end
        if count > 1 then S.LastPopup = "ambiguous"; report("Nhieu popup; tam cho de tranh bam nham."); return nil end
        task.wait(0.15)
    end
    if not S.Running or S.Learning or S.Observation or S.Epoch ~= epoch then return nil end
    if popupPending(opener) then S.LastPopup = "visible_waiting_action"; report("Popup đã mở. Chờ nút Rebirth miễn phí."); return nil end
    -- Retry the alternate event on a LATER cycle, after checking visibility again.
    -- An immediate second click could toggle a slowly opening popup closed.
    S.OpenNext = used == "Activated" and "MouseButton1Click" or "Activated"
    S.OpenFailures = S.OpenFailures + 1
    -- A true open timeout may try the alternate input on a later cycle.
    S.LastPopup = "open_timeout"
    logEvent("popup.timeout", {button = pathText(objectPath(opener)), event = used, failures = S.OpenFailures, waitSeconds = CONFIG.OpenWait})
    if S.OpenFailures >= 3 then
        S.OpenFailures = 0
        snapshot.expires = os.clock() + CONFIG.OpenCooldown + 1
        Recovery.wait("opener-timeout", "Chưa mở được popup. Kiểm tra lại sau " .. CONFIG.OpenCooldown .. " giây.", CONFIG.OpenCooldown)
    else
        report("Chua thay popup. Se kiem tra lai; co the doi Mo: Click/Activated.")
    end
    return nil
end

-- Passive interaction evidence: temporary observers belong only to one real gesture.
local function excludedNode(node)
    if node:IsA("TextBox") or (node.Parent == playerGui and node.Name == "TouchGui") then return true end
    local name = tostring(node.Name):lower()
    for _, term in ipairs({"chat", "password", "credential", "login", "signin", "signup", "secret", "token", "email", "account", "textinput"}) do
        if name:find(term, 1, true) then return true end
    end
    return safeText(node.Name, 300) ~= node.Name
end
local function sensitiveUI(node)
    while node and node ~= playerGui do
        if excludedNode(node) then return true end
        node = node.Parent
    end
    return false
end
local function buttonMetadata(buttonObject)
    local labels, imageId = {}, ""
    local nodes = buttonObject:GetDescendants()
    table.insert(nodes, 1, buttonObject)
    for _, node in ipairs(nodes) do
        -- Never read TextBox.Text, even when a game places a text input inside a button.
        if node:IsA("TextBox") then return nil, "sensitive-input" end
        if nearestButton(node) == buttonObject then
            if isText(node) and #labels < 3 then
                local value = safeText((node.Text or ""):gsub("<[^>]*>", ""), 100)
                if value ~= "" then table.insert(labels, value) end
            end
            if imageId == "" and (node:IsA("ImageButton") or node:IsA("ImageLabel")) then
                local value = tostring(node.Image or "")
                imageId = value:match("^rbxassetid://(%d+)$") or value:match("[?&]id=(%d+)") or ""
            end
        end
    end
    return {label = safeText(table.concat(labels, " | "), 160), imageId = imageId, buttonClass = buttonObject.ClassName}
end
-- On mobile the transparent TouchControlFrame can span the whole viewport.
-- Only its inert background is pass-through. Controls inside it still block.
local function touchBackdrop(object)
    local root = object.Parent
    return object.Name == "TouchControlFrame" and object:IsA("Frame")
        and object.Active == false and object.BackgroundTransparency == 1
        and root and root.Name == "TouchGui" and root:IsA("ScreenGui") and root.Parent == playerGui
end
local function passiveCandidate(input, rushOnly)
    local focused
    local focusOK = pcall(function() focused = UIS:GetFocusedTextBox() end)
    if focusOK and focused then return nil, "focused-text-input" end
    local ok, objects = pcall(function()
        return playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
    end)
    if not ok or type(objects) ~= "table" then return nil, "hit-test-unavailable" end
    for _, object in ipairs(objects) do
        if visible(object) and not (rushOnly and touchBackdrop(object)) then
            if ownedUI(object) then return nil, "own-ui" end
            if sensitiveUI(object) then return nil, "sensitive-input" end
            local buttonObject = nearestButton(object)
            if buttonObject then
                if ownedUI(buttonObject) or sensitiveUI(buttonObject) then return nil, "excluded-ui" end
                if blockedButton(buttonObject) then return nil, "paid-auto-or-blocked" end
                local metadata, reason = buttonMetadata(buttonObject)
                if not metadata then return nil, reason end
                local text = (tostring(buttonObject.Name) .. " " .. metadata.label):lower()
                for _, word in ipairs({"shop", "store", "robux", "r$", "luck", "password", "token", "secret"}) do
                    if text:find(word, 1, true) then return nil, "paid-shop-or-sensitive" end
                end
                local path = objectPath(buttonObject)
                if not path or resolvePath(path) ~= buttonObject then return nil, "non-unique-path" end
                return buttonObject, nil, metadata, path
            end
            if object:IsA("GuiObject") and object.Active then return nil, "non-button-overlay" end
        end
    end
    return nil, "no-button"
end
local function popupSnapshot(opener)
    local found, evidence, relatedCount = {}, {}, 0
    for _, record in ipairs(actionRecords(true)) do
        local action = record.Button
        local related = opener and (action == opener or action:IsDescendantOf(opener) or opener:IsDescendantOf(action))
        if related then
            relatedCount = relatedCount + 1
        else
            found[#found + 1] = record
            if #evidence < 4 then
                local current, required = levels(record.Bar)
                evidence[#evidence + 1] = {buttonPath = pathText(objectPath(action)),
                    levelPath = pathText(objectPath(record.Bar)), scopePath = pathText(objectPath(record.Scope)),
                    currentLevel = current, requiredLevel = required}
            end
        end
    end
    local current, required
    if #found == 1 then current, required = levels(found[1].Bar) end
    return {count = #found, record = #found == 1 and found[1] or nil, evidence = evidence,
        relatedCount = relatedCount, currentLevel = current, requiredLevel = required}
end
local function captureVisibleButtons()
    local baseline = {Buttons = {}, Paths = {}, Count = 0, Truncated = false}
    -- Walk visible branches once, sharing parent path prefixes. Retain both
    -- identities and paths: a pre-existing Loading button can be replaced
    -- between input and confirmation. Never learn from a partial baseline.
    local function visit(parent, prefix, depth)
        if depth > 32 then return end -- safeObjectPath rejects deeper confirmations
        for _, node in ipairs(parent:GetChildren()) do
            if not ownedNode(node) and not (node:IsA("ScreenGui") and not node.Enabled)
                and not (node:IsA("GuiObject") and not node.Visible) and not excludedNode(node) then
                local key = appendPathKey(prefix, node)
                if node:IsA("GuiButton") then
                    baseline.Count = baseline.Count + 1
                    if baseline.Count > CONFIG.MaxVisibleButtons then baseline.Truncated = true; return end
                    baseline.Buttons[node], baseline.Paths[key] = true, true
                end
                visit(node, key, depth + 1)
                if baseline.Truncated then return end
            end
        end
    end
    visit(playerGui, "", 1)
    return baseline
end
local function finishObservation(reason, accepted, evidence)
    local observation = S.Observation
    if not observation then return end
    S.Observation = nil
    S.ObserverEpoch = S.ObserverEpoch + 1
    observation.Cancelled = true
    for _, connection in ipairs(observation.Connections) do pcall(function() connection:Disconnect() end) end
    observation.Connections = {}
    S.ObserverState = not S.Running and "stopped" or not tools.RecordEvents and "disabled" or accepted and "learned" or "rejected"
    S.ObserverReason = reason
    local snapshot = observation.LastSnapshot or observation.Before
    local trigger = snapshot.evidence and snapshot.evidence[1]
    local fields = {
        phase = "observe",
        path = pathText(observation.Path), buttonClass = observation.Metadata.buttonClass,
        label = observation.Metadata.label, imageId = observation.Metadata.imageId,
        inputType = observation.InputType, beforePopupCount = observation.Before.count,
        afterPopupCount = snapshot.count, delaySeconds = math.max(0, os.clock() - observation.Started),
        beforeVisibleButtonCount = observation.Baseline.Count,
        visibilityTruncated = observation.Baseline.Truncated,
        beforeRelatedActionCount = observation.Before.relatedCount,
        beforePopupEvidence = observation.Before.evidence, afterPopupEvidence = snapshot.evidence,
        triggerKind = reason, triggerPath = trigger and trigger.buttonPath, triggerScope = trigger and trigger.scopePath,
    }
    for key, value in pairs(evidence or {}) do fields[key] = value end
    fields.reason = reason
    interaction(accepted and "interaction.accepted" or "interaction.rejected", fields)
end
S.CancelObservation = function(reason)
    finishObservation(reason or "cancelled", false)
end
local function replayFamily(observation)
    if observation.DirectEvent then return observation.DirectEvent, "popup-visible-in-signal" end
    local eligible = {}
    for _, name in ipairs({"MouseButton1Click", "Activated"}) do
        if observation.Events[name] then
            local ok, handlers = pcall(callbacks, observation.Button[name])
            if ok and #handlers > 0 then table.insert(eligible, name) end
        end
    end
    if #eligible == 1 then return eligible[1], "sole-readable-family" end
    return "Auto", "multiple-or-unreadable-families"
end
local function evaluateObservation(observation)
    if S.Observation ~= observation or observation.Cancelled then return end
    if not S.Running or not tools.RecordEvents or S.Learning then finishObservation("observer-disabled-or-manual", false); return end
    local snapshot = popupSnapshot(observation.Button)
    observation.LastCount, observation.LastSnapshot = snapshot.count, snapshot
    if snapshot.count > 1 then finishObservation("ambiguous-popup", false); return end
    if not observation.Clicked then
        if snapshot.count > 0 then finishObservation("popup-before-click", false) end
        return
    end
    if not observation.Released or observation.Dragged then return end
    if snapshot.count ~= 1 then
        observation.Stable = 0
        return
    end
    if snapshot.record.Button == observation.Button or inPopup(observation.Button, {snapshot.record}) then
        finishObservation("candidate-is-popup-action", false); return
    end
    local action, baseline = snapshot.record.Button, observation.Baseline
    local actionKey = objectPathKey(action)
    local wasVisible, samePath = baseline.Buttons[action], actionKey and baseline.Paths[actionKey]
    if wasVisible or samePath then
        finishObservation("confirmation-already-visible", false, {
            triggerKind = wasVisible and "same-button-visible-before-click" or "same-path-visible-before-click",
            triggerPath = pathText(objectPath(action)), triggerScope = pathText(objectPath(snapshot.record.Scope)),
        })
        return
    end
    if observation.LastPopup ~= snapshot.record.Button then
        observation.LastPopup, observation.Stable = snapshot.record.Button, 0
    end
    observation.Stable = (observation.Stable or 0) + 1
    if observation.Stable < 2 or os.clock() - observation.ClickAt < 0.1 then return end
    if resolvePath(observation.Path) ~= observation.Button or blockedOpener(observation.Button) or sensitiveUI(observation.Button) then
        finishObservation("candidate-changed-or-invalid", false); return
    end
    local actionPath, levelPath, popupPath = safeObjectPath(action), safeObjectPath(snapshot.record.Bar), safeObjectPath(snapshot.record.Scope)
    if not actionPath or not popupPath or resolvePath(actionPath) ~= action then
        finishObservation("confirmation-context-unavailable", false); return
    end
    local family, familyEvidence = replayFamily(observation)
    local events = {}
    for _, name in ipairs({"MouseButton1Click", "Activated"}) do if observation.Events[name] then table.insert(events, name) end end
    local evidence = {
        path = pathText(observation.Path), buttonClass = observation.Metadata.buttonClass,
        label = observation.Metadata.label, imageId = observation.Metadata.imageId,
        inputType = observation.InputType, event = family, eventSelection = familyEvidence,
        observedEvents = table.concat(events, "+"), beforePopupCount = observation.Before.count,
        afterPopupCount = snapshot.count, currentLevel = snapshot.currentLevel, requiredLevel = snapshot.requiredLevel,
        delaySeconds = math.max(0, os.clock() - observation.ClickAt), origin = "observed-user",
        phase = "observe", beforeVisibleButtonCount = baseline.Count,
        triggerKind = "new-confirmation-after-click", triggerPath = pathText(actionPath), triggerScope = pathText(popupPath),
    }
    rememberOpener(observation.Button, observation.Input, observation.Path)
    S.LearnedProfile = {schemaVersion = 1, origin = "observed-user", placeId = game.PlaceId,
        moduleVersion = S.Version, path = serializable(observation.Path), evidence = serializable(evidence),
        actionPath = actionPath, levelPath = levelPath, popupPath = popupPath}
    S.Target, S.Bar, S.PopupScope = action, snapshot.record.Bar, snapshot.record.Scope
    rememberPopupContext(snapshot.record)
    if family ~= "Auto" then S.OpenNext = family end
    finishObservation("closed-to-one-valid-rebirth-popup", true, evidence)
    report("Da tu hoc icon Rebirth tu thao tac binh thuong. Co the bat Auto Rebirth; khong can Choose/Save.")
end
local function sameGesture(input, observation)
    return input == observation.Input or (observation.Input.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1)
end
connect(UIS.InputBegan, function(input)
    local pointer = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
    if pointer and S.RushPoint and os.clock() < S.RushUntil and input.Position
        and math.abs(input.Position.X - S.RushPoint.X) <= 3
        and math.abs(input.Position.Y - S.RushPoint.Y) <= 3 then return end
    if S.BossBusy and Actions.bossInput and (pointer or input.UserInputType == Enum.UserInputType.Keyboard) then
        Actions.bossInput()
    end
    -- Respect a real touch even with recording off. Retry does not open Rebirth.
    if pointer and S.Running and Actions.manualRetry and playerGui:FindFirstChild("SamuraiRaidResults")
        and Actions.manualRetry(input) then
        if S.Observation then finishObservation("intervening-input", false) end
        return
    end
    if S.Observation then finishObservation("intervening-input", false); return end
    if not pointer or not S.Running or not tools.RecordEvents or S.Learning then return end
    if Recovery.pending and Recovery.pending.needsTouch then
        Recovery.observeTouch(input, Recovery.pending)
        return
    end
    if S.RespawnBusy or S.RebirthBusy or S.DispatchDepth > 0 or os.clock() < S.DispatchUntil then return end
    local buttonObject, reason, metadata, path = passiveCandidate(input)
    if not buttonObject then
        -- Excluded UI is not recorded: no chat text, native/hub actions or account input.
        if reason == "hit-test-unavailable" then S.ObserverState, S.ObserverReason = "rejected", reason end
        return
    end
    -- A touch on the Rush target is not a candidate Rebirth opener.
    if buttonObject.Name == "Hit" and buttonObject.Parent and buttonObject.Parent.Name == "Rush" then
        local screen = buttonObject.Parent.Parent
        if screen and screen.Name == "SamuraiStationRush" and screen.Parent == playerGui then
            interaction("rush.manual", {inputType=safeText(input.UserInputType, 48)})
            return
        end
    end
    local before = popupSnapshot(buttonObject)
    if before.count == 0 and blockedOpener(buttonObject) then return end
    local baseline = captureVisibleButtons()
    if before.count ~= 0 or baseline.Truncated then
        local reason = before.count ~= 0 and "popup-already-open" or "visibility-baseline-limit"
        local trigger = before.evidence[1]
        -- Closing an already learned popup is normal. Keep the last binding's
        -- status while retaining the rejected gesture as diagnostic evidence.
        if not S.LearnedProfile or before.count == 0 then S.ObserverState, S.ObserverReason = "rejected", reason end
        interaction("interaction.rejected", {reason = reason, phase = "input-began",
            path = pathText(path), buttonClass = metadata.buttonClass, label = metadata.label,
            imageId = metadata.imageId, inputType = safeText(input.UserInputType, 48),
            beforePopupCount = before.count, afterPopupCount = before.count,
            beforeVisibleButtonCount = baseline.Count, visibilityTruncated = baseline.Truncated,
            beforeRelatedActionCount = before.relatedCount,
            beforePopupEvidence = before.evidence, afterPopupEvidence = before.evidence,
            triggerKind = before.count ~= 0 and "readable-popup-record" or "visible-button-limit",
            triggerPath = trigger and trigger.buttonPath, triggerScope = trigger and trigger.scopePath})
        return
    end
    S.Epoch = S.Epoch + 1 -- Stop any rebirth dispatch that was awaiting earlier UI.
    S.EggEpoch = S.EggEpoch + 1
    local observation = {Button = buttonObject, Input = input, InputType = safeText(input.UserInputType, 48),
        Path = path, Metadata = metadata, Before = before, Baseline = baseline, Events = {}, Connections = {},
        Started = os.clock(), Deadline = os.clock() + CONFIG.OpenWait, StartPosition = input.Position,
        Released = false, Clicked = false, Stable = 0}
    S.Observation = observation
    S.ObserverState, S.ObserverReason = "observing", "Waiting for this real click and one valid Rebirth popup."
    interaction("interaction.begin", {path = pathText(path), buttonClass = metadata.buttonClass, label = metadata.label,
        imageId = metadata.imageId, inputType = observation.InputType, beforePopupCount = before.count,
        beforeVisibleButtonCount = baseline.Count, beforeRelatedActionCount = before.relatedCount,
        beforePopupEvidence = before.evidence, phase = "input-began"})
    for _, name in ipairs({"MouseButton1Click", "Activated"}) do
        local callback = function(eventInput)
            if S.Observation ~= observation or observation.Cancelled or not tools.RecordEvents or not S.Running then return end
            if S.DispatchDepth > 0 then finishObservation("automation-self-correlation", false); return end
            if name == "Activated" and eventInput and not sameGesture(eventInput, observation) then
                finishObservation("different-activation-input", false); return
            end
            if observation.Dragged then finishObservation("dragged-gesture", false); return end
            observation.Events[name] = true
            local after = popupSnapshot(buttonObject)
            observation.LastCount, observation.LastSnapshot = after.count, after
            if after.count > 1 then finishObservation("ambiguous-popup", false); return end
            if after.count == 1 and not observation.DirectEvent then observation.DirectEvent = name end
            if not observation.Clicked then
                observation.Clicked, observation.ClickAt = true, os.clock()
                observation.Deadline = math.min(observation.Started + CONFIG.OpenWait * 2, os.clock() + CONFIG.OpenWait)
                interaction("interaction.click", {path = pathText(path), event = name, inputType = observation.InputType,
                    beforePopupCount = before.count, afterPopupCount = after.count})
            end
        end
        S.ObserverCallbacks[callback] = true
        table.insert(observation.Connections, buttonObject[name]:Connect(callback))
    end
    task.spawn(function()
        while S.Observation == observation and not observation.Cancelled do
            if os.clock() >= observation.Deadline then
                finishObservation(observation.Clicked and "no-valid-rebirth-transition" or "no-click-signal", false)
                return
            end
            local ok, err = pcall(evaluateObservation, observation)
            if not ok then
                S.LastError = safeText(err)
                finishObservation("observer-error", false)
                return
            end
            task.wait(0.05)
        end
    end)
end)
connect(UIS.InputChanged, function(input)
    local observation = S.Observation
    if not observation then return end
    local movement = input == observation.Input or (observation.Input.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement)
    if movement and input.Position and observation.StartPosition then
        local delta = input.Position - observation.StartPosition
        if math.abs(delta.X) + math.abs(delta.Y) > 8 then
            observation.Dragged = true
            finishObservation("dragged-gesture", false)
        end
    end
end)
connect(UIS.InputEnded, function(input)
    if S.BossBusy and Actions.bossInput and os.clock() >= S.RushUntil then Actions.bossInput() end
    local observation = S.Observation
    if observation and sameGesture(input, observation) then observation.Released = true end
end)
-- The common recorder owns the buffer, opt-in state and JSON envelope.
-- Only the game knows what counts as a Rebirth or a respawn.
tools.ReportData = function()
    return {
        observerState = S.ObserverState, observerReason = S.ObserverReason,
        autoRush = S.AutoRush, rush = Actions.rushReport(),
        autoRetry = S.AutoRetry, retry = serializable(S.Retry),
        autoWorldBoss = S.AutoWorldBoss, worldBoss = serializable(S.WorldBoss),
        autoSkill = S.AutoSkill, skill = serializable(S.Skill), relocateFight = S.RelocateFight,
        autoRebirth = S.AutoRebirth, autoOpenThree = S.AutoOpenThree, pending = S.Observation ~= nil,
        autoRespawn = S.AutoRespawn, respawnState = S.RespawnState, respawnReason = S.RespawnReason,
        respawnRecoveries = S.RespawnRecoveries, respawn = Respawn.report(),
        lastCurrentLevel = S.LastLevel and S.LastLevel.Current, lastRequiredLevel = S.LastLevel and S.LastLevel.Required,
        rebirthAttempts = S.Attempts, openThreeAttempts = S.EggAttempts, lastPopup = S.LastPopup,
        rebirthFight = S.RebirthFight, rebirthPace = S.RebirthPace, rebirthAttempt = S.RebirthAttempt,
        rebirthGate = S.RebirthGate, rebirthRecovery = Recovery.status,
        rebirthBlockedBy = Recovery.deferred and Recovery.deferred.reason,
        guidanceStep = S.Guidance and S.Guidance.Step or nil,
    }, S.LearnedProfile
end
S.ExportEventReport = tools.ExportEventReport
tools.OnExport = function(output) env.__SAMURAI_LAST_EVENT_REPORT = output end
tools.OnAfk = function()
    if not S.Running or S.Embedded then return end
    afkStatus.Text = tools.AntiAFK and tools.AfkDetail() or "AFK: OFF"
    if tools.AfkUnavailableReason then report(tools.AfkUnavailableReason) end
    refresh()
end
tools.OnRecording = function(value)
    if not S.Running then return end
    if not value then
        S.CancelObservation("recorder-disabled")
        Recovery.clearTouch()
        Recovery.verifiedReach = nil
    end
    S.ObserverState = value and (S.LearnedProfile and "learned" or "waiting") or "disabled"
    S.ObserverReason = value and "Waiting for a normal game click." or "Passive recording is OFF."
end
tools.OnClear = function()
    Recovery.clearTouch()
    Recovery.verifiedReach = nil
    S.RebirthPace = {resets = 0}
    Actions.clearRush()
    S.WorldBoss.joins, S.WorldBoss.casts, S.WorldBoss.returns, S.WorldBoss.closeAttempts = 0, 0, 0, 0
    S.Skill.attempts, S.RelocateFight = 0, nil
    S.Retry.attempts, S.Retry.lastDelayMs = 0, nil
    S.RebirthAttempt, S.RebirthGate = nil, nil
    S.CancelObservation("event-log-cleared")
    S.Logs, logDedup, S.RebirthFight = {}, {}, nil
    env.__SAMURAI_LAST_EVENT_REPORT, env.__SAMURAI_LAST_LOG = nil, nil
    S.ObserverState = tools.RecordEvents and (S.LearnedProfile and "learned" or "waiting") or "disabled"
    S.ObserverReason = "Local event history cleared. Saved profile kept."
    S.RefreshLogCount(0)
end

-- Optional diagnostics for logs and reports, never an eligibility check.
local function logLevel(r)
    local current, required = levels(r.Bar)
    if not current then S.LastLevel = nil; return end
    local source = visible(r.Bar) and "visible" or "hidden"
    if S.LastLevel and S.LastLevel.Current ~= current then
        logEvent("level.change", {before = S.LastLevel.Current, after = current, required = required, source = source})
    end
    S.LastLevel = {Current = current, Required = required, At = os.clock() - S.LogStarted}
    S.LastTargetPath = pathText(objectPath(r.Button))
    logEvent("level.read", {current = current, required = required, button = S.LastTargetPath, source = source}, "level.read")
    return current, required
end

local function rebirthActive(epoch)
    return S.Running and S.AutoRebirth and S.Epoch == epoch and not S.Learning
        and not S.Observation and not S.RespawnBusy and not S.BossBusy and not (S.Guidance and not S.Guidance.Enabled)
end

-- Scope the badge to the canonical icon, or to the resolved opener in
-- older layouts. Never scan unrelated quests, boosts or sibling buttons.
local function progressButton()
    if playerGui:FindFirstChild("SamuraiHud") then return hudReach() end
    if S.OpenPath then return resolvePath(S.OpenPath) end
    return findOpener()
end

local function menuPercent(button, captured)
    if not button or blockedOpener(button) then return nil, "missing-badge" end
    local icon = button == hudReach() and button.Parent or button
    local percent, label
    local nodes = icon:GetDescendants()
    table.insert(nodes, icon)
    for _, node in ipairs(nodes) do
        -- Opening a popup can hide the HUD. Only the same badge seen at
        -- 100% immediately before opening may be read through a hidden HUD.
        if isText(node) and (visible(node) or (node == captured and node.Visible and not visible(button))) then
            local owner = nearestButton(node)
            local text = clean(node.Text)
            local value = text:match("^(%d+)%s*%%$") or text:match("^(%d+%.%d+)%s*%%$")
            if value and (owner == icon or owner == button) then
                if label then return nil, "ambiguous-badge" end
                percent, label = tonumber(value), node
            end
        end
    end
    if not label then return nil, "missing-badge" end
    return percent, nil, label
end

local function openingGate(epoch)
    local gate = {}
    S.RebirthGate = gate
    local button = progressButton()
    -- A deferred confirmation can still be hiding its original badge.
    local snap = S.OpenSnapshot
    local captured = Recovery.deferred and snap and snap.epoch == epoch and snap.badge == button
        and os.clock() <= snap.expires and snap.action and visible(snap.action)
        and snap.action:IsDescendantOf(snap.scope) and snap.label
    local percent, conflict, label = menuPercent(button, captured)
    gate.percent = percent
    gate.reason = conflict or (percent == 100 and "hud-ready" or "badge-incomplete")
    if percent == 100 then return button, label, captured end
end

local function recordReset(reset)
    local pace, at = S.RebirthPace, reset.observedAt
    pace.resets = pace.resets + 1
    pace.firstAt = pace.firstAt or at
    if pace.lastAt and at > pace.lastAt then
        pace.lastCycleSeconds = at - pace.lastAt
        pace.perMinute = 60 * (pace.resets - 1) / (at - pace.firstAt)
    end
    pace.lastAt = at
    -- Preserve the event name used by existing report consumers.
    interaction("rebirth.level_reset", reset)
end

local function fightResult(before, after, reason)
    if S.RebirthAttempt then S.RebirthAttempt.result = reason end
    S.RebirthFight = {before = before or "unknown", after = after or "unknown", reason = reason}
    interaction("rebirth.fight", S.RebirthFight)
end

-- Arm before dispatch, so even a reset followed by an immediate refill
-- between polls is observed. Reacquire the badge if Roblox rebuilds the HUD.
local function watchReset(epoch, cycle)
    local watched, hit
    local function sample(poll)
        local button = progressButton()
        local percent, _, label = menuPercent(button, cycle.label)
        if percent and percent < 100 then
            hit = {beforePercent = 100, afterPercent = percent, source = "badge-drop",
                observedAt = os.clock() - S.LogStarted}
        elseif poll and percent == 100 and label == cycle.label and visible(label)
            and cycle.fightButton and not cycle.fightButton:IsDescendantOf(playerGui)
            and os.clock() - cycle.sentAt <= CONFIG.FastResetWindow then
            -- With a very fast refill, the first rendered frame can already
            -- show 100%. Require BOTH the original panel closing and the
            -- game replacing its Auto Fight control. A close alone is not a reset.
            local scope = cycle.record.Scope
            if scope == resolvePath(POPUP_CONTENT) and not scope.Visible and not popupPending(nil) then
                local state, replacement = Respawn.readFight()
                if state and replacement and replacement ~= cycle.fightButton and enabledButton(replacement) then
                    hit = {beforePercent = 100, afterPercent = 100, source = "popup-closed-fight-rebuilt",
                        observedAt = os.clock() - S.LogStarted}
                end
            end
        end
        return label
    end
    local function bind(label)
        disconnectReset()
        watched = label
        if not label then return end
        local ok, signal = pcall(function() return label:GetPropertyChangedSignal("Text") end)
        if not ok or not signal then return end
        local connection
        connection = signal:Connect(function()
            if not hit and S.ResetListener == connection and rebirthActive(epoch) then sample() end
        end)
        S.ResetListener = connection
    end
    bind(cycle.label)
    return function(activeEpoch)
        if epoch ~= activeEpoch then cycle.check = nil end
        epoch = activeEpoch
        if not hit then
            local label = sample(true)
            if label ~= watched or (label and not S.ResetListener) then bind(label) end
            logLevel(cycle.record)
        end
        return hit
    end
end

-- Wake for both validation samples even when the cycle has yielded the
-- busy loop to other tools. Never replay missed intervals in a burst.
function Recovery.nextPoll(cycle, now, interval)
    local check = cycle.check
    if check then
        local due = check.readyAt or (check.retryAt - CONFIG.RetryValidation)
        if due > now + 1e-6 then return math.max(0.05, math.min(interval, due - now)) end
    end
    return interval
end

-- Retain a single in-flight cycle across pauses and errors. Between late
-- polls other features can run. A timeout alone cannot trigger an action.
local function afterRebirth(epoch, pending)
    local before = pending.before
    S.RebirthBusy = true
    while rebirthActive(epoch) and Recovery.pending == pending do
        -- Finish an interrupted release even while waiting for a reset.
        if Recovery.down and not Recovery.releaseInput() then return 0.25 end
        local now = os.clock()
        if not pending.resetAt then
            local reset = pending.readReset(epoch)
            if reset then
                disconnectReset()
                Recovery.finishTouch(pending, reset)
                Recovery.status, pending.check, Recovery.deferred = nil, nil, nil
                pending.resetAt, pending.deadline = now, now + CONFIG.FightWait
                -- A missed low frame is confirmed by an already rebuilt HUD.
                -- Start sampling it now, without paying its rebuild delay twice.
                pending.sampleAt = reset.source == "popup-closed-fight-rebuilt" and now
                    or now + CONFIG.FightSettle - 0.5
                logLevel(pending.record)
                if S.RebirthAttempt then
                    S.RebirthAttempt.result, S.RebirthAttempt.resetSource = "waiting-auto", reset.source
                    S.RebirthAttempt.resetSeconds = reset.observedAt - S.RebirthAttempt.at
                    reset.sinceDispatchSeconds = S.RebirthAttempt.resetSeconds
                end
                recordReset(reset)
                if not before then
                    fightResult(nil, nil, "unknown-before")
                    break
                end
                report("Tiến độ Rebirth đã đặt lại. Chờ Auto Fight ổn định...")
            elseif pending.check and Recovery.recheck(epoch, pending, now) then
                -- A reset observed during the new callback takes priority at
                -- the next poll. Keep the original Auto Fight snapshot.
                return 0.05
            end
        end
        -- Replacing the HUD or interrupting the cycle invalidates a prior sample.
        if pending.sampleAt and now + 1e-6 >= pending.sampleAt then
            local state, button = Respawn.readFight()
            if not state or state ~= pending.lastState or button ~= pending.lastButton or epoch ~= pending.epoch then
                pending.stableAt, pending.lastState, pending.lastButton, pending.epoch = now, state, button, epoch
            end
            -- Speed up only on a genuinely new, enabled control. If the old
            -- HUD remains, keep the full settle window to reject stale reads.
            local rebuilt = pending.fightButton and button and button ~= pending.fightButton
                and not pending.fightButton:IsDescendantOf(playerGui) and enabledButton(button)
            local readyAt = rebuilt and pending.stableAt + 0.15
                or math.max(pending.resetAt + CONFIG.FightSettle, pending.stableAt + 0.5)
            if state and now + 1e-6 >= readyAt then
                if state == before then
                    fightResult(before, state, pending.tried and "restored" or "unchanged")
                    report("Auto Fight " .. string.upper(state) .. " sau Rebirth.")
                    break
                end
                if not pending.tried and button then
                    local sent, detail = press(button, "Auto", S.LastInput, nil, epoch, "rebirth-auto", nil, function()
                        pending.tried = true
                        fightResult(before, state, "restoring")
                    end)
                    if not rebirthActive(epoch) then return end
                    if not sent then
                        fightResult(before, state, "blocked")
                        report(detail)
                    end
                end
            end
        end
        if not pending.resetAt and pending.needsTouch then
            if pending.check then return 0.5 end
            -- The original action is no longer eligible.
            -- Never retain a prompt to touch a replacement control.
            Recovery.clearTouch()
            pending.needsTouch, Recovery.status = nil, nil
        end
        if now >= pending.deadline then
            if not rebirthActive(epoch) or Recovery.pending ~= pending then return 0.25 end
            local reason = pending.resetAt and "auto-timeout" or "reset-timeout"
            if not Recovery.status or Recovery.status.reason ~= reason then
                fightResult(before, pending.lastState, reason)
                local message = pending.resetAt and "Đang chờ xác nhận Auto Fight sau Rebirth."
                    or "Đang chờ tiến độ Rebirth giảm dưới 100%."
                Recovery.wait(reason, message)
                if not pending.warned then
                    pending.warned = true
                    tools.Telegram.Notify(message)
                end
            end
            return Recovery.nextPoll(pending, now, 1)
        end
        -- A fresh response window must not keep other tools locked out.
        if not pending.resetAt and now >= pending.busyUntil then return Recovery.nextPoll(pending, now, 1) end
        task.wait(Recovery.nextPoll(pending, now, pending.resetAt and 0.1 or 0.25))
    end
    if not rebirthActive(epoch) or Recovery.pending ~= pending then return 0.25 end
    Recovery.pending, Recovery.status = nil, nil
    return math.max(0.05, S.NextRebirthAt - os.clock())
end

-- Inspect only the validated control and its own direct touch target.
-- Dispatch once. A disabled/decorative wrapper may have an enabled Reach.
local function confirmationTarget(r)
    local wrapper, reach = r.Button, r.Reach
    if not reach or reach == wrapper then
        if enabledButton(wrapper) then return wrapper end
        return
    end
    if enabledButton(wrapper) then
        for _, name in ipairs({"Activated", "MouseButton1Click"}) do
            if S.Mode == "Auto" or name == (S.Mode == "Click" and "MouseButton1Click" or "Activated") then
                local handlers = callbacks(wrapper[name])
                if #handlers > 0 then return wrapper end
            end
        end
    end
    if enabledButton(reach) then return reach end
end

-- The direct Reach layer can cover the free control. Never trust its name
-- alone. Refuse opaque bindings, and distinguish independent actions from
-- an empty touch surface or the exact same action on both layers.
function Recovery.reachBinding(r)
    local child, parent = r.Reach, r.Button
    if not child or child == parent or child.Parent ~= parent or parent.Parent ~= r.Scope
        or not enabledButton(child) or not enabledButton(parent)
        or blockedButton(parent) or blockedButton(child) then return end
    local binding = {child = child, parent = parent, scope = r.Scope, handlers = {}}
    local route = "passive-reach"
    local learned = Recovery.verifiedReach
    local same = learned and learned.child == child and learned.parent == parent and learned.scope == r.Scope
    for _, name in ipairs({"Activated", "MouseButton1Click", "InputBegan", "InputEnded",
        "MouseButton1Down", "MouseButton1Up", "TouchTap"}) do
        local signal = child[name]
        if signal then
            local list, counts = callbacks(signal)
            if counts.foreign > 0 or counts.unreadable > 0 or #list > 1 then return end
            if #list == 1 then
                local fn = list[1].Function
                binding.handlers[name] = fn
                local owners = callbacks(parent[name])
                if #owners ~= 1 or owners[1].Function ~= fn then
                    route = "independent-reach"
                elseif route == "passive-reach" then
                    route = "shared-reach"
                end
            end
        end
        same = same and learned.handlers[name] == binding.handlers[name]
    end
    if route == "passive-reach" and child.BackgroundTransparency ~= 1 then return end
    if same then route = "observed-reach" end
    return binding, route
end

-- A distinct handler needs an actual user activation followed by a reset.
-- Keep one temporary listener. Never store a pointer, a UI path or code in
-- the profile. Replacing the control or its handlers invalidates the match.
function Recovery.clearTouch()
    local touch = Recovery.touch
    Recovery.touch = nil
    if touch and touch.connection then touch.connection:Disconnect() end
end

function Recovery.observeTouch(input, cycle)
    Recovery.clearTouch()
    local check = cycle.check
    if not check or not rebirthActive(S.Epoch) or S.DispatchDepth > 0 or os.clock() < S.DispatchUntil
        or tools.Held or Recovery.down or S.Mode ~= "Auto" then return end
    local records = actionRecords(true)
    local r = records[1]
    if #records ~= 1 or r.Scope ~= resolvePath(POPUP_CONTENT) or r.Scope ~= check.record.Scope
        or r.Button ~= check.button or r.Reach ~= check.record.Reach
        or not r.Reach or passiveCandidate(input) ~= r.Reach then return end
    if menuPercent(progressButton()) ~= 100 then return end
    local ok, binding, route = pcall(Recovery.reachBinding, r)
    if not ok or not binding or route ~= "independent-reach" then return end
    local touch = {cycle = cycle, binding = binding, epoch = S.Epoch}
    local function observed(which)
        if Recovery.touch ~= touch or input ~= which or Recovery.pending ~= cycle
            or S.DispatchDepth > 0 or not rebirthActive(touch.epoch) then return end
        touch.at = os.clock() - S.LogStarted
    end
    S.ObserverCallbacks[observed] = true
    touch.connection = r.Reach.Activated:Connect(observed)
    Recovery.touch = touch
    task.delay(CONFIG.OpenWait, function()
        if Recovery.touch == touch then Recovery.clearTouch() end
    end)
end

function Recovery.finishTouch(cycle, reset)
    local touch = Recovery.touch
    Recovery.clearTouch()
    if touch and touch.cycle == cycle and touch.epoch == S.Epoch and touch.at and tools.RecordEvents
        and reset.observedAt >= touch.at and reset.observedAt - touch.at <= 1.5 then
        Recovery.verifiedReach = touch.binding
        interaction("rebirth.reach_verified", {attempt = cycle.id, target = "Rebirth/Reach"})
    end
    cycle.needsTouch = nil
end

-- A visible bubble can be measured even when the menu or another action
-- owns the input. Only buttonCenter below authorizes input planning.
function Recovery.screenCenter(button)
    local service, camera = game:GetService("GuiService"), workspace.CurrentCamera
    if not camera then return nil, nil, "input-busy" end
    local pos, size, inset = button.AbsolutePosition, button.AbsoluteSize, service:GetGuiInset()
    -- AbsolutePosition, InputObject.Position and GetGuiObjectsAtPosition
    -- share GUI coordinates. Only physical pointer APIs need the screen inset.
    local guiPoint = Vector2.new(math.floor(pos.X + size.X / 2), math.floor(pos.Y + size.Y / 2))
    local point = guiPoint + inset
    if size.X <= 0 or size.Y <= 0 or point.X < 0 or point.Y < 0
        or point.X >= camera.ViewportSize.X or point.Y >= camera.ViewportSize.Y then
        return nil, nil, "off-screen"
    end
    return point, camera, nil, guiPoint
end

function Recovery.buttonCenter(button)
    if game:GetService("GuiService").MenuIsOpen or UIS:GetFocusedTextBox() or tools.Held or Recovery.down then
        return nil, nil, "input-busy"
    end
    return Recovery.screenCenter(button)
end

function Recovery.pointerPlan(point, camera, previous)
    local ok, user = pcall(function()
        local vu = game:GetService("VirtualUser")
        if type(vu.ClickButton1) == "function" then return vu end
    end)
    local click = ok and user and {event = "VirtualUser.ClickButton1", user = user,
        point = point, camera = camera.CFrame}
    if click and previous ~= click.event then return click end
    local created, input = pcall(function()
        local device = UIS:CreateVirtualInput()
        if type(device.SendMouseButton) == "function" then return device end
    end)
    if created and input then
        return {event = "VirtualInput.SendMouseButton", input = input, point = point}
    end
    if click then return click end
    return nil, "input-unavailable"
end

-- Hit-test the original button center, even if a Reach child exists. A
-- hidden/non-covering child must not veto the verified parent hit.
function Recovery.tapPlan(r, button, previous, attempt)
    if r.Scope ~= resolvePath(POPUP_CONTENT) then return nil, "noncanonical-popup" end
    local point, camera, why, guiPoint = Recovery.buttonCenter(button)
    if not point then return nil, why end
    local hit, reason = passiveCandidate({Position = guiPoint})
    if hit and hit == r.Reach and hit ~= button and button == r.Button then
        local binding, route = Recovery.reachBinding(r)
        if not binding then return nil, "reach-blocked" end
        if route == "independent-reach" then return nil, "reach-unverified" end
        attempt.tapRoute = route
    elseif hit ~= button then
        return nil, reason or "different-hit"
    end
    attempt.tapTarget = hit == r.Reach and "Rebirth/Reach" or "Rebirth"
    return Recovery.pointerPlan(point, camera, previous)
end

function Recovery.releaseInput()
    local tap = Recovery.down
    if not tap then return true end
    for _ = 1, 2 do
        local ok, result = pcall(function()
            if tap.touch then return tap.input:SendTouch(tap.touch, Enum.UserInputState.End, tap.point) end
            return tap.input:SendMouseButton(tap.point, Enum.UserInputType.MouseButton1, false, 0)
        end)
        if ok and result ~= false then Recovery.down = nil; return true end
    end
    return false
end

function Recovery.tap(tap)
    if tap.user then
        local ok, result = pcall(function() return tap.user:ClickButton1(tap.point, tap.camera) end)
        return ok and result ~= false
    end
    Recovery.down = tap
    if tap.touch then
        local ok, result = pcall(function()
            return tap.input:SendTouch(tap.touch, Enum.UserInputState.Begin, tap.point)
        end)
        if not ok or result == false then
            if Recovery.down == tap then Recovery.down = nil end
            return false
        end
        -- A tap ends on the same finger and point. Stop can release it first.
        task.wait()
        return Recovery.down ~= tap or Recovery.releaseInput()
    end
    local ok, result = pcall(function()
        return tap.input:SendMouseButton(tap.point, Enum.UserInputType.MouseButton1, true, 0)
    end)
    return Recovery.releaseInput() and ok and result ~= false
end

-- In Samurai the expiring x2/x3 bubble has a blank TextButton. Its label
-- may be a sibling or an image. Never search the rest of the HUD for "x2".
do
    local POLL, RETRY, MAX_TRIES = .05, .15, 2
    local WINDOW, QUICK = 1.5, .45
    local bubble, pending
    local stats = S.Rush
    -- Sectors are telemetry only. Never generate a tap from a sector.
    local sectors = {"E", "SE", "S", "SW", "W", "NW", "N", "NE"}
    local function direction(point, camera)
        local origin, reference = camera.ViewportSize * .5, "viewport"
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if root then
            local ok, projected, onScreen = pcall(function()
                return camera:WorldToViewportPoint(root.Position)
            end)
            if ok and onScreen and projected then origin, reference = projected, "character" end
        end
        local dx, dy = point.X - origin.X, point.Y - origin.Y
        if dx == 0 and dy == 0 then return "unknown", reference end
        local angle = (math.atan2 or math.atan)(dy, dx)
        return sectors[math.floor(angle * 4 / math.pi + .5) % 8 + 1], reference
    end
    local function clear()
        if bubble then bubble.closed = true end
        pending = nil
        for key in pairs(stats) do stats[key] = nil end
        stats.detected, stats.attempts, stats.bubbles, stats.confirmed, stats.unconfirmed = 0, 0, 0, 0, 0
        stats.x2, stats.x3, stats.unknown, stats.quickDismissals = 0, 0, 0, 0
        stats.inputBegan, stats.activated = 0, 0
        stats.directions = {unknown = {detected=0, confirmed=0, unconfirmed=0}}
        for _, name in ipairs(sectors) do
            stats.directions[name] = {detected=0, confirmed=0, unconfirmed=0}
        end
        stats.status, stats.rewardConfirmed = "waiting", false
    end
    clear()
    Actions.clearRush = clear
    function Actions.rushSummary(short)
        local total = "Đã nhận " .. stats.confirmed
        if short then
            if stats.confirmed == 0 and stats.detected > 0 then return total .. " · thử " .. stats.bubbles end
            return total .. (stats.confirmationRate and string.format(" · %.1f%%", stats.confirmationRate) or " · x2/x3")
        end
        return total .. " · x2 " .. stats.x2 .. " · x3 " .. stats.x3
            .. (stats.unknown > 0 and " · chưa rõ hệ số " .. stats.unknown or "")
    end
    local blockLabels = {
        ["own-ui"]="Hub che nút", ["different-hit"]="Nút khác che", ["non-button-overlay"]="Lớp che",
        ["no-button"]="Không trúng nút", ["disabled"]="Nút chưa sẵn sàng",
        ["input-unavailable"]="Thiếu thao tác", ["input-error"]="Gửi lỗi",
        ["input-busy"]="Đang nhập", ["busy"]="Đang bận", ["rebirth"]="Chờ Rebirth",
        ["blocked"]="Nút không hợp lệ", ["off-screen"]="Ngoài màn hình",
        ["sensitive-input"]="Vùng nhập", ["unavailable"]="Lỗi kiểm tra"
    }
    function Actions.rushInputSummary()
        local detail = stats.lastBlock and (blockLabels[stats.lastBlock] or stats.lastBlock)
        return "Chạm " .. stats.inputBegan .. " · Kích hoạt " .. stats.activated
            .. (detail and " · " .. detail or "")
    end
    local function blocked(reason)
        stats.status, stats.lastBlock = reason, reason
        if bubble and not bubble.closed and bubble.block ~= reason then
            bubble.block = reason
            interaction("rush.blocked", {bubble=bubble.id, reason=reason, tries=bubble.tries})
        end
    end
    function Actions.rushReport()
        local result = serializable(stats)
        if not S.AutoRush then result.status = "off" end
        result.pending = pending ~= nil and S.AutoRush
        return result
    end
    local receipts = {
        collected=true, claimed=true, received=true, granted=true, activated=true,
        ["đã nhận"]=true, ["Đã nhận"]=true,
    }
    local function receipt(label)
        local text = clean(label):gsub("×", "x"):gsub("%s+", " "):gsub("[!%.]+$", "")
        local value, verb = text:match("^x([23]) (.+)$")
        if not value then verb, value = text:match("^(.+) x([23])$") end
        if value and receipts[verb] then return value end
        if text == "collected" or text == "claimed" or text == "đã nhận" or text == "Đã nhận" then
            return "unknown"
        end
    end
    -- Capture only a small vocabulary, never raw GUI text or player data.
    local function feedback(screen, rush, hit)
        local signals = {}
        for _, node in ipairs(screen:GetDescendants()) do
            if node:IsA("TextLabel") and visible(node) and not sensitiveUI(node) then
                local value = receipt(node.Text)
                if value then signals["label-" .. value] = value end
            end
        end
        for index, node in ipairs({screen, rush, hit}) do
            if node == screen or node:IsDescendantOf(screen) then
                for _, name in ipairs({"Collected", "Claimed", "RewardGranted"}) do
                    if node:GetAttribute(name) == true then signals[index .. name] = "unknown" end
                end
            end
        end
        return signals
    end
    local function finish(reason, multiplier, signal)
        local b = pending
        if not b then return end
        pending, b.closed = nil, true
        local confirmed = reason == "confirmed"
        if confirmed then
            stats.confirmed = stats.confirmed + 1
            local key = multiplier and ("x" .. multiplier) or "unknown"
            stats[key] = stats[key] + 1
            stats.multiplier = multiplier
        else
            stats.unconfirmed = stats.unconfirmed + 1
            if b.quick then stats.quickDismissals = stats.quickDismissals + 1 end
        end
        local counts = stats.directions[b.direction]
        local outcome = confirmed and "confirmed" or "unconfirmed"
        counts[outcome] = counts[outcome] + 1
        stats.confirmationRate = 100 * stats.confirmed / (stats.confirmed + stats.unconfirmed)
        stats.lastResult, stats.rewardConfirmed, stats.lastSignal = reason, confirmed, signal
        stats.lastDelayMs = math.floor((os.clock() - b.first) * 1000 + .5)
        stats.lastHideMs = b.hideMs
        interaction("rush.result", {bubble=b.id, direction=b.direction, tries=b.tries, result=reason, signal=signal,
            multiplier=multiplier or b.multiplier, rewardConfirmed=confirmed, delayMs=stats.lastDelayMs,
            hideMs=b.hideMs, confirmed=stats.confirmed, block=b.block, method=b.method,
            inputBegan=b.began == true, activated=b.activated == true})
    end
    local function observe(now, hit)
        local b = pending
        if not b then return end
        if b.tries == 0 then
            if hit ~= b.hit then finish(b.began and "manual-input" or "not-tapped") end
            return
        end
        if now > b.deadline then finish(b.quick and "quick-hide" or "unconfirmed"); return end
        if hit and (hit ~= b.hit or b.hidden) then finish("replaced"); return end
        if not hit and not b.hidden then
            b.hidden, b.quick = true, b.sent and now - b.lastTap <= QUICK
            b.hideMs = math.floor((now - b.lastTap)*1000 + .5)
        end
        if not b.sent or oneChild(playerGui, "SamuraiStationRush") ~= b.screen then return end
        if b.screen:FindFirstChild("Rush") and oneChild(b.screen, "Rush") ~= b.rush then
            finish("replaced")
            return
        end
        local signal, value
        -- A previous x2 receipt can still be visible when the next x2
        -- is tapped. Require an observed gap before accepting it again.
        local current = feedback(b.screen, b.rush, b.hit)
        for id in pairs(b.baseline) do
            if not current[id] then b.baseline[id] = nil end
        end
        for id, n in pairs(current) do
            if not b.baseline[id] then
                if n ~= "unknown" then
                    if (b.multiplier and n ~= b.multiplier) or (value and n ~= value) then
                        finish("conflict")
                        return
                    end
                    value = n
                end
                signal = id:sub(1, 6) == "label-" and "rush-label" or "rush-attribute"
            end
        end
        if signal then finish("confirmed", value or b.multiplier, signal) end
    end
    -- Watch only this path. A replacement invalidates all bindings below it.
    -- Polling independently repairs missing notifications and renamed controls.
    local connections, boundScreen, boundRush, boundHit = {}
    local wake
    local function unbind()
        for _, connection in ipairs(connections) do connection:Disconnect() end
        connections, boundScreen, boundRush, boundHit = {}, nil, nil, nil
    end
    local function bind(screen, rush, hit)
        if #connections > 0 and screen == boundScreen and rush == boundRush and hit == boundHit then return end
        unbind()
        local epoch = S.RushEpoch
        local function changed()
            if epoch == S.RushEpoch then wake() end
        end
        local function children(parent, name)
            local function onChild(child)
                if child.Name == name then changed() end
            end
            table.insert(connections, parent.ChildAdded:Connect(onChild))
            table.insert(connections, parent.ChildRemoved:Connect(onChild))
        end
        local function properties(node, names)
            for _, name in ipairs(names) do
                table.insert(connections, node:GetPropertyChangedSignal(name):Connect(changed))
            end
        end
        children(playerGui, "SamuraiStationRush")
        if screen then
            properties(screen, {"Enabled"})
            children(screen, "Rush")
        end
        if rush then
            children(rush, "Hit")
            if rush:IsA("GuiObject") then properties(rush, {"Visible", "Position"}) end
        end
        if hit then
            properties(hit, {"Visible", "Position", "Active", "Text"})
            -- These are observations on the exact Hit. Neither an input
            -- signal nor a timer disappearing is a reward acknowledgement.
            local function received(kind, input)
                if epoch ~= S.RushEpoch or boundHit ~= hit or not S.AutoRush or not S.Running then return end
                if kind == "inputBegan" and (not input or (input.UserInputType ~= Enum.UserInputType.Touch
                    and input.UserInputType ~= Enum.UserInputType.MouseButton1)) then return end
                local b = bubble or pending
                if not b or b.hit ~= hit then return end
                stats[kind] = stats[kind] + 1
                if kind == "inputBegan" then b.began = true else b.activated = true end
                interaction("rush.input", {bubble=b.id, event=kind, method=b.method,
                    inputType=input and safeText(input.UserInputType, 48) or nil})
            end
            table.insert(connections, hit.InputBegan:Connect(function(input) received("inputBegan", input) end))
            table.insert(connections, hit.Activated:Connect(function(input) received("activated", input) end))
        end
        boundScreen, boundRush, boundHit = screen, rush, hit
    end
    local function target(watch)
        local screen = playerGui:FindFirstChild("SamuraiStationRush") and oneChild(playerGui, "SamuraiStationRush")
        if screen and not screen:IsA("ScreenGui") then screen = nil end
        local rush = screen and oneChild(screen, "Rush")
        local hit = rush and oneChild(rush, "Hit")
        if hit and not hit:IsA("TextButton") then hit = nil end
        -- Missing signal support must not prevent the fallback scan.
        if watch and not pcall(bind, screen, rush, hit) then unbind() end
        if hit and visible(hit) then return hit, rush end
    end
    local function safeLabel(rush, hit)
        local nodes = rush:GetDescendants()
        table.insert(nodes, rush)
        local multiplier
        for _, node in ipairs(nodes) do
            if node:IsA("TextBox") or excludedNode(node) then return false end
            if visible(node) then
                if node ~= hit and node ~= rush and node:IsA("GuiButton") then return false end
                local label = isText(node) and clean(node.Text):gsub("×", "x") or ""
                local value = label:match("^x%s*(%d+)$") or label:match("^(%d+)%s*x$")
                if value then
                    if value ~= "2" and value ~= "3" or multiplier and value ~= multiplier then return false end
                    multiplier = value
                end
                local text = clean(node.Name) .. " " .. label
                for _, word in ipairs({"robux", "r$", "price", "cost", "buy", "purchase", "store",
                    "premium", "gamepass", "shop", "paid", "skip", "subscribe", "\u{e002}"}) do
                    if text:find(word, 1, true) then return false end
                end
            end
        end
        return true, multiplier
    end
    local function busy(now)
        -- DispatchUntil protects the opener recorder for 3 s. Repeated
        -- 2 s resets can keep it set permanently. Respect the actual
        -- input hold and popup, then allow Rush while Auto Fight settles.
        if ((S.RebirthBusy or Recovery.pending) and not (Recovery.pending and Recovery.pending.resetAt))
            or Recovery.opening or popupPending(nil) then return "rebirth" end
        if tools.Held or tools.AfkBusy or now < (tools.InputPauseUntil or 0)
            or tools.AfkReleasedAt and now - tools.AfkReleasedAt < CONFIG.InputSettle
            or Recovery.down or S.RespawnBusy or S.Learning or S.Observation
            or S.Guidance and not S.Guidance.Enabled or S.DispatchDepth > 0 or dragInput then
            return "busy"
        end
    end
    local function rushPlan(point, guiPoint, camera, previous)
        -- Prefer touch on devices that support it. Older clients may not
        -- expose VirtualInput, SendTouch or configurable ScreenInsets.
        if UIS.TouchEnabled and previous ~= "VirtualInput.SendTouch" then
            local ok, input = pcall(function()
                local device = UIS:CreateVirtualInput()
                if type(device.SendTouch) ~= "function" then return end
                local configured = pcall(function()
                    device.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
                end)
                local useGUI = configured and device.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets
                return {event="VirtualInput.SendTouch", input=device, touch=1, point=useGUI and guiPoint or point}
            end)
            if ok and input then return input end
        end
        return Recovery.pointerPlan(point, camera, previous)
    end
    local function detect(now, hit, rush, point, camera, multiplier)
        -- The same Hit may be recycled without a hidden frame. Ignore small
        -- animation steps, but a jump by a button width starts a new budget.
        local b = bubble
        if b and not b.hidden and b.hit == hit and b.rush == rush and b.screen == rush.Parent
            and (point - b.previous).Magnitude < math.max(24, hit.AbsoluteSize.X)
            and not (multiplier and b.multiplier and multiplier ~= b.multiplier) then
            b.previous = point
            return b
        end
        finish("replaced")
        local sector, reference = direction(point, camera)
        stats.detected = stats.detected + 1
        stats.lastBlock, stats.lastMethod = nil, nil
        stats.direction, stats.directionOrigin = sector, reference
        local counts = stats.directions[sector]
        counts.detected = counts.detected + 1
        stats.lastResult, stats.lastSignal, stats.lastDelayMs, stats.lastHideMs = nil, nil, nil, nil
        stats.rewardConfirmed, stats.multiplier = false, multiplier
        b = {id=stats.detected, screen=rush.Parent, rush=rush, hit=hit, previous=point,
            direction=sector, first=now, multiplier=multiplier, tries=0}
        bubble, pending = b, b
        interaction("rush.detect", {bubble=b.id, direction=sector, origin=reference, multiplier=multiplier})
        return b
    end
    local function poll(epoch)
        if Recovery.down and Recovery.down.rush then Recovery.releaseInput() end
        local hit, rush = target(true)
        local now = os.clock()
        if not hit then
            observe(now, nil)
            bubble, stats.status = nil, pending and "checking" or "waiting"
            return
        end
        local point, camera, why, guiPoint = Recovery.screenCenter(hit)
        if not point then observe(now, hit); blocked(why); return end
        local safe, multiplier = safeLabel(rush, hit)
        if not safe then observe(now, hit); blocked("blocked"); return end
        local b = detect(now, hit, rush, point, camera, multiplier)
        observe(now, hit)
        if b.closed or b.tries >= MAX_TRIES then stats.status = "wait-change"; return end
        if b.lastTap and now < b.lastTap + RETRY then return end
        if not enabledButton(hit) then blocked("disabled"); return end
        local pause = busy(now)
        if pause then blocked(pause); return end
        local center, _, reason, currentGUI = Recovery.buttonCenter(hit)
        if not center then blocked(reason); return end
        if (point - center).Magnitude > 0 or (guiPoint - currentGUI).Magnitude > 0 then
            blocked("moving"); return
        end
        local atCenter, blocker = passiveCandidate({Position=guiPoint}, true)
        if atCenter ~= hit then blocked(blocker or "different-hit"); return end
        local tap, failure = rushPlan(point, guiPoint, camera, b.method)
        if not tap then blocked(failure); return end
        if not S.Running or not S.AutoRush or S.RushEpoch ~= epoch or pending ~= b
            or target() ~= hit or not enabledButton(hit) or busy(os.clock()) then return end
        if b.tries == 0 then
            b.baseline = feedback(b.screen, rush, hit)
            b.first, b.multiplier = now, multiplier
            stats.bubbles = stats.bubbles + 1
        end
        b.lastTap, b.deadline = now, now + WINDOW
        b.tries, b.method = b.tries + 1, tap.event
        stats.attempts, stats.multiplier = stats.attempts + 1, b.multiplier
        b.block, stats.lastBlock, stats.lastMethod = nil, nil, tap.event
        S.RushPoint, S.RushUntil = guiPoint, now + .25
        tap.rush = true
        local sent = Recovery.tap(tap)
        if not S.Running or epoch ~= S.RushEpoch or pending ~= b then return end
        b.sent = sent or b.sent
        if sent then stats.status = "dispatched" else blocked("input-error") end
        stats.lastStatus = stats.status
        interaction("rush.tap", {attempt=stats.attempts, bubble=b.id, direction=b.direction,
            try=b.tries, multiplier=multiplier, method=tap.event, status=stats.status, rewardConfirmed=false})
        observe(os.clock(), target())
        if b.tries < MAX_TRIES and pending == b then
            task.delay(RETRY, function()
                if epoch == S.RushEpoch and pending == b then wake() end
            end)
        end
    end
    -- Serialize signals, retries and the watchdog. Re-read the current target
    -- after the game's GUI updates, never retain a click coordinate in a job.
    local queued, polling
    local function check(epoch)
        if polling or not S.Running or not S.AutoRush or S.RushEpoch ~= epoch then return end
        polling = true
        local ok = pcall(poll, epoch)
        polling = false
        if not ok and epoch == S.RushEpoch then
            if stats.status ~= "unavailable" then logEvent("rush.error", {reason="unavailable"}) end
            blocked("unavailable")
        end
    end
    wake = function()
        local epoch = S.RushEpoch
        if queued == epoch or not S.AutoRush then return end
        queued = epoch
        task.defer(function()
            if queued ~= epoch then return end
            queued = nil
            check(epoch)
        end)
    end
    function Actions.setRush(value)
        if S.AutoRush == value then return end
        S.AutoRush, S.RushEpoch = value, S.RushEpoch + 1
        queued = nil
        if not value then
            unbind()
            if Recovery.down and Recovery.down.rush then Recovery.releaseInput() end
            finish("cancelled")
            bubble = nil
        end
        stats.status = value and "waiting" or "off"
        logEvent("toggle.rush", {enabled=value})
        if value then
            local epoch = S.RushEpoch
            task.spawn(function()
                while S.Running and S.AutoRush and epoch == S.RushEpoch do
                    check(epoch)
                    task.wait(POLL)
                end
            end)
        end
    end
end

-- Gate only dispatch, never the reset listener. Even a busy input can
-- coincide with a valid badge drop lasting less than one polling interval.
function Recovery.inputReady(now)
    local reason, speed
    if tools.Held or tools.AfkBusy or (tools.AfkReleasedAt and now - tools.AfkReleasedAt < CONFIG.InputSettle) then
        reason = "anti-afk"
    elseif (tools.AutoRelocate and tools.RelocateReport().phase == "returning")
        or (tools.RelocateReleasedAt and now - tools.RelocateReleasedAt < CONFIG.InputSettle) then
        reason = "relocate"
    else
        local model = player.Character
        local root = model and model:FindFirstChild("HumanoidRootPart")
        local velocity = root and root.AssemblyLinearVelocity
        speed = velocity and velocity.Magnitude
        if speed and speed > CONFIG.StillSpeed then reason = "moving" end
    end
    local wait = Recovery.deferred
    if reason then
        if not wait or wait.reason ~= reason then
            wait = {reason = reason, since = wait and wait.since or now}
            Recovery.deferred = wait
            interaction("rebirth.deferred", {blockedBy = reason, speed = speed, retry = Recovery.pending ~= nil})
        end
        wait.stillAt = nil
        return false
    end
    if wait and wait.reason == "moving" then
        wait.stillAt = wait.stillAt or now
        if now + 1e-6 < wait.stillAt + CONFIG.InputSettle then return false end
    end
    return true
end

-- Every send shares the reset watcher. Arm it before a callback or a
-- simulated click can update the badge, even during the same frame.
function Recovery.submit(epoch, cycle, r, button, current, required, source, path)
    local attempt = {percent = 100, current = current, required = required, auto = cycle.before or "unknown", source = source,
        target = button == r.Reach and "Rebirth/Reach" or "Rebirth", event = S.Mode,
        result = "dispatching", at = os.clock() - S.LogStarted, retryOf = cycle.id, previousEvent = cycle.lastEvent}
    local preferred, tap
    if cycle.id and S.Mode == "Auto" then
        preferred = cycle.lastCallback == "Activated" and "MouseButton1Click" or "Activated"
        local inspected, handlers = pcall(callbacks, button[preferred])
        local alternate = inspected and #handlers > 0 and (preferred ~= "Activated" or S.LastInput ~= nil)
        attempt.alternateAvailable = alternate
        -- Give both supported callbacks a chance before a native click.
        -- If only one exists, try the click on the first eligible retry.
        if cycle.callbacksSinceTap >= 2 or (cycle.callbacksSinceTap == 1 and not alternate) then
            local ok, plan, reason = pcall(Recovery.tapPlan, r, button, cycle.lastTap, attempt)
            if ok then tap = plan end
            attempt.tapStatus = tap and "hit-verified" or reason or "input-check-failed"
            if attempt.tapStatus == "reach-unverified" then
                -- No new dispatch. Keep the old reset watcher and recheck
                -- layout in case the overlay moves away on its own.
                if not cycle.needsTouch then
                    cycle.needsTouch = true
                    if S.RebirthAttempt then S.RebirthAttempt.tapStatus = attempt.tapStatus end
                    Recovery.wait(attempt.tapStatus, "Bật Record events rồi chạm Rebirth miễn phí một lần để xác nhận vùng chạm.")
                end
                return false, "wait-touch"
            end
        end
        if not alternate then preferred = cycle.lastCallback end
    end
    local function dispatched(id, event)
        cycle.lastEvent = event
        if tap then
            cycle.lastTap, cycle.callbacksSinceTap = event, 0
        else
            cycle.lastCallback, cycle.callbacksSinceTap = event, (cycle.callbacksSinceTap or 0) + 1
        end
        cycle.sentAt = os.clock()
        -- A callback may yield, fail or receive no reply. Never keep
        -- other features paused for the whole response window.
        tools.InputPauseUntil = cycle.sentAt + CONFIG.InputHold
        if Recovery.deferred then
            attempt.blockedBy = Recovery.deferred.reason
            attempt.deferredSeconds = cycle.sentAt - Recovery.deferred.since
            Recovery.deferred = nil
        end
        S.NextRebirthAt = cycle.sentAt + CONFIG.RebirthMinGap
        S.Attempts = S.Attempts + 1
        cycle.id = S.Attempts
        Recovery.clearTouch()
        cycle.needsTouch = nil
        -- Limit the busy loop per cycle. Timeouts belong to each send.
        cycle.deadline = cycle.sentAt + CONFIG.RebirthWait
        cycle.busyUntil = cycle.busyUntil or cycle.deadline
        Recovery.pending, Recovery.status = cycle, nil
        S.RebirthAttempt, S.RebirthFight = attempt, nil
        cycle.sends = (cycle.sends or 0) + 1
        local delays = CONFIG.RebirthRetryDelays
        attempt.retryDelaySeconds = delays[math.min(cycle.sends, #delays)]
        attempt.retryCount = cycle.sends - 1
        cycle.record = r
        cycle.readReset = watchReset(epoch, cycle)
        attempt.attempt, attempt.dispatchId, attempt.event, attempt.result = S.Attempts, id, event, "waiting-reset"
        interaction("rebirth.attempt", attempt)
    end
    local sent, detail
    if tap then
        if not rebirthActive(epoch) or Recovery.pending ~= cycle or not enabledButton(button)
            or cycle.readReset(epoch) then return end
        S.DispatchSerial = S.DispatchSerial + 1
        dispatched(S.DispatchSerial, tap.event)
        S.DispatchUntil = os.clock() + CONFIG.OpenWait
        S.DispatchDepth = S.DispatchDepth + 1
        local accepted = Recovery.tap(tap)
        S.DispatchDepth = math.max(0, S.DispatchDepth - 1)
        -- Even an input error can follow a delivered click. Keep watching
        -- for a reset and never fall through to a callback in this attempt.
        if not accepted then
            attempt.tapStatus = Recovery.down and "release-failed" or "input-error"
            interaction("rebirth.input_error", {attempt = cycle.id, event = tap.event, reason = attempt.tapStatus})
        end
        sent = true
    else
        sent, detail = press(button, S.Mode, S.LastInput, preferred, epoch, "rebirth", nil, dispatched)
    end
    if not rebirthActive(epoch) then return end
    if not sent then
        if not cycle.id then
            S.RebirthAttempt = attempt
            S.RebirthGate.reason, attempt.result, attempt.detail = "not-dispatched", "not-dispatched", detail
        end
        report(detail)
        return
    end
    if Recovery.pending ~= cycle then return end
    -- Only a normally returned action on this popup can rearm a retry.
    -- The two-second minimum applies to new cycles, not rejected sends.
    local returnedAt = os.clock()
    cycle.check = {record = r, button = button, path = path,
        retryAt = returnedAt + attempt.retryDelaySeconds}
    cycle.deadline = returnedAt + CONFIG.RebirthWait
    if not attempt.retryOf then
        tools.Telegram.Notify("Đã bấm Rebirth ở 100%. Chưa xác nhận kết quả.")
        report("Đã bấm Rebirth. Chờ tiến độ đặt lại.")
    else
        report("Đã thử lại Rebirth lần " .. attempt.retryCount .. ". Chờ tiến độ đặt lại.")
    end
    return true
end

function Recovery.recheck(epoch, cycle, now)
    local check = cycle.check
    if now + 1e-6 < check.retryAt - CONFIG.RetryValidation then return end
    if check.readyAt and now + 1e-6 >= check.readyAt then
        -- A response scheduled for this same frame wins over another send.
        -- Recheck cancellation, the reset and all UI evidence after yielding.
        task.wait()
        if not rebirthActive(epoch) or Recovery.pending ~= cycle or cycle.check ~= check then return end
        if cycle.readReset(epoch) then return true end
        now = os.clock()
    end
    if not Recovery.inputReady(now) then
        check.readyAt = nil
        return
    end
    local pointer = S.LastInput and S.LastInput.UserInputState
    if pointer and (pointer == Enum.UserInputState.Begin or pointer == Enum.UserInputState.Change) then
        check.readyAt = nil
        return
    end
    local records = actionRecords(true)
    local r = records[1]
    local original = check.record
    if #records ~= 1 or r.Scope ~= original.Scope
        or r.Button ~= original.Button or r.Reach ~= original.Reach
        or resolvePath(check.path) ~= check.button or blockedButton(check.button) then
        cycle.check = nil
        return
    end
    -- The game can briefly disable its button while processing a request.
    -- Never switch targets, and validate again once the button is ready.
    if confirmationTarget(r) ~= check.button then check.readyAt = nil; return end
    local percent, _, label = menuPercent(progressButton(), cycle.label)
    if percent ~= 100 or label ~= cycle.label then
        cycle.check = nil
        return
    end
    -- An Auto Fight transition alone neither confirms Rebirth nor cancels
    -- the loop. Require two stable samples and keep the pre-popup state.
    local fight, fightButton = Respawn.readFight()
    if not check.readyAt or check.fight ~= fight or check.fightButton ~= fightButton then
        check.fight, check.fightButton = fight, fightButton
        check.readyAt = math.max(check.retryAt, now + CONFIG.RetryValidation)
        return
    end
    if now + 1e-6 < check.readyAt or not rebirthActive(epoch) or Recovery.pending ~= cycle then return end
    cycle.check = nil
    -- A rebuild observed before this send cannot confirm this send later.
    cycle.fightButton = fightButton or cycle.fightButton
    local current, required = logLevel(r)
    local sent, why = Recovery.submit(epoch, cycle, r, check.button, current, required, "stalled-popup", check.path)
    if why == "wait-touch" and Recovery.pending == cycle then
        check.readyAt, check.retryAt = nil, now + 1
        cycle.check = check
    end
    return sent
end

local function tickRebirth(epoch)
    if Recovery.retryAt then
        if os.clock() < Recovery.retryAt then return 0.25 end
        Recovery.retryAt, Recovery.status = nil, nil
    end
    if Recovery.pending then return afterRebirth(epoch, Recovery.pending) end
    if os.clock() < S.NextRebirthAt then return S.NextRebirthAt - os.clock() end
    -- Poll just the icon while the meter is filling. Panel discovery and
    -- optional Level diagnostics are unnecessary until a full badge appears.
    local badge, label, captured = openingGate(epoch)
    local gate = S.RebirthGate
    if not badge then
        Recovery.deferred = nil
        if gate.reason ~= "badge-incomplete" then report("Chờ Rebirth 100% (" .. gate.reason .. ").") end
        S.OpenSnapshot = nil
        return 0.25
    end
    local records, problem = actionRecords(false)
    if #records > 1 or (problem and problem ~= "missing-panel") then
        S.OpenSnapshot = nil
        gate.reason = problem or "ambiguous-popup"
        S.LastPopup = gate.reason
        report("Chờ một nút Rebirth miễn phí duy nhất.")
        return
    end
    local candidate = records[1]
    local opened = candidate and visible(candidate.Button)
    if captured and (not opened or candidate.Scope ~= S.OpenSnapshot.scope
        or candidate.Button ~= S.OpenSnapshot.action) then
        S.OpenSnapshot, Recovery.deferred = nil, nil
        return 0.25
    end
    S.LastPopup = opened and "visible-action" or "closed"
    S.RebirthBusy, S.RebirthFight = true, nil
    local pending = S.OpenSnapshot
    local key = candidate and objectPathKey(candidate.Button)
    if pending and (pending.epoch ~= epoch or not key or (pending.key and pending.key ~= key)
        or os.clock() > pending.expires or not opened) then
        S.OpenSnapshot, pending = nil, nil
    end
    local before = pending and pending.before or Actions.fightBeforeMove or Respawn.readFight()
    Recovery.opening = true
    local r = ensureOpen(epoch, {epoch = epoch, key = key, before = before, badge = badge, label = label})
    Recovery.opening = nil
    if not r or not rebirthActive(epoch) then return end
    S.OpenFailures = 0
    -- A delayed popup must not spend a badge that is no longer full.
    local percent, conflict, liveLabel = menuPercent(progressButton(), label)
    if percent ~= 100 then
        gate.percent, gate.reason = percent, conflict or "badge-incomplete"
        S.OpenSnapshot = nil
        return 0.25
    end
    if not Recovery.inputReady(os.clock()) then
        -- A walk can exceed the open timeout. Renew only while the same
        -- popup and original label are revalidated at 100% on each poll.
        local snap = S.OpenSnapshot
        if snap and snap.badge == badge and snap.label == liveLabel
            and (not snap.action or (snap.scope == r.Scope and snap.action == r.Button)) then
            snap.scope, snap.action = r.Scope, r.Button
            snap.expires = os.clock() + CONFIG.OpenWait + CONFIG.RebirthRescan + 1
        end
        return 0.05
    end
    local button = confirmationTarget(r)
    local path = objectPath(button)
    if not button or resolvePath(path) ~= button then
        gate.reason = "action-disabled"
        report("Chưa xác định được duy nhất nút Rebirth miễn phí.")
        return
    end
    local current, required = logLevel(r)
    gate.current, gate.required = current, required
    S.OpenSnapshot = nil
    local fight, fightButton = Respawn.readFight()
    local cycle = {before = before or fight, fightButton = fightButton, label = liveLabel}
    if not Recovery.submit(epoch, cycle, r, button, current, required, gate.reason, path) then return end
    return afterRebirth(epoch, cycle)
end

-- Egg automation uses the visible Open 3 control only. No prices or remotes are inferred.
local function exactOwnedLabel(buttonObject, expected)
    local nodes = buttonObject:GetDescendants()
    table.insert(nodes, buttonObject)
    for _, node in ipairs(nodes) do
        if isText(node) and nearestButton(node) == buttonObject and clean(node.Text) == expected then return true end
    end
    return false
end
local function eggTargetAllowed(buttonObject)
    if not buttonObject or not buttonObject:IsA("GuiButton") or not enabledButton(buttonObject)
        or ownedUI(buttonObject) or not exactOwnedLabel(buttonObject, "open 3") or sensitiveUI(buttonObject) then return false end
    local metadata = buttonMetadata(buttonObject)
    if not metadata then return false end
    local ownedText = (tostring(buttonObject.Name) .. " " .. metadata.label):lower()
    for _, term in ipairs({"robux", "r$", "luck", "gamepass", "premium", "auto"}) do
        if ownedText:find(term, 1, true) then return false end
    end
    return true
end
local function eggPopupScope(buttonObject)
    local scope = buttonObject.Parent
    for _ = 1, 3 do
        if not scope or scope == playerGui or scope:IsA("ScreenGui") then break end
        local titleFound, oneFound = false, false
        for _, node in ipairs(scope:GetDescendants()) do
            if not ownedUI(node) and visible(node) then
                if node:IsA("TextLabel") and clean(node.Text):match("%f[%a]egg%f[%A]") then titleFound = true end
                if node:IsA("GuiButton") and node ~= buttonObject and exactOwnedLabel(node, "open 1") then oneFound = true end
            end
        end
        if titleFound and oneFound then return scope end
        scope = scope.Parent
    end
end
local function eggCandidates()
    local result, seen = {}, {}
    for _, node in ipairs(playerGui:GetDescendants()) do
        if isText(node) and clean(node.Text) == "open 3" and visible(node) then
            local buttonObject = nearestButton(node)
            if buttonObject and not seen[buttonObject] and eggTargetAllowed(buttonObject) then
                seen[buttonObject] = true
                local scope = eggPopupScope(buttonObject)
                if scope then table.insert(result, {Button = buttonObject, Scope = scope}) end
            end
        end
    end
    return result
end
local function watchEggUI(buttonObject, epoch)
    local token = {}
    S.EggWatch = token
    task.spawn(function()
        local deadline, sawBusy = os.clock() + CONFIG.OpenWait, false
        while S.Running and S.AutoOpenThree and S.EggEpoch == epoch and S.EggWatch == token and os.clock() <= deadline do
            local ready = eggTargetAllowed(buttonObject)
            if not ready and not sawBusy then
                sawBusy = true
                logEvent("egg.ui_changed", {evidence = "button-no-longer-ready", serverHatchConfirmed = false})
            elseif ready and sawBusy then
                S.EggCycles = S.EggCycles + 1
                S.EggStatus = "Button returned ready; server hatch/reward is unconfirmed."
                logEvent("egg.ui_cycle", {cycles = S.EggCycles, evidence = "busy-to-ready-ui-only", serverHatchConfirmed = false})
                return
            end
            task.wait(0.1)
        end
    end)
end
local function tickEgg()
    if not S.Running or not S.AutoOpenThree or S.Learning or S.Observation or os.clock() < S.EggNextAt then return end
    local candidates = eggCandidates()
    if #candidates ~= 1 then
        S.EggStatus = #candidates == 0 and "Waiting for one visible, enabled Open 3 button in an egg popup."
            or "Multiple Open 3 controls are visible; waiting."
        S.EggNextAt = os.clock() + CONFIG.EggInterval
        logEvent("egg.wait", {count = #candidates, reason = S.EggStatus}, "egg.wait")
        return
    end
    local epoch, target = S.EggEpoch, candidates[1].Button
    S.EggNextAt = os.clock() + CONFIG.EggInterval
    local sent, detail = press(target, "Auto", S.LastInput, nil, epoch, "egg-open-three")
    if not S.Running or not S.AutoOpenThree or S.EggEpoch ~= epoch then return end
    if sent then
        S.EggAttempts = S.EggAttempts + 1
        S.EggStatus = "Open 3 callback attempted; waiting for observable UI changes."
        logEvent("egg.attempt", {attempt = S.EggAttempts, event = detail, button = pathText(objectPath(target)), serverHatchConfirmed = false})
        watchEggUI(target, epoch)
    else
        S.EggStatus = safeText(detail)
        S.EggNextAt = os.clock() + CONFIG.EggBackoff
        logEvent("egg.blocked", {reason = S.EggStatus}, "egg.blocked")
    end
end

-- The stall timer runs only while the game's own Auto Fight is ON.
-- Rebirth and Relocate also use the same read-only HUD checks.
do
    local STALL, FIGHT_SPAN, POLL = 60, 180, 0.5
    local RESPAWN_TIMEOUT, FIGHT_TIMEOUT, HUD_SETTLE = 15, 12, 1
    local session = {}
    local actions = {autofight=true, autofighton=true, autofightoff=true}
    local function key(text)
        return (clean(text):gsub("[%s_%-:!%.]", ""))
    end
    local function risky(text)
        for _, word in ipairs({"skip","r$","robux","purchase","buy","premium","gamepass","shop","store",
            "price","cost","friend","party","trade","gift","\238\128\130"}) do
            if text:find(word, 1, true) then return true end
        end
        return false
    end
    local function onScreen(button)
        local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        if not viewport then return true end
        local pos, size = button.AbsolutePosition, button.AbsoluteSize
        local x, y = pos.X + size.X / 2, pos.Y + size.Y / 2
        return size.X > 0 and size.Y > 0 and x >= 0 and y >= 0 and x < viewport.X and y < viewport.Y
    end

    local function hitArea(node)
        local name = key(node.Name)
        return name == "reach" or name == "hitbox" or name == "clickarea"
    end
    local function controlOwner(node)
        local owner = nearestButton(node)
        if owner then
            if hitArea(owner) and owner.Parent:IsA("GuiObject") then return owner.Parent end
            return owner
        end
        -- Labels may be nested under Content while Reach is on the wrapper.
        local wrapper = node.Parent
        for _ = 1, 3 do
            if not wrapper or not wrapper:IsA("GuiObject") then return end
            for _, child in ipairs(wrapper:GetChildren()) do
                if child:IsA("GuiButton") and hitArea(child) then return wrapper end
            end
            wrapper = wrapper.Parent
        end
    end

    -- A visible label and its empty Reach overlay form one control in Samurai.
    -- Only inspect the owner and its own labels, never a neighbouring Buy button.
    local function readControl(owner, view, compact)
        if sensitiveUI(owner) then return end
        local ancestor = owner
        while ancestor and ancestor ~= playerGui do
            if risky(key(ancestor.Name)) then return end
            ancestor = ancestor.Parent
        end
        local state, stateLabel, reach, invalid
        local function examine(node)
            local name = key(node.Name)
            local text = isText(node) and key(node.Text) or ""
            if risky(name) or risky(text) or text:match("^%d[%d,]*[kmbt]?$")
                or text:find("$",1,true) or name:find("currency",1,true) or name:find("coin",1,true)
                or node:IsA("TextBox") then invalid = true end
            if text == "join" or text == "leave" or text == "accept" then invalid = true end
            local value = (text == "on" or text == "autofighton") and "on"
                or (text == "off" or text == "autofightoff") and "off"
            if value then
                if state and state ~= value then invalid = true end
                state, stateLabel = value, node
            end
        end
        examine(owner)
        for _, node in ipairs(owner:GetDescendants()) do
            if node:IsA("GuiObject") and visible(node) then
                if node:IsA("GuiButton") then
                    if hitArea(node) and not reach then reach = node else invalid = true end
                end
                examine(node)
            end
        end
        local target = reach or owner
        if not target:IsA("GuiButton") or not onScreen(target) then return end
        local field = view.auto
        field.count = field.count + 1
        if compact and (not reach or reach.Name ~= "Reach" or reach.Parent ~= owner) then return end
        if invalid or field.count > 1 then return end
        field.state, field.stateLabel = state, stateLabel
        if enabledButton(target) and (compact or not owner:IsA("GuiButton") or enabledButton(owner)) then
            field.button = target
            if not compact and reach and owner:IsA("GuiButton") then field.wrapper = owner end
        end
    end

    local mapNames = {currentmap=true,currentworld=true,currentzone=true,currentarea=true,currentstage=true,
        mapname=true,worldname=true,zonename=true,areaname=true,stagename=true}
    local function readMap(view, raw, source)
        if type(raw) ~= "string" and type(raw) ~= "number" then return end
        local field = key(type(source) == "string" and source or source.Name)
        local priority = field == "currentmap" and 5 or field == "currentworld" and 4
            or field:find("current",1,true) and 3 or mapNames[field] and 2 or 1
        if view.priority and view.priority > priority then return end
        local name = key(tostring(raw)):gsub("^currentmap", ""):gsub("^currentworld", "")
        if name == "mapworldboss" or name == "mapworldbossarena" or name == "mapboss" or name == "maplobby" or name == "mapbossarena" then
            name = name:sub(4)
        end
        if name == "" or #name > 64 or name == "loading" or name == "?" then return end
        if name == "home" or name == "lobby" or name == "spawn" or name == "maphome"
            or name == "worldhome" or name == "homebase" then name = "home"
        elseif name == "worldboss" or name == "bossarena" or name == "worldbossarena"
            or name == "bossfight" or name == "boss" then name = "boss" end
        if view.priority ~= priority then
            view.conflict = false
        elseif view.map and view.map ~= name then
            view.conflict = true
        end
        view.map, view.source, view.priority = name, source, priority
    end
    local function readMapAttributes(view, character)
        if not view.map then
            for _, container in ipairs({player, character}) do
                for _, name in ipairs({"CurrentMap","CurrentWorld","CurrentZone","CurrentArea","CurrentStage"}) do
                    readMap(view, container:GetAttribute(name), name)
                end
                if view.map then break end
            end
        end
    end
    local function scan()
        local view = {auto={count=0}}
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        view.position, view.character = root and root.Position, character
        local owners = {}
        local function inspect(node)
            if ownedNode(node) or node:IsA("TextBox") or (node:IsA("ScreenGui") and not node.Enabled)
                or (node:IsA("GuiObject") and not node.Visible) then return end
            if isText(node) or node:IsA("GuiButton") then
                local name = key(node.Name)
                local value = isText(node) and key(node.Text) or ""
                if actions[value] or name == "autofight" or name == "autofightbutton" then
                    local owner = controlOwner(node)
                    if owner then owners[owner] = true end
                end
                if node:IsA("TextLabel") then
                    if (mapNames[name] or (name == "map" or name == "world" or name == "zone"
                        or name == "stage" or name == "area") and (value:find("%d+$") or value == "home"
                        or value == "lobby" or value == "worldboss")) and not nearestButton(node) and not sensitiveUI(node) then
                        readMap(view, node.Text, node)
                    end
                end
            end
            for _, child in ipairs(node:GetChildren()) do inspect(child) end
        end
        local hud, duplicate = oneChild(playerGui, "SamuraiHud")
        local nativeAuto
        if hud then nativeAuto, duplicate = oneChild(hud, "AutoClick") end
        if duplicate then view.conflict = true; return view end
        if nativeAuto then
            if visible(nativeAuto) then
                inspect(nativeAuto)
                view.autoPanel = nativeAuto
            end
            for _, node in ipairs(hud and hud:GetChildren() or {}) do
                local name = key(node.Name)
                if mapNames[name] or name == "map" or name == "world" or name == "stage" or name == "top" then
                    inspect(node)
                end
            end
        else
            for _, screen in ipairs(playerGui:GetChildren()) do
                if screen:IsA("ScreenGui") and screen.Name ~= "TouchGui" and screen.Name ~= "SamuraiBossAlert"
                    and screen.Name ~= "SamuraiGlobalBossHud" then inspect(screen) end
            end
        end
        readMapAttributes(view, character)
        for owner in pairs(owners) do readControl(owner, view) end
        return view
    end
    -- Read only known map labels or attributes for the movement loop.
    -- Do not walk the entire game UI on every frame.
    function Respawn.mapIdentity()
        local view = {}
        local hud, duplicate = oneChild(playerGui, "SamuraiHud")
        if duplicate then return nil, true end
        local function labels(parent)
            if not parent then return end
            for _, node in ipairs(parent:GetChildren()) do
                if node:IsA("TextLabel") and visible(node) then
                    local name = key(node.Name)
                    if mapNames[name] or name == "world" or name == "map" or name == "stage"
                        or name == "zone" or name == "area" then
                        local value = key(node.Text)
                        if value == "loading" or value == "?" then view.loading = true end
                        readMap(view, node.Text, node)
                    end
                end
            end
        end
        labels(hud)
        labels(hud and oneChild(hud, "Top"))
        if not view.map then
            local farm = oneChild(playerGui, "FarmHud")
            labels(farm and oneChild(farm, "Top"))
        end
        readMapAttributes(view, player.Character)
        if view.conflict or view.loading then return nil, true end
        return view.map, false
    end
    local function distance(a, b)
        if not a or not b then return 0 end
        return (a - b).Magnitude
    end
    -- A transparent Reach may forward gestures to its wrapper. Prefer the
    -- overlay, falling back only when neither of its events has a listener.
    local function hasListeners(button)
        for _, family in ipairs({"Activated", "MouseButton1Click"}) do
            local ok, handlers, counts = pcall(callbacks, button[family])
            if not ok or #handlers > 0 or counts.total > counts.observer then return true end
        end
        return false
    end
    local function controlButton(control)
        local button = control.button
        if button and control.wrapper and not hasListeners(button) and hasListeners(control.wrapper) then
            return control.wrapper
        end
        return button
    end
    function Respawn.readFight(view)
        view = view or scan()
        if view.conflict or view.map == "boss" or Actions.matchContext() == "boss" then return nil end
        -- The compact HUD can omit the "Auto Fight" title. Require an
        -- explicit ON/OFF label on a unique AutoClick control with Reach.
        if view.autoPanel and view.auto.count == 0 then
            for _, owner in ipairs(view.autoPanel:GetChildren()) do
                if visible(owner) and owner.Name:match("^AutoClick_") and owner:IsA("GuiObject") then
                    readControl(owner, view, true)
                end
            end
        end
        if view.auto.count ~= 1 or not view.auto.state then return nil end
        return view.auto.state, controlButton(view.auto), view.auto.stateLabel
    end

    local function event(kind, data)
        if tools.RecordEvents then interaction("respawn." .. kind, data) else logEvent("respawn." .. kind, data) end
    end
    local function status(state, reason, detail, short)
        if state ~= S.RespawnState or reason ~= S.RespawnReason then
            logEvent("respawn.state", {state=state, reason=reason})
        end
        S.RespawnState, S.RespawnReason, S.RespawnDetail, S.RespawnShort = state, reason, detail, short
    end
    local function stop(reason)
        S.AutoRespawn, S.RespawnBusy = false, false
        session = {}
        if reason then
            status("paused", reason, "Đã dừng · " .. reason .. ". Kiểm tra game rồi bật lại.", "Đã tạm dừng")
            event("paused", {reason=reason})
            tools.Telegram.Notify("Auto Farm · đã dừng (" .. reason .. ").")
        else
            status("off", "disabled")
        end
    end
    local function living(character)
        if not character or player.Character ~= character or not character.Parent
            or not character:FindFirstChild("HumanoidRootPart") then return end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health > 0 then return humanoid end
    end
    local function busy(joining)
        return S.RebirthBusy or Recovery.pending or Recovery.opening or Recovery.down or popupPending(nil)
            or S.DispatchDepth > 0 or S.Learning or S.Observation or (S.Guidance and not S.Guidance.Enabled)
            or tools.Held or tools.AfkBusy or os.clock() < (tools.InputPauseUntil or 0)
            or game:GetService("GuiService").MenuIsOpen or UIS:GetFocusedTextBox()
            or (not joining and tools.AutoRelocate and tools.RelocateReport().phase == "returning")
    end
    -- Share the same exclusions as a respawn, except that an invitation
    -- may interrupt a walk. The shared walker yields on the next step.
    function Actions.joinReady()
        return S.Running and not S.RespawnBusy and living(player.Character) and not busy(true)
    end
    Actions.onScreen = onScreen
    Actions.risky = risky
    local function request(character, now)
        local humanoid = living(character)
        if not humanoid or busy() then return end
        -- Keep the old instance as evidence. A health change on that same
        -- instance cannot acknowledge a new character.
        session = {previous=character, deadline=now + RESPAWN_TIMEOUT}
        S.RespawnBusy = true
        S.Epoch, S.EggEpoch = S.Epoch + 1, S.EggEpoch + 1
        tools.RelocateCancel()
        S.RespawnAttempts = S.RespawnAttempts + 1
        status("respawning", "reset", "Chờ nhân vật mới xuất hiện.", "Đang hồi sinh")
        local ok, err = pcall(function() humanoid.Health = 0 end)
        if not ok then S.LastError = safeText(err); stop("reset-blocked"); return end
        event("request", {attempt=S.RespawnAttempts, fightAfter=S.RespawnFight, map=S.RespawnMap})
        tools.Telegram.Notify("Auto Farm · đã yêu cầu hồi sinh.")
    end
    local function restore(view, now, fight, button, label)
        if now >= session.deadline then
            stop(session.replacement and "fight-timeout" or "respawn-timeout")
            return
        end
        if not session.replacement then
            if view.character == session.previous or not living(view.character) then return end
            session.replacement, session.readyAt = view.character, now + HUD_SETTLE
            session.deadline = now + FIGHT_TIMEOUT
            status("restoring", "fight", "Chờ Auto Fight " .. string.upper(S.RespawnFight), "Chờ Auto Fight")
            event("character", {attempt=S.RespawnAttempts})
            return
        end
        if not living(session.replacement) then stop("character-changed"); return end
        -- The old HUD can survive CharacterAdded. Wait for a stable label
        -- on two polls after the initial refresh before acting or counting.
        if now < session.readyAt or not fight or busy() or Actions.matchContext() ~= "world" then
            session.sample = nil
            return
        end
        if fight ~= session.sample or label ~= session.label then
            session.sample, session.label = fight, label
            return
        end
        if fight == S.RespawnFight then
            S.RespawnRecoveries = S.RespawnRecoveries + 1
            S.RespawnBusy = false
            session = {home=view.position}
            status("waiting", "recovered", "Đã hồi sinh · Auto Fight " .. string.upper(fight), "Đã hồi sinh")
            event("recovered", {recoveries=S.RespawnRecoveries, auto=fight})
            tools.Telegram.Notify("Auto Farm · đã hồi sinh, Auto Fight " .. string.upper(fight) .. ".")
        elseif button and not session.sent then
            local attempt = session
            attempt.sent = true
            -- A yielding handler must not block the watchdog or survive a
            -- cancellation and then dispatch against a different character.
            local function valid()
                if session ~= attempt or not S.RespawnBusy or not living(attempt.replacement)
                    or os.clock() >= attempt.deadline or busy() or Actions.matchContext() ~= "world" then return false end
                -- press checks permission before dispatch and before each
                -- handler. Only resolve the entire HUD for the handler.
                if not attempt.dispatched then return enabledButton(button) and visible(label) end
                local current, target, currentLabel = Respawn.readFight()
                return current == fight and target == button and currentLabel == label
            end
            task.spawn(function()
                if session ~= attempt then return end
                local ok, sent, detail = pcall(press, button, "Auto", S.LastInput, nil, nil, "respawn-auto", valid,
                    function()
                        attempt.dispatched = true
                        event("fight", {before=fight, target=S.RespawnFight})
                    end)
                if session ~= attempt then return end
                if not ok or not sent then S.LastError = safeText(ok and detail or sent) end
            end)
        end
    end
    -- When the HUD omits the map name, measure the area covered during
    -- combat. Repeated trips across that area are not map transitions.
    local function leftArea(pos)
        local area = session.area
        if not area then
            session.area = {x1=pos.X, x2=pos.X, y1=pos.Y, y2=pos.Y, z1=pos.Z, z2=pos.Z}
            return false
        end
        area.x1, area.x2 = math.min(area.x1, pos.X), math.max(area.x2, pos.X)
        area.y1, area.y2 = math.min(area.y1, pos.Y), math.max(area.y2, pos.Y)
        area.z1, area.z2 = math.min(area.z1, pos.Z), math.max(area.z2, pos.Z)
        return (area.x2-area.x1)^2 + (area.y2-area.y1)^2 + (area.z2-area.z1)^2 > FIGHT_SPAN^2
    end
    local function tick()
        local view, now = scan(), os.clock()
        local fight, button, label = Respawn.readFight(view)
        S.RespawnMap = view.conflict and "ambiguous" or view.map or (view.position and "position" or "unknown")
        S.RespawnAuto = fight or "unknown"
        if S.RespawnBusy then restore(view, now, fight, button, label); return end

        if session.home and (view.map and view.map ~= "home" or distance(view.position, session.home) > 80) then
            session.home = nil
        end
        local reason, detail
        if S.BossBusy then
            reason, detail = "world-boss", "Chờ World Boss"
        elseif not living(view.character) then
            reason, detail = "character", "Chờ nhân vật"
        elseif view.conflict or Actions.matchContext() ~= "world" or view.map == "boss" then
            reason, detail = "context", "Chờ map thường"
        elseif fight ~= "on" then
            reason, detail = fight == "off" and "auto-off" or "auto-unknown", "Chờ Auto Fight ON"
        elseif view.map == "home" or session.home then
            reason, detail = "home", "Chờ rời Home"
        end
        if reason then
            session.since, session.area = nil, nil
            status("waiting", reason, detail, detail)
            return
        end
        if not session.since or now - session.last > 4 or session.character ~= view.character
            or session.map ~= view.map or not view.map and leftArea(view.position) then
            session.since, session.area = now, nil
            if not view.map then leftArea(view.position) end
        end
        session.last, session.character, session.map = now, view.character, view.map
        local age = math.floor(now - session.since)
        local count = age .. "/" .. STALL .. "s"
        if age < STALL then
            status("watching", "tracking", (view.map and "Cùng map" or "Cùng khu vực") .. " · " .. count, count)
        elseif busy() then
            status("waiting", "busy", "Chờ thao tác hiện tại hoàn tất.", "Chờ thao tác")
        else
            request(view.character, now)
        end
    end
    local function poll()
        local ok, err = pcall(tick)
        if not ok and S.AutoRespawn then
            S.LastError = safeText(err)
            stop("respawn-error")
        end
    end
    function Respawn.set(value)
        if not value then stop(); return end
        if S.AutoRespawn then return end
        session, S.AutoRespawn = {}, true
        poll()
    end
    function Respawn.report()
        return {map=S.RespawnMap, auto=S.RespawnAuto, fightAfter=S.RespawnFight, attempts=S.RespawnAttempts,
            stallSeconds=STALL, respawnTimeout=RESPAWN_TIMEOUT, fightTimeout=FIGHT_TIMEOUT,
            ageSeconds=session.since and math.floor(os.clock() - session.since) or 0}
    end
    task.spawn(function()
        while S.Running do
            if S.AutoRespawn then poll() end
            task.wait(POLL)
        end
    end)
end

-- Read-only match context for movement. New rounds get a new map clock
-- even when the place ID and map label are unchanged.
do
    local function shown(parent, ...)
        for i = 1, select("#", ...) do
            if not parent then return end
            parent = oneChild(parent, (select(i, ...)))
        end
        if parent and visible(parent) then return parent end
    end
    function Actions.resultsVisible()
        local screen = playerGui:FindFirstChild("SamuraiRaidResults")
        if not screen or not screen:IsA("ScreenGui") or not screen.Enabled then return end
        return shown(playerGui, "SamuraiRaidResults", "Scene", "Body", "Panel", "Content")
    end
    function Actions.matchContext()
        Actions.onResults = Actions.resultsVisible() ~= nil
        if Actions.onResults then return "results" end
        if shown(playerGui, "SamuraiRaidHud", "Block", "LeaveSlot", "RaidLeave") then return "round" end
        if shown(playerGui, "SamuraiGlobalBossHud", "Group", "Leave") then return "boss" end
        return "world"
    end
    function tools.RelocateContext()
        local scene = Actions.matchContext()
        if scene ~= "world" then return scene end
        return scene, Respawn.mapIdentity()
    end

    -- Movement can reset Auto Fight synchronously, or recreate its button
    -- later. Sample before the first nonzero Move, never from inside a retry.
    local pending
    local function finish(reason, after)
        S.RelocateFight = {before=Actions.fightBeforeMove or "unknown", after=after or "unknown", reason=reason}
        interaction("relocate.fight", S.RelocateFight)
        pending, Actions.fightBeforeMove = nil, nil
    end
    function tools.RelocateCancel()
        pending, Actions.fightBeforeMove = nil, nil
    end
    function tools.RelocateMoving()
        pending = nil
        if not S.BossBusy and not Actions.fightBeforeMove and not Recovery.pending and not S.RespawnBusy then
            Actions.fightBeforeMove = Respawn.readFight()
        end
    end
    local function live(request)
        return pending == request and S.Running and tools.Running and tools.AutoRelocate
            and player.Character == request.character and os.clock() <= request.deadline
    end
    local function restore(request)
        while live(request) do
            task.wait(.1)
            if not live(request) then break end
            if Recovery.pending or S.RespawnBusy then
                -- Rebirth has its own snapshot and confirmation loop.
                finish("handed-off")
                return
            end
            local now = os.clock()
            local actual, button = Respawn.readFight()
            if actual ~= request.last or button ~= request.button then
                request.last, request.button, request.stableAt = actual, button, now
            end
            if actual and actual == request.before then
                if request.sent or now >= request.released + CONFIG.FightSettle then
                    finish(request.sent and "restored" or "unchanged", actual)
                    return
                end
            elseif actual and button and not request.sent and now >= request.stableAt + .15 then
                local function valid()
                    if not live(request) or S.BossBusy or S.RespawnBusy or Recovery.pending or S.RebirthBusy
                        or tools.Held or Recovery.down or S.DispatchDepth > 0 or Actions.resultsVisible() then return false end
                    local current, target = Respawn.readFight()
                    return current == actual and target == button and enabledButton(button)
                end
                if valid() then
                    -- Mark before dispatch. A slow handler must never trigger a second toggle.
                    local ok, sent = pcall(press, button, "Auto", S.LastInput, nil, nil, "relocate-auto", valid,
                        function() request.sent = true end)
                    if pending ~= request then return end
                    if (not ok or not sent) and not request.sent then finish("blocked", actual); return end
                end
            end
        end
        if pending == request then finish("timeout", request.last) end
    end
    function tools.RelocateReleased()
        if not S.Running or not tools.AutoRelocate or not Actions.fightBeforeMove then return end
        local now = os.clock()
        local request = {before=Actions.fightBeforeMove, character=player.Character,
            released=now, deadline=now + CONFIG.FightWait}
        pending = request
        -- A callback may yield indefinitely even after the HUD has changed.
        task.delay(CONFIG.FightWait, function()
            if pending == request then finish("timeout", request.last) end
        end)
        task.spawn(function()
            local ok = pcall(restore, request)
            if not ok and pending == request then finish("unavailable") end
        end)
    end

    -- Only the observed technique button can authorize a cast.
    local function readySkill()
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 or S.RespawnBusy or S.RebirthBusy or Recovery.pending
            or tools.Held or Recovery.down or S.Learning or S.Observation or S.DispatchDepth > 0
            or (S.Guidance and not S.Guidance.Enabled) or S.RushUntil > os.clock()
            or game:GetService("GuiService").MenuIsOpen or UIS:GetFocusedTextBox()
            or (tools.AutoRelocate and tools.RelocateReport().phase == "returning")
            or popupPending(nil) or Actions.resultsVisible() then return nil, "paused" end
        local button = shown(playerGui, "SamuraiHud", "Technique", "TechButton")
        if not button or not button:IsA("GuiButton") or not enabledButton(button)
            or blockedButton(button) then return nil, "waiting" end
        local nodes = button:GetDescendants()
        table.insert(nodes, button)
        for _, node in ipairs(nodes) do
            if node:IsA("TextBox") or (node ~= button and node:IsA("GuiButton")) then return nil, "blocked" end
            if isText(node) and visible(node) then
                local label = clean(node.Text)
                local n = tonumber(label:match("^(%d+%.?%d*)%s*s?%s*|?%s*e?$"))
                if n and n > 0 then return nil, "cooldown" end
                if clean(node.Name) == "cooldown" and not n and label ~= "" and label ~= "ready" then
                    return nil, "cooldown"
                end
            end
        end
        if S.AutoWorldBoss and not Actions.bossCanCast() then return nil, "paused" end
        return button
    end
    local nextCast = 0
    -- One dispatcher and one cooldown across both switches. A boss trip
    -- owns the scope even when the standalone Auto Skill switch is ON.
    function Actions.syncSkill()
        S.SkillEpoch = S.SkillEpoch + 1
        local enabled = (S.AutoWorldBoss and S.WorldBoss.phase == "fighting")
            or (not S.AutoWorldBoss and S.AutoSkill)
        S.Skill.status = enabled and "waiting" or S.AutoWorldBoss and "paused" or "off"
        if enabled then task.spawn(Actions.runSkill, S.SkillEpoch) end
    end
    function Actions.setSkill(value)
        if value == S.AutoSkill then return end
        S.AutoSkill = value
        logEvent("toggle.skill", {enabled=value})
        if not S.AutoWorldBoss then Actions.syncSkill() end
    end
    function Actions.skillSummary()
        local labels = {off="OFF", waiting="Chờ kỹ năng", cooldown="Chờ hồi chiêu", paused="Tạm nghỉ",
            dispatched="Đã bấm", blocked="Chưa thể bấm"}
        return (labels[S.Skill.status] or "Chưa thể bấm") .. " · " .. S.Skill.attempts .. " lần"
    end
    local function cast()
        local button, reason = readySkill()
        if not button then S.Skill.status = reason; return end
        local epoch = S.SkillEpoch
        local function valid()
            return S.SkillEpoch == epoch and (S.AutoWorldBoss or S.AutoSkill) and readySkill() == button
        end
        local sent = press(button, "Auto", S.LastInput, nil, epoch, "auto-skill", valid, function()
            nextCast = os.clock() + .5
            if S.AutoWorldBoss then S.WorldBoss.casts = S.WorldBoss.casts + 1 end
            S.Skill.attempts = S.Skill.attempts + 1
            interaction("skill.attempt", {attempt=S.Skill.attempts})
        end)
        if S.SkillEpoch == epoch then
            S.Skill.status = sent and "dispatched" or "blocked"
            if not sent then nextCast = os.clock() + 2 end
        end
    end
    -- Revoke suspended callbacks whenever the owner or encounter changes.
    function Actions.runSkill(epoch)
        while S.Running and (S.AutoWorldBoss or S.AutoSkill) and S.SkillEpoch == epoch do
            if os.clock() >= nextCast and not pcall(cast) and S.SkillEpoch == epoch then
                nextCast, S.Skill.status = os.clock() + 2, "blocked"
            end
            task.wait(.25)
        end
    end

    -- The toggle owns the return anchor. Each trip tracks only its own boss and menus.
    local stats, session = S.WorldBoss
    local BIND = "__Samurai_WorldBoss"
    local labels = {off="OFF", waiting="Đã neo · chờ boss", joining="Đang vào boss",
        searching="Tìm boss", advancing="Áp sát boss", fighting="Đang dùng skill",
        checking="Chờ xác nhận map", returning="Đang chạy về neo"}
    local displayNames = {raijin="Raijin", wheeltitan="Wheel Titan", orochi="Orochi"}
    function Actions.bossSummary()
        local name = displayNames[stats.encounter]
        if name then
            if stats.phase == "searching" then
                if stats.targetSource == "ambiguous" then return name .. " · nhiều mục tiêu" end
                if stats.targetSource == "missing" then return name .. " · chưa thấy boss" end
                return "Đang tìm " .. name
            end
            if stats.phase == "advancing" then return "Áp sát " .. name end
            if stats.phase == "fighting" then return name .. " · đang dùng skill" end
        end
        return labels[stats.phase]
    end
    -- Save the setting on the exact humanoid that we turn. A respawn can
    -- replace it before the next update, including while leaving the arena.
    local turnOwner, savedAutoRotate
    local function releaseFacing()
        if not turnOwner then return end
        local hum, previous = turnOwner, savedAutoRotate
        turnOwner, savedAutoRotate = nil, nil
        pcall(function() hum.AutoRotate = previous end)
    end
    local function phase(value)
        if value ~= "fighting" then releaseFacing() end
        if stats.phase == value then return end
        local previous = stats.phase
        stats.phase = value
        if previous == "fighting" or value == "fighting" or previous == "off" or value == "off" then
            Actions.syncSkill()
        end
        S.BossBusy = value ~= "waiting" and value ~= "off"
        interaction("worldBoss.phase", {phase=value})
        refresh()
    end
    local function body()
        local actor = player.Character
        local hum = actor and actor:FindFirstChildOfClass("Humanoid")
        if actor and actor.Parent and hum and hum.Health > 0 then
            return actor:FindFirstChild("HumanoidRootPart"), hum
        end
    end
    local function bossKey(value)
        if type(value) ~= "string" then return "" end
        return (clean(value):gsub("[%s%p]+", ""))
    end
    -- Compare whole names after removing formatting, not prefixes such as
    -- "Raijin" in "Raijin Guard". Each entry maps to a single encounter.
    local bossAliases = {
        raijin="raijin", raijinthethunder="raijin", raijinthethundergod="raijin",
        wheeltitan="wheeltitan", thewheeltitan="wheeltitan",
        orochi="orochi", yamatanoorochi="orochi", orochitheeightheaded="orochi",
        orochitheeightheadedserpent="orochi", orochitheeightheadeddragon="orochi",
    }
    local function bossId(value)
        if not value then return nil end
        local id = bossKey(value):gsub("^worldboss", ""):gsub("^globalboss", ""):gsub("^boss", "")
            :gsub("boss$", "")
        return bossAliases[id]
    end
    local function searchRadius(trip)
        return trip.encounter and 640 or 256
    end
    local function context()
        local map, conflict = Respawn.mapIdentity()
        local scene = Actions.matchContext()
        if conflict or scene == "results" or scene == "round" then return "unknown" end
        local screen, duplicate = oneChild(playerGui, "SamuraiGlobalBossHud")
        if duplicate then return "unknown" end
        -- These screens may stay enabled with hidden content between rounds.
        -- Only the visible raid panels or conflicting copies block this trip.
        for _, name in ipairs({"SamuraiRaidResults", "SamuraiRaidHud"}) do
            local _, ambiguous = oneChild(playerGui, name)
            if ambiguous then return "unknown" end
        end
        if scene == "boss" then
            -- A stale boss HUD on a normal map cannot authorize movement
            -- or a cast. Leave is only an indicator, never an action.
            if map and map ~= "boss" then
                local trip = session and session.trip
                if not trip or not trip.encounter or bossId(map) ~= trip.encounter then return "unknown" end
            end
            local reach = shown(screen, "Group", "Leave", "Reach")
            if not reach or not reach:IsA("GuiButton") or not enabledButton(reach) then return "unknown" end
            if not Actions.onScreen(reach) then
                -- IgnoreGuiInset puts some mobile controls above Y=0.
                local p, size = reach.AbsolutePosition, reach.AbsoluteSize
                local x, y = p.X + size.X/2, p.Y + size.Y/2
                local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset().Y end)
                if size.X <= 0 or size.Y <= 0 or x < 0 or x >= workspace.CurrentCamera.ViewportSize.X
                    or y >= 0 or not ok or y < -math.min(inset, 128) then return "unknown" end
            end
            return "boss"
        end
        if map == "boss" or shown(screen, "Group") then return "unknown" end
        return "world", map
    end
    -- Validate the complete Join region. The blank Reach overlay can have
    -- a sibling price outside Button. An unsafe alert also vetoes EventLive.
    local function joinButton(holder, live)
        local button = holder and oneChild(holder, "Button")
        if not button or not visible(button) or sensitiveUI(button) then return end
        local reach = oneChild(button, "Reach")
        if not reach or not reach:IsA("GuiButton") or not enabledButton(reach)
            or not Actions.onScreen(reach) or blockedButton(reach) then return end
        if button:IsA("GuiButton") and not enabledButton(button) then return end
        if live then
            local label = oneChild(button, "Label")
            if not label or not visible(label) or not isText(label) or clean(label.Text) ~= "join" then return end
        end
        for _, node in ipairs(holder:GetDescendants()) do
            if visible(node) then
                if node:IsA("TextBox") or (node:IsA("GuiButton") and node ~= reach and node ~= button) then return end
                local name = clean(node.Name)
                local text = isText(node) and clean(node.Text) or ""
                if Actions.risky(name) or name:find("currency",1,true) or name:find("coin",1,true)
                    or name:find("paid",1,true) or (text ~= "" and text ~= "join") then return end
            end
        end
        return reach
    end
    local function invitation()
        local alert, duplicate = oneChild(playerGui, "SamuraiBossAlert")
        if duplicate then return "alert" end
        local card = shown(alert, "Root", "BossCard")
        if card then return "alert", shown(card, "Join") end
        local live = shown(playerGui, "SamuraiHud", "Boss", "EventLive", "Join")
        if live then return "live", live end
    end
    -- The arena can spawn a player facing any direction. Resolve a living
    -- boss from the current encounter, never from the camera or the nearest NPC.
    local function readBossNames(names, panel)
        if not panel then return end
        local encounter
        for _, item in ipairs(panel:GetDescendants()) do
            if item:IsA("TextLabel") and visible(item) then
                local field = bossKey(item.Name)
                if field == "nameplate" or field == "bossname" or field == "progress"
                    or field == "title" or field == "name" then
                    local title = clean(item.Text):gsub("%s+is here.*$", ""):gsub("%s+%d+%%.*$", "")
                    local full, short = bossKey(title), bossKey(title:match("^[^,]+"))
                    if #short >= 3 and not short:match("^%d+$") and #full <= 96 then
                        names[full], names[short] = true, true
                        local id = bossId(full) or bossId(short)
                        if id and encounter and encounter ~= id then return false end
                        encounter = id or encounter
                    end
                end
            end
        end
        return encounter
    end
    local function encounterNames(source)
        local names = {}
        local panel = source == "alert" and shown(playerGui, "SamuraiBossAlert", "Root", "BossCard")
        local encounter = readBossNames(names, panel)
        -- The EventLive banner can still describe the previous invitation.
        if encounter == nil then
            encounter = readBossNames(names, shown(playerGui, "SamuraiHud", "Boss", "EventLive"))
        end
        return names, encounter
    end
    local function livePart(model, trip)
        if not model or not model:IsDescendantOf(workspace) or model == player.Character
            or Players:GetPlayerFromCharacter(model) then return end
        local hum = model:FindFirstChildOfClass("Humanoid")
        local actorId = bossId(model.Name) or bossId(model:GetAttribute("BossName"))
            or bossId(hum and hum.DisplayName)
        if trip.encounter and actorId and actorId ~= trip.encounter then return end
        local matched = actorId ~= nil and actorId == trip.encounter
        local health = model:GetAttribute("Health") or model:GetAttribute("HP")
        if matched then
            hum = hum or model:FindFirstChildWhichIsA("Humanoid", true)
            local hp = model:FindFirstChild("Health") or model:FindFirstChild("HP")
            if hp and (hp:IsA("NumberValue") or hp:IsA("IntValue")) then health = hp.Value end
        end
        if hum and (hum.Health <= 0 or (hum.Parent ~= model and hum.Parent:IsA("Model")
            and Players:GetPlayerFromCharacter(hum.Parent))) then return end
        if type(health) == "number" and health <= 0 then return end
        if not hum and not model:FindFirstChildWhichIsA("AnimationController", matched)
            and type(health) ~= "number" then return end
        local part = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
            or model:FindFirstChild("RootPart") or model:FindFirstChild("Torso")
        if not part and matched then
            -- Aim at the shared root or damage volume, not a random head.
            for _, name in ipairs({"HumanoidRootPart", "Hitbox", "HitBox", "Hurtbox", "Root", "Body"}) do
                local candidate = model:FindFirstChild(name, true)
                if candidate and candidate:IsA("BasePart") then part = candidate; break end
            end
        end
        if part and part:IsA("BasePart") and part:IsDescendantOf(model) then return part, hum, matched end
    end
    local function rankActor(model, hum, trip)
        local names = trip.names
        local id = bossKey(model.Name)
        local explicit = model:GetAttribute("IsWorldBoss") == true or model:GetAttribute("IsGlobalBoss") == true
            or model:GetAttribute("WorldBoss") == true or id == "worldboss" or id == "globalboss"
        local match = names[id] or names[id:gsub("^worldboss", ""):gsub("^globalboss", "")]
            or names[bossKey(hum and hum.DisplayName)]
            or names[bossKey(model:GetAttribute("BossName"))]
        if not match then
            local head = model:FindFirstChild("Head")
            local plate = head and head:FindFirstChildOfClass("BillboardGui")
            if plate and plate.Enabled then
                for _, label in ipairs(plate:GetDescendants()) do
                    if label:IsA("TextLabel") and label.Visible then
                        local id = bossId(label.Text)
                        if id and trip.encounter then
                            if id ~= trip.encounter then return 0 end
                            return 5, id
                        end
                        if names[bossKey(label.Text)] then match = true end
                    end
                end
            end
        end
        if explicit then return match and 4 or 3, "world-boss" end
        if match then return 2, "event-name" end
        -- Never fall through to a generic mob after the named boss dies.
        if not next(names) and (id == "boss" or model:GetAttribute("IsBoss") == true) then return 1, "boss" end
        return 0
    end
    local function findBoss(trip, root)
        local current = readBossNames(trip.names, shown(playerGui, "SamuraiGlobalBossHud", "Group"))
        if current == false or (not current and trip.encounter == false)
            or (current and trip.encounter and current ~= trip.encounter) then
            return nil, "ambiguous"
        end
        if current then trip.encounter, stats.encounter = current, current end
        local seen, best, bestPart, score, tied, source = {}, nil, nil, 0, false, nil
        local radius = searchRadius(trip)
        local function consider(model)
            if not model or seen[model] or not model:IsA("Model") then return end
            seen[model] = true
            local part, hum, matched = livePart(model, trip)
            if not part or (part.Position-root.Position).Magnitude > radius then return end
            local rank, reason
            if matched then rank, reason = 5, trip.encounter
            else rank, reason = rankActor(model, hum, trip) end
            if (trip.namedTarget and rank < 5) or (rank == 1 and trip.identified) then return end
            if rank > score then
                best, bestPart, score, source, tied = model, part, rank, reason, false
            elseif rank > 0 and rank == score and part ~= bestPart then
                -- A named wrapper and its inner rig can share the same root.
                tied = true
            end
        end
        -- Use nearby parts for nested rigs. Also handle NPCs which are not
        -- queryable, without traversing map geometry on every render frame.
        local ok, parts = pcall(function() return workspace:GetPartBoundsInRadius(root.Position, radius) end)
        if ok and parts then
            local visited = {}
            for _, part in ipairs(parts) do
                -- A mesh may belong to a head submodel. Inspect each ancestor
                -- once per query even when a rig has hundreds of parts.
                local node = part.Parent
                while node and node ~= workspace and not visited[node] do
                    visited[node] = true
                    consider(node)
                    if not trip.encounter then break end
                    node = node.Parent
                end
            end
        end
        for _, child in ipairs(workspace:GetChildren()) do
            if child:IsA("Model") then consider(child)
            elseif child:IsA("Folder") then
                local name = clean(child.Name)
                if not ok or name:find("npc",1,true) or name:find("boss",1,true)
                    or name:find("enem",1,true) or name:find("mob",1,true) or name == "characters" then
                    for _, model in ipairs(child:GetChildren()) do consider(model) end
                end
            end
        end
        if score == 5 then trip.namedTarget = true end
        if score > 1 then trip.identified = true end
        if tied then return nil, "ambiguous" end
        return best, source or "missing"
    end
    local function sendJoin(s, source, button)
        local trip
        local function valid()
            if session ~= s or s.trip ~= trip or context() ~= "world" or not Actions.joinReady() then return false end
            local current, holder = invitation()
            return current == source and joinButton(holder, source == "live") == button
        end
        -- Commit before invoking the handler. A delayed callback must not
        -- block arrival detection or submit the next invitation.
        local function dispatched()
            local names, encounter = encounterNames(source)
            trip = {deadline=os.clock()+30, names=names, encounter=encounter}
            stats.targetSource, stats.encounter = "searching", encounter or nil
            s.trip, s.usedAlert, s.usedLive = trip, true, true
            s.sending = nil
            stats.joins = stats.joins + 1
            tools.RelocateCancel()
            phase("joining")
            interaction("worldBoss.join", {source=source, attempt=stats.joins})
        end
        pcall(press, button, "Auto", S.LastInput, nil, nil, "world-boss-join", valid, dispatched)
        if session == s and not trip then
            s.tryAt, s.sending = os.clock()+1, nil
        end
    end
    local function waitForInvite(s, now)
        local source, holder = invitation()
        if source ~= "alert" then s.usedAlert = false end
        if not source then
            s.usedLive, s.liveAt = false, nil
            return
        elseif source == "alert" then
            s.usedLive = true
            if s.usedAlert then return end
        else
            s.liveAt = s.liveAt or now
            if s.usedLive or now - s.liveAt < 1 then return end
        end
        if s.sending or now < (s.tryAt or 0) or context() ~= "world" or not Actions.joinReady() then return end
        local button = joinButton(holder, source == "live")
        if button then
            s.sending = true
            task.spawn(sendJoin, s, source, button)
        end
    end
    local function horizontal(delta)
        return math.sqrt(delta.X*delta.X + delta.Z*delta.Z)
    end
    local function reach(part)
        -- Leave room for the avatar's collision body and larger boss roots.
        local size = part.Size
        if size and type(size.X) == "number" and type(size.Z) == "number" then
            return math.max(4, math.max(size.X, size.Z) * .5 + 1.5)
        end
        return 4
    end
    -- A boss's solid body may extend well beyond its small root. A nearby
    -- surface only counts when the first solid hit belongs to this boss.
    local function withinReach(trip, root, delta, distance, tolerance)
        if distance <= reach(trip.part) + tolerance then return true end
        if not trip.encounter or distance > 64 or not RaycastParams then return false end
        if not trip.ray or trip.rayCharacter ~= root.Parent then
            local ray = RaycastParams.new()
            ray.FilterType = Enum.RaycastFilterType.Exclude
            ray.FilterDescendantsInstances = {root.Parent}
            ray.RespectCanCollide = true
            trip.ray, trip.rayCharacter = ray, root.Parent
        end
        local direction = Vector3.new(delta.X, 0, delta.Z) * ((4 + tolerance)/distance)
        local result = workspace:Raycast(root.Position, direction, trip.ray)
        return result and result.Instance.CanCollide and result.Instance:IsDescendantOf(trip.boss)
    end
    local facingCosine = math.cos(math.rad(1))
    local function facingBoss(root, delta, distance)
        -- Directly under the boss there is no unique yaw. Keep the last one.
        if distance < .001 then return true end
        local look = root.CFrame.LookVector
        return math.abs(look.Y) < .001
            and look.X*delta.X + look.Z*delta.Z >= distance*facingCosine
    end
    local function faceBoss(root, hum, delta, distance)
        if turnOwner ~= hum then
            releaseFacing()
            turnOwner, savedAutoRotate = hum, hum.AutoRotate
        end
        if hum.AutoRotate then hum.AutoRotate = false end
        if not facingBoss(root, delta, distance) then
            local position = root.Position
            root.CFrame = CFrame.lookAt(position, position + Vector3.new(delta.X, 0, delta.Z))
        end
    end
    function Actions.bossCanCast()
        local trip = session and session.trip
        if stats.phase ~= "fighting" or not trip or context() ~= "boss" then return false end
        local root, hum = body()
        if not root or root ~= trip.root or root.Anchored or hum.Sit or hum.PlatformStand
            or hum.FloorMaterial == Enum.Material.Air then return false end
        local part = livePart(trip.boss, trip)
        if not part or part ~= trip.part or hum ~= turnOwner then return false end
        local delta = part.Position-root.Position
        local distance = horizontal(delta)
        if not withinReach(trip, root, delta, distance, .45) then return false end
        local velocity = root.AssemblyLinearVelocity
        if velocity and velocity.Magnitude > CONFIG.StillSpeed then return false end
        -- The boss can sidestep between a render frame and a ready skill.
        -- Correct now so a moving target cannot starve the skill loop.
        faceBoss(root, hum, delta, distance)
        return facingBoss(root, delta, distance)
    end
    local function arena(trip, root, hum, now, dt)
        trip.homeAt, trip.lastArena, trip.seen = nil, root.Position, true
        if trip.root ~= root or not trip.readyAt then
            trip.root, trip.readyAt, trip.nextScan = root, now + .6, 0
            trip.boss, trip.target, trip.part = nil, nil, nil
            tools.CancelWalk()
            phase("searching")
        end
        if now < trip.readyAt then return end
        if hum.FloorMaterial == Enum.Material.Air then
            tools.CancelWalk()
            trip.target = nil
            phase("searching")
            return
        end
        if now >= trip.nextScan then
            -- Keep spatial queries off the render callback. Revalidate the
            -- character, encounter and scene before accepting the result.
            trip.nextScan = now + (trip.boss and 1.25 or .5)
            local epoch = trip.readyAt
            task.defer(function()
                if not session or session.trip ~= trip or trip.returning or trip.readyAt ~= epoch
                    or body() ~= root or context() ~= "boss" then return end
                local ok, boss, source = pcall(findBoss, trip, root)
                if not ok then boss, source = nil, "unavailable" end
                if boss ~= trip.boss then
                    trip.boss, trip.target, trip.part = boss, nil, nil
                    tools.CancelWalk()
                    phase("searching")
                end
                stats.targetSource = source
            end)
        end
        local part = livePart(trip.boss, trip)
        if not part or (part.Position-root.Position).Magnitude > searchRadius(trip) then
            if trip.boss then trip.nextScan, stats.targetSource = now, "missing" end
            trip.boss, trip.target, trip.part = nil, nil, nil
            tools.CancelWalk()
            phase("searching")
            return
        end
        trip.part = part
        local delta, radius = part.Position-root.Position, reach(part)
        local distance = horizontal(delta)
        if withinReach(trip, root, delta, distance, stats.phase == "fighting" and .45 or .15) then
            tools.CancelWalk()
            trip.target = nil
            faceBoss(root, hum, delta, distance)
            phase("fighting")
            return
        end
        -- Keep a stable goal for pathfinding until the boss moves. Approach
        -- horizontally, since the boss's root can be well above the floor.
        if not trip.target or horizontal(part.Position-trip.lastBoss) > .3
            or horizontal(root.Position-trip.target) < .2 then
            trip.lastBoss = part.Position
            local step = (distance-radius) / distance
            trip.target = root.Position + Vector3.new(delta.X*step, 0, delta.Z*step)
        end
        phase("advancing")
        tools.WalkStep(trip.target, dt)
    end
    -- Home collision menus use a small Close control, often with a blank
    -- Reach on top. Do not search their contents for arbitrary action buttons.
    local closeNames = {close=true, closebutton=true, btnclose=true, closebtn=true, x=true, xbutton=true}
    local function closeButton(panel)
        local owner
        local function inspect(parent)
            for _, item in ipairs(parent:GetChildren()) do
                if item:IsA("GuiObject") and visible(item) then
                    local id = clean(item.Name)
                    local glyph = isText(item) and clean(item.Text)
                    if closeNames[id] or ((id == "button" or id == "textbutton") and (glyph == "x" or glyph == "×" or glyph == "✕" or glyph == "✖")) then
                        if owner then return false end
                        owner = item
                    end
                end
            end
            return true
        end
        if not inspect(panel) then return end
        for _, name in ipairs({"Header", "Top", "TopBar", "TitleBar"}) do
            local header, duplicate = oneChild(panel, name)
            if duplicate or (header and visible(header) and not inspect(header)) then return end
        end
        if not owner or sensitiveUI(owner) then return end
        local reach, duplicate = oneChild(owner, "Reach")
        local hit = reach or owner
        if duplicate or not hit:IsA("GuiButton") or not enabledButton(hit) or not Actions.onScreen(hit) then return end
        local nodes = owner:GetDescendants()
        table.insert(nodes, owner)
        for _, node in ipairs(nodes) do
            if visible(node) then
                if node:IsA("TextBox") or (node:IsA("GuiButton") and node ~= owner and node ~= hit) then return end
                local name = clean(node.Name)
                if Actions.risky(name) or name == "confirm" or name == "paid" or name == "currency" then return end
                if isText(node) then
                    local caption = clean(node.Text)
                    if caption ~= "" and caption ~= "x" and caption ~= "×" and caption ~= "✕"
                        and caption ~= "✖" and caption ~= "close" and caption ~= "đóng" then return end
                end
            end
        end
        return hit
    end
    -- A game-owned Buy Item dialog can appear over an inventory that was
    -- already open. Keep separate visibility records for these two panels.
    local function buyItemPanel(screen, outer, id)
        local named = id == "buyitem" or id == "buyitemgui" or id == "samuraibuyitem"
            or id == "buyitemprompt" or id == "samuraibuyitemprompt"
        local panel
        if named or id == "purchaseprompt" or id == "samuraipurchaseprompt" then
            panel = outer or shown(screen, "Root", "Panel") or shown(screen, "Main") or shown(screen, "Root")
        else
            for _, parent in ipairs({screen, outer}) do
                for _, name in ipairs({"BuyItem", "BuyItemPrompt", "BuyItemDialog"}) do
                    local sheet, duplicate = oneChild(parent, name)
                    if duplicate then return end
                    if sheet and visible(sheet) and not sheet:IsA("GuiButton") then
                        if panel then return end
                        panel = shown(sheet, "Panel") or shown(sheet, "Main") or sheet
                        named = true
                    end
                end
            end
        end
        if not panel or not panel:IsA("GuiObject") or panel:IsA("GuiButton") or sensitiveUI(panel) then return end
        local title = shown(panel, "Title") or shown(panel, "Header", "Title")
            or shown(panel, "TopBar", "Title") or shown(panel, "TitleBar", "Title")
        -- A generic purchase dialog needs an explicit Buy Item title.
        if title then
            if not title:IsA("TextLabel") or bossKey(title.Text) ~= "buyitem" then return end
        elseif not named then
            return
        end
        return panel
    end
    local function homePanels(screen)
        if not screen:IsA("ScreenGui") or not screen.Enabled or screen.Parent ~= playerGui
            or ownedNode(screen) or sensitiveUI(screen) or oneChild(playerGui, screen.Name) ~= screen then return end
        local id = bossKey(screen.Name)
        for _, excluded in ipairs({"rebirth", "raid", "boss", "results", "invite", "trade",
            "confirm", "chat", "settings", "alert", "notification"}) do
            if id:find(excluded, 1, true) then return end
        end
        local outer = shown(screen, "Scene", "Body", "Panel") or shown(screen, "Panel")
        local buy = buyItemPanel(screen, outer, id)
        if not screen.Name:match("^Samurai") or id:find("hud",1,true) or id:find("buyitem",1,true)
            or id:find("purchase",1,true) or id:find("dialog",1,true) or id:find("prompt",1,true) then
            outer = nil
        end
        return buy, outer
    end
    function Actions.bossInput()
        local trip = session and session.trip
        if trip then trip.manualUntil = os.clock() + 1 end
    end
    local function closeOnWalk(s, trip, record, hit)
        local function valid()
            if session ~= s or s.trip ~= trip or stats.phase ~= "returning" or record.keep
                or trip.windows[record.key] ~= record or not body() or not S.Running
                or os.clock() < (trip.manualUntil or 0) or S.DispatchDepth > 0 or tools.Held
                or UIS:GetFocusedTextBox() or game:GetService("GuiService").MenuIsOpen then return false end
            local scene, map = context()
            local buy, outer = homePanels(record.screen)
            return scene == "world" and (not map or map == "home" or map == s.originMap)
                and (buy or outer) == record.panel and closeButton(record.panel) == hit
        end
        local function sent()
            record.sent = true
            stats.closeAttempts = stats.closeAttempts + 1
            interaction("worldBoss.close", {attempt=stats.closeAttempts})
        end
        pcall(press, hit, "Auto", S.LastInput, nil, nil, "world-boss-close", valid, sent)
        record.pending = nil
    end
    local function scanWindows(s, trip, now, initial)
        if not initial and now < trip.scanAt then return end
        trip.scanAt = now + .15
        local previous, current = trip.windows or {}, {}
        local manual = now < (trip.manualUntil or 0)
        local candidate, button
        local function track(screen, panel, covered)
            local key = panel and objectPathKey(panel)
            if key then
                local record = previous[key]
                if not record or record.panel ~= panel then
                    record = {key=key, screen=screen, panel=panel, keep=initial or manual or (record and record.keep)}
                end
                current[key] = record
                if manual then record.keep = true end
                if not covered and not candidate and not record.keep and not record.sent and not record.pending
                    and now >= (record.nextTry or 0) then
                    local hit = closeButton(panel)
                    if hit then candidate, button = record, hit end
                end
            end
        end
        for _, screen in ipairs(playerGui:GetChildren()) do
            local buy, outer = homePanels(screen)
            if buy then track(screen, buy) end
            if outer then track(screen, outer, buy ~= nil) end
        end
        -- A hidden panel is eligible again if a later collision reopens it.
        trip.windows = current
        if candidate then
            candidate.pending, candidate.nextTry = true, now + .6
            task.spawn(closeOnWalk, s, trip, candidate, button)
        end
    end
    -- The Roblox purchase prompt is not part of PlayerGui. Route around
    -- identifiable x50 Training Zone pads before contact on the Home leg.
    local function trainingPad(part)
        local node, training, x50 = part, false, false
        local function read(value)
            local id = bossKey(value)
            training = training or id:find("trainingzone", 1, true) or id == "training"
            x50 = x50 or id == "50" or id:match("x50%f[%D]") or id:match("%f[%d]50x")
                or id == "trainingzone50"
        end
        for _ = 1, 5 do
            if not node or node == workspace then break end
            read(node.Name)
            if not x50 then
                local factor = node:GetAttribute("Multiplier") or node:GetAttribute("TrainingMultiplier")
                if factor then read(tostring(factor)) end
            end
            if training and x50 then return true end
            if node:IsA("BasePart") then
                local sign = node:FindFirstChildOfClass("BillboardGui") or node:FindFirstChildOfClass("SurfaceGui")
                if sign and sign.Enabled then
                    for _, label in ipairs(sign:GetDescendants()) do
                        if label:IsA("TextLabel") and label.Visible then read(label.Text) end
                    end
                    if training and x50 then return true end
                end
            end
            node = node.Parent
        end
        return false
    end
    local function trainingDetour(start, anchor, passed)
        local delta = anchor - start
        local length = horizontal(delta)
        if length < 1 then return end
        local forward = Vector3.new(delta.X/length, 0, delta.Z/length)
        local side = Vector3.new(-forward.Z, 0, forward.X)
        local span = math.min(length, 120)
        local parts = workspace:GetPartBoundsInRadius(start + forward*(span*.5), span*.5 + 16)
        local first, last, left, right, pads = length, 0, 0, 0, {}
        for _, part in ipairs(parts) do
            if not passed[part] and part:IsA("BasePart") and part.Anchored then
                local offset, size = part.Position-start, part.Size
                local along = offset.X*forward.X + offset.Z*forward.Z
                local across = offset.X*side.X + offset.Z*side.Z
                -- The half diagonal also covers rotated pads. Allow for the
                -- character's width and the walker's arrival tolerance.
                local margin = math.max(10, horizontal(size)*.5 + 3)
                if along > 0 and along < length and margin < 80 and math.abs(across) < margin
                    and math.abs(offset.Y) <= size.Y*.5 + 8 and trainingPad(part) then
                    first, last = math.min(first, along-margin), math.max(last, along+margin)
                    left, right = math.min(left, across-margin), math.max(right, across+margin)
                    table.insert(pads, part)
                end
            end
        end
        if last == 0 then return end
        local shift = side * (right <= -left and right or left)
        return {start + forward*math.max(0, first) + shift,
            start + forward*math.min(length, last) + shift, pads=pads}
    end
    local function walkHome(s, trip, root, now, dt)
        if trip.walkRoot ~= root then
            trip.walkRoot, trip.detour, trip.zoneScan, trip.passed = root, nil, nil, {}
        end
        if not trip.detour and now >= (trip.zoneScan or 0) then
            local initial = not trip.zoneScan
            trip.zoneScan = now + 1
            task.defer(function()
                if session ~= s or s.trip ~= trip or stats.phase ~= "returning"
                    or body() ~= root or context() ~= "world" then return end
                local ok, route = pcall(trainingDetour, root.Position, s.anchor, trip.passed)
                if ok and route then trip.detour = route end
            end)
            if initial then return false end
        end
        if trip.detour then
            if tools.WalkStep(trip.detour[1], dt) then
                table.remove(trip.detour, 1)
                if #trip.detour == 0 then
                    -- A nearby anchor can lie inside the clearance margin.
                    -- Do not keep circling a pad after passing both corners.
                    for _, part in ipairs(trip.detour.pads) do trip.passed[part] = true end
                    trip.detour, trip.zoneScan = nil, nil
                end
            end
            return false
        end
        return tools.WalkStep(s.anchor, dt)
    end
    local function home(s, trip, root, map, now, dt)
        if not trip.returning then
            tools.CancelWalk()
            phase("checking")
            -- Compact HUD: require a world control and a real spawn change.
            -- Losing the arena overlay alone must never start the walk.
            local arrived = map == "home" or (not map and (root ~= trip.root
                or (root.Position - trip.lastArena).Magnitude > 4) and Respawn.readFight())
            if not arrived then trip.homeAt = nil; return end
            trip.homeAt = trip.homeAt or now
            if now - trip.homeAt < 1 then return end
            trip.returning = true
            scanWindows(s, trip, now, true)
        end
        phase("returning")
        if not trip.arrived then scanWindows(s, trip, now, false) end
        if walkHome(s, trip, root, now, dt) then
            -- Catch an X that appeared during the final step before retiring
            -- this trip. Give its guarded callback one turn to start.
            if not trip.arrived then
                trip.arrived, trip.scanAt = true, 0
                scanWindows(s, trip, now, false)
                return
            end
            stats.returns = stats.returns + 1
            s.trip = nil
            phase("waiting")
        else
            trip.arrived = nil
        end
    end
    local function tick(s, dt)
        local now, trip = os.clock(), s.trip
        if now < (s.nextRead or 0) then return end
        s.nextRead = now + .1
        if not trip then waitForInvite(s, now); return end
        if not shown(playerGui, "SamuraiBossAlert", "Root", "BossCard") then s.usedAlert = false end
        local scene, map = context()
        local root, hum = body()
        if not trip.seen and now >= trip.deadline and scene == "world" then
            s.trip = nil
            phase("waiting")
            return
        end
        if not root or root.Anchored or hum.Sit or hum.PlatformStand or UIS:GetFocusedTextBox()
            or game:GetService("GuiService").MenuIsOpen then
            if trip.returning then trip.manualUntil = now + .5 end
            scene = "unknown"
        end
        if scene == "boss" and not trip.returning then
            arena(trip, root, hum, now, dt)
        elseif scene == "world" and trip.seen and (not trip.returning
            or not map or map == "home" or map == s.originMap) then
            home(s, trip, root, map, now, dt)
        else
            tools.CancelWalk()
            trip.homeAt = nil
            trip.readyAt, trip.boss, trip.part, trip.target = nil, nil, nil, nil
            if trip.seen then phase("checking") end
        end
        if stats.phase == "returning" or stats.phase == "advancing" or stats.phase == "fighting" then
            s.nextRead = nil
        end
    end
    function Actions.setBoss(value)
        if S.AutoWorldBoss == value then return true end
        if not value then
            local old = session
            session, S.AutoWorldBoss = nil, false
            if old.bound then pcall(function() old.run:UnbindFromRenderStep(BIND) end) end
            tools.CancelWalk()
            phase("off")
            return true
        end
        local root = body()
        local scene, map = context()
        if not root or S.RespawnBusy or scene ~= "world" then
            return false, "Hãy bật ở map thường khi nhân vật còn sống để lưu điểm neo."
        end
        local p = root.Position
        local s = {anchor=Vector3.new(p.X, p.Y, p.Z), originMap=map}
        session, S.AutoWorldBoss = s, true
        phase("waiting")
        local function step(dt)
            if session ~= s or not S.Running then return end
            local ok, err = pcall(tick, s, dt)
            if not ok and session == s then
                S.LastError = safeText(err)
                Actions.setBoss(false)
                logEvent("worldBoss.error", {reason="update-failed"})
            end
        end
        s.run = game:GetService("RunService")
        s.bound = pcall(function() s.run:BindToRenderStep(BIND, 191, step) end)
        if not s.bound then
            task.spawn(function()
                while session == s and S.Running do step(.05); task.wait(.05) end
            end)
        end
        return true
    end
end

-- A raid result has its own Retry control. The countdown text, changing
-- button instances and a callback return do not signify a new result.
do
    local current, watching
    local stats = S.Retry

    local function target(content)
        local retry = oneChild(content, "Retry")
        if not retry or not retry:IsA("GuiObject") then return end
        local reach = oneChild(retry, "Reach")
        if not reach or not reach:IsA("TextButton") or not enabledButton(reach)
            or sensitiveUI(reach) or (retry:IsA("GuiButton") and not enabledButton(retry)) then return end
        if not Recovery.screenCenter(reach) then return end
        -- Inspect only this action. A paid Skip or Leave beside Retry is
        -- independent, and a time remaining in the caption is normal.
        local nodes = retry:GetDescendants()
        table.insert(nodes, retry)
        for _, node in ipairs(nodes) do
            if node:IsA("TextBox") or excludedNode(node) then return end
            if visible(node) then
                if node ~= reach and node ~= retry and node:IsA("GuiButton") then return end
                local label = isText(node) and clean(node.Text) or ""
                local text = clean(node.Name) .. " " .. label
                for _, word in ipairs({"robux", "$", "price", "cost", "buy", "purchase", "currency",
                    "premium", "gamepass", "shop", "paid", "skip", "leave", "coin", "gem", "subscribe", "\u{e002}"}) do
                    if text:find(word, 1, true) then return end
                end
            end
        end
        return reach
    end

    local function busy()
        return not S.Running or S.Learning or (S.Guidance and not S.Guidance.Enabled)
            or S.RespawnBusy or S.DispatchDepth > 0 or tools.Held or Recovery.down
            or game:GetService("GuiService").MenuIsOpen or UIS:GetFocusedTextBox() or popupPending(nil)
    end
    local function send(result, button, epoch)
        local function valid()
            return S.AutoRetry and S.RetryEpoch == epoch and current == result
                and not result.manual and not busy() and Actions.resultsVisible() == result.content
                and target(result.content) == button
        end
        local function dispatched()
            -- Commit before invoking game code, which can yield, throw, hide
            -- the panel or rebuild Reach while the countdown is still running.
            result.sent = true
            stats.status, stats.attempts = "dispatched", stats.attempts + 1
            stats.lastDelayMs = math.floor((os.clock() - result.seen) * 1000 + .5)
            interaction("retry.attempt", {attempt=stats.attempts, delayMs=stats.lastDelayMs,
                path=pathText(objectPath(button)), event="Activated"})
        end
        local ok, sent = pcall(press, button, "Activated", S.LastInput, nil, epoch, "auto-retry", valid, dispatched)
        if current ~= result or epoch ~= S.RetryEpoch or result.manual then return end
        result.pending = false
        if not ok or not sent then
            stats.status = result.sent and "unconfirmed" or "blocked"
        end
    end
    local function poll()
        if current and not visible(current.content) then current = nil end
        if not S.AutoRetry then return end
        local content = Actions.resultsVisible()
        if not content then stats.status = "waiting"; return end
        if not current then current = {content=content, seen=os.clock()} end
        if current.sent or current.manual or current.pending then return end
        local button = target(content)
        if not button or not S.LastInput then stats.status = "blocked"; return end
        if busy() then stats.status = "paused"; return end
        -- A pending passive Rebirth observation is unrelated to this result.
        if S.Observation then S.CancelObservation("raid-results") end
        current.pending = true
        task.spawn(send, current, button, S.RetryEpoch)
    end
    local function watch()
        if watching then return end
        watching = true
        task.spawn(function()
            while S.Running and (S.AutoRetry or current) do
                if not pcall(poll) then stats.status = "blocked" end
                task.wait(.05)
            end
            watching = false
        end)
    end
    function Actions.manualRetry(input)
        local content = Actions.resultsVisible()
        if not content then return false end
        local button = target(content)
        if not button or passiveCandidate(input, true) ~= button then return false end
        current = {content=content, manual=true}
        if S.AutoRetry then stats.status = "manual" end
        if tools.RecordEvents then interaction("retry.manual", {path=pathText(objectPath(button))}) end
        watch()
        return true
    end
    function Actions.setRetry(value)
        if S.AutoRetry == value then return end
        S.AutoRetry, S.RetryEpoch = value, S.RetryEpoch + 1
        if current and not (current.sent or current.manual) then current = nil end
        stats.status = not value and "off" or current and (current.manual and "manual" or "dispatched") or "waiting"
        logEvent("toggle.retry", {enabled=value})
        if value then watch() end
    end
    function Actions.retrySummary()
        local labels = {off="OFF", waiting="Chờ kết quả", dispatched="Đã bấm", manual="Đã chạm tay",
            paused="Tạm nghỉ", blocked="Chờ nút Retry", unconfirmed="Chưa xác nhận"}
        return labels[stats.status] .. " · " .. stats.attempts .. " lần"
    end
end

-- Shared hub adapter. Plain closure calls; native controls use this same API.
local function featureAvailability(id)
    if not S.Running then return false, "Module has stopped. Reload it first." end
    if (id == "auto-rebirth" or id == "auto-open-three" or id == "auto-respawn" or id == "auto-skill"
        or id == "auto-world-boss" or id == "auto-retry") and type(getconnections) ~= "function" then
        return false, "Executor does not provide getconnections."
    end
    if (id == "learn-opener" or id == "record-events" or id == "auto-rush") and type(playerGui.GetGuiObjectsAtPosition) ~= "function" then
        return false, "GUI hit testing is unavailable."
    end
    if id == "save-opener" and not (S.Learning and S.Pick) then
        return false, "Choose a game menu icon first."
    end
    if id == "cancel-picker" and not S.Learning then return false, "No selection is in progress." end
    if id == "clear-opener" and not S.OpenPath then return false, "No saved opener to clear." end
    return true
end

-- The module owns the workflow; the hub renders it above the game as a small
-- movable guide. Reading this contract never clicks, selects or enables a tool.
local function guideAction(id, label, enabled)
    return {id = id, label = label, enabled = enabled ~= false}
end
local function guideView(guide, step, titleText, message, progress, actions)
    if guide.Step ~= step then
        logEvent("guide.step", {step = step, previous = guide.Step or "starting", token = guide.Token})
        guide.Step = step
    end
    return {id = "auto-rebirth", token = guide.Token, active = true, step = step,
        title = titleText, message = message, progress = progress, actions = actions or {}}
end
S.CancelGuidance = function(reason)
    local guide = S.Guidance
    if not guide then return true end
    S.Guidance = nil
    if S.Observation then S.CancelObservation("onboarding-cancelled") end
    if S.Learning then cancelLearning("onboarding-cancelled") end
    logEvent("guide.cancel", {reason = reason or "cancel", step = guide.Step or "starting",
        token = guide.Token, autoRebirth = S.AutoRebirth})
    return true
end
local function beginGuidance(reason, manual)
    if not S.Running then return false, "Module has stopped. Reload it first." end
    S.CancelGuidance("restarted")
    if S.Observation then S.CancelObservation("onboarding-started") end
    if S.Learning then cancelLearning("onboarding-started") end
    Recovery.cancel()
    S.AutoRebirth = false
    S.Epoch, S.EggEpoch, S.OpenFailures = S.Epoch + 1, S.EggEpoch + 1, 0
    S.GuidanceSequence = S.GuidanceSequence + 1
    S.Guidance = {Token = S.GuidanceSequence, Reason = reason, StartSequence = tools.InteractionSequence,
        Manual = manual == true, Enabled = false}
    logEvent("guide.start", {reason = reason, manual = manual == true, token = S.GuidanceSequence})
    if manual then startLearning() end
    refresh()
    return true, "Làm theo thanh hướng dẫn nhỏ để thiết lập Auto Rebirth."
end
S.GetGuidance = function()
    local guide = S.Guidance
    if not S.Running or not guide then return nil end
    if guide.Enabled then
        if S.AutoRebirth then
            return guideView(guide, "enabled", "Auto Rebirth đã bật",
                "Tự bấm Rebirth miễn phí khi icon đạt 100%. Giữ trạng thái Auto Fight sau Rebirth. Bấm Xong để chơi.", "3/3",
                {guideAction("done", "Xong"), guideAction("disable", "Tắt Auto Rebirth")})
        end
        return guideView(guide, "paused", "Auto Rebirth đang tạm dừng",
            "Lần thử chưa hoàn tất. Kiểm tra lại icon hoặc Copy log để xem tiến độ và thao tác đã gửi.", "3/3",
            {guideAction("retry", "Kiểm tra lại"), guideAction("copy-log", "Copy log")})
    end
    if S.Learning then
        if S.Pick then
            return guideView(guide, "review-selection", "Xác nhận icon đã chọn",
                "Đã chọn icon. Bấm Lưu icon này để giữ lựa chọn; bước này chưa xác minh nút mở được popup.", "2/3",
                {guideAction("save", "Lưu icon này"), guideAction("retake", "Chọn lại")})
        end
        local hint = "Chạm icon Rebirth ở menu game, không chạm nút xác nhận trong popup. Kéo thanh này nếu che icon."
        local kind = S.PickGesture and S.PickGesture.Kind
        if kind == "blocked" then hint = "Nút vừa chạm không phù hợp. Chạm icon Rebirth ở menu, tránh nút Auto, Skip hoặc mua hàng."
        elseif kind == "action" then hint = "Đó là nút xác nhận trong popup. Hãy chạm icon Rebirth ở menu game."
        elseif kind == "empty" or kind == "unsupported" then hint = "Chưa chọn được nút. Chạm đúng icon Rebirth ở menu; kéo thanh hướng dẫn nếu đang che icon."
        elseif kind == "unavailable" then hint = "Không đọc được nút tại điểm chạm. Hủy hướng dẫn và Copy log để kiểm tra hỗ trợ của executor." end
        return guideView(guide, "select", "Chọn icon Rebirth ở menu", hint, "1/3",
            {guideAction("retake", "Chọn lại"), guideAction("natural", "Học bằng thao tác")})
    end
    local available = featureAvailability("auto-rebirth")
    if not available then
        return guideView(guide, "capability", "Chưa thể bật Auto Rebirth",
            "Executor chưa cung cấp getconnections. Chức năng chưa thể gọi nút Rebirth; Copy log để kiểm tra.", "1/3",
            {guideAction("copy-log", "Copy log")})
    end
    local opener = findOpener()
    if opener then
        local manual = S.LearnedProfile and S.LearnedProfile.origin == "manual"
        local message = manual
            and "Đã lưu icon bạn chọn. Hub sẽ mở popup khi icon Rebirth đạt 100%."
            or "Đã xác định nút mở. Bật Auto Rebirth để mở popup khi icon đạt 100%."
        return guideView(guide, "ready", "Sẵn sàng bật Auto Rebirth", message, "3/3",
            {guideAction("enable", "Bật Auto Rebirth"), guideAction("manual", "Chọn icon khác")})
    end
    if not tools.RecordEvents then
        return guideView(guide, "recorder", "Bật ghi nhận thao tác",
            "Ghi nhận đang OFF. Bật để học từ một lần chạm icon Rebirth bình thường, hoặc chọn icon thủ công.", "1/3",
            {guideAction("enable-recording", "Bật ghi nhận"), guideAction("manual", "Chọn thủ công")})
    end
    local canObserve = featureAvailability("record-events")
    if not canObserve then
        return guideView(guide, "capability", "Chưa đọc được nút trong game",
            "Executor chưa hỗ trợ dò nút tại vị trí chạm. Copy log để kiểm tra; chưa thể học hoặc chọn icon.", "1/3",
            {guideAction("copy-log", "Copy log")})
    end
    if S.Observation then
        return guideView(guide, "observing", "Đang kiểm tra popup Rebirth",
            "Đợi nút Rebirth miễn phí xuất hiện. Script chỉ học khi xác nhận đúng lần chạm vừa rồi; Auto Rebirth vẫn OFF.", "2/3",
            {guideAction("waiting", "Đang kiểm tra", false), guideAction("manual", "Chọn thủ công")})
    end
    local _, count = visibleAction()
    if count > 0 or popupPending(nil) then
        return guideView(guide, "close-popup", count > 1 and "Đóng các popup Rebirth" or "Đóng popup Rebirth trước",
            "Đóng bảng Rebirth bằng nút của game. Sau đó chạm icon Rebirth ở menu một lần để học nút mở.", "1/3",
            {guideAction("manual", "Chọn thủ công"), guideAction("retry", "Kiểm tra lại")})
    end
    local message = "Chạm icon Rebirth ở menu một lần rồi thả tay. Đợi popup Rebirth xuất hiện, không cần Choose/Save."
    local latest = tools.InteractionEvents[#tools.InteractionEvents]
    if latest and latest.seq > guide.StartSequence and latest.kind == "interaction.rejected" then
        local reason = latest.details and latest.details.reason
        if reason == "dragged-gesture" or reason == "no-click-signal" then
            message = "Chạm nhanh rồi thả icon Rebirth, không kéo icon. Có thể dùng Chọn thủ công nếu game không phát sự kiện chạm."
        elseif reason == "ambiguous-popup" then
            message = "Có nhiều nút Rebirth nên chưa thể học. Đóng các popup rồi thử lại icon Rebirth ở menu."
        else
            message = "Chưa xác nhận được lần mở popup. Thử lại icon Rebirth ở menu, đợi nút miễn phí xuất hiện, hoặc dùng Chọn thủ công."
        end
    end
    return guideView(guide, "observe", "Chạm icon Rebirth trong game", message, "1/3",
        {guideAction("manual", "Chọn thủ công"), guideAction("retry", "Thử lại")})
end
S.RunGuidanceAction = function(id)
    if type(id) ~= "string" or not S.Running then return false, "Hướng dẫn không còn hoạt động." end
    local guide = S.Guidance
    if not guide then return false, "Hướng dẫn không còn hoạt động." end
    if id == "cancel" then
        S.CancelGuidance("user-cancelled")
        return true, "Đã đóng hướng dẫn và bỏ lựa chọn chưa lưu."
    end
    local view, permitted = S.GetGuidance(), false
    for _, action in ipairs(view and view.actions or {}) do
        if action.id == id and action.enabled ~= false then permitted = true; break end
    end
    if not permitted then return false, "Thao tác không phù hợp với bước hiện tại." end
    logEvent("guide.action", {action = id, step = guide.Step, token = guide.Token})
    if id == "done" then
        S.Guidance = nil
        logEvent("guide.complete", {autoRebirth = S.AutoRebirth, token = guide.Token})
        return true, "Auto Rebirth tiếp tục chạy; hub đã thu thành icon."
    elseif id == "disable" then
        return S.SetFeature("auto-rebirth", false)
    elseif id == "copy-log" then
        local copied = S.CopyLogs()
        return copied, copied and "Đã copy log chẩn đoán."
            or "Clipboard chưa hỗ trợ; log đã in ra console của executor."
    elseif id == "enable-recording" then
        local ok, reason = S.SetFeature("record-events", true)
        if not ok then return false, reason end
        guide.StartSequence = tools.InteractionSequence
    elseif id == "manual" or id == "retake" then
        local ok, reason = featureAvailability("learn-opener")
        if not ok then return false, reason end
        if S.Learning then cancelLearning("guided-retake") end
        guide.Manual = true
        startLearning()
    elseif id == "save" then
        local ok, reason = saveOpener()
        if not ok then return false, reason end
        guide.Manual = false
    elseif id == "natural" or id == "retry" then
        if S.Learning then cancelLearning("guided-natural") end
        if S.Observation then S.CancelObservation("guided-retry") end
        guide.Manual, guide.Enabled, guide.StartSequence = false, false, tools.InteractionSequence
    elseif id == "enable" then
        local opener = findOpener()
        if not opener then return false, "Icon đã thay đổi. Hãy học hoặc chọn lại icon." end
        local ok, reason = S.SetFeature("auto-rebirth", true)
        if not ok or not S.AutoRebirth then return false, reason or "Chưa bật được Auto Rebirth." end
        guide.Enabled = true
    end
    S.GetGuidance()
    refresh()
    return true
end

local FEATURES = {
    {id = "auto-rebirth", label = "Auto Rebirth", description = "Tự bấm Rebirth miễn phí khi icon đạt 100%. Giữ trạng thái Auto Fight sau Rebirth.", group = "Automation", kind = "toggle", field = "AutoRebirth"},
    {id = "setup-rebirth", label = "Thiết lập Auto Rebirth", description = "Hướng dẫn từng bước; hub thu nhỏ để chạm icon, học nút mở rồi bật Auto Rebirth.", group = "Bắt đầu", kind = "action"},
    {id = "auto-world-boss", label = "Auto World Boss", description = "Áp sát, giữ hướng nhìn về boss và dùng skill. Về Home tự đóng cửa sổ mới và chạy về neo.", group = "Automation", kind = "toggle", field = "AutoWorldBoss"},
    {id = "auto-open-three", label = "Auto Open 3", description = "Attempt only one exact enabled Open 3 control in a visible egg popup; at least 1.5 seconds apart.", group = "Automation", kind = "toggle", field = "AutoOpenThree"},
    {id = "auto-respawn", label = "Auto Farm", description = "Tự hồi sinh khi kẹt map 60 giây với Auto Fight ON.", group = "Automation", kind = "toggle", field = "AutoRespawn"},
    {id = "auto-rush", label = "Auto Rush", description = "Chạm bong bóng x2/x3 khi xuất hiện.", group = "Automation", kind = "toggle", field = "AutoRush"},
    {id = "auto-retry", label = "Auto Retry", description = "Bấm Retry ngay khi có kết quả Raid, không chờ đếm ngược.", group = "Automation", kind = "toggle", field = "AutoRetry"},
    {id = "auto-skill", label = "Auto Skill", description = "Dùng kỹ năng khi nút đã hồi, kể cả khi Auto Fight tắt.", group = "Automation", kind = "toggle", field = "AutoSkill"},
    {id = "learn-opener", label = "Choose opener", description = "Select the game's menu icon without activating it.", group = "Phát triển", kind = "action"},
    {id = "save-opener", label = "Save selection", description = "Keep the selected menu button as the opener.", group = "Phát triển", kind = "action"},
    {id = "cancel-picker", label = "Cancel selection", description = "Exit selection and keep the previous saved opener.", group = "Phát triển", kind = "action"},
    {id = "clear-opener", label = "Clear binding", description = "Forget the saved opener and pause Auto Rebirth.", group = "Phát triển", kind = "action"},
    {id = "cycle-open-mode", label = "Opener event", description = "Cycle Auto, Click and Activated for the menu opener.", group = "Phát triển", kind = "action"},
    {id = "cycle-click-mode", label = "Action event", description = "Cycle Auto, Click and Activated for the popup button.", group = "Phát triển", kind = "action"},
}

S.GetFeatures = function()
    local result = {}
    for _, definition in ipairs(FEATURES) do
        local feature = {}
        for key, value in pairs(definition) do if key ~= "field" then feature[key] = value end end
        if definition.field then feature.enabled = S[definition.field] == true end
        feature.available, feature.reason = featureAvailability(definition.id)
        if definition.id == "auto-respawn" then
            local choice = string.upper(S.RespawnFight)
            feature.description = S.RespawnDetail or feature.description
            feature.shortDescription = S.RespawnShort or "Kẹt 60s → hồi sinh"
            feature.configureWhileOff = true
            feature.inlineActions = {{id="auto-respawn-fight", label="Auto Fight sau hồi sinh · " .. choice,
                shortLabel="Fight " .. choice, kind="action", scope="game", available=not S.RespawnBusy,
                reason=S.RespawnBusy and "Đang hồi sinh." or ""}}
        end
        if definition.id == "auto-rebirth" and S.AutoRebirth and S.RebirthGate then
            local gate = S.RebirthGate
            local issue = ({
                ["invalid-action"] = "Chưa nhận ra nút Rebirth miễn phí trong popup.",
                ["action-disabled"] = "Nút Rebirth chưa nhận thao tác.",
                ["not-dispatched"] = "Chưa bấm được Rebirth. Kiểm tra Action event và báo cáo phiên.",
                ["opener-not-dispatched"] = "Chưa mở được popup. Kiểm tra Opener event.",
                ["opener-mismatch"] = "Icon đã lưu khác icon Rebirth 100%. Hãy chọn lại icon.",
                ["ambiguous-popup"] = "Có nhiều mục tiêu Rebirth. Hãy đóng các popup thừa.",
                ["missing-badge"] = "Chưa thấy phần trăm trên icon Rebirth.",
                ["ambiguous-badge"] = "Có nhiều nhãn phần trăm trên icon Rebirth.",
                ["badge-incomplete"] = "Rebirth " .. tostring(gate.percent) .. "% · Chờ 100%.",
            })[gate.reason]
            if issue then feature.description = issue end
        end
        if definition.id == "auto-rebirth" and feature.enabled and Recovery.deferred then
            feature.description = Recovery.deferred.reason == "anti-afk" and "Chờ Anti-AFK nhả thao tác."
                or "Chờ nhân vật đứng yên để Rebirth."
        end
        if definition.id == "auto-rebirth" and feature.enabled and Recovery.status then
            feature.description = Recovery.status.message
        end
        if definition.id == "auto-rebirth" and feature.enabled and Recovery.pending
            and not Recovery.pending.resetAt and S.RebirthAttempt and S.RebirthAttempt.tapStatus == "own-ui" then
            feature.description = "Hub đang che nút Rebirth. Thu gọn Hub để thử lại."
        end
        if definition.id == "auto-rush" then
            feature.description = Actions.rushSummary()
            feature.shortDescription = Actions.rushSummary(true)
        elseif definition.id == "auto-world-boss" and feature.enabled then
            feature.description = Actions.bossSummary()
            feature.shortDescription = feature.description
        elseif definition.id == "auto-retry" and feature.enabled then
            feature.description = Actions.retrySummary()
        elseif definition.id == "auto-skill" and feature.enabled then
            feature.description = Actions.skillSummary()
        end
        if definition.id == "cycle-open-mode" then feature.label = "Opener event: " .. S.OpenMode end
        if definition.id == "cycle-click-mode" then feature.label = "Action event: " .. S.Mode end
        table.insert(result, feature)
    end
    if not HUB_TOOLS then
        for _, feature in ipairs(tools.GetFeatures()) do table.insert(result, feature) end
    end
    return result
end

S.SetFeature = function(id, value)
    if not S.Running then return false, "Module has stopped." end
    if tools.Owns(id) then return tools.SetFeature(id, value) end
    if type(value) ~= "boolean" then return false, "Feature value must be a boolean." end
    if id ~= "auto-rebirth" and id ~= "auto-open-three" and id ~= "auto-respawn" and id ~= "auto-rush" and id ~= "auto-skill" and id ~= "auto-retry"
        and id ~= "auto-world-boss" then
        return false, "Unknown toggle: " .. safeText(id)
    end
    if value then
        local available, reason = featureAvailability(id)
        if not available then return false, reason end
    end
    if id == "auto-rush" then
        Actions.setRush(value)
    elseif id == "auto-world-boss" then
        local ok, reason = Actions.setBoss(value)
        if not ok then return false, reason end
    elseif id == "auto-retry" then
        Actions.setRetry(value)
    elseif id == "auto-skill" then
        Actions.setSkill(value)
    elseif id == "auto-respawn" then
        Respawn.set(value)
        logEvent("toggle.respawn", {enabled = S.AutoRespawn})
    elseif id == "auto-open-three" then
        S.AutoOpenThree, S.AutoOpen3 = value, value
        S.EggEpoch = S.EggEpoch + 1
        -- Keep the current cooldown/backoff across rapid OFF and ON taps.
        S.EggStatus = value and "Waiting for a visible, enabled egg Open 3 control." or "OFF"
        logEvent("toggle.open_three", {enabled = value})
    else
        if value and S.Embedded and not findOpener() and not awaitingKnownStructure()
            and not (resolvePath(POPUP_CONTENT) and visibleAction()) then
            return beginGuidance("auto-rebirth-requested", false)
        end
        if not value and S.Guidance then S.CancelGuidance("auto-rebirth-disabled") end
        if not value then Recovery.cancel() end
        if value and not S.AutoRebirth then
            S.RebirthPace = {resets = 0}
            S.OpenSnapshot, S.RebirthGate = nil, nil
        end
        S.AutoRebirth = value
        if value and S.Guidance then S.Guidance.Enabled = true end
        S.Epoch = S.Epoch + 1
        S.OpenFailures = 0
        logEvent("toggle.rebirth", {enabled = value, reason = "feature-api"})
        report(value and "Dang tim/kiem tra nut Rebirth..." or "Auto Rebirth: OFF")
    end
    refresh()
    return true
end

S.RunAction = function(id)
    if not S.Running then return false, "Module has stopped." end
    if not HUB_TOOLS and tools.Owns(id) then return tools.RunAction(id) end
    if id == "auto-respawn-fight" then
        if S.RespawnBusy then return false, "Đang hồi sinh." end
        S.RespawnFight = S.RespawnFight == "on" and "off" or "on"
        logEvent("respawn.preference", {fightAfter=S.RespawnFight})
        return true, "Auto Fight sau hồi sinh · " .. string.upper(S.RespawnFight)
    end
    local known = false
    for _, feature in ipairs(FEATURES) do
        if feature.id == id and feature.kind == "action" then known = true; break end
    end
    if not known then return false, "Unknown action: " .. safeText(id) end
    local available, reason = featureAvailability(id)
    if not available then return false, reason end
    if id == "setup-rebirth" then
        return beginGuidance("setup-action", false)
    elseif id == "learn-opener" then
        if S.Embedded then return beginGuidance("advanced-picker", true) end
        if not S.Learning then startLearning() end
        return true, "Tap the game menu icon, then choose Save selection."
    elseif id == "save-opener" then
        return saveOpener()
    elseif id == "cancel-picker" then
        S.CancelSelection("feature-api")
        return true, "Selection cancelled. Saved opener kept."
    elseif id == "clear-opener" then
        S.CancelGuidance("binding-cleared")
        S.CancelObservation("binding-cleared")
        S.LearnedProfile = nil
        S.Target, S.Bar, S.PopupScope, S.ValidatedActionPath = nil, nil, nil, nil
        S.ObserverState = tools.RecordEvents and "waiting" or "disabled"
        S.ObserverReason = tools.RecordEvents and "Binding cleared. A normal Rebirth click can teach a new one."
            or "Binding cleared. Passive recording is OFF."
        if S.Learning then cancelLearning("clear-binding") end
        S.OpenPath, S.OpenButton, S.OpenInput = nil, nil, nil
        S.OpenFailures, S.OpenNext = 0, "Activated"
        S.SetFeature("auto-rebirth", false)
        logEvent("opener.clear", {source = "feature-api"})
        report("Đã xóa nút đã lưu. " .. Recovery.learnHint())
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
    Recovery.cancel()
    S.AutoRebirth, S.AutoOpenThree, S.AutoOpen3 = false, false, false
    Actions.setRush(false)
    Actions.setSkill(false)
    Actions.setBoss(false)
    Actions.setRetry(false)
    tools.RelocateCancel()
    if not HUB_TOOLS then tools.StopAll() end
    Respawn.set(false)
    S.CancelGuidance("stop-all")
    S.CancelObservation("stop-all")
    S.ObserverState, S.ObserverReason = "disabled", "Stop All disabled recording and every automation."
    S.EggEpoch, S.EggStatus = S.EggEpoch + 1, "OFF"
    S.Epoch = S.Epoch + 1
    cancelLearning("stop-all")
    afkStatus.Text = "AFK: OFF"
    report("Da dung tat ca tinh nang. Co the bat lai trong bang dieu khien.")
    refresh()
    logEvent("automation.stop_all", {heldInput = tools.Held})
    if tools.Held then return false, "Automation stopped, but the executor did not release held input." end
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
    local state = not S.Running and "stopped" or S.Learning and "selecting" or S.Observation and "observing"
        or (S.AutoRebirth or tools.AntiAFK or S.AutoOpenThree or S.AutoRespawn or S.AutoRush or S.AutoSkill or S.AutoRetry or S.AutoWorldBoss) and "active" or S.LearnedProfile and "learned"
        or tools.RecordEvents and "waiting" or "disabled"
    return {
        status = state,
        detail = (S.ObserverReason or "") .. "\n" .. (S.StatusText or "") .. "\nEgg: " .. S.EggStatus,
        metrics = {
            {label = "Auto Rush", value = Actions.rushSummary()},
            {label = "Nút Rush", value = Actions.rushInputSummary()},
            {label = "Auto World Boss", value = Actions.bossSummary() .. " · " .. S.WorldBoss.casts
                .. " skill · " .. S.WorldBoss.returns .. " lần về neo"},
            {label = "Auto Retry", value = Actions.retrySummary()},
            {label = "Phát hiện", value = S.Rush.detected .. " · đã thử " .. S.Rush.bubbles .. " · " .. S.Rush.attempts .. " lần chạm"},
            {label = "Chưa xác nhận", value = S.Rush.unconfirmed .. " · tỷ lệ xác nhận "
                .. (S.Rush.confirmationRate and string.format("%.1f%%", S.Rush.confirmationRate) or "—")},
            {label = "Auto Skill", value = Actions.skillSummary()},
            {label = "Auto Farm", value = S.RespawnState .. " · " .. S.RespawnRecoveries .. " lần · Fight " .. string.upper(S.RespawnFight)},
            {label = "Observer", value = S.ObserverState},
            {label = "Onboarding", value = S.Guidance and S.Guidance.Step or "Inactive"},
            {label = "Profile origin", value = S.LearnedProfile and S.LearnedProfile.origin or "None"},
            {label = "Reset/phút", value = S.RebirthPace.perMinute
                and string.format("%.1f · %d lần reset", S.RebirthPace.perMinute, S.RebirthPace.resets)
                or (S.RebirthPace.resets .. "/2 lần reset để tính tốc độ")},
            {label = "Open 3 attempts / UI cycles", value = S.EggAttempts .. " / " .. S.EggCycles},
            {label = "Rebirth attempts", value = S.Attempts},
            {label = "Level", value = S.LastLevel and (S.LastLevel.Current .. "/" .. S.LastLevel.Required) or "Unread"},
            {label = "Interaction events", value = #tools.InteractionEvents},
            {label = "Saved opener", value = S.OpenPath and pathText(S.OpenPath) or "Not learned yet"},
        },
        warning = "Experimental local UI evidence. A learned transition or callback return does not confirm server rebirth, hatch or rewards.",
        lastError = S.LastError,
    }
end

task.spawn(function()
    while S.Running do
        local guidancePending = S.Guidance and not S.Guidance.Enabled
        local delay = 0.25
        if S.AutoRebirth and not S.BossBusy and not S.RespawnBusy and not S.Learning and not S.Observation and not guidancePending then
            local epoch = S.Epoch
            local ok, result = pcall(tickRebirth, epoch)
            if not Recovery.pending then disconnectReset() end
            S.RebirthBusy = false
            if ok then
                delay = result or CONFIG.RebirthRescan
                if not Recovery.retryAt then Recovery.backoff = nil end
            elseif rebirthActive(epoch) then
                S.LastError = safeText(result)
                logEvent("automation.error", {error = S.LastError})
                Recovery.backoff = math.min(CONFIG.MaxBackoff, Recovery.backoff and Recovery.backoff * 2 or CONFIG.ErrorBackoff)
                local reason = Recovery.opening and "opener-error" or "rebirth-error"
                local message = Recovery.pending and "Lỗi xử lý. Đang chờ xác nhận từ game."
                    or "Lỗi xử lý. Kiểm tra lại sau " .. Recovery.backoff .. " giây."
                Recovery.wait(reason, message, Recovery.backoff)
                warn("[Samurai Rebirth] " .. tostring(result))
            end
            Recovery.opening = nil
        end
        task.wait(math.max(0.05, delay))
    end
end)

-- Waiting for a Rebirth popup can take several seconds. Schedule eggs from
-- their own dispatch deadline without accelerating Rebirth or overlapping eggs.
task.spawn(function()
    while S.Running do
        if S.AutoOpenThree and not S.BossBusy and not S.RespawnBusy and not S.Learning and not S.Observation and not (S.Guidance and not S.Guidance.Enabled) then
            local ok, err = pcall(tickEgg)
            if not ok and S.Running then
                S.LastError = safeText(err)
                S.EggStatus = "Open 3 error; waiting before retry: " .. S.LastError
                S.EggNextAt = os.clock() + CONFIG.EggBackoff
                logEvent("egg.error", {error = S.LastError, serverHatchConfirmed = false})
            end
        end
        task.wait(S.AutoOpenThree and math.max(0.25, S.EggNextAt - os.clock()) or 0.25)
    end
end)

end

HUB_MODULES["steal-a-superpower"] = function(HUB_TOOLS)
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

end

-- Roblox Hub runtime v2.17.3. Build with tools/release.py package-hub.
-- HUB_VERSION, HUB_CATALOG and HUB_MODULES are injected at build time.
-- All modules are local. Only explicit Telegram delivery uses outbound HTTP.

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

local priorPreferences = type(previous) == "table" and previous.Preferences or nil
local H = {
    Running = true, Status = "booting", Version = HUB_VERSION,
    Saved = saved, Logs = {}, LogLimit = 150, Sequence = 0,
    Connections = {}, Epoch = 0, Collapsed = false,
    Active = nil, Pending = nil, Catalog = HUB_CATALOG,
    Preferences = {Favorites = {}}, Query = "", Tab = "all", Busy = {}, CardConnections = {},
}
env[HUB_KEY] = H
local player, playerGui, gui, panel, body, title, statusLabel, gameLabel, collapseButton, launcher, launcherDot
local render, layout, clearCards, renderGuidance
local openTelegram, closeTelegram, refreshTelegram, telegram
if type(priorPreferences) == "table" and type(priorPreferences.Favorites) == "table" then
    local count = 0
    for key, value in pairs(priorPreferences.Favorites) do
        if type(key) == "string" and #key <= 128 and value == true and count < 128 then
            H.Preferences.Favorites[key] = true
            count = count + 1
        end
    end
end
local started = os.clock()

local function text(value, limit)
    local ok, result = pcall(tostring, value)
    result = ok and result:gsub("[%c]", " ") or "<unreadable>"
    result = result:gsub("%d+:[%w_%-]+", function(candidate)
        return #candidate >= 22 and "<redacted>" or candidate
    end)
    limit = limit or 300
    if #result <= limit then return result end
    local cut = math.max(0, limit - 3)
    local ok, length = pcall(utf8.offset, result, 0, cut + 1)
    if ok and length and length <= cut then cut = length - 1 end
    return result:sub(1, cut) .. "..."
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
    if render then render() end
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
        fields[key] = copyData(handle.Raw[key])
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
    if H.Shared then
        table.insert(lines, H.Shared.AfkLog())
        if H.Shared.AutoRelocate then table.insert(lines, "Auto Relocate · " .. H.Shared.RelocateSummary()) end
        if H.Shared.ForceLandscape then table.insert(lines, "Force Landscape · " .. H.Shared.LandscapeSummary()) end
        table.insert(lines, "Recording=" .. tostring(H.Shared.RecordEvents) .. " | events=" .. #H.Shared.InteractionEvents)
        local t = H.Shared.Telegram.Status()
        table.insert(lines, "Telegram=" .. tostring(t.enabled) .. " | " .. t.status)
    end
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
    if not H.Running then return false end
    local collapsed = value == true
    local guidance = H.GetGuidance and H.GetGuidance()
    if not collapsed and guidance and H.Active and type(H.Active.Raw.RunGuidanceAction) == "function" then
        local ok, result = pcall(H.Active.Raw.RunGuidanceAction, "cancel")
        if not ok or result == false then log("guidance.cancel_error", result); return false end
        H.Guidance = nil
    end
    -- Guided picking keeps its shield and observers while only the large board
    -- is hidden. Ordinary collapse still cancels an unguided selection.
    if collapsed and not guidance and H.Active and type(H.Active.Raw) == "table" then
        local hide = H.Active.Entry.runtime.hideMethod
        if hide and type(H.Active.Raw[hide]) == "function" then
            local ok, result = pcall(H.Active.Raw[hide], "hub-hidden")
            if not ok or result == false then
                log("module.hide_error", result)
                return false
            end
        end
    end
    if collapsed and closeTelegram then closeTelegram() end
    H.Collapsed = collapsed
    if collapsed and H.Search then pcall(function() H.Search:ReleaseFocus() end) end
    if panel then panel.Visible = not collapsed end
    if launcher then launcher.Visible = collapsed end
    if layout then layout() end
    if render then render() end
    return true
end

function H.StopModule(reason)
    if closeTelegram then closeTelegram() end
    if H.Shared then
        local stopped, detail = H.Shared.Stop(reason == "reload")
        if not stopped then
            setStatus("error", detail)
            return false
        end
        H.Shared = nil
    end
    if reason ~= "reload" and telegram then telegram.Clear(); telegram = nil end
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
    H.Busy = {}
    H.GuidanceBusy = false
    if clearCards then clearCards() end
    if H.Running then
        setStatus("stopped", "Da dung cong cu. Reload de nap lai.")
        H.SetCollapsed(false)
    end
    return true
end

function H.Stop(reason)
    if not H.Running and not H.Active and not H.Pending and not H.Shared then return true end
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
    if clearCards then clearCards() end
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
    return H.SetCollapsed(not H.Collapsed)
end

-- Game adapters supply only game-specific features. Shared tools keep the
-- same ids, lifetime and dispatch path with or without a registered game.
local function notify(message, kind)
    H.Notice = {Message = text(message, 180), Kind = kind or "info", Until = os.clock() + 6}
    if render then render() end
end

local function trimQuery(value)
    value = tostring(value or ""):gsub("[%c]", " ")
    local ok, offset = pcall(utf8.offset, value, 121)
    return ok and offset and value:sub(1, offset - 1) or (ok and value or value:sub(1, 120))
end

local function gameFeatures()
    local handle, result = H.Active, {}
    if not handle or not validHandle(handle) or type(handle.Raw) ~= "table" then return result end
    local get = handle.Raw.GetFeatures
    if type(get) ~= "function" then return result end
    local ok, features = pcall(get)
    if not ok or type(features) ~= "table" then
        local detail = text(features)
        if H.LastAdapterError ~= detail then log("adapter.read_error", detail); H.LastAdapterError = detail end
        return result
    end
    H.LastAdapterError = nil
    local seen = {}
    for _, feature in ipairs(features) do
        if #result >= 40 then break end
        if type(feature) == "table" and type(feature.id) == "string" and #feature.id <= 48
            and feature.id:match("^[%w_%-]+$") and not seen[feature.id]
            and not (H.Shared and H.Shared.Owns(feature.id))
            and (feature.kind == "toggle" or feature.kind == "action") then
            seen[feature.id] = true
            -- A toggle may expose two contextual actions without adding cards,
            -- separate favorites or entries to the active-feature count.
            local inline
            if feature.kind == "toggle" and type(feature.inlineActions) == "table" then
                inline = {}
                local prefix = feature.id .. "-"
                for i, action in ipairs(feature.inlineActions) do
                    if i > 2 then break end
                    if type(action) == "table" and type(action.id) == "string" and #action.id <= 48
                        and action.id:sub(1, #prefix) == prefix and action.id:match("^[%w_%-]+$")
                        and not seen[action.id] and not (H.Shared and H.Shared.Owns(action.id)) then
                        seen[action.id] = true
                        table.insert(inline, {id = action.id, label = text(action.label or action.id, 48),
                            shortLabel = type(action.shortLabel) == "string" and text(action.shortLabel, 16) or nil,
                            scope = "game", kind = "action", available = action.available ~= false,
                            reason = text(action.reason or "", 180)})
                    end
                end
            end
            table.insert(result, {
                id = feature.id, scope = "game", label = text(feature.label or feature.id, 80),
                shortDescription = type(feature.shortDescription) == "string" and text(feature.shortDescription, 80) or nil,
                description = text(feature.description or "", 180), group = text(feature.group or "Tools", 48),
                kind = feature.kind, enabled = feature.enabled == true, available = feature.available ~= false,
                configureWhileOff = feature.configureWhileOff == true,
                inlineActions = inline, passive = feature.kind == "toggle" and feature.passive == true,
                legacyFavorite = type(feature.legacyFavorite) == "string" and feature.legacyFavorite or nil,
                reason = text(feature.reason or "", 180),
            })
        end
    end
    return result
end

function H.GetFeatures()
    local result = gameFeatures()
    if H.Shared and H.Shared.Running then
        for _, feature in ipairs(H.Shared.GetFeatures()) do
            table.insert(result, feature)
        end
    end
    return result
end
local function favoriteKey(id)
    if H.Shared and H.Shared.Owns(id) then return "shared:" .. id end
    return H.Selected and H.Selected.slug .. ":" .. id or id
end

-- Optional, game-owned onboarding. Presentation never invents readiness or
-- enables automation on its own; each action is revalidated by the module.
function H.GetGuidance()
    local handle = H.Active
    if not handle or not validHandle(handle) or type(handle.Raw) ~= "table"
        or type(handle.Raw.GetGuidance) ~= "function" then return nil end
    local ok, value = pcall(handle.Raw.GetGuidance)
    if not ok then
        if H.LastGuidanceError ~= text(value) then log("guidance.read_error", value); H.LastGuidanceError = text(value) end
        local hide = handle.Entry.runtime.hideMethod
        if hide and type(handle.Raw[hide]) == "function" then pcall(handle.Raw[hide], "guidance-read-error") end
        return nil
    end
    H.LastGuidanceError = nil
    if type(value) ~= "table" or value.active ~= true then return nil end
    local result = {id = text(value.id or "setup", 48), token = value.token,
        active = true, step = text(value.step or "", 48), title = text(value.title or "Hướng dẫn", 160),
        message = text(value.message or "", 640), progress = text(value.progress or "", 100), actions = {}}
    local seen = {}
    for index, action in ipairs(type(value.actions) == "table" and value.actions or {}) do
        if index > 8 or #result.actions >= 2 then break end
        if type(action) == "table" and type(action.id) == "string" and #action.id <= 48
            and action.id:match("^[%w_%-]+$") and not seen[action.id] then
            seen[action.id] = true
            table.insert(result.actions, {id = action.id, label = text(action.label or action.id, 100), enabled = action.enabled ~= false})
        end
    end
    return result
end

function H.RunGuidanceAction(id)
    if not H.Running or H.Pending or H.GuidanceBusy or type(id) ~= "string" then return false end
    local guidance, handle, epoch = H.GetGuidance(), H.Active, H.Epoch
    if not guidance or not handle or type(handle.Raw.RunGuidanceAction) ~= "function" then return false end
    local allowed = id == "cancel"
    for _, action in ipairs(guidance.actions) do if action.id == id and action.enabled then allowed = true end end
    if not allowed then return false end
    H.GuidanceBusy = true
    local ok, result, detail = pcall(handle.Raw.RunGuidanceAction, id)
    H.GuidanceBusy = false
    if H.Active ~= handle or H.Epoch ~= epoch or not H.Running then return false end
    if not ok or result == false then
        H.GuidanceError = text(not ok and result or detail or "Chưa thực hiện được. Hãy thử lại.", 400)
        log("guidance.action_error", id .. " | " .. H.GuidanceError)
        if render then render() end
        return false
    end
    H.GuidanceError = nil
    log("guidance.action", id)
    if id == "cancel" then return H.SetCollapsed(false) end
    if render then render() end
    return true
end

local function featureById(id, allowInline)
    for _, feature in ipairs(H.GetFeatures()) do
        if feature.id == id then return feature end
        if allowInline and (feature.enabled or feature.configureWhileOff) and feature.inlineActions then
            for _, action in ipairs(feature.inlineActions) do
                if action.id == id then return action end
            end
        end
    end
end

local function invokeFeature(id, kind, value)
    if not H.Running or H.Pending or H.Busy[id] then return false end
    local feature = featureById(id, kind == "action")
    if not feature or feature.kind ~= kind then return false end
    -- Turning an already-enabled feature OFF must remain possible even if its
    -- executor capability disappears in the middle of a session.
    if not feature.available and not (kind == "toggle" and value == false) then
        notify(feature.reason ~= "" and feature.reason or "Tính năng chưa sẵn sàng.", "warning")
        return false
    end
    local handle, epoch = H.Active, H.Epoch
    local method = kind == "toggle" and "SetFeature" or "RunAction"
    local owner = feature.scope == "shared" and H.Shared or (handle and handle.Raw)
    if not owner or type(owner[method]) ~= "function" then return false end
    H.Busy[id] = true
    if render then render() end
    local ok, result, detail = pcall(owner[method], id, value)
    H.Busy[id] = nil
    if H.Active ~= handle or H.Epoch ~= epoch or not H.Running then return false end
    if not ok or result == false then
        local reason = not ok and result or detail or "Module chưa thực hiện được thao tác."
        log("feature.error", id .. " | " .. text(reason))
        notify(reason, "warning")
        return false
    end
    if feature.scope == "game" and H.Shared then
        local current = featureById(id)
        if kind == "action" then
            H.Shared.Record("feature.action", {id=id})
        elseif current and current.enabled ~= feature.enabled then
            H.Shared.Record("feature.toggle", {id=id, enabled=current.enabled})
            H.Shared.Telegram.Notify(feature.label .. (current.enabled and " ON" or " OFF"))
        end
    end
    log(kind == "toggle" and "feature.toggle" or "feature.action", id .. (kind == "toggle" and ("=" .. tostring(value)) or ""))
    notify(detail or (feature.label .. (kind == "toggle" and (value and ": ON" or ": OFF") or ": đã gửi thao tác.")))
    if render then render() end
    return true
end

function H.SetFeature(id, enabled)
    if type(id) ~= "string" or type(enabled) ~= "boolean" then return false end
    return invokeFeature(id, "toggle", enabled)
end

function H.RunAction(id)
    if type(id) ~= "string" then return false end
    return invokeFeature(id, "action")
end

function H.StopAll()
    local handle = H.Active
    if not H.Running or (not H.Shared and not handle) then return false end
    if closeTelegram then closeTelegram() end
    local failure
    -- Attempt every stop even if an adapter throws or cannot release input.
    for _, owner in ipairs({H.Shared or false, handle and handle.Raw or false}) do
        if type(owner) == "table" then
            local ok, result, detail = pcall(owner.StopAll)
            if not ok or result == false then failure = not ok and result or detail or "Không dừng được tính năng." end
        end
    end
    if failure then
        log("features.stop_error", failure)
        notify(failure, "warning")
        return false
    end
    log("features.stop_all", H.Selected and H.Selected.slug or "shared")
    H.GuidanceError = nil
    notify("Đã tắt tất cả tính năng. Có thể bật lại từng mục.")
    return true
end

function H.SetQuery(value)
    H.Query = trimQuery(value)
    if H.Search and H.Search.Text ~= H.Query then H.Search.Text = H.Query end
    if H.ToolList then H.ToolList.CanvasPosition = Vector2.new(0, 0) end
    if render then render() end
    return true
end

function H.SetTab(value)
    if value ~= "all" and value ~= "shared" and value ~= "favorites" and value ~= "developer" and value ~= "diagnostics" then return false end
    H.Tab = value
    if value == "diagnostics" and H.Search then pcall(function() H.Search:ReleaseFocus() end) end
    if layout then layout() end
    if H.ToolList then H.ToolList.CanvasPosition = Vector2.new(0, 0) end
    if render then render() end
    return true
end

function H.ToggleFavorite(id)
    if not featureById(id) then return false end
    local key = favoriteKey(id)
    H.Preferences.Favorites[key] = not H.Preferences.Favorites[key] or nil
    log("preference.favorite", id .. "=" .. tostring(H.Preferences.Favorites[key] == true))
    if render then render() end
    return true
end

function H.CopyLogs()
    log("log.copy", "requested")
    local output = H.ExportLogs()
    for _, copy in ipairs({setclipboard or false, toclipboard or false}) do
        if type(copy) == "function" then
            local ok, result = pcall(copy, output)
            if ok and result ~= false then notify("Đã copy log hub và module."); return true end
            log("log.clipboard_error", result)
            output = H.ExportLogs()
        end
    end
    env.__ROBLOX_HUB_LAST_LOG = output
    warn(output)
    notify("Clipboard không khả dụng. Log đã lưu và in vào console.", "warning")
    return false
end

function H.Load()
    if not H.Running or H.Pending then return false end
    if not H.StopModule("reload") then return false end
    local selected, selectionError = selectGame(game.PlaceId)
    if telegram and (selected ~= H.Selected or selectionError) then
        telegram.Clear()
        telegram = nil
    end
    H.Selected = selected
    H.Notice = nil
    if not selectionError then
        H.Shared = createHubTools(player, playerGui, env, {
            hubVersion=H.Version, slug=selected and selected.slug, moduleVersion=selected and selected.version,
            gameName=selected and selected.name, guiName=selected and selected.runtime.guiName,
            settings=openTelegram, telegram=telegram, log=log,
            clear=function() H.Logs, H.LastModuleLog, env.__ROBLOX_HUB_LAST_LOG = {}, nil, nil end,
        })
        telegram = H.Shared.Telegram
        for _, feature in ipairs(H.Shared.GetFeatures()) do
            local oldKey = selected and selected.slug .. ":" .. feature.id
            if oldKey and H.Preferences.Favorites[oldKey] then
                H.Preferences.Favorites[favoriteKey(feature.id)] = true
                H.Preferences.Favorites[oldKey] = nil
            end
        end
    end
    if not selected then
        setStatus(selectionError and "error" or "unsupported",
            selectionError and "Registry trung PlaceId. Copy log de kiem tra."
                or "Đang dùng công cụ chung. Game này chưa có chế độ tự động riêng.")
        log("detect." .. (selectionError or "unsupported"), "PlaceId=" .. tostring(game.PlaceId))
        return not selectionError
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
    local ok, err = pcall(run, H.Shared)
    local handle = capture(selected)
    local function finishPending()
        if H.Pending == pending then H.Pending = nil end
    end
    local function cancelledStart()
        if H.Running and not pending.Cancelled and H.Epoch == epoch then return false end
        finishPending()
        -- Initialization and embedding may both yield. A cancelled owner must
        -- never restore loaded state or clean up a replacement's live handle.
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
        return true
    end
    if cancelledStart() then return false end
    if not ok or not validHandle(handle) or (stale.Raw and handle.Raw == stale.Raw) then
        finishPending()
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
    if type(handle.Raw) ~= "table" or type(handle.Raw.GetFeatures) ~= "function"
        or type(handle.Raw.SetFeature) ~= "function" or type(handle.Raw.RunAction) ~= "function"
        or type(handle.Raw.StopAll) ~= "function" or type(handle.Raw.SetEmbedded) ~= "function" then
        finishPending()
        if stopHandle(handle, "missing-feature-adapter") then H.Active = nil end
        setStatus("error", "Module thiếu giao diện tính năng. Copy log để kiểm tra.")
        log("adapter.missing", selected.slug)
        return false
    end
    local embedded, embeddedResult = pcall(handle.Raw.SetEmbedded, true)
    if cancelledStart() then return false end
    finishPending()
    if not embedded or embeddedResult == false or not validHandle(handle) or H.Active ~= handle then
        if stopHandle(handle, "embedding-failed") then H.Active = nil end
        setStatus("error", "Không mở được bảng công cụ chung. Thử tải lại module.")
        log("adapter.embed_error", embeddedResult)
        return false
    end
    -- Keep a single favorite when previously standalone actions move into a card.
    for _, feature in ipairs(gameFeatures()) do
        local function migrate(id)
            local key = selected.slug .. ":" .. id
            if H.Preferences.Favorites[key] then
                H.Preferences.Favorites[key] = nil
                H.Preferences.Favorites[favoriteKey(feature.id)] = true
            end
        end
        for _, action in ipairs(feature.inlineActions or {}) do migrate(action.id) end
        -- A retired action may still be pinned in a session upgrading directly.
        if feature.id == "auto-respawn" then migrate("auto-farm") end
        local legacy = feature.legacyFavorite
        if legacy and legacy:sub(1, #feature.id + 1) == feature.id .. "-" then migrate(legacy) end
    end
    H.Notice, H.LastAdapterError = nil, nil
    setStatus("loaded", "Sẵn sàng. Bật từng tính năng khi cần.")
    log("module.ready", selected.slug .. " " .. selected.version .. " | startup: Anti-AFK only when supported")
    H.SetCollapsed(false)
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
player = Players.LocalPlayer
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

-- One responsive shell for every registered game. Native module panels stay
-- available to standalone users; embedded modules expose only their picker layer.
local colors = {
    base = Color3.fromRGB(14, 20, 31), surface = Color3.fromRGB(23, 32, 46),
    raised = Color3.fromRGB(31, 42, 58), border = Color3.fromRGB(46, 59, 77),
    text = Color3.fromRGB(239, 244, 250), muted = Color3.fromRGB(151, 168, 189),
    accent = Color3.fromRGB(106, 231, 196), accentDark = Color3.fromRGB(26, 62, 58),
    danger = Color3.fromRGB(245, 141, 151), dangerDark = Color3.fromRGB(66, 35, 47),
    warning = Color3.fromRGB(244, 196, 111),
}
local function make(class, props, parent)
    local object = Instance.new(class)
    for key, value in pairs(props) do object[key] = value end
    object.Parent = parent
    return object
end
local function corner(object, radius)
    make("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
end
local function stroke(object, color)
    make("UIStroke", {Color = color or colors.border, Thickness = 1, Transparency = 0.3,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, object)
end
local function label(name, value, position, size, parent, fontSize, color)
    return make("TextLabel", {
        Name = name, Text = value, Position = position, Size = size,
        BackgroundTransparency = 1, TextColor3 = color or colors.text,
        Font = Enum.Font.Gotham, TextSize = fontSize or 12, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
    }, parent)
end
local function button(name, value, position, size, parent, callback, background, cardConnection)
    local object = make("TextButton", {
        Name = "AutoHub" .. name, Text = value, Position = position, Size = size,
        BackgroundColor3 = background or colors.raised, TextColor3 = colors.text,
        BorderSizePixel = 0, TextSize = 12, Font = Enum.Font.GothamMedium, AutoButtonColor = true, Active = true,
    }, parent)
    corner(object, 10)
    local connection = object.MouseButton1Click:Connect(callback)
    table.insert(cardConnection and H.CardConnections or H.Connections, connection)
    return object
end
local accentMap = {}
for replacement, letters in pairs({
    a = "àáạảãâầấậẩẫăằắặẳẵÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ",
    e = "èéẹẻẽêềếệểễÈÉẸẺẼÊỀẾỆỂỄ", i = "ìíịỉĩÌÍỊỈĨ",
    o = "òóọỏõôồốộổỗơờớợởỡÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ",
    u = "ùúụủũưừứựửữÙÚỤỦŨƯỪỨỰỬỮ", y = "ỳýỵỷỹỲÝỴỶỸ", d = "đĐ",
}) do
    for char in letters:gmatch("[\1-\127\194-\244][\128-\191]*") do accentMap[char] = replacement end
end
local function plainLower(value)
    -- Lowercase and fold Vietnamese accents one codepoint at a time.
    return tostring(value):lower():gsub("[\1-\127\194-\244][\128-\191]*", accentMap)
end

local cards, groupLabels, tabs = {}, {}, {}
local gameDetail, activeLabel, statusBadge, searchFrame, tabFrame, toolList, diagnostics
local emptyTitle, emptyDetail, emptyFrame, footer, stopAllButton, reloadButton
local diagSummary, diagCapabilities, diagModule, diagMetrics, diagEvents, copyLogButton
local panelWidth, panelHeight = 456, 610
local launcherSize = 52
local margin, safeTop, viewportWidth, viewportHeight = 12, 12, 1000, 650
local positioned = false
local panelX, panelY, launcherX, launcherY
local guide, guideHeader, guideTitle, guideMessage, guideProgress, guideHint, guideCancel
local guideActions = {}
local guideWidth, guideHeight, guideX, guideY = 360, 164, nil, nil

local function viewport()
    local camera = workspace.CurrentCamera
    local size = camera and camera.ViewportSize
    local width, height = size and size.X or 1000, size and size.Y or 650
    local inset = 0
    pcall(function() local top = game:GetService("GuiService"):GetGuiInset(); inset = top.Y end)
    return math.max(100, width), math.max(100, height), math.max(12, inset + 8)
end
local function clampPosition(x, y, width, height)
    return math.clamp(x, margin, math.max(margin, viewportWidth - width - margin)),
        math.clamp(y, safeTop, math.max(safeTop, viewportHeight - height - margin))
end
local function defaultGuidePosition()
    -- Portrait menus often occupy the bottom-left. Keep that area clear on a
    -- narrow screen; wide viewports have room for a bottom-right guide.
    return viewportWidth - guideWidth - margin,
        viewportHeight >= viewportWidth and safeTop or viewportHeight - guideHeight - margin
end

clearCards = function()
    for _, connection in ipairs(H.CardConnections) do pcall(function() connection:Disconnect() end) end
    H.CardConnections = {}
    for _, card in pairs(cards) do card.Frame:Destroy() end
    for _, group in pairs(groupLabels) do group:Destroy() end
    cards, groupLabels = {}, {}
end

local function createCard(feature)
    local frame = make("Frame", {Name = "AutoHubCard_" .. feature.id,
        Size = UDim2.new(1, -6, 0, 100), BackgroundColor3 = colors.surface, BorderSizePixel = 0}, toolList)
    corner(frame, 12); stroke(frame)
    local heading = label("AutoHubFeatureLabel_" .. feature.id, feature.label,
        UDim2.fromOffset(14, 10), UDim2.new(1, -74, 0, 28), frame, 14)
    heading.Font, heading.TextWrapped, heading.TextTruncate = Enum.Font.GothamMedium, false, Enum.TextTruncate.AtEnd
    local detail = label("AutoHubFeatureDetail_" .. feature.id, feature.description,
        UDim2.fromOffset(14, 41), UDim2.new(1, -100, 0, 48), frame, 11, colors.muted)
    detail.TextYAlignment = Enum.TextYAlignment.Top
    local favorite = button("Favorite_" .. feature.id, "☆", UDim2.new(1, -54, 0, 2),
        UDim2.fromOffset(42, 42), frame, function() H.ToggleFavorite(feature.id) end, colors.surface, true)
    favorite.TextSize, favorite.BackgroundTransparency = 22, 1
    local control = button("Feature_" .. feature.id, "", UDim2.new(1, -74, 0, 48),
        UDim2.fromOffset(60, 42), frame, function()
            local current = featureById(feature.id)
            if not current then return end
            if current.kind == "toggle" then H.SetFeature(current.id, not current.enabled)
            else H.RunAction(current.id) end
        end, colors.raised, true)
    local inline = {}
    for i, action in ipairs(feature.inlineActions or {}) do
        local id = action.id
        inline[i] = button("Inline_" .. id, action.label, UDim2.fromOffset(0, 0),
            UDim2.fromOffset(0, 0), frame, function() H.RunAction(id) end, colors.raised, true)
    end
    cards[feature.id] = {Frame = frame, Heading = heading, Detail = detail, Favorite = favorite,
        Control = control, Inline = inline}
    return cards[feature.id]
end

local function layoutCard(card, feature)
    local compact = H.Compact
    card.Heading.Size = UDim2.new(1, -74, 0, 28)
    card.Heading.TextSize, card.Detail.TextSize = 14, 11
    card.Detail.TextWrapped, card.Detail.TextTruncate = true, Enum.TextTruncate.None
    card.Favorite.Position, card.Control.Size = UDim2.new(1, -54, 0, 2), UDim2.fromOffset(60, 42)
    local height = compact and 92 or 100
    local count = #card.Inline
    if count > 0 then
        -- Keep the toggle beside the title so expanding the card never moves it.
        local y = compact and 72 or 77
        card.Heading.Size = UDim2.new(1, -146, 0, 28)
        card.Control.Position = UDim2.new(1, -120, 0, 3)
        card.Control.Size = UDim2.fromOffset(60, 42)
        card.Detail.Position = UDim2.fromOffset(14, 45)
        card.Detail.Size = UDim2.new(1, -28, 0, compact and 25 or 32)
        if feature.enabled or feature.configureWhileOff then height = y + 50 end
        for i, control in ipairs(card.Inline) do
            local action = feature.inlineActions and feature.inlineActions[i]
            control.Visible = (feature.enabled or feature.configureWhileOff) and action ~= nil
            if control.Visible then
                local offset = (i - 1) / count
                control.Position = UDim2.new(offset, 12 - 16 * offset, 0, y)
                control.Size = UDim2.new(1 / count, -8 - 16 / count, 0, 40)
                control.TextSize = 13
                control.Text = H.Busy[action.id] and "..." or action.label
                control.TextColor3 = action.available and colors.text or colors.muted
                control.AutoButtonColor = action.available and not H.Busy[action.id]
            end
        end
    else
        card.Detail.Position = UDim2.fromOffset(14, compact and 34 or 41)
        card.Detail.Size = UDim2.new(1, -100, 0, compact and 44 or 48)
        card.Control.Position = UDim2.new(1, -74, 0, compact and 45 or 48)
    end
    card.Heading.Position = UDim2.fromOffset(14, compact and 4 or 10)
    return height
end

-- Keep launch order independent of module registration / report order.
local samuraiShortcuts = {"auto-rebirth", "auto-respawn", "auto-rush", "auto-skill", "auto-retry", "auto-relocate"}
local sharedShortcuts = {"anti-afk", "auto-relocate"}
local hints = {
    ["auto-rebirth"] = "Khi biểu tượng đạt 100%",
    ["auto-respawn"] = "Kẹt 60s → hồi sinh",
    ["auto-rush"] = "Nhận bong bóng x2/x3",
    ["auto-skill"] = "Dùng kỹ năng khi sẵn sàng",
    ["auto-retry"] = "Thử lại ngay khi hết trận",
    ["anti-afk"] = "Chống treo mỗi 75 giây",
    ["auto-relocate"] = "Trở về vị trí đã neo",
}

local function featureGroups(features, query)
    local home = H.Tab == "all" and query == ""
    local samurai = H.Selected and H.Selected.slug == "one-plus-samurai-adventure"
    local shortcuts = home and samurai and samuraiShortcuts or sharedShortcuts
    local pinned, priority, groups, order = {}, {}, {}, {}
    if H.Tab == "developer" then
        -- Put the session recorder and report controls ahead of game-specific tuning.
        for _, feature in ipairs(features) do
            if feature.scope == "shared" and feature.group == "Phát triển" then priority[feature.id] = true end
        end
    elseif home or (H.Tab == "shared" and query == "") then
        for _, id in ipairs(shortcuts) do priority[id] = true end
    end
    for _, feature in ipairs(features) do
        local dev = feature.group == "Phát triển"
        local inTab = (H.Tab == "all" and (not dev or query ~= ""))
            or (H.Tab == "shared" and feature.scope == "shared" and not dev)
            or (H.Tab == "developer" and dev)
            or (H.Tab == "favorites" and H.Preferences.Favorites[favoriteKey(feature.id)])
        if inTab and (query == "" or plainLower(feature.id .. " " .. feature.label .. " " ..
            feature.description .. " " .. feature.group):find(query, 1, true)) then
            if priority[feature.id] then
                pinned[feature.id] = feature
            else
                local group = H.Tab == "developer" and "Tinh chỉnh" or feature.group
                if home and samurai and feature.scope == "game" then group = "Samurai" end
                if not groups[group] then
                    groups[group] = {}
                    table.insert(order, group)
                end
                table.insert(groups[group], feature)
            end
        end
    end
    local first = {}
    if H.Tab == "developer" then
        for _, feature in ipairs(features) do
            if pinned[feature.id] then table.insert(first, feature) end
        end
    else
        for _, id in ipairs(shortcuts) do
            if pinned[id] then table.insert(first, pinned[id]) end
        end
    end
    return first, order, groups
end

-- Use the portrait geometry for detailed tools; the six landscape shortcuts
-- keep a full 42px touch target even on a low-height phone.
local function layoutShortcut(card, feature, height)
    local center = math.floor((height - 42) / 2)
    local narrow = H.ColumnWidth < 300
    local left, switchWidth = narrow and 10 or 12, narrow and 46 or 54
    local right = switchWidth + 52
    local extra = 0
    for i, control in ipairs(card.Inline) do
        local action = feature.inlineActions and feature.inlineActions[i]
        control.Visible = (feature.enabled or feature.configureWhileOff) and action ~= nil
        if control.Visible then
            local width = narrow and 44 or 56
            extra = extra + width + 2
            control.Position = UDim2.new(1, -right - extra, 0, center)
            control.Size = UDim2.fromOffset(width, 42)
            control.TextSize = narrow and 11 or 12
            control.TextWrapped = true
            control.Text = H.Busy[action.id] and "..." or action.shortLabel or action.label
            control.TextColor3 = action.available and colors.text or colors.muted
            control.AutoButtonColor = action.available and not H.Busy[action.id]
        end
    end
    local width = -left - right - 2 - extra
    card.Heading.Position = UDim2.fromOffset(left, center + 1)
    card.Heading.Size = UDim2.new(1, width, 0, 22)
    card.Heading.TextSize = H.ColumnWidth < 270 and 12 or narrow and 14 or 15
    card.Detail.Position = UDim2.fromOffset(left, center + 23)
    card.Detail.Size = UDim2.new(1, width, 0, 17)
    card.Detail.TextSize = H.ColumnWidth < 270 and 10 or 11
    card.Detail.TextWrapped, card.Detail.TextTruncate = false, Enum.TextTruncate.AtEnd
    card.Favorite.Position = UDim2.new(1, -right, 0, center)
    card.Control.Position, card.Control.Size = UDim2.new(1, -switchWidth - 8, 0, center), UDim2.fromOffset(switchWidth, 42)
end

local function drawFeature(feature, x, y, quick)
    local card = cards[feature.id] or createCard(feature)
    card.Frame.Visible, card.Frame.Position = true, UDim2.fromOffset(x, y)
    local height
    if quick then
        height = H.ShortcutHeight
        layoutShortcut(card, feature, height)
    else
        height = layoutCard(card, feature)
    end
    card.Frame.Size = UDim2.fromOffset(H.ColumnWidth, height)
    card.Frame.BackgroundColor3 = feature.enabled and colors.accentDark or colors.surface
    card.Heading.Text = feature.label
    local detail = feature.description
    if quick then detail = feature.shortDescription or (not feature.enabled and hints[feature.id]) or detail end
    card.Detail.Text = not feature.available and feature.reason ~= "" and feature.reason or detail
    card.Detail.TextColor3 = not feature.available and colors.warning or feature.enabled and colors.accent or colors.muted
    local favorite = H.Preferences.Favorites[favoriteKey(feature.id)]
    card.Favorite.Text, card.Favorite.TextColor3 = favorite and "★" or "☆", favorite and colors.accent or colors.muted
    local busy = H.Busy[feature.id]
    card.Control.Text = busy and "..." or (feature.kind == "toggle" and (feature.enabled and "ON" or "OFF")
        or feature.id == "telegram-report" and "Gửi" or "Chạy")
    card.Control.BackgroundColor3 = feature.enabled and colors.accent or colors.raised
    card.Control.TextColor3 = feature.enabled and colors.base or (feature.available and colors.text or colors.muted)
    card.Control.AutoButtonColor = not busy and (feature.available or feature.enabled)
    return height
end

local function drawGroup(features, y, quick)
    local columns = H.Landscape and 2 or 1
    for i = 1, #features, columns do
        local height = drawFeature(features[i], 0, y, quick)
        if columns == 2 and features[i+1] then
            height = math.max(height, drawFeature(features[i+1], H.ColumnWidth + H.Gap, y, quick))
        end
        y = y + height + H.Gap
    end
    return y
end

local function getModuleDiagnostics()
    local raw = H.Active and H.Active.Raw
    if type(raw) == "table" and type(raw.GetDiagnostics) == "function" then
        local ok, value = pcall(raw.GetDiagnostics)
        if ok and type(value) == "table" then return value end
    end
    return {}
end

renderGuidance = function()
    if not guide then return end
    local value = H.GetGuidance()
    local previousGuide = H.Guidance
    H.Guidance = value
    guide.Visible = value ~= nil
    if not value then
        if H.LastGuidanceError and previousGuide then
            H.Collapsed = false
            panel.Visible, launcher.Visible = true, false
        end
        return
    end
    if not previousGuide or previousGuide.token ~= value.token then
        H.GuidanceError = nil
        guideX, guideY = defaultGuidePosition()
        if H.Search then pcall(function() H.Search:ReleaseFocus() end) end
    end
    -- Do not invoke the normal hide callback here: it intentionally cancels
    -- manual selection. The guidance card replaces the large board instead.
    H.Collapsed = true
    panel.Visible, launcher.Visible = false, true
    guideX, guideY = clampPosition(guideX, guideY, guideWidth, guideHeight)
    guide.Position = UDim2.fromOffset(guideX, guideY)
    guideTitle.Text, guideProgress.Text = value.title, "AUTO REBIRTH  ·  " .. value.progress
    guideMessage.Text = H.GuidanceError or value.message
    guideMessage.TextColor3 = H.GuidanceError and colors.warning or colors.muted
    guide:SetAttribute("Step", value.step)
    for index, control in ipairs(guideActions) do
        local action = value.actions[index]
        control.Visible = action ~= nil
        if action then
            control.Text = H.GuidanceBusy and "..." or action.label
            control:SetAttribute("ActionId", action.id)
            control.AutoButtonColor = action.enabled and not H.GuidanceBusy
            control.TextColor3 = action.enabled and (index == 1 and colors.base or colors.text) or colors.muted
            control.BackgroundColor3 = action.enabled and index == 1 and colors.accent or colors.raised
        end
    end
end

render = function()
    if not gui or not gui.Parent or not toolList then return end
    renderGuidance()
    if refreshTelegram then refreshTelegram() end
    local features = H.GetFeatures()
    local enabled, toggles, passive, favorites = 0, 0, 0, 0
    for _, feature in ipairs(features) do
        if feature.kind == "toggle" then
            if feature.passive then
                if feature.enabled then passive = passive + 1 end
            else
                toggles = toggles + 1
                if feature.enabled then enabled = enabled + 1 end
            end
        end
        if H.Preferences.Favorites[favoriteKey(feature.id)] then favorites = favorites + 1 end
    end
    H.EnabledCount, H.PassiveCount = enabled, passive
    local module = getModuleDiagnostics()
    gameLabel.Text = H.Selected and H.Selected.name or (H.Shared and "Công cụ dùng chung" or "Chưa có module")
    gameDetail.Text = "Place " .. tostring(game.PlaceId) .. (H.Selected and ("  ·  " .. H.Selected.version) or "")
    activeLabel.Text = tostring(enabled) .. " đang bật  /  " .. tostring(toggles) .. " chế độ"
    local labels = {loaded = "SẴN SÀNG", loading = "ĐANG TẢI", stopped = "ĐÃ DỪNG", unsupported = "DÙNG CHUNG", error = "CẦN KIỂM TRA", booting = "KHỞI ĐỘNG"}
    statusBadge.Text = labels[H.Status] or tostring(H.Status)
    statusBadge.TextColor3 = (H.Status == "loaded" or H.Status == "unsupported") and colors.accent or H.Status == "error" and colors.danger or colors.warning
    launcher.BackgroundColor3 = enabled > 0 and colors.accentDark or colors.base
    if launcherDot then
        launcherDot.BackgroundColor3 = H.Status == "error" and colors.warning
            or enabled > 0 and colors.accent or colors.muted
    end
    local notice = H.Notice and H.Notice.Until >= os.clock() and H.Notice or nil
    statusLabel.Text = notice and notice.Message or (H.Status == "loaded" and text(module.detail or H.Message or "", 300) or H.Message or "")
    statusLabel.TextColor3 = notice and notice.Kind == "warning" and colors.warning or colors.muted
    local isDiagnostics = H.Tab == "diagnostics"
    toolList.Visible, diagnostics.Visible = not isDiagnostics, isDiagnostics
    searchFrame.Visible = not isDiagnostics
    if H.Landscape then
        H.VersionLabel.Text = HUB_VERSION .. "  ·  " .. gameLabel.Text
        if not notice and H.Status == "loaded" then
            statusLabel.Text = passive > 0 and "Đang ghi sự kiện" or H.Tab == "developer" and "Công cụ kiểm tra và ghi sự kiện"
                or "Chạm ☆ để ghim vào Yêu thích"
        end
    end
    tabs.shared.Text = panelWidth < 370 and "Chung" or "Dùng chung"
    for key, tab in pairs(tabs) do
        tab.TextSize = H.Landscape and 12 or panelWidth < 350 and 9 or panelWidth < 410 and 10 or 11
        tab.BackgroundColor3 = H.Tab == key and colors.accentDark or colors.base
        tab.TextColor3 = H.Tab == key and colors.accent or colors.muted
    end
    tabs.favorites.Text = "Yêu thích" .. (favorites > 0 and panelWidth >= 425 and (" · " .. favorites) or "")
    stopAllButton.Text = "Dừng tất cả" .. (enabled > 0 and (" · " .. enabled) or "")
    stopAllButton.TextColor3 = (enabled > 0 or passive > 0) and colors.danger or colors.muted
    reloadButton.Text = H.Pending and "Đang tải..." or "Tải lại"
    for _, card in pairs(cards) do card.Frame.Visible = false end
    for _, group in pairs(groupLabels) do group.Visible = false end
    local query = plainLower(H.Query):match("^%s*(.-)%s*$")
    local first, order, groups = featureGroups(features, query)
    local y, shown = drawGroup(first, 0, H.Landscape and H.Tab == "all"), #first
    for _, name in ipairs(order) do
        if (#order > 1 or #first > 0) and (H.Landscape or not H.Compact) then
            local group = groupLabels[name]
            if not group then
                group = label("AutoHubGroup_" .. name, name, UDim2.fromOffset(2, y), UDim2.new(1, -10, 0, 26), toolList, 12, colors.muted)
                group.Font = Enum.Font.GothamBold
                groupLabels[name] = group
            end
            group.Visible, group.Position = true, UDim2.fromOffset(2, y)
            y = y + 26
        end
        y, shown = drawGroup(groups[name], y, false), shown + #groups[name]
    end
    toolList.CanvasSize = UDim2.fromOffset(0, y)
    emptyFrame.Visible = shown == 0 and not isDiagnostics
    if #features == 0 then
        emptyTitle.Text = H.Status == "unsupported" and "Chưa có module cho game này" or H.Status == "loading" and "Đang chuẩn bị công cụ..." or "Công cụ chưa sẵn sàng"
        emptyDetail.Text = H.Status == "unsupported" and "Mở Trạng thái để xem Place ID và copy log khi bổ sung game.\n\nĐã có: Samurai Adventure và Steal a Superpower."
            or "Xem thông tin ở Trạng thái hoặc bấm Tải lại để thử khởi tạo module."
    elseif H.Tab == "favorites" and favorites == 0 then
        emptyTitle.Text = "Ghim công cụ thường dùng"
        emptyDetail.Text = "Bấm ngôi sao cạnh tính năng ở mục Công cụ. Yêu thích được giữ khi tải lại trong phiên này."
    else
        emptyTitle.Text = "Không có kết quả phù hợp"
        emptyDetail.Text = "Thử tên tính năng, nhóm công cụ hoặc xóa nội dung tìm kiếm."
    end
    diagSummary.Text = "Hub " .. tostring(H.Version) .. "  ·  " .. (labels[H.Status] or H.Status)
        .. "\n" .. (H.Selected and (H.Selected.name .. "  " .. H.Selected.version) or "Không có module phù hợp")
        .. "\nPlaceId: " .. tostring(game.PlaceId) .. "\nGameId: " .. tostring(game.GameId)
    diagCapabilities.Text = "Clipboard: " .. ((type(setclipboard) == "function" or type(toclipboard) == "function") and "có" or "không có — log dùng console")
        .. "\ngetconnections: " .. (type(getconnections) == "function" and "có" or "không có — một số thao tác GUI bị giới hạn")
        .. "\nTự động: " .. enabled .. "/" .. toggles .. " đang bật"
        .. "\nTheo dõi thụ động: " .. passive .. " đang bật"
    diagModule.Text = text(module.detail or H.Message or "", 500)
        .. (module.warning and ("\n" .. text(module.warning, 300)) or "")
        .. (module.lastError and module.lastError ~= "" and ("\nLỗi gần nhất: " .. text(module.lastError, 240)) or "")
        .. (H.LastAdapterError and ("\nLỗi đọc tính năng: " .. H.LastAdapterError) or "")
    local metrics = {}
    if H.Shared then
        if H.Shared.AutoRelocate then table.insert(metrics, "Auto Relocate · " .. H.Shared.RelocateSummary()) end
        if H.Shared.ForceLandscape then table.insert(metrics, "Force Landscape · " .. H.Shared.LandscapeSummary()) end
        table.insert(metrics, "Anti-AFK · " .. H.Shared.AfkSummary())
        table.insert(metrics, "Telegram · " .. H.Shared.Telegram.Status().status)
    end
    for index, metric in ipairs(type(module.metrics) == "table" and module.metrics or {}) do
        if #metrics >= 8 then break end
        if type(metric) == "table" then table.insert(metrics, text(metric.label, 48) .. ": " .. text(metric.value, 80)) end
    end
    diagMetrics.Text = #metrics > 0 and table.concat(metrics, "\n") or "Không có số liệu trong phiên này."
    local lines = {}
    for index = math.max(1, #H.Logs - 5), #H.Logs do table.insert(lines, H.Logs[index]) end
    diagEvents.Text = #lines > 0 and table.concat(lines, "\n") or "Chưa có sự kiện."
end

layout = function()
    if not panel then return end
    viewportWidth, viewportHeight, safeTop = viewport()
    local landscape = viewportWidth > viewportHeight and viewportWidth >= 560
    if landscape ~= H.Landscape then toolList.CanvasPosition = Vector2.new(0, 0) end
    H.Landscape = landscape
    panelWidth = math.min(landscape and 780 or 456, viewportWidth - margin * 2)
    panelHeight = math.min(610, viewportHeight - safeTop - margin)
    panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
    if not positioned then
        panelX, panelY = viewportWidth - panelWidth - margin, safeTop
        launcherX, launcherY = viewportWidth - launcherSize - margin, safeTop + math.max(0, viewportHeight - safeTop - launcherSize - margin) * .55
        positioned = true
    end
    panelX, panelY = clampPosition(panelX, panelY, panelWidth, panelHeight)
    launcherX, launcherY = clampPosition(launcherX, launcherY, launcherSize, launcherSize)
    panel.Position, launcher.Position = UDim2.fromOffset(panelX, panelY), UDim2.fromOffset(launcherX, launcherY)
    H.Layout = {width = panelWidth, height = panelHeight, x = panelX, y = panelY, margin = margin, top = safeTop}
    H.Compact = panelHeight < 450
    local tight = H.Compact
    local short = landscape and panelHeight < 288
    local inset = landscape and 12 or 16
    local headerHeight = landscape and (short and 42 or tight and 48 or 62) or (tight and 42 or 64)
    local markSize = tight and 34 or 40
    local buttonY = math.floor((headerHeight - 42) / 2)
    local searchWidth = landscape and math.floor(panelWidth * .32) or panelWidth - 32
    local textX = inset + markSize + 10
    local textWidth = panelWidth - textX - 110 - (landscape and searchWidth or 0)
    H.Header.Size = UDim2.new(1, 0, 0, headerHeight)
    H.Mark.Position = UDim2.fromOffset(inset, math.floor((headerHeight - markSize) / 2))
    H.Mark.Size = UDim2.fromOffset(markSize, markSize)
    title.Position, title.Size = UDim2.fromOffset(textX, buttonY + 1), UDim2.fromOffset(textWidth, 23)
    title.TextSize = panelWidth < 340 and 15 or 17
    H.VersionLabel.Position, H.VersionLabel.Size = UDim2.fromOffset(textX, buttonY + 24), UDim2.fromOffset(textWidth, 16)
    H.VersionLabel.TextSize = landscape and 11 or 9
    H.VersionLabel.TextWrapped, H.VersionLabel.TextTruncate = false, Enum.TextTruncate.AtEnd
    if not landscape then H.VersionLabel.Text = HUB_VERSION .. "  /  UNIVERSAL" end
    collapseButton.Position = UDim2.new(1, -100, 0, buttonY)
    H.CloseButton.Position = UDim2.new(1, -54, 0, buttonY)
    H.Search.PlaceholderText = landscape and "Tìm công cụ" or "Tìm công cụ, tính năng..."
    H.GameCard.Visible = landscape or not tight
    H.GameCard.BackgroundTransparency = landscape and 1 or 0
    gameLabel.Visible, gameDetail.Visible = not landscape, not landscape
    local listWidth = panelWidth - inset * 2
    local contentTop, contentHeight, diagnosticsTop
    if landscape then
        local tabHeight = short and 32 or tight and 36 or 42
        searchFrame.Position = UDim2.new(1, -104 - searchWidth, 0, buttonY + 2)
        searchFrame.Size, H.SearchClear.Size = UDim2.fromOffset(searchWidth, 38), UDim2.fromOffset(42, 38)
        tabFrame.Position, tabFrame.Size = UDim2.fromOffset(inset, headerHeight), UDim2.fromOffset(listWidth, tabHeight)
        contentTop = headerHeight + tabHeight + (short and 4 or tight and 6 or 10)
        diagnosticsTop = contentTop
        contentHeight = math.max(42, panelHeight - contentTop - (short and 48 or tight and 54 or 62))
        local bottom = short and -45 or tight and -48 or -52
        H.GameCard.Position, H.GameCard.Size = UDim2.new(0, inset, 1, bottom), UDim2.fromOffset(listWidth - 244, 22)
        statusBadge.Position, statusBadge.Size = UDim2.fromOffset(2, 2), UDim2.fromOffset(94, 18)
        activeLabel.Position, activeLabel.Size = UDim2.fromOffset(98, 2), UDim2.new(1, -98, 0, 18)
        activeLabel.TextXAlignment = Enum.TextXAlignment.Left
        activeLabel.TextSize, statusBadge.TextSize = 11, 10
        statusLabel.Position, statusLabel.Size = UDim2.new(0, inset + 2, 1, bottom + 21), UDim2.fromOffset(listWidth - 246, 19)
        statusLabel.TextSize = 11
        footer.Position, footer.Size = UDim2.new(1, -inset - 232, 1, bottom), UDim2.fromOffset(232, 42)
    else
        H.GameCard.Position, H.GameCard.Size = UDim2.fromOffset(16, 70), UDim2.new(1, -32, 0, 72)
        statusBadge.Position, statusBadge.Size = UDim2.fromOffset(12, 51), UDim2.new(.48, 0, 0, 14)
        activeLabel.Position, activeLabel.Size = UDim2.new(.48, 0, 0, 51), UDim2.new(.52, -12, 0, 14)
        activeLabel.TextXAlignment = Enum.TextXAlignment.Right
        activeLabel.TextSize, statusBadge.TextSize = 10, 9
        searchFrame.Position = UDim2.fromOffset(16, tight and 46 or 150)
        searchFrame.Size = UDim2.fromOffset(searchWidth, tight and 34 or 42)
        H.SearchClear.Size = UDim2.fromOffset(42, tight and 34 or 42)
        tabFrame.Size = UDim2.fromOffset(listWidth, tight and 34 or 42)
        tabFrame.Position = H.Tab == "diagnostics" and searchFrame.Position or UDim2.fromOffset(16, tight and 84 or 198)
        contentTop = tight and 124 or 248
        contentHeight = math.max(36, panelHeight - contentTop - 91)
        diagnosticsTop = tight and 88 or 198
        footer.Position, footer.Size = UDim2.new(0, 16, 1, -61), UDim2.new(1, -32, 0, 45)
        statusLabel.Position, statusLabel.Size = UDim2.new(0, 17, 1, -87), UDim2.new(1, -34, 0, 24)
        statusLabel.TextSize = 10
    end
    H.Gap = short and 4 or landscape and tight and 6 or 10
    H.ColumnWidth = landscape and math.floor((listWidth - 6 - H.Gap) / 2) or listWidth - 6
    H.ShortcutHeight = math.clamp(math.floor((contentHeight - H.Gap * 2) / 3), 42, 78)
    toolList.Position, toolList.Size = UDim2.fromOffset(inset, contentTop), UDim2.fromOffset(listWidth, contentHeight)
    emptyFrame.Position, emptyFrame.Size = toolList.Position, toolList.Size
    diagnostics.Position = UDim2.fromOffset(inset, diagnosticsTop)
    diagnostics.Size = UDim2.fromOffset(listWidth, landscape and contentHeight or math.max(36, panelHeight - diagnosticsTop - 91))
    if guide then
        guideWidth = math.min(360, viewportWidth - margin * 2)
        guideHeight = viewportHeight < 450 and 144 or 164
        if not guideX or not guideY then guideX, guideY = defaultGuidePosition() end
        guideX, guideY = clampPosition(guideX, guideY, guideWidth, guideHeight)
        guide.Position, guide.Size = UDim2.fromOffset(guideX, guideY), UDim2.fromOffset(guideWidth, guideHeight)
        guideMessage.Size = UDim2.new(1, -24, 0, guideHeight - (viewportHeight < 450 and 105 or 117))
        guideMessage.TextSize = viewportHeight < 450 and 11 or 12
        guideHint.Visible = viewportHeight >= 450
        guideHint.Position = UDim2.fromOffset(12, guideHeight - 65)
        local actionWidth = (guideWidth - 32) / 2
        for index, control in ipairs(guideActions) do
            control.Position = UDim2.fromOffset(12 + (index - 1) * (actionWidth + 8), guideHeight - 48)
            control.Size = UDim2.fromOffset(actionWidth, 38)
        end
        H.GuideLayout = {x = guideX, y = guideY, width = guideWidth, height = guideHeight, top = safeTop}
    end
end

-- Display above the embedded Samurai selection overlay, so Save/Cancel stay usable.
gui = make("ScreenGui", {Name = GUI_KEY, ResetOnSpawn = false, DisplayOrder = 200, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, playerGui)
H.Gui = gui
panel = make("Frame", {Name = "AutoHubPanel", Size = UDim2.fromOffset(panelWidth, panelHeight),
    BackgroundColor3 = colors.base, BorderSizePixel = 0, ClipsDescendants = true}, gui)
corner(panel, 16); stroke(panel)
local header = make("Frame", {Name = "AutoHubHeader", Size = UDim2.new(1, 0, 0, 64),
    BackgroundTransparency = 1, Active = true}, panel)
H.Header = header
local mark = label("AutoHubMark", "RH", UDim2.fromOffset(16, 13), UDim2.fromOffset(40, 40), header, 15, colors.base)
mark.BackgroundColor3, mark.BackgroundTransparency, mark.TextXAlignment = colors.accent, 0, Enum.TextXAlignment.Center
mark.Font = Enum.Font.GothamBold; corner(mark, 12)
H.Mark = mark
title = label("AutoHubTitle", "ROBLOX HUB", UDim2.fromOffset(68, 13), UDim2.new(1, -176, 0, 23), header, 17)
title.Font = Enum.Font.GothamBold
H.VersionLabel = label("AutoHubVersion", HUB_VERSION .. "  /  UNIVERSAL", UDim2.fromOffset(69, 37), UDim2.new(1, -176, 0, 14), header, 9, colors.muted)
collapseButton = button("Collapse", "−", UDim2.new(1, -100, 0, 12), UDim2.fromOffset(42, 42), header,
    function() H.SetCollapsed(true) end, colors.base)
collapseButton.TextSize = 22
local closeButton = button("Close", "×", UDim2.new(1, -54, 0, 12), UDim2.fromOffset(42, 42), header,
    function() H.Stop("close-button") end, colors.base)
closeButton.TextSize, closeButton.TextColor3 = 22, colors.muted
H.CloseButton = closeButton
local gameCard = make("Frame", {Name = "AutoHubGameCard", Position = UDim2.fromOffset(16, 70),
    Size = UDim2.new(1, -32, 0, 72), BackgroundColor3 = colors.surface, BorderSizePixel = 0}, panel)
corner(gameCard, 12)
H.GameCard = gameCard
gameLabel = label("AutoHubGame", "Đang nhận diện game...", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 23), gameCard, 15)
gameLabel.Font, gameLabel.TextWrapped, gameLabel.TextTruncate = Enum.Font.GothamMedium, false, Enum.TextTruncate.AtEnd
gameDetail = label("AutoHubPlace", "", UDim2.fromOffset(12, 32), UDim2.new(1, -24, 0, 16), gameCard, 10, colors.muted)
statusBadge = label("AutoHubStatusBadge", "", UDim2.fromOffset(12, 51), UDim2.new(.48, 0, 0, 14), gameCard, 9, colors.accent)
statusBadge.Font = Enum.Font.GothamBold
activeLabel = label("AutoHubActiveCount", "", UDim2.new(.48, 0, 0, 51), UDim2.new(.52, -12, 0, 14), gameCard, 10, colors.muted)
activeLabel.TextXAlignment = Enum.TextXAlignment.Right
searchFrame = make("Frame", {Name = "AutoHubSearchFrame", Position = UDim2.fromOffset(16, 150),
    Size = UDim2.new(1, -32, 0, 42), BackgroundColor3 = colors.raised, BorderSizePixel = 0}, panel)
corner(searchFrame, 10)
H.Search = make("TextBox", {Name = "AutoHubSearchText", Text = "", PlaceholderText = "Tìm công cụ, tính năng...",
    PlaceholderColor3 = colors.muted, TextColor3 = colors.text, BackgroundTransparency = 1,
    Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -54, 1, 0), Font = Enum.Font.Gotham,
    TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, MultiLine = false}, searchFrame)
H.SearchClear = button("SearchClear", "×", UDim2.new(1, -42, 0, 0), UDim2.fromOffset(42, 42), searchFrame, function() H.SetQuery("") end, colors.raised)
connect(H.Search:GetPropertyChangedSignal("Text"), function() if H.Query ~= H.Search.Text then H.SetQuery(H.Search.Text) end end)
tabFrame = make("Frame", {Name = "AutoHubTabs", Position = UDim2.fromOffset(16, 198),
    Size = UDim2.new(1, -32, 0, 42), BackgroundTransparency = 1}, panel)
local tabItems = {{"all", "Công cụ"}, {"shared", "Dùng chung"}, {"favorites", "Yêu thích"},
    {"developer", "Phát triển"}, {"diagnostics", "Trạng thái"}}
for index, entry in ipairs(tabItems) do
    local key = entry[1]
    tabs[key] = button("Tab_" .. key, entry[2], UDim2.new((index - 1) / #tabItems, 2, 0, 0), UDim2.new(1 / #tabItems, -4, 1, 0), tabFrame,
        function() H.SetTab(key) end, colors.base)
end
toolList = make("ScrollingFrame", {Name = "AutoHubToolList", BackgroundTransparency = 1, BorderSizePixel = 0,
    CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 3, ScrollBarImageColor3 = colors.border,
    ScrollingDirection = Enum.ScrollingDirection.Y, ClipsDescendants = true, Active = true}, panel)
H.ToolList = toolList
emptyFrame = make("Frame", {Name = "AutoHubEmpty", BackgroundTransparency = 1, Visible = false}, panel)
emptyTitle = label("AutoHubEmptyTitle", "", UDim2.fromOffset(14, 24), UDim2.new(1, -28, 0, 38), emptyFrame, 16)
emptyTitle.Font = Enum.Font.GothamMedium
emptyDetail = label("AutoHubEmptyDetail", "", UDim2.fromOffset(14, 72), UDim2.new(1, -28, 0, 100), emptyFrame, 12, colors.muted)
emptyDetail.TextYAlignment = Enum.TextYAlignment.Top
diagnostics = make("ScrollingFrame", {Name = "AutoHubDiagnostics", BackgroundTransparency = 1, BorderSizePixel = 0,
    CanvasSize = UDim2.fromOffset(0, 901), ScrollBarThickness = 3, ScrollBarImageColor3 = colors.border,
    ScrollingDirection = Enum.ScrollingDirection.Y, ClipsDescendants = true, Visible = false, Active = true}, panel)
local function section(name, heading, y, height)
    local card = make("Frame", {Name = "AutoHubDiag" .. name, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, -6, 0, height),
        BackgroundColor3 = colors.surface, BorderSizePixel = 0}, diagnostics)
    corner(card, 12)
    local titleLabel = label("AutoHubDiagTitle" .. name, heading, UDim2.fromOffset(12, 9), UDim2.new(1, -24, 0, 22), card, 10, colors.accent)
    titleLabel.Font = Enum.Font.GothamBold
    local content = label("AutoHubDiagText" .. name, "", UDim2.fromOffset(12, 36), UDim2.new(1, -24, 1, -44), card, 11, colors.muted)
    content.TextYAlignment = Enum.TextYAlignment.Top
    return content
end
copyLogButton = button("CopyLog", "Copy log chẩn đoán", UDim2.fromOffset(0, 0), UDim2.new(1, -6, 0, 42), diagnostics, H.CopyLogs, colors.accentDark)
copyLogButton.TextColor3 = colors.accent
diagSummary = section("Session", "PHIÊN HIỆN TẠI", 52, 126)
diagCapabilities = section("Capabilities", "KHẢ NĂNG EXECUTOR", 188, 132)
diagModule = section("Module", "TRẠNG THÁI CÔNG CỤ", 330, 144)
diagMetrics = section("Metrics", "SỐ LIỆU MODULE", 484, 164)
diagEvents = section("Events", "SỰ KIỆN GẦN ĐÂY", 658, 180)
local note = label("AutoHubSessionNote", "Tải lại chỉ bật Anti-AFK nếu được hỗ trợ. Yêu thích được giữ trong phiên. Bật ghi sự kiện trong mục Phát triển.",
    UDim2.fromOffset(4, 848), UDim2.new(1, -14, 0, 48), diagnostics, 10, colors.muted)
statusLabel = label("AutoHubStatus", "", UDim2.new(0, 17, 1, -87), UDim2.new(1, -34, 0, 24), panel, 10, colors.muted)
statusLabel.TextTruncate, statusLabel.TextWrapped = Enum.TextTruncate.AtEnd, false
footer = make("Frame", {Name = "AutoHubFooter", Position = UDim2.new(0, 16, 1, -61), Size = UDim2.new(1, -32, 0, 45), BackgroundTransparency = 1}, panel)
stopAllButton = button("StopAll", "Dừng tất cả", UDim2.fromOffset(0, 0), UDim2.new(.6, -5, 1, 0), footer, H.StopAll, colors.dangerDark)
reloadButton = button("Reload", "Tải lại", UDim2.new(.6, 5, 0, 0), UDim2.new(.4, -5, 1, 0), footer, H.Load, colors.raised)
-- Credentials live in a private closure for the current execution only.
-- The simulator builds no credential inputs, so exports cannot capture them.
do
    local demo = __HUB_SIMULATOR == true
    local modal = make("Frame", {Name="AutoHubTelegramPanel", BackgroundColor3=colors.base, Active=true,
        Visible=false, Size=UDim2.new(1,0,1,0), BorderSizePixel=0, ZIndex=15}, panel)
    corner(modal, 16)
    local heading = label("AutoHubTelegramTitle", "Cấu hình Telegram", UDim2.fromOffset(18,12),
        UDim2.new(1,-86,0,36),modal,16)
    heading.Font = Enum.Font.GothamBold
    local info = make("ScrollingFrame", {Name="AutoHubTelegramForm", Active=true, Position=UDim2.fromOffset(16,60),
        Size=UDim2.new(1,-32,1,-70), CanvasSize=UDim2.fromOffset(0,demo and 295 or 434),
        BorderSizePixel=0, BackgroundTransparency=1, ScrollBarThickness=3,
        ScrollingDirection=Enum.ScrollingDirection.Y, ClipsDescendants=true},modal)
    local function note(name, message, y, h, color)
        return label("AutoHubTelegram"..name,message,UDim2.fromOffset(3,y),UDim2.new(1,-12,0,h),info,12,color or colors.muted)
    end
    local function input(name, y, hint)
        local box = make("TextBox", {Name="AutoHubTelegram"..name, Text="", ClearTextOnFocus=false, MultiLine=false,
            PlaceholderText=hint, Font=Enum.Font.Gotham, TextSize=13, TextColor3=colors.text, PlaceholderColor3=colors.muted,
            BackgroundColor3=colors.raised, BorderSizePixel=0, Position=UDim2.fromOffset(2,y), Size=UDim2.new(1,-10,0,44)},info)
        corner(box,9)
        return box
    end
    local tokenBox, chatBox
    if demo then
        note("Intro","Chế độ mô phỏng · Chỉ dùng dữ liệu mẫu. Không nhập token thật và không gửi tin nhắn ra ngoài.",0,62,colors.accent)
    else
        note("Intro","Chỉ lưu trong phiên. Hãy dùng executor tin cậy. Mở chat với bot và gửi /start trước khi thử.",0,52)
        note("TokenLabel","Bot Token",56,20,colors.text)
        tokenBox = input("Token",80,"")
        tokenBox.TextTransparency = 1
        local mask = label("AutoHubTelegramMask","Dán token từ BotFather",UDim2.fromOffset(12,0),
            UDim2.new(1,-24,1,0),tokenBox,12,colors.muted)
        connect(tokenBox:GetPropertyChangedSignal("Text"),function()
            mask.Text = tokenBox.Text == "" and "Dán token từ BotFather" or "••••••••••••"
        end)
        note("ChatLabel","Chat ID",134,20,colors.text)
        chatBox = input("ChatId",158,"ID cá nhân, nhóm hoặc @tên_kênh")
    end
    local y = demo and 76 or 216
    local result = note("Result","",y+52,58,colors.accent)
    local feedback
    local function clearInputs()
        if tokenBox then
            tokenBox.Text, chatBox.Text = "", ""
            pcall(function() tokenBox:ReleaseFocus(); chatBox:ReleaseFocus() end)
        end
    end
    closeTelegram = function()
        modal.Visible = false
        clearInputs()
        feedback = nil
    end
    refreshTelegram = function()
        if not modal.Visible or not telegram then return end
        local t = telegram.Status()
        result.Text = feedback or t.status
        result.TextColor3 = feedback and colors.warning or colors.accent
    end
    openTelegram = function()
        if not H.Shared or not telegram then return false end
        pcall(function() H.Search:ReleaseFocus() end)
        clearInputs()
        info.CanvasPosition = Vector2.new(0,0)
        feedback = nil
        modal.Visible = true
        refreshTelegram()
        return true, "Cấu hình Telegram"
    end
    local function action(name, title, x, width, offset, callback, color)
        return button("Telegram"..name,title,UDim2.new(x,2,0,offset),UDim2.new(width,-9,0,45),info,function()
            if not modal.Visible or not telegram or not H.Shared then return end
            local ok, message = callback()
            feedback = not ok and message or nil
            refreshTelegram()
            render()
        end,color)
    end
    button("TelegramClose","Đóng",UDim2.new(1,-78,0,10),UDim2.fromOffset(62,40),modal,closeTelegram)
    action("Save",demo and "Lưu dữ liệu mẫu" or "Lưu",0,.5,y,function()
        local ok, message = telegram.Save(tokenBox and tokenBox.Text, chatBox and chatBox.Text)
        clearInputs()
        return ok, message
    end,colors.accentDark)
    action("Test","Gửi thử",.5,.5,y,function()
        if tokenBox and (tokenBox.Text ~= "" or chatBox.Text ~= "") then return false, "Lưu thay đổi trước khi gửi thử." end
        return telegram.Test()
    end)
    note("Help","Trong Phát triển, chọn “Gửi báo cáo Telegram” để gửi file JSON một lần. Bật “Gửi sự kiện Telegram” để nhận tin tóm tắt tự động.",y+113,56)
    action("Clear","Xóa cấu hình",0,1,y+177,function()
        telegram.Clear()
        clearInputs()
        return true
    end,colors.dangerDark)
end


local launcherMoved = false
launcher = button("Launcher", "◈", UDim2.fromOffset(0, 0), UDim2.fromOffset(launcherSize, launcherSize), gui,
    function() if launcherMoved then launcherMoved = false; return end; H.SetCollapsed(false) end, colors.base)
launcher.Visible, launcher.TextSize, launcher.Font = false, 31, Enum.Font.GothamBold
for _, child in ipairs(launcher:GetChildren()) do
    if child:IsA("UICorner") then child.CornerRadius = UDim.new(.5, 0) end
end
stroke(launcher, colors.accent)
launcherDot = make("Frame", {Name = "AutoHubLauncherStatus", Position = UDim2.new(1, -13, 0, 3),
    Size = UDim2.fromOffset(10, 10), BackgroundColor3 = colors.muted, BorderSizePixel = 0, Active = false}, launcher)
corner(launcherDot, 5)
stroke(launcherDot, colors.base)
H.Launcher = launcher

-- No full-screen backdrop: only this small, draggable card occupies the game
-- during normal learning. The module owns the optional manual picking shield.
guide = make("Frame", {Name = "AutoHubGuide", Size = UDim2.fromOffset(guideWidth, guideHeight),
    BackgroundColor3 = colors.base, BorderSizePixel = 0, ClipsDescendants = true, Active = true, Visible = false, ZIndex = 10}, gui)
corner(guide, 14); stroke(guide, colors.accent)
guideHeader = make("Frame", {Name = "AutoHubGuideHeader", Size = UDim2.new(1, -48, 0, 50),
    BackgroundTransparency = 1, Active = true}, guide)
guideProgress = label("AutoHubGuideProgress", "", UDim2.fromOffset(12, 7), UDim2.new(1, -12, 0, 14), guideHeader, 9, colors.accent)
guideProgress.Font = Enum.Font.GothamBold
guideTitle = label("AutoHubGuideTitle", "", UDim2.fromOffset(12, 23), UDim2.new(1, -12, 0, 23), guideHeader, 14)
guideTitle.Font, guideTitle.TextWrapped, guideTitle.TextTruncate = Enum.Font.GothamMedium, false, Enum.TextTruncate.AtEnd
guideCancel = button("GuideCancel", "×", UDim2.new(1, -46, 0, 3), UDim2.fromOffset(42, 42), guide,
    function() H.RunGuidanceAction("cancel") end, colors.base)
guideCancel.TextSize = 22
guideMessage = label("AutoHubGuideMessage", "", UDim2.fromOffset(12, 49), UDim2.new(1, -24, 0, 54), guide, 12, colors.muted)
guideMessage.TextYAlignment = Enum.TextYAlignment.Top
guideHint = label("AutoHubGuideHint", "Kéo tiêu đề để tránh che nút trong game", UDim2.fromOffset(12, 100), UDim2.new(1, -24, 0, 14), guide, 9, colors.muted)
for index = 1, 2 do
    guideActions[index] = button("GuideAction" .. index, "", UDim2.fromOffset(0, 0), UDim2.fromOffset(160, 38), guide, function()
        local value = H.Guidance
        local action = value and value.actions[index]
        if action and action.enabled then H.RunGuidanceAction(action.id) end
    end, colors.raised)
    guideActions[index].TextSize = 11
end
H.Guide, H.GuideHeader = guide, guideHeader

-- Both drag surfaces are clamped; touch gestures do not leave the window offscreen.
local dragInput, dragStart, dragX, dragY, dragTarget
local function beginDrag(input, target)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragInput, dragStart, dragTarget = input, input.Position, target
        dragX, dragY = target == "panel" and panelX or target == "guide" and guideX or launcherX,
            target == "panel" and panelY or target == "guide" and guideY or launcherY
        if target == "launcher" then launcherMoved = false end
    end
end
connect(header.InputBegan, function(input) beginDrag(input, "panel") end)
connect(launcher.InputBegan, function(input) beginDrag(input, "launcher") end)
connect(guideHeader.InputBegan, function(input) beginDrag(input, "guide") end)
connect(UIS.InputChanged, function(input)
    if not dragInput then return end
    local mouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement
    if input == dragInput or mouse then
        local delta = input.Position - dragStart
        if dragTarget == "panel" then
            panelX, panelY = clampPosition(dragX + delta.X, dragY + delta.Y, panelWidth, panelHeight)
            panel.Position = UDim2.fromOffset(panelX, panelY)
        elseif dragTarget == "guide" then
            guideX, guideY = clampPosition(dragX + delta.X, dragY + delta.Y, guideWidth, guideHeight)
            guide.Position = UDim2.fromOffset(guideX, guideY)
        else
            if math.abs(delta.X) + math.abs(delta.Y) > 6 then launcherMoved = true end
            launcherX, launcherY = clampPosition(dragX + delta.X, dragY + delta.Y, launcherSize, launcherSize)
            launcher.Position = UDim2.fromOffset(launcherX, launcherY)
        end
    end
end)
connect(UIS.InputEnded, function(input)
    if input == dragInput then dragInput, dragStart, dragTarget = nil, nil, nil end
end)
connect(UIS.InputBegan, function(input, processed)
    if processed or input.KeyCode ~= Enum.KeyCode.RightShift then return end
    local focused
    pcall(function() focused = UIS:GetFocusedTextBox() end)
    if not focused then H.SetCollapsed(not H.Collapsed) end
end)
connect(gui.Destroying, function() if H.Running then H.Stop("gui-destroyed") end end)
layout()
H.Load()
task.spawn(function()
    while H.Running do
        task.wait(0.5)
        if H.Running then
            if H.Active and not validHandle(H.Active) and not H.Pending then
                H.StopModule("module-closed")
            end
            layout()
            render()
        end
    end
end)
return H
