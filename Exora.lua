-- ══════════════════════════════════════════════════════════════
--  EXORA  |  CoreGui  |  Silent Aim UI
--  [Made by @invisiblecreatures on discord]
--  Assets: https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/assets/icons/
--  Requires executor with CoreGui + getcustomasset + writefile + game:HttpGet
--  Cannot be called working until blud confirms in executor.
-- ══════════════════════════════════════════════════════════════

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local HttpService      = game:GetService("HttpService")
local CoreGui          = game:GetService("CoreGui")

-- ── CONFIG ────────────────────────────────────────────────────
local CONFIG = {
    AccentColor = Color3.fromHex("A259FF"),
    WindowTitle = "Exora",
    WindowSize  = UDim2.new(0, 300, 0, 460),
    ToggleKey   = Enum.KeyCode.Insert,
    MoveStep    = 20,
    ValidKeys   = { "EXORA-DEMO-2024", "EXORA-BETA-001" },
    KeyLink     = "https://exora-keys.com",
}

local ACCENT_PRESETS = {
    Color3.fromHex("A259FF"), Color3.fromHex("FF5959"),
    Color3.fromHex("59C8FF"), Color3.fromHex("59FF8F"),
    Color3.fromHex("FFB459"),
}
local accentIdx = 1

_G.ExoraConfig = _G.ExoraConfig or {
    SilentAim    = false, WallCheck   = false, KnockCheck  = false,
    IdleCheck    = false, FriendsList = false, PriorityList= false,
    TriggerBot   = false, TriggerDelay= 85,    HitChance   = 75,
    IgnoreAllies = false, HeadshotOnly= false,
    ESP          = false, BoxESP      = false, HealthBar   = false,
    NameESP      = false, Distance    = false, Tracers     = false,
    AccentColor  = "A259FF",
}

-- ── CLEANUP ───────────────────────────────────────────────────
for _, n in ipairs({"ExoraKey", "ExoraGUI"}) do
    local e = CoreGui:FindFirstChild(n)
    if e then e:Destroy() end
end

local _conns  = {}
local _tweens = {}
local function tc(c)  table.insert(_conns,  c); return c  end
local function tw(t)  table.insert(_tweens, t); return t  end
local function T(obj, info, props)
    local t = TweenService:Create(obj, info, props)
    tw(t); t:Play(); return t
end

-- ── ASSET LOADER ─────────────────────────────────────────────
local ASSET_BASE = "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/assets/icons/"
local _assetCache = {}

local function loadIcon(name)
    if _assetCache[name] then return _assetCache[name] end
    local ok, result = pcall(function()
        local fname = "exora_" .. name .. ".png"
        local body  = game:HttpGet(ASSET_BASE .. name .. ".png")
        writefile(fname, body)
        return getcustomasset(fname)
    end)
    local id = (ok and result) or ""
    _assetCache[name] = id
    return id
end

-- ── HELPERS ───────────────────────────────────────────────────
local function inst(cls, props, parent)
    local i = Instance.new(cls)
    for k,v in pairs(props) do i[k]=v end
    if parent then i.Parent=parent end
    return i
end
local function corner(r, p)
    return inst("UICorner", {CornerRadius=UDim.new(0,r)}, p)
end
local function stroke(col, thick, trans, p)
    return inst("UIStroke", {Color=col, Thickness=thick, Transparency=trans or 0}, p)
end
local function newFrame(props, parent)
    props.BorderSizePixel = 0
    return inst("Frame", props, parent)
end
local function lerp3(a, b, t2)
    return Color3.new(a.R+(b.R-a.R)*t2, a.G+(b.G-a.G)*t2, a.B+(b.B-a.B)*t2)
end

-- accent registry
local _accentObjs = {}
local function regA(obj, prop)
    table.insert(_accentObjs, {o=obj, p=prop or "BackgroundColor3"})
end
local function flushAccent()
    for _, e in ipairs(_accentObjs) do
        if e.o and e.o.Parent then e.o[e.p] = CONFIG.AccentColor end
    end
end

local vp     = workspace.CurrentCamera.ViewportSize
local startX = math.floor((vp.X - CONFIG.WindowSize.X.Offset) / 2)
local startY = math.floor((vp.Y - CONFIG.WindowSize.Y.Offset) / 2)
local WW     = CONFIG.WindowSize.X.Offset
local WH     = CONFIG.WindowSize.Y.Offset

-- ── ImageLabel helper (loads from GitHub) ────────────────────
local function makeIcon(parent, name, size)
    size = size or 28
    local img = inst("ImageLabel", {
        Size                = UDim2.new(0, size, 0, size),
        AnchorPoint         = Vector2.new(0.5, 0.5),
        Position            = UDim2.new(0.5, 0, 0.5, 0),
        BackgroundTransparency = 1,
        Image               = "",
        ImageColor3         = CONFIG.AccentColor,
        ScaleType           = Enum.ScaleType.Fit,
        ZIndex              = 5,
    }, parent)
    regA(img, "ImageColor3")
    -- async load so GUI opens instantly
    task.spawn(function()
        local id = loadIcon(name)
        if img and img.Parent then img.Image = id end
    end)
    return img
end

-- ══════════════════════════════════════════════════════════════
--  KEY WINDOW
-- ══════════════════════════════════════════════════════════════
local function buildKeyGUI(onSuccess)
    local KW, KH = 320, 220
    local kx = math.floor((vp.X-KW)/2)
    local ky = math.floor((vp.Y-KH)/2)

    local keyGui = inst("ScreenGui", {
        Name="ExoraKey", ResetOnSpawn=false,
        DisplayOrder=999, IgnoreGuiInset=true,
    }, CoreGui)

    local kShadow = newFrame({
        Size=UDim2.new(0,KW+8,0,KH+8),
        Position=UDim2.new(0,kx-4,0,ky-4),
        BackgroundColor3=Color3.fromRGB(0,0,0),
        BackgroundTransparency=0.55, ZIndex=0,
    }, keyGui)
    corner(14, kShadow)

    local kWin = newFrame({
        Size=UDim2.new(0,KW,0,KH),
        Position=UDim2.new(0,kx,0,ky),
        BackgroundColor3=Color3.fromHex("0D0D0D"),
        BackgroundTransparency=0.08, ZIndex=1,
    }, keyGui)
    corner(14, kWin)
    local kStroke = stroke(CONFIG.AccentColor, 1, 0.55, kWin)
    regA(kStroke, "Color")

    -- logo (28px)
    local logoH = newFrame({
        Size=UDim2.new(0,28,0,28),
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,16),
        BackgroundTransparency=1, ZIndex=2,
    }, kWin)
    makeIcon(logoH, "silentaim", 24)

    -- "Enter your key"
    inst("TextLabel", {
        Size=UDim2.new(1,-32,0,18),
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,52),
        BackgroundTransparency=1,
        Text="Enter your key",
        Font=Enum.Font.GothamBold,
        TextSize=13,
        TextColor3=CONFIG.AccentColor,
        TextXAlignment=Enum.TextXAlignment.Center,
        ZIndex=2,
    }, kWin)

    -- TextBox
    local box = inst("TextBox", {
        Size=UDim2.new(1,-32,0,34),
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,78),
        BackgroundColor3=Color3.fromHex("1A1A1A"),
        PlaceholderText="key here...",
        PlaceholderColor3=Color3.fromRGB(100,100,100),
        Text="",
        Font=Enum.Font.Gotham,
        TextSize=13,
        TextColor3=Color3.fromRGB(220,220,220),
        ClearTextOnFocus=false,
        ZIndex=2,
    }, kWin)
    corner(8, box)
    local boxS = stroke(Color3.fromRGB(80,80,80), 1, 0, box)
    tc(box.Focused:Connect(function()
        T(boxS, TweenInfo.new(0.2), {Color=CONFIG.AccentColor})
    end))
    tc(box.FocusLost:Connect(function()
        T(boxS, TweenInfo.new(0.2), {Color=Color3.fromRGB(80,80,80)})
    end))

    -- Activate button
    local actBtn = inst("TextButton", {
        Size=UDim2.new(1,-32,0,36),
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,122),
        BackgroundColor3=CONFIG.AccentColor,
        Text="Activate",
        Font=Enum.Font.GothamBold,
        TextSize=13,
        TextColor3=Color3.fromRGB(255,255,255),
        ZIndex=2,
    }, kWin)
    corner(8, actBtn)
    regA(actBtn)

    tc(actBtn.MouseEnter:Connect(function()
        T(actBtn, TweenInfo.new(0.18), {BackgroundColor3=lerp3(CONFIG.AccentColor, Color3.fromRGB(255,255,255), 0.15)})
    end))
    tc(actBtn.MouseLeave:Connect(function()
        T(actBtn, TweenInfo.new(0.18), {BackgroundColor3=CONFIG.AccentColor})
    end))

    local function shake()
        local orig = actBtn.Position
        local offsets = {6,-6,5,-5,4,-4}
        local function step(i)
            if i > #offsets then actBtn.Position=orig return end
            T(actBtn, TweenInfo.new(0.04,Enum.EasingStyle.Linear),
              {Position=UDim2.new(orig.X.Scale,orig.X.Offset+offsets[i],orig.Y.Scale,orig.Y.Offset)})
            task.delay(0.05, function() step(i+1) end)
        end
        step(1)
    end

    tc(actBtn.MouseButton1Click:Connect(function()
        local valid = false
        for _, k in ipairs(CONFIG.ValidKeys) do
            if k == box.Text then valid=true break end
        end
        if valid then
            T(actBtn, TweenInfo.new(0.15), {BackgroundColor3=Color3.fromHex("00C853")})
            task.delay(0.4, function() keyGui:Destroy(); onSuccess() end)
        else
            T(actBtn, TweenInfo.new(0.15), {BackgroundColor3=Color3.fromHex("D32F2F")})
            shake()
            task.delay(0.5, function()
                T(actBtn, TweenInfo.new(0.2), {BackgroundColor3=CONFIG.AccentColor})
            end)
        end
    end))

    -- Get Key
    local getKey = inst("TextButton", {
        Size=UDim2.new(0,60,0,20),
        AnchorPoint=Vector2.new(1,1),
        Position=UDim2.new(1,-8,1,-8),
        BackgroundTransparency=1,
        Text="Get Key",
        Font=Enum.Font.GothamBold,
        TextSize=11,
        TextColor3=CONFIG.AccentColor,
        ZIndex=3,
    }, kWin)
    regA(getKey, "TextColor3")
    tc(getKey.MouseButton1Click:Connect(function() setclipboard(CONFIG.KeyLink) end))
end

-- ══════════════════════════════════════════════════════════════
--  MAIN GUI
-- ══════════════════════════════════════════════════════════════
local function buildMainGUI()
    local gui = inst("ScreenGui", {
        Name="ExoraGUI", ResetOnSpawn=false,
        DisplayOrder=998, IgnoreGuiInset=true,
    }, CoreGui)

    -- shadow
    local shadow = newFrame({
        Size=UDim2.new(0,WW+8,0,WH+8),
        Position=UDim2.new(0,startX-4,0,startY-4),
        BackgroundColor3=Color3.fromRGB(0,0,0),
        BackgroundTransparency=0.55, ZIndex=0,
    }, gui)
    corner(14, shadow)

    -- main frame
    local win = newFrame({
        Size=CONFIG.WindowSize,
        Position=UDim2.new(0,startX,0,startY),
        BackgroundColor3=Color3.fromHex("0D0D0D"),
        BackgroundTransparency=0.08,
        ZIndex=1, ClipsDescendants=true,
    }, gui)
    corner(14, win)
    local winStroke = stroke(CONFIG.AccentColor, 1, 0.55, win)
    regA(winStroke, "Color")

    local winScale = inst("UIScale", {Scale=0.82}, win)

    -- open/close
    local guiOpen = false
    local function openGUI()
        win.Visible=true; win.BackgroundTransparency=1; winScale.Scale=0.82
        T(winScale, TweenInfo.new(0.38,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Scale=1})
        T(win,      TweenInfo.new(0.38,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{BackgroundTransparency=0.08})
        guiOpen=true
    end
    local function closeGUI()
        T(winScale, TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Scale=0.82})
        local t=T(win,TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{BackgroundTransparency=1})
        t.Completed:Connect(function() win.Visible=false end)
        guiOpen=false
    end
    openGUI()

    tc(UserInputService.InputBegan:Connect(function(inp,gp)
        if gp then return end
        if inp.KeyCode==CONFIG.ToggleKey then
            if guiOpen then closeGUI() else openGUI() end
        end
    end))

    -- drag
    local function setupDrag(handle, targets, onMoved)
        local drag=false; local ds=Vector3.new(); local starts={}
        tc(handle.InputBegan:Connect(function(inp)
            if inp.UserInputType==Enum.UserInputType.MouseButton1 then
                drag=true; ds=inp.Position; starts={}
                for _,t in ipairs(targets) do starts[t]=t.Position end
            end
        end))
        tc(UserInputService.InputChanged:Connect(function(inp)
            if drag and inp.UserInputType==Enum.UserInputType.MouseMovement then
                local d=inp.Position-ds
                for _,t in ipairs(targets) do
                    local sp=starts[t]
                    if sp then t.Position=UDim2.new(0,sp.X.Offset+d.X,0,sp.Y.Offset+d.Y) end
                end
                if onMoved then onMoved() end
            end
        end))
        tc(UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType==Enum.UserInputType.MouseButton1 then drag=false end
        end))
    end

    -- ── HEADER (90px) ────────────────────────────────────────
    local header = newFrame({
        Size=UDim2.new(1,0,0,90),
        BackgroundTransparency=1, ZIndex=2,
    }, win)

    setupDrag(header, {win, shadow}, function()
        local p=win.Position
        shadow.Position=UDim2.new(0,p.X.Offset-4,0,p.Y.Offset-4)
    end)

    -- logo container
    local logoHolder = newFrame({
        Size=UDim2.new(0,40,0,40),
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,0,8),
        BackgroundTransparency=1, ZIndex=3,
    }, header)

    -- outer ring (Frame primitive — spec says NO ImageLabel for logo)
    local outerRing = newFrame({
        Size=UDim2.new(0,40,0,40),
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.5,0),
        BackgroundTransparency=1, ZIndex=3,
    }, logoHolder)
    corner(50, outerRing)
    local ors = stroke(CONFIG.AccentColor, 2, 0, outerRing)
    regA(ors, "Color")
    T(ors, TweenInfo.new(1.2,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
        {Color=Color3.fromRGB(220,200,255)})

    -- cross bars
    for _, rot in ipairs({0,90}) do
        local b=newFrame({
            Size=UDim2.new(0,2,0,18),
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0.5,0,0.5,0),
            BackgroundColor3=CONFIG.AccentColor,
            Rotation=rot, ZIndex=4,
        }, outerRing)
        regA(b)
    end

    -- diamond parent (rotates)
    local diamP = newFrame({
        Size=UDim2.new(0,40,0,40),
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.5,0),
        BackgroundTransparency=1, ZIndex=4,
    }, logoHolder)
    for _, pos in ipairs({Vector2.new(0.5,0.02),Vector2.new(0.5,0.98),Vector2.new(0.02,0.5),Vector2.new(0.98,0.5)}) do
        local d=newFrame({
            Size=UDim2.new(0,6,0,6),
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(pos.X,0,pos.Y,0),
            BackgroundColor3=CONFIG.AccentColor,
            Rotation=45, ZIndex=4,
        }, diamP)
        regA(d)
    end

    -- center dot
    local cDot = newFrame({
        Size=UDim2.new(0,7,0,7),
        AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.new(0.5,0,0.5,0),
        BackgroundColor3=CONFIG.AccentColor, ZIndex=5,
    }, logoHolder)
    corner(50, cDot); regA(cDot)

    T(diamP, TweenInfo.new(4,Enum.EasingStyle.Linear,Enum.EasingDirection.In,-1),{Rotation=360})
    T(cDot,  TweenInfo.new(0.8,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{Size=UDim2.new(0,11,0,11)})

    -- title
    inst("TextLabel", {
        Size=UDim2.new(1,0,0,20),
        Position=UDim2.new(0,0,0,52),
        BackgroundTransparency=1,
        Text="Exora",
        Font=Enum.Font.GothamBold,
        TextSize=17,
        TextColor3=Color3.fromRGB(255,255,255),
        TextXAlignment=Enum.TextXAlignment.Center,
        ZIndex=3,
    }, header)

    -- divider
    local divider = newFrame({
        Size=UDim2.new(0,0,0,1),
        AnchorPoint=Vector2.new(0.5,0),
        Position=UDim2.new(0.5,0,1,-1),
        BackgroundColor3=CONFIG.AccentColor,
        BackgroundTransparency=0.3, ZIndex=3,
    }, header)
    regA(divider)
    task.defer(function()
        T(divider,TweenInfo.new(0.45,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
            {Size=UDim2.new(0,WW,0,1)})
    end)
    T(divider,TweenInfo.new(2,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
        {BackgroundTransparency=0.6})

    -- ── POSITION PILL ─────────────────────────────────────────
    local pillW, pillH = 24, 108
    local pillX = startX + WW + 10
    local pillY = startY + (WH-pillH)/2

    local pill = newFrame({
        Size=UDim2.new(0,pillW,0,pillH),
        Position=UDim2.new(0,startX+WW+50,0,pillY),
        BackgroundColor3=Color3.fromHex("0D0D0D"),
        BackgroundTransparency=0.08, ZIndex=2,
    }, gui)
    corner(12, pill)
    local pillS = stroke(CONFIG.AccentColor, 1, 0.55, pill)
    regA(pillS, "Color")
    inst("UIListLayout", {
        FillDirection=Enum.FillDirection.Vertical,
        HorizontalAlignment=Enum.HorizontalAlignment.Center,
        VerticalAlignment=Enum.VerticalAlignment.Center,
    }, pill)
    T(pill,TweenInfo.new(0.3,Enum.EasingStyle.Back,Enum.EasingDirection.Out),
        {Position=UDim2.new(0,pillX,0,pillY)})

    local function clampAll()
        local vpn=workspace.CurrentCamera.ViewportSize
        local px=math.clamp(win.Position.X.Offset,0,vpn.X-WW)
        local py=math.clamp(win.Position.Y.Offset,0,vpn.Y-WH)
        win.Position=UDim2.new(0,px,0,py)
        shadow.Position=UDim2.new(0,px-4,0,py-4)
        pill.Position=UDim2.new(0,px+WW+10,0,py+(WH-pillH)/2)
    end

    for _, ad in ipairs({{sym="↑",dx=0,dy=-1},{sym="→",dx=1,dy=0},{sym="↓",dx=0,dy=1},{sym="←",dx=-1,dy=0}}) do
        local b=inst("TextButton",{
            Size=UDim2.new(0,pillW,0,pillH/4),
            BackgroundTransparency=1,
            Text=ad.sym,
            Font=Enum.Font.GothamBold,
            TextSize=14,
            TextColor3=CONFIG.AccentColor,
            ZIndex=3,
        },pill)
        regA(b,"TextColor3")
        tc(b.MouseEnter:Connect(function() T(b,TweenInfo.new(0.12),{TextColor3=Color3.fromRGB(255,255,255)}) end))
        tc(b.MouseLeave:Connect(function() T(b,TweenInfo.new(0.12),{TextColor3=CONFIG.AccentColor}) end))
        tc(b.MouseButton1Click:Connect(function()
            win.Position=UDim2.new(0,win.Position.X.Offset+ad.dx*CONFIG.MoveStep,
                                     0,win.Position.Y.Offset+ad.dy*CONFIG.MoveStep)
            clampAll()
        end))
    end
    setupDrag(pill,{pill},nil)

    -- ── TAB BAR ──────────────────────────────────────────────
    local tabH = 44
    local tabBar = newFrame({
        Size=UDim2.new(1,0,0,tabH),
        Position=UDim2.new(0,0,0,90),
        BackgroundTransparency=1, ZIndex=2,
    }, win)

    local numTabs = 4
    local tabW    = WW / numTabs

    -- underline slider
    local underline = newFrame({
        Size=UDim2.new(0,tabW,0,2),
        Position=UDim2.new(0,0,1,-2),
        BackgroundColor3=CONFIG.AccentColor,
        ZIndex=4,
    }, tabBar)
    regA(underline)

    -- tab icon names → pulled from GitHub
    local tabIconNames = {"silentaim","triggerbot","esp","settings"}

    -- content area
    local contentArea = newFrame({
        Size=UDim2.new(1,0,1,-(90+tabH)),
        Position=UDim2.new(0,0,0,90+tabH),
        BackgroundTransparency=1,
        ClipsDescendants=true, ZIndex=2,
    }, win)

    local tabFrames = {}
    for i=1,numTabs do
        local sf = inst("ScrollingFrame",{
            Size=UDim2.new(1,0,1,0),
            BackgroundTransparency=1,
            ScrollBarThickness=3,
            ScrollBarImageColor3=CONFIG.AccentColor,
            CanvasSize=UDim2.new(0,0,0,0),
            AutomaticCanvasSize=Enum.AutomaticSize.Y,
            Visible=i==1, ZIndex=2,
        }, contentArea)
        regA(sf,"ScrollBarImageColor3")
        inst("UIListLayout",{
            FillDirection=Enum.FillDirection.Vertical,
            HorizontalAlignment=Enum.HorizontalAlignment.Center,
            Padding=UDim.new(0,0),
            SortOrder=Enum.SortOrder.LayoutOrder,
        }, sf)
        tabFrames[i]=sf
    end

    local activeTab  = 1
    local gearTween  = nil
    local tabBtns    = {}

    for i=1,numTabs do
        local btn = inst("TextButton",{
            Size=UDim2.new(0,tabW,1,0),
            Position=UDim2.new(0,(i-1)*tabW,0,0),
            BackgroundTransparency=1,
            Text="",
            ZIndex=3,
        },tabBar)

        -- icon via GitHub asset
        local iconImg = makeIcon(btn, tabIconNames[i], 20)
        iconImg.ImageTransparency = i==1 and 0 or 0.6
        iconImg.ImageColor3       = i==1 and CONFIG.AccentColor or Color3.fromRGB(160,160,160)
        tabBtns[i] = {btn=btn, img=iconImg}

        tc(btn.MouseButton1Click:Connect(function()
            if activeTab==i then return end
            -- fade out old
            local old=tabFrames[activeTab]
            T(old,TweenInfo.new(0.18,Enum.EasingStyle.Quad),{BackgroundTransparency=1})
            tabBtns[activeTab].img.ImageTransparency=0.6
            tabBtns[activeTab].img.ImageColor3=Color3.fromRGB(160,160,160)
            if activeTab==4 and gearTween then gearTween:Cancel(); gearTween=nil end

            task.delay(0.18,function()
                old.Visible=false
                activeTab=i
                local nw=tabFrames[i]
                nw.Visible=true
                nw.BackgroundTransparency=1
                T(nw,TweenInfo.new(0.18,Enum.EasingStyle.Quad),{BackgroundTransparency=1})
                tabBtns[i].img.ImageTransparency=0
                tabBtns[i].img.ImageColor3=CONFIG.AccentColor
                T(underline,TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut),
                    {Position=UDim2.new(0,(i-1)*tabW,1,-2)})
                if i==4 then
                    gearTween=TweenService:Create(tabBtns[4].img,
                        TweenInfo.new(6,Enum.EasingStyle.Linear,Enum.EasingDirection.In,-1),
                        {Rotation=360})
                    gearTween:Play()
                end
            end)
        end))
    end

    -- ── ROW / TOGGLE BUILDER ─────────────────────────────────
    local toggleCBs = {}
    local sliderCBs = {}
    local rowIdx = 0

    local function makeRow(parent, lo)
        rowIdx=rowIdx+1
        local row=newFrame({
            Size=UDim2.new(1,-16,0,44),
            BackgroundTransparency=1,
            ZIndex=2,
            LayoutOrder=lo or rowIdx,
        }, parent)
        corner(8,row)
        tc(row.MouseEnter:Connect(function()
            T(row,TweenInfo.new(0.15,Enum.EasingStyle.Quad),
                {BackgroundColor3=CONFIG.AccentColor,BackgroundTransparency=0.93})
        end))
        tc(row.MouseLeave:Connect(function()
            T(row,TweenInfo.new(0.15,Enum.EasingStyle.Quad),{BackgroundTransparency=1})
        end))
        return row
    end

    local function makeLabel(text, row)
        return inst("TextLabel",{
            Size=UDim2.new(1,-80,1,0),
            Position=UDim2.new(0,52,0,0),
            BackgroundTransparency=1,
            Text=text,
            Font=Enum.Font.Gotham,
            TextSize=13,
            TextColor3=Color3.fromRGB(220,220,220),
            TextXAlignment=Enum.TextXAlignment.Left,
            ZIndex=3,
        },row)
    end

    local function makeToggle(row, key, onTog)
        local pillF=newFrame({
            Size=UDim2.new(0,38,0,20),
            AnchorPoint=Vector2.new(1,0.5),
            Position=UDim2.new(1,-8,0.5,0),
            BackgroundColor3=Color3.fromHex("252525"),
            ZIndex=4,
        },row)
        corner(50,pillF)
        local knob=newFrame({
            Size=UDim2.new(0,16,0,16),
            AnchorPoint=Vector2.new(0,0.5),
            Position=UDim2.new(0.05,0,0.5,0),
            BackgroundColor3=Color3.fromRGB(255,255,255),
            ZIndex=5,
        },pillF)
        corner(50,knob)

        local state=_G.ExoraConfig[key]==true
        local function applyState(s,anim)
            state=s; _G.ExoraConfig[key]=s
            local pc=s and CONFIG.AccentColor or Color3.fromHex("252525")
            local kx2=s and UDim2.new(0.5,0,0.5,0) or UDim2.new(0.05,0,0.5,0)
            if anim then
                T(pillF,TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut),{BackgroundColor3=pc})
                T(knob, TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut),{Position=kx2})
            else
                pillF.BackgroundColor3=pc; knob.Position=kx2
            end
            if onTog then onTog(s) end
        end
        applyState(state,false)

        local cz=inst("TextButton",{
            Size=UDim2.new(0,38,0,20),
            AnchorPoint=Vector2.new(1,0.5),
            Position=UDim2.new(1,-8,0.5,0),
            BackgroundTransparency=1,Text="",ZIndex=6,
        },row)
        tc(cz.MouseButton1Click:Connect(function() applyState(not state,true) end))
        toggleCBs[key]=function(v) applyState(v,true) end
    end

    local function makeSlider(parent, key, minV, maxV, defV, unit, lo)
        local row=makeRow(parent,lo)
        local labelText = key=="TriggerDelay" and "Delay" or "Hit Chance"
        makeLabel(labelText,row)

        local valLbl=inst("TextLabel",{
            Size=UDim2.new(0,60,1,0),
            AnchorPoint=Vector2.new(1,0.5),
            Position=UDim2.new(1,-8,0.5,0),
            BackgroundTransparency=1,
            Text=tostring(defV).." "..unit,
            Font=Enum.Font.GothamBold,
            TextSize=12,
            TextColor3=CONFIG.AccentColor,
            TextXAlignment=Enum.TextXAlignment.Right,
            ZIndex=3,
        },row)
        regA(valLbl,"TextColor3")

        local track=newFrame({
            Size=UDim2.new(1,-32,0,4),
            AnchorPoint=Vector2.new(0,0.5),
            Position=UDim2.new(0,8,0.5,8),
            BackgroundColor3=Color3.fromHex("252525"),
            ZIndex=3,
        },row)
        corner(50,track)

        local fill=newFrame({
            Size=UDim2.new(0,0,1,0),
            BackgroundColor3=CONFIG.AccentColor,
            ZIndex=4,
        },track)
        corner(50,fill); regA(fill)

        local sKnob=newFrame({
            Size=UDim2.new(0,14,0,14),
            AnchorPoint=Vector2.new(0.5,0.5),
            Position=UDim2.new(0,0,0.5,0),
            BackgroundColor3=Color3.fromRGB(255,255,255),
            ZIndex=5,
        },track)
        corner(50,sKnob)

        local curVal=_G.ExoraConfig[key] or defV
        local function setVal(v)
            v=math.clamp(math.floor(v),minV,maxV)
            curVal=v; _G.ExoraConfig[key]=v
            local pct=(v-minV)/(maxV-minV)
            fill.Size=UDim2.new(pct,0,1,0)
            sKnob.Position=UDim2.new(pct,0,0.5,0)
            valLbl.Text=tostring(v).." "..unit
        end
        setVal(curVal)

        local sdrag=false
        tc(sKnob.InputBegan:Connect(function(inp)
            if inp.UserInputType==Enum.UserInputType.MouseButton1 then sdrag=true end
        end))
        tc(UserInputService.InputChanged:Connect(function(inp)
            if sdrag and inp.UserInputType==Enum.UserInputType.MouseMovement then
                local abs=track.AbsolutePosition; local w=track.AbsoluteSize.X
                local relX=math.clamp(inp.Position.X-abs.X,0,w)
                setVal(minV+(maxV-minV)*(relX/w))
            end
        end))
        tc(UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType==Enum.UserInputType.MouseButton1 then sdrag=false end
        end))
        sliderCBs[key]=setVal
        return row
    end

    local function makeSectionHeader(text, parent, lo)
        local hdr=newFrame({
            Size=UDim2.new(1,-16,0,32),
            BackgroundTransparency=1,
            ZIndex=2,
            LayoutOrder=lo or rowIdx,
        },parent)
        inst("TextLabel",{
            Size=UDim2.new(1,-24,1,0),
            Position=UDim2.new(0,8,0,0),
            BackgroundTransparency=1,
            Text=text,
            Font=Enum.Font.GothamBold,
            TextSize=12,
            TextColor3=CONFIG.AccentColor,
            TextXAlignment=Enum.TextXAlignment.Left,
            ZIndex=3,
        },hdr)
        regA(hdr:FindFirstChildOfClass("TextLabel"),"TextColor3")
        inst("TextLabel",{
            Size=UDim2.new(0,20,1,0),
            AnchorPoint=Vector2.new(1,0),
            Position=UDim2.new(1,-4,0,0),
            BackgroundTransparency=1,
            Text="▾",
            Font=Enum.Font.GothamBold,
            TextSize=14,
            TextColor3=CONFIG.AccentColor,
            TextXAlignment=Enum.TextXAlignment.Center,
            ZIndex=3,
        },hdr)
        return hdr
    end

    -- row builder with GitHub icon
    local function toggleRow(sf, iconName, labelText, key, lo, onOn, onOff)
        local row=makeRow(sf,lo)

        -- icon bg
        local iconBG=newFrame({
            Size=UDim2.new(0,30,0,30),
            AnchorPoint=Vector2.new(0,0.5),
            Position=UDim2.new(0,7,0.5,0),
            BackgroundColor3=CONFIG.AccentColor,
            BackgroundTransparency=0.88, ZIndex=3,
        },row)
        corner(8,iconBG); regA(iconBG)
        makeIcon(iconBG, iconName, 22)

        makeLabel(labelText, row)

        local loopTw = nil
        local function onTog(s)
            T(iconBG,TweenInfo.new(0.2),{BackgroundTransparency= s and 0.75 or 0.88})
            if s then
                if onOn then loopTw=onOn(iconBG) end
            else
                if loopTw then loopTw:Cancel(); loopTw=nil end
                if onOff then onOff(iconBG) end
            end
        end
        makeToggle(row, key, onTog)
        if _G.ExoraConfig[key] then onTog(true) end
        return row
    end

    -- action button (settings tab)
    local function makeActionBtn(parent, labelText, btnText, bgCol, lo, onClick)
        local row=makeRow(parent,lo)
        makeLabel(labelText,row)
        local btn=inst("TextButton",{
            Size=UDim2.new(0,56,0,26),
            AnchorPoint=Vector2.new(1,0.5),
            Position=UDim2.new(1,-8,0.5,0),
            BackgroundColor3=bgCol or CONFIG.AccentColor,
            Text=btnText,
            Font=Enum.Font.GothamBold,
            TextSize=12,
            TextColor3=Color3.fromRGB(255,255,255),
            ZIndex=4,
        },row)
        corner(6,btn)
        tc(btn.MouseButton1Click:Connect(function()
            if onClick then onClick(btn) end
        end))
        return row, btn
    end

    local function flashBtn(btn, col)
        local orig=btn.BackgroundColor3
        T(btn,TweenInfo.new(0.15),{BackgroundColor3=col})
        task.delay(0.5,function()
            T(btn,TweenInfo.new(0.2),{BackgroundColor3=orig})
        end)
    end

    -- ══════════════════════════════════════════════════════
    --  TAB 1 — SILENT AIM
    -- ══════════════════════════════════════════════════════
    local sf1=tabFrames[1]
    inst("UIPadding",{
        PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8),
        PaddingTop=UDim.new(0,6),PaddingBottom=UDim.new(0,8),
    },sf1)

    rowIdx=0
    makeSectionHeader("Silent Aim", sf1, 0)

    toggleRow(sf1,"silentaim","Silent Aim","SilentAim",1,
        function(bg)
            -- center dot pulse: find icon img
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then
                return tw(TweenService:Create(img,
                    TweenInfo.new(0.8,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
                    {ImageTransparency=0.3}))
            end
        end)

    toggleRow(sf1,"wallcheck","Wall Check","WallCheck",2,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then
                return tw(TweenService:Create(img,
                    TweenInfo.new(1.2,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
                    {ImageTransparency=0.5}))
            end
        end)

    toggleRow(sf1,"knockcheck","Knock Check","KnockCheck",3,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then
                return tw(TweenService:Create(img,
                    TweenInfo.new(1,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
                    {Rotation=15}))
            end
        end,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then img.Rotation=0 end
        end)

    toggleRow(sf1,"idlecheck","Idle Check","IdleCheck",4,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then
                return tw(TweenService:Create(img,
                    TweenInfo.new(2,Enum.EasingStyle.Linear,Enum.EasingDirection.In,-1),
                    {Rotation=360}))
            end
        end,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then img.Rotation=0 end
        end)

    toggleRow(sf1,"friendslist","Friends List","FriendsList",5,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then
                return tw(TweenService:Create(img,
                    TweenInfo.new(0.9,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
                    {Size=UDim2.new(0,26,0,26)}))
            end
        end)

    toggleRow(sf1,"prioritylist","Priority List","PriorityList",6)

    -- ══════════════════════════════════════════════════════
    --  TAB 2 — TRIGGERBOT
    -- ══════════════════════════════════════════════════════
    local sf2=tabFrames[2]
    inst("UIPadding",{
        PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8),
        PaddingTop=UDim.new(0,6),PaddingBottom=UDim.new(0,8),
    },sf2)

    rowIdx=0
    makeSectionHeader("TriggerBot", sf2, 0)

    toggleRow(sf2,"triggerbot","TriggerBot","TriggerBot",1,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then
                return tw(TweenService:Create(img,
                    TweenInfo.new(0.4,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
                    {ImageTransparency=0.3}))
            end
        end)

    makeSlider(sf2,"TriggerDelay",0,500,85,"ms",2)
    makeSlider(sf2,"HitChance",0,100,75,"%",3)

    toggleRow(sf2,"ignoreallies","Ignore Allies","IgnoreAllies",4)
    toggleRow(sf2,"headshotonly","Headshot Only","HeadshotOnly",5)

    -- ══════════════════════════════════════════════════════
    --  TAB 3 — ESP
    -- ══════════════════════════════════════════════════════
    local sf3=tabFrames[3]
    inst("UIPadding",{
        PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8),
        PaddingTop=UDim.new(0,6),PaddingBottom=UDim.new(0,8),
    },sf3)

    rowIdx=0
    makeSectionHeader("ESP", sf3, 0)

    toggleRow(sf3,"esp","ESP","ESP",1,
        function(bg)
            local img=bg:FindFirstChildOfClass("ImageLabel")
            if img then
                return tw(TweenService:Create(img,
                    TweenInfo.new(1,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
                    {Size=UDim2.new(0,26,0,26)}))
            end
        end)

    toggleRow(sf3,"boxesp","Box ESP","BoxESP",2)
    toggleRow(sf3,"healthbar","Health Bar","HealthBar",3)
    toggleRow(sf3,"nameesp","Name ESP","NameESP",4)
    toggleRow(sf3,"distance","Distance","Distance",5)
    toggleRow(sf3,"tracers","Tracers","Tracers",6)

    -- ══════════════════════════════════════════════════════
    --  TAB 4 — SETTINGS
    -- ══════════════════════════════════════════════════════
    local sf4=tabFrames[4]
    inst("UIPadding",{
        PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8),
        PaddingTop=UDim.new(0,6),PaddingBottom=UDim.new(0,8),
    },sf4)

    rowIdx=0
    makeSectionHeader("Interface", sf4, 0)

    -- Accent Color row
    local accentRow=makeRow(sf4,1)
    makeLabel("Accent Color", accentRow)
    local accentSwatch=newFrame({
        Size=UDim2.new(0,24,0,24),
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-8,0.5,0),
        BackgroundColor3=CONFIG.AccentColor,
        ZIndex=4,
    },accentRow)
    corner(6,accentSwatch); regA(accentSwatch)
    local swBtn=inst("TextButton",{
        Size=UDim2.new(1,0,1,0),
        BackgroundTransparency=1,Text="",ZIndex=5,
    },accentSwatch)
    tc(swBtn.MouseButton1Click:Connect(function()
        accentIdx=(accentIdx%#ACCENT_PRESETS)+1
        CONFIG.AccentColor=ACCENT_PRESETS[accentIdx]
        _G.ExoraConfig.AccentColor=string.format("%02X%02X%02X",
            math.floor(CONFIG.AccentColor.R*255),
            math.floor(CONFIG.AccentColor.G*255),
            math.floor(CONFIG.AccentColor.B*255))
        flushAccent()
    end))

    -- Toggle Key row
    local tkRow=makeRow(sf4,2)
    makeLabel("Toggle Key", tkRow)
    local tkBtn=inst("TextButton",{
        Size=UDim2.new(0,70,0,26),
        AnchorPoint=Vector2.new(1,0.5),
        Position=UDim2.new(1,-8,0.5,0),
        BackgroundTransparency=1,
        Text=CONFIG.ToggleKey.Name,
        Font=Enum.Font.GothamBold,
        TextSize=12,
        TextColor3=CONFIG.AccentColor,
        ZIndex=4,
    },tkRow)
    regA(tkBtn,"TextColor3")
    local listeningKey=false
    tc(tkBtn.MouseButton1Click:Connect(function()
        if listeningKey then return end
        listeningKey=true; tkBtn.Text="Press a key..."
        local conn
        conn=UserInputService.InputBegan:Connect(function(inp,gp)
            if gp then return end
            CONFIG.ToggleKey=inp.KeyCode
            tkBtn.Text=inp.KeyCode.Name
            listeningKey=false
            conn:Disconnect()
        end)
    end))

    makeSectionHeader("Config", sf4, 3)

    -- Save
    makeActionBtn(sf4,"Save Config","Save",CONFIG.AccentColor,4,function(btn)
        local ok=pcall(function()
            writefile("ExoraConfig.json",HttpService:JSONEncode(_G.ExoraConfig))
        end)
        flashBtn(btn, ok and Color3.fromHex("00C853") or Color3.fromHex("D32F2F"))
    end)

    -- Load
    makeActionBtn(sf4,"Load Config","Load",CONFIG.AccentColor,5,function(btn)
        local ok=pcall(function()
            local data=readfile("ExoraConfig.json")
            _G.ExoraConfig=HttpService:JSONDecode(data)
            for k,cb in pairs(toggleCBs) do
                if _G.ExoraConfig[k]~=nil then cb(_G.ExoraConfig[k]) end
            end
            for k,cb in pairs(sliderCBs) do
                if _G.ExoraConfig[k]~=nil then cb(_G.ExoraConfig[k]) end
            end
            if _G.ExoraConfig.AccentColor then
                CONFIG.AccentColor=Color3.fromHex(_G.ExoraConfig.AccentColor)
                flushAccent()
            end
        end)
        flashBtn(btn, ok and Color3.fromHex("00C853") or Color3.fromHex("D32F2F"))
    end)

    -- Reset
    makeActionBtn(sf4,"Reset Config","Reset",Color3.fromHex("D32F2F"),6,function(btn)
        flashBtn(btn, Color3.fromHex("FF1744"))
        _G.ExoraConfig={}
        for k,cb in pairs(toggleCBs) do cb(false) end
        for k,cb in pairs(sliderCBs) do
            if k=="TriggerDelay" then cb(85)
            elseif k=="HitChance" then cb(75)
            end
        end
    end)

    -- scanline ambient
    local scanline=newFrame({
        Size=UDim2.new(1,0,0,2),
        Position=UDim2.new(0,0,0,90),
        BackgroundColor3=Color3.fromRGB(180,140,255),
        BackgroundTransparency=0.92, ZIndex=10,
    },win)
    task.spawn(function()
        while win.Parent do
            T(scanline,TweenInfo.new(2.5,Enum.EasingStyle.Linear,Enum.EasingDirection.In),
                {Position=UDim2.new(0,0,1,-2)})
            task.wait(2.6)
            scanline.Position=UDim2.new(0,0,0,90)
        end
    end)

    -- cleanup
    tc(gui.AncestryChanged:Connect(function()
        if not gui.Parent then
            for _,c in ipairs(_conns)  do pcall(function() c:Disconnect() end) end
            for _,t in ipairs(_tweens) do pcall(function() t:Cancel() end) end
        end
    end))
end

-- ── ENTRY POINT ───────────────────────────────────────────────
buildKeyGUI(buildMainGUI)

print("[Exora] loaded — toggle: " .. tostring(CONFIG.ToggleKey.Name))
