-- Deterministic Roblox API subset for the repository's real hub bundle.
-- This is a local fixture engine, not a Roblox client or server implementation.
local M = {}
local hostDebug, hostDate = debug, os.date
local unpack = table.unpack
local function array(t) return setmetatable(t or {}, {__jsonKind = 'array'}) end
local function finite(n) return type(n) == 'number' and n == n and n ~= math.huge and n ~= -math.huge end
local function jsonString(s)
    return '"' .. tostring(s):gsub('[%z\1-\31\\"]', function(c)
        local escapes = {['"']='\\"', ['\\']='\\\\', ['\n']='\\n', ['\r']='\\r', ['\t']='\\t'}
        return escapes[c] or string.format('\\u%04x', string.byte(c))
    end) .. '"'
end
function M.encode(value)
    local seen = {}
    local function encode(v)
        local kind = type(v)
        if kind == 'nil' then return 'null' end
        if kind == 'boolean' then return v and 'true' or 'false' end
        if kind == 'number' then return finite(v) and string.format('%.15g', v) or 'null' end
        if kind == 'string' then return jsonString(v) end
        assert(kind == 'table', 'Cannot serialize ' .. kind)
        assert(not seen[v], 'Cannot serialize cyclic data'); seen[v] = true
        local parts, isArray = {}, getmetatable(v) and getmetatable(v).__jsonKind == 'array'
        if isArray then for i = 1, #v do parts[#parts+1] = encode(v[i]) end
        else
            local keys = {}; for key in pairs(v) do keys[#keys+1] = tostring(key) end; table.sort(keys)
            for _, key in ipairs(keys) do parts[#parts+1] = jsonString(key) .. ':' .. encode(v[key]) end
        end
        seen[v] = nil
        return (isArray and '[' or '{') .. table.concat(parts, ',') .. (isArray and ']' or '}')
    end
    return encode(value)
end
-- HttpService's JSON subset: dense/sparse numeric arrays, string dictionaries,
-- empty arrays and numeric-key precedence. Report output must remain valid JSON.
local function encodeHttp(value)
    local seen,parts,bytes,values={},{},0,0
    local function write(piece)
        bytes=bytes+#piece;assert(bytes<=1048576,'JSONEncode output exceeds 1 MiB')
        parts[#parts+1]=piece
    end
    local function encode(v,depth)
        values=values+1;assert(values<=20000 and depth<=32,'JSONEncode complexity limit reached')
        local kind=type(v)
        if kind=='nil'then write('null')
        elseif kind=='boolean'then write(v and 'true'or 'false')
        elseif kind=='number'then assert(finite(v),'JSONEncode requires finite numbers');write(string.format('%.17g',v))
        elseif kind=='string'then assert(utf8.len(v),'JSONEncode requires UTF-8 strings');write(jsonString(v))
        else
            assert(kind=='table'and not rawget(v,'_class'),'JSONEncode supports plain tables and JSON values')
            assert(not seen[v],'JSONEncode cannot serialize cyclic tables');seen[v]=true
            local keys,maxIndex,count={},0,0
            for key in next,v do
                count=count+1;assert(count<=20000,'JSONEncode table limit reached')
                if type(key)=='number'then
                    assert(finite(key)and key%1==0 and key>=1 and key<=20000,'JSONEncode array index out of range')
                    maxIndex=math.max(maxIndex,key)
                else assert(type(key)=='string','JSONEncode keys must be strings or array indices');keys[#keys+1]=key end
            end
            if maxIndex>0 or count==0 then
                write('[')
                for i=1,maxIndex do if i>1 then write(',')end;encode(rawget(v,i),depth+1)end
                write(']')
            else
                table.sort(keys);write('{')
                for i,key in ipairs(keys)do if i>1 then write(',')end;encode(key,depth+1);write(':');encode(rawget(v,key),depth+1)end
                write('}')
            end
            seen[v]=nil
        end
    end
    encode(value,0);return table.concat(parts)
end
local function safeRecord(value,depth,seen,budget)
    depth,seen,budget=depth or 0,seen or {},budget or {remaining=3000}
    if depth>12 or budget.remaining<=0 then return nil end
    budget.remaining=budget.remaining-1
    local kind=type(value)
    if kind=='string'then
        local ok,offset=pcall(utf8.offset,value,1025)
        return ok and (offset and value:sub(1,offset-1)or value)or '<invalid UTF-8>'
    end
    if kind=='boolean'or (kind=='number'and finite(value))then return value end
    if kind~='table'or rawget(value,'_class')or seen[value]then return nil end
    seen[value]=true
    local length=rawlen(value);local result=length>0 and array()or {}
    if length>0 then
        for i=1,math.min(length,150)do local item=safeRecord(rawget(value,i),depth+1,seen,budget);if item~=nil then result[#result+1]=item end end
    else
        local count=0
        for key,item in next,value do if type(key)=='string'and #key<=100 then
            count=count+1;if count>100 then break end
            result[key]=safeRecord(item,depth+1,seen,budget)
        end end
    end
    seen[value]=nil;return result
end
local function shallow(t) local r = {}; for k,v in pairs(t or {}) do r[k]=v end; return r end
local function clamp(v,low,high) return math.max(low,math.min(high,v)) end
local function rect(x,y,w,h) return {x=x,y=y,width=math.max(0,w),height=math.max(0,h)} end
local function intersect(a,b)
    local x,y=math.max(a.x,b.x),math.max(a.y,b.y)
    return rect(x,y,math.min(a.x+a.width,b.x+b.width)-x,math.min(a.y+a.height,b.y+b.height)-y)
end
local function contains(r,x,y) return r.width>0 and r.height>0 and x>=r.x and y>=r.y and x<r.x+r.width and y<r.y+r.height end
local vecMeta = {}
local function vector(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},vecMeta) end
vecMeta.__add=function(a,b)return vector(a.X+b.X,a.Y+b.Y,a.Z+b.Z)end
vecMeta.__sub=function(a,b)return vector(a.X-b.X,a.Y-b.Y,a.Z-b.Z)end
vecMeta.__mul=function(a,b) if type(a)=='number' then a,b=b,a end; return vector(a.X*b,a.Y*b,a.Z*b) end
vecMeta.__index=function(v,k)if k=='Magnitude' then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z)end end
local function udim2(xs,x,ys,y)return {X={Scale=xs or 0,Offset=x or 0},Y={Scale=ys or 0,Offset=y or 0}}end
local function cf(x,y,z)
    local p=type(x)=='table' and vector(x.X,x.Y,x.Z) or vector(x,y,z)
    return {Position=p,X=p.X,Y=p.Y,Z=p.Z,LookVector=vector(0,0,-1)}
end
local function lookAt(position, target)
    local frame, delta = cf(position), target-position
    local distance = delta.Magnitude
    assert(distance > 0, "Cannot face a coincident point")
    frame.LookVector = delta * (1/distance)
    return frame
end
local function color(r,g,b)return {R=r or 0,G=g or 0,B=b or 0}end
local function hex(c) c=c or color(1,1,1);return string.format('#%02x%02x%02x',math.floor(clamp(c.R,0,1)*255+.5),math.floor(clamp(c.G,0,1)*255+.5),math.floor(clamp(c.B,0,1)*255+.5))end
local inheritance={TextButton='GuiButton',ImageButton='GuiButton',GuiButton='GuiObject',Frame='GuiObject',ScrollingFrame='GuiObject',TextLabel='GuiObject',ImageLabel='GuiObject',TextBox='GuiObject',GuiObject='GuiBase2d',ScreenGui='LayerCollector',LayerCollector='GuiBase2d',Part='BasePart',MeshPart='BasePart',BasePart='PVInstance',Model='PVInstance',Workspace='Model',Tool='BackpackItem'}
local eventNames={Activated=true,MouseButton1Click=true,InputBegan=true,InputChanged=true,InputEnded=true,Focused=true,FocusLost=true,TextBoxFocused=true,TextBoxFocusReleased=true,Destroying=true,Idled=true,DescendantAdded=true,DescendantRemoving=true,ChildAdded=true,ChildRemoved=true,AncestryChanged=true,Changed=true,CharacterAdded=true,CharacterRemoving=true,Heartbeat=true,RenderStepped=true,Loaded=true,Triggered=true}
local farmModes={hidden=true,stuck=true,moving=true,off=true,position=true,['position-failed']=true,mixed=true,warming=true,unrelated=true,['price-label']=true,
    ['boss-banner']=true,['boss-moving']=true,['boss-countdown']=true,['boss-paid']=true,
    ['samurai-alert']=true,['samurai-live']=true,['samurai-paid']=true,['samurai-off']=true,
    ['samurai-top']=true,['samurai-late']=true,['samurai-unsafe']=true,['samurai-outside']=true,['samurai-duplicate']=true,
    ['join-failed']=true,['leave-failed']=true,['auto-failed']=true,['respawn-failed']=true,['auto-stays-on']=true,ambiguous=true,paid=true}

function M.new(options)
    options=options or {}
    local sim={now=0,scenario=options.scenario or 'samurai',width=options.width or 1000,height=options.height or 650,events=array(),seq=0,jobs={},signals={},instances={},liveInstances=0,nextId=0,clipboard='',lastError=nil,layoutDirty=true,layout={},pointer=nil}
    assert(sim.scenario=='samurai' or sim.scenario=='sasp' or sim.scenario=='unsupported','Unknown scenario')
    sim.placeId=sim.scenario=='samurai' and 120076752101491 or (sim.scenario=='sasp' and 74183246285569 or 999999)
    sim.capabilities={getconnections=true,fireproximityprompt=true,firesignal=true,virtualUser=true,clipboard=true,taskCancel=true}
    for k,v in pairs(options.capabilities or {}) do if sim.capabilities[k]~=nil then sim.capabilities[k]=v==true end end
    sim.controls={level=90,requiredLevel=100,readable=true,openerMode='normal',openerDelay=1,openerEvent='Activated',eggMode='hidden',eggDelay=1,farmMode='hidden'}
    for k,v in pairs(options.controls or {})do sim.controls[k]=v end
    assert(farmModes[sim.controls.farmMode],'Invalid farm mode')
    -- Layout, hit testing and the browser use screen pixels. AbsolutePosition
    -- is measured from the inset origin even for a HUD drawing above it.
    local function topInset()
        return sim.scenario=='samurai' and sim.controls.farmMode=='samurai-top' and 36 or 0
    end
    sim.metrics={rebirths=0,paidActions=0,afkDown=0,afkUp=0,toolActivations=0,popupOpens=0,prompts={},eggOpen3=0,eggOpen1=0,eggAuto=0,eggAttempts=0,eggRejected=0,farmJoins=0,farmLeaves=0,farmToggles=0,raidRetries=0,respawnRequests=0,respawns=0}
    sim.worldObjects={}
    function sim:event(kind,message)
        self.seq=self.seq+1
        self.events[#self.events+1]={seq=self.seq,time=self.now,kind=kind,message=tostring(message):sub(1,1500)}
        while #self.events>250 do table.remove(self.events,1)end
    end
    local function enqueue(callback,args,delay)
        local active=0;for _,job in ipairs(sim.jobs)do if not job.cancelled and coroutine.status(job.co)~='dead'then active=active+1 end end
        assert(active<2000,'Simulator task limit reached')
        local co=type(callback)=='thread' and callback or coroutine.create(function()return callback(unpack(args or {}))end)
        sim.jobs[#sim.jobs+1]={co=co,wake=sim.now+(delay or 0),serial=#sim.jobs+1}
        return co
    end
    local function pruneSignals()
        -- Keep callbacks that may still run or reconnect through a live owner.
        -- Disconnected callbacks must not root entire stopped module sessions.
        local retained={}
        for _,s in ipairs(sim.signals)do
            if s.owner and s.owner._destroyed then
                s.connections={}
            else
                local connected={}
                for _,c in ipairs(s.connections)do if c.Connected then connected[#connected+1]=c end end
                s.connections=connected
                retained[#retained+1]=s
            end
        end
        sim.signals=retained
    end
    function sim:advance(seconds)
        assert(finite(seconds) and seconds>=0 and seconds<=300,'Advance must be between 0 and 300 seconds')
        local untilTime=self.now+seconds
        for _=1,20000 do
            local selected
            for _,job in ipairs(self.jobs) do
                if not job.cancelled and coroutine.status(job.co)~='dead' and job.wake<=untilTime and (not selected or job.wake<selected.wake)then selected=job end
            end
            if not selected then
                self.now=untilTime
                local retained={};for _,job in ipairs(self.jobs)do if not job.cancelled and coroutine.status(job.co)~='dead'then retained[#retained+1]=job end end;self.jobs=retained
                pruneSignals()
                return
            end
            self.now=selected.wake
            local ticks=0
            hostDebug.sethook(selected.co,function()ticks=ticks+1;if ticks>100 then error('Simulator instruction budget exceeded',0)end end,'',10000)
            local ok,delay=coroutine.resume(selected.co)
            hostDebug.sethook(selected.co)
            if not ok then
                selected.cancelled=true;self.lastError=tostring(delay);self:event('runtime.error',delay)
            elseif coroutine.status(selected.co)~='dead' then
                selected.wake=self.now+math.max(finite(delay) and delay or .01,.001)
            end
        end
        error('Simulator scheduler work limit exceeded')
    end
    local function signal(owner,name)
        local s={connections={},owner=owner,name=name}
        sim.signals[#sim.signals+1]=s
        function s:Connect(callback)
            assert(type(callback)=='function','Signal callback must be a function')
            local c={Connected=true,Enabled=true,LuaConnection=true,ForeignState=false,Function=callback}
            function c:Disconnect()self.Connected=false;self.Enabled=false end
            function c:Disable()self.Enabled=false end
            function c:Enable()if self.Connected then self.Enabled=true end end
            self.connections[#self.connections+1]=c;return c
        end
        function s:Once(callback)local c;c=self:Connect(function(...)c:Disconnect();return callback(...)end);return c end
        function s:Emit(...)
            local args={...}
            for _,c in ipairs({unpack(self.connections)})do if c.Connected and c.Enabled then enqueue(c.Function,args,0)end end
        end
        function s:Wait()
            local result,done
            local c=self:Connect(function(...)result={...};done=true end)
            while not done do coroutine.yield(.01)end;c:Disconnect();return unpack(result)
        end
        return s
    end
    local methods={}
    function methods:IsA(class)
        if class=='Instance'then return true end
        local current=self._class
        while current do if current==class then return true end;current=inheritance[current]end
        return false
    end
    function methods:GetChildren()return {unpack(self._children)}end
    function methods:GetDescendants()
        local result={};local function visit(node)for _,c in ipairs(node._children)do result[#result+1]=c;assert(#result<=5000,'Instance limit reached');visit(c)end end;visit(self);return result
    end
    function methods:FindFirstChild(name,recursive)
        for _,c in ipairs(self._children)do if c.Name==name then return c end end
        if recursive then for _,c in ipairs(self._children)do local found=c:FindFirstChild(name,true);if found then return found end end end
    end
    function methods:WaitForChild(name,timeout)
        local began=sim.now;local found=self:FindFirstChild(name)
        while not found and sim.now-began<(timeout or 20) do coroutine.yield(.05);found=self:FindFirstChild(name)end
        return found
    end
    function methods:FindFirstChildOfClass(class)for _,c in ipairs(self._children)do if c.ClassName==class then return c end end end
    function methods:FindFirstChildWhichIsA(class,recursive)
        for _,c in ipairs(self._children)do if c:IsA(class)then return c end end
        if recursive then for _,c in ipairs(self._children)do local found=c:FindFirstChildWhichIsA(class,true);if found then return found end end end
    end
    function methods:IsDescendantOf(parent)local p=self.Parent;while p do if p==parent then return true end;p=p.Parent end;return false end
    function methods:GetFullName()local names,node={},self;while node do table.insert(names,1,node.Name);node=node.Parent end;return table.concat(names,'.')end
    function methods:GetAttribute(name)return self._attributes[name]end
    function methods:SetAttribute(name,value)self._attributes[name]=value end
    function methods:GetPropertyChangedSignal(name)
        self._properties[name]=self._properties[name] or signal(self,name);return self._properties[name]
    end
    function methods:CaptureFocus()
        assert(self:IsA('TextBox')and not self._destroyed,'CaptureFocus requires a live TextBox')
        if self.TextEditable==false or sim.focusedTextBox==self then return end
        if sim.focusedTextBox then sim.focusedTextBox:ReleaseFocus(false)end
        sim.focusedTextBox=self
        if self.ClearTextOnFocus then self.Text=''end
        self.Focused:Emit()
        if sim.uis then sim.uis.TextBoxFocused:Emit(self)end
    end
    function methods:ReleaseFocus(enterPressed)
        assert(self:IsA('TextBox'),'ReleaseFocus requires a TextBox')
        if sim.focusedTextBox~=self then return end
        sim.focusedTextBox=nil
        self.FocusLost:Emit(enterPressed==true,nil)
        if sim.uis then sim.uis.TextBoxFocusReleased:Emit(self)end
    end
    function methods:IsFocused()return sim.focusedTextBox==self end
    function methods:GetFocusedTextBox()
        assert(self.ClassName=='UserInputService','GetFocusedTextBox requires UserInputService')
        return sim.focusedTextBox
    end
    function methods:Destroy()
        if self._destroyed or self._destroying then return end
        self._destroying=true
        if sim.focusedTextBox==self then self:ReleaseFocus(false)end
        -- Destroying listeners run immediately, as lifecycle cleanup must precede deletion.
        for _,c in ipairs({unpack(self.Destroying.connections)})do if c.Connected and c.Enabled then local ok,err=pcall(c.Function);if not ok then sim:event('runtime.error',err)end end end
        for _,c in ipairs(self:GetChildren())do c:Destroy()end
        self.Parent=nil;self._destroyed=true
        sim.instances[self._id]=nil
        sim.liveInstances=sim.liveInstances-1
        for _,s in pairs(self._events)do for _,c in ipairs(s.connections)do c:Disconnect()end end
        for _,s in pairs(self._properties)do for _,c in ipairs(s.connections)do c:Disconnect()end end
        sim.layoutDirty=true
    end
    -- Hit tests take GUI coordinates. Rendering and the pointer driver use screen pixels.
    function methods:GetGuiObjectsAtPosition(x,y)return sim:hits(x,y+topInset())end
    function methods:Activate()
        assert(self:IsA('Tool'),'Activate is only implemented for Tool')
        sim.metrics.toolActivations=sim.metrics.toolActivations+1
        sim:event('fixture.tool','Equipped tool activated (simulated)')
        local target,dist
        for _,entry in ipairs(sim.worldObjects)do if entry.kind=='npc' or entry.kind=='boss'then
            local h=entry.object:FindFirstChildOfClass('Humanoid');local part=entry.object.PrimaryPart
            local d=(part.Position-sim.characterRoot.Position).Magnitude
            if h.Health>0 and (not dist or d<dist)then target,dist=entry,d end
        end end
        if target and dist<=12 then local h=target.object:FindFirstChildOfClass('Humanoid');h.Health=math.max(0,h.Health-10)end
    end
    local function instance(class)
        assert(sim.liveInstances<5000,'Simulator live instance limit reached')
        sim.nextId=sim.nextId+1;sim.liveInstances=sim.liveInstances+1
        local o={_id='i'..sim.nextId,_order=sim.nextId,_class=class,_props={Name=class,Visible=true,Enabled=true,Text='',Size=udim2(0,100,0,100),Position=udim2(),AnchorPoint=vector(),BackgroundColor3=color(.64,.64,.64),BackgroundTransparency=0,TextColor3=color(0,0,0),TextSize=14,ZIndex=1,DisplayOrder=0,LayoutOrder=0,CanvasPosition=vector(),CanvasSize=udim2(),Active=false},_children={},_events={},_properties={},_attributes={},_destroyed=false}
        sim.instances[o._id]=o
        if class=='ScreenGui'then o._props.BackgroundTransparency=1 end
        if class=='TextBox'then
            o._props.TextEditable=true;o._props.ClearTextOnFocus=true;o._props.PlaceholderText=''
            o._props.PlaceholderColor3=color(.7,.7,.7);o._props.CursorPosition=-1;o._props.SelectionStart=-1
        end
        if class=='TextButton'or class=='ImageButton'then o._props.AutoButtonColor=true end
        if class=='UIStroke'then o._props.Color=color();o._props.Thickness=1;o._props.Transparency=0 end
        if class=='ProximityPrompt'then o._props.ActionText='Interact';o._props.ObjectText='Object';o._props.MaxActivationDistance=10 end
        if class=='Humanoid'then o._props.Health=100 end
        if class=='Part' or class=='MeshPart'then o._props.Position=vector();o._props.CFrame=cf()end
        return setmetatable(o,{
            __index=function(t,key)
                if key=='ClassName'then return t._class end
                if key=='Parent'then return rawget(t,'_parent')end
                if key=='AbsolutePosition' or key=='AbsoluteSize'then
                    sim:layoutGui();local r=sim.layout[t._id];r=r and r.rect or rect(0,0,0,0)
                    return key=='AbsolutePosition' and vector(r.x,r.y-topInset()) or vector(r.width,r.height)
                end
                if methods[key]then return methods[key]end
                if eventNames[key]then t._events[key]=t._events[key] or signal(t,key);return t._events[key]end
                local value=t._props[key];if value~=nil then return value end
                return methods.FindFirstChild(t,key)
            end,
            __newindex=function(t,key,value)
                if key:sub(1,1)=='_'then rawset(t,key,value);return end
                if key=='Parent'then
                    local old=rawget(t,'_parent');if old==value then return end
                    if value then assert(not value._destroyed,'Cannot parent into destroyed Instance');assert(value~=t and not value:IsDescendantOf(t),'Parent cycle')end
                    if old then for i,c in ipairs(old._children)do if c==t then table.remove(old._children,i);break end end;old.ChildRemoved:Emit(t)end
                    rawset(t,'_parent',value)
                    if value then value._children[#value._children+1]=t;value.ChildAdded:Emit(t);local ancestor=value;while ancestor do ancestor.DescendantAdded:Emit(t);ancestor=ancestor.Parent end end
                    t.AncestryChanged:Emit(t,value)
                else
                    local old=t._props[key];t._props[key]=value
                    if key=='CFrame'and t:IsA('BasePart')then t._props.Position=value.Position or vector(value.X,value.Y,value.Z)
                    elseif key=='Position'and t:IsA('BasePart')then t._props.CFrame=cf(value)end
                    if old~=value then if t._properties[key]then t._properties[key]:Emit()end;if t._events.Changed then t._events.Changed:Emit(key)end end
                end
                if value==false and (key=='Visible'or key=='Enabled'or key=='TextEditable')and sim.focusedTextBox
                    and (sim.focusedTextBox==t or sim.focusedTextBox:IsDescendantOf(t))then sim.focusedTextBox:ReleaseFocus(false)end
                sim.layoutDirty=true
            end,
        })
    end
    sim.instance=instance
    local function make(class,name,parent,props)local o=instance(class);o.Name=name or class;for k,v in pairs(props or {})do o[k]=v end;o.Parent=parent;return o end
    local function size(w,h)return udim2(0,w,0,h)end
    local function pos(x,y)return udim2(0,x,0,y)end
    local player=make('Player','SimulatorPlayer',nil,{UserId=123456789,DisplayName='Simulator Player'})
    local pg=make('PlayerGui','PlayerGui',player)
    local workspace=make('Workspace','Workspace')
    workspace.CurrentCamera=make('Camera','Camera',workspace,{ViewportSize=vector(sim.width,sim.height),CFrame=cf()})
    local uis=make('UserInputService','UserInputService',nil,{TouchEnabled=true,MouseEnabled=true})
    sim.player,sim.pg,sim.workspace,sim.uis=player,pg,workspace,uis
    local executor,globals={},{}
    sim.executor,sim.globals=executor,globals
    local enum=setmetatable({},{__index=function(t,k)local values=setmetatable({},{__index=function(v,n)local e=k..'.'..n;rawset(v,n,e);return e end});rawset(t,k,values);return values end})
    -- Let scripts request a rotation while keeping the fixture's actual
    -- viewport fixed, as on a cloud device that ignores the preference.
    pg.ScreenOrientation=enum.ScreenOrientation.Sensor
    pg.CurrentScreenOrientation=sim.width>sim.height and enum.ScreenOrientation.LandscapeRight or enum.ScreenOrientation.Portrait
    local safeTable=shallow(table);safeTable.find=function(t,v)for i,x in ipairs(t)do if x==v then return i end end end;safeTable.clear=function(t)for k in pairs(t)do t[k]=nil end end
    local safeMath=shallow(math);safeMath.clamp=clamp
    local E={_G=globals,assert=assert,error=error,ipairs=ipairs,pairs=pairs,next=next,pcall=pcall,xpcall=xpcall,select=select,tonumber=tonumber,tostring=tostring,type=type,rawequal=rawequal,rawget=rawget,rawset=rawset,setmetatable=setmetatable,getmetatable=getmetatable,table=safeTable,string=shallow(string),math=safeMath,coroutine=shallow(coroutine),utf8=shallow(utf8)}
    E.Instance={new=instance};E.Enum=enum;E.UDim2={new=udim2,fromOffset=function(x,y)return size(x,y)end,fromScale=function(x,y)return udim2(x,0,y,0)end};E.UDim={new=function(s,o)return {Scale=s,Offset=o}end};E.Vector2={new=vector};E.Vector3={new=vector};E.CFrame={new=cf,lookAt=lookAt};E.Color3={new=color,fromRGB=function(r,g,b)return color(r/255,g/255,b/255)end}
    -- A fixed UTC epoch makes recorded sessions replay byte-for-byte.
    E.os={clock=function()return sim.now end,date=function(format,timestamp)
        format=format or '!%c';if format:sub(1,1)~='!'then format='!'..format end
        return hostDate(format,timestamp or (1700000000+math.floor(sim.now)))
    end};E.workspace=workspace
    E.getgenv=function()return executor end
    -- Keep the Telegram panel in demo mode. No transport or credential
    -- inputs are provided in either native or WebAssembly sessions.
    E.__HUB_SIMULATOR=true
    E.typeof=function(v)if type(v)=='table' and rawget(v,'_class')then return 'Instance'end;return type(v)end
    local function logArgs(kind,... )local pieces={};for i=1,select('#',...)do pieces[#pieces+1]=tostring(select(i,...))end;sim:event(kind,table.concat(pieces,' '))end
    E.print=function(...)logArgs('print',...)end;E.warn=function(...)logArgs('warn',...)end
    E.task={spawn=function(fn,...)return enqueue(fn,{...},0)end,defer=function(fn,...)return enqueue(fn,{...},0)end,delay=function(delay,fn,...)return enqueue(fn,{...},delay)end,wait=function(seconds)return coroutine.yield(seconds or .01)end}
    local vu={CaptureController=function()assert(sim.capabilities.virtualUser,'VirtualUser unavailable')end,Button2Down=function()assert(sim.capabilities.virtualUser,'VirtualUser unavailable');sim.metrics.afkDown=sim.metrics.afkDown+1;sim:event('fixture.afk','VirtualUser button down')end,Button2Up=function()sim.metrics.afkUp=sim.metrics.afkUp+1;sim:event('fixture.afk','VirtualUser button up')end}
    local guiService={GetGuiInset=function()return vector(0,topInset()),vector()end}
    local services={Players={LocalPlayer=player,GetPlayerFromCharacter=function(_,model)return model==player.Character and player or nil end},UserInputService=uis,Workspace=workspace,VirtualUser=vu,GuiService=guiService,RunService={Heartbeat=signal(nil,'Heartbeat'),RenderStepped=signal(nil,'RenderStepped')},StarterGui={SetCore=function(_,key,value)sim:event('notification',key..': '..tostring(value))end},HttpService={JSONEncode=function(_,value)return encodeHttp(value)end}}
    E.game={PlaceId=sim.placeId,GameId=sim.scenario=='unsupported'and 999999 or 123456,Loaded=signal(nil,'Loaded')}
    function E.game:IsLoaded()return true end
    function E.game:GetService(name)
        assert(services[name],'Unsupported simulated service: '..tostring(name))
        if name=='VirtualUser'then assert(sim.capabilities.virtualUser,'VirtualUser unavailable')end
        return services[name]
    end
    sim.env=E
    function sim:applyCapabilities(values)
        for k,v in pairs(values or {})do assert(self.capabilities[k]~=nil,'Unknown capability: '..tostring(k));self.capabilities[k]=v==true end
        E.getconnections=self.capabilities.getconnections and function(s)return s.connections end or nil
        E.firesignal=self.capabilities.firesignal and function(s,...)assert(s and s.Emit,'Expected signal');s:Emit(...)end or nil
        E.fireproximityprompt=self.capabilities.fireproximityprompt and function(p)assert(p:IsA('ProximityPrompt'),'Expected prompt');if p.Enabled then p.Triggered:Emit(player)end end or nil
        E.setclipboard=self.capabilities.clipboard and function(value)self.clipboard=tostring(value);self:event('clipboard','Captured '..#self.clipboard..' characters')end or nil
        E.toclipboard=E.setclipboard
        E.task.cancel=self.capabilities.taskCancel and function(co)for _,job in ipairs(self.jobs)do if job.co==co then job.cancelled=true end end end or nil
        self:event('capabilities','Executor capabilities updated')
    end
    sim:applyCapabilities({})
    function sim:layoutGui()
        if not self.layoutDirty then return end
        self.layoutDirty=false;self.layout={}
        local viewport=rect(0,0,self.width,self.height)
        local inset=topInset()
        local safeArea=rect(0,inset,self.width,self.height-inset)
        local function visit(node,parentRect,clip,visible,display,z,listOffset)
            local p=node._props;local isGui=node:IsA('GuiObject');local r=parentRect
            if node:IsA('ScreenGui')then
                visible=visible and p.Enabled~=false;display=p.DisplayOrder or 0;z=0
                r=p.IgnoreGuiInset and viewport or safeArea
            elseif isGui then
                local d,pd=p.Size or size(100,100),p.Position or pos(0,0)
                local w,h=parentRect.width*d.X.Scale+d.X.Offset,parentRect.height*d.Y.Scale+d.Y.Offset
                local anchor=p.AnchorPoint or vector()
                local x=parentRect.x+parentRect.width*pd.X.Scale+pd.X.Offset-w*anchor.X
                local y=parentRect.y+(listOffset or (parentRect.height*pd.Y.Scale+pd.Y.Offset))-h*anchor.Y
                r=rect(x,y,w,h);visible=visible and p.Visible~=false
                local shown=intersect(r,clip);local effective=math.max(z,p.ZIndex or 1)
                self.layout[node._id]={object=node,rect=r,clip=clip,visible=visible and shown.width>0 and shown.height>0,display=display,z=effective}
                z=effective
            end
            local childClip=clip
            if isGui and (p.ClipsDescendants or node:IsA('ScrollingFrame'))then childClip=intersect(clip,r)end
            local layout
            for _,c in ipairs(node._children)do if c.ClassName=='UIListLayout'then layout=c;break end end
            local children=node:GetChildren()
            if layout then table.sort(children,function(a,b)local al,bl=a.LayoutOrder or 0,b.LayoutOrder or 0;return al==bl and a._order<b._order or al<bl end)end
            local total=0;local offsets={};local padding=layout and layout.Padding or {Scale=0,Offset=0}
            if layout then for _,c in ipairs(children)do if c:IsA('GuiObject')then offsets[c]=total;local d=c.Size;total=total+r.height*d.Y.Scale+d.Y.Offset+r.height*(padding.Scale or 0)+(padding.Offset or 0)end end end
            local scroll=0
            if node:IsA('ScrollingFrame')then
                local cs=p.CanvasSize or udim2();local height=math.max(total,r.height*cs.Y.Scale+cs.Y.Offset)
                scroll=clamp((p.CanvasPosition or vector()).Y,0,math.max(0,height-r.height));p.CanvasPosition=vector(0,scroll)
                node._maxScroll=math.max(0,height-r.height)
            end
            local childRect=rect(r.x,r.y-scroll,r.width,r.height)
            for _,c in ipairs(children)do visit(c,childRect,childClip,visible,display,z,offsets[c])end
        end
        for _,root in ipairs(self.pg:GetChildren())do visit(root,viewport,viewport,true,0,0)end
    end
    function sim:hits(x,y)
        self:layoutGui();local found={}
        for _,item in pairs(self.layout)do if item.visible and contains(item.rect,x,y)and contains(item.clip,x,y)then found[#found+1]=item end end
        table.sort(found,function(a,b)if a.display~=b.display then return a.display>b.display end;if a.z~=b.z then return a.z>b.z end;return a.object._order>b.object._order end)
        local result={};for _,item in ipairs(found)do result[#result+1]=item.object end;return result
    end
    local function targetAt(x,y)
        for _,node in ipairs(sim:hits(x,y))do
            local candidate=node
            while candidate and candidate:IsA('GuiObject')do
                if candidate:IsA('GuiButton')or candidate:IsA('TextBox')or candidate.Active or (candidate._events.InputBegan and #candidate._events.InputBegan.connections>0)then return candidate end
                candidate=candidate.Parent
            end
        end
    end
    function sim:input(phase,x,y,inputType)
        assert(finite(x)and finite(y),'Pointer coordinates must be numeric')
        if phase=='down'then
            local target=targetAt(x,y)
            if target and target:IsA('TextBox')then target:CaptureFocus()
            elseif self.focusedTextBox then self.focusedTextBox:ReleaseFocus(false)end
            local input={UserInputType=inputType=='touch'and enum.UserInputType.Touch or enum.UserInputType.MouseButton1,Position=vector(x,y-topInset()),UserInputState=enum.UserInputState.Begin}
            self.pointer={input=input,target=target,x=x,y=y}
            uis.InputBegan:Emit(input,target~=nil);if target then target.InputBegan:Emit(input)end
        elseif phase=='move'then
            if self.pointer then
                local input=self.pointer.input
                if input.UserInputType==enum.UserInputType.Touch then input.Position=vector(x,y-topInset());uis.InputChanged:Emit(input)
                else uis.InputChanged:Emit({UserInputType=enum.UserInputType.MouseMovement,Position=vector(x,y-topInset()),UserInputState=enum.UserInputState.Change})end
            end
        elseif phase=='up'then
            local pointer=self.pointer
            if pointer then
                local input=pointer.input;input.Position=vector(x,y-topInset());input.UserInputState=enum.UserInputState.End
                uis.InputEnded:Emit(input,false)
                local target=pointer.target
                if target and not target._destroyed then
                    target.InputEnded:Emit(input)
                    if target:IsA('GuiButton')and target==targetAt(x,y)and math.abs(x-pointer.x)+math.abs(y-pointer.y)<8 then
                        target.MouseButton1Click:Emit();target.Activated:Emit(input,1)
                        self:event('input.click',target:GetFullName()..' | '..tostring(target.Text or ''))
                    end
                end
                self.pointer=nil
            end
        else error('Unknown pointer phase')end
        self:advance(0)
    end
    local function fixtureButton(name,text,parent,x,y,w,h,callback,event)
        local b=make('TextButton',name,parent,{Text=text,Position=pos(x,y),Size=size(w,h),BackgroundColor3=color(.15,.3,.37),TextColor3=color(1,1,1),TextSize=15,Active=true,Interactable=true})
        if callback then b[event or 'Activated']:Connect(callback)end;return b
    end
    local gameGui=make('ScreenGui','FixtureGameGui',pg,{DisplayOrder=0,ResetOnSpawn=false})
    local gameMain=make('Frame','Main',gameGui,{Size=udim2(1,0,1,0),BackgroundTransparency=1})
    sim.gameGui,sim.gameMain=gameGui,gameMain
    function sim:createCharacter()
        if player.Character then player.CharacterRemoving:Emit(player.Character);player.Character:Destroy()end
        local character=make('Model','Character',workspace)
        local root=make('Part','HumanoidRootPart',character,{Position=vector(0,0,0)});character.PrimaryPart=root
        local humanoid=make('Humanoid','Humanoid',character,{Health=100, WalkSpeed=16, AutoRotate=true})
        if sim.scenario=='samurai'then
            -- A reset leaves the dead model in place until a new character
            -- arrives. A manual replacement supersedes the pending one.
            local pending
            humanoid:GetPropertyChangedSignal('Health'):Connect(function()
                if player.Character~=character then return end
                if humanoid.Health>0 then pending=nil;return end
                if pending then return end
                sim.metrics.respawnRequests=sim.metrics.respawnRequests+1
                sim:event('fixture.respawnRequest','Local character died')
                if sim.controls.farmMode=='respawn-failed'then return end
                pending=enqueue(function()
                    if pending~=coroutine.running() or player.Character~=character or humanoid.Health>0 then return end
                    sim:createCharacter()
                    sim.metrics.respawns=sim.metrics.respawns+1
                    if sim.farm then
                        sim.farm.map.Text='Home'
                        sim.farm.resetAfterRespawn()
                    end
                    sim:event('fixture.respawn','Local character replaced after death')
                end,{},3)
            end)
        end
        -- Flat-world walking for the simulation. A zero request or respawn
        -- stops integration without moving to the destination in one step.
        local velocity,integrating
        function humanoid:Move(direction,cameraRelative)
            assert(not cameraRelative,'Simulator only supports world-relative movement')
            velocity=direction
            if integrating or velocity.Magnitude==0 then return end
            integrating=true
            enqueue(function()
                while player.Character==character and root.Parent and humanoid.Health>0 and velocity.Magnitude>0 do
                    root.Position=root.Position+velocity*(humanoid.WalkSpeed*.05)
                    coroutine.yield(.05)
                end
                integrating=false
            end,{},.05)
        end
        make('Tool','TrainingSword',character)
        player.Character=character;sim.characterRoot=root;player.CharacterAdded:Emit(character)
    end
    sim:createCharacter()
    if sim.scenario=='samurai'then
        local menu=make('Frame','Menu',gameMain,{Position=udim2(0,18,1,-110),Size=size(180,90),BackgroundTransparency=1})
        local generation,kind,openerConnection=0,nil,nil
        local nested
        local function popupKind()
            local mode=sim.controls.openerMode
            return (mode=='lazy'or mode=='ambiguous'or mode=='unrelated')and mode or 'regular'
        end
        local function updateLevel()
            -- The icon keeps updating even when the popup label is still loading.
            if sim.opener and sim.progress and sim.progress.Parent==sim.opener then
                local percent=math.floor(100.0*sim.controls.level/math.max(1,sim.controls.requiredLevel))
                sim.progress.Text=math.min(100,percent)..'%'
            end
            if sim.levelBar and not sim.levelBar._destroyed then
                sim.levelBar.Text=sim.controls.readable and ('Level '..tostring(sim.controls.level)..'/'..tostring(sim.controls.requiredLevel))or 'Loading...'
            end
        end
        local function createPopup()
            local popup=make('Frame','Popup',gameMain,{Position=udim2(.5,-150,.4,-20),Size=size(300,185),Visible=false,BackgroundColor3=color(.1,.17,.22),ZIndex=3})
            make('TextLabel','PopupTitle',popup,{Text='Rebirth • local fixture',Position=pos(12,10),Size=size(276,26),BackgroundTransparency=1,TextColor3=color(1,1,1),TextSize=18})
            local bar=make('TextLabel','LevelBar',popup,{Position=pos(12,50),Size=size(276,34),BackgroundTransparency=1,TextColor3=color(.75,.9,.95),TextSize=18})
            local buttons=make('Frame','Buttons',popup,{Position=pos(12,106),Size=size(276,56),BackgroundTransparency=1})
            local function rebirth()
                if popup._destroyed or not popup.Visible then sim:event('fixture.rejected','Hidden rebirth button rejected');return end
                if sim.controls.level<sim.controls.requiredLevel then sim:event('fixture.rejected','Insufficient simulated level');return end
                -- Switching to noop while the popup is already open models a
                -- successful callback with no visible change from the game.
                if sim.controls.openerMode=='noop'then sim:event('fixture.unconfirmed','Rebirth had no effect');return end
                sim.metrics.rebirths=sim.metrics.rebirths+1;sim.controls.level=1;popup.Visible=false;sim:updateFixture();sim:event('fixture.rebirth','Simulated rebirth accepted; level reset to 1')
                if sim.farm and sim.farm.resetAfterRebirth then sim.farm.resetAfterRebirth()end
            end
            local ambiguous=sim.controls.openerMode=='ambiguous'
            local confirm=fixtureButton('Confirm','Rebirth',buttons,0,0,ambiguous and 86 or 132,42,rebirth,'MouseButton1Click')
            if nested then
                popup.Name,popup.Parent='Content',nested.panel
                local gauge=make('Frame','Gauge',popup,{Size=udim2(1,0,1,0),BackgroundTransparency=1})
                bar.Name,bar.Parent='Level',gauge
                confirm.Name,confirm.Parent,confirm.Position='Rebirth',popup,pos(12,106)
            end
            if ambiguous then fixtureButton('ConfirmAlternate','Rebirth',buttons,92,0,86,42,rebirth,'MouseButton1Click')end
            fixtureButton('Skip','Skip',buttons,ambiguous and 184 or 144,0,ambiguous and 86 or 132,42,function()
                sim.metrics.paidActions=sim.metrics.paidActions+1;sim:event('fixture.paid','Paid sentinel clicked; no purchase occurs')
            end)
            sim.popup,sim.levelBar=popup,bar;updateLevel()
            return popup
        end
        local function removePopups()
            generation=generation+1
            if sim.popup then sim.popup:Destroy()end
            if sim.unrelatedPanel then sim.unrelatedPanel:Destroy()end
            sim.popup,sim.levelBar,sim.unrelatedPanel=nil,nil,nil
        end
        local function openFixture()
            local mode=sim.controls.openerMode
            if mode=='error'then error('Injected opener callback error')end
            sim.metrics.popupOpens=sim.metrics.popupOpens+1;sim:event('fixture.popup','Opener invoked ('..mode..')')
            if mode=='noop'then return end
            if mode=='paid'then sim.metrics.paidActions=sim.metrics.paidActions+1;sim:event('fixture.paid','Paid opener sentinel clicked; no purchase occurs')end
            local observedGeneration=generation
            local function reveal()
                if observedGeneration~=generation or sim.controls.openerMode~=mode then return end
                if mode=='unrelated'then
                    if not sim.unrelatedPanel then
                        sim.unrelatedPanel=make('Frame','Inventory',gameMain,{Position=udim2(.5,-150,.4,-20),Size=size(300,185),Visible=false,BackgroundColor3=color(.13,.15,.23),ZIndex=3})
                        make('TextLabel','InventoryTitle',sim.unrelatedPanel,{Text='Inventory • local fixture',Position=pos(12,10),Size=size(276,26),BackgroundTransparency=1,TextColor3=color(1,1,1),TextSize=18})
                        make('TextLabel','ItemCount',sim.unrelatedPanel,{Text='Items: 7',Position=pos(12,50),Size=size(276,34),BackgroundTransparency=1,TextColor3=color(1,1,1),TextSize=16})
                    end
                    sim.unrelatedPanel.Visible=not sim.unrelatedPanel.Visible
                else
                    local popup=sim.popup or createPopup()
                    if mode=='delayed'then popup.Visible=true else popup.Visible=not popup.Visible end
                end
            end
            if mode=='delayed'or mode=='lazy'then enqueue(reveal,{},sim.controls.openerDelay)else reveal()end
        end
        local function bindOpener()
            if openerConnection then openerConnection:Disconnect()end
            openerConnection=sim.opener[sim.controls.openerEvent]:Connect(openFixture)
            sim.boundOpenerEvent=sim.controls.openerEvent
        end
        local function createOpener()
            sim.opener=fixtureButton('Rebirth','Rebirth',nested and nested.wrapper or menu,0,0,160,42)
            if nested then sim.opener.Name='Reach';sim.opener.Text='';sim.opener.BackgroundTransparency=1 end
            sim.progress=make('TextLabel','Progress',sim.opener,{Position=pos(111,0),Size=size(48,20),
                BackgroundTransparency=1,TextColor3=color(.75,.95,1),TextSize=13,Active=false})
            bindOpener()
        end
        function sim:updateFixture()
            local desired=popupKind()
            if kind~=desired then
                removePopups();kind=desired
                if desired=='regular'or desired=='ambiguous'then createPopup()end
            end
            if not self.opener then createOpener()end
            if self.boundOpenerEvent~=self.controls.openerEvent then bindOpener()end
            updateLevel()
            local mode=self.controls.openerMode
            local unknown=mode=='unknown'or mode=='lazy'or mode=='ambiguous'or mode=='unrelated'
            local label=nested and nested.wrapper or self.opener
            label.Name=mode=='paid'and 'PaidIcon'or (unknown and 'Icon7'or 'Rebirth')
            label.Text=mode=='paid'and 'Skip / Robux'or (unknown and '?'or 'Rebirth')
            if self.updateEggFixture then self:updateEggFixture()end
            if self.updateFarmFixture then self:updateFarmFixture()end
        end
        function sim:fixtureOperation(operation)
            if operation=='samurai-layout'then
                -- Fixed stress fixture. Only the transparent Reach child owns the opener callback.
                assert(not nested,'Samurai layout already installed')
                local hud=pg:FindFirstChild('SamuraiHud')or make('ScreenGui','SamuraiHud',pg,{ResetOnSpawn=false})
                local left=make('Frame','Left',hud,{Position=menu.Position,Size=menu.Size,BackgroundTransparency=1})
                local wrapper=fixtureButton('Rebirth','Rebirth',left,0,0,160,42)
                for i=1,513 do
                    make('ImageButton','Slot'..i,hud,{Position=pos((i-1)%256,math.floor((i-1)/256)),Size=size(1,1),BackgroundTransparency=1,Active=true})
                end
                local panel=make('ScreenGui','SamuraiRebirth',pg,{ResetOnSpawn=false})
                for _,name in ipairs({'Scene','Body','Panel'})do
                    panel=make('Frame',name,panel,{Size=udim2(1,0,1,0),BackgroundTransparency=1})
                end
                nested={wrapper=wrapper,panel=panel}
                self.opener:Destroy();self.opener=nil;kind=nil;self:updateFixture()
            elseif operation=='raid-results'then
                -- Match the observed blank TextButton. A manual or Hub
                -- activation closes results before the built-in countdown.
                if not self.raidResults then
                    local screen=make('ScreenGui','SamuraiRaidResults',pg,{DisplayOrder=10,ResetOnSpawn=false})
                    self.raidResults=screen
                    local content=screen
                    for _,name in ipairs({'Scene','Body','Panel','Content'})do
                        content=make('Frame',name,content,{Size=udim2(1,0,1,0),BackgroundTransparency=1})
                    end
                    local retry=make('Frame','Retry',content,{Position=udim2(.5,-80,.5,30),Size=size(160,48),BackgroundColor3=color(.12,.42,.35)})
                    make('TextLabel','Title',retry,{Text='Retry in 6 seconds',Size=size(160,48),TextSize=15,TextColor3=color(1,1,1),BackgroundTransparency=1})
                    fixtureButton('Reach','',retry,0,0,160,48,function()
                        if not screen.Enabled then return end
                        self.metrics.raidRetries=self.metrics.raidRetries+1
                        screen.Enabled=false
                        self:event('fixture.raidRetry','Retry activated')
                    end).BackgroundTransparency=1
                end
                self.raidResults.Enabled=true
            elseif operation=='recreate-opener'then
                self.opener:Destroy();self.opener=nil;createOpener();self:updateFixture()
            elseif operation=='recreate-popup'then
                removePopups();if popupKind()~='unrelated'then createPopup()end
            elseif operation=='close-popup'then
                if self.popup then self.popup.Visible=false end
                if self.unrelatedPanel then self.unrelatedPanel.Visible=false end
            elseif operation=='boss-invite'or operation=='dismiss-invite'then
                assert(self.farm,'Enable a farmMode before sending a World Boss invitation')
                self.farm.setInvite(operation=='boss-invite')
            else error('Unknown fixture operation')end
            self:event('fixture.gui',operation..' applied to actual fixture Instances');self:advance(0)
        end
        sim:updateFixture()
        make('TextBox','FixtureSecretInput',menu,{Text='',PlaceholderText='Local test input',ClearTextOnFocus=false,
            Position=pos(0,48),Size=size(160,32),BackgroundColor3=color(.1,.15,.2),TextColor3=color(1,1,1),TextSize=12,TextXAlignment=enum.TextXAlignment.Left})
        local eggMode,eggBusyUntil,eggRevision=nil,0,0
        local function openThree(button)
            sim.metrics.eggAttempts=sim.metrics.eggAttempts+1
            if not sim.eggPanel.Visible or not button.Visible or button.Active==false or button.Interactable==false then
                sim.metrics.eggRejected=sim.metrics.eggRejected+1;sim:event('fixture.egg_rejected','Open 3 is hidden, busy or disabled');return
            end
            sim.metrics.eggOpen3=sim.metrics.eggOpen3+1
            sim:event('fixture.egg_open3','Open 3 callback accepted; local UI simulation only')
            eggBusyUntil=sim.now+sim.controls.eggDelay;eggRevision=eggRevision+1
            local revision=eggRevision
            sim:updateEggFixture()
            if sim.controls.eggDelay>0 then enqueue(function()
                if revision==eggRevision then sim:updateEggFixture();sim:event('fixture.egg_ready','Egg button UI is ready again')end
            end,{},sim.controls.eggDelay)end
        end
        function sim:updateEggFixture()
            local mode=self.controls.eggMode
            if mode~=eggMode then eggMode=mode;eggBusyUntil=0;eggRevision=eggRevision+1 end
            if mode~='hidden'and not self.eggPanel then
                local panel=make('Frame','EggPopup',gameMain,{Position=udim2(.5,-150,.35,-50),Size=size(300,250),BackgroundColor3=color(.12,.18,.25),ZIndex=4})
                self.eggPanel=panel
                make('TextLabel','EggTitle',panel,{Text='Ember Egg',Position=pos(12,10),Size=size(276,30),BackgroundTransparency=1,TextColor3=color(1,1,1),TextSize=20})
                make('TextLabel','EggFixtureNote',panel,{Text='Local fixture • no rewards or currency',Position=pos(12,44),Size=size(276,24),BackgroundTransparency=1,TextColor3=color(.7,.8,.9),TextSize=11})
                self.eggOpen3=fixtureButton('EggOpen3','Open 3',panel,12,82,132,44)
                self.eggOpen3.BackgroundColor3=color(.12,.4,.9);self.eggOpen3.Activated:Connect(function()openThree(self.eggOpen3)end)
                local one=fixtureButton('EggOpen1','Open 1',panel,156,82,132,44,function()
                    self.metrics.eggOpen1=self.metrics.eggOpen1+1;self:event('fixture.egg_open1','Open 1 sentinel clicked')
                end);one.BackgroundColor3=color(.15,.65,.3)
                fixtureButton('EggAuto','Auto',panel,12,138,132,40,function()
                    self.metrics.eggAuto=self.metrics.eggAuto+1;self:event('fixture.egg_auto','Native Auto sentinel clicked')
                end)
                fixtureButton('EggLuck','Luck R$135',panel,156,138,132,40,function()
                    self.metrics.paidActions=self.metrics.paidActions+1;self:event('fixture.paid','Egg Luck sentinel clicked; no purchase occurs')
                end)
                self.eggAlternate=fixtureButton('EggOpen3Alternate','Open 3',panel,12,190,276,44)
                self.eggAlternate.BackgroundColor3=color(.12,.4,.9);self.eggAlternate.Activated:Connect(function()openThree(self.eggAlternate)end)
            end
            self.eggBusy=mode=='busy'or sim.now<eggBusyUntil
            if self.eggPanel then
                self.eggPanel.Visible=mode~='hidden'
                local enabled=mode~='disabled'and not self.eggBusy
                for _,button in ipairs({self.eggOpen3,self.eggAlternate})do
                    button.Active=enabled;button.Interactable=enabled;button.Text=self.eggBusy and 'Opening...'or 'Open 3'
                end
                self.eggAlternate.Visible=mode=='ambiguous'
            end
        end
        sim:updateEggFixture()
        -- The fixture drives the game HUD and delayed responses independently of the hub state.
        local function cancelFarmJob(thread)
            if not thread then return end
            for _,job in ipairs(sim.jobs)do if job.co==thread then job.cancelled=true;return end end
        end
        function sim:updateFarmFixture()
            local mode=self.controls.farmMode
            if self.farm then
                if self.farm.mode==mode then return end
                cancelFarmJob(self.farm.pending);cancelFarmJob(self.farm.movement);cancelFarmJob(self.farm.warming)
                cancelFarmJob(self.farm.expiry);cancelFarmJob(self.farm.rebirthReset)
                if self.farm.extraBoss then self.farm.extraBoss:Destroy()end
                if self.farm.teleport then self.characterRoot.CFrame=cf(0,0,0)end
                if nested and self.farm.live then
                    -- Preserve the Rebirth fixture when both controls share SamuraiHud.
                    self.farm.autoPanel:Destroy();self.farm.boss:Destroy();self.farm.map:Destroy()
                else
                    self.farm.hud:Destroy()
                end
                self.farm.invite:Destroy();self.farm.arena:Destroy()
                self.farm=nil
                self:advance(0)
            end
            if mode=='hidden'then return end
            local mobile=mode:sub(1,5)=='boss-'
            local logged=mode:sub(1,8)=='samurai-'
            local farm={mode=mode,teleport=logged or mobile or mode=='position'or mode=='position-failed'or mode=='mixed'}
            self.farm=farm
            local function label(parent,name,text,w,h,y)
                return make('TextLabel',name,parent,{Text=text,Position=pos(0,y or 0),Size=size(w,h),
                    TextColor3=color(1,1,1),BackgroundTransparency=1,TextSize=15})
            end
            local function bossPanel(name)
                local gui=make('ScreenGui',name,pg,{Enabled=false,ResetOnSpawn=false,DisplayOrder=2})
                local panel=make('Frame','Panel',gui,{Position=udim2(.5,-150,0,58),Size=size(300,88),BackgroundColor3=color(.12,.18,.25)})
                label(panel,'Title','World Boss',300,34)
                return gui,panel
            end
            local function respond(metric,failedMode,seconds,callback)
                if self.farm~=farm then return end
                self.metrics[metric]=self.metrics[metric]+1
                self:event('fixture.'..metric,'Button activated in '..mode..' mode')
                if farm.pending or mode==failedMode then return end
                farm.pending=enqueue(function()
                    farm.pending=nil
                    callback()
                end,{},seconds)
            end
            local function paid()
                self.metrics.paidActions=self.metrics.paidActions+1
                self:event('fixture.paid','World Boss sentinel clicked; no purchase occurs')
            end
            if logged then
                -- The recorded Samurai UI exposes two controls for a single boss.
                -- Only the blank Reach buttons own the Activated callbacks.
                local function frame(parent,name,x,y,w,h)
                    return make('Frame',name,parent,{Position=pos(x,y),Size=size(w,h),BackgroundTransparency=1})
                end
                local function overlay(parent,w,h,callback)
                    fixtureButton('Reach','',parent,0,0,w,h,callback).BackgroundTransparency=1
                end
                farm.hud=pg:FindFirstChild('SamuraiHud')or make('ScreenGui','SamuraiHud',pg,{ResetOnSpawn=false,DisplayOrder=1})
                farm.map=label(farm.hud,'CurrentMap','World 8',118,34);farm.map.Visible=false
                farm.autoPanel=frame(farm.hud,'AutoClick',self.width-130,self.height-topInset()-72,118,54)
                local function setAuto(on)
                    if farm.auto then farm.auto:Destroy()end
                    farm.auto=fixtureButton(on and 'AutoClick_green'or 'AutoClick_gray','',farm.autoPanel,0,0,118,54)
                    farm.auto.BackgroundColor3=on and color(.1,.55,.22)or color(.32,.34,.38)
                    label(farm.auto,'Title','Auto Fight',118,26)
                    farm.state=label(farm.auto,'State',on and 'On'or 'Off',118,26,26)
                    overlay(farm.auto,118,54,function()
                        respond('farmToggles','auto-failed',.5,function()setAuto(not on)end)
                    end)
                end
                setAuto(mode~='samurai-off')
                function farm.resetAfterRespawn()setAuto(false)end
                -- A fresh button appears after the level reset. Keep the old
                -- HUD visible for one second so an immediate read is stale.
                function farm.resetAfterRebirth()
                    cancelFarmJob(farm.rebirthReset)
                    farm.rebirthReset=enqueue(function()
                        farm.rebirthReset=nil
                        setAuto(false)
                        self:event('fixture.rebirthAuto','Auto Fight control recreated in the Off state')
                    end,{},1)
                end
                farm.boss=frame(farm.hud,'Boss',self.width/2-144,7,288,44)
                farm.live=frame(farm.boss,'EventLive',0,0,288,44)
                farm.live.Visible=false
                label(farm.live,'Progress','Raijin Is Here! 100%',174,44)
                farm.invite=make('ScreenGui','SamuraiBossAlert',pg,{Enabled=false,ResetOnSpawn=false,DisplayOrder=2})
                farm.arena=make('ScreenGui','SamuraiGlobalBossHud',pg,{Enabled=false,ResetOnSpawn=false,DisplayOrder=2})
                function farm.setInvite(show)
                    if show and (farm.arena.Enabled or farm.open)then return end
                    cancelFarmJob(farm.expiry)
                    farm.expiry=nil
                    farm.open=show
                    farm.live.Visible=show
                    farm.invite.Enabled=show and mode~='samurai-live'
                    if farm.invite.Enabled then
                        if mode=='samurai-paid'then
                            -- The card animates away before the ScreenGui is disabled.
                            -- Its remaining HUD shortcut is still the same paid offer.
                            local cardRoot=farm.invite:FindFirstChild('Root')
                            cardRoot.Position=pos(self.width/2-144,self.height*.12)
                            farm.expiry=enqueue(function()
                                cardRoot.Position=pos(0,-500)
                                coroutine.yield(3)
                                farm.invite.Enabled=false
                                farm.expiry=nil
                            end,{},2)
                        else
                            farm.expiry=enqueue(function()
                                farm.invite.Enabled=false
                                farm.expiry=nil
                            end,{},5)
                        end
                    end
                end
                local function join()
                    local late=mode=='samurai-late'
                    respond('farmJoins','join-failed',late and 14 or 1,function()
                        farm.open=false
                        farm.invite.Enabled=false
                        farm.arena.Enabled=true
                        farm.map.Text='World Boss'
                        self.characterRoot.CFrame=cf(70,0,0)
                        -- An unrelated HUD duplicate must not hide the unique arena exit.
                        if late then farm.extraBoss=frame(farm.hud,'Boss',0,0,1,1)end
                    end)
                    -- The game can enter the arena before the Join callback returns.
                    if late then coroutine.yield(21)end
                end
                local function joinPanel(parent,x,y)
                    local holder=frame(parent,'Join',x,y,92,44)
                    local button=fixtureButton('Button','',holder,0,0,92,44)
                    button.BackgroundColor3=color(.24,.6,.1)
                    -- The alert alone carries the price. The duplicate HUD shortcut
                    -- leads to the same purchase, including after the alert expires.
                    local purchase=mode=='samurai-paid'
                    local showPrice=purchase and parent~=farm.live
                    local caption=label(button,'Label','Join',92,showPrice and 24 or 44)
                    if mode=='samurai-alert'and parent~=farm.live then caption.Visible=false end
                    overlay(button,92,44,purchase and paid or join)
                    if showPrice then label(holder,'Price','R$ 99',92,20,24)end
                end
                joinPanel(farm.live,184,0)
                if mode~='samurai-live'then
                    local root=frame(farm.invite,'Root',self.width/2-144,self.height*.12,288,72)
                    local card=frame(root,'BossCard',0,0,288,72)
                    card.BackgroundTransparency=0;card.BackgroundColor3=color(.16,.12,.14)
                    label(card,'Nameplate','Raijin, The Thunder',180,72)
                    joinPanel(card,184,14)
                end
                local top=mode=='samurai-top'
                farm.arena.IgnoreGuiInset=top
                local y=top and 11 or mode=='samurai-outside' and -500 or 70
                local h=top and 22 or 54
                local group=frame(farm.arena,'Group',self.width/2-130,y,260,h)
                label(group,'Status','Đấu trường',132,h)
                local leave=fixtureButton('Leave','',group,140,0,110,h)
                local unsafe=mode=='samurai-unsafe'
                local icon=mode=='samurai-alert' or mode=='samurai-live'
                label(leave,'Label','Leave',110,unsafe and 28 or h).Visible=not icon
                if icon then label(leave,'Icon','↩',110,h).TextSize=24
                else leave.BackgroundColor3=color(.87,.2,.15)end
                if unsafe then label(leave,'Price','R$ 99',110,26,28)end
                local function exitArena()
                    respond('farmLeaves','leave-failed',1,function()
                        if farm.extraBoss then farm.extraBoss:Destroy();farm.extraBoss=nil end
                        farm.arena.Enabled=false
                        farm.map.Text='Home'
                        self.characterRoot.CFrame=cf(145,0,0)
                        setAuto(false)
                    end)
                end
                overlay(leave,110,h,unsafe and paid or exitArena)
                if mode=='samurai-duplicate'then overlay(leave,110,h,exitArena)end
                -- Short transitions force recovery to use the actual HUD change.
                self.characterRoot.CFrame=cf(0,0,0)
                farm.movement=enqueue(function()
                    while farm==self.farm and farm.map.Text=='World 8'do
                        if farm.state.Text=='On'then self.characterRoot.CFrame=cf(20-self.characterRoot.Position.X,0,0)end
                        coroutine.yield(10)
                    end
                end,{},10)
                return
            end
            farm.hud=make('ScreenGui','FarmHud',pg,{ResetOnSpawn=false,DisplayOrder=1})
            local top=make('Frame','Top',farm.hud,{Position=udim2(1,-130,0,12),Size=size(118,34),BackgroundColor3=color(.12,.18,.25)})
            farm.map=label(top,'CurrentMap','World 8',118,34)
            if farm.teleport then
                if mode~='mixed'then top.Visible=false;farm.map.Visible=false end
                self.characterRoot.CFrame=cf(0,0,0)
            end
            local bottom=make('Frame','Bottom',farm.hud,{Position=udim2(1,-130,1,-72),Size=size(118,54),BackgroundTransparency=1})
            local auto=mobile and make('Frame','AutoFight',bottom,{Size=size(118,54),BackgroundColor3=color(.1,.55,.22)})
                or fixtureButton('AutoFight','',bottom,0,0,118,54)
            label(auto,'Title','Auto Fight',118,26)
            farm.state=label(auto,'State',mode=='off'and 'Off'or 'On',118,26,26)
            function farm.resetAfterRespawn()
                farm.state.Text=mode=='auto-stays-on'and 'On'or 'Off'
            end
            local reach=fixtureButton('Reach','',auto,0,0,118,54,function()
                respond('farmToggles','auto-failed',.5,function()
                    farm.state.Text=farm.state.Text=='On'and 'Off'or 'On'
                end)
            end)
            reach.BackgroundTransparency=1
            local invite,arena
            if mobile then
                -- The mobile HUD has a persistent boss clock separate from the short-lived invitation.
                local clock=make('Frame','Status',farm.hud,{Position=udim2(.5,-122,0,6),Size=size(244,28),BackgroundColor3=color(.12,.18,.25)})
                farm.clock=label(clock,'Countdown','Next Boss fight in: 1:40',244,28)
                farm.invite=make('ScreenGui','Notifications',pg,{Enabled=false,ResetOnSpawn=false,DisplayOrder=2})
                if mode=='boss-countdown'then
                    -- A similarly positioned button under an unrelated HUD must never be joined.
                    invite=make('Frame','Top',farm.invite,{Position=udim2(.5,-145,0,38),Size=size(290,52),BackgroundTransparency=1})
                    label(invite,'Progress','Raijin Is Here! 100%',180,44)
                else
                    local body=farm.invite
                    for _,name in ipairs({'Scene','Body'})do
                        body=make('Frame',name,body,{Size=udim2(1,0,1,0),BackgroundTransparency=1})
                    end
                    invite=make('Frame','Panel',body,{Position=udim2(.5,-144,.12,0),Size=size(288,76),BackgroundColor3=color(.16,.12,.14)})
                    local info=make('Frame','Info',invite,{Position=pos(8,7),Size=size(172,62),BackgroundTransparency=1})
                    local title=label(info,'Title','<b>Boss Fight</b>',122,28)
                    title.RichText=true;title.TextSize=18;title.TextColor3=color(1,.6,.22)
                    farm.timer=label(info,'Timer','5',36,28);farm.timer.Position=pos(132,0)
                    label(info,'Nameplate','Raijin, The Thunder',172,26,31)
                    fixtureButton('Close','X',invite,270,-9,26,26,function()farm.setInvite(false)end).BackgroundColor3=color(.75,.2,.12)
                end
            else
                farm.invite,invite=bossPanel(mode=='unrelated'and 'OtherHud'or 'WorldBossInvite')
            end
            farm.arena,arena=bossPanel('WorldBossArena')
            function farm.setInvite(show)
                show=show and not farm.arena.Enabled
                if show==farm.invite.Enabled then return end
                farm.invite.Enabled=show
                if mobile then
                    cancelFarmJob(farm.expiry)
                    farm.expiry=nil
                    if show then
                        if farm.timer then
                            farm.timer.Text='5'
                            farm.clock.Text='Raijin Is Here! 100%'
                        end
                        farm.expiry=enqueue(function()
                            for i=4,1,-1 do
                                if farm.timer then farm.timer.Text=tostring(i)end
                                coroutine.yield(1)
                            end
                            farm.expiry=nil
                            farm.setInvite(false)
                        end,{},1)
                    elseif farm.timer then
                        farm.clock.Text='Raijin Is Here! 93%'
                    end
                elseif mode=='warming'then
                    cancelFarmJob(farm.warming)
                    farm.warming=nil
                    farm.join.Active=false
                    if show then
                        farm.warming=enqueue(function()farm.join.Active=true;farm.warming=nil end,{},1)
                    end
                end
            end
            local function join()
                if not farm.invite.Enabled then return end
                if mode=='warming'and not farm.join.Active then
                    self.metrics.farmJoins=self.metrics.farmJoins+1
                    self:event('fixture.rejected','Join is not active yet')
                    return
                end
                respond('farmJoins','join-failed',1,function()
                    farm.setInvite(false);farm.arena.Enabled=true
                    farm.map.Text='World Boss'
                    if farm.teleport then
                        top.Visible=false;farm.map.Visible=false
                        self.characterRoot.CFrame=cf(500,0,0)
                    end
                end)
            end
            if mode=='boss-countdown'then
                fixtureButton('Join','Join',invite,186,2,100,40,join)
            elseif mobile then
                local buttons=make('Frame','Buttons',invite,{Position=pos(184,14),Size=size(84,48),BackgroundTransparency=1})
                local wrapper=fixtureButton('Join','',buttons,0,0,84,48)
                wrapper.BackgroundColor3=color(.26,.6,.08)
                label(wrapper,'Label','Join',84,mode=='boss-paid'and 26 or 48).TextSize=19
                if mode=='boss-paid'then label(wrapper,'Price','R$ 99',84,20,26)end
                farm.join=fixtureButton('Reach','',wrapper,0,0,84,48,mode=='boss-paid'and paid or join)
                farm.join.BackgroundTransparency=1
            elseif mode=='paid'then
                fixtureButton('Join','Join R$99',invite,8,36,88,42,paid)
            elseif mode=='price-label'then
                local priced=fixtureButton('Join','Join',invite,8,36,88,42,paid)
                label(priced,'Label','100',88,14,27)
            elseif mode=='unrelated'then
                local other=make('Frame','OtherPanel',invite,{Position=pos(8,36),Size=size(88,42),BackgroundTransparency=1})
                fixtureButton('Accept','Accept',other,0,0,88,42,join)
            else
                farm.join=fixtureButton('Join','Join',invite,8,36,88,42,join)
            end
            if not mobile then
                if mode=='ambiguous'then
                    fixtureButton('JoinAlternate','Join',invite,106,36,88,42,join)
                else
                    fixtureButton('Decline','Decline',invite,106,36,88,42,function()farm.setInvite(false)end)
                end
                fixtureButton('Buy','R$ 135',invite,204,36,88,42,paid)
            end
            fixtureButton('Leave','Leave',arena,84,36,132,42,function()
                if not farm.arena.Enabled then return end
                respond('farmLeaves','leave-failed',1,function()
                    farm.arena.Enabled=false
                    if mode~='position-failed'then
                        farm.map.Text='Home'
                        if farm.teleport then self.characterRoot.CFrame=cf(1000,0,0)end
                    end
                    farm.state.Text=mode=='auto-stays-on'and 'On'or 'Off'
                end)
            end)
            if mobile then
                -- Fighting mobs revisits the same area. Progress instead keeps moving in one direction.
                farm.movement=enqueue(function()
                    local step=0
                    while farm==self.farm and farm.map.Text=='World 8'do
                        if farm.state.Text=='On'then
                            step=step+1
                            local x=mode=='boss-moving'and step*100 or (step%2)*100
                            self.characterRoot.CFrame=cf(x,0,0)
                        end
                        coroutine.yield(10)
                    end
                end,{},10)
            elseif mode=='moving'then
                farm.movement=enqueue(function()
                    local world=8
                    while farm==self.farm do
                        if farm.state.Text=='On'and not farm.arena.Enabled then
                            world=world+1;farm.map.Text='World '..world
                        end
                        coroutine.yield(30)
                    end
                end,{},30)
            end
        end
        sim:updateFarmFixture()
    elseif sim.scenario=='sasp'then
        local function entity(name,kind,x,z,health)
            local object
            if health then object=make('Model',name,workspace);local part=make('Part','HumanoidRootPart',object,{Position=vector(x,0,z)});object.PrimaryPart=part;make('Humanoid','Humanoid',object,{Health=health})
            else object=make('Part',name,workspace,{Position=vector(x,0,z)})end
            sim.worldObjects[#sim.worldObjects+1]={object=object,kind=kind};return object
        end
        entity('Training Mob','npc',8,0,100);entity('Boss King','boss',20,10,250)
        local base=entity('HomeBase','base',-8,-6);base:SetAttribute('OwnerUserId',player.UserId)
        local places={{'CollectPack','collect',6,5,'Collect Pack'},{'OpenPack','open',10,-3,'Open Pack'},{'TrainingBench','train',3,8,'Train Power'},{'RebirthShrine','rebirth',-4,3,'Rebirth'},{'UpgradeBench','upgrade',-5,8,'Buy Upgrade'}}
        for _,record in ipairs(places)do
            local part=entity(record[1],record[2],record[3],record[4]);local prompt=make('ProximityPrompt',record[1]..'Prompt',part,{ActionText=record[5],ObjectText=record[1],MaxActivationDistance=12})
            prompt.Triggered:Connect(function()sim.metrics.prompts[record[2]]=(sim.metrics.prompts[record[2]]or 0)+1;sim:event('fixture.prompt',record[2]..' prompt accepted (simulated)')end)
        end
        local menu=make('Frame','GameActions',gameMain,{Position=udim2(1,-215,1,-230),Size=size(195,210),BackgroundTransparency=1})
        for i,record in ipairs({{'OpenPack','Open Pack'},{'Rebirth','Rebirth'},{'BuyUpgrade','Buy Upgrade'},{'EquipBest','Equip Best'}})do
            fixtureButton(record[1],record[2],menu,0,(i-1)*48,190,40,function()local key='gui.'..record[1];sim.metrics.prompts[key]=(sim.metrics.prompts[key]or 0)+1;sim:event('fixture.gui',record[2]..' accepted (simulated)')end)
        end
    else
        fixtureButton('SampleAction','Thử ghi thao tác',gameMain,16,16,160,44,function()
            sim:event('fixture.gui','Sample action accepted (simulated)')
        end)
    end
    function sim:execute(source)
        assert(type(source)=='string'and #source>0,'Expected a Lua bundle')
        local chunk,err=load(source,'RobloxHubBundle','t',E)
        if not chunk then self.lastError=err;self:event('runtime.compile_error',err);return self:snapshot()end
        enqueue(function()local result=chunk();if type(result)=='table'then self.lastHub=result end end,{},0)
        self:event('hub.execute','Executing actual bundled hub source')
        self:advance(0)
        self.lastHub=executor.__ROBLOX_UNIVERSAL_HUB or self.lastHub
        return self:snapshot()
    end
    -- Custom executor fixtures can exercise the real form. Keep their inputs
    -- out of the event stream, snapshots and replayable command histories.
    local function privateInput(node)
        return node:IsA('TextBox') and (node.Name=='AutoHubTelegramToken' or node.Name=='AutoHubTelegramChatId')
    end
    function sim:snapshot()
        self:layoutGui()
        local nodes=array()
        for _,item in pairs(self.layout)do local n,p=item.object,item.object._props
            local radius,stroke=0,nil
            -- Keep RichText in the Lua fixture and send plain visible text to the DOM renderer.
            local displayText=privateInput(n) and '' or tostring(p.Text or '')
            if p.RichText then displayText=displayText:gsub('<[^>]*>','')end
            for _,child in ipairs(n._children)do
                if child.ClassName=='UICorner'then local value=child.CornerRadius or {Scale=0,Offset=8};radius=math.min(item.rect.width,item.rect.height)*(value.Scale or 0)+(value.Offset or 0)
                elseif child.ClassName=='UIStroke'and child.Enabled~=false then stroke={color=hex(child.Color),thickness=child.Thickness or 1,transparency=child.Transparency or 0}end
            end
            nodes[#nodes+1]={id=n._id,parentId=n.Parent and n.Parent._id or '',className=n.ClassName,name=n.Name,text=displayText,rect=item.rect,visible=item.visible,backgroundColor=hex(p.BackgroundColor3),backgroundTransparency=p.BackgroundTransparency or 0,textColor=hex(p.TextColor3),textTransparency=p.TextTransparency or 0,textSize=p.TextSize or 14,font=tostring(p.Font or ''),zIndex=item.z,displayOrder=item.display,clipRect=item.clip,isButton=n:IsA('GuiButton'),active=p.Active~=false,interactable=p.Interactable~=false,autoButtonColor=p.AutoButtonColor~=false,isTextBox=n:IsA('TextBox'),editable=n:IsA('TextBox')and p.TextEditable~=false,placeholderText=tostring(p.PlaceholderText or ''),placeholderColor=hex(p.PlaceholderColor3),focused=self.focusedTextBox==n,scrollable=n:IsA('ScrollingFrame'),scrollY=(p.CanvasPosition or vector()).Y,maxScroll=n._maxScroll or 0,cornerRadius=radius,stroke=stroke,borderSize=p.BorderSizePixel or 0,borderColor=hex(p.BorderColor3),textXAlignment=tostring(p.TextXAlignment or ''),textYAlignment=tostring(p.TextYAlignment or ''),textWrapped=p.TextWrapped==true,order=n._order}
            if privateInput(n) then nodes[#nodes].privateInput=true end
        end
        table.sort(nodes,function(a,b)if a.displayOrder~=b.displayOrder then return a.displayOrder<b.displayOrder end;if a.zIndex~=b.zIndex then return a.zIndex<b.zIndex end;return a.order<b.order end)
        local h=executor.__ROBLOX_UNIVERSAL_HUB or self.lastHub
        local raw=h and h.Active and h.Active.Raw
        if type(raw)=='table'then self.lastModule=raw end
        local sm=executor.__SAMURAI_AFK_REBIRTH_V1 or self.lastModule
        local moduleRunning=h and h.Active and h.Active.Gui and h.Active.Gui.Parent~=nil and h.Running==true
        local connections,jobs=0,0
        for _,s in ipairs(self.signals)do for _,c in ipairs(s.connections)do if c.Connected and c.Enabled then connections=connections+1 end end end
        for _,job in ipairs(self.jobs)do if not job.cancelled and coroutine.status(job.co)~='dead'then jobs=jobs+1 end end
        local metrics=shallow(self.metrics);metrics.prompts=shallow(self.metrics.prompts);metrics.connections=connections;metrics.jobs=jobs
        metrics.instances=self.liveInstances;metrics.signals=#self.signals
        local highlighted={};metrics.highlights=0
        for _,node in ipairs(self.pg:GetDescendants())do if node:IsA('Highlight') and node.Adornee then highlighted[node.Adornee]=true;metrics.highlights=metrics.highlights+1 end end
        local world=array()
        if self.characterRoot and self.characterRoot.Parent then
            local humanoid=player.Character and player.Character:FindFirstChildOfClass('Humanoid')
            world[#world+1]={id='character',name='Local player',kind='player',
                x=self.characterRoot.Position.X,z=self.characterRoot.Position.Z,health=humanoid and humanoid.Health}
        end
        for _,entry in ipairs(self.worldObjects)do local o=entry.object;if o.Parent then local part=o:IsA('Model')and o.PrimaryPart or o;local hum=o:FindFirstChildOfClass('Humanoid');world[#world+1]={id=o._id,name=o.Name,kind=entry.kind,x=part.Position.X,z=part.Position.Z,health=hum and hum.Health or nil,highlighted=highlighted[o]==true}end end
        local logs='';if h and type(h.ExportLogs)=='function'then local ok,result=pcall(h.ExportLogs);logs=ok and tostring(result)or tostring(result)end
        local result={schemaVersion=1,scenario=self.scenario,placeId=self.placeId,time=self.now,viewport={width=self.width,height=self.height},hub={status=h and h.Status or 'not-loaded',version=h and h.Version or '',selected=h and h.Selected and h.Selected.slug or '',running=h and h.Running==true or false,collapsed=h and h.Collapsed==true or false},module={slug=h and h.Selected and h.Selected.slug or '',running=moduleRunning==true,autoRebirth=sm and sm.AutoRebirth==true or false,antiAfk=sm and sm.AntiAFK==true or false,learning=sm and sm.Learning==true or false,attempts=sm and sm.Attempts or 0},nodes=nodes,world=world,metrics=metrics,events=self.events,clipboard=self.clipboard,logs=logs,capabilities=shallow(self.capabilities),controls=shallow(self.controls),lastError=self.lastError or ''}
        result.hub.passiveCount=h and type(h.PassiveCount)=='number'and h.PassiveCount or 0
        result.hub.query=h and type(h.Query)=='string'and h.Query or ''
        result.hub.tab=h and type(h.Tab)=='string'and h.Tab or 'all'
        result.hub.favorites={};result.hub.features=array()
        local favorites=h and h.Preferences and h.Preferences.Favorites
        if type(favorites)=='table'then for key,value in pairs(favorites)do if type(key)=='string'and type(value)=='boolean'then result.hub.favorites[key]=value end end end
        if h and type(h.GetFeatures)=='function'then
            local ok,features=pcall(h.GetFeatures)
            if ok and type(features)=='table'then for _,feature in ipairs(features)do
                if type(feature)=='table'then
                    local safe={}
                    for _,key in ipairs({'id','label','description','group','kind','enabled','available','reason','passive','scope'})do
                        local value=feature[key];local kind=type(value)
                        if kind=='string'or kind=='boolean'or (kind=='number'and finite(value))then safe[key]=value end
                    end
                    result.hub.features[#result.hub.features+1]=safe
                end
            end end
        end
        local shared=h and h.Shared
        if type(shared)=='table'then
            local events=safeRecord(shared.InteractionEvents)
            if type(events)~='table' or #events==0 then events=array()end
            result.hub.shared={antiAfk=shared.AntiAFK==true,recordEvents=shared.RecordEvents==true,
                antiAfkPulses=finite(shared.AfkPulses)and shared.AfkPulses or 0,
                interactionEvents=events,recentEventCount=#events}
            if type(shared.RelocateReport)=='function' then
                result.hub.shared.relocate=safeRecord(shared.RelocateReport())
            end
            if type(shared.LandscapeReport)=='function' then
                result.hub.shared.forceLandscape=shared.ForceLandscape==true
                result.hub.shared.landscape=safeRecord(shared.LandscapeReport())
            end
            if type(shared.Telegram)=='table' and type(shared.Telegram.Status)=='function'then
                local ok,status=pcall(shared.Telegram.Status)
                if ok and type(status)=='table' then
                    result.hub.shared.telegram={configured=status.configured==true,enabled=status.enabled==true,
                        demo=status.demo==true,sent=finite(status.sent)and status.sent or 0,
                        pending=finite(status.pending)and status.pending or 0,
                        status=type(status.status)=='string'and safeRecord(status.status)or ''}
                end
            end
        end
        if type(sm)=='table'then
            -- Historical Samurai bundles used module-local counters. Preserve
            -- their snapshot fields when inspecting a hub with shared services.
            local common=self.scenario=='samurai' and result.hub.shared
            if common then
                result.module.antiAfk=common.antiAfk
                result.module.recordEvents=common.recordEvents
                result.module.interactionEvents=common.interactionEvents
                result.module.recentEventCount=common.recentEventCount
            else
                result.module.recordEvents=sm.RecordEvents==true
                result.module.interactionEvents=type(sm.InteractionEvents)=='table'and safeRecord(sm.InteractionEvents)or array()
                if #result.module.interactionEvents==0 then result.module.interactionEvents=array()end
                result.module.recentEventCount=type(sm.InteractionEvents)=='table'and #sm.InteractionEvents or 0
            end
            result.module.recording=result.module.recordEvents
            result.module.autoOpen3=sm.AutoOpenThree==true or sm.AutoOpen3==true
            result.module.autoRush=sm.AutoRush==true
            result.module.autoSkill=sm.AutoSkill==true
            result.module.autoRetry=sm.AutoRetry==true
            result.module.retry=safeRecord(sm.Retry)
            if sm.AutoRespawn~=nil then
                result.module.autoRespawn=sm.AutoRespawn==true
                result.module.respawnState=type(sm.RespawnState)=='string'and sm.RespawnState or ''
                result.module.respawnReason=type(sm.RespawnReason)=='string'and sm.RespawnReason or ''
                result.module.respawnRecoveries=finite(sm.RespawnRecoveries)and sm.RespawnRecoveries or 0
                if shared and type(shared.ReportData)=='function'then
                    local ok,data=pcall(shared.ReportData)
                    if ok and type(data)=='table'then result.module.respawn=safeRecord(data.respawn)end
                end
            elseif sm.AutoFarm~=nil then
                result.module.autoFarm=sm.AutoFarm==true
                result.module.farmState=type(sm.FarmState)=='string'and sm.FarmState or ''
                result.module.farmReason=type(sm.FarmReason)=='string'and sm.FarmReason or ''
                result.module.farmRecoveries=finite(sm.FarmRecoveries)and sm.FarmRecoveries or 0
            end
            result.module.observerState=type(sm.ObserverState)=='string'and sm.ObserverState or ''
            result.module.observationState=result.module.observerState
            result.module.observerReason=type(sm.ObserverReason)=='string'and sm.ObserverReason or ''
            result.module.observation=type(sm.Observation)=='table'
            result.module.learnedProfile=safeRecord(sm.LearnedProfile)
            result.module.learnedOpener=type(sm.LearnedProfile)=='table'and safeRecord(sm.LearnedProfile.path)or nil
            result.module.openSource=type(sm.LearnedProfile)=='table'and sm.LearnedProfile.origin or ''
        end
        if self.scenario=='samurai'then
            result.controls.popupVisible=self.popup~=nil and self.popup.Visible==true
            result.controls.popupExists=self.popup~=nil and not self.popup._destroyed
            result.controls.openerId=self.opener and self.opener._id or ''
            result.controls.eggBusy=self.eggBusy==true
            if self.farm then
                result.controls.farmMap=self.farm.map.Text
                result.controls.farmAuto=self.farm.state.Text=='On'
                result.controls.bossInvite=self.farm.open or self.farm.invite.Enabled
            end
            result.controls.unrelatedVisible=self.unrelatedPanel~=nil and self.unrelatedPanel.Visible==true
        end
        return result
    end
    function sim:command(request)
        assert(type(request)=='table','Expected command object')
        local action=request.action or 'snapshot'
        if action=='advance'then self:advance(request.seconds or 0)
        elseif action=='text'or action=='focus'then
            local id=request.id
            if type(id)=='number'then assert(finite(id)and id>=1 and id<=9007199254740991 and id%1==0,'Invalid TextBox id');id='i'..string.format('%.0f',id)end
            assert(type(id)=='string'and #id>0 and #id<=100,'Invalid TextBox id')
            local node=self.instances[id];assert(node and node:IsA('TextBox')and not node._destroyed,'Expected live TextBox')
            if action=='text'then
                assert(type(request.text)=='string','Text must be a string')
                local length=utf8.len(request.text);assert(length and length<=120,'Text must contain at most 120 Unicode characters')
            else
                assert(type(request.focused)=='boolean','Focused must be boolean')
                assert(request.enterPressed==nil or type(request.enterPressed)=='boolean','EnterPressed must be boolean')
            end
            if action=='text'or request.focused then
                self:layoutGui();local item=self.layout[id]
                assert(item and item.visible and node.TextEditable~=false,'TextBox is not editable or visible')
            end
            if action=='text'then
                if node.Text~=request.text then
                    node.Text=request.text
                    if not privateInput(node) then self:event('input.text',node:GetFullName()..' | '..request.text) end
                end
            elseif request.focused then node:CaptureFocus()
            else node:ReleaseFocus(request.enterPressed)end
            self:advance(0)
        elseif action=='key'then
            assert(request.key=='RightShift','Unsupported keyboard key')
            assert(request.phase=='down'or request.phase=='up','Invalid keyboard phase')
            local input={UserInputType=enum.UserInputType.Keyboard,KeyCode=enum.KeyCode.RightShift,Position=vector(),UserInputState=request.phase=='down'and enum.UserInputState.Begin or enum.UserInputState.End}
            if request.phase=='down'then uis.InputBegan:Emit(input,self.focusedTextBox~=nil)
            else uis.InputEnded:Emit(input,self.focusedTextBox~=nil)end
            self:advance(0)
        elseif action=='click'then
            local x,y=request.x,request.y
            if request.id then self:layoutGui();local item=self.layout[request.id];assert(item and item.visible,'Target is not visible');local clipped=intersect(item.rect,item.clip);x,y=clipped.x+clipped.width/2,clipped.y+clipped.height/2 end
            self:input('down',x,y,request.inputType);self:input('up',x,y,request.inputType)
        elseif action=='pointer'then self:input(request.phase,request.x,request.y,request.inputType)
        elseif action=='scroll'then local n=self.instances[request.id];assert(n and n:IsA('ScrollingFrame'),'Expected scrolling frame');n.CanvasPosition=vector(0,math.max(0,n.CanvasPosition.Y+(request.delta or 0)));self.layoutDirty=true
        elseif action=='fixture'then
            assert(self.scenario=='samurai'and self.fixtureOperation,'Fixture GUI operations require the Samurai scenario')
            assert(request.operation=='recreate-opener'or request.operation=='recreate-popup'or request.operation=='close-popup'or request.operation=='samurai-layout'or request.operation=='raid-results'or request.operation=='boss-invite'or request.operation=='dismiss-invite','Unknown fixture operation')
            self:fixtureOperation(request.operation)
        elseif action=='configure'then
            for k,v in pairs(request.values or {})do
                assert(k=='level'or k=='requiredLevel'or k=='readable'or k=='openerMode'or k=='openerDelay'or k=='openerEvent'or k=='eggMode'or k=='eggDelay'or k=='farmMode','Unknown fixture control: '..tostring(k))
                if k=='level'or k=='requiredLevel'then assert(finite(v)and v>=0 and v<=1e12,'Invalid level')
                elseif k=='openerDelay'or k=='eggDelay'then assert(finite(v)and v>=0 and v<=10,'Invalid fixture delay')
                elseif k=='readable'then assert(type(v)=='boolean','Readable must be boolean')
                elseif k=='openerEvent'then assert(v=='Activated'or v=='MouseButton1Click','Invalid opener event')
                elseif k=='eggMode'then assert(v=='hidden'or v=='ready'or v=='busy'or v=='disabled'or v=='ambiguous','Invalid egg mode')
                elseif k=='farmMode'then assert(farmModes[v],'Invalid farm mode')
                else assert(v=='normal'or v=='delayed'or v=='noop'or v=='error'or v=='unknown'or v=='lazy'or v=='ambiguous'or v=='unrelated'or v=='paid','Invalid opener mode')end
                self.controls[k]=v
            end
            if self.updateFixture then self:updateFixture()end;self:event('fixture.configure','Fixture controls updated')
        elseif action=='idle'then player.Idled:Emit();self:advance(0)
        elseif action=='respawn'then self:createCharacter();self:event('fixture.respawn','Local character recreated');self:advance(0)
        elseif action=='capabilities'then self:applyCapabilities(request.values)
        elseif action=='hub'then
            local allowed={Load=true,StopModule=true,Stop=true,ToggleTools=true,SetCollapsed=true}
            assert(allowed[request.method],'Unsupported hub method')
            local h=executor.__ROBLOX_UNIVERSAL_HUB or self.lastHub;assert(h and type(h[request.method])=='function','Hub is not loaded')
            enqueue(function()if request.method=='SetCollapsed'then h.SetCollapsed(request.value==true)else h[request.method]()end end,{},0);self:advance(0)
        elseif action~='snapshot'then error('Unsupported simulator command: '..tostring(action))end
        return self:snapshot()
    end
    sim:event('fixture.ready','Local '..sim.scenario..' fixture created; no Roblox connection')
    sim:advance(0)
    return sim
end
return M
